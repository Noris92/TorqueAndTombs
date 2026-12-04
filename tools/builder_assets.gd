extends "res://tools/builder_base.gd"
## Imported-model helpers and the enemy scenes. Everything else the generator needs (effects,
## hazards, doors, the player, UI) is hand-authored and only loaded here, see load_shared().


const ModelImport := preload("res://tools/model_import.gd")
const VehicleCast := preload("res://tools/vehicle_cast.gd")
const KIT := "res://assets/kaykit_dungeon/"

## Hand-authored files the room, enemy and Dungeon builders place or reference.
## This is the only link between the generator and the scenes that are edited by hand.
const SHARED_SCENES := {
	"SmallImpact": "res://scenes/effects/SmallImpact.tscn",
	"FireImpact": "res://scenes/effects/FireImpact.tscn",
	"Explosion": "res://scenes/effects/Explosion.tscn",
	"BigExplosion": "res://scenes/effects/BigExplosion.tscn",
	"SpawnPuff": "res://scenes/effects/SpawnPuff.tscn",
	"CrateBreak": "res://scenes/effects/CrateBreak.tscn",
	"Sparkle": "res://scenes/effects/Sparkle.tscn",
	"LandingMarker": "res://scenes/effects/LandingMarker.tscn",
	"Bullet": "res://scenes/projectiles/Bullet.tscn",
	"Rocket": "res://scenes/projectiles/Rocket.tscn",
	"EnemyFireball": "res://scenes/projectiles/EnemyFireball.tscn",
	"MortarShell": "res://scenes/projectiles/MortarShell.tscn",
	"ScrapPickup": "res://scenes/hazards/ScrapPickup.tscn",
	"LootCrate": "res://scenes/hazards/LootCrate.tscn",
	"GoldCrate": "res://scenes/hazards/GoldCrate.tscn",
	"SpikeTrap": "res://scenes/hazards/SpikeTrap.tscn",
	"BoostPad": "res://scenes/hazards/BoostPad.tscn",
	"Ramp": "res://scenes/hazards/Ramp.tscn",
	"Torch": "res://scenes/world/props/Torch.tscn",
	"Brazier": "res://scenes/world/props/Brazier.tscn",
	"Door": "res://scenes/world/Door.tscn",
	"Teleporter": "res://scenes/world/Teleporter.tscn",
	"PlayerVehicle": "res://scenes/player/PlayerVehicle.tscn",
	"HUD": "res://scenes/ui/HUD.tscn",
	"PauseMenu": "res://scenes/ui/PauseMenu.tscn",
}
const SHARED_SOUNDS := {
	"hit": "res://assets/kenney_audio/impactMetal_light_000.ogg",
	"fireball": "res://assets/kenney_audio/lowFrequency_explosion_000.ogg",
	"spike": "res://assets/kenney_audio/impactMetal_medium_000.ogg",
}
const SHARED_MATERIALS := ["telegraph", "lava", "particle", "particle_glow"]

var _kit_cache: Dictionary = {}
## Every KayKit model uses the same texture atlas, so one material serves them all.
var _kit_material: Material


func load_shared() -> void:
	print("Shared scenes")
	for key in SHARED_SCENES:
		scenes[key] = _require(SHARED_SCENES[key])
	for key in SHARED_SOUNDS:
		sounds[key] = _require(SHARED_SOUNDS[key])
	for key in SHARED_MATERIALS:
		mats[key] = _require("res://materials/%s.tres" % key)
	_kit_material = _require(ModelImport.DERIVED + "kaykit/dungeon.tres") as Material


func _require(path: String) -> Resource:
	var res := load(path)
	if res == null:
		fail("Missing shared file " + path)
	return res


# ==========================================================================
# Models
# ==========================================================================

## A flat sprite lying on the ground (or facing the camera), `width` metres across.
func sprite(parent: Node, node_name: String, texture: String, width: float, color: Color, position: Vector3 = Vector3.ZERO, billboard: bool = false) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load("res://assets/%s.png" % texture)
	s.pixel_size = width / s.texture.get_width()
	s.modulate = color
	s.shaded = false
	if billboard:
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	else:
		s.axis = Vector3.AXIS_Y
	s.position = position
	attach(parent, s, node_name)
	return s


func _telegraph_line(parent: Node, scale_x: float = 1.0) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.16 * scale_x, 0.04, 1.0)
	box.material = mats["telegraph"]
	mesh_node("Line", box, parent, Vector3(0, 0, -0.5))


# ==========================================================================
# Enemies
# ==========================================================================

# --------------------------------------------------------------------------
# KayKit pieces, stretched to fill a given box so gameplay sizes stay as they are
# --------------------------------------------------------------------------

## [{"mesh", "xform"}] placing the KayKit model `key` so it fills the box `center` / `size`
## (size is measured before the yaw). `only` keeps just the part with that name.
func kit_fit(key: String, center: Vector3, size: Vector3, yaw_degrees: float = 0.0, only: String = "") -> Array[Dictionary]:
	if not _kit_cache.has(key):
		var loaded := ModelImport.parts(KIT + key + ".gltf")
		for part in loaded:
			part["mesh"] = ModelImport.save_part(part["mesh"], "kaykit", key + "_" + String(part["name"]), _kit_material)
		_kit_cache[key] = loaded
	var parts: Array[Dictionary] = []
	for part in _kit_cache[key]:
		if only == "" or part["name"] == only:
			parts.append(part)
	var box := ModelImport.bounds(parts)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees)) * Basis.from_scale(size / box.size)
	var fitted := Transform3D(basis, center - basis * box.get_center())
	var result: Array[Dictionary] = []
	for part in parts:
		result.append({"mesh": part["mesh"], "xform": fitted * (part["xform"] as Transform3D)})
	return result


func kit_node(parent: Node, node_name: String, key: String, center: Vector3, size: Vector3, yaw_degrees: float = 0.0, only: String = "") -> Node3D:
	var holder := node3d(node_name, parent)
	for part in kit_fit(key, center, size, yaw_degrees, only):
		var piece := mesh_node("Piece", part["mesh"], holder)
		piece.transform = part["xform"]
	return holder


## Collects a piece of level scenery; kit_commit() merges them into a single mesh.
func kit_add(ctx: Dictionary, key: String, center: Vector3, size: Vector3, yaw_degrees: float = 0.0) -> void:
	var pieces: Array = ctx.get_or_add("kit", [])
	pieces.append_array(kit_fit(key, center, size, yaw_degrees))


## Merges the collected scenery into one mesh (one draw call) saved as `file_name`. A real mesh
## rather than a MultiMesh, because the headless build keeps no MultiMesh data.
func kit_commit(ctx: Dictionary, parent: Node, file_name: String) -> void:
	var pieces: Array = ctx.get("kit", [])
	if pieces.is_empty():
		return
	var tool := SurfaceTool.new()
	for piece in pieces:
		for surface in (piece["mesh"] as Mesh).get_surface_count():
			tool.append_from(piece["mesh"], surface, piece["xform"])
	var merged := tool.commit()
	merged.surface_set_material(0, _kit_material)
	var path := ModelImport.DERIVED + "levels/%s.res" % file_name.to_snake_case()
	ensure_dir(path.get_base_dir())
	# Compressed: a whole level of tiles is several megabytes otherwise.
	ResourceSaver.save(merged, path, ResourceSaver.FLAG_COMPRESS)
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Mesh
	mesh_node("KitMesh", saved, parent)


func build_enemies() -> void:
	print("Enemies")
	var rammer := _enemy("RammerEnemy", "enemies/RammerEnemy.gd", "rammer", box_shape(Vector3(1.8, 1.1, 2.8)), Vector3(0, 0.6, 0),
		{"max_health": 35.0, "move_speed": 8.0, "acceleration": 14.0, "scrap_reward": 2, "contact_damage": 14.0, "charge_range": 10.0})
	save_scene(rammer, "res://scenes/enemies/RammerEnemy.tscn", "RammerEnemy")

	var boss := _enemy("Juggernaut", "enemies/RammerEnemy.gd", "rammer", box_shape(Vector3(3.2, 2.0, 5.0)), Vector3(0, 1.0, 0),
		{"max_health": 260.0, "armor": 4.0, "move_speed": 6.5, "acceleration": 10.0, "scrap_reward": 20, "contact_damage": 25.0,
		"charge_range": 14.0, "charge_speed_multiplier": 2.3, "ram_impulse": 22.0, "windup_time": 0.7, "recover_time": 1.6}, 1.8)
	omni(boss, Vector3(0, 2.5, 0), Color(1, 0.2, 0.1), 2.0, 8.0)
	save_scene(boss, "res://scenes/enemies/Juggernaut.tscn", "Juggernaut")

	var caster := _enemy("FireCaster", "enemies/RangedEnemy.gd", "caster", box_shape(Vector3(1.8, 1.4, 2.8)), Vector3(0, 0.75, 0),
		{"max_health": 28.0, "move_speed": 5.0, "scrap_reward": 3, "projectile_scene": scenes["EnemyFireball"], "projectile_damage": 12.0,
		"projectile_speed": 16.0, "preferred_range": 12.0, "min_range": 6.0, "attack_range": 17.0, "fire_cooldown": 2.4, "telegraph_time": 0.8})
	var caster_visual := caster.get_node("Visual")
	caster.set("muzzle", marker("Muzzle", caster_visual, Vector3(0, 1.75, -0.5)))
	var caster_tele := node3d("Telegraph", caster, Vector3(0, 1.2, 0))
	_telegraph_line(caster_tele)
	caster.set("telegraph_pivot", caster_tele)
	omni(caster_visual, Vector3(0, 1.85, -0.3), Color(1, 0.5, 0.15), 1.2, 4.0)
	save_scene(caster, "res://scenes/enemies/FireCaster.tscn", "FireCaster")

	var mortar := _enemy("MortarBuggy", "enemies/RangedEnemy.gd", "mortar_buggy", box_shape(Vector3(1.9, 1.2, 2.8)), Vector3(0, 0.65, 0),
		{"max_health": 40.0, "move_speed": 6.0, "scrap_reward": 4, "projectile_scene": scenes["MortarShell"], "projectile_damage": 18.0,
		"preferred_range": 16.0, "min_range": 9.0, "attack_range": 24.0, "fire_cooldown": 3.2, "telegraph_time": 1.0,
		"use_mortar_arc": true, "mortar_flight_time": 1.3, "landing_marker_scene": scenes["LandingMarker"]})
	mortar.set("muzzle", marker("Muzzle", mortar.get_node("Visual"), Vector3(0, 1.9, -0.4)))
	save_scene(mortar, "res://scenes/enemies/MortarBuggy.tscn", "MortarBuggy")

	# Boss: a giant fire caster that sprays 5-fireball fans.
	var archon := _enemy("PyreArchon", "enemies/RangedEnemy.gd", "caster", box_shape(Vector3(3.8, 2.8, 5.8)), Vector3(0, 1.45, 0),
		{"max_health": 230.0, "armor": 3.0, "move_speed": 4.5, "scrap_reward": 20, "projectile_scene": scenes["EnemyFireball"],
		"projectile_damage": 14.0, "projectile_speed": 18.0, "preferred_range": 13.0, "min_range": 7.0, "attack_range": 24.0,
		"fire_cooldown": 1.7, "telegraph_time": 0.7, "projectiles_per_volley": 5, "volley_spread_degrees": 55.0}, 2.1)
	var archon_visual := archon.get_node("Visual")
	archon.set("muzzle", marker("Muzzle", archon_visual, Vector3(0, 1.75, -0.5)))
	var archon_tele := node3d("Telegraph", archon, Vector3(0, 2.4, 0))
	_telegraph_line(archon_tele, 3.0)
	archon.set("telegraph_pivot", archon_tele)
	omni(archon, Vector3(0, 4.0, -0.5), Color(1, 0.45, 0.1), 3.5, 12.0)
	particles("Flames", archon_visual, {"amount": 30, "lifetime": 0.9, "spread": 25.0, "vel_min": 0.5, "vel_max": 1.5, "gravity": Vector3(0, 2, 0),
		"radius": 0.6, "size": 0.25, "color": Color(1, 0.6, 0.15), "color_end": Color(0.7, 0.1, 0.02, 0), "mat": "particle_glow"}, Vector3(0, 0.3, 0))
	save_scene(archon, "res://scenes/enemies/PyreArchon.tscn", "PyreArchon")

	# Boss: a giant mortar buggy that drops 5-shell barrages around the player.
	var siege := _enemy("SiegeCrawler", "enemies/RangedEnemy.gd", "mortar_buggy", box_shape(Vector3(3.5, 2.4, 5.2)), Vector3(0, 1.2, 0),
		{"max_health": 250.0, "armor": 4.0, "move_speed": 4.5, "scrap_reward": 20, "projectile_scene": scenes["MortarShell"],
		"projectile_damage": 16.0, "preferred_range": 17.0, "min_range": 9.0, "attack_range": 30.0, "fire_cooldown": 2.6,
		"telegraph_time": 1.1, "use_mortar_arc": true, "mortar_flight_time": 1.4, "landing_marker_scene": scenes["LandingMarker"],
		"shells_per_volley": 5, "mortar_scatter_radius": 5.0}, 1.9)
	siege.set("muzzle", marker("Muzzle", siege.get_node("Visual"), Vector3(0, 1.9, -0.4)))
	omni(siege, Vector3(0, 3.5, 0), Color(0.7, 0.3, 1.0), 3.0, 10.0)
	save_scene(siege, "res://scenes/enemies/SiegeCrawler.tscn", "SiegeCrawler")

	var dummy := StaticBody3D.new()
	dummy.name = "TrainingDummy"
	dummy.collision_layer = L_ENEMY
	dummy.collision_mask = 0
	with_script(dummy, "enemies/TrainingDummy.gd", {"max_health": 40.0, "scrap_reward": 2, "scrap_pickup_scene": scenes["ScrapPickup"],
		"destroy_effect": scenes["CrateBreak"], "hit_sound": sounds["hit"]})
	collision(dummy, box_shape(Vector3(1.4, 2.4, 0.8)), Vector3(0, 1.2, 0))
	for y in [0.6, 1.8]:
		kit_node(dummy, "Mesh", "barrel_large", Vector3(0, y, 0), Vector3(1.4, 1.2, 0.9))
	save_scene(dummy, "res://scenes/enemies/TrainingDummy.tscn", "TrainingDummy")


func _enemy(node_name: String, script_file: String, mesh_key: String, shape: Shape3D, shape_position: Vector3, props: Dictionary, visual_scale: float = 1.0) -> CharacterBody3D:
	var root := CharacterBody3D.new()
	root.name = node_name
	root.collision_layer = L_ENEMY
	root.collision_mask = L_WORLD | L_PLAYER | L_ENEMY | L_BREAKABLE
	with_script(root, script_file, {"scrap_pickup_scene": scenes["ScrapPickup"], "death_effect": scenes["Explosion"],
		"hit_sound": sounds["hit"]})
	set_props(root, props)
	collision(root, shape, shape_position)
	var visual := node3d("Visual", root)
	visual.scale = Vector3.ONE * visual_scale
	# The model is fitted to the collision box, so the Visual node's scale is taken out first.
	var size := (shape as BoxShape3D).size / visual_scale
	attach(visual, ModelImport.instance_fitted(VehicleCast.ENEMIES[node_name], size.z * 1.08, size.x * 1.15), "Model")
	var agent := NavigationAgent3D.new()
	agent.path_desired_distance = 1.0
	agent.target_desired_distance = 1.5
	agent.radius = 1.0
	agent.height = 1.5
	attach(root, agent, "NavigationAgent3D")
	return root


