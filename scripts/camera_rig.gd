extends Node3D
class_name CameraRig

## Clean native 3D orthographic diorama camera rig (no SubViewport, no pixel snapping).
## Supports smooth WASD/Arrows pan, Middle/Alt+LMB/Shift+RMB/RMB-drag (>6px) orbit,
## mouse-wheel ortho zoom, R reset, auto-orbit, and minimap pan_to().
## Keeps plain Right-Click free for erasing/contextual actions.

signal auto_orbit_changed(enabled: bool)

@export var camera: Camera3D
@export var initial_target: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var initial_yaw: float = 0.785
@export var initial_pitch: float = 0.615
@export var initial_size: float = 22.0

@export var min_size: float = 7.0
@export var max_size: float = 52.0
@export var zoom_step: float = 2.4
@export var camera_distance: float = 58.0

@export var pan_speed: float = 16.0
@export var max_pan_radius: float = 65.0
@export var min_pitch: float = 0.18
@export var max_pitch: float = 1.38
@export var orbit_sensitivity: float = 0.0055
@export var right_drag_threshold_px: float = 6.0
@export var smoothing: float = 12.0

var _target: Vector3 = Vector3.ZERO
var _desired_target: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _desired_yaw: float = 0.0
var _pitch: float = 0.0
var _desired_pitch: float = 0.0
var _ortho_size: float = 22.0
var _desired_size: float = 22.0

var _auto_orbit: bool = false
var _auto_time: float = 0.0

var _middle_drag: bool = false
var _alt_left_drag: bool = false
var _shift_right_drag: bool = false
var _right_down: bool = false
var _right_drag_accum: float = 0.0
var _right_orbiting: bool = false
var _right_release_grace: int = 0


func _ready() -> void:
	if camera == null:
		camera = get_node_or_null("Camera3D") as Camera3D
	_target = _clamp_target(initial_target)
	_desired_target = _target
	_yaw = initial_yaw
	_desired_yaw = initial_yaw
	_pitch = clampf(initial_pitch, min_pitch, max_pitch)
	_desired_pitch = _pitch
	_ortho_size = clampf(initial_size, min_size, max_size)
	_desired_size = _ortho_size

	if camera != null:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = _ortho_size
		camera.near = minf(camera.near, 0.5)
		camera.far = maxf(camera.far, 260.0)
	_apply_transform()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_middle_drag = false
		_alt_left_drag = false
		_shift_right_drag = false
		_right_down = false
		_right_drag_accum = 0.0
		_right_orbiting = false


func _process(delta: float) -> void:
	if _right_release_grace > 0:
		_right_release_grace -= 1

	_process_pan(delta)

	if _auto_orbit:
		_auto_time += delta
		_desired_yaw += delta * 0.14
		_desired_size = clampf(21.5 + sin(_auto_time * 0.24) * 4.5, min_size, max_size)
		_desired_pitch = clampf(initial_pitch + sin(_auto_time * 0.19 + 0.8) * 0.06, min_pitch, max_pitch)
		_desired_target = _clamp_target(Vector3(
			sin(_auto_time * 0.14) * 2.5,
			initial_target.y + sin(_auto_time * 0.22) * 0.35,
			cos(_auto_time * 0.11) * 2.0
		))

	var t: float = 1.0 - exp(-maxf(smoothing, 0.01) * delta)
	_target = _target.lerp(_desired_target, t)
	_yaw = lerpf(_yaw, _desired_yaw, t)
	_pitch = lerpf(_pitch, _desired_pitch, t)
	_ortho_size = lerpf(_ortho_size, _desired_size, t)
	_apply_transform()


func _process_pan(delta: float) -> void:
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if move.length_squared() > 0.001:
		if _auto_orbit:
			set_auto_orbit(false)
		move = move.normalized()
		var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
		var sc: float = clampf(_ortho_size / maxf(initial_size, 1.0), 0.35, 2.5)
		_desired_target = _clamp_target(_desired_target + (fwd * move.y + right * move.x) * pan_speed * sc * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_MIDDLE:
				_middle_drag = mb.pressed
			MOUSE_BUTTON_LEFT:
				if mb.pressed and mb.alt_pressed:
					_alt_left_drag = true
				elif not mb.pressed and _alt_left_drag:
					_alt_left_drag = false
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					_right_down = true
					_right_drag_accum = 0.0
					_right_orbiting = false
					if mb.shift_pressed:
						_shift_right_drag = true
				else:
					if _right_orbiting or _shift_right_drag:
						_right_release_grace = 2
					_right_down = false
					_right_drag_accum = 0.0
					_right_orbiting = false
					_shift_right_drag = false
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_desired_size = maxf(min_size, _desired_size - zoom_step)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_desired_size = minf(max_size, _desired_size + zoom_step)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _right_down and not _right_orbiting and not _shift_right_drag:
			_right_drag_accum += mm.relative.length()
			if _right_drag_accum >= right_drag_threshold_px:
				_right_orbiting = true
		if _middle_drag or _alt_left_drag or _shift_right_drag or _right_orbiting:
			if _auto_orbit:
				set_auto_orbit(false)
			_desired_yaw -= mm.relative.x * orbit_sensitivity
			_desired_pitch = clampf(_desired_pitch + mm.relative.y * orbit_sensitivity, min_pitch, max_pitch)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_R:
			reset_camera()


func _clamp_target(pos: Vector3) -> Vector3:
	if max_pan_radius <= 0.0:
		return pos
	return Vector3(
		clampf(pos.x, -max_pan_radius, max_pan_radius),
		pos.y,
		clampf(pos.z, -max_pan_radius, max_pan_radius)
	)


func _apply_transform() -> void:
	if camera == null:
		return
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _ortho_size
	var offset: Vector3 = Vector3(
		sin(_yaw) * cos(_pitch),
		sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * maxf(camera_distance, 1.0)
	camera.look_at_from_position(_target + offset, _target, Vector3.UP)


func is_orbiting() -> bool:
	return _middle_drag or _alt_left_drag or _shift_right_drag or _right_orbiting or _right_release_grace > 0


func set_auto_orbit(enabled: bool) -> void:
	if _auto_orbit == enabled:
		return
	_auto_orbit = enabled
	auto_orbit_changed.emit(_auto_orbit)


func is_auto_orbiting() -> bool:
	return _auto_orbit


func reset_camera() -> void:
	set_auto_orbit(false)
	_desired_target = _clamp_target(initial_target)
	_desired_yaw = initial_yaw
	_desired_pitch = clampf(initial_pitch, min_pitch, max_pitch)
	_desired_size = clampf(initial_size, min_size, max_size)


func pan_to(world_pos: Vector3) -> void:
	if _auto_orbit:
		set_auto_orbit(false)
	_desired_target = _clamp_target(world_pos)


func get_target() -> Vector3:
	return _target


func get_ortho_size() -> float:
	return _ortho_size


func get_ray(mouse_pos: Vector2) -> Dictionary:
	if camera == null:
		return {"origin": Vector3.ZERO, "dir": Vector3.DOWN}
	return {
		"origin": camera.project_ray_origin(mouse_pos),
		"dir": camera.project_ray_normal(mouse_pos),
	}
