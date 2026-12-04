class_name PlayerVehicle
extends CharacterBody3D
## Arcade buggy controller for Torque & Tombs.
## Acceleration/braking, drifting with an exit boost, nitro, ramming, safe-ground respawns
## and mid-air self-righting with pitch/roll control.
## The model must face -Z. Only the root yaws; VisualRoot tilts for ramps and air control.

signal boost_changed(current: float, maximum: float)
signal drift_started
signal drift_ended(duration: float, boosted: bool)
## 0 = building, 1 = small burst ready, 2 = large burst ready.
signal drift_charge_changed(level: int)
signal landed(clean: bool)
signal respawned

@export_group("Handling")
## Yaw speed (radians/second) at full steering input, up to half of top speed.
@export var steer_speed: float = 2.443
## Steering fades in from 0 up to this speed so the buggy can't spin on the spot.
@export var full_steer_speed: float = 4.0
## Fraction of steering lost at top speed (turn rate eases down from half of top speed).
@export_range(0.0, 1.0) var high_speed_steer_reduction: float = 0.357
## How fast the steering input winds on and off, per second. Gives turn-in some weight.
@export var steer_response: float = 8.0
@export var steer_return_response: float = 12.0
## Most the yaw speed can change per second (radians/second²): rotational inertia.
@export var yaw_acceleration: float = 20.0
@export var brake_force: float = 40.0
@export_range(0.1, 1.0) var reverse_speed_ratio: float = 0.4
## Acceleration multiplier at standstill and at top speed (used when there is no curve).
@export var low_speed_acceleration: float = 1.25
@export var high_speed_acceleration: float = 0.55
## Optional. X = current speed / top speed (0..1), Y = acceleration multiplier.
@export var acceleration_curve: Curve

@export_group("Cornering")
## The tyres can cancel at most grip * this of sideways speed per second; ask more and you run wide.
@export var cornering_limit_per_grip: float = 2.4
## Share of the speed scrubbed off by gripping that carries on forward (0 = lose it all).
@export_range(0.0, 1.0) var corner_speed_retention: float = 0.7
## Beyond this slip angle sideways speed is simply lost (so shoves don't turn into forward speed).
@export var retention_max_slip_degrees: float = 35.0

@export_group("Drift")
@export var min_drift_speed: float = 8.0
@export_range(0.0, 1.0) var drift_steer_threshold: float = 0.35
@export var drift_steer_multiplier: float = 1.15
## Turn strength while drifting with the stick centred, and how much steering adds or removes.
@export var drift_neutral_turn: float = 0.9
@export var drift_turn_range: float = 0.45
## The nose can't get further than this from the direction of travel, so a drift can't spin out.
@export var max_drift_angle_degrees: float = 45.0
## Speed scrubbed per second while drifting.
@export var drift_speed_loss: float = 2.0
## Seconds for full grip to come back after a drift.
@export var grip_recovery_time: float = 0.25
@export var drift_small_charge_time: float = 0.6
@export var drift_large_charge_time: float = 1.4
@export var drift_small_burst: float = 4.0
@export var drift_large_burst: float = 8.0
## Hitting a wall faster than this loses the drift.
@export var drift_wall_cancel_speed: float = 4.0
## A running drift is lost below this fraction of min_drift_speed.
@export_range(0.0, 1.0) var drift_collapse_ratio: float = 0.7
## Multiplies how fast the drift charge builds.
@export var drift_charge_rate: float = 1.0

@export_group("Boost")
@export var boost_speed_multiplier: float = 1.4
@export var boost_acceleration_bonus: float = 30.0
@export var boost_drain_per_second: float = 35.0
@export var boost_regen_per_second: float = 8.0
@export var boost_regen_delay: float = 1.5
## An empty tank can't be re-engaged until it holds this much.
@export var boost_restart_level: float = 10.0

@export_group("Air")
@export var gravity_multiplier: float = 1.8
@export var air_pitch_speed: float = 2.5
@export var air_roll_speed: float = 2.5
@export var air_steer_ratio: float = 0.35
@export var max_air_tilt_degrees: float = 35.0
## How quickly the buggy rights itself in the air when you let go of the controls.
@export var upright_speed: float = 1.6
@export var ground_align_speed: float = 10.0
## Landing within this angle of the ground counts as clean and refills some boost.
@export var clean_landing_angle_degrees: float = 15.0
@export var clean_landing_boost_reward: float = 15.0
@export var min_air_time_for_landing: float = 0.4

@export_group("Ramming")
@export var ram_min_speed: float = 10.0
@export var ram_damage_per_speed: float = 2.0
@export var ram_cooldown: float = 0.4
@export var ram_knockback: float = 0.6
@export var rigid_body_push: float = 0.8

@export_group("Damage & Respawn")
@export var invulnerability_time: float = 0.4
@export var respawn_invulnerability_time: float = 2.0
## Throttle held (or wheels off the ground) without getting anywhere for this long resets the car.
@export var stuck_reset_time: float = 3.0
@export var stuck_distance: float = 1.5
@export var stuck_invulnerability_time: float = 2.5
@export var death_effect: PackedScene
@export var hit_camera_shake: float = 0.35
@export var ram_camera_shake: float = 0.2
@export var boost_pad_camera_shake: float = 0.15
@export var wreck_camera_shake: float = 0.8

@export_group("Wheels")
@export var max_wheel_steer_degrees: float = 28.0
## How quickly the front wheels follow the steering input.
@export var wheel_steer_response: float = 12.0

@export_group("Surfaces")
## Used on floors without "surface" metadata.
@export var default_surface: SurfaceProfile

@export_group("Advanced")
## Seconds the buggy may stay above top speed before it starts bleeding off, per cause.
@export var drift_burst_overspeed_grace: float = 0.6
@export var boost_overspeed_grace: float = 0.25
@export var boost_pad_overspeed_grace: float = 1.0
## Share of the boost acceleration that still pushes while airborne.
@export var air_boost_ratio: float = 0.5
## Safe-ground tracking: how often a position is stored, the minimum speed for it to count,
## and how many are kept. Respawning uses the oldest.
@export var safe_sample_interval: float = 0.25
@export var safe_sample_min_speed: float = 2.0
@export var safe_sample_count: int = 6
@export var default_respawn_delay: float = 0.6
@export var stuck_respawn_delay: float = 0.3
## Engine sound pitch standing still and at 150% of top speed.
@export var engine_idle_pitch: float = 0.8
@export var engine_max_pitch: float = 1.9

@export_group("Nodes")
## The truck's body and wheels.
@export var model: VehicleModel
@export var main_gun: WeaponMount
@export var rocket_launcher: WeaponMount
@export var roof_turret: TurretController
## Defaults to the child named "VisualRoot".
@export var visual_root: Node3D
## Parent of named attach points for shop visuals. Defaults to "VisualRoot/Mounts".
@export var mounts_root: Node3D
@export var drift_particles: Array[GPUParticles3D] = []
## Tyre sparks, coloured by the drift charge level.
@export var spark_particles: Array[GPUParticles3D] = []
@export var spark_colors: Array[Color] = [Color(1.0, 0.95, 0.8), Color(0.3, 0.75, 1.0), Color(1.0, 0.45, 0.1)]
@export var boost_particles: GPUParticles3D
@export var engine_audio: AudioStreamPlayer3D

var boost_meter: float:
	get:
		return _tank.level
	set(value):
		_tank.level = value
var is_drifting: bool:
	get:
		return _drift.active
var is_boosting: bool = false
var controls_locked: bool = false
var is_wrecked: bool = false

var _tank := BoostTank.new()
var _drift := DriftModule.new()
var _spark_materials: Array[ParticleProcessMaterial] = []
var _spark_level: int = 0
var _steer_input: float = 0.0
var _yaw_rate: float = 0.0
var _grip_blend: float = 1.0
var _surface: SurfaceProfile
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _respawn_invulnerability: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _throttle: float = 0.0
var _steer: float = 0.0
var _drift_held: bool = false
var _boost_held: bool = false
var _air_time: float = 0.0
var _was_on_floor: bool = true
var _air_pitch: float = 0.0
var _air_roll: float = 0.0
var _overspeed_grace: float = 0.0
var _invulnerable_timer: float = 0.0
var _slow_factor: float = 1.0
var _slow_timer: float = 0.0
var _pre_slide_velocity: Vector3 = Vector3.ZERO
var _ram_timestamps: Dictionary = {}
var _safe_transforms: Array[Transform3D] = []
var _safe_sample_timer: float = 0.0
var _respawning: bool = false
var _wheel_spin: float = 0.0
var _wheel_steer: float = 0.0


func _ready() -> void:
	add_to_group("player")
	if default_surface == null:
		default_surface = SurfaceProfile.new()
	_surface = default_surface
	if visual_root == null:
		visual_root = get_node_or_null("VisualRoot") as Node3D
	if mounts_root == null and visual_root != null:
		mounts_root = visual_root.get_node_or_null("Mounts") as Node3D
	_configure_modules()
	boost_meter = PlayerData.boost_capacity
	_setup_sparks()
	PlayerData.player_died.connect(_on_player_died)
	PlayerData.stats_changed.connect(_on_stats_changed)
	refresh_attachments()
	_safe_transforms.append(global_transform)
	if engine_audio != null and engine_audio.stream != null and not engine_audio.playing:
		engine_audio.play()
	boost_changed.emit(boost_meter, PlayerData.boost_capacity)


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	_read_input(delta)
	_update_boost(delta)

	if is_on_floor():
		_apply_ground_movement(delta)
		_match_floor_slope()
	else:
		if is_drifting:
			_end_drift(false)
		_yaw_rate = 0.0
		_apply_air_movement(delta)

	_pre_slide_velocity = velocity
	move_and_slide()
	_handle_collisions()
	_handle_landing(delta)
	_update_visual_orientation(delta)
	_update_safe_position(delta)
	_update_stuck(delta)
	_update_effects()
	_update_wheels(delta)


# --------------------------------------------------------------------------
# Input & timers
# --------------------------------------------------------------------------

func _read_input(delta: float) -> void:
	if controls_locked or is_wrecked:
		_throttle = 0.0
		_steer = 0.0
		_drift_held = false
		_boost_held = false
		_steer_input = 0.0
		return
	_throttle = Input.get_axis("brake", "accelerate")
	var wanted := Input.get_axis("steer_right", "steer_left")
	var winding_on := absf(wanted) > absf(_steer_input) and wanted * _steer_input >= 0.0
	_steer_input = move_toward(_steer_input, wanted, (steer_response if winding_on else steer_return_response) * delta)
	_steer = _steer_input
	_drift_held = Input.is_action_pressed("drift")
	_boost_held = Input.is_action_pressed("boost")


func _tick_timers(delta: float) -> void:
	_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)
	_overspeed_grace = maxf(_overspeed_grace - delta, 0.0)
	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_factor = 1.0


# --------------------------------------------------------------------------
# Ground movement
# --------------------------------------------------------------------------

func _apply_ground_movement(delta: float) -> void:
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	var forward_speed := planar.dot(_flat_forward())
	_surface = _read_surface()
	_grip_blend = minf(_grip_blend + delta / maxf(grip_recovery_time, 0.01), 1.0)

	_update_drift(delta, forward_speed, planar.length())
	# Releasing a drift adds its burst to the velocity, so read it again.
	planar = Vector3(velocity.x, 0.0, velocity.z)
	forward_speed = planar.dot(_flat_forward())

	# Rotate the body first so the velocity lags behind the heading: that lag is the slip.
	var top_speed: float = maxf(PlayerData.top_speed, 0.01)
	var speed_ratio := clampf(absf(forward_speed) / top_speed, 0.0, 1.0)
	_update_yaw(delta, forward_speed, planar.length(), speed_ratio)

	var forward := _flat_forward()
	var max_speed: float = PlayerData.top_speed * _slow_factor * _surface.top_speed_multiplier
	var accel: float = PlayerData.acceleration
	if acceleration_curve != null:
		accel *= acceleration_curve.sample(speed_ratio)
	else:
		accel *= lerpf(low_speed_acceleration, high_speed_acceleration, speed_ratio)
	if is_boosting:
		max_speed *= boost_speed_multiplier
		accel += boost_acceleration_bonus

	if is_drifting:
		_apply_drift_motion(delta, planar, forward, max_speed, accel)
		return

	var right := _flat_right()
	forward_speed = planar.dot(forward)
	var lateral_speed := planar.dot(right)
	var gripped := _apply_grip(delta, forward_speed, lateral_speed, maxf(max_speed, absf(forward_speed)))
	forward_speed = gripped.x
	lateral_speed = gripped.y

	var target_speed := 0.0
	var rate: float = PlayerData.friction
	if _throttle > 0.0:
		if forward_speed < -0.5:
			rate = brake_force
		else:
			target_speed = max_speed * _throttle
			rate = accel * _throttle
	elif _throttle < 0.0:
		if forward_speed > 0.5:
			rate = brake_force
		else:
			target_speed = -max_speed * reverse_speed_ratio
			rate = accel * absf(_throttle)
	elif is_boosting:
		target_speed = max_speed
		rate = boost_acceleration_bonus

	if forward_speed > max_speed and _throttle >= 0.0:
		# Above top speed (boost, pad, drift burst): bleed off gently once the grace time ends.
		if _overspeed_grace <= 0.0:
			forward_speed = move_toward(forward_speed, max_speed, PlayerData.friction * delta)
	else:
		forward_speed = move_toward(forward_speed, target_speed, rate * delta)

	var new_planar := forward * forward_speed + right * lateral_speed
	velocity.x = new_planar.x
	velocity.z = new_planar.z


func _update_yaw(delta: float, forward_speed: float, planar_speed: float, speed_ratio: float) -> void:
	# A drifting car is moving fast even though little of that speed is along its nose.
	var rolling_speed := planar_speed if is_drifting else absf(forward_speed)
	var turn_rate := steer_speed * clampf(rolling_speed / full_steer_speed, 0.0, 1.0)
	turn_rate *= 1.0 - high_speed_steer_reduction * clampf(speed_ratio * 2.0 - 1.0, 0.0, 1.0)
	var wanted: float
	if is_drifting:
		wanted = _drift.turn_factor(_steer, drift_neutral_turn, drift_turn_range) * turn_rate * drift_steer_multiplier
	else:
		var reverse_sign := -1.0 if forward_speed < -0.5 else 1.0
		wanted = _steer * turn_rate * reverse_sign
	_yaw_rate = move_toward(_yaw_rate, wanted, yaw_acceleration * delta)
	rotate_y(_yaw_rate * delta)


## Cancels sideways speed at a rate set by grip, but never faster than the tyres can manage.
## Returns Vector2(forward speed, sideways speed).
func _apply_grip(delta: float, forward_speed: float, lateral_speed: float, speed_cap: float) -> Vector2:
	var grip: float = PlayerData.grip * _surface.grip_multiplier * _current_grip_share()
	var wanted := lateral_speed * (1.0 - exp(-grip * delta))
	var limit := grip * cornering_limit_per_grip * delta
	var removed := clampf(wanted, -limit, limit)
	var new_lateral := lateral_speed - removed
	var slip := atan2(absf(lateral_speed), absf(forward_speed))
	# While grip is coming back after a drift the slide angle is large on purpose, so it counts too.
	var cornering := _grip_blend < 1.0 or slip <= deg_to_rad(retention_max_slip_degrees)
	if absf(forward_speed) > 1.0 and cornering:
		var before := sqrt(forward_speed * forward_speed + lateral_speed * lateral_speed)
		var scrubbed := sqrt(forward_speed * forward_speed + new_lateral * new_lateral)
		var kept := minf(lerpf(scrubbed, before, corner_speed_retention), maxf(speed_cap, scrubbed))
		var along := sqrt(maxf(kept * kept - new_lateral * new_lateral, 0.0))
		forward_speed = signf(forward_speed) * minf(along, speed_cap)
	return Vector2(forward_speed, new_lateral)


## 1 = full grip. Right after a drift it climbs back from the drifting grip, so there is no snap.
func _current_grip_share() -> float:
	return lerpf(1.0 - PlayerData.drift_factor, 1.0, _grip_blend)


func _read_surface() -> SurfaceProfile:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_normal().y < 0.5:
			continue
		var collider := collision.get_collider() as Object
		if collider == null or not collider.has_meta("surface"):
			return default_surface
		var value: Variant = collider.get_meta("surface")
		if value is SurfaceProfile:
			return value
		var preset := SurfaceProfile.from_preset(String(value))
		return preset if preset != null else default_surface
	return _surface


## Keeps the velocity parallel to the ground so ramps actually launch the buggy off their lip
## (CharacterBody3D otherwise climbs slopes with a flat velocity and just rolls off the edge).
func _match_floor_slope() -> void:
	var normal := get_floor_normal()
	if normal.y > 0.05:
		velocity.y = -(normal.x * velocity.x + normal.z * velocity.z) / normal.y


## While drifting the buggy keeps its momentum: the direction of travel swings toward the nose
## at a rate set by grip * (1 - drift_factor), so the body holds a slide angle instead of gripping.
func _apply_drift_motion(delta: float, planar: Vector3, forward: Vector3, max_speed: float, accel: float) -> void:
	var speed := planar.length()
	var direction := planar / speed if speed > 0.01 else forward
	var align_rate: float = PlayerData.grip * _surface.grip_multiplier * (1.0 - PlayerData.drift_factor)
	direction = direction.slerp(forward, 1.0 - exp(-align_rate * delta)).normalized()
	var slip := forward.signed_angle_to(direction, Vector3.UP)
	var max_slip := deg_to_rad(max_drift_angle_degrees)
	if absf(slip) > max_slip:
		direction = forward.rotated(Vector3.UP, signf(slip) * max_slip)
	if _throttle > 0.0 and speed < max_speed:
		speed = minf(speed + accel * _throttle * delta, max_speed)
	elif _throttle < 0.0:
		speed = move_toward(speed, 0.0, brake_force * delta)
	elif speed > max_speed and _overspeed_grace <= 0.0:
		speed = move_toward(speed, max_speed, PlayerData.friction * delta)
	speed = move_toward(speed, 0.0, drift_speed_loss * delta)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed


func _update_drift(delta: float, forward_speed: float, planar_speed: float) -> void:
	match _drift.update(delta, _drift_held, _steer, forward_speed, planar_speed):
		DriftModule.Result.STARTED:
			drift_started.emit()
			drift_charge_changed.emit(0)
			_spark_level = 0
		DriftModule.Result.RELEASED:
			_end_drift(true)
		DriftModule.Result.CANCELLED:
			_end_drift(false)
		DriftModule.Result.NONE:
			if is_drifting and _drift.get_level() != _spark_level:
				_spark_level = _drift.get_level()
				drift_charge_changed.emit(_spark_level)


## 0 = not drifting or still building, 1 = small burst ready, 2 = large burst ready.
func get_drift_level() -> int:
	return _drift.get_level()


func _end_drift(award_boost: bool) -> void:
	if not is_drifting:
		return
	var duration := _drift.duration
	var burst := _drift.finish(award_boost)
	_grip_blend = 0.0
	_spark_level = 0
	if burst > 0.0:
		# The burst is pure extra speed, kicked partway from the slide toward the nose.
		var planar := Vector3(velocity.x, 0.0, velocity.z)
		var exit_direction := planar.normalized().slerp(_flat_forward(), 0.5).normalized()
		var exit_velocity := exit_direction * (planar.length() + burst)
		velocity.x = exit_velocity.x
		velocity.z = exit_velocity.z
		_overspeed_grace = maxf(_overspeed_grace, drift_burst_overspeed_grace)
	drift_charge_changed.emit(0)
	drift_ended.emit(duration, burst > 0.0)
	if not is_wrecked:
		ComboTracker.register_drift(duration)


# --------------------------------------------------------------------------
# Air movement & landing
# --------------------------------------------------------------------------

func _apply_air_movement(delta: float) -> void:
	velocity.y -= _gravity * gravity_multiplier * delta
	var max_tilt := deg_to_rad(max_air_tilt_degrees)
	# Accelerate = nose down, brake = nose up; steering rolls the chassis.
	_air_pitch = clampf(_air_pitch - _throttle * air_pitch_speed * delta, -max_tilt, max_tilt)
	_air_roll = clampf(_air_roll + _steer * air_roll_speed * delta, -max_tilt, max_tilt)
	# Self-righting whenever the player lets go.
	var upright_weight := clampf(upright_speed * delta, 0.0, 1.0)
	if absf(_throttle) < 0.1:
		_air_pitch = lerpf(_air_pitch, 0.0, upright_weight)
	if absf(_steer) < 0.1:
		_air_roll = lerpf(_air_roll, 0.0, upright_weight)
	rotate_y(_steer * steer_speed * air_steer_ratio * delta)
	if is_boosting:
		velocity += _flat_forward() * boost_acceleration_bonus * air_boost_ratio * delta


func _handle_landing(delta: float) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		if not _was_on_floor and _air_time >= min_air_time_for_landing:
			var visual_up := Basis.from_euler(Vector3(_air_pitch, 0.0, _air_roll)).y
			var local_normal := (global_transform.basis.inverse() * get_floor_normal()).normalized()
			var clean := rad_to_deg(visual_up.angle_to(local_normal)) <= clean_landing_angle_degrees
			if clean:
				add_boost(clean_landing_boost_reward)
			landed.emit(clean)
			if not is_wrecked:
				ComboTracker.register_air(_air_time, clean)
		_air_time = 0.0
	else:
		if _was_on_floor:
			_capture_takeoff_tilt()
		_air_time += delta
	_was_on_floor = on_floor


func _capture_takeoff_tilt() -> void:
	# Leaving a ramp keeps its angle, so the player has something to correct in the air.
	if visual_root == null:
		_air_pitch = 0.0
		_air_roll = 0.0
		return
	var euler := visual_root.basis.get_euler()
	_air_pitch = euler.x
	_air_roll = euler.z


func _update_visual_orientation(delta: float) -> void:
	if visual_root == null:
		return
	if is_on_floor():
		var local_normal := (global_transform.basis.inverse() * get_floor_normal()).normalized()
		var target := Quaternion(Vector3.UP, local_normal)
		var current := visual_root.basis.get_rotation_quaternion()
		visual_root.basis = Basis(current.slerp(target, clampf(ground_align_speed * delta, 0.0, 1.0)))
	else:
		visual_root.basis = Basis.from_euler(Vector3(_air_pitch, 0.0, _air_roll))


# --------------------------------------------------------------------------
# Boost
# --------------------------------------------------------------------------

func _update_boost(delta: float) -> void:
	var capacity: float = PlayerData.boost_capacity
	var previous := boost_meter
	is_boosting = _tank.update(delta, _boost_held, capacity)
	if is_boosting:
		_overspeed_grace = maxf(_overspeed_grace, boost_overspeed_grace)
	if not is_equal_approx(previous, boost_meter):
		boost_changed.emit(boost_meter, capacity)


func add_boost(amount: float) -> void:
	_tank.add(amount, PlayerData.boost_capacity)
	boost_changed.emit(boost_meter, PlayerData.boost_capacity)


# --------------------------------------------------------------------------
# Collisions / ramming
# --------------------------------------------------------------------------

func _handle_collisions() -> void:
	var now := Time.get_ticks_msec()
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider() as Node
		if collider == null:
			continue
		var normal := collision.get_normal()
		var impact_speed := maxf(-_pre_slide_velocity.dot(normal), 0.0)
		if is_drifting and absf(normal.y) < 0.5 and impact_speed > drift_wall_cancel_speed \
				and (collider is StaticBody3D or collider is AnimatableBody3D) and not collider.is_in_group("enemies"):
			_end_drift(false)
		if collider is RigidBody3D:
			(collider as RigidBody3D).apply_central_impulse(-normal * impact_speed * rigid_body_push)
		if impact_speed < ram_min_speed or not collider.has_method("take_damage"):
			continue
		if not (collider.is_in_group("enemies") or collider.is_in_group("breakable")):
			continue
		var id := collider.get_instance_id()
		if now - int(_ram_timestamps.get(id, -100000)) < int(ram_cooldown * 1000.0):
			continue
		_ram_timestamps[id] = now
		collider.take_damage(impact_speed * ram_damage_per_speed, self)
		if collider.has_method("apply_knockback"):
			collider.apply_knockback(-normal * impact_speed * ram_knockback)
		_shake_camera(ram_camera_shake)


# --------------------------------------------------------------------------
# Public API used by hazards, enemies and pickups
# --------------------------------------------------------------------------

func take_damage(amount: float, _source: Node = null, ignore_invulnerability: bool = false) -> void:
	if is_wrecked:
		return
	if _invulnerable_timer > 0.0 and not ignore_invulnerability:
		return
	_invulnerable_timer = invulnerability_time
	PlayerData.take_damage(amount)
	_shake_camera(hit_camera_shake)


func apply_slow(factor: float, duration: float) -> void:
	factor = clampf(factor, 0.05, 1.0)
	_slow_factor = minf(_slow_factor, factor)
	_slow_timer = maxf(_slow_timer, duration)
	velocity.x *= factor
	velocity.z *= factor


func add_impulse(impulse: Vector3, overspeed_grace: float = 0.5) -> void:
	velocity += impulse
	_overspeed_grace = maxf(_overspeed_grace, overspeed_grace)


## Called by BoostPad: guarantees at least `target_speed` along `direction`.
func apply_boost_pad(direction: Vector3, target_speed: float, vertical_speed: float = 0.0) -> void:
	var flat_direction := Vector3(direction.x, 0.0, direction.z).normalized()
	if flat_direction == Vector3.ZERO:
		return
	var along := velocity.dot(flat_direction)
	if along < target_speed:
		velocity += flat_direction * (target_speed - along)
	if vertical_speed > 0.0:
		velocity.y = maxf(velocity.y, vertical_speed)
	_overspeed_grace = maxf(_overspeed_grace, boost_pad_overspeed_grace)
	_shake_camera(boost_pad_camera_shake)


func get_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func teleport_to(target: Transform3D) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, target.basis.get_euler().y), target.origin)
	velocity = Vector3.ZERO
	_yaw_rate = 0.0
	_stuck_timer = 0.0
	_stuck_anchor = target.origin
	_end_drift(false)
	_safe_transforms.clear()
	_safe_transforms.append(global_transform)
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_method("snap_to_target"):
		camera.snap_to_target()


## Negative arguments mean "use the exported default".
func respawn_at_safe_position(delay: float = -1.0, invulnerability: float = -1.0) -> void:
	if _respawning or is_wrecked:
		return
	if delay < 0.0:
		delay = default_respawn_delay
	_respawn_invulnerability = respawn_invulnerability_time if invulnerability < 0.0 else invulnerability
	_end_drift(false)
	_respawning = true
	controls_locked = true
	velocity = Vector3.ZERO
	set_physics_process(false)
	if visual_root != null:
		visual_root.visible = false
	get_tree().create_timer(delay, false).timeout.connect(_finish_respawn)


func _finish_respawn() -> void:
	_respawning = false
	if is_wrecked:
		return
	var target: Transform3D = _safe_transforms[0] if not _safe_transforms.is_empty() else global_transform
	teleport_to(target)
	controls_locked = false
	_invulnerable_timer = _respawn_invulnerability
	if visual_root != null:
		visual_root.visible = true
	set_physics_process(true)
	respawned.emit()


## Re-attaches shop visuals and reloads weapons from PlayerData (call after a purchase).
func refresh_attachments() -> void:
	if mounts_root != null:
		for mount in mounts_root.get_children():
			for child in mount.get_children():
				if child.has_meta("upgrade_visual"):
					child.queue_free()
		for point_name in PlayerData.attached_visuals:
			var mount := mounts_root.get_node_or_null(NodePath(String(point_name)))
			var path := String(PlayerData.attached_visuals[point_name])
			if mount == null or not ResourceLoader.exists(path):
				continue
			var scene := load(path) as PackedScene
			if scene == null:
				continue
			var instance := scene.instantiate()
			instance.set_meta("upgrade_visual", true)
			mount.add_child(instance)
	_refresh_weapon_mounts(self)


func _refresh_weapon_mounts(node: Node) -> void:
	for child in node.get_children():
		if child is WeaponMount:
			(child as WeaponMount).refresh_weapon()
		_refresh_weapon_mounts(child)


# --------------------------------------------------------------------------
# Safe ground tracking (for lava / kill zones)
# --------------------------------------------------------------------------

func _update_safe_position(delta: float) -> void:
	_safe_sample_timer -= delta
	if _safe_sample_timer > 0.0 or _respawning:
		return
	_safe_sample_timer = safe_sample_interval
	if not is_on_floor() or _is_on_unsafe_ground():
		return
	# A car wedged somewhere must not overwrite the good positions with the bad one.
	if not _safe_transforms.is_empty() and get_speed() < safe_sample_min_speed:
		return
	_safe_transforms.append(global_transform)
	# Respawn uses the oldest sample so we don't land right at the pit's edge.
	if _safe_transforms.size() > safe_sample_count:
		_safe_transforms.pop_front()


func _is_on_unsafe_ground() -> bool:
	for i in get_slide_collision_count():
		var collider := get_slide_collision(i).get_collider() as Node
		if collider != null and collider.is_in_group("unsafe_ground"):
			return true
	return false


## Trying to move (or hanging off the ground) without getting anywhere resets the car.
func _update_stuck(delta: float) -> void:
	var trying := not controls_locked and (absf(_throttle) > 0.5 or not is_on_floor())
	if not trying or global_position.distance_to(_stuck_anchor) > stuck_distance:
		_stuck_timer = 0.0
		_stuck_anchor = global_position
		return
	_stuck_timer += delta
	if _stuck_timer >= stuck_reset_time:
		_stuck_timer = 0.0
		respawn_at_safe_position(stuck_respawn_delay, stuck_invulnerability_time)


func _configure_modules() -> void:
	_drift.min_speed = min_drift_speed
	_drift.steer_threshold = drift_steer_threshold
	_drift.small_charge_time = drift_small_charge_time
	_drift.large_charge_time = drift_large_charge_time
	_drift.small_burst = drift_small_burst
	_drift.large_burst = drift_large_burst
	_drift.collapse_ratio = drift_collapse_ratio
	_drift.charge_rate = drift_charge_rate
	_tank.drain_per_second = boost_drain_per_second
	_tank.regen_per_second = boost_regen_per_second
	_tank.regen_delay = boost_regen_delay
	_tank.restart_level = boost_restart_level


func _setup_sparks() -> void:
	for particles in spark_particles:
		if particles == null or not particles.process_material is ParticleProcessMaterial:
			continue
		# Scene sub-resources are shared between instances, so each car recolours its own copy.
		var material := particles.process_material.duplicate() as ParticleProcessMaterial
		material.color_ramp = null
		particles.process_material = material
		_spark_materials.append(material)


# --------------------------------------------------------------------------
# Effects / helpers
# --------------------------------------------------------------------------

func _update_effects() -> void:
	var on_floor := is_on_floor()
	for particles in drift_particles:
		if particles != null:
			particles.emitting = is_drifting and on_floor
	for particles in spark_particles:
		if particles != null:
			particles.emitting = is_drifting and on_floor
	var level := mini(get_drift_level(), spark_colors.size() - 1)
	for material in _spark_materials:
		material.color = spark_colors[level]
	if boost_particles != null:
		boost_particles.emitting = is_boosting
	if engine_audio != null:
		var ratio := clampf(get_speed() / maxf(PlayerData.top_speed, 0.01), 0.0, 1.5)
		engine_audio.pitch_scale = lerpf(engine_idle_pitch, engine_max_pitch, ratio / 1.5)


func _update_wheels(delta: float) -> void:
	if model == null:
		return
	# Rolling toward -Z is a negative rotation around the axle (X).
	var forward_speed := velocity.dot(_flat_forward())
	_wheel_spin = wrapf(_wheel_spin - forward_speed / maxf(model.wheel_radius, 0.05) * delta, -PI, PI)
	_wheel_steer = lerpf(_wheel_steer, deg_to_rad(max_wheel_steer_degrees) * _steer, clampf(wheel_steer_response * delta, 0.0, 1.0))
	for wheel in model.front_wheels:
		if wheel != null:
			wheel.rotation = Vector3(_wheel_spin, _wheel_steer, 0.0)
	for wheel in model.rear_wheels:
		if wheel != null:
			wheel.rotation = Vector3(_wheel_spin, 0.0, 0.0)


func _flat_forward() -> Vector3:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	return forward.normalized()


func _flat_right() -> Vector3:
	var right := global_transform.basis.x
	right.y = 0.0
	return right.normalized()


func _shake_camera(amount: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_method("add_trauma"):
		camera.add_trauma(amount)


func _on_stats_changed() -> void:
	boost_meter = minf(boost_meter, PlayerData.boost_capacity)
	boost_changed.emit(boost_meter, PlayerData.boost_capacity)


func _on_player_died() -> void:
	is_wrecked = true
	controls_locked = true
	_drift.finish(false)
	is_boosting = false
	GameManager.spawn_effect(death_effect, global_position)
	_shake_camera(wreck_camera_shake)
