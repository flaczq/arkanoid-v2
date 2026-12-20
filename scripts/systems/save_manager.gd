class_name SaveManager
extends RefCounted

const SAVE_PATH: String = "user://arpgnoid_v2_save.json"
const SAVE_VERSION: int = 12


static func save_game(map_num: int, score: int, hero_hp: float, inv: InventorySystem, art_style: String) -> void:
	if inv == null:
		return

	var unlocked_arr: Array = []
	for b: bool in inv.unlocked_cells:
		unlocked_arr.append(b)

	var gear_dict: Dictionary = {}
	for gkey: String in InventorySystem.GEAR_KEYS:
		var gitem: ItemData = inv.get_gear(gkey)
		if gitem != null:
			gear_dict[gkey] = gitem.to_dict()
		else:
			gear_dict[gkey] = null

	var placed_arr: Array = []
	for entry: Dictionary in inv.placed_items:
		var item: ItemData = entry.get("item", null) as ItemData
		if item == null:
			continue
		var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
		placed_arr.append({
			"item": item.to_dict(),
			"x": pos.x,
			"y": pos.y,
		})

	var stash_arr: Array = []
	for item_variant in inv.stash:
		var item: ItemData = item_variant as ItemData
		if item != null:
			stash_arr.append(item.to_dict())
		else:
			stash_arr.append(null)

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"map_num": map_num,
		"score": score,
		"hero_hp": hero_hp,
		"art_style": art_style,
		"runic_shards": inv.runic_shards,
		"unlocked_cells": unlocked_arr,
		"gear_slots": gear_dict,
		"placed_items": placed_arr,
		"stash": stash_arr,
		"acquired_skills": inv.acquired_skills.duplicate(true),
	}

	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()


static func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		if int(d.get("version", 1)) == SAVE_VERSION:
			return d
	return {}


static func apply_inventory_save(inv: InventorySystem, data: Dictionary) -> void:
	if inv == null or data.is_empty():
		return

	var ul_raw: Variant = data.get("unlocked_cells", [])
	if ul_raw is Array and (ul_raw as Array).size() == InventorySystem.GRID_CELLS:
		var ul: Array = ul_raw as Array
		for i in InventorySystem.GRID_CELLS:
			inv.unlocked_cells[i] = bool(ul[i])

	inv.gear_slots = {"helm": null, "weapon": null, "armor": null, "offhand": null, "boots": null}
	var g_raw: Variant = data.get("gear_slots", {})
	if g_raw is Dictionary:
		var gd: Dictionary = g_raw as Dictionary
		for gkey: String in InventorySystem.GEAR_KEYS:
			var it_raw: Variant = gd.get(gkey, null)
			if it_raw is Dictionary:
				inv.gear_slots[gkey] = ItemData.from_dict(it_raw as Dictionary)

	inv.placed_items.clear()
	var pl_raw: Variant = data.get("placed_items", [])
	if pl_raw is Array:
		for entry_raw in (pl_raw as Array):
			if not (entry_raw is Dictionary):
				continue
			var ed: Dictionary = entry_raw as Dictionary
			var item_raw: Variant = ed.get("item", null)
			if item_raw is Dictionary:
				var item: ItemData = ItemData.from_dict(item_raw as Dictionary)
				var pos := Vector2i(int(ed.get("x", 0)), int(ed.get("y", 0)))
				inv.placed_items.append({"item": item, "pos": pos})

	var st_raw: Variant = data.get("stash", [])
	if st_raw is Array:
		var st: Array = st_raw as Array
		for i in InventorySystem.STASH_SIZE:
			if i < st.size() and st[i] is Dictionary:
				inv.stash[i] = ItemData.from_dict(st[i] as Dictionary)
			else:
				inv.stash[i] = null

	inv.runic_shards = int(data.get("runic_shards", 0))
	inv.acquired_skills.clear()
	var sk_raw: Variant = data.get("acquired_skills", {})
	if sk_raw is Dictionary:
		for k in (sk_raw as Dictionary).keys():
			inv.acquired_skills[str(k)] = int((sk_raw as Dictionary)[k])
	inv._recalculate_stats(false)
	inv.stats_changed.emit(inv.stats)
	inv.shards_changed.emit(inv.runic_shards)
	inv.skills_changed.emit(inv.acquired_skills)
	inv.inventory_changed.emit()


static func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
