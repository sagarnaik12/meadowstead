class_name TitleScreen
extends CanvasLayer

const BuilderTheme := preload("res://scripts/builder_theme.gd")

## Atmospheric floating landing page for Meadowstead over the live orthographic meadow.
## Uses a subtle left-side warm vignette instead of an opaque blocker so the world shines through.

signal play_requested
signal showcase_requested
signal quit_requested
signal setting_changed(key: String, value: Variant)

const _WEATHER_OPTIONS: Array[Dictionary] = [
	{"id": "sunny", "label": "Sunny"},
	{"id": "golden", "label": "Golden"},
	{"id": "dusk", "label": "Dusk"},
]
const _SNAP_OPTIONS: Array[String] = ["Free", "0.5m", "1.0m"]

var _theme: Theme
var _root: Control
var _vignette: _SoftVignette
var _play_button: Button
var _settings_button: Button
var _settings_card: PanelContainer
var _weather_buttons: Dictionary = {}
var _snap_buttons: Dictionary = {}

var _selected_weather: String = "sunny"
var _selected_snap: String = "Free"
var _fade_tween: Tween
var _is_open: bool = true


func _ready() -> void:
	layer = 20
	_theme = BuilderTheme.build_theme()
	_build_ui()
	_refresh_setting_buttons()
	visible = true
	_is_open = true
	_root.modulate.a = 1.0
	if _play_button != null:
		_play_button.grab_focus()


func show_title() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_is_open = true
	visible = true
	if _root != null:
		_root.modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_CUBIC)
		_fade_tween.set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(_root, "modulate:a", 1.0, 0.28)
	if _play_button != null:
		_play_button.grab_focus()


func hide_title() -> void:
	if not _is_open and not visible:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_is_open = false
	var vp: Viewport = get_viewport()
	if vp != null:
		var focused: Control = vp.gui_get_focus_owner()
		if focused != null and _root != null and _root.is_ancestor_of(focused):
			focused.release_focus()
	if _root == null:
		visible = false
		return
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_CUBIC)
	_fade_tween.set_ease(Tween.EASE_IN)
	_fade_tween.tween_property(_root, "modulate:a", 0.0, 0.30)
	_fade_tween.tween_callback(_on_fade_out_complete)


func is_showing() -> bool:
	return _is_open and visible


func _on_fade_out_complete() -> void:
	if not _is_open:
		visible = false


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TitleRoot"
	_root.theme = _theme
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_vignette = _SoftVignette.new()
	_vignette.name = "SoftVignette"
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)

	var margin := MarginContainer.new()
	margin.name = "OuterMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	# Left-center floating crest column
	var left_col := VBoxContainer.new()
	left_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_col.add_theme_constant_override("separation", 12)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left_col)

	var crest_card := PanelContainer.new()
	crest_card.name = "CrestCard"
	crest_card.custom_minimum_size = Vector2(336.0, 0.0)
	crest_card.add_theme_stylebox_override("panel", BuilderTheme.make_parchment_style())
	crest_card.mouse_filter = Control.MOUSE_FILTER_STOP
	left_col.add_child(crest_card)

	var crest_margin := MarginContainer.new()
	crest_margin.add_theme_constant_override("margin_left", 10)
	crest_margin.add_theme_constant_override("margin_right", 10)
	crest_margin.add_theme_constant_override("margin_top", 8)
	crest_margin.add_theme_constant_override("margin_bottom", 8)
	crest_card.add_child(crest_margin)

	var crest_box := VBoxContainer.new()
	crest_box.add_theme_constant_override("separation", 10)
	crest_margin.add_child(crest_box)

	var emblem_pill := PanelContainer.new()
	var pill_sb := BuilderTheme.make_card_style(BuilderTheme.COL_TIMBER, BuilderTheme.COL_GOLD, 99, 1)
	pill_sb.content_margin_left = 10.0
	pill_sb.content_margin_right = 10.0
	pill_sb.content_margin_top = 3.0
	pill_sb.content_margin_bottom = 3.0
	emblem_pill.add_theme_stylebox_override("panel", pill_sb)
	emblem_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	crest_box.add_child(emblem_pill)

	var emblem_label := Label.new()
	emblem_label.text = "VILLAGE BUILDER"
	emblem_label.add_theme_font_size_override("font_size", 10)
	emblem_label.add_theme_color_override("font_color", BuilderTheme.COL_GOLD)
	emblem_pill.add_child(emblem_label)

	var title_label := Label.new()
	title_label.text = "Meadowstead"
	title_label.add_theme_font_size_override("font_size", 42)
	title_label.add_theme_color_override("font_color", BuilderTheme.COL_TIMBER_DARK)
	crest_box.add_child(title_label)

	var subtitle_label := Label.new()
	subtitle_label.text = "Stylized Nature World Builder"
	subtitle_label.add_theme_font_size_override("font_size", 15)
	subtitle_label.add_theme_color_override("font_color", BuilderTheme.get_muted_ink())
	crest_box.add_child(subtitle_label)

	var accent_rule := ColorRect.new()
	accent_rule.custom_minimum_size = Vector2(0.0, 2.0)
	accent_rule.color = Color(BuilderTheme.COL_GOLD.r, BuilderTheme.COL_GOLD.g, BuilderTheme.COL_GOLD.b, 0.75)
	crest_box.add_child(accent_rule)

	var btn_stack := VBoxContainer.new()
	btn_stack.add_theme_constant_override("separation", 8)
	crest_box.add_child(btn_stack)

	_play_button = _make_menu_button("Play", "primary")
	_play_button.pressed.connect(_on_play_pressed)
	btn_stack.add_child(_play_button)

	var showcase_btn := _make_menu_button("Auto Showcase", "normal")
	showcase_btn.pressed.connect(_on_showcase_pressed)
	btn_stack.add_child(showcase_btn)

	_settings_button = _make_menu_button("Settings", "tab")
	_settings_button.pressed.connect(_on_settings_toggled)
	btn_stack.add_child(_settings_button)

	var quit_btn := _make_menu_button("Quit", "normal")
	quit_btn.pressed.connect(_on_quit_pressed)
	btn_stack.add_child(quit_btn)

	var footer_label := Label.new()
	footer_label.text = "Orthographic Live Meadow"
	footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_label.add_theme_font_size_override("font_size", 11)
	footer_label.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25, 0.85))
	crest_box.add_child(footer_label)

	# Embedded collapsible settings card anchored neatly alongside the crest card
	_settings_card = _build_settings_card()
	_settings_card.visible = false
	_settings_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_settings_card)

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right_spacer)


func _build_settings_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "SettingsCard"
	card.custom_minimum_size = Vector2(284.0, 0.0)
	card.add_theme_stylebox_override("panel", BuilderTheme.make_parchment_style())
	card.mouse_filter = Control.MOUSE_FILTER_STOP

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var header := Label.new()
	header.text = "Settings"
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", BuilderTheme.COL_TIMBER_DARK)
	box.add_child(header)

	box.add_child(HSeparator.new())

	var weather_title := Label.new()
	weather_title.text = "Weather"
	weather_title.add_theme_font_size_override("font_size", 13)
	weather_title.add_theme_color_override("font_color", BuilderTheme.COL_INK)
	box.add_child(weather_title)

	var weather_row := HBoxContainer.new()
	weather_row.add_theme_constant_override("separation", 6)
	box.add_child(weather_row)

	for opt in _WEATHER_OPTIONS:
		var mode_id: String = String(opt["id"])
		var btn := _make_menu_button(String(opt["label"]), "tab")
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_weather_selected.bind(mode_id))
		weather_row.add_child(btn)
		_weather_buttons[mode_id] = btn

	var snap_title := Label.new()
	snap_title.text = "Snap Default"
	snap_title.add_theme_font_size_override("font_size", 13)
	snap_title.add_theme_color_override("font_color", BuilderTheme.COL_INK)
	box.add_child(snap_title)

	var snap_row := HBoxContainer.new()
	snap_row.add_theme_constant_override("separation", 6)
	box.add_child(snap_row)

	for snap_opt in _SNAP_OPTIONS:
		var btn := _make_menu_button(snap_opt, "tab")
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_snap_selected.bind(snap_opt))
		snap_row.add_child(btn)
		_snap_buttons[snap_opt] = btn

	box.add_child(HSeparator.new())

	var tip_panel := PanelContainer.new()
	var tip_sb := BuilderTheme.make_card_style(BuilderTheme.COL_PARCHMENT_DARK, BuilderTheme.COL_GOLD, 8, 1)
	tip_sb.content_margin_left = 10.0
	tip_sb.content_margin_right = 10.0
	tip_sb.content_margin_top = 8.0
	tip_sb.content_margin_bottom = 8.0
	tip_panel.add_theme_stylebox_override("panel", tip_sb)
	box.add_child(tip_panel)

	var tip_label := Label.new()
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.text = "Reset tip: Press R anytime to re-center the camera over the clearing."
	tip_label.add_theme_font_size_override("font_size", 12)
	tip_label.add_theme_color_override("font_color", BuilderTheme.get_muted_ink())
	tip_panel.add_child(tip_label)

	return card


func _make_menu_button(text: String, variant: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_button_variant(btn, variant)
	return btn


func _apply_button_variant(btn: Button, variant: String) -> void:
	var normal_sb: StyleBox = BuilderTheme.make_button_style(variant)
	var hover_sb: StyleBox = normal_sb.duplicate()
	var pressed_sb: StyleBox = normal_sb.duplicate()
	if hover_sb is StyleBoxFlat:
		var hf := hover_sb as StyleBoxFlat
		hf.bg_color = hf.bg_color.lightened(0.08)
		hf.border_color = BuilderTheme.COL_GOLD
	elif hover_sb is StyleBoxTexture:
		(hover_sb as StyleBoxTexture).modulate_color = Color(1.08, 1.06, 1.02, 1.0)
	if pressed_sb is StyleBoxFlat:
		var pf := pressed_sb as StyleBoxFlat
		pf.bg_color = pf.bg_color.darkened(0.08)
	elif pressed_sb is StyleBoxTexture:
		(pressed_sb as StyleBoxTexture).modulate_color = Color(0.88, 0.84, 0.80, 1.0)
	var text_col: Color = BuilderTheme.get_button_text_color(variant)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("hover_pressed", pressed_sb)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_hover_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	if variant == "primary":
		btn.add_theme_font_size_override("font_size", 16)


func _refresh_setting_buttons() -> void:
	for mode_key in _weather_buttons.keys():
		var mode_id: String = String(mode_key)
		var btn: Button = _weather_buttons[mode_key] as Button
		_apply_button_variant(btn, "tab_active" if mode_id == _selected_weather else "tab")

	for snap_key in _snap_buttons.keys():
		var snap_id: String = String(snap_key)
		var btn: Button = _snap_buttons[snap_key] as Button
		_apply_button_variant(btn, "tab_active" if snap_id == _selected_snap else "tab")

	if _settings_button != null and _settings_card != null:
		_apply_button_variant(_settings_button, "tab_active" if _settings_card.visible else "tab")


func _on_play_pressed() -> void:
	play_requested.emit()


func _on_showcase_pressed() -> void:
	showcase_requested.emit()


func _on_settings_toggled() -> void:
	if _settings_card == null:
		return
	_settings_card.visible = not _settings_card.visible
	_refresh_setting_buttons()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_weather_selected(mode_id: String) -> void:
	_selected_weather = mode_id
	_refresh_setting_buttons()
	setting_changed.emit("weather", mode_id)


func _on_snap_selected(snap_label: String) -> void:
	_selected_snap = snap_label
	_refresh_setting_buttons()
	setting_changed.emit("snap_default", snap_label)


class _SoftVignette extends Control:
	## Lightweight translucent warm-timber gradient wash along the left edge and corners.
	## Leaves the center and right meadow clear and luminous.
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var strips: int = 24
		var left_span: float = w * 0.52
		var strip_w: float = left_span / float(strips)
		for i in range(strips):
			var t: float = float(i) / float(strips)
			var inv: float = 1.0 - t
			var alpha: float = inv * inv * 0.34
			var rect := Rect2(float(i) * strip_w, 0.0, strip_w + 1.0, h)
			draw_rect(rect, Color(0.145, 0.106, 0.071, alpha))

		# Subtle bottom-edge warm grounding wash
		var v_strips: int = 10
		var bottom_span: float = h * 0.22
		var strip_h: float = bottom_span / float(v_strips)
		for j in range(v_strips):
			var vt: float = float(j) / float(v_strips)
			var va: float = vt * vt * 0.16
			var vrect := Rect2(0.0, h - bottom_span + float(j) * strip_h, w, strip_h + 1.0)
			draw_rect(vrect, Color(0.145, 0.106, 0.071, va))
