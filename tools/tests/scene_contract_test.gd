extends RefCounted
## Checks that the hand-authored scenes and resources still provide what the scripts expect.
## run_tests.gd runs this before the playtest, because a missing reference explains most failures.

const ACTIONS: Array[String] = ["accelerate", "brake", "steer_left", "steer_right", "drift", "boost",
	"fire_main", "fire_rocket", "interact", "toggle_shop", "pause"]

var failures: int = 0


## Returns the number of failed checks.
func run() -> int:
	print("== Scene contracts")
	_check_project()
	_check_player()
	_check_projectiles()
	_check_ui()
	_check_levels()
	return failures


func _check(condition: bool, what: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + what)
	if not condition:
		failures += 1


## True when every named property of `node` is assigned.
func _has_all(node: Object, properties: Array) -> bool:
	var complete := true
	for property in properties:
		var value: Variant = node.get(property)
		if value == null or (value is String and value == ""):
			printerr("    %s: '%s' is not assigned" % [node, property])
			complete = false
	return complete


func _open(path: String) -> Node:
	return (load(path) as PackedScene).instantiate()


func _check_project() -> void:
	var bound := ACTIONS.all(func(action: String) -> bool:
		return InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty())
	_check(bound, "every input action is bound in the project settings")

	var stats := PlayerData.base_stats
	_check(stats != null, "PlayerData has base stats")
	if stats != null:
		var names := stats.get_stat_names()
		var mirrored := Array(names).all(func(stat: String) -> bool: return stat in PlayerData)
		_check(names.size() > 0 and mirrored, "every base stat has a runtime variable on PlayerData")
		var unknown: Array[String] = []
		for item in UpgradeResource.load_folder("res://data/upgrades"):
			if item.target_stat != "none" and not names.has(item.target_stat):
				unknown.append(item.get_id())
		_check(unknown.is_empty(), "upgrades only change known stats %s" % [unknown])

	_check(GameManager.config != null, "GameManager has a run config")
	var scenes := [GameManager.main_menu_scene, GameManager.garage_scene, GameManager.dungeon_scene, GameManager.tutorial_scene]
	_check(scenes.all(func(path: String) -> bool: return ResourceLoader.exists(path)), "GameManager scene paths exist")

	var surfaces := ["stone", "metal", "oil", "rubble"]
	_check(surfaces.all(func(preset: String) -> bool: return SurfaceProfile.from_preset(preset) != null), "surface presets load")


func _check_player() -> void:
	var car := _open("res://scenes/player/PlayerVehicle.tscn") as PlayerVehicle
	_check(_has_all(car, ["visual_root", "mounts_root", "model", "boost", "drift", "air", "overspeed_timer", "respawn", "hazard_sensor", "invulnerability_timer", "visual_state", "main_gun", "rocket_launcher", "roof_turret",
			"engine_audio", "default_surface"]), "player references")
	_check(car.boost != null and _is_physics_one_shot(car.boost.regen_delay), "boost refill delay is a one-shot timer on the physics tick")
	_check(car.boost != null and car.boost.active_changed.is_connected(car.get_node("VisualRoot/BoostFlame").set_emitting),
			"boost flame follows the boost")
	_check(car.model != null and car.model.front_wheels.size() == 2 and car.model.rear_wheels.size() == 2, "player wheels")
	_check(_is_physics_one_shot(car.overspeed_timer), "overspeed grace is a one-shot timer on the physics tick")
	_check(_drift_effects_wired(car), "drift smoke and sparks follow the drift")
	_check(_respawn_wired(car), "respawn timers and signals are wired to the buggy")
	_check(car.hazard_sensor != null and car.hazard_sensor.collision_mask & 32 != 0 and car.hazard_sensor.collision_layer == 0,
			"the hazard sensor watches the Triggers layer")
	var trap := _open("res://scenes/hazards/SpikeTrap.tscn")
	_check(trap.get_node("HurtArea").is_in_group("unsafe_ground"), "spike traps are never a respawn point")
	trap.free()
	_check(car.visual_state != null and ["RESET", "hidden", "blink"].all(car.visual_state.has_animation),
			"the buggy has its hidden and blink animations")
	_check(car.air != null and car.air.chassis == car.visual_root and car.air.landed.is_connected(car._on_air_landed),
			"air control tilts the chassis and reports landings to the buggy")
	_check(_sparks_share_material(car), "both spark emitters use the drift's own spark material")
	for mount: WeaponMount in [car.main_gun, car.rocket_launcher, car.roof_turret]:
		_check(mount != null and _has_all(mount, ["weapon", "muzzle", "audio_player"]), "%s weapon setup" % (mount.name if mount != null else "?"))
	var turret := car.roof_turret
	_check(turret != null and turret.detection_area != null and _sphere_is_local(turret.detection_area), "turret detection sphere is its own copy")
	_check(car.rocket_launcher is RocketLauncher and (car.rocket_launcher as RocketLauncher).fire_action == &"fire_rocket"
			and not (car.rocket_launcher as RocketLauncher).hold_to_fire, "rocket launcher fires once per press of its own action")
	var homeless: Array[String] = []
	for item in UpgradeResource.load_folder("res://data/upgrades"):
		if item.visual_scene != null and car.mounts_root.get_node_or_null(item.visual_attach_point) == null:
			homeless.append(item.get_id())
	_check(homeless.is_empty(), "every upgrade part has an attach point on the car %s" % [homeless])
	car.free()


func _is_physics_one_shot(timer: Timer) -> bool:
	return timer != null and timer.one_shot and timer.process_callback == Timer.TIMER_PROCESS_PHYSICS


func _respawn_wired(car: PlayerVehicle) -> bool:
	var respawn := car.respawn
	if respawn == null or not _is_physics_one_shot(respawn.delay_timer) or not _is_physics_one_shot(car.invulnerability_timer):
		return false
	return respawn.started.is_connected(car._on_respawn_started) and respawn.finished.is_connected(car._on_respawn_finished) 			and respawn.delay_timer.timeout.is_connected(respawn._on_delay_timeout) 			and car.invulnerability_timer.timeout.is_connected(car._on_invulnerability_ended)


func _drift_effects_wired(car: PlayerVehicle) -> bool:
	if car.drift == null:
		return false
	for emitter in ["DriftSmokeL", "DriftSmokeR", "DriftSparksL", "DriftSparksR"]:
		if not car.drift.active_changed.is_connected(car.get_node("VisualRoot/" + emitter).set_emitting):
			return false
	return true


## The drift recolours one material, so both emitters must use it and each car needs its own copy.
func _sparks_share_material(car: PlayerVehicle) -> bool:
	if car.drift == null or car.drift.spark_material == null or not car.drift.spark_material.resource_local_to_scene:
		return false
	for emitter in ["DriftSparksL", "DriftSparksR"]:
		if (car.get_node("VisualRoot/" + emitter) as GPUParticles3D).process_material != car.drift.spark_material:
			return false
	return true


func _check_projectiles() -> void:
	for path in ["res://scenes/projectiles/Rocket.tscn", "res://scenes/projectiles/MortarShell.tscn"]:
		var shell := _open(path) as Rocket
		var area := shell.get_node_or_null("SplashArea") as Area3D
		_check(shell.explode_on_expire and area != null and _sphere_is_local(area), "%s explodes on expiry with its own blast sphere" % path.get_file())
		shell.free()


func _sphere_is_local(area: Area3D) -> bool:
	for child in area.get_children():
		var shape := child as CollisionShape3D
		if shape != null and shape.shape is SphereShape3D:
			return shape.shape.resource_local_to_scene
	return false


func _check_ui() -> void:
	var contracts := {
		"HUD": ["health_bar", "health_label", "boost_bar", "scrap_label", "speed_label", "message_label", "drift_label",
				"weapon_label", "combo_panel", "combo_label", "combo_detail_label", "combo_bar"],
		"ShopUI": ["tab_container", "scrap_label", "feedback_label", "close_button", "tab_scene", "row_scene"],
		"ShopRow": ["icon_rect", "name_label", "description_label", "effect_label", "tier_label", "buy_button"],
		"ShopTab": ["list", "empty_label"],
		"LoadoutRow": ["title_label", "previous_button", "next_button", "name_label", "status_label"],
		"RunSummary": ["title_label", "subtitle_label", "stats_grid", "score_label", "best_label", "continue_button",
				"name_template", "value_template"],
		"OptionsMenu": ["master_slider", "music_slider", "sfx_slider", "back_button"],
		"PauseMenu": ["panel", "resume_button", "options_button", "abandon_button", "main_menu_button", "options_menu"],
	}
	for scene_name in contracts:
		var node := _open("res://scenes/ui/%s.tscn" % scene_name)
		_check(_has_all(node, contracts[scene_name]), scene_name + " references")
		node.free()
	var menu := _open("res://scenes/ui/MainMenu.tscn")
	var panel := menu.get("loadout_panel") as LoadoutPanel
	_check(panel != null and _has_all(panel, ["rows_box", "reset_button", "row_scene"]), "main menu loadout panel")
	menu.free()


## True when the level has its buggy in the scene, with the camera and HUD pointed at it.
func _follows_player(level: Node) -> bool:
	var car := level.get_node_or_null("PlayerVehicle") as PlayerVehicle
	var camera := level.get_node_or_null("IsometricCamera")
	var hud := level.get_node_or_null("HUD")
	return car != null and camera != null and hud != null and camera.get("target") == car and hud.get("player") == car


func _check_levels() -> void:
	var garage := _open("res://scenes/garage/GarageHub.tscn")
	_check(_has_all(garage, ["shop_ui", "shop_zone", "prompt_label", "player", "run_summary"]), "garage references")
	_check(_follows_player(garage), "garage camera and HUD are wired to the buggy")
	garage.free()
	var base := _open("res://scenes/test/TestBase.tscn")
	_check(_follows_player(base) and _has_all(base.get_node("Scenario"), ["scenario"])
			and _has_all(base.get_node("DebugOverlay"), ["player", "label"]), "test base scene references")
	base.free()
	var tutorial := _open("res://scenes/world/TutorialLevel.tscn")
	_check(_follows_player(tutorial), "tutorial camera and HUD are wired to the buggy")
	var complete := _has_all(tutorial, ["player", "drift_gate", "crate_gate", "target_gate", "crates_root", "dummies_root", "teleporter"])
	_check(complete, "tutorial references")
	if complete:
		var gates := ["drift_gate", "crate_gate", "target_gate"]
		_check(gates.all(func(gate: String) -> bool: return (tutorial.get(gate) as Door).start_locked), "tutorial gates start locked")
		var teleporter := tutorial.get("teleporter") as Teleporter
		_check(not teleporter.active and teleporter.destination == Teleporter.Destination.TUTORIAL_COMPLETE,
				"tutorial teleporter starts offline and finishes the tutorial")
	tutorial.free()
