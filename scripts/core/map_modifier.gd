class_name MapModifier
extends RefCounted

var id: String = ""
var door_kind: String = "WALKA"
var title: String = ""
var risk_text: String = ""
var reward_text: String = ""

var enemy_fire_rate_mult: float = 1.0
var brick_hp_mult: float = 1.0
var extra_sentinels: int = 0
var extra_bumpers: int = 0
var extra_explosives: int = 0
var bonus_loot_chance: float = 0.0
var bonus_shards: int = 0
var bonus_pierce: int = 0
var combo_gain_mult: int = 1
var full_heal_on_start: bool = false


static func roll_two_choices(next_map: int) -> Array[MapModifier]:
	var is_boss: bool = (next_map % 3 == 0)
	var pool: Array[Dictionary] = [
		{
			"id": "gold_chamber",
			"title": "Komnata Złota",
			"risk": "Pieczęcie mają +25% HP",
			"reward": "+22% Szansa na łup i +8◈",
			"brick_hp_mult": 1.25,
			"bonus_loot_chance": 0.22,
			"bonus_shards": 8,
		},
		{
			"id": "fury_bastion",
			"title": "Bastion Furiatów",
			"risk": "Wieże strzelają o 30% szybciej",
			"reward": "+1 Przebicie kuli i +2× Combo",
			"enemy_fire_rate_mult": 1.30,
			"bonus_pierce": 1,
			"combo_gain_mult": 2,
		},
		{
			"id": "obelisk_trial",
			"title": "Próba Obelisków",
			"risk": "+1 Strażnik Murów na mapie",
			"reward": "+2 Bumpery i +10◈ za mapę",
			"extra_sentinels": 1,
			"extra_bumpers": 2,
			"bonus_shards": 10,
		},
		{
			"id": "chaos_vault",
			"title": "Skarbiec Chaosu",
			"risk": "Pieczęcie mają +20% HP, +1 Strażnik",
			"reward": "+2 Wybuchowe Runy i +14◈",
			"brick_hp_mult": 1.20,
			"extra_sentinels": 1,
			"extra_explosives": 2,
			"bonus_shards": 14,
		},
		{
			"id": "sanctuary_blessing",
			"title": "Ołtarz Odnowy",
			"risk": "Wieże strzelają o 20% szybciej",
			"reward": "Pełne leczenie HP i +6◈",
			"enemy_fire_rate_mult": 1.20,
			"full_heal_on_start": true,
			"bonus_shards": 6,
		},
		{
			"id": "ember_forge",
			"title": "Kuźnia Żaru",
			"risk": "Pieczęcie mają +30% HP",
			"reward": "+2 Wybuchowe Runy i +20% łupu",
			"brick_hp_mult": 1.30,
			"extra_explosives": 2,
			"bonus_loot_chance": 0.20,
			"bonus_shards": 6,
		},
	]
	pool.shuffle()
	var out: Array[MapModifier] = []
	for i in 2:
		var d: Dictionary = pool[i]
		var m := MapModifier.new()
		m.id = str(d["id"])
		m.title = ("BOSS • " if is_boss else "") + str(d["title"])
		m.risk_text = str(d["risk"])
		m.reward_text = str(d["reward"])
		m.enemy_fire_rate_mult = float(d.get("enemy_fire_rate_mult", 1.0))
		m.brick_hp_mult = float(d.get("brick_hp_mult", 1.0))
		m.extra_sentinels = int(d.get("extra_sentinels", 0))
		m.extra_bumpers = int(d.get("extra_bumpers", 0))
		m.extra_explosives = int(d.get("extra_explosives", 0))
		m.bonus_loot_chance = float(d.get("bonus_loot_chance", 0.0))
		m.bonus_shards = int(d.get("bonus_shards", 0))
		m.bonus_pierce = int(d.get("bonus_pierce", 0))
		m.combo_gain_mult = int(d.get("combo_gain_mult", 1))
		m.full_heal_on_start = bool(d.get("full_heal_on_start", false))
		out.append(m)
	return out


static func roll_three_choices(next_map: int) -> Array[MapModifier]:
	var is_boss: bool = (next_map % 3 == 0)
	var skarb_pool: Array[Dictionary] = [
		{
			"id": "gold_chamber",
			"door_kind": "SKARB",
			"title": "Komnata Złota",
			"risk": "Pieczęcie mają +25% HP",
			"reward": "+22% Szansa na łup i +8◈",
			"brick_hp_mult": 1.25,
			"bonus_loot_chance": 0.22,
			"bonus_shards": 8,
		},
		{
			"id": "ember_forge",
			"door_kind": "SKARB",
			"title": "Kuźnia Żaru",
			"risk": "Pieczęcie mają +30% HP",
			"reward": "+2 Wybuchowe Runy i +20% łupu",
			"brick_hp_mult": 1.30,
			"extra_explosives": 2,
			"bonus_loot_chance": 0.20,
			"bonus_shards": 6,
		},
	]
	var walka_pool: Array[Dictionary] = [
		{
			"id": "fury_bastion",
			"door_kind": "WALKA",
			"title": "Bastion Furiatów",
			"risk": "Wieże strzelają o 30% szybciej",
			"reward": "+1 Przebicie kuli i +2× Combo",
			"enemy_fire_rate_mult": 1.30,
			"bonus_pierce": 1,
			"combo_gain_mult": 2,
		},
		{
			"id": "obelisk_trial",
			"door_kind": "WALKA",
			"title": "Próba Obelisków",
			"risk": "+1 Strażnik Murów na mapie",
			"reward": "+2 Bumpery i +10◈ za mapę",
			"extra_sentinels": 1,
			"extra_bumpers": 2,
			"bonus_shards": 10,
		},
		{
			"id": "chaos_vault",
			"door_kind": "WALKA",
			"title": "Skarbiec Chaosu",
			"risk": "Pieczęcie mają +20% HP, +1 Strażnik",
			"reward": "+2 Wybuchowe Runy i +14◈",
			"brick_hp_mult": 1.20,
			"extra_sentinels": 1,
			"extra_explosives": 2,
			"bonus_shards": 14,
		},
	]
	var odnowa_pool: Array[Dictionary] = [
		{
			"id": "sanctuary_blessing",
			"door_kind": "ODNOWA",
			"title": "Ołtarz Odnowy",
			"risk": "Wieże strzelają o 20% szybciej",
			"reward": "Pełne leczenie HP i +6◈",
			"enemy_fire_rate_mult": 1.20,
			"full_heal_on_start": true,
			"bonus_shards": 6,
		},
	]

	skarb_pool.shuffle()
	walka_pool.shuffle()
	odnowa_pool.shuffle()

	var picked: Array[Dictionary] = [
		skarb_pool[0],
		walka_pool[0],
		odnowa_pool[0],
	]
	if is_boss:
		picked[1]["door_kind"] = "BOSS"
		picked[1]["title"] = "BOSS • " + str(picked[1]["title"])

	picked.shuffle()
	var out: Array[MapModifier] = []
	for d: Dictionary in picked:
		var m := MapModifier.new()
		m.id = str(d["id"])
		m.door_kind = str(d["door_kind"])
		m.title = str(d["title"])
		m.risk_text = str(d["risk"])
		m.reward_text = str(d["reward"])
		m.enemy_fire_rate_mult = float(d.get("enemy_fire_rate_mult", 1.0))
		m.brick_hp_mult = float(d.get("brick_hp_mult", 1.0))
		m.extra_sentinels = int(d.get("extra_sentinels", 0))
		m.extra_bumpers = int(d.get("extra_bumpers", 0))
		m.extra_explosives = int(d.get("extra_explosives", 0))
		m.bonus_loot_chance = float(d.get("bonus_loot_chance", 0.0))
		m.bonus_shards = int(d.get("bonus_shards", 0))
		m.bonus_pierce = int(d.get("bonus_pierce", 0))
		m.combo_gain_mult = int(d.get("combo_gain_mult", 1))
		m.full_heal_on_start = bool(d.get("full_heal_on_start", false))
		out.append(m)
	return out
