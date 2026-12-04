class_name RocketLauncher
extends PlayerWeapon
## Secondary weapon: one explosive rocket per press, with a reload.
## Aiming and firing come from PlayerWeapon; the scene sets fire_action and hold_to_fire.


func _init() -> void:
	fire_action = &"fire_rocket"
	hold_to_fire = false
