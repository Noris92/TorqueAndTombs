@tool
class_name WeaponPreview
extends ModelPreview
## Editor-only: shows the model of a weapon under its WeaponMount.

## Weapon to try on this mount. Empty = the mount's own weapon.
@export var preview_weapon: Resource


func _pick_scene() -> PackedScene:
	var weapon := preview_weapon
	if weapon == null and get_parent() != null:
		weapon = get_parent().get("weapon")
	# get() because WeaponResource is not a @tool script.
	return weapon.get("model_scene") if weapon != null else null
