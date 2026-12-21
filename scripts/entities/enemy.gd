class_name Enemy
extends Node2D

signal shoot_requested(origin: Vector2, dir: Vector2, dmg: float)
signal boss_hp_changed(current_hp: float, max_hp: float)

enum Archetype { FOX, BADGER, BOAR_BOSS }

const EDGE_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16 warm cartoon ink outline
const CRIMSON: Color = Color(0.859, 0.267, 0.275, 1.0) # #DB4446 warm coral-red
const GOLD: Color = Color(0.922, 0.643, 0.125, 1.0) # #EBA420 warm sunny gold

var archetype: Archetype = Archetype.FOX
var display_name: String = "DZIKI LIS"
var level: int = 1
var radius: float = 28.0
var encounter_radius: float = 86.0
var max_hp: float = 10.0
var hp: float = 10.0
var block_hp: float = 0.0
var move_speed: float = 34.0
var contact_damage: float = 1.0
var projectile_damage: float = 1.0
var battle_attack_interval: float = 2.5
var battle_damage: float = 2.0
var score_value: int = 250

var home_pos: Vector2 = Vector2.ZERO
var patrol_min_x: float = 165.0
var patrol_max_x: float = 695.0
var fire_rate_mult: float = 1.0
var is_marked: bool = false
var gentle_mode: bool = false

var _mark_timer: float = 0.0
var _patrol_dir: float = 1.0
var shadow_factor: float = 0.0
var _reveal_timer: float = 0.0

var _shoot_cd: float = 2.2
var _telegraph: float = 0.0
var _telegraph_dir: Vector2 = Vector2.DOWN
var _telegraph_dur: float = 0.55
var _flash_timer: float = 0.0
var _recoil: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2.LEFT
var _rot_t: float = 0.0
var _anim_t: float = 0.0
var _sprite: Sprite2D = null


func _ready() -> void:
	light_mask = 2
	_sprite = Sprite2D.new()
	_sprite.light_mask = 2
	_sprite.visible = false
	add_child(_sprite)


func set_prototype_texture(diffuse: Texture2D, _normal: Texture2D = null, _specular: Texture2D = null, filter_mode: int = CanvasItem.TEXTURE_FILTER_PARENT_NODE) -> void:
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


func apply_sprite_material(mat: Material) -> void:
	if _sprite != null:
		_sprite.material = mat


func _update_sprite_visual() -> void:
	if _sprite == null or not _sprite.visible or _sprite.texture == null:
		return
	var tex_w: float = maxf(float(_sprite.texture.get_width()), 1.0)
	var tex_h: float = maxf(float(_sprite.texture.get_height()), 1.0)
	var target_sz: float = radius * 2.25
	var s: float = target_sz / maxf(tex_w, tex_h)
	_sprite.scale = Vector2(s, s)
	_sprite.flip_h = _facing.x > 0.05
	if _flash_timer > 0.0:
		_sprite.modulate = Color(1.0, 0.92, 0.85, 1.0)
	else:
		_sprite.modulate = Color.WHITE.lerp(Color(0.20, 0.26, 0.32, 0.50), shadow_factor)


func set_shadow_target(_target_shadow: float, _delta: float) -> void:
	shadow_factor = 0.0
	_update_sprite_visual()


func set_home_pos(pos: Vector2) -> void:
	home_pos = pos
	position = pos


func setup(p_type: Archetype, wave_num: int, p_gentle: bool = false) -> void:
	archetype = p_type
	gentle_mode = p_gentle
	level = wave_num
	home_pos = position
	match archetype:
		Archetype.FOX:
			display_name = "KOSTKA FURIAT"
			radius = 28.0
			encounter_radius = 86.0
			max_hp = 5.0 + float(wave_num - 1) * 2.0
			battle_attack_interval = 2.3
			battle_damage = 1.0
			move_speed = 28.0
			contact_damage = 1.0
			projectile_damage = 1.0 + floorf(float(maxi(0, wave_num - 1)) / 4.0)
			_shoot_cd = 3.4 if gentle_mode else randf_range(2.8, 3.6)
			score_value = 180 * wave_num
		Archetype.BADGER:
			display_name = "KOSTKA STRZELEC"
			radius = 30.0
			encounter_radius = 88.0
			max_hp = 8.0 + float(wave_num - 1) * 2.5
			battle_attack_interval = 2.9
			battle_damage = 2.0
			move_speed = 22.0
			contact_damage = 1.0
			projectile_damage = 1.0 + floorf(float(maxi(0, wave_num - 1)) / 3.0)
			_shoot_cd = randf_range(2.8, 3.8)
			_patrol_dir = 1.0 if randf() < 0.5 else -1.0
			score_value = 260 * wave_num
		Archetype.BOAR_BOSS:
			display_name = "OPANCERZONY BOSS"
			radius = 42.0
			encounter_radius = 104.0
			max_hp = 24.0 + float(wave_num) * 3.0
			battle_attack_interval = 2.7
			battle_damage = float(2 + int(floor(float(wave_num - 1) * 0.4)))
			move_speed = 24.0
			contact_damage = 2.0
			projectile_damage = 2.0
			_shoot_cd = 2.6
			patrol_min_x = 180.0
			patrol_max_x = 680.0
			score_value = 1000 * wave_num
	hp = max_hp
	block_hp = 0.0
	if archetype == Archetype.BOAR_BOSS:
		boss_hp_changed.emit(hp, max_hp)
	queue_redraw()


func get_intent_for_turn(turn_num: int) -> Dictionary:
	match archetype:
		Archetype.FOX:
			if turn_num % 3 == 0:
				return {"label": "Skok Lisa", "damage": battle_damage + 1.0, "block": 0.0}
			return {"label": "Szybkie Ugryzienie", "damage": battle_damage, "block": 0.0}
		Archetype.BADGER:
			if turn_num % 2 == 0:
				return {"label": "Twardy Cios", "damage": battle_damage, "block": 0.0}
			return {"label": "Obrona + Pazur", "damage": maxf(1.0, battle_damage - 1.0), "block": 3.0}
		_:
			if turn_num % 2 == 0:
				return {"label": "Szarża Knura!", "damage": battle_damage + 2.0, "block": 0.0}
			return {"label": "Taran", "damage": battle_damage, "block": 2.0}


func apply_mark(duration: float = 5.5) -> void:
	is_marked = true
	_mark_timer = duration
	queue_redraw()


func take_damage(amount: float, knock_dir: Vector2) -> bool:
	var final_dmg: float = amount
	if is_marked:
		final_dmg *= 1.5
		is_marked = false
		_mark_timer = 0.0
	var absorbed: float = minf(block_hp, final_dmg)
	block_hp -= absorbed
	final_dmg -= absorbed
	hp -= final_dmg
	_flash_timer = 0.10
	_reveal_timer = 2.4
	shadow_factor = 0.0
	if archetype != Archetype.FOX:
		_recoil = Vector2(knock_dir.x, 0.0).normalized() * 10.0
	if archetype == Archetype.BOAR_BOSS:
		boss_hp_changed.emit(maxf(0.0, hp), max_hp)
	queue_redraw()
	return hp <= 0.0


func step_idle_salvo(delta: float, hero_pos: Vector2, bounds: Rect2) -> void:
	_rot_t += delta * 1.15
	_anim_t += delta * 4.2
	if is_marked:
		_mark_timer -= delta
		if _mark_timer <= 0.0:
			is_marked = false
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _recoil.length_squared() > 0.2:
		position += _recoil * delta * 8.0
		_recoil = _recoil.lerp(Vector2.ZERO, clampf(delta * 12.0, 0.0, 1.0))

	# Gentle sway around home_pos so enemies stay neatly inside their Loop Hero grid cell
	var min_x: float = maxf(bounds.position.x + radius + 14.0, home_pos.x - 18.0)
	var max_x: float = minf(bounds.end.x - radius - 14.0, home_pos.x + 18.0)
	if archetype == Archetype.BOAR_BOSS:
		min_x = bounds.position.x + radius + 48.0
		max_x = bounds.end.x - radius - 48.0
	if max_x > min_x:
		var spd: float = maxf(move_speed * 0.45, 10.0)
		position.x += _patrol_dir * spd * delta
		if position.x >= max_x:
			position.x = max_x
			_patrol_dir = -1.0
		elif position.x <= min_x:
			position.x = min_x
			_patrol_dir = 1.0

	var to_hero: Vector2 = hero_pos - position
	_facing = to_hero.normalized() if to_hero.length_squared() > 0.01 else Vector2.DOWN
	_update_sprite_visual()
	queue_redraw()


func begin_turn_telegraph(duration: float, target_pos: Vector2 = Vector2.ZERO) -> void:
	_reveal_timer = 2.4
	shadow_factor = 0.0
	_telegraph = maxf(0.0, duration)
	_telegraph_dur = maxf(0.1, duration)
	if target_pos != Vector2.ZERO:
		var origin: Vector2 = position + Vector2(0.0, radius * 0.5)
		var diff: Vector2 = target_pos - origin
		_telegraph_dir = diff.normalized() if diff.length() > 0.01 else Vector2.DOWN
		_facing = _telegraph_dir
	queue_redraw()


func step_telegraph(delta: float) -> void:
	if _telegraph <= 0.0:
		return
	_telegraph = maxf(0.0, _telegraph - delta)
	queue_redraw()


func fire_turn_attack(hero_pos: Vector2) -> void:
	var origin: Vector2 = position + Vector2(0.0, radius * 0.5)
	var dir: Vector2 = _telegraph_dir
	if dir.length_squared() < 0.01:
		var to_hero: Vector2 = hero_pos - origin
		dir = to_hero.normalized() if to_hero.length_squared() > 0.01 else Vector2.DOWN
	_facing = dir
	if archetype == Archetype.BOAR_BOSS:
		for ang_deg: float in [-18.0, 0.0, 18.0]:
			shoot_requested.emit(origin, dir.rotated(deg_to_rad(ang_deg)), projectile_damage)
	else:
		shoot_requested.emit(origin, dir, projectile_damage)
	_telegraph = 0.0
	queue_redraw()


static func draw_animal_sprite(
	canvas: CanvasItem,
	p_type: Archetype,
	center: Vector2,
	scale_f: float,
	facing_left: bool = true,
	is_hit: bool = false,
	anim_t: float = 0.0,
	telegraph_prog: float = 0.0
) -> void:
	var sx: float = scale_f if facing_left else -scale_f
	var sy: float = scale_f
	var outline := EDGE_COLOR # #2C1E16
	var bob_y: float = sin(anim_t) * 2.0
	var paw_bob: float = sin(anim_t * 1.3) * 2.8
	var lw: float = maxf(1.6, 2.4 * scale_f)

	var pt := func(x: float, y: float) -> Vector2:
		return center + Vector2(x * sx, (y + bob_y) * sy)

	if telegraph_prog > 0.0:
		var warn_r: float = (34.0 + telegraph_prog * 22.0) * sy
		var warn_a: float = clampf(0.95 - telegraph_prog * 0.35, 0.25, 0.95)
		canvas.draw_arc(center, warn_r, 0.0, TAU, 32, Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, warn_a), 3.0 * sy)
		canvas.draw_arc(center, warn_r - 5.0 * sy, 0.0, TAU, 28, Color(GOLD.r, GOLD.g, GOLD.b, warn_a * 0.65), 1.6 * sy)

	if p_type == Archetype.FOX:
		var fur := Color(1.0, 0.97, 0.92, 1.0) if is_hit else Color(0.925, 0.435, 0.149, 1.0) # #EC6F26
		var fur_dark := Color(0.94, 0.88, 0.80, 1.0) if is_hit else Color(0.75, 0.30, 0.09, 1.0)
		var cream := Color(1.0, 0.99, 0.96, 1.0) if is_hit else Color(1.0, 0.976, 0.922, 1.0) # #FFF9EB
		var amber_eye := Color(1.0, 0.82, 0.34, 1.0)

		# Giant puffy white-tipped tail
		var tail_sway: float = sin(anim_t * 1.15) * 3.8
		var tail_poly := PackedVector2Array([
			pt.call(8.0, 5.0),
			pt.call(19.0, -10.0 + tail_sway),
			pt.call(32.0, -13.0 + tail_sway),
			pt.call(37.0, -3.0 + tail_sway),
			pt.call(31.0, 10.0 + tail_sway * 0.5),
			pt.call(14.0, 13.0),
		])
		canvas.draw_colored_polygon(tail_poly, fur)
		var tail_tip := PackedVector2Array([
			pt.call(24.0, -11.5 + tail_sway),
			pt.call(32.0, -13.0 + tail_sway),
			pt.call(37.0, -3.0 + tail_sway),
			pt.call(31.0, 10.0 + tail_sway * 0.5),
			pt.call(23.5, 4.0 + tail_sway * 0.5),
			pt.call(26.5, -2.5 + tail_sway * 0.7),
		])
		canvas.draw_colored_polygon(tail_tip, cream)
		var tail_out := tail_poly.duplicate()
		tail_out.append(tail_poly[0])
		canvas.draw_polyline(tail_out, outline, lw, true)

		# Cute paws
		for px_off: float in [-8.0, 7.0]:
			var p_y: float = 16.5 + (paw_bob if px_off < 0.0 else -paw_bob)
			var paw_p: Vector2 = center + Vector2(px_off * sx, p_y * sy)
			canvas.draw_circle(paw_p, 4.2 * sy, outline)
			canvas.draw_circle(paw_p, 2.2 * sy, fur_dark)

		# Plump cartoon fox body
		var body_poly := PackedVector2Array([
			pt.call(-13.0, 2.0),
			pt.call(-6.0, -8.5),
			pt.call(11.0, -7.0),
			pt.call(17.0, 4.0),
			pt.call(12.0, 15.0),
			pt.call(-10.0, 15.0),
		])
		canvas.draw_colored_polygon(body_poly, fur)
		var chest_poly := PackedVector2Array([
			pt.call(-12.0, 3.0),
			pt.call(-4.0, -3.0),
			pt.call(2.0, 13.0),
			pt.call(-9.0, 14.0),
		])
		canvas.draw_colored_polygon(chest_poly, cream)
		var body_out := body_poly.duplicate()
		body_out.append(body_poly[0])
		canvas.draw_polyline(body_out, outline, lw, true)

		# Oversized fluffy back ear with cream inside
		var ear_back := PackedVector2Array([pt.call(-2.0, -14.0), pt.call(3.0, -32.0), pt.call(10.0, -14.0)])
		canvas.draw_colored_polygon(ear_back, fur_dark)
		canvas.draw_colored_polygon(PackedVector2Array([pt.call(0.5, -17.0), pt.call(3.2, -27.0), pt.call(7.2, -16.5)]), cream)
		var eb_out := ear_back.duplicate()
		eb_out.append(ear_back[0])
		canvas.draw_polyline(eb_out, outline, lw * 0.95, true)

		# Big round cartoon head
		var head_c: Vector2 = pt.call(-8.0, -10.5)
		canvas.draw_circle(head_c, 13.0 * sy, fur)
		canvas.draw_arc(head_c, 13.0 * sy, 0.0, TAU, 26, outline, lw)

		# Oversized fluffy front ear with cream inside
		var ear_front := PackedVector2Array([pt.call(-13.5, -15.5), pt.call(-8.5, -34.0), pt.call(-1.0, -15.5)])
		canvas.draw_colored_polygon(ear_front, fur)
		canvas.draw_colored_polygon(PackedVector2Array([pt.call(-10.5, -18.5), pt.call(-8.2, -28.5), pt.call(-3.8, -18.0)]), cream)
		var ef_out := ear_front.duplicate()
		ef_out.append(ear_front[0])
		canvas.draw_polyline(ef_out, outline, lw * 0.95, true)

		# Cream muzzle + cute black button nose + cheeky smile
		var muzzle := PackedVector2Array([
			pt.call(-12.0, -10.5),
			pt.call(-26.0, -6.5),
			pt.call(-14.0, -0.5),
			pt.call(-8.0, -3.5),
		])
		canvas.draw_colored_polygon(muzzle, cream)
		var muz_out := muzzle.duplicate()
		muz_out.append(muzzle[0])
		canvas.draw_polyline(muz_out, outline, lw * 0.9, true)
		canvas.draw_circle(pt.call(-25.5, -6.8), 3.0 * sy, outline)
		canvas.draw_circle(pt.call(-26.3, -7.6), 0.9 * sy, Color(1.0, 1.0, 1.0, 0.75))
		canvas.draw_arc(pt.call(-17.5, -4.5), 3.6 * sy, 0.15, 2.2, 8, outline, 1.8 * sy)

		# TWO HUGE sly white-amber cartoon eyes with shiny pupils & mischievous brows
		var far_eye: Vector2 = pt.call(-14.8, -14.0)
		var near_eye: Vector2 = pt.call(-6.8, -13.0)
		for idx in 2:
			var ec: Vector2 = far_eye if idx == 0 else near_eye
			var er: float = (4.2 if idx == 0 else 5.0) * sy
			canvas.draw_circle(ec, er, Color(1.0, 0.98, 0.92, 1.0))
			canvas.draw_circle(ec, er * 0.78, amber_eye)
			canvas.draw_arc(ec, er, 0.0, TAU, 20, outline, lw * 0.88)
			var pc: Vector2 = ec + Vector2(-1.2 * sx, 0.2 * sy)
			canvas.draw_circle(pc, er * 0.45, outline)
			canvas.draw_circle(pc + Vector2(0.7 * sx, -0.9 * sy), er * 0.22, Color(1.0, 1.0, 1.0, 1.0))
		# Mischievous brows
		canvas.draw_line(pt.call(-18.5, -18.5), pt.call(-12.0, -16.8), outline, 2.2 * sy)
		canvas.draw_line(pt.call(-10.5, -17.0), pt.call(-2.5, -19.5), outline, 2.3 * sy)

	elif p_type == Archetype.BADGER:
		var slate := Color(0.98, 0.96, 0.90, 1.0) if is_hit else Color(0.290, 0.325, 0.369, 1.0) # #4A535E
		var slate_mid := Color(0.92, 0.90, 0.84, 1.0) if is_hit else Color(0.42, 0.46, 0.51, 1.0)
		var charcoal := Color(0.16, 0.17, 0.20, 1.0)
		var cream := Color(1.0, 0.99, 0.96, 1.0) if is_hit else Color(1.0, 0.976, 0.922, 1.0)

		# Plump round cartoon body
		var body_poly := PackedVector2Array([
			pt.call(-18.0, 3.0),
			pt.call(-12.0, -13.0),
			pt.call(10.0, -14.0),
			pt.call(22.0, -2.0),
			pt.call(19.0, 15.0),
			pt.call(-15.0, 16.0),
		])
		canvas.draw_colored_polygon(body_poly, slate)
		var back_poly := PackedVector2Array([
			pt.call(-7.0, -11.5),
			pt.call(9.0, -12.5),
			pt.call(18.0, -2.0),
			pt.call(-3.0, 0.0),
		])
		canvas.draw_colored_polygon(back_poly, slate_mid)
		var body_out := body_poly.duplicate()
		body_out.append(body_poly[0])
		canvas.draw_polyline(body_out, outline, lw, true)

		# Cute big stubby digging paws
		for lx: float in [-11.0, 10.0]:
			var ly: float = 16.5 + (paw_bob if lx < 0.0 else -paw_bob)
			var paw: Vector2 = center + Vector2(lx * sx, ly * sy)
			canvas.draw_circle(paw, 5.4 * sy, charcoal)
			canvas.draw_arc(paw, 5.4 * sy, 0.0, TAU, 14, outline, lw * 0.9)
			for ci in 3:
				var cy: float = float(ci - 1) * 2.4
				canvas.draw_line(paw + Vector2(-3.5 * sx, cy * sy), paw + Vector2(-8.2 * sx, (cy + 1.0) * sy), cream, 2.0 * sy)

		# Big round cartoon head with bold cream & dark-charcoal face stripes
		var head_c: Vector2 = pt.call(-12.0, -3.5)
		canvas.draw_circle(head_c, 13.5 * sy, cream)
		canvas.draw_arc(head_c, 13.5 * sy, 0.0, TAU, 26, outline, lw)
		# Dark-charcoal badger face stripe
		var stripe := PackedVector2Array([
			pt.call(-22.5, -7.5),
			pt.call(-6.0, -14.5),
			pt.call(-2.5, -5.5),
			pt.call(-19.5, 0.5),
		])
		canvas.draw_colored_polygon(stripe, charcoal)
		# Cute stubby ear
		canvas.draw_circle(pt.call(-4.5, -14.5), 4.2 * sy, charcoal)
		canvas.draw_arc(pt.call(-4.5, -14.5), 4.2 * sy, 0.0, TAU, 12, outline, lw * 0.85)
		# Snout
		canvas.draw_circle(pt.call(-24.5, -2.5), 3.4 * sy, outline)
		canvas.draw_circle(pt.call(-25.3, -3.3), 1.0 * sy, Color(1.0, 1.0, 1.0, 0.7))

		# TWO HUGE grumpy cartoon white eyes under thick furrowed brows
		var far_eye: Vector2 = pt.call(-18.0, -7.0)
		var near_eye: Vector2 = pt.call(-9.8, -6.5)
		for idx in 2:
			var ec: Vector2 = far_eye if idx == 0 else near_eye
			var er: float = (4.3 if idx == 0 else 5.0) * sy
			canvas.draw_circle(ec, er, Color(1.0, 1.0, 1.0, 1.0))
			canvas.draw_arc(ec, er, 0.0, TAU, 20, outline, lw * 0.9)
			var pc: Vector2 = ec + Vector2(-1.1 * sx, 0.3 * sy)
			canvas.draw_circle(pc, er * 0.44, outline)
			canvas.draw_circle(pc + Vector2(0.7 * sx, -0.8 * sy), er * 0.22, Color(1.0, 1.0, 1.0, 1.0))
		# Thick furrowed grumpy brows
		canvas.draw_line(pt.call(-22.0, -11.8), pt.call(-14.5, -9.8), outline, 2.8 * sy)
		canvas.draw_line(pt.call(-13.5, -10.0), pt.call(-5.5, -12.2), outline, 2.8 * sy)

	else:
		# BOAR_BOSS
		var umber := Color(0.98, 0.96, 0.90, 1.0) if is_hit else Color(0.490, 0.306, 0.220, 1.0) # #7D4E38
		var umber_dark := Color(0.90, 0.88, 0.82, 1.0) if is_hit else Color(0.32, 0.19, 0.13, 1.0)
		var snout_pink := Color(0.96, 0.62, 0.64, 1.0)
		var tusk_white := Color(1.0, 0.98, 0.92, 1.0)

		# Sunny golden boss aura
		canvas.draw_circle(center + Vector2(0.0, 2.0 * sy), 40.0 * sy, Color(GOLD.r, GOLD.g, GOLD.b, 0.12))
		canvas.draw_arc(center + Vector2(0.0, 2.0 * sy), 40.0 * sy, 0.0, TAU, 36, Color(GOLD.r, GOLD.g, GOLD.b, 0.82), 2.8 * sy)

		# Wild spiky mane
		var mane_poly := PackedVector2Array([
			pt.call(-19.0, -14.0),
			pt.call(-14.0, -31.0),
			pt.call(-5.0, -24.0),
			pt.call(1.0, -34.0),
			pt.call(8.0, -24.0),
			pt.call(17.0, -29.0),
			pt.call(22.0, -13.0),
		])
		canvas.draw_colored_polygon(mane_poly, umber_dark)
		var mane_out := mane_poly.duplicate()
		mane_out.append(mane_poly[0])
		canvas.draw_polyline(mane_out, outline, lw, true)

		# Sunny golden crown on top of boar
		var crown_poly := PackedVector2Array([
			pt.call(-8.0, -27.0),
			pt.call(-10.0, -38.0),
			pt.call(-4.0, -33.0),
			pt.call(0.0, -40.0),
			pt.call(4.0, -33.0),
			pt.call(10.0, -38.0),
			pt.call(8.0, -27.0),
		])
		canvas.draw_colored_polygon(crown_poly, GOLD)
		var crown_out := crown_poly.duplicate()
		crown_out.append(crown_poly[0])
		canvas.draw_polyline(crown_out, outline, lw * 0.85, true)

		# Chonky hooves
		for hx: float in [-14.0, 12.0]:
			var hy: float = 22.0 + (paw_bob if hx < 0.0 else -paw_bob)
			var hoof: Vector2 = center + Vector2(hx * sx, hy * sy)
			canvas.draw_circle(hoof, 5.6 * sy, umber_dark)
			canvas.draw_arc(hoof, 5.6 * sy, 0.0, TAU, 14, outline, lw * 0.9)

		# Big chonky cartoon boar body
		var body_poly := PackedVector2Array([
			pt.call(-25.0, 0.0),
			pt.call(-19.0, -18.0),
			pt.call(7.0, -19.0),
			pt.call(27.0, -6.0),
			pt.call(28.0, 15.0),
			pt.call(13.0, 22.0),
			pt.call(-19.0, 20.0),
		])
		canvas.draw_colored_polygon(body_poly, umber)
		var body_out := body_poly.duplicate()
		body_out.append(body_poly[0])
		canvas.draw_polyline(body_out, outline, lw * 1.1, true)

		# Big round pink cartoon snout with nostrils
		var snout_p: Vector2 = pt.call(-27.0, 4.5)
		canvas.draw_circle(snout_p, 8.8 * sy, snout_pink)
		canvas.draw_arc(snout_p, 8.8 * sy, 0.0, TAU, 20, outline, lw)
		canvas.draw_circle(pt.call(-29.8, 3.0), 2.1 * sy, outline)
		canvas.draw_circle(pt.call(-24.8, 5.2), 2.1 * sy, outline)

		# Massive curved white tusks
		var tusk_poly := PackedVector2Array([
			pt.call(-24.0, 11.0),
			pt.call(-37.0, 3.0),
			pt.call(-33.5, -9.5),
			pt.call(-29.0, 2.0),
			pt.call(-20.0, 9.0),
		])
		canvas.draw_colored_polygon(tusk_poly, tusk_white)
		var tusk_out := tusk_poly.duplicate()
		tusk_out.append(tusk_poly[0])
		canvas.draw_polyline(tusk_out, outline, lw * 0.95, true)

		# TWO HUGE asymmetric bulging crazy cartoon eyes
		var far_eye: Vector2 = pt.call(-20.5, -8.5)
		var near_eye: Vector2 = pt.call(-10.5, -6.5)
		# Far eye (extra large)
		canvas.draw_circle(far_eye, 6.2 * sy, Color(1.0, 1.0, 1.0, 1.0))
		canvas.draw_arc(far_eye, 6.2 * sy, 0.0, TAU, 22, outline, lw * 0.95)
		canvas.draw_circle(far_eye + Vector2(-1.4 * sx, 0.8 * sy), 2.3 * sy, outline)
		canvas.draw_circle(far_eye + Vector2(-0.5 * sx, -0.8 * sy), 1.1 * sy, Color(1.0, 1.0, 1.0, 1.0))
		# Near eye (slightly smaller, offset crazy)
		canvas.draw_circle(near_eye, 5.0 * sy, Color(1.0, 1.0, 1.0, 1.0))
		canvas.draw_arc(near_eye, 5.0 * sy, 0.0, TAU, 20, outline, lw * 0.95)
		canvas.draw_circle(near_eye + Vector2(-0.8 * sx, -1.0 * sy), 2.0 * sy, outline)
		canvas.draw_circle(near_eye + Vector2(0.4 * sx, -1.8 * sy), 0.95 * sy, Color(1.0, 1.0, 1.0, 1.0))
		# Wild tilted brow
		canvas.draw_line(pt.call(-24.5, -14.5), pt.call(-7.0, -12.0), outline, 2.8 * sy)


func _draw() -> void:
	var is_boss: bool = archetype == Archetype.BOAR_BOSS

	# Soft sunlit grass drop shadow under entity
	draw_circle(Vector2(2.0, radius * 0.65), radius * 0.72, Color(0.12, 0.24, 0.10, 0.22))

	var tel_prog: float = 1.0 - clampf(_telegraph / maxf(_telegraph_dur, 0.1), 0.0, 1.0) if _telegraph > 0.0 else 0.0
	if _sprite == null or not _sprite.visible:
		draw_animal_sprite(
			self,
			archetype,
			Vector2.ZERO,
			1.0,
			_facing.x <= 0.05,
			_flash_timer > 0.0,
			_anim_t,
			tel_prog
		)
	elif tel_prog > 0.0:
		var warn_r: float = radius + 8.0 + tel_prog * 18.0
		var warn_a: float = clampf(0.95 - tel_prog * 0.35, 0.25, 0.95)
		draw_arc(Vector2.ZERO, warn_r, 0.0, TAU, 32, Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, warn_a), 3.0)
		draw_arc(Vector2.ZERO, warn_r - 4.5, 0.0, TAU, 28, Color(GOLD.r, GOLD.g, GOLD.b, warn_a * 0.65), 1.6)

	if _telegraph > 0.0:
		var aim_origin := Vector2(0.0, radius * 0.5)
		var base_dir: Vector2 = _telegraph_dir.normalized() if _telegraph_dir.length_squared() > 0.01 else Vector2.DOWN
		var angles: Array[float] = []
		if is_boss:
			angles = [-18.0, 0.0, 18.0]
		else:
			angles = [0.0]
		var pulse: float = 0.55 + 0.45 * sin(tel_prog * PI * 4.0)
		var line_len: float = 420.0
		var dash_len: float = 14.0
		var gap_len: float = 10.0
		var step: float = dash_len + gap_len
		var crim_col := Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, clampf(0.45 + 0.45 * pulse, 0.35, 0.95))
		var gold_col := Color(GOLD.r, GOLD.g, GOLD.b, clampf(0.40 + 0.45 * pulse, 0.30, 0.90))
		for ang_deg: float in angles:
			var ray_dir: Vector2 = base_dir.rotated(deg_to_rad(ang_deg))
			var d: float = 0.0
			var dash_idx: int = 0
			while d < line_len:
				var seg_end: float = minf(d + dash_len, line_len)
				var col: Color = crim_col if (dash_idx % 2 == 0) else gold_col
				draw_line(aim_origin + ray_dir * d, aim_origin + ray_dir * seg_end, col, 2.2)
				d += step
				dash_idx += 1

	if shadow_factor > 0.35:
		var eye_col := Color(1.0, 0.78, 0.22, shadow_factor * 0.85)
		var eye_y: float = -radius * 0.18
		var eye_dx: float = radius * 0.26
		draw_circle(Vector2(-eye_dx, eye_y), 3.2, eye_col)
		draw_circle(Vector2(eye_dx, eye_y), 3.2, eye_col)

	var hide_hp_bar: bool = shadow_factor > 0.55 and hp >= max_hp
	if not hide_hp_bar and (hp < max_hp or is_boss):
		var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		var bar_w: float = radius * 1.9
		draw_rect(Rect2(-bar_w * 0.5, -radius - 12.0, bar_w, 6.0), Color(0.12, 0.10, 0.09, 0.92), true)
		draw_rect(Rect2(-bar_w * 0.5, -radius - 12.0, bar_w * hp_ratio, 6.0), GOLD if is_boss else CRIMSON, true)
		draw_rect(Rect2(-bar_w * 0.5, -radius - 12.0, bar_w, 6.0), EDGE_COLOR, false, 1.5)
