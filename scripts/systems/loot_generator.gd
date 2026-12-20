class_name LootGenerator
extends RefCounted

const SERIES_LIST: Array[String] = ["crimson", "iron", "storm", "sun"]
const GEAR_SLOTS: Array[int] = [
	ItemData.SlotType.WEAPON,
	ItemData.SlotType.HELM,
	ItemData.SlotType.ARMOR,
	ItemData.SlotType.OFFHAND,
	ItemData.SlotType.BOOTS,
]
const RELIC_SLOTS: Array[int] = [
	ItemData.SlotType.CARROT,
	ItemData.SlotType.ROPE,
	ItemData.SlotType.WHETSTONE,
	ItemData.SlotType.BUCKLER,
	ItemData.SlotType.DAGGER,
	ItemData.SlotType.HERB,
	ItemData.SlotType.FLINT,
	ItemData.SlotType.RING,
]

static var _next_id: int = 1


static func generate_item(wave: int = 1, min_rarity: int = ItemData.Rarity.NORMAL) -> ItemData:
	if randf() < 0.45:
		return generate_gear(wave, min_rarity)
	return generate_relic(wave, min_rarity)


static func upgrade_item_rarity(item: ItemData) -> bool:
	if item == null:
		return false
	if int(item.rarity) < int(ItemData.Rarity.UNIQUE):
		item.rarity = (int(item.rarity) + 1) as ItemData.Rarity
	if item.is_gear():
		if item.modifiers.has("attack_damage"):
			item.modifiers["attack_damage"] = float(item.modifiers["attack_damage"]) + 1.0
		elif item.modifiers.has("max_hp"):
			item.modifiers["max_hp"] = float(item.modifiers["max_hp"]) + 2.0
		elif item.modifiers.has("move_speed"):
			item.modifiers["move_speed"] = float(item.modifiers["move_speed"]) + 1.0
		else:
			item.modifiers["attack_damage"] = 1.0
	else:
		item.modifiers["attack_damage"] = float(item.modifiers.get("attack_damage", 0.0)) + 1.0
	return true


static func create_tutorial_sword() -> ItemData:
	var item := ItemData.new()
	item.id = "tut_sword_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.WEAPON
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.base_size = ItemData.default_size_for_slot(ItemData.SlotType.WEAPON)
	item.display_name = "Kogucia Ostroga"
	item.modifiers = {"attack_damage": 1.0, "attack_range": 1.0}
	return item


static func generate_gear(wave: int = 1, min_rarity: int = ItemData.Rarity.NORMAL, forced_slot: int = -1) -> ItemData:
	var rarity: int = _roll_rarity(wave, min_rarity)
	var slot: int = forced_slot if forced_slot >= 0 else GEAR_SLOTS[randi() % GEAR_SLOTS.size()]
	var item := ItemData.new()
	item.id = "gear_%d" % _next_id
	_next_id += 1
	item.slot_type = slot as ItemData.SlotType
	item.rarity = rarity as ItemData.Rarity
	item.set_house = ItemData.SetHouse.NONE
	item.item_level = maxi(1, wave)
	item.base_size = ItemData.default_size_for_slot(item.slot_type)
	item.rotation = 0
	item.series_id = SERIES_LIST[randi() % SERIES_LIST.size()]
	item.icon_path = _pick_icon(slot)
	item.special_perk = _roll_perk(slot, rarity)
	item.display_name = _build_name(slot, rarity, item.series_id, item.special_perk)
	item.modifiers = _roll_modifiers(slot, rarity, wave)
	item.flavor_text = ""
	return item


static func generate_relic(wave: int = 1, min_rarity: int = ItemData.Rarity.NORMAL) -> ItemData:
	var rarity: int = _roll_rarity(wave, min_rarity)
	var slot: int = RELIC_SLOTS[randi() % RELIC_SLOTS.size()]
	var item := ItemData.new()
	item.id = "relic_%d" % _next_id
	_next_id += 1
	item.slot_type = slot as ItemData.SlotType
	item.rarity = rarity as ItemData.Rarity
	item.set_house = ItemData.SetHouse.NONE
	item.item_level = maxi(1, wave)
	item.base_size = ItemData.default_size_for_slot(item.slot_type)
	item.rotation = 0
	item.series_id = ""
	item.icon_path = _pick_icon(slot)
	item.special_perk = _roll_perk(slot, rarity)
	item.display_name = _build_name(slot, rarity, "", item.special_perk)
	item.modifiers = _roll_relic_modifiers(slot, rarity)
	item.flavor_text = ""
	return item


static func create_starter_items() -> Array[ItemData]:
	return []


static func create_tutorial_carrot() -> ItemData:
	var item := ItemData.new()
	item.id = "tut_carrot_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.CARROT
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.base_size = ItemData.default_size_for_slot(ItemData.SlotType.CARROT)
	item.display_name = "Marchewka"
	item.modifiers = {"max_hp": 1.0, "move_speed": 2.0}
	return item


static func create_tutorial_rope() -> ItemData:
	var item := ItemData.new()
	item.id = "tut_rope_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.ROPE
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.base_size = ItemData.default_size_for_slot(ItemData.SlotType.ROPE)
	item.display_name = "Tłusta Dżdżownica"
	item.modifiers = {"move_speed": 2.0}
	return item


static func create_tutorial_whetstone() -> ItemData:
	var item := ItemData.new()
	item.id = "tut_whet_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.WHETSTONE
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.base_size = ItemData.default_size_for_slot(ItemData.SlotType.WHETSTONE)
	item.display_name = "Kamyk do Dzioba"
	item.modifiers = {"attack_damage": 1.0}
	return item


static func create_tutorial_flint() -> ItemData:
	var item := ItemData.new()
	item.id = "tut_flint_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.FLINT
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.base_size = ItemData.default_size_for_slot(ItemData.SlotType.FLINT)
	item.display_name = "Ostra Papryczka"
	item.modifiers = {"attack_damage": 1.0}
	return item


static func _roll_perk(slot: int, rarity: int) -> String:
	if rarity < ItemData.Rarity.RARE:
		return ""
	match slot:
		ItemData.SlotType.BOOTS:
			return "dodge_roll"
		ItemData.SlotType.WEAPON:
			return "double_shot"
		ItemData.SlotType.ARMOR, ItemData.SlotType.OFFHAND:
			return "auto_shield"
		ItemData.SlotType.DAGGER:
			return "ricochet"
	return ""


static func _roll_rarity(wave: int, min_rarity: int) -> int:
	var wave_bonus: float = float(maxi(0, wave - 1)) * 0.05
	var roll: float = randf()
	var rolled: int = ItemData.Rarity.NORMAL
	if roll < minf(0.10, 0.02 + wave_bonus * 0.45):
		rolled = ItemData.Rarity.UNIQUE
	elif roll < minf(0.32, 0.14 + wave_bonus * 0.85):
		rolled = ItemData.Rarity.RARE
	elif roll < minf(0.72, 0.45 + wave_bonus):
		rolled = ItemData.Rarity.MAGIC
	return maxi(rolled, min_rarity)


static func _pick_icon(slot: int) -> String:
	match slot:
		ItemData.SlotType.WEAPON, ItemData.SlotType.DAGGER:
			return "res://assets/sprites/icons/icon_weapon.png"
		ItemData.SlotType.ARMOR, ItemData.SlotType.HELM, ItemData.SlotType.OFFHAND, ItemData.SlotType.BUCKLER:
			return "res://assets/sprites/icons/icon_armor.png"
		ItemData.SlotType.BOOTS:
			return "res://assets/sprites/icons/icon_boots.png"
		_:
			return "res://assets/sprites/icons/icon_ring.png"


static func _build_name(slot: int, rarity: int, sid: String, perk: String) -> String:
	if rarity >= ItemData.Rarity.RARE and not perk.is_empty():
		match perk:
			"dodge_roll": return "Skrzydlate Łapki"
			"double_shot": return "Podwójna Ostroga"
			"auto_shield": return "Puchowe Gniazdo" if slot == ItemData.SlotType.OFFHAND else "Puchowa Zbroja"
			"ricochet": return "Odbijające Jajo"

	if not sid.is_empty():
		match slot:
			ItemData.SlotType.WEAPON: return "Kogucia Ostroga"
			ItemData.SlotType.HELM: return "Skorupka"
			ItemData.SlotType.ARMOR: return "Gęste Pióra"
			ItemData.SlotType.OFFHAND: return "Tarcza Skrzydła"
			ItemData.SlotType.BOOTS: return "Kurze Łapki"

	match slot:
		ItemData.SlotType.CARROT: return "Marchewka"
		ItemData.SlotType.ROPE: return "Dżdżownica"
		ItemData.SlotType.WHETSTONE: return "Kamyk"
		ItemData.SlotType.BUCKLER: return "Gniazdo"
		ItemData.SlotType.DAGGER: return "Bojowe Jajko"
		ItemData.SlotType.HERB: return "Złote Ziarno"
		ItemData.SlotType.FLINT: return "Ostra Papryczka"
		ItemData.SlotType.RING: return "Złoty Dzwonek"
	return "Przedmiot"


static func _roll_relic_modifiers(slot: int, rarity: int) -> Dictionary:
	match slot:
		ItemData.SlotType.CARROT:
			return {"max_hp": float(1 + rarity), "move_speed": 2.0}
		ItemData.SlotType.ROPE:
			return {"move_speed": float(2 + rarity)}
		ItemData.SlotType.WHETSTONE:
			return {"attack_damage": float(1 + rarity)}
		ItemData.SlotType.BUCKLER:
			return {"max_hp": float(3 + rarity * 2)}
		ItemData.SlotType.DAGGER:
			return {"attack_damage": float(2 + rarity)}
		ItemData.SlotType.HERB:
			return {"max_hp": float(2 + rarity)}
		ItemData.SlotType.FLINT:
			return {"attack_damage": float(1 + rarity)}
		ItemData.SlotType.RING:
			return {"attack_damage": float(1 + rarity), "move_speed": 1.0}
	return {}


static func _roll_modifiers(slot: int, rarity: int, wave: int) -> Dictionary:
	var mods: Dictionary = {}

	match slot:
		ItemData.SlotType.WEAPON:
			mods["attack_damage"] = float(1 + int(rarity >= ItemData.Rarity.RARE) + int(wave >= 4))
			mods["attack_range"] = 2.0 if rarity >= ItemData.Rarity.RARE else 1.0
		ItemData.SlotType.HELM:
			mods["max_hp"] = float(2 + int(rarity) + int(floor(float(wave) / 3.0)))
			if rarity >= ItemData.Rarity.MAGIC:
				mods["attack_damage"] = 1.0
		ItemData.SlotType.ARMOR:
			mods["max_hp"] = float(3 + int(rarity) + int(floor(float(wave) / 2.0)))
			if rarity >= ItemData.Rarity.RARE:
				mods["attack_damage"] = 1.0
		ItemData.SlotType.OFFHAND:
			if randf() < 0.65:
				mods["max_hp"] = float(2 + int(rarity) + int(floor(float(wave) / 3.0)))
			else:
				mods["attack_damage"] = float(1 + int(rarity >= ItemData.Rarity.RARE))
				mods["move_speed"] = 1.0
		ItemData.SlotType.BOOTS:
			mods["move_speed"] = float(2 + int(rarity >= ItemData.Rarity.MAGIC) + int(rarity >= ItemData.Rarity.RARE))
			if rarity >= ItemData.Rarity.RARE:
				mods["max_hp"] = 2.0
	return mods
