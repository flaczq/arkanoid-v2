class_name MainController
extends Control

@onready var arena_host: Control = $RootHBox/ArenaHost
@onready var arena: Arena = $RootHBox/ArenaHost/SubViewportContainer/ArenaViewport/Arena
@onready var inventory_panel: InventoryPanel = $RootHBox/InventoryPanel
@onready var map_label: Label = $RootHBox/ArenaHost/TopHud/HudHBox/MapLabel
@onready var targets_label: Label = $RootHBox/ArenaHost/TopHud/HudHBox/TargetsLabel
@onready var hp_label: Label = $RootHBox/ArenaHost/TopHud/HudHBox/HpLabel
@onready var boss_bar_panel: PanelContainer = $RootHBox/ArenaHost/BossBarPanel
@onready var boss_name_label: Label = $RootHBox/ArenaHost/BossBarPanel/VBox/BossNameLabel
@onready var boss_hp_bar: ProgressBar = $RootHBox/ArenaHost/BossBarPanel/VBox/BossHpBar
@onready var stance_aggro_btn: Button = $ControlsBar/StanceAggroBtn
@onready var stance_bal_btn: Button = $ControlsBar/StanceBalBtn
@onready var stance_def_btn: Button = $ControlsBar/StanceDefBtn
@onready var speed_1x_btn: Button = $ControlsBar/Speed1xBtn
@onready var speed_2x_btn: Button = $ControlsBar/Speed2xBtn
@onready var pause_btn: Button = $ControlsBar/PauseBtn
@onready var intermission_overlay: PanelContainer = $RootHBox/ArenaHost/IntermissionOverlay
@onready var intermission_title: Label = $RootHBox/ArenaHost/IntermissionOverlay/VBox/TitleLabel
@onready var intermission_sub: Label = $RootHBox/ArenaHost/IntermissionOverlay/VBox/SubLabel
@onready var skills_hbox: HBoxContainer = $RootHBox/ArenaHost/IntermissionOverlay/VBox/SkillsHBox
@onready var game_over_overlay: ColorRect = $RootHBox/ArenaHost/GameOverOverlay
@onready var game_over_card: PanelContainer = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard
@onready var game_over_title: Label = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard/VBox/TitleLabel
@onready var game_over_stats: Label = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard/VBox/StatsLabel
@onready var restart_btn: Button = $RootHBox/ArenaHost/GameOverOverlay/Center/GameOverCard/VBox/RestartButton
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
var _reward_choices: Array[Dictionary] = []
var _current_sim_speed: float = 1.0
var _current_stance: int = 1 # Hero.Stance.BALANCED
var _current_map_num: int = 1
var _is_hovering_slot_or_tag: bool = false
var _control_hint_bar: PanelContainer = null
var _start_turn_btn: Button = null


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
	inventory_panel.item_action_sfx.connect(_on_sfx_event)

	inventory_system.stats_changed.connect(_on_stats_changed)
	inventory_system.item_reforged.connect(_on_item_reforged)
	inventory_system.combo_activated.connect(_on_combo_activated)
	if arena.has_method("apply_relic_trigger"):
		inventory_system.relic_triggered.connect(Callable(arena, "apply_relic_trigger"))
	if arena.has_signal("hero_gear_used"):
		arena.connect("hero_gear_used", inventory_system.notify_gear_used)

	arena_host.gui_input.connect(_on_arena_host_gui_input)

	arena.hp_changed.connect(_on_hp_changed)
	arena.map_changed.connect(_on_map_changed)
	if arena.has_signal("battle_state_changed"):
		arena.connect("battle_state_changed", _on_battle_state_changed)
	if arena.has_signal("battle_prep_changed"):
		arena.connect("battle_prep_changed", _on_battle_prep_changed)
	if arena.has_signal("room_changed"):
		arena.connect("room_changed", _on_room_changed)
	if arena.has_signal("room_cleared_changed"):
		arena.connect("room_cleared_changed", _on_room_cleared_changed)
	arena.targets_changed.connect(_on_targets_changed)
	arena.boss_hp_changed.connect(_on_boss_hp_changed)
	arena.loot_collected.connect(_on_loot_collected)
	arena.map_cleared.connect(_on_map_cleared)
	arena.game_over.connect(_on_game_over)
	arena.sfx_event.connect(_on_sfx_event)

	stance_aggro_btn.pressed.connect(func() -> void: _set_stance(0))
	stance_bal_btn.pressed.connect(func() -> void: _set_stance(1))
	stance_def_btn.pressed.connect(func() -> void: _set_stance(2))
	speed_1x_btn.pressed.connect(func() -> void: _set_sim_speed(1.0))
	speed_2x_btn.pressed.connect(func() -> void: _set_sim_speed(2.0))
	pause_btn.pressed.connect(_toggle_pause)

	stance_aggro_btn.visible = true
	stance_bal_btn.visible = true
	stance_def_btn.visible = true
	speed_1x_btn.visible = true
	speed_2x_btn.visible = true
	$ControlsBar/Spacer.visible = true
	_build_control_hint_bar()
	_build_start_turn_button()

	_cache_skill_cards()

	restart_btn.pressed.connect(_on_restart_pressed)
	resume_btn.pressed.connect(_toggle_pause)
	new_run_btn.pressed.connect(_on_restart_pressed)

	intermission_overlay.visible = false
	game_over_overlay.visible = false
	pause_overlay.visible = false
	boss_bar_panel.visible = false

	_style_hud()
	_set_sim_speed(1.0)
	_load_or_init()
	_set_stance(1)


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
					_choose_reward(idx)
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


func _input(event: InputEvent) -> void:
	if pause_overlay.visible or game_over_overlay.visible:
		return
	if intermission_overlay.visible and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_1:
					_choose_reward(0)
					get_viewport().set_input_as_handled()
				KEY_2:
					_choose_reward(1)
					get_viewport().set_input_as_handled()
				KEY_3:
					_choose_reward(2)
					get_viewport().set_input_as_handled()
	elif not intermission_overlay.visible and _start_turn_btn != null and _start_turn_btn.visible:
		if event.is_action_pressed("launch_ball"):
			arena.start_player_turn()
			get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause_game") and not game_over_overlay.visible:
		if inventory_panel.has_held_item():
			inventory_panel.cancel_held_item()
		else:
			_toggle_pause()


func _set_stance(s: int) -> void:
	_current_stance = clampi(s, 0, 2)
	if arena != null and arena.has_method("set_hero_stance"):
		arena.set_hero_stance(_current_stance)
	_refresh_stance_buttons()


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


func _refresh_stance_buttons() -> void:
	_style_parchment_button(stance_aggro_btn, _current_stance == 0)
	_style_parchment_button(stance_bal_btn, _current_stance == 1)
	_style_parchment_button(stance_def_btn, _current_stance == 2)


func _set_sim_speed(spd: float) -> void:
	_current_sim_speed = spd
	if arena != null:
		arena.set_sim_speed(spd)
	_refresh_speed_buttons()


func _refresh_speed_buttons() -> void:
	_style_parchment_button(speed_1x_btn, _current_sim_speed < 1.5)
	_style_parchment_button(speed_2x_btn, _current_sim_speed >= 1.5)
	_style_parchment_button(pause_btn, pause_overlay.visible)


func _toggle_pause() -> void:
	var next_paused: bool = not pause_overlay.visible
	pause_overlay.visible = next_paused
	arena.set_paused(next_paused)
	inventory_panel.set_interaction_locked(next_paused)
	if next_paused and tooltip != null:
		tooltip.hide_tooltip()
	_refresh_speed_buttons()


func _style_hud() -> void:
	var top_hud: PanelContainer = $RootHBox/ArenaHost/TopHud
	var hud_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_MODAL, 0.96), PENCIL_BORDER, 2, 10)
	hud_sb.content_margin_left = 14
	hud_sb.content_margin_right = 14
	hud_sb.content_margin_top = 6
	hud_sb.content_margin_bottom = 6
	top_hud.add_theme_stylebox_override("panel", hud_sb)
	map_label.add_theme_color_override("font_color", INK_TEXT)
	targets_label.add_theme_color_override("font_color", INK_TEXT)
	hp_label.add_theme_color_override("font_color", INK_TEXT)

	var boss_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_MODAL, 0.96), PENCIL_BORDER, 2, 10)
	boss_sb.content_margin_left = 12
	boss_sb.content_margin_right = 12
	boss_sb.content_margin_top = 5
	boss_sb.content_margin_bottom = 6
	boss_bar_panel.add_theme_stylebox_override("panel", boss_sb)
	boss_name_label.add_theme_color_override("font_color", CRIMSON_CRAYON)

	var bar_bg := CartoonThemeFactory.make_comic_box(PARCHMENT_ACTIVE, PENCIL_BORDER, 2, 5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = CRIMSON_CRAYON
	bar_fill.set_corner_radius_all(3)
	boss_hp_bar.add_theme_stylebox_override("background", bar_bg)
	boss_hp_bar.add_theme_stylebox_override("fill", bar_fill)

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

	pause_overlay.color = Color(0.14, 0.10, 0.07, 0.55)
	game_over_overlay.color = Color(0.14, 0.10, 0.07, 0.55)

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


func _on_combo_activated(combo_name: String) -> void:
	sfx.play("parry")
	if arena != null:
		arena.show_banner_text("COMBO: %s!" % combo_name.to_upper(), Color(1.0, 0.85, 0.25, 1.0), 21)


func _on_item_reforged(item: ItemData, upgraded: bool) -> void:
	sfx.play("victory" if upgraded else "equip")
	if arena != null:
		var msg: String = "AWANS RZADKOŚCI! ★" if upgraded else "PRZEKUTO: %s!" % item.display_name
		var col: Color = Color(1.0, 0.85, 0.22, 1.0) if upgraded else Color(0.84, 0.64, 1.0, 1.0)
		arena.show_banner_text(msg, col, 20)


func _on_boss_hp_changed(_active: bool, _cur_hp: float, _max_hp: float, _b_name: String) -> void:
	boss_bar_panel.visible = false


func _on_stats_changed(stats: HeroStats) -> void:
	arena.apply_stats(stats)


func _on_loot_collected(item: ItemData) -> void:
	inventory_system.add_to_stash(item)


func _on_hp_changed(cur: float, mx: float) -> void:
	hp_label.text = "%d/%d" % [int(ceil(cur)), int(round(mx))]
	var low_hp: bool = (mx > 0.0 and cur / mx <= 0.35)
	hp_label.add_theme_color_override("font_color", CRIMSON_CRAYON if low_hp else INK_TEXT)


func _on_arena_host_gui_input(event: InputEvent) -> void:
	if arena == null:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if arena.has_method("set_mouse_hover"):
			arena.set_mouse_hover(mm.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			if pause_overlay.visible or intermission_overlay.visible or game_over_overlay.visible:
				return
			if inventory_panel != null and inventory_panel.has_held_item():
				return
			if mb.button_index == MOUSE_BUTTON_LEFT and arena.has_method("handle_arena_click"):
				arena.handle_arena_click(mb.position)
				arena_host.accept_event()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and arena.has_method("handle_arena_right_click"):
				arena.handle_arena_right_click(mb.position)
				arena_host.accept_event()


func _build_control_hint_bar() -> void:
	var hint_panel := PanelContainer.new()
	hint_panel.name = "ControlHintBar"
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.offset_left = -310.0
	hint_panel.offset_right = 310.0
	hint_panel.offset_top = 684.0
	hint_panel.offset_bottom = 712.0
	var sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_MODAL, 0.95), PENCIL_BORDER, 2, 8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	hint_panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = "Kura sama eksploruje polanę • Kliknij, aby wskazać cel • Układaj plecak przed walką!"
	lbl.add_theme_color_override("font_color", INK_TEXT)
	lbl.add_theme_font_size_override("font_size", 12)
	hint_panel.add_child(lbl)
	arena_host.add_child(hint_panel)
	_control_hint_bar = hint_panel


func _build_start_turn_button() -> void:
	var btn := Button.new()
	btn.name = "StartTurnBtn"
	btn.text = "▶ WALCZ!  [Spacja]"
	btn.anchor_left = 0.5
	btn.anchor_right = 0.5
	btn.offset_left = -140.0
	btn.offset_right = 140.0
	btn.offset_top = 618.0
	btn.offset_bottom = 670.0
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.visible = false

	var normal_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(PENCIL_UPGRADE, PENCIL_BORDER, 3, 12)
	var hover_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(0.30, 0.74, 0.43, 1.0), PENCIL_BORDER, 3, 12)
	var pressed_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(0.18, 0.55, 0.28, 1.0), PENCIL_BORDER, 3, 12)
	for sb: StyleBoxFlat in [normal_sb, hover_sb, pressed_sb]:
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		sb.shadow_color = Color(0.173, 0.118, 0.086, 0.35)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0.0, 3.0)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_color_override("font_color", PARCHMENT_CARD)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", PARCHMENT_CARD)
	btn.add_theme_font_size_override("font_size", 20)

	btn.pressed.connect(func() -> void:
		if arena != null:
			arena.start_player_turn()
	)
	arena_host.add_child(btn)
	_start_turn_btn = btn


func _on_battle_prep_changed(in_prep: bool, _turn_num: int) -> void:
	if _start_turn_btn != null:
		_start_turn_btn.visible = in_prep


func _on_battle_state_changed(in_battle: bool) -> void:
	if not in_battle and inventory_system != null:
		inventory_system.reset_sweep_cycle()
	if _control_hint_bar != null:
		_control_hint_bar.visible = not in_battle


func _on_room_cleared_changed(is_cleared: bool) -> void:
	if is_cleared and inventory_system != null:
		inventory_system.reset_sweep_cycle()


func _on_map_changed(val: int) -> void:
	_current_map_num = val
	map_label.text = "POLANA %d" % val
	inventory_system.current_map_level = val


func _on_room_changed(room_idx: int, total_rooms: int, is_boss: bool) -> void:
	if is_boss:
		map_label.text = "POLANA %d • BOSS" % _current_map_num
	else:
		map_label.text = "POLANA %d • POKÓJ %d/%d" % [_current_map_num, room_idx, total_rooms]


func _on_targets_changed(remaining: int) -> void:
	targets_label.text = "WROGOWIE: %d" % remaining


func _has_upgradeable_item() -> bool:
	if inventory_system == null:
		return false
	for entry: Dictionary in inventory_system.placed_items:
		var it: ItemData = entry.get("item", null) as ItemData
		if it != null and int(it.rarity) < int(ItemData.Rarity.UNIQUE):
			return true
	for st_var in inventory_system.stash:
		var it: ItemData = st_var as ItemData
		if it != null and int(it.rarity) < int(ItemData.Rarity.UNIQUE):
			return true
	return false


func _roll_reward_choices(_cleared_map: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var can_upgrade: bool = _has_upgradeable_item()
	var skill_target: int = 2 if can_upgrade else 3
	var sks: Array[Dictionary] = SkillPool.roll_choices(inventory_system.acquired_skills, skill_target)
	for sk: Dictionary in sks:
		sk["reward_kind"] = "skill"
		out.append(sk)
	if can_upgrade:
		out.append({
			"reward_kind": "upgrade",
			"name": "Ulepsz przedmiot",
			"desc": "Losowy przedmiot zyskuje wyższą rzadkość i bonus do statystyk",
		})
	out.shuffle()
	return out


func _on_map_cleared(cleared_map: int, _healed: int, _earned_shards: int) -> void:
	inventory_system.reset_sweep_cycle()
	var unlocked: Array[Vector2i] = inventory_system.unlock_next_cells(2)
	intermission_title.text = "POLANA %d OCZYSZCZONA" % cleared_map
	intermission_sub.text = "+%d pola plecaka" % unlocked.size() if not unlocked.is_empty() else "Plecak w pełni odblokowany"

	_reward_choices = _roll_reward_choices(cleared_map)
	for i in _skill_cards.size():
		var card: Dictionary = _skill_cards[i]
		var panel: PanelContainer = card["panel"] as PanelContainer
		if i < _reward_choices.size():
			var c: Dictionary = _reward_choices[i]
			var r_kind: String = str(c.get("reward_kind", "skill"))
			var kind_lbl: Label = card["kind"] as Label
			if r_kind == "upgrade":
				var accent_up := PENCIL_UPGRADE
				card["accent"] = accent_up
				kind_lbl.text = "ULEPSZENIE"
				kind_lbl.add_theme_color_override("font_color", accent_up)
				(card["glyph"] as SkillGlyphView).setup_gear(ItemData.SlotType.WHETSTONE, accent_up)
				(card["name"] as Label).text = str(c.get("name", "Ulepsz przedmiot"))
				(card["desc"] as Label).text = str(c.get("desc", ""))
			elif r_kind == "gear":
				var gear: ItemData = c.get("gear", null) as ItemData
				var r_col: Color = ItemGlyphs.get_rarity_color(gear.rarity) if gear != null else Color(0.92, 0.76, 0.34, 1.0)
				card["accent"] = r_col
				kind_lbl.text = "UZBROJENIE"
				kind_lbl.add_theme_color_override("font_color", r_col)
				if gear != null:
					(card["glyph"] as SkillGlyphView).setup_gear(gear.slot_type, r_col)
					(card["name"] as Label).text = gear.display_name
					var lines: PackedStringArray = gear.get_modifier_lines()
					if not gear.series_id.is_empty():
						var sname: String = ItemData.get_series_name(gear.series_id)
						if not sname.is_empty():
							lines.append("Seria: %s" % sname)
					(card["desc"] as Label).text = "\n".join(lines)
			else:
				var is_active: bool = str(c.get("kind", "passive")) == "active"
				var accent: Color = PENCIL_ACTIVE if is_active else PENCIL_PASSIVE
				card["accent"] = accent
				kind_lbl.text = "AKTYWNA" if is_active else "PASYWNA"
				kind_lbl.add_theme_color_override("font_color", accent)
				(card["glyph"] as SkillGlyphView).setup(str(c.get("icon_id", "")), accent)
				var next_rank: int = int(c.get("next_rank", 1))
				var s_name: String = str(c.get("name", ""))
				(card["name"] as Label).text = "%s (Poz. %d)" % [s_name, next_rank] if next_rank > 1 else s_name
				(card["desc"] as Label).text = str(c.get("desc", ""))

			(card["key"] as Label).text = "[%d]" % (i + 1)
			panel.visible = true
			_style_skill_card(i, false)
		else:
			panel.visible = false

	intermission_overlay.visible = true
	SaveManager.save_game(cleared_map + 1, arena.score, arena.hero.hp, inventory_system, ArtStyle.current_style)


func _choose_reward(idx: int) -> void:
	if not intermission_overlay.visible or idx < 0 or idx >= _reward_choices.size():
		return
	var choice: Dictionary = _reward_choices[idx]
	var r_kind: String = str(choice.get("reward_kind", "skill"))
	var heal_amt: float = 3.0
	if r_kind == "upgrade":
		var upgraded: ItemData = inventory_system.upgrade_random_placed_item()
		if upgraded != null and arena != null:
			arena.show_banner_text("ULEPSZONO: %s!" % upgraded.display_name.to_upper(), PENCIL_UPGRADE, 20)
	elif r_kind == "gear":
		var gear: ItemData = choice.get("gear", null) as ItemData
		if gear == null:
			return
		var prev: ItemData = inventory_system.equip_gear(gear)
		if prev != null:
			inventory_system.add_to_stash(prev)
	else:
		var skill_id: String = str(choice.get("id", ""))
		if skill_id.is_empty():
			return
		inventory_system.add_skill(skill_id)
		if skill_id == "vitality":
			heal_amt += 4.0

	if arena != null and arena.hero != null:
		arena.hero.heal(heal_amt)
		arena.hp_changed.emit(arena.hero.hp, arena.hero.max_hp)
	sfx.play("victory")
	intermission_overlay.visible = false
	inventory_system.reset_sweep_cycle()
	SaveManager.save_game(arena.map_num + 1, arena.score, arena.hero.hp, inventory_system, ArtStyle.current_style)
	arena.start_next_map()


func _on_game_over(final_score: int, final_map: int) -> void:
	intermission_overlay.visible = false
	inventory_panel.set_interaction_locked(true)
	if tooltip != null:
		tooltip.hide_tooltip()
	SaveManager.clear_save()
	game_over_stats.text = "Polana: %d   •   Wynik: %d" % [final_map, final_score]
	game_over_overlay.visible = true


func _on_restart_pressed() -> void:
	game_over_overlay.visible = false
	intermission_overlay.visible = false
	pause_overlay.visible = false
	inventory_panel.set_interaction_locked(false)
	SaveManager.clear_save()
	inventory_system.reset_with_starters()
	inventory_system.reset_sweep_cycle()
	arena.start_new_run()
	_set_stance(1)
	_refresh_speed_buttons()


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
