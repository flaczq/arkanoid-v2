class_name MapBuilder
extends RefCounted

const ARENA_WIDTH: float = 860.0
const ROOM_STEP_Y: float = 580.0
const TOTAL_ROOMS: int = 3
const CRATE_SIZE: Vector2 = Vector2(72.0, 72.0)

const SEAL_PALETTE: Array[Color] = [
	Color("#8C643C"),
	Color("#7D5632"),
	Color("#6B6052"),
	Color("#7D5632"),
]
const TREASURE_COLOR: Color = Color("#B38222")
const ARMORED_COLOR: Color = Color("#5D6878")
const EXPLOSIVE_COLOR: Color = Color("#8C3830")


static func build_map(
	num: int,
	_active_mod: MapModifier,
	bricks_container: Node2D,
	enemies_container: Node2D,
	shoot_cb: Callable,
	boss_hp_cb: Callable
) -> Dictionary:
	var res: Dictionary = build_room(num, 0, 0.0, bricks_container, enemies_container, shoot_cb, boss_hp_cb)
	res["world_top"] = -float(TOTAL_ROOMS - 1) * ROOM_STEP_Y
	res["world_bottom"] = 660.0
	return res


static func build_isaac_room(
	map_num: int,
	room_idx: int,
	room_type: String,
	bricks_container: Node2D,
	enemies_container: Node2D,
	shoot_cb: Callable,
	boss_hp_cb: Callable
) -> Dictionary:
	var rate_mult: float = 1.0 + float(maxi(0, map_num - 2)) * 0.06
	var crate_hp: float = float(mini(4, 3 + (1 if map_num >= 2 else 0)))
	var armored_hp: float = 4.0
	var enemy_hp: float = float(clampi(4 + int(maxi(0, map_num - 1) / 2), 4, 6))
	var initial_drops: Array = []

	if room_type == "boss":
		var boss := _spawn_enemy(
			enemies_container,
			Enemy.Archetype.BOAR_BOSS,
			Vector2(430.0, 215.0),
			map_num,
			rate_mult,
			shoot_cb,
			boss_hp_cb,
			false
		)
		boss.max_hp = float(12 + maxi(0, map_num - 1) * 5)
		boss.hp = boss.max_hp
		boss.radius = 48.0
		boss.boss_hp_changed.emit(boss.hp, boss.max_hp)
		boss.queue_redraw()

		_spawn_brick(bricks_container, Vector2(240.0, 345.0), CRATE_SIZE, armored_hp, Brick.BrickType.ARMORED, ARMORED_COLOR, 160)
		_spawn_brick(bricks_container, Vector2(620.0, 345.0), CRATE_SIZE, armored_hp, Brick.BrickType.ARMORED, ARMORED_COLOR, 160)

		return {
			"has_boss": true,
			"boss_name": "STRAŻNIK KATEDRY",
			"boss_hp": boss.max_hp,
			"initial_drops": initial_drops,
		}

	if room_type == "treasure":
		var chest := _spawn_brick(bricks_container, Vector2(430.0, 330.0), CRATE_SIZE, 3.0, Brick.BrickType.TREASURE, TREASURE_COLOR, 200)
		chest.guaranteed_drop = LootGenerator.generate_item(map_num, ItemData.Rarity.MAGIC)
		var guard := _spawn_enemy(enemies_container, Enemy.Archetype.FOX, Vector2(430.0, 195.0), map_num, rate_mult * 0.9, shoot_cb, Callable(), true)
		guard.max_hp = enemy_hp
		guard.hp = enemy_hp
		return {
			"has_boss": false,
			"boss_name": "",
			"boss_hp": 0.0,
			"initial_drops": initial_drops,
		}

	# Default: "combat" room (all entities cleanly inside x: 165..695, y: 175..430)
	if map_num == 1 and room_idx == 0:
		initial_drops.append({
			"pos": Vector2(430.0, 415.0),
			"item": LootGenerator.create_tutorial_carrot(),
			"infinite": true,
		})
		var first_crate := _spawn_brick(bricks_container, Vector2(240.0, 330.0), CRATE_SIZE, 3.0, Brick.BrickType.NORMAL, SEAL_PALETTE[0], 120)
		first_crate.guaranteed_drop = LootGenerator.create_tutorial_rope()
		_spawn_brick(bricks_container, Vector2(620.0, 330.0), CRATE_SIZE, 3.0, Brick.BrickType.NORMAL, SEAL_PALETTE[1], 120)
		var e1 := _spawn_enemy(enemies_container, Enemy.Archetype.FOX, Vector2(275.0, 195.0), 1, 0.80, shoot_cb, Callable(), true)
		e1.max_hp = 4.0
		e1.hp = 4.0
		var e2 := _spawn_enemy(enemies_container, Enemy.Archetype.FOX, Vector2(585.0, 210.0), 1, 0.80, shoot_cb, Callable(), true)
		e2.max_hp = 4.0
		e2.hp = 4.0
	else:
		var crate_count: int = 2 + ((map_num + room_idx) % 2)
		var crate_xs: Array[float] = [240.0, 620.0] if crate_count == 2 else [205.0, 430.0, 655.0]
		for i in crate_xs.size():
			var btype: Brick.BrickType = Brick.BrickType.TREASURE if (i == 1 and crate_count == 3) else Brick.BrickType.NORMAL
			var bcol: Color = TREASURE_COLOR if btype == Brick.BrickType.TREASURE else SEAL_PALETTE[(map_num + i + room_idx) % SEAL_PALETTE.size()]
			_spawn_brick(bricks_container, Vector2(crate_xs[i], 335.0), CRATE_SIZE, crate_hp, btype, bcol, 130)

		var enemy_count: int = 2 + (1 if map_num >= 2 and room_idx >= 1 else 0)
		var e_xs: Array[float] = [280.0, 580.0] if enemy_count == 2 else [215.0, 430.0, 645.0]
		for i in e_xs.size():
			var etype: Enemy.Archetype = Enemy.Archetype.BADGER if (map_num >= 2 and i == 1) else Enemy.Archetype.FOX
			var en := _spawn_enemy(enemies_container, etype, Vector2(e_xs[i], 195.0 + float(i % 2) * 18.0), map_num, rate_mult, shoot_cb, Callable(), true)
			en.max_hp = enemy_hp
			en.hp = enemy_hp

	return {
		"has_boss": false,
		"boss_name": "",
		"boss_hp": 0.0,
		"initial_drops": initial_drops,
	}


static func build_room(
	map_num: int,
	room_idx: int,
	_room_base_y: float,
	bricks_container: Node2D,
	enemies_container: Node2D,
	shoot_cb: Callable,
	boss_hp_cb: Callable
) -> Dictionary:
	var rtype: String = "boss" if room_idx >= TOTAL_ROOMS - 1 else "combat"
	return build_isaac_room(map_num, room_idx, rtype, bricks_container, enemies_container, shoot_cb, boss_hp_cb)


static func _spawn_brick(container: Node2D, pos: Vector2, sz: Vector2, hp: float, p_type: Brick.BrickType, col: Color, score_val: int) -> Brick:
	var b := Brick.new()
	b.position = pos
	b.setup(sz, hp, p_type, col, score_val)
	container.add_child(b)
	return b


static func _spawn_enemy(container: Node2D, e_type: Enemy.Archetype, pos: Vector2, wave_num: int, rate_mult: float, shoot_cb: Callable, boss_hp_cb: Callable, gentle: bool) -> Enemy:
	var e := Enemy.new()
	e.position = pos
	e.patrol_min_x = 165.0
	e.patrol_max_x = 695.0
	e.fire_rate_mult = rate_mult
	e.setup(e_type, wave_num, gentle)
	if shoot_cb.is_valid():
		e.shoot_requested.connect(shoot_cb)
	if e_type == Enemy.Archetype.BOAR_BOSS and boss_hp_cb.is_valid():
		e.boss_hp_changed.connect(boss_hp_cb)
	container.add_child(e)
	return e


static func build_meadow_map(
	map_num: int,
	obstacles_container: Node2D,
	enemies_container: Node2D,
	drops_container: Node2D,
	boss_hp_cb: Callable
) -> Dictionary:
	# 1. Cheerful cartoon obstacles (tree stumps / sunny-green bushes) placed away from hero start (430, 585) and enemy centers
	if obstacles_container != null:
		var obstacle_positions: Array[Vector2] = [
			Vector2(155.0, 455.0),
			Vector2(705.0, 455.0),
		]
		if map_num >= 2:
			obstacle_positions.append(Vector2(430.0, 345.0))
		for pos in obstacle_positions:
			_spawn_brick(
				obstacles_container,
				pos,
				Vector2(58.0, 58.0),
				999.0,
				Brick.BrickType.BUMPER,
				Color(0.282, 0.620, 0.267, 1.0),
				0
			)

	# 2. Forageable LootDrop items placed safely outside enemy encounter rings
	if drops_container != null:
		var drop_specs: Array[Dictionary] = []
		if map_num == 1:
			drop_specs = [
				{"pos": Vector2(265.0, 515.0), "item": LootGenerator.create_tutorial_carrot()},
				{"pos": Vector2(595.0, 505.0), "item": LootGenerator.create_tutorial_rope()},
				{"pos": Vector2(430.0, 425.0), "item": LootGenerator.generate_relic(1)},
			]
		else:
			drop_specs = [
				{"pos": Vector2(265.0, 515.0), "item": LootGenerator.generate_item(map_num)},
				{"pos": Vector2(595.0, 505.0), "item": LootGenerator.generate_item(map_num)},
				{"pos": Vector2(430.0, 425.0), "item": LootGenerator.generate_relic(map_num)},
			]
		for spec in drop_specs:
			var drop := LootDrop.new()
			drop.position = spec["pos"]
			drop.setup(spec["item"], true)
			drops_container.add_child(drop)

	# 3. Wild Animal Encounters with well-spaced territories
	if enemies_container != null:
		var encounters: Array[Dictionary] = [
			{"pos": Vector2(210.0, 305.0), "type": Enemy.Archetype.FOX},
			{"pos": Vector2(650.0, 295.0), "type": Enemy.Archetype.BADGER},
			{"pos": Vector2(430.0, 165.0), "type": Enemy.Archetype.BOAR_BOSS},
		]
		for enc in encounters:
			var e := Enemy.new()
			var pos: Vector2 = enc["pos"]
			var e_type: Enemy.Archetype = enc["type"]
			e.set_home_pos(pos)
			e.setup(e_type, map_num, false)
			if e_type == Enemy.Archetype.BOAR_BOSS and boss_hp_cb.is_valid():
				e.boss_hp_changed.connect(boss_hp_cb)
			enemies_container.add_child(e)

	return {
		"enemy_count": 3,
		"boss_name": "BOSS: DZIKI KNUR",
	}
