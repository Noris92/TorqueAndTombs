class_name MerchantRoom
extends BaseRoom
## Rest stop on the main path. Park on the pad (or press F on it) to buy hull repairs and an
## Overcharge damage boost that lasts until the run ends.

@export var shop_zone: Area3D
@export var ui_theme: Theme
@export var repair_amount: float = 40.0
@export var repair_cost: int = 25
@export var overcharge_percent: float = 0.3
@export var overcharge_cost: int = 60
@export var park_time_to_open: float = 0.8
@export var park_max_speed: float = 1.5

var is_open: bool = false
var overcharge_bought: bool = false

var _player_in_zone: bool = false
var _auto_open_armed: bool = true
var _park_timer: float = 0.0
var _ui: Control
var _repair_button: Button
var _overcharge_button: Button
var _scrap_label: Label


func _ready() -> void:
	super()
	if shop_zone == null:
		shop_zone = get_node_or_null("MerchantZone") as Area3D
	if shop_zone != null:
		shop_zone.body_entered.connect(_on_zone_body_entered)
		shop_zone.body_exited.connect(_on_zone_body_exited)
	_build_ui()


func _physics_process(delta: float) -> void:
	if is_open or not _player_in_zone or not _auto_open_armed:
		_park_timer = 0.0
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerVehicle
	if player != null and player.get_speed() <= park_max_speed:
		_park_timer += delta
		if _park_timer >= park_time_to_open:
			_auto_open_armed = false
			open()
	else:
		_park_timer = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not is_open and _player_in_zone and event.is_action_pressed("interact"):
		open()
		get_viewport().set_input_as_handled()


func open() -> void:
	is_open = true
	_refresh()
	_ui.show()
	get_tree().paused = true
	_repair_button.grab_focus()


func close() -> void:
	is_open = false
	_ui.hide()
	get_tree().paused = false


func buy_repair() -> bool:
	if PlayerData.current_health >= PlayerData.max_health or not PlayerData.spend_scrap(repair_cost):
		return false
	PlayerData.heal(repair_amount)
	_refresh()
	return true


func buy_overcharge() -> bool:
	if overcharge_bought or not PlayerData.spend_scrap(overcharge_cost):
		return false
	overcharge_bought = true
	PlayerData.add_run_modifier("weapon_damage_multiplier", overcharge_percent)
	_refresh()
	return true


func _on_zone_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_zone = true


func _on_zone_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_zone = false
		_auto_open_armed = true


func _refresh() -> void:
	_scrap_label.text = "Scrap: %d" % PlayerData.scrap_currency
	_repair_button.text = "Repair +%d hull  -  %d scrap" % [roundi(repair_amount), repair_cost]
	_repair_button.disabled = PlayerData.current_health >= PlayerData.max_health or not PlayerData.can_afford(repair_cost)
	_overcharge_button.text = "Overcharge +%d%% damage  -  %d scrap" % [roundi(overcharge_percent * 100.0), overcharge_cost]
	if overcharge_bought:
		_overcharge_button.text = "Overcharge active until the run ends"
	_overcharge_button.disabled = overcharge_bought or not PlayerData.can_afford(overcharge_cost)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_ui = Control.new()
	_ui.theme = ui_theme
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.hide()
	layer.add_child(_ui)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	panel.add_child(rows)

	var title := Label.new()
	title.text = "Wandering Merchant"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
	rows.add_child(title)
	_scrap_label = Label.new()
	rows.add_child(_scrap_label)
	_repair_button = Button.new()
	_repair_button.custom_minimum_size = Vector2(0, 52)
	_repair_button.pressed.connect(buy_repair)
	rows.add_child(_repair_button)
	_overcharge_button = Button.new()
	_overcharge_button.custom_minimum_size = Vector2(0, 52)
	_overcharge_button.pressed.connect(buy_overcharge)
	rows.add_child(_overcharge_button)
	var leave := Button.new()
	leave.text = "Leave"
	leave.custom_minimum_size = Vector2(0, 46)
	leave.pressed.connect(close)
	# The room is paused while the shop is open, so Esc/P goes through the button's shortcut.
	var leave_key := InputEventAction.new()
	leave_key.action = "pause"
	leave.shortcut = Shortcut.new()
	leave.shortcut.events = [leave_key]
	rows.add_child(leave)
