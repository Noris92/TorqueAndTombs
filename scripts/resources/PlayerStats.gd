@tool
class_name PlayerStats
extends Resource
## The buggy's stats before upgrades. The values live in data/player/base_stats.tres.
## Each stat needs a variable of the same name on PlayerData.

@export var max_health: float
## Damage taken is multiplied by 100 / (100 + armor).
@export var armor: float
@export var acceleration: float
@export var top_speed: float
## Rolling deceleration when not on the throttle.
@export var friction: float
## How fast sideways sliding is cancelled while driving normally.
@export var grip: float
## Fraction of grip removed while drifting (0 = no slide, 0.98 = ice).
@export var drift_factor: float
@export var boost_capacity: float
@export var weapon_damage_multiplier: float
@export var fire_rate_multiplier: float
## Scrap within this many metres flies to the buggy (Scrap Magnet upgrade raises it).
@export var magnet_range: float


## Every stat declared above, in order.
func get_stat_names() -> PackedStringArray:
	var names := PackedStringArray()
	for property in get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] == TYPE_FLOAT:
			names.append(property["name"])
	return names
