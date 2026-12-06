class_name PlayerWeapon
extends WeaponMount
## A weapon the player triggers. Fires along the car's heading; once the Gunner rig is owned it
## swivels to the mouse or right stick instead.

@export var fire_action: StringName = &"fire_main"
## True: keeps firing while held. False: one shot per press.
@export var hold_to_fire: bool = true
## Shots leave at this height above the car's wheels so they meet low enemies and crates,
## wherever the model sits on the car.
@export var fire_height: float = 0.8

@export_group("Manual Aim")
## PlayerData flag that turns on mouse / right-stick aiming.
@export var manual_aim_flag: String = "gunner_rig"
## Ground reticle shown while aiming. Defaults to the child named "AimReticle" (may be absent).
@export var aim_reticle: Node3D
@export var aim_turn_speed: float = 14.0
@export var stick_deadzone: float = 0.35

var _aim_direction: Vector3 = Vector3.ZERO


func _ready() -> void:
	super()
	if aim_reticle == null:
		aim_reticle = get_node_or_null("AimReticle") as Node3D
	if aim_reticle != null:
		aim_reticle.top_level = true
		aim_reticle.visible = false


func _physics_process(delta: float) -> void:
	super(delta)
	var vehicle := _owner_body as PlayerVehicle
	var can_act := vehicle == null or not (vehicle.controls_locked or vehicle.is_wrecked)
	_update_aim(delta, can_act)
	if can_act and _wants_to_fire() and can_fire():
		fire(get_fire_direction())


func is_manual_aim_enabled() -> bool:
	return manual_aim_flag != "" and PlayerData.has_flag(manual_aim_flag)


## Flat direction the next shot takes.
func get_fire_direction() -> Vector3:
	if _aim_direction != Vector3.ZERO:
		return _aim_direction
	return get_heading()


func get_heading() -> Vector3:
	var source: Node3D = _owner_body if _owner_body != null else self
	var forward := -source.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized()


func get_shot_origin() -> Vector3:
	var origin := super()
	if _owner_body != null:
		origin.y = _owner_body.global_position.y + fire_height
	return origin


## Shots are traced from here to the muzzle, so a muzzle poking through a wall can't fire past it.
func get_sweep_start() -> Vector3:
	if _owner_body == null:
		return get_shot_origin()
	return Vector3(_owner_body.global_position.x, get_shot_origin().y, _owner_body.global_position.z)


func _update_aim(delta: float, can_act: bool) -> void:
	_aim_direction = Vector3.ZERO
	var aim_point := Vector3.ZERO
	if is_manual_aim_enabled() and can_act:
		var ground_y := _owner_body.global_position.y if _owner_body != null else global_position.y - 1.0
		var result := AimProvider.manual(self, global_position, ground_y, stick_deadzone)
		if not result.is_empty():
			aim_point = result["point"]
			_aim_direction = result["direction"]
	if aim_reticle != null:
		aim_reticle.visible = _aim_direction != Vector3.ZERO
		if aim_reticle.visible:
			aim_reticle.global_position = aim_point
	# Swivel toward the aim (or back to straight ahead), in the parent's space.
	var desired_yaw := 0.0
	var parent_node := get_parent() as Node3D
	if _aim_direction != Vector3.ZERO and parent_node != null:
		var local := parent_node.global_transform.basis.inverse() * _aim_direction
		desired_yaw = atan2(-local.x, -local.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, 1.0 - exp(-aim_turn_speed * delta))


func _wants_to_fire() -> bool:
	if not InputMap.has_action(fire_action):
		return false
	if hold_to_fire:
		return Input.is_action_pressed(fire_action)
	return Input.is_action_just_pressed(fire_action)
