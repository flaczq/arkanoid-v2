class_name ItemTooltip
extends PanelContainer

const TOOLTIP_WIDTH: float = 308.0
const CONTENT_WIDTH: float = 280.0
const COMBO_BG: Color = Color(0.13, 0.10, 0.08, 0.98)
const COMBO_GOLD: Color = Color(0.961, 0.773, 0.259, 1.0) # #F5C542
const COMBO_GOLD_DIM: Color = Color(0.84, 0.65, 0.18, 0.55)

var _root_vbox: VBoxContainer = null
var _header_panel: PanelContainer = null
var _glyph_box: _GlyphBox = null
var _shape_box: _ShapeBox = null
var _name_label: Label = null
var _subtitle_label: Label = null
var _header_sep: ColorRect = null
var _mods_box: VBoxContainer = null
var _synergy_sep: ColorRect = null
var _synergy_label: RichTextLabel = null


class _GlyphBox extends Control:
	var slot_type: int = ItemData.SlotType.WEAPON
	var rotation_steps: int = 0
	var tint: Color = Color(0.910, 0.886, 0.824, 1.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(58.0, 58.0)

	func set_item(item: ItemData) -> void:
		slot_type = item.slot_type
		rotation_steps = item.rotation
		queue_redraw()

	func _draw() -> void:
		ItemGlyphs.draw_item_glyph(self, slot_type, size * 0.5, 54.0, tint, rotation_steps)


class _ShapeBox extends Control:
	var grid_size: Vector2i = Vector2i(1, 1)
	var fill_col: Color = Color(0.76, 0.80, 0.88, 0.9)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(24.0, 16.0)

	func set_item(item: ItemData, r_col: Color) -> void:
		grid_size = item.get_grid_size()
		fill_col = r_col
		custom_minimum_size = Vector2(float(grid_size.x) * 8.0, float(grid_size.y) * 8.0)
		queue_redraw()

	func _draw() -> void:
		ItemGlyphs.draw_mini_shape(self, grid_size, Vector2.ZERO, 6.0, 1.5, fill_col, Color(0.173, 0.118, 0.086, 0.92))


func _init() -> void:
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	z_index = 100
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0.0)
	size = Vector2(TOOLTIP_WIDTH, 0.0)

	_apply_parchment_card_style()

	_root_vbox = VBoxContainer.new()
	_root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.custom_minimum_size = Vector2(CONTENT_WIDTH, 0.0)
	_root_vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_root_vbox.add_theme_constant_override("separation", 7)
	add_child(_root_vbox)

	_header_panel = PanelContainer.new()
	_header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(_header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_hbox.add_theme_constant_override("separation", 10)
	_header_panel.add_child(header_hbox)

	_glyph_box = _GlyphBox.new()
	header_hbox.add_child(_glyph_box)

	var title_vbox := VBoxContainer.new()
	title_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vbox.add_theme_constant_override("separation", 2)
	header_hbox.add_child(title_vbox)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_name_label.add_theme_font_size_override("font_size", 19)
	title_vbox.add_child(_name_label)

	var sub_row := HBoxContainer.new()
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_theme_constant_override("separation", 8)
	title_vbox.add_child(sub_row)

	_subtitle_label = Label.new()
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_subtitle_label.add_theme_font_size_override("font_size", 12)
	_subtitle_label.add_theme_color_override("font_color", CartoonThemeFactory.ASH_TEXT)
	sub_row.add_child(_subtitle_label)

	_shape_box = _ShapeBox.new()
	_shape_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_row.add_child(_shape_box)

	_header_sep = _make_separator(Color(0.557, 0.427, 0.298, 0.35))
	_header_sep.visible = false
	_root_vbox.add_child(_header_sep)

	_mods_box = VBoxContainer.new()
	_mods_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mods_box.custom_minimum_size = Vector2(CONTENT_WIDTH, 0.0)
	_mods_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_mods_box.add_theme_constant_override("separation", 5)
	_root_vbox.add_child(_mods_box)

	_synergy_sep = _make_separator(Color(0.84, 0.65, 0.18, 0.45))
	_synergy_sep.visible = false
	_root_vbox.add_child(_synergy_sep)

	_synergy_label = _make_rich_label(13, Color(0.62, 0.38, 0.04, 1.0))
	_synergy_label.visible = false
	_root_vbox.add_child(_synergy_label)


func _apply_parchment_card_style() -> void:
	var sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(
		CartoonThemeFactory.CARD_SURFACE,
		CartoonThemeFactory.INK_COLOR,
		2,
		10
	)
	sb.shadow_color = CartoonThemeFactory.SHADOW_COLOR
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(3, 5)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)


func _apply_combo_card_style() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COMBO_BG
	sb.border_color = COMBO_GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0.961, 0.773, 0.259, 0.34)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)


func _make_separator(col: Color) -> ColorRect:
	var sep := ColorRect.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.color = col
	sep.custom_minimum_size = Vector2(CONTENT_WIDTH, 1.0)
	return sep


func _make_rich_label(font_size: int, default_color: Color) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.custom_minimum_size = Vector2(CONTENT_WIDTH, 0.0)
	rtl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rtl.add_theme_font_override("normal_font", CartoonThemeFactory.create_body_font())
	rtl.add_theme_font_override("bold_font", CartoonThemeFactory.create_display_font())
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	rtl.add_theme_color_override("default_color", default_color)
	return rtl


func _clear_mods_box() -> void:
	for child in _mods_box.get_children():
		_mods_box.remove_child(child)
		child.queue_free()


func _build_fallback_tooltip_data(item: ItemData) -> Dictionary:
	var stats_arr: Array[String] = []
	for key: String in ["attack_damage", "max_hp", "move_speed", "attack_range"]:
		if not item.modifiers.has(key):
			continue
		var val: float = float(item.modifiers[key])
		if absf(val) < 0.001:
			continue
		var sign_str: String = "+" if val > 0.0 else ""
		var iv: int = int(round(val))
		match key:
			"attack_damage":
				stats_arr.append("[b][color=#C62828]%s%d[/color][/b] ATAK" % [sign_str, iv])
			"max_hp":
				stats_arr.append("[b][color=#2E7D32]%s%d[/color][/b] MAX HP" % [sign_str, iv])
			"move_speed":
				stats_arr.append("[b][color=#1565C0]%s%d[/color][/b] SZYBKOŚĆ" % [sign_str, iv])
			"attack_range":
				stats_arr.append("[b][color=#6A1B9A]%s%d[/color][/b] ZASIĘG" % [sign_str, iv])

	var ball_info: Dictionary = {}
	match item.slot_type:
		ItemData.SlotType.CARROT:
			ball_info = {"name": "Kula Marchwi", "bounces": 2, "effect": "+1 HP, +2 Szybkość (2s)", "color": Color("#E67E22")}
		ItemData.SlotType.ROPE:
			ball_info = {"name": "Kula Pnącza", "bounces": 3, "effect": "+25% Szybkość salwy", "color": Color("#2E7D32")}
		ItemData.SlotType.WHETSTONE:
			ball_info = {"name": "Kula Kamienna", "bounces": 3, "effect": "+1 Atak w salwie", "color": Color("#546E7A")}
		ItemData.SlotType.BUCKLER:
			ball_info = {"name": "Kula Gniazda", "bounces": 2, "effect": "Blokuje 1 cios", "color": Color("#795548")}
		ItemData.SlotType.DAGGER:
			ball_info = {"name": "Kula Jajka", "bounces": 4, "effect": "100% Ataku przy trafieniu", "color": Color("#C62828")}
		ItemData.SlotType.HERB:
			ball_info = {"name": "Kula Ziarna", "bounces": 2, "effect": "Leczy +2 HP", "color": Color("#388E3C")}
		ItemData.SlotType.FLINT:
			ball_info = {"name": "Ognista Kula", "bounces": 3, "effect": "Pikantny ogień (+1 Atak)", "color": Color("#D84315")}
		ItemData.SlotType.RING:
			ball_info = {"name": "Kula Dzwonka", "bounces": 3, "effect": "+35% mocy sąsiadom", "color": Color("#C79100")}
		ItemData.SlotType.OFFHAND:
			if float(item.modifiers.get("max_hp", 0.0)) > 0.0:
				ball_info = {"name": "Kula Skrzydła", "bounces": 2, "effect": "Blokuje 1 cios co cykl", "color": Color("#1565C0")}

	var syn_text: String = item.get_perk_description()
	if syn_text.is_empty():
		syn_text = item.get_synergy_description()

	return {
		"name": item.display_name,
		"subtitle": "%s • %s" % [item.get_rarity_label(), item.get_size_label()],
		"stats": stats_arr,
		"ball": ball_info,
		"synergy": syn_text,
	}


func _format_stat_bbcode(raw_line: Variant) -> String:
	if raw_line is Dictionary:
		var d: Dictionary = raw_line as Dictionary
		var label_txt: String = str(d.get("label", d.get("name", ""))).to_upper()
		var val_txt: String = str(d.get("val", d.get("value", "")))
		var dict_col_hex: String = str(d.get("color", "#2C1E16"))
		return "[b][color=%s]%s[/color][/b] %s" % [dict_col_hex, val_txt, label_txt]
	var s: String = str(raw_line)
	if "[color=" in s:
		return s
	var lower: String = s.to_lower()
	var col_hex: String = "#2C1E16"
	if "atak" in lower:
		col_hex = "#C62828"
	elif "hp" in lower or "zdrow" in lower:
		col_hex = "#2E7D32"
	elif "szybk" in lower:
		col_hex = "#1565C0"
	elif "zasi" in lower:
		col_hex = "#6A1B9A"
	var parts: PackedStringArray = s.split(" ", false, 1)
	if parts.size() == 2:
		return "[b][color=%s]%s[/color][/b] %s" % [col_hex, parts[0], parts[1].to_upper()]
	return s


func show_for_item(item: ItemData, target_global_pos: Vector2, _is_stash: bool = false, _unused_compare: ItemData = null, _set_counts: Dictionary = {}) -> void:
	if item == null:
		hide_tooltip()
		return

	_apply_parchment_card_style()

	var data: Dictionary = {}
	if item.has_method("get_structured_tooltip"):
		var raw: Variant = item.call("get_structured_tooltip")
		if raw is Dictionary:
			data = raw as Dictionary
	if data.is_empty():
		data = _build_fallback_tooltip_data(item)

	var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
	var header_bg := CartoonThemeFactory.CARD_SURFACE.lerp(r_col, 0.16)
	var header_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(header_bg, r_col, 2, 8)
	header_sb.content_margin_left = 8
	header_sb.content_margin_right = 8
	header_sb.content_margin_top = 6
	header_sb.content_margin_bottom = 6
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = true
	_glyph_box.set_item(item)
	_shape_box.visible = true
	_shape_box.set_item(item, r_col)
	_name_label.text = str(data.get("name", data.get("title", item.display_name)))
	_name_label.add_theme_color_override("font_color", r_col.darkened(0.28) if item.rarity != ItemData.Rarity.NORMAL else CartoonThemeFactory.INK_TEXT)
	if data.has("subtitle"):
		_subtitle_label.text = str(data.get("subtitle", ""))
	else:
		_subtitle_label.text = "%s • %s" % [str(data.get("rarity_label", item.get_rarity_label())), str(data.get("size_label", item.get_size_label()))]
	_subtitle_label.add_theme_color_override("font_color", CartoonThemeFactory.ASH_TEXT)
	_subtitle_label.visible = true

	_clear_mods_box()

	# Section 1: Stats
	var stats_raw: Variant = data.get("stat_rows", data.get("stats", []))
	var stats_count: int = 0
	if stats_raw is Array or stats_raw is PackedStringArray:
		for s_item in stats_raw:
			var rtl := _make_rich_label(14, CartoonThemeFactory.INK_TEXT)
			rtl.text = _format_stat_bbcode(s_item)
			_mods_box.add_child(rtl)
			stats_count += 1

	_header_sep.color = Color(r_col.r, r_col.g, r_col.b, 0.38)

	# Section 2: Volley Ball pill
	var ball_raw: Variant = data.get("ball_info", data.get("ball", {}))
	var has_ball: bool = false
	var ball_text: String = ""
	var ball_col: Color = Color(0.15, 0.42, 0.72, 1.0)
	if ball_raw is Dictionary and not (ball_raw as Dictionary).is_empty():
		var bd: Dictionary = ball_raw as Dictionary
		var b_name: String = str(bd.get("name", "Kula"))
		var b_bounces: int = int(bd.get("bounces", 0))
		var b_eff: String = str(bd.get("effect", bd.get("desc", "")))
		var b_col_v: Variant = bd.get("color", ball_col)
		if b_col_v is Color:
			ball_col = b_col_v as Color
		elif b_col_v is String:
			ball_col = Color(str(b_col_v))
		var bounce_str: String = " • %d odb." % b_bounces if b_bounces > 0 else ""
		ball_text = "[b]%s[/b]%s" % [b_name, bounce_str]
		if not b_eff.is_empty():
			ball_text += "\n[color=#3D2B1F]%s[/color]" % b_eff
		has_ball = true
	elif ball_raw is String and not str(ball_raw).is_empty():
		ball_text = str(ball_raw)
		has_ball = true

	_header_sep.visible = stats_count > 0 or has_ball

	if has_ball:
		if stats_count > 0:
			_mods_box.add_child(_make_separator(Color(0.557, 0.427, 0.298, 0.25)))
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p_sb := StyleBoxFlat.new()
		p_sb.bg_color = CartoonThemeFactory.CARD_SURFACE.lerp(ball_col, 0.13)
		p_sb.border_color = ball_col
		p_sb.set_border_width_all(1)
		p_sb.set_corner_radius_all(6)
		p_sb.content_margin_left = 8
		p_sb.content_margin_right = 8
		p_sb.content_margin_top = 5
		p_sb.content_margin_bottom = 5
		pill.add_theme_stylebox_override("panel", p_sb)
		var ball_rtl := _make_rich_label(13, ball_col.darkened(0.22))
		ball_rtl.custom_minimum_size = Vector2(CONTENT_WIDTH - 18.0, 0.0)
		ball_rtl.text = "● " + ball_text
		pill.add_child(ball_rtl)
		_mods_box.add_child(pill)

	# Section 3: Synergy (subtle gold footer)
	var syn_raw: Variant = data.get("combo_hint", data.get("synergy", data.get("synergies", "")))
	var syn_str: String = ""
	if syn_raw is Array:
		var syn_parts: PackedStringArray = []
		for sr in (syn_raw as Array):
			if not str(sr).is_empty():
				syn_parts.append(str(sr))
		syn_str = "\n".join(syn_parts)
	else:
		syn_str = str(syn_raw)

	if not syn_str.is_empty():
		_synergy_sep.visible = true
		_synergy_label.text = "★ " + syn_str if not syn_str.begins_with("★") else syn_str
		_synergy_label.visible = true
	else:
		_synergy_sep.visible = false
		_synergy_label.visible = false

	visible = true
	size = Vector2(TOOLTIP_WIDTH, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func show_for_tag(title: String, subtitle: String, desc: String, accent_col: Color, target_global_pos: Vector2) -> void:
	_apply_parchment_card_style()

	var header_bg := CartoonThemeFactory.CARD_SURFACE.lerp(accent_col, 0.14)
	var header_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(header_bg, accent_col, 2, 8)
	header_sb.content_margin_left = 10
	header_sb.content_margin_right = 10
	header_sb.content_margin_top = 8
	header_sb.content_margin_bottom = 8
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = false
	_shape_box.visible = false
	_name_label.text = title
	_name_label.add_theme_color_override("font_color", CartoonThemeFactory.INK_TEXT)
	_subtitle_label.text = subtitle
	_subtitle_label.add_theme_color_override("font_color", CartoonThemeFactory.ASH_TEXT)
	_subtitle_label.visible = not subtitle.is_empty()
	_header_sep.visible = not desc.is_empty()
	_header_sep.color = Color(accent_col.r, accent_col.g, accent_col.b, 0.35)

	_clear_mods_box()

	if not desc.is_empty():
		var rtl := _make_rich_label(14, CartoonThemeFactory.INK_TEXT)
		rtl.text = desc
		_mods_box.add_child(rtl)

	_synergy_sep.visible = false
	_synergy_label.visible = false
	visible = true
	size = Vector2(TOOLTIP_WIDTH, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func show_combo_preview(combos: Array, target_global_pos: Vector2) -> void:
	if combos.is_empty():
		hide_tooltip()
		return

	_apply_combo_card_style()

	var header_sb := StyleBoxFlat.new()
	header_sb.bg_color = Color(0.24, 0.18, 0.09, 0.96)
	header_sb.border_color = COMBO_GOLD
	header_sb.set_border_width_all(2)
	header_sb.set_corner_radius_all(7)
	header_sb.content_margin_left = 10
	header_sb.content_margin_right = 10
	header_sb.content_margin_top = 7
	header_sb.content_margin_bottom = 7
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = false
	_shape_box.visible = false
	_name_label.text = "★ AKTYWNE KOMBO! ★"
	_name_label.add_theme_color_override("font_color", COMBO_GOLD)
	_subtitle_label.text = "Upuść teraz, aby aktywować bonus"
	_subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72, 0.92))
	_subtitle_label.visible = true
	_header_sep.color = COMBO_GOLD_DIM
	_header_sep.visible = true

	_clear_mods_box()

	for i in combos.size():
		if i > 0:
			_mods_box.add_child(_make_separator(COMBO_GOLD_DIM))
		var c: Dictionary = combos[i] as Dictionary
		var cname: String = str(c.get("name", "Kombo"))
		var partner: String = str(c.get("partner", ""))
		var held_name: String = str(c.get("held_name", ""))
		var cdesc: String = str(c.get("desc", ""))

		var title_rtl := _make_rich_label(15, Color(0.99, 0.95, 0.84, 1.0))
		if not held_name.is_empty() and not partner.is_empty():
			title_rtl.text = "[b][color=#F5C542]%s[/color][/b]\n[color=#D8C7A4]%s  +  %s[/color]" % [cname, held_name, partner]
		elif not partner.is_empty():
			title_rtl.text = "[b][color=#F5C542]%s[/color][/b]  [color=#D8C7A4](+ %s)[/color]" % [cname, partner]
		else:
			title_rtl.text = "[b][color=#F5C542]%s[/color][/b]" % cname
		_mods_box.add_child(title_rtl)

		if not cdesc.is_empty():
			var pills_flow := HFlowContainer.new()
			pills_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pills_flow.custom_minimum_size = Vector2(CONTENT_WIDTH, 0.0)
			pills_flow.add_theme_constant_override("h_separation", 6)
			pills_flow.add_theme_constant_override("v_separation", 5)
			var tokens: PackedStringArray = cdesc.split(",", false)
			for tok: String in tokens:
				var cleaned: String = tok.strip_edges()
				if cleaned.is_empty():
					continue
				pills_flow.add_child(_make_combo_bonus_pill(cleaned))
			_mods_box.add_child(pills_flow)

	_synergy_sep.visible = false
	_synergy_label.visible = false
	visible = true
	size = Vector2(TOOLTIP_WIDTH, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func _make_combo_bonus_pill(text_val: String) -> PanelContainer:
	var lower: String = text_val.to_lower()
	var pill_col: Color = COMBO_GOLD
	if "atak" in lower or "ogień" in lower or "wybuch" in lower:
		pill_col = Color("#FF6B6B")
	elif "zdrow" in lower or "hp" in lower or "lecz" in lower:
		pill_col = Color("#66E08A")
	elif "szybk" in lower:
		pill_col = Color("#64B5F6")
	elif "%" in lower or "moc" in lower:
		pill_col = Color("#FFD54F")

	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(pill_col.r, pill_col.g, pill_col.b, 0.18)
	sb.border_color = pill_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text_val.to_upper()
	lbl.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", pill_col.lightened(0.22))
	pill.add_child(lbl)
	return pill


func show_for_tile_card(card: TileCardData, target_global_pos: Vector2) -> void:
	if card == null:
		hide_tooltip()
		return
	_apply_parchment_card_style()
	var ac: Color = card.accent_color

	var header_sb := StyleBoxFlat.new()
	header_sb.bg_color = Color(ac.r, ac.g, ac.b, 0.16)
	header_sb.border_color = ac
	header_sb.set_border_width_all(2)
	header_sb.set_corner_radius_all(7)
	header_sb.content_margin_left = 10
	header_sb.content_margin_right = 10
	header_sb.content_margin_top = 7
	header_sb.content_margin_bottom = 7
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = false
	_shape_box.visible = false
	_name_label.text = card.title
	_name_label.add_theme_color_override("font_color", Color(0.173, 0.118, 0.086, 1.0))
	_subtitle_label.text = "%s  •  +%d%% Pasek Bossa" % [card.category, int(round(card.boss_fill))]
	_subtitle_label.add_theme_color_override("font_color", ac.darkened(0.25))
	_subtitle_label.visible = true
	_header_sep.color = Color(ac.r, ac.g, ac.b, 0.45)
	_header_sep.visible = true

	_clear_mods_box()
	var desc_rtl := _make_rich_label(14, Color(0.173, 0.118, 0.086, 1.0))
	desc_rtl.text = card.full_desc
	_mods_box.add_child(desc_rtl)

	if not card.synergy_hint.is_empty():
		_synergy_sep.color = Color(ac.r, ac.g, ac.b, 0.45)
		_synergy_sep.visible = true
		_synergy_label.text = "[color=#6B4E24][b]Synergia:[/b] %s[/color]" % card.synergy_hint
		_synergy_label.visible = true
	else:
		_synergy_sep.visible = false
		_synergy_label.visible = false

	visible = true
	size = Vector2(TOOLTIP_WIDTH, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func _reposition(target_global_pos: Vector2) -> void:
	if not visible:
		return
	size = Vector2(TOOLTIP_WIDTH, 0.0)
	reset_size()
	if size.y > 460.0:
		size.y = get_combined_minimum_size().y
	var vp_size: Vector2 = get_viewport_rect().size
	var pos: Vector2 = target_global_pos + Vector2(-size.x - 14.0, -8.0)
	if pos.x < 12.0:
		pos.x = target_global_pos.x + 24.0
	pos.y = clampf(pos.y, 12.0, maxf(12.0, vp_size.y - size.y - 12.0))
	global_position = pos


func hide_tooltip() -> void:
	visible = false
	_apply_parchment_card_style()
