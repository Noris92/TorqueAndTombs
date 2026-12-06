class_name Boost
extends Node
## Nitro. The tank drains while boost is held, refills after a pause, and once run dry cannot be
## re-engaged until it holds `restart_level`, which stops the boost from stuttering.
## PlayerVehicle calls tick() every physics frame and reads `active` and the exports below.
## The size of the tank is the boost_capacity stat on PlayerData.

signal changed(level: float, capacity: float)
## Boost started or stopped being delivered.
signal active_changed(active: bool)

@export_group("Tank")
@export var drain_per_second: float = 35.0
@export var regen_per_second: float = 8.0
## An empty tank can't be re-engaged until it holds this much.
@export var restart_level: float = 10.0
## One-shot timer. Its Wait Time is the pause between the last use and the refill starting.
@export var regen_delay: Timer

@export_group("Effect on the buggy")
@export var speed_multiplier: float = 1.4
@export var acceleration_bonus: float = 30.0
## Seconds the buggy may stay above top speed after the boost stops, before it bleeds off.
@export var overspeed_grace: float = 0.25
## Share of the boost acceleration that still pushes while airborne.
@export_range(0.0, 1.0) var air_ratio: float = 0.5

var level: float = 0.0
var active: bool = false
var is_empty_locked: bool = false


func _ready() -> void:
	level = PlayerData.boost_capacity
	PlayerData.stats_changed.connect(_on_stats_changed)


## Advances the tank by one physics frame. `held` is the boost button.
func tick(delta: float, held: bool) -> void:
	var capacity: float = PlayerData.boost_capacity
	var previous := level
	if is_empty_locked and level >= minf(restart_level, capacity):
		is_empty_locked = false
	var delivering := held and level > 0.0 and not is_empty_locked
	if delivering:
		level = maxf(level - drain_per_second * delta, 0.0)
		is_empty_locked = level <= 0.0
		regen_delay.start()
	elif regen_delay.is_stopped():
		level = minf(level + regen_per_second * delta, capacity)
	if delivering != active:
		active = delivering
		active_changed.emit(active)
	if not is_equal_approx(previous, level):
		changed.emit(level, capacity)


## Refills by `amount` (boost pads, clean landings).
func add(amount: float) -> void:
	var capacity: float = PlayerData.boost_capacity
	level = clampf(level + amount, 0.0, capacity)
	changed.emit(level, capacity)


func _on_stats_changed() -> void:
	level = minf(level, PlayerData.boost_capacity)
	changed.emit(level, PlayerData.boost_capacity)
