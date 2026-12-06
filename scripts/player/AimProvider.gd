class_name AimProvider
extends RefCounted
## Works out where the player is aiming by hand: the right stick when it is pushed, otherwise the
## mouse (unless a gamepad was used last). An empty result means "fire straight ahead".

const STICK_POINT_DISTANCE: float = 12.0
const MOUSE_DEAD_RADIUS: float = 1.5


## Returns {"point": ground aim point, "direction": flat unit direction} or {}.
static func manual(viewer: Node3D, origin: Vector3, ground_y: float, stick_deadzone: float) -> Dictionary:
	# Screen up is -Z, because the camera looks north.
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > stick_deadzone:
		var stick_direction := Vector3(stick.x, 0.0, stick.y).normalized()
		return {"point": Vector3(origin.x, ground_y + 0.05, origin.z) + stick_direction * STICK_POINT_DISTANCE, "direction": stick_direction}
	if GameManager.using_gamepad:
		return {}
	var camera := viewer.get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var mouse := viewer.get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, ground_y).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return {}
	var point: Vector3 = hit
	var flat := Vector3(point.x - origin.x, 0.0, point.z - origin.z)
	if flat.length() < MOUSE_DEAD_RADIUS:
		return {}
	return {"point": point + Vector3.UP * 0.05, "direction": flat.normalized()}
