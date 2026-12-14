class_name Ball
extends Node2D

signal brick_hit(brick: Brick, hit_pos: Vector2, damage: float, is_crit: bool)
signal bumper_hit(brick: Brick, hit_pos: Vector2)
signal enemy_hit(enemy: Enemy, hit_pos: Vector2, damage: float, is_crit: bool)
signal hero_struck(hit_pos: Vector2)
signal wall_hit(hit_pos: Vector2)
signal pit_missed

const INK_COLOR: Color = Color(0.06, 0.07, 0.10, 1.0)
const CRIMSON: Color = Color(0.95, 0.96, 0.98, 1.0)
const GOLD: Color = Color(0.95, 0.79, 0.30, 1.0)
const ECHO_CYAN: Color = Color(0.45, 0.80, 0.98, 1.0)

var bounds_left: float = 22.0
var bounds_right: float = 838.0
var bounds_top: float = 68.0
var bounds_bottom: float = 702.0

var is_docked: bool = true
var is_intermission: bool = false
var is_empowered: bool = false
var is_echo_orb: bool = false
var echo_lifetime: float = 6.5
var base_pierce: int = 0
var pierce_remaining: int = 0

var velocity: Vector2 = Vector2(220.0, -400.0)
var base_radius: float = 11.0
var radius: float = 11.0
var speed: float = 460.0
var damage: float = 14.0
var crit_chance: float = 0.10
var crit_mult: float = 1.80
var core_color: Color = CRIMSON

var _trail: Line2D = null
var _trail_points: PackedVector2Array = PackedVector2Array()
var _hit_flash: float = 0.0
var _orbit_angle: float = 0.0
var _hero_hit_cooldown: float = 0.0


func _ready() -> void:
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.width = 16.0
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	var width_curve := Curve.new()
	width_curve.add_point(Vector2(0.0, 0.12))
	width_curve.add_point(Vector2(1.0, 1.0))
	_trail.width_curve = width_curve
	_refresh_trail_gradient()
	add_child(_trail)


func setup_echo(p_pos: Vector2, p_dir: Vector2, stats: HeroStats) -> void:
	is_echo_orb = true
	is_docked = false
	is_intermission = false
	is_empowered = false
	echo_lifetime = 6.5
	position = p_pos
	apply_stats(stats)
	radius = base_radius * stats.orb_size_mult * 0.82
	damage = stats.orb_damage * 0.72
	velocity = p_dir.normalized() * (stats.orb_speed * 1.10)
	_refresh_trail_gradient()


func apply_stats(stats: HeroStats) -> void:
	speed = stats.orb_speed
	damage = stats.orb_damage * (0.72 if is_echo_orb else 1.0)
	crit_chance = stats.crit_chance
	crit_mult = stats.crit_mult
	base_pierce = stats.pierce_count
	radius = base_radius * stats.orb_size_mult * (0.82 if is_echo_orb else 1.0)
	if is_echo_orb:
		core_color = ECHO_CYAN
	else:
		match stats.highest_rarity:
			ItemData.Rarity.NORMAL:
				core_color = CRIMSON
			ItemData.Rarity.MAGIC:
				core_color = Color(0.32, 0.68, 1.0, 1.0)
			ItemData.Rarity.RARE:
				core_color = GOLD
			ItemData.Rarity.UNIQUE:
				core_color = Color(1.0, 0.44, 0.16, 1.0)
	if not is_docked and not is_intermission and velocity.length_squared() > 0.01:
		var spd: float = speed * (1.22 if is_empowered else 1.0)
		velocity = velocity.normalized() * spd
	_refresh_trail_gradient()
	queue_redraw()


func _refresh_trail_gradient() -> void:
	if _trail == null:
		return
	var col: Color = ECHO_CYAN if is_echo_orb else (GOLD if is_empowered else core_color)
	_trail.width = radius * (1.9 if is_empowered else 1.4)
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.set_color(1, Color(col.r, col.g, col.b, 0.75))
	_trail.gradient = grad


func dock_to_hero(hero: Hero) -> void:
	is_docked = true
	is_intermission = false
	is_empowered = false
	pierce_remaining = 0
	position = hero.position + Vector2(0.0, -hero.paddle_height * 0.5 - radius - 4.0)
	velocity = Vector2.ZERO
	_trail_points.clear()
	if _trail != null:
		_trail.clear_points()
	_refresh_trail_gradient()
	queue_redraw()


func set_intermission_orbit(active: bool) -> void:
	is_intermission = active
	if active:
		is_docked = false
		is_empowered = false
		pierce_remaining = 0
		_trail_points.clear()
		if _trail != null:
			_trail.clear_points()
	_refresh_trail_gradient()


func launch_auto(hero: Hero, target_dir: Vector2) -> void:
	if not is_docked:
		return
	is_docked = false
	is_intermission = false
	is_empowered = true
	pierce_remaining = base_pierce
	var dir: Vector2 = target_dir if target_dir.length_squared() > 0.05 else Vector2.UP
	if dir.y > -0.35:
		dir.y = -0.65
	dir = dir.rotated(randf_range(-0.18, 0.18)).normalized()
	velocity = dir * (speed * 1.02)
	hero.trigger_strike_arc(dir)
	_refresh_trail_gradient()


func apply_master_parry(hero: Hero, pierce_bonus: int) -> void:
	is_empowered = true
	pierce_remaining = 1 + pierce_bonus
	_hero_hit_cooldown = 0.22
	_hit_flash = 0.12
	var aim: Vector2 = hero.get_velocity_dir()
	if aim.length_squared() < 0.05:
		aim = hero.facing_dir
	if aim.length_squared() < 0.05:
		aim = Vector2.UP
	aim = aim.normalized()
	velocity = aim * (speed * 1.38)
	hero.trigger_parry_arc(aim)
	_refresh_trail_gradient()
	queue_redraw()


func step_physics(delta: float, hero: Hero, bricks: Array, enemies: Array) -> void:
	if is_echo_orb:
		echo_lifetime -= delta
		if echo_lifetime <= 0.0:
			queue_free()
			return
		modulate.a = clampf(echo_lifetime / 1.2, 0.0, 0.88)

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _hero_hit_cooldown > 0.0:
		_hero_hit_cooldown = maxf(0.0, _hero_hit_cooldown - delta)

	if is_intermission:
		_orbit_angle += delta * 2.4
		position = hero.position + Vector2(cos(_orbit_angle), sin(_orbit_angle)) * (hero.paddle_width * 0.45 + 14.0)
		_update_trail()
		queue_redraw()
		return

	if is_docked:
		position = hero.position + Vector2(0.0, -hero.paddle_height * 0.5 - radius - 4.0)
		queue_redraw()
		return

	var total_dist: float = velocity.length() * delta
	var max_step: float = maxf(radius * 0.42, 3.0)
	var steps: int = maxi(1, int(ceil(total_dist / max_step)))
	var sub_dt: float = delta / float(steps)

	for _i in steps:
		position += velocity * sub_dt

		# 3-Wall bounces + bottom pit miss
		if position.x - radius <= bounds_left:
			position.x = bounds_left + radius
			velocity.x = absf(velocity.x)
			wall_hit.emit(position)
		elif position.x + radius >= bounds_right:
			position.x = bounds_right - radius
			velocity.x = -absf(velocity.x)
			wall_hit.emit(position)

		if position.y - radius <= bounds_top:
			position.y = bounds_top + radius
			velocity.y = absf(velocity.y)
			wall_hit.emit(position)
		elif position.y - radius > bounds_bottom:
			if is_echo_orb:
				queue_free()
				return
			pit_missed.emit()
			break

		# Paddle deflection
		if _hero_hit_cooldown <= 0.0 and velocity.y > 0.0:
			var p_rect: Rect2 = hero.get_paddle_rect()
			if _circle_intersects_rect(position, radius, p_rect):
				var hit_norm: float = clampf((position.x - hero.position.x) / maxf(hero.paddle_width * 0.5, 10.0), -1.0, 1.0)
				var angle: float = hit_norm * deg_to_rad(60.0) + clampf(hero.velocity_x / 900.0, -0.22, 0.22)
				var new_dir: Vector2 = Vector2.UP.rotated(clampf(angle, -1.12, 1.12)).normalized()
				position.y = p_rect.position.y - radius - 1.5
				is_empowered = true
				pierce_remaining = base_pierce
				velocity = new_dir * (speed * 1.05)
				_hero_hit_cooldown = 0.14
				_hit_flash = 0.08
				hero.trigger_strike_arc(new_dir)
				_refresh_trail_gradient()
				if not is_echo_orb:
					hero_struck.emit(position)

		# Enemy circle collisions
		var hit_something: bool = false
		for e_variant in enemies:
			var enemy: Enemy = e_variant as Enemy
			if enemy == null or not is_instance_valid(enemy) or enemy.hp <= 0.0:
				continue
			var hit_r: float = enemy.radius + radius
			var e_diff: Vector2 = position - enemy.position
			if e_diff.length_squared() <= hit_r * hit_r:
				var n: Vector2 = e_diff.normalized() if e_diff.length_squared() > 0.01 else Vector2.UP
				if pierce_remaining > 0:
					pierce_remaining -= 1
					position += velocity.normalized() * (hit_r * 0.8)
				else:
					position = enemy.position + n * (hit_r + 1.5)
					velocity = velocity.bounce(n).normalized() * speed
				var is_crit: bool = randf() < crit_chance
				var dmg: float = damage * (1.35 if is_empowered else 1.0) * (crit_mult if is_crit else 1.0)
				is_empowered = false
				_hit_flash = 0.09
				_refresh_trail_gradient()
				enemy_hit.emit(enemy, position, dmg, is_crit)
				hit_something = true
				break

		if hit_something:
			continue

		# Brick AABB collisions
		for b_variant in bricks:
			var brick: Brick = b_variant as Brick
			if brick == null or not is_instance_valid(brick) or brick.hp <= 0.0:
				continue
			var b_rect: Rect2 = brick.get_rect()
			if _circle_intersects_rect(position, radius, b_rect):
				if brick.brick_type == Brick.BrickType.BUMPER:
					_resolve_brick_bounce(b_rect)
					velocity = velocity.normalized() * (speed * 1.20)
					is_empowered = true
					_hit_flash = 0.08
					_refresh_trail_gradient()
					bumper_hit.emit(brick, position)
					break

				if pierce_remaining > 0:
					pierce_remaining -= 1
					position += velocity.normalized() * 18.0
				else:
					_resolve_brick_bounce(b_rect)
				var is_crit: bool = randf() < crit_chance
				var dmg: float = damage * (1.35 if is_empowered else 1.0) * (crit_mult if is_crit else 1.0)
				is_empowered = false
				_hit_flash = 0.09
				_refresh_trail_gradient()
				brick_hit.emit(brick, position, dmg, is_crit)
				break

	_update_trail()
	queue_redraw()


func _circle_intersects_rect(center: Vector2, r: float, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(center.x, rect.position.x, rect.end.x),
		clampf(center.y, rect.position.y, rect.end.y)
	)
	return center.distance_squared_to(closest) <= r * r


func _resolve_brick_bounce(rect: Rect2) -> void:
	var closest := Vector2(
		clampf(position.x, rect.position.x, rect.end.x),
		clampf(position.y, rect.position.y, rect.end.y)
	)
	var diff: Vector2 = position - closest
	if diff.length_squared() < 0.001:
		var dx: float = absf(position.x - rect.get_center().x) / maxf(rect.size.x * 0.5, 1.0)
		var dy: float = absf(position.y - rect.get_center().y) / maxf(rect.size.y * 0.5, 1.0)
		if dx > dy:
			velocity.x = -velocity.x
		else:
			velocity.y = -velocity.y
	else:
		if absf(diff.x) > absf(diff.y):
			velocity.x = absf(velocity.x) if diff.x > 0.0 else -absf(velocity.x)
		else:
			velocity.y = absf(velocity.y) if diff.y > 0.0 else -absf(velocity.y)

	if absf(velocity.y) < speed * 0.20:
		var sign_y: float = -1.0 if velocity.y <= 0.0 else 1.0
		velocity.y = sign_y * speed * 0.22
	velocity = velocity.normalized() * speed


func _update_trail() -> void:
	if _trail == null:
		return
	_trail_points.append(global_position)
	if _trail_points.size() > 13:
		_trail_points.remove_at(0)
	_trail.points = _trail_points


func _draw() -> void:
	var orb_col: Color = ECHO_CYAN if is_echo_orb else (GOLD if is_empowered else Color(0.95, 0.96, 0.98, 1.0))
	draw_circle(Vector2.ZERO, radius + 3.5, Color(orb_col.r, orb_col.g, orb_col.b, 0.22))
	draw_circle(Vector2.ZERO, radius + 1.5, INK_COLOR)
	var fill_col: Color = Color.WHITE if _hit_flash > 0.0 else orb_col
	draw_circle(Vector2.ZERO, radius, fill_col)
