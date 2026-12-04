class_name Minimap
extends Control
## Room map of the generated dungeon, centred on the player. Shows visited rooms, the doors
## leading out of them and the unexplored rooms behind those doors.

@export var generator: DungeonGenerator
@export var cell_pixels: float = 34.0
@export var background_color: Color = Color(0.05, 0.04, 0.04, 0.6)
@export var visited_color: Color = Color(0.85, 0.68, 0.42, 0.9)
@export var unexplored_color: Color = Color(0.85, 0.68, 0.42, 0.35)
@export var current_color: Color = Color(1.0, 0.8, 0.3, 1.0)
@export var exit_color: Color = Color(1.0, 0.35, 0.2, 1.0)

var current_cell: Vector2i = Vector2i.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if generator != null:
		generator.generation_finished.connect(_on_generation_finished)


func _on_generation_finished(rooms: Array) -> void:
	for room in rooms:
		(room as BaseRoom).state_changed.connect(func(_room: BaseRoom, _state: int) -> void: queue_redraw())
	queue_redraw()


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or generator == null:
		return
	var local := player.global_position - generator.global_position
	var cell := Vector2i(roundi(local.x / generator.cell_size), roundi(local.z / generator.cell_size))
	if cell != current_cell:
		current_cell = cell
		queue_redraw()


func is_visited(room: BaseRoom) -> bool:
	return room.state != BaseRoom.RoomState.UNVISITED


func is_revealed(room: BaseRoom) -> bool:
	if is_visited(room):
		return true
	for neighbor in room.neighbors:
		if is_visited(neighbor):
			return true
	return false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)
	if generator == null:
		return
	var room_size := Vector2.ONE * cell_pixels * 0.55
	for room in generator.rooms:
		if not is_visited(room):
			continue
		for neighbor in room.neighbors:
			draw_line(_to_map(room.grid_position), _to_map(neighbor.grid_position), unexplored_color, 4.0)
	for room in generator.rooms:
		if not is_revealed(room):
			continue
		var rect := Rect2(_to_map(room.grid_position) - room_size * 0.5, room_size)
		if not is_visited(room):
			draw_rect(rect, unexplored_color, false, 1.5)
			continue
		draw_rect(rect, exit_color if room is ExitRoom else visited_color)
		if room.grid_position == current_cell:
			draw_rect(rect.grow(3.0), current_color, false, 2.0)


func _to_map(cell: Vector2i) -> Vector2:
	return size * 0.5 + Vector2(cell - current_cell) * cell_pixels
