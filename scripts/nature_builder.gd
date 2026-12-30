extends Node3D
class_name NatureBuilder

## Orthographic stylized nature village-builder coordinator (68 glTF assets).
## Connects GameState, ThumbnailBaker, WorldCues, MeadowEnv, CameraRig, NatureHUD, and TitleScreen.

const CATALOG := preload("res://scripts/nature_catalog.gd")

@export var camera_rig: Node
@export var hud: Node
@export var meadow_env: Node
@export var game_state: Node
@export var world_cues: Node
@export var thumbnail_baker: Node
@export var title_screen: Node
@export var world_env: WorldEnvironment
@export var sun_light: DirectionalLight3D

const DELETE_RADIUS := 1.9
const INSPECT_RADIUS := 2.2
const SNAP_MODES: Array[float] = [0.0, 0.5, 1.0]
const TIMELAPSE_INTERVAL := 0.085

enum ToolMode { PLACE, INSPECT, ERASE, HARVEST, FORAGE, ZONE }

var _scene_cache: Dictionary = {}
var _item_meta: Dictionary = {}
var _placed_root: Node3D
var _placed_entries: Array[Dictionary] = [] # {id, asset_id, node, task_on, zone_color}
var _next_entry_id: int = 1
var _undo_stack: Array[int] = []

var _cat_idx: int = 0
var _item_idx: int = 0
var _yaw_deg: float = 0.0
var _brush_scale: float = 1.0
var _snap_idx: int = 0
var _tool_mode: ToolMode = ToolMode.PLACE
var _menu_open: bool = true
var _selected_entry_id: int = -1

var _ghost_root: Node3D
var _ghost_status: String = "valid" # "valid", "blocked", "cost_short"
var _ghost_valid: bool = false
var _cursor_world_pos: Vector3 = Vector3.ZERO

var _tool_ring: MeshInstance3D
var _grid_mesh_inst: MeshInstance3D
var _grid_imm: ImmediateMesh
var _last_grid_center: Vector3 = Vector3(9999, 0, 9999)

var _rmb_pressed: bool = false
var _rmb_was_drag: bool = false
var _rmb_down_pos: Vector2 = Vector2.ZERO
var _rmb_down_msec: int = 0

var _auto_play: bool = false
var _timelapse_queue: Array[Dictionary] = []
var _timelapse_timer: float = 0.0
var _minimap_dirty: bool = true
var _last_cam_pos: Vector3 = Vector3(9999, 0, 9999)
var _last_cam_size: float = -1.0
var _ui_blocked: bool = true # True while TitleScreen is visible


func _ready() -> void:
	_build_meta_index()
	_placed_root = Node3D.new()
	_placed_root.name = "PlacedNature"
	add_child(_placed_root)

	_ghost_root = Node3D.new()
	_ghost_root.name = "GhostPreview"
	add_child(_ghost_root)

	_init_tool_ring()
	_init_grid_overlay()
	_connect_systems()

	# Spawn full lush meadow behind the live landing page!
	spawn_lush_meadow()
	_apply_weather_lighting("sunny", true)
	_rebuild_ghost()

	# Gentle scenic orbit behind TitleScreen landing page
	if title_screen != null and title_screen.has_method("is_showing") and bool(title_screen.call("is_showing")):
		_ui_blocked = true
		if hud != null and hud is CanvasLayer:
			(hud as CanvasLayer).visible = false
		if camera_rig != null and camera_rig.has_method("set_auto_orbit"):
			camera_rig.call("set_auto_orbit", true)
	else:
		_ui_blocked = false
		if hud != null and hud is CanvasLayer:
			(hud as CanvasLayer).visible = true

	# Prebake first category thumbnails smoothly in background
	_prebake_active_category()
	_emit_all_state()


func _build_meta_index() -> void:
	_item_meta.clear()
	for ci in CATALOG.CATEGORIES.size():
		var cat_name := String(CATALOG.CATEGORIES[ci]["name"])
		var items: Array = CATALOG.CATEGORIES[ci]["items"]
		for ii in items.size():
			var item: Dictionary = items[ii]
			var aid := String(item["id"])
			_item_meta[aid] = {
				"id": aid,
				"label": String(item["label"]),
				"cat_name": cat_name,
				"cat_idx": ci,
				"item_idx": ii,
			}


func _connect_systems() -> void:
	if hud != null:
		if hud.has_signal("category_selected"):
			hud.connect("category_selected", Callable(self, "select_category"))
		if hud.has_signal("asset_selected"):
			hud.connect("asset_selected", Callable(self, "select_asset"))
		if hud.has_signal("action_requested"):
			hud.connect("action_requested", Callable(self, "perform_action"))
		if hud.has_signal("minimap_clicked"):
			hud.connect("minimap_clicked", Callable(self, "_on_minimap_clicked"))
		if hud.has_signal("alert_dismissed"):
			hud.connect("alert_dismissed", Callable(self, "_on_alert_dismissed"))
		if hud.has_signal("inspector_action"):
			hud.connect("inspector_action", Callable(self, "_on_inspector_action"))
		if hud.has_method("bind_meadow") and meadow_env != null:
			hud.call("bind_meadow", meadow_env)
		if hud.has_method("bind_thumbnail_baker") and thumbnail_baker != null:
			hud.call("bind_thumbnail_baker", thumbnail_baker)

	if game_state != null:
		if game_state.has_signal("economy_changed"):
			game_state.connect("economy_changed", Callable(self, "_on_economy_changed"))
		if game_state.has_signal("time_changed"):
			game_state.connect("time_changed", Callable(self, "_on_time_changed"))
		if game_state.has_signal("weather_changed"):
			game_state.connect("weather_changed", Callable(self, "_on_weather_changed"))
		if game_state.has_signal("alerts_changed"):
			game_state.connect("alerts_changed", Callable(self, "_on_alerts_changed"))

	if title_screen != null:
		if title_screen.has_signal("play_requested"):
			title_screen.connect("play_requested", Callable(self, "_on_title_play"))
		if title_screen.has_signal("showcase_requested"):
			title_screen.connect("showcase_requested", Callable(self, "_on_title_showcase"))
		if title_screen.has_signal("quit_requested"):
			title_screen.connect("quit_requested", Callable(self, "_on_title_quit"))
		if title_screen.has_signal("setting_changed"):
			title_screen.connect("setting_changed", Callable(self, "_on_title_setting"))


func _on_title_play() -> void:
	_ui_blocked = false
	_auto_play = false
	if title_screen != null and title_screen.has_method("hide_title"):
		title_screen.call("hide_title")
	if camera_rig != null and camera_rig.has_method("set_auto_orbit"):
		camera_rig.call("set_auto_orbit", false)
	if hud != null and hud is CanvasLayer:
		(hud as CanvasLayer).visible = true
	_emit_all_state()


func _on_title_showcase() -> void:
	_ui_blocked = false
	if title_screen != null and title_screen.has_method("hide_title"):
		title_screen.call("hide_title")
	if hud != null and hud is CanvasLayer:
		(hud as CanvasLayer).visible = true
	start_auto_play()


func _on_title_quit() -> void:
	get_tree().quit()


func _on_title_setting(key: String, value: Variant) -> void:
	if key == "weather" and game_state != null and game_state.has_method("set_weather"):
		game_state.call("set_weather", String(value))
	elif key == "snap":
		var idx := int(value)
		_snap_idx = clampi(idx, 0, SNAP_MODES.size() - 1)
		_emit_state()


func _on_minimap_clicked(world_pos: Vector3) -> void:
	if camera_rig != null and camera_rig.has_method("pan_to"):
		camera_rig.call("pan_to", world_pos)


func _on_alert_dismissed(alert_id: int) -> void:
	if game_state != null and game_state.has_method("dismiss_alert"):
		game_state.call("dismiss_alert", alert_id)


func _on_economy_changed(data: Dictionary) -> void:
	if hud != null and hud.has_method("update_economy"):
		hud.call("update_economy", data)


func _on_time_changed(data: Dictionary) -> void:
	if hud != null and hud.has_method("update_time"):
		hud.call("update_time", data)


func _on_weather_changed(mode: String) -> void:
	_apply_weather_lighting(mode, false)
	if hud != null and hud.has_method("update_time") and game_state != null and game_state.has_method("get_time_snapshot"):
		hud.call("update_time", game_state.call("get_time_snapshot"))


func _on_alerts_changed(alerts: Array) -> void:
	if hud != null and hud.has_method("update_alerts"):
		hud.call("update_alerts", alerts)


func _apply_weather_lighting(mode: String, instant: bool) -> void:
	var sun_col := Color(1.0, 0.94, 0.82)
	var sun_energy := 1.05
	var sun_rot := Vector3(-40.0, -32.0, 0.0)
	var sky_top := Color(0.28, 0.62, 0.94)
	var sky_hor := Color(0.82, 0.92, 0.95)
	var amb_contrib := 0.45

	match mode:
		"golden":
			sun_col = Color(1.0, 0.78, 0.50)
			sun_energy = 1.15
			sun_rot = Vector3(-22.0, -48.0, 0.0)
			sky_top = Color(0.32, 0.44, 0.74)
			sky_hor = Color(0.98, 0.78, 0.58)
			amb_contrib = 0.40
		"dusk":
			sun_col = Color(0.62, 0.68, 0.98)
			sun_energy = 0.68
			sun_rot = Vector3(-28.0, -140.0, 0.0)
			sky_top = Color(0.11, 0.14, 0.30)
			sky_hor = Color(0.36, 0.32, 0.52)
			amb_contrib = 0.36

	var dur := 0.01 if instant else 0.65
	if sun_light != null:
		if instant:
			sun_light.light_color = sun_col
			sun_light.light_energy = sun_energy
			sun_light.rotation_degrees = sun_rot
		else:
			var tw := create_tween().set_parallel(true)
			tw.tween_property(sun_light, "light_color", sun_col, dur)
			tw.tween_property(sun_light, "light_energy", sun_energy, dur)
			tw.tween_property(sun_light, "rotation_degrees", sun_rot, dur)

	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.ambient_light_sky_contribution = amb_contrib
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var psm := env.sky.sky_material as ProceduralSkyMaterial
			if instant:
				psm.sky_top_color = sky_top
				psm.sky_horizon_color = sky_hor
				psm.ground_horizon_color = sky_hor.lerp(Color(0.6, 0.7, 0.5), 0.35)
			else:
				var tw2 := create_tween().set_parallel(true)
				tw2.tween_property(psm, "sky_top_color", sky_top, dur)
				tw2.tween_property(psm, "sky_horizon_color", sky_hor, dur)


func _load_asset_scene(asset_id: String) -> PackedScene:
	if _scene_cache.has(asset_id):
		return _scene_cache[asset_id] as PackedScene
	var path: String = CATALOG.get_asset_path(asset_id)
	if not ResourceLoader.exists(path):
		push_warning("NatureBuilder: Missing asset: " + path)
		return null
	var packed := load(path) as PackedScene
	if packed != null:
		_scene_cache[asset_id] = packed
	return packed


func _prepare_nature_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var std := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var mname := std.resource_name.to_lower()
					var is_foliage := (
						mname.contains("leaf") or mname.contains("leaves")
						or mname.contains("flower") or mname.contains("grass")
						or mname.contains("fern") or mname.contains("plant")
						or mname.contains("clover") or mname.contains("petal")
						or mname.contains("pine")
					)
					if is_foliage:
						std.cull_mode = BaseMaterial3D.CULL_DISABLED
						if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
							std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							std.alpha_scissor_threshold = 0.25
						std.roughness = 0.84
					else:
						std.roughness = 0.88
					std.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					mi.set_surface_override_material(i, std)
	for child in node.get_children():
		_prepare_nature_materials(child)


func _tint_ghost_nodes(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var gm := mi.get_surface_override_material(i) as StandardMaterial3D
				if gm == null:
					gm = StandardMaterial3D.new()
					gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					gm.cull_mode = BaseMaterial3D.CULL_DISABLED
					gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mi.set_surface_override_material(i, gm)
				gm.albedo_color = col
	for child in node.get_children():
		_tint_ghost_nodes(child, col)


func _init_tool_ring() -> void:
	_tool_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 1.62
	torus.rings = 32
	torus.ring_segments = 8
	_tool_ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.98, 0.36, 0.32, 0.85)
	_tool_ring.material_override = rm
	_tool_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tool_ring.visible = false
	add_child(_tool_ring)


func _init_grid_overlay() -> void:
	_grid_imm = ImmediateMesh.new()
	_grid_mesh_inst = MeshInstance3D.new()
	_grid_mesh_inst.mesh = _grid_imm
	_grid_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.vertex_color_use_as_albedo = true
	_grid_mesh_inst.material_override = gm
	_grid_mesh_inst.visible = false
	add_child(_grid_mesh_inst)


func _get_terrain_y(x: float, z: float) -> float:
	if meadow_env != null and meadow_env.has_method("sample_height"):
		return float(meadow_env.call("sample_height", x, z))
	return 0.0


func _get_snap_size() -> float:
	return SNAP_MODES[_snap_idx]


func _get_snap_label() -> String:
	var s := _get_snap_size()
	return "Free" if s <= 0.01 else "%.1fm" % s


func _snap_pos(pos: Vector3) -> Vector3:
	var s := _get_snap_size()
	var px := pos.x
	var pz := pos.z
	if s > 0.01:
		px = roundf(px / s) * s
		pz = roundf(pz / s) * s
	return Vector3(px, _get_terrain_y(px, pz), pz)


func _is_pointer_over_ui() -> bool:
	return get_viewport().gui_get_hovered_control() != null


func _is_camera_orbiting() -> bool:
	if camera_rig != null and camera_rig.has_method("is_orbiting"):
		return bool(camera_rig.call("is_orbiting"))
	return false


func _raycast_ground() -> Dictionary:
	var mouse_pos := get_viewport().get_mouse_position()
	var origin := Vector3.ZERO
	var dir := Vector3.DOWN

	if camera_rig != null and camera_rig.has_method("get_ray"):
		var ray: Dictionary = camera_rig.call("get_ray", mouse_pos)
		origin = ray["origin"] as Vector3
		dir = (ray["dir"] as Vector3).normalized()
	else:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return {"hit": false}
		origin = cam.project_ray_origin(mouse_pos)
		dir = cam.project_ray_normal(mouse_pos)

	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 320.0, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			return {"hit": true, "position": hit["position"] as Vector3}

	if absf(dir.y) > 0.0001:
		var t := -origin.y / dir.y
		if t > 0.0 and t < 350.0:
			return {"hit": true, "position": origin + dir * t}
	return {"hit": false}


func _check_placement_status(asset_id: String, pos: Vector3) -> String:
	if game_state != null and game_state.has_method("can_afford"):
		if not bool(game_state.call("can_afford", asset_id)):
			return "cost_short"
	# Trees and big rocks require gentle spacing so trunks don't stack directly inside each other
	var check_r := 0.0
	if asset_id.begins_with("CommonTree") or asset_id.begins_with("Pine") or asset_id.begins_with("TwistedTree") or asset_id.begins_with("DeadTree"):
		check_r = 1.6
	elif asset_id.begins_with("Rock_Medium"):
		check_r = 1.4
	if check_r > 0.0:
		var r2 := check_r * check_r
		for entry in _placed_entries:
			var n := entry["node"] as Node3D
			if not is_instance_valid(n):
				continue
			var eid := String(entry["asset_id"])
			if eid.begins_with("Grass") or eid.begins_with("Flower") or eid.begins_with("Clover") or eid.begins_with("Petal") or eid.begins_with("Pebble"):
				continue
			var dx := n.position.x - pos.x
			var dz := n.position.z - pos.z
			if dx * dx + dz * dz < r2:
				return "blocked"
	return "valid"


func _format_cost_delta(asset_id: String, status: String) -> String:
	if status == "blocked":
		return "Blocked — too close  [Q/E] Rot"
	var cost: Dictionary = {}
	if game_state != null and game_state.has_method("get_asset_cost"):
		cost = game_state.call("get_asset_cost", asset_id)
	var parts: Array[String] = []
	var w := int(cost.get("wood", 0))
	var s := int(cost.get("stone", 0))
	var c := int(cost.get("coins", 0))
	var b := int(cost.get("beauty", 0))
	if w > 0:
		parts.append("-%d Wood" % w)
	if s > 0:
		parts.append("-%d Stone" % s)
	if c > 0:
		parts.append("-%d Coins" % c)
	if b > 0:
		parts.append("+%d Beauty" % b)
	var summary := ", ".join(parts) if not parts.is_empty() else "Free"
	if status == "cost_short":
		return "Low Funds: " + summary
	return summary + "  [Q/E] Rot"


func _process(delta: float) -> void:
	# Sync minimap camera viewport rectangle smoothly
	if camera_rig != null and hud != null and hud.has_method("update_minimap_camera"):
		var ct := Vector3.ZERO
		var cs := 22.0
		if camera_rig.has_method("get_target"):
			ct = camera_rig.call("get_target") as Vector3
		if camera_rig.has_method("get_ortho_size"):
			cs = float(camera_rig.call("get_ortho_size"))
		if ct.distance_squared_to(_last_cam_pos) > 0.01 or absf(cs - _last_cam_size) > 0.05:
			_last_cam_pos = ct
			_last_cam_size = cs
			hud.call("update_minimap_camera", ct, cs)

	if _minimap_dirty and hud != null and hud.has_method("update_minimap_items"):
		_minimap_dirty = false
		var items_data: Array[Dictionary] = []
		for entry in _placed_entries:
			var n := entry["node"] as Node3D
			if is_instance_valid(n):
				items_data.append({"pos": n.position, "id": String(entry["asset_id"])})
		hud.call("update_minimap_items", items_data)

	# Auto-play timelapse pop-ins
	if _auto_play and not _timelapse_queue.is_empty():
		_timelapse_timer += delta
		while _timelapse_timer >= TIMELAPSE_INTERVAL and not _timelapse_queue.is_empty():
			_timelapse_timer -= TIMELAPSE_INTERVAL
			var item: Dictionary = _timelapse_queue.pop_front()
			var inst := place_asset_at(String(item["id"]), item["pos"] as Vector3, float(item["yaw"]), float(item["scale"]), false)
			if inst != null:
				_animate_pop_in(inst, float(item["scale"]))
			if _placed_entries.size() % 6 == 0 or _timelapse_queue.is_empty():
				_emit_state()

	if _rmb_pressed:
		if get_viewport().get_mouse_position().distance_to(_rmb_down_pos) > 6.0 or _is_camera_orbiting():
			_rmb_was_drag = true

	if _ui_blocked or _is_pointer_over_ui() or _is_camera_orbiting():
		_ghost_valid = false
		_ghost_root.visible = false
		_tool_ring.visible = false
		_update_grid(Vector3.ZERO, false)
		if hud != null and hud.has_method("update_hover_badge"):
			hud.call("update_hover_badge", false, Vector2.ZERO, "", "valid")
		return

	var hit := _raycast_ground()
	if bool(hit.get("hit", false)):
		var snapped := _snap_pos(hit["position"] as Vector3)
		_cursor_world_pos = snapped
		_ghost_valid = true

		if _tool_mode == ToolMode.PLACE:
			_tool_ring.visible = false
			_ghost_root.visible = true
			_ghost_root.position = snapped
			_ghost_root.rotation = Vector3(0.0, deg_to_rad(_yaw_deg), 0.0)
			_ghost_root.scale = Vector3.ONE * _brush_scale
			_ghost_status = _check_placement_status(get_selected_asset_id(), snapped)
			var gcol := Color(0.32, 0.92, 0.48, 0.50)
			if _ghost_status == "blocked":
				gcol = Color(0.96, 0.30, 0.28, 0.55)
			elif _ghost_status == "cost_short":
				gcol = Color(0.98, 0.72, 0.22, 0.55)
			_tint_ghost_nodes(_ghost_root, gcol)
			_update_grid(snapped, true)
			if hud != null and hud.has_method("update_hover_badge"):
				hud.call(
					"update_hover_badge", true,
					get_viewport().get_mouse_position(),
					_format_cost_delta(get_selected_asset_id(), _ghost_status),
					_ghost_status
				)
		else:
			_ghost_root.visible = false
			_update_grid(Vector3.ZERO, false)
			_tool_ring.visible = true
			_tool_ring.position = snapped + Vector3(0.0, 0.08, 0.0)
			var rmat := _tool_ring.material_override as StandardMaterial3D
			match _tool_mode:
				ToolMode.ERASE: rmat.albedo_color = Color(0.96, 0.30, 0.28, 0.85)
				ToolMode.INSPECT: rmat.albedo_color = Color(0.98, 0.82, 0.32, 0.88)
				ToolMode.HARVEST: rmat.albedo_color = Color(0.92, 0.62, 0.22, 0.88)
				ToolMode.FORAGE: rmat.albedo_color = Color(0.36, 0.86, 0.48, 0.88)
				ToolMode.ZONE: rmat.albedo_color = Color(0.42, 0.74, 0.98, 0.88)
			if hud != null and hud.has_method("update_hover_badge"):
				hud.call("update_hover_badge", false, Vector2.ZERO, "", "valid")
	else:
		_ghost_valid = false
		_ghost_root.visible = false
		_tool_ring.visible = false
		_update_grid(Vector3.ZERO, false)
		if hud != null and hud.has_method("update_hover_badge"):
			hud.call("update_hover_badge", false, Vector2.ZERO, "", "valid")


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mb.alt_pressed:
			if not _is_pointer_over_ui() and not _is_camera_orbiting() and _ghost_valid:
				_handle_primary_click()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_rmb_pressed = true
				_rmb_was_drag = false
				_rmb_down_pos = get_viewport().get_mouse_position()
				_rmb_down_msec = Time.get_ticks_msec()
			else:
				var elapsed := Time.get_ticks_msec() - _rmb_down_msec
				var was_tap := (
					_rmb_pressed and not _rmb_was_drag and elapsed <= 350
					and get_viewport().get_mouse_position().distance_to(_rmb_down_pos) <= 6.0
				)
				_rmb_pressed = false
				_rmb_was_drag = false
				if was_tap and not _is_pointer_over_ui() and not _is_camera_orbiting():
					delete_nearest_at_cursor()
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var code: Key = ke.keycode
		if code == KEY_TAB:
			select_category(_cat_idx + (-1 if ke.shift_pressed else 1))
			get_viewport().set_input_as_handled()
		elif code == KEY_B:
			set_tool_mode(ToolMode.PLACE)
		elif code == KEY_I:
			set_tool_mode(ToolMode.INSPECT)
		elif code == KEY_X:
			set_tool_mode(ToolMode.ERASE)
		elif code == KEY_H:
			set_tool_mode(ToolMode.HARVEST)
		elif code == KEY_M:
			_menu_open = not _menu_open
			_emit_state()
		elif code == KEY_Q:
			rotate_ghost(-90.0 if ke.shift_pressed else -45.0)
		elif code == KEY_E:
			rotate_ghost(90.0 if ke.shift_pressed else 45.0)
		elif code == KEY_BRACKETLEFT:
			adjust_scale(-0.15)
		elif code == KEY_BRACKETRIGHT:
			adjust_scale(0.15)
		elif code >= KEY_1 and code <= KEY_9:
			select_item_in_category(int(code - KEY_1))
		elif code == KEY_Z:
			undo_last()
		elif code == KEY_G:
			cycle_snap_mode()
		elif code == KEY_F:
			toggle_auto_play()
		elif code == KEY_V:
			stop_auto_play()
			spawn_lush_meadow()
		elif code == KEY_L:
			stop_auto_play()
			spawn_category_lineup()
		elif code == KEY_C:
			_timelapse_queue.clear()
			clear_all()
		elif code == KEY_ESCAPE:
			if _selected_entry_id != -1:
				_clear_selection()
			else:
				_open_title_screen()


func _handle_primary_click() -> void:
	match _tool_mode:
		ToolMode.PLACE:
			var aid := get_selected_asset_id()
			var status := _check_placement_status(aid, _cursor_world_pos)
			if status != "valid":
				if world_cues != null and world_cues.has_method("spawn_floating_badge"):
					var msg := "Blocked!" if status == "blocked" else "Low Resources!"
					var col := Color(0.98, 0.36, 0.32) if status == "blocked" else Color(0.98, 0.74, 0.24)
					world_cues.call("spawn_floating_badge", _cursor_world_pos + Vector3(0, 1.4, 0), msg, col)
				return
			if game_state != null and game_state.has_method("spend_for"):
				game_state.call("spend_for", aid)
			var inst := place_asset_at(aid, _cursor_world_pos, deg_to_rad(_yaw_deg), _brush_scale, true)
			if inst != null:
				_animate_pop_in(inst, _brush_scale)
				if world_cues != null:
					if world_cues.has_method("spawn_build_ring"):
						world_cues.call("spawn_build_ring", inst.position, 1.3 * _brush_scale, 0.75)
					if world_cues.has_method("spawn_floating_badge"):
						world_cues.call("spawn_floating_badge", inst.position + Vector3(0, 1.8, 0), "+ " + get_selected_asset_label(), Color(0.55, 0.96, 0.58))
		ToolMode.ERASE:
			delete_nearest_at_cursor()
		ToolMode.INSPECT:
			_inspect_nearest_at_cursor()
		ToolMode.HARVEST:
			_harvest_nearest_at_cursor()
		ToolMode.FORAGE:
			_forage_nearest_at_cursor()
		ToolMode.ZONE:
			if world_cues != null and world_cues.has_method("spawn_build_ring"):
				world_cues.call("spawn_build_ring", _cursor_world_pos, 2.2, 0.9)
			if world_cues != null and world_cues.has_method("spawn_floating_badge"):
				world_cues.call("spawn_floating_badge", _cursor_world_pos + Vector3(0, 1.4, 0), "Meadow Zone Painted", Color(0.45, 0.80, 1.0))


func _find_nearest_entry_idx(pos: Vector3, max_r: float) -> int:
	var best_idx := -1
	var best_d := max_r
	for i in _placed_entries.size():
		var n := _placed_entries[i]["node"] as Node3D
		if not is_instance_valid(n):
			continue
		var dx := n.position.x - pos.x
		var dz := n.position.z - pos.z
		var d := sqrt(dx * dx + dz * dz)
		if d <= best_d:
			best_d = d
			best_idx = i
	return best_idx


func _inspect_nearest_at_cursor() -> void:
	var idx := _find_nearest_entry_idx(_cursor_world_pos, INSPECT_RADIUS)
	if idx == -1:
		_clear_selection()
		return
	var entry: Dictionary = _placed_entries[idx]
	_selected_entry_id = int(entry["id"])
	var n := entry["node"] as Node3D
	if world_cues != null and world_cues.has_method("show_selection_marker"):
		world_cues.call("show_selection_marker", n.position, 2.8 * n.scale.y)
	_emit_inspector(entry)


func _clear_selection() -> void:
	_selected_entry_id = -1
	if world_cues != null and world_cues.has_method("hide_selection_marker"):
		world_cues.call("hide_selection_marker")
	if hud != null and hud.has_method("hide_inspector"):
		hud.call("hide_inspector")


func _emit_inspector(entry: Dictionary) -> void:
	if hud == null or not hud.has_method("show_inspector"):
		return
	var aid := String(entry["asset_id"])
	var meta: Dictionary = _item_meta.get(aid, {"label": aid, "cat_name": "Prop"})
	var cost: Dictionary = {}
	if game_state != null and game_state.has_method("get_asset_cost"):
		cost = game_state.call("get_asset_cost", aid)
	var n := entry["node"] as Node3D
	hud.call("show_inspector", {
		"entry_id": int(entry["id"]),
		"asset_id": aid,
		"label": String(meta.get("label", aid)),
		"category": String(meta.get("cat_name", "Prop")),
		"scale": n.scale.x,
		"rot_deg": int(roundf(rad_to_deg(n.rotation.y))),
		"pos": n.position,
		"job": String(cost.get("job", "Decor")),
		"yield_label": String(cost.get("yield_label", "+1 Beauty")),
		"task_on": bool(entry.get("task_on", true)),
	})


func _on_inspector_action(action: String, entry_id: int) -> void:
	var idx := -1
	for i in _placed_entries.size():
		if int(_placed_entries[i]["id"]) == entry_id:
			idx = i
			break
	if idx == -1:
		_clear_selection()
		return
	var entry: Dictionary = _placed_entries[idx]
	var n := entry["node"] as Node3D
	match action:
		"close":
			_clear_selection()
		"rotate":
			n.rotation.y += deg_to_rad(45.0)
			_emit_inspector(entry)
		"scale_up":
			n.scale = Vector3.ONE * clampf(n.scale.x + 0.15, 0.5, 2.5)
			_emit_inspector(entry)
		"scale_down":
			n.scale = Vector3.ONE * clampf(n.scale.x - 0.15, 0.5, 2.5)
			_emit_inspector(entry)
		"toggle_task":
			entry["task_on"] = not bool(entry.get("task_on", true))
			_emit_inspector(entry)
		"remove":
			_remove_entry_at_idx(idx)
			_clear_selection()


func _harvest_nearest_at_cursor() -> void:
	var idx := _find_nearest_entry_idx(_cursor_world_pos, INSPECT_RADIUS)
	if idx == -1:
		return
	var entry: Dictionary = _placed_entries[idx]
	var aid := String(entry["asset_id"])
	var n := entry["node"] as Node3D
	if aid.contains("Tree") or aid.contains("Pine"):
		if game_state != null:
			game_state.wood += 18
			game_state.emit_signal("economy_changed", game_state.call("get_economy_snapshot"))
		if world_cues != null and world_cues.has_method("spawn_floating_badge"):
			world_cues.call("spawn_floating_badge", n.position + Vector3(0, 2.2, 0), "+18 Wood", Color(0.95, 0.78, 0.36))
		_remove_entry_at_idx(idx)
	elif aid.contains("Rock") or aid.contains("Pebble"):
		if game_state != null:
			game_state.stone += 12
			game_state.emit_signal("economy_changed", game_state.call("get_economy_snapshot"))
		if world_cues != null and world_cues.has_method("spawn_floating_badge"):
			world_cues.call("spawn_floating_badge", n.position + Vector3(0, 1.4, 0), "+12 Stone", Color(0.84, 0.88, 0.94))
		_remove_entry_at_idx(idx)


func _forage_nearest_at_cursor() -> void:
	var idx := _find_nearest_entry_idx(_cursor_world_pos, INSPECT_RADIUS)
	if idx == -1:
		return
	var entry: Dictionary = _placed_entries[idx]
	var aid := String(entry["asset_id"])
	var n := entry["node"] as Node3D
	if aid.contains("Bush") or aid.contains("Flower") or aid.contains("Mushroom") or aid.contains("Clover") or aid.contains("Fern"):
		if game_state != null:
			game_state.food += 10
			game_state.coins += 6
			game_state.emit_signal("economy_changed", game_state.call("get_economy_snapshot"))
		if world_cues != null and world_cues.has_method("spawn_floating_badge"):
			world_cues.call("spawn_floating_badge", n.position + Vector3(0, 1.3, 0), "+10 Food, +6 Coins", Color(0.55, 0.95, 0.52))
		_animate_pop_in(n, n.scale.x)


func _update_grid(center: Vector3, has_cursor: bool) -> void:
	var snap := _get_snap_size()
	var show := has_cursor and snap > 0.01
	_grid_mesh_inst.visible = show
	if not show:
		return
	if center.distance_squared_to(_last_grid_center) < 0.0001:
		return
	_last_grid_center = center

	_grid_imm.clear_surfaces()
	_grid_imm.surface_begin(Mesh.PRIMITIVE_LINES)
	var half_cells := 8
	var max_d := float(half_cells) * snap
	var segs := 4
	for i in range(-half_cells, half_cells + 1):
		var off := float(i) * snap
		var fade := clampf(1.0 - absf(off) / (max_d + 0.001), 0.0, 1.0)
		var c_mid := Color(1.0, 1.0, 0.92, 0.36 * fade)
		var c_end := Color(1.0, 1.0, 0.92, 0.0)
		var xl := center.x + off
		var zl := center.z + off
		for s in segs:
			var t0 := -1.0 + 2.0 * (float(s) / float(segs))
			var t1 := -1.0 + 2.0 * (float(s + 1) / float(segs))
			var z0 := center.z + t0 * max_d
			var z1 := center.z + t1 * max_d
			var x0 := center.x + t0 * max_d
			var x1 := center.x + t1 * max_d
			_grid_imm.surface_set_color(c_end.lerp(c_mid, 1.0 - absf(t0)))
			_grid_imm.surface_add_vertex(Vector3(xl, _get_terrain_y(xl, z0) + 0.05, z0))
			_grid_imm.surface_set_color(c_end.lerp(c_mid, 1.0 - absf(t1)))
			_grid_imm.surface_add_vertex(Vector3(xl, _get_terrain_y(xl, z1) + 0.05, z1))
			_grid_imm.surface_set_color(c_end.lerp(c_mid, 1.0 - absf(t0)))
			_grid_imm.surface_add_vertex(Vector3(x0, _get_terrain_y(x0, zl) + 0.05, zl))
			_grid_imm.surface_set_color(c_end.lerp(c_mid, 1.0 - absf(t1)))
			_grid_imm.surface_add_vertex(Vector3(x1, _get_terrain_y(x1, zl) + 0.05, zl))
	_grid_imm.surface_end()


func _animate_pop_in(inst: Node3D, target_scale: float) -> void:
	inst.scale = Vector3.ONE * (target_scale * 0.06)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(inst, "scale", Vector3.ONE * target_scale, 0.30)


func _rebuild_ghost() -> void:
	for c in _ghost_root.get_children():
		c.queue_free()
	var packed := _load_asset_scene(get_selected_asset_id())
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	_tint_ghost_nodes(inst, Color(0.32, 0.92, 0.48, 0.50))
	_ghost_root.add_child(inst)


func place_asset_at(asset_id: String, pos: Vector3, yaw_rad: float = 0.0, scl: float = 1.0, record_undo: bool = true) -> Node3D:
	var packed := _load_asset_scene(asset_id)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	var eid := _next_entry_id
	_next_entry_id += 1
	inst.name = "%s_%d" % [asset_id, eid]
	inst.position = Vector3(pos.x, _get_terrain_y(pos.x, pos.z) - 0.03, pos.z)
	inst.rotation = Vector3(0.0, yaw_rad, 0.0)
	inst.scale = Vector3.ONE * scl
	_prepare_nature_materials(inst)
	_placed_root.add_child(inst)
	_placed_entries.append({"id": eid, "asset_id": asset_id, "node": inst, "task_on": true})
	_minimap_dirty = true
	if record_undo:
		_undo_stack.append(eid)
		_emit_state()
	return inst


func _remove_entry_at_idx(idx: int) -> void:
	var entry: Dictionary = _placed_entries[idx]
	var eid := int(entry["id"])
	var aid := String(entry["asset_id"])
	var n := entry["node"] as Node3D
	_placed_entries.remove_at(idx)
	_undo_stack.erase(eid)
	if is_instance_valid(n):
		n.queue_free()
	if _selected_entry_id == eid:
		_clear_selection()
	if game_state != null and game_state.has_method("refund_for"):
		game_state.call("refund_for", aid)
	_minimap_dirty = true
	_emit_state()


func delete_nearest_at_cursor() -> bool:
	if not _ghost_valid:
		return false
	var idx := _find_nearest_entry_idx(_cursor_world_pos, DELETE_RADIUS)
	if idx == -1:
		return false
	_remove_entry_at_idx(idx)
	return true


func undo_last() -> bool:
	while not _undo_stack.is_empty():
		var eid := int(_undo_stack.pop_back())
		for i in range(_placed_entries.size() - 1, -1, -1):
			if int(_placed_entries[i]["id"]) == eid:
				_remove_entry_at_idx(i)
				return true
	return false


func clear_all() -> void:
	_clear_selection()
	for entry in _placed_entries:
		var n := entry["node"] as Node3D
		if is_instance_valid(n):
			n.queue_free()
	_placed_entries.clear()
	_undo_stack.clear()
	_minimap_dirty = true
	_emit_state()


func _build_meadow_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var path_coords: Array[Vector2] = []
	var path_pool: Array = [
		"RockPath_Round_Wide", "RockPath_Round_Small_1", "RockPath_Round_Small_2",
		"RockPath_Round_Small_3", "RockPath_Round_Thin", "RockPath_Square_Wide",
		"RockPath_Square_Small_1", "RockPath_Square_Small_2", "RockPath_Square_Thin",
	]
	for i in 18:
		var t := float(i) / 17.0
		var z := lerpf(15.0, -16.0, t)
		var x := sin(t * PI * 1.45 - 0.5) * 4.2
		path_coords.append(Vector2(x, z))
		plan.append({"id": path_pool[rng.randi_range(0, path_pool.size() - 1)], "pos": Vector3(x, 0.0, z), "yaw": rng.randf_range(0.0, TAU), "scale": rng.randf_range(0.85, 1.15)})

	var collect := func(pool: Array, target: int, r_min: float, r_max: float, min_sp: float, s_min: float, s_max: float, path_pad: float) -> void:
		var occupied: Array[Vector2] = []
		var placed := 0
		var attempts := 0
		while placed < target and attempts < target * 14:
			attempts += 1
			var ang := rng.randf_range(0.0, TAU)
			var dist := sqrt(rng.randf_range(r_min * r_min, r_max * r_max))
			var pt := Vector2(cos(ang) * dist, sin(ang) * dist)
			var ok := true
			for pp in path_coords:
				if pt.distance_squared_to(pp) < path_pad * path_pad:
					ok = false
					break
			if not ok:
				continue
			for op in occupied:
				if pt.distance_squared_to(op) < min_sp * min_sp:
					ok = false
					break
			if not ok:
				continue
			plan.append({"id": pool[rng.randi_range(0, pool.size() - 1)], "pos": Vector3(pt.x, 0.0, pt.y), "yaw": rng.randf_range(0.0, TAU), "scale": rng.randf_range(s_min, s_max)})
			occupied.append(pt)
			placed += 1

	collect.call(["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5", "Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5", "TwistedTree_1", "TwistedTree_2", "TwistedTree_3", "TwistedTree_4", "TwistedTree_5"], 62, 6.0, 48.0, 3.8, 0.85, 1.35, 2.8)
	collect.call(["DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4", "DeadTree_5"], 6, 16.0, 46.0, 5.5, 0.85, 1.25, 3.5)
	collect.call(["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], 20, 6.5, 42.0, 4.0, 0.80, 1.45, 2.2)
	collect.call(["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3", "Pebble_Round_4", "Pebble_Round_5", "Pebble_Square_1", "Pebble_Square_2", "Pebble_Square_3", "Pebble_Square_4", "Pebble_Square_5", "Pebble_Square_6"], 34, 2.0, 28.0, 1.5, 0.75, 1.35, 0.6)
	collect.call(["Bush_Common", "Bush_Common_Flowers", "Fern_1", "Plant_1", "Plant_1_Big", "Plant_7", "Plant_7_Big", "Clover_1", "Clover_2"], 72, 2.8, 36.0, 1.4, 0.80, 1.30, 1.3)
	collect.call(["Flower_3_Group", "Flower_4_Group", "Flower_3_Single", "Flower_4_Single", "Mushroom_Common", "Mushroom_Laetiporus"], 66, 2.2, 32.0, 1.2, 0.85, 1.25, 0.9)
	return plan


func spawn_lush_meadow() -> void:
	clear_all()
	for item in _build_meadow_plan():
		place_asset_at(String(item["id"]), item["pos"] as Vector3, float(item["yaw"]), float(item["scale"]), false)
	if world_cues != null and world_cues.has_method("spawn_signpost"):
		var sx := -2.8
		var sz := 8.5
		world_cues.call("spawn_signpost", Vector3(sx, _get_terrain_y(sx, sz), sz), deg_to_rad(32.0))
	_emit_state()


func spawn_category_lineup() -> void:
	clear_all()
	var items: Array = CATALOG.CATEGORIES[_cat_idx]["items"]
	var spacing := 4.2 if _cat_idx <= 1 else 2.6
	var total_w := float(items.size() - 1) * spacing
	for i in items.size():
		place_asset_at(String(items[i]["id"]), Vector3(-total_w * 0.5 + float(i) * spacing, 0.0, 0.0), 0.0, 1.0, false)
	_emit_state()


func start_auto_play() -> void:
	clear_all()
	_auto_play = true
	_timelapse_timer = 0.0
	_timelapse_queue = _build_meadow_plan()
	if camera_rig != null and camera_rig.has_method("set_auto_orbit"):
		camera_rig.call("set_auto_orbit", true)
	_emit_state()


func stop_auto_play() -> void:
	_auto_play = false
	_timelapse_queue.clear()
	if camera_rig != null and camera_rig.has_method("set_auto_orbit"):
		camera_rig.call("set_auto_orbit", false)


func toggle_auto_play() -> void:
	if _auto_play:
		stop_auto_play()
		_emit_state()
	else:
		if _placed_entries.size() < 15:
			start_auto_play()
		else:
			_auto_play = true
			if camera_rig != null and camera_rig.has_method("set_auto_orbit"):
				camera_rig.call("set_auto_orbit", true)
			_emit_state()


func _open_title_screen() -> void:
	if title_screen != null and title_screen.has_method("show_title"):
		_ui_blocked = true
		if hud != null and hud is CanvasLayer:
			(hud as CanvasLayer).visible = false
		title_screen.call("show_title")
		if camera_rig != null and camera_rig.has_method("set_auto_orbit"):
			camera_rig.call("set_auto_orbit", true)


func set_tool_mode(mode: ToolMode) -> void:
	_tool_mode = mode
	if mode != ToolMode.INSPECT:
		_clear_selection()
	_emit_state()


func _prebake_active_category() -> void:
	if thumbnail_baker == null or not thumbnail_baker.has_method("prebake_category"):
		return
	var ids: Array[String] = []
	var items: Array = CATALOG.CATEGORIES[_cat_idx]["items"]
	for item in items:
		ids.append(String(item["id"]))
	thumbnail_baker.call("prebake_category", ids)


func select_category(cat_idx: int) -> void:
	_cat_idx = posmod(cat_idx, CATALOG.CATEGORIES.size())
	_item_idx = 0
	_tool_mode = ToolMode.PLACE
	_menu_open = true
	_rebuild_ghost()
	_prebake_active_category()
	_emit_state()


func select_item_in_category(idx: int) -> void:
	var items: Array = CATALOG.CATEGORIES[_cat_idx]["items"]
	if idx >= 0 and idx < items.size():
		_item_idx = idx
		_tool_mode = ToolMode.PLACE
		_rebuild_ghost()
		_emit_state()


func select_asset(asset_id: String) -> void:
	if not _item_meta.has(asset_id):
		return
	var m: Dictionary = _item_meta[asset_id]
	_cat_idx = int(m["cat_idx"])
	_item_idx = int(m["item_idx"])
	_tool_mode = ToolMode.PLACE
	_rebuild_ghost()
	_emit_state()


func rotate_ghost(delta_deg: float) -> void:
	_yaw_deg = fposmod(_yaw_deg + delta_deg, 360.0)
	_emit_state()


func adjust_scale(delta: float) -> void:
	_brush_scale = clampf(_brush_scale + delta, 0.5, 2.2)
	_emit_state()


func cycle_snap_mode() -> void:
	_snap_idx = (_snap_idx + 1) % SNAP_MODES.size()
	_last_grid_center = Vector3(9999, 0, 9999)
	_emit_state()


func perform_action(action: String) -> void:
	match action:
		"mode_place": set_tool_mode(ToolMode.PLACE)
		"mode_inspect": set_tool_mode(ToolMode.INSPECT)
		"mode_erase": set_tool_mode(ToolMode.ERASE)
		"mode_harvest": set_tool_mode(ToolMode.HARVEST)
		"mode_forage": set_tool_mode(ToolMode.FORAGE)
		"mode_zone": set_tool_mode(ToolMode.ZONE)
		"toggle_menu":
			_menu_open = not _menu_open
			_emit_state()
		"auto": toggle_auto_play()
		"grid": cycle_snap_mode()
		"meadow":
			stop_auto_play()
			spawn_lush_meadow()
		"lineup":
			stop_auto_play()
			spawn_category_lineup()
		"undo": undo_last()
		"clear":
			_timelapse_queue.clear()
			clear_all()
		"title":
			_open_title_screen()
		"speed_0":
			if game_state != null: game_state.call("set_speed", 0)
		"speed_1":
			if game_state != null: game_state.call("set_speed", 1)
		"speed_2":
			if game_state != null: game_state.call("set_speed", 2)
		"speed_3":
			if game_state != null: game_state.call("set_speed", 3)
		"weather":
			if game_state != null: game_state.call("cycle_weather")


func get_selected_asset_id() -> String:
	var items: Array = CATALOG.CATEGORIES[_cat_idx]["items"]
	return String(items[_item_idx]["id"])


func get_selected_asset_label() -> String:
	var items: Array = CATALOG.CATEGORIES[_cat_idx]["items"]
	return String(items[_item_idx]["label"])


func _emit_all_state() -> void:
	_emit_state()
	if game_state != null:
		_on_economy_changed(game_state.call("get_economy_snapshot"))
		_on_time_changed(game_state.call("get_time_snapshot"))
		_on_alerts_changed(game_state.call("get_alerts"))


func _emit_state() -> void:
	if hud == null or not hud.has_method("update_state"):
		return
	var tool_names := ["place", "inspect", "erase", "harvest", "forage", "zone"]
	hud.call("update_state", {
		"categories": CATALOG.CATEGORIES,
		"cat_idx": _cat_idx,
		"item_idx": _item_idx,
		"asset_id": get_selected_asset_id(),
		"asset_label": get_selected_asset_label(),
		"rotation_deg": int(roundf(_yaw_deg)),
		"brush_scale": _brush_scale,
		"placed_count": _placed_entries.size(),
		"snap_mode": _get_snap_label(),
		"grid_on": _get_snap_size() > 0.01,
		"auto_play": _auto_play,
		"building": not _timelapse_queue.is_empty(),
		"tool_mode": tool_names[int(_tool_mode)],
		"menu_open": _menu_open,
	})
