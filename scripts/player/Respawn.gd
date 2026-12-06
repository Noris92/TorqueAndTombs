class_name Respawn
extends Node
## Remembers safe ground, notices a stuck buggy and times a respawn. PlayerVehicle feeds it
## every physics frame and does the actual work: it hides and freezes the buggy on `started`
## and puts it back on `finished`.

signal started
signal finished

@export_group("Respawn")
## Seconds the buggy is gone when nothing else is asked for (lava passes its own).
@export var delay: float = 0.6
## Seconds of invulnerability after coming back.
@export var invulnerability_time: float = 2.0
## One-shot timer that runs the delay. Its Wait Time is set each time.
@export var delay_timer: Timer

@export_group("Safe ground")
## How often a position is stored, the slowest speed at which it counts, and how many are
## kept. Respawning uses the oldest, so the buggy doesn't come back right at the pit's edge.
@export var sample_interval: float = 0.25
@export var sample_min_speed: float = 2.0
@export var sample_count: int = 6

@export_group("Stuck reset")
## Throttle held (or wheels off the ground) without getting anywhere for this long resets the car.
@export var stuck_time: float = 3.0
@export var stuck_distance: float = 1.5
@export var stuck_delay: float = 0.3
@export var stuck_invulnerability_time: float = 2.5

## True from `started` until `finished`.
var active: bool = false
## Invulnerability to give when the running respawn finishes.
var pending_invulnerability: float = 0.0
## Seconds the buggy has been trying to move without getting anywhere.
var stuck_timer: float = 0.0
var safe_transforms: Array[Transform3D] = []

var _sample_timer: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO


## Begins a respawn. Negative arguments mean "use the exported default".
func start(wait: float = -1.0, invulnerability: float = -1.0) -> void:
	if active:
		return
	active = true
	pending_invulnerability = invulnerability_time if invulnerability < 0.0 else invulnerability
	started.emit()
	delay_timer.start(delay if wait < 0.0 else wait)


## Where to put the buggy back: the oldest stored position.
func get_safe_transform(fallback: Transform3D) -> Transform3D:
	return safe_transforms[0] if not safe_transforms.is_empty() else fallback


## Forgets everything and starts again from `here` (teleports, and once at the start).
func reset(here: Transform3D) -> void:
	safe_transforms.clear()
	safe_transforms.append(here)
	stuck_timer = 0.0
	_stuck_anchor = here.origin


## Stores `here` now and then while the buggy is driving on safe ground.
func record(delta: float, here: Transform3D, speed: float, on_safe_ground: bool) -> void:
	_sample_timer -= delta
	if _sample_timer > 0.0 or active:
		return
	_sample_timer = sample_interval
	if not on_safe_ground:
		return
	# A car wedged somewhere must not overwrite the good positions with the bad one.
	if not safe_transforms.is_empty() and speed < sample_min_speed:
		return
	safe_transforms.append(here)
	if safe_transforms.size() > sample_count:
		safe_transforms.pop_front()


## True on the frame the buggy has been `trying` to move for stuck_time without leaving
## stuck_distance. The vehicle then starts a respawn with the stuck values above.
func is_stuck(delta: float, trying: bool, position: Vector3) -> bool:
	if not trying or position.distance_to(_stuck_anchor) > stuck_distance:
		stuck_timer = 0.0
		_stuck_anchor = position
		return false
	stuck_timer += delta
	if stuck_timer < stuck_time:
		return false
	stuck_timer = 0.0
	return true


## Connected in the scene to the delay timer's timeout.
func _on_delay_timeout() -> void:
	active = false
	finished.emit()
