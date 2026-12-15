class_name CartoonThemeFactory
extends RefCounted

const OUTLINE_INK: Color = Color(0.173, 0.118, 0.086, 1.0) # #2C1E16
const VOID_BG: Color = OUTLINE_INK                           # #2C1E16
const PANEL_BG: Color = Color(0.969, 0.925, 0.831, 1.0)      # #F7ECD4
const PANEL_INSET: Color = Color(0.902, 0.835, 0.706, 1.0)   # #E6D5B4
const CARD_SURFACE: Color = Color(0.992, 0.969, 0.914, 1.0)  # #FDF7E9
const CARD_HOVER: Color = Color(1.000, 0.988, 0.953, 1.0)    # #FFFDF3
const BORDER_WARM: Color = Color(0.557, 0.427, 0.298, 1.0)   # #8E6D4C
const BORDER_WOOD: Color = BORDER_WARM                       # #8E6D4C
const INK_TEXT: Color = OUTLINE_INK                          # #2C1E16
const BONE_TEXT: Color = INK_TEXT                            # #2C1E16
const ASH_TEXT: Color = Color(0.435, 0.341, 0.247, 1.0)      # #6F573F
const TEXT_MUTED: Color = ASH_TEXT                           # #6F573F
const GOLD_ACCENT: Color = Color(0.922, 0.643, 0.125, 1.0)   # #EBA420
const CRIMSON_ACCENT: Color = Color(0.859, 0.267, 0.275, 1.0)# #DB4446
const AZURE_ACCENT: Color = Color(0.247, 0.588, 0.871, 1.0)  # #3F96DE

const STEEL_BORDER: Color = BORDER_WARM
const INK_COLOR: Color = OUTLINE_INK
const CRIMSON: Color = CRIMSON_ACCENT
const GOLD: Color = GOLD_ACCENT
const CREAM: Color = CARD_SURFACE
const SHADOW_COLOR: Color = Color(0.173, 0.118, 0.086, 0.22)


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

	var panel_style: StyleBoxFlat = make_comic_box(PANEL_BG, BORDER_WARM, 2, 10)
	theme.set_stylebox("panel", "PanelContainer", panel_style)

	var btn_normal: StyleBoxFlat = make_comic_box(CARD_SURFACE, INK_COLOR, 2, 8)
	btn_normal.content_margin_left = 12
	btn_normal.content_margin_right = 12
	btn_normal.content_margin_top = 6
	btn_normal.content_margin_bottom = 6

	var btn_hover: StyleBoxFlat = make_comic_box(CARD_HOVER, INK_COLOR, 2, 8)
	btn_hover.content_margin_left = 12
	btn_hover.content_margin_right = 12
	btn_hover.content_margin_top = 6
	btn_hover.content_margin_bottom = 6

	var btn_pressed: StyleBoxFlat = make_comic_box(PANEL_INSET, INK_COLOR, 2, 8)
	btn_pressed.content_margin_left = 12
	btn_pressed.content_margin_right = 12
	btn_pressed.content_margin_top = 6
	btn_pressed.content_margin_bottom = 6

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_color("font_color", "Button", INK_TEXT)
	theme.set_color("font_hover_color", "Button", INK_TEXT)
	theme.set_color("font_pressed_color", "Button", INK_TEXT)
	theme.set_color("font_focus_color", "Button", INK_TEXT)
	theme.set_constant("outline_size", "Button", 0)
	theme.set_font_size("font_size", "Button", 15)

	theme.set_color("font_color", "Label", INK_TEXT)
	theme.set_constant("outline_size", "Label", 0)

	return theme
