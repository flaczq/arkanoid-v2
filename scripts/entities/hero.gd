class_name Hero
extends Node2D

signal damaged(actual_dmg: int, current_hp: float, max_hp: float)
signal died
signal shield_changed(shield_hp: int)
signal aegis_blocked

const EDGE_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const SHIELD_AZURE: Color = Color(0.20, 0.40, 0.65, 1.0)

var bounds_left: float = 36.0
var bounds_right: float = 824.0
var bounds_top: float = 42.0
var bounds_bottom: float = 588.0

var paddle_width: float = 108.0
var paddle_height: float = 26.0
var move_speed: float = 340.0
var facing_dir: Vector2 = Vector2.UP

var max_hp: float = 14.0
var hp: float = 14.0
var shield_hp: int = 0
var has_aegis_shield: bool = false

var _invuln_timer: float = 0.0
var _flash_timer: float = 0.0
var _squash_t: float = 0.0
var _sprite: Sprite2D = null


func _ready() -> void:
	light_mask = 2
	scale = Vector2.ONE
	_sprite = Sprite2D.new()
	_sprite.light_mask = 2
	_sprite.visible = false
	add_child(_sprite)


func set_prototype_texture(
	diffuse: Texture2D,
	_normal: Texture2D = null,
	_specular: Texture2D = null,
	filter_mode: int = CanvasItem.TEXTURE_FILTER_LINEAR
) -> void:
	if _sprite == null:
		return
	if diffuse == null:
		_sprite.texture = null
		_sprite.material = null
		_sprite.visible = false
		queue_redraw()
		return
	_sprite.texture = diffuse
	_sprite.material = null
	_sprite.texture_filter = filter_mode as CanvasItem.TextureFilter
	_sprite.visible = true
	_update_sprite_visual()
	queue_redraw()


func _update_sprite_visual() -> void:
	if _sprite == null or not _sprite.visible or _sprite.texture == null:
		return
	var tex_w: float = maxf(float(_sprite.texture.get_width()), 1.0)
	var tex_h: float = maxf(float(_sprite.texture.get_height()), 1.0)
	var stretch_x: float = 1.0 + _squash_t * 0.14
	var stretch_y: float = 1.0 - _squash_t * 0.18
	# Keep generous fit for 6% crayon stroke margin without ugly distortion
	var target_w: float = paddle_width * 1.18 * stretch_x
	var target_h: float = paddle_height * 1.55 * stretch_y
	_sprite.scale = Vector2(target_w / tex_w, target_h / tex_h)
	_sprite.modulate = Color(1.0, 0.90, 0.82, 1.0) if _flash_timer > 0.0 else Color.WHITE


func apply_stats(stats: HeroStats) -> void:
	var old_max: float = max_hp
	max_hp = stats.max_hp
	if max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	else:
		hp = minf(hp, max_hp)
	paddle_width = stats.paddle_width
	move_speed = stats.get_paddle_speed_px()
	_update_sprite_visual()
	queue_redraw()


func reset_full(stats: HeroStats) -> void:
	apply_stats(stats)
	hp = max_hp
	shield_hp = stats.shield_per_loop
	has_aegis_shield = false
	_invuln_timer = 0.0
	_flash_timer = 0.0
	_squash_t = 0.0
	facing_dir = Vector2.UP
	shield_changed.emit(shield_hp)
	_update_sprite_visual()
	queue_redraw()


func set_shield(amount: int) -> void:
	var clamped: int = maxi(0, amount)
	if shield_hp == clamped:
		return
	shield_hp = clamped
	shield_changed.emit(shield_hp)
	queue_redraw()


func add_shield(amount: int) -> void:
	if amount <= 0:
		return
	shield_hp += amount
	shield_changed.emit(shield_hp)
	queue_redraw()


func clear_shield() -> void:
	if shield_hp == 0:
		return
	shield_hp = 0
	shield_changed.emit(0)
	queue_redraw()


func grant_aegis_shield() -> bool:
	if has_aegis_shield:
		return false
	has_aegis_shield = true
	queue_redraw()
	return true


func heal(amount: float) -> float:
	var prev: float = hp
	hp = minf(max_hp, hp + amount)
	queue_redraw()
	return hp - prev


func get_paddle_rect() -> Rect2:
	return Rect2(position.x - paddle_width * 0.5, position.y - paddle_height * 0.5, paddle_width, paddle_height)


func trigger_strike_arc(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_dir = dir.normalized()
	_squash_t = 1.0
	_update_sprite_visual()
	queue_redraw()


func step_auto_paddle(delta: float, desired_x: float, aim_dir: Vector2) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _squash_t > 0.0:
		_squash_t = maxf(0.0, _squash_t - delta * 6.5)

	var clamped_target: float = clampf(
		desired_x,
		bounds_left + paddle_width * 0.5 + 8.0,
		bounds_right - paddle_width * 0.5 - 8.0
	)
	position.x = move_toward(position.x, clamped_target, move_speed * delta)
	position.x = clampf(position.x, bounds_left + paddle_width * 0.5 + 8.0, bounds_right - paddle_width * 0.5 - 8.0)
	if aim_dir.length_squared() > 0.001:
		facing_dir = aim_dir.normalized()
	_update_sprite_visual()
	queue_redraw()


func step_launcher(delta: float, aim_dir: Vector2, move_axis: float = 0.0, target_mouse_x: float = NAN) -> void:
	var target: float = position.x
	if absf(move_axis) > 0.01:
		target = position.x + move_axis * move_speed * delta
	elif not is_nan(target_mouse_x):
		target = target_mouse_x
	step_auto_paddle(delta, target, aim_dir)


func take_damage(amount: float) -> int:
	if _invuln_timer > 0.0 or hp <= 0.0:
		return 0
	var dmg_left: int = maxi(1, int(round(amount)))
	if shield_hp > 0:
		var absorbed: int = mini(shield_hp, dmg_left)
		shield_hp -= absorbed
		dmg_left -= absorbed
		shield_changed.emit(shield_hp)
		if dmg_left <= 0:
			_invuln_timer = 0.35
			_flash_timer = 0.12
			queue_redraw()
			return 0
	if has_aegis_shield:
		has_aegis_shield = false
		_invuln_timer = 0.55
		_flash_timer = 0.12
		aegis_blocked.emit()
		queue_redraw()
		return 0
	hp = maxf(0.0, hp - float(dmg_left))
	_invuln_timer = 0.45
	_flash_timer = 0.14
	damaged.emit(dmg_left, hp, max_hp)
	if hp <= 0.0:
		died.emit()
	queue_redraw()
	return dmg_left


func _draw() -> void:
	if _invuln_timer > 0.0 and int(_invuln_timer * 18.0) % 2 == 1:
		modulate.a = 0.5
	else:
		modulate.a = 1.0

	var stretch_x: float = 1.0 + _squash_t * 0.14
	var stretch_y: float = 1.0 - _squash_t * 0.18
	var pw: float = paddle_width * stretch_x
	var ph: float = paddle_height * stretch_y
	var rect := Rect2(-pw * 0.5, -ph * 0.5, pw, ph)

	draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 5.0, pw, ph), Color(0.17, 0.12, 0.09, 0.24), true)

	if shield_hp > 0 or has_aegis_shield:
		draw_rect(rect.grow(5.0), Color(SHIELD_AZURE.r, SHIELD_AZURE.g, SHIELD_AZURE.b, 0.20), true)
		draw_rect(rect.grow(5.0), Color(0.45, 0.80, 0.98, 0.85), false, 2.2)

	if _sprite == null or not _sprite.visible:
		var wood_main: Color = Color(0.98, 0.94, 0.86, 1.0) if _flash_timer > 0.0 else Color(0.76, 0.52, 0.28, 1.0)
		var wood_top: Color = Color(0.99, 0.96, 0.90, 1.0) if _flash_timer > 0.0 else Color(0.87, 0.65, 0.38, 1.0)
		var wood_dark: Color = Color(0.54, 0.34, 0.16, 1.0)
		draw_rect(rect, wood_main, true)
		draw_rect(Rect2(rect.position.x, rect.position.y, pw, ph * 0.42), wood_top, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - 4.0, pw, 4.0), wood_dark, true)
		draw_rect(Rect2(rect.position.x, rect.position.y, 10.0, ph), Color(0.89, 0.36, 0.31, 1.0), true)
		draw_rect(Rect2(rect.end.x - 10.0, rect.position.y, 10.0, ph), Color(0.89, 0.36, 0.31, 1.0), true)
		draw_rect(rect, EDGE_COLOR, false, 2.2)

		var look: Vector2 = facing_dir.normalized() * 1.8
		for side: float in [-11.0, 11.0]:
			var ec := Vector2(side, -1.0)
			draw_circle(ec, 5.4, Color.WHITE)
			draw_arc(ec, 5.4, 0.0, TAU, 16, EDGE_COLOR, 1.8)
			var pc := ec + look
			draw_circle(pc, 2.4, EDGE_COLOR)
			draw_circle(pc + Vector2(0.8, -0.9), 0.9, Color.WHITE)

	if hp < max_hp:
		var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		var bar_col: Color = Color(0.88, 0.24, 0.25, 1.0) if hp_ratio <= 0.35 else Color(0.28, 0.78, 0.34, 1.0)
		draw_rect(Rect2(-24.0, ph * 0.5 + 8.0, 48.0, 6.0), Color(0.12, 0.10, 0.09, 0.92), true)
		draw_rect(Rect2(-24.0, ph * 0.5 + 8.0, 48.0 * hp_ratio, 6.0), bar_col, true)
		draw_rect(Rect2(-24.0, ph * 0.5 + 8.0, 48.0, 6.0), EDGE_COLOR, false, 1.6)
