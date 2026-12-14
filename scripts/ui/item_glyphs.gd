class_name ItemGlyphs
extends RefCounted

const OUTLINE_COLOR: Color = Color(0.08, 0.07, 0.06, 1.0) # Soft warm charcoal-ink
const DROP_SHADOW_OFFSET: Vector2 = Vector2(1.5, 2.0)


static func get_rarity_color(r: ItemData.Rarity) -> Color:
	match r:
		ItemData.Rarity.NORMAL:
			return Color(0.76, 0.74, 0.70, 1.0)
		ItemData.Rarity.MAGIC:
			return Color(0.36, 0.68, 0.98, 1.0)
		ItemData.Rarity.RARE:
			return Color(0.92, 0.75, 0.34, 1.0)
		ItemData.Rarity.UNIQUE:
			return Color(0.92, 0.52, 0.26, 1.0)
	return Color(0.76, 0.74, 0.70, 1.0)


static func _xform_pts(pts: PackedVector2Array, center: Vector2, rot_rad: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	var cs: float = cos(rot_rad)
	var sn: float = sin(rot_rad)
	for i in pts.size():
		var p: Vector2 = pts[i]
		out[i] = center + Vector2(p.x * cs - p.y * sn, p.x * sn + p.y * cs)
	return out


static func _xform_pt(p: Vector2, center: Vector2, rot_rad: float) -> Vector2:
	var cs: float = cos(rot_rad)
	var sn: float = sin(rot_rad)
	return center + Vector2(p.x * cs - p.y * sn, p.x * sn + p.y * cs)


static func _shift_pts(pts: PackedVector2Array, delta: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = pts[i] + delta
	return out


static func _pigment_edge(fill: Color, a: float) -> Color:
	var edge := fill.darkened(0.52)
	edge.a = a * 0.90
	return edge


static func _draw_poly_outlined(
	canvas: CanvasItem,
	pts: PackedVector2Array,
	fill: Color,
	outline_w: float,
	outline_col: Color = OUTLINE_COLOR,
	draw_shadow: bool = true
) -> void:
	if draw_shadow and fill.a > 0.28:
		var sh_col := Color(0.03, 0.03, 0.04, fill.a * 0.34)
		canvas.draw_colored_polygon(_shift_pts(pts, DROP_SHADOW_OFFSET), sh_col)
	canvas.draw_colored_polygon(pts, fill)
	var closed := PackedVector2Array(pts)
	if closed.size() > 0:
		closed.append(closed[0])
	canvas.draw_polyline(closed, outline_col, outline_w, true)


static func _draw_poly_tabletop(
	canvas: CanvasItem,
	pts: PackedVector2Array,
	fill: Color,
	outline_w: float,
	alpha: float
) -> void:
	_draw_poly_outlined(canvas, pts, fill, outline_w, _pigment_edge(fill, alpha), true)


static func _col_a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


static func draw_item_glyph(
	canvas: CanvasItem,
	slot_type: int,
	center: Vector2,
	size_px: float,
	color := Color(0.92, 0.94, 0.97, 1.0),
	rotation_steps: int = 0
) -> void:
	# Generous ~82% scale of size_px
	var s: float = size_px * 0.45
	var a: float = clampf(color.a, 0.0, 1.0)
	var edge_w: float = clampf(size_px * 0.024, 1.0, 1.2)
	var odd_rot: bool = (posmod(rotation_steps, 2) == 1)

	match slot_type:
		ItemData.SlotType.WEAPON:
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var steel_hi: Color = _col_a(Color(0.84, 0.87, 0.91, 1.0), a)
			var steel_lo: Color = _col_a(Color(0.52, 0.58, 0.66, 1.0), a)
			var brass_hi: Color = _col_a(Color(0.88, 0.71, 0.32, 1.0), a)
			var brass_lo: Color = _col_a(Color(0.64, 0.46, 0.18, 1.0), a)
			var grip_col: Color = _col_a(Color(0.54, 0.30, 0.20, 1.0), a)
			var glint_col: Color = _col_a(Color(0.98, 0.96, 0.90, 0.78), a)

			var blade_l := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.94),
				Vector2(-s * 0.21, -s * 0.54),
				Vector2(-s * 0.16, s * 0.26),
				Vector2(0.0, s * 0.26),
			]), center, rot_rad)
			var blade_r := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.94),
				Vector2(s * 0.21, -s * 0.54),
				Vector2(s * 0.16, s * 0.26),
				Vector2(0.0, s * 0.26),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, blade_l, steel_hi, edge_w, a)
			_draw_poly_tabletop(canvas, blade_r, steel_lo, edge_w, a)
			canvas.draw_line(
				_xform_pt(Vector2(-s * 0.08, -s * 0.62), center, rot_rad),
				_xform_pt(Vector2(-s * 0.07, s * 0.12), center, rot_rad),
				glint_col,
				1.1
			)

			var guard := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.50, s * 0.20),
				Vector2(s * 0.50, s * 0.20),
				Vector2(s * 0.42, s * 0.38),
				Vector2(-s * 0.42, s * 0.38),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, guard, brass_hi, edge_w, a)

			var grip := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.11, s * 0.38),
				Vector2(s * 0.11, s * 0.38),
				Vector2(s * 0.09, s * 0.72),
				Vector2(-s * 0.09, s * 0.72),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, grip, grip_col, edge_w, a)

			var pommel := _xform_pts(PackedVector2Array([
				Vector2(0.0, s * 0.68),
				Vector2(s * 0.19, s * 0.82),
				Vector2(0.0, s * 0.95),
				Vector2(-s * 0.19, s * 0.82),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, pommel, brass_lo, edge_w, a)

		ItemData.SlotType.HELM:
			var steel_hi: Color = _col_a(Color(0.82, 0.85, 0.89, 1.0), a)
			var steel_lo: Color = _col_a(Color(0.49, 0.55, 0.63, 1.0), a)
			var brass: Color = _col_a(Color(0.88, 0.71, 0.32, 1.0), a)
			var visor_dark: Color = _col_a(Color(0.11, 0.12, 0.15, 1.0), a)
			var eye_glow: Color = _col_a(Color(0.92, 0.76, 0.36, 0.85), a)

			var dome_l := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86),
				center + Vector2(-s * 0.56, -s * 0.56),
				center + Vector2(-s * 0.72, s * 0.08),
				center + Vector2(-s * 0.52, s * 0.78),
				center + Vector2(0.0, s * 0.88),
			])
			var dome_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86),
				center + Vector2(s * 0.56, -s * 0.56),
				center + Vector2(s * 0.72, s * 0.08),
				center + Vector2(s * 0.52, s * 0.78),
				center + Vector2(0.0, s * 0.88),
			])
			_draw_poly_tabletop(canvas, dome_l, steel_hi, edge_w, a)
			_draw_poly_tabletop(canvas, dome_r, steel_lo, edge_w, a)

			var brow := PackedVector2Array([
				center + Vector2(-s * 0.66, -s * 0.18),
				center + Vector2(0.0, -s * 0.26),
				center + Vector2(s * 0.66, -s * 0.18),
				center + Vector2(s * 0.62, -s * 0.02),
				center + Vector2(0.0, -s * 0.08),
				center + Vector2(-s * 0.62, -s * 0.02),
			])
			_draw_poly_tabletop(canvas, brow, brass, edge_w, a)

			var visor := PackedVector2Array([
				center + Vector2(-s * 0.52, s * 0.02),
				center + Vector2(s * 0.52, s * 0.02),
				center + Vector2(s * 0.42, s * 0.34),
				center + Vector2(0.0, s * 0.42),
				center + Vector2(-s * 0.42, s * 0.34),
			])
			_draw_poly_tabletop(canvas, visor, visor_dark, edge_w, a)
			canvas.draw_line(center + Vector2(-s * 0.34, s * 0.16), center + Vector2(-s * 0.10, s * 0.18), eye_glow, maxf(1.5, s * 0.09))
			canvas.draw_line(center + Vector2(s * 0.10, s * 0.18), center + Vector2(s * 0.34, s * 0.16), eye_glow, maxf(1.5, s * 0.09))
			canvas.draw_arc(center + Vector2(-s * 0.16, -s * 0.44), s * 0.24, PI * 1.05, PI * 1.55, 8, _col_a(Color(0.98, 0.96, 0.90, 0.72), a), 1.2)

		ItemData.SlotType.ARMOR:
			var plate_hi: Color = _col_a(Color(0.80, 0.84, 0.88, 1.0), a)
			var plate_lo: Color = _col_a(Color(0.48, 0.54, 0.62, 1.0), a)
			var brass: Color = _col_a(Color(0.88, 0.71, 0.32, 1.0), a)

			var cuirass_l := PackedVector2Array([
				center + Vector2(-s * 0.86, -s * 0.42),
				center + Vector2(-s * 0.46, -s * 0.78),
				center + Vector2(-s * 0.18, -s * 0.48),
				center + Vector2(0.0, -s * 0.48),
				center + Vector2(0.0, s * 0.84),
				center + Vector2(-s * 0.50, s * 0.68),
				center + Vector2(-s * 0.46, -s * 0.10),
				center + Vector2(-s * 0.74, 0.0),
			])
			var cuirass_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.48),
				center + Vector2(s * 0.18, -s * 0.48),
				center + Vector2(s * 0.46, -s * 0.78),
				center + Vector2(s * 0.86, -s * 0.42),
				center + Vector2(s * 0.74, 0.0),
				center + Vector2(s * 0.46, -s * 0.10),
				center + Vector2(s * 0.50, s * 0.68),
				center + Vector2(0.0, s * 0.84),
			])
			_draw_poly_tabletop(canvas, cuirass_l, plate_hi, edge_w, a)
			_draw_poly_tabletop(canvas, cuirass_r, plate_lo, edge_w, a)

			var belt := PackedVector2Array([
				center + Vector2(-s * 0.48, s * 0.20),
				center + Vector2(s * 0.48, s * 0.20),
				center + Vector2(s * 0.46, s * 0.40),
				center + Vector2(-s * 0.46, s * 0.40),
			])
			_draw_poly_tabletop(canvas, belt, brass, edge_w, a)
			var crest := PackedVector2Array([
				center + Vector2(0.0, -s * 0.30),
				center + Vector2(s * 0.18, -s * 0.10),
				center + Vector2(0.0, s * 0.10),
				center + Vector2(-s * 0.18, -s * 0.10),
			])
			_draw_poly_tabletop(canvas, crest, brass, edge_w, a)

		ItemData.SlotType.OFFHAND:
			# Heater Shield (1x2 base)
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var rim_brass: Color = _col_a(Color(0.86, 0.70, 0.34, 1.0), a)
			var field_hi: Color = _col_a(Color(0.68, 0.24, 0.24, 1.0), a)
			var field_lo: Color = _col_a(Color(0.46, 0.16, 0.18, 1.0), a)
			var boss_steel: Color = _col_a(Color(0.84, 0.86, 0.90, 1.0), a)

			var shield_rim := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.66, -s * 0.80),
				Vector2(0.0, -s * 0.90),
				Vector2(s * 0.66, -s * 0.80),
				Vector2(s * 0.64, s * 0.06),
				Vector2(s * 0.38, s * 0.56),
				Vector2(0.0, s * 0.92),
				Vector2(-s * 0.38, s * 0.56),
				Vector2(-s * 0.64, s * 0.06),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, shield_rim, rim_brass, edge_w, a)

			var half_l := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.52, -s * 0.68),
				Vector2(0.0, -s * 0.76),
				Vector2(0.0, s * 0.74),
				Vector2(-s * 0.30, s * 0.44),
				Vector2(-s * 0.50, s * 0.02),
			]), center, rot_rad)
			var half_r := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.76),
				Vector2(s * 0.52, -s * 0.68),
				Vector2(s * 0.50, s * 0.02),
				Vector2(s * 0.30, s * 0.44),
				Vector2(0.0, s * 0.74),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, half_l, field_hi, edge_w, a)
			_draw_poly_tabletop(canvas, half_r, field_lo, edge_w, a)

			var boss := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.24),
				Vector2(s * 0.22, -s * 0.02),
				Vector2(0.0, s * 0.20),
				Vector2(-s * 0.22, -s * 0.02),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, boss, boss_steel, edge_w, a)

		ItemData.SlotType.BOOTS:
			var rot_rad: float = PI * 0.5 if odd_rot else 0.0
			var leather_hi: Color = _col_a(Color(0.76, 0.48, 0.27, 1.0), a)
			var leather_lo: Color = _col_a(Color(0.48, 0.28, 0.14, 1.0), a)
			var gold_wing: Color = _col_a(Color(0.92, 0.76, 0.34, 1.0), a)

			var upper := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.58, -s * 0.66),
				Vector2(-s * 0.02, -s * 0.66),
				Vector2(-s * 0.02, s * 0.14),
				Vector2(s * 0.78, s * 0.28),
				Vector2(s * 0.78, s * 0.54),
				Vector2(-s * 0.62, s * 0.54),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, upper, leather_hi, edge_w, a)

			var sole := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.62, s * 0.44),
				Vector2(s * 0.78, s * 0.44),
				Vector2(s * 0.78, s * 0.68),
				Vector2(-s * 0.62, s * 0.68),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, sole, leather_lo, edge_w, a)

			var wing := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.54, -s * 0.18),
				Vector2(-s * 0.94, -s * 0.44),
				Vector2(-s * 0.78, -s * 0.04),
				Vector2(-s * 0.92, s * 0.18),
				Vector2(-s * 0.56, s * 0.14),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, wing, gold_wing, edge_w, a)

		ItemData.SlotType.CARROT:
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var orange_hi: Color = _col_a(Color(0.94, 0.50, 0.18, 1.0), a)
			var orange_lo: Color = _col_a(Color(0.76, 0.32, 0.09, 1.0), a)
			var leaf_hi: Color = _col_a(Color(0.34, 0.74, 0.38, 1.0), a)
			var leaf_lo: Color = _col_a(Color(0.20, 0.52, 0.24, 1.0), a)

			var leaf_l := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.42),
				Vector2(-s * 0.44, -s * 0.82),
				Vector2(-s * 0.16, -s * 0.92),
				Vector2(0.0, -s * 0.56),
			]), center, rot_rad)
			var leaf_r := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.42),
				Vector2(s * 0.44, -s * 0.82),
				Vector2(s * 0.16, -s * 0.92),
				Vector2(0.0, -s * 0.56),
			]), center, rot_rad)
			var leaf_c := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.10, -s * 0.44),
				Vector2(0.0, -s * 0.96),
				Vector2(s * 0.10, -s * 0.44),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, leaf_l, leaf_hi, edge_w, a)
			_draw_poly_tabletop(canvas, leaf_r, leaf_lo, edge_w, a)
			_draw_poly_tabletop(canvas, leaf_c, leaf_hi, edge_w, a)

			var body_l := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.46),
				Vector2(-s * 0.42, -s * 0.28),
				Vector2(-s * 0.24, s * 0.42),
				Vector2(0.0, s * 0.94),
			]), center, rot_rad)
			var body_r := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.46),
				Vector2(s * 0.42, -s * 0.28),
				Vector2(s * 0.24, s * 0.42),
				Vector2(0.0, s * 0.94),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, body_l, orange_hi, edge_w, a)
			_draw_poly_tabletop(canvas, body_r, orange_lo, edge_w, a)
			var crease := _pigment_edge(orange_lo, a)
			canvas.draw_line(
				_xform_pt(Vector2(-s * 0.26, -s * 0.06), center, rot_rad),
				_xform_pt(Vector2(-s * 0.04, -s * 0.06), center, rot_rad),
				crease,
				1.1
			)
			canvas.draw_line(
				_xform_pt(Vector2(s * 0.04, s * 0.24), center, rot_rad),
				_xform_pt(Vector2(s * 0.22, s * 0.24), center, rot_rad),
				crease,
				1.1
			)

		ItemData.SlotType.ROPE:
			var rot_rad: float = PI * 0.5 if odd_rot else 0.0
			var hemp_hi: Color = _col_a(Color(0.84, 0.68, 0.44, 1.0), a)
			var hemp_lo: Color = _col_a(Color(0.58, 0.42, 0.24, 1.0), a)

			for idx in 3:
				var ox: float = (-0.36 + float(idx) * 0.36) * s
				var loop_pts := _xform_pts(PackedVector2Array([
					Vector2(ox - s * 0.22, -s * 0.46),
					Vector2(ox + s * 0.22, -s * 0.46),
					Vector2(ox + s * 0.26, s * 0.46),
					Vector2(ox - s * 0.26, s * 0.46),
				]), center, rot_rad)
				_draw_poly_tabletop(canvas, loop_pts, hemp_hi if idx % 2 == 0 else hemp_lo, edge_w, a)
			var tail := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.86, s * 0.10),
				Vector2(-s * 0.56, -s * 0.06),
				Vector2(-s * 0.56, s * 0.14),
				Vector2(-s * 0.86, s * 0.32),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, tail, hemp_hi, edge_w, a)

		ItemData.SlotType.WHETSTONE:
			var stone_top: Color = _col_a(Color(0.58, 0.74, 0.84, 1.0), a)
			var stone_side: Color = _col_a(Color(0.34, 0.48, 0.58, 1.0), a)
			var spark: Color = _col_a(Color(0.96, 0.84, 0.42, 1.0), a)

			var top_face := PackedVector2Array([
				center + Vector2(-s * 0.72, -s * 0.06),
				center + Vector2(s * 0.18, -s * 0.58),
				center + Vector2(s * 0.72, -s * 0.18),
				center + Vector2(-s * 0.18, s * 0.34),
			])
			var side_face := PackedVector2Array([
				center + Vector2(-s * 0.72, -s * 0.06),
				center + Vector2(-s * 0.18, s * 0.34),
				center + Vector2(s * 0.72, -s * 0.18),
				center + Vector2(s * 0.72, s * 0.16),
				center + Vector2(-s * 0.18, s * 0.68),
				center + Vector2(-s * 0.72, s * 0.28),
			])
			_draw_poly_tabletop(canvas, side_face, stone_side, edge_w, a)
			_draw_poly_tabletop(canvas, top_face, stone_top, edge_w, a)
			var sp := center + Vector2(s * 0.46, -s * 0.56)
			canvas.draw_line(sp + Vector2(-s * 0.20, 0.0), sp + Vector2(s * 0.20, 0.0), spark, 1.6)
			canvas.draw_line(sp + Vector2(0.0, -s * 0.20), sp + Vector2(0.0, s * 0.20), spark, 1.6)

		ItemData.SlotType.BUCKLER:
			var rim_brass: Color = _col_a(Color(0.88, 0.71, 0.32, 1.0), a)
			var face_hi: Color = _col_a(Color(0.34, 0.54, 0.80, 1.0), a)
			var face_lo: Color = _col_a(Color(0.22, 0.36, 0.56, 1.0), a)
			var boss_col: Color = _col_a(Color(0.88, 0.90, 0.93, 1.0), a)

			if a > 0.28:
				canvas.draw_circle(center + DROP_SHADOW_OFFSET, s * 0.84, Color(0.03, 0.03, 0.04, a * 0.34))
			canvas.draw_circle(center, s * 0.82, _pigment_edge(rim_brass, a))
			canvas.draw_circle(center, s * 0.76, rim_brass)
			canvas.draw_circle(center, s * 0.57, _pigment_edge(face_hi, a))
			canvas.draw_circle(center, s * 0.53, face_hi)
			canvas.draw_arc(center, s * 0.28, -0.2, PI + 0.2, 16, face_lo, s * 0.44)
			canvas.draw_circle(center, s * 0.21, _pigment_edge(boss_col, a))
			canvas.draw_circle(center, s * 0.17, boss_col)

		ItemData.SlotType.DAGGER:
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var blade_hi: Color = _col_a(Color(0.82, 0.90, 0.94, 1.0), a)
			var blade_lo: Color = _col_a(Color(0.46, 0.62, 0.74, 1.0), a)
			var crimson: Color = _col_a(Color(0.78, 0.24, 0.28, 1.0), a)
			var brass: Color = _col_a(Color(0.88, 0.71, 0.32, 1.0), a)

			var b_l := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.92),
				Vector2(-s * 0.22, -s * 0.18),
				Vector2(-s * 0.14, s * 0.22),
				Vector2(0.0, s * 0.22),
			]), center, rot_rad)
			var b_r := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.92),
				Vector2(s * 0.22, -s * 0.18),
				Vector2(s * 0.14, s * 0.22),
				Vector2(0.0, s * 0.22),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, b_l, blade_hi, edge_w, a)
			_draw_poly_tabletop(canvas, b_r, blade_lo, edge_w, a)

			var guard := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.40, s * 0.18),
				Vector2(s * 0.40, s * 0.18),
				Vector2(s * 0.32, s * 0.34),
				Vector2(-s * 0.32, s * 0.34),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, guard, brass, edge_w, a)

			var grip := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.10, s * 0.34),
				Vector2(s * 0.10, s * 0.34),
				Vector2(s * 0.12, s * 0.84),
				Vector2(-s * 0.12, s * 0.84),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, grip, crimson, edge_w, a)

		ItemData.SlotType.HERB:
			var leaf_hi: Color = _col_a(Color(0.36, 0.78, 0.48, 1.0), a)
			var leaf_lo: Color = _col_a(Color(0.20, 0.54, 0.30, 1.0), a)
			var tie: Color = _col_a(Color(0.88, 0.71, 0.32, 1.0), a)

			var l_leaf := PackedVector2Array([
				center + Vector2(-s * 0.10, s * 0.36),
				center + Vector2(-s * 0.78, -s * 0.12),
				center + Vector2(-s * 0.52, -s * 0.52),
				center + Vector2(-s * 0.08, s * 0.04),
			])
			var r_leaf := PackedVector2Array([
				center + Vector2(s * 0.10, s * 0.36),
				center + Vector2(s * 0.78, -s * 0.12),
				center + Vector2(s * 0.52, -s * 0.52),
				center + Vector2(s * 0.08, s * 0.04),
			])
			var c_leaf := PackedVector2Array([
				center + Vector2(0.0, s * 0.42),
				center + Vector2(-s * 0.28, -s * 0.32),
				center + Vector2(0.0, -s * 0.86),
				center + Vector2(s * 0.28, -s * 0.32),
			])
			_draw_poly_tabletop(canvas, l_leaf, leaf_lo, edge_w, a)
			_draw_poly_tabletop(canvas, r_leaf, leaf_lo, edge_w, a)
			_draw_poly_tabletop(canvas, c_leaf, leaf_hi, edge_w, a)
			var ribbon := PackedVector2Array([
				center + Vector2(-s * 0.24, s * 0.34),
				center + Vector2(s * 0.24, s * 0.34),
				center + Vector2(s * 0.20, s * 0.56),
				center + Vector2(-s * 0.20, s * 0.56),
			])
			_draw_poly_tabletop(canvas, ribbon, tie, edge_w, a)

		ItemData.SlotType.FLINT:
			var flint_hi: Color = _col_a(Color(0.45, 0.49, 0.56, 1.0), a)
			var flint_lo: Color = _col_a(Color(0.28, 0.31, 0.37, 1.0), a)
			var flame_out: Color = _col_a(Color(0.95, 0.52, 0.18, 1.0), a)
			var flame_in: Color = _col_a(Color(0.98, 0.86, 0.38, 1.0), a)

			var rock := PackedVector2Array([
				center + Vector2(-s * 0.74, s * 0.48),
				center + Vector2(-s * 0.56, -s * 0.24),
				center + Vector2(0.0, -s * 0.34),
				center + Vector2(s * 0.26, s * 0.34),
				center + Vector2(-s * 0.22, s * 0.74),
			])
			var rock_shade := PackedVector2Array([
				center + Vector2(-s * 0.22, s * 0.74),
				center + Vector2(0.0, -s * 0.34),
				center + Vector2(s * 0.26, s * 0.34),
			])
			_draw_poly_tabletop(canvas, rock, flint_hi, edge_w, a)
			_draw_poly_tabletop(canvas, rock_shade, flint_lo, edge_w, a)

			var flame := PackedVector2Array([
				center + Vector2(s * 0.16, s * 0.06),
				center + Vector2(s * 0.10, -s * 0.52),
				center + Vector2(s * 0.46, -s * 0.86),
				center + Vector2(s * 0.76, -s * 0.36),
				center + Vector2(s * 0.58, s * 0.12),
			])
			_draw_poly_tabletop(canvas, flame, flame_out, edge_w, a)
			var flame_core := PackedVector2Array([
				center + Vector2(s * 0.28, -s * 0.08),
				center + Vector2(s * 0.44, -s * 0.56),
				center + Vector2(s * 0.58, -s * 0.20),
			])
			canvas.draw_colored_polygon(flame_core, flame_in)

		ItemData.SlotType.RING:
			var gold_hi: Color = _col_a(Color(0.92, 0.76, 0.32, 1.0), a)
			var gold_lo: Color = _col_a(Color(0.68, 0.50, 0.18, 1.0), a)
			var gem_hi: Color = _col_a(Color(0.92, 0.28, 0.38, 1.0), a)
			var gem_lo: Color = _col_a(Color(0.62, 0.14, 0.22, 1.0), a)

			var ring_center := center + Vector2(0.0, s * 0.20)
			var band_w: float = maxf(3.0, s * 0.24)
			if a > 0.28:
				canvas.draw_arc(ring_center + DROP_SHADOW_OFFSET, s * 0.50, 0.0, TAU, 28, Color(0.03, 0.03, 0.04, a * 0.32), band_w + 1.0)
			canvas.draw_arc(ring_center, s * 0.50, 0.0, TAU, 28, _pigment_edge(gold_lo, a), band_w + edge_w * 1.4)
			canvas.draw_arc(ring_center, s * 0.50, 0.0, TAU, 28, gold_hi, band_w)
			canvas.draw_arc(ring_center, s * 0.50, 0.2, PI - 0.2, 16, gold_lo, band_w * 0.72)

			var bezel_l := PackedVector2Array([
				center + Vector2(0.0, -s * 0.82),
				center + Vector2(-s * 0.36, -s * 0.46),
				center + Vector2(-s * 0.24, -s * 0.20),
				center + Vector2(0.0, -s * 0.20),
			])
			var bezel_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.82),
				center + Vector2(s * 0.36, -s * 0.46),
				center + Vector2(s * 0.24, -s * 0.20),
				center + Vector2(0.0, -s * 0.20),
			])
			_draw_poly_tabletop(canvas, bezel_l, gem_hi, edge_w, a)
			_draw_poly_tabletop(canvas, bezel_r, gem_lo, edge_w, a)


static func draw_trash_icon(canvas: CanvasItem, center: Vector2, size_px: float, color: Color) -> void:
	var s: float = size_px * 0.44
	var a: float = clampf(color.a, 0.0, 1.0)
	var edge_w: float = 1.1
	var fill_body: Color = _col_a(color, a)
	var fill_lid: Color = _col_a(color.lightened(0.14), a)
	var edge_col: Color = _pigment_edge(fill_body, a)

	# Handle on lid
	var handle := PackedVector2Array([
		center + Vector2(-s * 0.24, -s * 0.72),
		center + Vector2(s * 0.24, -s * 0.72),
		center + Vector2(s * 0.28, -s * 0.54),
		center + Vector2(-s * 0.28, -s * 0.54),
	])
	_draw_poly_outlined(canvas, handle, fill_lid, edge_w, edge_col, false)

	# Lid bar
	var lid := PackedVector2Array([
		center + Vector2(-s * 0.68, -s * 0.54),
		center + Vector2(s * 0.68, -s * 0.54),
		center + Vector2(s * 0.68, -s * 0.34),
		center + Vector2(-s * 0.68, -s * 0.34),
	])
	_draw_poly_outlined(canvas, lid, fill_lid, edge_w, edge_col, true)

	# Tapered bin body
	var body := PackedVector2Array([
		center + Vector2(-s * 0.54, -s * 0.28),
		center + Vector2(s * 0.54, -s * 0.28),
		center + Vector2(s * 0.42, s * 0.78),
		center + Vector2(-s * 0.42, s * 0.78),
	])
	_draw_poly_outlined(canvas, body, fill_body, edge_w, edge_col, true)

	# Vertical ribs
	var rib_col := _col_a(fill_body.darkened(0.45), a * 0.85)
	for ox in [-0.22, 0.0, 0.22]:
		canvas.draw_line(
			center + Vector2(s * ox, -s * 0.12),
			center + Vector2(s * ox * 0.82, s * 0.60),
			rib_col,
			1.2
		)


static func draw_mini_shape(
	canvas: CanvasItem,
	grid_size: Vector2i,
	top_left: Vector2,
	cell_px := 6.0,
	gap := 1.5,
	fill_col := Color(0.76, 0.80, 0.88, 0.9),
	border_col := Color(0.10, 0.12, 0.17, 1.0)
) -> void:
	var step: float = cell_px + gap
	for cy in grid_size.y:
		for cx in grid_size.x:
			var r := Rect2(top_left + Vector2(float(cx) * step, float(cy) * step), Vector2(cell_px, cell_px))
			canvas.draw_rect(r, fill_col, true)
			canvas.draw_rect(r, border_col, false, 1.0)


static func draw_skill_glyph(canvas: CanvasItem, icon_id: String, center: Vector2, size_px: float, accent: Color) -> void:
	var s: float = size_px * 0.5
	var ivory: Color = Color(0.94, 0.96, 0.98, 1.0)
	var facet: Color = accent.lerp(ivory, 0.25)
	var ow: float = clampf(size_px * 0.05, 1.4, 2.4)

	match icon_id:
		"dodge_roll":
			canvas.draw_arc(center + Vector2(0.0, s * 0.16), s * 0.56, PI * 1.10, PI * 1.92, 18, OUTLINE_COLOR, maxf(4.0, s * 0.26))
			canvas.draw_arc(center + Vector2(0.0, s * 0.16), s * 0.56, PI * 1.10, PI * 1.92, 18, accent, maxf(2.4, s * 0.16))
			var tip := PackedVector2Array([
				center + Vector2(s * 0.72, -s * 0.02),
				center + Vector2(s * 0.26, -s * 0.22),
				center + Vector2(s * 0.42, s * 0.18),
			])
			_draw_poly_outlined(canvas, tip, ivory, ow)
			canvas.draw_line(center + Vector2(-s * 0.72, s * 0.28), center + Vector2(-s * 0.36, s * 0.02), facet, maxf(2.0, s * 0.12))
			canvas.draw_line(center + Vector2(-s * 0.64, s * 0.56), center + Vector2(-s * 0.24, s * 0.30), facet, maxf(2.0, s * 0.12))

		"shockwave_slash":
			var crescent := PackedVector2Array([
				center + Vector2(-s * 0.68, s * 0.42),
				center + Vector2(-s * 0.20, -s * 0.58),
				center + Vector2(s * 0.68, -s * 0.64),
				center + Vector2(s * 0.12, -s * 0.26),
				center + Vector2(-s * 0.26, s * 0.56),
			])
			_draw_poly_outlined(canvas, crescent, ivory, ow)
			canvas.draw_arc(center + Vector2(-s * 0.25, s * 0.25), s * 0.78, -PI * 0.48, -PI * 0.04, 14, accent, maxf(2.4, s * 0.14))
			canvas.draw_arc(center + Vector2(-s * 0.25, s * 0.25), s * 1.00, -PI * 0.46, -PI * 0.06, 14, facet, maxf(1.8, s * 0.10))

		"auto_shield":
			var sh_l := PackedVector2Array([
				center + Vector2(0.0, -s * 0.80),
				center + Vector2(-s * 0.64, -s * 0.52),
				center + Vector2(-s * 0.56, s * 0.18),
				center + Vector2(0.0, s * 0.82),
			])
			var sh_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.80),
				center + Vector2(s * 0.64, -s * 0.52),
				center + Vector2(s * 0.56, s * 0.18),
				center + Vector2(0.0, s * 0.82),
			])
			_draw_poly_outlined(canvas, sh_l, ivory, ow)
			_draw_poly_outlined(canvas, sh_r, accent, ow)
			canvas.draw_circle(center + Vector2(0.0, -s * 0.04), s * 0.16, OUTLINE_COLOR)
			canvas.draw_circle(center + Vector2(0.0, -s * 0.04), s * 0.10, ivory)

		"blade_throw":
			var blade := PackedVector2Array([
				center + Vector2(s * 0.76, -s * 0.76),
				center + Vector2(s * 0.10, -s * 0.44),
				center + Vector2(-s * 0.30, s * 0.04),
				center + Vector2(-s * 0.04, s * 0.30),
				center + Vector2(s * 0.44, -s * 0.10),
			])
			_draw_poly_outlined(canvas, blade, ivory, ow)
			var hilt := PackedVector2Array([
				center + Vector2(-s * 0.26, s * 0.10),
				center + Vector2(-s * 0.10, s * 0.26),
				center + Vector2(-s * 0.56, s * 0.72),
				center + Vector2(-s * 0.72, s * 0.56),
			])
			_draw_poly_outlined(canvas, hilt, accent, ow)
			canvas.draw_line(center + Vector2(-s * 0.74, -s * 0.10), center + Vector2(-s * 0.32, -s * 0.52), facet, maxf(1.8, s * 0.11))
			canvas.draw_line(center + Vector2(s * 0.10, s * 0.74), center + Vector2(s * 0.52, s * 0.32), facet, maxf(1.8, s * 0.11))

		"swift_step":
			for idx in 2:
				var ox: float = -s * 0.26 + float(idx) * s * 0.46
				var chev := PackedVector2Array([
					center + Vector2(ox - s * 0.24, -s * 0.56),
					center + Vector2(ox + s * 0.28, 0.0),
					center + Vector2(ox - s * 0.24, s * 0.56),
					center + Vector2(ox - s * 0.44, s * 0.36),
					center + Vector2(ox - s * 0.04, 0.0),
					center + Vector2(ox - s * 0.44, -s * 0.36),
				])
				_draw_poly_outlined(canvas, chev, ivory if idx == 1 else accent, ow)

		"heavy_arm":
			var shaft := PackedVector2Array([
				center + Vector2(-s * 0.12, -s * 0.56),
				center + Vector2(s * 0.12, -s * 0.56),
				center + Vector2(s * 0.10, s * 0.82),
				center + Vector2(-s * 0.10, s * 0.82),
			])
			_draw_poly_outlined(canvas, shaft, facet, ow)
			var head := PackedVector2Array([
				center + Vector2(-s * 0.68, -s * 0.64),
				center + Vector2(s * 0.68, -s * 0.64),
				center + Vector2(s * 0.56, -s * 0.08),
				center + Vector2(-s * 0.56, -s * 0.08),
			])
			_draw_poly_outlined(canvas, head, ivory, ow)

		"vitality":
			var heart_l := PackedVector2Array([
				center + Vector2(0.0, -s * 0.32),
				center + Vector2(-s * 0.36, -s * 0.66),
				center + Vector2(-s * 0.74, -s * 0.30),
				center + Vector2(-s * 0.62, s * 0.16),
				center + Vector2(0.0, s * 0.76),
			])
			var heart_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.32),
				center + Vector2(s * 0.36, -s * 0.66),
				center + Vector2(s * 0.74, -s * 0.30),
				center + Vector2(s * 0.62, s * 0.16),
				center + Vector2(0.0, s * 0.76),
			])
			_draw_poly_outlined(canvas, heart_l, ivory, ow)
			_draw_poly_outlined(canvas, heart_r, accent, ow)

		"quick_swing":
			canvas.draw_arc(center + Vector2(-s * 0.18, s * 0.18), s * 0.76, -PI * 0.58, PI * 0.08, 16, OUTLINE_COLOR, maxf(4.2, s * 0.26))
			canvas.draw_arc(center + Vector2(-s * 0.18, s * 0.18), s * 0.76, -PI * 0.58, PI * 0.08, 16, ivory, maxf(2.6, s * 0.16))
			canvas.draw_arc(center + Vector2(-s * 0.28, s * 0.28), s * 0.48, -PI * 0.55, PI * 0.05, 14, accent, maxf(2.2, s * 0.13))
			canvas.draw_line(center + Vector2(-s * 0.68, -s * 0.44), center + Vector2(-s * 0.24, -s * 0.44), facet, maxf(2.0, s * 0.12))

		"wide_cleave":
			var arc_poly := PackedVector2Array([
				center + Vector2(-s * 0.74, -s * 0.14),
				center + Vector2(-s * 0.36, -s * 0.62),
				center + Vector2(s * 0.36, -s * 0.62),
				center + Vector2(s * 0.74, -s * 0.14),
				center + Vector2(s * 0.42, s * 0.08),
				center + Vector2(0.0, -s * 0.22),
				center + Vector2(-s * 0.42, s * 0.08),
			])
			_draw_poly_outlined(canvas, arc_poly, ivory, ow)
			canvas.draw_line(center + Vector2(0.0, s * 0.72), center + Vector2(0.0, -s * 0.10), accent, maxf(2.6, s * 0.16))

		"life_leech":
			var drop := PackedVector2Array([
				center + Vector2(0.0, -s * 0.78),
				center + Vector2(s * 0.48, s * 0.08),
				center + Vector2(s * 0.34, s * 0.56),
				center + Vector2(0.0, s * 0.74),
				center + Vector2(-s * 0.34, s * 0.56),
				center + Vector2(-s * 0.48, s * 0.08),
			])
			_draw_poly_outlined(canvas, drop, accent, ow)
			var plus_h := Rect2(center + Vector2(-s * 0.20, s * 0.06), Vector2(s * 0.40, s * 0.14))
			var plus_v := Rect2(center + Vector2(-s * 0.07, -s * 0.07), Vector2(s * 0.14, s * 0.40))
			canvas.draw_rect(plus_h, ivory, true)
			canvas.draw_rect(plus_v, ivory, true)

		_:
			canvas.draw_circle(center, s * 0.55, accent)
			canvas.draw_circle(center, s * 0.28, ivory)
