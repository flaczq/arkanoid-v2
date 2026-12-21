class_name MainController
extends Control

@onready var arena_host: Control = $RootHBox/ArenaHost
@onready var arena: Arena = $RootHBox/ArenaHost/SubViewportContainer/ArenaViewport/Arena
@onready var card_hand_bar: CardHandBar = $RootHBox/ArenaHost/CardHandBar
@onready var inventory_panel: InventoryPanel = $RootHBox/InventoryPanel
@onready var auto_pause_btn: Button = $ControlsBar/AutoPauseBtn
@onready var speed_1x_btn: Button = $ControlsBar/Speed1xBtn
@onready var speed_2x_btn: Button = $ControlsBar/Speed2xBtn
@onready var pause_btn: Button = $ControlsBar/PauseBtn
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

const PARCHMENT_CARD := Color(0.992, 0.969, 0.914, 1.0)
const PARCHMENT_HOVER := Color(1.000, 0.988, 0.953, 1.0)
const PARCHMENT_ACTIVE := Color(0.902, 0.835, 0.706, 1.0)
const PENCIL_BORDER := Color(0.173, 0.118, 0.086, 1.0)
const INK_TEXT := Color(0.173, 0.118, 0.086, 1.0)
const OCHRE_ACTIVE := Color(0.922, 0.643, 0.125, 1.0)
const CRIMSON_CRAYON := Color(0.859, 0.267, 0.275, 1.0)

var inventory_system: InventorySystem = null
var sfx: SfxSynth = null
var tooltip: ItemTooltip = null
var _current_sim_speed: float = 1.0
var _auto_pause: bool = false
var _manual_paused: bool = false
var _card_auto_paused: bool = false
var _selected_card_idx: int = -1
var _last_hp: float = 14.0
var _last_max_hp: float = 14.0
var _last_shield: int = 0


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
	card_hand_bar.setup(inventory_system)

	tooltip = ItemTooltip.new()
	add_child(tooltip)

	inventory_panel.slot_item_hovered.connect(_on_slot_hovered)
	inventory_panel.slot_item_unhovered.connect(_on_slot_unhovered)
	inventory_panel.item_action_sfx.connect(_on_sfx_event)
	inventory_panel.stash_discarded_for_heal.connect(_on_stash_discarded_for_heal)

	card_hand_bar.card_selected.connect(_on_card_selected)
	card_hand_bar.card_cancelled.connect(_cancel_card_placement)
	card_hand_bar.card_hovered.connect(_on_card_hovered)
	card_hand_bar.card_unhovered.connect(_on_slot_unhovered)

	inventory_system.stats_changed.connect(_on_stats_changed)
	inventory_system.stash_overflow_salvaged.connect(_on_stash_overflow_salvaged)
	inventory_system.card_burned.connect(_on_card_burned)

	arena_host.gui_input.connect(_on_arena_host_gui_input)

	arena.hp_changed.connect(_on_hp_changed)
	arena.shield_changed.connect(_on_shield_changed)
	arena.loop_changed.connect(_on_loop_changed)
	arena.boss_progress_changed.connect(_on_boss_progress_changed)
	arena.phase_changed.connect(_on_phase_changed)
	arena.loot_collected.connect(_on_loot_collected)
	arena.card_collected.connect(_on_card_collected)
	arena.board_bonuses_changed.connect(_on_board_bonuses_changed)
	arena.auto_pause_requested.connect(_on_auto_pause_requested)
	arena.card_placed_ok.connect(_on_card_placed_ok)
	arena.victory_achieved.connect(_on_victory_achieved)
	arena.game_over.connect(_on_game_over)
	arena.sfx_event.connect(_on_sfx_event)

	auto_pause_btn.pressed.connect(_toggle_auto_pause)
	speed_1x_btn.pressed.connect(func() -> void: _set_sim_speed(1.0))
	speed_2x_btn.pressed.connect(func() -> void: _set_sim_speed(2.0))
	pause_btn.pressed.connect(_toggle_manual_pause)
	restart_btn.pressed.connect(_on_restart_pressed)
	play_again_btn.pressed.connect(_on_restart_pressed)
	endless_btn.pressed.connect(_on_continue_endless_pressed)
	resume_btn.pressed.connect(_toggle_manual_pause)
	new_run_btn.pressed.connect(_on_restart_pressed)

	game_over_overlay.visible = false
	victory_overlay.visible = false
	pause_overlay.visible = false

	_style_hud()
	_set_sim_speed(1.0)
	_load_or_init()
	_refresh_control_buttons()


func _load_or_init() -> void:
	var saved: Dictionary = SaveManager.load_game()
	if not saved.is_empty():
		SaveManager.apply_inventory_save(inventory_system, saved)
		var l_num: int = int(saved.get("loop_num", 1))
		var sc: int = int(saved.get("score", 0))
		var hp_v: float = float(saved.get("hero_hp", 14.0))
		arena.start_new_run(l_num, sc, hp_v)
		var bt: Variant = saved.get("board_tiles", [])
		if bt is Array:
			arena.restore_board_tiles(bt as Array)
		arena.boss_progress = float(saved.get("boss_progress", 0.0))
		arena.apply_style_pack("v6_crayon")
	else:
		inventory_system.reset_with_starters()
		arena.apply_style_pack("v6_crayon")
		arena.start_new_run()


func _input(event: InputEvent) -> void:
	if game_over_overlay.visible or victory_overlay.visible:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_SPACE:
				_toggle_manual_pause()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ESCAPE:
				if _selected_card_idx >= 0:
					_cancel_card_placement()
				else:
					_toggle_manual_pause()
				get_viewport().set_input_as_handled()


func _on_arena_host_gui_input(event: InputEvent) -> void:
	if arena == null:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		arena.set_mouse_hover(mm.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and _selected_card_idx >= 0:
			_cancel_card_placement()
			arena_host.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _selected_card_idx >= 0:
			if arena.try_place_card_at(mb.position, inventory_system.card_hand[_selected_card_idx]):
				arena_host.accept_event()


func _on_card_selected(idx: int) -> void:
	if game_over_overlay.visible or victory_overlay.visible:
		return
	if idx < 0 or idx >= inventory_system.card_hand.size():
		return
	_selected_card_idx = idx
	_card_auto_paused = true
	card_hand_bar.set_selected_index(idx)
	arena.set_placing_card(inventory_system.card_hand[idx])
	_sync_arena_pause()
	_refresh_control_buttons()


func _cancel_card_placement() -> void:
	_selected_card_idx = -1
	_card_auto_paused = false
	card_hand_bar.set_selected_index(-1)
	arena.set_placing_card(null)
	_sync_arena_pause()
	_refresh_control_buttons()


func _on_card_placed_ok(_card: TileCardData) -> void:
	if _selected_card_idx >= 0:
		inventory_system.consume_card(_selected_card_idx)
	_cancel_card_placement()


func _toggle_auto_pause() -> void:
	_auto_pause = not _auto_pause
	arena.set_auto_pause_after_loop(_auto_pause)
	_refresh_control_buttons()


func _on_auto_pause_requested() -> void:
	_manual_paused = true
	pause_overlay.visible = true
	_sync_arena_pause()
	_refresh_control_buttons()


func _toggle_manual_pause() -> void:
	_manual_paused = not _manual_paused
	pause_overlay.visible = _manual_paused
	_sync_arena_pause()
	_refresh_control_buttons()


func _sync_arena_pause() -> void:
	arena.set_paused(_manual_paused or _card_auto_paused)


func _set_sim_speed(spd: float) -> void:
	_current_sim_speed = spd
	if arena != null:
		arena.set_sim_speed(spd)
	_refresh_control_buttons()


func _style_parchment_button(btn: Button, is_active: bool = false) -> void:
	var border_col: Color = OCHRE_ACTIVE if is_active else PENCIL_BORDER
	var border_w: int = 3 if is_active else 2
	var normal_bg: Color = PARCHMENT_ACTIVE if is_active else PARCHMENT_CARD
	var normal_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(normal_bg, border_col, border_w, 8)
	normal_sb.content_margin_left = 10
	normal_sb.content_margin_right = 10
	normal_sb.content_margin_top = 6
	normal_sb.content_margin_bottom = 6
	var hover_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(PARCHMENT_HOVER, border_col, border_w, 8)
	hover_sb.content_margin_left = 10
	hover_sb.content_margin_right = 10
	hover_sb.content_margin_top = 6
	hover_sb.content_margin_bottom = 6
	var pressed_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(PARCHMENT_ACTIVE, border_col, border_w, 8)
	pressed_sb.content_margin_left = 10
	pressed_sb.content_margin_right = 10
	pressed_sb.content_margin_top = 6
	pressed_sb.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_color_override("font_color", INK_TEXT)
	btn.add_theme_color_override("font_hover_color", INK_TEXT)
	btn.add_theme_color_override("font_pressed_color", INK_TEXT)


func _refresh_control_buttons() -> void:
	_style_parchment_button(auto_pause_btn, _auto_pause)
	_style_parchment_button(speed_1x_btn, _current_sim_speed < 1.5)
	_style_parchment_button(speed_2x_btn, _current_sim_speed >= 1.5)
	_style_parchment_button(pause_btn, _manual_paused)


func _style_hud() -> void:
	var over_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_CARD, 0.98), PENCIL_BORDER, 3, 12)
	over_sb.content_margin_left = 24
	over_sb.content_margin_right = 24
	over_sb.content_margin_top = 20
	over_sb.content_margin_bottom = 20
	game_over_card.add_theme_stylebox_override("panel", over_sb)
	game_over_title.add_theme_color_override("font_color", CRIMSON_CRAYON)
	game_over_stats.add_theme_color_override("font_color", INK_TEXT)
	_style_parchment_button(restart_btn, true)

	var vic_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_CARD, 0.98), OCHRE_ACTIVE, 3, 12)
	vic_sb.content_margin_left = 24
	vic_sb.content_margin_right = 24
	vic_sb.content_margin_top = 20
	vic_sb.content_margin_bottom = 20
	victory_card.add_theme_stylebox_override("panel", vic_sb)
	victory_title.add_theme_color_override("font_color", Color(0.788, 0.541, 0.071, 1.0))
	victory_subtitle.add_theme_color_override("font_color", INK_TEXT)
	victory_stats.add_theme_color_override("font_color", INK_TEXT)
	_style_parchment_button(play_again_btn, true)
	_style_parchment_button(endless_btn, false)

	var p_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(Color(PARCHMENT_CARD, 0.98), PENCIL_BORDER, 3, 12)
	p_sb.content_margin_left = 22
	p_sb.content_margin_right = 22
	p_sb.content_margin_top = 18
	p_sb.content_margin_bottom = 18
	pause_card.add_theme_stylebox_override("panel", p_sb)
	pause_title.add_theme_color_override("font_color", INK_TEXT)
	_style_parchment_button(resume_btn, true)
	_style_parchment_button(new_run_btn, false)


func _on_sfx_event(sfx_name: String) -> void:
	if sfx != null:
		sfx.play(sfx_name)


func _on_stats_changed(stats: HeroStats) -> void:
	arena.apply_stats(stats)


func _on_loot_collected(item: ItemData) -> void:
	inventory_system.add_to_stash(item)


func _on_card_collected(card: TileCardData) -> void:
	inventory_system.add_card(card)


func _on_stash_overflow_salvaged(_item: ItemData, heal_amt: int) -> void:
	if arena != null and arena.hero != null:
		arena.hero.heal(float(heal_amt))
		arena.hp_changed.emit(arena.hero.hp, arena.hero.max_hp)


func _on_stash_discarded_for_heal(_item: ItemData, heal_amt: int) -> void:
	if arena != null and arena.hero != null:
		arena.hero.heal(float(heal_amt))
		arena.hp_changed.emit(arena.hero.hp, arena.hero.max_hp)
		arena.show_banner_text("+%d HP" % heal_amt, Color(0.24, 0.66, 0.36), 18)


func _on_card_burned(_card: TileCardData, bonus_score: int) -> void:
	if arena != null:
		arena.score += bonus_score
		arena.score_changed.emit(arena.score)


func _on_board_bonuses_changed(bonuses: Dictionary) -> void:
	if inventory_panel != null:
		inventory_panel.set_board_bonuses(bonuses)


func _on_hp_changed(cur: float, mx: float) -> void:
	_last_hp = cur
	_last_max_hp = mx
	inventory_panel.set_live_vitals(_last_hp, _last_max_hp, _last_shield)


func _on_shield_changed(shield_hp: int) -> void:
	_last_shield = maxi(0, shield_hp)
	inventory_panel.set_live_vitals(_last_hp, _last_max_hp, _last_shield)


func _on_loop_changed(loop_n: int) -> void:
	inventory_panel.set_loop_num(loop_n)
	if loop_n > 1:
		SaveManager.save_game(loop_n, arena.boss_progress, arena.score, arena.hero.hp, inventory_system, arena.serialize_board_tiles())


func _on_boss_progress_changed(progress: float, spawned: bool, cur_hp: float, mx_hp: float) -> void:
	inventory_panel.set_boss_progress(progress, spawned, cur_hp, mx_hp)


func _on_phase_changed(phase_label: String, _is_combat: bool) -> void:
	inventory_panel.set_phase_label(phase_label)


func _on_victory_achieved(loop_n: int, sc: int, tile_count: int) -> void:
	_manual_paused = false
	pause_overlay.visible = false
	victory_stats.text = "Okrążenia: %d   •   Wynik: %d   •   Kafelki: %d" % [loop_n, sc, tile_count]
	victory_overlay.visible = true


func _on_game_over(final_score: int, final_loop: int) -> void:
	_manual_paused = false
	pause_overlay.visible = false
	SaveManager.clear_save()
	game_over_stats.text = "Okrążenie: %d   •   Wynik: %d" % [final_loop, final_score]
	game_over_overlay.visible = true


func _on_restart_pressed() -> void:
	game_over_overlay.visible = false
	victory_overlay.visible = false
	pause_overlay.visible = false
	_manual_paused = false
	_card_auto_paused = false
	_selected_card_idx = -1
	_last_shield = 0
	card_hand_bar.set_selected_index(-1)
	SaveManager.clear_save()
	inventory_system.reset_with_starters()
	arena.start_new_run()
	_refresh_control_buttons()


func _on_continue_endless_pressed() -> void:
	victory_overlay.visible = false
	_manual_paused = false
	arena.continue_endless_loop()
	_refresh_control_buttons()


func _on_slot_hovered(item: ItemData, global_pos: Vector2, compare_item: ItemData = null) -> void:
	if tooltip != null:
		tooltip.show_for_item(item, global_pos, false, compare_item)


func _on_card_hovered(card: TileCardData, global_pos: Vector2) -> void:
	if tooltip != null:
		tooltip.show_for_tile_card(card, global_pos)


func _on_slot_unhovered() -> void:
	if tooltip != null:
		tooltip.hide_tooltip()
