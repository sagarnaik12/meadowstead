extends Node
class_name ThumbnailBaker

## Offscreen 3D asset thumbnail baker for the stylized nature pack.
## Uses a single reusable SubViewport (96x96, own_world_3d, transparent_bg) with an
## orthographic 3/4 isometric camera auto-framed to each model's merged AABB.
## Bakes asynchronously across frames so UI opening never hitches.

signal thumbnail_ready(asset_id: String, texture: Texture2D)

const CATALOG := preload("res://scripts/nature_catalog.gd")

@export var thumbnail_size: int = 96
@export var camera_yaw_deg: float = 38.0
@export var camera_pitch_deg: float = 28.0
@export var framing_padding: float = 1.16
@export var bake_wait_frames: int = 2
@export var max_capture_retries: int = 3

var _viewport: SubViewport
var _world_root: Node3D
var _model_root: Node3D
var _camera: Camera3D

var _cache: Dictionary = {} # asset_id (String) -> Texture2D
var _failed: Dictionary = {} # asset_id (String) -> bool
var _queue: Array[String] = []

var _current_id: String = ""
var _wait_frames: int = 0
var _warmup_frames: int = 2
var _retries_left: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_setup_viewport()


func request_thumbnail(asset_id: String) -> Texture2D:
	if asset_id.is_empty():
		return null
	if _cache.has(asset_id):
		return _cache[asset_id] as Texture2D
	if _failed.has(asset_id):
		return null
	if _current_id == asset_id:
		return null

	var existing_idx: int = _queue.find(asset_id)
	if existing_idx >= 0:
		_queue.remove_at(existing_idx)
	_queue.push_front(asset_id)
	return null


func prebake_category(asset_ids: Array[String]) -> void:
	for asset_id: String in asset_ids:
		if asset_id.is_empty():
			continue
		if _cache.has(asset_id) or _failed.has(asset_id):
			continue
		if _current_id == asset_id or _queue.has(asset_id):
			continue
		_queue.push_back(asset_id)


func has_thumbnail(asset_id: String) -> bool:
	return _cache.has(asset_id)


func get_thumbnail(asset_id: String) -> Texture2D:
	if not _cache.has(asset_id):
		return null
	return _cache[asset_id] as Texture2D


func _process(_delta: float) -> void:
	if _viewport == null:
		return

	if _warmup_frames > 0:
		_warmup_frames -= 1
		return

	if not _current_id.is_empty():
		if _wait_frames > 0:
			_wait_frames -= 1
			return
		_capture_current()
		return

	if _queue.is_empty():
		return

	_begin_next_bake()


func _setup_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ThumbnailViewport"
	_viewport.size = Vector2i(thumbnail_size, thumbnail_size)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.gui_disable_input = true
	_viewport.handle_input_locally = false
	_viewport.physics_object_picking = false
	_viewport.audio_listener_enable_2d = false
	_viewport.audio_listener_enable_3d = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	_world_root = Node3D.new()
	_world_root.name = "Stage"
	_viewport.add_child(_world_root)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.92, 0.96, 1.0)
	sky_mat.sky_horizon_color = Color(1.0, 0.96, 0.89)
	sky_mat.ground_bottom_color = Color(0.56, 0.62, 0.45)
	sky_mat.ground_horizon_color = Color(0.84, 0.82, 0.72)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(1.0, 0.96, 0.90)
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.90
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_world_root.add_child(world_env)

	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.light_color = Color(1.0, 0.96, 0.88)
	key_light.light_energy = 1.65
	key_light.shadow_enabled = false
	key_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	_world_root.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.name = "FillLight"
	fill_light.light_color = Color(0.86, 0.93, 1.0)
	fill_light.light_energy = 0.62
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-24.0, -142.0, 0.0)
	_world_root.add_child(fill_light)

	_camera = Camera3D.new()
	_camera.name = "OrthoCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	_camera.near = 0.05
	_camera.far = 200.0
	_camera.size = 2.0
	_world_root.add_child(_camera)

	_model_root = Node3D.new()
	_model_root.name = "ModelSlot"
	_world_root.add_child(_model_root)


func _clear_model_slot() -> void:
	var children: Array[Node] = _model_root.get_children()
	for child: Node in children:
		_model_root.remove_child(child)
		child.queue_free()


func _begin_next_bake() -> void:
	while not _queue.is_empty():
		var next_id: String = String(_queue.pop_front())
		if _cache.has(next_id) or _failed.has(next_id):
			continue

		var path: String = CATALOG.get_asset_path(next_id)
		if not ResourceLoader.exists(path):
			_failed[next_id] = true
			continue

		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			_failed[next_id] = true
			continue

		var instance: Node = packed.instantiate()
		if instance == null:
			_failed[next_id] = true
			continue

		_clear_model_slot()
		_prepare_materials(instance)
		_model_root.add_child(instance)

		var bounds: Dictionary = _compute_combined_aabb(_model_root)
		var is_valid: bool = bool(bounds.get("valid", false))
		if not is_valid:
			_clear_model_slot()
			_failed[next_id] = true
			continue

		var combined_aabb: AABB = bounds["aabb"] as AABB
		_frame_camera(combined_aabb)

		_current_id = next_id
		_wait_frames = maxi(bake_wait_frames, 1)
		_retries_left = max_capture_retries
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return


func _capture_current() -> void:
	var vp_tex: ViewportTexture = _viewport.get_texture()
	var img: Image = vp_tex.get_image() if vp_tex != null else null

	if img == null or img.is_empty():
		if _retries_left > 0:
			_retries_left -= 1
			_wait_frames = maxi(bake_wait_frames, 1)
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			return
		_failed[_current_id] = true
		_current_id = ""
		_clear_model_slot()
		return

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var finished_id: String = _current_id
	_cache[finished_id] = tex
	_current_id = ""
	_clear_model_slot()
	thumbnail_ready.emit(finished_id, tex)


func _prepare_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for surf_idx: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(surf_idx)
				if mat is StandardMaterial3D:
					var std: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var mname: String = std.resource_name.to_lower()
					var is_foliage: bool = (
						mname.contains("leaf")
						or mname.contains("leaves")
						or mname.contains("flower")
						or mname.contains("grass")
						or mname.contains("fern")
						or mname.contains("plant")
						or mname.contains("clover")
						or mname.contains("petal")
						or mname.contains("pine")
						or mname.contains("bush")
						or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
						or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					)
					if is_foliage:
						std.cull_mode = BaseMaterial3D.CULL_DISABLED
						std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						std.alpha_scissor_threshold = 0.25
						std.roughness = 0.84
					else:
						std.roughness = 0.88
					std.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					mi.set_surface_override_material(surf_idx, std)

	for child: Node in node.get_children():
		_prepare_materials(child)


func _compute_combined_aabb(root: Node) -> Dictionary:
	var result: Dictionary = {"valid": false, "aabb": AABB()}
	_accumulate_aabb(root, Transform3D.IDENTITY, result)
	return result


func _accumulate_aabb(node: Node, parent_xform: Transform3D, result: Dictionary) -> void:
	var local_xform: Transform3D = parent_xform
	if node is Node3D and node != _model_root:
		local_xform = parent_xform * (node as Node3D).transform

	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var mesh_aabb: AABB = mi.mesh.get_aabb()
			for corner_idx: int in range(8):
				var corner: Vector3 = local_xform * mesh_aabb.get_endpoint(corner_idx)
				if not bool(result["valid"]):
					result["valid"] = true
					result["aabb"] = AABB(corner, Vector3.ZERO)
				else:
					var current_aabb: AABB = result["aabb"] as AABB
					result["aabb"] = current_aabb.expand(corner)

	for child: Node in node.get_children():
		_accumulate_aabb(child, local_xform, result)


func _frame_camera(combined_aabb: AABB) -> void:
	var yaw_rad: float = deg_to_rad(camera_yaw_deg)
	var pitch_rad: float = deg_to_rad(camera_pitch_deg)
	var z_axis: Vector3 = Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		sin(pitch_rad),
		cos(yaw_rad) * cos(pitch_rad)
	).normalized()
	var x_axis: Vector3 = Vector3.UP.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	var cam_basis: Basis = Basis(x_axis, y_axis, z_axis)

	var first: Vector3 = combined_aabb.get_endpoint(0)
	var min_x: float = first.dot(x_axis)
	var max_x: float = min_x
	var min_y: float = first.dot(y_axis)
	var max_y: float = min_y
	var min_z: float = first.dot(z_axis)
	var max_z: float = min_z

	for corner_idx: int in range(1, 8):
		var c: Vector3 = combined_aabb.get_endpoint(corner_idx)
		var px: float = c.dot(x_axis)
		var py: float = c.dot(y_axis)
		var pz: float = c.dot(z_axis)
		if px < min_x:
			min_x = px
		if px > max_x:
			max_x = px
		if py < min_y:
			min_y = py
		if py > max_y:
			max_y = py
		if pz < min_z:
			min_z = pz
		if pz > max_z:
			max_z = pz

	var center: Vector3 = (
		x_axis * ((min_x + max_x) * 0.5)
		+ y_axis * ((min_y + max_y) * 0.5)
		+ z_axis * ((min_z + max_z) * 0.5)
	)
	var ext_w: float = max_x - min_x
	var ext_h: float = max_y - min_y
	var ext_d: float = max_z - min_z

	var cam_size: float = maxf(maxf(ext_w, ext_h) * framing_padding, 0.25)
	var cam_dist: float = maxf(ext_d * 1.25 + 4.0, 10.0)

	_camera.transform = Transform3D(cam_basis, center + z_axis * cam_dist)
	_camera.size = cam_size
	_camera.near = 0.05
	_camera.far = cam_dist + ext_d + 10.0
