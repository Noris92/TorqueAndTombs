class_name TurretController
extends WeaponMount
## Auto-targeting roof turret, a shop upgrade. Picks a visible hostile
## with TargetSelector, turns toward it at a limited rate, leads its movement and fires once
## lined up. It only covers an arc around its resting yaw (the back of the truck).

## PlayerData flag that installs the turret. Empty = always installed.
@export var enabled_flag: String = "auto_turret"
@export var detection_area: Area3D
## How far the turret can swing to either side of its resting yaw, degrees. Targets outside are ignored.
@export_range(0.0, 180.0) var arc_limit_degrees: float = 115.0
@export var target_groups: Array[String] = ["enemies"]
## Only shot at when there is no hostile, and only if enabled in Options.
@export var breakable_group: String = "breakable"
@export var auto_fire: bool = true
@export var aim_tolerance_degrees: float = 10.0
@export var require_line_of_sight: bool = true
## Layers that block the turret's view (usually just World).
@export_flags_3d_physics var line_of_sight_mask: int = 1
## Seconds between target re-evaluations.
@export var retarget_interval: float = 0.2
## How fast the turret swings back to its resting yaw (as placed in the scene) with no target, radians/second.
@export var idle_return_speed: float = 3.0
@export var aim_height_offset: float = 0.5

var current_target: Node3D
var selector := TargetSelector.new()
var _candidates: Array[Node3D] = []
var _retarget_timer: float = 0.0


func _ready() -> void:
	super()
	if detection_area == null:
		detection_area = get_node_or_null("DetectionArea") as Area3D
	if detection_area != null:
		detection_area.body_entered.connect(_on_body_entered)
		detection_area.body_exited.connect(_on_body_exited)
	_apply_detection_range()


func refresh_weapon() -> void:
	super()
	visible = is_installed()
	if not visible:
		current_target = null
	_apply_detection_range()


func is_installed() -> bool:
	return enabled_flag == "" or PlayerData.has_flag(enabled_flag)


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_installed():
		return
	_retarget_timer -= delta
	var lost := current_target != null and not _is_valid_target(current_target)
	if lost:
		current_target = null
	if _retarget_timer <= 0.0 or lost:
		_retarget_timer = retarget_interval
		current_target = _pick_target()

	var turn_speed: float = weapon.turn_speed if weapon != null else 4.0
	if current_target == null:
		_turn_toward(0.0, idle_return_speed * delta)
		return

	var aim_point := get_aim_point(current_target)
	_turn_toward(_yaw_offset_to(aim_point), turn_speed * delta)

	var vehicle := _owner_body as PlayerVehicle
	var can_act := vehicle == null or not (vehicle.controls_locked or vehicle.is_wrecked)
	if auto_fire and can_act and is_in_arc(aim_point) and _is_aimed_at(aim_point):
		fire((aim_point - get_shot_origin()).normalized())


## The point to shoot at: the target's body, led by its velocity.
func get_aim_point(target: Node3D) -> Vector3:
	var point := target.global_position + Vector3.UP * aim_height_offset
	var body := target as CharacterBody3D
	if body == null or weapon == null:
		return point
	var motion := Vector3(body.velocity.x, 0.0, body.velocity.z)
	return TargetSelector.lead_point(get_shot_origin(), point, motion, weapon.projectile_speed)


## Whether a world position lies inside the arc the turret covers.
func is_in_arc(point: Vector3) -> bool:
	return absf(_yaw_offset_to(point)) <= deg_to_rad(arc_limit_degrees)


## Yaw from the resting direction to a world position, radians in -PI..PI.
func _yaw_offset_to(point: Vector3) -> float:
	# Work in the parent's space so the turret tracks correctly while the chassis tilts.
	var local_direction := point - global_position
	var parent_node := get_parent() as Node3D
	if parent_node != null:
		local_direction = parent_node.global_transform.basis.inverse() * local_direction
	return wrapf(atan2(-local_direction.x, -local_direction.z) - _rest_yaw, -PI, PI)


func _get_yaw_offset() -> float:
	return wrapf(rotation.y - _rest_yaw, -PI, PI)


## Swings toward a yaw offset, clamped to the arc. Interpolating the offset linearly (not the
## shortest angle) keeps the barrel from cutting across the uncovered side.
func _turn_toward(offset: float, step: float) -> void:
	var limit := deg_to_rad(arc_limit_degrees)
	var next := move_toward(_get_yaw_offset(), clampf(offset, -limit, limit), step)
	rotation.y = wrapf(_rest_yaw + next, -PI, PI)


func _pick_target() -> Node3D:
	var scores := _score_candidates(false)
	if scores.is_empty() and OptionsMenu.target_breakables_enabled:
		scores = _score_candidates(true)
	return selector.choose(scores, current_target)


func _score_candidates(breakables: bool) -> Dictionary:
	var scores := {}
	var reach: float = weapon.detection_range if weapon != null else 15.0
	for candidate in _candidates.duplicate():
		if not is_instance_valid(candidate):
			_candidates.erase(candidate)
			continue
		if not _is_valid_target(candidate) or _is_breakable_only(candidate) != breakables:
			continue
		var offset: Vector3 = candidate.global_position - global_position
		offset.y = 0.0
		if offset.length() > reach or (require_line_of_sight and not _has_line_of_sight(candidate)):
			continue
		var threat := 1.0 if candidate.has_method("is_winding_up") and candidate.is_winding_up() else 0.0
		var turn := absf(_yaw_offset_to(candidate.global_position) - _get_yaw_offset())
		scores[candidate] = selector.score(offset.length(), reach, turn, threat)
	return scores


func _is_breakable_only(node: Node3D) -> bool:
	for group_name in target_groups:
		if node.is_in_group(group_name):
			return false
	return true


func _is_valid_target(node: Node3D) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.is_queued_for_deletion():
		return false
	if node.has_method("is_alive") and not node.is_alive():
		return false
	if not is_in_arc(node.global_position):
		return false
	if not _is_breakable_only(node):
		return true
	return OptionsMenu.target_breakables_enabled and node.is_in_group(breakable_group)


func _is_aimed_at(point: Vector3) -> bool:
	var forward := -global_transform.basis.z
	var to_target := point - global_position
	forward.y = 0.0
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		return true
	return rad_to_deg(forward.angle_to(to_target)) <= aim_tolerance_degrees


func _has_line_of_sight(target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(get_shot_origin(), target.global_position + Vector3.UP * aim_height_offset, line_of_sight_mask)
	if _owner_body != null:
		query.exclude = [_owner_body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target


func _apply_detection_range() -> void:
	if detection_area == null or weapon == null:
		return
	for child in detection_area.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is SphereShape3D:
			(shape_node.shape as SphereShape3D).radius = weapon.detection_range


func _on_body_entered(body: Node3D) -> void:
	if _candidates.has(body):
		return
	for group_name in target_groups + [breakable_group]:
		if body.is_in_group(group_name):
			_candidates.append(body)
			return


func _on_body_exited(body: Node3D) -> void:
	_candidates.erase(body)
	if body == current_target:
		current_target = null
		_retarget_timer = 0.0
