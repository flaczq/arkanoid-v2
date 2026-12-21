class_name InventoryPanel
extends PanelContainer

signal slot_item_hovered(item: ItemData, global_pos: Vector2, compare_item: ItemData)
signal slot_item_unhovered
signal item_action_sfx(sfx_name: String)
signal stash_discarded_for_heal(item: ItemData, heal_amt: int)

const INK_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const PANEL_BG: Color = Color(0.969, 0.925, 0.831, 1.0)
const PANEL_INSET: Color = Color(0.902, 0.835, 0.706, 1.0)
const CARD_SURFACE: Color = Color(0.992, 0.969, 0.914, 1.0)
const BORDER_WOOD: Color = Color(0.557, 0.427, 0.298, 1.0)
const BONE_TEXT: Color = Color(0.173, 0.118, 0.086, 1.0)
const ASH_TEXT: Color = Color(0.435, 0.341, 0.247, 1.0)
const GOLD_ACCENT: Color = Color(0.922, 0.643, 0.125, 1.0)
const CRIMSON_ACCENT: Color = Color(0.859, 0.267, 0.275, 1.0)
const AZURE_ACCENT: Color = Color(0.247, 0.588, 0.871, 1.0)
const EMERALD_ACCENT: Color = Color(0.239, 0.659, 0.357, 1.0)

var inventory_system: InventorySystem = null
var gear_slots_ui: Dictionary = {} # gear_key -> ItemSlot
var stash_slots: Array[ItemSlot] = []

var _loop_label: Label = null
var _phase_badge: Label = null
var _boss_bar_label: Label = null
var _boss_bar_fill: ColorRect = null
var _boss_bar_bg: PanelContainer = null
var _stash_header: Label = null
var _board_flow: HFlowContainer = null
var _stat_tiles: Dictionary = {}
var _interaction_locked: bool = false

var _has_live_vitals: bool = false
var _live_cur_hp: float = 14.0
var _live_max_hp: float = 14.0
var _live_shield_hp: int = 0
var _boss_progress: float = 0.0
var _boss_spawned: bool = false
var _boss_cur_hp: float = 0.0
var _boss_max_hp: float = 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(420.0, 720.0)
	_apply_panel_background()


func _apply_panel_background() -> void:
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = PANEL_BG
	panel_sb.border_color = INK_COLOR
	panel_sb.border_width_left = 2
	panel_sb.content_margin_left = 14
	panel_sb.content_margin_right = 14
	panel_sb.content_margin_top = 12
	panel_sb.content_margin_bottom = 58
	add_theme_stylebox_override("panel", panel_sb)


func has_held_item() -> bool:
	return false


func cancel_held_item() -> void:
	pass


func set_interaction_locked(locked: bool) -> void:
	_interaction_locked = locked
	if locked:
		slot_item_unhovered.emit()


func set_intro_focus(_active: bool) -> void:
	pass


func build(p_inv: InventorySystem) -> void:
	inventory_system = p_inv
	for child in get_children():
		child.queue_free()
	gear_slots_ui.clear()
	stash_slots.clear()
	_stat_tiles.clear()

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 10)
	add_child(root_vbox)

	# 1. Header: OKRĄŻENIE + Phase pill
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(top_row)

	_loop_label = Label.new()
	_loop_label.text = "OKRĄŻENIE 1"
	_loop_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loop_label.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_loop_label.add_theme_font_size_override("font_size", 22)
	_loop_label.add_theme_color_override("font_color", BONE_TEXT)
	top_row.add_child(_loop_label)

	var pill_sb := CartoonThemeFactory.make_comic_box(CARD_SURFACE, INK_COLOR, 2, 8)
	pill_sb.content_margin_left = 10
	pill_sb.content_margin_right = 10
	pill_sb.content_margin_top = 4
	pill_sb.content_margin_bottom = 4
	var pill_wrap := PanelContainer.new()
	pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_wrap.add_theme_stylebox_override("panel", pill_sb)
	top_row.add_child(pill_wrap)

	_phase_badge = Label.new()
	_phase_badge.text = "CELOWANIE"
	_phase_badge.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_phase_badge.add_theme_font_size_override("font_size", 12)
	_phase_badge.add_theme_color_override("font_color", Color(0.62, 0.36, 0.06, 1.0))
	pill_wrap.add_child(_phase_badge)

	# 2. Boss Progress Bar
	var boss_box := VBoxContainer.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_theme_constant_override("separation", 3)
	root_vbox.add_child(boss_box)

	_boss_bar_label = Label.new()
	_boss_bar_label.text = "BOSS: 0%"
	_boss_bar_label.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_boss_bar_label.add_theme_font_size_override("font_size", 13)
	_boss_bar_label.add_theme_color_override("font_color", CRIMSON_ACCENT)
	boss_box.add_child(_boss_bar_label)

	_boss_bar_bg = PanelContainer.new()
	_boss_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_bg.custom_minimum_size = Vector2(0.0, 20.0)
	var b_sb := StyleBoxFlat.new()
	b_sb.bg_color = Color(0.24, 0.18, 0.14, 1.0)
	b_sb.border_color = INK_COLOR
	b_sb.set_border_width_all(2)
	b_sb.set_corner_radius_all(6)
	_boss_bar_bg.add_theme_stylebox_override("panel", b_sb)
	boss_box.add_child(_boss_bar_bg)

	var fill_holder := Control.new()
	fill_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar_bg.add_child(fill_holder)

	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_fill.color = CRIMSON_ACCENT
	_boss_bar_fill.anchor_top = 0.0
	_boss_bar_fill.anchor_bottom = 1.0
	_boss_bar_fill.anchor_left = 0.0
	_boss_bar_fill.anchor_right = 0.0
	fill_holder.add_child(_boss_bar_fill)

	# 3. 4 Platform Stats Tiles
	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.custom_minimum_size = Vector2(0.0, 58.0)
	stats_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(stats_row)

	_add_stat_tile(stats_row, "hp", "♥ HP")
	_add_stat_tile(stats_row, "atk", "⚔ ATAK")
	_add_stat_tile(stats_row, "balls", "● KULKI")
	_add_stat_tile(stats_row, "speed", "⚡ UNIK")

	# 4. EKWIPUNEK BOHATERA (4 clear slots)
	var eq_header := Label.new()
	eq_header.text = "EKWIPUNEK BOHATERA"
	eq_header.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	eq_header.add_theme_font_size_override("font_size", 14)
	eq_header.add_theme_color_override("font_color", BONE_TEXT)
	root_vbox.add_child(eq_header)

	var eq_panel := PanelContainer.new()
	eq_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var eq_sb := CartoonThemeFactory.make_comic_box(PANEL_INSET, BORDER_WOOD, 2, 10)
	eq_sb.content_margin_left = 10
	eq_sb.content_margin_right = 10
	eq_sb.content_margin_top = 10
	eq_sb.content_margin_bottom = 10
	eq_panel.add_theme_stylebox_override("panel", eq_sb)
	root_vbox.add_child(eq_panel)

	var eq_hbox := HBoxContainer.new()
	eq_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	eq_hbox.add_theme_constant_override("separation", 8)
	eq_panel.add_child(eq_hbox)

	for gkey: String in InventorySystem.LOOP_GEAR_KEYS:
		var slot_col := VBoxContainer.new()
		slot_col.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_col.add_theme_constant_override("separation", 4)
		eq_hbox.add_child(slot_col)

		var slot := ItemSlot.new()
		slot.setup(inventory_system, "gear", gkey, ItemData.loop_slot_label_for_key(gkey), Vector2(86.0, 74.0))
		slot.item_hovered.connect(func(it: ItemData, node: Control) -> void:
			slot_item_hovered.emit(it, node.global_position, null)
		)
		slot.item_unhovered.connect(func(_node: Control) -> void: slot_item_unhovered.emit())
		slot_col.add_child(slot)
		gear_slots_ui[gkey] = slot

		var cap := Label.new()
		cap.text = ItemData.loop_slot_label_for_key(gkey)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
		cap.add_theme_font_size_override("font_size", 10)
		cap.add_theme_color_override("font_color", ASH_TEXT)
		slot_col.add_child(cap)

	# 5. TORBA ŁUPU (8 slots FIFO, 2 rows x 4)
	_stash_header = Label.new()
	_stash_header.text = "TORBA ŁUPU (0/8) • LPM załóż, PPM +1 HP"
	_stash_header.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_stash_header.add_theme_font_size_override("font_size", 12)
	_stash_header.add_theme_color_override("font_color", BONE_TEXT)
	root_vbox.add_child(_stash_header)

	var stash_panel := PanelContainer.new()
	stash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_sb := CartoonThemeFactory.make_comic_box(PANEL_INSET, BORDER_WOOD, 2, 10)
	st_sb.content_margin_left = 10
	st_sb.content_margin_right = 10
	st_sb.content_margin_top = 10
	st_sb.content_margin_bottom = 10
	stash_panel.add_theme_stylebox_override("panel", st_sb)
	root_vbox.add_child(stash_panel)

	var stash_grid := GridContainer.new()
	stash_grid.columns = 4
	stash_grid.add_theme_constant_override("h_separation", 8)
	stash_grid.add_theme_constant_override("v_separation", 8)
	var st_center := CenterContainer.new()
	st_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_center.add_child(stash_grid)
	stash_panel.add_child(st_center)

	for idx in InventorySystem.STASH_SIZE:
		var slot := ItemSlot.new()
		slot.setup(inventory_system, "stash", idx, "", Vector2(86.0, 66.0))
		slot.slot_pressed.connect(_on_stash_slot_pressed)
		slot.item_hovered.connect(func(it: ItemData, node: Control) -> void:
			var cmp: ItemData = inventory_system.get_gear(it.get_loop_slot_key()) if inventory_system != null and it != null else null
			slot_item_hovered.emit(it, node.global_position, cmp)
		)
		slot.item_unhovered.connect(func(_node: Control) -> void: slot_item_unhovered.emit())
		stash_grid.add_child(slot)
		stash_slots.append(slot)

	# 6. PLANSZA / SYNERGIE pills
	var brd_header := Label.new()
	brd_header.text = "BONUSY Z PLANSZY"
	brd_header.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	brd_header.add_theme_font_size_override("font_size", 13)
	brd_header.add_theme_color_override("font_color", BONE_TEXT)
	root_vbox.add_child(brd_header)

	_board_flow = HFlowContainer.new()
	_board_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_flow.add_theme_constant_override("h_separation", 6)
	_board_flow.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(_board_flow)

	inventory_system.inventory_changed.connect(refresh_items)
	inventory_system.stats_changed.connect(update_stats)
	inventory_system.item_picked_up.connect(_on_item_picked_up)

	refresh_items()
	update_stats(inventory_system.stats)
	set_board_bonuses({})


func _on_stash_slot_pressed(slot_node: ItemSlot, button: int) -> void:
	if _interaction_locked or inventory_system == null:
		return
	var idx: int = int(slot_node.slot_id)
	var item: ItemData = inventory_system.get_stash_item(idx)
	if item == null:
		return
	if button == MOUSE_BUTTON_LEFT:
		inventory_system.equip_from_stash(idx)
		slot_item_unhovered.emit()
		item_action_sfx.emit("equip")
	elif button == MOUSE_BUTTON_RIGHT:
		var removed: ItemData = inventory_system.discard_stash_slot(idx)
		if removed != null:
			slot_item_unhovered.emit()
			item_action_sfx.emit("loot")
			stash_discarded_for_heal.emit(removed, 1)


func set_loop_num(loop_n: int) -> void:
	if _loop_label != null:
		_loop_label.text = "OKRĄŻENIE %d" % loop_n


func set_room_progress(room_num: int, _total_rooms: int = 0) -> void:
	set_loop_num(room_num)


func set_phase_label(lbl: String) -> void:
	if _phase_badge != null:
		_phase_badge.text = lbl


func set_boss_progress(progress: float, spawned: bool, cur_hp: float, mx_hp: float) -> void:
	_boss_progress = clampf(progress, 0.0, 100.0)
	_boss_spawned = spawned
	_boss_cur_hp = maxf(0.0, cur_hp)
	_boss_max_hp = maxf(1.0, mx_hp)
	if _boss_bar_label != null:
		if _boss_spawned:
			_boss_bar_label.text = "BOSS NA PLANSZY! %d/%d HP" % [int(ceil(_boss_cur_hp)), int(round(_boss_max_hp))]
		else:
			_boss_bar_label.text = "BOSS: %d%%" % int(round(_boss_progress))
	if _boss_bar_fill != null:
		var ratio: float = clampf(_boss_cur_hp / _boss_max_hp, 0.0, 1.0) if _boss_spawned else clampf(_boss_progress / 100.0, 0.0, 1.0)
		_boss_bar_fill.anchor_right = ratio
		_boss_bar_fill.color = Color(0.86, 0.16, 0.18, 1.0) if _boss_spawned else GOLD_ACCENT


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
		val_lbl.text = "%d/%d" % [cur_i, max_i]
		var sub_lbl: Label = tile["bonus"] as Label
		if _live_shield_hp > 0:
			sub_lbl.text = "🛡%d" % _live_shield_hp
			sub_lbl.add_theme_color_override("font_color", AZURE_ACCENT)
			sub_lbl.visible = true
		else:
			sub_lbl.visible = false
		var is_low: bool = (_live_cur_hp / _live_max_hp) <= 0.35
		val_lbl.add_theme_color_override("font_color", Color("#C62828") if is_low else BONE_TEXT)


func refresh_items() -> void:
	if inventory_system == null:
		return
	for gkey: String in InventorySystem.LOOP_GEAR_KEYS:
		var slot: ItemSlot = gear_slots_ui.get(gkey, null) as ItemSlot
		if slot != null:
			slot.set_item(inventory_system.get_gear(gkey))
	for i in stash_slots.size():
		stash_slots[i].set_item(inventory_system.get_stash_item(i))
	if _stash_header != null:
		_stash_header.text = "TORBA ŁUPU (%d/%d) • LPM załóż, PPM +1 HP" % [inventory_system.get_stash_count(), InventorySystem.STASH_SIZE]


func _on_item_picked_up(_item: ItemData, slot_idx: int) -> void:
	if slot_idx >= 0 and slot_idx < stash_slots.size():
		stash_slots[slot_idx].flash_new()


func update_stats(s: HeroStats) -> void:
	if _stat_tiles.is_empty():
		return
	if not _has_live_vitals:
		_live_cur_hp = s.max_hp
		_live_max_hp = s.max_hp
	else:
		_live_max_hp = maxf(1.0, s.max_hp)
	_refresh_hp_tile_display()

	(_stat_tiles["atk"]["value"] as Label).text = "%d" % int(round(s.attack_damage))
	(_stat_tiles["balls"]["value"] as Label).text = "%d×%d" % [s.balls_per_salvo, s.max_bounces]
	(_stat_tiles["speed"]["value"] as Label).text = "%d" % int(round(s.move_speed))


func set_board_bonuses(bonuses: Dictionary) -> void:
	if _board_flow == null:
		return
	for ch in _board_flow.get_children():
		_board_flow.remove_child(ch)
		ch.queue_free()

	var pills: Array[Dictionary] = []
	var m_heal: int = int(bonuses.get("meadow_heal", 0))
	var f_atk: int = int(bonuses.get("forge_atk", 0))
	var q_hp: int = int(bonuses.get("quarry_hp", 0))
	var b_cnt: int = int(bonuses.get("beacon_count", 0))
	var n_cnt: int = int(bonuses.get("nest_count", 0))
	var p_cnt: int = int(bonuses.get("powder_count", 0))
	var t_cnt: int = int(bonuses.get("treasury_count", 0))

	if m_heal > 0:
		pills.append({"txt": "Łąki: +%d HP/okr." % m_heal, "col": EMERALD_ACCENT})
	if f_atk > 0:
		pills.append({"txt": "Kuźnie: +%d Atak" % f_atk, "col": Color(0.91, 0.48, 0.14)})
	if q_hp > 0:
		pills.append({"txt": "Kamieniołom: +%d HP" % q_hp, "col": Color(0.37, 0.50, 0.64)})
	if b_cnt > 0:
		pills.append({"txt": "Latarnie: +%d odb." % b_cnt, "col": Color(0.56, 0.35, 0.84)})
	if n_cnt > 0:
		pills.append({"txt": "Gniazda: %d" % n_cnt, "col": CRIMSON_ACCENT})
	if p_cnt > 0:
		pills.append({"txt": "Beczki: %d" % p_cnt, "col": Color(0.83, 0.22, 0.22)})
	if t_cnt > 0:
		pills.append({"txt": "Skarbce: %d" % t_cnt, "col": GOLD_ACCENT})

	if pills.is_empty():
		pills.append({"txt": "Postaw kartę z dołu na arenie", "col": BORDER_WOOD})

	for p in pills:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c: Color = p["col"] as Color
		var sb := CartoonThemeFactory.make_comic_box(Color(c.r, c.g, c.b, 0.16), c, 1, 6)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		badge.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.text = str(p["txt"])
		lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", BONE_TEXT)
		badge.add_child(lbl)
		_board_flow.add_child(badge)


func _add_stat_tile(parent_row: BoxContainer, key: String, title: String) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := CartoonThemeFactory.make_comic_box(CARD_SURFACE, BORDER_WOOD, 1, 6)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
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
	val_row.add_theme_constant_override("separation", 3)
	vbox.add_child(val_row)

	var val_lbl := Label.new()
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_lbl.text = "0"
	val_lbl.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	val_lbl.add_theme_font_size_override("font_size", 17)
	val_lbl.add_theme_color_override("font_color", BONE_TEXT)
	val_row.add_child(val_lbl)

	var bonus_lbl := Label.new()
	bonus_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bonus_lbl.visible = false
	bonus_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	bonus_lbl.add_theme_font_size_override("font_size", 11)
	val_row.add_child(bonus_lbl)

	_stat_tiles[key] = {"panel": tile, "sb": sb, "value": val_lbl, "bonus": bonus_lbl}
