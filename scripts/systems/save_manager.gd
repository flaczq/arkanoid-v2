class_name SaveManager
extends RefCounted

const SAVE_PATH: String = "user://arpgnoid_v2_save.json"
const SAVE_VERSION: int = 13


static func save_game(
	loop_num: int,
	boss_progress: float,
	score: int,
	hero_hp: float,
	inv: InventorySystem,
	board_tiles: Array = []
) -> void:
	if inv == null:
		return

	var gear_dict: Dictionary = {}
	for gkey: String in InventorySystem.LOOP_GEAR_KEYS:
		var gitem: ItemData = inv.get_gear(gkey)
		if gitem != null:
			gear_dict[gkey] = gitem.to_dict()
		else:
			gear_dict[gkey] = null

	var stash_arr: Array = []
	for item_variant in inv.stash:
		var item: ItemData = item_variant as ItemData
		if item != null:
			stash_arr.append(item.to_dict())
		else:
			stash_arr.append(null)

	var hand_arr: Array = []
	for card: TileCardData in inv.card_hand:
		if card != null:
			hand_arr.append(card.to_dict())

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"loop_num": loop_num,
		"boss_progress": boss_progress,
		"score": score,
		"hero_hp": hero_hp,
		"gear_slots": gear_dict,
		"stash": stash_arr,
		"card_hand": hand_arr,
		"board_tiles": board_tiles,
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

	inv.gear_slots = {"launcher": null, "hull": null, "shield": null, "charm": null}
	var g_raw: Variant = data.get("gear_slots", {})
	if g_raw is Dictionary:
		var gd: Dictionary = g_raw as Dictionary
		for gkey: String in InventorySystem.LOOP_GEAR_KEYS:
			var it_raw: Variant = gd.get(gkey, null)
			if it_raw is Dictionary:
				inv.gear_slots[gkey] = ItemData.from_dict(it_raw as Dictionary)

	inv.stash.resize(InventorySystem.STASH_SIZE)
	for i in InventorySystem.STASH_SIZE:
		inv.stash[i] = null
	var st_raw: Variant = data.get("stash", [])
	if st_raw is Array:
		var st: Array = st_raw as Array
		for i in mini(st.size(), InventorySystem.STASH_SIZE):
			if st[i] is Dictionary:
				inv.stash[i] = ItemData.from_dict(st[i] as Dictionary)

	inv.card_hand.clear()
	var ch_raw: Variant = data.get("card_hand", [])
	if ch_raw is Array:
		for c_raw in (ch_raw as Array):
			if c_raw is Dictionary:
				inv.card_hand.append(TileCardData.from_dict(c_raw as Dictionary))

	inv.recalculate_stats()
	inv.inventory_changed.emit()
	inv.cards_changed.emit()


static func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
