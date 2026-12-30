extends Node3D
class_name WorldCues

## Subtle, cozy diegetic 3D world-space cues for the orthographic village-builder:
## - Expanding golden-emerald build rings with gentle sparkle motes on placement
## - Bobbing golden diamond beacon + ground ring for asset inspection/selection
## - Miniature rounded-timber wooden trail signposts beside the stepping-stone path
## - Lightweight billboarded floating Label3D badges with crisp dark outlines

@export var ring_color_start: Color = Color(0.56, 0.96, 0.56, 0.92)
@export var ring_color_end: Color = Color(0.98, 0.88, 0.44, 0.0)
@export var selection_color: Color = Color(1.0, 0.87, 0.34, 0.95)
@export var badge_outline_color: Color = Color(0.11, 0.09, 0.07, 0.96)

var _selection_root: Node3D
var _selection_beacon: Node3D
var _selection_ring: MeshInstance3D
var _selection_halo: MeshInstance3D
var _selection_height: float = 2.6
var _anim_time: float = 0.0

var _outer_ring_mesh: TorusMesh
var _inner_ring_mesh: TorusMesh
var _sparkle_mesh: ArrayMesh
var _diamond_mesh: ArrayMesh


func _ready() -> void:
	_init_shared_meshes()
	_ensure_selection_marker()


func _process(delta: float) -> void:
	if _selection_root == null or not _selection_root.visible:
		return
	_anim_time += delta
	if _selection_beacon != null:
		_selection_beacon.position.y = _selection_height + sin(_anim_time * 3.4) * 0.16
		_selection_beacon.rotation.y += delta * 1.6
	if _selection_ring != null:
		var pulse: float = 1.0 + sin(_anim_time * 3.0) * 0.055
		_selection_ring.scale = Vector3(pulse, 1.0, pulse)
	if _selection_halo != null:
		var hpulse: float = 1.0 + sin(_anim_time * 3.0 - 0.8) * 0.09
		_selection_halo.scale = Vector3(hpulse, 1.0, hpulse)


func _init_shared_meshes() -> void:
	if _outer_ring_mesh == null:
		_outer_ring_mesh = TorusMesh.new()
		_outer_ring_mesh.inner_radius = 0.82
		_outer_ring_mesh.outer_radius = 1.0
		_outer_ring_mesh.rings = 36
		_outer_ring_mesh.ring_segments = 8
	if _inner_ring_mesh == null:
		_inner_ring_mesh = TorusMesh.new()
		_inner_ring_mesh.inner_radius = 0.56
		_inner_ring_mesh.outer_radius = 0.70
		_inner_ring_mesh.rings = 28
		_inner_ring_mesh.ring_segments = 6
	if _sparkle_mesh == null:
		_sparkle_mesh = _build_octahedron_mesh(0.085, 0.12)
	if _diamond_mesh == null:
		_diamond_mesh = _build_octahedron_mesh(0.24, 0.38)


func _ensure_selection_marker() -> void:
	if _selection_root != null:
		return
	_init_shared_meshes()

	_selection_root = Node3D.new()
	_selection_root.name = "SelectionMarker"
	_selection_root.visible = false
	add_child(_selection_root)

	# Ground golden selection ring
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "SelectionRing"
	_selection_ring.mesh = _outer_ring_mesh
	_selection_ring.position = Vector3(0.0, 0.10, 0.0)
	_selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(selection_color.r, selection_color.g, selection_color.b, 0.88)
	_selection_ring.material_override = ring_mat
	_selection_root.add_child(_selection_ring)

	# Soft outer halo ring
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 1.12
	halo_mesh.outer_radius = 1.28
	halo_mesh.rings = 36
	halo_mesh.ring_segments = 6
	_selection_halo = MeshInstance3D.new()
	_selection_halo.name = "SelectionHalo"
	_selection_halo.mesh = halo_mesh
	_selection_halo.position = Vector3(0.0, 0.09, 0.0)
	_selection_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(selection_color.r, selection_color.g, selection_color.b, 0.30)
	_selection_halo.material_override = halo_mat
	_selection_root.add_child(_selection_halo)

	# Bobbing faceted golden diamond beacon with crisp dark-amber rim outline
	_selection_beacon = Node3D.new()
	_selection_beacon.name = "SelectionBeacon"
	_selection_beacon.position = Vector3(0.0, _selection_height, 0.0)
	_selection_root.add_child(_selection_beacon)

	var diamond := MeshInstance3D.new()
	diamond.name = "Diamond"
	diamond.mesh = _diamond_mesh
	diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dia_mat := StandardMaterial3D.new()
	dia_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dia_mat.albedo_color = Color(1.0, 0.90, 0.38, 1.0)
	diamond.material_override = dia_mat
	_selection_beacon.add_child(diamond)

	var outline := MeshInstance3D.new()
	outline.name = "DiamondOutline"
	outline.mesh = _diamond_mesh
	outline.scale = Vector3.ONE * 1.16
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out_mat := StandardMaterial3D.new()
	out_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	out_mat.albedo_color = Color(0.26, 0.16, 0.05, 1.0)
	outline.material_override = out_mat
	_selection_beacon.add_child(outline)


func spawn_build_ring(world_pos: Vector3, radius: float = 1.2, duration: float = 0.75) -> void:
	_init_shared_meshes()
	var safe_dur: float = maxf(duration, 0.15)
	var safe_rad: float = maxf(radius, 0.25)

	var root := Node3D.new()
	root.name = "BuildRingFX"
	root.position = world_pos + Vector3(0.0, 0.09, 0.0)
	add_child(root)

	# Outer expanding emerald -> golden ring
	var outer := MeshInstance3D.new()
	outer.mesh = _outer_ring_mesh
	outer.scale = Vector3(safe_rad * 0.42, 0.65, safe_rad * 0.42)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.albedo_color = ring_color_start
	outer.material_override = outer_mat
	root.add_child(outer)

	# Inner softer golden echo ring
	var inner := MeshInstance3D.new()
	inner.mesh = _inner_ring_mesh
	inner.position = Vector3(0.0, 0.02, 0.0)
	inner.scale = Vector3(safe_rad * 0.30, 0.55, safe_rad * 0.30)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.albedo_color = Color(1.0, 0.92, 0.50, 0.72)
	inner.material_override = inner_mat
	root.add_child(inner)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(outer, "scale", Vector3(safe_rad * 1.48, 0.55, safe_rad * 1.48), safe_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(outer_mat, "albedo_color", ring_color_end, safe_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(inner, "scale", Vector3(safe_rad * 1.12, 0.45, safe_rad * 1.12), safe_dur * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(inner_mat, "albedo_color", Color(1.0, 0.92, 0.50, 0.0), safe_dur * 0.80).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Five tiny golden-emerald sparkles drifting softly upward
	var sparkle_count: int = 5
	for i in sparkle_count:
		var ang: float = (TAU * float(i)) / float(sparkle_count) + 0.35
		var start_p := Vector3(cos(ang) * safe_rad * 0.48, 0.14, sin(ang) * safe_rad * 0.48)
		var end_p := Vector3(cos(ang) * safe_rad * 0.96, 0.75 + float(i % 2) * 0.25, sin(ang) * safe_rad * 0.96)
		var mote := MeshInstance3D.new()
		mote.mesh = _sparkle_mesh
		mote.position = start_p
		mote.rotation = Vector3(0.2, ang, 0.15)
		mote.scale = Vector3.ONE * 0.85
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m_mat := StandardMaterial3D.new()
		m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var m_col: Color = Color(0.99, 0.92, 0.48, 0.95) if (i % 2 == 0) else Color(0.58, 0.98, 0.58, 0.92)
		m_mat.albedo_color = m_col
		mote.material_override = m_mat
		root.add_child(mote)

		tw.tween_property(mote, "position", end_p, safe_dur * 0.92).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(mote, "scale", Vector3.ONE * 0.15, safe_dur * 0.92).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(m_mat, "albedo_color", Color(m_col.r, m_col.g, m_col.b, 0.0), safe_dur * 0.88).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(root):
			root.queue_free()
	)


func show_selection_marker(world_pos: Vector3, height: float = 2.6) -> void:
	_ensure_selection_marker()
	_selection_height = maxf(height, 0.6)
	_selection_root.position = world_pos
	_selection_root.visible = true
	if _selection_beacon != null:
		_selection_beacon.position.y = _selection_height + sin(_anim_time * 3.4) * 0.16


func hide_selection_marker() -> void:
	if _selection_root != null:
		_selection_root.visible = false


func spawn_signpost(world_pos: Vector3, yaw_rad: float = 0.0) -> Node3D:
	var post_root := Node3D.new()
	post_root.name = "TrailSignpost"
	post_root.position = world_pos - Vector3(0.0, 0.03, 0.0)
	post_root.rotation = Vector3(0.0, yaw_rad, 0.0)

	var oak_mat := _make_matte_mat(Color(0.46, 0.30, 0.18), 0.90)
	var walnut_mat := _make_matte_mat(Color(0.35, 0.22, 0.13), 0.88)
	var cedar_mat := _make_matte_mat(Color(0.76, 0.56, 0.34), 0.86)
	var pine_mat := _make_matte_mat(Color(0.66, 0.47, 0.29), 0.86)
	var stone_mat := _make_matte_mat(Color(0.60, 0.58, 0.54), 0.94)
	var iron_mat := _make_matte_mat(Color(0.28, 0.26, 0.25), 0.58, 0.42)
	var brass_mat := _make_matte_mat(Color(0.88, 0.72, 0.36), 0.40, 0.65)
	var moss_mat := _make_matte_mat(Color(0.38, 0.64, 0.26), 0.92)
	var blossom_mat := _make_matte_mat(Color(0.98, 0.90, 0.50), 0.78)

	# Main tapered wooden post
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.072
	post_mesh.bottom_radius = 0.095
	post_mesh.height = 1.42
	post_mesh.radial_segments = 12
	var post := _add_part(post_root, "Post", post_mesh, oak_mat, Vector3(0.0, 0.71, 0.0), true)
	post.rotation = Vector3(0.0, 0.0, 0.02)

	# Rounded timber cap finial
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.092
	cap_mesh.height = 0.12
	cap_mesh.radial_segments = 12
	cap_mesh.rings = 6
	_add_part(post_root, "FinialCap", cap_mesh, walnut_mat, Vector3(-0.014, 1.42, 0.0), true)

	# Small dark-iron collar band near top of post
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.082
	collar_mesh.bottom_radius = 0.084
	collar_mesh.height = 0.06
	collar_mesh.radial_segments = 12
	_add_part(post_root, "IronCollar", collar_mesh, iron_mat, Vector3(-0.01, 1.24, 0.0), false)

	# Upper arrow plank pointing right-forward
	var upper_pivot := Node3D.new()
	upper_pivot.name = "UpperBoardPivot"
	upper_pivot.position = Vector3(-0.008, 1.12, 0.0)
	upper_pivot.rotation = Vector3(0.0, 0.25, 0.05)
	post_root.add_child(upper_pivot)
	var upper_mesh: ArrayMesh = _build_arrow_plank_mesh(0.76, 0.20, 0.055, 0.18)
	_add_part(upper_pivot, "UpperBoard", upper_mesh, cedar_mat, Vector3(0.24, 0.0, 0.06), true)
	_add_board_nails(upper_pivot, brass_mat, 0.0, 0.092)

	# Lower arrow plank pointing opposite-angled
	var lower_pivot := Node3D.new()
	lower_pivot.name = "LowerBoardPivot"
	lower_pivot.position = Vector3(-0.004, 0.86, 0.0)
	lower_pivot.rotation = Vector3(0.0, 2.38, -0.04)
	post_root.add_child(lower_pivot)
	var lower_mesh: ArrayMesh = _build_arrow_plank_mesh(0.64, 0.18, 0.052, 0.16)
	_add_part(lower_pivot, "LowerBoard", lower_mesh, pine_mat, Vector3(0.20, 0.0, 0.06), true)
	_add_board_nails(lower_pivot, brass_mat, 0.0, 0.090)

	# Grounded stone mound base and tiny river pebbles
	var base_stone := CylinderMesh.new()
	base_stone.top_radius = 0.16
	base_stone.bottom_radius = 0.22
	base_stone.height = 0.14
	base_stone.radial_segments = 10
	_add_part(post_root, "BaseStone", base_stone, stone_mat, Vector3(0.0, 0.06, 0.0), true)

	var pebble_specs: Array[Dictionary] = [
		{"pos": Vector3(0.18, 0.04, 0.12), "scale": Vector3(0.11, 0.065, 0.09), "yaw": 0.4},
		{"pos": Vector3(-0.16, 0.035, 0.14), "scale": Vector3(0.085, 0.055, 0.075), "yaw": 1.7},
		{"pos": Vector3(0.05, 0.04, -0.19), "scale": Vector3(0.10, 0.06, 0.08), "yaw": 2.3},
	]
	var peb_mesh := SphereMesh.new()
	peb_mesh.radius = 1.0
	peb_mesh.height = 2.0
	peb_mesh.radial_segments = 8
	peb_mesh.rings = 5
	for i in pebble_specs.size():
		var spec: Dictionary = pebble_specs[i]
		var peb := _add_part(post_root, "Pebble_%d" % i, peb_mesh, stone_mat, spec["pos"] as Vector3, true)
		peb.scale = spec["scale"] as Vector3
		peb.rotation.y = float(spec["yaw"])

	# Tiny moss tuft & buttercup blossom at the post base
	var tuft_mesh := SphereMesh.new()
	tuft_mesh.radius = 0.09
	tuft_mesh.height = 0.11
	tuft_mesh.radial_segments = 7
	tuft_mesh.rings = 4
	_add_part(post_root, "MossTuft", tuft_mesh, moss_mat, Vector3(-0.17, 0.055, -0.06), false)

	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.036
	flower_mesh.height = 0.05
	flower_mesh.radial_segments = 7
	flower_mesh.rings = 4
	_add_part(post_root, "BlossomA", flower_mesh, blossom_mat, Vector3(-0.20, 0.115, -0.03), false)
	_add_part(post_root, "BlossomB", flower_mesh, blossom_mat, Vector3(-0.13, 0.10, -0.10), false)

	add_child(post_root)
	return post_root


func spawn_floating_badge(world_pos: Vector3, text: String, color: Color = Color(0.98, 0.90, 0.45)) -> Label3D:
	var label := Label3D.new()
	label.name = "FloatingBadge"
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 44
	label.pixel_size = 0.015
	label.modulate = color
	label.outline_modulate = badge_outline_color
	label.outline_size = 12
	label.render_priority = 10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = world_pos + Vector3(0.0, 1.55, 0.0)
	label.scale = Vector3.ONE * 0.65
	add_child(label)

	var end_mod := Color(color.r, color.g, color.b, 0.0)
	var end_out := Color(badge_outline_color.r, badge_outline_color.g, badge_outline_color.b, 0.0)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position", label.position + Vector3(0.0, 1.85, 0.0), 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate", end_mod, 0.48).set_delay(0.67).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(label, "outline_modulate", end_out, 0.48).set_delay(0.67).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(label):
			label.queue_free()
	)

	var scale_tw: Tween = create_tween()
	scale_tw.tween_property(label, "scale", Vector3.ONE * 1.06, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scale_tw.tween_property(label, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return label


func _make_matte_mat(color: Color, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _add_part(parent: Node3D, part_name: String, mesh: Mesh, mat: Material, pos: Vector3, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_board_nails(pivot: Node3D, brass_mat: Material, x_off: float, z_front: float) -> void:
	var nail_mesh := SphereMesh.new()
	nail_mesh.radius = 0.022
	nail_mesh.height = 0.04
	nail_mesh.radial_segments = 8
	nail_mesh.rings = 4
	_add_part(pivot, "NailTop", nail_mesh, brass_mat, Vector3(x_off, 0.046, z_front), false)
	_add_part(pivot, "NailBot", nail_mesh, brass_mat, Vector3(x_off, -0.046, z_front), false)


func _build_octahedron_mesh(radius: float, half_height: float) -> ArrayMesh:
	var top := Vector3(0.0, half_height, 0.0)
	var bot := Vector3(0.0, -half_height, 0.0)
	var ring: Array[Vector3] = [
		Vector3(radius, 0.0, 0.0),
		Vector3(0.0, 0.0, radius),
		Vector3(-radius, 0.0, 0.0),
		Vector3(0.0, 0.0, -radius),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		_add_flat_tri(st, top, a, b)
		_add_flat_tri(st, bot, b, a)
	return st.commit()


func _build_arrow_plank_mesh(length: float, height: float, thickness: float, tip_len: float) -> ArrayMesh:
	var half_l: float = length * 0.5
	var half_h: float = height * 0.5
	var half_t: float = thickness * 0.5
	var neck_x: float = half_l - tip_len

	# 2D arrow profile in XY plane (CCW facing +Z)
	var profile: Array[Vector2] = [
		Vector2(-half_l, -half_h),
		Vector2(neck_x, -half_h),
		Vector2(half_l, 0.0),
		Vector2(neck_x, half_h),
		Vector2(-half_l, half_h),
	]
	var f0 := Vector3(profile[0].x, profile[0].y, half_t)
	var f1 := Vector3(profile[1].x, profile[1].y, half_t)
	var f2 := Vector3(profile[2].x, profile[2].y, half_t)
	var f3 := Vector3(profile[3].x, profile[3].y, half_t)
	var f4 := Vector3(profile[4].x, profile[4].y, half_t)

	var b0 := Vector3(profile[0].x, profile[0].y, -half_t)
	var b1 := Vector3(profile[1].x, profile[1].y, -half_t)
	var b2 := Vector3(profile[2].x, profile[2].y, -half_t)
	var b3 := Vector3(profile[3].x, profile[3].y, -half_t)
	var b4 := Vector3(profile[4].x, profile[4].y, -half_t)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Front face (+Z, CW viewed from +Z)
	_add_flat_tri(st, f0, f3, f1)
	_add_flat_tri(st, f0, f4, f3)
	_add_flat_tri(st, f1, f3, f2)

	# Back face (-Z, CW viewed from -Z)
	_add_flat_tri(st, b0, b1, b3)
	_add_flat_tri(st, b0, b3, b4)
	_add_flat_tri(st, b1, b2, b3)

	# Perimeter side quads (CW viewed from outside)
	var front_pts: Array[Vector3] = [f0, f1, f2, f3, f4]
	var back_pts: Array[Vector3] = [b0, b1, b2, b3, b4]
	var count: int = front_pts.size()
	for i in count:
		var ni: int = (i + 1) % count
		_add_flat_tri(st, front_pts[i], back_pts[ni], back_pts[i])
		_add_flat_tri(st, front_pts[i], front_pts[ni], back_pts[ni])

	return st.commit()


func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)
