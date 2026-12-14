class_name LootDrop
extends Node2D

const INK_COLOR: Color = Color(0.05, 0.06, 0.09, 1.0)
const MAX_LIFETIME: float = 20.0

var item: ItemData = null
var radius: float = 18.0
var infinite_lifetime: bool = false

var _anim_t: float = 0.0
var _life_left: float = MAX_LIFETIME


func setup(p_item: ItemData, p_infinite: bool = false) -> void:
	item = p_item
	infinite_lifetime = p_infinite
	_life_left = MAX_LIFETIME
	queue_redraw()


func get_rect() -> Rect2:
	return Rect2(position - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))


func step_drop(delta: float, _bounds: Rect2) -> bool:
	_anim_t += delta * 4.0
	if not infinite_lifetime:
		_life_left -= delta
	queue_redraw()
	return infinite_lifetime or _life_left > 0.0


func _draw() -> void:
	if item == null:
		return
	var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
	var bob: float = sin(_anim_t) * 1.5
	var fade: float = 1.0 if infinite_lifetime else (clampf(_life_left / 2.0, 0.25, 1.0) if _life_left < 2.0 else 1.0)

	var badge := Rect2(-16.0, -16.0 + bob, 32.0, 32.0)
	draw_rect(badge.grow(2.0), Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, fade), true)
	var bg := Color(0.10, 0.12, 0.17, 0.96).lerp(r_col, 0.14)
	bg.a *= fade
	draw_rect(badge, bg, true)
	ItemGlyphs.draw_item_glyph(self, item.slot_type, Vector2(0.0, bob), 22.0, Color(0.95, 0.96, 0.98, fade), item.rotation)
	draw_rect(badge, Color(r_col.r, r_col.g, r_col.b, fade), false, 2.2)
