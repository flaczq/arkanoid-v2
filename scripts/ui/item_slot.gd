class_name ItemSlot
extends PanelContainer

signal slot_pressed(slot_node: ItemSlot, button: int)
signal slot_released(slot_node: ItemSlot, button: int)
signal item_hovered(item: ItemData, slot_node: Control)
signal item_unhovered(slot_node: Control)

const PANEL_INSET: Color = Color(0.902, 0.835, 0.706, 1.0)
const CARD_SURFACE: Color = Color(0.992, 0.969, 0.914, 1.0)
const CARD_HOVER: Color = Color(1.000, 0.988, 0.953, 1.0)
const BORDER_WOOD: Color = Color(0.557, 0.427, 0.298, 1.0)
const INK_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const BONE_TEXT: Color = Color(0.173, 0.118, 0.086, 1.0)
const ASH_TEXT: Color = Color(0.435, 0.341, 0.247, 1.0)
const GOLD_ACCENT: Color = Color(0.922, 0.643, 0.125, 1.0)
const CRIMSON_ACCENT: Color = Color(0.859, 0.267, 0.275, 1.0)
const EMERALD_ACCENT: Color = Color(0.239, 0.659, 0.357, 1.0)

var inventory_system: InventorySystem = null
var slot_kind: String = "stash"
var slot_id: Variant = 0
var empty_label_text: String = ""
var gear_hint_slot: int = -1
var item: ItemData = null

var _empty_label: Label = null
var _is_hovered: bool = false
var _is_drop_highlighted: bool = false
var _new_pulse_timer: float = 0.0
var _trigger_flash_timer: float = 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(68.0, 60.0)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	add_child(margin)

	_empty_label = Label.new()
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_empty_label.add_theme_font_size_override("font_size", 10)
	_empty_label.add_theme_color_override("font_color", Color(ASH_TEXT.r, ASH_TEXT.g, ASH_TEXT.b, 0.72))
	margin.add_child(_empty_label)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func setup(p_inv: InventorySystem, p_kind: String, p_id: Variant, p_empty_text: String = "", p_size: Vector2 = Vector2(68.0, 60.0)) -> void:
	inventory_system = p_inv
	slot_kind = p_kind
	slot_id = p_id
	empty_label_text = p_empty_text
	custom_minimum_size = p_size
	size = p_size
	if _empty_label != null:
		_empty_label.text = empty_label_text
	_refresh_visuals()


func set_item(p_item: ItemData) -> void:
	item = p_item
	_refresh_visuals()


func set_drop_highlighted(active: bool) -> void:
	if _is_drop_highlighted != active:
		_is_drop_highlighted = active
		_refresh_visuals()


func flash_new() -> void:
	_new_pulse_timer = 0.65
	_refresh_visuals()


func flash_triggered() -> void:
	_trigger_flash_timer = 0.55
	_refresh_visuals()


func _process(delta: float) -> void:
	var dirty: bool = false
	if _new_pulse_timer > 0.0:
		_new_pulse_timer = maxf(0.0, _new_pulse_timer - delta)
		dirty = true
	if _trigger_flash_timer > 0.0:
		_trigger_flash_timer = maxf(0.0, _trigger_flash_timer - delta)
		dirty = true
	if dirty:
		_refresh_visuals()


func _refresh_visuals() -> void:
	if _empty_label == null:
		return

	if item != null:
		_empty_label.visible = false
	else:
		_empty_label.visible = (gear_hint_slot < 0) and (not empty_label_text.is_empty())
		_empty_label.text = empty_label_text

	var bg: Color = CARD_HOVER if (_is_hovered and item == null and slot_kind != "trash") else CARD_SURFACE
	var border: Color = BORDER_WOOD
	var border_w: int = 1

	if slot_kind == "trash":
		bg = PANEL_INSET
		border = BORDER_WOOD
		if _is_hovered or _is_drop_highlighted:
			bg = CARD_SURFACE.lerp(CRIMSON_ACCENT, 0.22)
			border = CRIMSON_ACCENT
			border_w = 2
	elif item != null:
		var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
		bg = CARD_SURFACE.lerp(r_col, 0.16)
		border = r_col
		border_w = 2

	if _is_drop_highlighted and slot_kind != "trash":
		bg = bg.lerp(EMERALD_ACCENT, 0.22)
		border = EMERALD_ACCENT
		border_w = 2

	if _new_pulse_timer > 0.0 and item != null:
		var pulse: float = clampf(_new_pulse_timer / 0.65, 0.0, 1.0)
		border = border.lerp(INK_COLOR, pulse * 0.45)
		bg = bg.lerp(GOLD_ACCENT, pulse * 0.28)
		border_w = 2

	if _trigger_flash_timer > 0.0 and item != null:
		var fl: float = clampf(_trigger_flash_timer / 0.55, 0.0, 1.0)
		border = border.lerp(GOLD_ACCENT, fl)
		bg = bg.lerp(Color(1.0, 0.82, 0.30, 1.0), fl * 0.42)
		border_w = 2

	if _is_hovered and slot_kind != "trash":
		border = INK_COLOR
		border_w = 2

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.173, 0.118, 0.086, 0.16)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 1)
	add_theme_stylebox_override("panel", sb)
	queue_redraw()


func _draw() -> void:
	var min_dim: float = minf(size.x, size.y)
	# Subtle warm cream bevel
	draw_line(Vector2(4.0, 2.0), Vector2(size.x - 4.0, 2.0), Color(1.0, 0.992, 0.965, 0.72), 1.2)
	draw_line(Vector2(2.0, 4.0), Vector2(2.0, size.y - 4.0), Color(1.0, 0.992, 0.965, 0.72), 1.0)

	if slot_kind == "trash":
		var trash_col: Color = Color(CRIMSON_ACCENT.r, CRIMSON_ACCENT.g, CRIMSON_ACCENT.b, 0.95) if (_is_hovered or _is_drop_highlighted) else Color(ASH_TEXT.r, ASH_TEXT.g, ASH_TEXT.b, 0.85)
		ItemGlyphs.draw_trash_icon(self, size * 0.5, clampf(min_dim * 0.58, 20.0, 30.0), trash_col)
		return

	if item != null:
		var show_mini: bool = (slot_kind == "stash")
		if show_mini:
			var rar_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
			ItemGlyphs.draw_mini_shape(self, item.get_grid_size(), Vector2(5.0, 5.0), 4.8, 1.2, rar_col, Color(0.902, 0.835, 0.706, 0.92))
		var offset: Vector2 = Vector2(2.0, 2.0) if show_mini else Vector2.ZERO
		var glyph_sz: float = clampf(min_dim * 0.74, 26.0, 42.0)
		ItemGlyphs.draw_item_glyph(self, item.slot_type, size * 0.5 + offset, glyph_sz, Color(1.0, 1.0, 1.0, 1.0), item.rotation)
		if _trigger_flash_timer > 0.0:
			var fl: float = clampf(_trigger_flash_timer / 0.55, 0.0, 1.0)
			var glow_rect := Rect2(Vector2.ZERO, size).grow((1.0 - fl) * 4.0)
			draw_rect(glow_rect, Color(GOLD_ACCENT.r, GOLD_ACCENT.g, GOLD_ACCENT.b, fl * 0.80), false, 2.0)
	elif gear_hint_slot >= 0:
		var ghost_sz: float = clampf(min_dim * 0.58, 22.0, 34.0)
		ItemGlyphs.draw_item_glyph(self, gear_hint_slot, size * 0.5, ghost_sz, Color(0.435, 0.341, 0.247, 0.28), 0)

	if slot_kind == "stash" and inventory_system != null and inventory_system.is_backpack_locked():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.67, 0.54, 0.32), true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			slot_pressed.emit(self, mb.button_index)
		else:
			slot_released.emit(self, mb.button_index)
		accept_event()


func _on_mouse_entered() -> void:
	_is_hovered = true
	_refresh_visuals()
	if item != null:
		item_hovered.emit(item, self)


func _on_mouse_exited() -> void:
	_is_hovered = false
	_refresh_visuals()
	item_unhovered.emit(self)
