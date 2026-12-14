class_name MapBuilder
extends RefCounted

const ARENA_WIDTH: float = 860.0
const ROOM_STEP_Y: float = 580.0
const TOTAL_ROOMS: int = 3
const CRATE_SIZE: Vector2 = Vector2(52.0, 52.0)

const SEAL_PALETTE: Array[Color] = [
	Color(0.56, 0.40, 0.26, 1.0),
	Color(0.62, 0.45, 0.29, 1.0),
	Color(0.50, 0.36, 0.24, 1.0),
	Color(0.66, 0.49, 0.32, 1.0),
]
const TREASURE_COLOR: Color = Color(0.72, 0.54, 0.22, 1.0)
const ARMORED_COLOR: Color = Color(0.38, 0.43, 0.54, 1.0)
const EXPLOSIVE_COLOR: Color = Color(0.66, 0.30, 0.26, 1.0)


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


static func build_room(
	map_num: int,
	room_idx: int,
	room_base_y: float,
	bricks_container: Node2D,
	enemies_container: Node2D,
	shoot_cb: Callable,
	boss_hp_cb: Callable
) -> Dictionary:
	var rate_mult: float = 1.0 + float(maxi(0, map_num - 2)) * 0.06
	var crate_hp: float = float(mini(6, 3 + int(maxi(0, map_num - 1) / 2)))
	var armored_hp: float = float(mini(6, 4 + int(maxi(0, map_num - 1) / 2)))
	var initial_drops: Array = []

	# Room 2 (top chamber): BOSS CHAMBER on EVERY level
	if room_idx >= TOTAL_ROOMS - 1:
		var boss := _spawn_enemy(
			enemies_container,
			Enemy.Archetype.CATHEDRAL_BOSS,
			Vector2(430.0, room_base_y + 185.0),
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

		_spawn_brick(bricks_container, Vector2(210.0, room_base_y + 325.0), CRATE_SIZE, armored_hp, Brick.BrickType.ARMORED, ARMORED_COLOR, 160)
		_spawn_brick(bricks_container, Vector2(650.0, room_base_y + 325.0), CRATE_SIZE, armored_hp, Brick.BrickType.ARMORED, ARMORED_COLOR, 160)

		return {
			"has_boss": true,
			"boss_name": "STRAŻNIK KATEDRY",
			"boss_hp": boss.max_hp,
			"initial_drops": initial_drops,
		}

	# Room 0: Calm opening encounter
	if room_idx == 0:
		if map_num == 1:
			initial_drops.append({
				"pos": Vector2(430.0, 440.0),
				"item": LootGenerator.create_tutorial_carrot(),
				"infinite": true,
			})
			_spawn_brick(bricks_container, Vector2(270.0, room_base_y + 310.0), CRATE_SIZE, 3.0, Brick.BrickType.NORMAL, SEAL_PALETTE[0], 120)
			_spawn_brick(bricks_container, Vector2(590.0, room_base_y + 310.0), CRATE_SIZE, 3.0, Brick.BrickType.NORMAL, SEAL_PALETTE[1], 120)
			_spawn_enemy(enemies_container, Enemy.Archetype.GARGOYLE_TURRET, Vector2(430.0, room_base_y + 185.0), 1, 0.80, shoot_cb, Callable(), true)
		else:
			var crate_count: int = 2 + (map_num % 2)
			var crate_xs: Array[float] = [230.0, 630.0] if crate_count == 2 else [195.0, 430.0, 665.0]
			for i in crate_xs.size():
				var btype: Brick.BrickType = Brick.BrickType.TREASURE if (i == 1 and crate_count == 3) else Brick.BrickType.NORMAL
				var bcol: Color = TREASURE_COLOR if btype == Brick.BrickType.TREASURE else SEAL_PALETTE[(map_num + i) % SEAL_PALETTE.size()]
				_spawn_brick(bricks_container, Vector2(crate_xs[i], room_base_y + 320.0), CRATE_SIZE, crate_hp, btype, bcol, 130)
			_spawn_enemy(enemies_container, Enemy.Archetype.GARGOYLE_TURRET, Vector2(285.0, room_base_y + 185.0), map_num, rate_mult, shoot_cb, Callable(), false)
			var second_type: Enemy.Archetype = Enemy.Archetype.RAMPART_SENTINEL if map_num >= 3 else Enemy.Archetype.GARGOYLE_TURRET
			_spawn_enemy(enemies_container, second_type, Vector2(575.0, room_base_y + 200.0), map_num, rate_mult, shoot_cb, Callable(), false)

		return {
			"has_boss": false,
			"boss_name": "",
			"boss_hp": 0.0,
			"initial_drops": initial_drops,
		}

	# Room 1: Mid-chamber encounter (2 enemies + 2-3 crates)
	if map_num == 1:
		var first_crate := _spawn_brick(bricks_container, Vector2(245.0, room_base_y + 325.0), CRATE_SIZE, 3.0, Brick.BrickType.NORMAL, SEAL_PALETTE[0], 130)
		first_crate.guaranteed_drop = LootGenerator.create_tutorial_rope()
		_spawn_brick(bricks_container, Vector2(615.0, room_base_y + 325.0), CRATE_SIZE, 3.0, Brick.BrickType.TREASURE, TREASURE_COLOR, 180)
		_spawn_enemy(enemies_container, Enemy.Archetype.GARGOYLE_TURRET, Vector2(290.0, room_base_y + 185.0), 1, 0.85, shoot_cb, Callable(), true)
		_spawn_enemy(enemies_container, Enemy.Archetype.GARGOYLE_TURRET, Vector2(570.0, room_base_y + 205.0), 1, 0.85, shoot_cb, Callable(), true)
	else:
		var mid_crates: int = 2 + ((map_num + 1) % 2)
		var mid_xs: Array[float] = [235.0, 625.0] if mid_crates == 2 else [190.0, 430.0, 670.0]
		for i in mid_xs.size():
			var btype: Brick.BrickType = Brick.BrickType.ARMORED if (map_num >= 3 and i == 0) else (Brick.BrickType.TREASURE if i == mid_xs.size() - 1 else Brick.BrickType.NORMAL)
			var bcol: Color = ARMORED_COLOR if btype == Brick.BrickType.ARMORED else (TREASURE_COLOR if btype == Brick.BrickType.TREASURE else SEAL_PALETTE[(map_num + i + 1) % SEAL_PALETTE.size()])
			var bhp: float = armored_hp if btype == Brick.BrickType.ARMORED else crate_hp
			_spawn_brick(bricks_container, Vector2(mid_xs[i], room_base_y + 325.0), CRATE_SIZE, bhp, btype, bcol, 140)
		_spawn_enemy(enemies_container, Enemy.Archetype.RAMPART_SENTINEL, Vector2(300.0, room_base_y + 185.0), map_num, rate_mult, shoot_cb, Callable(), false)
		_spawn_enemy(enemies_container, Enemy.Archetype.GARGOYLE_TURRET, Vector2(570.0, room_base_y + 200.0), map_num, rate_mult, shoot_cb, Callable(), false)

	return {
		"has_boss": false,
		"boss_name": "",
		"boss_hp": 0.0,
		"initial_drops": initial_drops,
	}


static func _spawn_brick(container: Node2D, pos: Vector2, sz: Vector2, hp: float, p_type: Brick.BrickType, col: Color, score_val: int) -> Brick:
	var b := Brick.new()
	b.position = pos
	b.setup(sz, hp, p_type, col, score_val)
	container.add_child(b)
	return b


static func _spawn_enemy(container: Node2D, e_type: Enemy.Archetype, pos: Vector2, wave_num: int, rate_mult: float, shoot_cb: Callable, boss_hp_cb: Callable, gentle: bool) -> Enemy:
	var e := Enemy.new()
	e.position = pos
	e.patrol_min_x = 120.0
	e.patrol_max_x = ARENA_WIDTH - 120.0
	e.fire_rate_mult = rate_mult
	e.setup(e_type, wave_num, gentle)
	if shoot_cb.is_valid():
		e.shoot_requested.connect(shoot_cb)
	if e_type == Enemy.Archetype.CATHEDRAL_BOSS and boss_hp_cb.is_valid():
		e.boss_hp_changed.connect(boss_hp_cb)
	container.add_child(e)
	return e
