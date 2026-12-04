class_name RepairKit
extends ScrapPickup
## Hull repair that some crates drop. It waits on the floor while the hull is full, so the
## magnet never wastes it.

@export var heal_amount: float = 20.0


func _can_collect() -> bool:
	return PlayerData.current_health < PlayerData.max_health


func _collect() -> void:
	if _collected:
		return
	_collected = true
	PlayerData.heal(heal_amount)
	GameManager.play_sfx_3d(pickup_sound, global_position)
	queue_free()
