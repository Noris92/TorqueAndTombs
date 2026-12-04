class_name ShowcaseView
extends SubViewportContainer
## Mouse control of the main menu's 3D backdrop: drag to spin the car, wheel to zoom.
## Left alone, the car goes back to turning slowly by itself.

@export var car: Node3D
@export var camera: Camera3D

@export_group("Spin")
## Radians of yaw per pixel dragged.
@export var drag_sensitivity: float = 0.01
@export var auto_spin_speed: float = 0.35
## Seconds without input before the car starts turning by itself again.
@export var auto_spin_delay: float = 3.0
## How quickly a flung car slows down, and how quickly auto spin eases back in.
@export var spin_damping: float = 3.0
@export var max_spin_speed: float = 12.0

@export_group("Zoom")
## Point on the car the camera closes in on, relative to the car.
@export var focus_offset: Vector3 = Vector3(0.0, 0.9, 0.0)
## Camera distance as a share of the distance set in the scene.
@export var min_zoom: float = 0.72
@export var max_zoom: float = 1.35
@export var zoom_step: float = 0.08
@export var zoom_smoothing: float = 10.0

var zoom_target: float = 1.0

var _zoom: float = 1.0
var _dragging: bool = false
## Yaw dragged since the last frame, radians.
var _dragged: float = 0.0
var _spin_speed: float = 0.0
var _idle_time: float = 0.0
var _focus: Vector3
var _home_offset: Vector3


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	if car == null or camera == null:
		push_error("ShowcaseView: assign car and camera.")
		set_process(false)
		return
	_focus = car.global_position + focus_offset
	_home_offset = camera.global_position - _focus
	_idle_time = auto_spin_delay
	_spin_speed = auto_spin_speed


## Holds off auto spin, so the player can look at what they just changed.
func notify_activity() -> void:
	_idle_time = 0.0


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = button.pressed
				if _dragging:
					_dragged = 0.0
					_spin_speed = 0.0
				notify_activity()
				accept_event()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					var notches := button.factor if button.factor > 0.0 else 1.0
					var direction := -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
					zoom_target = clampf(zoom_target + direction * zoom_step * notches, min_zoom, max_zoom)
				accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging and car != null:
		if not motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			# The release went elsewhere (window lost focus mid-drag).
			_dragging = false
			return
		var yaw := motion.relative.x * drag_sensitivity
		car.rotate_y(yaw)
		_dragged += yaw
		accept_event()


func _process(delta: float) -> void:
	if _dragging:
		# Follow the hand, so letting go while still moving flings the car.
		var hand_speed := clampf(_dragged / maxf(delta, 0.001), -max_spin_speed, max_spin_speed)
		_spin_speed = lerpf(_spin_speed, hand_speed, minf(20.0 * delta, 1.0))
		_dragged = 0.0
		_idle_time = 0.0
	else:
		_idle_time += delta
		var wanted := auto_spin_speed if _idle_time >= auto_spin_delay else 0.0
		_spin_speed = lerpf(_spin_speed, wanted, 1.0 - exp(-spin_damping * delta))
		car.rotate_y(_spin_speed * delta)

	_zoom = lerpf(_zoom, zoom_target, 1.0 - exp(-zoom_smoothing * delta))
	# Sliding along the line to the focus point, without turning, keeps the car where it is on screen.
	camera.global_position = _focus + _home_offset * _zoom
