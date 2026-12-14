class_name HeroStats
extends RefCounted

const BASE_MAX_HP: float = 10.0
const BASE_ATTACK: float = 1.0
const BASE_MOVE_SPEED: float = 3.0
const SPEED_PX_PER_POINT: float = 14.0
const BASE_ATTACK_RANGE: float = 54.0
const BASE_ATTACK_INTERVAL: float = 1.05
const RANGE_PX_PER_TIER: float = 22.0
const BASE_FIRE_INTERVAL: float = 1.05
const BASE_LOOT_CHANCE: float = 0.18
const BASE_MAP_HEAL: float = 3.0

var max_hp: float = BASE_MAX_HP
var attack_damage: float = BASE_ATTACK
var move_speed: float = BASE_MOVE_SPEED
var attack_range: float = BASE_ATTACK_RANGE
var bonus_range_tiers: int = 0
var attack_interval: float = BASE_ATTACK_INTERVAL
var cleave_arc_deg: float = 85.0
var fire_interval: float = BASE_FIRE_INTERVAL
var loot_chance: float = BASE_LOOT_CHANCE
var map_heal: float = BASE_MAP_HEAL

var bonus_hp: float = 0.0
var bonus_attack: float = 0.0
var bonus_speed: float = 0.0

var highest_rarity: int = ItemData.Rarity.NORMAL

# Equipped gear flags
var has_weapon: bool = false
var has_boots: bool = false
var has_armor: bool = false
var has_helm: bool = false
var has_offhand: bool = false

# Perks & active skills
var has_dodge_roll: bool = false
var dodge_roll_rank: int = 0
var has_double_shot: bool = false
var has_auto_shield: bool = false
var auto_shield_rank: int = 0
var has_ricochet: bool = false
var has_shockwave: bool = false
var shockwave_rank: int = 0
var has_blade_throw: bool = false
var blade_throw_rank: int = 0
var life_leech_per_kill: float = 0.0
var acquired_skills: Dictionary = {}
var skill_tags: Array[Dictionary] = []
var active_perks: PackedStringArray = PackedStringArray()

# Gear Series & Relic Combos
var active_series: Array[Dictionary] = []
var active_combos: Array[Dictionary] = []
var synergy_links: Array[Dictionary] = []
var item_star_hits: Dictionary = {}
var relic_amps: Dictionary = {}
var relic_combo_ids: Dictionary = {}

# Legacy compatibility fields
var armor: float = 0.0
var paddle_width: float = 96.0
var orb_damage: float = BASE_ATTACK
var orb_speed: float = 345.0
var orb_size_mult: float = 1.0
var crit_chance: float = 0.0
var crit_mult: float = 1.5
var strike_radius: float = 24.0
var echo_orb_chance: float = 0.0
var pierce_count: int = 0
var chain_lightning_chance: float = 0.0
var nova_damage: float = 0.0
var leech_hp: float = 0.0
var set_counts: Dictionary = {}
var set_phantom_3: bool = false
var set_cathedral_3: bool = false
var set_storm_3: bool = false
var has_ram_aegis: bool = false


func get_move_speed_px() -> float:
	return clampf(move_speed * SPEED_PX_PER_POINT, 28.0, 224.0)


func recalculate(equipped: Dictionary) -> void:
	recalculate_from_loadout(equipped, [], {})


func recalculate_from_grid(placed_items: Array[Dictionary], skills: Dictionary = {}) -> void:
	recalculate_from_loadout({}, placed_items, skills)


func recalculate_from_loadout(gear_slots: Dictionary, placed_relics: Array[Dictionary], skills: Dictionary = {}) -> void:
	max_hp = BASE_MAX_HP
	attack_damage = BASE_ATTACK
	move_speed = BASE_MOVE_SPEED
	bonus_range_tiers = 0
	loot_chance = BASE_LOOT_CHANCE
	map_heal = BASE_MAP_HEAL
	highest_rarity = ItemData.Rarity.NORMAL

	has_weapon = false
	has_boots = false
	has_armor = false
	has_helm = false
	has_offhand = false
	has_dodge_roll = false
	dodge_roll_rank = 0
	has_double_shot = false
	has_auto_shield = false
	auto_shield_rank = 0
	has_ricochet = false
	has_shockwave = false
	shockwave_rank = 0
	has_blade_throw = false
	blade_throw_rank = 0
	life_leech_per_kill = 0.0
	acquired_skills = skills.duplicate(true)
	skill_tags.clear()

	active_perks.clear()
	active_series.clear()
	active_combos.clear()
	synergy_links.clear()
	item_star_hits.clear()
	relic_amps.clear()
	relic_combo_ids.clear()

	var perk_seen: Dictionary = {}
	var series_counts: Dictionary = {}
	var storm_atk_spd_mult: float = 1.0

	# Phase 1: Sum Paper-Doll Gear modifiers & count Gear Series
	for g_key_var in gear_slots.keys():
		var g_key: String = str(g_key_var)
		var g_item: ItemData = gear_slots.get(g_key, null) as ItemData
		if g_item == null:
			continue
		if g_item.slot_type == ItemData.SlotType.WEAPON:
			has_weapon = true
		elif g_item.slot_type == ItemData.SlotType.BOOTS:
			has_boots = true
		elif g_item.slot_type == ItemData.SlotType.ARMOR:
			has_armor = true
		elif g_item.slot_type == ItemData.SlotType.HELM:
			has_helm = true
		elif g_item.slot_type == ItemData.SlotType.OFFHAND:
			has_offhand = true

		if int(g_item.rarity) > highest_rarity:
			highest_rarity = int(g_item.rarity)

		var mods: Dictionary = g_item.modifiers
		max_hp += float(mods.get("max_hp", 0.0))
		attack_damage += float(mods.get("attack_damage", 0.0))
		move_speed += float(mods.get("move_speed", 0.0))
		bonus_range_tiers += int(round(float(mods.get("attack_range", 0.0))))

		if not g_item.series_id.is_empty():
			series_counts[g_item.series_id] = int(series_counts.get(g_item.series_id, 0)) + 1

		_apply_special_perk(g_item.special_perk, perk_seen)

	# Apply Gear Series bonuses (2+ matching pieces on Paper-Doll)
	for sid_var in series_counts.keys():
		var sid: String = str(sid_var)
		var cnt: int = int(series_counts[sid])
		if cnt < 2:
			continue
		var sname: String = ItemData.get_series_name(sid)
		active_series.append({
			"id": sid,
			"name": "Seria %s (%d)" % [sname, cnt],
			"desc": ItemData.get_series_bonus_desc(sid),
			"count": cnt,
			"color": ItemData.get_series_color(sid),
		})
		match sid:
			"crimson":
				attack_damage += 1.0
				move_speed += 2.0
			"iron":
				max_hp += 4.0
				attack_damage += 1.0
			"storm":
				move_speed += 2.0
				storm_atk_spd_mult = 0.78
			"sun":
				max_hp += 3.0
				has_auto_shield = true
				auto_shield_rank = maxi(auto_shield_rank, 1)

	# Phase 2: Evaluate Relic-to-Relic orthogonal adjacency combos in Backpack
	var n_relics: int = placed_relics.size()
	for entry: Dictionary in placed_relics:
		var r_item: ItemData = entry.get("item", null) as ItemData
		if r_item == null:
			continue
		if int(r_item.rarity) > highest_rarity:
			highest_rarity = int(r_item.rarity)
		relic_amps[r_item.id] = 1.0 + float(int(r_item.rarity)) * 0.15
		relic_combo_ids[r_item.id] = []
		_apply_special_perk(r_item.special_perk, perk_seen)

	var combo_registry: Dictionary = {}
	var link_col := Color(0.96, 0.78, 0.28, 1.0)
	for i in range(n_relics):
		var item_a: ItemData = placed_relics[i].get("item", null) as ItemData
		if item_a == null or not item_a.is_relic():
			continue
		var pos_a: Vector2i = placed_relics[i].get("pos", Vector2i.ZERO)
		for j in range(i + 1, n_relics):
			var item_b: ItemData = placed_relics[j].get("item", null) as ItemData
			if item_b == null or not item_b.is_relic():
				continue
			var pos_b: Vector2i = placed_relics[j].get("pos", Vector2i.ZERO)
			if not ItemData.are_items_adjacent(item_a, pos_a, item_b, pos_b):
				continue
			var combo: Dictionary = ItemData.get_combo_between(item_a, item_b)
			if combo.is_empty():
				continue

			var amp_val: float = float(combo.get("ring_amp", 0.0))
			if amp_val > 0.0:
				var target_item: ItemData = item_b if item_a.slot_type == ItemData.SlotType.RING else item_a
				relic_amps[target_item.id] = float(relic_amps.get(target_item.id, 1.0)) + amp_val

			attack_damage += float(combo.get("atk", 0.0))
			max_hp += float(combo.get("hp", 0.0))
			move_speed += float(combo.get("spd", 0.0))

			var cid: String = str(combo.get("id", ""))
			if not cid.is_empty():
				(relic_combo_ids[item_a.id] as Array).append(cid)
				(relic_combo_ids[item_b.id] as Array).append(cid)

			var cname: String = str(combo.get("name", "Combo"))
			var cdesc: String = str(combo.get("desc", ""))
			_register_combo(combo_registry, cname, cdesc, [item_a.id, item_b.id], link_col)
			item_star_hits[item_a.id] = int(item_star_hits.get(item_a.id, 0)) + 1
			item_star_hits[item_b.id] = int(item_star_hits.get(item_b.id, 0)) + 1
			var center_a: Vector2 = Vector2(pos_a) + Vector2(item_a.get_grid_size()) * 0.5
			var center_b: Vector2 = Vector2(pos_b) + Vector2(item_b.get_grid_size()) * 0.5
			synergy_links.append({
				"from_item": item_a,
				"to_item": item_b,
				"from_cell": center_a,
				"to_cell": center_b,
				"name": cname,
				"desc": cdesc,
				"color": link_col,
			})

	# Phase 3: Apply acquired Hades/VS skills
	var r_dodge: int = int(skills.get("dodge_roll", 0))
	if r_dodge > 0:
		has_dodge_roll = true
		dodge_roll_rank = maxi(dodge_roll_rank, r_dodge)
		_add_perk_tag(perk_seen, "Przewrót" if r_dodge == 1 else "Przewrót %d" % r_dodge)

	var r_shock: int = int(skills.get("shockwave_slash", 0))
	if r_shock > 0:
		has_shockwave = true
		shockwave_rank += r_shock
		_add_perk_tag(perk_seen, "Fala Ciosu" if r_shock == 1 else "Fala %d" % r_shock)

	var r_shield: int = int(skills.get("auto_shield", 0))
	if r_shield > 0:
		has_auto_shield = true
		auto_shield_rank += r_shield
		_add_perk_tag(perk_seen, "Tarcza")

	var r_blade: int = int(skills.get("blade_throw", 0))
	if r_blade > 0:
		has_blade_throw = true
		blade_throw_rank = r_blade
		_add_perk_tag(perk_seen, "Rzut Ostrzem" if r_blade == 1 else "Ostrze %d" % r_blade)

	var r_swift: int = int(skills.get("swift_step", 0))
	if r_swift > 0:
		move_speed += float(r_swift) * 2.0

	var r_heavy: int = int(skills.get("heavy_arm", 0))
	if r_heavy > 0:
		attack_damage += float(r_heavy) * 1.0
		bonus_range_tiers += r_heavy

	var r_vit: int = int(skills.get("vitality", 0))
	if r_vit > 0:
		max_hp += float(r_vit) * 4.0

	var r_quick: int = int(skills.get("quick_swing", 0))
	var r_wide: int = int(skills.get("wide_cleave", 0))
	var r_leech: int = int(skills.get("life_leech", 0))
	if r_leech > 0:
		life_leech_per_kill = float(r_leech) * 1.0

	# Populate readable skill_tags for ALL acquired skills (active & passive)
	for sid_var in skills.keys():
		var sid: String = str(sid_var)
		var rank: int = int(skills.get(sid_var, 0))
		if rank <= 0:
			continue
		var sdef: Dictionary = SkillPool.get_skill_def(sid)
		if sdef.is_empty():
			continue
		var sname: String = str(sdef.get("name", sid))
		var roman: PackedStringArray = ["", "I", "II", "III", "IV", "V"]
		var lbl: String = sname if rank == 1 else "%s %s" % [sname, roman[mini(rank, 5)]]
		skill_tags.append({"label": lbl, "kind": str(sdef.get("kind", "passive")), "desc": str(sdef.get("desc", ""))})

	for c_name: String in combo_registry.keys():
		active_combos.append(combo_registry[c_name])

	max_hp = clampf(max_hp, 6.0, 99.0)
	attack_damage = clampf(attack_damage, 1.0, 40.0)
	move_speed = clampf(move_speed, 2.0, 16.0)
	attack_range = clampf(BASE_ATTACK_RANGE + float(bonus_range_tiers) * RANGE_PX_PER_TIER, 48.0, 175.0)
	cleave_arc_deg = 85.0 + float(r_wide) * 32.0 + (20.0 if has_weapon else 0.0)

	bonus_hp = max_hp - BASE_MAX_HP
	bonus_attack = attack_damage - BASE_ATTACK
	bonus_speed = move_speed - BASE_MOVE_SPEED
	attack_interval = clampf(BASE_ATTACK_INTERVAL * storm_atk_spd_mult * pow(0.85, r_quick) - bonus_speed * 0.025, 0.34, 1.15)
	fire_interval = attack_interval

	orb_damage = attack_damage


func _apply_special_perk(perk: String, perk_seen: Dictionary) -> void:
	if perk.is_empty():
		return
	match perk:
		"dodge_roll":
			has_dodge_roll = true
			dodge_roll_rank = maxi(dodge_roll_rank, 1)
			_add_perk_tag(perk_seen, "Przewrót")
		"double_shot":
			has_double_shot = true
			has_shockwave = true
			shockwave_rank = maxi(shockwave_rank, 1)
			_add_perk_tag(perk_seen, "Fala Ostrza")
		"auto_shield":
			has_auto_shield = true
			auto_shield_rank = maxi(auto_shield_rank, 1)
			_add_perk_tag(perk_seen, "Tarcza")
		"ricochet":
			has_ricochet = true
			_add_perk_tag(perk_seen, "Rykoszet")


func _add_perk_tag(seen: Dictionary, label: String) -> void:
	if not seen.has(label):
		seen[label] = true
		active_perks.append(label)


func _register_combo(registry: Dictionary, c_name: String, c_desc: String, item_ids: Array, col: Color) -> void:
	if not registry.has(c_name):
		registry[c_name] = {"name": c_name, "desc": c_desc, "items": item_ids, "color": col}
