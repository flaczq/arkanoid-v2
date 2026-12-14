class_name FloatingText
extends Node2D

var _label: Label = null
var _velocity: Vector2 = Vector2(0.0, -48.0)
var _life: float = 0.72
var _max_life: float = 0.72


func setup(text_value: String, color: Color, font_size: int = 24, drift: Vector2 = Vector2(0.0, -48.0)) -> void:
	_velocity = drift
	_label = Label.new()
	_label.text = text_value
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.position = Vector2(-110.0, -20.0)
	_label.custom_minimum_size = Vector2(220.0, 40.0)
	_label.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", CartoonThemeFactory.INK_COLOR)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)

	scale = Vector2(0.55, 0.55)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(1.0, 1.0), 0.08)


func _process(delta: float) -> void:
	_life -= delta
	position += _velocity * delta
	_velocity *= 0.96
	if _life <= 0.0:
		queue_free()
		return
	var alpha: float = clampf(_life / (_max_life * 0.45), 0.0, 1.0)
	modulate.a = alpha
