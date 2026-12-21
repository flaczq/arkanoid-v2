class_name Ball
extends Node2D

signal brick_hit(brick: Brick, hit_pos: Vector2, damage: float, is_crit: bool)
signal bumper_hit(brick: Brick, hit_pos: Vector2)
signal enemy_hit(enemy: Enemy, hit_pos: Vector2, damage: float, is_crit: bool)
signal paddle_hit(hit_pos: Vector2)
signal wall_hit(hit_pos: Vector2)
signal expired(ball: Ball)

const INK_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const CRIMSON: Color = Color(0.95, 0.96, 0.98, 1.0)
const GOLD: Color = Color(0.95, 0.79, 0.30, 1.0)
const MAX_LIFETIME: float = 12.0

var bounds_left: float = 36.0
var bounds_right: float = 824.0
var bounds_top: float = 42.0
var bounds_bottom: float = 588.0

var base_radius: float = 11.0
var radius: float = 11.0
var max_bounces: int = 8
var bounces_left: int = 8
var paddle_rallies_left: int = 2
var life_timer: float = 0.0
var ball_kind: String = "basic"
var splash_radius: float = 0.0
var core_color: Color = CRIMSON
var is_expired: bool = false
var velocity: Vector2 = Vector2.ZERO

var is_empowered: bool = false
var base_pierce: int = 0
var pierce_remaining: int = 0
var speed: float = 360.0
var damage: float = 2.0
var crit_chance: float = 0.08
var crit_mult: float = 1.65

var _trail: Line2D = null
var _trail_points: PackedVector2Array = PackedVector2Array()
var _sprite: Sprite2D = null
var _has_custom_texture: bool = false
var _hit_flash: float = 0.0
var _paddle_cd: float = 0.0
var _forge_cd: float = 0.0


func _ready() -> void:
	light_mask = 2
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.width = 14.0
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	var width_curve := Curve.new()
	width_curve.add_point(Vector2(0.0, 0.12))
	width_curve.add_point(Vector2(1.0, 1.0))
	_trail.width_curve = width_curve
	_refresh_trail_gradient()
	add_child(_trail)

	_setup_sprite()


func _setup_sprite() -> void:
	_sprite = Sprite2D.new()
	_sprite.light_mask = 2
	_sprite.texture = _create_ball_diffuse_texture(48)
	_sprite.visible = true
	_update_sprite_visual()
	add_child(_sprite)


func set_prototype_texture(diffuse: Texture2D, filter_mode: int = CanvasItem.TEXTURE_FILTER_LINEAR) -> void:
	if _sprite == null:
		return
	if diffuse == null:
		_has_custom_texture = false
		_sprite.texture = _create_ball_diffuse_texture(48)
	else:
		_has_custom_texture = true
		_sprite.texture = diffuse
	_sprite.texture_filter = filter_mode as CanvasItem.TextureFilter
	_sprite.visible = true
	_update_sprite_visual()
	queue_redraw()


func _create_ball_diffuse_texture(tex_size: int) -> Texture2D:
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var half: float = float(tex_size) * 0.5
	var max_r: float = half - 1.5
	for y in tex_size:
		for x in tex_size:
			var dx: float = (float(x) + 0.5) - half
			var dy: float = (float(y) + 0.5) - half
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= max_r:
				var edge_a: float = clampf((max_r - dist) * 1.4, 0.0, 1.0)
				var shade: float = clampf(1.0 - (dist / max_r) * 0.14, 0.84, 1.0)
				img.set_pixel(x, y, Color(shade, shade, shade, edge_a))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


func get_bounce_power_color() -> Color:
	if bounces_left >= 6:
		return Color(0.20, 0.82, 0.94, 1.0) # turkus — pełna moc
	elif bounces_left >= 4:
		return Color(0.98, 0.80, 0.22, 1.0) # złoto — średnia moc
	elif bounces_left >= 2:
		return Color(1.00, 0.48, 0.14, 1.0) # pomarańcz — słabnie
	return Color(0.94, 0.20, 0.28, 1.0) # karmazyn — ostatnie odbicie


func _update_sprite_visual() -> void:
	if _sprite == null or not _sprite.visible or _sprite.texture == null:
		return
	var tex_w: float = maxf(float(_sprite.texture.get_width()), 1.0)
	var target_d: float = radius * 2.35 if _has_custom_texture else radius * 2.0
	_sprite.scale = Vector2(target_d / tex_w, target_d / tex_w)
	var b_col: Color = get_bounce_power_color()
	var orb_col: Color = GOLD if is_empowered else b_col
	if _has_custom_texture and not is_empowered:
		_sprite.modulate = Color.WHITE if _hit_flash > 0.0 else Color.WHITE.lerp(b_col, 0.45)
	else:
		_sprite.modulate = Color.WHITE if _hit_flash > 0.0 else orb_col


func configure_salvo(spec: Dictionary, stats: HeroStats, origin: Vector2, dir: Vector2, bounds: Rect2) -> void:
	bounds_left = bounds.position.x
	bounds_right = bounds.end.x
	bounds_top = bounds.position.y
	bounds_bottom = bounds.end.y
	position = origin

	ball_kind = str(spec.get("kind", "basic"))
	core_color = spec.get("color", CRIMSON) as Color
	damage = float(spec.get("damage", stats.orb_damage))
	max_bounces = int(spec.get("max_bounces", stats.max_bounces))
	bounces_left = max_bounces
	paddle_rallies_left = 2
	life_timer = 0.0
	splash_radius = float(spec.get("splash_radius", stats.splash_radius))
	base_pierce = int(spec.get("pierce", stats.pierce_count))
	pierce_remaining = base_pierce
	speed = stats.orb_speed * float(spec.get("speed_mult", 1.0))
	var safe_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.UP
	velocity = safe_dir * speed
	crit_chance = stats.crit_chance
	crit_mult = stats.crit_mult
	radius = base_radius * stats.orb_size_mult * float(spec.get("size_mult", 1.0))
	is_empowered = false
	is_expired = false
	_hit_flash = 0.0
	_paddle_cd = 0.18
	_forge_cd = 0.0

	_trail_points.clear()
	if _trail != null:
		_trail.clear_points()
	_refresh_trail_gradient()
	_update_sprite_visual()
	queue_redraw()


func _refresh_trail_gradient() -> void:
	if _trail == null:
		return
	var col: Color = GOLD if is_empowered else get_bounce_power_color()
	_trail.width = radius * (1.75 if is_empowered else 1.28)
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.set_color(1, Color(col.r, col.g, col.b, 0.72))
	_trail.gradient = grad


func step_physics(delta: float, hero: Hero, bricks: Array, enemies: Array, forge_rects: Array = []) -> void:
	if is_expired:
		return

	life_timer += delta
	if life_timer >= MAX_LIFETIME:
		is_expired = true
		expired.emit(self)
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _paddle_cd > 0.0:
		_paddle_cd = maxf(0.0, _paddle_cd - delta)
	if _forge_cd > 0.0:
		_forge_cd = maxf(0.0, _forge_cd - delta)

	var total_dist: float = velocity.length() * delta
	var max_step: float = maxf(radius * 0.42, 3.0)
	var steps: int = maxi(1, int(ceil(total_dist / max_step)))
	var sub_dt: float = delta / float(steps)

	for _i in steps:
		position += velocity * sub_dt

		# Check passing over Forge tile (empowers next hit by +25%/+30%)
		if _forge_cd <= 0.0 and not is_empowered and not forge_rects.is_empty():
			for fr_var in forge_rects:
				if fr_var is Rect2 and (fr_var as Rect2).has_point(position):
					is_empowered = true
					_forge_cd = 0.65
					_hit_flash = 0.09
					_refresh_trail_gradient()
					_update_sprite_visual()
					break

		# 4-Wall bounces (no HP loss at bottom)
		var bounced_wall: bool = false
		if position.x - radius <= bounds_left:
			position.x = bounds_left + radius
			velocity.x = absf(velocity.x)
			wall_hit.emit(position)
			bounced_wall = true
		elif position.x + radius >= bounds_right:
			position.x = bounds_right - radius
			velocity.x = -absf(velocity.x)
			wall_hit.emit(position)
			bounced_wall = true

		if position.y - radius <= bounds_top:
			position.y = bounds_top + radius
			velocity.y = absf(velocity.y)
			wall_hit.emit(position)
			bounced_wall = true
		elif position.y + radius >= bounds_bottom:
			position.y = bounds_bottom - radius
			velocity.y = -absf(velocity.y)
			wall_hit.emit(position)
			bounced_wall = true

		if bounced_wall:
			_enforce_min_vertical_angle()
			bounces_left -= 1
			_refresh_trail_gradient()
			_update_sprite_visual()
			if bounces_left <= 0:
				is_expired = true
				expired.emit(self)
				break

		# Auto-paddle rally bounce when falling downward
		if hero != null and _paddle_cd <= 0.0 and velocity.y > 0.0:
			var pr: Rect2 = hero.get_paddle_rect()
			if _circle_intersects_rect(position, radius, pr):
				var offset_norm: float = clampf((position.x - pr.get_center().x) / maxf(pr.size.x * 0.5, 1.0), -1.0, 1.0)
				var bounce_ang: float = lerpf(-PI * 0.5 - 0.85, -PI * 0.5 + 0.85, (offset_norm + 1.0) * 0.5)
				velocity = Vector2.from_angle(bounce_ang).normalized() * speed
				position.y = pr.position.y - radius - 1.5
				_paddle_cd = 0.20
				_hit_flash = 0.08
				hero.trigger_strike_arc(velocity.normalized())
				if paddle_rallies_left > 0:
					paddle_rallies_left -= 1
					bounces_left = mini(max_bounces + 2, bounces_left + 1)
				_refresh_trail_gradient()
				_update_sprite_visual()
				paddle_hit.emit(position)
				continue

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
					_enforce_min_vertical_angle(speed)
				var is_crit: bool = randf() < crit_chance
				var dmg: float = damage * (1.28 if is_empowered else 1.0) * (crit_mult if is_crit else 1.0)
				is_empowered = false
				_hit_flash = 0.09
				enemy_hit.emit(enemy, position, dmg, is_crit)
				bounces_left -= 1
				_refresh_trail_gradient()
				_update_sprite_visual()
				if bounces_left <= 0:
					is_expired = true
					expired.emit(self)
				hit_something = true
				break

		if is_expired:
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
					velocity = velocity.normalized() * (speed * 1.15)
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
				var dmg: float = damage * (1.28 if is_empowered else 1.0) * (crit_mult if is_crit else 1.0)
				is_empowered = false
				_hit_flash = 0.09
				brick_hit.emit(brick, position, dmg, is_crit)
				bounces_left -= 1
				_refresh_trail_gradient()
				_update_sprite_visual()
				if bounces_left <= 0:
					is_expired = true
					expired.emit(self)
				break

		if is_expired:
			break

	_update_trail()
	_update_sprite_visual()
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

	_enforce_min_vertical_angle(speed)


func _enforce_min_vertical_angle(target_speed: float = -1.0) -> void:
	var spd: float = target_speed if target_speed > 0.0 else maxf(velocity.length(), speed)
	if absf(velocity.y) < speed * 0.24:
		var sign_y: float = -1.0 if velocity.y <= 0.0 else 1.0
		velocity.y = sign_y * speed * 0.24
	velocity = velocity.normalized() * spd


func _update_trail() -> void:
	if _trail == null:
		return
	_trail_points.append(global_position)
	if _trail_points.size() > 13:
		_trail_points.remove_at(0)
	_trail.points = _trail_points


func _draw() -> void:
	var orb_col: Color = GOLD if is_empowered else get_bounce_power_color()
	draw_circle(Vector2.ZERO, radius + 3.5, Color(orb_col.r, orb_col.g, orb_col.b, 0.22))
	if _sprite == null or not _sprite.visible:
		draw_circle(Vector2.ZERO, radius + 1.5, INK_COLOR)
		var fill_col: Color = Color.WHITE if _hit_flash > 0.0 else orb_col
		draw_circle(Vector2.ZERO, radius, fill_col)
		draw_arc(Vector2.ZERO, maxf(radius - 0.6, 1.0), 0.0, TAU, 24, orb_col, 2.2)

	var font: Font = ThemeDB.fallback_font
	if font != null and bounces_left > 0:
		var txt: String = str(bounces_left)
		var fsize: int = 11
		var str_w: float = maxf(16.0, radius * 2.0)
		var pos := Vector2(-str_w * 0.5, float(fsize) * 0.36)
		draw_string(font, pos + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, str_w, fsize, INK_COLOR)
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, str_w, fsize, Color.WHITE)
