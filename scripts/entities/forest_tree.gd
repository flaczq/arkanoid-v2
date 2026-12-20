class_name ForestTree
extends Node2D

const SHADOW_TEX_PATH: String = "res://assets/prototypes/v5_paper/tree_shadow_v1.png"
const TRUNK_TEX_PATH: String = "res://assets/prototypes/v5_paper/tree_trunk_v1.png"
const CANOPY_TEX_PATH: String = "res://assets/prototypes/v5_paper/tree_canopy_v1.png"

const CANOPY_BASE_OFFSET: Vector2 = Vector2(0.0, -34.0)
const SHADOW_OFFSET: Vector2 = Vector2(18.0, 20.0)
const SHADOW_CENTER_OFFSET: Vector2 = Vector2(8.0, 4.0)
const SHADOW_RADIUS: float = 96.0

const CANOPY_BASE_ALPHA: float = 0.95
const CANOPY_NEAR_ALPHA: float = 0.65

var trunk_radius: float = 22.0

var _shadow_sprite: Sprite2D = null
var _trunk_sprite: Sprite2D = null
var _canopy_sprite: Sprite2D = null

var _sway_t: float = 0.0
var _sway_phase: float = 0.0
var _target_canopy_alpha: float = CANOPY_BASE_ALPHA
var _canopy_alpha: float = CANOPY_BASE_ALPHA
var _near_timer: float = 0.0


func _ready() -> void:
	_sway_phase = randf_range(0.0, TAU)
	_build_layers()
	queue_redraw()


func _build_layers() -> void:
	_shadow_sprite = Sprite2D.new()
	_shadow_sprite.z_index = 1
	_shadow_sprite.position = SHADOW_OFFSET
	_shadow_sprite.texture = _load_texture_safe(SHADOW_TEX_PATH)
	_shadow_sprite.visible = _shadow_sprite.texture != null
	if _shadow_sprite.texture != null:
		_fit_sprite(_shadow_sprite, 150.0)
	add_child(_shadow_sprite)

	_trunk_sprite = Sprite2D.new()
	_trunk_sprite.z_index = 3
	_trunk_sprite.texture = _load_texture_safe(TRUNK_TEX_PATH)
	_trunk_sprite.visible = _trunk_sprite.texture != null
	if _trunk_sprite.texture != null:
		_fit_sprite(_trunk_sprite, trunk_radius * 3.1)
	add_child(_trunk_sprite)

	_canopy_sprite = Sprite2D.new()
	_canopy_sprite.z_index = 14
	_canopy_sprite.position = CANOPY_BASE_OFFSET
	_canopy_sprite.texture = _load_texture_safe(CANOPY_TEX_PATH)
	_canopy_sprite.visible = _canopy_sprite.texture != null
	_canopy_sprite.modulate = Color(1.0, 1.0, 1.0, _canopy_alpha)
	if _canopy_sprite.texture != null:
		_fit_sprite(_canopy_sprite, 148.0)
	add_child(_canopy_sprite)


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _fit_sprite(sprite: Sprite2D, target_size: float) -> void:
	if sprite == null or sprite.texture == null:
		return
	var tex_max: float = maxf(maxf(float(sprite.texture.get_width()), float(sprite.texture.get_height())), 1.0)
	var s: float = target_size / tex_max
	sprite.scale = Vector2(s, s)


func _process(delta: float) -> void:
	_sway_t += delta * 1.35
	if _near_timer > 0.0:
		_near_timer = maxf(0.0, _near_timer - delta)
		_target_canopy_alpha = CANOPY_NEAR_ALPHA
	else:
		_target_canopy_alpha = CANOPY_BASE_ALPHA

	_canopy_alpha = lerpf(_canopy_alpha, _target_canopy_alpha, clampf(delta * 5.0, 0.0, 1.0))

	if _canopy_sprite != null:
		var sway_x: float = sin(_sway_t + _sway_phase) * 3.0
		var sway_y: float = cos(_sway_t * 0.7 + _sway_phase) * 1.2
		_canopy_sprite.position = CANOPY_BASE_OFFSET + Vector2(sway_x, sway_y)
		_canopy_sprite.rotation = sin(_sway_t * 0.8 + _sway_phase) * 0.025
		_canopy_sprite.modulate = Color(1.0, 1.0, 1.0, _canopy_alpha)

	if _shadow_sprite == null or not _shadow_sprite.visible or _trunk_sprite == null or not _trunk_sprite.visible or _canopy_sprite == null or not _canopy_sprite.visible:
		queue_redraw()


func on_ball_nearby() -> void:
	_near_timer = 0.55
	_target_canopy_alpha = CANOPY_NEAR_ALPHA


func get_shadow_strength_at(world_pos: Vector2) -> float:
	var center: Vector2 = position + SHADOW_CENTER_OFFSET
	var dist: float = world_pos.distance_to(center)
	if dist >= SHADOW_RADIUS:
		return 0.0
	return clampf(1.0 - (dist / SHADOW_RADIUS), 0.0, 1.0)


func _draw() -> void:
	if _shadow_sprite == null or not _shadow_sprite.visible:
		draw_circle(SHADOW_OFFSET, 52.0, Color(0.09, 0.14, 0.10, 0.28))
	if _trunk_sprite == null or not _trunk_sprite.visible:
		draw_circle(Vector2.ZERO, trunk_radius + 2.0, Color(0.173, 0.118, 0.086, 1.0))
		draw_circle(Vector2.ZERO, trunk_radius, Color(0.45, 0.29, 0.18, 1.0))
		draw_circle(Vector2(-3.0, -3.0), trunk_radius * 0.55, Color(0.58, 0.39, 0.25, 0.85))
	if _canopy_sprite == null or not _canopy_sprite.visible:
		var sway_x: float = sin(_sway_t + _sway_phase) * 3.0
		var c_pos: Vector2 = CANOPY_BASE_OFFSET + Vector2(sway_x, 0.0)
		draw_circle(c_pos, 52.0, Color(0.16, 0.36, 0.18, _canopy_alpha))
		draw_circle(c_pos + Vector2(-10.0, -8.0), 34.0, Color(0.24, 0.49, 0.23, _canopy_alpha))
		draw_circle(c_pos + Vector2(12.0, -4.0), 28.0, Color(0.20, 0.43, 0.20, _canopy_alpha))
		draw_arc(c_pos, 52.0, 0.0, TAU, 28, Color(0.11, 0.20, 0.11, _canopy_alpha * 0.75), 2.5)
