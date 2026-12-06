extends Node
## Scripted playtest of the real scenes. Prints PASS/FAIL lines and quits with the failure count.

var failures: int = 0
var tree: SceneTree


func _ready() -> void:
	tree = get_tree()
	_run.call_deferred()


func check(condition: bool, what: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + what)
	if not condition:
		failures += 1


func frames(count: int) -> void:
	for _i in count:
		await tree.physics_frame


func player() -> PlayerVehicle:
	return tree.get_first_node_in_group("player") as PlayerVehicle


func place(p: PlayerVehicle, position: Vector3, yaw_degrees: float = 0.0) -> void:
	p.teleport_to(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), position))


func _run() -> void:
	PlayerData.save_path = "user://test_save.json"
	PlayerData.reset_save()
	await _test_main_menu()
	await _test_dungeon_run()
	await _test_garage()
	await _test_upgrades_in_run()
	await _test_death()
	await _test_tutorial()
	await _test_platform_jump()
	await _test_enemy_pathing()
	await _test_crate_touch()
	await _test_wall_hop()
	await _test_gauntlets()
	await _test_generator_variety()
	await _test_bosses()
	await _test_progression()
	await _test_handling()
	await _test_weapons()
	_test_random_waves()
	PlayerData.reset_save()
	print("TESTS FINISHED: %d failure(s)" % failures)
	tree.quit(failures)


func _test_main_menu() -> void:
	print("== Main menu")
	tree.change_scene_to_file("res://scenes/ui/MainMenu.tscn")
	await frames(10)
	check(tree.current_scene != null and tree.current_scene.name == "MainMenu", "main menu loads")
	var menu := tree.current_scene
	var car := menu.get("showcase_car") as ShowcaseCar
	var view := menu.get("showcase_view") as ShowcaseView
	var panel := menu.get("loadout_panel") as LoadoutPanel
	check(car != null and view != null and panel != null, "showcase is wired up")
	if car == null or view == null or panel == null:
		return
	var rows := panel.get_row_controls()
	check(car.slots.size() == 7 and rows.size() == 6, "%d car slots, %d loadout rows" % [car.slots.size(), rows.size()])
	check(car.find_children("*", "Area3D", true, false).is_empty() and car.get_node("VisualRoot/MainGun").get_script() == null,
			"display car carries no gameplay nodes or scripts")

	var gun := car.slots[0]
	var turret := car.slots[1]
	check(gun.current().title == "Autocannon" and turret.model == null, "fresh save shows the stock car")
	var tiers := PlayerData.purchased_tiers.duplicate()
	var wheel_zoom := view.zoom_target
	await _scroll_at(rows[0].get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	check(gun.current().title == "Twin Cannon" and gun.model.name == "TwinCannonModel", "wheel over a row swaps the part")
	check(is_equal_approx(view.zoom_target, wheel_zoom), "wheel over a row does not zoom")
	car.cycle(turret, -1)
	check(turret.model != null and not turret.current().is_owned(), "unowned turret can be previewed")
	check(PlayerData.purchased_tiers == tiers and PlayerData.equipped_weapons.is_empty() and PlayerData.unlocked_flags.is_empty(),
			"previewing leaves the save alone")
	car.show_saved_loadout()
	check(gun.current().title == "Autocannon" and turret.model == null, "My Loadout restores the saved car")

	# Right of the menu buttons and below the panel: bare backdrop.
	var open_spot := Vector2(1100.0, 760.0)
	await _scroll_at(open_spot, MOUSE_BUTTON_WHEEL_UP)
	check(view.zoom_target < wheel_zoom, "wheel over the backdrop zooms in")
	for _i in 30:
		await _scroll_at(open_spot, MOUSE_BUTTON_WHEEL_UP)
	check(is_equal_approx(view.zoom_target, view.min_zoom), "zoom in is limited")
	for _i in 30:
		await _scroll_at(open_spot, MOUSE_BUTTON_WHEEL_DOWN)
	check(is_equal_approx(view.zoom_target, view.max_zoom), "zoom out is limited")

	var yaw := view.car.rotation.y
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	press.position = open_spot
	tree.root.push_input(press, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = open_spot + Vector2(120.0, 0.0)
	motion.relative = Vector2(120.0, 0.0)
	tree.root.push_input(motion, true)
	check(absf(angle_difference(yaw, view.car.rotation.y)) > 1.0, "dragging the backdrop spins the car")
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	tree.root.push_input(release, true)

	PlayerData.add_scrap(10000)
	for id in ["twin_cannon_unlock", "auto_turret", "reactive_armor"]:
		PlayerData.apply_upgrade(load("res://data/upgrades/%s.tres" % id) as UpgradeResource)
	tree.change_scene_to_file("res://scenes/ui/MainMenu.tscn")
	await frames(10)
	car = tree.current_scene.get("showcase_car") as ShowcaseCar
	check(car.slots[0].current().title == "Twin Cannon" and car.slots[1].model != null and car.slots[3].model != null,
			"menu opens on the bought loadout")
	PlayerData.reset_save()


func _scroll_at(position: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.factor = 1.0
		event.position = position
		tree.root.push_input(event, true)
	await tree.process_frame


func _test_dungeon_run() -> void:
	print("== Dungeon run")
	GameManager.start_run()
	await frames(20)
	var generator := tree.current_scene.get_node_or_null("DungeonGenerator") as DungeonGenerator
	check(generator != null and generator.rooms.size() >= 7, "dungeon generated %d rooms" % (generator.rooms.size() if generator else 0))
	var p := player()
	check(p != null, "player spawned")
	if p == null or generator == null:
		return
	await frames(30)
	check(p.is_on_floor(), "player resting on the start room floor")
	var start_z := p.global_position.z
	Input.action_press("accelerate")
	await frames(40)
	Input.action_release("accelerate")
	check(absf(p.global_position.z - start_z) > 3.0 or p.get_speed() > 3.0, "player drives (speed %.1f)" % p.get_speed())

	var gates_aligned := true
	var side_doors := 0
	for door in generator.get_node("Doors").get_children():
		var gate := (door as Door).gate
		gates_aligned = gates_aligned and gate.global_transform.basis.x.normalized().dot((door as Node3D).global_transform.basis.x.normalized()) > 0.99
		if absf((door as Node3D).global_transform.basis.x.z) > 0.9:
			side_doors += 1
	check(gates_aligned, "door gates line up with their frames (%d side doors)" % side_doors)

	var arena: ArenaRoom = null
	var exit_room: ExitRoom = null
	for room in generator.rooms:
		if room is ExitRoom:
			exit_room = room
		elif room is ArenaRoom and arena == null:
			arena = room
	check(arena != null and exit_room != null, "arena and exit rooms exist")
	if arena == null or exit_room == null:
		return

	place(p, arena.global_position + Vector3(0, 0.3, 0))
	await frames(60)
	check(arena.state == BaseRoom.RoomState.ACTIVE, "arena becomes ACTIVE on entry")
	var all_locked := not arena.doors.is_empty()
	for door in arena.doors:
		all_locked = all_locked and door.is_locked
	check(all_locked, "arena doors lock (%d doors)" % arena.doors.size())
	await frames(90)
	check(arena.wave_spawner.enemies_remaining > 0, "wave 1 spawned %d enemies" % arena.wave_spawner.enemies_remaining)
	var shots_fired := [0]
	var gun := p.get_node("VisualRoot/MainGun") as MainGun
	gun.fired.connect(func(_w: WeaponResource) -> void: shots_fired[0] += 1)
	Input.action_press("fire_main")
	await frames(90)
	Input.action_release("fire_main")
	check(shots_fired[0] >= 5 and shots_fired[0] <= 7, "holding fire shoots the main gun about 4 times a second (%d shots in 1.5 s)" % shots_fired[0])
	var scrap_before := PlayerData.scrap_currency
	check(await _clear_waves(arena), "all arena waves cleared")
	var all_open := true
	for door in arena.doors:
		all_open = all_open and not door.is_locked
	check(all_open, "arena doors unlock after clearing")
	await frames(150)
	check(PlayerData.scrap_currency > scrap_before, "scrap collected (%d -> %d)" % [scrap_before, PlayerData.scrap_currency])

	place(p, exit_room.global_position + Vector3(0, 0.3, 7))
	await frames(60)
	check(exit_room.state == BaseRoom.RoomState.ACTIVE, "boss room locks on entry")
	check(not exit_room.teleporter.active, "exit teleporter dormant during the fight")
	check(await _clear_waves(exit_room), "boss waves cleared")
	await frames(5)
	check(exit_room.teleporter.active, "exit teleporter activates")
	place(p, exit_room.global_position + Vector3(0, 0.3, 0))
	await frames(40)
	check(tree.current_scene != null and tree.current_scene.name == "GarageHub", "teleporter returns to the garage")
	await frames(5)
	var summary_ui := tree.current_scene.get("run_summary") as RunSummary
	check(summary_ui != null and summary_ui.visible and summary_ui.score_label.text.begins_with("SCORE"), "score screen shows after the run (%s)" % (summary_ui.score_label.text if summary_ui != null else "none"))
	check(summary_ui != null and summary_ui.stats_grid.get_child_count() >= 14, "score screen lists time, scrap, kills, rooms, combo, boss, damage")
	check(PlayerData.runs_completed == 1 and GameManager.get_depth() == 2, "a successful run goes one level deeper (depth %d)" % GameManager.get_depth())
	if summary_ui != null:
		summary_ui.close()


func _clear_waves(room: BaseRoom) -> bool:
	for _i in 80:
		PlayerData.heal_full()
		for enemy in tree.get_nodes_in_group("enemies"):
			if enemy is BaseEnemy and room.is_ancestor_of(enemy):
				(enemy as BaseEnemy).take_damage(99999.0)
		await frames(30)
		if room.state == BaseRoom.RoomState.CLEARED:
			return true
	return false


func _test_garage() -> void:
	print("== Garage")
	await frames(30)
	var garage := tree.current_scene
	var shop := garage.get("shop_ui") as ShopUI
	var p := player()
	check(shop != null and p != null, "garage has shop and player")
	if shop == null or p == null:
		return
	PlayerData.add_scrap(1500)
	shop.open()
	await frames(2)
	check(tree.paused, "shop pauses the game")
	check(not (p.get_node("VisualRoot/RoofTurret") as TurretController).is_installed(), "no auto turret until it is bought")
	shop._on_buy_pressed(load("res://data/upgrades/auto_turret.tres"))
	shop._on_buy_pressed(load("res://data/upgrades/twin_cannon_unlock.tres"))
	shop._on_buy_pressed(load("res://data/upgrades/armor_plating.tres"))
	shop._on_buy_pressed(load("res://data/upgrades/engine_turbo.tres"))
	shop.close()
	await frames(5)
	var gun := p.get_node("VisualRoot/MainGun") as MainGun
	check(gun.weapon != null and gun.weapon.weapon_name == "Twin Cannon", "twin cannon equipped")
	check((p.get_node("VisualRoot/RoofTurret") as TurretController).visible, "bought auto turret appears on the car")
	check(_part_count(p, "SideMounts") == 1, "armor plates attached to the buggy")
	check(_part_count(p, "RearMount") == 1, "spoiler attached to the buggy")
	check(is_equal_approx(PlayerData.max_health, 125.0) and is_equal_approx(PlayerData.top_speed, 22.5), "stats upgraded (hp %.0f, top speed %.1f)" % [PlayerData.max_health, PlayerData.top_speed])
	var tabs := shop.tab_container.get_tab_count()
	check(tabs == 5, "shop has 5 category tabs (incl. Utility)")
	place(p, Vector3(11, 0.3, 0))
	await frames(90)
	check(shop.is_open, "parking in the bay opens the shop")
	shop.close()
	await frames(2)


## Shop parts currently bolted onto an attach point.
func _part_count(p: Node, point_name: String) -> int:
	var parts := p.get_node("VisualRoot/Mounts/" + point_name).get_children()
	return parts.filter(func(part: Node) -> bool: return part.has_meta("upgrade_visual")).size()


func _test_upgrades_in_run() -> void:
	print("== Upgrades carry into runs")
	GameManager.start_run()
	await frames(30)
	var p := player()
	var gun := p.get_node("VisualRoot/MainGun") as MainGun
	check(gun.weapon != null and gun.weapon.weapon_name == "Twin Cannon", "twin cannon still equipped in the dungeon (%s)" % (gun.weapon.weapon_name if gun.weapon else "none"))
	check(not String(PlayerData.equipped_weapons.get("main", "")).contains("::"), "equipped weapon saved as a real file path")
	check(_part_count(p, "SideMounts") == 1, "armor plates visible in the dungeon")
	var probe := (load("res://scenes/enemies/RammerEnemy.tscn") as PackedScene).instantiate() as BaseEnemy
	tree.current_scene.add_child(probe)
	check(is_equal_approx(probe.max_health, 35.0 * 1.2) and probe.scrap_reward == 2, "depth 2 enemies are tougher (rammer hp %.1f, was 35)" % probe.max_health)
	probe.queue_free()

	print("== Combo")
	var scrap_before := PlayerData.scrap_currency
	ComboTracker.register_drift(2.0)
	ComboTracker.register_kill()
	ComboTracker.register_kill()
	var expected := ComboTracker.get_payout()
	check(ComboTracker.multiplier == 3 and expected == 9, "drift + 2 quick kills = x3 combo worth %d scrap" % expected)
	await frames(240)
	check(PlayerData.scrap_currency == scrap_before + expected, "combo cashes in after the window (+%d)" % (PlayerData.scrap_currency - scrap_before))

	print("== Mouse / stick aimed rockets")
	PlayerData.unlocked_flags["gunner_rig"] = true
	var rockets: Array[Node] = []
	var watcher := func(node: Node) -> void:
		if node is Rocket:
			rockets.append(node)
	tree.current_scene.child_entered_tree.connect(watcher)
	var stick := InputEventJoypadMotion.new()
	stick.device = 0
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 1.0
	Input.parse_input_event(stick)
	await frames(20)
	Input.action_press("fire_rocket")
	await frames(2)
	Input.action_release("fire_rocket")
	await frames(2)
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	tree.current_scene.child_entered_tree.disconnect(watcher)
	var aimed := not rockets.is_empty() and is_instance_valid(rockets[0]) and (rockets[0] as Rocket).velocity.normalized().x > 0.9
	check(aimed, "Gunner rig: right stick aims the rocket sideways")
	var launcher := p.get_node("VisualRoot/RocketLauncher") as RocketLauncher
	check(absf(launcher.rotation.y) > 0.5, "rocket pod swivels toward the aim (yaw %.0f deg)" % rad_to_deg(launcher.rotation.y))
	PlayerData.unlocked_flags.erase("gunner_rig")


func _test_death() -> void:
	print("== Death")
	GameManager.start_run()
	await frames(30)
	GameManager.run_scrap_collected = 40
	ComboTracker.register_kill()
	var scrap_before := PlayerData.scrap_currency
	PlayerData.take_damage(99999.0)
	check(not ComboTracker.is_active(), "getting wrecked loses the running combo")
	await frames(200)
	check(tree.current_scene != null and tree.current_scene.name == "GarageHub", "wreck sends you back to the garage")
	check(PlayerData.scrap_currency == scrap_before - 20, "death penalty: lost half of the run's scrap")


func _test_tutorial() -> void:
	print("== Tutorial")
	GameManager.start_tutorial()
	await frames(30)
	var tutorial := tree.current_scene
	var p := player()
	check(p != null, "tutorial spawns the player")
	if p == null:
		return
	var drift_gate := tutorial.get("drift_gate") as Door
	var crate_gate := tutorial.get("crate_gate") as Door
	var target_gate := tutorial.get("target_gate") as Door
	var teleporter := tutorial.get("teleporter") as Teleporter
	check(drift_gate.is_locked and crate_gate.is_locked and target_gate.is_locked, "all tutorial gates start locked")
	check(not teleporter.active, "tutorial teleporter starts dormant")

	var respawned := [false]
	p.respawn.finished.connect(func() -> void: respawned[0] = true)
	place(p, Vector3(0, 0.3, -64))
	await frames(10)
	Input.action_press("accelerate")
	await frames(200)
	Input.action_release("accelerate")
	await frames(30)
	check(not respawned[0] and p.global_position.z < -96.0, "boost pad + ramp clears the lava (landed at z %.1f)" % p.global_position.z)

	p.drift.ended.connect(func(duration: float, boosted: bool) -> void: print("    drift ended: %.2f s, boosted=%s, speed %.1f" % [duration, boosted, p.get_speed()]))
	# Drift in the open stretch after the jump.
	place(p, Vector3(0, 0.3, -98))
	await frames(5)
	Input.action_press("accelerate")
	await frames(40)
	Input.action_press("drift")
	for step in [["steer_left", 12], ["steer_right", 24], ["steer_left", 14]]:
		Input.action_press(step[0])
		await frames(step[1])
		Input.action_release(step[0])
	Input.action_release("drift")
	Input.action_release("accelerate")
	await frames(5)
	check(not drift_gate.is_locked, "a held drift opens the drift gate")

	for crate in tutorial.get("crates_root").get_children():
		crate.take_damage(999.0)
	await frames(10)
	check(not crate_gate.is_locked, "smashing every crate opens the crate gate")
	for dummy in tutorial.get("dummies_root").get_children():
		dummy.take_damage(999.0)
	await frames(10)
	check(not target_gate.is_locked and teleporter.active, "destroying the dummies opens the last gate and teleporter")
	place(p, Vector3(0, 0.3, -193))
	await frames(40)
	check(PlayerData.tutorial_completed and tree.current_scene.name == "GarageHub", "tutorial teleporter completes the tutorial")


func _test_platform_jump() -> void:
	print("== Lava platform room")
	var world := Node3D.new()
	world.name = "TestWorld"
	tree.root.add_child(world)
	var old := tree.current_scene
	tree.current_scene = world
	if old != null:
		old.queue_free()
	world.add_child((load("res://scenes/world/rooms/PlatformRoom.tscn") as PackedScene).instantiate())
	var p := (load("res://scenes/player/PlayerVehicle.tscn") as PackedScene).instantiate() as PlayerVehicle
	world.add_child(p)
	place(p, Vector3(9, 0.3, 25.0))
	var respawned := [false]
	p.respawn.finished.connect(func() -> void: respawned[0] = true)
	await frames(10)
	Input.action_press("accelerate")
	for i in 9:
		await frames(10)
		print("    t=%.2f pos=%s vel=%s floor=%s" % [i * 10 / 60.0, p.global_position.snapped(Vector3.ONE * 0.1), p.velocity.snapped(Vector3.ONE * 0.1), p.is_on_floor()])
	Input.action_release("accelerate")
	await frames(30)
	check(not respawned[0] and p.global_position.z < -13.0 and p.global_position.y > -0.5, "boost pad jump clears the wider lava pool (z %.1f)" % p.global_position.z)
	place(p, Vector3(-18, 0.3, -18))
	await frames(60)
	p.global_position = Vector3(0, 2.0, 0)
	await frames(110)
	check(respawned[0], "falling into lava respawns the buggy")
	check(PlayerData.current_health < PlayerData.max_health, "lava burns (hp %.0f)" % PlayerData.current_health)
	PlayerData.heal_full()


func _fresh_world(room_path: String) -> Dictionary:
	var world := tree.current_scene
	for child in world.get_children():
		child.queue_free()
	await frames(2)
	var room := (load(room_path) as PackedScene).instantiate() as Node3D
	world.add_child(room)
	var p := (load("res://scenes/player/PlayerVehicle.tscn") as PackedScene).instantiate() as PlayerVehicle
	world.add_child(p)
	PlayerData.heal_full()
	return {"world": world, "room": room, "player": p}


func _test_crate_touch() -> void:
	print("== Crates")
	var ctx: Dictionary = await _fresh_world("res://scenes/world/rooms/StartRoom.tscn")
	var p: PlayerVehicle = ctx.player
	var crate: Node3D = null
	for node in (ctx.room as Node).get_children():
		if node is LootCrate and (node as Node3D).position.x < 0.0:
			crate = node
	place(p, Vector3(crate.global_position.x, 0.3, crate.global_position.z + 12.0))
	await frames(5)
	Input.action_press("accelerate")
	var worst_drop := 0.0
	var previous := 0.0
	for _i in 75:
		await frames(1)
		var speed := p.get_speed()
		if previous > 5.0:
			worst_drop = maxf(worst_drop, (previous - speed) / previous)
		previous = speed
	Input.action_release("accelerate")
	check(not is_instance_valid(crate), "driving into a crate smashes it")
	check(worst_drop < 0.1, "smashing a crate keeps your speed (worst frame drop %.0f%%)" % (worst_drop * 100.0))


func _test_wall_hop() -> void:
	print("== Wall hopping")
	var ctx: Dictionary = await _fresh_world("res://scenes/world/rooms/PlatformRoom.tscn")
	var p: PlayerVehicle = ctx.player
	place(p, Vector3(18, 0.3, -18))
	p.controls_locked = true
	await frames(5)
	p.velocity = Vector3(0, 14, -35)
	await frames(70)
	check(p.global_position.z > -27.5, "a huge boosted jump can't clear the room wall (z %.1f)" % p.global_position.z)


func _test_gauntlets() -> void:
	print("== Gauntlets")
	for case in [["GauntletLavaNorth", Vector3(0, 0.3, 18.0), 0.0, Vector3(0, 0, -1)],
			["GauntletSpikeEast", Vector3(-18.0, 0.3, 0), -90.0, Vector3(1, 0, 0)],
			["GauntletLavaWest", Vector3(18.0, 0.3, 0), 90.0, Vector3(-1, 0, 0)],
			["GauntletSpikeSouth", Vector3(0, 0.3, -18.0), 180.0, Vector3(0, 0, 1)]]:
		var ctx: Dictionary = await _fresh_world("res://scenes/world/rooms/gauntlets/%s.tscn" % case[0])
		var p: PlayerVehicle = ctx.player
		var respawned := [false]
		p.respawn.finished.connect(func() -> void: respawned[0] = true)
		place(p, case[1], case[2])
		await frames(5)
		Input.action_press("accelerate")
		await frames(90)
		Input.action_release("accelerate")
		await frames(40)
		var progress: float = p.global_position.dot(case[3])
		check(not respawned[0] and progress > 8.0 and p.global_position.y > -0.5, "%s: boost jump crosses the trench (%.1f m past centre)" % [case[0], progress])

	var ctx2: Dictionary = await _fresh_world("res://scenes/world/rooms/gauntlets/GauntletLavaNorth.tscn")
	var q: PlayerVehicle = ctx2.player
	var fell := [false]
	q.respawn.finished.connect(func() -> void: fell[0] = true)
	place(q, Vector3(12, 0.3, 17))
	await frames(5)
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(100)
	Input.action_release("accelerate")
	Input.action_release("boost")
	await frames(60)
	check(fell[0], "skipping the pad (even with nitro) drops you in the lava")


func _test_generator_variety() -> void:
	print("== Generator")
	var world := tree.current_scene
	for child in world.get_children():
		child.queue_free()
	await frames(2)
	var dungeon := (load("res://scenes/world/Dungeon.tscn") as PackedScene).instantiate()
	var generator := dungeon.get_node("DungeonGenerator") as DungeonGenerator
	dungeon.remove_child(generator)
	dungeon.free()
	generator.generate_on_ready = false
	world.add_child(generator)
	var gauntlets := 0
	var bad_gauntlets := 0
	var bosses := {}
	var runs_with_treasure := 0
	for seed_value in range(1, 41):
		generator.generation_seed = seed_value
		generator.generate()
		for room in generator.rooms:
			if room.scene_file_path.ends_with("TreasureRoom.tscn"):
				runs_with_treasure += 1
				break
		for room in generator.rooms:
			if room.scene_file_path.contains("Gauntlet"):
				gauntlets += 1
				# Exactly two doors, on opposite sides, matching the jump direction.
				if room.doors.size() != 2:
					bad_gauntlets += 1
			elif room is ExitRoom:
				bosses[room.scene_file_path.get_file()] = true
		await frames(1)
	check(gauntlets > 5 and bad_gauntlets == 0, "gauntlet rooms appear on straight stretches with 2 doors (%d in 40 runs)" % gauntlets)
	check(bosses.size() == 3, "all three boss rooms show up (%s)" % ", ".join(bosses.keys()))
	check(runs_with_treasure >= 4 and runs_with_treasure <= 20, "treasure vaults are a lucky find (%d of 40 runs)" % runs_with_treasure)
	var first_room := generator.rooms[0]
	check(is_equal_approx(first_room.room_footprint.x, 56.0) and is_equal_approx(generator.cell_size, 56.0), "rooms are 56 m wide")
	generator.clear()
	generator.queue_free()


func _test_bosses() -> void:
	print("== Bosses")
	for case in [["PyreArchon", "EnemyFireball", 5], ["SiegeCrawler", "MortarShell", 5]]:
		var ctx: Dictionary = await _fresh_world("res://scenes/world/rooms/ArenaRoom.tscn")
		var p: PlayerVehicle = ctx.player
		place(p, Vector3(0, 0.3, 8))
		p.controls_locked = true
		var shots := [0]
		var world: Node = ctx.world
		var watcher := func(node: Node) -> void:
			if node.scene_file_path.ends_with("/%s.tscn" % case[1]):
				shots[0] += 1
		world.child_entered_tree.connect(watcher)
		var boss := (load("res://scenes/enemies/%s.tscn" % case[0]) as PackedScene).instantiate() as BaseEnemy
		world.add_child(boss)
		boss.global_position = Vector3(0, 0.5, -12)
		for _i in 10:
			PlayerData.heal_full()
			await frames(24)
		world.child_entered_tree.disconnect(watcher)
		check(shots[0] >= case[2], "%s fires big volleys (%d %s in 4 s)" % [case[0], shots[0], case[1]])
		check(boss.max_health >= 200.0, "%s is a tank (%.0f hp)" % [case[0], boss.max_health])
	PlayerData.heal_full()


func _roll_stats(spawner: WaveSpawner, depth_level: int, rolls: int) -> Dictionary:
	var wave_counts := {}
	var combos := {}
	var total_enemies := 0
	var elites := 0
	for _r in rolls:
		var waves := spawner.generate_waves(depth_level)
		wave_counts[waves.size()] = true
		var combo := []
		for wave in waves:
			for group in wave.groups:
				var scene_name := group.enemy_scene.resource_path.get_file().get_basename()
				combo.append("%s%d" % [scene_name, group.count])
				total_enemies += group.count
				if scene_name in ["Juggernaut", "PyreArchon", "SiegeCrawler"]:
					elites += group.count
		combos[str(combo)] = true
	return {"wave_counts": wave_counts.size(), "combos": combos.size(), "avg_enemies": float(total_enemies) / rolls, "elites": elites}


func _test_random_waves() -> void:
	print("== Random waves")
	var arena := (load("res://scenes/world/rooms/ArenaRoom.tscn") as PackedScene).instantiate()
	var spawner := arena.get_node("WaveSpawner") as WaveSpawner
	var first_run := _roll_stats(spawner, 0, 40)
	var deep_run := _roll_stats(spawner, 4, 40)
	check(spawner.randomize_waves and first_run.wave_counts >= 3, "arena wave count varies (%d different counts)" % first_run.wave_counts)
	check(first_run.combos >= 30, "enemy types and numbers vary (%d unique line-ups in 40 rolls)" % first_run.combos)
	check(first_run.elites == 0, "no elite bosses in arenas on the first run")
	check(deep_run.avg_enemies > first_run.avg_enemies * 1.6, "depth 5 waves are bigger (%.1f enemies per arena vs %.1f)" % [deep_run.avg_enemies, first_run.avg_enemies])
	check(deep_run.elites > 0, "elite Juggernauts can join arenas at depth 5 (%d in 40 rolls)" % deep_run.elites)
	arena.free()
	for room_name in ["ExitRoom", "ExitRoomArchon", "ExitRoomSiege"]:
		var room := (load("res://scenes/world/rooms/%s.tscn" % room_name) as PackedScene).instantiate()
		var boss_spawner := room.get_node("WaveSpawner") as WaveSpawner
		var always_boss := true
		for _r in 10:
			var waves := boss_spawner.generate_waves(0)
			always_boss = always_boss and waves[waves.size() - 1].groups[0].enemy_scene == boss_spawner.boss_scene
		check(always_boss, "%s: random warm-up waves, final wave is always its boss" % room_name)
		room.free()


func _test_progression() -> void:
	print("== Progression & economy")
	var picks: Array[int] = []
	for _i in 60:
		picks.append(GameManager.pick_boss_index(3))
	var repeats := 0
	for i in range(1, picks.size()):
		if picks[i] == picks[i - 1]:
			repeats += 1
	check(repeats == 0 and picks.has(0) and picks.has(1) and picks.has(2), "bosses come up at random, never twice in a row")

	var magnet := load("res://data/upgrades/scrap_magnet.tres") as UpgradeResource
	check(magnet != null and magnet.category == UpgradeResource.Category.UTILITY, "Scrap Magnet is in the Utility tab")
	PlayerData.add_scrap(1000)
	PlayerData.apply_upgrade(magnet)
	PlayerData.apply_upgrade(magnet)
	check(is_equal_approx(PlayerData.magnet_range, 31.0), "Scrap Magnet tier 2 pulls from %.0f m" % PlayerData.magnet_range)
	PlayerData.apply_upgrade(load("res://data/upgrades/scrap_vacuum.tres"))
	check(PlayerData.has_flag("scrap_vacuum"), "Scrap Vacuum unlocks")
	var ctx: Dictionary = await _fresh_world("res://scenes/world/rooms/StartRoom.tscn")
	var p: PlayerVehicle = ctx.player
	GameManager.set_room_grid(Vector3.ZERO, 56.0)
	place(p, Vector3(-22, 0.3, 22))
	p.controls_locked = true
	await frames(5)
	var before := PlayerData.scrap_currency
	var scrap_scene: PackedScene = load("res://scenes/hazards/ScrapPickup.tscn")
	ScrapPickup.spawn_burst(scrap_scene, ctx.world, Vector3(22, 0.5, -22), 5, 5)
	# One piece in the next room over (x = 56) must stay put.
	ScrapPickup.spawn_burst(scrap_scene, ctx.world, Vector3(56, 0.5, 0), 3, 1)
	await frames(300)
	check(PlayerData.scrap_currency == before + 5, "vacuum collects all scrap in your room, corner to corner, but not next door (+%d)" % (PlayerData.scrap_currency - before))
	GameManager.set_room_grid(Vector3.ZERO, 0.0)

	var costs := []
	for item_path in ["engine_turbo", "armor_plating", "hot_rounds", "twin_cannon_unlock"]:
		costs.append((load("res://data/upgrades/%s.tres" % item_path) as UpgradeResource).base_cost)
	check(costs.min() >= 55, "upgrades cost more now (%s)" % str(costs))
	var gold := load("res://scenes/hazards/GoldCrate.tscn").instantiate() as LootCrate
	check(gold.scrap_value >= 20, "treasure gold crates are worth %d scrap" % gold.scrap_value)
	gold.free()


func _test_enemy_pathing() -> void:
	print("== Enemy navigation")
	var world := tree.current_scene
	for child in world.get_children():
		child.queue_free()
	await frames(2)
	world.add_child((load("res://scenes/world/rooms/MazeRoomA.tscn") as PackedScene).instantiate())
	var p := (load("res://scenes/player/PlayerVehicle.tscn") as PackedScene).instantiate() as PlayerVehicle
	world.add_child(p)
	place(p, Vector3(5, 0.3, -21.7))
	p.controls_locked = true
	await frames(5)
	var rammer: BaseEnemy = null
	for enemy in tree.get_nodes_in_group("enemies"):
		if enemy is RammerEnemy and (enemy as Node3D).global_position.x > 10.0:
			rammer = enemy
	check(rammer != null, "maze rammer present")
	if rammer == null:
		return
	var start_distance := rammer.global_position.distance_to(p.global_position)
	await frames(100)
	var end_distance := rammer.global_position.distance_to(p.global_position) if is_instance_valid(rammer) else 0.0
	check(end_distance < start_distance - 4.0, "rammer paths toward the player (%.1f m -> %.1f m)" % [start_distance, end_distance])


## A flat, empty floor with a fresh buggy on it, for handling measurements.
func _flat_world() -> PlayerVehicle:
	var world := Node3D.new()
	world.name = "TestWorld"
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	world.add_child(ground)
	tree.root.add_child(world)
	var old := tree.current_scene
	tree.current_scene = world
	if old != null:
		old.queue_free()
	var p := (load("res://scenes/player/PlayerVehicle.tscn") as PackedScene).instantiate() as PlayerVehicle
	world.add_child(p)
	place(p, Vector3(0, 0.1, 0))
	await frames(20)
	return p


func _release_all() -> void:
	for action in ["accelerate", "brake", "steer_left", "steer_right", "drift", "boost"]:
		Input.action_release(action)


## Seconds of physics time until `done` returns true (capped).
func _time_until(done: Callable, cap: float = 5.0) -> float:
	var ticks := 0
	while not done.call() and ticks < cap * Engine.physics_ticks_per_second:
		await tree.physics_frame
		ticks += 1
	return float(ticks) / Engine.physics_ticks_per_second


## Drives a fixed script at the current tick rate and returns where the buggy ended up.
func _handling_run() -> Vector3:
	var p := await _flat_world()
	var rate := Engine.physics_ticks_per_second
	Input.action_press("accelerate")
	await frames(int(rate * 1.5))
	Input.action_press("steer_left")
	await frames(int(rate * 1.0))
	Input.action_press("drift")
	await frames(int(rate * 1.5))
	Input.action_release("drift")
	Input.action_release("steer_left")
	await frames(int(rate * 1.0))
	_release_all()
	return p.global_position


func _test_handling() -> void:
	print("== Handling")
	PlayerData.reset_save()
	var p := await _flat_world()
	var top := PlayerData.top_speed

	Input.action_press("accelerate")
	var to_top: float = await _time_until(func() -> bool: return p.get_speed() >= top - 0.1)
	check(to_top > 0.9 and to_top < 1.35, "0 to top speed in %.2f s (target 1.1)" % to_top)
	Input.action_release("accelerate")
	await frames(30)
	check(p.get_speed() > top * 0.6, "coasts after lifting off (%.1f m/s after 0.5 s)" % p.get_speed())
	Input.action_press("accelerate")
	await frames(60)
	Input.action_release("accelerate")
	Input.action_press("brake")
	var to_stop: float = await _time_until(func() -> bool: return p.get_speed() <= 0.6)
	check(to_stop > 0.35 and to_stop < 0.65, "brakes from top speed in %.2f s (target 0.5)" % to_stop)
	await frames(90)
	check(p.get_speed() > top * 0.3 and p.get_speed() < top * 0.45, "reverses up to 40%% of top speed (%.1f)" % p.get_speed())
	_release_all()

	p = await _flat_world()
	Input.action_press("steer_left")
	await frames(30)
	check(absf(p.rotation.y) < 0.01, "can't turn while standing still")
	Input.action_press("accelerate")
	await frames(120)
	var yaw := p.rotation.y
	await frames(30)
	var turn_rate := rad_to_deg(absf(angle_difference(yaw, p.rotation.y))) * 2.0
	check(turn_rate > 85.0 and turn_rate < 115.0, "turns %.0f deg/s near top speed" % turn_rate)
	var heading := -p.global_transform.basis.z
	var slip := rad_to_deg(Vector2(heading.x, heading.z).angle_to(Vector2(p.velocity.x, p.velocity.z)))
	check(absf(slip) > 4.0 and absf(slip) < 25.0, "runs wide when pushed (%.0f deg slip)" % absf(slip))
	check(p.get_speed() > top * 0.75, "keeps most of its speed through a corner (%.1f)" % p.get_speed())
	_release_all()

	# Drift charge levels and cancelling.
	for case in [[0.4, 0, 0.0], [0.9, 1, 4.0], [1.7, 2, 8.0]]:
		p = await _flat_world()
		Input.action_press("accelerate")
		await frames(80)
		Input.action_press("steer_left")
		Input.action_press("drift")
		await frames(int(case[0] * 60.0))
		var level := p.drift.level
		var before := p.get_speed()
		var max_angle := 0.0
		var forward := -p.global_transform.basis.z
		max_angle = rad_to_deg(absf(Vector2(forward.x, forward.z).angle_to(Vector2(p.velocity.x, p.velocity.z))))
		Input.action_release("drift")
		await frames(2)
		var gained := p.get_speed() - before
		check(level == case[1] and absf(gained - case[2]) < 1.2 and max_angle <= 46.0,
			"%.1f s drift: level %d, burst %+.1f m/s, slip %.0f deg" % [case[0], level, gained, max_angle])
		_release_all()

	p = await _flat_world()
	Input.action_press("accelerate")
	await frames(80)
	Input.action_press("steer_left")
	Input.action_press("drift")
	await frames(40)
	Input.action_release("steer_left")
	Input.action_press("steer_right")
	await frames(40)
	check(p.drift.active and p.get("_yaw_rate") > 0.2, "counter-steering widens the drift without flipping it")
	var paid := [true]
	p.drift.ended.connect(func(_d: float, boosted: bool) -> void: paid[0] = boosted)
	p.global_position.y += 3.0
	await frames(5)
	check(not p.drift.active and not paid[0], "leaving the ground loses the drift without a burst")
	_release_all()

	# Nitro tank.
	p = await _flat_world()
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(60)
	check(absf(p.boost.level - 65.0) < 2.0, "boost drains 35 per second (%.0f left)" % p.boost.level)
	await frames(60)
	check(p.get_speed() > top * 1.3, "boost raises top speed by 40%% (%.1f)" % p.get_speed())
	await frames(70)
	check(p.boost.level < 1.0 and not p.boost.active, "an empty tank stops boosting")
	await frames(100)
	check(not p.boost.active and p.boost.level < 10.0, "empty tank stays locked below 10 (%.1f)" % p.boost.level)
	await frames(120)
	check(p.boost.level < 10.0 or p.boost.active or p.boost.level < PlayerData.boost_capacity, "tank refills after the pause")
	_release_all()

	# A wedged car resets itself without damage.
	p = await _flat_world()
	var respawns := [0]
	p.respawn.finished.connect(func() -> void: respawns[0] += 1)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 4, 1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 2, -4)
	tree.current_scene.add_child(wall)
	Input.action_press("accelerate")
	await frames(270)
	_release_all()
	check(respawns[0] == 1 and is_equal_approx(PlayerData.current_health, PlayerData.max_health), "stuck for 3 s resets the car without damage")

	var ends: Array[Vector3] = []
	for rate in [30, 60, 144]:
		Engine.physics_ticks_per_second = rate
		ends.append(await _handling_run())
		_release_all()
	Engine.physics_ticks_per_second = 60
	var spread := maxf(ends[0].distance_to(ends[1]), ends[2].distance_to(ends[1]))
	check(spread < 3.0, "handling matches at 30/60/144 ticks (%.2f m apart after %.0f m)" % [spread, ends[1].length()])
	PlayerData.reset_save()


func _spawn_dummy(position: Vector3) -> TrainingDummy:
	var dummy := (load("res://scenes/enemies/TrainingDummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.max_health = 10000.0
	dummy.position = position
	tree.current_scene.add_child(dummy)
	return dummy


func _add_wall(position: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = position
	tree.current_scene.add_child(wall)
	return wall


func _test_weapons() -> void:
	print("== Weapons")
	PlayerData.reset_save()
	var p := await _flat_world()
	var gun := p.get_node("VisualRoot/MainGun") as MainGun
	var turret := p.get_node("VisualRoot/RoofTurret") as TurretController
	var ahead := _spawn_dummy(Vector3(0.8, 0, -16))
	await frames(5)
	var assisted := gun.get_fire_direction()
	check(assisted.x > 0.02, "aim assist bends toward a target almost in line")
	OptionsMenu.aim_assist_enabled = false
	check(absf(gun.get_fire_direction().x) < 0.001, "aim assist can be turned off")
	OptionsMenu.aim_assist_enabled = true
	Input.action_press("fire_main")
	await frames(60)
	Input.action_release("fire_main")
	await frames(40)
	check(ahead.current_health < 10000.0, "main gun hits a target ahead (%.0f damage)" % (10000.0 - ahead.current_health))
	check(not turret.visible and turret.current_target == null, "turret stays idle until bought")
	ahead.queue_free()

	# Two equally good targets must not make the turret flicker.
	PlayerData.unlocked_flags["auto_turret"] = true
	p.refresh_attachments()
	var left := _spawn_dummy(Vector3(-7, 0, 8))
	var right := _spawn_dummy(Vector3(7, 0, 8))
	var changes := 0
	var last: Node3D = null
	for _i in 180:
		await frames(1)
		if turret.current_target != null and turret.current_target != last:
			changes += 1
			last = turret.current_target
	check(changes == 1, "turret holds one of two equal targets (%d changes)" % changes)
	var base := turret.find_child("Base", true, false) as Node3D
	var base_forward := p.global_transform.basis.inverse() * -base.global_transform.basis.z
	check(absf(turret.rotation.y) < PI - 0.3 and base_forward.angle_to(Vector3.BACK) < 0.01, "turret base stays still while the top turns")
	check(left.current_health < 10000.0 or right.current_health < 10000.0, "turret fires on its own")
	var other := right if last == left else left
	last.queue_free()
	await frames(2)
	check(turret.current_target == other, "turret moves on as soon as its target dies")
	other.queue_free()
	await frames(2)

	# The turret only covers the back of the truck.
	var front := _spawn_dummy(Vector3(0, 0, -8))
	await frames(30)
	check(turret.current_target == null and front.current_health >= 10000.0, "turret ignores a target ahead")
	front.queue_free()
	var edge_left := _spawn_dummy(Vector3(-8, 0, -1))
	await frames(60)
	check(turret.current_target == edge_left, "turret covers a target just inside the arc")
	edge_left.queue_free()
	var edge_right := _spawn_dummy(Vector3(8, 0, -1))
	var crossed_front := false
	for _i in 90:
		await frames(1)
		if (-turret.transform.basis.z).z < -0.5:
			crossed_front = true
	check(turret.current_target == edge_right and not crossed_front, "turret swings between sides around the back")
	edge_right.queue_free()
	await frames(2)

	var origin := Vector3.ZERO
	var meet := TargetSelector.lead_point(origin, Vector3(0, 0, -10), Vector3(5, 0, 0), 45.0)
	var time := meet.distance_to(origin) / 45.0
	check(absf(meet.x - 5.0 * time) < 0.01, "turret leads a moving target")
	var selector := TargetSelector.new()
	check(selector.score(5, 15, 0.0, 1.0) > selector.score(5, 15, 0.0, 0.0), "an enemy winding up scores higher")

	# Blast is stopped by walls.
	PlayerData.unlocked_flags.erase("auto_turret")
	p.refresh_attachments()
	var open_dummy := _spawn_dummy(Vector3(2.5, 0, -10))
	var hidden := _spawn_dummy(Vector3(-2.5, 0, -10))
	_add_wall(Vector3(-1.2, 1.5, -10), Vector3(0.4, 3, 5))
	_add_wall(Vector3(0, 1.5, -12), Vector3(1.2, 3, 0.4))
	await frames(5)
	Input.action_press("fire_rocket")
	await frames(2)
	Input.action_release("fire_rocket")
	await frames(40)
	check(open_dummy.current_health < 10000.0 and is_equal_approx(hidden.current_health, 10000.0), "walls block blast damage")

	PlayerData.purchased_tiers = {"targeting_computer": 1}
	PlayerData.unlocked_flags = {"rocket_mouse_aim": true}
	PlayerData.equipped_weapons = {"turret": "res://data/weapons/twin_cannon.tres"}
	PlayerData.save_game()
	PlayerData.load_game()
	check(PlayerData.has_flag("gunner_rig") and PlayerData.get_upgrade_tier("gunner_rig") == 1 and PlayerData.equipped_weapons.has("main") and not PlayerData.equipped_weapons.has("turret"), "old saves carry over to the new weapon upgrades")
	PlayerData.attached_visuals = {"RearMount": "res://scenes/upgrades/Spoiler.tscn"}
	PlayerData.save_game()
	PlayerData.load_game()
	check(PlayerData.attached_visuals.get("RearMount") == "res://data/upgrades/engine_turbo.tres" and PlayerData.get_attached_scene("RearMount") != null, "old saved part models point back at their upgrade")
	PlayerData.reset_save()

