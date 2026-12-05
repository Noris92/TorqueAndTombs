@tool
class_name UpgradePreview
extends ModelPreview
## Editor-only: shows the part a shop upgrade bolts onto this attach point. Add it as a direct
## child of a node under PlayerVehicle's Mounts.

## Upgrade to try on this point. Empty = the first one in upgrades_folder that attaches here.
@export var preview_upgrade: UpgradeResource
@export_dir var upgrades_folder: String = "res://data/upgrades"

## Kept between refreshes: reading the whole folder is too slow to repeat on every edit.
var _upgrades: Array[UpgradeResource] = []


func _pick_scene() -> PackedScene:
	if preview_upgrade != null:
		return preview_upgrade.visual_scene
	if get_parent() == null:
		return null
	if _upgrades.is_empty():
		_upgrades = UpgradeResource.load_folder(upgrades_folder)
	for item in _upgrades:
		if item.visual_scene != null and item.visual_attach_point == String(get_parent().name):
			return item.visual_scene
	return null


func _on_files_changed() -> void:
	_upgrades.clear()
	super()
