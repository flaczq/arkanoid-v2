class_name Hero
extends Node2D

signal damaged(actual_dmg: int, current_hp: float, max_hp: float)
signal died
signal aegis_blocked
signal deflected
signal shoot_requested(origin: Vector2, dir: Vector2)
signal melee_attack_requested(origin: Vector2, dir: Vector2, reach: float, arc_deg: float, dmg: float, is_shockwave: bool)
signal rolled
signal gear_used(gear_key: String)
signal grapple_impact(target_node: Node2D, hit_pos: Vector2, dmg: float)
signal grapple_loot_pulled(drop: Node2D)

enum Stance { AGGRESSIVE, BALANCED, DEFENSIVE }

const EDGE_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16 warm cartoon ink outline
const IVORY: Color = Color(0.65, 0.72, 0.82, 1.0) # steel highlight
const STEEL: Color = Color(0.26, 0.33, 0.44, 1.0)
const DARK_STEEL: Color = Color(0.14, 0.18, 0.25, 1.0)
const GOLD: Color = Color(0.831, 0.608, 0.220, 1.0)
const CAPE_CRIMSON: Color = Color(0.651, 0.141, 0.173, 1.0)
const CAPE_DARK: Color = Color(0.38, 0.08, 0.10, 1.0)
const SHIELD_AZURE: Color = Color(0.20, 0.40, 0.65, 1.0)

var bounds_left: float = 22.0
var bounds_right: float = 838.0
var bounds_top: float = -420.0
var bounds_bottom: float = 660.0

var max_hp: float = 10.0
var hp: float = 10.0
var attack_damage: float = 1.0
var move_speed_stat: float = 3.0
var move_speed: float = 42.0
var attack_range: float = 68.0
var attack_interval: float = 1.05
var cleave_arc_deg: float = 85.0
var body_radius: float = 46.0

var stance: int = Stance.BALANCED

var has_weapon: bool = false
var has_boots: bool = false
var has_armor: bool = false
var has_helm: bool = false
var has_offhand: bool = false
var has_dodge_roll: bool = false
var dodge_roll_rank: int = 0
var has_double_shot: bool = false
var has_auto_shield: bool = false
var auto_shield_rank: int = 0
var has_ricochet: bool = false
var has_shockwave: bool = false
var shockwave_rank: int = 0
var has_blade_throw: bool = false
var blade_throw_rank: int = 0
var life_leech_per_kill: float = 0.0
var has_aegis_shield: bool = false

var aim_dir: Vector2 = Vector2.UP
var velocity: Vector2 = Vector2.ZERO

var _attack_cd: float = 0.25
var _blade_throw_cd: float = 0.6
var _swing_count: int = 0
var _attack_anim: float = 0.0
var _attack_swing_dir: float = 1.0
var _walk_phase: float = 0.0

var _roll_timer: float = 0.0
var _roll_cd: float = 0.0
var _roll_dir: Vector2 = Vector2.RIGHT
var _invuln_timer: float = 0.0
var _flash_timer: float = 0.0
var _aegis_cd: float = 0.0
var _strafe_sign: float = 1.0
var _strafe_timer: float = 2.4
var _afterimages: Array[Dictionary] = []

var _dust_puffs: Array[Dictionary] = []
var _dust_timer: float = 0.0
var _cape_dir: Vector2 = Vector2.DOWN
var _idle_breath_t: float = 0.0

var temp_atk_bonus: float = 0.0
var temp_atk_timer: float = 0.0
var temp_spd_bonus: float = 0.0
var temp_spd_timer: float = 0.0
var temp_atk_spd_mult: float = 1.0
var temp_atk_spd_timer: float = 0.0
var fire_imbue_dmg: float = 0.0
var fire_imbue_charges: int = 0
var temp_shield_timer: float = 0.0
var _boots_surge_timer: float = 3.8

var _mouse_aim_pos: Vector2 = Vector2.ZERO
var _has_mouse_aim: bool = false
var _hook_state: int = 0 # 0=IDLE, 1=EXTENDING, 2=PULLING
var _hook_pos: Vector2 = Vector2.ZERO
var _hook_dir: Vector2 = Vector2.UP
var _hook_cd: float = 0.0
var _hook_pull_timer: float = 0.0
var _hook_target_node: Node2D = null
var _hook_target_kind: String = ""
var _prev_shift: bool = false
var _prev_jf: bool = false
var explore_intent_text: String = ""


func _ready() -> void:
	scale = Vector2(1.0, 1.0)


func reset_full(stats: HeroStats) -> void:
	apply_stats(stats)
	hp = max_hp
	velocity = Vector2.ZERO
	_attack_cd = 0.25
	_blade_throw_cd = 0.5
	_swing_count = 0
	_attack_anim = 0.0
	_walk_phase = 0.0
	_roll_timer = 0.0
	_roll_cd = 0.0
	_invuln_timer = 0.0
	_flash_timer = 0.0
	has_aegis_shield = false
	_aegis_cd = 0.0
	_afterimages.clear()
	_dust_puffs.clear()
	_dust_timer = 0.0
	_cape_dir = Vector2.DOWN
	temp_atk_bonus = 0.0
	temp_atk_timer = 0.0
	temp_spd_bonus = 0.0
	temp_spd_timer = 0.0
	temp_atk_spd_mult = 1.0
	temp_atk_spd_timer = 0.0
	fire_imbue_dmg = 0.0
	fire_imbue_charges = 0
	temp_shield_timer = 0.0
	_boots_surge_timer = 3.8
	aim_dir = Vector2.UP
	_has_mouse_aim = false
	_hook_cd = 0.0
	_prev_shift = false
	_prev_jf = false
	explore_intent_text = ""
	cancel_grapple()
	queue_redraw()


func set_stance(p_stance: int) -> void:
	stance = clampi(p_stance, Stance.AGGRESSIVE, Stance.DEFENSIVE)
	queue_redraw()


func apply_stats(stats: HeroStats) -> void:
	var old_max: float = max_hp
	max_hp = stats.max_hp
	if max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	else:
		hp = minf(hp, max_hp)
	attack_damage = stats.attack_damage
	move_speed_stat = stats.move_speed
	move_speed = stats.get_move_speed_px()
	attack_range = stats.attack_range
	attack_interval = stats.attack_interval
	cleave_arc_deg = stats.cleave_arc_deg
	has_weapon = stats.has_weapon
	has_boots = stats.has_boots
	has_armor = stats.has_armor
	has_helm = stats.has_helm
	has_offhand = stats.has_offhand
	has_dodge_roll = stats.has_dodge_roll
	dodge_roll_rank = stats.dodge_roll_rank
	has_double_shot = stats.has_double_shot
	has_auto_shield = stats.has_auto_shield
	auto_shield_rank = stats.auto_shield_rank
	has_ricochet = stats.has_ricochet
	has_shockwave = stats.has_shockwave
	shockwave_rank = stats.shockwave_rank
	has_blade_throw = stats.has_blade_throw
	blade_throw_rank = stats.blade_throw_rank
	life_leech_per_kill = stats.life_leech_per_kill
	queue_redraw()


func get_hit_radius() -> float:
	return 24.0


func get_paddle_rect() -> Rect2:
	var r: float = get_hit_radius()
	return Rect2(position - Vector2(r, r), Vector2(r * 2.0, r * 2.0))


func heal(amount: float) -> float:
	var prev: float = hp
	hp = minf(max_hp, hp + amount)
	queue_redraw()
	return hp - prev


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0 or _roll_timer > 0.0 or _hook_state == 2


func grant_aegis_shield() -> bool:
	if has_aegis_shield or _aegis_cd > 0.0:
		return false
	has_aegis_shield = true
	_aegis_cd = maxf(4.5, 8.0 - float(maxi(0, auto_shield_rank - 1)) * 2.5)
	queue_redraw()
	return true


func apply_temp_attack(amount: float, duration: float) -> void:
	temp_atk_bonus = maxf(temp_atk_bonus, amount)
	temp_atk_timer = maxf(temp_atk_timer, duration)
	queue_redraw()


func apply_temp_speed(stat_pts: float, duration: float) -> void:
	temp_spd_bonus = maxf(temp_spd_bonus, stat_pts * HeroStats.SPEED_PX_PER_POINT)
	temp_spd_timer = maxf(temp_spd_timer, duration)
	queue_redraw()


func apply_temp_attack_speed(mult: float, duration: float) -> void:
	temp_atk_spd_mult = maxf(temp_atk_spd_mult, mult)
	temp_atk_spd_timer = maxf(temp_atk_spd_timer, duration)
	queue_redraw()


func apply_fire_imbue(bonus_dmg: float) -> void:
	fire_imbue_dmg = maxf(fire_imbue_dmg, bonus_dmg)
	fire_imbue_charges += 1
	queue_redraw()


func grant_temp_shield(duration: float) -> void:
	temp_shield_timer = maxf(temp_shield_timer, duration)
	queue_redraw()


func get_effective_attack() -> float:
	var base_atk: float = attack_damage + (temp_atk_bonus if temp_atk_timer > 0.0 else 0.0)
	if stance == Stance.AGGRESSIVE:
		return base_atk * 1.20
	elif stance == Stance.DEFENSIVE:
		return base_atk * 0.80
	return base_atk


func take_damage(raw_dmg: float) -> int:
	if is_invulnerable() or hp <= 0.0:
		return 0
	if temp_shield_timer > 0.0 or has_aegis_shield:
		if temp_shield_timer > 0.0:
			temp_shield_timer = 0.0
		else:
			has_aegis_shield = false
		_invuln_timer = 0.65
		_flash_timer = 0.12
		if has_armor:
			gear_used.emit("armor")
		aegis_blocked.emit()
		queue_redraw()
		return 0
	if stance == Stance.DEFENSIVE and randf() < 0.35:
		_invuln_timer = 0.45
		_flash_timer = 0.10
		if has_offhand or has_armor:
			gear_used.emit("offhand" if has_offhand else "armor")
		deflected.emit()
		queue_redraw()
		return 0
	var actual: int = maxi(1, int(round(raw_dmg)))
	hp = maxf(0.0, hp - float(actual))
	_invuln_timer = 0.95
	_flash_timer = 0.14
	if has_armor:
		gear_used.emit("armor")
	damaged.emit(actual, hp, max_hp)
	if hp <= 0.0:
		died.emit()
	queue_redraw()
	return actual


func step_ai_knight(
	delta: float,
	bricks: Array,
	enemies: Array,
	projectiles: Array,
	drops: Array,
	is_combat: bool,
	visible_bottom_y: float = 700.0
) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _roll_cd > 0.0:
		_roll_cd = maxf(0.0, _roll_cd - delta)
	if _aegis_cd > 0.0:
		_aegis_cd = maxf(0.0, _aegis_cd - delta)
	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)
	if _blade_throw_cd > 0.0:
		_blade_throw_cd = maxf(0.0, _blade_throw_cd - delta)
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta * 4.4)
	if temp_atk_timer > 0.0:
		temp_atk_timer = maxf(0.0, temp_atk_timer - delta)
		if temp_atk_timer <= 0.0:
			temp_atk_bonus = 0.0
	if temp_spd_timer > 0.0:
		temp_spd_timer = maxf(0.0, temp_spd_timer - delta)
		if temp_spd_timer <= 0.0:
			temp_spd_bonus = 0.0
	if temp_atk_spd_timer > 0.0:
		temp_atk_spd_timer = maxf(0.0, temp_atk_spd_timer - delta)
		if temp_atk_spd_timer <= 0.0:
			temp_atk_spd_mult = 1.0
	if temp_shield_timer > 0.0:
		temp_shield_timer = maxf(0.0, temp_shield_timer - delta)
	if is_combat and has_boots:
		_boots_surge_timer -= delta
		if _boots_surge_timer <= 0.0:
			_boots_surge_timer = 3.8
			apply_temp_speed(2.0, 1.3)
			gear_used.emit("boots")
			for _k in 4:
				_dust_puffs.append({
					"pos": position + Vector2(randf_range(-10.0, 10.0), 14.0),
					"vel": Vector2(randf_range(-28.0, 28.0), randf_range(8.0, 24.0)),
					"life": 0.36,
					"max_life": 0.36,
					"r": randf_range(3.5, 5.5),
					"bright": true,
				})

	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.8, 3.0)
		_strafe_sign = -_strafe_sign

	for i in range(_afterimages.size() - 1, -1, -1):
		var entry: Dictionary = _afterimages[i]
		entry["life"] = float(entry["life"]) - delta
		if float(entry["life"]) <= 0.0:
			_afterimages.remove_at(i)

	for i in range(_dust_puffs.size() - 1, -1, -1):
		var puff: Dictionary = _dust_puffs[i]
		puff["life"] = float(puff["life"]) - delta
		puff["pos"] = (puff["pos"] as Vector2) + (puff["vel"] as Vector2) * delta
		if float(puff["life"]) <= 0.0:
			_dust_puffs.remove_at(i)

	# 1. Pick best melee/combat target among bricks + enemies
	var target_pos: Vector2 = Vector2.ZERO
	var target_radius: float = 20.0
	var has_target: bool = false
	var best_score: float = 1e12

	for b_var in bricks:
		var br: Brick = b_var as Brick
		if br == null or not is_instance_valid(br) or br.hp <= 0.0 or br.brick_type == Brick.BrickType.BUMPER:
			continue
		var d: float = position.distance_to(br.position)
		var r_est: float = minf(br.size.x, br.size.y) * 0.5
		# Slight bias toward targets not far above so Knight clears rooms smoothly upward
		var score: float = d + maxf(0.0, position.y - br.position.y) * 0.15
		if d <= attack_range + r_est + 6.0:
			score *= 0.4
		if score < best_score:
			best_score = score
			target_pos = br.position
			target_radius = r_est
			has_target = true

	for e_var in enemies:
		var en: Enemy = e_var as Enemy
		if en == null or not is_instance_valid(en) or en.hp <= 0.0:
			continue
		var d: float = position.distance_to(en.position)
		var score: float = d + maxf(0.0, position.y - en.position.y) * 0.15
		if d <= attack_range + en.radius + 6.0:
			score *= 0.35
		if score < best_score:
			best_score = score
			target_pos = en.position
			target_radius = en.radius
			has_target = true

	if has_target:
		var to_t: Vector2 = target_pos - position
		var dist_to_t: float = to_t.length()
		if dist_to_t > 1.0:
			aim_dir = to_t / dist_to_t

		if is_combat and _roll_timer <= 0.0:
			if dist_to_t <= attack_range + target_radius + 6.0 and _attack_cd <= 0.0:
				var atk_mult: float = temp_atk_spd_mult if temp_atk_spd_timer > 0.0 else 1.0
				_attack_cd = attack_interval / maxf(atk_mult, 0.5)
				_swing_count += 1
				_attack_anim = 1.0
				_attack_swing_dir = -_attack_swing_dir
				var is_wave: bool = has_shockwave and (_swing_count % 3 == 0)
				if has_weapon:
					gear_used.emit("weapon")
				melee_attack_requested.emit(position, aim_dir, attack_range, cleave_arc_deg, get_effective_attack(), is_wave)
			elif has_blade_throw and dist_to_t > attack_range + target_radius + 28.0 and _blade_throw_cd <= 0.0:
				_blade_throw_cd = maxf(0.65, 1.45 - float(maxi(0, blade_throw_rank - 1)) * 0.25)
				shoot_requested.emit(position + aim_dir * (body_radius + 4.0), aim_dir)

	# 2. Movement / Dodge Roll
	var stance_spd_mult: float = 1.12 if stance == Stance.AGGRESSIVE else 1.0
	var eff_speed: float = (move_speed + (temp_spd_bonus if temp_spd_timer > 0.0 else 0.0)) * stance_spd_mult
	if _roll_timer > 0.0:
		_roll_timer = maxf(0.0, _roll_timer - delta)
		velocity = _roll_dir * (eff_speed * 2.65)
		position += velocity * delta
		_afterimages.append({"pos": position, "life": 0.18})
		_dust_puffs.append({"pos": position + Vector2(randf_range(-5.0, 5.0), 8.0), "vel": -_roll_dir * 22.0, "life": 0.28, "max_life": 0.28, "r": randf_range(3.0, 5.0)})
	elif is_combat:
		var desired_dir: Vector2 = Vector2.ZERO
		var desired_speed: float = eff_speed

		# Priority A: Evade incoming unreflected projectiles
		var detect_r: float = 155.0 if stance == Stance.DEFENSIVE else 115.0
		var threat_proj: EnemyProjectile = null
		var threat_d2: float = detect_r * detect_r
		for p_var in projectiles:
			var proj: EnemyProjectile = p_var as EnemyProjectile
			if proj == null or not is_instance_valid(proj) or proj.is_reflected:
				continue
			var to_knight: Vector2 = position - proj.position
			var d2_p: float = to_knight.length_squared()
			if d2_p < threat_d2 and proj.velocity.dot(to_knight) > 0.0:
				threat_d2 = d2_p
				threat_proj = proj

		var did_evade: bool = false
		if threat_proj != null:
			var p_dir: Vector2 = threat_proj.velocity.normalized()
			var perp := Vector2(-p_dir.y, p_dir.x)
			var side: float = 1.0 if (position + perp * 52.0).x > bounds_left + 26.0 and (position + perp * 52.0).x < bounds_right - 26.0 else -1.0
			var dodge_vec: Vector2 = (perp * side).normalized()
			if has_dodge_roll and _roll_cd <= 0.0 and threat_d2 <= 82.0 * 82.0:
				_roll_dir = dodge_vec
				_roll_timer = 0.32
				_roll_cd = maxf(1.3, 2.8 - float(maxi(0, dodge_roll_rank - 1)) * 0.55)
				rolled.emit()
				desired_dir = Vector2.ZERO
				did_evade = true
			elif stance != Stance.AGGRESSIVE:
				desired_dir = dodge_vec
				did_evade = true

		if not did_evade and has_target:
			var to_t: Vector2 = target_pos - position
			var dist_t: float = to_t.length()
			var ideal_dist: float = maxf(24.0, attack_range + target_radius - 6.0)
			if dist_t > ideal_dist + 4.0:
				desired_dir = to_t / dist_t
			elif stance == Stance.AGGRESSIVE:
				desired_dir = Vector2.ZERO
			elif dist_t < ideal_dist - 14.0:
				desired_dir = -(to_t / maxf(dist_t, 1.0)) * 0.5
			else:
				var tang := Vector2(-aim_dir.y, aim_dir.x) * _strafe_sign
				desired_dir = tang * 0.35

		var desired_vel: Vector2 = desired_dir * desired_speed
		velocity = velocity.move_toward(desired_vel, maxf(260.0, eff_speed * 5.0) * delta)
		position += velocity * delta
		if velocity.length() > 6.0:
			_walk_phase += velocity.length() * delta * 0.11
			_dust_timer -= delta
			if _dust_timer <= 0.0:
				_dust_timer = 0.16
				_dust_puffs.append({
					"pos": position + Vector2(randf_range(-5.0, 5.0), 10.0),
					"vel": -velocity.normalized() * 12.0 + Vector2(randf_range(-6.0, 6.0), -4.0),
					"life": 0.32,
					"max_life": 0.32,
					"r": randf_range(2.2, 3.8)
				})
	else:
		# ROOM_CLEARED / calm state: stand calmly and breathe gently (no drop chasing)
		velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
		_idle_breath_t += delta * 2.4

	var target_cape: Vector2 = -velocity.normalized() if velocity.length() > 8.0 else (-aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.DOWN)
	_cape_dir = _cape_dir.lerp(target_cape, clampf(delta * 10.0, 0.0, 1.0))
	if _cape_dir.length_squared() > 0.001:
		_cape_dir = _cape_dir.normalized()

	# Slide smoothly out of brick rects
	for b_var in bricks:
		var br: Brick = b_var as Brick
		if br == null or not is_instance_valid(br) or br.hp <= 0.0:
			continue
		var r: Rect2 = br.get_rect().grow(body_radius + 3.0)
		if r.has_point(position):
			var d_left: float = absf(position.x - r.position.x)
			var d_right: float = absf(r.end.x - position.x)
			var d_top: float = absf(position.y - r.position.y)
			var d_bot: float = absf(r.end.y - position.y)
			var m: float = minf(minf(d_left, d_right), minf(d_top, d_bot))
			if m == d_left:
				position.x = r.position.x
				velocity.x = minf(velocity.x, 0.0)
			elif m == d_right:
				position.x = r.end.x
				velocity.x = maxf(velocity.x, 0.0)
			elif m == d_top:
				position.y = r.position.y
				velocity.y = minf(velocity.y, 0.0)
			else:
				position.y = r.end.y
				velocity.y = maxf(velocity.y, 0.0)

	var pad: float = body_radius + 6.0
	position.x = clampf(position.x, bounds_left + pad, bounds_right - pad)
	position.y = clampf(position.y, bounds_top + pad, minf(bounds_bottom - pad, visible_bottom_y - pad))
	queue_redraw()


func set_aim_target_pos(world_pos: Vector2) -> void:
	_mouse_aim_pos = world_pos
	_has_mouse_aim = true


func cancel_grapple() -> void:
	_hook_state = 0
	_hook_pull_timer = 0.0
	_hook_target_node = null
	_hook_target_kind = ""
	queue_redraw()


func request_manual_attack() -> void:
	if _roll_timer > 0.0 or _hook_state != 0 or _attack_cd > 0.0:
		return
	var atk_mult: float = temp_atk_spd_mult if temp_atk_spd_timer > 0.0 else 1.0
	_attack_cd = maxf(0.24, 0.42 * (attack_interval / HeroStats.BASE_ATTACK_INTERVAL) / maxf(atk_mult, 0.5))
	_swing_count += 1
	_attack_anim = 1.0
	_attack_swing_dir = -_attack_swing_dir
	var is_wave: bool = has_shockwave and (_swing_count % 3 == 0)
	if has_weapon:
		gear_used.emit("weapon")
	melee_attack_requested.emit(position, aim_dir, maxf(84.0, attack_range), cleave_arc_deg, get_effective_attack(), is_wave)
	if has_blade_throw and _blade_throw_cd <= 0.0:
		_blade_throw_cd = maxf(0.65, 1.45 - float(maxi(0, blade_throw_rank - 1)) * 0.25)
		shoot_requested.emit(position + aim_dir * (get_hit_radius() + 8.0), aim_dir)


func request_manual_roll() -> void:
	if _roll_timer > 0.0 or _roll_cd > 0.0 or _hook_state != 0:
		return
	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_in.length_squared() > 0.01:
		_roll_dir = move_in.normalized()
	elif aim_dir.length_squared() > 0.01:
		_roll_dir = aim_dir.normalized()
	else:
		_roll_dir = Vector2.UP
	_roll_timer = 0.26
	_roll_cd = maxf(0.50, 0.95 - float(dodge_roll_rank) * 0.15)
	rolled.emit()


func request_grapple(aim_world_pos: Vector2 = Vector2.INF) -> void:
	if _hook_state != 0 or _hook_cd > 0.0 or _roll_timer > 0.0:
		return
	if aim_world_pos != Vector2.INF:
		_mouse_aim_pos = aim_world_pos
		_has_mouse_aim = true
		var to_aim: Vector2 = aim_world_pos - position
		if to_aim.length() > 2.0:
			aim_dir = to_aim.normalized()
	_hook_dir = aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.UP
	_hook_pos = position + _hook_dir * 16.0
	_hook_state = 1
	_hook_pull_timer = 0.0
	_hook_target_node = null
	_hook_target_kind = ""
	queue_redraw()


func step_player_knight(
	delta: float,
	bricks: Array,
	enemies: Array,
	_projectiles: Array,
	drops: Array,
	is_combat: bool,
	visible_bottom_y: float = 700.0
) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _roll_cd > 0.0:
		_roll_cd = maxf(0.0, _roll_cd - delta)
	if _hook_cd > 0.0:
		_hook_cd = maxf(0.0, _hook_cd - delta)
	if _aegis_cd > 0.0:
		_aegis_cd = maxf(0.0, _aegis_cd - delta)
	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)
	if _blade_throw_cd > 0.0:
		_blade_throw_cd = maxf(0.0, _blade_throw_cd - delta)
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta * 4.4)
	if temp_atk_timer > 0.0:
		temp_atk_timer = maxf(0.0, temp_atk_timer - delta)
		if temp_atk_timer <= 0.0:
			temp_atk_bonus = 0.0
	if temp_spd_timer > 0.0:
		temp_spd_timer = maxf(0.0, temp_spd_timer - delta)
		if temp_spd_timer <= 0.0:
			temp_spd_bonus = 0.0
	if temp_atk_spd_timer > 0.0:
		temp_atk_spd_timer = maxf(0.0, temp_atk_spd_timer - delta)
		if temp_atk_spd_timer <= 0.0:
			temp_atk_spd_mult = 1.0
	if temp_shield_timer > 0.0:
		temp_shield_timer = maxf(0.0, temp_shield_timer - delta)
	if is_combat and has_boots:
		_boots_surge_timer -= delta
		if _boots_surge_timer <= 0.0:
			_boots_surge_timer = 3.8
			apply_temp_speed(2.0, 1.3)
			gear_used.emit("boots")
			for _k in 4:
				_dust_puffs.append({
					"pos": position + Vector2(randf_range(-10.0, 10.0), 14.0),
					"vel": Vector2(randf_range(-28.0, 28.0), randf_range(8.0, 24.0)),
					"life": 0.36,
					"max_life": 0.36,
					"r": randf_range(3.5, 5.5),
					"bright": true,
				})

	for i in range(_afterimages.size() - 1, -1, -1):
		var entry: Dictionary = _afterimages[i]
		entry["life"] = float(entry["life"]) - delta
		if float(entry["life"]) <= 0.0:
			_afterimages.remove_at(i)

	for i in range(_dust_puffs.size() - 1, -1, -1):
		var puff: Dictionary = _dust_puffs[i]
		puff["life"] = float(puff["life"]) - delta
		puff["pos"] = (puff["pos"] as Vector2) + (puff["vel"] as Vector2) * delta
		if float(puff["life"]) <= 0.0:
			_dust_puffs.remove_at(i)

	var move_input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _has_mouse_aim:
		var to_mouse: Vector2 = _mouse_aim_pos - position
		if to_mouse.length() > 2.0:
			aim_dir = to_mouse.normalized()
	elif move_input.length_squared() > 0.01:
		aim_dir = move_input.normalized()

	var cur_shift: bool = Input.is_key_pressed(KEY_SHIFT)
	if Input.is_action_just_pressed("launch_ball") or (cur_shift and not _prev_shift):
		request_manual_roll()
	_prev_shift = cur_shift

	var cur_jf: bool = Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_F)
	if cur_jf and not _prev_jf:
		request_manual_attack()
	_prev_jf = cur_jf

	if Input.is_action_just_pressed("tether_orb"):
		request_grapple()

	var eff_speed: float = 185.0 + maxf(0.0, move_speed_stat - 3.0) * 20.0 + (temp_spd_bonus if temp_spd_timer > 0.0 else 0.0)

	if _hook_state == 1:
		_hook_pos += _hook_dir * 980.0 * delta
		var latched: bool = false
		for d_var in drops:
			var drop: LootDrop = d_var as LootDrop
			if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
				continue
			if _hook_pos.distance_to(drop.position) <= drop.radius + 16.0:
				grapple_loot_pulled.emit(drop)
				cancel_grapple()
				latched = true
				break
		if not latched and _hook_state == 1:
			for e_var in enemies:
				var en: Enemy = e_var as Enemy
				if en == null or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
					continue
				if _hook_pos.distance_to(en.position) <= en.radius + 14.0:
					_hook_target_node = en
					_hook_target_kind = "enemy"
					_hook_state = 2
					_hook_pull_timer = 0.0
					latched = true
					break
		if not latched and _hook_state == 1:
			for b_var in bricks:
				var br: Brick = b_var as Brick
				if br == null or not is_instance_valid(br) or br.is_queued_for_deletion() or br.hp <= 0.0:
					continue
				if br.get_rect().grow(10.0).has_point(_hook_pos):
					_hook_target_node = br
					_hook_target_kind = "brick"
					_hook_state = 2
					_hook_pull_timer = 0.0
					latched = true
					break
		if not latched and _hook_state == 1:
			var max_y: float = minf(bounds_bottom, visible_bottom_y)
			if _hook_pos.x <= bounds_left or _hook_pos.x >= bounds_right or _hook_pos.y <= bounds_top or _hook_pos.y >= max_y:
				_hook_pos.x = clampf(_hook_pos.x, bounds_left, bounds_right)
				_hook_pos.y = clampf(_hook_pos.y, bounds_top, max_y)
				_hook_target_node = null
				_hook_target_kind = "wall"
				_hook_state = 2
				_hook_pull_timer = 0.0
				latched = true
		if not latched and _hook_state == 1 and position.distance_to(_hook_pos) > 320.0:
			cancel_grapple()
	elif _hook_state == 2:
		_hook_pull_timer += delta
		if _hook_target_kind == "enemy" and is_instance_valid(_hook_target_node):
			_hook_pos = _hook_target_node.position
		var to_hook: Vector2 = _hook_pos - position
		var dist_h: float = to_hook.length()
		var stop_dist: float = 32.0 if _hook_target_kind == "wall" else 46.0
		if dist_h > stop_dist and _hook_pull_timer < 0.36:
			var zip_dir: Vector2 = to_hook / dist_h
			velocity = zip_dir * 740.0
			position += velocity * delta
			_afterimages.append({"pos": position, "life": 0.18})
		else:
			if _hook_target_kind == "enemy" or _hook_target_kind == "brick":
				if is_instance_valid(_hook_target_node):
					grapple_impact.emit(_hook_target_node, _hook_pos, get_effective_attack() * 0.8)
				_invuln_timer = maxf(_invuln_timer, 0.30)
			_hook_cd = 1.5
			cancel_grapple()
	elif _roll_timer > 0.0:
		_roll_timer = maxf(0.0, _roll_timer - delta)
		velocity = _roll_dir * (eff_speed * 2.45)
		position += velocity * delta
		_afterimages.append({"pos": position, "life": 0.18})
		_dust_puffs.append({"pos": position + Vector2(randf_range(-5.0, 5.0), 8.0), "vel": -_roll_dir * 22.0, "life": 0.28, "max_life": 0.28, "r": randf_range(3.0, 5.0)})
	else:
		var desired_vel: Vector2 = move_input.normalized() * eff_speed if move_input.length_squared() > 0.01 else Vector2.ZERO
		velocity = velocity.move_toward(desired_vel, maxf(900.0, eff_speed * 8.0) * delta)
		position += velocity * delta
		if velocity.length() > 6.0:
			_walk_phase += velocity.length() * delta * 0.11
			_dust_timer -= delta
			if _dust_timer <= 0.0:
				_dust_timer = 0.16
				_dust_puffs.append({
					"pos": position + Vector2(randf_range(-5.0, 5.0), 10.0),
					"vel": -velocity.normalized() * 12.0 + Vector2(randf_range(-6.0, 6.0), -4.0),
					"life": 0.32,
					"max_life": 0.32,
					"r": randf_range(2.2, 3.8)
				})
		else:
			_idle_breath_t += delta * 2.4

	var target_cape: Vector2 = -velocity.normalized() if velocity.length() > 8.0 else (-aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.DOWN)
	_cape_dir = _cape_dir.lerp(target_cape, clampf(delta * 10.0, 0.0, 1.0))
	if _cape_dir.length_squared() > 0.001:
		_cape_dir = _cape_dir.normalized()

	var hit_r: float = get_hit_radius()
	for b_var in bricks:
		var br: Brick = b_var as Brick
		if br == null or not is_instance_valid(br) or br.hp <= 0.0:
			continue
		var r: Rect2 = br.get_rect().grow(hit_r + 3.0)
		if r.has_point(position):
			var d_left: float = absf(position.x - r.position.x)
			var d_right: float = absf(r.end.x - position.x)
			var d_top: float = absf(position.y - r.position.y)
			var d_bot: float = absf(r.end.y - position.y)
			var m: float = minf(minf(d_left, d_right), minf(d_top, d_bot))
			if m == d_left:
				position.x = r.position.x
				velocity.x = minf(velocity.x, 0.0)
			elif m == d_right:
				position.x = r.end.x
				velocity.x = maxf(velocity.x, 0.0)
			elif m == d_top:
				position.y = r.position.y
				velocity.y = minf(velocity.y, 0.0)
			else:
				position.y = r.end.y
				velocity.y = maxf(velocity.y, 0.0)

	var pad: float = hit_r + 6.0
	position.x = clampf(position.x, bounds_left + pad, bounds_right - pad)
	position.y = clampf(position.y, bounds_top + pad, minf(bounds_bottom - pad, visible_bottom_y - pad))
	queue_redraw()


func step_battle_timers(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _aegis_cd > 0.0:
		_aegis_cd = maxf(0.0, _aegis_cd - delta)
	if temp_atk_timer > 0.0:
		temp_atk_timer = maxf(0.0, temp_atk_timer - delta)
		if temp_atk_timer <= 0.0:
			temp_atk_bonus = 0.0
	if temp_spd_timer > 0.0:
		temp_spd_timer = maxf(0.0, temp_spd_timer - delta)
		if temp_spd_timer <= 0.0:
			temp_spd_bonus = 0.0
	if temp_atk_spd_timer > 0.0:
		temp_atk_spd_timer = maxf(0.0, temp_atk_spd_timer - delta)
		if temp_atk_spd_timer <= 0.0:
			temp_atk_spd_mult = 1.0
	if temp_shield_timer > 0.0:
		temp_shield_timer = maxf(0.0, temp_shield_timer - delta)
	_idle_breath_t += delta * 2.8
	queue_redraw()


func step_explore_chicken(delta: float, enemies: Array, drops: Array, obstacles: Array, waypoint: Vector2 = Vector2.INF) -> bool:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _aegis_cd > 0.0:
		_aegis_cd = maxf(0.0, _aegis_cd - delta)
	if temp_atk_timer > 0.0:
		temp_atk_timer = maxf(0.0, temp_atk_timer - delta)
		if temp_atk_timer <= 0.0:
			temp_atk_bonus = 0.0
	if temp_spd_timer > 0.0:
		temp_spd_timer = maxf(0.0, temp_spd_timer - delta)
		if temp_spd_timer <= 0.0:
			temp_spd_bonus = 0.0
	if temp_atk_spd_timer > 0.0:
		temp_atk_spd_timer = maxf(0.0, temp_atk_spd_timer - delta)
		if temp_atk_spd_timer <= 0.0:
			temp_atk_spd_mult = 1.0
	if temp_shield_timer > 0.0:
		temp_shield_timer = maxf(0.0, temp_shield_timer - delta)

	for i in range(_dust_puffs.size() - 1, -1, -1):
		var puff: Dictionary = _dust_puffs[i]
		puff["life"] = float(puff["life"]) - delta
		puff["pos"] = (puff["pos"] as Vector2) + (puff["vel"] as Vector2) * delta
		if float(puff["life"]) <= 0.0:
			_dust_puffs.remove_at(i)

	var target_pos: Vector2 = Vector2.ZERO
	var has_target: bool = false
	var using_waypoint: bool = waypoint.is_finite()
	explore_intent_text = ""

	if using_waypoint:
		if position.distance_to(waypoint) <= 18.0:
			velocity = Vector2.ZERO
			_idle_breath_t += delta * 2.6
			explore_intent_text = ""
			queue_redraw()
			return true
		target_pos = waypoint
		has_target = true
		explore_intent_text = "Idę do celu"
	else:
		var best_drop_d: float = 1e12
		var best_drop: LootDrop = null
		for d_var in drops:
			var drop: LootDrop = d_var as LootDrop
			if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
				continue
			var d_drop: float = position.distance_to(drop.position)
			if d_drop < best_drop_d:
				best_drop_d = d_drop
				target_pos = drop.position
				has_target = true
				best_drop = drop
		if best_drop != null:
			var drop_name: String = "Łup"
			if best_drop.item != null and not best_drop.item.display_name.is_empty():
				drop_name = best_drop.item.display_name
			explore_intent_text = "Idę po: %s" % drop_name

		if not has_target:
			var best_enemy_d: float = 1e12
			var best_enemy: Enemy = null
			var boss_enemy: Enemy = null
			for e_var in enemies:
				var en: Enemy = e_var as Enemy
				if en == null or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
					continue
				if en.archetype == Enemy.Archetype.BOAR_BOSS:
					if boss_enemy == null:
						boss_enemy = en
					continue
				var d_en: float = position.distance_to(en.position)
				if d_en < best_enemy_d:
					best_enemy_d = d_en
					target_pos = en.position
					has_target = true
					best_enemy = en
			if not has_target and boss_enemy != null:
				target_pos = boss_enemy.position
				has_target = true
				best_enemy = boss_enemy
			if best_enemy != null:
				var en_name: String = best_enemy.display_name if not best_enemy.display_name.is_empty() else "Wróg"
				explore_intent_text = "Idę do: %s" % en_name

	var spd: float = 64.0 + maxf(0.0, move_speed_stat - 3.0) * 6.0
	if has_target:
		var to_t: Vector2 = target_pos - position
		var dist: float = to_t.length()
		if dist > 2.0:
			var dir: Vector2 = to_t / dist
			aim_dir = dir
			var desired_vel: Vector2 = dir * spd
			velocity = velocity.move_toward(desired_vel, maxf(360.0, spd * 6.0) * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)

	position += velocity * delta
	if velocity.length() > 6.0:
		_walk_phase += velocity.length() * delta * 0.14
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = 0.18
			_dust_puffs.append({
				"pos": position + Vector2(randf_range(-5.0, 5.0), 14.0),
				"vel": -velocity.normalized() * 12.0 + Vector2(randf_range(-5.0, 5.0), -4.0),
				"life": 0.30,
				"max_life": 0.30,
				"r": randf_range(2.2, 3.6),
			})
	else:
		_idle_breath_t += delta * 2.6

	for obs_var in obstacles:
		var obs_rect: Rect2
		if obs_var is Rect2:
			obs_rect = (obs_var as Rect2).grow(24.0)
		elif obs_var is Object and is_instance_valid(obs_var) and obs_var.has_method("get_rect"):
			if "hp" in obs_var and float(obs_var.get("hp")) <= 0.0:
				continue
			obs_rect = (obs_var.get_rect() as Rect2).grow(24.0)
		else:
			continue
		if obs_rect.has_point(position):
			var d_left: float = absf(position.x - obs_rect.position.x)
			var d_right: float = absf(obs_rect.end.x - position.x)
			var d_top: float = absf(position.y - obs_rect.position.y)
			var d_bot: float = absf(obs_rect.end.y - position.y)
			var m: float = minf(minf(d_left, d_right), minf(d_top, d_bot))
			if m == d_left:
				position.x = obs_rect.position.x
				velocity.x = minf(velocity.x, 0.0)
			elif m == d_right:
				position.x = obs_rect.end.x
				velocity.x = maxf(velocity.x, 0.0)
			elif m == d_top:
				position.y = obs_rect.position.y
				velocity.y = minf(velocity.y, 0.0)
			else:
				position.y = obs_rect.end.y
				velocity.y = maxf(velocity.y, 0.0)

	var pad: float = get_hit_radius() + 4.0
	position.x = clampf(position.x, bounds_left + pad, bounds_right - pad)
	position.y = clampf(position.y, bounds_top + pad, bounds_bottom - pad)
	queue_redraw()
	if using_waypoint and position.distance_to(waypoint) <= 18.0:
		return true
	return false


func step_advance_to(delta: float, dest: Vector2) -> bool:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta * 4.4)
	for i in range(_afterimages.size() - 1, -1, -1):
		var entry: Dictionary = _afterimages[i]
		entry["life"] = float(entry["life"]) - delta
		if float(entry["life"]) <= 0.0:
			_afterimages.remove_at(i)
	for i in range(_dust_puffs.size() - 1, -1, -1):
		var puff: Dictionary = _dust_puffs[i]
		puff["life"] = float(puff["life"]) - delta
		puff["pos"] = (puff["pos"] as Vector2) + (puff["vel"] as Vector2) * delta
		if float(puff["life"]) <= 0.0:
			_dust_puffs.remove_at(i)

	var to_dest: Vector2 = dest - position
	var dist: float = to_dest.length()
	if dist <= 12.0:
		position = dest
		velocity = Vector2.ZERO
		aim_dir = Vector2.UP
		_cape_dir = _cape_dir.lerp(Vector2.DOWN, clampf(delta * 8.0, 0.0, 1.0))
		if _cape_dir.length_squared() > 0.001:
			_cape_dir = _cape_dir.normalized()
		queue_redraw()
		return true

	var dir: Vector2 = to_dest / dist
	var march_spd: float = maxf(move_speed, 78.0)
	velocity = dir * march_spd
	position += velocity * delta
	aim_dir = dir
	_walk_phase += march_spd * delta * 0.11
	_dust_timer -= delta
	if _dust_timer <= 0.0:
		_dust_timer = 0.16
		_dust_puffs.append({
			"pos": position + Vector2(randf_range(-6.0, 6.0), 14.0),
			"vel": -dir * 12.0 + Vector2(randf_range(-6.0, 6.0), -4.0),
			"life": 0.32,
			"max_life": 0.32,
			"r": randf_range(2.6, 4.2),
		})

	_cape_dir = _cape_dir.lerp(-dir, clampf(delta * 10.0, 0.0, 1.0))
	if _cape_dir.length_squared() > 0.001:
		_cape_dir = _cape_dir.normalized()
	queue_redraw()
	return false


static func draw_chicken_sprite(
	canvas: CanvasItem,
	center: Vector2,
	scale_f: float,
	facing_right: bool = true,
	is_hit: bool = false,
	anim_t: float = 0.0,
	has_shield: bool = false,
	has_fire: bool = false,
	has_weapon_visual: bool = false,
	has_helm_visual: bool = false,
	mood: String = "normal"
) -> void:
	var sx: float = scale_f if facing_right else -scale_f
	var sy: float = scale_f
	var outline := Color(0.173, 0.118, 0.086, 1.0) # #2C1E16
	var body_white := Color(1.0, 0.99, 0.96, 1.0) if is_hit else Color(1.0, 0.976, 0.922, 1.0) # #FFF9EB
	var belly_shade := Color(0.99, 0.94, 0.90, 1.0) if is_hit else Color(0.929, 0.878, 0.784, 1.0) # #EDE0C8
	var comb_red := Color(0.98, 0.72, 0.72, 1.0) if is_hit else Color(0.878, 0.231, 0.247, 1.0) # #E03B3F
	var comb_dark := Color(0.68, 0.14, 0.16, 1.0)
	var beak_orange := Color(0.949, 0.600, 0.122, 1.0) # #F2991F
	var beak_shade := Color(0.80, 0.44, 0.08, 1.0)
	var cheek_pink := Color(0.98, 0.62, 0.64, 0.72)
	var sky_blue := Color(0.32, 0.74, 0.98, 1.0)

	var bob_y: float = absf(sin(anim_t)) * -3.2
	var foot_bob_l: float = sin(anim_t) * 4.2
	var foot_bob_r: float = -sin(anim_t) * 4.2
	var wing_flap: float = sin(anim_t * 1.6) * 3.8
	var tail_wag: float = sin(anim_t * 1.3) * 2.2
	var lw: float = maxf(1.8, 2.6 * scale_f)

	var pt := func(x: float, y: float) -> Vector2:
		return center + Vector2(x * sx, (y + bob_y) * sy)

	# Cheerful sky-blue bubble aura (shield)
	if has_shield:
		canvas.draw_circle(center + Vector2(0.0, 1.0 * sy), 33.0 * sy, Color(sky_blue.r, sky_blue.g, sky_blue.b, 0.16))
		canvas.draw_arc(center + Vector2(0.0, 1.0 * sy), 33.0 * sy, 0.0, TAU, 36, Color(sky_blue.r, sky_blue.g, sky_blue.b, 0.85), 2.8 * sy)
		canvas.draw_arc(center + Vector2(0.0, 1.0 * sy), 28.5 * sy, -2.3, -1.2, 12, Color(1.0, 1.0, 1.0, 0.75), 2.4 * sy)

	# Warm cartoon flame aura (fire)
	if has_fire:
		for fi in 7:
			var ang: float = anim_t * 0.9 + float(fi) * (TAU / 7.0)
			var ep: Vector2 = center + Vector2(cos(ang) * 27.0 * scale_f, (sin(ang) * 22.0 - 2.0) * sy)
			canvas.draw_circle(ep, 5.2 * sy, Color(0.98, 0.44, 0.12, 0.75))
			canvas.draw_circle(ep + Vector2(0.0, -1.5 * sy), 2.8 * sy, Color(1.0, 0.86, 0.28, 0.95))

	# Bouncy orange clawed feet
	for foot_idx in 2:
		var fx: float = -7.5 if foot_idx == 0 else 6.5
		var fy_off: float = foot_bob_l if foot_idx == 0 else foot_bob_r
		var ankle: Vector2 = center + Vector2(fx * sx, (15.0 + bob_y * 0.4) * sy)
		var foot_base: Vector2 = center + Vector2((fx + 1.5) * sx, (24.0 + fy_off * 0.65) * sy)
		canvas.draw_line(ankle, foot_base, outline, 4.4 * sy)
		canvas.draw_line(ankle, foot_base, beak_orange, 2.4 * sy)
		var toe_f: Vector2 = foot_base + Vector2(7.0 * sx, 1.2 * sy)
		var toe_m: Vector2 = foot_base + Vector2(4.5 * sx, 3.8 * sy)
		var toe_b: Vector2 = foot_base + Vector2(-4.5 * sx, 2.0 * sy)
		for toe: Vector2 in [toe_f, toe_m, toe_b]:
			canvas.draw_line(foot_base, toe, outline, 3.6 * sy)
			canvas.draw_line(foot_base, toe, beak_orange, 1.9 * sy)
		if has_weapon_visual:
			var spur_tip: Vector2 = ankle + Vector2(-7.5 * sx, 1.5 * sy)
			canvas.draw_line(ankle + Vector2(0.0, 3.0 * sy), spur_tip, outline, 3.2 * sy)
			canvas.draw_line(ankle + Vector2(0.0, 3.0 * sy), spur_tip, Color(1.0, 0.88, 0.35, 1.0), 1.8 * sy)

	# Silly fluffy tail feathers
	var tail_poly := PackedVector2Array([
		pt.call(-12.0, 2.0),
		pt.call(-25.0, -11.0 + tail_wag),
		pt.call(-20.0, -3.5 + tail_wag * 0.6),
		pt.call(-29.0, -3.0 + tail_wag * 0.4),
		pt.call(-21.5, 3.5),
		pt.call(-26.0, 8.0 - tail_wag * 0.4),
		pt.call(-12.5, 10.5),
	])
	canvas.draw_colored_polygon(tail_poly, belly_shade)
	var tail_out := tail_poly.duplicate()
	tail_out.append(tail_poly[0])
	canvas.draw_polyline(tail_out, outline, lw, true)

	# Plump pear-shaped creamy-white body
	var body_poly := PackedVector2Array([
		pt.call(-16.0, 6.0),
		pt.call(-14.5, -5.5),
		pt.call(-8.0, -13.5),
		pt.call(5.0, -14.5),
		pt.call(14.0, -6.0),
		pt.call(17.0, 6.0),
		pt.call(12.5, 16.5),
		pt.call(0.0, 19.5),
		pt.call(-12.5, 16.5),
	])
	canvas.draw_colored_polygon(body_poly, body_white)
	# Warm belly shade
	var belly_poly := PackedVector2Array([
		pt.call(-11.0, 5.0),
		pt.call(-4.0, 10.0),
		pt.call(8.0, 10.0),
		pt.call(14.0, 4.0),
		pt.call(12.0, 15.5),
		pt.call(0.0, 18.5),
		pt.call(-11.5, 15.0),
	])
	canvas.draw_colored_polygon(belly_poly, belly_shade)
	var body_out := body_poly.duplicate()
	body_out.append(body_poly[0])
	canvas.draw_polyline(body_out, outline, lw, true)

	# Plump round head
	var head_c: Vector2 = pt.call(4.5, -14.0)
	canvas.draw_circle(head_c, 13.0 * sy, body_white)
	canvas.draw_arc(head_c, 13.0 * sy, 0.0, TAU, 28, outline, lw)

	# Floppy oversized bright-red comb
	var comb_poly := PackedVector2Array([
		pt.call(-3.0, -23.0),
		pt.call(-5.5, -31.5),
		pt.call(0.5, -28.0),
		pt.call(3.5, -35.0),
		pt.call(7.5, -28.0),
		pt.call(12.5, -31.5),
		pt.call(11.5, -22.5),
	])
	canvas.draw_colored_polygon(comb_poly, comb_red)
	var comb_out := comb_poly.duplicate()
	comb_out.append(comb_poly[0])
	canvas.draw_polyline(comb_out, outline, lw * 0.92, true)

	# Optional cracked white eggshell hat
	if has_helm_visual:
		var shell_poly := PackedVector2Array([
			pt.call(-7.0, -17.0),
			pt.call(-5.0, -26.5),
			pt.call(4.5, -30.0),
			pt.call(14.5, -26.0),
			pt.call(17.0, -17.0),
			pt.call(12.0, -19.8),
			pt.call(8.0, -16.5),
			pt.call(4.0, -19.8),
			pt.call(0.0, -16.5),
			pt.call(-3.5, -19.5),
		])
		canvas.draw_colored_polygon(shell_poly, Color(0.99, 0.98, 0.94, 1.0))
		var shell_out := shell_poly.duplicate()
		shell_out.append(shell_poly[0])
		canvas.draw_polyline(shell_out, outline, lw * 0.95, true)

	# Red bouncy wattle
	var wattle_c: Vector2 = pt.call(13.0, -6.0)
	canvas.draw_circle(wattle_c, 4.2 * sy, comb_dark)
	canvas.draw_circle(wattle_c + Vector2(0.4 * sx, -0.5 * sy), 3.3 * sy, comb_red)
	canvas.draw_arc(wattle_c, 4.2 * sy, 0.0, TAU, 14, outline, lw * 0.85)

	# Chunky bright-orange beak
	var beak_poly := PackedVector2Array([
		pt.call(13.5, -15.5),
		pt.call(26.5, -12.0),
		pt.call(24.5, -8.5),
		pt.call(13.5, -8.0),
	])
	canvas.draw_colored_polygon(beak_poly, beak_orange)
	var beak_low := PackedVector2Array([
		pt.call(13.5, -11.5),
		pt.call(24.5, -10.5),
		pt.call(24.0, -8.5),
		pt.call(13.5, -8.0),
	])
	canvas.draw_colored_polygon(beak_low, beak_shade)
	var beak_out := beak_poly.duplicate()
	beak_out.append(beak_poly[0])
	canvas.draw_polyline(beak_out, outline, lw * 0.95, true)
	if has_weapon_visual:
		canvas.draw_line(pt.call(17.0, -14.0), pt.call(24.0, -12.0), Color(1.0, 0.96, 0.65, 0.95), 2.0 * sy)

	# Rosy pink cheek dot
	canvas.draw_circle(pt.call(4.0, -8.5), 3.6 * sy, cheek_pink)

	# TWO HUGE expressive white cartoon eyes
	var eye_scale: float = 1.16 if mood == "hurt" else 1.0
	var far_eye_c: Vector2 = pt.call(12.2, -16.2)
	var near_eye_c: Vector2 = pt.call(4.8, -15.2)
	var far_r: float = 4.5 * sy * eye_scale
	var near_r: float = 5.4 * sy * eye_scale

	# Far eye
	canvas.draw_circle(far_eye_c, far_r, Color(1.0, 1.0, 1.0, 1.0))
	canvas.draw_arc(far_eye_c, far_r, 0.0, TAU, 20, outline, lw * 0.9)
	var far_pupil_r: float = 1.6 * sy if mood == "hurt" else 2.4 * sy
	var far_pupil_c: Vector2 = far_eye_c + Vector2(1.1 * sx, 0.2 * sy)
	canvas.draw_circle(far_pupil_c, far_pupil_r, outline)
	canvas.draw_circle(far_pupil_c + Vector2(-0.6 * sx, -0.8 * sy), 1.0 * sy, Color(1.0, 1.0, 1.0, 1.0))

	# Near eye
	canvas.draw_circle(near_eye_c, near_r, Color(1.0, 1.0, 1.0, 1.0))
	canvas.draw_arc(near_eye_c, near_r, 0.0, TAU, 22, outline, lw * 0.95)
	var near_pupil_r: float = 1.9 * sy if mood == "hurt" else 2.9 * sy
	var near_pupil_c: Vector2 = near_eye_c + Vector2(1.4 * sx, 0.2 * sy)
	canvas.draw_circle(near_pupil_c, near_pupil_r, outline)
	canvas.draw_circle(near_pupil_c + Vector2(-0.8 * sx, -1.0 * sy), 1.25 * sy, Color(1.0, 1.0, 1.0, 1.0))
	canvas.draw_circle(near_pupil_c + Vector2(0.8 * sx, 0.9 * sy), 0.65 * sy, Color(1.0, 1.0, 1.0, 0.85))

	# Mood eyebrows
	if mood == "attack":
		canvas.draw_line(pt.call(0.5, -21.0), pt.call(8.0, -18.5), outline, 2.4 * sy)
		canvas.draw_line(pt.call(10.0, -19.0), pt.call(16.0, -21.2), outline, 2.2 * sy)
	elif mood == "hurt":
		canvas.draw_line(pt.call(0.5, -20.0), pt.call(7.0, -22.2), outline, 2.0 * sy)
		canvas.draw_line(pt.call(10.0, -22.2), pt.call(15.5, -20.2), outline, 2.0 * sy)

	# Expressive flapping wing
	var wing_poly := PackedVector2Array([
		pt.call(-9.0, -3.0 + wing_flap * 0.35),
		pt.call(3.5, -2.5 + wing_flap * 0.2),
		pt.call(7.5, 6.0 + wing_flap),
		pt.call(1.0, 11.0 + wing_flap),
		pt.call(-12.5, 7.0 + wing_flap * 0.6),
	])
	canvas.draw_colored_polygon(wing_poly, belly_shade)
	var wing_inner := PackedVector2Array([
		pt.call(-6.5, -0.5 + wing_flap * 0.3),
		pt.call(2.0, 0.0 + wing_flap * 0.2),
		pt.call(3.5, 6.0 + wing_flap * 0.8),
		pt.call(-7.5, 5.0 + wing_flap * 0.5),
	])
	canvas.draw_colored_polygon(wing_inner, body_white)
	var wing_out := wing_poly.duplicate()
	wing_out.append(wing_poly[0])
	canvas.draw_polyline(wing_out, outline, lw * 0.95, true)


func _draw() -> void:
	if _invuln_timer > 0.0 and int(_invuln_timer * 18.0) % 2 == 1 and _roll_timer <= 0.0:
		modulate.a = 0.45
	else:
		modulate.a = 1.0

	# Soft sunlit grass shadow
	draw_circle(Vector2(2.0, 21.0), 21.0, Color(0.12, 0.24, 0.10, 0.26))
	draw_circle(Vector2(1.0, 19.0), 15.0, Color(0.10, 0.20, 0.08, 0.18))

	# Footstep dust puffs
	for puff: Dictionary in _dust_puffs:
		var p_rel: Vector2 = (puff["pos"] as Vector2) - position
		var p_a: float = clampf(float(puff["life"]) / float(puff["max_life"]), 0.0, 1.0) * (0.55 if bool(puff.get("bright", false)) else 0.35)
		var p_col: Color = Color(0.95, 0.84, 0.48, p_a) if bool(puff.get("bright", false)) else Color(0.88, 0.85, 0.76, p_a)
		draw_circle(p_rel, float(puff["r"]), p_col)
		draw_arc(p_rel, float(puff["r"]), 0.0, TAU, 10, Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, p_a * 0.65), 1.2)

	var anim_phase: float = _walk_phase if velocity.length() > 6.0 else _idle_breath_t * 0.5
	var chicken_mood: String = "hurt" if _flash_timer > 0.0 else ("attack" if _attack_anim > 0.0 else "normal")
	draw_chicken_sprite(
		self,
		Vector2.ZERO,
		0.95,
		aim_dir.x >= -0.05,
		_flash_timer > 0.0,
		anim_phase,
		has_aegis_shield or temp_shield_timer > 0.0,
		fire_imbue_charges > 0,
		has_weapon,
		has_helm,
		chicken_mood
	)

	# Clean green/red HP bar when damaged
	if hp < max_hp:
		var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		var bar_col: Color = Color(0.88, 0.24, 0.25, 1.0) if hp_ratio <= 0.35 else Color(0.28, 0.78, 0.34, 1.0)
		draw_rect(Rect2(-24.0, 30.0, 48.0, 6.0), Color(0.12, 0.10, 0.09, 0.92), true)
		draw_rect(Rect2(-24.0, 30.0, 48.0 * hp_ratio, 6.0), bar_col, true)
		draw_rect(Rect2(-24.0, 30.0, 48.0, 6.0), EDGE_COLOR, false, 1.6)

	# Tiny rounded speech/intent pill above Kura when exploring
	if not explore_intent_text.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var fsize: int = 10
			var sz: Vector2 = font.get_string_size(explore_intent_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			var pill_w: float = maxf(44.0, sz.x + 14.0)
			var pill_h: float = 18.0
			var pill_rect := Rect2(-pill_w * 0.5, -52.0, pill_w, pill_h)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1.0, 0.976, 0.922, 0.95)
			sb.border_color = EDGE_COLOR
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(8)
			draw_style_box(sb, pill_rect)
			draw_string(font, Vector2(-pill_w * 0.5, -52.0 + 13.0), explore_intent_text, HORIZONTAL_ALIGNMENT_CENTER, pill_w, fsize, EDGE_COLOR)
