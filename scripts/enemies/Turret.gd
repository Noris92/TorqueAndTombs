class_name Turret
extends RangedEnemy
## Fixed gun emplacement: RangedEnemy with no movement. Only the head (Visual) turns to aim.


func _get_desired_velocity(delta: float) -> Vector3:
	super(delta)
	return Vector3.ZERO


func apply_knockback(_impulse: Vector3) -> void:
	pass
