class_name HeroStats
extends RefCounted

const BASE_MAX_HP: float = 14.0
const BASE_ATTACK: float = 2.0
const BASE_MOVE_SPEED: float = 4.0
const BASE_BALLS: int = 1
const BASE_BOUNCES: int = 8
const BASE_SHIELD_PER_LOOP: int = 0
const SPEED_PX_PER_POINT: float = 14.0
const BASE_ATTACK_RANGE: float = 68.0
const BASE_ATTACK_INTERVAL: float = 1.05
const RANGE_PX_PER_TIER: float = 22.0
const BASE_FIRE_INTERVAL: float = 1.05
const BASE_LOOT_CHANCE: float = 0.22
const BASE_MAP_HEAL: float = 2.0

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

# Loop Hero Arkanoid stats
var balls_per_salvo: int = BASE_BALLS
var max_bounces: int = BASE_BOUNCES
var shield_per_loop: int = BASE_SHIELD_PER_LOOP
var regen_per_loop: int = 0
var splash_radius: float = 0.0
var board_meadow_heal: int = 0
var board_forge_atk: int = 0
var board_quarry_hp: int = 0
var board_beacon_bounces: int = 0
var board_beacon_count: int = 0

var highest_rarity: int = ItemData.Rarity.NORMAL

# Equipped gear flags
var has_weapon: bool = false
var has_boots: bool = false
var has_armor: bool = false
var has_helm: bool = false
var has_offhand: bool = false

# Compatibility fields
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

var active_series: Array[Dictionary] = []
var active_combos: Array[Dictionary] = []
var synergy_links: Array[Dictionary] = []
var item_star_hits: Dictionary = {}
var relic_amps: Dictionary = {}
var relic_combo_ids: Dictionary = {}

var armor: float = 0.0
var paddle_width: float = 104.0
var orb_damage: float = BASE_ATTACK
var orb_speed: float = 340.0
var orb_size_mult: float = 1.0
var crit_chance: float = 0.08
var crit_mult: float = 1.65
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
	return clampf(move_speed * SPEED_PX_PER_POINT, 40.0, 260.0)


func get_paddle_speed_px() -> float:
	return clampf(240.0 + move_speed * 34.0, 220.0, 620.0)


func recalculate(equipped: Dictionary) -> void:
	recalculate_loop_hero(equipped, {})


func recalculate_from_grid(placed_items: Array[Dictionary], _skills: Dictionary = {}) -> void:
	var gear: Dictionary = {}
	for i in placed_items.size():
		gear[str(i)] = placed_items[i].get("item", null)
	recalculate_loop_hero(gear, {})


func recalculate_from_loadout(gear_slots: Dictionary, _placed_items: Array[Dictionary] = [], _skills: Dictionary = {}) -> void:
	recalculate_loop_hero(gear_slots, {})


func recalculate_loop_hero(gear_slots: Dictionary, board_bonuses: Dictionary = {}) -> void:
	max_hp = BASE_MAX_HP
	attack_damage = BASE_ATTACK
	move_speed = BASE_MOVE_SPEED
	balls_per_salvo = BASE_BALLS
	max_bounces = BASE_BOUNCES
	shield_per_loop = BASE_SHIELD_PER_LOOP
	regen_per_loop = 0
	pierce_count = 0
	splash_radius = 0.0
	crit_chance = 0.08
	life_leech_per_kill = 0.0
	highest_rarity = ItemData.Rarity.NORMAL

	var extra_paddle_w: float = 0.0
	var gear_speed_mult: float = 1.0

	has_weapon = gear_slots.get("launcher", null) != null
	has_armor = gear_slots.get("hull", null) != null
	has_offhand = gear_slots.get("shield", null) != null
	has_boots = gear_slots.get("charm", null) != null

	for key in gear_slots.keys():
		var item: ItemData = gear_slots[key] as ItemData
		if item == null:
			continue
		if int(item.rarity) > highest_rarity:
			highest_rarity = int(item.rarity)
		var mods: Dictionary = item.modifiers
		attack_damage += float(mods.get("attack_damage", 0.0))
		max_hp += float(mods.get("max_hp", 0.0))
		shield_per_loop += int(round(float(mods.get("shield_per_loop", 0.0))))
		regen_per_loop += int(round(float(mods.get("regen_per_loop", 0.0))))
		move_speed += float(mods.get("move_speed", 0.0))
		balls_per_salvo += int(round(float(mods.get("extra_balls", 0.0))))
		max_bounces += int(round(float(mods.get("extra_bounces", 0.0))))
		extra_paddle_w += float(mods.get("paddle_width", 0.0))
		splash_radius = maxf(splash_radius, float(mods.get("splash_radius", 0.0)))
		pierce_count += int(round(float(mods.get("pierce", 0.0))))
		crit_chance += float(mods.get("crit_chance", 0.0))

	# Board tile bonuses from Loop Hero arena grid
	board_meadow_heal = int(board_bonuses.get("meadow_heal", 0))
	board_forge_atk = int(board_bonuses.get("forge_atk", 0))
	board_quarry_hp = int(board_bonuses.get("quarry_hp", 0))
	board_beacon_bounces = int(board_bonuses.get("beacon_bounces", 0))
	board_beacon_count = int(board_bonuses.get("beacon_count", board_beacon_bounces))

	attack_damage += float(board_forge_atk)
	max_hp += float(board_quarry_hp)
	max_bounces += board_beacon_bounces
	regen_per_loop += board_meadow_heal
	gear_speed_mult += float(board_beacon_count) * 0.12

	max_hp = clampf(round(max_hp), 6.0, 120.0)
	attack_damage = clampf(attack_damage, 1.0, 40.0)
	move_speed = clampf(move_speed, 2.0, 16.0)
	balls_per_salvo = clampi(balls_per_salvo, 1, 5)
	max_bounces = clampi(max_bounces, 5, 22)
	shield_per_loop = clampi(shield_per_loop, 0, 25)
	regen_per_loop = clampi(regen_per_loop, 0, 20)
	pierce_count = clampi(pierce_count, 0, 4)
	crit_chance = clampf(crit_chance, 0.0, 0.65)

	bonus_hp = max_hp - BASE_MAX_HP
	bonus_attack = attack_damage - BASE_ATTACK
	bonus_speed = move_speed - BASE_MOVE_SPEED

	orb_damage = maxf(1.0, attack_damage)
	orb_speed = clampf((330.0 + bonus_speed * 14.0) * gear_speed_mult, 290.0, 560.0)
	paddle_width = clampf(108.0 + extra_paddle_w + minf(24.0, bonus_hp * 0.7), 96.0, 190.0)
	map_heal = float(regen_per_loop)
