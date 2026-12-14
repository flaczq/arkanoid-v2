class_name InventoryPanel
extends PanelContainer

signal slot_item_hovered(item: ItemData, global_pos: Vector2)
signal slot_item_unhovered
signal tag_hovered(title: String, subtitle: String, desc: String, accent_col: Color, global_pos: Vector2)
signal tag_unhovered
signal drag_combos_changed(combos: Array, global_anchor: Vector2)
signal item_action_sfx(sfx_name: String)

var inventory_system: InventorySystem = null
var backpack_grid: BackpackGrid = null
var gear_slots_ui: Dictionary = {} # gear_key -> ItemSlot
var stash_slots: Array[ItemSlot] = []

var _grid_header: Label = null
var _stash_header: Label = null
var _trash_slot: ItemSlot = null
var _tags_flow: HFlowContainer = null
var _stat_tiles: Dictionary = {}
var _interaction_locked: bool = false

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


class _PaperDollBackdrop extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var line_col := Color(0.46, 0.39, 0.28, 0.55)
		var sil_col := Color(0.13, 0.14, 0.18, 0.72)
		# Connector lines behind helm (83..129, 2..44) -> armor (79..133, 48..102) -> boots (79..133, 108..150)
		# and weapon (12..58, 42..110) -> armor <- offhand (154..200, 42..110)
		draw_line(Vector2(106.0, 44.0), Vector2(106.0, 48.0), line_col, 2.0)
		draw_line(Vector2(106.0, 102.0), Vector2(106.0, 108.0), line_col, 2.0)
		draw_line(Vector2(58.0, 75.0), Vector2(79.0, 75.0), line_col, 2.0)
		draw_line(Vector2(133.0, 75.0), Vector2(154.0, 75.0), line_col, 2.0)

		# Subtle stylized Knight silhouette behind all 5 slots
		var torso := PackedVector2Array([
			Vector2(80.0, 48.0),
			Vector2(132.0, 48.0),
			Vector2(148.0, 66.0),
			Vector2(134.0, 114.0),
			Vector2(78.0, 114.0),
			Vector2(64.0, 66.0),
		])
		draw_colored_polygon(torso, sil_col)
		draw_circle(Vector2(106.0, 24.0), 17.0, sil_col)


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
		var bg := Color(0.118, 0.128, 0.172, 0.94).lerp(border, 0.14)
		# Soft drop shadow
		draw_rect(Rect2(Vector2(3.0, 4.0), size), Color(0.02, 0.02, 0.03, 0.45), true)
		# Unified sculpted tabletop tile (no internal dividing lines)
		draw_rect(rect, bg, true)
		draw_line(Vector2(2.0, 2.0), Vector2(size.x - 2.0, 2.0), Color(0.95, 0.91, 0.80, 0.24), 1.5)
		draw_line(Vector2(2.0, 2.0), Vector2(2.0, size.y - 2.0), Color(0.95, 0.91, 0.80, 0.24), 1.5)
		draw_rect(rect, border, false, 2.0)
		var glyph_dim: float = minf(size.x, size.y) * 0.78
		ItemGlyphs.draw_item_glyph(self, item.slot_type, size * 0.5, glyph_dim, Color(0.96, 0.94, 0.90, 1.0), item.rotation)


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(420.0, 720.0)

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.063, 0.075, 0.106, 1.0)
	panel_sb.border_color = Color(0.165, 0.196, 0.265, 1.0)
	panel_sb.border_width_left = 2
	panel_sb.content_margin_left = 13
	panel_sb.content_margin_right = 13
	panel_sb.content_margin_top = 10
	panel_sb.content_margin_bottom = 52
	add_theme_stylebox_override("panel", panel_sb)


func has_held_item() -> bool:
	return _held_item != null


func set_interaction_locked(locked: bool) -> void:
	_interaction_locked = locked
	if locked:
		cancel_held_item()
		slot_item_unhovered.emit()


func cancel_held_item() -> void:
	if _held_item == null:
		return
	_held_item.rotation = _held_origin_rot
	if _held_origin_kind == "grid":
		if not inventory_system.is_backpack_locked() and bool(inventory_system.can_place_on_grid(_held_item, _held_origin_pos, null).get("valid", false)):
			var swapped: ItemData = inventory_system.place_on_grid(_held_item, _held_origin_pos)
			if swapped != null:
				inventory_system.add_to_stash(swapped)
		else:
			inventory_system.add_to_stash(_held_item)
	elif _held_origin_kind == "stash":
		inventory_system.place_in_stash_slot(_held_item, _held_origin_stash_idx)
	elif _held_origin_kind == "gear":
		inventory_system.equip_gear(_held_item)
	_clear_held()


func _process(_delta: float) -> void:
	if _held_item != null and _drag_ghost != null:
		_drag_ghost.global_position = get_global_mouse_position() - _drag_ghost.size * 0.5
		if not _is_dragging and get_global_mouse_position().distance_to(_press_mouse_pos) > 8.0:
			_is_dragging = true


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
		if inventory_system.is_backpack_locked():
			item_action_sfx.emit("hurt")
			return
		var entry: Dictionary = inventory_system.get_entry_at_cell(backpack_grid.hover_cell)
		if not entry.is_empty():
			var it: ItemData = entry.get("item", null) as ItemData
			var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
			if it != null and inventory_system.is_item_locked_by_sweep(it, pos):
				item_action_sfx.emit("hurt")
				return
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

	# 1. Top Section (154px): 5-Slot PoE Knight Paper-Doll (212x154) + Big Readable Stats (174x154)
	var top_hbox := HBoxContainer.new()
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(top_hbox)

	var doll_panel := PanelContainer.new()
	doll_panel.focus_mode = Control.FOCUS_NONE
	doll_panel.custom_minimum_size = Vector2(212.0, 154.0)
	var doll_sb := StyleBoxFlat.new()
	doll_sb.bg_color = Color(0.058, 0.064, 0.090, 1.0)
	doll_sb.border_color = Color(0.286, 0.259, 0.231, 0.9)
	doll_sb.set_border_width_all(1)
	doll_sb.set_corner_radius_all(8)
	doll_panel.add_theme_stylebox_override("panel", doll_sb)
	top_hbox.add_child(doll_panel)

	var doll_canvas := Control.new()
	doll_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll_canvas.custom_minimum_size = Vector2(212.0, 154.0)
	doll_panel.add_child(doll_canvas)

	var backdrop := _PaperDollBackdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	doll_canvas.add_child(backdrop)

	_add_gear_slot(doll_canvas, "helm", ItemData.SlotType.HELM, Vector2(83.0, 2.0), Vector2(46.0, 40.0))
	_add_gear_slot(doll_canvas, "weapon", ItemData.SlotType.WEAPON, Vector2(12.0, 40.0), Vector2(46.0, 66.0))
	_add_gear_slot(doll_canvas, "armor", ItemData.SlotType.ARMOR, Vector2(79.0, 46.0), Vector2(54.0, 52.0))
	_add_gear_slot(doll_canvas, "offhand", ItemData.SlotType.OFFHAND, Vector2(154.0, 40.0), Vector2(46.0, 66.0))
	_add_gear_slot(doll_canvas, "boots", ItemData.SlotType.BOOTS, Vector2(79.0, 104.0), Vector2(54.0, 42.0))

	var stats_col := VBoxContainer.new()
	stats_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_col.custom_minimum_size = Vector2(174.0, 154.0)
	stats_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_col.add_theme_constant_override("separation", 5)
	top_hbox.add_child(stats_col)

	_stat_tiles.clear()
	_add_stat_tile(stats_col, "hp", "HP")
	_add_stat_tile(stats_col, "atk", "ATAK")
	_add_stat_tile(stats_col, "speed", "SZYBKOŚĆ")

	# 2. Middle Section: PLECAK (7x4 Sweep-Line Relic Grid)
	_grid_header = Label.new()
	_grid_header.text = "PLECAK (15/28) • UKŁADANIE"
	_grid_header.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_grid_header.add_theme_font_size_override("font_size", 16)
	_grid_header.add_theme_color_override("font_color", Color(0.92, 0.90, 0.88, 1.0))
	root_vbox.add_child(_grid_header)

	var grid_box := PanelContainer.new()
	grid_box.focus_mode = Control.FOCUS_NONE
	var g_sb := StyleBoxFlat.new()
	g_sb.bg_color = Color(0.048, 0.056, 0.082, 1.0)
	g_sb.border_color = Color(0.165, 0.196, 0.265, 1.0)
	g_sb.set_border_width_all(1)
	g_sb.set_corner_radius_all(8)
	g_sb.content_margin_left = 6
	g_sb.content_margin_right = 6
	g_sb.content_margin_top = 8
	g_sb.content_margin_bottom = 6
	grid_box.add_theme_stylebox_override("panel", g_sb)
	root_vbox.add_child(grid_box)

	var grid_center := CenterContainer.new()
	grid_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_box.add_child(grid_center)

	backpack_grid = BackpackGrid.new()
	backpack_grid.setup(inventory_system)
	backpack_grid.cell_pressed.connect(_on_grid_cell_pressed)
	backpack_grid.cell_released.connect(_on_grid_cell_released)
	backpack_grid.item_hovered.connect(func(it: ItemData, gpos: Vector2) -> void: slot_item_hovered.emit(it, gpos))
	backpack_grid.item_unhovered.connect(func() -> void: slot_item_unhovered.emit())
	backpack_grid.drag_combos_changed.connect(func(combos: Array, gpos: Vector2) -> void: drag_combos_changed.emit(combos, gpos))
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
	_stash_header.add_theme_color_override("font_color", Color(0.70, 0.69, 0.76, 1.0))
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
	inventory_system.gear_triggered.connect(_on_gear_triggered)
	inventory_system.relic_triggered.connect(_on_relic_triggered)
	inventory_system.sweep_updated.connect(_on_sweep_updated)
	refresh_items()
	update_stats(inventory_system.stats)


func _add_gear_slot(parent: Control, gear_key: String, hint_slot: int, pos: Vector2, sz: Vector2) -> void:
	var slot := ItemSlot.new()
	slot.gear_hint_slot = hint_slot
	slot.setup(inventory_system, "gear", gear_key, "", sz)
	slot.position = pos
	slot.size = sz
	slot.slot_pressed.connect(_on_slot_pressed)
	slot.slot_released.connect(_on_slot_released)
	slot.item_hovered.connect(func(it: ItemData, node: Control) -> void:
		if _held_item == null:
			slot_item_hovered.emit(it, node.global_position)
	)
	slot.item_unhovered.connect(func(_node: Control) -> void: slot_item_unhovered.emit())
	parent.add_child(slot)
	gear_slots_ui[gear_key] = slot


func _on_grid_cell_pressed(cell: Vector2i, button: int) -> void:
	if _interaction_locked or inventory_system == null or cell.x < 0:
		return
	if inventory_system.is_backpack_locked():
		if button == MOUSE_BUTTON_LEFT or button == MOUSE_BUTTON_RIGHT:
			item_action_sfx.emit("hurt")
		return
	if button == MOUSE_BUTTON_RIGHT and _held_item == null:
		var entry: Dictionary = inventory_system.get_entry_at_cell(cell)
		if not entry.is_empty():
			var it: ItemData = entry.get("item", null) as ItemData
			var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
			if it != null and inventory_system.is_item_locked_by_sweep(it, pos):
				item_action_sfx.emit("hurt")
				return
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
			if it != null and inventory_system.is_item_locked_by_sweep(it, pos):
				item_action_sfx.emit("hurt")
				return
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
	if inventory_system.is_backpack_locked():
		item_action_sfx.emit("hurt")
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
	inventory_system.mark_item_spent_if_behind_sweep(placed_item, origin)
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
	if slot_node.slot_kind == "gear":
		var gkey: String = str(slot_node.slot_id)
		if button == MOUSE_BUTTON_RIGHT and _held_item == null:
			if inventory_system.get_gear(gkey) != null:
				var empty_idx: int = inventory_system.find_first_empty_stash_slot()
				if empty_idx >= 0:
					var removed: ItemData = inventory_system.unequip_gear(gkey)
					if removed != null:
						inventory_system.place_in_stash_slot(removed, empty_idx)
						slot_item_unhovered.emit()
						item_action_sfx.emit("equip")
				else:
					item_action_sfx.emit("hurt")
			return
		if button != MOUSE_BUTTON_LEFT:
			return
		if _held_item == null:
			var g_it: ItemData = inventory_system.unequip_gear(gkey)
			if g_it != null:
				_pick_up(g_it, "gear", Vector2i.ZERO, -1, gkey)
		else:
			_try_drop_on_gear(gkey)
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
		elif slot_node.slot_kind == "gear":
			_try_drop_on_gear(str(slot_node.slot_id))


func _try_drop_on_gear(gkey: String) -> void:
	if _held_item == null:
		return
	if not _held_item.is_gear() or InventorySystem.gear_key_for_slot(_held_item.slot_type) != gkey:
		item_action_sfx.emit("hurt")
		return
	var prev: ItemData = inventory_system.equip_gear(_held_item)
	item_action_sfx.emit("equip")
	if prev != null:
		var target_slot: int = -1
		if _held_origin_kind == "stash" and _held_origin_stash_idx >= 0 and inventory_system.get_stash_item(_held_origin_stash_idx) == null:
			target_slot = _held_origin_stash_idx
		else:
			target_slot = inventory_system.find_first_empty_stash_slot()
		if target_slot >= 0:
			inventory_system.place_in_stash_slot(prev, target_slot)
			_clear_held()
		else:
			_pick_up(prev, "stash", Vector2i.ZERO, -1, "")
			_is_dragging = false
	else:
		_clear_held()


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
	var match_key: String = ""
	if _held_item != null and _held_item.is_gear():
		match_key = InventorySystem.gear_key_for_slot(_held_item.slot_type)
	for gkey: String in gear_slots_ui.keys():
		var slot: ItemSlot = gear_slots_ui[gkey] as ItemSlot
		if slot != null:
			slot.set_drop_highlighted(gkey == match_key and not match_key.is_empty())
	if _trash_slot != null:
		_trash_slot.set_drop_highlighted(_held_item != null)


func _refresh_grid_header() -> void:
	if _grid_header == null or inventory_system == null:
		return
	var suffix: String = "AKTYWACJA 🔒" if inventory_system.is_backpack_locked() else "UKŁADANIE"
	_grid_header.text = "PLECAK (%d/%d) • %s" % [inventory_system.get_unlocked_count(), InventorySystem.GRID_CELLS, suffix]


func refresh_items() -> void:
	if inventory_system == null:
		return
	for gkey: String in gear_slots_ui.keys():
		var slot: ItemSlot = gear_slots_ui[gkey] as ItemSlot
		if slot != null:
			slot.set_item(inventory_system.get_gear(gkey))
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


func _on_sweep_updated(_progress: float) -> void:
	_refresh_grid_header()
	if backpack_grid != null:
		backpack_grid.queue_redraw()


func update_stats(s: HeroStats) -> void:
	if _stat_tiles.is_empty():
		return
	_set_stat_tile("hp", s.max_hp, s.bonus_hp)
	_set_stat_tile("atk", s.attack_damage, s.bonus_attack)
	_set_stat_tile("speed", s.move_speed, s.bonus_speed)

	if _tags_flow != null:
		for child in _tags_flow.get_children():
			_tags_flow.remove_child(child)
			child.queue_free()
		for ser: Dictionary in s.active_series:
			var sname: String = str(ser.get("name", ""))
			if not sname.is_empty():
				var scol: Color = ser.get("color", Color(0.76, 0.80, 0.88, 1.0)) as Color
				var sdesc: String = str(ser.get("desc", ""))
				_add_pill_badge(sname, false, scol, "Seria Uzbrojenia", sdesc, [])
		for c: Dictionary in s.active_combos:
			var cname: String = str(c.get("name", ""))
			if not cname.is_empty():
				var ccol: Color = c.get("color", Color(0.961, 0.812, 0.345, 1.0)) as Color
				var cdesc: String = str(c.get("desc", ""))
				var citems: Array = c.get("items", []) as Array
				_add_pill_badge("★ " + cname, true, ccol, "Kombo Reliktów", cdesc, citems)
		for tag: Dictionary in s.skill_tags:
			var lbl: String = str(tag.get("label", ""))
			if not lbl.is_empty():
				var is_active: bool = str(tag.get("kind", "passive")) == "active"
				var tdesc: String = str(tag.get("desc", ""))
				var sub: String = "Umiejętność Aktywna" if is_active else "Umiejętność Pasywna"
				var tcol: Color = Color(0.961, 0.812, 0.345, 1.0) if is_active else Color(0.45, 0.72, 0.98, 1.0)
				_add_pill_badge(lbl, is_active, tcol, sub, tdesc, [])
		_tags_flow.visible = _tags_flow.get_child_count() > 0


func _set_stat_tile(key: String, total_val: float, bonus_val: float) -> void:
	var tile: Dictionary = _stat_tiles.get(key, {})
	if tile.is_empty():
		return
	(tile["value"] as Label).text = "%d" % int(round(total_val))
	var bonus_int: int = int(round(bonus_val))
	var bonus_lbl: Label = tile["bonus"] as Label
	if bonus_int > 0:
		bonus_lbl.text = "+%d" % bonus_int
		bonus_lbl.visible = true
	else:
		bonus_lbl.text = ""
		bonus_lbl.visible = false


func _add_stat_tile(parent_col: VBoxContainer, key: String, title: String) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.068, 0.100, 1.0)
	sb.border_color = Color(0.15, 0.18, 0.25, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	tile.add_theme_stylebox_override("panel", sb)
	parent_col.add_child(tile)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	tile.add_child(hbox)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = title
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(0.604, 0.643, 0.722, 1.0))
	hbox.add_child(name_lbl)

	var val_lbl := Label.new()
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_lbl.text = "0"
	val_lbl.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	val_lbl.add_theme_font_size_override("font_size", 20)
	val_lbl.add_theme_color_override("font_color", Color(0.933, 0.949, 0.969, 1.0))
	hbox.add_child(val_lbl)

	var bonus_lbl := Label.new()
	bonus_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bonus_lbl.text = ""
	bonus_lbl.visible = false
	bonus_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bonus_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	bonus_lbl.add_theme_font_size_override("font_size", 13)
	bonus_lbl.add_theme_color_override("font_color", Color(0.486, 0.878, 0.659, 1.0))
	hbox.add_child(bonus_lbl)

	_stat_tiles[key] = {"value": val_lbl, "bonus": bonus_lbl}


func _add_pill_badge(badge_text: String, is_gold: bool, custom_accent: Color = Color.TRANSPARENT, subtitle: String = "", desc: String = "", item_ids: Array = []) -> void:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.mouse_default_cursor_shape = Control.CURSOR_HELP
	var has_custom: bool = custom_accent.a > 0.01
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.11, 0.05, 0.95) if is_gold else Color(0.09, 0.11, 0.16, 0.95)
	if has_custom:
		sb.border_color = Color(custom_accent.r, custom_accent.g, custom_accent.b, 0.85)
	else:
		sb.border_color = Color(0.961, 0.812, 0.345, 0.90) if is_gold else Color(0.28, 0.34, 0.46, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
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
	var txt_col: Color = custom_accent if has_custom else (Color(0.961, 0.812, 0.345, 1.0) if is_gold else Color(0.933, 0.949, 0.969, 1.0))
	lbl.add_theme_color_override("font_color", txt_col)
	pill.add_child(lbl)

	var accent_out: Color = txt_col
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
