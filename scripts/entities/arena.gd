class_name Arena
extends Node2D

signal score_changed(score: int)
signal hp_changed(hp: float, max_hp: float)
signal shield_changed(shield_hp: int)
signal loop_changed(loop_num: int)
signal boss_progress_changed(progress: float, spawned: bool, boss_cur_hp: float, boss_max_hp: float)
signal targets_changed(remaining: int)
signal phase_changed(phase_label: String, is_combat: bool)
signal boss_hp_changed(active: bool, cur_hp: float, max_hp: float, boss_name: String)
signal loot_collected(item: ItemData)
signal card_collected(card: TileCardData)
signal board_bonuses_changed(bonuses: Dictionary)
signal auto_pause_requested
signal victory_achieved(loop_num: int, score: int, tile_count: int)
signal game_over(final_score: int, final_loop: int)
signal sfx_event(sfx_name: String)
signal card_placed_ok(card: TileCardData)

enum Phase { PREPARE, SALVO, ENEMY_TURN, LOOP_TICK, VICTORY, GAME_OVER }

const BALL_SCRIPT := preload("res://scripts/entities/ball.gd")

const ARENA_WIDTH: float = 860.0
const ARENA_HEIGHT: float = 720.0
const ARENA_VIEW_H: float = 594.0
const WALL_LEFT: float = 64.0
const WALL_RIGHT: float = 796.0
const WALL_TOP: float = 60.0
const WALL_BOTTOM: float = 535.0

# Loop Hero tile grid (7x5) centered in upper playfield
const BOARD_COLS: int = 7
const BOARD_ROWS: int = 5
const CELL_W: float = 98.0
const CELL_H: float = 54.0
const CELL_GAP: float = 4.0
const BOARD_TOP_Y: float = WALL_TOP + 14.0

const PREPARE_DURATION: float = 0.55
const SALVO_INTERVAL: float = 0.24
const ENEMY_TURN_TELEGRAPH: float = 0.60
const LOOP_TICK_DURATION: float = 0.55
const ENEMY_PROJ_SPEED: float = 215.0
const AIM_BALL_RADIUS: float = 11.0
const MAX_CARDS_PER_LOOP: int = 3
const MAX_GEAR_DROPS_PER_LOOP: int = 2

const OUTLINE_INK := Color(0.173, 0.118, 0.086, 1.0)
const SUNNY_GOLD := Color(0.922, 0.643, 0.125, 1.0)
const BERRY_RED := Color(0.859, 0.267, 0.275, 1.0)
const SKY_BLUE := Color(0.247, 0.588, 0.871, 1.0)
const LEAF_GREEN := Color(0.239, 0.659, 0.357, 1.0)


class AimOverlay extends Node2D:
	var owner_arena: Arena = null

	func _draw() -> void:
		if owner_arena != null:
			owner_arena._draw_aim_overlay(self)


class BoardOverlay extends Node2D:
	var owner_arena: Arena = null

	func _draw() -> void:
		if owner_arena != null:
			owner_arena._draw_board_overlay(self)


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
var phase: Phase = Phase.PREPARE
var score: int = 0
var loop_num: int = 1
var boss_progress: float = 0.0
var boss_spawned: bool = false
var auto_pause_after_loop: bool = false
var is_paused: bool = false
var sim_speed: float = 1.0
var active_style_id: String = "v6_crayon"

# Board tiles: Vector2i -> {"card": TileCardData, "cooldown": int, "blooming": bool, "treasury_popped": bool}
var board_tiles: Dictionary = {}
var placing_card: TileCardData = null
var _hover_cell: Vector2i = Vector2i(-1, -1)
var _mouse_arena_pos: Vector2 = Vector2(ARENA_WIDTH * 0.5, WALL_BOTTOM - 160.0)

var _aim_dir: Vector2 = Vector2(0.2, -1.0).normalized()
var _prepare_timer: float = 0.0
var _salvo_queue: Array[Dictionary] = []
var _salvo_timer: float = 0.0
var _salvo_launch_dir: Vector2 = Vector2.UP
var _loop_cards_dropped: int = 0
var _loop_gear_dropped: int = 0

var _enemy_turn_timer: float = 0.0
var _enemy_turn_telegraphed: bool = false
var _loop_tick_timer: float = 0.0

var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _room_frame_sprite: Sprite2D = null
var _aim_overlay: AimOverlay = null
var _board_overlay: BoardOverlay = null

var _cached_role_entries: Dictionary = {}
var _cached_ball_tex: Texture2D = null
var _cached_ball_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR
var _boss_node: Enemy = null


func _ready() -> void:
	if balls_container == null and playfield_layer != null:
		balls_container = Node2D.new()
		balls_container.name = "BallsContainer"
		playfield_layer.add_child(balls_container)

	_setup_bounds()
	_setup_floor_sprite()
	_setup_board_overlay()
	_setup_aim_overlay()

	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	hero.aegis_blocked.connect(_on_hero_aegis_blocked)

	apply_art_style()
	apply_style_pack("v6_crayon")
	start_new_run()


func _setup_bounds() -> void:
	if hero != null:
		hero.bounds_left = WALL_LEFT
		hero.bounds_right = WALL_RIGHT
		hero.bounds_top = WALL_TOP
		hero.bounds_bottom = WALL_BOTTOM


func _get_board_origin_x() -> float:
	var total_w: float = float(BOARD_COLS) * CELL_W + float(BOARD_COLS - 1) * CELL_GAP
	return WALL_LEFT + ((WALL_RIGHT - WALL_LEFT) - total_w) * 0.5


func cell_to_rect(cell: Vector2i) -> Rect2:
	var ox: float = _get_board_origin_x()
	return Rect2(
		ox + float(cell.x) * (CELL_W + CELL_GAP),
		BOARD_TOP_Y + float(cell.y) * (CELL_H + CELL_GAP),
		CELL_W,
		CELL_H
	)


func cell_to_center(cell: Vector2i) -> Vector2:
	return cell_to_rect(cell).get_center()


func pos_to_cell(pos: Vector2) -> Vector2i:
	var ox: float = _get_board_origin_x()
	var step_x: float = CELL_W + CELL_GAP
	var step_y: float = CELL_H + CELL_GAP
	var lx: float = pos.x - ox
	var ly: float = pos.y - BOARD_TOP_Y
	if lx < 0.0 or ly < 0.0:
		return Vector2i(-1, -1)
	var cx: int = int(floor(lx / step_x))
	var cy: int = int(floor(ly / step_y))
	if cx < 0 or cx >= BOARD_COLS or cy < 0 or cy >= BOARD_ROWS:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)


func _setup_board_overlay() -> void:
	if _board_overlay != null:
		return
	_board_overlay = BoardOverlay.new()
	_board_overlay.name = "BoardOverlay"
	_board_overlay.z_index = 1
	_board_overlay.owner_arena = self
	if playfield_layer != null:
		playfield_layer.add_child(_board_overlay)
		playfield_layer.move_child(_board_overlay, 0)
	else:
		add_child(_board_overlay)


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
			var base_col: Color = Color(0.84, 0.87, 0.72, 1.0) if checker else Color(0.81, 0.84, 0.69, 1.0)
			diffuse_img.set_pixel(x, y, base_col)
	var diffuse_tex := ImageTexture.create_from_image(diffuse_img)
	floor_sprite.texture = diffuse_tex
	floor_sprite.scale = Vector2(float(play_w) / 64.0, float(play_h) / 64.0)


func set_inventory_system(p_inv: InventorySystem) -> void:
	inventory_system = p_inv
	if inventory_system != null and not inventory_system.inventory_changed.is_connected(_on_inventory_changed):
		inventory_system.inventory_changed.connect(_on_inventory_changed)
	if phase == Phase.PREPARE:
		_rebuild_salvo_queue()


func _on_inventory_changed() -> void:
	if phase == Phase.PREPARE:
		_rebuild_salvo_queue()


func set_paused(p: bool) -> void:
	is_paused = p


func set_sim_speed(spd: float) -> void:
	sim_speed = clampf(spd, 0.5, 4.0)


func set_auto_pause_after_loop(enabled: bool) -> void:
	auto_pause_after_loop = enabled


func set_mouse_dodge_held(_held: bool) -> void:
	pass


func set_mouse_hover(pos: Vector2) -> void:
	_mouse_arena_pos = pos
	var cell: Vector2i = pos_to_cell(pos)
	if cell != _hover_cell:
		_hover_cell = cell
		if _board_overlay != null:
			_board_overlay.queue_redraw()


func set_placing_card(card: TileCardData) -> void:
	placing_card = card
	if _board_overlay != null:
		_board_overlay.queue_redraw()


func show_banner_text(msg: String, col: Color, size_px: int = 20) -> void:
	if vfx_container != null and hero != null:
		ArenaVfx.spawn_floating_text(vfx_container, msg, Vector2(ARENA_WIDTH * 0.5, WALL_TOP + 180.0), col, size_px)


func apply_art_style() -> void:
	if arena_bg != null:
		arena_bg.visible = false
	if hero != null:
		hero.queue_redraw()
	queue_redraw()


func apply_stats(stats: HeroStats) -> void:
	current_stats = stats
	if hero != null:
		hero.apply_stats(stats)
		hp_changed.emit(hero.hp, hero.max_hp)
	if phase == Phase.PREPARE:
		_rebuild_salvo_queue()


func start_new_run(p_loop: int = 1, p_score: int = 0, p_hp: float = -1.0) -> void:
	score = p_score
	loop_num = maxi(1, p_loop)
	boss_progress = 0.0
	boss_spawned = false
	_boss_node = null
	placing_card = null
	is_paused = false
	board_tiles.clear()
	_salvo_queue.clear()
	_salvo_timer = 0.0
	_enemy_turn_timer = 0.0
	_enemy_turn_telegraphed = false
	_clear_all_entities()

	if playfield_layer != null:
		playfield_layer.position = Vector2.ZERO
		playfield_layer.modulate.a = 1.0

	hero.position = Vector2((WALL_LEFT + WALL_RIGHT) * 0.5, WALL_BOTTOM - 32.0)
	if p_hp >= 0.0:
		hero.reset_full(current_stats)
		if p_hp > 0.0:
			hero.hp = clampf(p_hp, 1.0, hero.max_hp)
	else:
		hero.reset_full(current_stats)

	_spawn_starter_wave()
	_emit_board_bonuses()
	score_changed.emit(score)
	loop_changed.emit(loop_num)
	hp_changed.emit(hero.hp, hero.max_hp)
	shield_changed.emit(hero.shield_hp)
	_emit_boss_progress()
	targets_changed.emit(_count_remaining_targets())
	_enter_prepare()
	if _board_overlay != null:
		_board_overlay.queue_redraw()
	queue_redraw()


func continue_endless_loop() -> void:
	boss_progress = 0.0
	boss_spawned = false
	_boss_node = null
	_spawn_refill_wave(3, 1)
	_emit_boss_progress()
	_enter_prepare()


func _spawn_starter_wave() -> void:
	# 6 S1 bricks + 2 S1 basic enemies placed cleanly on the 7x5 grid
	var brick_spots: Array[Dictionary] = [
		{"cell": Vector2i(1, 2), "type": Brick.BrickType.NORMAL, "hp": 2.0},
		{"cell": Vector2i(2, 2), "type": Brick.BrickType.NORMAL, "hp": 2.0},
		{"cell": Vector2i(3, 2), "type": Brick.BrickType.EXPLOSIVE, "hp": 1.0},
		{"cell": Vector2i(4, 2), "type": Brick.BrickType.NORMAL, "hp": 2.0},
		{"cell": Vector2i(5, 2), "type": Brick.BrickType.NORMAL, "hp": 2.0},
		{"cell": Vector2i(3, 1), "type": Brick.BrickType.TREASURE, "hp": 2.0},
	]
	for spec in brick_spots:
		_spawn_brick_at_cell(spec["cell"], spec["type"], float(spec["hp"]))

	_spawn_enemy_at_cell(Vector2i(1, 1), Enemy.Archetype.FOX)
	_spawn_enemy_at_cell(Vector2i(5, 1), Enemy.Archetype.FOX)


func _spawn_refill_wave(brick_count: int = 2, enemy_count: int = 1) -> void:
	var free_cells: Array[Vector2i] = _get_free_cells(false)
	free_cells.shuffle()
	var spawned_b: int = 0
	var spawned_e: int = 0
	for c: Vector2i in free_cells:
		if spawned_b < brick_count and c.y >= 1 and c.y <= 3:
			var bt: Brick.BrickType = Brick.BrickType.NORMAL if randf() < 0.72 else Brick.BrickType.EXPLOSIVE
			_spawn_brick_at_cell(c, bt, 2.0 + floorf(float(loop_num) / 3.0))
			spawned_b += 1
		elif spawned_e < enemy_count and c.y <= 2:
			var et: Enemy.Archetype = Enemy.Archetype.BADGER if (loop_num >= 3 and randf() < 0.35) else Enemy.Archetype.FOX
			_spawn_enemy_at_cell(c, et)
			spawned_e += 1
		if spawned_b >= brick_count and spawned_e >= enemy_count:
			break


func _spawn_brick_at_cell(cell: Vector2i, b_type: Brick.BrickType, hp_val: float) -> Brick:
	var b := Brick.new()
	b.position = cell_to_center(cell)
	var b_col: Color = Color("#D9822B")
	var score_val: int = 100
	match b_type:
		Brick.BrickType.ARMORED:
			b_col = Color("#5D6878")
			score_val = 160
		Brick.BrickType.EXPLOSIVE:
			b_col = Color("#B83B35")
			score_val = 140
		Brick.BrickType.TREASURE:
			b_col = Color("#EBA420")
			score_val = 220
	b.setup(Vector2(CELL_W - 6.0, CELL_H - 14.0), hp_val, b_type, b_col, score_val)
	if b_type == Brick.BrickType.TREASURE:
		b.guaranteed_drop = LootGenerator.generate_loop_item(loop_num, ItemData.Rarity.MAGIC)
	b.set_meta("cell", cell)
	bricks_container.add_child(b)
	_apply_brick_style(b)
	return b


func _spawn_enemy_at_cell(cell: Vector2i, arch: Enemy.Archetype) -> Enemy:
	var e := Enemy.new()
	var pos: Vector2 = cell_to_center(cell)
	e.set_home_pos(pos)
	e.patrol_min_x = pos.x - 18.0
	e.patrol_max_x = pos.x + 18.0
	e.setup(arch, loop_num, loop_num <= 1)
	e.shoot_requested.connect(_on_enemy_shoot_requested)
	if arch == Enemy.Archetype.BOAR_BOSS:
		_boss_node = e
		e.boss_hp_changed.connect(func(cur: float, mx: float) -> void:
			boss_hp_changed.emit(cur > 0.0, cur, mx, e.display_name)
			_emit_boss_progress()
		)
		boss_hp_changed.emit(true, e.hp, e.max_hp, e.display_name)
	e.set_meta("cell", cell)
	enemies_container.add_child(e)
	_apply_enemy_style(e)
	return e


func _clear_all_entities() -> void:
	for container: Node in [bricks_container, enemies_container, projectiles_container, drops_container, vfx_container, balls_container]:
		if container == null:
			continue
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func handle_arena_click(pos: Vector2) -> void:
	if placing_card != null:
		if try_place_card_at(pos, placing_card):
			return
	# Clicking arena during normal play toggles nothing (auto-battler)


func can_place_card_at_cell(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.x >= BOARD_COLS or cell.y < 0 or cell.y >= BOARD_ROWS:
		return false
	if board_tiles.has(cell):
		return false
	if _has_brick_at_cell(cell) or _has_enemy_at_cell(cell):
		return false
	return true


func try_place_card_at(arena_pos: Vector2, card: TileCardData) -> bool:
	if card == null:
		return false
	var cell: Vector2i = pos_to_cell(arena_pos)
	if not can_place_card_at_cell(cell):
		sfx_event.emit("hurt")
		return false

	var td: Dictionary = {
		"card": card,
		"cooldown": card.cooldown_loops,
		"blooming": false,
		"treasury_popped": false,
	}
	board_tiles[cell] = td

	match card.kind:
		TileCardData.TileKind.QUARRY:
			_spawn_brick_at_cell(cell, Brick.BrickType.ARMORED, 3.0 + floorf(float(loop_num) / 2.0))
		TileCardData.TileKind.POWDER:
			_spawn_brick_at_cell(cell, Brick.BrickType.EXPLOSIVE, 1.0)
		TileCardData.TileKind.TREASURY:
			_spawn_brick_at_cell(cell, Brick.BrickType.TREASURE, 2.0 + floorf(float(loop_num) / 3.0))

	_refresh_meadow_blooms()
	_check_all_treasuries()
	_emit_board_bonuses()

	boss_progress = minf(100.0, boss_progress + card.boss_fill)
	_emit_boss_progress()

	var center: Vector2 = cell_to_center(cell)
	ArenaVfx.spawn_nova_ring(vfx_container, center, 44.0, card.accent_color)
	ArenaVfx.spawn_floating_text(vfx_container, "+%s!" % card.title, center + Vector2(0.0, -14.0), card.accent_color, 18)
	sfx_event.emit("equip")

	var placed: TileCardData = card
	placing_card = null
	if _board_overlay != null:
		_board_overlay.queue_redraw()
	card_placed_ok.emit(placed)
	targets_changed.emit(_count_remaining_targets())
	return true


func serialize_board_tiles() -> Array:
	var out: Array = []
	for cell_var in board_tiles.keys():
		var cell: Vector2i = cell_var as Vector2i
		var td: Dictionary = board_tiles[cell_var] as Dictionary
		var card: TileCardData = td.get("card", null) as TileCardData
		if card == null:
			continue
		out.append({
			"x": cell.x,
			"y": cell.y,
			"card": card.to_dict(),
			"cooldown": int(td.get("cooldown", 0)),
			"treasury_popped": bool(td.get("treasury_popped", false)),
		})
	return out


func restore_board_tiles(raw_tiles: Array) -> void:
	board_tiles.clear()
	for entry_var in raw_tiles:
		if not (entry_var is Dictionary):
			continue
		var ed: Dictionary = entry_var as Dictionary
		var c_raw: Variant = ed.get("card", null)
		if not (c_raw is Dictionary):
			continue
		var cell := Vector2i(int(ed.get("x", 0)), int(ed.get("y", 0)))
		var card: TileCardData = TileCardData.from_dict(c_raw as Dictionary)
		board_tiles[cell] = {
			"card": card,
			"cooldown": int(ed.get("cooldown", card.cooldown_loops)),
			"blooming": false,
			"treasury_popped": bool(ed.get("treasury_popped", false)),
		}
	_refresh_meadow_blooms()
	_emit_board_bonuses()
	if _board_overlay != null:
		_board_overlay.queue_redraw()


func _refresh_meadow_blooms() -> void:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cell_var in board_tiles.keys():
		var cell: Vector2i = cell_var as Vector2i
		var td: Dictionary = board_tiles[cell]
		var card: TileCardData = td.get("card", null) as TileCardData
		if card == null or card.kind != TileCardData.TileKind.MEADOW:
			continue
		var blooming: bool = false
		for d: Vector2i in dirs:
			var nc: Vector2i = cell + d
			if board_tiles.has(nc):
				var ncard: TileCardData = (board_tiles[nc] as Dictionary).get("card", null) as TileCardData
				if ncard != null and (ncard.kind == TileCardData.TileKind.QUARRY or ncard.kind == TileCardData.TileKind.FORGE):
					blooming = true
					break
		td["blooming"] = blooming


func _check_all_treasuries() -> void:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cell_var in board_tiles.keys():
		var cell: Vector2i = cell_var as Vector2i
		var td: Dictionary = board_tiles[cell]
		var card: TileCardData = td.get("card", null) as TileCardData
		if card == null or card.kind != TileCardData.TileKind.TREASURY or bool(td.get("treasury_popped", false)):
			continue
		var surrounded: bool = true
		for d: Vector2i in dirs:
			var nc: Vector2i = cell + d
			if nc.x < 0 or nc.x >= BOARD_COLS or nc.y < 0 or nc.y >= BOARD_ROWS or not board_tiles.has(nc):
				surrounded = false
				break
		if surrounded:
			td["treasury_popped"] = true
			var center: Vector2 = cell_to_center(cell)
			ArenaVfx.spawn_nova_ring(vfx_container, center, 86.0, SUNNY_GOLD)
			ArenaVfx.spawn_floating_text(vfx_container, "SKARBIEC! +ŁUP +2 KARTY", center + Vector2(0.0, -20.0), SUNNY_GOLD, 20)
			sfx_event.emit("victory")
			score += 300
			score_changed.emit(score)
			var rare_item: ItemData = LootGenerator.generate_loop_item(loop_num + 1, ItemData.Rarity.RARE)
			if rare_item != null:
				loot_collected.emit(rare_item)
			card_collected.emit(TileCardData.roll_card(loop_num + 1))
			card_collected.emit(TileCardData.roll_card(loop_num + 1))


func _compute_board_bonuses() -> Dictionary:
	var meadow_heal: int = 0
	var forge_atk: int = 0
	var quarry_hp: int = 0
	var beacon_count: int = 0
	var nest_count: int = 0
	var powder_count: int = 0
	var treasury_count: int = 0

	for cell_var in board_tiles.keys():
		var td: Dictionary = board_tiles[cell_var]
		var card: TileCardData = td.get("card", null) as TileCardData
		if card == null:
			continue
		match card.kind:
			TileCardData.TileKind.MEADOW:
				meadow_heal += 2 if bool(td.get("blooming", false)) else 1
			TileCardData.TileKind.FORGE:
				forge_atk += 1
			TileCardData.TileKind.QUARRY:
				quarry_hp += 2
			TileCardData.TileKind.BEACON:
				beacon_count += 1
			TileCardData.TileKind.NEST:
				nest_count += 1
			TileCardData.TileKind.POWDER:
				powder_count += 1
			TileCardData.TileKind.TREASURY:
				treasury_count += 1

	return {
		"meadow_heal": meadow_heal,
		"forge_atk": forge_atk,
		"quarry_hp": quarry_hp,
		"beacon_bounces": beacon_count,
		"beacon_count": beacon_count,
		"nest_count": nest_count,
		"powder_count": powder_count,
		"treasury_count": treasury_count,
		"total_tiles": board_tiles.size(),
	}


func _emit_board_bonuses() -> void:
	var bonuses: Dictionary = _compute_board_bonuses()
	if inventory_system != null:
		inventory_system.set_board_bonuses(bonuses)
	board_bonuses_changed.emit(bonuses)


func _emit_boss_progress() -> void:
	var cur_hp: float = _boss_node.hp if (_boss_node != null and is_instance_valid(_boss_node)) else 0.0
	var mx_hp: float = _boss_node.max_hp if (_boss_node != null and is_instance_valid(_boss_node)) else 1.0
	boss_progress_changed.emit(boss_progress, boss_spawned, maxf(0.0, cur_hp), maxf(1.0, mx_hp))


func _enter_prepare() -> void:
	phase = Phase.PREPARE
	_prepare_timer = PREPARE_DURATION
	_loop_cards_dropped = 0
	_loop_gear_dropped = 0
	_rebuild_salvo_queue()
	_compute_ai_aim_dir()
	if _aim_overlay != null:
		_aim_overlay.visible = true
		_aim_overlay.queue_redraw()
	phase_changed.emit("CELOWANIE", false)


func _compute_ai_aim_dir() -> void:
	var origin: Vector2 = _get_launch_origin()
	var target: Vector2 = Vector2((WALL_LEFT + WALL_RIGHT) * 0.5, WALL_TOP + 120.0)
	var best_score: float = -1.0

	for e_var in _get_enemies():
		var e: Enemy = e_var as Enemy
		if e == null or not is_instance_valid(e) or e.hp <= 0.0:
			continue
		var s: float = 120.0 if e.archetype == Enemy.Archetype.BOAR_BOSS else 90.0
		s += randf_range(0.0, 20.0)
		if s > best_score:
			best_score = s
			target = e.position

	if best_score < 0.0:
		for b_var in _get_bricks():
			var b: Brick = b_var as Brick
			if b == null or not is_instance_valid(b) or b.hp <= 0.0:
				continue
			var s: float = 60.0
			if b.brick_type == Brick.BrickType.EXPLOSIVE:
				s = 82.0
			elif b.brick_type == Brick.BrickType.TREASURE:
				s = 76.0
			s += randf_range(0.0, 18.0)
			if s > best_score:
				best_score = s
				target = b.position

	var raw: Vector2 = (target - origin).normalized()
	var jitter_ang: float = clampf(raw.angle() + randf_range(-0.12, 0.12), deg_to_rad(-160.0), deg_to_rad(-20.0))
	_aim_dir = Vector2.from_angle(jitter_ang).normalized()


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
			"kind": "basic",
			"damage": maxf(1.0, current_stats.orb_damage),
			"max_bounces": current_stats.max_bounces,
			"speed_mult": 1.0,
			"color": Color(0.98, 0.88, 0.42, 1.0),
		})
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()


func _start_salvo() -> void:
	if _salvo_queue.is_empty():
		_rebuild_salvo_queue()
	phase = Phase.SALVO
	_salvo_timer = 0.0
	_salvo_launch_dir = _aim_dir
	if _aim_overlay != null:
		_aim_overlay.visible = false
	phase_changed.emit("SALWA", true)
	sfx_event.emit("launch")


func _get_launch_origin() -> Vector2:
	if hero == null:
		return Vector2((WALL_LEFT + WALL_RIGHT) * 0.5, WALL_BOTTOM - 64.0)
	return hero.position + Vector2(0.0, -hero.paddle_height * 0.5 - AIM_BALL_RADIUS - 4.0)


func _spawn_salvo_ball(orb_cfg: Dictionary) -> void:
	if balls_container == null:
		return
	var b: Ball = BALL_SCRIPT.new() as Ball
	if b == null:
		return
	balls_container.add_child(b)
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var jitter_dir: Vector2 = _salvo_launch_dir.rotated(randf_range(-0.04, 0.04)).normalized()
	b.configure_salvo(orb_cfg, current_stats, _get_launch_origin(), jitter_dir, play_bounds)
	if _cached_ball_tex != null:
		b.set_prototype_texture(_cached_ball_tex, _cached_ball_filter)

	b.brick_hit.connect(_on_ball_brick_hit.bind(b))
	b.enemy_hit.connect(_on_ball_enemy_hit.bind(b))
	b.paddle_hit.connect(func(_p: Vector2) -> void: sfx_event.emit("hit"))
	b.wall_hit.connect(_on_ball_wall_hit)

	if hero != null:
		hero.trigger_strike_arc(_salvo_launch_dir)


func _physics_process(delta: float) -> void:
	if phase == Phase.GAME_OVER or phase == Phase.VICTORY or is_paused:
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
		Phase.PREPARE:
			_step_prepare(sim_dt)
		Phase.SALVO:
			_step_salvo(sim_dt)
		Phase.ENEMY_TURN:
			_step_enemy_turn(sim_dt)
		Phase.LOOP_TICK:
			_step_loop_tick(sim_dt)


func _step_prepare(sim_dt: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	if hero != null:
		hero.step_auto_paddle(sim_dt, (WALL_LEFT + WALL_RIGHT) * 0.5, _aim_dir)
	_step_drops(sim_dt, play_bounds)
	_prepare_timer -= sim_dt
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()
	if _prepare_timer <= 0.0:
		_start_salvo()


func _compute_ai_paddle_target_x() -> float:
	# Priority 1: catch falling LootDrop
	var best_drop_y: float = -1.0
	var drop_x: float = hero.position.x
	for d_var in _get_drops():
		var d: LootDrop = d_var as LootDrop
		if d != null and is_instance_valid(d) and not d.is_queued_for_deletion():
			if d.position.y > best_drop_y:
				best_drop_y = d.position.y
				drop_x = d.position.x
	if best_drop_y > WALL_TOP + 120.0:
		return drop_x

	# Priority 2: intercept lowest downward-moving ball
	var best_ball_y: float = -1.0
	var ball_x: float = (WALL_LEFT + WALL_RIGHT) * 0.5
	for b_var in _get_balls():
		var b: Ball = b_var as Ball
		if b == null or not is_instance_valid(b) or b.is_expired:
			continue
		if b.velocity.y > 0.0 and b.position.y > best_ball_y:
			best_ball_y = b.position.y
			ball_x = b.position.x
	return ball_x


func _compute_ai_dodge_x() -> float:
	var projs: Array = _get_projectiles()
	if projs.is_empty():
		return (WALL_LEFT + WALL_RIGHT) * 0.5
	var center_x: float = hero.position.x
	var best_x: float = center_x
	var best_score: float = -99999.0
	var min_x: float = WALL_LEFT + hero.paddle_width * 0.5 + 12.0
	var max_x: float = WALL_RIGHT - hero.paddle_width * 0.5 - 12.0
	for i in 11:
		var cand_x: float = lerpf(min_x, max_x, float(i) / 10.0)
		var min_threat: float = 9999.0
		for p_var in projs:
			var proj: EnemyProjectile = p_var as EnemyProjectile
			if proj == null or not is_instance_valid(proj) or proj.velocity.y <= 1.0:
				continue
			var t_hit: float = (hero.position.y - proj.position.y) / proj.velocity.y
			if t_hit < -0.1 or t_hit > 2.2:
				continue
			var pred_x: float = proj.position.x + proj.velocity.x * t_hit
			var dist: float = absf(cand_x - pred_x)
			if dist < min_threat:
				min_threat = dist
		var score_x: float = min_threat - absf(cand_x - center_x) * 0.12
		if score_x > best_score:
			best_score = score_x
			best_x = cand_x
	return best_x


func _get_forge_rects() -> Array:
	var out: Array = []
	for cell_var in board_tiles.keys():
		var td: Dictionary = board_tiles[cell_var]
		var card: TileCardData = td.get("card", null) as TileCardData
		if card != null and card.kind == TileCardData.TileKind.FORGE:
			out.append(cell_to_rect(cell_var as Vector2i))
	return out


func _step_salvo(sim_dt: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	var bricks: Array = _get_bricks()
	var enemies: Array = _get_enemies()
	var forge_rects: Array = _get_forge_rects()

	if hero != null:
		hero.step_auto_paddle(sim_dt, _compute_ai_paddle_target_x(), _aim_dir)

	for e_var in enemies:
		var en: Enemy = e_var as Enemy
		if en != null and is_instance_valid(en) and not en.is_queued_for_deletion() and en.hp > 0.0:
			en.step_idle_salvo(sim_dt, hero.position, play_bounds)

	_salvo_timer -= sim_dt
	while not _salvo_queue.is_empty() and _salvo_timer <= 0.0:
		_salvo_timer += SALVO_INTERVAL
		var orb_cfg: Dictionary = _salvo_queue.pop_front()
		_spawn_salvo_ball(orb_cfg)

	var active_balls: int = 0
	for b_var in _get_balls():
		var b: Ball = b_var as Ball
		if b == null or not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		b.step_physics(sim_dt, hero, bricks, enemies, forge_rects)
		if b.is_expired:
			ArenaVfx.spawn_spark_burst(vfx_container, get_tree(), b.position, b.core_color, 5)
			b.queue_free()
		else:
			active_balls += 1

	_step_drops(sim_dt, play_bounds)
	targets_changed.emit(_count_remaining_targets())

	if boss_spawned and (_boss_node == null or not is_instance_valid(_boss_node) or _boss_node.hp <= 0.0):
		_enter_victory()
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
		_enter_loop_tick()
		return

	phase = Phase.ENEMY_TURN
	_enemy_turn_telegraphed = false
	_enemy_turn_timer = ENEMY_TURN_TELEGRAPH
	phase_changed.emit("KONTRATAK", true)

	for enemy in living_enemies:
		if enemy.has_method("begin_turn_telegraph"):
			enemy.call("begin_turn_telegraph", ENEMY_TURN_TELEGRAPH, hero.position)


func _step_enemy_turn(sim_dt: float) -> void:
	var play_bounds := Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	if hero != null:
		hero.step_auto_paddle(sim_dt, _compute_ai_dodge_x(), _aim_dir)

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

	_step_projectiles(sim_dt, play_bounds)
	_step_drops(sim_dt, play_bounds)

	if phase != Phase.ENEMY_TURN:
		return

	if _enemy_turn_telegraphed and _count_active_projectiles() == 0:
		_enter_loop_tick()


func _enter_loop_tick() -> void:
	phase = Phase.LOOP_TICK
	_loop_tick_timer = LOOP_TICK_DURATION
	phase_changed.emit("NOWE OKRĄŻENIE", false)

	# Auto-collect remaining drops
	for d_var in _get_drops():
		var drop: LootDrop = d_var as LootDrop
		if drop != null and is_instance_valid(drop) and not drop.is_queued_for_deletion():
			_collect_drop(drop)

	loop_num += 1
	boss_progress = minf(100.0, boss_progress + 6.0)
	loop_changed.emit(loop_num)

	# Refresh shield & passive regen from gear + Meadows
	if hero != null:
		hero.set_shield(current_stats.shield_per_loop)
		shield_changed.emit(hero.shield_hp)
		var total_regen: int = current_stats.regen_per_loop
		if total_regen > 0:
			var healed: float = hero.heal(float(total_regen))
			hp_changed.emit(hero.hp, hero.max_hp)
			if healed > 0.0:
				ArenaVfx.spawn_floating_text(vfx_container, "+%d HP" % int(round(healed)), hero.position + Vector2(0.0, -34.0), LEAF_GREEN, 18)

	# Execute board tile triggers
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cell_var in board_tiles.keys():
		var cell: Vector2i = cell_var as Vector2i
		var td: Dictionary = board_tiles[cell]
		var card: TileCardData = td.get("card", null) as TileCardData
		if card == null:
			continue
		match card.kind:
			TileCardData.TileKind.MEADOW:
				var h_val: int = 2 if bool(td.get("blooming", false)) else 1
				ArenaVfx.spawn_floating_text(vfx_container, "+%d" % h_val, cell_to_center(cell), LEAF_GREEN, 14)
			TileCardData.TileKind.NEST:
				var cd: int = int(td.get("cooldown", 2)) - 1
				if cd <= 0:
					var spawn_cell: Vector2i = Vector2i(-1, -1)
					for d: Vector2i in dirs:
						var nc: Vector2i = cell + d
						if nc.x >= 0 and nc.x < BOARD_COLS and nc.y >= 0 and nc.y < BOARD_ROWS and not _has_enemy_at_cell(nc) and not _has_brick_at_cell(nc):
							spawn_cell = nc
							break
					if spawn_cell.x < 0 and not _has_enemy_at_cell(cell) and not _has_brick_at_cell(cell):
						spawn_cell = cell
					if spawn_cell.x >= 0:
						var arch: Enemy.Archetype = Enemy.Archetype.BADGER if (loop_num >= 3 and randf() < 0.4) else Enemy.Archetype.FOX
						_spawn_enemy_at_cell(spawn_cell, arch)
					td["cooldown"] = 2
				else:
					td["cooldown"] = cd
			TileCardData.TileKind.QUARRY:
				if not _has_brick_at_cell(cell) and not _has_enemy_at_cell(cell):
					var qcd: int = int(td.get("cooldown", 3)) - 1
					if qcd <= 0:
						_spawn_brick_at_cell(cell, Brick.BrickType.ARMORED, 3.0 + floorf(float(loop_num) / 2.0))
						td["cooldown"] = 3
					else:
						td["cooldown"] = qcd
			TileCardData.TileKind.POWDER:
				if not _has_brick_at_cell(cell) and not _has_enemy_at_cell(cell):
					var pcd: int = int(td.get("cooldown", 2)) - 1
					if pcd <= 0:
						_spawn_brick_at_cell(cell, Brick.BrickType.EXPLOSIVE, 1.0)
						td["cooldown"] = 2
					else:
						td["cooldown"] = pcd

	_check_all_treasuries()

	if boss_progress >= 100.0 and not boss_spawned:
		boss_spawned = true
		var boss_cell := Vector2i(3, 0)
		_spawn_enemy_at_cell(boss_cell, Enemy.Archetype.BOAR_BOSS)
		ArenaVfx.spawn_floating_text(vfx_container, "BOSS NADCHODZI!", Vector2(ARENA_WIDTH * 0.5, WALL_TOP + 120.0), BERRY_RED, 26)
		sfx_event.emit("victory")

	if _count_remaining_targets() == 0 and not boss_spawned:
		_spawn_refill_wave(2, 1)

	_emit_boss_progress()
	targets_changed.emit(_count_remaining_targets())
	if _board_overlay != null:
		_board_overlay.queue_redraw()


func _step_loop_tick(sim_dt: float) -> void:
	_loop_tick_timer -= sim_dt
	if _loop_tick_timer <= 0.0:
		if auto_pause_after_loop:
			auto_pause_requested.emit()
		_enter_prepare()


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
			shield_changed.emit(hero.shield_hp)
			proj.queue_free()


func _step_drops(sim_dt: float, play_bounds: Rect2) -> void:
	var paddle_rect: Rect2 = hero.get_paddle_rect().grow(12.0)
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
			_handle_brick_rewards(brick)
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
			_emit_boss_progress()
		if killed:
			score += enemy.score_value
			score_changed.emit(score)
			sfx_event.emit("enemy_die")
			_handle_enemy_rewards(enemy)
			if enemy == _boss_node:
				_boss_node = null
				enemy.queue_free()
				_enter_victory()
				return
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
		if other.position.distance_to(center) <= splash_r:
			if other.take_damage(splash_dmg):
				score += other.score_value
				score_changed.emit(score)
				if other.brick_type == Brick.BrickType.EXPLOSIVE:
					_trigger_explosive_brick(other.position)
				_handle_brick_rewards(other)
				other.queue_free()
	for e_var in _get_enemies():
		var en: Enemy = e_var as Enemy
		if en == null or en == skip_node or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
			continue
		if en.position.distance_to(center) <= splash_r + en.radius * 0.5:
			var k_dir: Vector2 = (en.position - center).normalized() if (en.position - center).length_squared() > 0.01 else Vector2.UP
			if en.take_damage(splash_dmg, k_dir):
				score += en.score_value
				score_changed.emit(score)
				_handle_enemy_rewards(en)
				en.queue_free()


func _on_ball_wall_hit(_hit_pos: Vector2) -> void:
	sfx_event.emit("wall")


func _trigger_explosive_brick(center: Vector2) -> void:
	ArenaVfx.spawn_nova_ring(vfx_container, center, 118.0, BERRY_RED)
	for b_var in _get_bricks():
		var other: Brick = b_var as Brick
		if other == null or not is_instance_valid(other) or other.is_queued_for_deletion() or other.hp <= 0.0:
			continue
		if other.position.distance_to(center) <= 120.0:
			if other.take_damage(2.0):
				score += other.score_value
				score_changed.emit(score)
				_handle_brick_rewards(other)
				other.queue_free()
	for e_var in _get_enemies():
		var en: Enemy = e_var as Enemy
		if en == null or not is_instance_valid(en) or en.is_queued_for_deletion() or en.hp <= 0.0:
			continue
		if en.position.distance_to(center) <= 125.0:
			if en.take_damage(2.5, (en.position - center).normalized()):
				score += en.score_value
				score_changed.emit(score)
				_handle_enemy_rewards(en)
				en.queue_free()


func _handle_brick_rewards(brick: Brick) -> void:
	var is_treasure: bool = brick.brick_type == Brick.BrickType.TREASURE
	if is_treasure or (_loop_cards_dropped < MAX_CARDS_PER_LOOP and randf() < 0.45):
		_loop_cards_dropped += 1
		card_collected.emit(TileCardData.roll_card(loop_num))

	var item: ItemData = brick.guaranteed_drop
	if item == null and _loop_gear_dropped < MAX_GEAR_DROPS_PER_LOOP and randf() < 0.20:
		item = LootGenerator.generate_loop_item(loop_num)
	if item != null:
		_loop_gear_dropped += 1
		_spawn_drop_at(brick.position, item)


func _handle_enemy_rewards(enemy: Enemy) -> void:
	var is_boss: bool = enemy.archetype == Enemy.Archetype.BOAR_BOSS
	if is_boss or _loop_cards_dropped < MAX_CARDS_PER_LOOP:
		_loop_cards_dropped += 1
		card_collected.emit(TileCardData.roll_card(loop_num))
	if is_boss or (_loop_gear_dropped < MAX_GEAR_DROPS_PER_LOOP and randf() < 0.65):
		_loop_gear_dropped += 1
		var min_r: int = ItemData.Rarity.RARE if is_boss else ItemData.Rarity.NORMAL
		_spawn_drop_at(enemy.position, LootGenerator.generate_loop_item(loop_num, min_r))


func _spawn_drop_at(pos: Vector2, item: ItemData) -> void:
	if drops_container == null or item == null:
		return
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
		ArenaVfx.spawn_floating_text(vfx_container, "+%s" % picked.display_name, d_pos + Vector2(0.0, -24.0), picked.get_rarity_color(), 18)


func _enter_victory() -> void:
	phase = Phase.VICTORY
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	phase_changed.emit("ZWYCIĘSTWO!", false)
	sfx_event.emit("victory")
	victory_achieved.emit(loop_num, score, board_tiles.size())


func _on_hero_damaged(actual_dmg: int, current_hp: float, p_max_hp: float) -> void:
	hp_changed.emit(current_hp, p_max_hp)
	shield_changed.emit(hero.shield_hp)
	_shake_strength = 8.0
	sfx_event.emit("hurt")
	ArenaVfx.spawn_floating_text(vfx_container, "-%d HP" % actual_dmg, hero.position + Vector2(0.0, -30.0), BERRY_RED, 22)


func _on_hero_aegis_blocked() -> void:
	sfx_event.emit("parry")
	ArenaVfx.spawn_nova_ring(vfx_container, hero.position, 64.0, SUNNY_GOLD)
	ArenaVfx.spawn_floating_text(vfx_container, "BLOK!", hero.position + Vector2(0.0, -32.0), SUNNY_GOLD, 20)


func _on_hero_died() -> void:
	phase = Phase.GAME_OVER
	if _aim_overlay != null:
		_aim_overlay.visible = false
	boss_hp_changed.emit(false, 0.0, 1.0, "")
	phase_changed.emit("KONIEC WYPRAWY", false)
	game_over.emit(score, loop_num)


func apply_style_pack(style_id: String) -> void:
	active_style_id = style_id
	var manifest_path: String = "res://assets/prototypes/%s/manifest.json" % style_id
	if not FileAccess.file_exists(manifest_path):
		return
	var json_text: String = FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(json_text)
	if parsed == null:
		return

	_cached_role_entries = _extract_latest_role_entries(parsed)

	# Room frame (860x594 above CardHandBar)
	if _cached_role_entries.has("room_frame"):
		var rf_entry: Dictionary = _cached_role_entries["room_frame"]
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
			_room_frame_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var rf_sz: Vector2 = rf_tex.get_size()
			if rf_sz.x > 0.0 and rf_sz.y > 0.0:
				_room_frame_sprite.scale = Vector2(ARENA_WIDTH / rf_sz.x, ARENA_VIEW_H / rf_sz.y)
			_room_frame_sprite.visible = true

	# Floor (788x546)
	if _cached_role_entries.has("bg_floor") and floor_sprite != null:
		var bg_tex: Texture2D = _load_entry_texture(_cached_role_entries["bg_floor"])
		if bg_tex != null:
			floor_sprite.texture = bg_tex
			floor_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			floor_sprite.position = Vector2(36.0, 36.0)
			var bg_sz: Vector2 = bg_tex.get_size()
			if bg_sz.x > 0.0 and bg_sz.y > 0.0:
				floor_sprite.scale = Vector2((ARENA_WIDTH - 72.0) / bg_sz.x, (ARENA_VIEW_H - 72.0) / bg_sz.y)

	# Paddle
	if hero != null and _cached_role_entries.has("paddle"):
		var p_tex: Texture2D = _load_entry_texture(_cached_role_entries["paddle"])
		hero.set_prototype_texture(p_tex, null, null, CanvasItem.TEXTURE_FILTER_LINEAR)

	# Ball
	if _cached_role_entries.has("ball"):
		_cached_ball_tex = _load_entry_texture(_cached_role_entries["ball"])
		_cached_ball_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	for b_var in _get_balls():
		var b: Ball = b_var as Ball
		if b != null:
			b.set_prototype_texture(_cached_ball_tex, _cached_ball_filter)

	for br_var in _get_bricks():
		var brick: Brick = br_var as Brick
		if brick != null:
			_apply_brick_style(brick)

	for e_var in _get_enemies():
		var enemy: Enemy = e_var as Enemy
		if enemy != null:
			_apply_enemy_style(enemy)


func _apply_brick_style(brick: Brick) -> void:
	if brick == null or brick.brick_type == Brick.BrickType.BUMPER:
		return
	var role: String = "brick_normal"
	match brick.brick_type:
		Brick.BrickType.EXPLOSIVE:
			role = "brick_explosive"
		Brick.BrickType.TREASURE:
			role = "brick_treasure"
		Brick.BrickType.ARMORED:
			role = "brick_special"
	var dedicated: bool = role != "brick_normal" and _cached_role_entries.has(role)
	if not _cached_role_entries.has(role):
		role = "brick_normal"
	if _cached_role_entries.has(role):
		var tex: Texture2D = _load_entry_texture(_cached_role_entries[role])
		brick.set_prototype_texture(tex, CanvasItem.TEXTURE_FILTER_LINEAR, dedicated and tex != null)


func _apply_enemy_style(enemy: Enemy) -> void:
	if enemy == null:
		return
	var role: String = "enemy_basic"
	if enemy.archetype == Enemy.Archetype.BOAR_BOSS:
		role = "enemy_heavy"
	elif enemy.archetype == Enemy.Archetype.BADGER:
		role = "enemy_ranged"
	if not _cached_role_entries.has(role):
		role = "enemy_basic"
	if _cached_role_entries.has(role):
		var tex: Texture2D = _load_entry_texture(_cached_role_entries[role])
		enemy.set_prototype_texture(tex, null, null, CanvasItem.TEXTURE_FILTER_LINEAR)


func _extract_latest_role_entries(parsed: Variant) -> Dictionary:
	const VALID_ROLES := ["paddle", "ball", "brick_normal", "brick_special", "brick_explosive", "brick_treasure", "enemy_basic", "enemy_heavy", "enemy_ranged", "bg_floor", "room_frame"]
	var out: Dictionary = {}
	var candidates: Array = parsed if parsed is Array else []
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
	var raw_path: String = str(entry.get("file", entry.get("diffuse", "")))
	var res_path: String = _resolve_proto_path(raw_path)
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


func _has_brick_at_cell(cell: Vector2i) -> bool:
	var rect: Rect2 = cell_to_rect(cell)
	for b_var in _get_bricks():
		var b: Brick = b_var as Brick
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b.hp > 0.0:
			if rect.has_point(b.position):
				return true
	return false


func _has_enemy_at_cell(cell: Vector2i) -> bool:
	var rect: Rect2 = cell_to_rect(cell)
	for e_var in _get_enemies():
		var e: Enemy = e_var as Enemy
		if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.hp > 0.0:
			if rect.has_point(e.position):
				return true
	return false


func _get_free_cells(allow_existing_tile: bool = false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in BOARD_ROWS:
		for c in BOARD_COLS:
			var cell := Vector2i(c, r)
			if not allow_existing_tile and board_tiles.has(cell):
				continue
			if _has_brick_at_cell(cell) or _has_enemy_at_cell(cell):
				continue
			out.append(cell)
	return out


func _get_bricks() -> Array:
	return bricks_container.get_children() if bricks_container != null else []


func _get_enemies() -> Array:
	return enemies_container.get_children() if enemies_container != null else []


func _get_projectiles() -> Array:
	return projectiles_container.get_children() if projectiles_container != null else []


func _get_drops() -> Array:
	return drops_container.get_children() if drops_container != null else []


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
		var b: Brick = b_var as Brick
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b.hp > 0.0:
			total += 1
	for e_var in _get_enemies():
		var e: Enemy = e_var as Enemy
		if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.hp > 0.0:
			total += 1
	return total


func _circle_intersects_rect(center: Vector2, r: float, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(center.x, rect.position.x, rect.end.x),
		clampf(center.y, rect.position.y, rect.end.y)
	)
	return center.distance_squared_to(closest) <= r * r


func _draw_board_overlay(overlay: CanvasItem) -> void:
	var font: Font = ThemeDB.fallback_font
	for cell_var in board_tiles.keys():
		var cell: Vector2i = cell_var as Vector2i
		var td: Dictionary = board_tiles[cell]
		var card: TileCardData = td.get("card", null) as TileCardData
		if card == null:
			continue
		var rect: Rect2 = cell_to_rect(cell).grow(-2.0)
		var col: Color = card.accent_color
		overlay.draw_rect(rect, Color(col.r, col.g, col.b, 0.24), true)
		overlay.draw_rect(rect, Color(col.r, col.g, col.b, 0.80), false, 2.2)

		if font != null:
			var label: String = card.title
			if card.kind == TileCardData.TileKind.MEADOW and bool(td.get("blooming", false)):
				label = "★ Kwitnąca"
			elif card.kind == TileCardData.TileKind.NEST:
				label = "Gniazdo (%d)" % int(td.get("cooldown", 2))
			elif card.kind == TileCardData.TileKind.QUARRY and not _has_brick_at_cell(cell):
				label = "Kamień (%d)" % int(td.get("cooldown", 3))
			elif card.kind == TileCardData.TileKind.POWDER and not _has_brick_at_cell(cell):
				label = "Beczka (%d)" % int(td.get("cooldown", 2))
			elif card.kind == TileCardData.TileKind.TREASURY and bool(td.get("treasury_popped", false)):
				label = "Otwarty ★"
			overlay.draw_string(font, rect.position + Vector2(6.0, rect.size.y - 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 10.0, 11, OUTLINE_INK)

	# Show valid placement grid while player is placing a card
	if placing_card != null:
		for r in BOARD_ROWS:
			for c in BOARD_COLS:
				var cell := Vector2i(c, r)
				var rect: Rect2 = cell_to_rect(cell).grow(-2.0)
				var valid: bool = can_place_card_at_cell(cell)
				var is_hover: bool = (cell == _hover_cell)
				if valid:
					var fill_a: float = 0.34 if is_hover else 0.14
					var border_col: Color = SUNNY_GOLD if is_hover else LEAF_GREEN
					overlay.draw_rect(rect, Color(border_col.r, border_col.g, border_col.b, fill_a), true)
					overlay.draw_rect(rect, Color(border_col.r, border_col.g, border_col.b, 0.90 if is_hover else 0.52), false, 3.0 if is_hover else 1.8)
				elif is_hover:
					overlay.draw_rect(rect, Color(BERRY_RED.r, BERRY_RED.g, BERRY_RED.b, 0.25), true)
					overlay.draw_rect(rect, Color(BERRY_RED.r, BERRY_RED.g, BERRY_RED.b, 0.85), false, 2.2)


func _draw_aim_overlay(overlay: CanvasItem) -> void:
	if phase != Phase.PREPARE or hero == null:
		return
	var origin: Vector2 = _get_launch_origin()
	var dir: Vector2 = _aim_dir.normalized()
	var target: Vector2 = origin + dir * 240.0
	_draw_dashed_segment(overlay, origin, target, 10.0, 8.0, Color(0.173, 0.118, 0.086, 0.48), 4.0)
	_draw_dashed_segment(overlay, origin, target, 10.0, 8.0, Color(1.0, 0.94, 0.72, 0.90), 2.2)

	var count: int = mini(_salvo_queue.size(), 5)
	var spacing: float = 14.0
	var start_x: float = hero.position.x - float(maxi(0, count - 1)) * spacing * 0.5
	var y_pos: float = hero.position.y - hero.paddle_height * 0.5 - 16.0
	for i in count:
		var c_pos := Vector2(start_x + float(i) * spacing, y_pos)
		overlay.draw_circle(c_pos, 5.5, OUTLINE_INK)
		overlay.draw_circle(c_pos, 3.8, SUNNY_GOLD)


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


func _draw() -> void:
	# Warm cream paper backdrop under the bottom CardHandBar
	draw_rect(Rect2(0.0, ARENA_VIEW_H, ARENA_WIDTH, ARENA_HEIGHT - ARENA_VIEW_H), Color(0.955, 0.914, 0.824, 1.0), true)
	draw_line(Vector2(0.0, ARENA_VIEW_H), Vector2(ARENA_WIDTH, ARENA_VIEW_H), OUTLINE_INK, 2.5)
	if floor_sprite == null or floor_sprite.texture == null:
		draw_rect(Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP), Color(0.84, 0.87, 0.72, 1.0), true)
	if _room_frame_sprite == null or not _room_frame_sprite.visible:
		draw_rect(Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP), OUTLINE_INK, false, 6.0)
