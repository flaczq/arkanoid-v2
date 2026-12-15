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

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = PANEL_BG
	panel_sb.border_color = INK_COLOR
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

	# 1. Top Section (~60px): Crisp 3-column horizontal Stats strip (HP, ATAK, SZYBKOŚĆ)
	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.custom_minimum_size = Vector2(0.0, 60.0)
	stats_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(stats_row)

	_stat_tiles.clear()
	_add_stat_tile(stats_row, "hp", "HP")
	_add_stat_tile(stats_row, "atk", "ATAK")
	_add_stat_tile(stats_row, "speed", "SZYBKOŚĆ")

	# 2. Middle Section: KURA (7x6 Chicken-Silhouette Sweep-Line Grid)
	_grid_header = Label.new()
	_grid_header.text = "KURA (16/28) • UKŁADANIE"
	_grid_header.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_grid_header.add_theme_font_size_override("font_size", 15)
	_grid_header.add_theme_color_override("font_color", BONE_TEXT)
	root_vbox.add_child(_grid_header)

	var grid_box := PanelContainer.new()
	grid_box.focus_mode = Control.FOCUS_NONE
	var g_sb := StyleBoxFlat.new()
	g_sb.bg_color = PANEL_INSET
	g_sb.border_color = BORDER_WOOD
	g_sb.set_border_width_all(2)
	g_sb.set_corner_radius_all(12)
	g_sb.content_margin_left = 10
	g_sb.content_margin_right = 10
	g_sb.content_margin_top = 20
	g_sb.content_margin_bottom = 12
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
	inventory_system.gear_triggered.connect(_on_gear_triggered)
	inventory_system.relic_triggered.connect(_on_relic_triggered)
	inventory_system.sweep_updated.connect(_on_sweep_updated)
	inventory_system.sweep_phase_changed.connect(_on_sweep_phase_changed)
	refresh_items()
	update_stats(inventory_system.stats)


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
	if inventory_system.is_backpack_locked():
		item_action_sfx.emit("hurt")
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
			if inventory_system != null and inventory_system.is_backpack_locked():
				item_action_sfx.emit("hurt")
				return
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
	var suffix: String = "TURA WALKI 🔒" if inventory_system.is_backpack_locked() else "UKŁADANIE"
	_grid_header.text = "KURA (%d/%d) • %s" % [inventory_system.get_unlocked_count(), inventory_system.get_shape_cell_count(), suffix]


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


func _on_sweep_phase_changed(new_phase: int) -> void:
	if new_phase == InventorySystem.SweepPhase.SWEEP:
		cancel_held_item()
		slot_item_unhovered.emit()
	_refresh_grid_header()
	for slot: ItemSlot in stash_slots:
		if slot != null:
			slot.queue_redraw()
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


func _add_stat_tile(parent_row: BoxContainer, key: String, title: String) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD_SURFACE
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

	_stat_tiles[key] = {"value": val_lbl, "bonus": bonus_lbl}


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
