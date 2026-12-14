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

enum Stance { AGGRESSIVE, BALANCED, DEFENSIVE }

const EDGE_COLOR: Color = Color(0.10, 0.11, 0.14, 0.85)
const IVORY: Color = Color(0.863, 0.898, 0.949, 1.0)
const STEEL: Color = Color(0.520, 0.596, 0.706, 1.0)
const DARK_STEEL: Color = Color(0.22, 0.26, 0.35, 1.0)
const GOLD: Color = Color(0.886, 0.706, 0.314, 1.0)
const CAPE_CRIMSON: Color = Color(0.686, 0.204, 0.255, 1.0)
const SHIELD_AZURE: Color = Color(0.22, 0.42, 0.68, 1.0)

var bounds_left: float = 22.0
var bounds_right: float = 838.0
var bounds_top: float = -420.0
var bounds_bottom: float = 660.0

var max_hp: float = 10.0
var hp: float = 10.0
var attack_damage: float = 1.0
var move_speed_stat: float = 3.0
var move_speed: float = 42.0
var attack_range: float = 54.0
var attack_interval: float = 1.05
var cleave_arc_deg: float = 85.0
var body_radius: float = 34.0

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


func get_paddle_rect() -> Rect2:
	return Rect2(position - Vector2(body_radius, body_radius), Vector2(body_radius * 2.0, body_radius * 2.0))


func heal(amount: float) -> float:
	var prev: float = hp
	hp = minf(max_hp, hp + amount)
	queue_redraw()
	return hp - prev


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0 or _roll_timer > 0.0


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

		if not did_evade:
			# Priority B: Pick up nearby floor LootDrop
			var nearest_drop: LootDrop = null
			var best_d_d2: float = 420.0 * 420.0
			for d_var in drops:
				var dr: LootDrop = d_var as LootDrop
				if dr != null and is_instance_valid(dr):
					var dd2: float = position.distance_squared_to(dr.position)
					if dd2 < best_d_d2 or dr.infinite_lifetime:
						if dd2 < best_d_d2 or nearest_drop == null:
							best_d_d2 = dd2
							nearest_drop = dr

			if nearest_drop != null:
				var to_drop: Vector2 = nearest_drop.position - position
				if to_drop.length_squared() > 4.0:
					desired_dir = to_drop.normalized()
					aim_dir = desired_dir
			elif has_target:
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


func _draw() -> void:
	if _invuln_timer > 0.0 and int(_invuln_timer * 18.0) % 2 == 1 and _roll_timer <= 0.0:
		modulate.a = 0.45
	else:
		modulate.a = 1.0

	# Soft lantern floor glow beneath the Knight
	draw_circle(Vector2(0.0, 4.0), 76.0, Color(0.95, 0.78, 0.44, 0.055))
	draw_circle(Vector2(0.0, 4.0), 48.0, Color(0.95, 0.80, 0.50, 0.08))

	# Footstep dust puffs
	for puff: Dictionary in _dust_puffs:
		var p_rel: Vector2 = (puff["pos"] as Vector2) - position
		var p_a: float = clampf(float(puff["life"]) / float(puff["max_life"]), 0.0, 1.0) * (0.55 if bool(puff.get("bright", false)) else 0.30)
		var p_col: Color = Color(1.0, 0.90, 0.58, p_a) if bool(puff.get("bright", false)) else Color(0.70, 0.74, 0.82, p_a)
		draw_circle(p_rel, float(puff["r"]), p_col)

	# Dodge Roll afterimages
	for entry: Dictionary in _afterimages:
		var rel: Vector2 = (entry["pos"] as Vector2) - position
		var a: float = clampf(float(entry["life"]) / 0.18, 0.0, 1.0) * 0.32
		draw_circle(rel, body_radius * 0.85, Color(IVORY.r, IVORY.g, IVORY.b, a))

	# Engraved circular tabletop miniature base (r = 32px) with brass outer bevel & stance rim
	var base_center := Vector2(0.0, 10.0)
	var base_r: float = 32.0
	var base_fill := Color(0.18, 0.17, 0.16, 0.96)
	var base_rim := Color(0.74, 0.58, 0.30, 0.92)
	if stance == Stance.AGGRESSIVE:
		base_fill = Color(0.28, 0.13, 0.14, 0.96)
		base_rim = Color(0.84, 0.34, 0.24, 0.94)
	elif stance == Stance.DEFENSIVE:
		base_fill = Color(0.13, 0.18, 0.27, 0.96)
		base_rim = Color(0.42, 0.66, 0.88, 0.94)
	draw_circle(base_center + Vector2(0.0, 5.0), base_r + 2.5, Color(0.02, 0.025, 0.04, 0.58))
	draw_circle(base_center, base_r, base_fill)
	draw_arc(base_center, base_r, 0.0, TAU, 36, base_rim, 2.4)
	draw_arc(base_center, base_r - 3.5, 0.0, TAU, 32, Color(GOLD.r, GOLD.g, GOLD.b, 0.38), 1.2)
	draw_arc(base_center, base_r - 7.0, 0.0, TAU, 28, Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, 0.72), 1.1)

	# Auto Shield & Buckler temporary shield rings
	if has_aegis_shield:
		draw_arc(Vector2.ZERO, body_radius + 7.5, 0.0, TAU, 36, Color(GOLD.r, GOLD.g, GOLD.b, 0.72), 2.2)
	if temp_shield_timer > 0.0:
		draw_arc(Vector2.ZERO, body_radius + 11.5, 0.0, TAU, 36, Color(0.36, 0.76, 0.96, 0.80), 2.2)
	if temp_atk_timer > 0.0:
		draw_arc(Vector2.ZERO, body_radius + 4.5, 0.0, TAU, 32, Color(0.95, 0.68, 0.26, 0.52), 1.6)

	var fwd: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.UP
	var right := Vector2(-fwd.y, fwd.x)

	# Two-tone crimson-burgundy flowing cape (anchored to cape_perp so polygon triangulation NEVER fails)
	var cape_vec: Vector2 = _cape_dir.normalized() if _cape_dir.length_squared() > 0.01 else Vector2.DOWN
	var cape_perp := Vector2(-cape_vec.y, cape_vec.x)
	var cape_sway: float = sin(_walk_phase * 1.4) * 4.5 if velocity.length() > 8.0 else 0.0
	var cape_origin := Vector2(0.0, -4.0)
	var cape_outer := PackedVector2Array([
		cape_origin - cape_perp * 13.0 - cape_vec * 2.0,
		cape_origin + cape_perp * 13.0 - cape_vec * 2.0,
		cape_origin + cape_vec * 31.0 + cape_perp * (16.5 + cape_sway),
		cape_origin + cape_vec * 34.5 + cape_perp * cape_sway,
		cape_origin + cape_vec * 31.0 - cape_perp * (16.5 - cape_sway),
	])
	draw_colored_polygon(cape_outer, CAPE_CRIMSON.darkened(0.24))
	var cape_inner := PackedVector2Array([
		cape_origin - cape_perp * 9.0 - cape_vec * 1.0,
		cape_origin + cape_perp * 9.0 - cape_vec * 1.0,
		cape_origin + cape_vec * 27.5 + cape_perp * (11.5 + cape_sway * 0.85),
		cape_origin + cape_vec * 30.5 + cape_perp * (cape_sway * 0.85),
		cape_origin + cape_vec * 27.5 - cape_perp * (11.5 - cape_sway * 0.85),
	])
	draw_colored_polygon(cape_inner, CAPE_CRIMSON)
	var cape_out := cape_outer.duplicate()
	cape_out.append(cape_outer[0])
	draw_polyline(cape_out, EDGE_COLOR, 1.3, true)

	# Stepping steel boots (with antique gold trim if boots equipped)
	var stride: float = sin(_walk_phase) * 6.5 if velocity.length() > 6.0 else 0.0
	var boot_l: Vector2 = Vector2(-10.5, 19.0) + fwd * stride
	var boot_r: Vector2 = Vector2(10.5, 19.0) - fwd * stride
	draw_circle(boot_l, 5.8, GOLD if has_boots else DARK_STEEL)
	draw_arc(boot_l, 5.8, 0.0, TAU, 14, EDGE_COLOR, 1.3)
	draw_circle(boot_r, 5.8, GOLD if has_boots else DARK_STEEL)
	draw_arc(boot_r, 5.8, 0.0, TAU, 14, EDGE_COLOR, 1.3)

	# Layered steel cuirass + segmented faulds
	var is_hit: bool = _flash_timer > 0.0
	var torso_fill: Color = Color.WHITE if is_hit else STEEL
	var torso_hi: Color = Color.WHITE if is_hit else IVORY
	var torso_dark: Color = Color.WHITE if is_hit else DARK_STEEL

	# Segmented faulds (lower waist armor plates)
	for f_i in 3:
		var fy: float = 9.0 + float(f_i) * 3.8
		var fw: float = 15.0 - float(f_i) * 1.6
		var fauld_rect := Rect2(-fw, fy, fw * 2.0, 4.2)
		draw_rect(fauld_rect, torso_dark if f_i % 2 == 1 else torso_fill, true)
		draw_rect(fauld_rect, EDGE_COLOR, false, 1.1)

	var inner_body := PackedVector2Array([
		Vector2(-19.0, -7.0), Vector2(19.0, -7.0),
		Vector2(15.2, 13.0), Vector2(-15.2, 13.0),
	])
	draw_colored_polygon(inner_body, torso_fill)
	var body_out := inner_body.duplicate()
	body_out.append(inner_body[0])
	draw_polyline(body_out, EDGE_COLOR, 1.3, true)
	# Upper breastplate bevel highlight
	var chest_hi := PackedVector2Array([
		Vector2(-16.5, -6.0), Vector2(16.5, -6.0),
		Vector2(13.5, 3.0), Vector2(-13.5, 3.0),
	])
	draw_colored_polygon(chest_hi, torso_hi)
	# Antique gold belt & center ridge
	draw_line(Vector2(0.0, -5.5), Vector2(0.0, 12.5), GOLD if has_armor else Color(IVORY.r, IVORY.g, IVORY.b, 0.72), 2.2)
	draw_line(Vector2(-15.2, 10.0), Vector2(15.2, 10.0), GOLD, 2.2)
	draw_rect(Rect2(-3.2, 7.5, 6.4, 5.0), GOLD, true)
	draw_rect(Rect2(-3.2, 7.5, 6.4, 5.0), EDGE_COLOR, false, 1.0)

	# Fluted Pauldrons
	for side_x: float in [-21.5, 21.5]:
		var p_pos := Vector2(side_x, -3.5)
		draw_circle(p_pos, 8.2, torso_hi)
		draw_arc(p_pos, 8.2, 0.0, TAU, 18, EDGE_COLOR, 1.3)
		draw_arc(p_pos, 6.0, PI * 0.85, TAU * 0.98, 12, GOLD, 1.6)
		draw_arc(p_pos, 3.6, PI * 0.90, TAU * 0.95, 10, torso_dark, 1.2)

	# Sculpted Heater Kite Shield + heraldic emblem (drawn when has_offhand or has_armor)
	if has_offhand or has_armor:
		var shield_center: Vector2 = Vector2(-24.5, 5.0)
		var shield_in := PackedVector2Array([
			shield_center + Vector2(-7.5, -10.5),
			shield_center + Vector2(7.5, -10.5),
			shield_center + Vector2(7.5, 2.2),
			shield_center + Vector2(0.0, 13.5),
			shield_center + Vector2(-7.5, 2.2),
		])
		draw_colored_polygon(shield_in, SHIELD_AZURE)
		var shield_out := shield_in.duplicate()
		shield_out.append(shield_in[0])
		draw_polyline(shield_out, GOLD, 1.8, true)
		draw_polyline(shield_out, EDGE_COLOR, 1.1, true)
		# Heraldic chevron & vertical bar
		draw_line(shield_center + Vector2(0.0, -8.5), shield_center + Vector2(0.0, 11.2), GOLD, 1.8)
		draw_polyline(PackedVector2Array([
			shield_center + Vector2(-5.4, -3.0),
			shield_center + Vector2(0.0, 3.2),
			shield_center + Vector2(5.4, -3.0),
		]), GOLD, 2.0, true)

	# Detailed Longsword with gold crossguard & blade fuller (or armored gauntlet)
	var swing_t: float = _attack_anim
	var hand_base: Vector2 = right * 22.0 + fwd * 6.0
	if has_weapon:
		var base_angle: float = fwd.angle()
		var swing_offset: float = 0.0
		if swing_t > 0.0:
			var prog: float = 1.0 - swing_t
			swing_offset = lerpf(-1.05 * _attack_swing_dir, 1.05 * _attack_swing_dir, prog)
		else:
			swing_offset = 0.36
		var sword_dir := Vector2.from_angle(base_angle + swing_offset)
		var sword_perp := Vector2(-sword_dir.y, sword_dir.x)
		var hilt: Vector2 = hand_base
		var tip: Vector2 = hilt + sword_dir * 46.0
		# Whetstone gold blade aura
		if temp_atk_timer > 0.0:
			draw_line(hilt + sword_dir * 2.0, tip + sword_dir * 4.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.52), 11.5)
		# Soft recessed edge + steel blade + ivory bevel + dark fuller groove
		draw_line(hilt - sword_dir * 4.5, tip + sword_dir * 2.0, EDGE_COLOR, 7.6)
		draw_line(hilt + sword_dir * 4.0, tip, STEEL, 5.2)
		draw_line(hilt + sword_dir * 5.0, tip - sword_dir * 2.0, IVORY, 2.4)
		draw_line(hilt + sword_dir * 6.0, hilt + sword_dir * 32.0, DARK_STEEL, 1.2)
		# Flint fire ember tip
		if fire_imbue_charges > 0:
			draw_circle(tip, 8.5, Color(1.0, 0.45, 0.12, 0.52))
			draw_circle(tip, 4.6, Color(1.0, 0.78, 0.25, 0.92))
		# Antique gold Crossguard & Pommel
		draw_line(hilt + sword_dir * 4.5 - sword_perp * 9.0, hilt + sword_dir * 4.5 + sword_perp * 9.0, EDGE_COLOR, 5.0)
		draw_line(hilt + sword_dir * 4.5 - sword_perp * 8.2, hilt + sword_dir * 4.5 + sword_perp * 8.2, GOLD, 3.2)
		draw_circle(hilt - sword_dir * 4.8, 3.4, GOLD)
		draw_arc(hilt - sword_dir * 4.8, 3.4, 0.0, TAU, 12, EDGE_COLOR, 1.2)
	else:
		# Bare-handed gauntlet punch
		var punch_ext: float = sin(swing_t * PI) * 14.0 if swing_t > 0.0 else 0.0
		var fist_pos: Vector2 = hand_base + fwd * punch_ext
		draw_circle(fist_pos, 6.2, IVORY)
		draw_arc(fist_pos, 6.2, 0.0, TAU, 14, EDGE_COLOR, 1.3)

	# Sculpted Knight Helm with metallic brow reflection, dark visor slit, golden-red plume
	var helm_pos := Vector2(0.0, -17.0)
	var plume_poly := PackedVector2Array([
		helm_pos + Vector2(-3.8, -21.0),
		helm_pos + Vector2(3.8, -21.0),
		helm_pos + Vector2(4.5, -14.5),
		helm_pos + Vector2(-4.5, -14.5),
	])
	draw_colored_polygon(plume_poly, CAPE_CRIMSON.lightened(0.15))
	var crest_poly := PackedVector2Array([
		helm_pos + Vector2(-3.2, -16.0),
		helm_pos + Vector2(3.2, -16.0),
		helm_pos + Vector2(2.4, -11.5),
		helm_pos + Vector2(-2.4, -11.5),
	])
	draw_colored_polygon(crest_poly, GOLD)
	var plume_out := plume_poly.duplicate()
	plume_out.append(plume_poly[0])
	draw_polyline(plume_out, EDGE_COLOR, 1.2, true)

	var helm_rect := Rect2(helm_pos.x - 13.5, helm_pos.y - 12.5, 27.0, 24.0)
	draw_rect(helm_rect, torso_hi, true)
	draw_rect(Rect2(helm_pos.x - 12.8, helm_pos.y - 12.0, 25.6, 5.5), Color(1.0, 1.0, 1.0, 0.45), true)
	draw_rect(Rect2(helm_pos.x - 13.5, helm_pos.y + 6.5, 27.0, 5.0), STEEL, true)
	draw_rect(helm_rect, EDGE_COLOR, false, 1.3)
	# Antique gold brow trim
	draw_line(Vector2(helm_pos.x - 12.8, helm_pos.y - 7.0), Vector2(helm_pos.x + 12.8, helm_pos.y - 7.0), GOLD, 2.2)
	# T-visor facing aim_dir
	var vx: float = clampf(fwd.x * 3.8, -4.5, 4.5)
	var vy: float = clampf(fwd.y * 2.5, -2.5, 2.5)
	draw_rect(Rect2(helm_pos.x - 9.8 + vx, helm_pos.y - 3.2 + vy, 19.6, 3.4), EDGE_COLOR, true)
	draw_rect(Rect2(helm_pos.x - 1.8 + vx, helm_pos.y - 3.2 + vy, 3.6, 11.2), EDGE_COLOR, true)

	# Wide melee slash arc VFX
	if swing_t > 0.20:
		var arc_alpha: float = clampf((swing_t - 0.20) / 0.80, 0.0, 1.0)
		var half_rad: float = deg_to_rad(cleave_arc_deg * 0.5) if has_weapon else deg_to_rad(34.0)
		var base_ang: float = fwd.angle()
		var arc_r: float = maxf(44.0, attack_range * 0.96)
		var slash_col := Color(1.0, 0.62, 0.22, arc_alpha * 0.92) if fire_imbue_charges > 0 else Color(0.98, 0.99, 1.0, arc_alpha * 0.92)
		var inner_slash := Color(GOLD.r, GOLD.g, GOLD.b, arc_alpha * 0.65) if (temp_atk_timer > 0.0 or has_weapon) else Color(0.65, 0.78, 0.96, arc_alpha * 0.55)
		draw_arc(Vector2.ZERO, arc_r, base_ang - half_rad, base_ang + half_rad, 24, slash_col, 4.8 if has_weapon else 3.2)
		draw_arc(Vector2.ZERO, arc_r - 9.0, base_ang - half_rad * 0.85, base_ang + half_rad * 0.85, 20, inner_slash, 2.5)

	# Clean thin HP bar under the base when damaged
	if hp < max_hp:
		var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-24.0, body_radius + 11.0, 48.0, 4.0), EDGE_COLOR, true)
		draw_rect(Rect2(-24.0, body_radius + 11.0, 48.0 * hp_ratio, 4.0), Color(0.84, 0.28, 0.34, 0.95), true)
