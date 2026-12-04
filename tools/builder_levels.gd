extends "res://tools/builder_assets.gd"
## Dungeon rooms and the Dungeon level. Entry point: build_all().

## Rooms are ROOM_HALF * 2 metres square (56 m). The DungeonGenerator cell size matches.
const ROOM_HALF := 28.0
const DOOR_GAP := 8.0
const WALL_HEIGHT := 4.0
const LOW_WALL_HEIGHT := 2.0
const WALL_COLLIDER_EXTRA := 12.0


func build_all() -> bool:
	var start := Time.get_ticks_msec()
	load_shared()
	build_enemies()
	build_rooms()
	build_dungeon()
	verify()
	print("BUILD FINISHED in %.1f s with %d error(s)" % [(Time.get_ticks_msec() - start) / 1000.0, error_count])
	return error_count == 0


func instance_control(key: String, parent: Node) -> Node:
	var node: Node = (scenes[key] as PackedScene).instantiate()
	attach(parent, node)
	return node


# ==========================================================================
# Room building helpers
# ==========================================================================

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _room_begin(room_name: String, script_file: String, seed_value: int, props: Dictionary = {}) -> Dictionary:
	var root := with_script(Node3D.new(), script_file, props) as Node3D
	root.name = room_name
	root.set("room_footprint", Vector2(ROOM_HALF * 2.0, ROOM_HALF * 2.0))
	var region := NavigationRegion3D.new()
	region.name = "NavigationRegion3D"
	region.navigation_mesh = new_navmesh()
	var body := static_body("Geometry", region)
	return {"root": root, "region": region, "body": body, "rng": _rng(seed_value), "key": room_name}


func _room_finish(ctx: Dictionary, path: String) -> void:
	var region: NavigationRegion3D = ctx.region
	kit_commit(ctx, region, ctx.key)
	var polygons := bake_region(region)
	if polygons == 0:
		fail("Navmesh for %s is empty" % ctx.key)
	print("    %s navmesh polygons: %d" % [ctx.key, polygons])
	var root: Node3D = ctx.root
	root.add_child(region)
	root.move_child(region, 0)
	save_scene(root, path, ctx.key)


## Floor of 4 m KayKit tiles. `rect` is in X/Z. `pattern` marks tiles ("arena", "exit").
func _tile_floor(ctx: Dictionary, rect: Rect2, top: float = 0.0, thickness: float = 1.0, _tint: Color = C.floor, _tile: float = 4.0, pattern: String = "", collide: bool = true) -> void:
	var rng: RandomNumberGenerator = ctx.rng
	var center := rect.get_center()
	var nx := maxi(int(round(rect.size.x / 4.0)), 1)
	var nz := maxi(int(round(rect.size.y / 4.0)), 1)
	var tw := rect.size.x / nx
	var td := rect.size.y / nz
	for ix in nx:
		for iz in nz:
			var cx := rect.position.x + tw * (ix + 0.5)
			var cz := rect.position.y + td * (iz + 0.5)
			var key := "floor_tile_large_rocks" if rng.randf() < 0.04 else "floor_tile_large"
			var dist := Vector2(cx, cz).length()
			if pattern == "arena" and dist > 5.0 and dist < 9.5:
				key = "floor_tile_big_grate"
			elif pattern == "exit" and dist < 9.0:
				key = "floor_wood_large_dark"
			var height := 0.5 if key == "floor_tile_large_rocks" else 0.16
			kit_add(ctx, key, Vector3(cx, top + 0.01 - height * 0.5 + (height - 0.16), cz), Vector3(tw, height, td))
	if thickness > 0.4:
		kit_add(ctx, "floor_foundation_allsides", Vector3(center.x, top - 0.15 - (thickness - 0.15) * 0.5, center.y), Vector3(rect.size.x, thickness - 0.15, rect.size.y))
	if collide:
		collision(ctx.body, box_shape(Vector3(rect.size.x, thickness, rect.size.y)), Vector3(center.x, top - thickness * 0.5, center.y))


## Wall of KayKit sections filling the box `center` / `size`.
func _wall(ctx: Dictionary, center: Vector3, size: Vector3, collide: bool = true, _cap: bool = true) -> void:
	var rng: RandomNumberGenerator = ctx.rng
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var depth := size.z if along_x else size.x
	var count := maxi(int(round(length / 4.0)), 1)
	var section := length / count
	for i in count:
		var offset := -length * 0.5 + section * (i + 0.5)
		var key := "wall_cracked" if rng.randf() < 0.1 else "wall"
		var at := center + (Vector3(offset, 0, 0) if along_x else Vector3(0, 0, offset))
		kit_add(ctx, key, at, Vector3(section, size.y, depth), 0.0 if along_x else 90.0)
	if collide:
		# Invisible extra height so boost jumps can't sail over walls.
		collision(ctx.body, box_shape(size + Vector3(0, WALL_COLLIDER_EXTRA, 0)), center + Vector3(0, WALL_COLLIDER_EXTRA * 0.5, 0))


func _room_shell(ctx: Dictionary, with_floor: bool = true, pattern: String = "", tint: Color = C.floor) -> void:
	var rng: RandomNumberGenerator = ctx.rng
	var h := ROOM_HALF
	if with_floor:
		_tile_floor(ctx, Rect2(-h, -h, h * 2.0, h * 2.0), 0.0, 1.0, tint, 5.0, pattern)
	var segment := (h * 2.0 - DOOR_GAP) * 0.5
	var offset := DOOR_GAP * 0.5 + segment * 0.5
	for side in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			# The south (+Z) wall faces the camera, so keep it low to avoid hiding the action.
			var height := WALL_HEIGHT if side < 0.0 else LOW_WALL_HEIGHT
			_wall(ctx, Vector3(s * offset, height * 0.5, side * (h - 0.5)), Vector3(segment, height, 1.0))
			_wall(ctx, Vector3(side * (h - 0.5), WALL_HEIGHT * 0.5, s * offset), Vector3(1.0, WALL_HEIGHT, segment))
	# Doorway and corner pillars, rubble in the corners
	for side in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			for p in [Vector3(s * 4.8, 0, side * (h - 0.6)), Vector3(side * (h - 0.6), 0, s * 4.8)]:
				kit_add(ctx, "pillar", p + Vector3(0, 2.4, 0), Vector3(1.2, 4.8, 1.2))
			kit_add(ctx, "pillar_decorated", Vector3(s * (h - 0.8), 2.7, side * (h - 0.8)), Vector3(1.9, 5.4, 1.9))
			for i in 3:
				var rock_pos := Vector3(s * (h - 2.6 - rng.randf() * 1.5), 0.2, side * (h - 2.6 - rng.randf() * 1.5))
				var width := 0.7 + rng.randf() * 0.6
				kit_add(ctx, "rubble_half", rock_pos, Vector3(width, width * 0.5, width * 0.8), rng.randf() * 360.0)
	_sockets(ctx)
	var trigger := make_area("EntranceTrigger", ctx.root, L_TRIGGER, L_PLAYER)
	collision(trigger, box_shape(Vector3(h * 2.0 - 8.0, 4, h * 2.0 - 8.0)), Vector3(0, 2, 0))


func _sockets(ctx: Dictionary) -> void:
	var sockets := node3d("Sockets", ctx.root)
	var h := ROOM_HALF
	var data := {"North": [Vector3(0, 0, -h), 0.0], "East": [Vector3(h, 0, 0), -90.0], "South": [Vector3(0, 0, h), 180.0], "West": [Vector3(-h, 0, 0), 90.0]}
	for socket_name in data:
		var socket := marker(socket_name, sockets, data[socket_name][0], Vector3(0, data[socket_name][1], 0))
		var blocker := static_body("Blocker", socket)
		collision(blocker, box_shape(Vector3(8.2, 4.0 + WALL_COLLIDER_EXTRA, 1.0)), Vector3(0, 2.0 + WALL_COLLIDER_EXTRA * 0.5, 0.5))
		for x in [-2.0, 2.0]:
			kit_node(blocker, "Mesh", "wall", Vector3(x, 2.0, 0.5), Vector3(4.0, 4.0, 0.95))


func _torches(ctx: Dictionary) -> void:
	var x := ROOM_HALF * 0.5
	for spot in [Vector2(-x, -1), Vector2(x, -1), Vector2(-x, 1), Vector2(x, 1)]:
		var z: float = spot.y * (ROOM_HALF - 1.05)
		var height := 2.6 if spot.y < 0 else 1.3
		instance("Torch", ctx.root, Vector3(spot.x, height, z), Vector3(0, 0.0 if spot.y < 0 else 180.0, 0))


## Scales a layout position designed for the old 40 m room to the current room size.
func S(v: Vector3) -> Vector3:
	var k := ROOM_HALF / 20.0
	return Vector3(v.x * k, v.y, v.z * k)


func _crate(parent: Node, position: Vector3, key: String = "LootCrate") -> void:
	instance(key, parent, position, Vector3(0, randf() * 40.0 - 20.0, 0))


func _wave(groups: Array, delay: float = 1.5, interval: float = 0.5) -> WaveData:
	var wave := WaveData.new()
	var typed: Array[SpawnGroup] = []
	for g in groups:
		var spawn_group := SpawnGroup.new()
		spawn_group.enemy_scene = scenes[g[0]]
		spawn_group.count = g[1]
		typed.append(spawn_group)
	wave.groups = typed
	wave.delay_before_wave = delay
	wave.spawn_interval = interval
	return wave


func _spawner(parent: Node, waves: Array[WaveData], radius: float = ROOM_HALF * 0.7) -> Node:
	var spawner := WaveSpawner.new()
	spawner.name = "WaveSpawner"
	parent.add_child(spawner)
	spawner.waves = waves
	spawner.spawn_effect = scenes["SpawnPuff"]
	for i in 8:
		var angle := TAU * i / 8.0 + PI / 8.0
		marker("SpawnPoint%d" % (i + 1), spawner, Vector3(cos(angle) * radius, 0.6, sin(angle) * radius))
	return spawner


## A WaveSpawner that rolls random waves every time it starts (see WaveSpawner.generate_waves).
## Costs are threat points; the wave budget grows with wave number and run depth.
func _random_spawner(parent: Node, radius: float, min_waves: int, max_waves: int, boss_key: String = "") -> Node:
	var empty: Array[WaveData] = []
	var spawner := _spawner(parent, empty, radius)
	var options: Array[WaveEnemyOption] = []
	for entry in [["RammerEnemy", 2.0, 3.0, 0], ["FireCaster", 3.0, 2.0, 0], ["MortarBuggy", 5.0, 1.2, 0],
			["Juggernaut", 14.0, 0.35, 3], ["PyreArchon", 16.0, 0.2, 5], ["SiegeCrawler", 16.0, 0.2, 5]]:
		var option := WaveEnemyOption.new()
		option.enemy_scene = scenes[entry[0]]
		option.cost = entry[1]
		option.weight = entry[2]
		option.min_depth = entry[3]
		options.append(option)
	set_props(spawner, {"randomize_waves": true, "enemy_options": options, "min_waves": min_waves, "max_waves": max_waves,
		"boss_scene": scenes[boss_key] if boss_key != "" else null})
	return spawner


func make_lava_pit(parent: Node, node_name: String, size: Vector2, position: Vector3) -> Area3D:
	var pit := make_area(node_name, parent, L_TRIGGER, L_PLAYER | L_ENEMY, position)
	with_script(pit, "hazards/LavaPit.gd", {"damage": 30.0, "respawn_delay": 0.75, "splash_effect": scenes["FireImpact"],
		"splash_sound": sounds["fireball"]})
	collision(pit, box_shape(Vector3(size.x, 1.6, size.y)))
	var surface := PlaneMesh.new()
	surface.size = size
	surface.material = mats["lava"]
	mesh_node("LavaMesh", surface, pit)
	var rng := _rng(int(size.x * 10 + size.y))
	for i in int(size.x * size.y / 14.0):
		var spot := Vector3(rng.randf_range(-0.45, 0.45) * size.x, 0.06 + rng.randf() * 0.04, rng.randf_range(-0.45, 0.45) * size.y)
		sprite(pit, "Swirl", "kenney_particles/smoke_04", 2.5 + rng.randf() * 2.0, Color(1.9, 0.95, 0.15, 0.55), spot).rotation.y = rng.randf() * TAU
	omni(pit, Vector3(0, 1.8, 0), Color(1.0, 0.45, 0.1), 3.0, maxf(size.x, size.y) * 0.9)
	particles("Embers", pit, {"amount": 24, "lifetime": 2.0, "spread": 15.0, "vel_min": 0.5, "vel_max": 1.5, "gravity": Vector3(0, 0.6, 0),
		"radius": minf(size.x, size.y) * 0.45, "size": 0.1, "color": Color(1, 0.6, 0.2), "color_end": Color(1, 0.2, 0.0, 0), "mat": "particle_glow"})
	return pit


# ==========================================================================
# Rooms (all ROOM_HALF * 2 wide; layouts scale with ROOM_HALF)
# ==========================================================================

func build_rooms() -> void:
	print("Rooms")
	_room_start()
	_room_maze_a()
	_room_maze_b()
	_room_platform()
	_room_arena()
	_room_treasure()
	_room_exit("ExitRoom", "Juggernaut", "The Juggernaut awakens!", 71)
	_room_exit("ExitRoomArchon", "PyreArchon", "The Pyre Archon rises from the flames!", 72)
	_room_exit("ExitRoomSiege", "SiegeCrawler", "The Siege Crawler rumbles in!", 73)
	var seed_value := 80
	for hazard in ["Lava", "Spike"]:
		for heading in ["North", "South", "East", "West"]:
			seed_value += 1
			_room_gauntlet("Gauntlet%s%s" % [hazard, heading], hazard, heading, seed_value)


func _room_start() -> void:
	var ctx := _room_begin("StartRoom", "world/BaseRoom.gd", 11)
	_room_shell(ctx)
	marker("PlayerSpawn", ctx.root, Vector3(0, 0.3, 6))
	label3d(ctx.root, "TORQUE & TOMBS", Vector3(0, 0.06, -7), Vector3(-90, 0, 0), 280, Color(1.0, 0.7, 0.3, 0.75))
	_crate(ctx.root, S(Vector3(-13, 0.7, -13)))
	_crate(ctx.root, S(Vector3(13, 0.7, 13)))
	_crate(ctx.root, S(Vector3(14.5, 0.7, 11.5)))
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/StartRoom.tscn")


func _room_maze_a() -> void:
	var ctx := _room_begin("MazeRoomA", "world/BaseRoom.gd", 21)
	_room_shell(ctx)
	var k := ROOM_HALF / 20.0
	for x in [-8.5, 8.5]:
		for z in [-8.5, 8.5]:
			_wall(ctx, S(Vector3(x, 2, z)), Vector3(7 * k, 4, 7 * k))
	instance("SpikeTrap", ctx.root, S(Vector3(15.5, 0, 8.5)))
	instance("SpikeTrap", ctx.root, S(Vector3(-15.5, 0, -8.5)), Vector3.ZERO, {"start_delay": 1.0})
	instance("SpikeTrap", ctx.root, Vector3.ZERO, Vector3.ZERO, {"mode": 1})
	var crawler := {"max_health": 22.0, "aggro_range": 24.0, "scrap_reward": 2}
	instance("RammerEnemy", ctx.root, S(Vector3(15.5, 0.3, -15.5)), Vector3.ZERO, crawler)
	instance("RammerEnemy", ctx.root, S(Vector3(-15.5, 0.3, 15.5)), Vector3.ZERO, crawler)
	_crate(ctx.root, S(Vector3(15.5, 0.7, 15.5)))
	_crate(ctx.root, S(Vector3(-15.5, 0.7, -15.5)))
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/MazeRoomA.tscn")


func _room_maze_b() -> void:
	var ctx := _room_begin("MazeRoomB", "world/BaseRoom.gd", 31)
	_room_shell(ctx)
	var k := ROOM_HALF / 20.0
	_wall(ctx, S(Vector3(-6.5, 2, -7)), Vector3(25 * k + 0.6, 4, 1.5))
	_wall(ctx, S(Vector3(6.5, 2, 7)), Vector3(25 * k + 0.6, 4, 1.5))
	instance("SpikeTrap", ctx.root, S(Vector3(12.5, 0, -7)), Vector3.ZERO, {"mode": 1})
	instance("SpikeTrap", ctx.root, S(Vector3(-12.5, 0, 7)), Vector3.ZERO, {"start_delay": 0.5})
	instance("FireCaster", ctx.root, Vector3(0, 0.3, 0), Vector3.ZERO, {"aggro_range": 26.0})
	instance("RammerEnemy", ctx.root, S(Vector3(-14, 0.3, -14)), Vector3.ZERO, {"max_health": 22.0, "aggro_range": 24.0, "scrap_reward": 2})
	_crate(ctx.root, S(Vector3(16, 0.7, -15)))
	_crate(ctx.root, S(Vector3(-16, 0.7, 15)))
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/MazeRoomB.tscn")


func _room_platform() -> void:
	var ctx := _room_begin("PlatformRoom", "world/BaseRoom.gd", 41, {"enter_message": "Hit a boost pad to jump the lava!"})
	var h := ROOM_HALF
	var pool := 9.0 * ROOM_HALF / 20.0
	for rect in [Rect2(-h, -h, h * 2.0, h - pool), Rect2(-h, pool, h * 2.0, h - pool), Rect2(-h, -pool, h - pool, pool * 2.0), Rect2(pool, -pool, h - pool, pool * 2.0)]:
		_tile_floor(ctx, rect, 0.0, 2.5)
	_room_shell(ctx, false)
	var root: Node3D = ctx.root
	var pool_floor := static_body("PoolFloor", root)
	pool_floor.add_to_group("unsafe_ground", true)
	collision(pool_floor, box_shape(Vector3(pool * 2.0, 0.5, pool * 2.0)), Vector3(0, -2.75, 0))
	kit_add(ctx, "floor_foundation_allsides", Vector3(0, -2.75, 0), Vector3(pool * 2.0, 0.5, pool * 2.0))
	make_lava_pit(root, "LavaPit", Vector2(pool * 2.0, pool * 2.0), Vector3(0, -1.4, 0))
	# Two jump lanes aimed across the lava, set beside the doorways (not in front of them):
	# south -> north at x = +9 and west -> east at z = -9.
	var lane := 9.0
	instance("Ramp", root, Vector3(lane, 0, pool + 2.25))
	instance("BoostPad", root, Vector3(lane, 0, pool + 7.0), Vector3.ZERO, {"boost_speed": 30.0})
	instance("Ramp", root, Vector3(-(pool + 2.25), 0, -lane), Vector3(0, -90, 0))
	instance("BoostPad", root, Vector3(-(pool + 7.0), 0, -lane), Vector3(0, -90, 0), {"boost_speed": 30.0})
	_crate(root, S(Vector3(-15, 0.7, -15)))
	_crate(root, S(Vector3(15, 0.7, -15)))
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/PlatformRoom.tscn")


func _room_arena() -> void:
	var ctx := _room_begin("ArenaRoom", "world/ArenaRoom.gd", 51, {"clear_scrap_bonus": 8})
	_room_shell(ctx, true, "arena")
	var p := ROOM_HALF * 0.5
	for x in [-p, p]:
		for z in [-p, p]:
			_wall(ctx, Vector3(x, 2.5, z), Vector3(2.2, 5, 2.2))
			instance("Brazier", ctx.root, Vector3(x, 5.25, z))
	_random_spawner(ctx.root, ROOM_HALF * 0.7, 2, 4)
	var rewards := node3d("RewardPoints", ctx.root)
	marker("Reward1", rewards, Vector3(-5, 0.8, 0))
	marker("Reward2", rewards, Vector3(5, 0.8, 0))
	set_props(ctx.root, {"reward_crate_scene": scenes["LootCrate"], "scrap_pickup_scene": scenes["ScrapPickup"]})
	_room_finish(ctx, "res://scenes/world/rooms/ArenaRoom.tscn")


## Rare dead-end side room: gold crates and loose scrap worth roughly an extra upgrade or two.
func _room_treasure() -> void:
	var ctx := _room_begin("TreasureRoom", "world/BaseRoom.gd", 61, {"enter_message": "A treasure vault! Smash the gold crates."})
	_room_shell(ctx)
	for spot in [Vector3(-2.5, 0.7, -2.5), Vector3(2.5, 0.7, -2.5), Vector3(-2.5, 0.7, 2.5), Vector3(2.5, 0.7, 2.5)]:
		_crate(ctx.root, spot, "GoldCrate")
	for spot in [Vector3(0, 0.7, -6), Vector3(0, 0.7, 6), Vector3(-6, 0.7, 0)]:
		_crate(ctx.root, spot)
	var rng: RandomNumberGenerator = ctx.rng
	for i in 12:
		var angle := TAU * i / 12.0 + 0.2
		var dist := 10.0 + rng.randf() * 4.0
		instance("ScrapPickup", ctx.root, Vector3(cos(angle) * dist, 0.4, sin(angle) * dist), Vector3.ZERO, {"value": 2})
	for i in 18:
		var angle := rng.randf() * TAU
		var dist := 7.0 + rng.randf() * 4.0
		kit_add(ctx, "coin_stack_large", Vector3(cos(angle) * dist, 0.2, sin(angle) * dist), Vector3(0.55, 0.4, 0.6), rng.randf() * 360.0)
	instance("SpikeTrap", ctx.root, S(Vector3(-9, 0, 0)))
	instance("SpikeTrap", ctx.root, S(Vector3(9, 0, 0)), Vector3.ZERO, {"start_delay": 1.0})
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/TreasureRoom.tscn")


func _room_exit(key: String, boss_key: String, boss_message: String, seed_value: int) -> void:
	var ctx := _room_begin(key, "world/ExitRoom.gd", seed_value, {"heavy_scrap_value": 25, "clear_scrap_bonus": 8,
		"lock_message": boss_message, "clear_message": "The guardian falls! Take the teleporter home."})
	_room_shell(ctx, true, "exit")
	var o := ROOM_HALF * 0.6
	for x in [-o, o]:
		for z in [-o, o]:
			_wall(ctx, Vector3(x, 3, z), Vector3(1.6, 6, 1.6))
			kit_add(ctx, "candle_triple", Vector3(x, 6.45, z), Vector3(0.9, 0.9, 0.7))
			omni(ctx.root, Vector3(x, 6.6, z), Color(0.65, 0.3, 1.0), 2.5, 16.0, "ObeliskLight")
	var teleporter := instance("Teleporter", ctx.root, Vector3.ZERO)
	# Random warm-up waves; the final wave is always this room's boss plus random escorts.
	_random_spawner(ctx.root, ROOM_HALF * 0.72, 2, 3, boss_key)
	set_props(ctx.root, {"teleporter": teleporter, "scrap_pickup_scene": scenes["ScrapPickup"], "reward_crate_scene": scenes["LootCrate"]})
	var rewards := node3d("RewardPoints", ctx.root)
	marker("Reward1", rewards, Vector3(-7, 0.8, 7))
	marker("Reward2", rewards, Vector3(7, 0.8, 7))
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/%s.tscn" % key)


## One-way gauntlet: a 15 m lava / spike trench splits the room. The only way across is the boost
## pad + ramp lined up with the entry door (with ~11 m of floor to line up first).
## `heading` is the travel direction (North = toward -Z). The layout is designed heading North
## and rotated for the other directions; the room shell itself is not rotated, so the low
## camera-side wall stays on the south.
func _room_gauntlet(key: String, hazard: String, heading: String, seed_value: int) -> void:
	var ctx := _room_begin(key, "world/BaseRoom.gd", seed_value,
		{"enter_message": "No way around - hit the boost pad and jump the %s!" % ("lava" if hazard == "Lava" else "spikes")})
	var root: Node3D = ctx.root
	var h := ROOM_HALF
	var angle: float = {"North": 0.0, "West": 90.0, "South": 180.0, "East": -90.0}[heading]
	var basis := Basis(Vector3.UP, deg_to_rad(angle))
	var trench := 7.5
	var quarter_turn := absf(angle) == 90.0
	# Floor on both sides of the trench (3 m thick, so the trench has walls).
	for rect in [Rect2(-h, -h, h * 2.0, h - trench), Rect2(-h, trench, h * 2.0, h - trench)]:
		var r: Rect2 = rect
		if quarter_turn:
			r = Rect2(r.position.y, r.position.x, r.size.y, r.size.x)
		_tile_floor(ctx, r, 0.0, 3.0)
	_room_shell(ctx, false)
	# Side walls carry on down into the trench where they cross it.
	for side in [-1.0, 1.0]:
		var filler_size := Vector3(1, 3, trench * 2.0)
		_wall(ctx, basis * Vector3(side * (h - 0.5), -1.5, 0), (basis * filler_size).abs(), false)
	var pit_size_3d := (basis * Vector3(h * 2.0 - 2.0, 0, trench * 2.0)).abs()
	var pit_size := Vector2(pit_size_3d.x, pit_size_3d.z)
	var pit_floor := static_body("PitFloor", root)
	pit_floor.add_to_group("unsafe_ground", true)
	collision(pit_floor, box_shape(Vector3(pit_size.x, 0.5, pit_size.y)), Vector3(0, -3.25, 0))
	kit_add(ctx, "floor_foundation_allsides", Vector3(0, -3.25, 0), Vector3(pit_size.x, 0.5, pit_size.y))
	if hazard == "Lava":
		make_lava_pit(root, "LavaPit", pit_size, Vector3(0, -1.6, 0))
	else:
		make_spike_pit(root, "SpikePit", pit_size, Vector3(0, -1.6, 0))
	# Ramp at the trench edge, two pads side by side covering the full doorway width.
	var yaw := Vector3(0, angle, 0)
	instance("Ramp", root, basis * Vector3(0, 0, trench + 2.25), yaw)
	for x in [-2.0, 2.0]:
		instance("BoostPad", root, basis * Vector3(x, 0, trench + 4.5 + 2.25), yaw, {"boost_speed": 24.0})
	label3d(root, "JUMP!", basis * Vector3(0, 0.06, trench + 10.5), Vector3(-90, angle, 0), 150, Color(0.4, 0.9, 1.0, 0.85))
	_torches(ctx)
	_room_finish(ctx, "res://scenes/world/rooms/gauntlets/%s.tscn" % key)


func make_spike_pit(parent: Node, node_name: String, size: Vector2, position: Vector3) -> Area3D:
	var pit := make_area(node_name, parent, L_TRIGGER, L_PLAYER | L_ENEMY, position)
	with_script(pit, "hazards/LavaPit.gd", {"damage": 25.0, "respawn_delay": 0.75, "splash_effect": scenes["SmallImpact"],
		"splash_sound": sounds["spike"]})
	collision(pit, box_shape(Vector3(size.x, 1.6, size.y)))
	var rng := _rng(int(size.x * 7 + size.y))
	var pieces: Array = []
	var nx := maxi(int(size.x / 2.0), 1)
	var nz := maxi(int(size.y / 2.0), 1)
	for ix in nx:
		for iz in nz:
			var p := Vector3(-size.x * 0.5 + (ix + 0.5) * size.x / nx, 0, -size.y * 0.5 + (iz + 0.5) * size.y / nz)
			var height := rng.randf_range(1.0, 1.6)
			pieces.append_array(kit_fit("floor_tile_big_spikes", p + Vector3(0, -1.4 + height * 0.5, 0), Vector3(1.7, height, 1.7), 0.0, "spikes"))
	kit_commit({"kit": pieces}, pit, "SpikeField%dx%d" % [int(size.x), int(size.y)])
	omni(pit, Vector3(0, 0.5, 0), Color(0.9, 0.25, 0.15), 1.2, maxf(size.x, size.y) * 0.6)
	return pit


# ==========================================================================
# Levels
# ==========================================================================

func _camera(parent: Node) -> Camera3D:
	var camera := IsometricCamera.new()
	camera.name = "IsometricCamera"
	camera.current = true
	camera.fov = 55.0
	parent.add_child(camera)
	return camera


func build_dungeon() -> void:
	print("Dungeon")
	var root := node3d("Dungeon")
	environment_node(root, Color(0.035, 0.028, 0.03), Color(0.6, 0.48, 0.4), 0.5, 0.008, 0.8)
	sun(root, Color(1.0, 0.85, 0.7), 0.45)
	var generator := DungeonGenerator.new()
	generator.name = "DungeonGenerator"
	root.add_child(generator)
	var mazes: Array[PackedScene] = [scenes["MazeRoomA"], scenes["MazeRoomB"]]
	var platforms: Array[PackedScene] = [scenes["PlatformRoom"]]
	var arenas: Array[PackedScene] = [scenes["ArenaRoom"]]
	var treasure: Array[PackedScene] = [scenes["TreasureRoom"]]
	var exits: Array[PackedScene] = [scenes["ExitRoom"], scenes["ExitRoomArchon"], scenes["ExitRoomSiege"]]
	set_props(generator, {"start_room_scene": scenes["StartRoom"], "maze_room_scenes": mazes, "platform_room_scenes": platforms,
		"arena_room_scenes": arenas, "treasure_room_scenes": treasure, "exit_room_scene": scenes["ExitRoom"],
		"exit_room_scenes": exits, "door_scene": scenes["Door"], "player_scene": scenes["PlayerVehicle"],
		"cell_size": ROOM_HALF * 2.0, "main_path_length": 7, "branch_count": 2, "branch_length": 1, "min_arena_rooms": 1,
		"treasure_chance": 0.2})
	for heading in ["North", "South", "East", "West"]:
		var pool: Array[PackedScene] = [scenes["GauntletLava" + heading], scenes["GauntletSpike" + heading]]
		generator.set("gauntlet_%s_scenes" % heading.to_lower(), pool)
	_camera(root)
	instance_control("HUD", root)
	instance_control("PauseMenu", root)
	save_scene(root, "res://scenes/world/Dungeon.tscn", "Dungeon")


# ==========================================================================
# Verification
# ==========================================================================

func verify() -> void:
	print("Verify")
	for key in ["StartRoom", "MazeRoomA", "MazeRoomB", "PlatformRoom", "ArenaRoom", "TreasureRoom", "ExitRoom",
			"ExitRoomArchon", "ExitRoomSiege", "GauntletLavaNorth", "GauntletSpikeWest"]:
		var room: Node = (scenes[key] as PackedScene).instantiate()
		_check(room.get_node("Sockets").get_child_count() == 4, key + " sockets")
		var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
		_check(region.navigation_mesh.get_polygon_count() > 0, key + " navmesh")
		room.free()


func _check(condition: bool, what: String) -> void:
	if condition:
		print("  ok    ", what)
	else:
		fail("verify failed: " + what)
