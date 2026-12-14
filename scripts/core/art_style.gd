class_name ArtStyle
extends RefCounted

static var current_style: String = "comic" # "comic" | "minimal"


static func is_minimal() -> bool:
	return current_style == "minimal"


static func toggle() -> String:
	current_style = "minimal" if current_style == "comic" else "comic"
	return current_style


static func get_arena_bg_path() -> String:
	if current_style == "minimal":
		for ext: String in ["png", "svg"]:
			var min_path: String = "res://assets/sprites/alt_dark_fantasy/arena_bg_minimal.%s" % ext
			if ResourceLoader.exists(min_path):
				return min_path
	return "res://assets/sprites/arena_bg.png"


static func get_slot_icon_path(slot_type: ItemData.SlotType) -> String:
	var key: String = "weapon"
	match slot_type:
		ItemData.SlotType.WEAPON, ItemData.SlotType.DAGGER:
			key = "weapon"
		ItemData.SlotType.ARMOR, ItemData.SlotType.HELM, ItemData.SlotType.OFFHAND, ItemData.SlotType.BUCKLER:
			key = "armor"
		ItemData.SlotType.BOOTS:
			key = "boots"
		ItemData.SlotType.HERB, ItemData.SlotType.CARROT:
			key = "amulet"
		_:
			key = "ring"

	if current_style == "minimal":
		for ext: String in ["png", "svg"]:
			var min_path: String = "res://assets/sprites/alt_dark_fantasy/icon_%s_minimal.%s" % [key, ext]
			if ResourceLoader.exists(min_path):
				return min_path
	return "res://assets/sprites/icons/icon_%s.png" % key
