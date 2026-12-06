class_name AirControl
extends Node
## The chassis in the air: nose and roll control, self-righting, air time and landings. It also
## leans the chassis to the ground it drives on. Only `chassis` tilts; the vehicle's root just yaws.
## PlayerVehicle calls tilt() while airborne and settle() after every move, and applies gravity
## and air steering itself from the values below.

signal landed(air_time: float, clean: bool)

@export_group("Falling and steering")
## Multiplies the project's gravity. Raise it if the buggy feels floaty.
@export var gravity_multiplier: float = 1.8
## Share of the ground steering speed that still turns the buggy in the air.
@export var steer_ratio: float = 0.35

@export_group("Tilt")
## The part of the buggy that pitches and rolls.
@export var chassis: Node3D
@export var pitch_speed: float = 2.5
@export var roll_speed: float = 2.5
@export var max_tilt_degrees: float = 35.0
## How quickly the buggy rights itself in the air when you let go of the controls.
@export var upright_speed: float = 1.6
## How quickly the chassis leans to match the ground it is on.
@export var ground_align_speed: float = 10.0

@export_group("Landing")
## Shorter hops are not landings: no signal, no reward.
@export var min_air_time: float = 0.4
## Landing within this angle of the ground counts as clean.
@export var clean_angle_degrees: float = 15.0
## Boost refilled by a clean landing.
@export var clean_boost_reward: float = 15.0

var airborne: bool = false
## Seconds since the wheels left the ground.
var air_time: float = 0.0
var pitch: float = 0.0
var roll: float = 0.0
## Degrees between the chassis and the ground at the last landing.
var last_landing_angle: float = 0.0


## While airborne, before the body moves. Accelerate = nose down, brake = nose up; steering rolls.
func tilt(delta: float, throttle: float, steer: float) -> void:
	var max_tilt := deg_to_rad(max_tilt_degrees)
	pitch = clampf(pitch - throttle * pitch_speed * delta, -max_tilt, max_tilt)
	roll = clampf(roll + steer * roll_speed * delta, -max_tilt, max_tilt)
	# Self-righting whenever the player lets go.
	var upright_weight := clampf(upright_speed * delta, 0.0, 1.0)
	if absf(throttle) < 0.1:
		pitch = lerpf(pitch, 0.0, upright_weight)
	if absf(steer) < 0.1:
		roll = lerpf(roll, 0.0, upright_weight)


## After the body has moved: spots take-offs and landings and poses the chassis.
## `floor_normal` is in the vehicle's own space and only read while on the floor.
func settle(delta: float, on_floor: bool, floor_normal: Vector3) -> void:
	if on_floor:
		if airborne and air_time >= min_air_time:
			var chassis_up := Basis.from_euler(Vector3(pitch, 0.0, roll)).y
			last_landing_angle = rad_to_deg(chassis_up.angle_to(floor_normal))
			landed.emit(air_time, last_landing_angle <= clean_angle_degrees)
		air_time = 0.0
		var upright := Quaternion(Vector3.UP, floor_normal)
		var current := chassis.basis.get_rotation_quaternion()
		chassis.basis = Basis(current.slerp(upright, clampf(ground_align_speed * delta, 0.0, 1.0)))
	else:
		if not airborne:
			# Leaving a ramp keeps its angle, so the player has something to correct in the air.
			var euler := chassis.basis.get_euler()
			pitch = euler.x
			roll = euler.z
		air_time += delta
		chassis.basis = Basis.from_euler(Vector3(pitch, 0.0, roll))
	airborne = not on_floor
