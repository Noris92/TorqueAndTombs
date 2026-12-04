class_name LoadoutPanel
extends PanelContainer
## Main menu part picker for the ShowcaseCar: one row per slot with a choice to make.
## Scroll over a row, or use its arrows, to try other parts.

const OWNED_COLOR := Color(0.6, 1.0, 0.6)
const LOCKED_COLOR := Color(1.0, 0.55, 0.45)

var _car: ShowcaseCar
var _view: ShowcaseView
var _rows: Array[Dictionary] = []  # {"slot", "control", "name_label", "status_label"}
var _reset_button: Button
## Wheel movement not yet worth a whole step (touchpads send small fractions).
var _scroll: float = 0.0


func setup(car: ShowcaseCar, view: ShowcaseView) -> void:
	_car = car
	_view = view
	_build()
	_car.changed.connect(_refresh)
	_refresh()


## The row controls, in slot order.
func get_row_controls() -> Array[Control]:
	var controls: Array[Control] = []
	for row in _rows:
		controls.append(row["control"])
	return controls


func _build() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	add_child(list)
	list.add_child(_label("LOADOUT", 22, Color(1.0, 0.6, 0.15)))
	for slot in _car.slots:
		# A slot with a single option leaves nothing to pick.
		if slot.options.size() > 1:
			list.add_child(_create_row(slot))
	_reset_button = Button.new()
	_reset_button.text = "My Loadout"
	_reset_button.add_theme_font_size_override("font_size", 16)
	_reset_button.pressed.connect(_on_reset_pressed)
	list.add_child(_reset_button)
	var hint := _label("Drag to spin  |  Scroll to zoom\nScroll over a part to swap it", 14, Color(1, 1, 1, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(hint)


func _create_row(slot: ShowcaseCar.Slot) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(_on_row_input.bind(row, slot))

	var title := _label(slot.title, 16, Color(1, 1, 1, 0.75))
	title.custom_minimum_size = Vector2(128.0, 0.0)
	row.add_child(title)
	row.add_child(_arrow("<", slot, -1))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", -2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var name_label := _label("", 16, Color.WHITE)
	var status_label := _label("", 12, OWNED_COLOR)
	for label: Label in [name_label, status_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		info.add_child(label)

	row.add_child(_arrow(">", slot, 1))
	_rows.append({"slot": slot, "control": row, "name_label": name_label, "status_label": status_label})
	return row


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _arrow(text: String, slot: ShowcaseCar.Slot, step: int) -> Button:
	var button := Button.new()
	button.text = text
	# The theme's display font draws < and > as unreadable blocks.
	button.add_theme_font_override("font", ThemeDB.fallback_font)
	button.custom_minimum_size = Vector2(32.0, 40.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_cycle.bind(slot, step))
	return button


func _on_row_input(event: InputEvent, row: Control, slot: ShowcaseCar.Slot) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	row.accept_event()
	if not button.pressed:
		return
	var direction := -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
	var notches := button.factor if button.factor > 0.0 else 1.0
	if _scroll * direction < 0.0:
		_scroll = 0.0
	_scroll += direction * notches
	while absf(_scroll) >= 1.0:
		_cycle(slot, int(signf(_scroll)))
		_scroll -= signf(_scroll)


func _cycle(slot: ShowcaseCar.Slot, step: int) -> void:
	_car.cycle(slot, step)
	if _view != null:
		_view.notify_activity()


func _on_reset_pressed() -> void:
	_car.show_saved_loadout()


func _refresh() -> void:
	for row in _rows:
		var slot: ShowcaseCar.Slot = row["slot"]
		var option := slot.current()
		var name_label: Label = row["name_label"]
		var status_label: Label = row["status_label"]
		name_label.text = option.title
		var color := OWNED_COLOR
		var status := " "
		if not option.is_owned():
			status = "Locked  -  %d scrap" % option.upgrade.get_cost(0)
			color = LOCKED_COLOR
		elif slot.selected == _car.get_saved_index(slot):
			status = "Equipped"
		elif option.upgrade != null:
			status = "Owned"
		status_label.text = status
		status_label.add_theme_color_override("font_color", color)
	_reset_button.disabled = _car.is_showing_saved_loadout()
