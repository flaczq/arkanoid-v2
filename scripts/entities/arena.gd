class_name Arena
extends Node2D

signal score_changed(score: int)
signal hp_changed(hp: float, max_hp: float)
signal map_changed(map_num: int)
signal targets_changed(remaining: int)
signal combo_changed(combo: int)
signal boss_hp_changed(active: bool, cur_hp: float, max_hp: float, boss_name: String)
signal docked_changed(is_docked: bool)
signal abilities_updated(aegis_active: bool)
signal loot_collected(item: ItemData)
signal map_cleared(map_num: int, healed: int, earned_shards: int)
signal game_over(final_score: int, final_map: int)
signal sfx_event(sfx_name: String)
signal shards_earned(amount: int)
signal hero_gear_used(gear_key: String)
signal battle_state_changed(in_battle: bool)
signal battle_prep_changed(in_prep: bool, turn_num: int)

enum Phase { EXPLORE, BATTLE_INTRO, BATTLE_PREP, BATTLE_PLAYER_TURN, BATTLE_ENEMY_TURN, BATTLE_VICTORY, INTERMISSION, GAME_OVER }

const ARENA_WIDTH: float = 860.0
const ARENA_HEIGHT: float = 720.0
const WALL_LEFT: float = 58.0
const WALL_RIGHT: float = 802.0
const WALL_TOP: float = 84.0
const WALL_BOTTOM: float = 674.0
const BATTLE_INTRO_DURATION: float = 0.35
const BATTLE_VICTORY_DURATION: float = 1.15

const OUTLINE_INK := Color(0.173, 0.118, 0.086, 1.0)
const TEXT_DARK := Color(0.173, 0.118, 0.086, 1.0)
const MEADOW_GRASS := Color(0.490, 0.745, 0.376, 1.0)
const MEADOW_BORDER := Color(0.329, 0.569, 0.275, 1.0)
const DIRT_PATH := Color(0.847, 0.737, 0.541, 1.0)
const PANEL_BG := Color(0.969, 0.925, 0.831, 1.0)
const PANEL_INSET := Color(0.902, 0.835, 0.706, 1.0)
const CARD_SURFACE := Color(0.992, 0.969, 0.914, 1.0)
const CARD_HOVER := Color(1.000, 0.988, 0.953, 1.0)
const BORDER_WARM := Color(0.557, 0.427, 0.298, 1.0)
const SUNNY_GOLD := Color(0.922, 0.643, 0.125, 1.0)
const BERRY_RED := Color(0.859, 0.267, 0.275, 1.0)
const SKY_BLUE := Color(0.247, 0.588, 0.871, 1.0)
const LEAF_GREEN := Color(0.239, 0.659, 0.357, 1.0)

@onready var arena_bg: TextureRect = $ArenaBg
@onready var playfield_layer: Node2D = $PlayfieldLayer
@onready var bricks_container: Node2D = $PlayfieldLayer/BricksContainer
@onready var enemies_container: Node2D = $PlayfieldLayer/EnemiesContainer
@onready var projectiles_container: Node2D = $PlayfieldLayer/ProjectilesContainer
@onready var drops_container: Node2D = $PlayfieldLayer/DropsContainer
@onready var vfx_container: Node2D = $PlayfieldLayer/VfxContainer
@onready var hero: Hero = $PlayfieldLayer/Hero
@onready var ball: Ball = $PlayfieldLayer/Ball

var battle_view: PokemonBattleView = null
var inventory_system: InventorySystem = null
var current_stats: HeroStats = HeroStats.new()
var active_modifier: MapModifier = null
var phase: Phase = Phase.EXPLORE
var score: int = 0
var map_num: int = 1
var combo: int = 0
var is_paused: bool = false
var sim_speed: float = 1.0

var _combo_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _aegis_regen_timer: float = 3.0

var _explore_waypoint: Vector2 = Vector2.INF
var _pickup_pause_timer: float = 0.0
var _active_enemy: Enemy = null
var _battle_intro_timer: float = 0.0
var _victory_timer: float = 0.0
var _hero_peck_count: int = 0

var _turn_num: int = 1
var _turn_action_queue: Array[Dictionary] = []
var _action_step_timer: float = 0.0
var _enemy_turn_subphase: int = 0
var _enemy_turn_timer: float = 0.0
var _current_enemy_intent: Dictionary = {}
var _current_callout_text: String = ""
var _current_callout_col: Color = TEXT_DARK
var _current_intent_text: String = ""


func _ready() -> void:
	hero.bounds_left = WALL_LEFT
	hero.bounds_right = WALL_RIGHT
	hero.bounds_top = WALL_TOP
	hero.bounds_bottom = WALL_BOTTOM
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	hero.aegis_blocked.connect(_on_hero_aegis_blocked)
	hero.deflected.connect(_on_hero_deflected)
	if hero.has_signal("gear_used"):
		hero.gear_used.connect(func(k: String) -> void: hero_gear_used.emit(k))

	if ball != null:
		ball.visible = false

	battle_view = PokemonBattleView.new()
	battle_view.name = "PokemonBattleView"
	battle_view.z_index = 20
	battle_view.visible = false
	add_child(battle_view)

	apply_art_style()
	start_new_run()


func set_inventory_system(p_inv: InventorySystem) -> void:
	inventory_system = p_inv


func is_in_battle() -> bool:
	return phase in [Phase.BATTLE_INTRO, Phase.BATTLE_PREP, Phase.BATTLE_PLAYER_TURN, Phase.BATTLE_ENEMY_TURN, Phase.BATTLE_VICTORY]


func set_paused(p: bool) -> void:
	is_paused = p


func set_sim_speed(spd: float) -> void:
	sim_speed = clampf(spd, 0.5, 4.0)


func set_hero_stance(p_stance: int) -> void:
	if hero != null:
		hero.set_stance(p_stance)


func show_banner_text(msg: String, col: Color, size_px: int = 20) -> void:
	if vfx_container != null and hero != null:
		ArenaVfx.spawn_floating_text(vfx_container, msg, hero.position + Vector2(0.0, -40.0), col, size_px)


func apply_art_style() -> void:
	if arena_bg != null:
		arena_bg.visible = false
	if hero != null:
		hero.queue_redraw()
	for child in bricks_container.get_children():
		if child is CanvasItem:
			(child as CanvasItem).queue_redraw()
	for child in enemies_container.get_children():
		if child is CanvasItem:
			(child as CanvasItem).queue_redraw()
	for child in drops_container.get_children():
		var drop: LootDrop = child as LootDrop
		if drop != null:
			drop.setup(drop.item)
	queue_redraw()


func apply_stats(stats: HeroStats) -> void:
	current_stats = stats
	if hero != null:
		hero.apply_stats(stats)
		hp_changed.emit(hero.hp, hero.max_hp)


func start_new_run(p_map: int = 1, p_score: int = 0, p_hp: float = -1.0) -> void:
	score = p_score
	map_num = maxi(1, p_map)
	active_modifier = null
	is_paused = false
	_reset_map_state(p_hp)
	score_changed.emit(score)
	_build_current_map()


func start_next_map(chosen_mod: MapModifier = null) -> void:
	if phase != Phase.INTERMISSION:
		return
	map_num += 1
	active_modifier = chosen_mod
	_reset_map_state(-1.0)
	if active_modifier != null and active_modifier.full_heal_on_start:
		hero.heal(hero.max_hp)
		hp_changed.emit(hero.hp, hero.max_hp)
	_build_current_map()


func _reset_map_state(override_hp: float) -> void:
	combo = 0
	_combo_timer = 0.0
	_aegis_regen_timer = 3.0
	_explore_waypoint = Vector2.INF
	_pickup_pause_timer = 0.0
	_active_enemy = null
	_battle_intro_timer = 0.0
	_victory_timer = 0.0
	_hero_peck_count = 0
	_turn_num = 1
	_turn_action_queue.clear()
	_action_step_timer = 0.0
	_enemy_turn_subphase = 0
	_enemy_turn_timer = 0.0
	_current_enemy_intent = {}
	_current_callout_text = ""
	_current_callout_col = TEXT_DARK
	_current_intent_text = ""
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	_clear_all_entities()
	if playfield_layer != null:
		playfield_layer.position = Vector2.ZERO
		playfield_layer.modulate.a = 1.0
	if battle_view != null:
		battle_view.end_battle()
		battle_view.visible = false
	hero.position = Vector2(430.0, 585.0)
	if override_hp >= 0.0:
		hero.reset_full(current_stats)
		if override_hp > 0.0:
			hero.hp = clampf(override_hp, 1.0, hero.max_hp)
	else:
		hero.apply_stats(current_stats)
	if ball != null:
		ball.visible = false
	phase = Phase.EXPLORE
	docked_changed.emit(false)
	battle_state_changed.emit(false)
	battle_prep_changed.emit(false, 0)
	combo_changed.emit(0)
	hp_changed.emit(hero.hp, hero.max_hp)
	map_changed.emit(map_num)


func _build_current_map() -> void:
	MapBuilder.build_meadow_map(
		map_num,
		bricks_container,
		enemies_container,
		drops_container,
		func(cur: float, mx: float) -> void:
			boss_hp_changed.emit(cur > 0.0, cur, mx, "BOSS: DZIKI KNUR")
	)
	hero.position = Vector2(430.0, 585.0)
	hero.bounds_left = WALL_LEFT
	hero.bounds_right = WALL_RIGHT
	hero.bounds_top = WALL_TOP
	hero.bounds_bottom = WALL_BOTTOM
	phase = Phase.EXPLORE
	if battle_view != null:
		battle_view.visible = false
	_explore_waypoint = Vector2.INF
	battle_state_changed.emit(false)

	var has_boss: bool = false
	for child in enemies_container.get_children():
		var en: Enemy = child as Enemy
		if en != null and is_instance_valid(en) and en.archetype == Enemy.Archetype.BOAR_BOSS:
			has_boss = true
			boss_hp_changed.emit(true, en.hp, en.max_hp, "BOSS: DZIKI KNUR")
			break
	if not has_boss:
		boss_hp_changed.emit(false, 0.0, 1.0, "")

	targets_changed.emit(_count_remaining_targets())
	queue_redraw()


func _clear_all_entities() -> void:
	var containers: Array[Node] = [bricks_container, enemies_container, projectiles_container, drops_container, vfx_container]
	for container: Node in containers:
		if container == null:
			continue
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func _physics_process(delta: float) -> void:
	if phase == Phase.GAME_OVER or is_paused:
		return

	if phase == Phase.INTERMISSION:
		hero.queue_redraw()
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		return

	var sim_dt: float = delta * sim_speed

	if combo > 0:
		_combo_timer -= sim_dt
		if _combo_timer <= 0.0:
			combo = 0
			combo_changed.emit(0)

	var shake := Vector2.ZERO
	if _shake_strength > 0.1:
		shake = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		_shake_strength = lerpf(_shake_strength, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	playfield_layer.position = shake
	playfield_layer.modulate.a = 1.0

	match phase:
		Phase.EXPLORE:
			_step_explore(sim_dt)
		Phase.BATTLE_INTRO:
			_step_battle_intro(sim_dt)
		Phase.BATTLE_PREP:
			_step_battle_prep(sim_dt)
		Phase.BATTLE_PLAYER_TURN:
			_step_battle_player_turn(sim_dt)
		Phase.BATTLE_ENEMY_TURN:
			_step_battle_enemy_turn(sim_dt)
		Phase.BATTLE_VICTORY:
			_step_battle_victory(sim_dt)

	abilities_updated.emit(hero.has_aegis_shield)


func _step_explore(sim_dt: float) -> void:
	var bricks: Array = bricks_container.get_children()
	var enemies: Array = enemies_container.get_children()
	var drops: Array = drops_container.get_children()

	if _pickup_pause_timer > 0.0:
		_pickup_pause_timer = maxf(0.0, _pickup_pause_timer - sim_dt)
		hero.queue_redraw()
	elif hero.step_explore_chicken(sim_dt, enemies, drops, bricks, _explore_waypoint):
		_explore_waypoint = Vector2.INF
		queue_redraw()

	_step_drops(sim_dt)

	var home_bounds := Rect2(WALL_LEFT + 36.0, WALL_TOP + 36.0, WALL_RIGHT - WALL_LEFT - 72.0, WALL_BOTTOM - WALL_TOP - 72.0)
	for child in enemies:
		var enemy: Enemy = child as Enemy
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0:
			continue
		enemy.step_overworld(sim_dt, home_bounds)
		if hero.position.distance_to(enemy.position) <= enemy.encounter_radius:
			_begin_pokemon_battle(enemy)
			return

	var remaining: int = _count_remaining_targets()
	targets_changed.emit(remaining)
	if remaining == 0:
		_enter_intermission()


func _begin_pokemon_battle(enemy: Enemy) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	_active_enemy = enemy
	_explore_waypoint = Vector2.INF
	_pickup_pause_timer = 0.0
	_hero_peck_count = 0
	_turn_num = 1
	_turn_action_queue.clear()
	_action_step_timer = 0.0
	_battle_intro_timer = BATTLE_INTRO_DURATION
	_victory_timer = 0.0
	_current_callout_text = ""
	_current_callout_col = TEXT_DARK
	_current_intent_text = ""
	phase = Phase.BATTLE_INTRO
	if battle_view != null:
		battle_view.visible = true
		battle_view.start_battle(hero, enemy)
		battle_view.set_turn_state(1, "SPOTKANIE!", "", TEXT_DARK, "", false, 1.0, 0.0, "")
	battle_state_changed.emit(true)
	battle_prep_changed.emit(false, 1)
	sfx_event.emit("parry")
	queue_redraw()


func _step_battle_intro(sim_dt: float) -> void:
	_battle_intro_timer -= sim_dt
	var intro_t: float = clampf(_battle_intro_timer / BATTLE_INTRO_DURATION, 0.0, 1.0)
	if battle_view != null:
		battle_view.set_turn_state(1, "SPOTKANIE!", "", TEXT_DARK, "", false, intro_t, 0.0, "")
		battle_view.step_anim(sim_dt, 0.0)
	if _battle_intro_timer <= 0.0:
		_enter_battle_prep(1)


func _abort_battle_to_explore() -> void:
	_active_enemy = null
	_turn_action_queue.clear()
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	if battle_view != null:
		battle_view.end_battle()
		battle_view.visible = false
	phase = Phase.EXPLORE
	battle_state_changed.emit(false)
	battle_prep_changed.emit(false, _turn_num)


func _enter_battle_prep(turn_num: int) -> void:
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.is_queued_for_deletion():
		_abort_battle_to_explore()
		return
	if _active_enemy.hp <= 0.0:
		_enter_battle_victory()
		return
	phase = Phase.BATTLE_PREP
	_turn_num = turn_num
	_current_enemy_intent = _active_enemy.get_intent_for_turn(_turn_num)
	if inventory_system != null:
		inventory_system.set_turn_lock(false)

	var intent_label: String = str(_current_enemy_intent.get("label", "Atak"))
	var intent_dmg: float = float(_current_enemy_intent.get("damage", _active_enemy.battle_damage))
	var intent_blk: float = float(_current_enemy_intent.get("block", 0.0))
	var intent_text: String = "⚔ %s: %d obr." % [intent_label, int(round(intent_dmg))]
	if intent_blk > 0.0:
		intent_text += " (+%d tar.)" % int(round(intent_blk))
	_current_intent_text = intent_text
	_current_callout_text = ""
	_current_callout_col = TEXT_DARK

	if battle_view != null:
		battle_view.set_turn_state(_turn_num, "TURA %d • PRZYGOTOWANIE" % _turn_num, "", TEXT_DARK, intent_text, true)
	battle_prep_changed.emit(true, _turn_num)


func _step_battle_prep(sim_dt: float) -> void:
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.is_queued_for_deletion():
		_abort_battle_to_explore()
		return
	if battle_view != null:
		battle_view.step_anim(sim_dt, 0.0)


func start_player_turn() -> void:
	if phase != Phase.BATTLE_PREP:
		return
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.is_queued_for_deletion():
		_abort_battle_to_explore()
		return
	battle_prep_changed.emit(false, _turn_num)
	_turn_action_queue.clear()
	if inventory_system != null:
		var entries: Array[Dictionary] = inventory_system.get_ordered_placed_entries()
		for entry: Dictionary in entries:
			_turn_action_queue.append({"kind": "item", "entry": entry})
	_turn_action_queue.append({"kind": "peck"})

	phase = Phase.BATTLE_PLAYER_TURN
	_action_step_timer = 0.15
	if inventory_system != null:
		inventory_system.set_turn_lock(true, 0.0)
	if battle_view != null:
		battle_view.set_turn_state(_turn_num, "TURA %d • RUCH KURY" % _turn_num, "", TEXT_DARK, _current_intent_text, false)


func _step_battle_player_turn(sim_dt: float) -> void:
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.is_queued_for_deletion():
		_abort_battle_to_explore()
		return

	hero.step_battle_timers(sim_dt)
	if battle_view != null:
		battle_view.step_anim(sim_dt, 0.0)

	_action_step_timer -= sim_dt
	if _action_step_timer > 0.0:
		return

	if _active_enemy.hp <= 0.0:
		_enter_battle_victory()
		return

	if _turn_action_queue.is_empty():
		_begin_enemy_turn()
		return

	var action: Dictionary = _turn_action_queue.pop_front()
	var kind: String = str(action.get("kind", ""))
	if kind == "item":
		var entry: Dictionary = action.get("entry", {}) as Dictionary
		var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
		if inventory_system != null:
			inventory_system.set_turn_lock(true, float(pos.x))
			inventory_system.trigger_single_entry(entry)
		_action_step_timer = 0.72
	else:
		if inventory_system != null:
			inventory_system.set_turn_lock(true, -1.0)
		_perform_kura_peck()
		_action_step_timer = 0.78

	if _active_enemy.hp <= 0.0 and phase == Phase.BATTLE_PLAYER_TURN:
		_enter_battle_victory()


func _set_battle_callout(text: String, col: Color) -> void:
	_current_callout_text = text
	_current_callout_col = col
	if battle_view == null:
		return
	var phase_title: String = "TURA %d • RUCH WROGA" % _turn_num if phase == Phase.BATTLE_ENEMY_TURN else "TURA %d • RUCH KURY" % _turn_num
	battle_view.set_turn_state(_turn_num, phase_title, text, col, _current_intent_text, false)


func _perform_kura_peck() -> void:
	_hero_peck_count += 1
	var dmg: float = hero.get_effective_attack()
	var label: String = "DZIÓB!"
	var col: Color = TEXT_DARK
	var proj_kind: String = "peck"

	if hero.fire_imbue_charges > 0:
		hero.fire_imbue_charges -= 1
		dmg += hero.fire_imbue_dmg
		label = "OGNISTY DZIÓB!"
		col = Color(0.95, 0.45, 0.12, 1.0)

	if current_stats.has_shockwave and (_hero_peck_count % 3 == 0):
		dmg += hero.get_effective_attack() * (0.45 + float(current_stats.shockwave_rank) * 0.15)
		label = "FALA PIÓR!"
		col = SKY_BLUE
		proj_kind = "feather"

	_active_enemy.take_damage(dmg, Vector2.RIGHT)
	if battle_view != null:
		battle_view.trigger_hero_attack(dmg, label, col, proj_kind)
	_set_battle_callout("Kura używa: %s (%d obr.)" % [label, int(round(dmg))], col)
	sfx_event.emit("hit")

	if current_stats.has_blade_throw and _active_enemy.hp > 0.0:
		var extra_dmg: float = maxf(1.0, hero.get_effective_attack() * 0.55)
		_active_enemy.take_damage(extra_dmg, Vector2.RIGHT)
		if battle_view != null:
			battle_view.trigger_hero_attack(extra_dmg, "RZUT PIÓREM!", SUNNY_GOLD, "feather")
		sfx_event.emit("hit")


func _begin_enemy_turn() -> void:
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.is_queued_for_deletion():
		_abort_battle_to_explore()
		return
	if _active_enemy.hp <= 0.0:
		_enter_battle_victory()
		return
	phase = Phase.BATTLE_ENEMY_TURN
	_enemy_turn_subphase = 0
	_enemy_turn_timer = 0.50
	if inventory_system != null:
		inventory_system.set_turn_lock(true, -1.0)
	var intent_label: String = str(_current_enemy_intent.get("label", "Atak"))
	_set_battle_callout("Szykuje: %s!" % intent_label, BERRY_RED)


func _step_battle_enemy_turn(sim_dt: float) -> void:
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.is_queued_for_deletion():
		_abort_battle_to_explore()
		return

	_enemy_turn_timer -= sim_dt
	var telegraph: float = clampf(1.0 - (_enemy_turn_timer / 0.50), 0.0, 1.0) if _enemy_turn_subphase == 0 else 0.0
	if battle_view != null:
		battle_view.step_anim(sim_dt, telegraph)

	if _enemy_turn_timer > 0.0:
		return

	if _enemy_turn_subphase == 0:
		var intent_label: String = str(_current_enemy_intent.get("label", "Atak"))
		var intent_dmg: float = float(_current_enemy_intent.get("damage", _active_enemy.battle_damage))
		var intent_blk: float = float(_current_enemy_intent.get("block", 0.0))

		if intent_blk > 0.0:
			_active_enemy.block_hp += intent_blk

		if intent_dmg > 0.0:
			var dodge_chance: float = 0.18 + float(current_stats.dodge_roll_rank) * 0.08
			if current_stats.has_dodge_roll and randf() < dodge_chance:
				if battle_view != null:
					battle_view.trigger_enemy_attack(0.0, "UNIK!")
				_set_battle_callout("Kura robi unik przed %s!" % intent_label, LEAF_GREEN)
				sfx_event.emit("dash")
			else:
				var had_shield: bool = (hero.temp_shield_timer > 0.0 or hero.has_aegis_shield)
				var prev_hp: float = hero.hp
				hero.take_damage(intent_dmg)
				var blocked_lbl: String = "ZABLOKOWANO!" if (had_shield and hero.hp >= prev_hp) else ""
				var dealt: float = maxf(0.0, prev_hp - hero.hp)
				if battle_view != null:
					battle_view.trigger_enemy_attack(dealt, blocked_lbl)
				if not blocked_lbl.is_empty():
					_set_battle_callout("Tarcza blokuje %s!" % intent_label, SKY_BLUE)
				else:
					_set_battle_callout("%s zadaje %d obr.!" % [intent_label, int(round(dealt))], BERRY_RED)
		else:
			_set_battle_callout("%s (+%d tarczy)!" % [intent_label, int(round(intent_blk))], SKY_BLUE)

		_enemy_turn_subphase = 1
		_enemy_turn_timer = 0.78
	else:
		if hero.hp > 0.0 and phase == Phase.BATTLE_ENEMY_TURN:
			_enter_battle_prep(_turn_num + 1)


func _enter_battle_victory() -> void:
	phase = Phase.BATTLE_VICTORY
	_victory_timer = BATTLE_VICTORY_DURATION
	_turn_action_queue.clear()
	battle_state_changed.emit(false)
	battle_prep_changed.emit(false, _turn_num)
	if inventory_system != null:
		inventory_system.set_turn_lock(false)

	score += _active_enemy.score_value
	score_changed.emit(score)

	if _active_enemy.archetype == Enemy.Archetype.BOAR_BOSS:
		boss_hp_changed.emit(false, 0.0, 1.0, "")

	var heal_amt: float = 2.0 + current_stats.life_leech_per_kill
	var healed: float = hero.heal(heal_amt)
	hp_changed.emit(hero.hp, hero.max_hp)

	var dropped_item: ItemData = LootGenerator.generate_item(map_num)
	if dropped_item != null:
		loot_collected.emit(dropped_item)

	_current_callout_text = "+%d pkt • +%d HP!" % [_active_enemy.score_value, int(round(healed))]
	_current_callout_col = SUNNY_GOLD
	if battle_view != null:
		battle_view.set_turn_state(_turn_num, "ZWYCIĘSTWO!", _current_callout_text, SUNNY_GOLD, "", false, 0.0, 0.0, "ZWYCIĘSTWO!")
	sfx_event.emit("victory")


func _step_battle_victory(sim_dt: float) -> void:
	_victory_timer -= sim_dt
	var outro_t: float = 1.0 - clampf(_victory_timer / BATTLE_VICTORY_DURATION, 0.0, 1.0)
	if battle_view != null:
		battle_view.set_turn_state(_turn_num, "ZWYCIĘSTWO!", _current_callout_text, SUNNY_GOLD, "", false, 0.0, outro_t, "ZWYCIĘSTWO!")
		battle_view.step_anim(sim_dt, 0.0)
	if _victory_timer <= 0.0:
		if _active_enemy != null and is_instance_valid(_active_enemy):
			if _active_enemy.get_parent() == enemies_container:
				enemies_container.remove_child(_active_enemy)
			_active_enemy.queue_free()
		_active_enemy = null
		if battle_view != null:
			battle_view.end_battle()
			battle_view.visible = false
		var rem: int = _count_remaining_targets()
		targets_changed.emit(rem)
		if rem == 0:
			_enter_intermission()
		else:
			phase = Phase.EXPLORE
			_explore_waypoint = Vector2.INF
			queue_redraw()


func set_mouse_hover(screen_pos: Vector2) -> void:
	if phase != Phase.EXPLORE:
		return
	var local_pos: Vector2 = screen_pos - playfield_layer.position
	for child in drops_container.get_children():
		var drop: LootDrop = child as LootDrop
		if drop != null and is_instance_valid(drop):
			var hover_rect: Rect2 = drop.get_rect().grow(10.0)
			if hover_rect.size.x < 72.0:
				hover_rect = Rect2(drop.position - Vector2(36.0, 36.0), Vector2(72.0, 72.0))
			var new_hover: bool = hover_rect.has_point(local_pos)
			if drop.is_hovered != new_hover:
				drop.is_hovered = new_hover
				drop.queue_redraw()


func handle_arena_click(screen_pos: Vector2) -> void:
	if phase != Phase.EXPLORE:
		return
	var local_pos: Vector2 = screen_pos - playfield_layer.position
	var children: Array = drops_container.get_children()
	for i in range(children.size() - 1, -1, -1):
		var drop: LootDrop = children[i] as LootDrop
		if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
			continue
		var click_rect: Rect2 = drop.get_rect().grow(12.0)
		if click_rect.size.x < 76.0:
			click_rect = Rect2(drop.position - Vector2(38.0, 38.0), Vector2(76.0, 76.0))
		if click_rect.has_point(local_pos):
			_collect_drop(drop)
			return

	_explore_waypoint = Vector2(
		clampf(local_pos.x, WALL_LEFT + 20.0, WALL_RIGHT - 20.0),
		clampf(local_pos.y, WALL_TOP + 20.0, WALL_BOTTOM - 20.0)
	)
	queue_redraw()


func handle_arena_right_click(_screen_pos: Vector2) -> void:
	pass


func _count_remaining_targets() -> int:
	var count: int = 0
	for child in enemies_container.get_children():
		var e: Enemy = child as Enemy
		if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.hp > 0.0:
			count += 1
	return count


func apply_relic_trigger(item: ItemData, amp: float, combo_ids: Array) -> void:
	if item == null or hero == null or phase != Phase.BATTLE_PLAYER_TURN:
		return
	if _active_enemy == null or not is_instance_valid(_active_enemy) or _active_enemy.hp <= 0.0:
		return
	var eff_amp: float = maxf(0.5, amp)
	match item.slot_type:
		ItemData.SlotType.WEAPON:
			var wave_dmg: float = hero.get_effective_attack() * eff_amp
			_active_enemy.take_damage(wave_dmg, Vector2.RIGHT)
			if battle_view != null:
				battle_view.trigger_hero_attack(wave_dmg, "FALA PIÓR!", BERRY_RED, "feather")
			_set_battle_callout("Kura używa: %s (%d obr.)" % [item.display_name, int(round(wave_dmg))], BERRY_RED)
			sfx_event.emit("hit")
		ItemData.SlotType.BOOTS:
			hero.apply_temp_speed(2.0 * eff_amp, 2.0)
			if battle_view != null:
				battle_view.trigger_hero_buff("ZRYW +2 SPD", SUNNY_GOLD)
			_set_battle_callout("Kura używa: %s (+2 SPD)" % item.display_name, SUNNY_GOLD)
		ItemData.SlotType.OFFHAND, ItemData.SlotType.ARMOR:
			hero.grant_temp_shield(2.8 * eff_amp)
			if battle_view != null:
				battle_view.trigger_hero_buff("TARCZA!", SKY_BLUE)
			_set_battle_callout("Kura używa: %s (Tarcza!)" % item.display_name, SKY_BLUE)
		ItemData.SlotType.HELM:
			hero.apply_temp_attack(1.0 * eff_amp, 2.6)
			if battle_view != null:
				battle_view.trigger_hero_buff("SKUPIENIE +1 ATK", SUNNY_GOLD)
			_set_battle_callout("Kura używa: %s (+1 ATK)" % item.display_name, SUNNY_GOLD)
		ItemData.SlotType.CARROT:
			var heal_amt: float = 1.0 * eff_amp
			if combo_ids.has("hearty_meal"):
				heal_amt += 1.0 * eff_amp
			var healed: float = hero.heal(heal_amt)
			hp_changed.emit(hero.hp, hero.max_hp)
			hero.apply_temp_speed(2.0 * eff_amp, 1.8)
			var lbl: String = "+%d HP" % int(round(healed)) if healed > 0.5 else "MARCHEWKA!"
			if battle_view != null:
				battle_view.trigger_hero_buff(lbl, LEAF_GREEN)
			_set_battle_callout("Kura używa: %s (%s)" % [item.display_name, lbl], LEAF_GREEN)
		ItemData.SlotType.ROPE:
			var atk_spd_mult: float = 1.0 + 0.25 * eff_amp
			hero.apply_temp_attack_speed(atk_spd_mult, 2.4)
			if combo_ids.has("harpoon"):
				hero.apply_temp_speed(1.0 * eff_amp, 1.5)
			if battle_view != null:
				battle_view.trigger_hero_buff("SZYBKI CIOS!", SUNNY_GOLD)
			_set_battle_callout("Kura używa: %s (Szybki cios!)" % item.display_name, SUNNY_GOLD)
		ItemData.SlotType.WHETSTONE:
			var bonus_atk: float = 1.0 * eff_amp
			if combo_ids.has("keen_blade"):
				bonus_atk += 1.0 * eff_amp
			hero.apply_temp_attack(bonus_atk, 2.6)
			var atk_lbl: String = "+%d ATK" % int(round(bonus_atk))
			if battle_view != null:
				battle_view.trigger_hero_buff(atk_lbl, SUNNY_GOLD)
			_set_battle_callout("Kura używa: %s (%s)" % [item.display_name, atk_lbl], SUNNY_GOLD)
		ItemData.SlotType.BUCKLER:
			var shield_dur: float = 3.8 if combo_ids.has("bound_shield") else 3.0
			hero.grant_temp_shield(shield_dur)
			if combo_ids.has("verdant_ward"):
				var v_heal: float = hero.heal(1.0 * eff_amp)
				if v_heal > 0.5:
					hp_changed.emit(hero.hp, hero.max_hp)
			if battle_view != null:
				battle_view.trigger_hero_buff("PUKLERZ!", SKY_BLUE)
			_set_battle_callout("Kura używa: %s (Puklerz!)" % item.display_name, SKY_BLUE)
		ItemData.SlotType.DAGGER:
			var shot_dmg: float = hero.get_effective_attack() * eff_amp
			if combo_ids.has("fire_dagger"):
				shot_dmg *= 1.35
			_active_enemy.take_damage(shot_dmg, Vector2.RIGHT)
			if battle_view != null:
				battle_view.trigger_hero_attack(shot_dmg, "JAJKO!", TEXT_DARK, "egg")
			_set_battle_callout("Kura używa: %s (%d obr.)" % [item.display_name, int(round(shot_dmg))], BERRY_RED)
			sfx_event.emit("hit")
		ItemData.SlotType.HERB:
			var herb_heal: float = 2.0 * eff_amp
			if combo_ids.has("hearty_meal"):
				herb_heal += 1.0 * eff_amp
			var actual_h: float = hero.heal(herb_heal)
			hp_changed.emit(hero.hp, hero.max_hp)
			if combo_ids.has("verdant_ward"):
				hero.grant_temp_shield(2.5)
			var h_lbl: String = "+%d HP" % int(round(actual_h)) if actual_h > 0.5 else "ZIOŁO!"
			if battle_view != null:
				battle_view.trigger_hero_buff(h_lbl, LEAF_GREEN)
			_set_battle_callout("Kura używa: %s (%s)" % [item.display_name, h_lbl], LEAF_GREEN)
		ItemData.SlotType.FLINT:
			hero.apply_fire_imbue(1.0 * eff_amp)
			var fire_col := Color(0.95, 0.45, 0.12, 1.0)
			if battle_view != null:
				battle_view.trigger_hero_buff("OGIEŃ!", fire_col)
			_set_battle_callout("Kura używa: %s (Ogień!)" % item.display_name, fire_col)
		ItemData.SlotType.RING:
			hero.apply_temp_attack(1.0 * eff_amp, 2.6)
			hero.apply_temp_speed(1.0 * eff_amp, 2.2)
			if battle_view != null:
				battle_view.trigger_hero_buff("+1 ATK +1 SPD", SUNNY_GOLD)
			_set_battle_callout("Kura używa: %s (+1 ATK, +1 SPD)" % item.display_name, SUNNY_GOLD)


func _collect_drop(drop: LootDrop) -> void:
	if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
		return
	var picked: ItemData = drop.item
	var d_pos: Vector2 = drop.position
	drop.queue_free()
	if picked != null:
		loot_collected.emit(picked)
		sfx_event.emit("loot")
		_pickup_pause_timer = 0.50
		ArenaVfx.spawn_floating_text(vfx_container, "+%s!" % picked.display_name, d_pos + Vector2(0.0, -24.0), picked.get_rarity_color(), 20)


func _step_drops(delta: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	for child in drops_container.get_children():
		var drop: LootDrop = child as LootDrop
		if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
			continue
		if hero != null and drop.position.distance_to(hero.position) <= hero.get_hit_radius() + drop.radius + 10.0:
			_collect_drop(drop)
			continue
		if not drop.step_drop(delta, play_bounds):
			drop.queue_free()


func _enter_intermission() -> void:
	phase = Phase.INTERMISSION
	battle_state_changed.emit(false)
	battle_prep_changed.emit(false, _turn_num)
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	if battle_view != null:
		battle_view.end_battle()
		battle_view.visible = false
	for child in projectiles_container.get_children():
		child.queue_free()
	for child in enemies_container.get_children():
		child.queue_free()
	for child in bricks_container.get_children():
		child.queue_free()
	for child in drops_container.get_children():
		child.queue_free()
	var healed: int = int(round(hero.heal(current_stats.map_heal)))
	hp_changed.emit(hero.hp, hero.max_hp)
	score += 400 * map_num
	score_changed.emit(score)
	var earned_shards: int = 10 + map_num * 2 + (active_modifier.bonus_shards if active_modifier != null else 0)
	shards_earned.emit(earned_shards)
	sfx_event.emit("victory")
	map_cleared.emit(map_num, healed, earned_shards)


func _on_hero_damaged(actual_dmg: int, current_hp: float, p_max_hp: float) -> void:
	combo = 0
	combo_changed.emit(0)
	hp_changed.emit(current_hp, p_max_hp)
	_shake_strength = 9.0
	sfx_event.emit("hurt")
	if phase == Phase.EXPLORE:
		ArenaVfx.spawn_floating_text(vfx_container, "-%d HP" % actual_dmg, hero.position + Vector2(0.0, -30.0), BERRY_RED, 22)


func _on_hero_aegis_blocked() -> void:
	sfx_event.emit("parry")
	if phase == Phase.EXPLORE:
		ArenaVfx.spawn_nova_ring(vfx_container, hero.position, 64.0, SUNNY_GOLD)
		ArenaVfx.spawn_floating_text(vfx_container, "ZABLOKOWANO!", hero.position + Vector2(0.0, -32.0), SUNNY_GOLD, 20)


func _on_hero_deflected() -> void:
	sfx_event.emit("parry")
	if phase == Phase.EXPLORE:
		ArenaVfx.spawn_floating_text(vfx_container, "BLOK", hero.position + Vector2(0.0, -38.0), SKY_BLUE, 18)


func _on_hero_died() -> void:
	phase = Phase.GAME_OVER
	battle_state_changed.emit(false)
	battle_prep_changed.emit(false, _turn_num)
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	if battle_view != null:
		battle_view.end_battle()
		battle_view.visible = false
	game_over.emit(score, map_num)


func _draw() -> void:
	# Bright Sunny Cartoon Meadow: outer hedge & sunlit inner meadow
	draw_rect(Rect2(0.0, 0.0, ARENA_WIDTH, ARENA_HEIGHT), MEADOW_BORDER, true)
	var frame := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	draw_rect(frame, MEADOW_GRASS, true)

	# Sunlit lighter grass patches (deterministic)
	var sunlit_col := Color(0.580, 0.820, 0.435, 0.48)
	var patches: Array[Array] = [
		[Vector2(170.0, 185.0), 64.0],
		[Vector2(690.0, 210.0), 58.0],
		[Vector2(220.0, 520.0), 72.0],
		[Vector2(650.0, 540.0), 62.0],
		[Vector2(430.0, 380.0), 86.0],
	]
	for p: Array in patches:
		draw_circle(p[0] as Vector2, float(p[1]), sunlit_col)

	# Cozy winding dirt trail across the meadow
	var path_pts := PackedVector2Array([
		Vector2(430.0, WALL_BOTTOM - 6.0),
		Vector2(415.0, 560.0),
		Vector2(455.0, 445.0),
		Vector2(395.0, 325.0),
		Vector2(440.0, 210.0),
		Vector2(430.0, WALL_TOP + 6.0),
	])
	draw_polyline(path_pts, Color(BORDER_WARM.r, BORDER_WARM.g, BORDER_WARM.b, 0.35), 54.0, true)
	draw_polyline(path_pts, DIRT_PATH, 44.0, true)
	draw_polyline(path_pts, Color(0.910, 0.816, 0.635, 0.65), 24.0, true)

	# Deterministic cartoon daisies & clover tufts (NO randf() in _draw)
	var tuft_col := Color(0.329, 0.569, 0.275, 0.65)
	var petal_col := Color(0.992, 0.969, 0.914, 0.95)
	var w_span: int = int(WALL_RIGHT - WALL_LEFT - 28.0)
	var h_span: int = int(WALL_BOTTOM - WALL_TOP - 28.0)
	for i: int in 84:
		var hx: int = posmod(i * 73856093 ^ 19349663, w_span)
		var hy: int = posmod(i * 83492791 ^ 2971215073, h_span)
		var px: float = WALL_LEFT + 14.0 + float(hx)
		var py: float = WALL_TOP + 14.0 + float(hy)
		draw_line(Vector2(px, py), Vector2(px - 3.5, py - 6.5), tuft_col, 2.0)
		draw_line(Vector2(px, py), Vector2(px + 3.0, py - 6.0), tuft_col, 2.0)
		if i % 6 == 0:
			var fc := Vector2(px + 1.0, py - 8.0)
			if i % 12 == 0:
				# Cartoon daisy
				for k: int in 4:
					var ang: float = float(k) * PI * 0.5
					draw_circle(fc + Vector2(cos(ang), sin(ang)) * 2.8, 2.2, petal_col)
				draw_circle(fc, 2.1, SUNNY_GOLD)
			else:
				# Clover tuft / bluebell
				draw_circle(fc, 2.4, SKY_BLUE)

	# Warm wooden ranch fence along clearing border
	draw_rect(frame, OUTLINE_INK, false, 8.0)
	draw_rect(frame, BORDER_WARM, false, 4.5)
	draw_rect(frame.grow(-2.5), Color(0.75, 0.60, 0.42, 0.65), false, 1.5)

	# Fence posts along perimeter
	for px_post: int in range(int(WALL_LEFT), int(WALL_RIGHT) + 1, 93):
		draw_circle(Vector2(float(px_post), WALL_TOP), 6.5, OUTLINE_INK)
		draw_circle(Vector2(float(px_post), WALL_TOP), 4.2, BORDER_WARM)
		draw_circle(Vector2(float(px_post), WALL_BOTTOM), 6.5, OUTLINE_INK)
		draw_circle(Vector2(float(px_post), WALL_BOTTOM), 4.2, BORDER_WARM)
	for py_post: int in range(int(WALL_TOP) + 74, int(WALL_BOTTOM), 74):
		draw_circle(Vector2(WALL_LEFT, float(py_post)), 6.5, OUTLINE_INK)
		draw_circle(Vector2(WALL_LEFT, float(py_post)), 4.2, BORDER_WARM)
		draw_circle(Vector2(WALL_RIGHT, float(py_post)), 6.5, OUTLINE_INK)
		draw_circle(Vector2(WALL_RIGHT, float(py_post)), 4.2, BORDER_WARM)

	# Sunny gold waypoint ring when exploring toward clicked target
	if phase == Phase.EXPLORE and _explore_waypoint.is_finite():
		draw_circle(_explore_waypoint, 13.0, Color(SUNNY_GOLD.r, SUNNY_GOLD.g, SUNNY_GOLD.b, 0.24))
		draw_arc(_explore_waypoint, 13.0, 0.0, TAU, 24, OUTLINE_INK, 3.6)
		draw_arc(_explore_waypoint, 13.0, 0.0, TAU, 24, SUNNY_GOLD, 2.0)
		draw_circle(_explore_waypoint, 3.5, SUNNY_GOLD)
