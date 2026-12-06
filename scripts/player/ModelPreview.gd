@tool
class_name ModelPreview
extends Node3D
## Editor-only: shows a model under a mount point so it can be lined up with the car.
## Add a subclass as a direct child of the mount and keep its transform at zero. The model it
## creates is never saved into the scene, and the node does nothing in game.
## It only looks for changes when the editor reports one: a save, an Inspector edit, a file
## changed on disk or the scene being brought back to the front.

var _shown_scene: PackedScene
var _model: Node
var _shown_time: int = 0
var _refresh_queued: bool = false


func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		return
	set_notify_local_transform(true)
	for change in _editor_signals():
		change.connect(_on_editor_change)
	_queue_refresh()


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		return
	for change in _editor_signals():
		change.disconnect(_on_editor_change)


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	if transform.is_equal_approx(Transform3D.IDENTITY):
		return []
	return ["This offset only shows in the editor. Reset it and move the parent mount instead."]


## The model to preview, or null to show nothing. Overridden by subclasses.
func _pick_scene() -> PackedScene:
	return null


## Files were added, removed or saved.
func _on_files_changed() -> void:
	_queue_refresh()


func _editor_signals() -> Array[Signal]:
	# Looked up by name because EditorInterface does not exist in exported games.
	var editor := Engine.get_singleton(&"EditorInterface")
	var files: Object = editor.get_resource_filesystem()
	var inspector: Object = editor.get_inspector()
	return [Signal(files, &"filesystem_changed"), Signal(inspector, &"property_edited")]


## filesystem_changed has no argument, property_edited passes the property name.
func _on_editor_change(property: String = "") -> void:
	if property == "":
		_on_files_changed()
	else:
		_queue_refresh()


## Several changes in one frame cause a single refresh.
func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	var scene := _pick_scene()
	if scene != _shown_scene or _modified_time(scene) != _shown_time:
		_show(scene)


func _show(scene: PackedScene) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	var edited_on_disk := scene != null and scene == _shown_scene
	_shown_scene = scene
	_shown_time = _modified_time(scene)
	if scene != null:
		_model = (_load_fresh(scene) if edited_on_disk else scene).instantiate()
		# No owner is set, so the editor does not write this child into the .tscn.
		add_child(_model)


func _modified_time(scene: PackedScene) -> int:
	return FileAccess.get_modified_time(scene.resource_path) if scene != null else 0


## The editor keeps resources cached, so a model changed on disk would otherwise keep showing
## its old parts. Re-reads the scene and its meshes.
func _load_fresh(scene: PackedScene) -> PackedScene:
	var fresh := ResourceLoader.load(scene.resource_path, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as PackedScene
	return fresh if fresh != null else scene
