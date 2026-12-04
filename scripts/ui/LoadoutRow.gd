class_name LoadoutRow
extends HBoxContainer
## One car slot in the main menu's loadout panel. The layout lives in LoadoutRow.tscn.
## Reports how many options to move, from its arrows or the mouse wheel.

signal step_requested(slot: ShowcaseCar.Slot, step: int)

@export var title_label: Label
@export var previous_button: Button
@export var next_button: Button
@export var name_label: Label
@export var status_label: Label

var slot: ShowcaseCar.Slot
## Wheel movement not yet worth a whole step (touchpads send small fractions).
var _scroll: float = 0.0


func _ready() -> void:
	# The theme's display font draws < and > as unreadable blocks. The built-in font has no
	# resource path, so it can't be picked in the scene.
	for button: Button in [previous_button, next_button]:
		button.add_theme_font_override("font", ThemeDB.fallback_font)
	previous_button.pressed.connect(func() -> void: step_requested.emit(slot, -1))
	next_button.pressed.connect(func() -> void: step_requested.emit(slot, 1))


func setup(car_slot: ShowcaseCar.Slot) -> void:
	slot = car_slot
	title_label.text = slot.title


func show_state(option_title: String, status: String, status_variation: StringName) -> void:
	name_label.text = option_title
	status_label.text = status
	status_label.theme_type_variation = status_variation


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	accept_event()
	if not button.pressed:
		return
	var direction := -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
	var notches := button.factor if button.factor > 0.0 else 1.0
	if _scroll * direction < 0.0:
		_scroll = 0.0
	_scroll += direction * notches
	while absf(_scroll) >= 1.0:
		step_requested.emit(slot, int(signf(_scroll)))
		_scroll -= signf(_scroll)
