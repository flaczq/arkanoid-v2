class_name ArenaVfx
extends RefCounted


class NovaRing extends Node2D:
	var max_radius: float = 110.0
	var ring_color: Color = Color(1.0, 0.45, 0.14, 1.0)
	var _t: float = 0.0
	var _dur: float = 0.28

	func _process(delta: float) -> void:
		_t += delta
		if _t >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var prog: float = clampf(_t / _dur, 0.0, 1.0)
		var r: float = lerpf(14.0, max_radius, 1.0 - pow(1.0 - prog, 2.0))
		var alpha: float = (1.0 - prog) * 0.92
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(ring_color.r, ring_color.g, ring_color.b, alpha), 6.0 * (1.0 - prog * 0.6))
		draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 32, Color(1.0, 0.92, 0.55, alpha * 0.7), 2.5)


static func spawn_floating_text(parent: Node, text_val: String, pos: Vector2, col: Color, size_px: int = 20) -> void:
	if parent == null:
		return
	var ft := FloatingText.new()
	ft.position = pos
	parent.add_child(ft)
	ft.setup(text_val, col, size_px)


static func spawn_spark_burst(parent: Node, tree: SceneTree, pos: Vector2, col: Color, amount: int) -> void:
	if parent == null or tree == null:
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.34
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 240.0
	p.gravity = Vector2(0.0, 220.0)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.0
	p.color = col
	parent.add_child(p)
	tree.create_timer(0.50).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)


static func spawn_lightning_bolt(parent: Node, tree: SceneTree, from_pos: Vector2, to_pos: Vector2) -> void:
	if parent == null or tree == null:
		return
	var line := Line2D.new()
	line.width = 3.5
	line.default_color = Color(0.42, 0.92, 1.0, 0.95)
	var mid: Vector2 = (from_pos + to_pos) * 0.5 + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
	line.points = PackedVector2Array([from_pos, mid, to_pos])
	parent.add_child(line)
	tree.create_timer(0.14).timeout.connect(func() -> void:
		if is_instance_valid(line):
			line.queue_free()
	)


static func spawn_nova_ring(parent: Node, pos: Vector2, max_radius: float, col: Color) -> void:
	if parent == null:
		return
	var ring := NovaRing.new()
	ring.position = pos
	ring.max_radius = max_radius
	ring.ring_color = col
	parent.add_child(ring)
