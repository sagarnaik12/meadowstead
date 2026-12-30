extends CanvasLayer
class_name NatureHUD

## Clean translucent rounded StyleBoxFlat village-builder HUD matching Meadowstead's 3D world.
## Features a slim collapsible TopBar (click ▲ button or press U), compact alerts,
## live minimap + contextual right inspector, and bottom build dock with 3D thumbnails.

signal category_selected(cat_idx: int)
signal asset_selected(asset_id: String)
signal action_requested(action: String)
signal minimap_clicked(world_pos: Vector3)
signal alert_dismissed(alert_id: int)
signal inspector_action(action: String, entry_id: int)

const THEME_UTIL := preload("res://scripts/builder_theme.gd")

var _theme: Theme
var _thumbnail_baker: Node
var _minimap: Control

var _top_bar: PanelContainer
var _top_restore_btn: Button
var _top_bar_visible: bool = true
var _alerts_box: VBoxContainer
var _right_stack: VBoxContainer

var _lbl_econ: Label
var _lbl_date: Label
var _btn_weather: Button
var _speed_btns: Dictionary = {}

var _catalog_box: VBoxContainer
var _cat_bar: HBoxContainer
var _item_bar: HBoxContainer
var _tool_btns: Dictionary = {}
var _cat_btns: Array[Button] = []
var _item_cards: Dictionary = {}
var _categories: Array = []
var _last_cat_idx: int = -1

var _inspector_panel: PanelContainer
var _insp_thumb: TextureRect
var _insp_title: Label
var _insp_meta: Label
var _insp_task_btn: Button
var _insp_entry_id: int = -1

var _hover_panel: PanelContainer
var _hover_label: Label


func _ready() -> void:
	layer = 10
	_theme = THEME_UTIL.build_theme()
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_U:
			toggle_top_bar()


func set_top_bar_visible(show_bar: bool) -> void:
	_top_bar_visible = show_bar
	if _top_bar != null:
		_top_bar.visible = show_bar
	if _top_restore_btn != null:
		_top_restore_btn.visible = not show_bar
	if _alerts_box != null:
		_alerts_box.offset_top = 56.0 if show_bar else 42.0
	if _right_stack != null:
		_right_stack.offset_top = 56.0 if show_bar else 12.0


func toggle_top_bar() -> void:
	set_top_bar_visible(not _top_bar_visible)


func is_top_bar_visible() -> bool:
	return _top_bar_visible


func bind_meadow(meadow: Node) -> void:
	if _minimap != null and _minimap.has_method("bind_meadow"):
		_minimap.call("bind_meadow", meadow)


func bind_thumbnail_baker(baker: Node) -> void:
	_thumbnail_baker = baker
	if baker != null and baker.has_signal("thumbnail_ready"):
		baker.connect("thumbnail_ready", Callable(self, "_on_thumbnail_ready"))


func _on_thumbnail_ready(asset_id: String, tex: Texture2D) -> void:
	if _item_cards.has(asset_id):
		var tr := _item_cards[asset_id]["tex_rect"] as TextureRect
		if is_instance_valid(tr):
			tr.texture = tex
	if _insp_thumb != null and _insp_entry_id != -1:
		if String(_insp_thumb.get_meta("asset_id", "")) == asset_id:
			_insp_thumb.texture = tex


func _make_btn(text: String, variant: String = "normal", tip: String = "", min_w: float = 0.0, h: float = 26.0) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, h)
	else:
		b.custom_minimum_size = Vector2(0.0, h)
	_style_btn(b, variant)
	return b


func _make_round_btn(text: String, color_name: String, tip: String = "", sz: float = 24.0) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.custom_minimum_size = Vector2(sz, sz)
	_style_round_btn(b, color_name)
	return b


func _style_btn(b: Button, variant: String) -> void:
	var sb := THEME_UTIL.make_button_style(variant)
	var hover_sb := sb.duplicate() as StyleBoxFlat
	if hover_sb != null:
		hover_sb.bg_color = hover_sb.bg_color.lightened(0.10)
		hover_sb.border_color = THEME_UTIL.COL_GOLD
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hover_sb)
	b.add_theme_color_override("font_color", THEME_UTIL.get_button_text_color(variant))
	b.add_theme_color_override("font_hover_color", THEME_UTIL.get_button_text_color(variant))


func _style_round_btn(b: Button, color_name: String) -> void:
	b.add_theme_stylebox_override("normal", THEME_UTIL.make_round_btn(color_name, "normal"))
	b.add_theme_stylebox_override("hover", THEME_UTIL.make_round_btn(color_name, "hover"))
	b.add_theme_stylebox_override("pressed", THEME_UTIL.make_round_btn(color_name, "pressed"))
	var tc := THEME_UTIL.COL_INK if color_name == "yellow" else Color(0.97, 0.95, 0.92)
	b.add_theme_color_override("font_color", tc)
	b.add_theme_color_override("font_hover_color", tc)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HudRoot"
	root.theme = _theme
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# ============ ZONE 1: SLIM TOP BAR (38px compact height, collapsible!) ============
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopBar"
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 12.0
	_top_bar.offset_right = -12.0
	_top_bar.offset_top = 8.0
	_top_bar.offset_bottom = 46.0
	_top_bar.add_theme_stylebox_override("panel", THEME_UTIL.make_timber_bar_style())
	_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_top_bar)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	_top_bar.add_child(top_row)

	var brand := Label.new()
	brand.text = "Meadowstead"
	brand.add_theme_font_size_override("font_size", 13)
	brand.add_theme_color_override("font_color", THEME_UTIL.COL_GOLD)
	top_row.add_child(brand)

	_lbl_econ = Label.new()
	_lbl_econ.text = "Wood 120  •  Stone 80  •  Food 65  •  Coins 150  •  Pop 6 (2 idle)  •  Happy 82%"
	_lbl_econ.add_theme_font_size_override("font_size", 11)
	_lbl_econ.add_theme_color_override("font_color", THEME_UTIL.COL_PARCHMENT)
	_lbl_econ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_lbl_econ)

	_lbl_date = Label.new()
	_lbl_date.text = "Spring • Day 1"
	_lbl_date.add_theme_font_size_override("font_size", 11)
	_lbl_date.add_theme_color_override("font_color", THEME_UTIL.COL_PARCHMENT)
	top_row.add_child(_lbl_date)

	for s_def in [["speed_0", "||", 0], ["speed_1", "1x", 1], ["speed_2", "2x", 2], ["speed_3", "3x", 3]]:
		var act := String(s_def[0])
		var sb := _make_round_btn(String(s_def[1]), "teal", "Simulation speed", 24.0)
		sb.add_theme_font_size_override("font_size", 10)
		sb.pressed.connect(func() -> void: action_requested.emit(act))
		top_row.add_child(sb)
		_speed_btns[int(s_def[2])] = sb

	_btn_weather = _make_btn("Sunny", "primary", "Cycle weather / lighting (Sunny / Golden / Dusk)", 62.0, 24.0)
	_btn_weather.add_theme_font_size_override("font_size", 11)
	_btn_weather.pressed.connect(func() -> void: action_requested.emit("weather"))
	top_row.add_child(_btn_weather)

	var title_btn := _make_btn("Title", "normal", "Return to landing screen (Esc)", 48.0, 24.0)
	title_btn.add_theme_font_size_override("font_size", 11)
	title_btn.pressed.connect(func() -> void: action_requested.emit("title"))
	top_row.add_child(title_btn)

	# Collapse top bar button (▲)
	var hide_bar_btn := _make_btn("▲", "ghost", "Hide top bar (U)", 28.0, 24.0)
	hide_bar_btn.add_theme_font_size_override("font_size", 10)
	hide_bar_btn.pressed.connect(toggle_top_bar)
	top_row.add_child(hide_bar_btn)

	# Compact restore pill at top-LEFT (never collides with MinimapCard on top-right!)
	_top_restore_btn = _make_btn("▼ Bar (U)", "ghost", "Show top bar (U)", 86.0, 26.0)
	_top_restore_btn.name = "RestoreTopBarBtn"
	_top_restore_btn.anchor_left = 0.0
	_top_restore_btn.anchor_right = 0.0
	_top_restore_btn.offset_left = 12.0
	_top_restore_btn.offset_right = 98.0
	_top_restore_btn.offset_top = 8.0
	_top_restore_btn.offset_bottom = 34.0
	_top_restore_btn.visible = false
	_top_restore_btn.pressed.connect(toggle_top_bar)
	root.add_child(_top_restore_btn)

	# ============ ZONE 4B: ALERTS STACK (Top-Left below TopBar) ============
	_alerts_box = VBoxContainer.new()
	_alerts_box.name = "AlertsStack"
	_alerts_box.anchor_left = 0.0
	_alerts_box.anchor_right = 0.0
	_alerts_box.anchor_top = 0.0
	_alerts_box.anchor_bottom = 0.0
	_alerts_box.offset_left = 12.0
	_alerts_box.offset_right = 246.0
	_alerts_box.offset_top = 56.0
	_alerts_box.offset_bottom = 360.0
	_alerts_box.add_theme_constant_override("separation", 5)
	_alerts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_alerts_box)

	# ============ RIGHT STACK: Minimap + Contextual Inspector ============
	_right_stack = VBoxContainer.new()
	_right_stack.name = "RightStack"
	_right_stack.anchor_left = 1.0
	_right_stack.anchor_right = 1.0
	_right_stack.anchor_top = 0.0
	_right_stack.anchor_bottom = 0.0
	_right_stack.offset_left = -226.0
	_right_stack.offset_right = -12.0
	_right_stack.offset_top = 56.0
	_right_stack.offset_bottom = 520.0
	_right_stack.add_theme_constant_override("separation", 8)
	_right_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_right_stack)

	# ZONE 4A: Minimap Card
	var map_card := PanelContainer.new()
	map_card.name = "MinimapCard"
	map_card.add_theme_stylebox_override("panel", THEME_UTIL.make_parchment_style())
	map_card.mouse_filter = Control.MOUSE_FILTER_STOP
	map_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	_right_stack.add_child(map_card)

	var map_v := VBoxContainer.new()
	map_v.add_theme_constant_override("separation", 3)
	map_card.add_child(map_v)

	var map_lbl := Label.new()
	map_lbl.text = "Map (Click to Pan)"
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_lbl.add_theme_font_size_override("font_size", 10)
	map_lbl.add_theme_color_override("font_color", THEME_UTIL.get_muted_ink())
	map_v.add_child(map_lbl)

	var minimap_script := load("res://scripts/minimap_widget.gd") as Script
	if minimap_script != null:
		_minimap = minimap_script.new() as Control
		_minimap.custom_minimum_size = Vector2(142, 142)
		_minimap.connect("map_clicked", func(p: Vector3) -> void: minimap_clicked.emit(p))
		map_v.add_child(_minimap)

	# ZONE 3: Contextual Right Inspector Drawer (hidden until item selected)
	_inspector_panel = PanelContainer.new()
	_inspector_panel.name = "InspectorDrawer"
	_inspector_panel.add_theme_stylebox_override("panel", THEME_UTIL.make_parchment_style())
	_inspector_panel.visible = false
	_inspector_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_right_stack.add_child(_inspector_panel)

	var insp_v := VBoxContainer.new()
	insp_v.add_theme_constant_override("separation", 6)
	_inspector_panel.add_child(insp_v)

	var insp_hdr := HBoxContainer.new()
	insp_v.add_child(insp_hdr)
	_insp_title = Label.new()
	_insp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_title.add_theme_font_size_override("font_size", 13)
	_insp_title.add_theme_color_override("font_color", THEME_UTIL.COL_INK)
	insp_hdr.add_child(_insp_title)
	var insp_close := _make_round_btn("×", "red", "Close inspector", 24.0)
	insp_close.pressed.connect(func() -> void: inspector_action.emit("close", _insp_entry_id))
	insp_hdr.add_child(insp_close)

	var insp_top := HBoxContainer.new()
	insp_top.add_theme_constant_override("separation", 8)
	insp_v.add_child(insp_top)
	var insp_slot := PanelContainer.new()
	insp_slot.add_theme_stylebox_override("panel", THEME_UTIL.make_slot_style(false))
	insp_top.add_child(insp_slot)
	_insp_thumb = TextureRect.new()
	_insp_thumb.custom_minimum_size = Vector2(52, 52)
	_insp_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_slot.add_child(_insp_thumb)
	_insp_meta = Label.new()
	_insp_meta.add_theme_font_size_override("font_size", 11)
	_insp_meta.add_theme_color_override("font_color", THEME_UTIL.COL_INK)
	insp_top.add_child(_insp_meta)

	var insp_btns := HBoxContainer.new()
	insp_btns.add_theme_constant_override("separation", 4)
	insp_v.add_child(insp_btns)
	for pair in [["rotate", "Rot"], ["scale_down", "−"], ["scale_up", "+"], ["remove", "Del"]]:
		var act := String(pair[0])
		var ib := _make_btn(String(pair[1]), "danger" if act == "remove" else "normal")
		ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ib.pressed.connect(func() -> void: inspector_action.emit(act, _insp_entry_id))
		insp_btns.add_child(ib)

	_insp_task_btn = _make_btn("Task: Active", "tool_on")
	_insp_task_btn.pressed.connect(func() -> void: inspector_action.emit("toggle_task", _insp_entry_id))
	insp_v.add_child(_insp_task_btn)

	# ============ ZONE 2: BOTTOM DOCK (clean rounded parchment card, anchored bottom-center!) ============
	var bottom_wrap := MarginContainer.new()
	bottom_wrap.anchor_left = 0.0
	bottom_wrap.anchor_right = 1.0
	bottom_wrap.anchor_top = 1.0
	bottom_wrap.anchor_bottom = 1.0
	bottom_wrap.offset_top = -196.0
	bottom_wrap.offset_bottom = -8.0
	bottom_wrap.add_theme_constant_override("margin_left", 16)
	bottom_wrap.add_theme_constant_override("margin_right", 16)
	bottom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_wrap)

	var bottom_center := CenterContainer.new()
	bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wrap.add_child(bottom_center)

	var dock_card := PanelContainer.new()
	dock_card.name = "BottomDock"
	dock_card.add_theme_stylebox_override("panel", THEME_UTIL.make_parchment_style())
	dock_card.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom_center.add_child(dock_card)

	var dock_v := VBoxContainer.new()
	dock_v.add_theme_constant_override("separation", 5)
	dock_card.add_child(dock_v)

	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 5)
	dock_v.add_child(action_row)

	var action_defs := [
		["mode_place", "Place", "Place asset (B)"],
		["mode_inspect", "Inspect", "Select & inspect asset (I)"],
		["mode_erase", "Erase", "Remove asset (X)"],
		["mode_harvest", "Harvest", "Harvest wood/stone (H)"],
		["mode_forage", "Forage", "Forage food/coins"],
		["mode_zone", "Zone", "Paint meadow zone"],
		["auto", "Auto", "Flythrough & timelapse (F)"],
		["grid", "Grid", "Cycle snap Free / 0.5m / 1.0m (G)"],
		["undo", "Undo", "Undo last placement (Z)"],
		["toggle_menu", "Menu", "Toggle build catalog (M)"],
	]
	for ad in action_defs:
		var act := String(ad[0])
		var ab := _make_btn(String(ad[1]), "normal", String(ad[2]), 0.0, 25.0)
		ab.add_theme_font_size_override("font_size", 11)
		ab.pressed.connect(func() -> void: action_requested.emit(act))
		action_row.add_child(ab)
		_tool_btns[act] = ab

	_catalog_box = VBoxContainer.new()
	_catalog_box.add_theme_constant_override("separation", 5)
	dock_v.add_child(_catalog_box)

	_cat_bar = HBoxContainer.new()
	_cat_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_cat_bar.add_theme_constant_override("separation", 5)
	_catalog_box.add_child(_cat_bar)

	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2(760, 96)
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_catalog_box.add_child(scroll)

	_item_bar = HBoxContainer.new()
	_item_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_item_bar.add_theme_constant_override("separation", 7)
	scroll.add_child(_item_bar)

	# Floating resource-delta hover pill
	_hover_panel = PanelContainer.new()
	_hover_panel.visible = false
	_hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_panel.add_theme_stylebox_override("panel", THEME_UTIL.make_card_style(THEME_UTIL.COL_TIMBER_DARK, THEME_UTIL.COL_VALID, 7, 2))
	root.add_child(_hover_panel)

	_hover_label = Label.new()
	_hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_label.add_theme_font_size_override("font_size", 11)
	_hover_label.add_theme_color_override("font_color", THEME_UTIL.COL_PARCHMENT)
	_hover_panel.add_child(_hover_label)


func update_economy(data: Dictionary) -> void:
	if _lbl_econ == null:
		return
	_lbl_econ.text = "Wood %d  •  Stone %d  •  Food %d  •  Coins %d  •  Pop %d (%d idle)  •  Happy %d%%" % [
		int(data.get("wood", 0)),
		int(data.get("stone", 0)),
		int(data.get("food", 0)),
		int(data.get("coins", 0)),
		int(data.get("population", 0)),
		int(data.get("idle_villagers", 0)),
		int(data.get("happiness", 0)),
	]


func update_time(data: Dictionary) -> void:
	if _lbl_date == null:
		return
	var season := String(data.get("season", "Spring"))
	var day := int(data.get("day", 1))
	var spd := int(data.get("speed", 1))
	var weather := String(data.get("weather", "sunny")).capitalize()
	_lbl_date.text = "%s • Day %d" % [season, day]
	if _btn_weather != null:
		_btn_weather.text = weather
	for s_key in _speed_btns.keys():
		var sb := _speed_btns[s_key] as Button
		_style_round_btn(sb, "yellow" if int(s_key) == spd else "teal")


func update_alerts(alerts: Array) -> void:
	if _alerts_box == null:
		return
	for c in _alerts_box.get_children():
		c.queue_free()
	for a_val in alerts:
		var a: Dictionary = a_val
		var aid := int(a.get("id", -1))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", THEME_UTIL.make_alert_style())
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)
		var lbl := Label.new()
		lbl.text = String(a.get("title", "Notice"))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", THEME_UTIL.COL_PARCHMENT)
		hb.add_child(lbl)
		var close_b := _make_round_btn("×", "red", "Dismiss", 20.0)
		close_b.add_theme_font_size_override("font_size", 11)
		close_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		close_b.pressed.connect(func() -> void: alert_dismissed.emit(aid))
		hb.add_child(close_b)
		_alerts_box.add_child(card)


func update_minimap_items(items: Array) -> void:
	if _minimap != null and _minimap.has_method("set_items"):
		_minimap.call("set_items", items)


func update_minimap_camera(world_pos: Vector3, ortho_size: float) -> void:
	if _minimap != null and _minimap.has_method("set_camera_focus"):
		_minimap.call("set_camera_focus", world_pos, ortho_size)


func update_hover_badge(visible_flag: bool, mouse_pos: Vector2, text: String, status: String) -> void:
	if _hover_panel == null:
		return
	_hover_panel.visible = visible_flag
	if not visible_flag:
		return
	_hover_label.text = text
	var border := THEME_UTIL.COL_VALID
	if status == "blocked":
		border = THEME_UTIL.COL_BLOCKED
	elif status == "cost_short":
		border = THEME_UTIL.COL_COST_SHORT
	_hover_panel.add_theme_stylebox_override("panel", THEME_UTIL.make_card_style(THEME_UTIL.COL_TIMBER_DARK, border, 7, 2))
	_hover_panel.position = mouse_pos + Vector2(18, 18)


func show_inspector(data: Dictionary) -> void:
	if _inspector_panel == null:
		return
	_insp_entry_id = int(data.get("entry_id", -1))
	var aid := String(data.get("asset_id", ""))
	_insp_title.text = String(data.get("label", aid))
	_insp_meta.text = "Type: %s\nJob: %s\nYield: %s\nRot: %d° • %.2fx" % [
		String(data.get("category", "Prop")),
		String(data.get("job", "Decor")),
		String(data.get("yield_label", "+1 Beauty")),
		int(data.get("rot_deg", 0)),
		float(data.get("scale", 1.0)),
	]
	var task_on := bool(data.get("task_on", true))
	_insp_task_btn.text = "Task: Active" if task_on else "Task: Paused"
	_style_btn(_insp_task_btn, "tool_on" if task_on else "normal")
	_insp_thumb.set_meta("asset_id", aid)
	if _thumbnail_baker != null and _thumbnail_baker.has_method("request_thumbnail"):
		var tex: Variant = _thumbnail_baker.call("request_thumbnail", aid)
		_insp_thumb.texture = tex as Texture2D
	_inspector_panel.visible = true


func hide_inspector() -> void:
	_insp_entry_id = -1
	if _inspector_panel != null:
		_inspector_panel.visible = false


func update_state(state: Dictionary) -> void:
	if _cat_bar == null:
		return
	var cats: Array = state.get("categories", [])
	var cat_idx: int = int(state.get("cat_idx", 0))
	var asset_id: String = String(state.get("asset_id", ""))
	var tool_mode: String = String(state.get("tool_mode", "place"))
	var menu_open: bool = bool(state.get("menu_open", true))
	var snap_mode: String = String(state.get("snap_mode", "Free"))
	var grid_on: bool = bool(state.get("grid_on", false))
	var auto_play: bool = bool(state.get("auto_play", false))

	_catalog_box.visible = menu_open

	for m_key in ["place", "inspect", "erase", "harvest", "forage", "zone"]:
		var bkey: String = "mode_" + String(m_key)
		if _tool_btns.has(bkey):
			var btn := _tool_btns[bkey] as Button
			var variant := "normal"
			if m_key == tool_mode:
				variant = "danger" if m_key == "erase" else "tool_on"
			_style_btn(btn, variant)

	if _tool_btns.has("auto"):
		var ab := _tool_btns["auto"] as Button
		ab.text = "Auto: ON" if auto_play else "Auto"
		_style_btn(ab, "tool_on" if auto_play else "normal")
	if _tool_btns.has("grid"):
		var gb := _tool_btns["grid"] as Button
		gb.text = "Grid: " + snap_mode
		_style_btn(gb, "tool_on" if grid_on else "normal")
	if _tool_btns.has("toggle_menu"):
		_style_btn(_tool_btns["toggle_menu"] as Button, "active" if menu_open else "normal")

	if _categories.size() != cats.size():
		_categories = cats
		for c in _cat_bar.get_children():
			c.queue_free()
		_cat_btns.clear()
		for i in cats.size():
			var cb := _make_btn(String(cats[i]["name"]), "tab", "", 0.0, 23.0)
			cb.add_theme_font_size_override("font_size", 11)
			var idx_cap := i
			cb.pressed.connect(func() -> void: category_selected.emit(idx_cap))
			_cat_bar.add_child(cb)
			_cat_btns.append(cb)

	for i in _cat_btns.size():
		_style_btn(_cat_btns[i], "tab_active" if i == cat_idx else "tab")

	if cat_idx != _last_cat_idx and cat_idx >= 0 and cat_idx < cats.size():
		_last_cat_idx = cat_idx
		for c in _item_bar.get_children():
			c.queue_free()
		_item_cards.clear()
		var items: Array = cats[cat_idx]["items"]
		for i in items.size():
			var item: Dictionary = items[i]
			var aid := String(item["id"])

			var wrap := Control.new()
			wrap.custom_minimum_size = Vector2(68, 84)
			wrap.mouse_filter = Control.MOUSE_FILTER_STOP
			wrap.tooltip_text = aid

			var cv := VBoxContainer.new()
			cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			cv.alignment = BoxContainer.ALIGNMENT_CENTER
			cv.add_theme_constant_override("separation", 3)
			cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wrap.add_child(cv)

			var slot := PanelContainer.new()
			slot.custom_minimum_size = Vector2(62, 62)
			slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_theme_stylebox_override("panel", THEME_UTIL.make_slot_style(false))
			cv.add_child(slot)

			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(48, 48)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _thumbnail_baker != null and _thumbnail_baker.has_method("request_thumbnail"):
				var tex: Variant = _thumbnail_baker.call("request_thumbnail", aid)
				tr.texture = tex as Texture2D
			slot.add_child(tr)

			var lbl := Label.new()
			lbl.text = String(item["label"])
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.clip_text = true
			lbl.add_theme_font_size_override("font_size", 10)
			lbl.add_theme_color_override("font_color", THEME_UTIL.COL_INK)
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(lbl)

			var hit_btn := Button.new()
			hit_btn.flat = true
			hit_btn.focus_mode = Control.FOCUS_NONE
			hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hit_btn.mouse_filter = Control.MOUSE_FILTER_STOP
			var id_cap := aid
			hit_btn.pressed.connect(func() -> void: asset_selected.emit(id_cap))
			wrap.add_child(hit_btn)

			_item_bar.add_child(wrap)
			_item_cards[aid] = {"slot_panel": slot, "tex_rect": tr}

	for aid_key in _item_cards.keys():
		var slot := _item_cards[aid_key]["slot_panel"] as PanelContainer
		var is_sel := String(aid_key) == asset_id
		slot.add_theme_stylebox_override("panel", THEME_UTIL.make_slot_style(is_sel))
