class_name MainController
extends Control

@onready var arena_host: Control = $RootHBox/ArenaHost
@onready var arena: Arena = $RootHBox/ArenaHost/SubViewportContainer/ArenaViewport/Arena
@onready var inventory_panel: InventoryPanel = $RootHBox/InventoryPanel
@onready var speed_1x_btn: Button = $ControlsBar/Speed1xBtn
@onready var speed_2x_btn: Button = $ControlsBar/Speed2xBtn
@onready var pause_btn: Button = $ControlsBar/PauseBtn
@onready var style_s1_btn: Button = $RootHBox/ArenaHost/StyleSwitcher/S1Btn
@onready var style_w1_btn: Button = $RootHBox/ArenaHost/StyleSwitcher/W1Btn
@onready var style_w5_btn: Button = $RootHBox/ArenaHost/StyleSwitcher/W5Btn
@onready var intermission_overlay: PanelContainer = $RootHBox/ArenaHost/IntermissionOverlay
@onready var intermission_title: Label = $RootHBox/ArenaHost/IntermissionOverlay/VBox/TitleLabel
@onready var intermission_sub: Label = $RootHBox/ArenaHost/IntermissionOverlay/VBox/SubLabel
@onready var skills_hbox: HBoxContainer = $RootHBox/ArenaHost/IntermissionOverlay/VBox/SkillsHBox
@onready var game_over_overlay: ColorRect = $RootHBox/ArenaHost/GameOverOverlay
@onready var game_over_card: PanelContainer = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard
@onready var game_over_title: Label = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard/VBox/TitleLabel
@onready var game_over_stats: Label = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard/VBox/StatsLabel
@onready var restart_btn: Button = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard/VBox/RestartButton
@onready var victory_overlay: ColorRect = $RootHBox/ArenaHost/VictoryOverlay
@onready var victory_card: PanelContainer = $RootHBox/ArenaHost/VictoryOverlay/Center/VictoryCard
@onready var victory_title: Label = $RootHBox/ArenaHost/VictoryOverlay/Center/VictoryCard/VBox/TitleLabel
@onready var victory_subtitle: Label = $RootHBox/ArenaHost/VictoryOverlay/Center/VictoryCard/VBox/SubtitleLabel
@onready var victory_stats: Label = $RootHBox/ArenaHost/VictoryOverlay/Center/VictoryCard/VBox/StatsLabel
@onready var play_again_btn: Button = $RootHBox/ArenaHost/VictoryOverlay/Center/VictoryCard/VBox/ButtonsHBox/PlayAgainButton
@onready var endless_btn: Button = $RootHBox/ArenaHost/VictoryOverlay/Center/VictoryCard/VBox/ButtonsHBox/EndlessButton
@onready var pause_overlay: ColorRect = $PauseOverlay
@onready var pause_card: PanelContainer = $PauseOverlay/Center/PauseCard
@onready var pause_title: Label = $PauseOverlay/Center/PauseCard/VBox/TitleLabel
@onready var resume_btn: Button = $PauseOverlay/Center/PauseCard/VBox/ButtonsHBox/ResumeButton
@onready var new_run_btn: Button = $PauseOverlay/Center/PauseCard/VBox/ButtonsHBox/NewRunButton

const PARCHMENT_CARD := Color(0.992, 0.969, 0.914, 1.0) # CARD_SURFACE #FDF7E9
const PARCHMENT_MODAL := Color(0.969, 0.925, 0.831, 1.0) # PANEL_BG #F7ECD4
const PARCHMENT_HOVER := Color(1.000, 0.988, 0.953, 1.0) # CARD_HOVER #FFFDF3
const PARCHMENT_ACTIVE := Color(0.902, 0.835, 0.706, 1.0) # PANEL_INSET #E6D5B4
const PENCIL_BORDER := Color(0.173, 0.118, 0.086, 1.0) # OUTLINE_INK #2C1E16
const BORDER_WARM := Color(0.557, 0.427, 0.298, 1.0) # BORDER_WARM #8E6D4C
const INK_TEXT := Color(0.173, 0.118, 0.086, 1.0) # TEXT_DARK #2C1E16
const OCHRE_ACTIVE := Color(0.922, 0.643, 0.125, 1.0) # SUNNY_GOLD #EBA420
const CRIMSON_CRAYON := Color(0.859, 0.267, 0.275, 1.0) # BERRY_RED #DB4446
const PENCIL_ACTIVE := Color(0.922, 0.643, 0.125, 1.0) # SUNNY_GOLD #EBA420
const PENCIL_PASSIVE := Color(0.247, 0.588, 0.871, 1.0) # SKY_BLUE #3F96DE
const PENCIL_UPGRADE := Color(0.239, 0.659, 0.357, 1.0) # LEAF_GREEN #3DA85B

var inventory_system: InventorySystem = null
var sfx: SfxSynth = null
var tooltip: ItemTooltip = null
var _skill_cards: Array[Dictionary] = []
var _door_choices: Array[MapModifier] = []
var _current_sim_speed: float = 1.0
var _current_map_num: int = 1
var _is_combat_phase: bool = false
var _last_hp: float = 10.0
var _last_max_hp: float = 10.0
var _last_shield: int = 0
var _is_hovering_slot_or_tag: bool = false
var _active_style_id: String = "v5_paper"
var _needs_backpack_intro: bool = false
var _endless_mode: bool = false
var _pending_endless_map: int = 3


class SkillGlyphView extends Control:
	var mode: String = "skill" # "skill" | "gear"
	var icon_id: String = ""
	var gear_slot_type: int = ItemData.SlotType.WEAPON
	var accent: Color = Color(0.620, 0.408, 0.051, 1.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(64.0, 64.0)

	func setup(p_icon_id: String, p_accent: Color) -> void:
		mode = "skill"
		icon_id = p_icon_id
		accent = p_accent
		queue_redraw()

	func setup_gear(p_slot_type: int, p_accent: Color) -> void:
		mode = "gear"
		gear_slot_type = p_slot_type
		accent = p_accent
		queue_redraw()

	func _draw() -> void:
		if mode == "gear":
			ItemGlyphs.draw_item_glyph(self, gear_slot_type, size * 0.5, 52.0, accent, 0)
			return
		if icon_id.is_empty():
			return
		ItemGlyphs.draw_skill_glyph(self, icon_id, size * 0.5, 52.0, accent)


func _ready() -> void:
	theme = CartoonThemeFactory.build_theme()

	sfx = SfxSynth.new()
	sfx.name = "SfxSynth"
	add_child(sfx)

	inventory_system = InventorySystem.new()
	inventory_system.name = "InventorySystem"
	add_child(inventory_system)
	arena.set_inventory_system(inventory_system)

	inventory_panel.build(inventory_system)

	tooltip = ItemTooltip.new()
	add_child(tooltip)

	inventory_panel.slot_item_hovered.connect(_on_slot_hovered)
	inventory_panel.slot_item_unhovered.connect(_on_slot_unhovered)
	inventory_panel.tag_hovered.connect(_on_tag_hovered)
	inventory_panel.tag_unhovered.connect(_on_tag_unhovered)
	inventory_panel.drag_combos_changed.connect(_on_drag_combos_changed)
	inventory_panel.item_action_sfx.connect(_on_inventory_action_sfx)

	inventory_system.stats_changed.connect(_on_stats_changed)
	inventory_system.combo_activated.connect(_on_combo_activated)

	arena_host.gui_input.connect(_on_arena_host_gui_input)
	arena_host.mouse_exited.connect(func() -> void: arena.set_mouse_dodge_held(false))

	arena.hp_changed.connect(_on_hp_changed)
	arena.map_changed.connect(_on_map_changed)
	arena.phase_changed.connect(_on_phase_changed)
	arena.shield_changed.connect(_on_shield_changed)
	arena.loot_collected.connect(_on_loot_collected)
	arena.map_cleared.connect(_on_map_cleared)
	arena.game_over.connect(_on_game_over)
	arena.sfx_event.connect(_on_sfx_event)

	speed_1x_btn.pressed.connect(func() -> void: _set_sim_speed(1.0))
	speed_2x_btn.pressed.connect(func() -> void: _set_sim_speed(2.0))
	pause_btn.pressed.connect(_toggle_pause)
	style_s1_btn.pressed.connect(func() -> void: _set_style_pack("s1_plank"))
	style_w1_btn.pressed.connect(func() -> void: _set_style_pack("v1_cel2d"))
	style_w5_btn.pressed.connect(func() -> void: _set_style_pack("v5_paper"))

	speed_1x_btn.visible = true
	speed_2x_btn.visible = true

	_cache_skill_cards()

	restart_btn.pressed.connect(_on_restart_pressed)
	play_again_btn.pressed.connect(_on_restart_pressed)
	endless_btn.pressed.connect(_on_continue_endless_pressed)
	resume_btn.pressed.connect(_toggle_pause)
	new_run_btn.pressed.connect(_on_restart_pressed)

	intermission_overlay.visible = false
	game_over_overlay.visible = false
	victory_overlay.visible = false
	pause_overlay.visible = false

	_style_hud()
	_set_sim_speed(1.0)
	_load_or_init()
	_refresh_style_buttons()


func _cache_skill_cards() -> void:
	_skill_cards.clear()
	for i in 3:
		var card_panel: PanelContainer = skills_hbox.get_node("SkillCard%d" % (i + 1)) as PanelContainer
		var glyph_center: CenterContainer = card_panel.get_node("VBox/GlyphCenter") as CenterContainer
		var glyph_view := SkillGlyphView.new()
		glyph_center.add_child(glyph_view)

		var idx: int = i
		card_panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_choose_door(idx)
		)
		card_panel.mouse_entered.connect(func() -> void: _style_skill_card(idx, true))
		card_panel.mouse_exited.connect(func() -> void: _style_skill_card(idx, false))

		_skill_cards.append({
			"panel": card_panel,
			"kind": card_panel.get_node("VBox/KindLabel") as Label,
			"glyph": glyph_view,
			"name": card_panel.get_node("VBox/NameLabel") as Label,
			"desc": card_panel.get_node("VBox/DescLabel") as Label,
			"key": card_panel.get_node("VBox/KeyBadge") as Label,
			"accent": PENCIL_ACTIVE,
		})


func _style_skill_card(idx: int, hovered: bool) -> void:
	if idx < 0 or idx >= _skill_cards.size():
		return
	var card: Dictionary = _skill_cards[idx]
	var panel: PanelContainer = card["panel"] as PanelContainer
	var accent: Color = card.get("accent", PENCIL_ACTIVE) as Color
	var bg: Color = PARCHMENT_HOVER if hovered else PARCHMENT_CARD
	var border: Color = accent if hovered else PENCIL_BORDER
	var sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(bg, border, 2 if hovered else 1, 8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	(card["name"] as Label).add_theme_color_override("font_color", INK_TEXT)
	(card["desc"] as Label).add_theme_color_override("font_color", INK_TEXT)
	(card["key"] as Label).add_theme_color_override("font_color", INK_TEXT)


func _load_or_init() -> void:
	var saved: Dictionary = SaveManager.load_game()
	if not saved.is_empty():
		var saved_style: String = str(saved.get("art_style", "comic"))
		ArtStyle.current_style = saved_style
		SaveManager.apply_inventory_save(inventory_system, saved)
		arena.apply_art_style()
		var m_num: int = int(saved.get("map_num", 1))
		inventory_system.current_map_level = m_num
		arena.start_new_run(m_num, int(saved.get("score", 0)), float(saved.get("hero_hp", 100.0)))
	else:
		inventory_system.reset_with_starters()
	if inventory_system.get_stash_count() > 0 or _current_map_num == 1:
		_activate_backpack_intro()


func _activate_backpack_intro() -> void:
	_needs_backpack_intro = true
	arena_host.modulate = Color(0.76, 0.74, 0.72, 1.0)
	if inventory_panel != null:
		inventory_panel.set_intro_focus(true)


func _clear_backpack_intro() -> void:
	if not _needs_backpack_intro:
		return
	_needs_backpack_intro = false
	arena_host.modulate = Color.WHITE
	if inventory_panel != null:
		inventory_panel.set_intro_focus(false)


func _input(event: InputEvent) -> void:
	if pause_overlay.visible or game_over_overlay.visible or victory_overlay.visible:
		return
	if intermission_overlay.visible and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_1:
					_choose_door(0)
					get_viewport().set_input_as_handled()
				KEY_2:
					_choose_door(1)
					get_viewport().set_input_as_handled()
				KEY_3:
					_choose_door(2)
					get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause_game") and not game_over_overlay.visible and not victory_overlay.visible:
		if inventory_panel.has_held_item():
			inventory_panel.cancel_held_item()
		else:
			_toggle_pause()


func _style_parchment_button(btn: Button, is_active: bool = false) -> void:
	var border_col: Color = OCHRE_ACTIVE if is_active else PENCIL_BORDER
	var border_w: int = 3 if is_active else 2
	var normal_bg: Color = PARCHMENT_ACTIVE if is_active else PARCHMENT_CARD
	var hover_bg: Color = PARCHMENT_HOVER
	var pressed_bg: Color = PARCHMENT_ACTIVE

	var normal_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(normal_bg, border_col, border_w, 8)
	normal_sb.content_margin_left = 12
	normal_sb.content_margin_right = 12
	normal_sb.content_margin_top = 6
	normal_sb.content_margin_bottom = 6

	var hover_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(hover_bg, border_col, border_w, 8)
	hover_sb.content_margin_left = 12
	hover_sb.content_margin_right = 12
	hover_sb.content_margin_top = 6
	hover_sb.content_margin_bottom = 6

	var pressed_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(pressed_bg, border_col, border_w, 8)
	pressed_sb.content_margin_left = 12
	pressed_sb.content_margin_right = 12
	pressed_sb.content_margin_top = 6
	pressed_sb.content_margin_bottom = 6

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_color_override("font_color", INK_TEXT)
	btn.add_theme_color_override("font_hover_color", INK_TEXT)
	btn.add_theme_color_override("font_pressed_color", INK_TEXT)


func _set_sim_speed(spd: float) -> void:
	_current_sim_speed = spd
	if arena != null:
		arena.set_sim_speed(spd)
	_refresh_speed_buttons()


func _refresh_speed_buttons() -> void:
	_style_parchment_button(speed_1x_btn, _current_sim_speed < 1.5)
	_style_parchment_button(speed_2x_btn, _current_sim_speed >= 1.5)
	_style_parchment_button(pause_btn, pause_overlay.visible)


func _set_style_pack(style_id: String) -> void:
	_active_style_id = style_id
	if arena != null and arena.has_method("apply_style_pack"):
		arena.apply_style_pack(style_id)
	_refresh_style_buttons()


func _refresh_style_buttons() -> void:
	_style_parchment_button(style_s1_btn, _active_style_id == "s1_plank")
	_style_parchment_button(style_w1_btn, _active_style_id == "v1_cel2d")
	_style_parchment_button(style_w5_btn, _active_style_id == "v5_paper")


func _toggle_pause() -> void:
	var next_paused: bool = not pause_overlay.visible
	pause_overlay.visible = next_paused
	arena.set_paused(next_paused)
	inventory_panel.set_interaction_locked(next_paused or _is_combat_phase)
	if next_paused and tooltip != null:
		tooltip.hide_tooltip()
	_refresh_speed_buttons()


func _style_hud() -> void:
	var inter_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_MODAL, 0.98), PENCIL_BORDER, 3, 12)
	inter_sb.content_margin_left = 18
	inter_sb.content_margin_right = 18
	inter_sb.content_margin_top = 16
	inter_sb.content_margin_bottom = 16
	intermission_overlay.add_theme_stylebox_override("panel", inter_sb)
	intermission_title.add_theme_color_override("font_color", INK_TEXT)
	intermission_sub.add_theme_color_override("font_color", BORDER_WARM)

	for i in _skill_cards.size():
		_style_skill_card(i, false)

	var over_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_CARD, 0.98), PENCIL_BORDER, 3, 12)
	over_sb.content_margin_left = 26
	over_sb.content_margin_right = 26
	over_sb.content_margin_top = 22
	over_sb.content_margin_bottom = 22
	game_over_card.add_theme_stylebox_override("panel", over_sb)
	game_over_title.add_theme_color_override("font_color", CRIMSON_CRAYON)
	game_over_stats.add_theme_color_override("font_color", INK_TEXT)
	_style_parchment_button(restart_btn, false)

	var victory_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_CARD, 0.98), OCHRE_ACTIVE, 3, 12)
	victory_sb.content_margin_left = 26
	victory_sb.content_margin_right = 26
	victory_sb.content_margin_top = 22
	victory_sb.content_margin_bottom = 22
	victory_card.add_theme_stylebox_override("panel", victory_sb)
	victory_title.add_theme_color_override("font_color", Color(0.788, 0.541, 0.071, 1.0))
	victory_subtitle.add_theme_color_override("font_color", INK_TEXT)
	victory_stats.add_theme_color_override("font_color", INK_TEXT)
	_style_parchment_button(play_again_btn, true)
	_style_parchment_button(endless_btn, false)

	pause_overlay.color = Color(0.14, 0.10, 0.07, 0.55)
	game_over_overlay.color = Color(0.14, 0.10, 0.07, 0.55)
	victory_overlay.color = Color(0.12, 0.09, 0.06, 0.62)

	var pause_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_CARD, 0.98), PENCIL_BORDER, 3, 12)
	pause_sb.content_margin_left = 22
	pause_sb.content_margin_right = 22
	pause_sb.content_margin_top = 18
	pause_sb.content_margin_bottom = 18
	pause_card.add_theme_stylebox_override("panel", pause_sb)
	pause_title.add_theme_color_override("font_color", INK_TEXT)
	_style_parchment_button(resume_btn, false)
	_style_parchment_button(new_run_btn, false)


func _on_sfx_event(sfx_name: String) -> void:
	if sfx != null:
		sfx.play(sfx_name)


func _on_inventory_action_sfx(sfx_name: String) -> void:
	_clear_backpack_intro()
	_on_sfx_event(sfx_name)


func _on_combo_activated(combo_name: String) -> void:
	sfx.play("parry")
	if arena != null:
		arena.show_banner_text("COMBO: %s!" % combo_name.to_upper(), Color(1.0, 0.85, 0.25, 1.0), 21)


func _on_stats_changed(stats: HeroStats) -> void:
	arena.apply_stats(stats)


func _on_loot_collected(item: ItemData) -> void:
	inventory_system.add_to_stash(item)


func _on_hp_changed(cur: float, mx: float) -> void:
	_last_hp = cur
	_last_max_hp = mx
	if inventory_panel != null:
		inventory_panel.set_live_vitals(_last_hp, _last_max_hp, _last_shield)


func _on_shield_changed(shield_hp: int) -> void:
	_last_shield = maxi(0, shield_hp)
	if inventory_panel != null:
		inventory_panel.set_live_vitals(_last_hp, _last_max_hp, _last_shield)


func _on_arena_host_gui_input(event: InputEvent) -> void:
	if arena == null:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if arena.has_method("set_mouse_hover"):
			arena.set_mouse_hover(mm.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			arena.set_mouse_dodge_held(mb.pressed)
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			_clear_backpack_intro()
			if pause_overlay.visible or intermission_overlay.visible or game_over_overlay.visible or victory_overlay.visible:
				return
			if inventory_panel != null and inventory_panel.has_held_item():
				return
			if mb.button_index == MOUSE_BUTTON_LEFT and arena.has_method("handle_arena_click"):
				arena.handle_arena_click(mb.position)
				arena_host.accept_event()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and arena.has_method("handle_arena_right_click"):
				arena.handle_arena_right_click(mb.position)
				arena_host.accept_event()


func _on_map_changed(val: int) -> void:
	_current_map_num = val
	inventory_system.current_map_level = val
	if inventory_panel != null and inventory_panel.has_method("set_room_progress"):
		inventory_panel.call("set_room_progress", val, MapBuilder.TOTAL_ROOMS if not _endless_mode else 0)


func _on_phase_changed(_phase_label: String, is_combat: bool) -> void:
	_is_combat_phase = is_combat
	if not pause_overlay.visible:
		inventory_panel.set_interaction_locked(is_combat)


func _door_accent_for_kind(door_kind: String) -> Color:
	match door_kind:
		"SKARB":
			return OCHRE_ACTIVE
		"ODNOWA":
			return PENCIL_UPGRADE
		"BOSS":
			return CRIMSON_CRAYON
		_:
			return PENCIL_PASSIVE


func _door_slot_for_kind(door_kind: String) -> int:
	match door_kind:
		"SKARB":
			return ItemData.SlotType.RING
		"ODNOWA":
			return ItemData.SlotType.HERB
		"BOSS":
			return ItemData.SlotType.BUCKLER
		_:
			return ItemData.SlotType.WEAPON


func _on_map_cleared(cleared_map: int, _healed: int, _earned_shards: int) -> void:
	if inventory_system.has_method("reset_sweep_cycle"):
		inventory_system.reset_sweep_cycle()
	inventory_system.unlock_next_cells(2)
	var bonus_item: ItemData = LootGenerator.generate_item(cleared_map + 1)
	if bonus_item != null:
		inventory_system.add_to_stash(bonus_item)

	_is_combat_phase = false
	inventory_panel.set_interaction_locked(false)

	if not _endless_mode and cleared_map >= MapBuilder.TOTAL_ROOMS:
		_pending_endless_map = cleared_map
		SaveManager.clear_save()
		if sfx != null:
			sfx.play("victory")
		var active_combos_count: int = inventory_system.stats.active_combos.size() if inventory_system != null and inventory_system.stats != null else 0
		var item_count: int = (inventory_system.placed_items.size() + inventory_system.get_stash_count()) if inventory_system != null else 0
		var score_val: int = arena.score if arena != null else 0
		var hp_val: int = int(round(arena.hero.hp)) if arena != null and arena.hero != null else int(round(_last_hp))
		var max_hp_val: int = int(round(_last_max_hp))
		victory_stats.text = "Pokoje: 3/3   •   Wynik: %d\nHP: %d/%d   •   Aktywne komba: %d   •   Przedmioty: %d" % [
			score_val, hp_val, max_hp_val, active_combos_count, item_count
		]
		intermission_overlay.visible = false
		victory_overlay.visible = true
		return

	_open_intermission_for_room(cleared_map)
	SaveManager.save_game(cleared_map + 1, arena.score, arena.hero.hp, inventory_system, ArtStyle.current_style)


func _open_intermission_for_room(cleared_map: int) -> void:
	if _endless_mode:
		intermission_title.text = "POKÓJ %d OCZYSZCZONY" % cleared_map
	else:
		intermission_title.text = "POKÓJ %d/3 OCZYSZCZONY" % cleared_map

	if not _endless_mode and cleared_map == 2:
		intermission_sub.text = "Przed Tobą Sanktuarium Golema — ułóż plecak (+2 pola, +1 przedmiot) i wybierz drzwi!"
	else:
		intermission_sub.text = "Ułóż plecak po prawej (+2 pola, +1 przedmiot) i wybierz drzwi"

	_door_choices = MapModifier.roll_three_choices(cleared_map + 1)
	for i in _skill_cards.size():
		var card: Dictionary = _skill_cards[i]
		var panel: PanelContainer = card["panel"] as PanelContainer
		if i < _door_choices.size():
			var mod: MapModifier = _door_choices[i]
			var kind_lbl: Label = card["kind"] as Label
			var accent: Color = _door_accent_for_kind(mod.door_kind)
			card["accent"] = accent
			kind_lbl.text = mod.door_kind
			kind_lbl.add_theme_color_override("font_color", accent)
			(card["glyph"] as SkillGlyphView).setup_gear(_door_slot_for_kind(mod.door_kind), accent)
			(card["name"] as Label).text = mod.title
			(card["desc"] as Label).text = "Ryzyko: %s\nNagroda: %s" % [mod.risk_text, mod.reward_text]
			(card["key"] as Label).text = "[%d]" % (i + 1)
			panel.visible = true
			_style_skill_card(i, false)
		else:
			panel.visible = false

	intermission_overlay.visible = true


func _choose_door(idx: int) -> void:
	if not intermission_overlay.visible or idx < 0 or idx >= _door_choices.size():
		return
	var chosen_mod: MapModifier = _door_choices[idx]
	sfx.play("victory")
	intermission_overlay.visible = false
	if inventory_system.has_method("reset_sweep_cycle"):
		inventory_system.reset_sweep_cycle()
	SaveManager.save_game(arena.map_num + 1, arena.score, arena.hero.hp, inventory_system, ArtStyle.current_style)
	arena.start_next_map(chosen_mod)


func _on_game_over(final_score: int, final_map: int) -> void:
	intermission_overlay.visible = false
	victory_overlay.visible = false
	inventory_panel.set_interaction_locked(true)
	if tooltip != null:
		tooltip.hide_tooltip()
	SaveManager.clear_save()
	game_over_stats.text = "Pokój: %d   •   Wynik: %d" % [final_map, final_score]
	game_over_overlay.visible = true


func _on_restart_pressed() -> void:
	_endless_mode = false
	game_over_overlay.visible = false
	victory_overlay.visible = false
	intermission_overlay.visible = false
	pause_overlay.visible = false
	_is_combat_phase = false
	_last_shield = 0
	inventory_panel.set_interaction_locked(false)
	SaveManager.clear_save()
	inventory_system.reset_with_starters()
	if inventory_system.has_method("reset_sweep_cycle"):
		inventory_system.reset_sweep_cycle()
	arena.start_new_run()
	_activate_backpack_intro()
	_refresh_speed_buttons()


func _on_continue_endless_pressed() -> void:
	_endless_mode = true
	victory_overlay.visible = false
	if inventory_panel != null and inventory_panel.has_method("set_room_progress"):
		inventory_panel.call("set_room_progress", _pending_endless_map, 0)
	_open_intermission_for_room(_pending_endless_map)


func _on_slot_hovered(item: ItemData, global_pos: Vector2) -> void:
	_is_hovering_slot_or_tag = true
	if tooltip != null:
		tooltip.show_for_item(item, global_pos, false, null, inventory_system.stats.set_counts)


func _on_slot_unhovered() -> void:
	_is_hovering_slot_or_tag = false
	if tooltip != null:
		tooltip.hide_tooltip()


func _on_tag_hovered(title: String, subtitle: String, desc: String, accent_col: Color, global_pos: Vector2) -> void:
	_is_hovering_slot_or_tag = true
	if tooltip != null:
		tooltip.show_for_tag(title, subtitle, desc, accent_col, global_pos)


func _on_tag_unhovered() -> void:
	_is_hovering_slot_or_tag = false
	if tooltip != null:
		tooltip.hide_tooltip()


func _on_drag_combos_changed(combos: Array, anchor: Vector2) -> void:
	if tooltip == null:
		return
	if combos.is_empty():
		if not _is_hovering_slot_or_tag:
			tooltip.hide_tooltip()
	else:
		tooltip.show_combo_preview(combos, anchor)
