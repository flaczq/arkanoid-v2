class_name ItemGlyphs
extends RefCounted

const OUTLINE_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const PAPER_WHITE: Color = Color(1.0, 0.99, 0.96, 0.92)
const DROP_SHADOW_OFFSET: Vector2 = Vector2(1.5, 2.0)


static func get_rarity_color(r: ItemData.Rarity) -> Color:
	match r:
		ItemData.Rarity.NORMAL:
			return Color(0.50, 0.44, 0.37, 1.0)
		ItemData.Rarity.MAGIC:
			return Color(0.18, 0.49, 0.84, 1.0)
		ItemData.Rarity.RARE:
			return Color(0.84, 0.54, 0.07, 1.0)
		ItemData.Rarity.UNIQUE:
			return Color(0.82, 0.27, 0.16, 1.0)
	return Color(0.50, 0.44, 0.37, 1.0)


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
	var edge := OUTLINE_COLOR.lerp(fill.darkened(0.55), 0.25)
	edge.a = a * 0.94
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
		var sh_col := Color(0.173, 0.118, 0.086, fill.a * 0.22)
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
	alpha: float,
	hatch: bool = true
) -> void:
	var col_edge := Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, alpha * 0.94)
	_draw_poly_outlined(canvas, pts, fill, outline_w, col_edge, true)
	if hatch and pts.size() >= 3 and alpha > 0.35:
		var c := Vector2.ZERO
		for p: Vector2 in pts:
			c += p
		c /= float(pts.size())
		var min_p := pts[0]
		var max_p := pts[0]
		for p: Vector2 in pts:
			min_p.x = minf(min_p.x, p.x)
			min_p.y = minf(min_p.y, p.y)
			max_p.x = maxf(max_p.x, p.x)
			max_p.y = maxf(max_p.y, p.y)
		var span: float = minf(max_p.x - min_p.x, max_p.y - min_p.y) * 0.26
		if span >= 2.0:
			var hatch_col := Color(fill.darkened(0.48).r, fill.darkened(0.48).g, fill.darkened(0.48).b, alpha * 0.42)
			for i in [-1, 0, 1]:
				var off := Vector2(float(i) * span * 0.65, float(i) * span * 0.35)
				var p0 := c + off + Vector2(-span * 0.45, span * 0.45)
				var p1 := c + off + Vector2(span * 0.45, -span * 0.45)
				canvas.draw_line(p0, p1, hatch_col, 0.95)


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
	# Generous ~82% scale of size_px — warm pencil & colored-pencil sketchbook illustration
	var s: float = size_px * 0.45
	var a: float = clampf(color.a, 0.0, 1.0)
	var edge_w: float = clampf(size_px * 0.038, 1.6, 2.1)
	var odd_rot: bool = (posmod(rotation_steps, 2) == 1)
	var paper_hi: Color = _col_a(Color(0.95, 0.91, 0.83, 0.76), a)

	match slot_type:
		ItemData.SlotType.WEAPON:
			# Curved golden-steel Rooster Spur / Claw (Ostroga)
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var spur_hi: Color = _col_a(Color(0.878, 0.722, 0.349, 1.0), a)
			var spur_lo: Color = _col_a(Color(0.651, 0.459, 0.141, 1.0), a)
			var steel_tip: Color = _col_a(Color(0.765, 0.808, 0.824, 1.0), a)
			var cuff_col: Color = _col_a(Color(0.498, 0.278, 0.157, 1.0), a)
			var brass_col: Color = _col_a(Color(0.878, 0.659, 0.227, 1.0), a)

			var spur_outer := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.42, s * 0.60),
				Vector2(-s * 0.62, s * 0.12),
				Vector2(-s * 0.46, -s * 0.46),
				Vector2(s * 0.06, -s * 0.86),
				Vector2(s * 0.76, -s * 0.90),
				Vector2(s * 0.24, -s * 0.54),
				Vector2(-s * 0.08, -s * 0.16),
				Vector2(-s * 0.14, s * 0.48),
			]), center, rot_rad)
			var spur_inner := _xform_pts(PackedVector2Array([
				Vector2(s * 0.76, -s * 0.90),
				Vector2(s * 0.24, -s * 0.54),
				Vector2(-s * 0.08, -s * 0.16),
				Vector2(-s * 0.14, s * 0.48),
				Vector2(s * 0.02, s * 0.44),
				Vector2(s * 0.14, -s * 0.08),
				Vector2(s * 0.42, -s * 0.46),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, spur_outer, spur_hi, edge_w, a)
			_draw_poly_tabletop(canvas, spur_inner, spur_lo, edge_w, a)

			var tip_blade := _xform_pts(PackedVector2Array([
				Vector2(s * 0.28, -s * 0.72),
				Vector2(s * 0.76, -s * 0.90),
				Vector2(s * 0.42, -s * 0.52),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, tip_blade, steel_tip, edge_w, a, false)

			var dewclaw := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.48, s * 0.34),
				Vector2(-s * 0.80, s * 0.14),
				Vector2(-s * 0.54, s * 0.54),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, dewclaw, spur_lo, edge_w, a, false)

			var cuff := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.56, s * 0.48),
				Vector2(s * 0.14, s * 0.48),
				Vector2(s * 0.20, s * 0.84),
				Vector2(-s * 0.60, s * 0.84),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, cuff, cuff_col, edge_w, a)
			var rivet_p := _xform_pt(Vector2(-s * 0.20, s * 0.66), center, rot_rad)
			canvas.draw_circle(rivet_p, maxf(1.8, s * 0.09), brass_col)
			canvas.draw_line(
				_xform_pt(Vector2(-s * 0.40, -s * 0.20), center, rot_rad),
				_xform_pt(Vector2(-s * 0.04, -s * 0.64), center, rot_rad),
				paper_hi,
				1.2
			)

		ItemData.SlotType.HELM:
			# Cracked ivory Eggshell Helmet (Skorupka) with jagged rim
			var shell_hi: Color = _col_a(Color(0.929, 0.898, 0.816, 1.0), a)
			var shell_lo: Color = _col_a(Color(0.765, 0.722, 0.620, 1.0), a)
			var rim_shadow: Color = _col_a(Color(0.114, 0.149, 0.129, 1.0), a)
			var crack_col: Color = _col_a(OUTLINE_COLOR, a * 0.92)
			var spot_col: Color = _col_a(Color(0.678, 0.569, 0.392, 0.72), a)

			var interior := PackedVector2Array([
				center + Vector2(-s * 0.66, s * 0.16),
				center + Vector2(s * 0.66, s * 0.16),
				center + Vector2(s * 0.56, s * 0.62),
				center + Vector2(-s * 0.56, s * 0.62),
			])
			_draw_poly_tabletop(canvas, interior, rim_shadow, edge_w, a, false)

			var dome_l := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86),
				center + Vector2(-s * 0.48, -s * 0.64),
				center + Vector2(-s * 0.72, -s * 0.10),
				center + Vector2(-s * 0.68, s * 0.36),
				center + Vector2(-s * 0.44, s * 0.14),
				center + Vector2(-s * 0.22, s * 0.42),
				center + Vector2(0.0, s * 0.16),
			])
			var dome_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.86),
				center + Vector2(s * 0.48, -s * 0.64),
				center + Vector2(s * 0.72, -s * 0.10),
				center + Vector2(s * 0.68, s * 0.36),
				center + Vector2(s * 0.44, s * 0.14),
				center + Vector2(s * 0.22, s * 0.42),
				center + Vector2(0.0, s * 0.16),
			])
			_draw_poly_tabletop(canvas, dome_l, shell_hi, edge_w, a)
			_draw_poly_tabletop(canvas, dome_r, shell_lo, edge_w, a)

			# Jagged battle crack
			var crack_pts := PackedVector2Array([
				center + Vector2(-s * 0.18, -s * 0.56),
				center + Vector2(-s * 0.04, -s * 0.32),
				center + Vector2(-s * 0.22, -s * 0.14),
				center + Vector2(-s * 0.08, s * 0.06),
			])
			canvas.draw_polyline(crack_pts, crack_col, maxf(1.4, edge_w * 1.05), true)
			canvas.draw_circle(center + Vector2(s * 0.30, -s * 0.36), maxf(1.6, s * 0.09), spot_col)
			canvas.draw_circle(center + Vector2(s * 0.42, -s * 0.14), maxf(1.2, s * 0.06), spot_col)
			canvas.draw_arc(center + Vector2(-s * 0.16, -s * 0.36), s * 0.28, PI * 1.08, PI * 1.52, 8, paper_hi, 1.4)

		ItemData.SlotType.ARMOR:
			# Layered Fluffy Feather Vest / Cuirass (Gęste Pióra)
			var plume_hi: Color = _col_a(Color(0.847, 0.788, 0.675, 1.0), a)
			var plume_mid: Color = _col_a(Color(0.671, 0.549, 0.408, 1.0), a)
			var plume_lo: Color = _col_a(Color(0.478, 0.357, 0.247, 1.0), a)
			var belt_gold: Color = _col_a(Color(0.878, 0.659, 0.227, 1.0), a)

			var vest_l := PackedVector2Array([
				center + Vector2(-s * 0.84, -s * 0.34),
				center + Vector2(-s * 0.48, -s * 0.78),
				center + Vector2(-s * 0.18, -s * 0.52),
				center + Vector2(0.0, -s * 0.52),
				center + Vector2(0.0, s * 0.84),
				center + Vector2(-s * 0.46, s * 0.70),
				center + Vector2(-s * 0.52, s * 0.04),
				center + Vector2(-s * 0.78, s * 0.06),
			])
			var vest_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.52),
				center + Vector2(s * 0.18, -s * 0.52),
				center + Vector2(s * 0.48, -s * 0.78),
				center + Vector2(s * 0.84, -s * 0.34),
				center + Vector2(s * 0.78, s * 0.06),
				center + Vector2(s * 0.52, s * 0.04),
				center + Vector2(s * 0.46, s * 0.70),
				center + Vector2(0.0, s * 0.84),
			])
			_draw_poly_tabletop(canvas, vest_l, plume_hi, edge_w, a)
			_draw_poly_tabletop(canvas, vest_r, plume_mid, edge_w, a)

			# Fluffy layered feather collar & tiers
			var collar := PackedVector2Array([
				center + Vector2(-s * 0.54, -s * 0.42),
				center + Vector2(-s * 0.26, -s * 0.22),
				center + Vector2(0.0, -s * 0.34),
				center + Vector2(s * 0.26, -s * 0.22),
				center + Vector2(s * 0.54, -s * 0.42),
				center + Vector2(s * 0.36, -s * 0.04),
				center + Vector2(0.0, s * 0.08),
				center + Vector2(-s * 0.36, -s * 0.04),
			])
			_draw_poly_tabletop(canvas, collar, plume_lo, edge_w, a, false)

			var tier_pts := PackedVector2Array([
				center + Vector2(-s * 0.48, s * 0.36),
				center + Vector2(-s * 0.24, s * 0.52),
				center + Vector2(0.0, s * 0.38),
				center + Vector2(s * 0.24, s * 0.52),
				center + Vector2(s * 0.48, s * 0.36),
			])
			canvas.draw_polyline(tier_pts, _col_a(OUTLINE_COLOR, a * 0.85), edge_w, true)

			var clasp := PackedVector2Array([
				center + Vector2(0.0, -s * 0.14),
				center + Vector2(s * 0.18, s * 0.04),
				center + Vector2(0.0, s * 0.22),
				center + Vector2(-s * 0.18, s * 0.04),
			])
			_draw_poly_tabletop(canvas, clasp, belt_gold, edge_w, a, false)

		ItemData.SlotType.OFFHAND:
			# Sculpted Feathered Wing Shield (Skrzydło)
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var wing_hi: Color = _col_a(Color(0.894, 0.855, 0.761, 1.0), a)
			var wing_lo: Color = _col_a(Color(0.678, 0.631, 0.533, 1.0), a)
			var trim_gold: Color = _col_a(Color(0.878, 0.659, 0.227, 1.0), a)
			var covert_col: Color = _col_a(Color(0.514, 0.388, 0.251, 1.0), a)

			var wing_body := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.54, -s * 0.82),
				Vector2(s * 0.20, -s * 0.88),
				Vector2(s * 0.68, -s * 0.46),
				Vector2(s * 0.56, s * 0.02),
				Vector2(s * 0.26, s * 0.34),
				Vector2(s * 0.02, s * 0.62),
				Vector2(-s * 0.22, s * 0.86),
				Vector2(-s * 0.58, s * 0.46),
				Vector2(-s * 0.64, -s * 0.18),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, wing_body, wing_hi, edge_w, a)

			var wing_shade := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.22, s * 0.86),
				Vector2(s * 0.02, s * 0.62),
				Vector2(s * 0.26, s * 0.34),
				Vector2(s * 0.56, s * 0.02),
				Vector2(s * 0.08, s * 0.06),
				Vector2(-s * 0.36, s * 0.36),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, wing_shade, wing_lo, edge_w, a)

			var shoulder := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.58, -s * 0.80),
				Vector2(s * 0.20, -s * 0.88),
				Vector2(s * 0.68, -s * 0.46),
				Vector2(s * 0.28, -s * 0.32),
				Vector2(-s * 0.42, -s * 0.40),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, shoulder, covert_col, edge_w, a)

			var boss := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.12, -s * 0.72),
				Vector2(s * 0.14, -s * 0.56),
				Vector2(-s * 0.08, -s * 0.40),
				Vector2(-s * 0.32, -s * 0.56),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, boss, trim_gold, edge_w, a, false)

			# Feather barb lines
			var barb_col := _col_a(OUTLINE_COLOR, a * 0.65)
			for i in 3:
				var fy: float = (-0.18 + float(i) * 0.24) * s
				canvas.draw_line(
					_xform_pt(Vector2(-s * 0.44, fy), center, rot_rad),
					_xform_pt(Vector2(s * 0.36 - float(i) * s * 0.14, fy + s * 0.10), center, rot_rad),
					barb_col,
					1.1
				)

		ItemData.SlotType.BOOTS:
			# Golden-orange Chicken Feet (Kurze Łapki)
			var rot_rad: float = PI * 0.5 if odd_rot else 0.0
			var foot_hi: Color = _col_a(Color(0.910, 0.569, 0.173, 1.0), a)
			var foot_lo: Color = _col_a(Color(0.714, 0.388, 0.094, 1.0), a)
			var claw_col: Color = _col_a(Color(0.910, 0.886, 0.824, 1.0), a)

			var leg := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.18, -s * 0.84),
				Vector2(s * 0.18, -s * 0.84),
				Vector2(s * 0.20, -s * 0.14),
				Vector2(-s * 0.20, -s * 0.14),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, leg, foot_lo, edge_w, a)

			var toe_l := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.14, -s * 0.20),
				Vector2(-s * 0.72, s * 0.46),
				Vector2(-s * 0.52, s * 0.60),
				Vector2(-s * 0.04, s * 0.04),
			]), center, rot_rad)
			var toe_r := _xform_pts(PackedVector2Array([
				Vector2(s * 0.14, -s * 0.20),
				Vector2(s * 0.72, s * 0.46),
				Vector2(s * 0.52, s * 0.60),
				Vector2(s * 0.04, s * 0.04),
			]), center, rot_rad)
			var toe_c := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.14, -s * 0.20),
				Vector2(s * 0.14, -s * 0.20),
				Vector2(s * 0.12, s * 0.72),
				Vector2(-s * 0.12, s * 0.72),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, toe_l, foot_hi, edge_w, a)
			_draw_poly_tabletop(canvas, toe_r, foot_lo, edge_w, a)
			_draw_poly_tabletop(canvas, toe_c, foot_hi, edge_w, a)

			# Sharp claws on the 3 toes
			var claw_l := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.72, s * 0.46),
				Vector2(-s * 0.88, s * 0.68),
				Vector2(-s * 0.52, s * 0.60),
			]), center, rot_rad)
			var claw_r := _xform_pts(PackedVector2Array([
				Vector2(s * 0.72, s * 0.46),
				Vector2(s * 0.88, s * 0.68),
				Vector2(s * 0.52, s * 0.60),
			]), center, rot_rad)
			var claw_c := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.10, s * 0.70),
				Vector2(0.0, s * 0.94),
				Vector2(s * 0.10, s * 0.70),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, claw_l, claw_col, edge_w, a, false)
			_draw_poly_tabletop(canvas, claw_r, claw_col, edge_w, a, false)
			_draw_poly_tabletop(canvas, claw_c, claw_col, edge_w, a, false)

		ItemData.SlotType.CARROT:
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var orange_hi: Color = _col_a(Color(0.769, 0.325, 0.094, 1.0), a) # #C45318 Deep terracotta carrot
			var orange_lo: Color = _col_a(Color(0.580, 0.220, 0.059, 1.0), a)
			var leaf_hi: Color = _col_a(Color(0.133, 0.400, 0.212, 1.0), a)   # #226636 Pine green
			var leaf_lo: Color = _col_a(Color(0.090, 0.282, 0.149, 1.0), a)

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
			# Wiggling pink-coral Earthworm (Dżdżownica) with segments
			var rot_rad: float = PI * 0.5 if odd_rot else 0.0
			var worm_hi: Color = _col_a(Color(0.878, 0.482, 0.455, 1.0), a)
			var worm_lo: Color = _col_a(Color(0.714, 0.322, 0.310, 1.0), a)
			var band_col: Color = _col_a(Color(0.929, 0.635, 0.576, 1.0), a)

			var body := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.80, s * 0.26),
				Vector2(-s * 0.56, -s * 0.26),
				Vector2(-s * 0.10, -s * 0.44),
				Vector2(s * 0.26, -s * 0.04),
				Vector2(s * 0.56, s * 0.12),
				Vector2(s * 0.82, -s * 0.16),
				Vector2(s * 0.86, s * 0.10),
				Vector2(s * 0.54, s * 0.40),
				Vector2(s * 0.12, s * 0.24),
				Vector2(-s * 0.18, -s * 0.12),
				Vector2(-s * 0.46, s * 0.06),
				Vector2(-s * 0.66, s * 0.46),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, body, worm_hi, edge_w, a)

			var clitellum := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.24, -s * 0.40),
				Vector2(s * 0.04, -s * 0.28),
				Vector2(-s * 0.04, s * 0.02),
				Vector2(-s * 0.28, -s * 0.12),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, clitellum, band_col, edge_w, a, false)

			var seg_col := _col_a(worm_lo.darkened(0.35), a * 0.85)
			for seg in [
				[Vector2(-s * 0.62, s * 0.12), Vector2(-s * 0.48, s * 0.28)],
				[Vector2(-s * 0.42, -s * 0.30), Vector2(-s * 0.32, -s * 0.06)],
				[Vector2(s * 0.18, -s * 0.08), Vector2(s * 0.10, s * 0.20)],
				[Vector2(s * 0.44, s * 0.08), Vector2(s * 0.44, s * 0.34)],
			]:
				canvas.draw_line(_xform_pt(seg[0], center, rot_rad), _xform_pt(seg[1], center, rot_rad), seg_col, 1.1)

			var eye_p := _xform_pt(Vector2(s * 0.72, -s * 0.04), center, rot_rad)
			canvas.draw_circle(eye_p, maxf(1.5, s * 0.07), _col_a(OUTLINE_COLOR, a))

		ItemData.SlotType.WHETSTONE:
			# Smooth speckled Grit Pebble (Kamyk) with shine glint
			var pebble_hi: Color = _col_a(Color(0.557, 0.588, 0.549, 1.0), a)
			var pebble_lo: Color = _col_a(Color(0.365, 0.400, 0.369, 1.0), a)
			var speck_dark: Color = _col_a(Color(0.220, 0.251, 0.231, 0.82), a)
			var speck_light: Color = _col_a(Color(0.847, 0.824, 0.753, 0.80), a)

			var rock := PackedVector2Array([
				center + Vector2(-s * 0.78, s * 0.12),
				center + Vector2(-s * 0.54, -s * 0.46),
				center + Vector2(s * 0.10, -s * 0.60),
				center + Vector2(s * 0.68, -s * 0.26),
				center + Vector2(s * 0.78, s * 0.24),
				center + Vector2(s * 0.24, s * 0.62),
				center + Vector2(-s * 0.44, s * 0.56),
			])
			var rock_shade := PackedVector2Array([
				center + Vector2(-s * 0.44, s * 0.56),
				center + Vector2(s * 0.08, s * 0.12),
				center + Vector2(s * 0.78, s * 0.24),
				center + Vector2(s * 0.24, s * 0.62),
			])
			_draw_poly_tabletop(canvas, rock, pebble_hi, edge_w, a)
			_draw_poly_tabletop(canvas, rock_shade, pebble_lo, edge_w, a, false)

			canvas.draw_circle(center + Vector2(-s * 0.22, -s * 0.14), maxf(1.5, s * 0.07), speck_dark)
			canvas.draw_circle(center + Vector2(s * 0.26, -s * 0.18), maxf(1.3, s * 0.06), speck_light)
			canvas.draw_circle(center + Vector2(s * 0.06, s * 0.26), maxf(1.6, s * 0.08), speck_dark)
			canvas.draw_circle(center + Vector2(-s * 0.36, s * 0.22), maxf(1.2, s * 0.05), speck_light)
			canvas.draw_arc(center + Vector2(-s * 0.12, -s * 0.18), s * 0.32, PI * 1.08, PI * 1.48, 8, paper_hi, 1.6)

		ItemData.SlotType.BUCKLER:
			# Woven golden-straw Bird Nest (Gniazdo)
			var straw_hi: Color = _col_a(Color(0.831, 0.647, 0.286, 1.0), a)
			var straw_lo: Color = _col_a(Color(0.561, 0.412, 0.145, 1.0), a)
			var hollow_col: Color = _col_a(Color(0.278, 0.200, 0.082, 1.0), a)
			var egg_col: Color = _col_a(Color(0.910, 0.886, 0.824, 1.0), a)
			var ink_edge: Color = _col_a(OUTLINE_COLOR, a * 0.94)

			if a > 0.28:
				canvas.draw_circle(center + DROP_SHADOW_OFFSET, s * 0.82, Color(0.173, 0.118, 0.086, a * 0.22))
			canvas.draw_circle(center, s * 0.80, straw_hi)
			canvas.draw_arc(center, s * 0.80, 0.0, TAU, 28, ink_edge, edge_w)
			canvas.draw_arc(center, s * 0.66, 0.1, PI - 0.1, 18, straw_lo, s * 0.22)
			canvas.draw_circle(center, s * 0.44, hollow_col)
			canvas.draw_arc(center, s * 0.44, 0.0, TAU, 22, ink_edge, edge_w)

			# Woven straw texture strokes around the rim
			var weave_col := _col_a(straw_lo.darkened(0.35), a * 0.85)
			for ang_deg in [20, 75, 130, 185, 240, 295, 345]:
				var ang: float = deg_to_rad(float(ang_deg))
				var p0 := center + Vector2(cos(ang), sin(ang)) * s * 0.50
				var p1 := center + Vector2(cos(ang + 0.35), sin(ang + 0.35)) * s * 0.74
				canvas.draw_line(p0, p1, weave_col, 1.2)

			# Cozy tiny eggs inside nest
			canvas.draw_circle(center + Vector2(-s * 0.14, s * 0.04), s * 0.16, egg_col)
			canvas.draw_arc(center + Vector2(-s * 0.14, s * 0.04), s * 0.16, 0.0, TAU, 14, ink_edge, 1.0)
			canvas.draw_circle(center + Vector2(s * 0.14, -s * 0.04), s * 0.15, egg_col)
			canvas.draw_arc(center + Vector2(s * 0.14, -s * 0.04), s * 0.15, 0.0, TAU, 14, ink_edge, 1.0)

		ItemData.SlotType.DAGGER:
			# Spotted cream-gold Battle Egg (Bojowe Jajko) with battle crack/glow
			var rot_rad: float = -PI * 0.5 if odd_rot else 0.0
			var egg_hi: Color = _col_a(Color(0.929, 0.882, 0.745, 1.0), a)
			var egg_lo: Color = _col_a(Color(0.769, 0.675, 0.478, 1.0), a)
			var spot_col: Color = _col_a(Color(0.651, 0.459, 0.141, 0.88), a)
			var crack_glow: Color = _col_a(Color(0.878, 0.659, 0.227, 1.0), a)

			var egg_l := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.88),
				Vector2(-s * 0.42, -s * 0.46),
				Vector2(-s * 0.62, s * 0.16),
				Vector2(-s * 0.44, s * 0.68),
				Vector2(0.0, s * 0.86),
			]), center, rot_rad)
			var egg_r := _xform_pts(PackedVector2Array([
				Vector2(0.0, -s * 0.88),
				Vector2(s * 0.42, -s * 0.46),
				Vector2(s * 0.62, s * 0.16),
				Vector2(s * 0.44, s * 0.68),
				Vector2(0.0, s * 0.86),
			]), center, rot_rad)
			_draw_poly_tabletop(canvas, egg_l, egg_hi, edge_w, a)
			_draw_poly_tabletop(canvas, egg_r, egg_lo, edge_w, a)

			canvas.draw_circle(_xform_pt(Vector2(-s * 0.24, -s * 0.24), center, rot_rad), maxf(1.8, s * 0.10), spot_col)
			canvas.draw_circle(_xform_pt(Vector2(s * 0.26, s * 0.24), center, rot_rad), maxf(2.0, s * 0.11), spot_col)
			canvas.draw_circle(_xform_pt(Vector2(-s * 0.18, s * 0.42), center, rot_rad), maxf(1.5, s * 0.08), spot_col)

			var crack := _xform_pts(PackedVector2Array([
				Vector2(-s * 0.34, -s * 0.06),
				Vector2(-s * 0.08, s * 0.08),
				Vector2(s * 0.06, -s * 0.10),
				Vector2(s * 0.34, s * 0.06),
			]), center, rot_rad)
			canvas.draw_polyline(crack, crack_glow, maxf(2.2, edge_w * 1.4), true)
			canvas.draw_polyline(crack, _col_a(OUTLINE_COLOR, a * 0.75), 1.0, true)

		ItemData.SlotType.HERB:
			# Golden Wheat / Corn Kernel Bundle (Złote Ziarno)
			var wheat_hi: Color = _col_a(Color(0.910, 0.722, 0.243, 1.0), a)
			var wheat_lo: Color = _col_a(Color(0.714, 0.510, 0.133, 1.0), a)
			var tie_col: Color = _col_a(Color(0.831, 0.243, 0.259, 1.0), a)

			var ear_l := PackedVector2Array([
				center + Vector2(-s * 0.14, s * 0.42),
				center + Vector2(-s * 0.74, -s * 0.20),
				center + Vector2(-s * 0.62, -s * 0.64),
				center + Vector2(-s * 0.30, -s * 0.42),
				center + Vector2(-s * 0.06, s * 0.16),
			])
			var ear_r := PackedVector2Array([
				center + Vector2(s * 0.14, s * 0.42),
				center + Vector2(s * 0.74, -s * 0.20),
				center + Vector2(s * 0.62, -s * 0.64),
				center + Vector2(s * 0.30, -s * 0.42),
				center + Vector2(s * 0.06, s * 0.16),
			])
			var ear_c := PackedVector2Array([
				center + Vector2(0.0, s * 0.54),
				center + Vector2(-s * 0.24, -s * 0.22),
				center + Vector2(0.0, -s * 0.88),
				center + Vector2(s * 0.24, -s * 0.22),
			])
			_draw_poly_tabletop(canvas, ear_l, wheat_lo, edge_w, a)
			_draw_poly_tabletop(canvas, ear_r, wheat_lo, edge_w, a)
			_draw_poly_tabletop(canvas, ear_c, wheat_hi, edge_w, a)

			# Wispy wheat awns
			var awn_col := _col_a(wheat_hi, a * 0.9)
			canvas.draw_line(center + Vector2(0.0, -s * 0.86), center + Vector2(0.0, -s * 0.98), awn_col, 1.2)
			canvas.draw_line(center + Vector2(-s * 0.62, -s * 0.64), center + Vector2(-s * 0.76, -s * 0.82), awn_col, 1.1)
			canvas.draw_line(center + Vector2(s * 0.62, -s * 0.64), center + Vector2(s * 0.76, -s * 0.82), awn_col, 1.1)

			var ribbon := PackedVector2Array([
				center + Vector2(-s * 0.24, s * 0.34),
				center + Vector2(s * 0.24, s * 0.34),
				center + Vector2(s * 0.20, s * 0.58),
				center + Vector2(-s * 0.20, s * 0.58),
			])
			_draw_poly_tabletop(canvas, ribbon, tie_col, edge_w, a, false)

		ItemData.SlotType.FLINT:
			# Fiery crimson Chili Pepper (Ostra Papryczka) with green stem & flame spark
			var chili_hi: Color = _col_a(Color(0.831, 0.243, 0.259, 1.0), a)
			var chili_lo: Color = _col_a(Color(0.580, 0.133, 0.149, 1.0), a)
			var stem_col: Color = _col_a(Color(0.227, 0.549, 0.278, 1.0), a)
			var flame_out: Color = _col_a(Color(0.878, 0.659, 0.227, 1.0), a)

			var pod := PackedVector2Array([
				center + Vector2(-s * 0.44, -s * 0.44),
				center + Vector2(-s * 0.08, -s * 0.48),
				center + Vector2(s * 0.28, -s * 0.06),
				center + Vector2(s * 0.62, s * 0.52),
				center + Vector2(s * 0.78, s * 0.80),
				center + Vector2(s * 0.34, s * 0.70),
				center + Vector2(-s * 0.18, s * 0.34),
				center + Vector2(-s * 0.46, -s * 0.10),
			])
			var pod_shade := PackedVector2Array([
				center + Vector2(-s * 0.08, -s * 0.48),
				center + Vector2(s * 0.28, -s * 0.06),
				center + Vector2(s * 0.62, s * 0.52),
				center + Vector2(s * 0.78, s * 0.80),
				center + Vector2(s * 0.22, s * 0.28),
				center + Vector2(-s * 0.16, -s * 0.18),
			])
			_draw_poly_tabletop(canvas, pod, chili_hi, edge_w, a)
			_draw_poly_tabletop(canvas, pod_shade, chili_lo, edge_w, a)

			var stem := PackedVector2Array([
				center + Vector2(-s * 0.54, -s * 0.38),
				center + Vector2(-s * 0.58, -s * 0.74),
				center + Vector2(-s * 0.36, -s * 0.82),
				center + Vector2(-s * 0.28, -s * 0.56),
				center + Vector2(-s * 0.04, -s * 0.48),
			])
			_draw_poly_tabletop(canvas, stem, stem_col, edge_w, a, false)

			# Flame spark near tip
			var sp := center + Vector2(s * 0.56, -s * 0.48)
			var spark := PackedVector2Array([
				sp + Vector2(0.0, -s * 0.32),
				sp + Vector2(s * 0.22, s * 0.06),
				sp + Vector2(0.0, s * 0.24),
				sp + Vector2(-s * 0.22, s * 0.06),
			])
			_draw_poly_tabletop(canvas, spark, flame_out, edge_w, a, false)
			canvas.draw_line(center + Vector2(-s * 0.28, -s * 0.18), center + Vector2(-s * 0.02, s * 0.20), paper_hi, 1.3)

		ItemData.SlotType.RING:
			# Brass Golden Barnyard Bell (Złoty Dzwonek) with clapper
			var bell_hi: Color = _col_a(Color(0.878, 0.659, 0.227, 1.0), a)
			var bell_lo: Color = _col_a(Color(0.651, 0.459, 0.102, 1.0), a)
			var clapper_col: Color = _col_a(Color(0.498, 0.333, 0.071, 1.0), a)
			var dark_mouth: Color = _col_a(Color(0.075, 0.098, 0.086, 1.0), a)
			var ink_edge: Color = _col_a(OUTLINE_COLOR, a * 0.94)

			# Top ring loop
			canvas.draw_arc(center + Vector2(0.0, -s * 0.72), s * 0.16, 0.0, TAU, 16, ink_edge, edge_w + 1.8)
			canvas.draw_arc(center + Vector2(0.0, -s * 0.72), s * 0.16, 0.0, TAU, 16, bell_hi, 1.8)

			# Clapper ball
			canvas.draw_circle(center + Vector2(0.0, s * 0.72), s * 0.18, clapper_col)
			canvas.draw_arc(center + Vector2(0.0, s * 0.72), s * 0.18, 0.0, TAU, 16, ink_edge, edge_w)

			# Bell body
			var bell_l := PackedVector2Array([
				center + Vector2(0.0, -s * 0.60),
				center + Vector2(-s * 0.42, -s * 0.42),
				center + Vector2(-s * 0.56, s * 0.22),
				center + Vector2(-s * 0.76, s * 0.52),
				center + Vector2(0.0, s * 0.58),
			])
			var bell_r := PackedVector2Array([
				center + Vector2(0.0, -s * 0.60),
				center + Vector2(s * 0.42, -s * 0.42),
				center + Vector2(s * 0.56, s * 0.22),
				center + Vector2(s * 0.76, s * 0.52),
				center + Vector2(0.0, s * 0.58),
			])
			_draw_poly_tabletop(canvas, bell_l, bell_hi, edge_w, a)
			_draw_poly_tabletop(canvas, bell_r, bell_lo, edge_w, a)

			var mouth := PackedVector2Array([
				center + Vector2(-s * 0.58, s * 0.52),
				center + Vector2(s * 0.58, s * 0.52),
				center + Vector2(s * 0.36, s * 0.64),
				center + Vector2(-s * 0.36, s * 0.64),
			])
			_draw_poly_tabletop(canvas, mouth, dark_mouth, edge_w, a, false)
			canvas.draw_line(center + Vector2(-s * 0.28, -s * 0.28), center + Vector2(-s * 0.44, s * 0.24), paper_hi, 1.4)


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
	fill_col := Color(0.56, 0.62, 0.70, 0.92),
	border_col := OUTLINE_COLOR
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
