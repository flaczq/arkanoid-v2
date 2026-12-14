class_name HeroShot
extends Node2D

enum ShotStyle { BLADE, SHOCKWAVE }

const SHOT_COLOR: Color = Color(0.93, 0.95, 0.98, 1.0)
const INK_COLOR: Color = Color(0.05, 0.06, 0.09, 1.0)

var style: int = ShotStyle.BLADE
var velocity: Vector2 = Vector2.UP * 400.0
var radius: float = 7.0
var damage: float = 10.0
var bounces_left: int = 0
var pierce: bool = false
var max_range: float = 280.0
var hit_bricks: Dictionary = {}
var hit_enemies: Dictionary = {}

var _traveled: float = 0.0
var _spin: float = 0.0


func setup(p_pos: Vector2, p_dir: Vector2, p_dmg: float, p_bounces: int = 0, p_style: int = ShotStyle.BLADE, p_speed: float = 400.0, p_max_range: float = 280.0, p_pierce: bool = false) -> void:
	position = p_pos
	style = p_style
	velocity = p_dir.normalized() * p_speed
	damage = p_dmg
	bounces_left = p_bounces
	pierce = p_pierce
	max_range = p_max_range
	radius = 16.0 if style == ShotStyle.SHOCKWAVE else 7.0
	_traveled = 0.0
	hit_bricks.clear()
	hit_enemies.clear()
	queue_redraw()


func step_shot(delta: float, bounds: Rect2) -> bool:
	var step: Vector2 = velocity * delta
	position += step
	_traveled += step.length()
	_spin += delta * 14.0
	queue_redraw()
	if _traveled >= max_range:
		return false
	return bounds.grow(24.0).has_point(position)


func _draw() -> void:
	var dir: Vector2 = velocity.normalized() if velocity.length_squared() > 0.01 else Vector2.UP
	if style == ShotStyle.SHOCKWAVE:
		var ang: float = dir.angle()
		var alpha: float = clampf(1.0 - (_traveled / maxf(max_range, 1.0)) * 0.55, 0.25, 0.95)
		draw_arc(Vector2.ZERO, radius, ang - 0.85, ang + 0.85, 12, Color(SHOT_COLOR.r, SHOT_COLOR.g, SHOT_COLOR.b, alpha), 3.6)
		draw_arc(-dir * 4.0, radius * 0.72, ang - 0.65, ang + 0.65, 10, Color(SHOT_COLOR.r, SHOT_COLOR.g, SHOT_COLOR.b, alpha * 0.45), 2.0)
	else:
		var b_dir := Vector2.from_angle(_spin)
		draw_line(-b_dir * 7.0, b_dir * 7.0, INK_COLOR, 4.5)
		draw_line(-b_dir * 6.0, b_dir * 6.0, SHOT_COLOR, 2.4)
