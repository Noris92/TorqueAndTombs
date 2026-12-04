@tool
class_name WeaponPreview
extends Node3D
## Editor-only: shows a weapon model under its WeaponMount so it can be lined up with the car.
## Add it as a direct child of the mount and keep its transform at zero. The model it creates
## is never saved into the scene, and the node does nothing in game.

## Weapon to try on this mount. Empty = see _pick_weapon().
@export var preview_weapon: Resource

var _shown_scene: PackedScene
var _model: Node
var _shown_time: int = 0


func _ready() -> void:
	set_process(Engine.is_editor_hint())


## Polled so that edits to either weapon field show up straight away.
func _process(_delta: float) -> void:
	update_configuration_warnings()
	var weapon := _pick_weapon()
	# get() because WeaponResource is not a @tool script.
	var scene: PackedScene = weapon.get("model_scene") if weapon != null else null
	if scene != _shown_scene or _modified_time(scene) != _shown_time:
		_show(scene)


func _get_configuration_warnings() -> PackedStringArray:
	if transform.is_equal_approx(Transform3D.IDENTITY):
		return []
	return ["This offset only shows in the editor. Reset it and move the parent mount instead."]


## The WeaponResource whose model should be previewed, or null to show nothing.
func _pick_weapon() -> Resource:
	var parent = get_parent()
	if preview_weapon:
		return preview_weapon
	elif parent:
		return parent.get("weapon")
	return null


func _show(scene: PackedScene) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	_shown_scene = scene
	_shown_time = _modified_time(scene)
	if scene != null:
		_model = _load_fresh(scene).instantiate()
		# No owner is set, so the editor does not write this child into the .tscn.
		add_child(_model)


func _modified_time(scene: PackedScene) -> int:
	return FileAccess.get_modified_time(scene.resource_path) if scene != null else 0


## The editor keeps resources cached, so a model rebuilt by tools/build.gd would otherwise keep
## showing its old parts. Re-reads the scene and its meshes from disk.
func _load_fresh(scene: PackedScene) -> PackedScene:
	var fresh := ResourceLoader.load(scene.resource_path, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as PackedScene
	return fresh if fresh != null else scene
