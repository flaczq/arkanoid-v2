class_name SkillPool
extends RefCounted

const SKILLS: Array[Dictionary] = [
	# Active abilities
	{
		"id": "dodge_roll",
		"name": "Zryw Skrzydeł",
		"kind": "active",
		"icon_id": "dodge_roll",
		"desc": "Szansa na unik ataku wroga",
		"max_rank": 3,
	},
	{
		"id": "shockwave_slash",
		"name": "Fala Piór",
		"kind": "active",
		"icon_id": "shockwave_slash",
		"desc": "Co 3. dziobnięcie wysyła falę piór",
		"max_rank": 3,
	},
	{
		"id": "auto_shield",
		"name": "Puchowa Osłona",
		"kind": "active",
		"icon_id": "auto_shield",
		"desc": "Co kilka sekund blokuje 1 cios",
		"max_rank": 2,
	},
	{
		"id": "blade_throw",
		"name": "Rzut Piórem",
		"kind": "active",
		"icon_id": "blade_throw",
		"desc": "Dodatkowy rzut ostrym piórem",
		"max_rank": 3,
	},
	# Passive abilities
	{
		"id": "swift_step",
		"name": "Kurzy Bieg",
		"kind": "passive",
		"icon_id": "swift_step",
		"desc": "+2 Szybkość",
		"max_rank": 5,
	},
	{
		"id": "heavy_arm",
		"name": "Twardy Dziób",
		"kind": "passive",
		"icon_id": "heavy_arm",
		"desc": "+1 Atak",
		"max_rank": 5,
	},
	{
		"id": "vitality",
		"name": "Grube Pióra",
		"kind": "passive",
		"icon_id": "vitality",
		"desc": "+4 Zdrowie, leczy 4",
		"max_rank": 5,
	},
	{
		"id": "quick_swing",
		"name": "Szybkie Dziobanie",
		"kind": "passive",
		"icon_id": "quick_swing",
		"desc": "+18% Szybkość ataku",
		"max_rank": 4,
	},
	{
		"id": "wide_cleave",
		"name": "Rozłożyste Skrzydła",
		"kind": "passive",
		"icon_id": "wide_cleave",
		"desc": "+1 Atak w walce",
		"max_rank": 3,
	},
	{
		"id": "life_leech",
		"name": "Dziobnięcie Życia",
		"kind": "passive",
		"icon_id": "life_leech",
		"desc": "+1 HP za wygraną walkę",
		"max_rank": 3,
	},
]


static func get_skill_def(id: String) -> Dictionary:
	for s: Dictionary in SKILLS:
		if str(s.get("id", "")) == id:
			return s
	return {}


static func roll_choices(acquired: Dictionary, count: int = 3) -> Array[Dictionary]:
	var active_pool: Array[Dictionary] = []
	var passive_pool: Array[Dictionary] = []

	for s: Dictionary in SKILLS:
		var sid: String = str(s.get("id", ""))
		var cur_rank: int = int(acquired.get(sid, 0))
		var max_r: int = int(s.get("max_rank", 1))
		if cur_rank >= max_r:
			continue
		var entry: Dictionary = s.duplicate()
		entry["next_rank"] = cur_rank + 1
		if sid == "dodge_roll" and cur_rank >= 1:
			entry["desc"] = "Krótsza odnowa przewrotu"
		if str(s.get("kind", "passive")) == "active":
			active_pool.append(entry)
		else:
			passive_pool.append(entry)

	active_pool.shuffle()
	passive_pool.shuffle()

	var chosen: Array[Dictionary] = []
	if not active_pool.is_empty():
		chosen.append(active_pool.pop_back())

	var combined: Array[Dictionary] = []
	combined.append_array(active_pool)
	combined.append_array(passive_pool)
	combined.shuffle()

	while chosen.size() < count and not combined.is_empty():
		chosen.append(combined.pop_back())

	chosen.shuffle()
	return chosen
