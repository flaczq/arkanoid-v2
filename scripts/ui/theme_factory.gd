class_name CartoonThemeFactory
extends RefCounted

const INK_COLOR: Color = Color(0.165, 0.196, 0.265, 1.0)
const PANEL_BG: Color = Color(0.063, 0.075, 0.106, 1.0)
const PANEL_INSET: Color = Color(0.048, 0.056, 0.082, 1.0)
const CRIMSON: Color = Color(0.75, 0.28, 0.32, 1.0)
const GOLD: Color = Color(0.95, 0.79, 0.30, 1.0)
const CREAM: Color = Color(0.91, 0.925, 0.95, 1.0)
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.0)


static func create_display_font() -> SystemFont:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Segoe UI", "Arial", "sans-serif"])
	sys.font_weight = 700
	return sys


static func create_body_font() -> SystemFont:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Segoe UI", "Arial", "sans-serif"])
	sys.font_weight = 600
	return sys


static func make_comic_box(
	bg_color: Color,
	border_color: Color = INK_COLOR,
	border_width: int = 1,
	corner_radius: int = 6,
	_shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_top = border_width
	sb.border_width_right = border_width
	sb.border_width_bottom = border_width
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	return sb


static func build_theme() -> Theme:
	var theme := Theme.new()
	var display_font: SystemFont = create_display_font()
	theme.default_font = display_font
	theme.default_font_size = 15

	var panel_style: StyleBoxFlat = make_comic_box(PANEL_BG, INK_COLOR, 1, 6)
	theme.set_stylebox("panel", "PanelContainer", panel_style)

	var btn_normal: StyleBoxFlat = make_comic_box(Color(0.11, 0.133, 0.196, 1.0), Color(0.22, 0.26, 0.36, 1.0), 1, 5)
	btn_normal.content_margin_left = 12
	btn_normal.content_margin_right = 12
	btn_normal.content_margin_top = 6
	btn_normal.content_margin_bottom = 6

	var btn_hover: StyleBoxFlat = make_comic_box(Color(0.157, 0.192, 0.282, 1.0), Color(0.45, 0.52, 0.68, 1.0), 1, 5)
	btn_hover.content_margin_left = 12
	btn_hover.content_margin_right = 12
	btn_hover.content_margin_top = 6
	btn_hover.content_margin_bottom = 6

	var btn_pressed: StyleBoxFlat = make_comic_box(Color(0.078, 0.098, 0.149, 1.0), INK_COLOR, 1, 5)
	btn_pressed.content_margin_left = 12
	btn_pressed.content_margin_right = 12
	btn_pressed.content_margin_top = 6
	btn_pressed.content_margin_bottom = 6

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_color("font_color", "Button", CREAM)
	theme.set_constant("outline_size", "Button", 0)
	theme.set_font_size("font_size", "Button", 15)

	theme.set_color("font_color", "Label", CREAM)
	theme.set_constant("outline_size", "Label", 0)

	return theme
