class_name Enemy
extends Node2D

signal shoot_requested(origin: Vector2, dir: Vector2, dmg: float)
signal boss_hp_changed(current_hp: float, max_hp: float)

enum Archetype { GARGOYLE_TURRET, RAMPART_SENTINEL, CATHEDRAL_BOSS }

const EDGE_COLOR: Color = Color(0.10, 0.11, 0.14, 0.85)
const CRIMSON: Color = Color(0.86, 0.18, 0.26, 1.0)
const GOLD: Color = Color(0.88, 0.70, 0.30, 1.0)

var archetype: Archetype = Archetype.GARGOYLE_TURRET
var radius: float = 26.0
var max_hp: float = 4.0
var hp: float = 4.0
var move_speed: float = 78.0
var contact_damage: float = 1.0
var projectile_damage: float = 1.0
var score_value: int = 240

var patrol_min_x: float = 90.0
var patrol_max_x: float = 770.0
var fire_rate_mult: float = 1.0
var is_marked: bool = false
var gentle_mode: bool = false

var _mark_timer: float = 0.0
var _patrol_dir: float = 1.0

var _shoot_cd: float = 2.2
var _telegraph: float = 0.0
var _boss_pattern: int = 0
var _flash_timer: float = 0.0
var _recoil: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2.DOWN
var _rot_t: float = 0.0


func setup(p_type: Archetype, wave_num: int, p_gentle: bool = false) -> void:
	archetype = p_type
	gentle_mode = p_gentle
	var bonus_hp: int = int(maxi(0, wave_num - 1) / 2)
	match archetype:
		Archetype.GARGOYLE_TURRET:
			radius = 26.0
			max_hp = 4.0 if gentle_mode else float(mini(8, 4 + bonus_hp))
			move_speed = 0.0
			contact_damage = 1.0
			projectile_damage = 1.0
			_shoot_cd = 3.4 if gentle_mode else randf_range(2.8, 3.6)
			score_value = 260 * wave_num
		Archetype.RAMPART_SENTINEL:
			radius = 26.0
			max_hp = float(mini(9, 5 + bonus_hp))
			move_speed = 78.0 + float(wave_num - 1) * 4.0
			contact_damage = 1.0
			projectile_damage = 1.0
			_shoot_cd = randf_range(2.8, 3.8)
			_patrol_dir = 1.0 if randf() < 0.5 else -1.0
			score_value = 300 * wave_num
		Archetype.CATHEDRAL_BOSS:
			radius = 48.0
			max_hp = float(12 + maxi(0, wave_num - 1) * 5)
			move_speed = 56.0
			contact_damage = 2.0
			projectile_damage = 1.0
			_shoot_cd = 2.8
			patrol_min_x = 180.0
			patrol_max_x = 680.0
			score_value = 1200 * wave_num
	hp = max_hp
	if archetype == Archetype.CATHEDRAL_BOSS:
		boss_hp_changed.emit(hp, max_hp)
	queue_redraw()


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
	hp -= final_dmg
	_flash_timer = 0.10
	if archetype != Archetype.GARGOYLE_TURRET:
		_recoil = Vector2(knock_dir.x, 0.0).normalized() * 10.0
	if archetype == Archetype.CATHEDRAL_BOSS:
		boss_hp_changed.emit(maxf(0.0, hp), max_hp)
	queue_redraw()
	return hp <= 0.0


func step_enemy(delta: float, hero_pos: Vector2, is_active: bool = true) -> void:
	_rot_t += delta * 1.15
	if is_marked:
		_mark_timer -= delta
		if _mark_timer <= 0.0:
			is_marked = false
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _recoil.length_squared() > 0.2:
		position += _recoil * delta * 8.0
		_recoil = _recoil.lerp(Vector2.ZERO, clampf(delta * 12.0, 0.0, 1.0))

	if not is_active:
		queue_redraw()
		return

	var to_hero: Vector2 = hero_pos - position
	var dir: Vector2 = to_hero.normalized() if to_hero.length_squared() > 0.01 else Vector2.DOWN
	_facing = dir

	match archetype:
		Archetype.GARGOYLE_TURRET:
			_step_ranged_attack(delta, dir, false, false)
		Archetype.RAMPART_SENTINEL:
			position.x += _patrol_dir * move_speed * delta
			if position.x >= patrol_max_x:
				position.x = patrol_max_x
				_patrol_dir = -1.0
			elif position.x <= patrol_min_x:
				position.x = patrol_min_x
				_patrol_dir = 1.0
			_step_ranged_attack(delta, dir, false, false)
		Archetype.CATHEDRAL_BOSS:
			position.x += _patrol_dir * move_speed * delta
			if position.x >= patrol_max_x:
				position.x = patrol_max_x
				_patrol_dir = -1.0
			elif position.x <= patrol_min_x:
				position.x = patrol_min_x
				_patrol_dir = 1.0
			_step_ranged_attack(delta, dir, true, true)

	queue_redraw()


func _step_ranged_attack(delta: float, dir: Vector2, is_boss: bool, _unused: bool) -> void:
	var tel_dur: float = 0.80 if is_boss else 0.62
	if _telegraph > 0.0:
		_telegraph -= delta
		if _telegraph <= 0.0:
			if is_boss:
				if _boss_pattern % 2 == 0:
					for ang_deg: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
						shoot_requested.emit(position + dir * radius, dir.rotated(deg_to_rad(ang_deg)), projectile_damage)
				else:
					for k in 8:
						var radial_dir: Vector2 = Vector2.RIGHT.rotated(float(k) * (TAU / 8.0))
						shoot_requested.emit(position + radial_dir * radius, radial_dir, projectile_damage)
				_boss_pattern += 1
				_shoot_cd = 3.2 / maxf(fire_rate_mult, 0.5)
			else:
				shoot_requested.emit(position + dir * radius, dir, projectile_damage)
				var base_cd: float = 3.6 if gentle_mode else randf_range(2.8, 3.8)
				_shoot_cd = base_cd / maxf(fire_rate_mult, 0.5)
		return

	_shoot_cd -= delta
	if _shoot_cd <= 0.0:
		_telegraph = tel_dur


func _draw() -> void:
	var threat_col := Color(0.92, 0.30, 0.36, 1.0)
	var stone_dark := Color(0.18, 0.17, 0.22, 1.0)
	var stone_mid := Color(0.28, 0.28, 0.36, 1.0)
	var brass_edge := Color(0.68, 0.54, 0.30, 0.90)
	var tel_dur: float = 0.80 if archetype == Archetype.CATHEDRAL_BOSS else 0.62
	var r: float = radius
	var aim_vec: Vector2 = _facing.normalized() if _facing.length_squared() > 0.01 else Vector2.DOWN
	var aim_perp := Vector2(-aim_vec.y, aim_vec.x)

	# Warm tabletop cast shadow & sculpted miniature base
	draw_circle(Vector2(0.0, 6.0), r * 0.98, Color(0.03, 0.025, 0.02, 0.48))
	draw_circle(Vector2(0.0, 2.0), r * 0.92, Color(0.14, 0.13, 0.16, 0.85))
	draw_arc(Vector2(0.0, 2.0), r * 0.92, 0.0, TAU, 24, Color(brass_edge.r, brass_edge.g, brass_edge.b, 0.45), 1.2)

	# Crisp rune telegraph ring
	if _telegraph > 0.0:
		var prog: float = 1.0 - clampf(_telegraph / tel_dur, 0.0, 1.0)
		var ring_r: float = r + 13.0 - prog * 6.0
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 28, Color(threat_col.r, threat_col.g, threat_col.b, 0.82), 2.0)
		for k in 4:
			var ang: float = float(k) * (TAU * 0.25) + prog * 1.2
			var p_in: Vector2 = Vector2.from_angle(ang) * (ring_r - 3.0)
			var p_out: Vector2 = Vector2.from_angle(ang) * (ring_r + 3.0)
			draw_line(p_in, p_out, Color(1.0, 0.82, 0.35, 0.82), 1.4)

	var is_hit: bool = _flash_timer > 0.0
	var fill_col: Color = Color.WHITE if is_hit else stone_dark

	if archetype == Archetype.GARGOYLE_TURRET:
		# Sculpted stone & brass pedestal + 4 angular stone fins + glowing crimson core eye
		var ped_rect := Rect2(-r * 0.64, -r * 0.64, r * 1.28, r * 1.28)
		draw_rect(ped_rect, stone_mid if not is_hit else Color.WHITE, true)
		draw_rect(ped_rect, EDGE_COLOR, false, 1.2)
		var fins: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(0.0, -r - 2.0), Vector2(5.5, -r * 0.45), Vector2(-5.5, -r * 0.45)]),
			PackedVector2Array([Vector2(r + 2.0, 0.0), Vector2(r * 0.45, 5.5), Vector2(r * 0.45, -5.5)]),
			PackedVector2Array([Vector2(0.0, r + 2.0), Vector2(5.5, r * 0.45), Vector2(-5.5, r * 0.45)]),
			PackedVector2Array([Vector2(-r - 2.0, 0.0), Vector2(-r * 0.45, 5.5), Vector2(-r * 0.45, -5.5)]),
		]
		for fin: PackedVector2Array in fins:
			draw_colored_polygon(fin, fill_col)
			var fin_out := fin.duplicate()
			fin_out.append(fin[0])
			draw_polyline(fin_out, brass_edge, 1.2, true)
		var eye_pos: Vector2 = aim_vec * (r * 0.25)
		draw_circle(eye_pos, 5.6, threat_col)
		draw_arc(eye_pos, 5.6, 0.0, TAU, 16, EDGE_COLOR, 1.2)
		draw_circle(eye_pos, 2.2, Color(1.0, 0.84, 0.78, 0.95))
	elif archetype == Archetype.RAMPART_SENTINEL:
		# Tabletop iron & brass sentinel knight with crimson visor slit, pauldrons, forward lance
		draw_circle(Vector2(-r * 0.66, -2.0), 5.8, stone_mid if not is_hit else Color.WHITE)
		draw_arc(Vector2(-r * 0.66, -2.0), 5.8, 0.0, TAU, 14, EDGE_COLOR, 1.2)
		draw_circle(Vector2(r * 0.66, -2.0), 5.8, stone_mid if not is_hit else Color.WHITE)
		draw_arc(Vector2(r * 0.66, -2.0), 5.8, 0.0, TAU, 14, EDGE_COLOR, 1.2)
		var lance_base: Vector2 = aim_perp * (r * 0.55) + aim_vec * 2.0
		var lance_tip: Vector2 = lance_base + aim_vec * (r + 8.0)
		draw_line(lance_base - aim_vec * 3.0, lance_tip, EDGE_COLOR, 3.2)
		draw_line(lance_base, lance_tip - aim_vec * 1.5, threat_col, 2.0)
		var inner_hex := PackedVector2Array([
			Vector2(0.0, -r * 0.85),
			Vector2(r * 0.68, -r * 0.30),
			Vector2(r * 0.54, r * 0.74),
			Vector2(-r * 0.54, r * 0.74),
			Vector2(-r * 0.68, -r * 0.30),
		])
		draw_colored_polygon(inner_hex, fill_col)
		var out_hex := inner_hex.duplicate()
		out_hex.append(inner_hex[0])
		draw_polyline(out_hex, brass_edge, 1.2, true)
		var visor_c: Vector2 = aim_vec * (r * 0.22) + Vector2(0.0, -3.0)
		draw_line(visor_c - Vector2(6.5, 1.5), visor_c + Vector2(0.0, 1.2), threat_col, 2.2)
		draw_line(visor_c + Vector2(0.0, 1.2), visor_c + Vector2(6.5, -1.5), threat_col, 2.2)
	else:
		# CATHEDRAL_BOSS: Multi-layered iron & brass Reliquary Guardian
		for k in 4:
			var a0: float = _rot_t + float(k) * (TAU * 0.25)
			draw_arc(Vector2.ZERO, r + 6.0, a0, a0 + 0.95, 10, Color(threat_col.r, threat_col.g, threat_col.b, 0.72), 2.6)
			draw_arc(Vector2.ZERO, r + 9.5, -a0 * 0.7, -a0 * 0.7 + 0.65, 8, Color(brass_edge.r, brass_edge.g, brass_edge.b, 0.55), 1.4)
		draw_circle(Vector2.ZERO, r - 0.5, fill_col)
		draw_arc(Vector2.ZERO, r - 0.5, 0.0, TAU, 32, EDGE_COLOR, 1.2)
		draw_arc(Vector2.ZERO, r - 2.0, 0.0, TAU, 32, threat_col, 2.2)
		draw_arc(Vector2.ZERO, r * 0.65, 0.0, TAU, 24, brass_edge, 1.4)
		var core_pos: Vector2 = aim_vec * (r * 0.22)
		draw_colored_polygon(PackedVector2Array([
			core_pos + Vector2(0.0, -9.0),
			core_pos + Vector2(9.0, 0.0),
			core_pos + Vector2(0.0, 9.0),
			core_pos + Vector2(-9.0, 0.0),
		]), threat_col)
		draw_circle(core_pos, 3.5, Color(1.0, 0.85, 0.72, 0.95))

	if archetype != Archetype.CATHEDRAL_BOSS and hp < max_hp:
		var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		var bar_w: float = r * 1.8
		draw_rect(Rect2(-bar_w * 0.5, -r - 9.0, bar_w, 3.5), Color(0.05, 0.06, 0.09, 0.9), true)
		draw_rect(Rect2(-bar_w * 0.5, -r - 9.0, bar_w * hp_ratio, 3.5), threat_col, true)
