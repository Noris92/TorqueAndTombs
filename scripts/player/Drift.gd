class_name Drift
extends Node
## Drift state, charge and tuning. PlayerVehicle calls tick() every physics frame on the ground,
## moves the buggy itself (reading the handling values below) and ends the drift with finish().
## Holding a drift charges it: releasing at level 1 or 2 pays a burst of speed.

enum Tick { NONE, RELEASED, CANCELLED }

signal active_changed(active: bool)
## 0 = building, 1 = small burst ready, 2 = large burst ready.
signal charge_level_changed(level: int)
signal ended(duration: float, boosted: bool)

@export_group("Starting and losing a drift")
@export var min_speed: float = 8.0
@export_range(0.0, 1.0) var steer_threshold: float = 0.35
## A running drift is lost below this fraction of min_speed.
@export_range(0.0, 1.0) var collapse_ratio: float = 0.7
## Hitting a wall faster than this loses the drift.
@export var wall_cancel_speed: float = 4.0

@export_group("Handling while drifting")
@export var steer_multiplier: float = 1.15
## Turn strength with the stick centred, and how much steering adds or removes.
@export var neutral_turn: float = 0.9
@export var turn_range: float = 0.45
## The nose can't get further than this from the direction of travel, so a drift can't spin out.
@export var max_angle_degrees: float = 45.0
## Speed scrubbed per second while drifting.
@export var speed_loss: float = 2.0
## Seconds for full grip to come back after a drift.
@export var grip_recovery_time: float = 0.25

@export_group("Charge and burst")
@export var small_charge_time: float = 0.6
@export var large_charge_time: float = 1.4
@export var small_burst: float = 4.0
@export var large_burst: float = 8.0
## Multiplies how fast the charge builds.
@export var charge_rate: float = 1.0
## Seconds the buggy may stay above top speed after a burst, before it bleeds off.
@export var burst_overspeed_grace: float = 0.6

@export_group("Feedback")
## Tyre spark colour per charge level. The HUD's drift label uses the same colours.
@export var level_colors: Array[Color] = [Color(1.0, 0.95, 0.8), Color(0.3, 0.75, 1.0), Color(1.0, 0.45, 0.1)]
## Shared by both spark emitters and recoloured when the level changes. Needs Local to Scene.
@export var spark_material: ParticleProcessMaterial

var active: bool = false
## Seconds spent in the current drift.
var duration: float = 0.0
var charge: float = 0.0
## +1 drifting left, -1 drifting right. Locked when the drift starts.
var direction: float = 0.0
var level: int = 0


## Advances the drift by one physics frame. Starts one when the button is held while turning at
## speed. RELEASED or CANCELLED means the vehicle should end it (with or without the burst).
func tick(delta: float, held: bool, steer: float, forward_speed: float, planar_speed: float) -> Tick:
	if not active:
		if held and forward_speed >= min_speed and absf(steer) >= steer_threshold:
			active = true
			duration = 0.0
			charge = 0.0
			direction = signf(steer)
			active_changed.emit(true)
			_set_level(0, true)
		return Tick.NONE
	if planar_speed < min_speed * collapse_ratio or forward_speed <= 0.0:
		return Tick.CANCELLED
	if not held:
		return Tick.RELEASED
	duration += delta
	charge += delta * charge_rate
	# The epsilon keeps the thresholds on the same frame at any tick rate.
	if charge >= large_charge_time - 0.0001:
		_set_level(2)
	elif charge >= small_charge_time - 0.0001:
		_set_level(1)
	return Tick.NONE


## Speed the current charge would pay out if the drift were released now.
func get_burst() -> float:
	if not active:
		return 0.0
	return [0.0, small_burst, large_burst][level]


## Ends the drift. `boosted` says whether the vehicle paid out the burst.
func finish(boosted: bool) -> void:
	if not active:
		return
	var seconds := duration
	active = false
	duration = 0.0
	charge = 0.0
	direction = 0.0
	active_changed.emit(false)
	_set_level(0, true)
	ended.emit(seconds, boosted)


## How hard the car turns while drifting, as a share of its normal turn rate. Steering into the
## slide tightens it, counter-steering widens it, and it never flips to the other side.
func turn_factor(steer: float) -> float:
	return direction * (neutral_turn + turn_range * clampf(steer * direction, -1.0, 1.0))


func _set_level(value: int, announce: bool = false) -> void:
	if value == level and not announce:
		return
	level = value
	if spark_material != null:
		spark_material.color = level_colors[mini(level, level_colors.size() - 1)]
	charge_level_changed.emit(level)
