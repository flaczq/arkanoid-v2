class_name Brick
extends Node2D

enum BrickType { NORMAL, ARMORED, TREASURE, EXPLOSIVE, BUMPER }

const EDGE_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16 chunky cartoon ink outline
const BUSH_GREEN: Color = Color(0.282, 0.620, 0.267, 1.0)
const BUSH_SUNNY: Color = Color(0.392, 0.737, 0.337, 1.0)
const STUMP_BARK: Color = Color(0.561, 0.369, 0.220, 1.0)
const STUMP_TOP: Color = Color(0.780, 0.604, 0.400, 1.0)
const BERRY_RED: Color = Color(0.898, 0.224, 0.208, 1.0)
const DAISY_YELLOW: Color = Color(0.980, 0.816, 0.173, 1.0)
const MOSS_DARK: Color = Color(0.14, 0.24, 0.16, 1.0)
const MOSS_LIGHT: Color = Color(0.19, 0.31, 0.21, 1.0)
const BARK_DARK: Color = Color(0.24, 0.17, 0.12, 1.0)

var size: Vector2 = Vector2(72.0, 72.0)
var max_hp: float = 4.0
var hp: float = 4.0
var brick_type: BrickType = BrickType.NORMAL
var base_color: Color = Color(0.26, 0.30, 0.38, 1.0)
var score_value: int = 120
var is_marked: bool = false
var guaranteed_drop: ItemData = null

var _mark_timer: float = 0.0
var _flash_timer: float = 0.0
var _shake_offset: Vector2 = Vector2.ZERO
var _shimmer_t: float = 0.0
var _sprite: Sprite2D = null
var _has_custom_texture: bool = false
var _has_dedicated_type_texture: bool = false


func _ready() -> void:
	light_mask = 2
	_setup_sprite()


func _setup_sprite() -> void:
	_sprite = Sprite2D.new()
	_sprite.light_mask = 2
	_sprite.texture = _create_brick_diffuse_texture(64, 32)
	_update_sprite_visual()
	add_child(_sprite)


func set_prototype_texture(diffuse: Texture2D, filter_mode: int = CanvasItem.TEXTURE_FILTER_PARENT_NODE, is_dedicated_type_tex: bool = false) -> void:
	if _sprite == null:
		return
	if diffuse == null:
		_has_custom_texture = false
		_has_dedicated_type_texture = false
		_sprite.texture = _create_brick_diffuse_texture(64, 32)
	else:
		_has_custom_texture = true
		_has_dedicated_type_texture = is_dedicated_type_tex
		_sprite.texture = diffuse
	_sprite.texture_filter = filter_mode as CanvasItem.TextureFilter
	_update_sprite_visual()
	queue_redraw()


func _create_brick_diffuse_texture(w: int, h: int) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var top_bevel: float = 1.08 if y < 4 else (0.78 if y >= h - 5 else 1.0)
			var side_bevel: float = 0.92 if (x < 3 or x >= w - 3) else 1.0
			var v: float = clampf(top_bevel * side_bevel, 0.72, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)


func _get_brick_fill_color() -> Color:
	if _flash_timer > 0.0:
		return Color(0.95, 0.91, 0.83, 1.0)
	match brick_type:
		BrickType.NORMAL:
			return Color(0.86, 0.64, 0.36, 1.0)
		BrickType.ARMORED:
			return Color(0.56, 0.68, 0.78, 1.0)
		BrickType.TREASURE:
			return Color(0.95, 0.76, 0.24, 1.0)
		BrickType.EXPLOSIVE:
			return Color(0.92, 0.34, 0.32, 1.0)
		_:
			return base_color


func _update_sprite_visual() -> void:
	if _sprite == null:
		return
	if brick_type == BrickType.BUMPER or _sprite.texture == null:
		_sprite.visible = false
		return
	_sprite.visible = true
	var tex_w: float = maxf(float(_sprite.texture.get_width()), 1.0)
	var tex_h: float = maxf(float(_sprite.texture.get_height()), 1.0)
	_sprite.scale = Vector2(size.x / tex_w, size.y / tex_h)
	_sprite.position = _shake_offset
	if _has_custom_texture:
		if _has_dedicated_type_texture:
			_sprite.modulate = Color(1.0, 0.92, 0.85, 1.0) if _flash_timer > 0.0 else Color.WHITE
		elif _flash_timer > 0.0:
			_sprite.modulate = Color(1.0, 0.92, 0.85, 1.0)
		else:
			match brick_type:
				BrickType.EXPLOSIVE:
					_sprite.modulate = Color(1.0, 0.60, 0.50, 1.0)
				BrickType.TREASURE:
					_sprite.modulate = Color(1.0, 0.94, 0.62, 1.0)
				_:
					_sprite.modulate = Color.WHITE
	else:
		_sprite.modulate = _get_brick_fill_color()


func setup(p_size: Vector2, p_hp: float, p_type: BrickType, p_color: Color, p_score: int) -> void:
	size = p_size
	max_hp = maxf(1.0, round(p_hp))
	hp = max_hp
	brick_type = p_type
	base_color = p_color
	score_value = p_score
	_shimmer_t = randf() * TAU
	_update_sprite_visual()
	queue_redraw()


func get_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func apply_mark(duration: float = 5.5) -> void:
	if brick_type == BrickType.BUMPER:
		return
	is_marked = true
	_mark_timer = duration
	queue_redraw()


func take_damage(amount: float) -> bool:
	if brick_type == BrickType.BUMPER:
		_flash_timer = 0.09
		_shake_offset = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		queue_redraw()
		return false
	var final_dmg: float = amount
	if is_marked:
		final_dmg *= 1.5
		is_marked = false
		_mark_timer = 0.0
	hp -= final_dmg
	_flash_timer = 0.09
	_shake_offset = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
	queue_redraw()
	return hp <= 0.0


func _process(delta: float) -> void:
	var dirty: bool = false
	if is_marked:
		_mark_timer -= delta
		if _mark_timer <= 0.0:
			is_marked = false
		dirty = true
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		dirty = true
	if _shake_offset.length_squared() > 0.05:
		_shake_offset = _shake_offset.lerp(Vector2.ZERO, clampf(delta * 20.0, 0.0, 1.0))
		dirty = true
	if brick_type == BrickType.TREASURE or brick_type == BrickType.EXPLOSIVE:
		_shimmer_t += delta * 3.5
		dirty = true
	if dirty:
		_update_sprite_visual()
		queue_redraw()


func _draw() -> void:
	var hw: float = size.x * 0.5
	var hh: float = size.y * 0.5
	var rect := Rect2(-hw + _shake_offset.x, -hh + _shake_offset.y, size.x, size.y)
	var c: Vector2 = rect.get_center()

	if brick_type == BrickType.BUMPER:
		_draw_woodland_scenery(rect, c)
		return

	var face_h: float = 10.0
	var top_rect := Rect2(rect.position.x, rect.position.y, rect.size.x, maxf(10.0, rect.size.y - face_h))
	var face_rect := Rect2(rect.position.x, top_rect.end.y, rect.size.x, face_h)

	# Soft drop shadow underneath
	var sh_col: Color = Color(0.173, 0.118, 0.086, 0.16) if _has_custom_texture else Color(0.02, 0.03, 0.025, 0.42)
	draw_rect(Rect2(rect.position.x + 2.5, rect.position.y + 4.0, rect.size.x, rect.size.y), sh_col, true)

	var fill_col: Color = _get_brick_fill_color()
	if _flash_timer > 0.0:
		fill_col = Color(0.98, 0.95, 0.88, 1.0)

	var top_col: Color = fill_col.lightened(0.10)
	var face_col: Color = fill_col.darkened(0.24)

	if _sprite == null or not _sprite.visible:
		draw_rect(top_rect, top_col, true)
		draw_rect(face_rect, face_col, true)
		draw_line(Vector2(top_rect.position.x + 1.0, top_rect.end.y), Vector2(top_rect.end.x - 1.0, top_rect.end.y), EDGE_COLOR, 1.5)

	if not _has_custom_texture:
		# Dark woodgrain / diagonal hatching strokes across face
		var sepia_col := Color(0.045, 0.062, 0.052, 0.48)
		var hx: float = 8.0
		while hx < top_rect.size.x - 2.0:
			var p1 := Vector2(top_rect.position.x + hx, top_rect.position.y + 4.0)
			var p2 := Vector2(top_rect.position.x + hx - 7.0, top_rect.end.y - 4.0)
			if p2.x >= top_rect.position.x + 2.0:
				draw_line(p1, p2, sepia_col, 1.3)
			hx += 10.0

	var tc: Vector2 = top_rect.get_center()
	if brick_type == BrickType.NORMAL and not _has_custom_texture:
		# Dark bark crate with mossy corner tufts
		var grain_col := Color(0.045, 0.062, 0.052, 0.48)
		draw_line(Vector2(top_rect.position.x + 8.0, tc.y - 9.0), Vector2(top_rect.end.x - 10.0, tc.y - 7.0), grain_col, 1.2)
		draw_line(Vector2(top_rect.position.x + 10.0, tc.y + 8.0), Vector2(top_rect.end.x - 8.0, tc.y + 10.0), grain_col, 1.2)
		var band_col := Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, 0.72)
		draw_rect(Rect2(top_rect.position.x + 6.0, top_rect.position.y + 6.0, top_rect.size.x - 12.0, top_rect.size.y - 12.0), band_col, false, 1.5)
		draw_line(top_rect.position + Vector2(7.0, 7.0), top_rect.end - Vector2(7.0, 7.0), band_col, 1.8)
		draw_circle(top_rect.position + Vector2(9.0, 9.0), 4.5, MOSS_DARK)
		draw_circle(top_rect.end - Vector2(9.0, 9.0), 4.0, MOSS_LIGHT)
	elif brick_type == BrickType.ARMORED and not _has_dedicated_type_texture:
		# Sketched iron corner straps + rivets
		var strap_col := Color(0.11, 0.14, 0.13, 0.94)
		var sw: float = 12.0
		draw_rect(Rect2(rect.position.x, rect.position.y, sw, 5.5), strap_col, true)
		draw_rect(Rect2(rect.position.x, rect.position.y, 5.5, sw), strap_col, true)
		draw_rect(Rect2(rect.end.x - sw, rect.position.y, sw, 5.5), strap_col, true)
		draw_rect(Rect2(rect.end.x - 5.5, rect.position.y, 5.5, sw), strap_col, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - 5.5, sw, 5.5), strap_col, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - sw, 5.5, sw), strap_col, true)
		draw_rect(Rect2(rect.end.x - sw, rect.end.y - 5.5, sw, 5.5), strap_col, true)
		draw_rect(Rect2(rect.end.x - 5.5, rect.end.y - sw, 5.5, sw), strap_col, true)
		draw_circle(rect.position + Vector2(7.5, 7.5), 2.0, EDGE_COLOR)
		draw_circle(rect.position + Vector2(rect.size.x - 7.5, 7.5), 2.0, EDGE_COLOR)
		draw_circle(rect.position + Vector2(7.5, rect.size.y - 7.5), 2.0, EDGE_COLOR)
		draw_circle(rect.position + Vector2(rect.size.x - 7.5, rect.size.y - 7.5), 2.0, EDGE_COLOR)
	elif brick_type == BrickType.TREASURE and not _has_dedicated_type_texture:
		# Burnished bronze-gold treasure chest with glowing #E8BE54 clasp & gem
		var pulse: float = 0.78 + 0.22 * sin(_shimmer_t)
		draw_rect(Rect2(top_rect.position.x + 2.0, tc.y - 3.0, top_rect.size.x - 4.0, 6.0), Color(0.910, 0.745, 0.329, 0.95), true)
		draw_rect(Rect2(tc.x - 11.0, tc.y - 11.0, 22.0, 22.0), Color(0.11, 0.14, 0.13, 0.96), true)
		draw_rect(Rect2(tc.x - 11.0, tc.y - 11.0, 22.0, 22.0), EDGE_COLOR, false, 1.6)
		draw_circle(tc, 13.0, Color(0.910, 0.745, 0.329, 0.24 * pulse))
		draw_colored_polygon(PackedVector2Array([
			tc + Vector2(0.0, -8.0), tc + Vector2(8.0, 0.0),
			tc + Vector2(0.0, 8.0), tc + Vector2(-8.0, 0.0),
		]), Color(0.910, 0.745, 0.329, pulse))
		draw_circle(tc, 2.8, Color(1.0, 0.96, 0.84, pulse))
	elif brick_type == BrickType.EXPLOSIVE and not _has_dedicated_type_texture:
		var epulse: float = 0.75 + 0.25 * sin(_shimmer_t * 1.4)
		draw_circle(tc, 12.5, Color(1.0, 0.420, 0.208, 0.36 * epulse))
		draw_colored_polygon(PackedVector2Array([
			tc + Vector2(0.0, -8.5), tc + Vector2(8.5, 0.0),
			tc + Vector2(0.0, 8.5), tc + Vector2(-8.5, 0.0),
		]), Color(1.0, 0.420, 0.208, 0.98)) # #FF6B35 bright core
		draw_circle(tc, 3.0, Color(1.0, 0.90, 0.72, epulse))

	var dmg_ratio: float = 1.0 - clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	if dmg_ratio > 0.15:
		draw_polyline(PackedVector2Array([
			tc + Vector2(-9.0, -top_rect.size.y * 0.45),
			tc + Vector2(-2.5, -1.0),
			tc + Vector2(3.5, 3.5),
			tc + Vector2(8.0, top_rect.size.y * 0.45),
		]), EDGE_COLOR, 1.5, true)
	if dmg_ratio > 0.50:
		draw_polyline(PackedVector2Array([
			tc + Vector2(10.0, -top_rect.size.y * 0.42),
			tc + Vector2(3.0, -1.0),
			tc + Vector2(-8.0, 5.0),
		]), EDGE_COLOR, 1.5, true)

	if is_marked:
		draw_rect(rect.grow(2.5), Color(0.878, 0.659, 0.227, 0.85), false, 1.8)

	# Clean ink outline only when using procedural fallback (crayon sprites keep free strokes outside outline!)
	if not _has_custom_texture:
		draw_rect(rect, EDGE_COLOR, false, 1.9)
		draw_rect(Rect2(rect.position + Vector2(0.9, -0.7), rect.size), Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, 0.50), false, 1.1)

	# Small HP counter in corner for multi-HP bricks
	if max_hp > 1.0 and hp > 0.0:
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var hp_str: String = str(int(ceil(hp)))
			var badge_pos := Vector2(rect.end.x - 13.0, rect.position.y + 14.0)
			draw_circle(badge_pos + Vector2(2.0, -4.0), 8.5, Color(0.173, 0.118, 0.086, 0.80))
			draw_string(font, badge_pos + Vector2(-4.0, 0.0), hp_str, HORIZONTAL_ALIGNMENT_CENTER, 12.0, 11, Color(1.0, 0.97, 0.86, 1.0))


func _draw_woodland_scenery(rect: Rect2, c: Vector2) -> void:
	var r: float = minf(rect.size.x, rect.size.y) * 0.44
	var flash: bool = _flash_timer > 0.0
	var flash_col := Color(0.992, 0.969, 0.914, 1.0)

	# Soft grass shadow
	draw_circle(c + Vector2(3.0, 5.5), r + 3.5, Color(0.173, 0.118, 0.086, 0.22))

	# Fluffy layered sunny-green cartoon bush cluster lobes
	var bush_col: Color = flash_col if flash else BUSH_GREEN
	var bush_hi: Color = flash_col if flash else BUSH_SUNNY
	var lobes: Array[Vector3] = [
		Vector3(-r * 0.52, r * 0.28, r * 0.46),
		Vector3(r * 0.54, r * 0.24, r * 0.44),
		Vector3(-r * 0.42, -r * 0.40, r * 0.43),
		Vector3(r * 0.44, -r * 0.36, r * 0.41),
		Vector3(0.0, r * 0.46, r * 0.46),
	]
	for lobe in lobes:
		var lp: Vector2 = c + Vector2(lobe.x, lobe.y)
		draw_circle(lp, lobe.z, bush_col)
		draw_arc(lp, lobe.z, 0.0, TAU, 18, EDGE_COLOR, 2.2)

	# Sunny-green upper bush puffs
	var puffs: Array[Vector3] = [
		Vector3(-r * 0.44, -r * 0.44, r * 0.27),
		Vector3(-r * 0.54, r * 0.20, r * 0.25),
		Vector3(r * 0.44, -r * 0.38, r * 0.23),
	]
	for puff in puffs:
		draw_circle(c + Vector2(puff.x, puff.y), puff.z, bush_hi)

	# Cute bright red berries on the left/bottom bush lobes
	var berries: Array[Vector2] = [
		c + Vector2(-r * 0.66, r * 0.22),
		c + Vector2(-r * 0.50, r * 0.40),
		c + Vector2(-r * 0.48, -r * 0.54),
	]
	for bp in berries:
		draw_circle(bp, 3.3, BERRY_RED)
		draw_arc(bp, 3.3, 0.0, TAU, 10, EDGE_COLOR, 1.3)
		draw_circle(bp + Vector2(-1.0, -1.0), 1.0, Color(0.992, 0.969, 0.914, 0.92))

	# Cheerful yellow daisies tucked into the bush
	var daisies: Array[Vector2] = [
		c + Vector2(r * 0.58, -r * 0.34),
		c + Vector2(-r * 0.12, r * 0.62),
	]
	for dp in daisies:
		for p_idx in 5:
			var ang: float = float(p_idx) * (TAU / 5.0)
			var petal_pos: Vector2 = dp + Vector2(cos(ang), sin(ang)) * 3.1
			draw_circle(petal_pos, 2.0, Color(0.992, 0.969, 0.914, 1.0))
		draw_circle(dp, 2.4, DAISY_YELLOW)
		draw_arc(dp, 2.4, 0.0, TAU, 10, EDGE_COLOR, 1.1)

	# Warm brown cartoon tree stump
	var stump_r: float = r * 0.64
	var bark_col: Color = flash_col if flash else STUMP_BARK
	var top_col: Color = flash_col if flash else STUMP_TOP
	draw_circle(c + Vector2(0.0, 3.5), stump_r, bark_col)
	draw_arc(c + Vector2(0.0, 3.5), stump_r, 0.0, TAU, 22, EDGE_COLOR, 2.2)
	draw_circle(c, stump_r * 0.90, top_col)
	draw_arc(c, stump_r * 0.90, 0.0, TAU, 22, EDGE_COLOR, 1.9)

	# Concentric tree rings & radial bark crack
	var ring_col := Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, 0.45)
	draw_arc(c, stump_r * 0.60, 0.2, TAU - 0.3, 16, ring_col, 1.3)
	draw_arc(c, stump_r * 0.30, 0.0, TAU, 12, ring_col, 1.3)
	draw_line(c, c + Vector2(stump_r * 0.76, stump_r * 0.30), EDGE_COLOR, 1.5)

	# Cheerful red-capped white-spotted mushrooms nestled by the stump
	var mush_positions: Array[Vector2] = [
		c + Vector2(r * 0.56, r * 0.36),
		c + Vector2(r * 0.36, r * 0.56),
	]
	for i in mush_positions.size():
		var mp: Vector2 = mush_positions[i]
		var mr: float = 5.0 if i == 0 else 3.8
		draw_line(mp + Vector2(0.0, 1.0), mp + Vector2(0.0, mr + 2.0), Color(0.992, 0.969, 0.914, 1.0), 2.6)
		draw_circle(mp, mr, BERRY_RED)
		draw_arc(mp, mr, 0.0, TAU, 12, EDGE_COLOR, 1.4)
		draw_circle(mp + Vector2(-mr * 0.32, -mr * 0.22), 1.2, Color(0.992, 0.969, 0.914, 0.96))
		draw_circle(mp + Vector2(mr * 0.28, -mr * 0.14), 0.95, Color(0.992, 0.969, 0.914, 0.94))
