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


func get_loop_slot_key() -> String:
	match slot_type:
		SlotType.WEAPON, SlotType.DAGGER:
			return "launcher"
		SlotType.ARMOR, SlotType.HELM:
			return "hull"
		SlotType.OFFHAND, SlotType.BUCKLER:
			return "shield"
		_:
			return "charm"


func get_loop_slot_label() -> String:
	match get_loop_slot_key():
		"launcher":
			return "WYRZUTNIA"
		"hull":
			return "OBUDOWA"
		"shield":
			return "TARCZA"
		_:
			return "AMULET"


static func loop_slot_label_for_key(key: String) -> String:
	match key:
		"launcher":
			return "WYRZUTNIA"
		"hull":
			return "OBUDOWA"
		"shield":
			return "TARCZA"
		_:
			return "AMULET"


func is_gear() -> bool:
	return true


func is_relic() -> bool:
	return false


static func default_size_for_slot(_st: SlotType) -> Vector2i:
	return Vector2i(1, 1)


func get_grid_size() -> Vector2i:
	return Vector2i(1, 1)


func rotate_cw() -> void:
	pass


func get_footprint_cells(origin: Vector2i) -> Array[Vector2i]:
	return [origin]


func get_synergy_star_offsets() -> Array[Vector2i]:
	return []


func get_size_label() -> String:
	return get_loop_slot_label()


func has_adjacency_synergy() -> bool:
	return false


static func get_series_name(_sid: String) -> String:
	return ""


static func get_series_color(_sid: String) -> Color:
	return Color(0.76, 0.80, 0.88, 1.0)


static func get_series_bonus_desc(_sid: String) -> String:
	return ""


func get_tooltip_lines() -> PackedStringArray:
	return get_modifier_lines()


func get_structured_tooltip() -> Dictionary:
	var stat_rows: Array[Dictionary] = []
	var stat_defs: Array[Dictionary] = [
		{"key": "attack_damage", "label": "ATAK", "color": "#D9383A", "fmt": "int"},
		{"key": "max_hp", "label": "MAX HP", "color": "#2E8B57", "fmt": "int"},
		{"key": "shield_per_loop", "label": "TARCZA/OKR.", "color": "#2577C8", "fmt": "int"},
		{"key": "regen_per_loop", "label": "REGEN/OKR.", "color": "#2E8B57", "fmt": "int"},
		{"key": "extra_balls", "label": "KULKI", "color": "#B87A14", "fmt": "int"},
		{"key": "extra_bounces", "label": "ODBICIA", "color": "#6F4FC4", "fmt": "int"},
		{"key": "pierce", "label": "PRZEBICIE", "color": "#8E5AD6", "fmt": "int"},
		{"key": "splash_radius", "label": "WYBUCH ŻARU", "color": "#D95D1E", "fmt": "px"},
		{"key": "paddle_width", "label": "SZEROKOŚĆ", "color": "#8A5E2B", "fmt": "px"},
		{"key": "move_speed", "label": "SZYBKOŚĆ", "color": "#2577C8", "fmt": "int"},
		{"key": "crit_chance", "label": "KRYTYK", "color": "#C98216", "fmt": "pct"},
	]
	for sd: Dictionary in stat_defs:
		var k: String = str(sd["key"])
		if not modifiers.has(k):
			continue
		var v: float = float(modifiers[k])
		if absf(v) < 0.001:
			continue
		var val_str: String = ""
		var fmt: String = str(sd["fmt"])
		if fmt == "pct":
			var ip: int = int(round(v * 100.0))
			val_str = "%s%d%%" % ["+" if ip > 0 else "", ip]
		elif fmt == "px":
			var ix: int = int(round(v))
			val_str = "%s%d px" % ["+" if ix > 0 else "", ix]
		else:
			var iv: int = int(round(v))
			val_str = "%s%d" % ["+" if iv > 0 else "", iv]
		stat_rows.append({
			"val": val_str,
			"label": str(sd["label"]),
			"color": str(sd["color"]),
		})
	return {
		"rarity_label": get_rarity_label(),
		"size_label": get_loop_slot_label(),
		"stat_rows": stat_rows,
		"ball_info": {},
		"combo_hint": "LPM: załóż (zamieni obecny)\nPPM: zamień na +1 HP",
	}


func get_modifier_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	var struct_info: Dictionary = get_structured_tooltip()
	var rows: Array = struct_info.get("stat_rows", [])
	for r_var in rows:
		if r_var is Dictionary:
			var rd: Dictionary = r_var as Dictionary
			lines.append("%s %s" % [str(rd.get("val", "")), str(rd.get("label", ""))])
	return lines


func get_special_modifier_lines() -> PackedStringArray:
	return PackedStringArray()


func get_relic_effect_lines() -> PackedStringArray:
	return get_modifier_lines()


func get_synergy_description() -> String:
	return ""


func get_perk_description() -> String:
	return ""


static func are_items_adjacent(_a: ItemData, _pa: Vector2i, _b: ItemData, _pb: Vector2i) -> bool:
	return false


static func get_combo_between(_a: ItemData, _b: ItemData) -> Dictionary:
	return {}


static func items_synergize(_a: ItemData, _b: ItemData) -> bool:
	return false


func get_rarity_color() -> Color:
	match rarity:
		Rarity.NORMAL:
			return Color(0.76, 0.72, 0.66, 1.0)
		Rarity.MAGIC:
			return Color(0.28, 0.60, 0.92, 1.0)
		Rarity.RARE:
			return Color(0.92, 0.70, 0.16, 1.0)
		Rarity.UNIQUE:
			return Color(0.90, 0.42, 0.16, 1.0)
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
	return get_loop_slot_label()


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
		"base_size": [1, 1],
		"rotation": 0,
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
	item.base_size = Vector2i(1, 1)
	item.rotation = 0
	item.special_perk = str(d.get("special_perk", ""))
	return item
