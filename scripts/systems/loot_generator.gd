class_name LootGenerator
extends RefCounted

const LOOP_SLOT_KEYS: Array[String] = ["launcher", "hull", "shield", "charm"]

static var _next_id: int = 1


static func generate_item(loop_num: int = 1, min_rarity: int = ItemData.Rarity.NORMAL) -> ItemData:
	return generate_loop_item(loop_num, min_rarity)


static func create_starter_launcher() -> ItemData:
	var item := ItemData.new()
	item.id = "starter_launcher_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.WEAPON
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.display_name = "Drewniana Wyrzutnia"
	item.modifiers = {"attack_damage": 1.0}
	return item


static func create_starter_shield() -> ItemData:
	var item := ItemData.new()
	item.id = "starter_shield_%d" % _next_id
	_next_id += 1
	item.slot_type = ItemData.SlotType.BUCKLER
	item.rarity = ItemData.Rarity.NORMAL
	item.item_level = 1
	item.display_name = "Korkowa Tarcza"
	item.modifiers = {"shield_per_loop": 1.0}
	return item


static func generate_loop_item(
	loop_num: int = 1,
	min_rarity: int = ItemData.Rarity.NORMAL,
	forced_slot_key: String = ""
) -> ItemData:
	var slot_key: String = forced_slot_key if (forced_slot_key in LOOP_SLOT_KEYS) else LOOP_SLOT_KEYS[randi() % LOOP_SLOT_KEYS.size()]
	var rarity: int = _roll_rarity(loop_num, min_rarity)
	var item := ItemData.new()
	item.id = "lh_%s_%d" % [slot_key, _next_id]
	_next_id += 1
	item.rarity = rarity as ItemData.Rarity
	item.item_level = maxi(1, loop_num)
	item.base_size = Vector2i(1, 1)
	item.rotation = 0

	var tier: int = maxi(1, int(ceil(float(loop_num) / 2.0))) + rarity
	var mods: Dictionary = {}

	match slot_key:
		"launcher":
			item.slot_type = ItemData.SlotType.DAGGER if rarity >= ItemData.Rarity.RARE and randf() < 0.5 else ItemData.SlotType.WEAPON
			mods["attack_damage"] = float(maxi(1, tier))
			if rarity >= ItemData.Rarity.MAGIC:
				mods["extra_bounces"] = float(1 + int(rarity >= ItemData.Rarity.UNIQUE))
			if rarity >= ItemData.Rarity.RARE and randf() < 0.65:
				mods["extra_balls"] = 1.0
			if rarity == ItemData.Rarity.UNIQUE:
				mods["pierce"] = 1.0
				mods["crit_chance"] = 0.12
			item.display_name = _pick_name(["Drewniana Wyrzutnia", "Kredkowa Proca", "Dębowy Miotacz", "Smocza Wyrzutnia"], rarity)
		"hull":
			item.slot_type = ItemData.SlotType.ARMOR if randf() < 0.6 else ItemData.SlotType.HELM
			mods["max_hp"] = float(2 + tier * 2)
			if rarity >= ItemData.Rarity.MAGIC:
				mods["paddle_width"] = float(8 + rarity * 4)
			if rarity >= ItemData.Rarity.RARE:
				mods["regen_per_loop"] = float(1 + int(rarity >= ItemData.Rarity.UNIQUE))
			item.display_name = _pick_name(["Sosnowa Deska", "Okuta Obudowa", "Żelazny Pancerz", "Królewska Deska"], rarity)
		"shield":
			item.slot_type = ItemData.SlotType.BUCKLER if randf() < 0.65 else ItemData.SlotType.OFFHAND
			mods["shield_per_loop"] = float(maxi(1, 1 + int(floor(float(tier) * 0.6))))
			if rarity >= ItemData.Rarity.MAGIC:
				mods["max_hp"] = float(1 + tier)
			if rarity >= ItemData.Rarity.RARE:
				mods["move_speed"] = 1.0
			item.display_name = _pick_name(["Korkowa Tarcza", "Miedziana Puklerz", "Runiczna Osłona", "Bastion Światła"], rarity)
		_:
			item.slot_type = [ItemData.SlotType.RING, ItemData.SlotType.FLINT, ItemData.SlotType.HERB, ItemData.SlotType.BOOTS][randi() % 4]
			match item.slot_type:
				ItemData.SlotType.FLINT:
					mods["attack_damage"] = float(maxi(1, int(ceil(float(tier) * 0.6))))
					mods["splash_radius"] = float(58 + rarity * 12)
				ItemData.SlotType.HERB:
					mods["regen_per_loop"] = float(maxi(1, int(ceil(float(tier) * 0.5))))
					mods["max_hp"] = float(1 + tier)
				ItemData.SlotType.BOOTS:
					mods["move_speed"] = float(1 + rarity)
					mods["extra_bounces"] = float(1 + int(rarity >= ItemData.Rarity.RARE))
				_:
					mods["crit_chance"] = 0.06 + float(rarity) * 0.04
					mods["extra_bounces"] = 1.0
					if rarity >= ItemData.Rarity.RARE:
						mods["extra_balls"] = 1.0
			item.display_name = _pick_name(["Szczęśliwy Kamyk", "Błyszczący Dzwonek", "Talizman Żaru", "Amulet Mistrza"], rarity)

	item.modifiers = mods
	return item


static func _pick_name(names: Array[String], rarity: int) -> String:
	return names[clampi(rarity, 0, names.size() - 1)]


static func _roll_rarity(loop_num: int, min_rarity: int) -> int:
	var loop_bonus: float = float(maxi(0, loop_num - 1)) * 0.045
	var roll: float = randf()
	var rolled: int = ItemData.Rarity.NORMAL
	if roll < minf(0.14, 0.02 + loop_bonus * 0.55):
		rolled = ItemData.Rarity.UNIQUE
	elif roll < minf(0.38, 0.14 + loop_bonus * 0.90):
		rolled = ItemData.Rarity.RARE
	elif roll < minf(0.76, 0.44 + loop_bonus):
		rolled = ItemData.Rarity.MAGIC
	return maxi(rolled, min_rarity)
