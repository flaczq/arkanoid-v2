class_name ItemSlot
extends PanelContainer

signal slot_pressed(slot_node: ItemSlot, button: int)
signal slot_released(slot_node: ItemSlot, button: int)
signal item_hovered(item: ItemData, slot_node: Control)
signal item_unhovered(slot_node: Control)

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
	_empty_label.add_theme_color_override("font_color", Color(0.55, 0.58, 0.66, 0.65))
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

	var bg: Color = Color(0.090, 0.102, 0.137, 1.0) # #171A23 Dark Tabletop warm slate
	var border: Color = Color(0.286, 0.259, 0.231, 1.0) # #49423B brass-slate
	var border_w: int = 1

	if slot_kind == "trash":
		bg = Color(0.072, 0.068, 0.082, 1.0)
		border = Color(0.32, 0.22, 0.20, 1.0)
		if _is_hovered or _is_drop_highlighted:
			bg = Color(0.18, 0.10, 0.10, 1.0)
			border = Color(0.84, 0.44, 0.26, 1.0)
			border_w = 2
	elif item != null:
		var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
		bg = Color(0.115, 0.125, 0.165, 1.0).lerp(r_col, 0.15)
		border = r_col
		border_w = 2

	if _is_drop_highlighted and slot_kind != "trash":
		bg = bg.lerp(Color(0.26, 0.72, 0.48, 1.0), 0.26)
		border = Color(0.38, 0.90, 0.58, 1.0)
		border_w = 2

	if _new_pulse_timer > 0.0 and item != null:
		var pulse: float = clampf(_new_pulse_timer / 0.65, 0.0, 1.0)
		border = border.lerp(Color(0.96, 0.94, 0.88, 1.0), pulse * 0.85)
		bg = bg.lerp(Color(0.92, 0.78, 0.42, 1.0), pulse * 0.22)
		border_w = 2

	if _trigger_flash_timer > 0.0 and item != null:
		var fl: float = clampf(_trigger_flash_timer / 0.55, 0.0, 1.0)
		border = border.lerp(Color(1.0, 0.90, 0.40, 1.0), fl)
		bg = bg.lerp(Color(1.0, 0.82, 0.32, 1.0), fl * 0.40)
		border_w = 2

	if _is_hovered and item != null:
		border = Color(0.96, 0.94, 0.88, 1.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.02, 0.02, 0.03, 0.35)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 1)
	add_theme_stylebox_override("panel", sb)
	queue_redraw()


func _draw() -> void:
	var min_dim: float = minf(size.x, size.y)
	# Subtle inner depth shadow
	draw_line(Vector2(4.0, 2.0), Vector2(size.x - 4.0, 2.0), Color(0.02, 0.02, 0.03, 0.45), 1.5)
	draw_line(Vector2(2.0, 4.0), Vector2(2.0, size.y - 4.0), Color(0.02, 0.02, 0.03, 0.35), 1.0)

	if slot_kind == "trash":
		var trash_col: Color = Color(0.88, 0.52, 0.30, 0.95) if (_is_hovered or _is_drop_highlighted) else Color(0.56, 0.48, 0.44, 0.75)
		ItemGlyphs.draw_trash_icon(self, size * 0.5, clampf(min_dim * 0.58, 20.0, 30.0), trash_col)
		return

	if item != null:
		var show_mini: bool = (slot_kind == "stash") and item.is_relic()
		if show_mini:
			var rar_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
			ItemGlyphs.draw_mini_shape(self, item.get_grid_size(), Vector2(5.0, 5.0), 4.8, 1.2, rar_col)
		var offset: Vector2 = Vector2(2.0, 2.0) if show_mini else Vector2.ZERO
		var glyph_sz: float = clampf(min_dim * 0.74, 26.0, 42.0)
		ItemGlyphs.draw_item_glyph(self, item.slot_type, size * 0.5 + offset, glyph_sz, Color(0.96, 0.94, 0.90, 1.0), item.rotation)
		if _trigger_flash_timer > 0.0:
			var fl: float = clampf(_trigger_flash_timer / 0.55, 0.0, 1.0)
			var glow_rect := Rect2(Vector2.ZERO, size).grow((1.0 - fl) * 4.0)
			draw_rect(glow_rect, Color(1.0, 0.88, 0.38, fl * 0.75), false, 2.0)
	elif gear_hint_slot >= 0:
		var ghost_sz: float = clampf(min_dim * 0.58, 22.0, 34.0)
		ItemGlyphs.draw_item_glyph(self, gear_hint_slot, size * 0.5, ghost_sz, Color(0.68, 0.64, 0.58, 0.24), 0)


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
