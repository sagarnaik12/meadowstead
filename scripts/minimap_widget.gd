extends Control
class_name MinimapWidget

## Interactive top-down stylized minimap displaying a baked meadow heightmap,
## color-coded asset dots, and a live camera focus indicator.
## Left-clicking or dragging emits `map_clicked(world_pos)` to pan across the hills.

signal map_clicked(world_pos: Vector3)

const COLOR_VALLEY := Color(0.24, 0.45, 0.21)
const COLOR_MEADOW := Color(0.41, 0.62, 0.26)
const COLOR_RIDGE := Color(0.66, 0.79, 0.34)
const COLOR_VIGNETTE := Color(0.11, 0.19, 0.12)

const DOT_TREE := Color(0.11, 0.34, 0.16)
const DOT_PINE := Color(0.09, 0.28, 0.18)
const DOT_WILD := Color(0.36, 0.40, 0.19)
const DOT_DEAD := Color(0.44, 0.34, 0.23)
const DOT_BUSH := Color(0.35, 0.80, 0.44)
const DOT_FLOWER := Color(0.97, 0.49, 0.47)
const DOT_MUSHROOM := Color(0.94, 0.65, 0.36)
const DOT_GRASS := Color(0.68, 0.89, 0.39, 0.76)
const DOT_ROCK := Color(0.56, 0.60, 0.64)
const DOT_PATH := Color(0.85, 0.77, 0.60)

@export var world_half_extent: float = 48.0
@export var terrain_resolution: int = 64

var _meadow: Node = null
var _terrain_tex: ImageTexture = null
var _items: Array = []
var _camera_focus: Vector3 = Vector3.ZERO
var _view_size: float = 16.0
var _dragging: bool = false

var _border_style: StyleBoxFlat
var _fallback_bg_style: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(156.0, 156.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_border_style = StyleBoxFlat.new()
	_border_style.draw_center = false
	_border_style.border_color = Color(0.96, 0.91, 0.76, 0.78)
	_border_style.set_border_width_all(2)
	_border_style.set_corner_radius_all(14)

	_fallback_bg_style = StyleBoxFlat.new()
	_fallback_bg_style.bg_color = COLOR_MEADOW.darkened(0.22)
	_fallback_bg_style.set_corner_radius_all(14)


func bind_meadow(meadow: Node) -> void:
	_meadow = meadow
	_bake_terrain_texture()
	queue_redraw()


func set_items(items: Array) -> void:
	_items = items.duplicate()
	queue_redraw()


func set_camera_focus(world_pos: Vector3, view_size: float) -> void:
	_camera_focus = world_pos
	_view_size = maxf(view_size, 1.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_emit_map_click(mb.position)
			else:
				_dragging = false
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_dragging = false
			return
		_emit_map_click(mm.position)
		accept_event()


func _emit_map_click(local_pos: Vector2) -> void:
	var w: float = maxf(size.x, 1.0)
	var h: float = maxf(size.y, 1.0)
	var u: float = clampf(local_pos.x / w, 0.0, 1.0)
	var v: float = clampf(local_pos.y / h, 0.0, 1.0)
	var wx: float = (u * 2.0 - 1.0) * world_half_extent
	var wz: float = (v * 2.0 - 1.0) * world_half_extent
	map_clicked.emit(Vector3(wx, 0.0, wz))


func _world_to_minimap(world_pos: Vector3) -> Vector2:
	var span: float = maxf(world_half_extent * 2.0, 0.001)
	var u: float = (world_pos.x + world_half_extent) / span
	var v: float = (world_pos.z + world_half_extent) / span
	var px: float = clampf(u * size.x, 4.0, maxf(size.x - 4.0, 4.0))
	var py: float = clampf(v * size.y, 4.0, maxf(size.y - 4.0, 4.0))
	return Vector2(px, py)


func _bake_terrain_texture() -> void:
	var res: int = maxi(terrain_resolution, 16)
	var heights := PackedFloat32Array()
	heights.resize(res * res)

	var has_sampler: bool = _meadow != null and is_instance_valid(_meadow) and _meadow.has_method("sample_height")
	var min_h: float = 99999.0
	var max_h: float = -99999.0
	var inv_denom: float = 1.0 / float(maxi(res - 1, 1))
	var world_span: float = world_half_extent * 2.0

	for iy: int in range(res):
		var v: float = float(iy) * inv_denom
		var wz: float = (v - 0.5) * world_span
		for ix: int in range(res):
			var u: float = float(ix) * inv_denom
			var wx: float = (u - 0.5) * world_span
			var h: float = 0.0
			if has_sampler:
				h = float(_meadow.call("sample_height", wx, wz))
			heights[iy * res + ix] = h
			if h < min_h:
				min_h = h
			if h > max_h:
				max_h = h

	var h_span: float = maxf(max_h - min_h, 2.0)
	var img: Image = Image.create(res, res, false, Image.FORMAT_RGBA8)
	var corner_r: float = 0.14
	var edge_softness: float = 0.025

	for iy: int in range(res):
		var v: float = float(iy) * inv_denom
		var y_prev: int = maxi(iy - 1, 0)
		var y_next: int = mini(iy + 1, res - 1)
		for ix: int in range(res):
			var u: float = float(ix) * inv_denom
			var x_prev: int = maxi(ix - 1, 0)
			var x_next: int = mini(ix + 1, res - 1)

			var h: float = heights[iy * res + ix]
			var ht: float = clampf((h - min_h) / h_span, 0.0, 1.0)
			var col: Color
			if ht < 0.5:
				col = COLOR_VALLEY.lerp(COLOR_MEADOW, ht * 2.0)
			else:
				col = COLOR_MEADOW.lerp(COLOR_RIDGE, (ht - 0.5) * 2.0)

			# Subtle NW directional hillshade for gentle relief
			var dx: float = heights[iy * res + x_next] - heights[iy * res + x_prev]
			var dz: float = heights[y_next * res + ix] - heights[y_prev * res + ix]
			var shade: float = clampf((-dx - dz) * 0.08, -0.09, 0.09)

			# Soft elevation contour bands
			var contour_phase: float = fposmod(h * 1.1, 1.0)
			var contour_dist: float = minf(contour_phase, 1.0 - contour_phase)
			var contour_mod: float = -0.065 if contour_dist < 0.075 else 0.0

			col = Color(
				clampf(col.r + shade + contour_mod, 0.0, 1.0),
				clampf(col.g + shade + contour_mod, 0.0, 1.0),
				clampf(col.b + shade * 0.7 + contour_mod * 0.8, 0.0, 1.0),
				1.0
			)

			# Soft rounded vignette
			var cx: float = u - 0.5
			var cy: float = v - 0.5
			var rad_dist: float = sqrt(cx * cx + cy * cy) * 2.0
			var vig_t: float = smoothstep(0.62, 1.24, rad_dist) * 0.42
			col = col.lerp(COLOR_VIGNETTE, vig_t)

			# Smooth rounded-rectangle alpha mask
			var qx: float = absf(cx) - (0.5 - corner_r)
			var qy: float = absf(cy) - (0.5 - corner_r)
			var out_d: float = Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - corner_r
			col.a = clampf(1.0 - smoothstep(-edge_softness, edge_softness * 0.35, out_d), 0.0, 1.0)

			img.set_pixel(ix, iy, col)

	_terrain_tex = ImageTexture.create_from_image(img)


func _classify_item(entry: Dictionary) -> Dictionary:
	var raw_id: String = String(entry.get("id", ""))
	var raw_cat: String = String(entry.get("category", "")).to_lower()
	var id_low: String = raw_id.to_lower()

	if id_low.begins_with("rockpath") or raw_cat == "paths":
		return {"color": DOT_PATH, "radius": 2.2, "layer": 0}
	if id_low.begins_with("grass") or raw_cat == "grass":
		return {"color": DOT_GRASS, "radius": 1.4, "layer": 1}
	if id_low.begins_with("pebble"):
		return {"color": DOT_ROCK, "radius": 1.5, "layer": 2}
	if id_low.begins_with("rock") or raw_cat == "rocks":
		return {"color": DOT_ROCK, "radius": 2.3, "layer": 2}
	if id_low.begins_with("mushroom"):
		return {"color": DOT_MUSHROOM, "radius": 2.1, "layer": 3}
	if id_low.begins_with("flower") or id_low.begins_with("petal") or raw_cat == "flowers":
		return {"color": DOT_FLOWER, "radius": 2.0, "layer": 3}
	if (
		id_low.begins_with("bush")
		or id_low.begins_with("fern")
		or id_low.begins_with("plant")
		or id_low.begins_with("clover")
		or raw_cat == "bushes"
	):
		return {"color": DOT_BUSH, "radius": 2.2, "layer": 3}
	if id_low.begins_with("deadtree"):
		return {"color": DOT_DEAD, "radius": 2.6, "layer": 4}
	if id_low.begins_with("twistedtree") or raw_cat == "wild":
		return {"color": DOT_WILD, "radius": 2.9, "layer": 4}
	if id_low.begins_with("pine"):
		return {"color": DOT_PINE, "radius": 3.0, "layer": 4}
	if id_low.begins_with("commontree") or raw_cat == "trees":
		return {"color": DOT_TREE, "radius": 3.1, "layer": 4}

	return {"color": DOT_BUSH, "radius": 2.0, "layer": 2}


func _draw() -> void:
	var full_rect := Rect2(Vector2.ZERO, size)
	if _terrain_tex != null:
		draw_texture_rect(_terrain_tex, full_rect, false)
	else:
		draw_style_box(_fallback_bg_style, full_rect)

	# Bucket items into draw layers: paths -> grass -> rocks -> bushes/flowers -> trees
	var layers: Array[Array] = []
	for _i: int in range(5):
		layers.append([] as Array)
	for raw_item: Variant in _items:
		if not (raw_item is Dictionary):
			continue
		var entry: Dictionary = raw_item as Dictionary
		var pos_val: Variant = entry.get("pos", null)
		if not (pos_val is Vector3):
			continue
		var wp: Vector3 = pos_val as Vector3
		var style: Dictionary = _classify_item(entry)
		var layer_idx: int = clampi(int(style["layer"]), 0, 4)
		layers[layer_idx].append({
			"pt": _world_to_minimap(wp),
			"color": style["color"] as Color,
			"radius": float(style["radius"]),
		})

	for layer_idx: int in range(layers.size()):
		var bucket: Array = layers[layer_idx]
		for raw_dot: Variant in bucket:
			var dot: Dictionary = raw_dot as Dictionary
			var pt: Vector2 = dot["pt"] as Vector2
			var col: Color = dot["color"] as Color
			var r: float = float(dot["radius"])
			if layer_idx == 4:
				draw_circle(pt + Vector2(0.5, 0.8), r + 0.5, Color(0.06, 0.12, 0.07, 0.38))
			draw_circle(pt, r, col)

	# Camera view box & subtle amber crosshair
	var focus_pt: Vector2 = _world_to_minimap(_camera_focus)
	var span: float = maxf(world_half_extent * 2.0, 0.001)
	var box_w: float = clampf((_view_size / span) * size.x, 12.0, size.x * 0.75)
	var box_h: float = clampf((_view_size / span) * size.y, 12.0, size.y * 0.75)
	var box_x: float = clampf(focus_pt.x - box_w * 0.5, 3.0, maxf(size.x - box_w - 3.0, 3.0))
	var box_y: float = clampf(focus_pt.y - box_h * 0.5, 3.0, maxf(size.y - box_h - 3.0, 3.0))
	var view_rect := Rect2(box_x, box_y, box_w, box_h)

	draw_rect(view_rect, Color(1.0, 0.79, 0.28, 0.11), true)
	draw_rect(view_rect, Color(1.0, 0.80, 0.30, 0.86), false, 1.3)

	var cross_arm: float = 4.5
	var outline_col := Color(0.16, 0.11, 0.04, 0.80)
	var amber_col := Color(1.0, 0.88, 0.42, 0.96)
	draw_line(focus_pt + Vector2(-cross_arm, 0.0), focus_pt + Vector2(cross_arm, 0.0), outline_col, 2.6)
	draw_line(focus_pt + Vector2(0.0, -cross_arm), focus_pt + Vector2(0.0, cross_arm), outline_col, 2.6)
	draw_line(focus_pt + Vector2(-cross_arm, 0.0), focus_pt + Vector2(cross_arm, 0.0), amber_col, 1.3)
	draw_line(focus_pt + Vector2(0.0, -cross_arm), focus_pt + Vector2(0.0, cross_arm), amber_col, 1.3)

	# Crisp outer rim & subtle north diamond tick
	draw_style_box(_border_style, full_rect)
	var top_mid: Vector2 = Vector2(size.x * 0.5, 2.0)
	var north_tick := PackedVector2Array([
		top_mid + Vector2(0.0, -2.0),
		top_mid + Vector2(3.5, 3.0),
		top_mid + Vector2(0.0, 6.0),
		top_mid + Vector2(-3.5, 3.0),
	])
	draw_colored_polygon(north_tick, Color(1.0, 0.86, 0.44, 0.92))
