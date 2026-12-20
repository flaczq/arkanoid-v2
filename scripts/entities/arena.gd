class_name Arena
extends Node2D

signal score_changed(score: int)
signal hp_changed(hp: float, max_hp: float)
signal shield_changed(shield_hp: int)
signal map_changed(map_num: int)
signal targets_changed(remaining: int)
signal phase_changed(phase_label: String, is_combat: bool)
signal boss_hp_changed(active: bool, cur_hp: float, max_hp: float, boss_name: String)
signal loot_collected(item: ItemData)
signal map_cleared(map_num: int, healed: int, earned_shards: int)
signal game_over(final_score: int, final_map: int)
signal sfx_event(sfx_name: String)
signal shards_earned(amount: int)

enum Phase { AIMING, SALVO, ENEMY_TURN, INTERMISSION, GAME_OVER }

const BALL_SCRIPT := preload("res://scripts/entities/ball.gd")

const ARENA_WIDTH: float = 860.0
const ARENA_HEIGHT: float = 720.0
const WALL_LEFT: float = 36.0
const WALL_RIGHT: float = 824.0
const WALL_TOP: float = 72.0
const WALL_BOTTOM: float = 684.0

const SALVO_INTERVAL: float = 0.22
const SALVO_FAST_MULT: float = 2.4
const ENEMY_TURN_TELEGRAPH: float = 0.85
const ENEMY_PROJ_SPEED: float = 225.0
const AIM_BALL_RADIUS: float = 11.0

const OUTLINE_INK := Color(0.173, 0.118, 0.086, 1.0)
const TEXT_DARK := Color(0.173, 0.118, 0.086, 1.0)
const MEADOW_GRASS := Color(0.51, 0.78, 0.36, 1.0)
const MEADOW_BORDER := Color(0.36, 0.62, 0.25, 1.0)
const DIRT_PATH := Color(0.847, 0.737, 0.541, 1.0)
const BORDER_WARM := Color(0.557, 0.427, 0.298, 1.0)
const SUNNY_GOLD := Color(0.922, 0.643, 0.125, 1.0)
const BERRY_RED := Color(0.859, 0.267, 0.275, 1.0)
const SKY_BLUE := Color(0.247, 0.588, 0.871, 1.0)
const LEAF_GREEN := Color(0.239, 0.659, 0.357, 1.0)


class AimOverlay extends Node2D:
	var owner_arena: Arena = null

	func _draw() -> void:
		if owner_arena != null:
			owner_arena._draw_aim_overlay(self)


@onready var arena_bg: TextureRect = $ArenaBg
@onready var floor_sprite: Sprite2D = get_node_or_null("FloorSprite") as Sprite2D
@onready var playfield_layer: Node2D = $PlayfieldLayer
@onready var bricks_container: Node2D = $PlayfieldLayer/BricksContainer
@onready var enemies_container: Node2D = $PlayfieldLayer/EnemiesContainer
@onready var projectiles_container: Node2D = $PlayfieldLayer/ProjectilesContainer
@onready var drops_container: Node2D = $PlayfieldLayer/DropsContainer
@onready var vfx_container: Node2D = $PlayfieldLayer/VfxContainer
@onready var hero: Hero = $PlayfieldLayer/Hero
@onready var balls_container: Node2D = get_node_or_null("PlayfieldLayer/BallsContainer") as Node2D

var inventory_system: InventorySystem = null
var current_stats: HeroStats = HeroStats.new()
var active_modifier: MapModifier = null
var phase: Phase = Phase.AIMING
var score: int = 0
var map_num: int = 1
var is_paused: bool = false
var sim_speed: float = 1.0
var active_style_id: String = "v5_paper"

var _aim_dir: Vector2 = Vector2(0.25, -1.0).normalized()
var _mouse_arena_pos: Vector2 = Vector2(ARENA_WIDTH * 0.5, WALL_BOTTOM - 180.0)
var _mouse_dodge_held: bool = false
var _aim_overlay: AimOverlay = null
var _salvo_queue: Array[Dictionary] = []
var _salvo_timer: float = 0.0
var _salvo_fast: bool = false
var _salvo_launch_dir: Vector2 = Vector2.UP
var _salvo_drops_spawned: int = 0

var trees_container: Node2D = null

var _enemy_turn_timer: float = 0.0
var _enemy_turn_telegraphed: bool = false

var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _room_frame_sprite: Sprite2D = null

var _cached_ball_tex: Texture2D = null
var _cached_ball_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR


func _ready() -> void:
	if balls_container == null and playfield_layer != null:
		balls_container = Node2D.new()
		balls_container.name = "BallsContainer"
		playfield_layer.add_child(balls_container)
	if trees_container == null and playfield_layer != null:
		trees_container = playfield_layer.get_node_or_null("TreesContainer") as Node2D
		if trees_container == null:
			trees_container = Node2D.new()
			trees_container.name = "TreesContainer"
			playfield_layer.add_child(trees_container)

	_setup_bounds()
	_setup_floor_sprite()
	_setup_aim_overlay()

	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	hero.aegis_blocked.connect(_on_hero_aegis_blocked)

	apply_art_style()
	start_new_run()


func _setup_bounds() -> void:
	if hero != null:
		hero.bounds_left = WALL_LEFT
		hero.bounds_right = WALL_RIGHT
		hero.bounds_top = WALL_TOP
		hero.bounds_bottom = WALL_BOTTOM


func _setup_aim_overlay() -> void:
	if _aim_overlay != null:
		return
	_aim_overlay = AimOverlay.new()
	_aim_overlay.name = "AimOverlay"
	_aim_overlay.z_index = 20
	_aim_overlay.owner_arena = self
	if playfield_layer != null:
		playfield_layer.add_child(_aim_overlay)
	else:
		add_child(_aim_overlay)


func _setup_floor_sprite() -> void:
	if floor_sprite == null:
		floor_sprite = Sprite2D.new()
		floor_sprite.name = "FloorSprite"
		floor_sprite.z_index = -5
		floor_sprite.centered = false
		add_child(floor_sprite)

	floor_sprite.light_mask = 1
	floor_sprite.z_index = 0
	floor_sprite.position = Vector2(WALL_LEFT, WALL_TOP)
	floor_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if playfield_layer != null:
		playfield_layer.z_index = 2

	var play_w: int = int(WALL_RIGHT - WALL_LEFT)
	var play_h: int = int(WALL_BOTTOM - WALL_TOP)

	var diffuse_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var checker: bool = ((x >> 4) + (y >> 4)) % 2 == 0
			var base_col: Color = MEADOW_GRASS if checker else MEADOW_GRASS.lerp(DIRT_PATH, 0.14)
			var grain: float = float((x * 37 + y * 17) % 11) * 0.004
			diffuse_img.set_pixel(x, y, base_col.lightened(grain))
	var diffuse_tex := ImageTexture.create_from_image(diffuse_img)

	floor_sprite.texture = diffuse_tex
	floor_sprite.scale = Vector2(float(play_w) / 64.0, float(play_h) / 64.0)


func set_inventory_system(p_inv: InventorySystem) -> void:
	inventory_system = p_inv
	if inventory_system != null and not inventory_system.inventory_changed.is_connected(_on_inventory_changed):
		inventory_system.inventory_changed.connect(_on_inventory_changed)
	if phase == Phase.AIMING:
		_rebuild_salvo_queue()


func _on_inventory_changed() -> void:
	if phase == Phase.AIMING:
		_rebuild_salvo_queue()


func set_paused(p: bool) -> void:
	is_paused = p


func set_sim_speed(spd: float) -> void:
	sim_speed = clampf(spd, 0.5, 4.0)


func set_mouse_dodge_held(held: bool) -> void:
	_mouse_dodge_held = held


func set_mouse_hover(pos: Vector2) -> void:
	_mouse_arena_pos = pos
	if hero == null or phase != Phase.AIMING:
		return
	_update_aim_from_point(pos)


func _update_aim_from_point(pos: Vector2) -> void:
	if hero == null:
		return
	var origin: Vector2 = _get_launch_origin()
	var raw: Vector2 = pos - origin
	if raw.length_squared() < 4.0:
		return
	var ang: float
	if raw.y > -10.0:
		ang = deg_to_rad(-165.0) if raw.x < 0.0 else deg_to_rad(-15.0)
	else:
		ang = clampf(raw.angle(), deg_to_rad(-165.0), deg_to_rad(-15.0))
	_aim_dir = Vector2.from_angle(ang).normalized()
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()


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
	if phase == Phase.AIMING:
		_rebuild_salvo_queue()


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
	_salvo_queue.clear()
	_salvo_timer = 0.0
	_salvo_fast = false
	_enemy_turn_timer = 0.0
	_enemy_turn_telegraphed = false
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	_clear_all_entities()
	if playfield_layer != null:
		playfield_layer.position = Vector2.ZERO
		playfield_layer.modulate.a = 1.0

	hero.position = Vector2((WALL_LEFT + WALL_RIGHT) * 0.5, WALL_BOTTOM - 46.0)
	if override_hp >= 0.0:
		hero.reset_full(current_stats)
		if override_hp > 0.0:
			hero.hp = clampf(override_hp, 1.0, hero.max_hp)
	else:
		hero.apply_stats(current_stats)

	if hero.has_method("clear_shield"):
		hero.call("clear_shield")
	shield_changed.emit(0)
	hp_changed.emit(hero.hp, hero.max_hp)
	map_changed.emit(map_num)


func _build_current_map() -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var built: Dictionary = MapBuilder.build_arkanoid_map(map_num, play_bounds, active_modifier)

	var bricks: Array = built.get("bricks", [])
	for b_var in bricks:
		var brick: Brick = b_var as Brick
		if brick != null:
			bricks_container.add_child(brick)

	var has_boss: bool = false
	var enemies: Array = built.get("enemies", [])
	for e_var in enemies:
		var enemy: Enemy = e_var as Enemy
		if enemy == null:
			continue
		enemy.shoot_requested.connect(_on_enemy_shoot_requested)
		if enemy.archetype == Enemy.Archetype.BOAR_BOSS:
			has_boss = true
			enemy.boss_hp_changed.connect(func(cur: float, mx: float) -> void:
				boss_hp_changed.emit(cur > 0.0, cur, mx, enemy.display_name)
			)
			boss_hp_changed.emit(true, enemy.hp, enemy.max_hp, enemy.display_name)
		enemies_container.add_child(enemy)

	if not has_boss:
		boss_hp_changed.emit(false, 0.0, 1.0, "")

	var trees: Array = built.get("trees", [])
	for t_var in trees:
		var tree_node: Node2D = t_var as Node2D
		if tree_node != null and trees_container != null:
			trees_container.add_child(tree_node)

	_setup_bounds()
	hero.position = Vector2((WALL_LEFT + WALL_RIGHT) * 0.5, WALL_BOTTOM - 46.0)
	targets_changed.emit(_count_remaining_targets())
	apply_style_pack(active_style_id)
	_update_enemy_shadows(1.0)
	_enter_aiming()
	if vfx_container != null:
		ArenaVfx.spawn_floating_text(vfx_container, MapBuilder.get_room_title(map_num), Vector2(ARENA_WIDTH * 0.5, WALL_TOP + 46.0), Color(1.0, 0.94, 0.72, 1.0), 18)
	queue_redraw()


func _clear_all_entities() -> void:
	var containers: Array[Node] = [
		bricks_container,
		enemies_container,
		trees_container,
		projectiles_container,
		drops_container,
		vfx_container,
		balls_container
	]
	for container: Node in containers:
		if container == null:
			continue
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func handle_arena_click(pos: Vector2) -> void:
	if is_paused:
		return
	if phase == Phase.AIMING:
		set_mouse_hover(pos)
		_start_salvo()
	elif phase == Phase.SALVO:
		_salvo_fast = true


func _unhandled_input(event: InputEvent) -> void:
	if is_paused:
		return
	if event.is_action_pressed("launch_ball"):
		if phase == Phase.AIMING:
			_start_salvo()
			get_viewport().set_input_as_handled()
		elif phase == Phase.SALVO:
			_salvo_fast = true
			get_viewport().set_input_as_handled()


func _enter_aiming() -> void:
	phase = Phase.AIMING
	_salvo_fast = false
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	_rebuild_salvo_queue()
	if _aim_overlay != null:
		_aim_overlay.visible = true
		_aim_overlay.queue_redraw()
	phase_changed.emit("USTAW I CELUJ", false)


func _rebuild_salvo_queue() -> void:
	_salvo_queue.clear()
	if inventory_system != null and inventory_system.has_method("build_salvo_queue"):
		var built: Variant = inventory_system.call("build_salvo_queue")
		if built is Array:
			for entry in built:
				if entry is Dictionary:
					_salvo_queue.append((entry as Dictionary).duplicate())
	if _salvo_queue.is_empty():
		_salvo_queue.append({
			"kind": "normal",
			"damage": maxf(1.0, current_stats.orb_damage),
			"speed": current_stats.orb_speed,
			"color": Color(0.95, 0.96, 0.98, 1.0)
		})
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()


func _start_salvo() -> void:
	if phase != Phase.AIMING:
		return
	if _salvo_queue.is_empty():
		_rebuild_salvo_queue()
	phase = Phase.SALVO
	_salvo_timer = 0.0
	_salvo_fast = false
	_salvo_drops_spawned = 0
	_salvo_launch_dir = _aim_dir
	if inventory_system != null:
		inventory_system.set_turn_lock(true)
	if _aim_overlay != null:
		_aim_overlay.visible = false
	phase_changed.emit("SALWA", true)
	sfx_event.emit("launch")


func _get_launch_origin() -> Vector2:
	if hero == null:
		return Vector2((WALL_LEFT + WALL_RIGHT) * 0.5, WALL_BOTTOM - 70.0)
	return hero.position + Vector2(0.0, -hero.paddle_height * 0.5 - AIM_BALL_RADIUS - 4.0)


func _spawn_salvo_ball(orb_cfg: Dictionary) -> void:
	if balls_container == null:
		return
	var b: Ball = BALL_SCRIPT.new() as Ball
	if b == null:
		return

	balls_container.add_child(b)
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var jitter_dir: Vector2 = _salvo_launch_dir.rotated(randf_range(-0.03, 0.03)).normalized()
	b.configure_salvo(orb_cfg, current_stats, _get_launch_origin(), jitter_dir, play_bounds)
	if _cached_ball_tex != null:
		b.set_prototype_texture(_cached_ball_tex, _cached_ball_filter)

	b.brick_hit.connect(_on_ball_brick_hit.bind(b))
	b.enemy_hit.connect(_on_ball_enemy_hit.bind(b))
	b.wall_hit.connect(_on_ball_wall_hit)

	if hero != null:
		hero.trigger_strike_arc(_salvo_launch_dir)

	var shield_val: int = int(orb_cfg.get("shield_on_fire", 0))
	if shield_val > 0 and hero != null:
		hero.add_shield(shield_val)
		shield_changed.emit(hero.shield_hp)
		ArenaVfx.spawn_floating_text(vfx_container, "+%d TARCZA" % shield_val, hero.position + Vector2(0.0, -34.0), SKY_BLUE, 16)

	var heal_val: float = float(orb_cfg.get("heal_on_fire", 0.0))
	if heal_val > 0.0 and hero != null:
		var healed: float = hero.heal(heal_val)
		hp_changed.emit(hero.hp, hero.max_hp)
		if healed > 0.0:
			ArenaVfx.spawn_floating_text(vfx_container, "+%d HP" % int(round(healed)), hero.position + Vector2(0.0, -48.0), LEAF_GREEN, 16)


func _physics_process(delta: float) -> void:
	if phase == Phase.GAME_OVER or is_paused:
		return

	if phase == Phase.INTERMISSION:
		if hero != null:
			hero.queue_redraw()
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		return

	var sim_dt: float = delta * sim_speed

	var shake := Vector2.ZERO
	if _shake_strength > 0.1:
		shake = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		_shake_strength = lerpf(_shake_strength, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	if playfield_layer != null:
		playfield_layer.position = shake

	match phase:
		Phase.AIMING:
			_step_aiming(sim_dt)
		Phase.SALVO:
			_step_salvo(sim_dt)
		Phase.ENEMY_TURN:
			_step_enemy_turn(sim_dt)


func _step_aiming(sim_dt: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var move_axis: float = Input.get_axis("move_left", "move_right")
	if hero != null:
		hero.step_launcher(sim_dt, _aim_dir, move_axis)
	if absf(move_axis) > 0.01:
		_update_aim_from_point(_mouse_arena_pos)
	_update_enemy_shadows(sim_dt)
	_step_drops(sim_dt, play_bounds)
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()


func _step_salvo(sim_dt: float) -> void:
	var step_dt: float = sim_dt * (SALVO_FAST_MULT if _salvo_fast else 1.0)
	var move_axis: float = Input.get_axis("move_left", "move_right")
	var target_x: float = _mouse_arena_pos.x if _mouse_dodge_held else NAN
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var bricks: Array = _get_bricks()
	var enemies: Array = _get_enemies()
	var trees: Array = _get_trees()

	if hero != null:
		hero.step_launcher(sim_dt, _aim_dir, move_axis, target_x)

	for e_var in enemies:
		var en: Enemy = e_var as Enemy
		if en != null and is_instance_valid(en) and not en.is_queued_for_deletion() and en.hp > 0.0:
			en.step_idle_salvo(step_dt, hero.position, play_bounds)

	_update_enemy_shadows(sim_dt)

	_salvo_timer -= step_dt
	while not _salvo_queue.is_empty() and _salvo_timer <= 0.0:
		_salvo_timer += SALVO_INTERVAL
		var orb_cfg: Dictionary = _salvo_queue.pop_front()
		_spawn_salvo_ball(orb_cfg)

	var active_balls: int = 0
	for b_var in _get_balls():
		var b: Ball = b_var as Ball
		if b == null or not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		b.step_physics(step_dt, hero, bricks, enemies, trees)
		if b.is_expired:
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), b.position, b.core_color, 5)
			b.queue_free()
		else:
			active_balls += 1

	_step_drops(sim_dt, play_bounds)

	var remaining: int = _count_remaining_targets()
	targets_changed.emit(remaining)
	if remaining == 0:
		_enter_intermission()
		return

	if _salvo_queue.is_empty() and active_balls == 0:
		_enter_enemy_turn()


func _enter_enemy_turn() -> void:
	var living_enemies: Array[Enemy] = []
	for e_var in _get_enemies():
		var enemy: Enemy = e_var as Enemy
		if enemy != null and is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.hp > 0.0:
			living_enemies.append(enemy)

	if living_enemies.is_empty():
		if hero != null and hero.has_method("clear_shield"):
			hero.call("clear_shield")
		shield_changed.emit(0)
		_enter_aiming()
		return

	phase = Phase.ENEMY_TURN
	_enemy_turn_telegraphed = false
	_enemy_turn_timer = ENEMY_TURN_TELEGRAPH
	phase_changed.emit("UNIKAJ! (A/D)", true)

	for enemy in living_enemies:
		if enemy.has_method("begin_turn_telegraph"):
			enemy.call("begin_turn_telegraph", ENEMY_TURN_TELEGRAPH, hero.position)


func _step_enemy_turn(sim_dt: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var move_axis: float = Input.get_axis("move_left", "move_right")
	var target_x: float = _mouse_arena_pos.x if _mouse_dodge_held else NAN
	if hero != null:
		hero.step_launcher(sim_dt, _aim_dir, move_axis, target_x)

	if not _enemy_turn_telegraphed:
		for e_var in _get_enemies():
			var enemy: Enemy = e_var as Enemy
			if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0:
				continue
			if enemy.has_method("step_telegraph"):
				enemy.call("step_telegraph", sim_dt)
		_enemy_turn_timer -= sim_dt
		if _enemy_turn_timer <= 0.0:
			_enemy_turn_telegraphed = true
			for e_var in _get_enemies():
				var enemy: Enemy = e_var as Enemy
				if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0:
					continue
				if enemy.has_method("fire_turn_attack"):
					enemy.call("fire_turn_attack", hero.position)
				else:
					var dir: Vector2 = (hero.position - enemy.position).normalized()
					_on_enemy_shoot_requested(enemy.position, dir, enemy.projectile_damage)

	_update_enemy_shadows(sim_dt)
	_step_projectiles(sim_dt, play_bounds)
	_step_drops(sim_dt, play_bounds)

	if phase != Phase.ENEMY_TURN:
		return

	if _enemy_turn_telegraphed and _count_active_projectiles() == 0:
		if hero.has_method("clear_shield"):
			hero.call("clear_shield")
		shield_changed.emit(0)
		_enter_aiming()


func _step_projectiles(sim_dt: float, play_bounds: Rect2) -> void:
	var paddle_rect: Rect2 = hero.get_paddle_rect()
	for p_var in _get_projectiles():
		var proj: EnemyProjectile = p_var as EnemyProjectile
		if proj == null or not is_instance_valid(proj) or proj.is_queued_for_deletion():
			continue
		if not proj.step_projectile(sim_dt, play_bounds):
			proj.queue_free()
			continue
		if _circle_intersects_rect(proj.position, proj.radius, paddle_rect):
			hero.take_damage(proj.damage)
			var s_hp: int = int(hero.get("shield_hp")) if hero.get("shield_hp") != null else 0
			shield_changed.emit(s_hp)
			proj.queue_free()


func _step_drops(sim_dt: float, play_bounds: Rect2) -> void:
	var paddle_rect: Rect2 = hero.get_paddle_rect().grow(8.0)
	for d_var in _get_drops():
		var drop: LootDrop = d_var as LootDrop
		if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
			continue
		if not drop.step_drop(sim_dt, play_bounds):
			drop.queue_free()
			continue
		if drop.get_rect().intersects(paddle_rect):
			_collect_drop(drop)


func _on_enemy_shoot_requested(origin: Vector2, dir: Vector2, dmg: float) -> void:
	if (phase != Phase.ENEMY_TURN and phase != Phase.SALVO) or projectiles_container == null:
		return
	var proj := EnemyProjectile.new()
	proj.setup(origin, dir.normalized() * ENEMY_PROJ_SPEED, dmg)
	proj.light_mask = 4
	projectiles_container.add_child(proj)


func _on_ball_brick_hit(brick: Brick, hit_pos: Vector2, dmg: float, is_crit: bool, source_ball: Node2D = null) -> void:
	if brick != null and is_instance_valid(brick) and not brick.is_queued_for_deletion() and brick.hp > 0.0:
		var killed: bool = brick.take_damage(dmg)
		ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), hit_pos, SUNNY_GOLD if is_crit else Color.WHITE, 6)
		if killed:
			score += brick.score_value
			score_changed.emit(score)
			sfx_event.emit("brick_break")
			if brick.brick_type == Brick.BrickType.EXPLOSIVE:
				_trigger_explosive_brick(brick.position)
			_maybe_spawn_brick_drop(brick)
			brick.queue_free()
		else:
			sfx_event.emit("hit")

	var ball_src: Ball = source_ball as Ball
	var splash_r: float = ball_src.splash_radius if ball_src != null else 0.0
	if splash_r > 0.0:
		_apply_ember_splash(hit_pos, splash_r, maxf(1.0, dmg * 0.5), brick)


func _on_ball_enemy_hit(enemy: Enemy, hit_pos: Vector2, dmg: float, is_crit: bool, source_ball: Node2D = null) -> void:
	if enemy != null and is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.hp > 0.0:
		var knock_dir: Vector2 = (enemy.position - hit_pos).normalized() if (enemy.position - hit_pos).length_squared() > 0.01 else Vector2.UP
		var killed: bool = enemy.take_damage(dmg, knock_dir)
		ArenaVfx.spawn_floating_text(vfx_container, "%d%s" % [int(round(dmg)), "!" if is_crit else ""], hit_pos + Vector2(0.0, -18.0), SUNNY_GOLD if is_crit else Color.WHITE, 18)
		if enemy.archetype == Enemy.Archetype.BOAR_BOSS:
			boss_hp_changed.emit(not killed, maxf(0.0, enemy.hp), enemy.max_hp, enemy.display_name)
		if killed:
			score += enemy.score_value
			score_changed.emit(score)
			sfx_event.emit("enemy_die")
			_spawn_enemy_drop(enemy.position, enemy.archetype == Enemy.Archetype.BOAR_BOSS)
			enemy.queue_free()
		else:
			sfx_event.emit("hit")

	var ball_src: Ball = source_ball as Ball
	var splash_r: float = ball_src.splash_radius if ball_src != null else 0.0
	if splash_r > 0.0:
		_apply_ember_splash(hit_pos, splash_r, maxf(1.0, dmg * 0.5), enemy)


func _apply_ember_splash(center: Vector2, splash_r: float, splash_dmg: float, skip_node: Node = null) -> void:
	ArenaVfx.spawn_nova_ring(vfx_container, center, splash_r, Color(1.0, 0.48, 0.16, 1.0))
	for b_var in _get_bricks():
		var other: Brick = b_var as Brick
		if other == null or other == skip_node or not is_instance_valid(other) or other.is_queued_for_deletion() or other.hp <= 0.0:
			continue
		if other.brick_type == Brick.BrickType.BUMPER:
			continue
		if other.position.distance_to(center) <= splash_r:
			if other.take_damage(splash_dmg):
				score += other.score_value
				score_changed.emit(score)
				if other.brick_type == Brick.BrickType.EXPLOSIVE:
					_trigger_explosive_brick(other.position)
				_maybe_spawn_brick_drop(other)
				other.queue_free()
	for e_var in _get_enemies():
		var en: Enemy = e_var as Enemy
		if en == null or en == skip_node or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
			continue
		if en.position.distance_to(center) <= splash_r + en.radius * 0.5:
			var k_dir: Vector2 = (en.position - center).normalized() if (en.position - center).length_squared() > 0.01 else Vector2.UP
			var en_killed: bool = en.take_damage(splash_dmg, k_dir)
			if en.archetype == Enemy.Archetype.BOAR_BOSS:
				boss_hp_changed.emit(not en_killed, maxf(0.0, en.hp), en.max_hp, en.display_name)
			if en_killed:
				score += en.score_value
				score_changed.emit(score)
				_spawn_enemy_drop(en.position, en.archetype == Enemy.Archetype.BOAR_BOSS)
				en.queue_free()


func _on_ball_wall_hit(_hit_pos: Vector2) -> void:
	sfx_event.emit("wall")


func _trigger_explosive_brick(center: Vector2) -> void:
	ArenaVfx.spawn_nova_ring(vfx_container, center, 110.0, BERRY_RED)
	for b_var in _get_bricks():
		var other: Brick = b_var as Brick
		if other == null or not is_instance_valid(other) or other.is_queued_for_deletion() or other.hp <= 0.0:
			continue
		if other.position.distance_to(center) <= 115.0:
			if other.take_damage(2.0):
				score += other.score_value
				score_changed.emit(score)
				_maybe_spawn_brick_drop(other)
				other.queue_free()
	for e_var in _get_enemies():
		var en: Enemy = e_var as Enemy
		if en == null or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
			continue
		if en.position.distance_to(center) <= 120.0:
			if en.take_damage(2.0, (en.position - center).normalized()):
				score += en.score_value
				score_changed.emit(score)
				_spawn_enemy_drop(en.position, en.archetype == Enemy.Archetype.BOAR_BOSS)
				en.queue_free()


func _maybe_spawn_brick_drop(brick: Brick) -> void:
	if drops_container == null:
		return
	var item: ItemData = brick.guaranteed_drop
	if item == null:
		if _salvo_drops_spawned < 1 and randf() < 0.06:
			item = LootGenerator.generate_item(map_num)
			if item != null:
				_salvo_drops_spawned += 1
	if item != null:
		var drop := LootDrop.new()
		drop.position = brick.position
		drop.setup(item, false)
		drops_container.add_child(drop)


func _spawn_enemy_drop(pos: Vector2, is_boss: bool = false) -> void:
	if drops_container == null:
		return
	if not is_boss and (_salvo_drops_spawned >= 2 or randf() >= 0.35):
		return
	var item: ItemData = LootGenerator.generate_item(map_num)
	if item != null:
		if not is_boss:
			_salvo_drops_spawned += 1
		var drop := LootDrop.new()
		drop.position = pos
		drop.setup(item, false)
		drops_container.add_child(drop)


func _collect_drop(drop: LootDrop) -> void:
	if drop == null or not is_instance_valid(drop) or drop.is_queued_for_deletion():
		return
	var picked: ItemData = drop.item
	var d_pos: Vector2 = drop.position
	drop.queue_free()
	if picked != null:
		loot_collected.emit(picked)
		sfx_event.emit("loot")
		ArenaVfx.spawn_floating_text(vfx_container, "+%s!" % picked.display_name, d_pos + Vector2(0.0, -24.0), picked.get_rarity_color(), 20)


func _enter_intermission() -> void:
	phase = Phase.INTERMISSION
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	if _aim_overlay != null:
		_aim_overlay.visible = false
	boss_hp_changed.emit(false, 0.0, 1.0, "")

	for d_var in _get_drops():
		var drop: LootDrop = d_var as LootDrop
		if drop != null and is_instance_valid(drop) and not drop.is_queued_for_deletion():
			_collect_drop(drop)

	for container: Node in [balls_container, projectiles_container, enemies_container, bricks_container, drops_container]:
		if container == null:
			continue
		for child in container.get_children():
			child.queue_free()

	if hero != null and hero.has_method("clear_shield"):
		hero.call("clear_shield")
	shield_changed.emit(0)

	var healed: int = int(round(hero.heal(current_stats.map_heal)))
	hp_changed.emit(hero.hp, hero.max_hp)
	score += 400 * map_num
	score_changed.emit(score)
	var earned_shards: int = 10 + map_num * 2 + (active_modifier.bonus_shards if active_modifier != null else 0)
	shards_earned.emit(earned_shards)
	sfx_event.emit("victory")
	phase_changed.emit("WYBIERZ DRZWI", false)
	map_cleared.emit(map_num, healed, earned_shards)


func _on_hero_damaged(actual_dmg: int, current_hp: float, p_max_hp: float) -> void:
	hp_changed.emit(current_hp, p_max_hp)
	var s_hp: int = int(hero.get("shield_hp")) if hero.get("shield_hp") != null else 0
	shield_changed.emit(s_hp)
	_shake_strength = 9.0
	sfx_event.emit("hurt")
	ArenaVfx.spawn_floating_text(vfx_container, "-%d HP" % actual_dmg, hero.position + Vector2(0.0, -30.0), BERRY_RED, 22)


func _on_hero_aegis_blocked() -> void:
	sfx_event.emit("parry")
	ArenaVfx.spawn_nova_ring(vfx_container, hero.position, 64.0, SUNNY_GOLD)
	ArenaVfx.spawn_floating_text(vfx_container, "ZABLOKOWANO!", hero.position + Vector2(0.0, -32.0), SUNNY_GOLD, 20)


func _on_hero_died() -> void:
	phase = Phase.GAME_OVER
	if inventory_system != null:
		inventory_system.set_turn_lock(false)
	if _aim_overlay != null:
		_aim_overlay.visible = false
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	phase_changed.emit("KONIEC GRY", false)
	game_over.emit(score, map_num)


func apply_style_pack(style_id: String) -> void:
	active_style_id = style_id

	var manifest_path: String = "res://assets/prototypes/%s/manifest.json" % style_id
	if not FileAccess.file_exists(manifest_path):
		return

	var json_text: String = FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(json_text)
	if parsed == null:
		return

	var role_entries: Dictionary = _extract_latest_role_entries(parsed)

	# Room frame overlay
	if role_entries.has("room_frame"):
		var rf_entry: Dictionary = role_entries["room_frame"]
		var rf_tex: Texture2D = _load_entry_texture(rf_entry)
		if rf_tex != null:
			if _room_frame_sprite == null:
				_room_frame_sprite = get_node_or_null("RoomFrameSprite") as Sprite2D
			if _room_frame_sprite == null:
				_room_frame_sprite = Sprite2D.new()
				_room_frame_sprite.name = "RoomFrameSprite"
				_room_frame_sprite.centered = false
				_room_frame_sprite.position = Vector2.ZERO
				_room_frame_sprite.z_index = 10
				add_child(_room_frame_sprite)
			_room_frame_sprite.texture = rf_tex
			_room_frame_sprite.texture_filter = _get_entry_filter_mode(style_id, rf_entry)
			var rf_sz: Vector2 = rf_tex.get_size()
			if rf_sz.x > 0.0 and rf_sz.y > 0.0:
				_room_frame_sprite.scale = Vector2(ARENA_WIDTH / rf_sz.x, ARENA_HEIGHT / rf_sz.y)
			_room_frame_sprite.visible = true
		elif _room_frame_sprite != null:
			_room_frame_sprite.visible = false
	elif _room_frame_sprite != null:
		_room_frame_sprite.visible = false

	# Arena floor
	if role_entries.has("bg_floor"):
		var bg_entry: Dictionary = role_entries["bg_floor"]
		var bg_tex: Texture2D = _load_entry_texture(bg_entry)
		if bg_tex != null and floor_sprite != null:
			floor_sprite.texture = bg_tex
			floor_sprite.texture_filter = _get_entry_filter_mode(style_id, bg_entry)
			floor_sprite.position = Vector2(WALL_LEFT, WALL_TOP)
			var bg_sz: Vector2 = bg_tex.get_size()
			if bg_sz.x > 0.0 and bg_sz.y > 0.0:
				floor_sprite.scale = Vector2((WALL_RIGHT - WALL_LEFT) / bg_sz.x, (WALL_BOTTOM - WALL_TOP) / bg_sz.y)
		else:
			_setup_floor_sprite()
	else:
		_setup_floor_sprite()

	# Paddle (Hero)
	if hero != null:
		if role_entries.has("paddle"):
			var p_entry: Dictionary = role_entries["paddle"]
			var p_tex: Texture2D = _load_entry_texture(p_entry)
			var p_filter: CanvasItem.TextureFilter = _get_entry_filter_mode(style_id, p_entry)
			_apply_entry_to_node(hero, p_tex, Vector2(hero.paddle_width, hero.paddle_height), p_filter)
		else:
			hero.set_prototype_texture(null)

	# Ball cache & active balls
	if role_entries.has("ball"):
		var b_entry: Dictionary = role_entries["ball"]
		_cached_ball_tex = _load_entry_texture(b_entry)
		_cached_ball_filter = _get_entry_filter_mode(style_id, b_entry)
	else:
		_cached_ball_tex = null
		_cached_ball_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	for b_var in _get_balls():
		var b: Node2D = b_var as Node2D
		if b != null and b.has_method("set_prototype_texture"):
			b.call("set_prototype_texture", _cached_ball_tex, _cached_ball_filter)

	# Bricks
	for br_var in _get_bricks():
		var brick: Brick = br_var as Brick
		if brick == null or brick.brick_type == Brick.BrickType.BUMPER:
			continue
		var desired_role: String = "brick_normal"
		match brick.brick_type:
			Brick.BrickType.EXPLOSIVE:
				desired_role = "brick_explosive"
			Brick.BrickType.TREASURE:
				desired_role = "brick_treasure"
			Brick.BrickType.ARMORED:
				desired_role = "brick_special"
			_:
				desired_role = "brick_normal"
		var b_role: String = desired_role
		var is_dedicated_role: bool = desired_role != "brick_normal" and role_entries.has(desired_role)
		if not role_entries.has(b_role) and b_role != "brick_normal" and role_entries.has("brick_normal"):
			b_role = "brick_normal"
			is_dedicated_role = false
		if role_entries.has(b_role):
			var br_entry: Dictionary = role_entries[b_role]
			var br_tex: Texture2D = _load_entry_texture(br_entry)
			var br_filter: CanvasItem.TextureFilter = _get_entry_filter_mode(style_id, br_entry)
			brick.set_prototype_texture(br_tex, br_filter, is_dedicated_role and br_tex != null)
		else:
			brick.set_prototype_texture(null, CanvasItem.TEXTURE_FILTER_PARENT_NODE, false)

	# Enemies
	for e_var in _get_enemies():
		var enemy: Enemy = e_var as Enemy
		if enemy == null:
			continue
		var role: String = "enemy_basic"
		if enemy.archetype == Enemy.Archetype.BOAR_BOSS:
			role = "enemy_heavy"
		elif enemy.archetype == Enemy.Archetype.BADGER:
			role = "enemy_ranged"
		if not role_entries.has(role) and role_entries.has("enemy_basic"):
			role = "enemy_basic"
		if role_entries.has(role):
			var e_entry: Dictionary = role_entries[role]
			var e_tex: Texture2D = _load_entry_texture(e_entry)
			var e_filter: CanvasItem.TextureFilter = _get_entry_filter_mode(style_id, e_entry)
			var d: float = enemy.radius * 2.2
			_apply_entry_to_node(enemy, e_tex, Vector2(d, d), e_filter)
		else:
			enemy.set_prototype_texture(null)


func _get_entry_filter_mode(style_id: String, entry: Dictionary) -> CanvasItem.TextureFilter:
	if style_id == "v4_pixel" or bool(entry.get("pixel_art", false)):
		return CanvasItem.TEXTURE_FILTER_NEAREST
	return CanvasItem.TEXTURE_FILTER_LINEAR


func _extract_latest_role_entries(parsed: Variant) -> Dictionary:
	const VALID_ROLES := ["paddle", "ball", "brick_normal", "brick_special", "brick_explosive", "brick_treasure", "enemy_basic", "enemy_heavy", "enemy_ranged", "bg_floor", "room_frame"]
	var out: Dictionary = {}
	var candidates: Array = []
	if parsed is Array:
		candidates = parsed
	elif parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("assets") and d["assets"] is Array:
			candidates = d["assets"]
		elif d.has("entries") and d["entries"] is Array:
			candidates = d["entries"]
		elif d.has("items") and d["items"] is Array:
			candidates = d["items"]
		else:
			for role_key in VALID_ROLES:
				if d.has(role_key):
					var val: Variant = d[role_key]
					if val is Array:
						for item in val:
							if item is Dictionary:
								var copy: Dictionary = item.duplicate()
								copy["role"] = role_key
								candidates.append(copy)
					elif val is Dictionary:
						var copy2: Dictionary = val.duplicate()
						copy2["role"] = role_key
						candidates.append(copy2)

	for item_var in candidates:
		if not (item_var is Dictionary):
			continue
		var entry: Dictionary = item_var
		if not bool(entry.get("is_latest", true)):
			continue
		var role: String = str(entry.get("role", ""))
		if role in VALID_ROLES:
			out[role] = entry
	return out


func _resolve_proto_path(raw_path: String) -> String:
	if raw_path.is_empty():
		return ""
	if raw_path.begins_with("res://"):
		return raw_path
	return "res://assets/prototypes/" + raw_path


func _load_entry_texture(entry: Dictionary) -> Texture2D:
	var raw_path: String = str(entry.get("file", entry.get("diffuse", entry.get("diffuse_path", ""))))
	var diff_path: String = _resolve_proto_path(raw_path)
	return _load_proto_texture(diff_path)


func _load_proto_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var global_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(global_path):
		var img: Image = Image.load_from_file(global_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _apply_entry_to_node(node: Node2D, diff_tex: Texture2D, target_size: Vector2, filter_mode: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR) -> void:
	if node.has_method("set_prototype_texture"):
		node.call("set_prototype_texture", diff_tex, null, null, filter_mode)
		return

	if diff_tex == null:
		return
	var spr: Sprite2D = node.get_node_or_null("StyleSprite") as Sprite2D
	if spr == null:
		spr = Sprite2D.new()
		spr.name = "StyleSprite"
		node.add_child(spr)
	spr.texture = diff_tex
	spr.material = null
	spr.light_mask = 1
	spr.texture_filter = filter_mode
	var tex_sz: Vector2 = diff_tex.get_size()
	if tex_sz.x > 0.0 and tex_sz.y > 0.0:
		spr.scale = Vector2(target_size.x / tex_sz.x, target_size.y / tex_sz.y)


func _get_bricks() -> Array:
	return bricks_container.get_children() if bricks_container != null else []


func _get_enemies() -> Array:
	return enemies_container.get_children() if enemies_container != null else []


func _get_projectiles() -> Array:
	return projectiles_container.get_children() if projectiles_container != null else []


func _get_drops() -> Array:
	return drops_container.get_children() if drops_container != null else []


func _get_trees() -> Array:
	return trees_container.get_children() if trees_container != null else []


func _update_enemy_shadows(dt: float) -> void:
	var trees: Array = _get_trees()
	for e_var in _get_enemies():
		var enemy: Enemy = e_var as Enemy
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0:
			continue
		var max_sh: float = 0.0
		for t_var in trees:
			var tree_node: Node = t_var as Node
			if tree_node != null and is_instance_valid(tree_node) and tree_node.has_method("get_shadow_strength_at"):
				var s: float = float(tree_node.call("get_shadow_strength_at", enemy.position))
				if s > max_sh:
					max_sh = s
		if enemy.has_method("set_shadow_target"):
			enemy.call("set_shadow_target", max_sh, dt)


func _get_balls() -> Array:
	return balls_container.get_children() if balls_container != null else []


func _count_active_projectiles() -> int:
	var count: int = 0
	for p_var in _get_projectiles():
		var proj: Node = p_var as Node
		if proj != null and is_instance_valid(proj) and not proj.is_queued_for_deletion():
			count += 1
	return count


func _count_remaining_targets() -> int:
	var total: int = 0
	for b_var in _get_bricks():
		var brick: Brick = b_var as Brick
		if brick != null and is_instance_valid(brick) and not brick.is_queued_for_deletion():
			if brick.brick_type != Brick.BrickType.BUMPER and brick.hp > 0.0:
				total += 1
	for e_var in _get_enemies():
		var enemy: Enemy = e_var as Enemy
		if enemy != null and is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.hp > 0.0:
			total += 1
	return total


func _circle_intersects_rect(center: Vector2, r: float, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(center.x, rect.position.x, rect.end.x),
		clampf(center.y, rect.position.y, rect.end.y)
	)
	return center.distance_squared_to(closest) <= r * r


func _draw_aim_overlay(overlay: CanvasItem) -> void:
	if phase != Phase.AIMING or hero == null:
		return

	var origin: Vector2 = _get_launch_origin()
	var dir: Vector2 = _aim_dir.normalized()
	var points: PackedVector2Array = _compute_aim_ray_points(origin, dir)

	if points.size() >= 2:
		for i in range(points.size() - 1):
			var seg_a: Vector2 = points[i]
			var seg_b: Vector2 = points[i + 1]
			_draw_dashed_segment(overlay, seg_a, seg_b, 10.0, 7.0, Color(0.173, 0.118, 0.086, 0.55), 4.5)
			_draw_dashed_segment(overlay, seg_a, seg_b, 10.0, 7.0, Color(1.0, 0.94, 0.72, 0.92), 2.4)
		if points.size() >= 3:
			var bounce_pt: Vector2 = points[1]
			overlay.draw_circle(bounce_pt, 5.0, OUTLINE_INK)
			overlay.draw_circle(bounce_pt, 3.2, SUNNY_GOLD)

	_draw_salvo_queue_preview(overlay)


func _compute_aim_ray_points(origin: Vector2, dir: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(origin)

	var pos: Vector2 = origin
	var cur_dir: Vector2 = dir
	var bounced: bool = false
	var step_len: float = 6.0
	var max_dist: float = 680.0
	var post_bounce_dist: float = 0.0
	var traveled: float = 0.0

	var bricks: Array = _get_bricks()
	var enemies: Array = _get_enemies()

	while traveled < max_dist and (not bounced or post_bounce_dist < 220.0):
		var next_pos: Vector2 = pos + cur_dir * step_len
		traveled += step_len
		if bounced:
			post_bounce_dist += step_len

		var hit_normal := Vector2.ZERO
		var hit_found: bool = false

		# Wall collision
		if next_pos.x - AIM_BALL_RADIUS <= WALL_LEFT:
			next_pos.x = WALL_LEFT + AIM_BALL_RADIUS
			hit_normal = Vector2.RIGHT
			hit_found = true
		elif next_pos.x + AIM_BALL_RADIUS >= WALL_RIGHT:
			next_pos.x = WALL_RIGHT - AIM_BALL_RADIUS
			hit_normal = Vector2.LEFT
			hit_found = true
		elif next_pos.y - AIM_BALL_RADIUS <= WALL_TOP:
			next_pos.y = WALL_TOP + AIM_BALL_RADIUS
			hit_normal = Vector2.DOWN
			hit_found = true
		elif next_pos.y + AIM_BALL_RADIUS >= WALL_BOTTOM:
			next_pos.y = WALL_BOTTOM - AIM_BALL_RADIUS
			hit_normal = Vector2.UP
			hit_found = true

		# Enemy collision
		if not hit_found:
			for e_var in enemies:
				var enemy: Enemy = e_var as Enemy
				if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0:
					continue
				var hit_r: float = enemy.radius + AIM_BALL_RADIUS
				if next_pos.distance_squared_to(enemy.position) <= hit_r * hit_r:
					var diff: Vector2 = next_pos - enemy.position
					hit_normal = diff.normalized() if diff.length_squared() > 0.01 else -cur_dir
					hit_found = true
					break

		# Brick collision
		if not hit_found:
			for b_var in bricks:
				var brick: Brick = b_var as Brick
				if brick == null or not is_instance_valid(brick) or brick.is_queued_for_deletion() or brick.hp <= 0.0:
					continue
				var b_rect: Rect2 = brick.get_rect()
				if _circle_intersects_rect(next_pos, AIM_BALL_RADIUS, b_rect):
					var closest := Vector2(
						clampf(next_pos.x, b_rect.position.x, b_rect.end.x),
						clampf(next_pos.y, b_rect.position.y, b_rect.end.y)
					)
					var d: Vector2 = next_pos - closest
					if absf(d.x) > absf(d.y):
						hit_normal = Vector2.RIGHT if d.x >= 0.0 else Vector2.LEFT
					else:
						hit_normal = Vector2.DOWN if d.y >= 0.0 else Vector2.UP
					hit_found = true
					break

		pos = next_pos
		if hit_found:
			pts.append(pos)
			if bounced:
				return pts
			bounced = true
			cur_dir = cur_dir.bounce(hit_normal).normalized()
			pos += hit_normal * 2.0

	pts.append(pos)
	return pts


func _draw_dashed_segment(canvas: CanvasItem, from_pt: Vector2, to_pt: Vector2, dash_len: float, gap_len: float, col: Color, width: float) -> void:
	var diff: Vector2 = to_pt - from_pt
	var total: float = diff.length()
	if total < 1.0:
		return
	var dir: Vector2 = diff / total
	var d: float = 0.0
	while d < total:
		var seg_end: float = minf(d + dash_len, total)
		canvas.draw_line(from_pt + dir * d, from_pt + dir * seg_end, col, width, true)
		d += dash_len + gap_len


func _draw_salvo_queue_preview(overlay: CanvasItem) -> void:
	if _salvo_queue.is_empty():
		return
	var max_dots: int = 8
	var shown: int = mini(_salvo_queue.size(), max_dots)
	var extra: int = _salvo_queue.size() - shown
	var spacing: float = 15.0
	var total_w: float = float(maxi(0, shown - 1)) * spacing
	var base_pos: Vector2 = hero.position + Vector2(-total_w * 0.5, -hero.paddle_height * 0.5 - 18.0)

	for i in shown:
		var cfg: Dictionary = _salvo_queue[i]
		var dot_col: Color = _color_for_salvo_entry(cfg)
		var c_pos: Vector2 = base_pos + Vector2(float(i) * spacing, 0.0)
		overlay.draw_circle(c_pos, 6.5, OUTLINE_INK)
		overlay.draw_circle(c_pos, 4.8, dot_col)

	if extra > 0:
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var label_pos: Vector2 = base_pos + Vector2(float(shown) * spacing + 2.0, 5.0)
			overlay.draw_string(font, label_pos, "+%d" % extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.96, 0.85, 1.0))


func _color_for_salvo_entry(cfg: Dictionary) -> Color:
	if cfg.has("color") and cfg["color"] is Color:
		return cfg["color"]
	var kind: String = str(cfg.get("kind", cfg.get("ball_kind", "normal")))
	match kind:
		"ember", "fire":
			return Color(1.0, 0.45, 0.16, 1.0)
		"shield", "guard":
			return SKY_BLUE
		"heal", "herb":
			return LEAF_GREEN
		"pierce", "gold":
			return SUNNY_GOLD
		_:
			return Color(0.95, 0.96, 0.98, 1.0)


func _draw() -> void:
	var has_floor: bool = floor_sprite != null and floor_sprite.visible and floor_sprite.texture != null
	if not has_floor:
		draw_rect(Rect2(0.0, 0.0, ARENA_WIDTH, ARENA_HEIGHT), MEADOW_BORDER, true)
	var frame := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	if not has_floor:
		draw_rect(frame, Color(MEADOW_GRASS.r, MEADOW_GRASS.g, MEADOW_GRASS.b, 0.25), true)

	if _room_frame_sprite == null or not _room_frame_sprite.visible:
		# Clean 4-wall border
		draw_rect(frame, OUTLINE_INK, false, 8.0)
		draw_rect(frame, BORDER_WARM, false, 4.5)
		draw_rect(frame.grow(-2.5), Color(0.82, 0.68, 0.48, 0.70), false, 1.5)
