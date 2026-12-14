class_name Brick
extends Node2D

enum BrickType { NORMAL, ARMORED, TREASURE, EXPLOSIVE, BUMPER }

const EDGE_COLOR: Color = Color(0.10, 0.11, 0.14, 0.85)

var size: Vector2 = Vector2(52.0, 52.0)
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


func setup(p_size: Vector2, p_hp: float, p_type: BrickType, p_color: Color, p_score: int) -> void:
	size = p_size
	max_hp = maxf(1.0, round(p_hp))
	hp = max_hp
	brick_type = p_type
	base_color = p_color
	score_value = p_score
	_shimmer_t = randf() * TAU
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
		queue_redraw()


func _draw() -> void:
	var hw: float = size.x * 0.5
	var hh: float = size.y * 0.5
	var rect := Rect2(-hw + _shake_offset.x, -hh + _shake_offset.y, size.x, size.y)
	var face_h: float = 7.0
	var top_rect := Rect2(rect.position.x, rect.position.y, rect.size.x, maxf(8.0, rect.size.y - face_h))
	var face_rect := Rect2(rect.position.x, top_rect.end.y, rect.size.x, face_h)

	# Warm tabletop cast shadow underneath
	draw_rect(Rect2(rect.position.x + 3.0, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0.03, 0.025, 0.02, 0.42), true)

	var fill_col: Color = base_color
	if _flash_timer > 0.0:
		fill_col = Color(0.96, 0.96, 1.0, 1.0)
	var top_col: Color = fill_col.lightened(0.12)
	var face_col: Color = fill_col.darkened(0.28)

	# 2.5D sculpted tabletop stone/crate: darker vertical front face + lighter beveled top
	draw_rect(top_rect, top_col, true)
	draw_rect(face_rect, face_col, true)
	draw_line(Vector2(top_rect.position.x + 1.0, top_rect.end.y), Vector2(top_rect.end.x - 1.0, top_rect.end.y), EDGE_COLOR, 1.2)
	draw_rect(Rect2(top_rect.position.x + 2.0, top_rect.position.y + 2.0, top_rect.size.x - 4.0, 3.5), Color(1.0, 0.94, 0.82, 0.18), true)

	var c: Vector2 = top_rect.get_center()
	if brick_type == BrickType.NORMAL:
		# Wood/iron crate bands & diagonal brace
		var band_col := fill_col.darkened(0.24)
		draw_rect(Rect2(top_rect.position.x + 4.0, top_rect.position.y + 4.0, top_rect.size.x - 8.0, top_rect.size.y - 8.0), band_col, false, 2.0)
		draw_line(top_rect.position + Vector2(5.0, 5.0), top_rect.end - Vector2(5.0, 5.0), Color(band_col.r, band_col.g, band_col.b, 0.65), 2.2)
		draw_circle(top_rect.position + Vector2(5.5, 5.5), 1.6, Color(0.76, 0.80, 0.88, 0.75))
		draw_circle(Vector2(top_rect.end.x - 5.5, top_rect.position.y + 5.5), 1.6, Color(0.76, 0.80, 0.88, 0.75))
		draw_circle(Vector2(top_rect.position.x + 5.5, top_rect.end.y - 5.5), 1.6, Color(0.76, 0.80, 0.88, 0.75))
		draw_circle(top_rect.end - Vector2(5.5, 5.5), 1.6, Color(0.76, 0.80, 0.88, 0.75))
	elif brick_type == BrickType.ARMORED:
		# Dark-iron corner straps + rivets
		var strap_col := Color(0.16, 0.19, 0.27, 0.96)
		var rivet_col := Color(0.84, 0.88, 0.96, 0.90)
		var sw: float = 9.0
		draw_rect(Rect2(rect.position.x, rect.position.y, sw, 4.5), strap_col, true)
		draw_rect(Rect2(rect.position.x, rect.position.y, 4.5, sw), strap_col, true)
		draw_rect(Rect2(rect.end.x - sw, rect.position.y, sw, 4.5), strap_col, true)
		draw_rect(Rect2(rect.end.x - 4.5, rect.position.y, 4.5, sw), strap_col, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - 4.5, sw, 4.5), strap_col, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - sw, 4.5, sw), strap_col, true)
		draw_rect(Rect2(rect.end.x - sw, rect.end.y - 4.5, sw, 4.5), strap_col, true)
		draw_rect(Rect2(rect.end.x - 4.5, rect.end.y - sw, 4.5, sw), strap_col, true)
		draw_circle(rect.position + Vector2(6.0, 6.0), 1.8, rivet_col)
		draw_circle(rect.position + Vector2(rect.size.x - 6.0, 6.0), 1.8, rivet_col)
		draw_circle(rect.position + Vector2(6.0, rect.size.y - 6.0), 1.8, rivet_col)
		draw_circle(rect.position + Vector2(rect.size.x - 6.0, rect.size.y - 6.0), 1.8, rivet_col)
	elif brick_type == BrickType.TREASURE:
		# Bright gilded Treasure chest with golden clasp & glowing gem
		var pulse: float = 0.76 + 0.24 * sin(_shimmer_t)
		var gold_band := Color(0.95, 0.76, 0.26, 0.95)
		draw_rect(Rect2(top_rect.position.x + 2.0, c.y - 2.5, top_rect.size.x - 4.0, 5.0), gold_band, true)
		draw_rect(Rect2(c.x - 10.0, c.y - 10.0, 20.0, 20.0), Color(0.10, 0.07, 0.04, 0.68), true)
		draw_rect(Rect2(c.x - 10.0, c.y - 10.0, 20.0, 20.0), Color(1.0, 0.84, 0.30, 0.80 * pulse), false, 1.5)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -7.0), c + Vector2(7.0, 0.0),
			c + Vector2(0.0, 7.0), c + Vector2(-7.0, 0.0),
		]), Color(1.0, 0.86, 0.34, pulse))
		draw_circle(c, 2.6, Color(1.0, 0.98, 0.86, pulse))
	elif brick_type == BrickType.EXPLOSIVE:
		var epulse: float = 0.75 + 0.25 * sin(_shimmer_t * 1.4)
		draw_circle(c, 8.5, Color(1.0, 0.45, 0.16, 0.32 * epulse))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -6.5), c + Vector2(6.5, 0.0),
			c + Vector2(0.0, 6.5), c + Vector2(-6.5, 0.0),
		]), Color(1.0, 0.58, 0.24, 0.96))
		draw_circle(c, 2.2, Color(1.0, 0.92, 0.65, 0.95))
	elif brick_type == BrickType.BUMPER:
		draw_circle(c, 8.5, Color(0.14, 0.17, 0.24, 0.95))
		draw_circle(c, 5.5, Color(0.82, 0.87, 0.95, 0.88))

	if brick_type != BrickType.BUMPER:
		var dmg_ratio: float = 1.0 - clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		if dmg_ratio > 0.15:
			draw_polyline(PackedVector2Array([
				c + Vector2(-9.0, -top_rect.size.y * 0.45),
				c + Vector2(-2.5, -1.0),
				c + Vector2(3.5, 3.5),
				c + Vector2(8.0, top_rect.size.y * 0.45),
			]), EDGE_COLOR, 1.2, true)
		if dmg_ratio > 0.50:
			draw_polyline(PackedVector2Array([
				c + Vector2(10.0, -top_rect.size.y * 0.42),
				c + Vector2(3.0, -1.0),
				c + Vector2(-8.0, 5.0),
			]), EDGE_COLOR, 1.2, true)

	if is_marked:
		draw_rect(rect.grow(2.0), Color(0.95, 0.79, 0.30, 0.65), false, 1.4)

	var border_col: Color = Color(0.72, 0.78, 0.88, 0.75) if brick_type == BrickType.BUMPER else EDGE_COLOR
	draw_rect(rect, border_col, false, 1.2)
