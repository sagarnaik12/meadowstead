class_name BuilderTheme
extends RefCounted

## Clean, smooth rounded StyleBoxFlat UI theme tailored for Meadowstead's 3D stylized
## nature world (subtle translucent slate-timber bars & warm soft parchment cards).
## High legibility over both sunny foliage and dusk twilight with zero harsh cartoon borders.

const COL_PARCHMENT: Color = Color(0.955, 0.928, 0.870, 0.92)
const COL_PARCHMENT_DARK: Color = Color(0.895, 0.855, 0.775, 0.90)
const COL_TIMBER: Color = Color(0.165, 0.145, 0.125, 0.88)
const COL_TIMBER_DARK: Color = Color(0.105, 0.095, 0.085, 0.88)
const COL_INK: Color = Color(0.160, 0.130, 0.100, 1.0)
const COL_GOLD: Color = Color(0.918, 0.710, 0.282, 1.0)
const COL_VALID: Color = Color(0.290, 0.765, 0.478, 1.0)
const COL_BLOCKED: Color = Color(0.886, 0.349, 0.314, 1.0)
const COL_COST_SHORT: Color = Color(0.918, 0.620, 0.212, 1.0)

const _COL_INK_MUTED: Color = Color(0.360, 0.310, 0.255, 0.92)
const _COL_CREAM_TEXT: Color = Color(0.960, 0.945, 0.910, 1.0)
const _COL_BORDER_SOFT: Color = Color(0.90, 0.86, 0.76, 0.22)
const _COL_PARCH_BORDER: Color = Color(0.42, 0.34, 0.24, 0.32)
const _COL_SHADOW: Color = Color(0.04, 0.04, 0.04, 0.24)


static func build_theme() -> Theme:
	var th := Theme.new()

	th.set_stylebox("panel", "PanelContainer", make_parchment_style())

	var btn_normal := make_button_style("normal")
	var btn_hover := make_card_style(Color(0.26, 0.23, 0.19, 0.94), Color(0.92, 0.76, 0.36, 0.72), 7, 1)
	btn_hover.content_margin_left = 10.0
	btn_hover.content_margin_right = 10.0
	btn_hover.content_margin_top = 4.0
	btn_hover.content_margin_bottom = 4.0

	var btn_pressed := make_button_style("active")
	var btn_focus := make_card_style(Color(0, 0, 0, 0), COL_GOLD, 7, 2)
	btn_focus.draw_center = false

	var btn_disabled := make_card_style(Color(0.22, 0.20, 0.18, 0.45), Color(0.45, 0.42, 0.38, 0.35), 7, 1)
	btn_disabled.content_margin_left = 10.0
	btn_disabled.content_margin_right = 10.0
	btn_disabled.content_margin_top = 4.0
	btn_disabled.content_margin_bottom = 4.0

	th.set_stylebox("normal", "Button", btn_normal)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_pressed)
	th.set_stylebox("hover_pressed", "Button", btn_pressed)
	th.set_stylebox("focus", "Button", btn_focus)
	th.set_stylebox("disabled", "Button", btn_disabled)

	th.set_color("font_color", "Button", _COL_CREAM_TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", COL_INK)
	th.set_color("font_hover_pressed_color", "Button", COL_INK)
	th.set_color("font_focus_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color(0.75, 0.72, 0.67, 0.65))
	th.set_font_size("font_size", "Button", 12)

	th.set_color("font_color", "Label", COL_INK)
	th.set_font_size("font_size", "Label", 12)

	# Clean slim scrollbar matching translucent walnut style
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.25, 0.21, 0.16, 0.16)
	sb_track.set_corner_radius_all(3)
	sb_track.content_margin_top = 2.0
	sb_track.content_margin_bottom = 2.0
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.32, 0.26, 0.20, 0.55)
	sb_grab.set_corner_radius_all(3)
	var sb_grab_hi := sb_grab.duplicate() as StyleBoxFlat
	sb_grab_hi.bg_color = Color(0.42, 0.34, 0.25, 0.80)
	th.set_stylebox("scroll", "HScrollBar", sb_track)
	th.set_stylebox("grabber", "HScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "HScrollBar", sb_grab_hi)
	th.set_stylebox("grabber_pressed", "HScrollBar", sb_grab_hi)

	var tip_sb := make_card_style(COL_TIMBER_DARK, _COL_BORDER_SOFT, 7, 1)
	tip_sb.content_margin_left = 8.0
	tip_sb.content_margin_right = 8.0
	tip_sb.content_margin_top = 4.0
	tip_sb.content_margin_bottom = 4.0
	th.set_stylebox("panel", "TooltipPanel", tip_sb)
	th.set_color("font_color", "TooltipLabel", _COL_CREAM_TEXT)
	th.set_font_size("font_size", "TooltipLabel", 11)

	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color(0.45, 0.38, 0.30, 0.25)
	sep_sb.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep_sb)

	return th


static func make_card_style(
	bg: Color,
	border: Color,
	radius: int = 10,
	border_w: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_timber_bar_style() -> StyleBox:
	var sb := make_card_style(COL_TIMBER_DARK, _COL_BORDER_SOFT, 9, 1)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	sb.shadow_color = _COL_SHADOW
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func make_parchment_style() -> StyleBox:
	var sb := make_card_style(COL_PARCHMENT, _COL_PARCH_BORDER, 12, 1)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 9.0
	sb.content_margin_bottom = 9.0
	sb.shadow_color = _COL_SHADOW
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_slot_style(selected: bool) -> StyleBox:
	var bg := Color(1.0, 0.97, 0.88, 0.96) if selected else Color(0.92, 0.89, 0.83, 0.72)
	var bd := COL_GOLD if selected else Color(0.45, 0.38, 0.30, 0.25)
	var sb := make_card_style(bg, bd, 9, 2 if selected else 1)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


static func make_alert_style() -> StyleBox:
	var sb := make_card_style(Color(0.14, 0.13, 0.11, 0.86), Color(0.92, 0.74, 0.32, 0.55), 8, 1)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


static func make_button_style(variant: String) -> StyleBox:
	var sb: StyleBoxFlat
	match variant:
		"active":
			sb = make_card_style(COL_GOLD, Color(0.76, 0.54, 0.14, 0.95), 7, 1)
		"tool_on":
			sb = make_card_style(Color(0.18, 0.44, 0.27, 0.92), Color(0.44, 0.84, 0.56, 0.80), 7, 1)
		"danger":
			sb = make_card_style(Color(0.58, 0.20, 0.19, 0.92), Color(0.94, 0.50, 0.46, 0.80), 7, 1)
		"primary":
			sb = make_card_style(COL_GOLD, Color(0.68, 0.48, 0.12, 0.95), 8, 1)
		"tab":
			sb = make_card_style(Color(0.84, 0.79, 0.70, 0.72), Color(0.48, 0.40, 0.30, 0.28), 7, 1)
		"tab_active":
			sb = make_card_style(COL_TIMBER, COL_GOLD, 7, 1)
		"alert":
			sb = make_alert_style() as StyleBoxFlat
		"ghost":
			sb = make_card_style(Color(0.16, 0.14, 0.12, 0.65), _COL_BORDER_SOFT, 7, 1)
		_:
			sb = make_card_style(COL_TIMBER, _COL_BORDER_SOFT, 7, 1)

	if variant == "primary":
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
	else:
		sb.content_margin_left = 9.0
		sb.content_margin_right = 9.0
		sb.content_margin_top = 4.0
		sb.content_margin_bottom = 4.0
	return sb


static func make_round_btn(color_name: String, state: String = "normal") -> StyleBox:
	var bg := COL_TIMBER
	var bd := _COL_BORDER_SOFT
	match color_name:
		"yellow":
			bg = COL_GOLD
			bd = Color(0.76, 0.54, 0.14, 0.95)
		"red":
			bg = Color(0.62, 0.22, 0.20, 0.92)
			bd = Color(0.95, 0.55, 0.50, 0.80)
		"teal":
			bg = Color(0.18, 0.32, 0.34, 0.88)
			bd = Color(0.46, 0.74, 0.76, 0.55)
		"green":
			bg = Color(0.18, 0.44, 0.27, 0.92)
			bd = Color(0.44, 0.84, 0.56, 0.80)
	if state == "hover":
		bg = bg.lightened(0.12)
	elif state == "pressed":
		bg = bg.darkened(0.10)
	var sb := make_card_style(bg, bd, 99, 1)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


static func get_button_text_color(variant: String) -> Color:
	match variant:
		"active", "primary", "tab":
			return COL_INK
		"tool_on", "danger", "tab_active", "alert", "ghost":
			return _COL_CREAM_TEXT
		_:
			return _COL_CREAM_TEXT


static func get_muted_ink() -> Color:
	return _COL_INK_MUTED
