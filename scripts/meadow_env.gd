extends Node3D
class_name MeadowEnv

## Displaced rolling meadow hills + matching ConcavePolygonShape3D collider (layer 1)
## + dense MultiMesh grass carpet built EXCLUSIVELY from the stylized mega pack's own
## glTF grass meshes (Grass_Common_Short, Grass_Common_Tall, Grass_Wispy_Short, Grass_Wispy_Tall).
## Zero Blender assets or custom procedural grass blades used!

const GROUND_SIZE := 180.0
const TERRAIN_SUBDIVS := 80
const GRASS_PACK_MODELS: Array[String] = [
	"res://glTF/Grass_Common_Short.gltf",
	"res://glTF/Grass_Common_Tall.gltf",
	"res://glTF/Grass_Wispy_Short.gltf",
	"res://glTF/Grass_Wispy_Tall.gltf",
]
const GRASS_GROUND_TEX := "res://glTF/Grass.png"

@export var terrain_enabled: bool = true
@export var village_flat_radius: float = 7.0
@export var hill_blend_end: float = 22.0
@export var hill_amplitude: float = 3.6
@export var instances_per_grass_type: int = 420 # ~1,680 lush mega-pack grass clumps!
@export var grass_radius: float = 46.0
@export var scatter_seed: int = 2026

var ground_mesh: MeshInstance3D
var ground_body: StaticBody3D
var _grass_mmis: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	_build_ground_and_collider()
	_build_megapack_grass_carpet()


func sample_height(x: float, z: float) -> float:
	if not terrain_enabled:
		return 0.0
	var r := sqrt(x * x + z * z)
	var t := clampf((r - village_flat_radius) / maxf(hill_blend_end - village_flat_radius, 0.1), 0.0, 1.0)
	var hill_mask := t * t * (3.0 - 2.0 * t)
	var h_main := sin(x * 0.055 + 0.4) * cos(z * 0.050 - 0.3) * hill_amplitude
	var h_mid := sin(x * 0.115 - z * 0.088 + 1.2) * (hill_amplitude * 0.36)
	var h_detail := cos(x * 0.22 + z * 0.19 - 0.7) * (hill_amplitude * 0.10)
	var ridge := clampf((r - 18.0) * 0.06, 0.0, 1.6) * hill_amplitude * 0.48
	var clearing_wave := sin(x * 0.14) * cos(z * 0.13) * 0.10
	return (h_main + h_mid + h_detail + ridge) * hill_mask + clearing_wave * (1.0 - hill_mask * 0.5)


func sample_normal(x: float, z: float) -> Vector3:
	if not terrain_enabled:
		return Vector3.UP
	var eps := 0.35
	var hl := sample_height(x - eps, z)
	var hr := sample_height(x + eps, z)
	var hd := sample_height(x, z - eps)
	var hu := sample_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()


func _build_ground_and_collider() -> void:
	for old_name in ["MeadowGround", "GroundBody"]:
		var old := get_node_or_null(old_name)
		if old != null:
			old.queue_free()

	var n := TERRAIN_SUBDIVS
	var half := GROUND_SIZE * 0.5
	var step := GROUND_SIZE / float(n)
	var stride := n + 1

	var grid_p := PackedVector3Array()
	var grid_n := PackedVector3Array()
	var grid_c := PackedColorArray()
	grid_p.resize(stride * stride)
	grid_n.resize(stride * stride)
	grid_c.resize(stride * stride)

	for iz in stride:
		var z := -half + float(iz) * step
		for ix in stride:
			var x := -half + float(ix) * step
			var idx := iz * stride + ix
			var y := sample_height(x, z)
			grid_p[idx] = Vector3(x, y, z)
			grid_n[idx] = sample_normal(x, z)
			# Rich lush meadow vertex colors (never blows out to white under sunny light!)
			var ht := clampf((y + 1.0) * 0.14, 0.0, 1.0)
			var patch := sin(x * 0.11 + z * 0.09) * 0.035
			var col := Color(0.24, 0.42, 0.16).lerp(Color(0.36, 0.54, 0.20), ht)
			grid_c[idx] = Color(
				clampf(col.r + patch, 0.2, 1.0),
				clampf(col.g + patch * 0.8, 0.2, 1.0),
				clampf(col.b - patch * 0.4, 0.1, 1.0),
				1.0
			)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	faces.resize(n * n * 6)
	var fi := 0

	for iz in n:
		for ix in n:
			var i00 := iz * stride + ix
			var i10 := i00 + 1
			var i01 := i00 + stride
			var i11 := i01 + 1

			var p00 := grid_p[i00]; var p10 := grid_p[i10]; var p01 := grid_p[i01]; var p11 := grid_p[i11]
			var n00 := grid_n[i00]; var n10 := grid_n[i10]; var n01 := grid_n[i01]; var n11 := grid_n[i11]
			var c00 := grid_c[i00]; var c10 := grid_c[i10]; var c01 := grid_c[i01]; var c11 := grid_c[i11]

			st.set_color(c00); st.set_normal(n00); st.set_uv(Vector2(p00.x, p00.z) * 0.25); st.add_vertex(p00)
			st.set_color(c10); st.set_normal(n10); st.set_uv(Vector2(p10.x, p10.z) * 0.25); st.add_vertex(p10)
			st.set_color(c11); st.set_normal(n11); st.set_uv(Vector2(p11.x, p11.z) * 0.25); st.add_vertex(p11)

			st.set_color(c00); st.set_normal(n00); st.set_uv(Vector2(p00.x, p00.z) * 0.25); st.add_vertex(p00)
			st.set_color(c11); st.set_normal(n11); st.set_uv(Vector2(p11.x, p11.z) * 0.25); st.add_vertex(p11)
			st.set_color(c01); st.set_normal(n01); st.set_uv(Vector2(p01.x, p01.z) * 0.25); st.add_vertex(p01)

			faces[fi] = p00; fi += 1
			faces[fi] = p10; fi += 1
			faces[fi] = p11; fi += 1
			faces[fi] = p00; fi += 1
			faces[fi] = p11; fi += 1
			faces[fi] = p01; fi += 1

	ground_mesh = MeshInstance3D.new()
	ground_mesh.name = "MeadowGround"
	ground_mesh.mesh = st.commit()
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ground_mesh.material_override = mat
	add_child(ground_mesh)

	ground_body = StaticBody3D.new()
	ground_body.name = "GroundBody"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.set_faces(faces)
	cs.shape = tri
	ground_body.add_child(cs)
	add_child(ground_body)


func _extract_first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for c in node.get_children():
		var found := _extract_first_mesh(c)
		if found != null:
			return found
	return null


func _build_megapack_grass_carpet() -> void:
	for mmi in _grass_mmis:
		if is_instance_valid(mmi):
			mmi.queue_free()
	_grass_mmis.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed

	for g_idx in GRASS_PACK_MODELS.size():
		var path := GRASS_PACK_MODELS[g_idx]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var temp := packed.instantiate()
		var src_mi := _extract_first_mesh(temp)
		if src_mi == null or src_mi.mesh == null:
			temp.queue_free()
			continue

		var mesh_res := src_mi.mesh
		# Prepare crisp natural double-sided material from mega pack
		var grass_mat: Material = null
		var orig_mat := src_mi.get_active_material(0)
		if orig_mat is StandardMaterial3D:
			var sm := (orig_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
			sm.roughness = 0.86
			sm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				sm.alpha_scissor_threshold = 0.25
			grass_mat = sm
		temp.queue_free()

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = instances_per_grass_type
		mm.mesh = mesh_res

		var max_r2 := grass_radius * grass_radius
		for i in instances_per_grass_type:
			var ang := rng.randf_range(0.0, TAU)
			var dist := sqrt(rng.randf_range(1.2, max_r2))
			var x := cos(ang) * dist
			var z := sin(ang) * dist
			# Keep gentle corridor clear along winding stone trail
			var trail_t := clampf((15.0 - z) / 31.0, 0.0, 1.0)
			var trail_x := sin(trail_t * PI * 1.45 - 0.5) * 4.2
			if z >= -16.5 and z <= 15.5 and absf(x - trail_x) < 1.35:
				x += 2.2 if x >= trail_x else -2.2
			var y := sample_height(x, z) - 0.04
			var t_norm := sample_normal(x, z)
			var up_b := t_norm.lerp(Vector3.UP, 0.55).normalized()
			var yaw := rng.randf_range(0.0, TAU)
			var sc := rng.randf_range(0.82, 1.45)
			var right := Vector3(cos(yaw), 0.0, sin(yaw))
			var fwd := right.cross(up_b).normalized()
			right = up_b.cross(fwd).normalized()
			var xform := Transform3D(Basis(right * sc, up_b * sc, fwd * sc), Vector3(x, y, z))
			mm.set_instance_transform(i, xform)

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MegaPackGrass_%d" % g_idx
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if grass_mat != null:
			mmi.material_override = grass_mat
		add_child(mmi)
		_grass_mmis.append(mmi)
