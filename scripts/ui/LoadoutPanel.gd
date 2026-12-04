class_name LoadoutPanel
extends PanelContainer
## Main menu part picker for the ShowcaseCar: one LoadoutRow per slot with a choice to make.
## The frame (title, reset button, hint) is laid out in MainMenu.tscn.

@export var rows_box: VBoxContainer
@export var reset_button: Button
@export var row_scene: PackedScene

var _car: ShowcaseCar
var _view: ShowcaseView
var _rows: Array[LoadoutRow] = []


func _ready() -> void:
	reset_button.pressed.connect(_on_reset_pressed)


func setup(car: ShowcaseCar, view: ShowcaseView) -> void:
	_car = car
	_view = view
	_build()
	_car.changed.connect(_refresh)
	_refresh()


## The row controls, in slot order.
func get_row_controls() -> Array[Control]:
	var controls: Array[Control] = []
	controls.assign(_rows)
	return controls


func _build() -> void:
	for slot in _car.slots:
		# A slot with a single option leaves nothing to pick.
		if slot.options.size() < 2:
			continue
		var row := row_scene.instantiate() as LoadoutRow
		rows_box.add_child(row)
		row.setup(slot)
		row.step_requested.connect(_cycle)
		_rows.append(row)


func _cycle(slot: ShowcaseCar.Slot, step: int) -> void:
	_car.cycle(slot, step)
	if _view != null:
		_view.notify_activity()


func _on_reset_pressed() -> void:
	_car.show_saved_loadout()


func _refresh() -> void:
	for row in _rows:
		var option := row.slot.current()
		var variation := &"PositiveLabel"
		var status := " "
		if not option.is_owned():
			status = "Locked  -  %d scrap" % option.upgrade.get_cost(0)
			variation = &"NegativeLabel"
		elif row.slot.selected == _car.get_saved_index(row.slot):
			status = "Equipped"
		elif option.upgrade != null:
			status = "Owned"
		row.show_state(option.title, status, variation)
	reset_button.disabled = _car.is_showing_saved_loadout()
