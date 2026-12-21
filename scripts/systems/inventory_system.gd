class_name InventorySystem
extends Node

signal inventory_changed
signal stats_changed(stats: HeroStats)
signal cards_changed
signal item_picked_up(item: ItemData, slot_idx: int)
signal stash_overflow_salvaged(item: ItemData, heal_amt: int)
signal card_burned(card: TileCardData, bonus_score: int)

const LOOP_GEAR_KEYS: Array[String] = ["launcher", "hull", "shield", "charm"]
const GEAR_KEYS: Array[String] = LOOP_GEAR_KEYS
const STASH_SIZE: int = 8
const CARD_HAND_MAX: int = 6

var gear_slots: Dictionary = {
	"launcher": null,
	"hull": null,
	"shield": null,
	"charm": null,
}
var stash: Array = [] # size STASH_SIZE (ItemData or null), FIFO
var card_hand: Array[TileCardData] = []
var board_bonuses: Dictionary = {}

var stats: HeroStats = HeroStats.new()
var current_map_level: int = 1
var placed_items: Array[Dictionary] = [] # Kept empty for legacy compatibility


func _init() -> void:
	_clear_storage()


func _clear_storage() -> void:
	gear_slots = {
		"launcher": null,
		"hull": null,
		"shield": null,
		"charm": null,
	}
	stash.clear()
	stash.resize(STASH_SIZE)
	for i in STASH_SIZE:
		stash[i] = null
	card_hand.clear()
	board_bonuses = {}
	placed_items.clear()
	recalculate_stats()


func reset_with_starters() -> void:
	_clear_storage()
	current_map_level = 1
	gear_slots["launcher"] = LootGenerator.create_starter_launcher()
	gear_slots["shield"] = LootGenerator.create_starter_shield()
	for starter_card: TileCardData in TileCardData.create_starter_hand():
		card_hand.append(starter_card)
	recalculate_stats()
	inventory_changed.emit()
	cards_changed.emit()


func is_backpack_locked() -> bool:
	return false


func get_gear(gear_key: String) -> ItemData:
	return gear_slots.get(gear_key, null) as ItemData


func equip_gear(item: ItemData) -> ItemData:
	if item == null:
		return null
	var gkey: String = item.get_loop_slot_key()
	var prev: ItemData = gear_slots.get(gkey, null) as ItemData
	gear_slots[gkey] = item
	recalculate_stats()
	inventory_changed.emit()
	return prev


func equip_from_stash(idx: int) -> ItemData:
	if idx < 0 or idx >= STASH_SIZE:
		return null
	var item: ItemData = stash[idx] as ItemData
	if item == null:
		return null
	var gkey: String = item.get_loop_slot_key()
	var prev: ItemData = gear_slots.get(gkey, null) as ItemData
	gear_slots[gkey] = item
	stash[idx] = prev
	recalculate_stats()
	inventory_changed.emit()
	return prev


func discard_stash_slot(idx: int) -> ItemData:
	if idx < 0 or idx >= STASH_SIZE:
		return null
	var item: ItemData = stash[idx] as ItemData
	if item == null:
		return null
	stash[idx] = null
	# Compact slightly so empty slots stay neatly at end
	for i in range(idx, STASH_SIZE - 1):
		stash[i] = stash[i + 1]
	stash[STASH_SIZE - 1] = null
	inventory_changed.emit()
	return item


func get_stash_item(idx: int) -> ItemData:
	if idx < 0 or idx >= STASH_SIZE:
		return null
	return stash[idx] as ItemData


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


func add_to_stash(item: ItemData) -> bool:
	if item == null:
		return false
	var idx: int = find_first_empty_stash_slot()
	if idx != -1:
		stash[idx] = item
		item_picked_up.emit(item, idx)
		inventory_changed.emit()
		return true
	# Loop Hero FIFO overflow: oldest item converts into +1 HP heal
	var oldest: ItemData = stash[0] as ItemData
	for i in range(0, STASH_SIZE - 1):
		stash[i] = stash[i + 1]
	stash[STASH_SIZE - 1] = item
	if oldest != null:
		stash_overflow_salvaged.emit(oldest, 1)
	item_picked_up.emit(item, STASH_SIZE - 1)
	inventory_changed.emit()
	return true


func add_card(card: TileCardData) -> bool:
	if card == null:
		return false
	if card_hand.size() >= CARD_HAND_MAX:
		var burned: TileCardData = card_hand.pop_front()
		if burned != null:
			card_burned.emit(burned, 35)
	card_hand.append(card)
	cards_changed.emit()
	return true


func consume_card(idx: int) -> TileCardData:
	if idx < 0 or idx >= card_hand.size():
		return null
	var card: TileCardData = card_hand[idx]
	card_hand.remove_at(idx)
	cards_changed.emit()
	return card


func set_board_bonuses(bonuses: Dictionary) -> void:
	board_bonuses = bonuses.duplicate()
	recalculate_stats()


func recalculate_stats() -> void:
	stats.recalculate_loop_hero(gear_slots, board_bonuses)
	stats_changed.emit(stats)


func build_salvo_queue() -> Array[Dictionary]:
	var queue: Array[Dictionary] = []
	var count: int = maxi(1, stats.balls_per_salvo)
	var launcher: ItemData = get_gear("launcher")
	var base_color: Color = Color(0.98, 0.88, 0.42, 1.0)
	if stats.splash_radius > 0.0:
		base_color = Color(1.0, 0.48, 0.18, 1.0)
	elif stats.pierce_count > 0:
		base_color = Color(0.76, 0.48, 0.98, 1.0)
	elif launcher != null and launcher.rarity >= ItemData.Rarity.RARE:
		base_color = Color(0.95, 0.78, 0.25, 1.0)

	for i in count:
		queue.append({
			"kind": "ember" if stats.splash_radius > 0.0 else ("arcane" if stats.pierce_count > 0 else "basic"),
			"label": "Żar" if stats.splash_radius > 0.0 else ("Runa" if stats.pierce_count > 0 else "Salwa"),
			"color": base_color,
			"damage": maxf(1.0, stats.orb_damage),
			"max_bounces": stats.max_bounces,
			"speed_mult": 1.0 + float(i % 2) * 0.04,
			"pierce": stats.pierce_count,
			"shield_on_fire": 0,
			"heal_on_fire": 0.0,
			"splash_radius": stats.splash_radius,
			"neighbors": 0,
			"source_name": launcher.display_name if launcher != null else "Wyrzutnia",
		})
	return queue
