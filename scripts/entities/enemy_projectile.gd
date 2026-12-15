class_name EnemyProjectile
extends Node2D

const EDGE_COLOR: Color = Color(0.04, 0.047, 0.065, 0.96) # Deep gothic ink outline
const CRIMSON: Color = Color(0.96, 0.24, 0.30, 1.0) # High-contrast glowing crimson-ember orb
const GOLD: Color = Color(0.95, 0.72, 0.25, 1.0) # High-contrast reflected gold orb

var velocity: Vector2 = Vector2.DOWN * 230.0
var radius: float = 11.5
var damage: float = 1.0
var is_reflected: bool = false
var _pulse: float = 0.0


func setup(p_pos: Vector2, p_vel: Vector2, p_dmg: float = 1.0) -> void:
	position = p_pos
	velocity = p_vel
	damage = p_dmg
	is_reflected = false
	radius = 11.5
	queue_redraw()


func reflect_toward(target_dir: Vector2, reflected_dmg: float) -> void:
	is_reflected = true
	velocity = target_dir.normalized() * 430.0
	damage = reflected_dmg
	radius = 13.0
	queue_redraw()


func step_projectile(delta: float, bounds: Rect2) -> bool:
	_pulse += delta * 14.0
	position += velocity * delta
	queue_redraw()
	return bounds.grow(10.0).has_point(position)


func _draw() -> void:
	var main_col: Color = GOLD if is_reflected else CRIMSON
	var tail_dir: Vector2 = -velocity.normalized() if velocity.length_squared() > 0.01 else Vector2.UP
	var perp := Vector2(-tail_dir.y, tail_dir.x)

	# Sketchy crayon streak tail
	var tail_len: float = 20.0 if is_reflected else 17.0
	var tail_poly := PackedVector2Array([
		perp * (radius * 0.72),
		tail_dir * tail_len,
		-perp * (radius * 0.72),
	])
	draw_colored_polygon(tail_poly, Color(main_col.r, main_col.g, main_col.b, 0.38))
	draw_line(Vector2.ZERO, tail_dir * (tail_len * 0.75), Color(main_col.r, main_col.g, main_col.b, 0.70), 2.2)

	# Deep shadow, gothic ink halo, & glowing crimson-ember orb with #FFE4C4 hot center
	draw_circle(Vector2(1.8, 3.2), radius + 1.8, Color(0.02, 0.025, 0.035, 0.42))
	draw_arc(Vector2.ZERO, radius + 1.6, 0.0, TAU, 20, Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, 0.36), 2.0)
	draw_circle(Vector2.ZERO, radius - 0.3, main_col)
	draw_arc(Vector2.ZERO, radius - 0.3, 0.0, TAU, 20, EDGE_COLOR, 1.8)
	draw_arc(Vector2(0.7, -0.6), radius - 0.3, 0.0, TAU, 20, Color(EDGE_COLOR.r, EDGE_COLOR.g, EDGE_COLOR.b, 0.48), 1.1)
	draw_circle(Vector2(-2.0, -2.0), maxf(3.0, radius * 0.38), Color(1.0, 0.89, 0.77, 0.96)) # #FFE4C4 bright hot center
