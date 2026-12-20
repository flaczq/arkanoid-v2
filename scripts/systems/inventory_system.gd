class_name InventorySystem
extends Node

signal inventory_changed
signal stats_changed(stats: HeroStats)
signal item_picked_up(item: ItemData, slot_idx: int)
signal stash_overflow_salvaged(item: ItemData, shards: int)
signal shards_changed(amount: int)
signal cells_unlocked(new_cells: Array[Vector2i])
signal combo_activated(combo_name: String)
signal skills_changed(skills: Dictionary)
signal relic_triggered(item: ItemData, amp: float, combo_ids: Array)
signal gear_triggered(gear_key: String)
signal sweep_updated(progress: float)

enum SweepPhase { ARRANGE, SWEEP }

const GRID_COLS: int = 6
const GRID_ROWS: int = 5
const GRID_CELLS: int = 30
const STASH_SIZE: int = 7
const ARRANGE_DURATION: float = 3.2
const SWEEP_DURATION: float = 2.2

const STARTER_CELLS: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
	Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
	Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3),
	Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
]

const UNLOCK_ORDER: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(5, 1), Vector2i(0, 2), Vector2i(5, 2),
	Vector2i(0, 3), Vector2i(5, 3), Vector2i(0, 4), Vector2i(5, 4),
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	Vector2i(4, 0), Vector2i(5, 0),
]

const GEAR_KEYS: Array[String] = ["helm", "weapon", "armor", "offhand", "boots"]

var unlocked_cells: Array[bool] = []
var gear_slots: Dictionary = {"helm": null, "weapon": null, "armor": null, "offhand": null, "boots": null}
var placed_items: Array[Dictionary] = [] # {"item": ItemData, "pos": Vector2i} (Relics only)
var stash: Array = [] # size STASH_SIZE (ItemData or null)
var shop_offers: Array[Dictionary] = []

var stats: HeroStats = HeroStats.new()
var runic_shards: int = 0
var current_map_level: int = 1
var character_id: String = "chicken"
var acquired_skills: Dictionary = {}
var _known_combo_names: Dictionary = {}

# 2-Phase Bazaar Sweep-Line state
var sweep_phase: int = SweepPhase.ARRANGE
var phase_timer: float = 0.0
var sweep_progress: float = 0.0
var sweep_active: bool = false
var turn_locked: bool = false
var triggered_this_cycle: Dictionary = {}


func _init() -> void:
	_clear_storage()


static func gear_key_for_slot(slot_type: ItemData.SlotType) -> String:
	match slot_type:
		ItemData.SlotType.HELM:
			return "helm"
		ItemData.SlotType.WEAPON:
			return "weapon"
		ItemData.SlotType.ARMOR:
			return "armor"
		ItemData.SlotType.OFFHAND:
			return "offhand"
		ItemData.SlotType.BOOTS:
			return "boots"
	return ""


func _get_starter_cells_for_character(_char_id: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(STARTER_CELLS.duplicate())
	return cells


func _clear_storage() -> void:
	unlocked_cells.clear()
	unlocked_cells.resize(GRID_CELLS)
	for i in GRID_CELLS:
		unlocked_cells[i] = false
	for c: Vector2i in _get_starter_cells_for_character(character_id):
		if c.x >= 0 and c.x < GRID_COLS and c.y >= 0 and c.y < GRID_ROWS:
			unlocked_cells[c.y * GRID_COLS + c.x] = true

	gear_slots = {"helm": null, "weapon": null, "armor": null, "offhand": null, "boots": null}
	placed_items.clear()
	stash.clear()
	stash.resize(STASH_SIZE)
	for i in STASH_SIZE:
		stash[i] = null
	shop_offers.clear()
	acquired_skills.clear()
	_known_combo_names.clear()
	sweep_phase = SweepPhase.ARRANGE
	phase_timer = 0.0
	sweep_progress = 0.0
	sweep_active = false
	turn_locked = false
	triggered_this_cycle.clear()
	_recalculate_stats(false)


func reset_with_starters() -> void:
	_clear_storage()
	runic_shards = 0
	current_map_level = 1

	var sword := LootGenerator.create_tutorial_sword()
	placed_items.append({"item": sword, "pos": Vector2i(2, 2)})
	var whet := LootGenerator.create_tutorial_whetstone()
	placed_items.append({"item": whet, "pos": Vector2i(3, 2)})
	stash[0] = LootGenerator.create_tutorial_flint()

	_recalculate_stats(false)
	inventory_changed.emit()
	stats_changed.emit(stats)
	shards_changed.emit(runic_shards)
	skills_changed.emit(acquired_skills)
	sweep_updated.emit(0.0)


func is_cell_in_shape(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS


func get_shape_cell_count() -> int:
	return GRID_CELLS


func is_cell_unlocked(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.x >= GRID_COLS or cell.y < 0 or cell.y >= GRID_ROWS:
		return false
	return unlocked_cells[cell.y * GRID_COLS + cell.x]


func get_unlocked_count() -> int:
	var cnt: int = 0
	for b: bool in unlocked_cells:
		if b:
			cnt += 1
	return cnt


func unlock_next_cells(count: int = 2) -> Array[Vector2i]:
	var newly_unlocked: Array[Vector2i] = []
	for cell: Vector2i in UNLOCK_ORDER:
		if newly_unlocked.size() >= count:
			break
		if not is_cell_unlocked(cell):
			unlocked_cells[cell.y * GRID_COLS + cell.x] = true
			newly_unlocked.append(cell)
	if not newly_unlocked.is_empty():
		_recalculate_stats(true)
		cells_unlocked.emit(newly_unlocked)
		inventory_changed.emit()
		stats_changed.emit(stats)
	return newly_unlocked


# --- Paper-Doll Gear ---

func get_gear(gear_key: String) -> ItemData:
	return gear_slots.get(gear_key, null) as ItemData


func equip_gear(item: ItemData) -> ItemData:
	if item == null or not item.is_gear():
		return null
	var gkey: String = gear_key_for_slot(item.slot_type)
	if gkey.is_empty():
		return null
	var prev: ItemData = gear_slots.get(gkey, null) as ItemData
	gear_slots[gkey] = item
	_on_grid_mutated()
	return prev


func unequip_gear(gear_key: String) -> ItemData:
	var prev: ItemData = gear_slots.get(gear_key, null) as ItemData
	if prev == null:
		return null
	gear_slots[gear_key] = null
	_on_grid_mutated()
	return prev


func notify_gear_used(gear_key: String) -> void:
	gear_triggered.emit(gear_key)


# --- Sweep-Line & Turn Lock (Disabled: real-time passive backpack) ---

func get_active_sweep_cols() -> int:
	return GRID_COLS


func get_sweep_col_f() -> float:
	return 0.0


func is_backpack_locked() -> bool:
	return turn_locked


func get_arrange_progress() -> float:
	return 1.0


func is_item_locked_by_sweep(_item: ItemData, _pos: Vector2i) -> bool:
	return false


func mark_item_spent_if_behind_sweep(_item: ItemData, _pos: Vector2i) -> void:
	pass


func reset_sweep_cycle() -> void:
	pass


func step_sweep(_sim_dt: float, _is_combat: bool) -> void:
	pass


func get_ordered_placed_entries() -> Array[Dictionary]:
	var ordered: Array[Dictionary] = placed_items.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector2i = a.get("pos", Vector2i.ZERO)
		var pb: Vector2i = b.get("pos", Vector2i.ZERO)
		if pa.x != pb.x:
			return pa.x < pb.x
		return pa.y < pb.y
	)
	return ordered


func set_turn_lock(locked: bool, _highlight_col: float = -1.0) -> void:
	turn_locked = locked


func build_salvo_queue() -> Array[Dictionary]:
	var ordered: Array[Dictionary] = placed_items.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector2i = a.get("pos", Vector2i.ZERO)
		var pb: Vector2i = b.get("pos", Vector2i.ZERO)
		if pa.y != pb.y:
			return pa.y < pb.y
		return pa.x < pb.x
	)

	var queue: Array[Dictionary] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	for entry: Dictionary in ordered:
		var item: ItemData = entry.get("item", null) as ItemData
		if item == null:
			continue
		var pos: Vector2i = entry.get("pos", Vector2i.ZERO)

		var neighbor_items: Dictionary = {}
		for cell: Vector2i in item.get_footprint_cells(pos):
			for d: Vector2i in dirs:
				var other_entry: Dictionary = get_entry_at_cell(cell + d)
				if other_entry.is_empty():
					continue
				var other_item: ItemData = other_entry.get("item", null) as ItemData
				if other_item == null or other_item == item:
					continue
				neighbor_items[other_item] = true
		var neighbors: int = neighbor_items.size()

		var kind: String = "basic"
		var label: String = "Bazowa"
		var color: Color = Color(0.98, 0.88, 0.42)
		var dmg_base: float = 1.2
		var max_bounces: int = 6
		var speed_mult: float = 1.0
		var pierce: int = 0
		var shield_on_fire: int = 0
		var heal_on_fire: float = 0.0
		var splash_radius: float = 0.0

		match item.slot_type:
			ItemData.SlotType.WEAPON, ItemData.SlotType.DAGGER:
				kind = "blade"
				label = "Ostra"
				color = Color(0.95, 0.78, 0.25)
				dmg_base = 2.0
				max_bounces = 6
				speed_mult = 1.05
				pierce = 1 if item.slot_type == ItemData.SlotType.DAGGER else 0
			ItemData.SlotType.FLINT:
				kind = "ember"
				label = "Żar"
				color = Color(1.0, 0.45, 0.18)
				dmg_base = 1.6
				max_bounces = 5
				speed_mult = 1.0
				splash_radius = 75.0
			ItemData.SlotType.WHETSTONE:
				kind = "heavy"
				label = "Kamyk"
				color = Color(0.75, 0.80, 0.88)
				dmg_base = 2.4
				max_bounces = 8
				speed_mult = 0.92
			ItemData.SlotType.ARMOR, ItemData.SlotType.HELM, ItemData.SlotType.OFFHAND, ItemData.SlotType.BUCKLER:
				kind = "shield"
				label = "Tarczowa"
				color = Color(0.32, 0.72, 0.98)
				dmg_base = 1.3
				max_bounces = 6
				speed_mult = 1.0
				shield_on_fire = 1
			ItemData.SlotType.BOOTS, ItemData.SlotType.ROPE, ItemData.SlotType.CARROT:
				kind = "swift"
				label = "Szybka"
				color = Color(0.38, 0.86, 0.46)
				dmg_base = 1.4
				max_bounces = 9
				speed_mult = 1.25
			ItemData.SlotType.HERB:
				kind = "vital"
				label = "Ziołowa"
				color = Color(0.45, 0.95, 0.72)
				dmg_base = 1.3
				max_bounces = 6
				speed_mult = 1.0
				heal_on_fire = 1.0
			ItemData.SlotType.RING:
				kind = "arcane"
				label = "Runiczna"
				color = Color(0.76, 0.48, 0.98)
				dmg_base = 1.8
				max_bounces = 7
				speed_mult = 1.1
				pierce = 1

		var damage: float = dmg_base * (1.0 + 0.20 * float(neighbors)) * (1.0 + 0.20 * float(item.rarity))
		max_bounces += neighbors

		queue.append({
			"kind": kind,
			"label": label,
			"color": color,
			"damage": damage,
			"max_bounces": max_bounces,
			"speed_mult": speed_mult,
			"pierce": pierce,
			"shield_on_fire": shield_on_fire,
			"heal_on_fire": heal_on_fire,
			"splash_radius": splash_radius,
			"neighbors": neighbors,
			"source_name": item.display_name,
		})

	queue.append({
		"kind": "basic",
		"label": "Bazowa",
		"color": Color(0.98, 0.88, 0.42),
		"damage": 1.2,
		"max_bounces": 6,
		"speed_mult": 1.0,
		"pierce": 0,
		"shield_on_fire": 0,
		"heal_on_fire": 0.0,
		"splash_radius": 0.0,
		"neighbors": 0,
		"source_name": "Wyrzutnia",
	})
	return queue


func trigger_single_entry(entry: Dictionary) -> void:
	var item: ItemData = entry.get("item", null) as ItemData
	if item == null:
		return
	var amp: float = float(stats.relic_amps.get(item.id, 1.0))
	var cids: Array = stats.relic_combo_ids.get(item.id, [])
	relic_triggered.emit(item, amp, cids)


# --- Relic Backpack Grid ---

func get_entry_at_cell(cell: Vector2i) -> Dictionary:
	for entry: Dictionary in placed_items:
		var item: ItemData = entry.get("item", null) as ItemData
		if item == null:
			continue
		var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
		if cell in item.get_footprint_cells(pos):
			return entry
	return {}


func get_entry_for_item(item: ItemData) -> Dictionary:
	if item == null:
		return {}
	for entry: Dictionary in placed_items:
		if entry.get("item", null) == item:
			return entry
	return {}


func get_overlapping_entries(pos: Vector2i, sz: Vector2i, ignore_item: ItemData = null) -> Array[Dictionary]:
	var overlaps: Array[Dictionary] = []
	var seen: Dictionary = {}
	for dy in sz.y:
		for dx in sz.x:
			var cell := Vector2i(pos.x + dx, pos.y + dy)
			var entry: Dictionary = get_entry_at_cell(cell)
			if entry.is_empty():
				continue
			var other: ItemData = entry.get("item", null) as ItemData
			if other == null or other == ignore_item or seen.has(other):
				continue
			seen[other] = true
			overlaps.append(entry)
	return overlaps


func can_place_on_grid(item: ItemData, pos: Vector2i, ignore_item: ItemData = null) -> Dictionary:
	if item == null:
		return {"valid": false, "swap_entry": {}, "reason": "null", "conflict_entry": {}}
	var sz: Vector2i = item.get_grid_size()
	for dy in sz.y:
		for dx in sz.x:
			var cell := Vector2i(pos.x + dx, pos.y + dy)
			if not is_cell_unlocked(cell):
				return {"valid": false, "swap_entry": {}, "reason": "locked", "conflict_entry": {}}
	var overlaps: Array[Dictionary] = get_overlapping_entries(pos, sz, ignore_item)
	if overlaps.size() > 1:
		return {"valid": false, "swap_entry": {}, "reason": "overlap", "conflict_entry": {}}
	var swap_entry: Dictionary = overlaps[0] if overlaps.size() == 1 else {}
	return {"valid": true, "swap_entry": swap_entry, "reason": "swap" if not swap_entry.is_empty() else "place", "conflict_entry": {}}


func place_on_grid(item: ItemData, pos: Vector2i) -> ItemData:
	var check: Dictionary = can_place_on_grid(item, pos, item)
	if not bool(check.get("valid", false)):
		return null
	remove_from_grid(item)
	var swapped: ItemData = null
	var swap_entry: Dictionary = check.get("swap_entry", {})
	if not swap_entry.is_empty():
		swapped = swap_entry.get("item", null) as ItemData
		if swapped != null:
			remove_from_grid(swapped)
	placed_items.append({"item": item, "pos": pos})
	_on_grid_mutated()
	return swapped


func remove_from_grid(item: ItemData) -> bool:
	if item == null:
		return false
	for i in range(placed_items.size() - 1, -1, -1):
		if placed_items[i].get("item", null) == item:
			placed_items.remove_at(i)
			_on_grid_mutated()
			return true
	return false


func rotate_placed_item_in_place(item: ItemData) -> bool:
	if is_backpack_locked():
		return false
	var entry: Dictionary = get_entry_for_item(item)
	if entry.is_empty():
		return false
	var orig_pos: Vector2i = entry.get("pos", Vector2i.ZERO)
	var orig_rot: int = item.rotation
	item.rotate_cw()
	for offset: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		var test_pos: Vector2i = orig_pos + offset
		var check: Dictionary = can_place_on_grid(item, test_pos, item)
		if bool(check.get("valid", false)) and (check.get("swap_entry", {}) as Dictionary).is_empty():
			entry["pos"] = test_pos
			_on_grid_mutated()
			return true
	item.rotation = orig_rot
	return false


func auto_place_from_stash(stash_idx: int) -> bool:
	if stash_idx < 0 or stash_idx >= STASH_SIZE:
		return false
	var item: ItemData = stash[stash_idx] as ItemData
	if item == null or is_backpack_locked():
		return false

	var orig_rot: int = item.rotation
	for try_rot in 2:
		if try_rot == 1:
			item.rotate_cw()
		for r in GRID_ROWS:
			for c in GRID_COLS:
				var pos := Vector2i(c, r)
				var check: Dictionary = can_place_on_grid(item, pos)
				if bool(check.get("valid", false)) and (check.get("swap_entry", {}) as Dictionary).is_empty():
					stash[stash_idx] = null
					placed_items.append({"item": item, "pos": pos})
					_on_grid_mutated()
					return true
	item.rotation = orig_rot
	return false


func move_grid_item_to_stash(item: ItemData) -> bool:
	if item == null or is_backpack_locked():
		return false
	var idx: int = find_first_empty_stash_slot()
	if idx == -1:
		return false
	if not remove_from_grid(item):
		return false
	stash[idx] = item
	inventory_changed.emit()
	return true


# --- Stash ---

func get_stash_item(idx: int) -> ItemData:
	if idx < 0 or idx >= STASH_SIZE:
		return null
	return stash[idx] as ItemData


func take_from_stash(idx: int) -> ItemData:
	if idx < 0 or idx >= STASH_SIZE:
		return null
	var item: ItemData = stash[idx] as ItemData
	if item == null:
		return null
	stash[idx] = null
	inventory_changed.emit()
	return item


func place_in_stash_slot(item: ItemData, idx: int) -> ItemData:
	if item == null or idx < 0 or idx >= STASH_SIZE:
		return null
	var prev: ItemData = stash[idx] as ItemData
	stash[idx] = item
	inventory_changed.emit()
	return prev


func add_to_stash(item: ItemData) -> bool:
	if item == null:
		return false
	var idx: int = find_first_empty_stash_slot()
	if idx != -1:
		stash[idx] = item
		item_picked_up.emit(item, idx)
		inventory_changed.emit()
		return true
	var val: int = get_salvage_value(item)
	add_shards(val)
	stash_overflow_salvaged.emit(item, val)
	return false


func find_first_empty_stash_slot() -> int:
	for i in STASH_SIZE:
		if stash[i] == null:
			return i
	return -1


func get_stash_count() -> int:
	var count: int = 0
	for item_variant in stash:
		if item_variant != null:
			count += 1
	return count


func add_shards(amount: int) -> void:
	if amount <= 0:
		return
	runic_shards += amount
	shards_changed.emit(runic_shards)


func get_salvage_value(item: ItemData) -> int:
	if item == null:
		return 0
	match item.rarity:
		ItemData.Rarity.NORMAL:
			return 3
		ItemData.Rarity.MAGIC:
			return 6
		ItemData.Rarity.RARE:
			return 14
		ItemData.Rarity.UNIQUE:
			return 28
	return 3


func upgrade_random_placed_item() -> ItemData:
	var candidates: Array[ItemData] = []
	for entry: Dictionary in placed_items:
		var it: ItemData = entry.get("item", null) as ItemData
		if it != null and int(it.rarity) < int(ItemData.Rarity.UNIQUE):
			candidates.append(it)
	if candidates.is_empty():
		for st_var in stash:
			var it: ItemData = st_var as ItemData
			if it != null and int(it.rarity) < int(ItemData.Rarity.UNIQUE):
				candidates.append(it)
	if candidates.is_empty():
		return null
	var chosen: ItemData = candidates[randi() % candidates.size()]
	LootGenerator.upgrade_item_rarity(chosen)
	_on_grid_mutated()
	return chosen


func add_skill(skill_id: String) -> int:
	var new_rank: int = int(acquired_skills.get(skill_id, 0)) + 1
	acquired_skills[skill_id] = new_rank
	_recalculate_stats(true)
	stats_changed.emit(stats)
	skills_changed.emit(acquired_skills)
	inventory_changed.emit()
	return new_rank


func get_skill_rank(skill_id: String) -> int:
	return int(acquired_skills.get(skill_id, 0))


func _on_grid_mutated() -> void:
	_recalculate_stats(true)
	stats_changed.emit(stats)
	inventory_changed.emit()


func _recalculate_stats(emit_new_combos: bool) -> void:
	stats.recalculate_from_loadout(gear_slots, placed_items, acquired_skills)
	var current_names: Dictionary = {}
	for c: Dictionary in stats.active_combos:
		var cname: String = str(c.get("name", ""))
		current_names[cname] = true
		if emit_new_combos and not _known_combo_names.has(cname):
			combo_activated.emit(cname)
	_known_combo_names = current_names
