class_name BoostTank
extends RefCounted
## Nitro fuel. Drains while used, refills after a pause, and once run dry cannot
## be re-engaged until it holds `restart_level`, which stops the boost from stuttering.

var drain_per_second: float = 35.0
var regen_per_second: float = 8.0
var regen_delay: float = 1.5
var restart_level: float = 10.0

var level: float = 0.0
var is_empty_locked: bool = false
var _regen_timer: float = 0.0


## Advances the tank and returns true while boost is being delivered.
func update(delta: float, held: bool, capacity: float) -> bool:
	if is_empty_locked and level >= minf(restart_level, capacity):
		is_empty_locked = false
	if held and level > 0.0 and not is_empty_locked:
		level = maxf(level - drain_per_second * delta, 0.0)
		_regen_timer = regen_delay
		if level <= 0.0:
			is_empty_locked = true
		return true
	if _regen_timer > 0.0:
		_regen_timer -= delta
	else:
		level = minf(level + regen_per_second * delta, capacity)
	return false


func add(amount: float, capacity: float) -> void:
	level = clampf(level + amount, 0.0, capacity)
