class_name ShopUI
extends Control
## Garage shop. One ShopTab per UpgradeResource.Category with one ShopRow per upgrade.
## Upgrades come from the `upgrades` array plus every .tres in `upgrades_folder`.

signal opened
signal closed
signal item_purchased(item: UpgradeResource)

@export var upgrades: Array[UpgradeResource] = []
@export_dir var upgrades_folder: String = "res://data/upgrades"
@export var tab_container: TabContainer
@export var scrap_label: Label
@export var feedback_label: Label
@export var close_button: Button
@export var pause_game_while_open: bool = true
@export var tab_scene: PackedScene
@export var row_scene: PackedScene
@export var ui_audio_player: AudioStreamPlayer
@export var purchase_sound: AudioStream
@export var error_sound: AudioStream

var is_open: bool = false
var _rows: Dictionary = {}  # upgrade id -> ShopRow
var _feedback_tween: Tween


func _ready() -> void:
	hide()
	_load_upgrades_from_folder()
	_build_tabs()
	PlayerData.scrap_changed.connect(_on_scrap_changed)
	if close_button != null:
		close_button.pressed.connect(close)
	if feedback_label != null:
		feedback_label.modulate.a = 0.0
	_refresh_all()


func open() -> void:
	if is_open:
		return
	is_open = true
	_refresh_all()
	show()
	if pause_game_while_open:
		get_tree().paused = true
	_focus_first_button()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	hide()
	if pause_game_while_open:
		get_tree().paused = false
	closed.emit()


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_shop") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


# --------------------------------------------------------------------------
# Building the UI
# --------------------------------------------------------------------------

func _load_upgrades_from_folder() -> void:
	if upgrades_folder == "":
		return
	for item in UpgradeResource.load_folder(upgrades_folder):
		if not upgrades.has(item):
			upgrades.append(item)


func _build_tabs() -> void:
	if tab_container == null or tab_scene == null or row_scene == null:
		push_error("ShopUI: assign tab_container, tab_scene and row_scene.")
		return
	for child in tab_container.get_children():
		tab_container.remove_child(child)
		child.queue_free()
	_rows.clear()

	var seen_ids: Dictionary = {}
	var category_names: Array = UpgradeResource.Category.keys()
	for category_index in category_names.size():
		var tab := tab_scene.instantiate() as ShopTab
		tab.name = String(category_names[category_index]).capitalize()
		tab_container.add_child(tab)
		for item in _get_items_in_category(category_index):
			if seen_ids.has(item.get_id()):
				push_warning("ShopUI: duplicate upgrade id '%s'." % item.get_id())
				continue
			seen_ids[item.get_id()] = true
			var row := row_scene.instantiate() as ShopRow
			tab.add_row(row)
			row.setup(item)
			row.buy_pressed.connect(_on_buy_pressed)
			_rows[item.get_id()] = row


func _get_items_in_category(category_index: int) -> Array[UpgradeResource]:
	var items: Array[UpgradeResource] = []
	for item in upgrades:
		if item != null and int(item.category) == category_index:
			items.append(item)
	items.sort_custom(func(a: UpgradeResource, b: UpgradeResource) -> bool: return a.base_cost < b.base_cost)
	return items


# --------------------------------------------------------------------------
# State
# --------------------------------------------------------------------------

func _refresh_all() -> void:
	for row: ShopRow in _rows.values():
		row.refresh()
	if scrap_label != null:
		scrap_label.text = "Scrap: %d" % PlayerData.scrap_currency


func _on_buy_pressed(item: UpgradeResource) -> void:
	var reason := PlayerData.get_purchase_block_reason(item)
	if reason != "":
		_show_feedback(reason, true)
		_play(error_sound)
		return
	if PlayerData.apply_upgrade(item):
		_show_feedback("Installed %s!" % item.display_name, false)
		_play(purchase_sound)
		item_purchased.emit(item)
	_refresh_all()


func _on_scrap_changed(_amount: int) -> void:
	_refresh_all()


func _show_feedback(text: String, is_error: bool) -> void:
	if feedback_label == null:
		return
	feedback_label.text = text
	feedback_label.theme_type_variation = &"NegativeLabel" if is_error else &"PositiveLabel"
	feedback_label.modulate.a = 1.0
	if _feedback_tween != null:
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(1.5)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.5)


func _focus_first_button() -> void:
	for row: ShopRow in _rows.values():
		if row.buy_button.is_visible_in_tree() and not row.buy_button.disabled:
			row.buy_button.grab_focus()
			return
	if close_button != null:
		close_button.grab_focus()


func _play(stream: AudioStream) -> void:
	if ui_audio_player != null and stream != null:
		ui_audio_player.stream = stream
		ui_audio_player.play()
