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
signal room_changed(room_idx: int, total_rooms: int, is_boss: bool)

enum Phase { READY, COMBAT, ADVANCING, INTERMISSION, GAME_OVER }

const ARENA_WIDTH: float = 860.0
const ARENA_HEIGHT: float = 720.0
const WALL_LEFT: float = 22.0
const WALL_RIGHT: float = 838.0
const WALL_TOP: float = 68.0
const WALL_BOTTOM: float = 702.0
const MAX_DROPS_PER_MAP: int = 2
const ROOM_STEP_Y: float = 580.0

@onready var arena_bg: TextureRect = $ArenaBg
@onready var playfield_layer: Node2D = $PlayfieldLayer
@onready var bricks_container: Node2D = $PlayfieldLayer/BricksContainer
@onready var enemies_container: Node2D = $PlayfieldLayer/EnemiesContainer
@onready var projectiles_container: Node2D = $PlayfieldLayer/ProjectilesContainer
@onready var drops_container: Node2D = $PlayfieldLayer/DropsContainer
@onready var vfx_container: Node2D = $PlayfieldLayer/VfxContainer
@onready var hero: Hero = $PlayfieldLayer/Hero
@onready var ball: Ball = $PlayfieldLayer/Ball

var echo_orbs_container: Node2D = null
var hero_shots_container: Node2D = null
var current_stats: HeroStats = HeroStats.new()
var active_modifier: MapModifier = null
var phase: Phase = Phase.READY
var score: int = 0
var map_num: int = 1
var combo: int = 0
var is_paused: bool = false
var sim_speed: float = 1.0

var _combo_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _was_docked: bool = true
var _auto_launch_timer: float = 0.55
var _paddle_bounce_count: int = 0
var _aegis_regen_timer: float = 3.0

var world_top: float = -1160.0
var world_bottom: float = 660.0
var world_scroll_y: float = 0.0
var max_scroll_y: float = 1160.0

var current_room: int = 0
var total_rooms: int = 3
var _room_scroll_target: float = 0.0
var _advance_dest: Vector2 = Vector2.ZERO

var _drops_spawned_this_map: int = 0


func _ready() -> void:
	echo_orbs_container = Node2D.new()
	echo_orbs_container.name = "EchoOrbsContainer"
	playfield_layer.add_child(echo_orbs_container)

	hero_shots_container = Node2D.new()
	hero_shots_container.name = "HeroShotsContainer"
	playfield_layer.add_child(hero_shots_container)

	hero.bounds_left = WALL_LEFT
	hero.bounds_right = WALL_RIGHT
	hero.bounds_top = WALL_TOP
	hero.bounds_bottom = WALL_BOTTOM
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	hero.aegis_blocked.connect(_on_hero_aegis_blocked)
	hero.deflected.connect(_on_hero_deflected)
	hero.shoot_requested.connect(_on_hero_shoot)
	hero.melee_attack_requested.connect(_on_hero_melee_attack)
	hero.rolled.connect(_on_hero_rolled)
	hero.gear_used.connect(func(k: String) -> void: hero_gear_used.emit(k))

	if ball != null:
		ball.visible = false

	apply_art_style()
	start_new_run()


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
	if ball != null:
		ball.queue_redraw()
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
	if ball != null:
		ball.apply_stats(stats)
	if echo_orbs_container != null:
		for child in echo_orbs_container.get_children():
			var eb: Ball = child as Ball
			if eb != null:
				eb.apply_stats(stats)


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
	_auto_launch_timer = 0.55
	_paddle_bounce_count = 0
	_aegis_regen_timer = 3.0
	_drops_spawned_this_map = 0
	current_room = 0
	total_rooms = 3
	world_scroll_y = 0.0
	_room_scroll_target = 0.0
	_advance_dest = Vector2.ZERO
	world_top = -float(total_rooms - 1) * ROOM_STEP_Y
	world_bottom = 660.0
	max_scroll_y = float(total_rooms - 1) * ROOM_STEP_Y
	_clear_all_entities()
	hero.position = Vector2(ARENA_WIDTH * 0.5, 565.0)
	if override_hp >= 0.0:
		hero.reset_full(current_stats)
		if override_hp > 0.0:
			hero.hp = clampf(override_hp, 1.0, hero.max_hp)
	else:
		hero.apply_stats(current_stats)
	if ball != null:
		ball.visible = false
	phase = Phase.COMBAT
	docked_changed.emit(false)
	combo_changed.emit(0)
	hp_changed.emit(hero.hp, hero.max_hp)
	map_changed.emit(map_num)


func _build_current_map() -> void:
	world_scroll_y = 0.0
	_room_scroll_target = 0.0
	_lock_hero_to_room(0.0)
	_spawn_room(0)
	queue_redraw()


func _lock_hero_to_room(scroll_y: float) -> void:
	hero.bounds_left = WALL_LEFT
	hero.bounds_right = WALL_RIGHT
	hero.bounds_top = WALL_TOP - scroll_y + 20.0
	hero.bounds_bottom = WALL_BOTTOM - scroll_y - 24.0


func _spawn_room(r_idx: int) -> void:
	var room_base_y: float = -float(r_idx) * ROOM_STEP_Y
	var info: Dictionary = MapBuilder.build_room(
		map_num,
		r_idx,
		room_base_y,
		bricks_container,
		enemies_container,
		_on_enemy_shoot,
		func(cur: float, mx: float) -> void:
			boss_hp_changed.emit(cur > 0.0, cur, mx, "BOSS: STRAŻNIK KATEDRY")
	)

	var init_drops: Variant = info.get("initial_drops", [])
	if init_drops is Array:
		for d_entry_var in (init_drops as Array):
			if not (d_entry_var is Dictionary):
				continue
			var d_entry: Dictionary = d_entry_var as Dictionary
			var d_item: ItemData = d_entry.get("item", null) as ItemData
			if d_item == null:
				continue
			var drop := LootDrop.new()
			drop.position = d_entry.get("pos", Vector2(430.0, room_base_y + 440.0))
			drop.setup(d_item, bool(d_entry.get("infinite", true)))
			drops_container.add_child(drop)

	var has_boss: bool = bool(info.get("has_boss", false))
	var boss_hp_val: float = float(info.get("boss_hp", 0.0))
	boss_hp_changed.emit(has_boss, boss_hp_val, maxf(boss_hp_val, 1.0), str(info.get("boss_name", "")))
	room_changed.emit(r_idx, total_rooms, has_boss)


func _clear_all_entities() -> void:
	var containers: Array[Node] = [bricks_container, enemies_container, projectiles_container, drops_container, vfx_container]
	if echo_orbs_container != null:
		containers.append(echo_orbs_container)
	if hero_shots_container != null:
		containers.append(hero_shots_container)
	for container: Node in containers:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func _physics_process(delta: float) -> void:
	if phase == Phase.GAME_OVER or is_paused:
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

	var prev_scroll: float = world_scroll_y
	if phase == Phase.COMBAT:
		world_scroll_y = float(current_room) * ROOM_STEP_Y
	elif phase == Phase.ADVANCING:
		world_scroll_y = lerpf(world_scroll_y, _room_scroll_target, clampf(sim_dt * 4.5, 0.0, 1.0))

	var shake := Vector2.ZERO
	if _shake_strength > 0.1:
		shake = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		_shake_strength = lerpf(_shake_strength, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	playfield_layer.position = Vector2(shake.x, world_scroll_y + shake.y)
	if absf(world_scroll_y - prev_scroll) > 0.05 or phase == Phase.COMBAT or phase == Phase.ADVANCING:
		queue_redraw()

	# Passive Auto-Shield regeneration (Rare Armor / Shield skill)
	if phase == Phase.COMBAT and current_stats.has_auto_shield and not hero.has_aegis_shield:
		_aegis_regen_timer -= sim_dt
		if _aegis_regen_timer <= 0.0:
			_aegis_regen_timer = maxf(4.5, 8.0 - float(maxi(0, current_stats.auto_shield_rank - 1)) * 2.5)
			if hero.grant_aegis_shield():
				ArenaVfx.spawn_floating_text(vfx_container, "TARCZA", hero.position + Vector2(0.0, -30.0), Color(0.95, 0.79, 0.30, 1.0), 14)

	var bricks: Array = bricks_container.get_children()
	var enemies: Array = enemies_container.get_children()
	var projectiles: Array = projectiles_container.get_children()
	var drops: Array = drops_container.get_children()

	if phase == Phase.ADVANCING:
		var arrived: bool = hero.step_advance_to(sim_dt, _advance_dest)
		_step_drops(sim_dt)
		if absf(world_scroll_y - _room_scroll_target) < 2.0 and arrived:
			world_scroll_y = _room_scroll_target
			playfield_layer.position = Vector2(shake.x, world_scroll_y + shake.y)
			_lock_hero_to_room(world_scroll_y)
			phase = Phase.COMBAT
			queue_redraw()
	elif phase != Phase.INTERMISSION:
		var vis_bottom: float = WALL_BOTTOM - world_scroll_y
		hero.step_ai_knight(sim_dt, bricks, enemies, projectiles, drops, phase == Phase.COMBAT, vis_bottom)
		if phase == Phase.COMBAT:
			_step_hero_shots(sim_dt)
			_step_enemies_and_projectiles(sim_dt)
		_step_drops(sim_dt)
	else:
		hero.queue_redraw()

	abilities_updated.emit(hero.has_aegis_shield)

	var remaining: int = _count_remaining_targets()
	targets_changed.emit(remaining)
	if phase == Phase.COMBAT and remaining == 0:
		_auto_collect_room_drops()
		if current_room + 1 < total_rooms:
			_begin_room_advance()
		else:
			_enter_intermission()


func _auto_collect_room_drops() -> void:
	for child in drops_container.get_children():
		var drop: LootDrop = child as LootDrop
		if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
			continue
		var picked: ItemData = drop.item
		drop.queue_free()
		if picked != null:
			loot_collected.emit(picked)
			sfx_event.emit("loot")
			ArenaVfx.spawn_floating_text(vfx_container, "+%s!" % picked.display_name, drop.position + Vector2(0.0, -24.0), picked.get_rarity_color(), 18)


func _begin_room_advance() -> void:
	current_room += 1
	_room_scroll_target = float(current_room) * ROOM_STEP_Y
	for child in projectiles_container.get_children():
		child.queue_free()
	if hero_shots_container != null:
		for child in hero_shots_container.get_children():
			child.queue_free()
	_spawn_room(current_room)
	_advance_dest = Vector2(ARENA_WIDTH * 0.5, 550.0 - _room_scroll_target)
	phase = Phase.ADVANCING


func _deflect_nearby_projectiles() -> void:
	for child in projectiles_container.get_children():
		var proj: EnemyProjectile = child as EnemyProjectile
		if proj == null or not is_instance_valid(proj) or proj.is_reflected:
			continue
		if proj.position.distance_to(hero.position) <= hero.paddle_width * 0.65 + 14.0:
			proj.reflect_toward(_find_nearest_target_dir(proj.position), current_stats.orb_damage * 2.2)
			_add_combo(2)
			_hitstop_timer = maxf(_hitstop_timer, 0.025)
			sfx_event.emit("parry")
			ArenaVfx.spawn_floating_text(vfx_container, "ODBITY POCISK!", proj.position + Vector2(0.0, -18.0), Color(1.0, 0.88, 0.25, 1.0), 19)


func _find_nearest_target_dir(from_pos: Vector2) -> Vector2:
	var best_pos: Vector2 = from_pos + Vector2.UP
	var best_d2: float = 1e12
	for child in enemies_container.get_children():
		var e: Enemy = child as Enemy
		if e != null and is_instance_valid(e) and e.hp > 0.0:
			var d2: float = from_pos.distance_squared_to(e.position)
			if d2 < best_d2:
				best_d2 = d2
				best_pos = e.position
	if best_d2 < 1e11:
		return (best_pos - from_pos).normalized()
	for child in bricks_container.get_children():
		var b: Brick = child as Brick
		if b != null and is_instance_valid(b) and b.brick_type != Brick.BrickType.BUMPER and b.hp > 0.0:
			var d2_b: float = from_pos.distance_squared_to(b.position)
			if d2_b < best_d2:
				best_d2 = d2_b
				best_pos = b.position
	return (best_pos - from_pos).normalized()


func _spawn_echo_orb(pos: Vector2, dir: Vector2) -> void:
	if echo_orbs_container == null or echo_orbs_container.get_child_count() >= 3:
		return
	var echo := Ball.new()
	echo.bounds_left = WALL_LEFT
	echo.bounds_right = WALL_RIGHT
	echo.bounds_top = WALL_TOP
	echo.bounds_bottom = WALL_BOTTOM
	echo.brick_hit.connect(_on_ball_brick_hit)
	echo.bumper_hit.connect(_on_ball_bumper_hit)
	echo.enemy_hit.connect(_on_ball_enemy_hit)
	echo.wall_hit.connect(_on_ball_wall_hit)
	echo_orbs_container.add_child(echo)
	echo.setup_echo(pos, dir, current_stats)
	ArenaVfx.spawn_floating_text(vfx_container, "KULA ECHA!", pos + Vector2(0.0, -18.0), Color(0.32, 0.88, 1.0, 1.0), 18)


func _count_remaining_targets() -> int:
	var count: int = 0
	for child in bricks_container.get_children():
		var b: Brick = child as Brick
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b.hp > 0.0 and b.brick_type != Brick.BrickType.BUMPER:
			count += 1
	for child in enemies_container.get_children():
		var e: Enemy = child as Enemy
		if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.hp > 0.0:
			count += 1
	return count


func _on_hero_melee_attack(origin: Vector2, dir: Vector2, reach: float, arc_deg: float, dmg: float, is_shockwave: bool) -> void:
	var final_dmg: float = dmg
	if hero != null and hero.fire_imbue_charges > 0:
		hero.fire_imbue_charges -= 1
		final_dmg += hero.fire_imbue_dmg
		ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), origin + dir * 26.0, Color(1.0, 0.48, 0.14, 0.95), 9)
		hero.queue_redraw()

	var half_rad: float = deg_to_rad(arc_deg * 0.55)
	var hit_any: bool = false

	for b_child in bricks_container.get_children():
		var br: Brick = b_child as Brick
		if br == null or not is_instance_valid(br) or br.is_queued_for_deletion() or br.hp <= 0.0 or br.brick_type == Brick.BrickType.BUMPER:
			continue
		var to_b: Vector2 = br.position - origin
		var d: float = to_b.length()
		var br_r: float = maxf(br.size.x, br.size.y) * 0.5
		if d <= reach + br_r:
			var ang: float = absf(dir.angle_to(to_b.normalized())) if d > 2.0 else 0.0
			if d < 32.0 or ang <= half_rad:
				hit_any = true
				ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), br.position, Color(0.88, 0.91, 0.96, 0.8), 4)
				if br.take_damage(final_dmg):
					_handle_brick_destroyed(br)

	for e_child in enemies_container.get_children():
		var en: Enemy = e_child as Enemy
		if en == null or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
			continue
		var to_e: Vector2 = en.position - origin
		var d: float = to_e.length()
		if d <= reach + en.radius:
			var ang: float = absf(dir.angle_to(to_e.normalized())) if d > 2.0 else 0.0
			if d < 32.0 or ang <= half_rad:
				hit_any = true
				ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), en.position, Color(0.92, 0.45, 0.50, 0.85), 5)
				if en.take_damage(final_dmg, to_e.normalized()):
					_handle_enemy_killed(en)

	if hit_any:
		_shake_strength = maxf(_shake_strength, 2.5)
		sfx_event.emit("brick_hit")
	else:
		sfx_event.emit("hit")

	if is_shockwave and hero_shots_container != null:
		var wave_shot := HeroShot.new()
		var wave_range: float = 175.0 + float(current_stats.shockwave_rank) * 35.0
		wave_shot.setup(origin + dir * 18.0, dir, final_dmg * 0.85, 0, HeroShot.ShotStyle.SHOCKWAVE, 340.0, wave_range, true)
		hero_shots_container.add_child(wave_shot)


func apply_relic_trigger(item: ItemData, amp: float, combo_ids: Array) -> void:
	if item == null or hero == null or phase != Phase.COMBAT:
		return
	var eff_amp: float = maxf(0.5, amp)
	match item.slot_type:
		ItemData.SlotType.CARROT:
			var heal_amt: float = 1.0 * eff_amp
			if combo_ids.has("hearty_meal"):
				heal_amt += 1.0 * eff_amp
			var healed: float = hero.heal(heal_amt)
			hp_changed.emit(hero.hp, hero.max_hp)
			hero.apply_temp_speed(2.0 * eff_amp, 1.8)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(1.0, 0.58, 0.18, 0.9), 7)
			if healed > 0.5:
				ArenaVfx.spawn_floating_text(vfx_container, "+%d HP" % int(round(healed)), hero.position + Vector2(0.0, -38.0), Color(0.42, 0.95, 0.55, 1.0), 15)
		ItemData.SlotType.ROPE:
			var atk_spd_mult: float = 1.0 + 0.25 * eff_amp
			hero.apply_temp_attack_speed(atk_spd_mult, 2.4)
			if combo_ids.has("harpoon"):
				hero.apply_temp_speed(1.0 * eff_amp, 1.5)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(0.86, 0.72, 0.44, 0.9), 6)
			ArenaVfx.spawn_floating_text(vfx_container, "SZYBKI CIOS!", hero.position + Vector2(0.0, -38.0), Color(0.95, 0.84, 0.48, 1.0), 14)
		ItemData.SlotType.WHETSTONE:
			var bonus_atk: float = 1.0 * eff_amp
			if combo_ids.has("keen_blade"):
				bonus_atk += 1.0 * eff_amp
			hero.apply_temp_attack(bonus_atk, 2.6)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(1.0, 0.85, 0.30, 0.95), 7)
			ArenaVfx.spawn_floating_text(vfx_container, "+%d ATK" % int(round(bonus_atk)), hero.position + Vector2(0.0, -38.0), Color(1.0, 0.84, 0.32, 1.0), 15)
		ItemData.SlotType.BUCKLER:
			var shield_dur: float = 3.8 if combo_ids.has("bound_shield") else 3.0
			hero.grant_temp_shield(shield_dur)
			if combo_ids.has("verdant_ward"):
				var v_heal: float = hero.heal(1.0 * eff_amp)
				if v_heal > 0.5:
					hp_changed.emit(hero.hp, hero.max_hp)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(0.32, 0.78, 1.0, 0.95), 8)
			ArenaVfx.spawn_floating_text(vfx_container, "PUKLERZ!", hero.position + Vector2(0.0, -38.0), Color(0.40, 0.85, 1.0, 1.0), 15)
		ItemData.SlotType.DAGGER:
			if hero_shots_container != null:
				var dir: Vector2 = _find_nearest_target_dir(hero.position)
				if dir.length_squared() < 0.01:
					dir = hero.aim_dir if hero.aim_dir.length_squared() > 0.01 else Vector2.UP
				var shot := HeroShot.new()
				var shot_dmg: float = hero.get_effective_attack() * eff_amp
				var bounces: int = 1 if (current_stats.has_ricochet or combo_ids.has("harpoon")) else 0
				var do_pierce: bool = combo_ids.has("keen_blade")
				shot.setup(hero.position + dir * (hero.body_radius + 6.0), dir, shot_dmg, bounces, HeroShot.ShotStyle.BLADE, 440.0, 360.0, do_pierce)
				if combo_ids.has("fire_dagger"):
					shot.set_meta("fire_dagger", true)
				hero_shots_container.add_child(shot)
				sfx_event.emit("hit")
				ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position + dir * hero.body_radius, Color(0.88, 0.92, 1.0, 0.9), 5)
		ItemData.SlotType.HERB:
			var herb_heal: float = 2.0 * eff_amp
			if combo_ids.has("hearty_meal"):
				herb_heal += 1.0 * eff_amp
			var actual_h: float = hero.heal(herb_heal)
			hp_changed.emit(hero.hp, hero.max_hp)
			if combo_ids.has("verdant_ward"):
				hero.grant_temp_shield(2.5)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(0.32, 0.95, 0.56, 0.92), 8)
			if actual_h > 0.5:
				ArenaVfx.spawn_floating_text(vfx_container, "+%d HP" % int(round(actual_h)), hero.position + Vector2(0.0, -38.0), Color(0.38, 1.0, 0.58, 1.0), 16)
		ItemData.SlotType.FLINT:
			hero.apply_fire_imbue(1.0 * eff_amp)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(1.0, 0.46, 0.14, 0.95), 8)
			ArenaVfx.spawn_floating_text(vfx_container, "OGIEŃ!", hero.position + Vector2(0.0, -38.0), Color(1.0, 0.56, 0.20, 1.0), 15)
		ItemData.SlotType.RING:
			hero.apply_temp_attack(1.0 * eff_amp, 2.6)
			hero.apply_temp_speed(1.0 * eff_amp, 2.2)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hero.position, Color(1.0, 0.85, 0.30, 0.9), 6)
			ArenaVfx.spawn_floating_text(vfx_container, "+1 ATK +1 SPD", hero.position + Vector2(0.0, -38.0), Color(1.0, 0.85, 0.34, 1.0), 14)


func _on_hero_shoot(origin: Vector2, dir: Vector2) -> void:
	if hero_shots_container == null:
		return
	var shot := HeroShot.new()
	var bounces: int = 1 if current_stats.has_ricochet else 0
	shot.setup(origin, dir, current_stats.attack_damage * 0.85, bounces, HeroShot.ShotStyle.BLADE, 390.0, 340.0, false)
	hero_shots_container.add_child(shot)
	sfx_event.emit("hit")


func _on_hero_rolled() -> void:
	sfx_event.emit("dash")
	ArenaVfx.spawn_floating_text(vfx_container, "PRZEWRÓT", hero.position + Vector2(0.0, -28.0), Color(0.93, 0.95, 0.98, 0.92), 14)


func _step_hero_shots(dt: float) -> void:
	if hero_shots_container == null:
		return
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP - world_scroll_y, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	for child in hero_shots_container.get_children():
		var shot: HeroShot = child as HeroShot
		if shot == null or not is_instance_valid(shot):
			continue
		if not shot.step_shot(dt, play_bounds):
			shot.queue_free()
			continue

		var consumed: bool = false
		for b_child in bricks_container.get_children():
			var br: Brick = b_child as Brick
			if br == null or not is_instance_valid(br) or br.is_queued_for_deletion() or br.hp <= 0.0:
				continue
			if shot.hit_bricks.has(br):
				continue
			if br.get_rect().grow(shot.radius).has_point(shot.position):
				shot.hit_bricks[br] = true
				var destroyed: bool = br.take_damage(shot.damage)
				ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), shot.position, Color(0.85, 0.88, 0.94, 0.8), 4)
				if destroyed:
					_handle_brick_destroyed(br)
				if shot.has_meta("fire_dagger"):
					shot.remove_meta("fire_dagger")
					_trigger_aoe_nova(shot.position, shot.damage * 0.5, 76.0, Color(1.0, 0.48, 0.16, 1.0))
				if shot.pierce:
					continue
				if shot.bounces_left > 0:
					shot.bounces_left -= 1
					var next_dir: Vector2 = _find_next_brick_dir(shot.position, shot.hit_bricks)
					if next_dir.length_squared() > 0.01:
						shot.velocity = next_dir * 390.0
					else:
						consumed = true
				else:
					consumed = true
				break

		if consumed:
			shot.queue_free()
			continue

		for e_child in enemies_container.get_children():
			var en: Enemy = e_child as Enemy
			if en == null or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
				continue
			if shot.hit_enemies.has(en):
				continue
			if shot.position.distance_to(en.position) <= en.radius + shot.radius:
				shot.hit_enemies[en] = true
				if en.take_damage(shot.damage, shot.velocity.normalized()):
					_handle_enemy_killed(en)
				if shot.has_meta("fire_dagger"):
					shot.remove_meta("fire_dagger")
					_trigger_aoe_nova(shot.position, shot.damage * 0.5, 76.0, Color(1.0, 0.48, 0.16, 1.0))
				if not shot.pierce:
					shot.queue_free()
					break


func _find_next_brick_dir(from_pos: Vector2, exclude: Dictionary) -> Vector2:
	var best_pos: Vector2 = Vector2.ZERO
	var best_d2: float = 1e12
	for child in bricks_container.get_children():
		var b: Brick = child as Brick
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b.hp > 0.0 and not exclude.has(b):
			var d2: float = from_pos.distance_squared_to(b.position)
			if d2 < best_d2:
				best_d2 = d2
				best_pos = b.position
	if best_d2 < 1e11:
		return (best_pos - from_pos).normalized()
	return Vector2.ZERO


func _add_combo(amount: int) -> void:
	var mult: int = active_modifier.combo_gain_mult if active_modifier != null else 1
	combo += amount * mult
	_combo_timer = 4.2
	combo_changed.emit(combo)


func _step_enemies_and_projectiles(dt: float) -> void:
	for child in enemies_container.get_children():
		var enemy: Enemy = child as Enemy
		if enemy == null or not is_instance_valid(enemy):
			continue
		var screen_y: float = enemy.position.y + world_scroll_y
		var is_active: bool = (screen_y >= -30.0 and screen_y <= ARENA_HEIGHT + 30.0)
		enemy.step_enemy(dt, hero.position, is_active)
		if hero.position.distance_to(enemy.position) <= hero.body_radius + enemy.radius - 2.0:
			hero.take_damage(enemy.contact_damage)

	var play_bounds := Rect2(WALL_LEFT, WALL_TOP - world_scroll_y, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	for child in projectiles_container.get_children():
		var proj: EnemyProjectile = child as EnemyProjectile
		if proj == null or not is_instance_valid(proj):
			continue
		if not proj.step_projectile(dt, play_bounds):
			proj.queue_free()
			continue
		if proj.is_reflected:
			var hit_reflected: bool = false
			for e_child in enemies_container.get_children():
				var en: Enemy = e_child as Enemy
				if en != null and is_instance_valid(en) and en.hp > 0.0 and proj.position.distance_to(en.position) <= en.radius + proj.radius:
					_on_ball_enemy_hit(en, proj.position, proj.damage, true)
					proj.queue_free()
					hit_reflected = true
					break
			if hit_reflected:
				continue
			for b_child in bricks_container.get_children():
				var br: Brick = b_child as Brick
				if br != null and is_instance_valid(br) and br.brick_type != Brick.BrickType.BUMPER and br.hp > 0.0 and br.get_rect().grow(proj.radius).has_point(proj.position):
					_on_ball_brick_hit(br, proj.position, proj.damage, true)
					proj.queue_free()
					break
		elif hero.get_paddle_rect().grow(proj.radius).has_point(proj.position):
			hero.take_damage(proj.damage)
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), proj.position, Color(0.95, 0.2, 0.35, 1.0), 6)
			proj.queue_free()


func _step_drops(delta: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP - world_scroll_y, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var catch_rect: Rect2 = hero.get_paddle_rect().grow(14.0)
	for child in drops_container.get_children():
		var drop: LootDrop = child as LootDrop
		if drop == null or not is_instance_valid(drop):
			continue
		if not drop.step_drop(delta, play_bounds):
			drop.queue_free()
			continue
		if catch_rect.has_point(drop.position):
			var picked: ItemData = drop.item
			drop.queue_free()
			if picked != null:
				loot_collected.emit(picked)
				sfx_event.emit("loot")
				ArenaVfx.spawn_floating_text(vfx_container, "+%s!" % picked.display_name, hero.position + Vector2(0.0, -34.0), picked.get_rarity_color(), 18)


func _enter_intermission() -> void:
	phase = Phase.INTERMISSION
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	for child in projectiles_container.get_children():
		child.queue_free()
	for child in enemies_container.get_children():
		child.queue_free()
	if hero_shots_container != null:
		for child in hero_shots_container.get_children():
			child.queue_free()
	for child in bricks_container.get_children():
		var b: Brick = child as Brick
		if b != null:
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), b.position, Color(1.0, 0.85, 0.25, 1.0), 8)
			b.queue_free()
	for child in drops_container.get_children():
		child.queue_free()
	ball.set_intermission_orbit(true)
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
	ArenaVfx.spawn_floating_text(vfx_container, "-%d HP" % actual_dmg, hero.position + Vector2(0.0, -30.0), Color(1.0, 0.25, 0.35, 1.0), 24)


func _on_hero_aegis_blocked() -> void:
	sfx_event.emit("parry")
	ArenaVfx.spawn_nova_ring(vfx_container, hero.position, 64.0, Color(1.0, 0.85, 0.25, 1.0))
	ArenaVfx.spawn_floating_text(vfx_container, "ZABLOKOWANO!", hero.position + Vector2(0.0, -32.0), Color(1.0, 0.85, 0.25, 1.0), 21)


func _on_hero_deflected() -> void:
	sfx_event.emit("parry")
	ArenaVfx.spawn_floating_text(vfx_container, "BLOK", hero.position + Vector2(0.0, -38.0), Color(0.55, 0.78, 0.98, 1.0), 18)


func _on_hero_died() -> void:
	phase = Phase.GAME_OVER
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	game_over.emit(score, map_num)


func _on_ball_bumper_hit(brick: Brick, hit_pos: Vector2) -> void:
	brick.take_damage(0.0)
	_add_combo(1)
	score += 35 * map_num
	score_changed.emit(score)
	ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hit_pos, Color(1.0, 0.84, 0.24, 1.0), 10)
	_shake_strength = maxf(_shake_strength, 3.5)
	sfx_event.emit("parry")
	if current_stats.set_storm_3:
		_trigger_chain_lightning(hit_pos, current_stats.orb_damage * 0.90)


func _on_ball_brick_hit(brick: Brick, hit_pos: Vector2, dmg: float, is_crit: bool) -> void:
	var final_dmg: float = dmg * (1.0 + minf(1.0, float(combo) * 0.05))
	var destroyed: bool = brick.take_damage(final_dmg)
	_add_combo(1)
	var dmg_int: int = maxi(1, int(round(final_dmg)))
	ArenaVfx.spawn_floating_text(vfx_container, "%d!" % dmg_int if is_crit else "%d" % dmg_int, hit_pos + Vector2(0.0, -10.0), Color(0.95, 0.79, 0.30, 0.95) if is_crit else Color(0.88, 0.90, 0.95, 0.85), 19 if is_crit else 15)
	ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hit_pos, brick.base_color, 10 if destroyed else 5)
	_shake_strength = maxf(_shake_strength, 6.0 if is_crit else 2.8)
	sfx_event.emit("crit" if is_crit else ("shatter" if destroyed else "hit"))

	if is_crit and randf() < current_stats.chain_lightning_chance:
		_trigger_chain_lightning(hit_pos, final_dmg * 0.65)
	if destroyed:
		_handle_brick_destroyed(brick)


func _on_ball_enemy_hit(enemy: Enemy, hit_pos: Vector2, dmg: float, is_crit: bool) -> void:
	var final_dmg: float = dmg * (1.0 + minf(1.0, float(combo) * 0.05))
	var destroyed: bool = enemy.take_damage(final_dmg, (enemy.position - hit_pos).normalized())
	_add_combo(1)
	var dmg_int: int = maxi(1, int(round(final_dmg)))
	ArenaVfx.spawn_floating_text(vfx_container, "KRYT %d!" % dmg_int if is_crit else "%d" % dmg_int, hit_pos + Vector2(0.0, -12.0), Color(0.95, 0.79, 0.30, 0.95) if is_crit else Color(0.90, 0.92, 0.96, 0.90), 20 if is_crit else 16)
	ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hit_pos, Color(0.92, 0.14, 0.28, 1.0), 14 if destroyed else 7)
	_shake_strength = maxf(_shake_strength, 7.5 if destroyed else 3.5)
	sfx_event.emit("crit" if is_crit else ("shatter" if destroyed else "hit"))

	if is_crit and randf() < current_stats.chain_lightning_chance:
		_trigger_chain_lightning(hit_pos, final_dmg * 0.65)
	if destroyed:
		_handle_enemy_killed(enemy)


func _handle_brick_destroyed(brick: Brick) -> void:
	if not is_instance_valid(brick) or brick.is_queued_for_deletion():
		return
	score += brick.score_value
	score_changed.emit(score)
	if brick.brick_type == Brick.BrickType.EXPLOSIVE:
		_trigger_aoe_nova(brick.position, 26.0 + current_stats.nova_damage, 128.0, Color(1.0, 0.45, 0.14, 1.0))
	elif current_stats.nova_damage > 0.0:
		_trigger_aoe_nova(brick.position, current_stats.nova_damage, 95.0, Color(0.95, 0.20, 0.34, 1.0))
	if brick.guaranteed_drop != null:
		var drop := LootDrop.new()
		drop.position = brick.position
		drop.setup(brick.guaranteed_drop, true)
		drops_container.add_child(drop)
	else:
		_try_spawn_loot(brick.position, brick.brick_type == Brick.BrickType.TREASURE, brick.brick_type == Brick.BrickType.ARMORED)
	brick.queue_free()


func _handle_enemy_killed(enemy: Enemy) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return
	score += enemy.score_value
	score_changed.emit(score)
	var leech: float = current_stats.life_leech_per_kill + current_stats.leech_hp
	if leech > 0.0:
		hero.heal(leech)
		hp_changed.emit(hero.hp, hero.max_hp)
	if enemy.archetype == Enemy.Archetype.CATHEDRAL_BOSS:
		_hitstop_timer = 0.05
		boss_hp_changed.emit(false, 0.0, 1.0, "")
		for _k in 3:
			_try_spawn_loot(enemy.position + Vector2(randf_range(-24.0, 24.0), randf_range(-16.0, 16.0)), true, true)
	else:
		_try_spawn_loot(enemy.position, false, true)
	if randf() < current_stats.echo_orb_chance * 0.65:
		_spawn_echo_orb(enemy.position, Vector2.DOWN.rotated(randf_range(-1.2, 1.2)))
	enemy.queue_free()


func _on_ball_hero_struck(hit_pos: Vector2) -> void:
	ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hit_pos, Color(1.0, 0.82, 0.22, 1.0), 8)
	_shake_strength = maxf(_shake_strength, 3.0)
	sfx_event.emit("hit")
	_paddle_bounce_count += 1
	_deflect_nearby_projectiles()
	if current_stats.leech_hp > 0.0:
		var healed: float = hero.heal(current_stats.leech_hp)
		if healed > 0.5:
			hp_changed.emit(hero.hp, hero.max_hp)
			ArenaVfx.spawn_floating_text(vfx_container, "+%d HP" % int(round(healed)), hero.position + Vector2(0.0, -24.0), Color(0.32, 1.0, 0.58, 1.0), 16)
	var spawn_echo: bool = (current_stats.set_phantom_3 and (_paddle_bounce_count % 4 == 0)) or (randf() < current_stats.echo_orb_chance * 0.45)
	if spawn_echo:
		_spawn_echo_orb(ball.position, ball.velocity.rotated(deg_to_rad(randf_range(-24.0, 24.0))))


func _on_ball_pit_missed() -> void:
	ArenaVfx.spawn_floating_text(vfx_container, "PRZEPUSZCZONA!", Vector2(ball.position.x, WALL_BOTTOM - 28.0), Color(1.0, 0.28, 0.36, 1.0), 21)
	hero.take_damage(10.0 + float(map_num) * 2.0)
	if hero.hp > 0.0:
		ball.dock_to_hero(hero)
		_auto_launch_timer = 0.65
		phase = Phase.READY


func _on_ball_wall_hit(hit_pos: Vector2) -> void:
	ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hit_pos, Color(0.85, 0.18, 0.32, 0.9), 4)


func _on_enemy_shoot(origin: Vector2, dir: Vector2, dmg: float) -> void:
	var proj := EnemyProjectile.new()
	var spd: float = 115.0 if map_num == 1 else clampf(145.0 + float(map_num) * 6.0, 145.0, 220.0)
	proj.setup(origin, dir * spd, dmg)
	projectiles_container.add_child(proj)


func _trigger_chain_lightning(origin: Vector2, dmg: float) -> void:
	var candidates: Array[Node2D] = []
	for child in enemies_container.get_children():
		var e: Enemy = child as Enemy
		if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.hp > 0.0 and e.position.distance_to(origin) <= 220.0:
			candidates.append(e)
	for child in bricks_container.get_children():
		var b: Brick = child as Brick
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b.brick_type != Brick.BrickType.BUMPER and b.hp > 0.0 and b.position.distance_to(origin) <= 220.0:
			candidates.append(b)
	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.position.distance_squared_to(origin) < b.position.distance_squared_to(origin)
	)
	for i in mini(2, candidates.size()):
		var target: Node2D = candidates[i]
		ArenaVfx.spawn_lightning_bolt(vfx_container, get_tree(), origin, target.position)
		if target is Enemy:
			var en: Enemy = target as Enemy
			if en.take_damage(dmg, Vector2.ZERO):
				_handle_enemy_killed(en)
		elif target is Brick:
			var br: Brick = target as Brick
			if br.take_damage(dmg):
				_handle_brick_destroyed(br)


func _trigger_aoe_nova(center: Vector2, dmg: float, radius: float, col: Color) -> void:
	sfx_event.emit("explosion")
	_hitstop_timer = maxf(_hitstop_timer, 0.025)
	_shake_strength = maxf(_shake_strength, 8.0)
	ArenaVfx.spawn_nova_ring(vfx_container, center, radius, col)
	ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), center, col, 16)
	ArenaVfx.spawn_floating_text(vfx_container, "BUM!", center + Vector2(0.0, -14.0), Color(1.0, 0.72, 0.22, 1.0), 24)

	for child in bricks_container.get_children():
		var b: Brick = child as Brick
		if b == null or not is_instance_valid(b) or b.is_queued_for_deletion() or b.brick_type == Brick.BrickType.BUMPER or b.hp <= 0.0:
			continue
		if b.position.distance_to(center) <= radius and b.take_damage(dmg):
			_handle_brick_destroyed(b)

	for child in enemies_container.get_children():
		var e: Enemy = child as Enemy
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.hp <= 0.0:
			continue
		if e.position.distance_to(center) <= radius + e.radius and e.take_damage(dmg, (e.position - center).normalized()):
			_handle_enemy_killed(e)


func _try_spawn_loot(pos: Vector2, guaranteed_magic_or_rare: bool, boosted: bool) -> void:
	if _drops_spawned_this_map >= MAX_DROPS_PER_MAP:
		return
	var mod_loot: float = active_modifier.bonus_loot_chance if active_modifier != null else 0.0
	var drop_chance: float = minf(0.98, current_stats.loot_chance + mod_loot)
	var min_rarity: int = ItemData.Rarity.NORMAL
	if guaranteed_magic_or_rare:
		drop_chance = 1.0
		min_rarity = ItemData.Rarity.MAGIC
	elif boosted:
		drop_chance = minf(0.55, drop_chance + 0.16)
	if randf() <= drop_chance:
		var item: ItemData = LootGenerator.generate_relic(map_num, min_rarity)
		var drop := LootDrop.new()
		drop.position = pos
		drop.setup(item)
		drops_container.add_child(drop)
		_drops_spawned_this_map += 1


func _draw() -> void:
	# Dark Tabletop Dungeon Board outer table surface
	draw_rect(Rect2(0.0, 0.0, ARENA_WIDTH, ARENA_HEIGHT), Color(0.075, 0.065, 0.060, 1.0), true)
	var frame := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	draw_rect(frame, Color(0.114, 0.125, 0.165, 1.0), true)

	# Warm dark slate-parchment tiles (#1D202A / #232734) with soft recessed mortar bevels
	var tile_sz: float = 48.0
	var first_world_row: int = int(floor((WALL_TOP - world_scroll_y) / tile_sz)) - 1
	var last_world_row: int = int(ceil((WALL_BOTTOM - world_scroll_y) / tile_sz)) + 1
	var mortar_col := Color(0.078, 0.082, 0.110, 0.80)
	var bevel_col := Color(0.220, 0.235, 0.290, 0.20)
	var crack_col := Color(0.065, 0.070, 0.095, 0.55)

	for row: int in range(first_world_row, last_world_row + 1):
		var sy: float = float(row) * tile_sz + world_scroll_y
		if sy + tile_sz < WALL_TOP or sy > WALL_BOTTOM:
			continue
		var draw_y: float = maxf(sy, WALL_TOP)
		var draw_h: float = minf(sy + tile_sz, WALL_BOTTOM) - draw_y
		if draw_h <= 0.0:
			continue
		var x_offset: float = 24.0 if (posmod(row, 2) == 1) else 0.0
		var col_idx: int = -1
		var sx: float = WALL_LEFT - x_offset
		while sx < WALL_RIGHT:
			col_idx += 1
			var draw_x: float = maxf(sx, WALL_LEFT)
			var draw_w: float = minf(sx + tile_sz, WALL_RIGHT) - draw_x
			if draw_w > 0.0:
				var h_val: int = posmod(row * 73856093 ^ col_idx * 19349663, 100)
				var t: float = float(h_val) / 99.0
				var tile_col := Color(
					lerpf(0.114, 0.137, t),
					lerpf(0.125, 0.153, t),
					lerpf(0.165, 0.204, t),
					1.0
				)
				draw_rect(Rect2(draw_x, draw_y, draw_w, draw_h), tile_col, true)
				draw_rect(Rect2(draw_x, draw_y, draw_w, draw_h), mortar_col, false, 1.0)
				if draw_w > 12.0 and draw_h > 12.0:
					draw_line(Vector2(draw_x + 1.5, draw_y + 1.5), Vector2(draw_x + draw_w - 1.5, draw_y + 1.5), bevel_col, 1.0)
				if h_val < 12 and draw_w > 24.0 and draw_h > 24.0:
					var cx: float = draw_x + draw_w * 0.35
					var cy: float = draw_y + draw_h * 0.38
					draw_polyline(PackedVector2Array([
						Vector2(cx, cy),
						Vector2(cx + 6.0, cy + 5.0),
						Vector2(cx + 11.0, cy + 3.0),
					]), crack_col, 1.0, true)
			sx += tile_sz

	# Subtle worn burgundy-and-brass central stone runner path
	var carpet_col := Color(0.196, 0.122, 0.145, 0.88)
	var carpet_inner := Color(0.228, 0.142, 0.168, 0.82)
	var brass_trim := Color(0.706, 0.549, 0.278, 0.68)
	draw_rect(Rect2(344.0, WALL_TOP, 172.0, WALL_BOTTOM - WALL_TOP), carpet_col, true)
	draw_rect(Rect2(356.0, WALL_TOP, 148.0, WALL_BOTTOM - WALL_TOP), carpet_inner, true)
	draw_line(Vector2(346.0, WALL_TOP), Vector2(346.0, WALL_BOTTOM), brass_trim, 1.8)
	draw_line(Vector2(514.0, WALL_TOP), Vector2(514.0, WALL_BOTTOM), brass_trim, 1.8)
	draw_line(Vector2(352.0, WALL_TOP), Vector2(352.0, WALL_BOTTOM), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.32), 1.0)
	draw_line(Vector2(508.0, WALL_TOP), Vector2(508.0, WALL_BOTTOM), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.32), 1.0)

	# Sculpted dark wood & antique brass border frame along walls
	var wood_dark := Color(0.118, 0.086, 0.070, 1.0)
	var wood_mid := Color(0.180, 0.132, 0.104, 0.96)
	draw_rect(Rect2(0.0, WALL_TOP, WALL_LEFT, WALL_BOTTOM - WALL_TOP), wood_dark, true)
	draw_rect(Rect2(WALL_RIGHT, WALL_TOP, ARENA_WIDTH - WALL_RIGHT, WALL_BOTTOM - WALL_TOP), wood_dark, true)
	draw_rect(Rect2(WALL_LEFT - 6.0, WALL_TOP, 6.0, WALL_BOTTOM - WALL_TOP), wood_mid, true)
	draw_rect(Rect2(WALL_RIGHT, WALL_TOP, 6.0, WALL_BOTTOM - WALL_TOP), wood_mid, true)
	draw_line(Vector2(WALL_LEFT - 1.0, WALL_TOP), Vector2(WALL_LEFT - 1.0, WALL_BOTTOM), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.55), 1.2)
	draw_line(Vector2(WALL_RIGHT + 1.0, WALL_TOP), Vector2(WALL_RIGHT + 1.0, WALL_BOTTOM), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.55), 1.2)

	# Scrolling stone & brass buttress pillars every 192 px
	var pillar_step: float = 192.0
	var p_start: int = int(floor((WALL_TOP - world_scroll_y) / pillar_step)) - 1
	var p_end: int = int(ceil((WALL_BOTTOM - world_scroll_y) / pillar_step)) + 1
	for p_idx: int in range(p_start, p_end + 1):
		var py: float = float(p_idx) * pillar_step + world_scroll_y
		if py < WALL_TOP - 24.0 or py > WALL_BOTTOM + 24.0:
			continue
		var draw_py: float = clampf(py - 16.0, WALL_TOP, WALL_BOTTOM)
		var draw_ph: float = clampf(py + 16.0, WALL_TOP, WALL_BOTTOM) - draw_py
		if draw_ph > 2.0:
			draw_rect(Rect2(0.0, draw_py, WALL_LEFT + 4.0, draw_ph), Color(0.16, 0.14, 0.13, 1.0), true)
			draw_rect(Rect2(WALL_RIGHT - 4.0, draw_py, ARENA_WIDTH - WALL_RIGHT + 4.0, draw_ph), Color(0.16, 0.14, 0.13, 1.0), true)
			draw_rect(Rect2(WALL_LEFT - 3.0, draw_py, 7.0, draw_ph), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.52), false, 1.2)
			draw_rect(Rect2(WALL_RIGHT - 4.0, draw_py, 7.0, draw_ph), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.52), false, 1.2)

	# Warm flickering lantern sconces every 288 px
	var time_s: float = float(Time.get_ticks_msec()) * 0.006
	var sconce_step: float = 288.0
	var s_start: int = int(floor((WALL_TOP - world_scroll_y) / sconce_step)) - 1
	var s_end: int = int(ceil((WALL_BOTTOM - world_scroll_y) / sconce_step)) + 1
	var torch_amber := Color(1.0, 0.68, 0.34, 1.0)
	for s_idx: int in range(s_start, s_end + 1):
		var sy: float = float(s_idx) * sconce_step + 96.0 + world_scroll_y
		if sy < WALL_TOP + 6.0 or sy > WALL_BOTTOM - 6.0:
			continue
		var flicker: float = 0.88 + 0.12 * sin(time_s + float(s_idx) * 2.1)
		draw_circle(Vector2(WALL_LEFT + 8.0, sy), 84.0 * flicker, Color(torch_amber.r, torch_amber.g, torch_amber.b, 0.075))
		draw_circle(Vector2(WALL_LEFT + 4.0, sy), 34.0 * flicker, Color(torch_amber.r, torch_amber.g, torch_amber.b, 0.13))
		draw_circle(Vector2(WALL_LEFT - 1.0, sy), 4.6 * flicker, torch_amber)
		draw_circle(Vector2(WALL_LEFT - 1.0, sy), 2.1, Color(1.0, 0.94, 0.74, 0.95))
		draw_circle(Vector2(WALL_RIGHT - 8.0, sy), 84.0 * flicker, Color(torch_amber.r, torch_amber.g, torch_amber.b, 0.075))
		draw_circle(Vector2(WALL_RIGHT - 4.0, sy), 34.0 * flicker, Color(torch_amber.r, torch_amber.g, torch_amber.b, 0.13))
		draw_circle(Vector2(WALL_RIGHT + 1.0, sy), 4.6 * flicker, torch_amber)
		draw_circle(Vector2(WALL_RIGHT + 1.0, sy), 2.1, Color(1.0, 0.94, 0.74, 0.95))

	# Clean stone room-divider doorways every ROOM_STEP_Y
	for r_div: int in range(1, total_rooms + 1):
		var div_screen_y: float = (WALL_TOP - float(r_div) * ROOM_STEP_Y + 64.0) + world_scroll_y
		if div_screen_y > WALL_TOP - 22.0 and div_screen_y < WALL_BOTTOM + 22.0:
			var arch_y: float = clampf(div_screen_y, WALL_TOP, WALL_BOTTOM)
			# Left and right stone doorway jambs
			draw_rect(Rect2(WALL_LEFT, arch_y - 12.0, 290.0, 20.0), Color(0.14, 0.15, 0.19, 0.92), true)
			draw_rect(Rect2(WALL_RIGHT - 290.0, arch_y - 12.0, 290.0, 20.0), Color(0.14, 0.15, 0.19, 0.92), true)
			draw_rect(Rect2(WALL_LEFT, arch_y - 12.0, 290.0, 20.0), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.45), false, 1.2)
			draw_rect(Rect2(WALL_RIGHT - 290.0, arch_y - 12.0, 290.0, 20.0), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.45), false, 1.2)
			# Central open doorway threshold
			draw_rect(Rect2(312.0, arch_y - 6.0, 236.0, 10.0), Color(0.20, 0.21, 0.26, 0.65), true)
			draw_line(Vector2(312.0, arch_y - 6.0), Vector2(548.0, arch_y - 6.0), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.65), 1.4)
			draw_line(Vector2(312.0, arch_y + 4.0), Vector2(548.0, arch_y + 4.0), Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.65), 1.4)

	draw_rect(frame, Color(brass_trim.r, brass_trim.g, brass_trim.b, 0.65), false, 1.6)
