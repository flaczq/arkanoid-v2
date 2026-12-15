class_name ItemData
extends Resource

enum SlotType {
	WEAPON,
	HELM,
	ARMOR,
	OFFHAND,
	BOOTS,
	CARROT,
	ROPE,
	WHETSTONE,
	BUCKLER,
	DAGGER,
	HERB,
	FLINT,
	RING,
}
enum Rarity { NORMAL, MAGIC, RARE, UNIQUE }
enum SetHouse { NONE, PHANTOM, CATHEDRAL, STORM }

@export var id: String = ""
@export var display_name: String = "Przedmiot"
@export var slot_type: SlotType = SlotType.WEAPON
@export var rarity: Rarity = Rarity.NORMAL
@export var set_house: SetHouse = SetHouse.NONE
@export var series_id: String = ""
@export var icon_path: String = "res://assets/sprites/icons/icon_weapon.png"
@export var modifiers: Dictionary = {}
@export var flavor_text: String = ""
@export var item_level: int = 1
@export var base_size: Vector2i = Vector2i(1, 1)
@export var rotation: int = 0
@export var special_perk: String = ""


func is_gear() -> bool:
	return (
		slot_type == SlotType.WEAPON
		or slot_type == SlotType.HELM
		or slot_type == SlotType.ARMOR
		or slot_type == SlotType.OFFHAND
		or slot_type == SlotType.BOOTS
	)


func is_relic() -> bool:
	return not is_gear()


static func default_size_for_slot(st: SlotType) -> Vector2i:
	match st:
		SlotType.WEAPON:
			return Vector2i(1, 2)
		SlotType.HELM:
			return Vector2i(1, 1)
		SlotType.ARMOR:
			return Vector2i(2, 2)
		SlotType.OFFHAND:
			return Vector2i(1, 2)
		SlotType.BOOTS:
			return Vector2i(2, 1)
		SlotType.CARROT:
			return Vector2i(1, 2)
		SlotType.ROPE:
			return Vector2i(2, 1)
		SlotType.WHETSTONE:
			return Vector2i(1, 1)
		SlotType.BUCKLER:
			return Vector2i(2, 2)
		SlotType.DAGGER:
			return Vector2i(1, 2)
		SlotType.HERB:
			return Vector2i(1, 1)
		SlotType.FLINT:
			return Vector2i(1, 1)
		SlotType.RING:
			return Vector2i(1, 1)
	return Vector2i(1, 1)


func get_grid_size() -> Vector2i:
	if rotation % 2 == 1:
		return Vector2i(base_size.y, base_size.x)
	return base_size


func rotate_cw() -> void:
	rotation = (rotation + 1) % 4


func get_footprint_cells(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var sz: Vector2i = get_grid_size()
	for dy in sz.y:
		for dx in sz.x:
			cells.append(Vector2i(origin.x + dx, origin.y + dy))
	return cells


func get_synergy_star_offsets() -> Array[Vector2i]:
	var footprint: Array[Vector2i] = get_footprint_cells(Vector2i.ZERO)
	var footprint_set: Dictionary = {}
	for c: Vector2i in footprint:
		footprint_set[c] = true
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for c: Vector2i in footprint:
		for d: Vector2i in dirs:
			var n: Vector2i = c + d
			if footprint_set.has(n) or seen.has(n):
				continue
			seen[n] = true
			out.append(n)
	return out


func get_size_label() -> String:
	var sz: Vector2i = get_grid_size()
	return "%d×%d" % [sz.x, sz.y]


func has_adjacency_synergy() -> bool:
	return true


static func get_series_name(sid: String) -> String:
	match sid:
		"iron":
			return "Kogucia"
		"crimson":
			return "Leśna"
		"storm":
			return "Pierzasta"
		"sun":
			return "Złotego Ziarna"
	return ""


static func get_series_color(sid: String) -> Color:
	match sid:
		"iron":
			return Color(0.64, 0.74, 0.88, 1.0)
		"crimson":
			return Color(0.92, 0.42, 0.44, 1.0)
		"storm":
			return Color(0.45, 0.78, 0.94, 1.0)
		"sun":
			return Color(0.94, 0.78, 0.36, 1.0)
	return Color(0.76, 0.80, 0.88, 1.0)


static func get_series_bonus_desc(sid: String) -> String:
	match sid:
		"crimson":
			return "Seria Leśna (2+): +1 Atak, +2 Szybkość"
		"iron":
			return "Seria Kogucia (2+): +4 Zdrowie, +1 Atak"
		"storm":
			return "Seria Pierzasta (2+): +2 Szybkość, +22% Szybkość dziobania"
		"sun":
			return "Seria Złotego Ziarna (2+): +3 Zdrowie i Tarcza"
	return ""


func get_tooltip_lines() -> PackedStringArray:
	var lines: PackedStringArray = get_modifier_lines()
	match slot_type:
		SlotType.CARROT:
			lines.append("+1 HP, +2 Szybkość (2s)")
		SlotType.ROPE:
			lines.append("+25% Szybkość dziobania (2.5s)")
		SlotType.WHETSTONE:
			lines.append("+1 Atak (3s)")
		SlotType.BUCKLER:
			lines.append("Blokuje 1 cios (3s)")
		SlotType.DAGGER:
			lines.append("Rzut jajkiem (100% Ataku)")
		SlotType.HERB:
			lines.append("Leczy +2 HP")
		SlotType.FLINT:
			lines.append("+1 Atak (pikantny ogień)")
		SlotType.RING:
			lines.append("+1 Atak, +1 Szybkość (2.5s)")
		SlotType.OFFHAND:
			if float(modifiers.get("max_hp", 0.0)) > 0.0:
				lines.append("Blokuje 1 cios (co cykl)")
	return lines


func get_relic_effect_lines() -> PackedStringArray:
	return get_tooltip_lines()


func get_synergy_description() -> String:
	return ""


func get_perk_description() -> String:
	match special_perk:
		"dodge_roll":
			return "★ Zryw Skrzydeł: szansa na unik ciosu"
		"double_shot":
			return "★ Fala Piór: mocniejsze dziobnięcie"
		"auto_shield":
			return "★ Puchowa Osłona: blokuje 1 cios co 8s"
		"ricochet":
			return "★ Odbicie: rykoszetujący rzut jajkiem"
		"ring_amp":
			return "★ Wzmacnia sąsiadów (+30%)"
	return ""


static func are_items_adjacent(item_a: ItemData, pos_a: Vector2i, item_b: ItemData, pos_b: Vector2i) -> bool:
	if item_a == null or item_b == null:
		return false
	var cells_a: Array[Vector2i] = item_a.get_footprint_cells(pos_a)
	var cells_b: Array[Vector2i] = item_b.get_footprint_cells(pos_b)
	for ca: Vector2i in cells_a:
		for cb: Vector2i in cells_b:
			if absi(ca.x - cb.x) + absi(ca.y - cb.y) == 1:
				return true
	return false


static func get_combo_between(a: ItemData, b: ItemData) -> Dictionary:
	if a == null or b == null or a == b:
		return {}
	if a.slot_type == b.slot_type:
		return {}
	var rar: int = maxi(int(a.rarity), int(b.rarity))
	if a.slot_type == SlotType.RING or b.slot_type == SlotType.RING:
		return {"id": "ring_amp", "name": "Gdakanie Mocy", "atk": 0, "hp": 0, "spd": 0, "ring_amp": 0.35, "desc": "+35% siły sąsiedniego przedmiotu"}

	var t1: int = mini(int(a.slot_type), int(b.slot_type))
	var t2: int = maxi(int(a.slot_type), int(b.slot_type))
	# Gear + Gear / Relic combos
	if t1 == SlotType.WEAPON and t2 == SlotType.BOOTS:
		return {"id": "charge", "name": "Kogucia Szarża", "atk": 1, "spd": 2, "hp": 0, "ring_amp": 0.0, "desc": "+1 Atak, +2 Szybkość"}
	if t1 == SlotType.WEAPON and t2 == SlotType.WHETSTONE:
		return {"id": "sharpen", "name": "Ostra Ostroga", "atk": 2, "spd": 0, "hp": 0, "ring_amp": 0.0, "desc": "+2 Atak"}
	if t1 == SlotType.WEAPON and t2 == SlotType.FLINT:
		return {"id": "fire_edge", "name": "Ognisty Pazur", "atk": 2, "spd": 0, "hp": 0, "ring_amp": 0.0, "desc": "+2 Atak"}
	if t1 == SlotType.WEAPON and t2 == SlotType.OFFHAND:
		return {"id": "fencing", "name": "Taniec Skrzydeł", "atk": 1, "spd": 0, "hp": 2, "ring_amp": 0.0, "desc": "+2 Zdrowie, +1 Atak"}
	if t1 == SlotType.HELM and t2 == SlotType.ARMOR:
		return {"id": "plate", "name": "Puchowa Skorupa", "atk": 0, "spd": 0, "hp": 4, "ring_amp": 0.0, "desc": "+4 Zdrowie"}
	if t1 == SlotType.ARMOR and t2 == SlotType.BOOTS:
		return {"id": "advance", "name": "Szybki Lot", "atk": 0, "spd": 1, "hp": 2, "ring_amp": 0.0, "desc": "+2 Zdrowie, +1 Szybkość"}
	if t1 == SlotType.CARROT and t2 == SlotType.ROPE:
		var v: int = 2 + mini(rar, 2)
		return {"id": "carrot_stick", "name": "Zdrowy Dziób", "spd": v, "atk": 0, "hp": 0, "ring_amp": 0.0, "desc": "+%d Szybkość" % v}
	if t1 == SlotType.CARROT and t2 == SlotType.HERB:
		var v: int = 3 + rar
		return {"id": "hearty_meal", "name": "Królewska Pasza", "hp": v, "atk": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie" % v}
	if t1 == SlotType.CARROT and t2 == SlotType.FLINT:
		var v: int = 2 + rar
		return {"id": "roasted_meal", "name": "Pikantna Pasza", "hp": v, "atk": 1, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie, +1 Atak" % v}
	if t1 == SlotType.WHETSTONE and t2 == SlotType.DAGGER:
		var v: int = 1 + mini(rar, 2)
		return {"id": "keen_blade", "name": "Twarda Skorupka", "atk": v, "hp": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Atak, przebijające jajko" % v}
	if t1 == SlotType.WHETSTONE and t2 == SlotType.FLINT:
		var v: int = 2 + mini(rar, 2)
		return {"id": "forge_spark", "name": "Gorący Kamyk", "atk": v, "hp": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Atak" % v}
	if t1 == SlotType.WHETSTONE and t2 == SlotType.BUCKLER:
		var v: int = 3 + rar
		return {"id": "forged_shield", "name": "Kamykowe Gniazdo", "hp": v, "atk": 1, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie, +1 Atak" % v}
	if t1 == SlotType.BUCKLER and t2 == SlotType.DAGGER:
		var v: int = 2 + rar
		return {"id": "shield_bash", "name": "Obrona Gniazda", "hp": v, "atk": 1, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie, +1 Atak" % v}
	if t1 == SlotType.DAGGER and t2 == SlotType.FLINT:
		var v: int = 1 + mini(rar, 2)
		return {"id": "fire_dagger", "name": "Wybuchowe Jajo", "atk": v, "hp": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Atak, wybuch jajka" % v}
	if t1 == SlotType.ROPE and t2 == SlotType.DAGGER:
		return {"id": "harpoon", "name": "Podwójne Znoszenie", "atk": 1, "hp": 0, "spd": 1, "ring_amp": 0.0, "desc": "+1 Atak, +1 Szybkość, podwójne jajko"}
	if t1 == SlotType.DAGGER and t2 == SlotType.HERB:
		var v: int = 1 + mini(rar, 2)
		return {"id": "poison_blade", "name": "Ziołowe Jajo", "atk": v, "hp": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Atak" % v}
	if t1 == SlotType.ROPE and t2 == SlotType.BUCKLER:
		var v: int = 4 + rar
		return {"id": "bound_shield", "name": "Ciepłe Gniazdko", "hp": v, "atk": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie, dłuższa osłona" % v}
	if t1 == SlotType.ROPE and t2 == SlotType.FLINT:
		var v: int = 1 + mini(rar, 1)
		return {"id": "fuse_spark", "name": "Pikantny Robak", "atk": 1, "hp": 0, "spd": v, "ring_amp": 0.0, "desc": "+1 Atak, +%d Szybkość" % v}
	if t1 == SlotType.BUCKLER and t2 == SlotType.HERB:
		var v: int = 3 + rar
		return {"id": "verdant_ward", "name": "Ziołowe Gniazdo", "hp": v, "atk": 0, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie, osłona leczy +1 HP" % v}
	if t1 == SlotType.BUCKLER and t2 == SlotType.FLINT:
		var v: int = 2 + rar
		return {"id": "ember_shield", "name": "Ciepłe Piórka", "hp": v, "atk": 1, "spd": 0, "ring_amp": 0.0, "desc": "+%d Zdrowie, +1 Atak" % v}
	return {}


static func items_synergize(src: ItemData, dst: ItemData) -> bool:
	if src == null or dst == null or src == dst:
		return false
	return not get_combo_between(src, dst).is_empty()


func get_rarity_color() -> Color:
	match rarity:
		Rarity.NORMAL:
			return Color(0.84, 0.82, 0.78, 1.0)
		Rarity.MAGIC:
			return Color(0.38, 0.68, 0.96, 1.0)
		Rarity.RARE:
			return Color(0.95, 0.78, 0.30, 1.0)
		Rarity.UNIQUE:
			return Color(0.94, 0.50, 0.24, 1.0)
	return Color.WHITE


func get_rarity_label() -> String:
	match rarity:
		Rarity.NORMAL:
			return "ZWYKŁY"
		Rarity.MAGIC:
			return "MAGICZNY"
		Rarity.RARE:
			return "RZADKI"
		Rarity.UNIQUE:
			return "UNIKALNY"
	return "ZWYKŁY"


func get_slot_label() -> String:
	match slot_type:
		SlotType.WEAPON:
			return "OSTROGA"
		SlotType.HELM:
			return "SKORUPKA"
		SlotType.ARMOR:
			return "PUCHOWA ZBROJA"
		SlotType.OFFHAND:
			return "SKRZYDŁO"
		SlotType.BOOTS:
			return "ŁAPKI"
		SlotType.CARROT:
			return "MARCHEWKA"
		SlotType.ROPE:
			return "DŻDŻOWNICA"
		SlotType.WHETSTONE:
			return "KAMYK"
		SlotType.BUCKLER:
			return "GNIAZDO"
		SlotType.DAGGER:
			return "JAJKO"
		SlotType.HERB:
			return "ZIARNO"
		SlotType.FLINT:
			return "PAPRYCZKA"
		SlotType.RING:
			return "DZWONEK"
	return "PRZEDMIOT"


func get_modifier_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	var ordered_keys := PackedStringArray([
		"attack_damage",
		"attack_range",
		"max_hp",
		"move_speed",
	])
	for key: String in ordered_keys:
		if not modifiers.has(key):
			continue
		var val: float = float(modifiers[key])
		if absf(val) < 0.001:
			continue
		var sign_str: String = "+" if val > 0.0 else ""
		match key:
			"attack_damage":
				lines.append("%s%d Atak" % [sign_str, int(round(val))])
			"attack_range":
				lines.append("%s%d Zasięg" % [sign_str, int(round(val))])
			"max_hp":
				lines.append("%s%d Zdrowie" % [sign_str, int(round(val))])
			"move_speed":
				lines.append("%s%d Szybkość" % [sign_str, int(round(val))])
	return lines


func get_special_modifier_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	var p_desc: String = get_perk_description()
	if not p_desc.is_empty():
		lines.append(p_desc)
	return lines


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"slot_type": int(slot_type),
		"rarity": int(rarity),
		"set_house": int(set_house),
		"series_id": series_id,
		"icon_path": icon_path,
		"modifiers": modifiers.duplicate(true),
		"flavor_text": flavor_text,
		"item_level": item_level,
		"base_size": [base_size.x, base_size.y],
		"rotation": rotation,
		"special_perk": special_perk,
	}


static func from_dict(d: Dictionary) -> ItemData:
	var item := ItemData.new()
	item.id = str(d.get("id", ""))
	item.display_name = str(d.get("display_name", "Przedmiot"))
	item.slot_type = int(d.get("slot_type", 0)) as SlotType
	item.rarity = int(d.get("rarity", 0)) as Rarity
	item.set_house = int(d.get("set_house", 0)) as SetHouse
	item.series_id = str(d.get("series_id", ""))
	item.icon_path = str(d.get("icon_path", "res://assets/sprites/icons/icon_weapon.png"))
	var raw_mods: Variant = d.get("modifiers", {})
	if raw_mods is Dictionary:
		item.modifiers = (raw_mods as Dictionary).duplicate(true)
	item.flavor_text = str(d.get("flavor_text", ""))
	item.item_level = int(d.get("item_level", 1))
	var raw_sz: Variant = d.get("base_size", null)
	if raw_sz is Array and (raw_sz as Array).size() >= 2:
		var arr: Array = raw_sz as Array
		item.base_size = Vector2i(maxi(1, int(arr[0])), maxi(1, int(arr[1])))
	else:
		item.base_size = default_size_for_slot(item.slot_type)
	item.rotation = posmod(int(d.get("rotation", 0)), 4)
	item.special_perk = str(d.get("special_perk", ""))
	return item
