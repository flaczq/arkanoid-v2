class_name InventoryPanel
extends PanelContainer

signal slot_item_hovered(item: ItemData, global_pos: Vector2)
signal slot_item_unhovered
signal tag_hovered(title: String, subtitle: String, desc: String, accent_col: Color, global_pos: Vector2)
signal tag_unhovered
signal drag_combos_changed(combos: Array, global_anchor: Vector2)
signal item_action_sfx(sfx_name: String)

const VOID_BG: Color = Color(0.173, 0.118, 0.086, 1.0)
const INK_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const PANEL_BG: Color = Color(0.969, 0.925, 0.831, 1.0)
const PANEL_INSET: Color = Color(0.902, 0.835, 0.706, 1.0)
const CARD_SURFACE: Color = Color(0.992, 0.969, 0.914, 1.0)
const CARD_HOVER: Color = Color(1.000, 0.988, 0.953, 1.0)
const BORDER_WOOD: Color = Color(0.557, 0.427, 0.298, 1.0)
const BONE_TEXT: Color = Color(0.173, 0.118, 0.086, 1.0)
const ASH_TEXT: Color = Color(0.435, 0.341, 0.247, 1.0)
const GOLD_ACCENT: Color = Color(0.922, 0.643, 0.125, 1.0)
const CRIMSON_ACCENT: Color = Color(0.859, 0.267, 0.275, 1.0)
const AZURE_ACCENT: Color = Color(0.247, 0.588, 0.871, 1.0)
const EMERALD_ACCENT: Color = Color(0.239, 0.659, 0.357, 1.0)

var inventory_system: InventorySystem = null
var backpack_grid: BackpackGrid = null
var gear_slots_ui: Dictionary = {} # gear_key -> ItemSlot
var stash_slots: Array[ItemSlot] = []

var _grid_header: Label = null
var _room_badge: Label = null
var _grid_box: PanelContainer = null
var _intro_banner: PanelContainer = null
var _intro_focus_active: bool = false
var _stash_header: Label = null
var _trash_slot: ItemSlot = null
var _tags_flow: HFlowContainer = null
var _stat_tiles: Dictionary = {}
var _interaction_locked: bool = false

# Live vitals & stat delta flashes / drag preview
var _has_live_vitals: bool = false
var _live_cur_hp: float = 0.0
var _live_max_hp: float = 0.0
var _live_shield_hp: int = 0
var _has_prev_stats: bool = false
var _prev_stat_totals: Dictionary = {}
var _stat_flash_timers: Dictionary = {}
var _stat_flash_colors: Dictionary = {}
var _last_bonus_ints: Dictionary = {}
var _drag_preview_deltas: Dictionary = {}

# Unified click-or-drag hold state
var _held_item: ItemData = null
var _held_origin_kind: String = "" # "grid" | "stash" | "gear"
var _held_origin_pos: Vector2i = Vector2i.ZERO
var _held_origin_rot: int = 0
var _held_origin_stash_idx: int = -1
var _held_origin_gear_key: String = ""
var _press_mouse_pos: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _drag_ghost: Control = null


class DragGhost extends Control:
	var item: ItemData = null

	func _init() -> void:
		top_level = true
		z_index = 120
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2.ZERO
		visible = false

	func set_item(p_item: ItemData) -> void:
		item = p_item
		custom_minimum_size = Vector2.ZERO
		visible = (item != null)
		if item != null:
			var sz: Vector2i = item.get_grid_size()
			size = Vector2(
				float(sz.x) * BackpackGrid.CELL_SIZE + float(sz.x - 1) * BackpackGrid.CELL_GAP,
				float(sz.y) * BackpackGrid.CELL_SIZE + float(sz.y - 1) * BackpackGrid.CELL_GAP
			)
			queue_redraw()

	func _draw() -> void:
		if item == null:
			return
		var rect := Rect2(Vector2.ZERO, size)
		var border: Color = ItemGlyphs.get_rarity_color(item.rarity)
		var bg := Color(CARD_SURFACE.r, CARD_SURFACE.g, CARD_SURFACE.b, 0.96).lerp(border, 0.16)
		# Warm drop shadow
		draw_rect(Rect2(Vector2(3.0, 4.0), size), Color(0.173, 0.118, 0.086, 0.22), true)
		# Sunlit cream drag tile
		draw_rect(rect, bg, true)
		draw_line(Vector2(2.0, 2.0), Vector2(size.x - 2.0, 2.0), Color(1.0, 0.992, 0.965, 0.85), 1.2)
		draw_line(Vector2(2.0, 2.0), Vector2(2.0, size.y - 2.0), Color(1.0, 0.992, 0.965, 0.85), 1.2)
		draw_rect(rect, border, false, 2.2)
		var glyph_dim: float = minf(size.x, size.y) * 0.78
		ItemGlyphs.draw_item_glyph(self, item.slot_type, size * 0.5, glyph_dim, Color(1.0, 1.0, 1.0, 1.0), item.rotation)


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(420.0, 720.0)
	_apply_panel_background()


func _apply_panel_background() -> void:
	var bg_tex: Texture2D = _load_inventory_bg()
	if bg_tex != null:
		var tex_sb := StyleBoxTexture.new()
		tex_sb.texture = bg_tex
		tex_sb.content_margin_left = 13
		tex_sb.content_margin_right = 13
		tex_sb.content_margin_top = 10
		tex_sb.content_margin_bottom = 52
		add_theme_stylebox_override("panel", tex_sb)
		return
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = PANEL_BG
	panel_sb.border_color = INK_COLOR
	panel_sb.border_width_left = 2
	panel_sb.content_margin_left = 13
	panel_sb.content_margin_right = 13
	panel_sb.content_margin_top = 10
	panel_sb.content_margin_bottom = 52
	add_theme_stylebox_override("panel", panel_sb)


func _load_inventory_bg() -> Texture2D:
	var res_path: String = "res://assets/ui/inventory_bg.png"
	if ResourceLoader.exists(res_path):
		var loaded: Variant = load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func has_held_item() -> bool:
	return _held_item != null


func set_interaction_locked(locked: bool) -> void:
	_interaction_locked = locked
	modulate = Color(0.84, 0.82, 0.78, 1.0) if locked else Color.WHITE
	_refresh_grid_header()
	if locked:
		cancel_held_item()
		slot_item_unhovered.emit()


func cancel_held_item() -> void:
	if _held_item == null:
		return
	_held_item.rotation = _held_origin_rot
	if _held_origin_kind == "grid":
		if bool(inventory_system.can_place_on_grid(_held_item, _held_origin_pos, null).get("valid", false)):
			var swapped: ItemData = inventory_system.place_on_grid(_held_item, _held_origin_pos)
			if swapped != null:
				inventory_system.add_to_stash(swapped)
		else:
			inventory_system.add_to_stash(_held_item)
	elif _held_origin_kind == "stash":
		inventory_system.place_in_stash_slot(_held_item, _held_origin_stash_idx)
	_clear_held()


func _process(delta: float) -> void:
	if _held_item != null and _drag_ghost != null:
		_drag_ghost.global_position = get_global_mouse_position() - _drag_ghost.size * 0.5
		if not _is_dragging and get_global_mouse_position().distance_to(_press_mouse_pos) > 8.0:
			_is_dragging = true
	if not _stat_flash_timers.is_empty():
		var expired: Array[String] = []
		for key: String in _stat_flash_timers.keys():
			var rem: float = float(_stat_flash_timers[key]) - delta
			if rem <= 0.0:
				expired.append(key)
				_stat_flash_timers[key] = 0.0
			else:
				_stat_flash_timers[key] = rem
			_refresh_tile_border(key)
		for key: String in expired:
			_stat_flash_timers.erase(key)
			_stat_flash_colors.erase(key)
			_refresh_tile_border(key)


func _input(event: InputEvent) -> void:
	if _interaction_locked or inventory_system == null:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_R:
			_rotate_action()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and _held_item != null:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_rotate_action()
			get_viewport().set_input_as_handled()


func _rotate_action() -> void:
	if _held_item != null:
		_held_item.rotate_cw()
		if _drag_ghost != null:
			(_drag_ghost as DragGhost).set_item(_held_item)
		if backpack_grid != null:
			backpack_grid.queue_redraw()
			backpack_grid.refresh_drag_combos()
		item_action_sfx.emit("equip")
	elif backpack_grid != null and backpack_grid.hover_cell.x >= 0:
		var entry: Dictionary = inventory_system.get_entry_at_cell(backpack_grid.hover_cell)
		if not entry.is_empty():
			var it: ItemData = entry.get("item", null) as ItemData
			if it != null and inventory_system.rotate_placed_item_in_place(it):
				item_action_sfx.emit("equip")


func build(p_inv: InventorySystem) -> void:
	inventory_system = p_inv
	for child in get_children():
		child.queue_free()
	gear_slots_ui.clear()
	stash_slots.clear()

	_drag_ghost = DragGhost.new()
	add_child(_drag_ghost)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 6)
	add_child(root_vbox)

	# 1. Top Section (~60px): Crisp 3-column horizontal Stats strip (HP, ATAK, SZYBKOŚĆ)
	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.custom_minimum_size = Vector2(0.0, 60.0)
	stats_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(stats_row)

	_stat_tiles.clear()
	_add_stat_tile(stats_row, "hp", "♥ HP")
	_add_stat_tile(stats_row, "atk", "⚔ ATAK")
	_add_stat_tile(stats_row, "speed", "⚡ SZYBKOŚĆ")

	# 2. Middle Section: Intro Focus Banner + PLECAK (6x5 Rectangular Grid)
	_intro_banner = PanelContainer.new()
	_intro_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_banner.visible = false
	var intro_sb := StyleBoxFlat.new()
	intro_sb.bg_color = Color(0.996, 0.945, 0.788, 0.98)
	intro_sb.border_color = Color("#F5C542")
	intro_sb.set_border_width_all(2)
	intro_sb.set_corner_radius_all(6)
	intro_sb.content_margin_left = 8
	intro_sb.content_margin_right = 8
	intro_sb.content_margin_top = 4
	intro_sb.content_margin_bottom = 4
	_intro_banner.add_theme_stylebox_override("panel", intro_sb)
	var intro_lbl := Label.new()
	intro_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_lbl.text = "1. Ułóż przedmioty w plecaku → potem celuj po lewej"
	intro_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	intro_lbl.add_theme_font_size_override("font_size", 12)
	intro_lbl.add_theme_color_override("font_color", Color(0.32, 0.20, 0.04, 1.0))
	_intro_banner.add_child(intro_lbl)
	root_vbox.add_child(_intro_banner)

	var header_row := HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(header_row)

	_grid_header = Label.new()
	_grid_header.text = "PLECAK (16/30)"
	_grid_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_header.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_grid_header.add_theme_font_size_override("font_size", 15)
	_grid_header.add_theme_color_override("font_color", BONE_TEXT)
	header_row.add_child(_grid_header)

	_room_badge = Label.new()
	_room_badge.text = "POKÓJ 1/3"
	_room_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_room_badge.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_room_badge.add_theme_font_size_override("font_size", 12)
	_room_badge.add_theme_color_override("font_color", Color(0.62, 0.42, 0.14, 1.0))
	header_row.add_child(_room_badge)

	_grid_box = PanelContainer.new()
	_grid_box.focus_mode = Control.FOCUS_NONE
	_apply_grid_box_style(_intro_focus_active)
	root_vbox.add_child(_grid_box)

	var grid_center := CenterContainer.new()
	grid_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_box.add_child(grid_center)

	backpack_grid = BackpackGrid.new()
	backpack_grid.setup(inventory_system)
	backpack_grid.cell_pressed.connect(_on_grid_cell_pressed)
	backpack_grid.cell_released.connect(_on_grid_cell_released)
	backpack_grid.item_hovered.connect(func(it: ItemData, gpos: Vector2) -> void: slot_item_hovered.emit(it, gpos))
	backpack_grid.item_unhovered.connect(func() -> void: slot_item_unhovered.emit())
	backpack_grid.drag_combos_changed.connect(func(combos: Array, gpos: Vector2) -> void: drag_combos_changed.emit(combos, gpos))
	backpack_grid.drag_preview_changed.connect(_on_drag_preview_changed)
	grid_center.add_child(backpack_grid)

	# 3. Series, Combos & Skill Tags
	_tags_flow = HFlowContainer.new()
	_tags_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags_flow.visible = false
	_tags_flow.add_theme_constant_override("h_separation", 6)
	_tags_flow.add_theme_constant_override("v_separation", 5)
	root_vbox.add_child(_tags_flow)

	# 4. Bottom 7-Slot Stash Row + 1 Trash Slot (all in 1 clean row, bottom 48px kept clear for ControlsBar)
	_stash_header = Label.new()
	_stash_header.text = "SCHOWEK (0/7)"
	_stash_header.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_stash_header.add_theme_font_size_override("font_size", 11)
	_stash_header.add_theme_color_override("font_color", ASH_TEXT)
	root_vbox.add_child(_stash_header)

	var stash_center := CenterContainer.new()
	stash_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(stash_center)

	var stash_hbox := HBoxContainer.new()
	stash_hbox.add_theme_constant_override("separation", 4)
	stash_center.add_child(stash_hbox)

	for idx in InventorySystem.STASH_SIZE:
		var slot := ItemSlot.new()
		slot.setup(inventory_system, "stash", idx, "", Vector2(46.0, 48.0))
		slot.slot_pressed.connect(_on_slot_pressed)
		slot.slot_released.connect(_on_slot_released)
		slot.item_hovered.connect(func(it: ItemData, node: Control) -> void:
			if _held_item == null:
				slot_item_hovered.emit(it, node.global_position)
		)
		slot.item_unhovered.connect(func(_node: Control) -> void: slot_item_unhovered.emit())
		stash_hbox.add_child(slot)
		stash_slots.append(slot)

	_trash_slot = ItemSlot.new()
	_trash_slot.setup(inventory_system, "trash", -1, "", Vector2(44.0, 48.0))
	_trash_slot.tooltip_text = "Usuń przedmiot"
	_trash_slot.slot_pressed.connect(_on_slot_pressed)
	_trash_slot.slot_released.connect(_on_slot_released)
	stash_hbox.add_child(_trash_slot)

	inventory_system.inventory_changed.connect(refresh_items)
	inventory_system.stats_changed.connect(update_stats)
	inventory_system.item_picked_up.connect(_on_item_picked_up)
	inventory_system.relic_triggered.connect(_on_relic_triggered)
	refresh_items()
	update_stats(inventory_system.stats)


func _on_grid_cell_pressed(cell: Vector2i, button: int) -> void:
	if _interaction_locked or inventory_system == null or cell.x < 0:
		return
	if button == MOUSE_BUTTON_RIGHT and _held_item == null:
		var entry: Dictionary = inventory_system.get_entry_at_cell(cell)
		if not entry.is_empty():
			var it: ItemData = entry.get("item", null) as ItemData
			if it != null and inventory_system.move_grid_item_to_stash(it):
				slot_item_unhovered.emit()
				item_action_sfx.emit("equip")
		return

	if button != MOUSE_BUTTON_LEFT:
		return

	if _held_item == null:
		var entry: Dictionary = inventory_system.get_entry_at_cell(cell)
		if not entry.is_empty():
			var it: ItemData = entry.get("item", null) as ItemData
			var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
			inventory_system.remove_from_grid(it)
			_pick_up(it, "grid", pos, -1, "")
	else:
		_try_drop_on_grid()


func _on_grid_cell_released(cell: Vector2i, button: int) -> void:
	if _interaction_locked:
		return
	if button == MOUSE_BUTTON_LEFT and _held_item != null and _is_dragging and cell.x >= 0:
		_try_drop_on_grid()


func _try_drop_on_grid() -> void:
	if _held_item == null or backpack_grid == null:
		return
	var origin: Vector2i = backpack_grid.get_place_origin_for_held()
	if origin.x < 0:
		return
	var check: Dictionary = inventory_system.can_place_on_grid(_held_item, origin, _held_item)
	if not bool(check.get("valid", false)):
		item_action_sfx.emit("hurt")
		return
	var placed_item: ItemData = _held_item
	var swapped: ItemData = inventory_system.place_on_grid(placed_item, origin)
	item_action_sfx.emit("equip")
	if swapped != null:
		# Single-Item Swap: pick swapped item up cleanly into hand
		_pick_up(swapped, "grid", origin, -1, "")
		_is_dragging = false
	else:
		_clear_held()


func _on_slot_pressed(slot_node: ItemSlot, button: int) -> void:
	if _interaction_locked or inventory_system == null:
		return
	if slot_node.slot_kind == "trash":
		if button == MOUSE_BUTTON_LEFT and _held_item != null:
			_clear_held()
			item_action_sfx.emit("equip")
		return

	if slot_node.slot_kind != "stash":
		return
	var idx: int = int(slot_node.slot_id)
	if button == MOUSE_BUTTON_RIGHT and _held_item == null:
		if inventory_system.auto_place_from_stash(idx):
			slot_item_unhovered.emit()
			item_action_sfx.emit("equip")
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	if _held_item == null:
		var it: ItemData = inventory_system.take_from_stash(idx)
		if it != null:
			_pick_up(it, "stash", Vector2i.ZERO, idx, "")
	else:
		_try_drop_on_stash(idx)


func _on_slot_released(slot_node: ItemSlot, button: int) -> void:
	if _interaction_locked:
		return
	if button == MOUSE_BUTTON_LEFT and _held_item != null and _is_dragging:
		if slot_node.slot_kind == "trash":
			_clear_held()
			item_action_sfx.emit("equip")
		elif slot_node.slot_kind == "stash":
			_try_drop_on_stash(int(slot_node.slot_id))


func _try_drop_on_stash(idx: int) -> void:
	if _held_item == null:
		return
	var prev: ItemData = inventory_system.place_in_stash_slot(_held_item, idx)
	item_action_sfx.emit("equip")
	if prev != null:
		_pick_up(prev, "stash", Vector2i.ZERO, idx, "")
		_is_dragging = false
	else:
		_clear_held()


func _pick_up(item: ItemData, kind: String, pos: Vector2i, stash_idx: int, gear_key: String) -> void:
	_held_item = item
	_held_origin_kind = kind
	_held_origin_pos = pos
	_held_origin_rot = item.rotation
	_held_origin_stash_idx = stash_idx
	_held_origin_gear_key = gear_key
	_press_mouse_pos = get_global_mouse_position()
	_is_dragging = false
	slot_item_unhovered.emit()
	_refresh_gear_drop_highlights()
	if backpack_grid != null:
		backpack_grid.set_held_item(item)
	if _drag_ghost != null:
		(_drag_ghost as DragGhost).set_item(item)
		_drag_ghost.global_position = get_global_mouse_position() - _drag_ghost.size * 0.5


func _clear_held() -> void:
	_held_item = null
	_held_origin_gear_key = ""
	_is_dragging = false
	_refresh_gear_drop_highlights()
	if backpack_grid != null:
		backpack_grid.set_held_item(null)
	if _drag_ghost != null:
		(_drag_ghost as DragGhost).set_item(null)


func _refresh_gear_drop_highlights() -> void:
	if _trash_slot != null:
		_trash_slot.set_drop_highlighted(_held_item != null)


func set_room_progress(room_num: int, total_rooms: int = 3) -> void:
	if _room_badge == null:
		return
	if total_rooms <= 0:
		_room_badge.text = "POKÓJ %d • ∞" % room_num
	else:
		_room_badge.text = "POKÓJ %d/%d" % [room_num, total_rooms]


func _refresh_grid_header() -> void:
	if _grid_header == null or inventory_system == null:
		return
	if _interaction_locked:
		_grid_header.text = "PLECAK (%d/%d) • WALKA" % [inventory_system.get_unlocked_count(), inventory_system.get_shape_cell_count()]
	else:
		_grid_header.text = "PLECAK (%d/%d)" % [inventory_system.get_unlocked_count(), inventory_system.get_shape_cell_count()]


func refresh_items() -> void:
	if inventory_system == null:
		return
	for i in stash_slots.size():
		stash_slots[i].set_item(inventory_system.get_stash_item(i))
	_refresh_grid_header()
	if _stash_header != null:
		_stash_header.text = "SCHOWEK (%d/%d)" % [inventory_system.get_stash_count(), InventorySystem.STASH_SIZE]
	if backpack_grid != null:
		backpack_grid.queue_redraw()


func _on_item_picked_up(_item: ItemData, slot_idx: int) -> void:
	if slot_idx >= 0 and slot_idx < stash_slots.size():
		stash_slots[slot_idx].flash_new()


func _on_gear_triggered(gear_key: String) -> void:
	var slot: ItemSlot = gear_slots_ui.get(gear_key, null) as ItemSlot
	if slot != null:
		slot.flash_triggered()


func _on_relic_triggered(item: ItemData, _amp: float, _combo_ids: Array) -> void:
	if backpack_grid != null and item != null:
		backpack_grid.flash_item(item.id)


func set_intro_focus(active: bool) -> void:
	_intro_focus_active = active
	if _intro_banner != null:
		_intro_banner.visible = active
	_apply_grid_box_style(active)


func _apply_grid_box_style(highlighted: bool) -> void:
	if _grid_box == null:
		return
	var g_sb := StyleBoxFlat.new()
	g_sb.bg_color = PANEL_INSET
	g_sb.border_color = Color("#F5C542") if highlighted else BORDER_WOOD
	g_sb.set_border_width_all(3 if highlighted else 2)
	g_sb.set_corner_radius_all(12)
	g_sb.content_margin_left = 10
	g_sb.content_margin_right = 10
	g_sb.content_margin_top = 12
	g_sb.content_margin_bottom = 12
	_grid_box.add_theme_stylebox_override("panel", g_sb)


func set_live_vitals(cur_hp: float, max_hp: float, shield_hp: int) -> void:
	_has_live_vitals = true
	_live_cur_hp = maxf(0.0, cur_hp)
	_live_max_hp = maxf(1.0, max_hp)
	_live_shield_hp = maxi(0, shield_hp)
	_refresh_hp_tile_display()


func _refresh_hp_tile_display() -> void:
	var tile: Dictionary = _stat_tiles.get("hp", {})
	if tile.is_empty():
		return
	var val_lbl: Label = tile["value"] as Label
	if _has_live_vitals:
		var cur_i: int = int(ceil(_live_cur_hp)) if _live_cur_hp > 0.0 else 0
		var max_i: int = int(round(_live_max_hp))
		val_lbl.text = "%d/%d 🛡%d" % [cur_i, max_i, _live_shield_hp] if _live_shield_hp > 0 else "%d/%d" % [cur_i, max_i]
		var is_low: bool = (_live_cur_hp / _live_max_hp) <= 0.35
		val_lbl.add_theme_color_override("font_color", Color("#C62828") if is_low else BONE_TEXT)
		_refresh_tile_border("hp")
	else:
		val_lbl.add_theme_color_override("font_color", BONE_TEXT)


func _on_drag_preview_changed(held_item: ItemData, origin: Vector2i, valid: bool, swap_item: ItemData) -> void:
	_drag_preview_deltas.clear()
	if held_item != null and valid and inventory_system != null:
		var d_hp: float = float(held_item.modifiers.get("max_hp", 0.0))
		var d_atk: float = float(held_item.modifiers.get("attack_damage", 0.0))
		var d_spd: float = float(held_item.modifiers.get("move_speed", 0.0))
		if swap_item != null:
			d_hp -= float(swap_item.modifiers.get("max_hp", 0.0))
			d_atk -= float(swap_item.modifiers.get("attack_damage", 0.0))
			d_spd -= float(swap_item.modifiers.get("move_speed", 0.0))
		for entry: Dictionary in inventory_system.placed_items:
			var other: ItemData = entry.get("item", null) as ItemData
			if other == null or other == held_item or other == swap_item:
				continue
			var o_pos: Vector2i = entry.get("pos", Vector2i.ZERO)
			if ItemData.are_items_adjacent(held_item, origin, other, o_pos):
				var combo: Dictionary = ItemData.get_combo_between(held_item, other)
				if not combo.is_empty():
					d_hp += float(combo.get("hp", 0.0))
					d_atk += float(combo.get("atk", 0.0))
					d_spd += float(combo.get("spd", 0.0))
		_drag_preview_deltas["hp"] = int(round(d_hp))
		_drag_preview_deltas["atk"] = int(round(d_atk))
		_drag_preview_deltas["speed"] = int(round(d_spd))
	for key: String in ["hp", "atk", "speed"]:
		_refresh_bonus_label(key)


func update_stats(s: HeroStats) -> void:
	if _stat_tiles.is_empty():
		return
	var next_totals: Dictionary = {
		"hp": s.max_hp,
		"atk": s.attack_damage,
		"speed": s.move_speed,
	}
	if _has_prev_stats:
		for key: String in ["hp", "atk", "speed"]:
			var diff: float = float(next_totals[key]) - float(_prev_stat_totals.get(key, 0.0))
			if absf(diff) > 0.01:
				_trigger_stat_flash(key, diff > 0.0)
	_prev_stat_totals = next_totals
	_has_prev_stats = true

	_set_stat_tile("hp", s.max_hp, s.bonus_hp)
	_set_stat_tile("atk", s.attack_damage, s.bonus_attack)
	_set_stat_tile("speed", s.move_speed, s.bonus_speed)
	if _has_live_vitals:
		_live_max_hp = maxf(1.0, s.max_hp)
		_refresh_hp_tile_display()

	if _tags_flow != null:
		for child in _tags_flow.get_children():
			_tags_flow.remove_child(child)
			child.queue_free()
		for ser: Dictionary in s.active_series:
			var sname: String = str(ser.get("name", ""))
			if not sname.is_empty():
				var scol: Color = ser.get("color", BORDER_WOOD) as Color
				var sdesc: String = str(ser.get("desc", ""))
				_add_pill_badge(sname, false, scol, "Seria Uzbrojenia", sdesc, [])
		for c: Dictionary in s.active_combos:
			var cname: String = str(c.get("name", ""))
			if not cname.is_empty():
				var ccol: Color = c.get("color", GOLD_ACCENT) as Color
				var cdesc: String = str(c.get("desc", ""))
				var citems: Array = c.get("items", []) as Array
				_add_pill_badge("★ " + cname, true, ccol, "Kombo Reliktów", cdesc, citems)
		for tag: Dictionary in s.skill_tags:
			var lbl: String = str(tag.get("label", ""))
			if not lbl.is_empty():
				var is_active: bool = str(tag.get("kind", "passive")) == "active"
				var tdesc: String = str(tag.get("desc", ""))
				var sub: String = "Umiejętność Aktywna" if is_active else "Umiejętność Pasywna"
				var tcol: Color = GOLD_ACCENT if is_active else AZURE_ACCENT
				_add_pill_badge(lbl, is_active, tcol, sub, tdesc, [])
		_tags_flow.visible = _tags_flow.get_child_count() > 0


func _trigger_stat_flash(key: String, is_increase: bool) -> void:
	_stat_flash_timers[key] = 0.55
	_stat_flash_colors[key] = EMERALD_ACCENT if is_increase else CRIMSON_ACCENT
	_refresh_tile_border(key)


func _refresh_tile_border(key: String) -> void:
	var tile: Dictionary = _stat_tiles.get(key, {})
	if tile.is_empty():
		return
	var sb: StyleBoxFlat = tile["sb"] as StyleBoxFlat
	var rem: float = float(_stat_flash_timers.get(key, 0.0))
	if rem > 0.0:
		var t: float = clampf(rem / 0.55, 0.0, 1.0)
		var f_col: Color = _stat_flash_colors.get(key, EMERALD_ACCENT) as Color
		sb.border_color = BORDER_WOOD.lerp(f_col, t)
		sb.set_border_width_all(2 if t > 0.2 else 1)
	elif key == "hp" and _has_live_vitals and (_live_cur_hp / _live_max_hp) <= 0.35:
		sb.border_color = Color("#C62828")
		sb.set_border_width_all(2)
	else:
		sb.border_color = BORDER_WOOD
		sb.set_border_width_all(1)


func _set_stat_tile(key: String, total_val: float, bonus_val: float) -> void:
	var tile: Dictionary = _stat_tiles.get(key, {})
	if tile.is_empty():
		return
	if key != "hp" or not _has_live_vitals:
		(tile["value"] as Label).text = "%d" % int(round(total_val))
	_last_bonus_ints[key] = int(round(bonus_val))
	_refresh_bonus_label(key)


func _refresh_bonus_label(key: String) -> void:
	var tile: Dictionary = _stat_tiles.get(key, {})
	if tile.is_empty():
		return
	var bonus_lbl: Label = tile["bonus"] as Label
	if _drag_preview_deltas.has(key):
		var delta_i: int = int(_drag_preview_deltas[key])
		if delta_i > 0:
			bonus_lbl.text = "+%d" % delta_i
			bonus_lbl.add_theme_color_override("font_color", EMERALD_ACCENT)
			bonus_lbl.visible = true
			return
		elif delta_i < 0:
			bonus_lbl.text = "%d" % delta_i
			bonus_lbl.add_theme_color_override("font_color", CRIMSON_ACCENT)
			bonus_lbl.visible = true
			return
	var bonus_int: int = int(_last_bonus_ints.get(key, 0))
	if bonus_int > 0:
		bonus_lbl.text = "+%d" % bonus_int
		bonus_lbl.add_theme_color_override("font_color", EMERALD_ACCENT)
		bonus_lbl.visible = true
	else:
		bonus_lbl.text = ""
		bonus_lbl.visible = false


func _add_stat_tile(parent_row: BoxContainer, key: String, title: String) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CARD_SURFACE.r, CARD_SURFACE.g, CARD_SURFACE.b, 0.96)
	sb.border_color = BORDER_WOOD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	tile.add_theme_stylebox_override("panel", sb)
	parent_row.add_child(tile)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 0)
	tile.add_child(vbox)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = title
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	name_lbl.add_theme_font_size_override("font_size", 10)
	name_lbl.add_theme_color_override("font_color", ASH_TEXT)
	vbox.add_child(name_lbl)

	var val_row := HBoxContainer.new()
	val_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_row.alignment = BoxContainer.ALIGNMENT_CENTER
	val_row.add_theme_constant_override("separation", 4)
	vbox.add_child(val_row)

	var val_lbl := Label.new()
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_lbl.text = "0"
	val_lbl.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	val_lbl.add_theme_font_size_override("font_size", 20)
	val_lbl.add_theme_color_override("font_color", BONE_TEXT)
	val_row.add_child(val_lbl)

	var bonus_lbl := Label.new()
	bonus_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bonus_lbl.text = ""
	bonus_lbl.visible = false
	bonus_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bonus_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	bonus_lbl.add_theme_font_size_override("font_size", 12)
	bonus_lbl.add_theme_color_override("font_color", EMERALD_ACCENT)
	val_row.add_child(bonus_lbl)

	_stat_tiles[key] = {"panel": tile, "sb": sb, "value": val_lbl, "bonus": bonus_lbl}


func _add_pill_badge(badge_text: String, is_gold: bool, custom_accent: Color = Color.TRANSPARENT, subtitle: String = "", desc: String = "", item_ids: Array = []) -> void:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.mouse_default_cursor_shape = Control.CURSOR_HELP
	var has_custom: bool = custom_accent.a > 0.01
	var text_col: Color = Color(0.557, 0.322, 0.024, 1.0) if is_gold else INK_COLOR
	var border_col: Color = custom_accent if has_custom else (GOLD_ACCENT if is_gold else BORDER_WOOD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD_SURFACE.lerp(GOLD_ACCENT, 0.24) if is_gold else CARD_SURFACE
	sb.border_color = Color(border_col.r, border_col.g, border_col.b, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = badge_text
	lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", text_col)
	pill.add_child(lbl)

	var accent_out: Color = text_col
	var ids_copy: Array = item_ids.duplicate()
	pill.mouse_entered.connect(func() -> void:
		if _held_item == null:
			tag_hovered.emit(badge_text, subtitle, desc, accent_out, pill.global_position)
		if not ids_copy.is_empty() and backpack_grid != null:
			backpack_grid.set_highlighted_items(ids_copy)
	)
	pill.mouse_exited.connect(func() -> void:
		tag_unhovered.emit()
		if backpack_grid != null:
			backpack_grid.set_highlighted_items([])
	)
	_tags_flow.add_child(pill)
