class_name MainGun
extends PlayerWeapon
## Forward-firing main gun. Without manual aim, shots bend a few degrees toward a
## visible target that is almost in line; the player can turn that off in Options.

@export var aim_assist_degrees: float = 4.0
@export var assist_groups: Array[String] = ["enemies", "breakable"]
## Layers that block the assist's view (usually just World).
@export_flags_3d_physics var line_of_sight_mask: int = 1


func get_fire_direction() -> Vector3:
	var direction := super()
	if _aim_direction != Vector3.ZERO or not OptionsMenu.aim_assist_enabled:
		return direction
	return get_assisted_direction(direction)


## `direction`, bent onto the target closest to it if one is within the assist angle.
func get_assisted_direction(direction: Vector3) -> Vector3:
	if weapon == null:
		return direction
	var origin := get_shot_origin()
	var reach := weapon.projectile_speed * weapon.projectile_lifetime
	var best := direction
	var best_angle := deg_to_rad(aim_assist_degrees)
	for group_name in assist_groups:
		for node in get_tree().get_nodes_in_group(group_name):
			var candidate := node as Node3D
			if candidate == null or (candidate.has_method("is_alive") and not candidate.is_alive()):
				continue
			var offset := candidate.global_position - origin
			offset.y = 0.0
			if offset.length() > reach or offset.length() < 0.5:
				continue
			var angle := direction.angle_to(offset.normalized())
			if angle <= best_angle and _can_see(origin, candidate):
				best_angle = angle
				best = offset.normalized()
	return best


func _can_see(origin: Vector3, candidate: Node3D) -> bool:
	var target := Vector3(candidate.global_position.x, origin.y, candidate.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(origin, target, line_of_sight_mask)
	if _owner_body != null:
		query.exclude = [_owner_body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == candidate
