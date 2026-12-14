class_name ItemTooltip
extends PanelContainer

var _header_panel: PanelContainer = null
var _glyph_box: _GlyphBox = null
var _shape_box: _ShapeBox = null
var _name_label: Label = null
var _subtitle_label: Label = null
var _mods_box: VBoxContainer = null
var _synergy_label: Label = null


class _GlyphBox extends Control:
	var slot_type: int = ItemData.SlotType.WEAPON
	var rotation_steps: int = 0
	var tint: Color = Color(0.94, 0.96, 0.98, 1.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(64.0, 64.0)

	func set_item(item: ItemData) -> void:
		slot_type = item.slot_type
		rotation_steps = item.rotation
		queue_redraw()

	func _draw() -> void:
		ItemGlyphs.draw_item_glyph(self, slot_type, size * 0.5, 60.0, tint, rotation_steps)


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
		ItemGlyphs.draw_mini_shape(self, grid_size, Vector2.ZERO, 6.0, 1.5, fill_col)


func _init() -> void:
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	z_index = 100
	custom_minimum_size = Vector2(296.0, 0.0)
	size = Vector2(296.0, 0.0)

	var sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(
		Color(0.082, 0.086, 0.112, 0.98),
		Color(0.64, 0.52, 0.31, 0.96), # sculpted antique-brass outer border
		2,
		8
	)
	sb.shadow_color = Color(0.01, 0.01, 0.02, 0.58)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(2, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	_header_panel = PanelContainer.new()
	_header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_header_panel)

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
	title_vbox.add_theme_constant_override("separation", 3)
	header_hbox.add_child(title_vbox)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.add_theme_font_override("font", CartoonThemeFactory.create_display_font())
	_name_label.add_theme_font_size_override("font_size", 18)
	title_vbox.add_child(_name_label)

	_subtitle_label = Label.new()
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_subtitle_label.add_theme_font_size_override("font_size", 12)
	_subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.73, 0.66, 1.0))
	title_vbox.add_child(_subtitle_label)

	_shape_box = _ShapeBox.new()
	title_vbox.add_child(_shape_box)

	_mods_box = VBoxContainer.new()
	_mods_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mods_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_mods_box)

	_synergy_label = Label.new()
	_synergy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_synergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_synergy_label.custom_minimum_size = Vector2(268.0, 0.0)
	_synergy_label.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_synergy_label.add_theme_font_size_override("font_size", 14)
	_synergy_label.add_theme_color_override("font_color", Color(0.95, 0.79, 0.30, 1.0))
	vbox.add_child(_synergy_label)


func _draw() -> void:
	# Warm inner parchment line inside the sculpted antique-brass outer border
	if size.x > 8.0 and size.y > 8.0:
		draw_rect(Rect2(Vector2(3.5, 3.5), size - Vector2(7.0, 7.0)), Color(0.95, 0.90, 0.78, 0.20), false, 1.0)


func show_for_item(item: ItemData, target_global_pos: Vector2, _is_stash: bool = false, _unused_compare: ItemData = null, _set_counts: Dictionary = {}) -> void:
	if item == null:
		hide_tooltip()
		return

	var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
	var header_bg := Color(0.11, 0.115, 0.145, 1.0).lerp(r_col, 0.13)
	var header_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(header_bg, r_col, 1, 6)
	header_sb.content_margin_left = 7
	header_sb.content_margin_right = 7
	header_sb.content_margin_top = 5
	header_sb.content_margin_bottom = 5
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = true
	_glyph_box.set_item(item)
	_shape_box.visible = item.is_relic()
	if item.is_relic():
		_shape_box.set_item(item, r_col)
	_name_label.text = item.display_name
	_name_label.add_theme_color_override("font_color", r_col)

	var rar_txt: String = item.get_rarity_label().capitalize()
	if item.is_relic():
		_subtitle_label.text = "Relikt • %s" % rar_txt
		_subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.73, 0.66, 1.0))
	else:
		var ser_name: String = ItemData.get_series_name(item.series_id) if not item.series_id.is_empty() else ""
		if not ser_name.is_empty():
			_subtitle_label.text = "Uzbrojenie • Seria %s" % ser_name
			_subtitle_label.add_theme_color_override("font_color", ItemData.get_series_color(item.series_id))
		else:
			_subtitle_label.text = "Uzbrojenie • %s" % rar_txt
			_subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.73, 0.66, 1.0))
	_subtitle_label.visible = true

	for child in _mods_box.get_children():
		_mods_box.remove_child(child)
		child.queue_free()

	var stat_lines: PackedStringArray = item.get_modifier_lines() if item.is_gear() else item.get_relic_effect_lines()
	for i in stat_lines.size():
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = stat_lines[i]
		lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.87, 1.0))
		_mods_box.add_child(lbl)

	var extra_parts: PackedStringArray = []
	var extra_col: Color = Color(0.92, 0.76, 0.34, 1.0)
	if item.is_gear() and not item.series_id.is_empty():
		var series_desc: String = ItemData.get_series_bonus_desc(item.series_id)
		if series_desc.is_empty():
			var sname: String = ItemData.get_series_name(item.series_id)
			if not sname.is_empty():
				series_desc = "Seria %s" % sname
		if not series_desc.is_empty():
			extra_parts.append(series_desc)
			extra_col = ItemData.get_series_color(item.series_id)

	var special_lines: PackedStringArray = item.get_special_modifier_lines()
	if not special_lines.is_empty():
		extra_parts.append(special_lines[0])

	var extra_text: String = "\n".join(extra_parts)
	_synergy_label.text = extra_text
	_synergy_label.add_theme_color_override("font_color", extra_col)
	_synergy_label.visible = not extra_text.is_empty()

	visible = true
	size = Vector2(296.0, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func show_for_tag(title: String, subtitle: String, desc: String, accent_col: Color, target_global_pos: Vector2) -> void:
	var header_bg := Color(0.11, 0.115, 0.145, 1.0).lerp(accent_col, 0.14)
	var header_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(header_bg, accent_col, 1, 6)
	header_sb.content_margin_left = 10
	header_sb.content_margin_right = 10
	header_sb.content_margin_top = 8
	header_sb.content_margin_bottom = 8
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = false
	_shape_box.visible = false
	_name_label.text = title
	_name_label.add_theme_color_override("font_color", accent_col)
	_subtitle_label.text = subtitle
	_subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.73, 0.66, 1.0))
	_subtitle_label.visible = not subtitle.is_empty()

	for child in _mods_box.get_children():
		_mods_box.remove_child(child)
		child.queue_free()

	if not desc.is_empty():
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = desc
		lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.87, 1.0))
		_mods_box.add_child(lbl)

	_synergy_label.visible = false
	visible = true
	size = Vector2(296.0, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func show_combo_preview(combos: Array, target_global_pos: Vector2) -> void:
	if combos.is_empty():
		hide_tooltip()
		return
	var gold := Color(0.96, 0.81, 0.34, 1.0)
	var header_bg := Color(0.14, 0.11, 0.05, 1.0)
	var header_sb: StyleBoxFlat = CartoonThemeFactory.make_comic_box(header_bg, gold, 1, 6)
	header_sb.content_margin_left = 10
	header_sb.content_margin_right = 10
	header_sb.content_margin_top = 8
	header_sb.content_margin_bottom = 8
	_header_panel.add_theme_stylebox_override("panel", header_sb)

	_glyph_box.visible = false
	_shape_box.visible = false
	_name_label.text = "★ ODKRYTE KOMBO"
	_name_label.add_theme_color_override("font_color", gold)
	_subtitle_label.text = "Aktywne po upuszczeniu"
	_subtitle_label.add_theme_color_override("font_color", Color(0.84, 0.78, 0.62, 1.0))
	_subtitle_label.visible = true

	for child in _mods_box.get_children():
		_mods_box.remove_child(child)
		child.queue_free()

	for c_var in combos:
		var c: Dictionary = c_var as Dictionary
		var cname: String = str(c.get("name", "Kombo"))
		var partner: String = str(c.get("partner", ""))
		var cdesc: String = str(c.get("desc", ""))

		var title_lbl := Label.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_lbl.text = "★ %s (+ %s)" % [cname, partner] if not partner.is_empty() else "★ %s" % cname
		title_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
		title_lbl.add_theme_font_size_override("font_size", 15)
		title_lbl.add_theme_color_override("font_color", gold)
		_mods_box.add_child(title_lbl)

		if not cdesc.is_empty():
			var desc_lbl := Label.new()
			desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc_lbl.text = "  " + cdesc
			desc_lbl.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
			desc_lbl.add_theme_font_size_override("font_size", 14)
			desc_lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.87, 1.0))
			_mods_box.add_child(desc_lbl)

	_synergy_label.visible = false
	visible = true
	size = Vector2(296.0, 0.0)
	reset_size()
	_reposition(target_global_pos)
	call_deferred("_reposition", target_global_pos)


func _reposition(target_global_pos: Vector2) -> void:
	if not visible:
		return
	reset_size()
	var vp_size: Vector2 = get_viewport_rect().size
	var pos: Vector2 = target_global_pos + Vector2(-size.x - 14.0, -8.0)
	if pos.x < 12.0:
		pos.x = target_global_pos.x + 24.0
	pos.y = clampf(pos.y, 12.0, maxf(12.0, vp_size.y - size.y - 12.0))
	global_position = pos


func hide_tooltip() -> void:
	visible = false
