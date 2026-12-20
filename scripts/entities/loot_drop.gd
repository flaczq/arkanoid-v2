class_name LootDrop
extends Node2D

const INK_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16 chunky cartoon ink outline
const PAPER_CREAM: Color = Color(0.992, 0.969, 0.914, 1.0) # #FDF7E9 bright sunlit cream card
const HOVER_GOLD: Color = Color(0.922, 0.643, 0.125, 1.0) # #EBA420 sunny gold hover ring
const MAX_LIFETIME: float = 20.0

var item: ItemData = null
var radius: float = 29.0
var fall_speed: float = 115.0
var infinite_lifetime: bool = true
var is_hovered: bool = false

var _anim_t: float = 0.0
var _life_left: float = MAX_LIFETIME


func setup(p_item: ItemData, p_infinite: bool = true) -> void:
	item = p_item
	infinite_lifetime = p_infinite
	_life_left = MAX_LIFETIME
	queue_redraw()


func get_rect() -> Rect2:
	return Rect2(position - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))


func step_drop(delta: float, bounds: Rect2) -> bool:
	_anim_t += delta * 3.5
	position.y += fall_speed * delta
	position.x = clampf(position.x + sin(_anim_t * 0.9) * 18.0 * delta, bounds.position.x + radius, bounds.end.x - radius)
	if not infinite_lifetime:
		_life_left -= delta
	queue_redraw()
	if position.y > bounds.end.y + radius:
		return false
	return infinite_lifetime or _life_left > 0.0


func _draw() -> void:
	if item == null:
		return
	var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
	var bob: float = sin(_anim_t) * 2.2
	var fade: float = 1.0 if infinite_lifetime else (clampf(_life_left / 2.0, 0.25, 1.0) if _life_left < 2.0 else 1.0)

	var card := Rect2(-29.0, -29.0 + bob, 58.0, 58.0)

	# Soft warm cartoon drop shadow on meadow grass
	draw_rect(Rect2(card.position + Vector2(3.0, 4.0), card.size), Color(0.173, 0.118, 0.086, 0.24 * fade), true)

	# Sunny gold #EBA420 hover ring
	if is_hovered:
		draw_rect(card.grow(5.5), Color(HOVER_GOLD.r, HOVER_GOLD.g, HOVER_GOLD.b, 0.28 * fade), true)
		draw_rect(card.grow(5.5), Color(HOVER_GOLD.r, HOVER_GOLD.g, HOVER_GOLD.b, 0.98 * fade), false, 2.8)

	# Bright sunlit cream card fill subtly tinted by rarity
	var bg: Color = PAPER_CREAM.lerp(r_col, 0.10)
	bg.a *= fade
	draw_rect(card, bg, true)

	# Subtle warm ink corner hatch
	draw_line(card.position + Vector2(6.0, 52.0), card.position + Vector2(13.0, 45.0), Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.14 * fade), 1.2)
	draw_line(card.position + Vector2(45.0, 13.0), card.position + Vector2(52.0, 6.0), Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.14 * fade), 1.2)

	# Colored-pencil glyph
	ItemGlyphs.draw_item_glyph(self, item.slot_type, Vector2(0.0, bob), 38.0, Color(1.0, 1.0, 1.0, fade), item.rotation)

	# Vibrant rarity inner border
	var inner_card := card.grow(-3.5)
	draw_rect(inner_card, Color(r_col.r, r_col.g, r_col.b, 0.98 * fade), false, 2.4)

	# Chunky #2C1E16 cartoon ink outer border
	var p_col := Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, fade)
	draw_rect(card, p_col, false, 2.4)
