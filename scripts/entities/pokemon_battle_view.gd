class_name PokemonBattleView
extends Node2D

# Unified Bright Cozy Cartoon Palette
const OUTLINE_INK: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16
const MEADOW_GRASS: Color = Color(0.490, 0.745, 0.376, 1.0) # #7DBE60
const PANEL_BG: Color = Color(0.969, 0.925, 0.831, 1.0) # #F7ECD4
const PANEL_INSET: Color = Color(0.902, 0.835, 0.706, 1.0) # #E6D5B4
const CARD_SURFACE: Color = Color(0.992, 0.969, 0.914, 1.0) # #FDF7E9
const CARD_HOVER: Color = Color(1.000, 0.988, 0.953, 1.0) # #FFFDF3
const BORDER_WARM: Color = Color(0.557, 0.427, 0.298, 1.0) # #8E6D4C
const TEXT_DARK: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16
const TEXT_MUTED: Color = Color(0.435, 0.341, 0.247, 1.0) # #6F573F
const SUNNY_GOLD: Color = Color(0.922, 0.643, 0.125, 1.0) # #EBA420
const BERRY_RED: Color = Color(0.859, 0.267, 0.275, 1.0) # #DB4446
const SKY_BLUE: Color = Color(0.247, 0.588, 0.871, 1.0) # #3F96DE
const LEAF_GREEN: Color = Color(0.239, 0.659, 0.357, 1.0) # #3DA85B

const SKY_TOP: Color = Color(0.553, 0.816, 0.941, 1.0) # #8DD0F0
const SKY_BOTTOM: Color = Color(0.824, 0.945, 0.988, 1.0) # #D2F1FC
const HILL_FAR: Color = Color(0.416, 0.690, 0.298, 1.0) # #6AB04C
const HILL_NEAR: Color = Color(0.329, 0.580, 0.227, 1.0) # #54943A

const ARENA_W: float = 860.0
const ARENA_H: float = 720.0
const HUD_SAFE_Y: float = 64.0
const MEADOW_TOP_Y: float = 430.0

const HERO_BASE_POS: Vector2 = Vector2(225.0, 445.0)
const ENEMY_BASE_POS: Vector2 = Vector2(635.0, 445.0)
const PROJ_START_POS: Vector2 = Vector2(255.0, 435.0)
const PROJ_END_POS: Vector2 = Vector2(605.0, 435.0)

const PHASE_RIBBON_RECT: Rect2 = Rect2(150.0, 74.0, 560.0, 44.0)
const CALLOUT_RECT: Rect2 = Rect2(70.0, 582.0, 720.0, 68.0)

var _hero: Hero = null
var _enemy: Enemy = null

var _display_font: Font = null
var _body_font: Font = null

var _t: float = 0.0
var _hero_flash: float = 0.0
var _enemy_flash: float = 0.0
var _hero_lunge_t: float = 0.0
var _enemy_lunge_t: float = 0.0

var _enemy_telegraph: float = 0.0
var _turn_num: int = 1
var _phase_title: String = "TURA 1 — UKŁADANIE"
var _callout_text: String = ""
var _callout_col: Color = TEXT_DARK
var _enemy_intent_text: String = ""
var _is_prep: bool = true
var _intro_t: float = 0.0
var _outro_t: float = 0.0
var _victory_banner: String = ""

var _projectiles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _rings: Array[Dictionary] = []


func _init() -> void:
	visible = false
	_display_font = CartoonThemeFactory.create_display_font()
	_body_font = CartoonThemeFactory.create_body_font()


func start_battle(p_hero: Hero, p_enemy: Enemy) -> void:
	_hero = p_hero
	_enemy = p_enemy
	_projectiles.clear()
	_popups.clear()
	_rings.clear()
	_hero_flash = 0.0
	_enemy_flash = 0.0
	_hero_lunge_t = 0.0
	_enemy_lunge_t = 0.0
	_enemy_telegraph = 0.0
	_turn_num = 1
	_phase_title = "TURA 1 — UKŁADANIE"
	_callout_text = ""
	_callout_col = TEXT_DARK
	_enemy_intent_text = ""
	_is_prep = true
	_intro_t = 0.0
	_outro_t = 0.0
	_victory_banner = ""
	visible = true
	queue_redraw()


func end_battle() -> void:
	_hero = null
	_enemy = null
	_projectiles.clear()
	_popups.clear()
	_rings.clear()
	_victory_banner = ""
	visible = false
	queue_redraw()


func set_turn_state(
	turn_num: int,
	phase_title: String,
	callout_text: String,
	callout_col: Color,
	enemy_intent_text: String,
	is_prep: bool,
	intro_t: float = 0.0,
	outro_t: float = 0.0,
	victory_banner: String = ""
) -> void:
	_turn_num = turn_num
	_phase_title = phase_title
	_callout_text = callout_text
	_callout_col = callout_col
	_enemy_intent_text = enemy_intent_text
	_is_prep = is_prep
	_intro_t = clampf(intro_t, 0.0, 1.0)
	_outro_t = clampf(outro_t, 0.0, 1.0)
	_victory_banner = victory_banner
	queue_redraw()


func trigger_hero_attack(dmg: float, label: String, col: Color, proj_kind: String = "peck") -> void:
	_hero_lunge_t = 1.0
	_enemy_flash = 0.24

	_projectiles.append({
		"kind": proj_kind,
		"from": PROJ_START_POS,
		"to": PROJ_END_POS,
		"t": 0.0,
		"duration": 0.26,
		"color": col,
	})

	var dmg_str: String = _format_num(dmg)
	var popup_text: String = label if not label.is_empty() else ("-%s" % dmg_str)
	_spawn_popup(PROJ_END_POS + Vector2(randf_range(-16.0, 16.0), -58.0), popup_text, col)
	queue_redraw()


func trigger_hero_buff(label: String, col: Color) -> void:
	_spawn_popup(HERO_BASE_POS + Vector2(0.0, -72.0), label, col)
	_rings.append({
		"center": HERO_BASE_POS + Vector2(0.0, 6.0),
		"t": 0.0,
		"duration": 0.52,
		"max_radius": 72.0,
		"color": col,
	})
	queue_redraw()


func trigger_enemy_attack(dmg: float, blocked_label: String = "") -> void:
	_enemy_lunge_t = 1.0

	if blocked_label.is_empty():
		_hero_flash = 0.25
		var dmg_str: String = _format_num(dmg)
		_spawn_popup(HERO_BASE_POS + Vector2(0.0, -70.0), "-%s HP" % dmg_str, BERRY_RED)
	else:
		_spawn_popup(HERO_BASE_POS + Vector2(0.0, -70.0), blocked_label, SKY_BLUE)
		_rings.append({
			"center": HERO_BASE_POS + Vector2(0.0, 4.0),
			"t": 0.0,
			"duration": 0.42,
			"max_radius": 62.0,
			"color": SKY_BLUE,
		})

	queue_redraw()


func step_anim(dt: float, enemy_telegraph: float = 0.0) -> void:
	_t += dt
	_hero_flash = maxf(0.0, _hero_flash - dt)
	_enemy_flash = maxf(0.0, _enemy_flash - dt)
	_hero_lunge_t = maxf(0.0, _hero_lunge_t - dt * 3.8)
	_enemy_lunge_t = maxf(0.0, _enemy_lunge_t - dt * 3.8)
	_enemy_telegraph = clampf(enemy_telegraph, 0.0, 1.0)

	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		p["t"] = float(p["t"]) + dt
		if float(p["t"]) >= float(p["duration"]):
			_projectiles.remove_at(i)

	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["t"] = float(pop["t"]) + dt
		pop["pos"] = (pop["pos"] as Vector2) + Vector2(0.0, -34.0 * dt)
		if float(pop["t"]) >= float(pop["duration"]):
			_popups.remove_at(i)

	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["t"] = float(r["t"]) + dt
		if float(r["t"]) >= float(r["duration"]):
			_rings.remove_at(i)

	queue_redraw()


func _draw() -> void:
	if not visible:
		return

	_draw_backdrop()
	_draw_combatants()
	_draw_enemy_intent_bubble()
	_draw_hero_status_card()
	_draw_enemy_status_card()
	_draw_rings()
	_draw_projectiles()
	_draw_popups()
	_draw_phase_ribbon()
	_draw_callout_strip()
	_draw_victory_banner()
	_draw_transition_overlays()


func _draw_backdrop() -> void:
	# Bright pastel sky gradient (y: 64..430)
	var sky_h: float = MEADOW_TOP_Y - HUD_SAFE_Y
	var bands: int = 12
	var band_h: float = sky_h / float(bands)
	for i in range(bands):
		var frac: float = float(i) / float(bands - 1)
		var col: Color = SKY_TOP.lerp(SKY_BOTTOM, frac)
		draw_rect(Rect2(0.0, HUD_SAFE_Y + float(i) * band_h, ARENA_W, band_h + 1.0), col, true)

	# Warm sun in upper left sky
	var sun_pos := Vector2(105.0, 138.0)
	draw_circle(sun_pos, 42.0, Color(SUNNY_GOLD.r, SUNNY_GOLD.g, SUNNY_GOLD.b, 0.22))
	draw_circle(sun_pos, 28.0, Color(1.0, 0.90, 0.45, 1.0))
	draw_arc(sun_pos, 28.0, 0.0, TAU, 28, OUTLINE_INK, 2.0)

	# Gently drifting fluffy white cartoon clouds
	_draw_cloud(Vector2(fmod(190.0 + _t * 9.0, ARENA_W + 180.0) - 90.0, 146.0), 1.0)
	_draw_cloud(Vector2(fmod(490.0 + _t * 6.5, ARENA_W + 180.0) - 90.0, 178.0), 0.85)
	_draw_cloud(Vector2(fmod(740.0 + _t * 11.0, ARENA_W + 180.0) - 90.0, 128.0), 0.72)

	# Sunny rolling hills behind the meadow
	_draw_rolling_hill(Vector2(220.0, MEADOW_TOP_Y + 28.0), 340.0, 118.0, HILL_FAR)
	_draw_rolling_hill(Vector2(680.0, MEADOW_TOP_Y + 34.0), 360.0, 130.0, HILL_FAR)
	_draw_rolling_hill(Vector2(450.0, MEADOW_TOP_Y + 42.0), 390.0, 96.0, HILL_NEAR)

	# Distant cute red wooden barn silhouette
	_draw_distant_barn(Vector2(150.0, 344.0))

	# Round cartoon pine trees along the hills
	_draw_round_pine(Vector2(66.0, 354.0), 0.95)
	_draw_round_pine(Vector2(246.0, 358.0), 0.78)
	_draw_round_pine(Vector2(548.0, 356.0), 0.85)
	_draw_round_pine(Vector2(762.0, 348.0), 1.05)
	_draw_round_pine(Vector2(812.0, 362.0), 0.76)

	# Sunlit meadow stage floor (y: 430..720)
	draw_rect(Rect2(0.0, MEADOW_TOP_Y, ARENA_W, ARENA_H - MEADOW_TOP_Y), MEADOW_GRASS, true)
	draw_rect(Rect2(0.0, 560.0, ARENA_W, ARENA_H - 560.0), Color(0.427, 0.678, 0.322, 1.0), true)
	draw_line(Vector2(0.0, MEADOW_TOP_Y), Vector2(ARENA_W, MEADOW_TOP_Y), OUTLINE_INK, 2.5)

	# Cute daisies scattered on meadow
	var daisy_spots: Array[Vector2] = [
		Vector2(68.0, 466.0), Vector2(124.0, 520.0), Vector2(362.0, 458.0),
		Vector2(458.0, 502.0), Vector2(512.0, 452.0), Vector2(772.0, 470.0),
		Vector2(798.0, 536.0), Vector2(396.0, 548.0),
	]
	for d_pos in daisy_spots:
		_draw_daisy(d_pos)

	# Soft oval ground shadows under both combatants
	_draw_ellipse(HERO_BASE_POS + Vector2(0.0, 34.0), 58.0, 15.0, Color(0.173, 0.118, 0.086, 0.24))
	_draw_ellipse(ENEMY_BASE_POS + Vector2(0.0, 34.0), 56.0, 15.0, Color(0.173, 0.118, 0.086, 0.24))


func _draw_cloud(center: Vector2, scale_f: float) -> void:
	var puffs: Array[Dictionary] = [
		{"off": Vector2(-28.0, 4.0), "r": 18.0},
		{"off": Vector2(-8.0, -6.0), "r": 24.0},
		{"off": Vector2(18.0, -2.0), "r": 20.0},
		{"off": Vector2(34.0, 6.0), "r": 15.0},
	]
	for p in puffs:
		draw_circle(center + (p["off"] as Vector2) * scale_f + Vector2(0.0, 3.0), float(p["r"]) * scale_f, Color(0.76, 0.90, 0.96, 0.85))
	for p in puffs:
		draw_circle(center + (p["off"] as Vector2) * scale_f, float(p["r"]) * scale_f, CARD_HOVER)


func _draw_rolling_hill(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps: int = 28
	for i in range(steps + 1):
		var a: float = PI + PI * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	pts.append(center + Vector2(rx, 40.0))
	pts.append(center + Vector2(-rx, 40.0))
	draw_colored_polygon(pts, col)


func _draw_distant_barn(base_pos: Vector2) -> void:
	var body_rect := Rect2(base_pos.x - 26.0, base_pos.y - 26.0, 52.0, 30.0)
	draw_rect(body_rect, BERRY_RED, true)
	draw_rect(body_rect, OUTLINE_INK, false, 1.8)
	var roof := PackedVector2Array([
		Vector2(base_pos.x - 32.0, base_pos.y - 26.0),
		Vector2(base_pos.x, base_pos.y - 46.0),
		Vector2(base_pos.x + 32.0, base_pos.y - 26.0),
	])
	draw_colored_polygon(roof, Color(0.68, 0.22, 0.22, 1.0))
	draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[0]]), OUTLINE_INK, 1.8)
	var door := Rect2(base_pos.x - 9.0, base_pos.y - 16.0, 18.0, 20.0)
	draw_rect(door, PANEL_INSET, true)
	draw_rect(door, OUTLINE_INK, false, 1.5)
	draw_line(door.position, door.position + door.size, BORDER_WARM, 1.2)
	draw_line(Vector2(door.position.x + door.size.x, door.position.y), Vector2(door.position.x, door.position.y + door.size.y), BORDER_WARM, 1.2)


func _draw_round_pine(base_pos: Vector2, scale_f: float) -> void:
	var trunk := Rect2(base_pos.x - 4.5 * scale_f, base_pos.y - 14.0 * scale_f, 9.0 * scale_f, 18.0 * scale_f)
	draw_rect(trunk, BORDER_WARM, true)
	draw_rect(trunk, OUTLINE_INK, false, 1.5)
	var c1: Vector2 = base_pos + Vector2(0.0, -24.0 * scale_f)
	var c2: Vector2 = base_pos + Vector2(0.0, -40.0 * scale_f)
	draw_circle(c1, 18.0 * scale_f, HILL_NEAR)
	draw_arc(c1, 18.0 * scale_f, 0.0, TAU, 20, OUTLINE_INK, 1.6)
	draw_circle(c2, 13.5 * scale_f, HILL_FAR)
	draw_arc(c2, 13.5 * scale_f, 0.0, TAU, 18, OUTLINE_INK, 1.6)


func _draw_daisy(pos: Vector2) -> void:
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		draw_circle(pos + Vector2(cos(a), sin(a)) * 4.2, 2.6, CARD_HOVER)
	draw_circle(pos, 2.5, SUNNY_GOLD)


func _draw_combatants() -> void:
	if _hero != null:
		var hero_lunge: Vector2 = Vector2(32.0, -10.0) * sin(_hero_lunge_t * PI)
		var hero_pos: Vector2 = HERO_BASE_POS + hero_lunge
		var shield_active: bool = _is_hero_shield_active()
		var fire_active: bool = _is_hero_fire_active()
		Hero.draw_chicken_sprite(
			self,
			hero_pos,
			1.75,
			true,
			_hero_flash > 0.0,
			_t,
			shield_active,
			fire_active,
			_hero.has_weapon,
			_hero.has_helm
		)

	if _enemy != null:
		var enemy_lunge: Vector2 = Vector2(-32.0, -8.0) * sin(_enemy_lunge_t * PI)
		var enemy_pos: Vector2 = ENEMY_BASE_POS + enemy_lunge
		Enemy.draw_animal_sprite(
			self,
			_enemy.archetype,
			enemy_pos,
			1.65,
			true,
			_enemy_flash > 0.0,
			_t,
			_enemy_telegraph
		)


func _draw_enemy_intent_bubble() -> void:
	if _enemy == null or _enemy_intent_text.is_empty():
		return

	var bubble_rect := Rect2(505.0, 286.0, 260.0, 48.0)
	_draw_rounded_box(bubble_rect, CARD_HOVER, OUTLINE_INK, 2.5, 16, Vector2(2.0, 3.0))

	# Pointer triangle toward enemy
	var tri := PackedVector2Array([
		Vector2(624.0, 332.0),
		Vector2(646.0, 332.0),
		Vector2(635.0, 346.0),
	])
	draw_colored_polygon(tri, CARD_HOVER)
	draw_line(tri[0], tri[2], OUTLINE_INK, 2.5)
	draw_line(tri[1], tri[2], OUTLINE_INK, 2.5)

	_draw_centered_text(
		_enemy_intent_text,
		Vector2(bubble_rect.position.x + bubble_rect.size.x * 0.5, bubble_rect.position.y + 27.0),
		_display_font,
		16,
		BERRY_RED
	)


func _draw_hero_status_card() -> void:
	if _hero == null:
		return

	var card := Rect2(85.0, 496.0, 280.0, 68.0)
	_draw_rounded_box(card, CARD_SURFACE, OUTLINE_INK, 2.5, 12, Vector2(2.0, 3.0))

	var x: float = card.position.x + 12.0
	var inner_w: float = card.size.x - 24.0
	var hp_val: float = maxf(0.0, _hero.hp)
	var hp_max: float = maxf(1.0, _hero.max_hp)
	var hp_ratio: float = clampf(hp_val / hp_max, 0.0, 1.0)

	draw_string(_display_font, Vector2(x, card.position.y + 20.0), "BOJOWA KURA", HORIZONTAL_ALIGNMENT_LEFT, inner_w - 88.0, 14, TEXT_DARK)
	draw_string(_display_font, Vector2(x, card.position.y + 20.0), "%s / %s" % [_format_num(hp_val), _format_num(hp_max)], HORIZONTAL_ALIGNMENT_RIGHT, inner_w, 13, TEXT_DARK)

	var hp_bar := Rect2(x, card.position.y + 25.0, inner_w, 12.0)
	_draw_cartoon_bar(hp_bar, hp_ratio, LEAF_GREEN if hp_ratio > 0.28 else BERRY_RED)

	# Active buff pills (y: 534..556)
	var pill_y: float = card.position.y + 42.0
	var pill_w: float = (inner_w - 15.0) / 4.0
	var pills: Array[Dictionary] = [
		{ "label": "TARCZA", "active": _is_hero_shield_active(), "color": SKY_BLUE },
		{ "label": "+ATK", "active": _is_hero_atk_active(), "color": SUNNY_GOLD },
		{ "label": "OGIEŃ", "active": _is_hero_fire_active(), "color": BERRY_RED },
		{ "label": "SZYBKOŚĆ", "active": _is_hero_speed_active(), "color": LEAF_GREEN },
	]
	for i in range(pills.size()):
		var info: Dictionary = pills[i]
		var px: float = x + float(i) * (pill_w + 5.0)
		var pill_rect := Rect2(px, pill_y, pill_w, 18.0)
		var active: bool = bool(info["active"])
		var p_col: Color = info["color"]
		var bg: Color = p_col if active else PANEL_INSET
		var border: Color = OUTLINE_INK if active else BORDER_WARM
		var txt_col: Color = CARD_HOVER if active else TEXT_MUTED

		_draw_rounded_box(pill_rect, bg, border, 1.5, 6, Vector2.ZERO)
		draw_string(_body_font, Vector2(px, pill_y + 13.0), str(info["label"]), HORIZONTAL_ALIGNMENT_CENTER, pill_w, 9, txt_col)


func _draw_enemy_status_card() -> void:
	if _enemy == null:
		return

	var card := Rect2(495.0, 496.0, 280.0, 68.0)
	_draw_rounded_box(card, CARD_SURFACE, OUTLINE_INK, 2.5, 12, Vector2(2.0, 3.0))

	var x: float = card.position.x + 12.0
	var inner_w: float = card.size.x - 24.0
	var enemy_name: String = _get_enemy_name().to_upper()
	var enemy_lvl: int = _get_enemy_level()

	draw_string(_display_font, Vector2(x, card.position.y + 20.0), enemy_name, HORIZONTAL_ALIGNMENT_LEFT, inner_w - 64.0, 14, TEXT_DARK)
	draw_string(_display_font, Vector2(x, card.position.y + 20.0), "POZ. %d" % enemy_lvl, HORIZONTAL_ALIGNMENT_RIGHT, inner_w, 13, TEXT_MUTED)

	var hp_val: float = maxf(0.0, _enemy.hp)
	var hp_max: float = maxf(1.0, _enemy.max_hp)
	var hp_ratio: float = clampf(hp_val / hp_max, 0.0, 1.0)
	var hp_bar := Rect2(x, card.position.y + 26.0, inner_w, 14.0)
	_draw_cartoon_bar(hp_bar, hp_ratio, LEAF_GREEN if hp_ratio > 0.30 else BERRY_RED)

	var hp_txt: String = "HP %s / %s" % [_format_num(hp_val), _format_num(hp_max)]
	draw_string(_body_font, Vector2(x, card.position.y + 56.0), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, inner_w, 12, TEXT_DARK)

	var block_hp: float = float(_get_prop(_enemy, "block_hp", 0.0))
	if block_hp > 0.0:
		var badge := Rect2(x + inner_w - 92.0, card.position.y + 43.0, 92.0, 19.0)
		_draw_rounded_box(badge, SKY_BLUE, OUTLINE_INK, 1.5, 7, Vector2.ZERO)
		draw_string(_body_font, Vector2(badge.position.x, badge.position.y + 13.5), "TARCZA %s" % _format_num(block_hp), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 10, CARD_HOVER)


func _draw_phase_ribbon() -> void:
	_draw_rounded_box(PHASE_RIBBON_RECT, PANEL_BG, OUTLINE_INK, 2.5, 16, Vector2(2.0, 3.0))
	var accent := Rect2(PHASE_RIBBON_RECT.position.x + 6.0, PHASE_RIBBON_RECT.position.y + 5.0, PHASE_RIBBON_RECT.size.x - 12.0, PHASE_RIBBON_RECT.size.y - 10.0)
	_draw_rounded_box(accent, CARD_SURFACE, BORDER_WARM, 1.2, 11, Vector2.ZERO)
	_draw_centered_text(
		_phase_title,
		Vector2(PHASE_RIBBON_RECT.position.x + PHASE_RIBBON_RECT.size.x * 0.5, PHASE_RIBBON_RECT.position.y + 24.0),
		_display_font,
		18,
		TEXT_DARK
	)


func _draw_callout_strip() -> void:
	if _is_prep:
		draw_string(
			_body_font,
			Vector2(CALLOUT_RECT.position.x, 594.0),
			"Najedź na przedmioty po prawej, ułóż je w Kurze i kliknij WALCZ!",
			HORIZONTAL_ALIGNMENT_CENTER,
			CALLOUT_RECT.size.x,
			15,
			TEXT_DARK
		)
		return

	if _callout_text.is_empty():
		return

	_draw_rounded_box(CALLOUT_RECT, CARD_SURFACE, OUTLINE_INK, 3.0, 16, Vector2(2.0, 3.0))
	var txt_col: Color = _callout_col if _callout_col != Color.WHITE else TEXT_DARK
	_draw_centered_text(
		_callout_text,
		Vector2(CALLOUT_RECT.position.x + CALLOUT_RECT.size.x * 0.5, CALLOUT_RECT.position.y + 38.0),
		_display_font,
		19,
		txt_col
	)


func _draw_rings() -> void:
	for r in _rings:
		var p: float = clampf(float(r["t"]) / maxf(0.01, float(r["duration"])), 0.0, 1.0)
		var radius: float = lerpf(18.0, float(r["max_radius"]), p)
		var col: Color = r["color"]
		col.a = (1.0 - p) * 0.85
		draw_arc(r["center"], radius, 0.0, TAU, 32, col, 3.5 * (1.0 - p * 0.5))


func _draw_projectiles() -> void:
	for p in _projectiles:
		var t_norm: float = clampf(float(p["t"]) / maxf(0.01, float(p["duration"])), 0.0, 1.0)
		var from_pt: Vector2 = p["from"]
		var to_pt: Vector2 = p["to"]
		var pos: Vector2 = from_pt.lerp(to_pt, t_norm)
		pos.y += -36.0 * sin(t_norm * PI)
		var col: Color = p["color"]
		var kind: String = str(p["kind"])

		match kind:
			"egg":
				draw_circle(pos, 11.0, CARD_HOVER)
				draw_arc(pos, 11.0, 0.0, TAU, 18, OUTLINE_INK, 2.2)
				draw_circle(pos + Vector2(-3.0, -2.0), 3.0, SUNNY_GOLD)
			"feather":
				var f_dir: Vector2 = (to_pt - from_pt).normalized()
				var perp: Vector2 = Vector2(-f_dir.y, f_dir.x)
				var pts := PackedVector2Array([
					pos + f_dir * 16.0,
					pos + perp * 6.5 - f_dir * 4.0,
					pos - f_dir * 14.0,
					pos - perp * 6.5 - f_dir * 4.0,
				])
				draw_colored_polygon(pts, col)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), OUTLINE_INK, 1.8)
			"fire":
				draw_circle(pos, 13.0, BERRY_RED)
				draw_arc(pos, 13.0, 0.0, TAU, 18, OUTLINE_INK, 2.0)
				draw_circle(pos + Vector2(2.0, -1.0), 7.5, SUNNY_GOLD)
			_:
				# "peck" default
				var p_dir: Vector2 = (to_pt - from_pt).normalized()
				draw_line(pos - p_dir * 14.0, pos + p_dir * 14.0, OUTLINE_INK, 7.0)
				draw_line(pos - p_dir * 14.0, pos + p_dir * 14.0, col, 4.0)
				draw_circle(pos + p_dir * 10.0, 6.0, CARD_HOVER)
				draw_arc(pos + p_dir * 10.0, 6.0, 0.0, TAU, 14, OUTLINE_INK, 1.8)


func _draw_popups() -> void:
	for pop in _popups:
		var p: float = clampf(float(pop["t"]) / maxf(0.01, float(pop["duration"])), 0.0, 1.0)
		var alpha: float = 1.0 if p < 0.65 else (1.0 - (p - 0.65) / 0.35)
		var pos: Vector2 = pop["pos"]
		var text: String = str(pop["text"])
		var col: Color = pop["color"]
		col.a = alpha

		var ink := Color(OUTLINE_INK.r, OUTLINE_INK.g, OUTLINE_INK.b, alpha)
		for off: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
			_draw_centered_text(text, pos + off, _display_font, 21, ink)
		_draw_centered_text(text, pos, _display_font, 21, col)


func _draw_victory_banner() -> void:
	if _victory_banner.is_empty():
		return

	var banner_rect := Rect2(180.0, 212.0, 500.0, 76.0)
	_draw_rounded_box(banner_rect, PANEL_BG, OUTLINE_INK, 3.0, 18, Vector2(3.0, 4.0))
	_draw_rounded_box(banner_rect.grow(-6.0), CARD_SURFACE, SUNNY_GOLD, 2.0, 12, Vector2.ZERO)
	_draw_centered_text(_victory_banner, Vector2(ARENA_W * 0.5, 254.0), _display_font, 26, TEXT_DARK)


func _draw_transition_overlays() -> void:
	if _intro_t > 0.0:
		var bar_h: float = ((ARENA_H - HUD_SAFE_Y) * 0.5) * _intro_t
		draw_rect(Rect2(0.0, HUD_SAFE_Y, ARENA_W, bar_h), OUTLINE_INK, true)
		draw_rect(Rect2(0.0, ARENA_H - bar_h, ARENA_W, bar_h), OUTLINE_INK, true)
		draw_line(Vector2(0.0, HUD_SAFE_Y + bar_h), Vector2(ARENA_W, HUD_SAFE_Y + bar_h), SUNNY_GOLD, 2.5)
		draw_line(Vector2(0.0, ARENA_H - bar_h), Vector2(ARENA_W, ARENA_H - bar_h), SUNNY_GOLD, 2.5)

	if _outro_t > 0.0:
		draw_rect(
			Rect2(0.0, HUD_SAFE_Y, ARENA_W, ARENA_H - HUD_SAFE_Y),
			Color(OUTLINE_INK.r, OUTLINE_INK.g, OUTLINE_INK.b, _outro_t * 0.82),
			true
		)


func _draw_rounded_box(rect: Rect2, bg_col: Color, border_col: Color, border_w: float, radius: int, shadow_off: Vector2) -> void:
	if shadow_off != Vector2.ZERO:
		var sh := StyleBoxFlat.new()
		sh.bg_color = Color(OUTLINE_INK.r, OUTLINE_INK.g, OUTLINE_INK.b, 0.22)
		sh.set_corner_radius_all(radius)
		draw_style_box(sh, Rect2(rect.position + shadow_off, rect.size))

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(int(ceilf(border_w)))
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, rect)


func _draw_cartoon_bar(rect: Rect2, ratio: float, fill_col: Color) -> void:
	_draw_rounded_box(rect, PANEL_INSET, OUTLINE_INK, 2.0, 6, Vector2.ZERO)
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if clamped > 0.0:
		var fill_w: float = maxf(6.0, (rect.size.x - 4.0) * clamped)
		var fill_rect := Rect2(rect.position + Vector2(2.0, 2.0), Vector2(fill_w, rect.size.y - 4.0))
		_draw_rounded_box(fill_rect, fill_col, fill_col, 0.0, 4, Vector2.ZERO)


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps: int = 32
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_centered_text(text: String, center: Vector2, font: Font, font_size: int, col: Color) -> void:
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(font, center - Vector2(sz.x * 0.5, -sz.y * 0.25), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _spawn_popup(pos: Vector2, text: String, col: Color) -> void:
	_popups.append({
		"pos": pos,
		"text": text,
		"color": col,
		"t": 0.0,
		"duration": 0.85,
	})


func _format_num(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return str(int(roundf(val)))
	return "%.1f" % val


func _get_prop(obj: Object, prop_name: String, default_val: Variant) -> Variant:
	if obj == null:
		return default_val
	var v: Variant = obj.get(prop_name)
	return default_val if v == null else v


func _get_enemy_name() -> String:
	var n: String = str(_get_prop(_enemy, "display_name", ""))
	return n if not n.is_empty() else "Leśny Stwór"


func _get_enemy_level() -> int:
	return int(_get_prop(_enemy, "level", 1))


func _is_hero_shield_active() -> bool:
	if _hero == null:
		return false
	return (
		bool(_get_prop(_hero, "shield_active", false))
		or float(_get_prop(_hero, "shield_hp", 0.0)) > 0.0
		or float(_get_prop(_hero, "shield", 0.0)) > 0.0
		or _hero.has_aegis_shield
	)


func _is_hero_fire_active() -> bool:
	if _hero == null:
		return false
	return (
		bool(_get_prop(_hero, "fire_active", false))
		or float(_get_prop(_hero, "fire_buff", 0.0)) > 0.0
		or float(_get_prop(_hero, "fire_timer", 0.0)) > 0.0
	)


func _is_hero_atk_active() -> bool:
	if _hero == null:
		return false
	return (
		bool(_get_prop(_hero, "atk_active", false))
		or float(_get_prop(_hero, "atk_buff", 0.0)) > 0.0
		or float(_get_prop(_hero, "atk_timer", 0.0)) > 0.0
	)


func _is_hero_speed_active() -> bool:
	if _hero == null:
		return false
	return (
		bool(_get_prop(_hero, "speed_active", false))
		or float(_get_prop(_hero, "speed_buff", 0.0)) > 0.0
		or float(_get_prop(_hero, "speed_timer", 0.0)) > 0.0
	)
