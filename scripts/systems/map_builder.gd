class_name MapBuilder
extends RefCounted

const ARENA_WIDTH: float = 860.0
const ROOM_STEP_Y: float = 580.0
const TOTAL_ROOMS: int = 3
const LEVEL_TOTAL_ROOMS: int = 3
const CRATE_SIZE: Vector2 = Vector2(72.0, 72.0)


static func get_room_title(map_num: int) -> String:
	match map_num:
		1:
			return "POKÓJ 1/3 • WEJŚCIE NA POLANĘ"
		2:
			return "POKÓJ 2/3 • CIENISTY ZAGAJNIK"
		3:
			return "POKÓJ 3/3 • SANKTUARIUM GOLEMA"
		_:
			return "POKÓJ %d • TRYB NIESKOŃCZONY" % map_num

const SEAL_PALETTE: Array[Color] = [
	Color("#8C643C"),
	Color("#7D5632"),
	Color("#6B6052"),
	Color("#7D5632"),
]
const TREASURE_COLOR: Color = Color("#B38222")
const ARMORED_COLOR: Color = Color("#5D6878")
const EXPLOSIVE_COLOR: Color = Color("#8C3830")


static func _spawn_brick(container: Node2D, pos: Vector2, sz: Vector2, hp: float, p_type: Brick.BrickType, col: Color, score_val: int) -> Brick:
	var b := Brick.new()
	b.position = pos
	b.setup(sz, hp, p_type, col, score_val)
	container.add_child(b)
	return b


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


static func build_arkanoid_map(map_num: int, bounds: Rect2, mod: MapModifier = null) -> Dictionary:
	var bricks: Array[Brick] = []
	var enemies: Array[Enemy] = []
	var trees: Array[ForestTree] = []

	var rate_mult: float = 1.0 + float(maxi(0, map_num - 2)) * 0.06
	var patrol_min: float = bounds.position.x + 48.0
	var patrol_max: float = bounds.end.x - 48.0
	var is_boss_map: bool = map_num >= 2 and (map_num % 2 == 0 or map_num % 3 == 0)
	var hp_mult: float = mod.brick_hp_mult if mod != null else 1.0
	var extra_sentinels: int = mod.extra_sentinels if mod != null else 0
	var extra_explosives: int = mod.extra_explosives if mod != null else 0
	var extra_bumpers: int = mod.extra_bumpers if mod != null else 0

	var brick_w: float = 104.0 if map_num == 1 else 88.0
	var brick_h: float = 34.0
	var gap_x: float = 14.0 if map_num == 1 else 12.0
	var gap_y: float = 14.0
	var start_y: float = bounds.position.y + 132.0
	var rows: int = 2 if map_num == 1 else (3 if map_num <= 3 else clampi(2 + int(float(map_num) / 2.0), 3, 4))

	if map_num == 1:
		# POKÓJ 1/3: Wejście na Polanę
		var r1_trees: Array[Vector2] = [
			Vector2(bounds.position.x + 88.0, bounds.position.y + 84.0),
			Vector2(bounds.end.x - 88.0, bounds.position.y + 88.0),
		]
		for t_pos: Vector2 in r1_trees:
			var tree := ForestTree.new()
			tree.position = t_pos
			trees.append(tree)

		var r1_enemies: Array[Vector2] = [
			Vector2(bounds.position.x + 135.0, bounds.position.y + 86.0),
			Vector2(bounds.end.x - 135.0, bounds.position.y + 86.0),
		]
		for pos: Vector2 in r1_enemies:
			var e := Enemy.new()
			e.position = pos
			e.patrol_min_x = patrol_min
			e.patrol_max_x = patrol_max
			e.fire_rate_mult = rate_mult
			e.setup(Enemy.Archetype.FOX, map_num, true)
			e.max_hp = 4.0
			e.hp = 4.0
			enemies.append(e)

		var cols_r1: int = 5
		var total_w_r1: float = float(cols_r1) * brick_w + float(cols_r1 - 1) * gap_x
		var start_x_r1: float = bounds.position.x + (bounds.size.x - total_w_r1) * 0.5 + brick_w * 0.5
		for r in 2:
			for c in cols_r1:
				var bx: float = start_x_r1 + float(c) * (brick_w + gap_x)
				var by: float = start_y + float(r) * (brick_h + gap_y)
				var b_type: Brick.BrickType = Brick.BrickType.NORMAL
				var b_hp: float = 2.0 * hp_mult
				var b_col: Color = SEAL_PALETTE[(r + c + map_num) % SEAL_PALETTE.size()]
				var b_score: int = 120
				if r == 0 and c == 2:
					b_type = Brick.BrickType.TREASURE
					b_col = TREASURE_COLOR
					b_score = 200
				elif r == 1 and c == 2:
					b_type = Brick.BrickType.EXPLOSIVE
					b_hp = 1.0 * hp_mult
					b_col = EXPLOSIVE_COLOR
					b_score = 150
				var b := Brick.new()
				b.position = Vector2(bx, by)
				b.setup(Vector2(brick_w, brick_h), b_hp, b_type, b_col, b_score)
				if b_type == Brick.BrickType.TREASURE:
					b.guaranteed_drop = LootGenerator.generate_item(map_num, ItemData.Rarity.MAGIC)
				bricks.append(b)
	elif map_num == 2:
		# POKÓJ 2/3: Cienisty Zagajnik
		var r2_trees: Array[Vector2] = [
			Vector2(bounds.position.x + 84.0, bounds.position.y + 84.0),
			Vector2(bounds.end.x - 84.0, bounds.position.y + 88.0),
			Vector2(bounds.position.x + 74.0, bounds.position.y + 275.0),
		]
		for t_pos: Vector2 in r2_trees:
			var tree := ForestTree.new()
			tree.position = t_pos
			trees.append(tree)

		var r2_specs: Array[Dictionary] = [
			{"pos": Vector2(bounds.position.x + 132.0, bounds.position.y + 86.0), "type": Enemy.Archetype.FOX, "hp": 6.0},
			{"pos": Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y + 82.0), "type": Enemy.Archetype.BADGER, "hp": 9.0},
			{"pos": Vector2(bounds.end.x - 132.0, bounds.position.y + 86.0), "type": Enemy.Archetype.FOX, "hp": 6.0},
		]
		for spec: Dictionary in r2_specs:
			var e := Enemy.new()
			e.position = spec["pos"]
			e.patrol_min_x = patrol_min
			e.patrol_max_x = patrol_max
			e.fire_rate_mult = rate_mult
			e.setup(spec["type"], map_num, false)
			e.max_hp = float(spec["hp"])
			e.hp = float(spec["hp"])
			enemies.append(e)

		var cols_r2: int = 6
		var total_w_r2: float = float(cols_r2) * brick_w + float(cols_r2 - 1) * gap_x
		var start_x_r2: float = bounds.position.x + (bounds.size.x - total_w_r2) * 0.5 + brick_w * 0.5
		# Fort layout (14 bricks, 3 rows, center open for bounce corridors)
		var fort_cells: Array[Dictionary] = [
			# Row 0 (6 bricks)
			{"r": 0, "c": 0, "type": Brick.BrickType.ARMORED, "hp": 5.0, "score": 180},
			{"r": 0, "c": 1, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 0, "c": 2, "type": Brick.BrickType.TREASURE, "hp": 3.0, "score": 240},
			{"r": 0, "c": 3, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 0, "c": 4, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 0, "c": 5, "type": Brick.BrickType.ARMORED, "hp": 5.0, "score": 180},
			# Row 1 (4 bricks — center open)
			{"r": 1, "c": 0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 1, "c": 1, "type": Brick.BrickType.EXPLOSIVE, "hp": 1.0, "score": 160},
			{"r": 1, "c": 4, "type": Brick.BrickType.EXPLOSIVE, "hp": 1.0, "score": 160},
			{"r": 1, "c": 5, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			# Row 2 (4 bricks — center open)
			{"r": 2, "c": 0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 2, "c": 1, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 2, "c": 4, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
			{"r": 2, "c": 5, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 140},
		]
		for cell: Dictionary in fort_cells:
			var r: int = int(cell["r"])
			var c: int = int(cell["c"])
			var b_type: Brick.BrickType = cell["type"]
			var b_col: Color = SEAL_PALETTE[(r + c + map_num) % SEAL_PALETTE.size()]
			if b_type == Brick.BrickType.ARMORED:
				b_col = ARMORED_COLOR
			elif b_type == Brick.BrickType.EXPLOSIVE:
				b_col = EXPLOSIVE_COLOR
			elif b_type == Brick.BrickType.TREASURE:
				b_col = TREASURE_COLOR
			var b := Brick.new()
			b.position = Vector2(start_x_r2 + float(c) * (brick_w + gap_x), start_y + float(r) * (brick_h + gap_y))
			b.setup(Vector2(brick_w, brick_h), float(cell["hp"]) * hp_mult, b_type, b_col, int(cell["score"]))
			if b_type == Brick.BrickType.TREASURE:
				b.guaranteed_drop = LootGenerator.generate_item(map_num, ItemData.Rarity.RARE)
			bricks.append(b)
	elif map_num == 3:
		# POKÓJ 3/3: Sanktuarium Golema (Finał Poziomu 1)
		start_y = bounds.position.y + 138.0
		var r3_trees: Array[Vector2] = [
			Vector2(bounds.position.x + 84.0, bounds.position.y + 88.0),
			Vector2(bounds.end.x - 84.0, bounds.position.y + 88.0),
		]
		for t_pos: Vector2 in r3_trees:
			var tree := ForestTree.new()
			tree.position = t_pos
			trees.append(tree)

		var r3_specs: Array[Dictionary] = [
			{"pos": Vector2(bounds.position.x + 132.0, bounds.position.y + 90.0), "type": Enemy.Archetype.FOX, "hp": 7.0},
			{"pos": Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y + 84.0), "type": Enemy.Archetype.BOAR_BOSS, "hp": 24.0},
			{"pos": Vector2(bounds.end.x - 132.0, bounds.position.y + 90.0), "type": Enemy.Archetype.FOX, "hp": 7.0},
		]
		for spec: Dictionary in r3_specs:
			var e := Enemy.new()
			e.position = spec["pos"]
			e.patrol_min_x = patrol_min
			e.patrol_max_x = patrol_max
			e.fire_rate_mult = rate_mult
			e.setup(spec["type"], map_num, false)
			e.max_hp = float(spec["hp"])
			e.hp = float(spec["hp"])
			enemies.append(e)

		# 12 bricks in a V-shield formation in front of the boss
		var cx: float = bounds.position.x + bounds.size.x * 0.5
		var step_x: float = brick_w + gap_x
		var step_y: float = brick_h + gap_y
		var v_cells: Array[Dictionary] = [
			# Row 0 (wings + treasure core): 5 bricks
			{"r": 0, "cx": -3.0, "type": Brick.BrickType.EXPLOSIVE, "hp": 1.0, "score": 180},
			{"r": 0, "cx": -2.0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 160},
			{"r": 0, "cx": 0.0, "type": Brick.BrickType.TREASURE, "hp": 3.0, "score": 260},
			{"r": 0, "cx": 2.0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 160},
			{"r": 0, "cx": 3.0, "type": Brick.BrickType.EXPLOSIVE, "hp": 1.0, "score": 180},
			# Row 1 (inner V flanks): 4 bricks
			{"r": 1, "cx": -2.0, "type": Brick.BrickType.ARMORED, "hp": 5.0, "score": 200},
			{"r": 1, "cx": -1.0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 160},
			{"r": 1, "cx": 1.0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 160},
			{"r": 1, "cx": 2.0, "type": Brick.BrickType.ARMORED, "hp": 5.0, "score": 200},
			# Row 2 (V shield tip): 3 bricks
			{"r": 2, "cx": -1.0, "type": Brick.BrickType.ARMORED, "hp": 5.0, "score": 200},
			{"r": 2, "cx": 0.0, "type": Brick.BrickType.NORMAL, "hp": 3.0, "score": 160},
			{"r": 2, "cx": 1.0, "type": Brick.BrickType.ARMORED, "hp": 5.0, "score": 200},
		]
		for i in v_cells.size():
			var cell: Dictionary = v_cells[i]
			var r: int = int(cell["r"])
			var off_x: float = float(cell["cx"])
			var b_type: Brick.BrickType = cell["type"]
			var b_col: Color = SEAL_PALETTE[(r + i + map_num) % SEAL_PALETTE.size()]
			if b_type == Brick.BrickType.ARMORED:
				b_col = ARMORED_COLOR
			elif b_type == Brick.BrickType.EXPLOSIVE:
				b_col = EXPLOSIVE_COLOR
			elif b_type == Brick.BrickType.TREASURE:
				b_col = TREASURE_COLOR
			var b := Brick.new()
			b.position = Vector2(cx + off_x * step_x, start_y + float(r) * step_y)
			b.setup(Vector2(brick_w, brick_h), float(cell["hp"]) * hp_mult, b_type, b_col, int(cell["score"]))
			if b_type == Brick.BrickType.TREASURE:
				b.guaranteed_drop = LootGenerator.generate_item(map_num, ItemData.Rarity.RARE)
			bricks.append(b)
	else:
		# Endless mode (map_num >= 4)
		var enemy_count: int = clampi(2 + int(float(map_num) / 2.0), 2, 4) + extra_sentinels
		var enemy_y_base: float = bounds.position.y + (76.0 if is_boss_map else 56.0)
		for i in enemy_count:
			var t: float = float(i + 1) / float(enemy_count + 1)
			var ex: float = lerpf(bounds.position.x + 60.0, bounds.end.x - 60.0, t)
			var ey: float = enemy_y_base + float(i % 2) * 22.0
			var e_type: Enemy.Archetype = Enemy.Archetype.FOX
			if is_boss_map and i == int(float(enemy_count) / 2.0):
				e_type = Enemy.Archetype.BOAR_BOSS
				ey = enemy_y_base + 8.0
			elif i % 2 == 1:
				e_type = Enemy.Archetype.BADGER

			var e := Enemy.new()
			e.position = Vector2(ex, ey)
			e.patrol_min_x = patrol_min
			e.patrol_max_x = patrol_max
			e.fire_rate_mult = rate_mult
			e.setup(e_type, map_num, false)
			enemies.append(e)

		var cols: int = clampi(5 + int(float(map_num) / 2.0), 6, 7)
		var total_w: float = float(cols) * brick_w + float(cols - 1) * gap_x
		var start_x: float = bounds.position.x + (bounds.size.x - total_w) * 0.5 + brick_w * 0.5
		var base_hp: float = float(clampi(2 + int(float(map_num) / 2.0), 2, 4))
		var armored_hp: float = base_hp + 2.0

		for r in rows:
			for c in cols:
				var bx: float = start_x + float(c) * (brick_w + gap_x)
				var by: float = start_y + float(r) * (brick_h + gap_y)
				var b_type: Brick.BrickType = Brick.BrickType.NORMAL
				var b_hp: float = base_hp
				var b_col: Color = SEAL_PALETTE[(r + c + map_num) % SEAL_PALETTE.size()]
				var b_score: int = 100 + map_num * 20

				var cell_hash: int = (r * 7 + c * 13 + map_num * 5) % 10
				if r == 0 and (c == 0 or c == cols - 1):
					b_type = Brick.BrickType.ARMORED
					b_hp = armored_hp
					b_col = ARMORED_COLOR
					b_score = 180
				elif cell_hash == 2:
					b_type = Brick.BrickType.TREASURE
					b_col = TREASURE_COLOR
					b_score = 220
				elif cell_hash == 6:
					b_type = Brick.BrickType.EXPLOSIVE
					b_hp = 1.0
					b_col = EXPLOSIVE_COLOR
					b_score = 160

				b_hp *= hp_mult
				var b := Brick.new()
				b.position = Vector2(bx, by)
				b.setup(Vector2(brick_w, brick_h), b_hp, b_type, b_col, b_score)
				if b_type == Brick.BrickType.TREASURE:
					b.guaranteed_drop = LootGenerator.generate_item(map_num, ItemData.Rarity.MAGIC)
				bricks.append(b)

		var tree_positions: Array[Vector2] = [
			Vector2(bounds.position.x + 76.0, bounds.position.y + 92.0),
			Vector2(bounds.end.x - 76.0, bounds.position.y + 98.0),
		]
		var mid_x: float = bounds.position.x + 68.0 if (map_num % 2 == 1) else bounds.end.x - 68.0
		tree_positions.append(Vector2(mid_x, bounds.position.y + 265.0))
		for t_pos: Vector2 in tree_positions:
			var tree := ForestTree.new()
			tree.position = t_pos
			trees.append(tree)

	# 2b. Extra sentinels modifier for curated rooms 1-3
	if map_num <= 3 and extra_sentinels > 0:
		for i in extra_sentinels:
			var t: float = float(i + 1) / float(extra_sentinels + 1)
			var ex: float = lerpf(bounds.position.x + 170.0, bounds.end.x - 170.0, t)
			var e := Enemy.new()
			e.position = Vector2(ex, bounds.position.y + 62.0)
			e.patrol_min_x = patrol_min
			e.patrol_max_x = patrol_max
			e.fire_rate_mult = rate_mult
			e.setup(Enemy.Archetype.FOX, map_num, map_num == 1)
			e.max_hp = 4.0 + float(map_num - 1) * 1.5
			e.hp = e.max_hp
			enemies.append(e)

	# 3. Modifier: convert normal bricks into extra explosives
	if extra_explosives > 0:
		var converted: int = 0
		for b: Brick in bricks:
			if converted >= extra_explosives:
				break
			if b.brick_type == Brick.BrickType.NORMAL:
				b.setup(Vector2(brick_w, brick_h), 1.0 * hp_mult, Brick.BrickType.EXPLOSIVE, EXPLOSIVE_COLOR, 160)
				converted += 1

	# 4. Modifier: add extra bumpers below the brick rows
	if extra_bumpers > 0:
		var bumper_y: float = start_y + float(rows) * (brick_h + gap_y) + 44.0
		for i in extra_bumpers:
			var t: float = float(i + 1) / float(extra_bumpers + 1)
			var bx: float = lerpf(bounds.position.x + 80.0, bounds.end.x - 80.0, t)
			var bumper := Brick.new()
			bumper.position = Vector2(bx, bumper_y)
			bumper.setup(Vector2(52.0, 52.0), 999.0, Brick.BrickType.BUMPER, Color(0.45, 0.56, 0.72), 0)
			bricks.append(bumper)

	return {
		"bricks": bricks,
		"enemies": enemies,
		"trees": trees,
	}
