class_name CardHandBar
extends PanelContainer

signal card_selected(idx: int)
signal card_cancelled
signal card_hovered(card: TileCardData, global_pos: Vector2)
signal card_unhovered

const INK_COLOR := Color(0.173, 0.118, 0.086, 1.0)
const CARD_BG := Color(0.992, 0.969, 0.914, 1.0)
const CARD_HOVER := Color(1.000, 0.992, 0.965, 1.0)
const GOLD_SEL := Color(0.922, 0.643, 0.125, 1.0)
const BAR_BG := Color(0.945, 0.902, 0.808, 0.98)

var _inv: InventorySystem = null
var _selected_idx: int = -1
var _cards_hbox: HBoxContainer = null
var _hint_label: Label = null
var _card_views: Array[Control] = []


class TileCardView extends Control:
	signal pressed(idx: int, button: int)
	signal hovered(card: TileCardData, global_pos: Vector2)
	signal unhovered

	var card_idx: int = 0
	var card: TileCardData = null
	var is_selected: bool = false
	var is_hovered: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(126.0, 92.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			is_hovered = true
			if card != null:
				hovered.emit(card, global_position)
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			is_hovered = false
			unhovered.emit()
			queue_redraw()
		)

	func setup(p_idx: int, p_card: TileCardData, p_sel: bool) -> void:
		card_idx = p_idx
		card = p_card
		is_selected = p_sel
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed:
				pressed.emit(card_idx, mb.button_index)
				accept_event()

	func _draw() -> void:
		if card == null:
			return
		var lift_y: float = -6.0 if is_selected else (-2.0 if is_hovered else 0.0)
		var rect := Rect2(2.0, 6.0 + lift_y, size.x - 4.0, size.y - 8.0)

		# Shadow
		draw_rect(Rect2(rect.position + Vector2(2.0, 3.0), rect.size), Color(0.173, 0.118, 0.086, 0.22), true)

		# Card cream fill
		var bg: Color = CARD_HOVER if (is_hovered or is_selected) else CARD_BG
		draw_rect(rect, bg, true)

		# Colored crayon top band
		var ac: Color = card.accent_color
		draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, rect.size.x - 4.0, 18.0), Color(ac.r, ac.g, ac.b, 0.85), true)

		# Procedural mini crayon icon
		var ic := Vector2(rect.get_center().x, rect.position.y + 39.0)
		draw_circle(ic, 12.0, Color(ac.r, ac.g, ac.b, 0.22))
		match card.kind:
			TileCardData.TileKind.MEADOW:
				draw_circle(ic + Vector2(-4.0, 2.0), 6.0, ac)
				draw_circle(ic + Vector2(4.0, 1.0), 5.5, ac.lightened(0.12))
				draw_circle(ic + Vector2(0.0, -3.0), 3.0, Color(0.98, 0.88, 0.34))
			TileCardData.TileKind.QUARRY:
				draw_rect(Rect2(ic.x - 10.0, ic.y - 7.0, 20.0, 14.0), ac, true)
				draw_rect(Rect2(ic.x - 10.0, ic.y - 7.0, 20.0, 14.0), INK_COLOR, false, 1.6)
			TileCardData.TileKind.NEST:
				draw_rect(Rect2(ic.x - 8.0, ic.y - 8.0, 16.0, 16.0), ac, true)
				draw_circle(ic + Vector2(-3.0, -1.0), 2.2, Color.WHITE)
				draw_circle(ic + Vector2(3.0, -1.0), 2.2, Color.WHITE)
			TileCardData.TileKind.FORGE:
				draw_colored_polygon(PackedVector2Array([
					ic + Vector2(0.0, -10.0), ic + Vector2(8.0, 3.0), ic + Vector2(0.0, 9.0), ic + Vector2(-8.0, 3.0)
				]), ac)
			TileCardData.TileKind.POWDER:
				draw_circle(ic, 8.5, ac)
				draw_circle(ic + Vector2(0.0, -8.0), 3.0, Color(1.0, 0.82, 0.24))
			TileCardData.TileKind.TREASURY:
				draw_rect(Rect2(ic.x - 9.0, ic.y - 7.0, 18.0, 14.0), ac, true)
				draw_circle(ic, 3.0, Color.WHITE)
			TileCardData.TileKind.BEACON:
				draw_circle(ic, 6.0, ac)
				draw_arc(ic, 10.0, 0.0, TAU, 16, ac, 1.8)

		# Border
		var b_col: Color = GOLD_SEL if is_selected else INK_COLOR
		var b_w: float = 3.2 if is_selected else 2.2
		draw_rect(rect, b_col, false, b_w)

		var font: Font = ThemeDB.fallback_font
		if font != null:
			# Category
			draw_string(font, Vector2(rect.position.x + 4.0, rect.position.y + 15.0), card.category, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 8.0, 10, Color(1.0, 0.98, 0.94, 1.0))
			# Title
			draw_string(font, Vector2(rect.position.x + 3.0, rect.end.y - 18.0), card.title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 6.0, 12, INK_COLOR)
			# Short effect
			draw_string(font, Vector2(rect.position.x + 3.0, rect.end.y - 5.0), card.short_effect, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 6.0, 10, ac.darkened(0.22))


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = BAR_BG
	sb.border_color = INK_COLOR
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	add_child(vbox)

	_hint_label = Label.new()
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.text = "KARTY KAFELKÓW (kliknij kartę, aby rozbudować arenę • max 6)"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_override("font", CartoonThemeFactory.create_body_font())
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Color(0.32, 0.23, 0.16, 1.0))
	vbox.add_child(_hint_label)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(center)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_hbox.add_theme_constant_override("separation", 8)
	center.add_child(_cards_hbox)


func setup(p_inv: InventorySystem) -> void:
	_inv = p_inv
	if _inv != null and not _inv.cards_changed.is_connected(refresh):
		_inv.cards_changed.connect(refresh)
	refresh()


func set_selected_index(idx: int) -> void:
	_selected_idx = idx
	if _hint_label != null:
		if idx >= 0:
			_hint_label.text = "Kliknij wolne pole na arenie, aby postawić kafelek (PPM / ESC anuluj)"
			_hint_label.add_theme_color_override("font_color", Color(0.68, 0.34, 0.04, 1.0))
		else:
			_hint_label.text = "KARTY KAFELKÓW (kliknij kartę, aby rozbudować arenę • max 6)"
			_hint_label.add_theme_color_override("font_color", Color(0.32, 0.23, 0.16, 1.0))
	for i in _card_views.size():
		var v: TileCardView = _card_views[i] as TileCardView
		if v != null:
			v.is_selected = (i == _selected_idx)
			v.queue_redraw()


func refresh() -> void:
	if _cards_hbox == null:
		return
	for ch in _cards_hbox.get_children():
		_cards_hbox.remove_child(ch)
		ch.queue_free()
	_card_views.clear()

	if _inv == null:
		return
	for i in _inv.card_hand.size():
		var card: TileCardData = _inv.card_hand[i]
		var view := TileCardView.new()
		view.setup(i, card, i == _selected_idx)
		view.pressed.connect(_on_card_pressed)
		view.hovered.connect(func(c: TileCardData, gpos: Vector2) -> void: card_hovered.emit(c, gpos))
		view.unhovered.connect(func() -> void: card_unhovered.emit())
		_cards_hbox.add_child(view)
		_card_views.append(view)


func _on_card_pressed(idx: int, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		card_cancelled.emit()
		return
	if button == MOUSE_BUTTON_LEFT:
		if idx == _selected_idx:
			card_cancelled.emit()
		else:
			card_selected.emit(idx)
