extends Node
## Autoload singleton "GameManager".
## Scene flow (menu / garage / dungeon / tutorial), run bookkeeping, HUD messages and
## shared helpers for one-shot sounds and effects.
## Registered as scenes/autoload/GameManager.tscn, below PlayerData.

signal message_requested(text: String, duration: float)
signal run_started
signal run_ended(success: bool)
signal rooms_cleared_changed(count: int)

## Rules for runs, difficulty and scoring.
@export var config: RunConfig

@export_group("Scenes")
@export_file("*.tscn") var main_menu_scene: String
@export_file("*.tscn") var garage_scene: String
@export_file("*.tscn") var dungeon_scene: String
@export_file("*.tscn") var tutorial_scene: String

## True when the last thing the player touched was a gamepad.
var using_gamepad: bool = false
var run_active: bool = false
var in_tutorial: bool = false
var run_scrap_collected: int = 0
var rooms_cleared: int = 0
## Shown by the HUD after the next scene loads.
var pending_message: String = ""

# Run stats for the end-of-run score screen
var run_time: float = 0.0
var run_kills: int = 0
var run_best_combo: int = 0
var run_boss_defeated: bool = false
var run_damage_taken: float = 0.0
var last_run_summary: Dictionary = {}
var _last_boss_index: int = -1
var _last_health: float = 0.0
# Room grid of the current dungeon (set by DungeonGenerator), used to tell which room a point is in.
var _room_grid_origin: Vector3 = Vector3.ZERO
var _room_grid_size: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	PlayerData.player_died.connect(_on_player_died)
	PlayerData.health_changed.connect(_on_health_changed)
	OptionsMenu.apply_saved_settings()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		using_gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		using_gamepad = false


func _process(delta: float) -> void:
	if run_active and not get_tree().paused:
		run_time += delta


# --------------------------------------------------------------------------
# Scene flow
# --------------------------------------------------------------------------

func start_run() -> void:
	run_active = true
	in_tutorial = false
	run_scrap_collected = 0
	rooms_cleared = 0
	run_time = 0.0
	run_kills = 0
	run_best_combo = 0
	run_boss_defeated = false
	run_damage_taken = 0.0
	PlayerData.reset_for_run()
	_last_health = PlayerData.current_health
	run_started.emit()
	pending_message = "Depth %d  -  Find the exit teleporter!" % get_depth()
	if get_depth_level() > 0:
		pending_message += "\nThe tombs grow deadlier..."
	change_scene(dungeon_scene)


## Ends the current run. Success pays a bonus and goes one level deeper; failure loses part of
## the scrap found this run. Either way a score summary is prepared for the garage.
func end_run(success: bool, return_to_garage: bool = true) -> void:
	if run_active:
		ComboTracker.bank()
		run_active = false
		var lost := 0
		if success:
			PlayerData.add_scrap(config.run_success_bonus)
			run_scrap_collected += config.run_success_bonus
			pending_message = "Run complete! +%d scrap" % run_scrap_collected
		else:
			lost = mini(int(run_scrap_collected * config.death_scrap_penalty), PlayerData.scrap_currency)
			PlayerData.spend_scrap(lost)
			pending_message = "Wrecked! Lost %d scrap." % lost
		last_run_summary = _build_summary(success, lost)
		if success:
			PlayerData.runs_completed += 1
		run_ended.emit(success)
		PlayerData.save_game()
	if return_to_garage:
		go_to_garage()


func consume_run_summary() -> Dictionary:
	var summary := last_run_summary
	last_run_summary = {}
	return summary


func _build_summary(success: bool, scrap_lost: int) -> Dictionary:
	var depth := get_depth()
	var score := run_scrap_collected * config.score_per_scrap + run_kills * config.score_per_kill \
			+ rooms_cleared * config.score_per_room + run_best_combo * config.score_per_combo
	if run_boss_defeated:
		score += config.score_boss_bonus
	if success:
		# Faster runs score more; deeper runs are worth more.
		score += maxi(0, int((config.score_par_seconds - run_time) * config.score_per_second_under_par))
		score = int(score * (1.0 + config.score_depth_bonus * (depth - 1)))
	var new_best := score > PlayerData.best_score
	if new_best:
		PlayerData.best_score = score
	return {
		"success": success, "depth": depth, "time": run_time, "scrap": run_scrap_collected, "scrap_lost": scrap_lost,
		"kills": run_kills, "rooms": rooms_cleared, "best_combo": run_best_combo, "boss": run_boss_defeated,
		"damage": run_damage_taken, "score": score, "new_best": new_best, "best_score": PlayerData.best_score,
	}


# --------------------------------------------------------------------------
# Depth (difficulty) scaling
# --------------------------------------------------------------------------

## 0 on the first run; +1 for every successful run.
func get_depth_level() -> int:
	return PlayerData.runs_completed


## Shown to the player: Depth 1, 2, 3...
func get_depth() -> int:
	return get_depth_level() + 1


func enemy_health_multiplier() -> float:
	return 1.0 + config.health_per_depth * get_depth_level()


func enemy_damage_multiplier() -> float:
	return 1.0 + config.damage_per_depth * get_depth_level()


func enemy_speed_multiplier() -> float:
	return 1.0 + minf(config.speed_per_depth * get_depth_level(), config.max_speed_bonus)


func enemy_fire_cooldown_multiplier() -> float:
	return maxf(1.0 - config.fire_rate_per_depth * get_depth_level(), config.min_fire_cooldown_factor)


func extra_enemies_per_wave() -> int:
	return mini(get_depth_level() / 2, config.max_extra_enemies_per_wave)


func scrap_multiplier() -> float:
	return 1.0 + config.scrap_per_depth * get_depth_level()


func set_room_grid(origin: Vector3, cell_size: float) -> void:
	_room_grid_origin = origin
	_room_grid_size = cell_size


## True when both points are in the same dungeon room. Outside a generated dungeon (garage,
## tutorial, test scenes) it falls back to "within 80 m".
func same_room(a: Vector3, b: Vector3) -> bool:
	if _room_grid_size <= 0.0:
		return a.distance_to(b) <= 80.0
	return _room_cell(a) == _room_cell(b)


func _room_cell(point: Vector3) -> Vector2i:
	var local := point - _room_grid_origin
	return Vector2i(roundi(local.x / _room_grid_size), roundi(local.z / _room_grid_size))


## Picks which boss guards this run's exit: random, but never the same one twice in a row.
func pick_boss_index(count: int) -> int:
	if count <= 1:
		return 0
	var index := randi_range(0, count - 1)
	while index == _last_boss_index:
		index = randi_range(0, count - 1)
	_last_boss_index = index
	return index


func go_to_garage() -> void:
	in_tutorial = false
	PlayerData.heal_full()
	change_scene(garage_scene)


func go_to_main_menu() -> void:
	if run_active:
		end_run(false, false)
	in_tutorial = false
	PlayerData.save_game()
	change_scene(main_menu_scene)


func start_tutorial() -> void:
	run_active = false
	in_tutorial = true
	PlayerData.reset_for_run()
	change_scene(tutorial_scene)


func complete_tutorial() -> void:
	PlayerData.tutorial_completed = true
	PlayerData.save_game()
	pending_message = "Tutorial complete! Welcome to the Garage."
	go_to_garage()


func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("GameManager: scene '%s' not found. Check the scene paths on GameManager.tscn." % path)
		return
	get_tree().paused = false
	_room_grid_size = 0.0
	get_tree().change_scene_to_file.call_deferred(path)


func quit_game() -> void:
	PlayerData.save_game()
	get_tree().quit()


# --------------------------------------------------------------------------
# Run bookkeeping
# --------------------------------------------------------------------------

func add_run_scrap(amount: int) -> void:
	PlayerData.add_scrap(amount)
	if run_active:
		run_scrap_collected += amount


func register_room_cleared() -> void:
	rooms_cleared += 1
	rooms_cleared_changed.emit(rooms_cleared)


func register_kill() -> void:
	if run_active:
		run_kills += 1


func register_combo(multiplier: int) -> void:
	if run_active:
		run_best_combo = maxi(run_best_combo, multiplier)


func register_boss_defeated() -> void:
	if run_active:
		run_boss_defeated = true


func _on_health_changed(current: float, _maximum: float) -> void:
	if run_active and current < _last_health:
		run_damage_taken += _last_health - current
	_last_health = current


func _on_player_died() -> void:
	show_message("WRECKED!", config.death_return_delay)
	get_tree().create_timer(config.death_return_delay, false).timeout.connect(_after_death)


func _after_death() -> void:
	if in_tutorial:
		PlayerData.reset_for_run()
		change_scene(tutorial_scene)
	elif run_active:
		end_run(false)
	else:
		PlayerData.heal_full()
		get_tree().reload_current_scene.call_deferred()


# --------------------------------------------------------------------------
# Messages / shared helpers
# --------------------------------------------------------------------------

func show_message(text: String, duration: float = 2.5) -> void:
	message_requested.emit(text, duration)


func consume_pending_message() -> String:
	var message := pending_message
	pending_message = ""
	return message


## Plays a sound at a world position on a temporary player that frees itself.
func play_sfx_3d(stream: AudioStream, position: Vector3, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = get_sfx_bus()
	scene_root.add_child(player)
	player.global_position = position
	player.finished.connect(player.queue_free)
	player.play()


## Instantiates an effect scene (particles, decals...) at a world position.
func spawn_effect(effect_scene: PackedScene, position: Vector3) -> Node3D:
	if effect_scene == null:
		return null
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return null
	var effect := effect_scene.instantiate() as Node3D
	if effect == null:
		return null
	scene_root.add_child(effect)
	effect.global_position = position
	return effect


func get_sfx_bus() -> StringName:
	return &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
