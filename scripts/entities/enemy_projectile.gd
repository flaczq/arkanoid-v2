class_name EnemyProjectile
extends Node2D

const EDGE_COLOR: Color = Color(0.10, 0.11, 0.14, 0.85)
const CRIMSON: Color = Color(0.92, 0.20, 0.30, 1.0)
const GOLD: Color = Color(0.94, 0.78, 0.28, 1.0)

var velocity: Vector2 = Vector2.DOWN * 230.0
var radius: float = 8.0
var damage: float = 1.0
var is_reflected: bool = false
var _pulse: float = 0.0


func setup(p_pos: Vector2, p_vel: Vector2, p_dmg: float = 1.0) -> void:
	position = p_pos
	velocity = p_vel
	damage = p_dmg
	is_reflected = false
	radius = 8.0
	queue_redraw()


func reflect_toward(target_dir: Vector2, reflected_dmg: float) -> void:
	is_reflected = true
	velocity = target_dir.normalized() * 430.0
	damage = reflected_dmg
	radius = 9.5
	queue_redraw()


func step_projectile(delta: float, bounds: Rect2) -> bool:
	_pulse += delta * 14.0
	position += velocity * delta
	queue_redraw()
	return bounds.grow(10.0).has_point(position)


func _draw() -> void:
	var main_col: Color = GOLD if is_reflected else Color(0.98, 0.24, 0.36, 1.0)
	var tail_dir: Vector2 = -velocity.normalized() if velocity.length_squared() > 0.01 else Vector2.UP
	var perp := Vector2(-tail_dir.y, tail_dir.x)

	# Smooth tapered streak tail
	var tail_len: float = 20.0 if is_reflected else 17.0
	var tail_poly := PackedVector2Array([
		perp * (radius * 0.78),
		tail_dir * tail_len,
		-perp * (radius * 0.78),
	])
	draw_colored_polygon(tail_poly, Color(main_col.r, main_col.g, main_col.b, 0.45))
	draw_line(Vector2.ZERO, tail_dir * (tail_len * 0.75), Color(main_col.r, main_col.g, main_col.b, 0.72), 2.6)

	# Warm tabletop shadow & soft recessed edge
	draw_circle(Vector2(0.0, 3.0), radius + 2.5, Color(0.03, 0.025, 0.02, 0.40))
	draw_circle(Vector2.ZERO, radius - 0.3, main_col)
	draw_arc(Vector2.ZERO, radius - 0.3, 0.0, TAU, 18, EDGE_COLOR, 1.2)
	draw_circle(Vector2.ZERO, maxf(2.4, radius * 0.46), Color(1.0, 0.95, 0.88, 0.98))
