extends "res://tools/builder_base.gd"
## Materials, sounds, imported models and the reusable scenes (effects, projectiles, hazards,
## doors, teleporter, weapons, player buggy, enemies) plus weapon/upgrade data.


const ModelImport := preload("res://tools/model_import.gd")
const VehicleCast := preload("res://tools/vehicle_cast.gd")
const TURRETS := "res://assets/zsky_turrets/"
const KIT := "res://assets/kaykit_dungeon/"
## Upgrade id -> Kenney Game Icons file.
const UPGRADE_ICONS := {
	"engine_turbo": "fastForward", "engine_torque": "gear", "nitro_tank": "power", "armor_plating": "plus",
	"reactive_armor": "locked", "grippy_tires": "contrast", "drift_tires": "return", "hot_rounds": "exclamation",
	"rapid_loader": "barsVertical", "twin_cannon_unlock": "barsHorizontal", "auto_turret": "target",
	"gunner_rig": "joystick", "scrap_magnet": "import", "scrap_vacuum": "shoppingBasket",
}

var _kit_cache: Dictionary = {}
## Every KayKit model uses the same texture atlas, so one material serves them all.
var _kit_material: Material


# ==========================================================================
# Materials & sounds
# ==========================================================================

func build_materials() -> void:
	print("Materials")
	mats["glow_red"] = _glow_material(Color(1.0, 0.12, 0.08), 3.0)

	var lava := _glow_material(Color(1.0, 0.36, 0.05), 1.6)
	mats["lava"] = lava

	mats["particle"] = _particle_material("smoke_04", false)
	mats["particle_glow"] = _particle_material("circle_05", true)
	(mats["particle_glow"] as StandardMaterial3D).albedo_color = Color(2.5, 2.5, 2.5, 1.0)
	mats["particle_solid"] = _particle_material("dirt_01", false)

	var telegraph := StandardMaterial3D.new()
	telegraph.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph.albedo_color = Color(1.0, 0.15, 0.05, 0.55)
	telegraph.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["telegraph"] = telegraph

	for key in mats.keys():
		mats[key] = save_res(mats[key], "res://materials/%s.tres" % key)


## Camera-facing particle sprite from the Kenney Particle Pack, tinted by the particle colour.
func _particle_material(texture: String, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://assets/kenney_particles/%s.png" % texture)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	return m


func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


func build_sounds() -> void:
	print("Sounds")
	var files := {
		"shoot": "laserSmall_001", "rocket": "thrusterFire_000", "explosion": "explosionCrunch_000", "hit": "impactMetal_light_000",
		"pickup": "pluck_001", "boost": "thrusterFire_002", "door": "doorClose_000", "purchase": "confirmation_002",
		"error": "error_004", "teleport": "forceField_000", "spike": "impactMetal_medium_000", "crate": "impactWood_heavy_000",
		"fireball": "lowFrequency_explosion_000",
	}
	for key in files:
		sounds[key] = load("res://assets/kenney_audio/%s.ogg" % files[key])
	var engine := (load("res://assets/kenney_audio/spaceEngineLow_000.ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	engine.loop = true
	sounds["engine"] = save_res(engine, ModelImport.DERIVED + "audio/engine_loop.res")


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


## A KayKit prop turned about X, for pieces that have to lie down.
func kit_tilted(parent: Node, node_name: String, key: String, position: Vector3, size: Vector3, pitch_degrees: float, only: String = "") -> Node3D:
	var holder := node3d(node_name, parent, position, Vector3(pitch_degrees, 0, 0))
	kit_node(holder, "Prop", key, Vector3.ZERO, size, 0.0, only)
	return holder


func _telegraph_line(parent: Node, scale_x: float = 1.0) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.16 * scale_x, 0.04, 1.0)
	box.material = mats["telegraph"]
	mesh_node("Line", box, parent, Vector3(0, 0, -0.5))


## The four shop parts that show up on the car.
func _upgrade_visual(key: String, visual: Node3D) -> void:
	match key:
		"armor_plates":
			for x in [-0.9, 0.9]:
				kit_node(visual, "Plate", "barrier", Vector3(x, 0.05, 0.2), Vector3(2.2, 0.45, 0.14), 90.0)
		"spoiler":
			for x in [-0.55, 0.55]:
				kit_node(visual, "Post", "column", Vector3(x, 0.17, 0), Vector3(0.12, 0.35, 0.12))
			kit_node(visual, "Wing", "barrier", Vector3(0, 0.4, 0.05), Vector3(1.8, 0.14, 0.45))
		"ram_plow":
			for side in [-1.0, 1.0]:
				kit_node(visual, "Blade", "barrier", Vector3(side * 0.5, 0, -0.15), Vector3(1.15, 0.5, 0.16), side * 25.0)
			kit_tilted(visual, "Teeth", "floor_tile_big_spikes", Vector3(0, 0, -0.42), Vector3(1.7, 0.4, 0.35), -90.0, "spikes")
		"nitro_tanks":
			for x in [-0.75, 0.75]:
				kit_tilted(visual, "Tank", "keg", Vector3(x, 0, 0), Vector3(0.34, 0.9, 0.34), 90.0)


func build_effects() -> void:
	print("Effects")
	_explosion("Explosion", 1.0, sounds["explosion"])
	_explosion("BigExplosion", 1.8, sounds["explosion"])

	var impact := with_script(node3d("SmallImpact"), "effects/OneShotEffect.gd", {"lifetime": 0.6})
	particles("Sparks", impact, {"amount": 8, "lifetime": 0.3, "one_shot": true, "explosiveness": 1.0, "emitting": false,
		"spread": 70.0, "vel_min": 3.0, "vel_max": 6.0, "gravity": Vector3(0, -12, 0), "size": 0.1,
		"color": Color(1, 0.9, 0.4), "color_end": Color(1, 0.4, 0.05, 0), "mat": "particle_glow"})
	save_scene(impact, "res://scenes/effects/SmallImpact.tscn", "SmallImpact")

	var fire := with_script(node3d("FireImpact"), "effects/OneShotEffect.gd", {"lifetime": 0.8})
	particles("Flames", fire, {"amount": 14, "lifetime": 0.45, "one_shot": true, "explosiveness": 1.0, "emitting": false,
		"spread": 180.0, "vel_min": 1.5, "vel_max": 4.0, "gravity": Vector3(0, 2, 0), "size": 0.3, "damping": 3.0,
		"color": Color(1, 0.75, 0.2), "color_end": Color(0.9, 0.15, 0.02, 0), "mat": "particle_glow"})
	_fade_light(fire, Color(1, 0.5, 0.15), 2.0, 5.0, 0.3)
	save_scene(fire, "res://scenes/effects/FireImpact.tscn", "FireImpact")

	var puff := with_script(node3d("SpawnPuff"), "effects/OneShotEffect.gd", {"lifetime": 1.2})
	particles("Smoke", puff, {"amount": 24, "lifetime": 0.9, "one_shot": true, "explosiveness": 0.9, "emitting": false,
		"radius": 1.0, "vel_min": 1.0, "vel_max": 2.5, "gravity": Vector3(0, 3, 0), "size": 0.4, "spread": 180.0,
		"color": Color(0.7, 0.35, 1.0), "color_end": Color(0.2, 0.1, 0.3, 0), "mat": "particle_glow"})
	save_scene(puff, "res://scenes/effects/SpawnPuff.tscn", "SpawnPuff")

	var chips := with_script(node3d("CrateBreak"), "effects/OneShotEffect.gd", {"lifetime": 1.3})
	particles("Chips", chips, {"amount": 14, "lifetime": 1.0, "one_shot": true, "explosiveness": 1.0, "emitting": false,
		"spread": 75.0, "vel_min": 3.0, "vel_max": 7.0, "gravity": Vector3(0, -18, 0), "size": 0.24, "radius": 0.5,
		"color": C.wood, "mat": "particle_solid", "shrink": false})
	particles("Dust", chips, {"amount": 8, "lifetime": 0.9, "one_shot": true, "explosiveness": 1.0, "emitting": false,
		"spread": 180.0, "vel_min": 0.5, "vel_max": 1.5, "gravity": Vector3(0, 1, 0), "size": 0.6, "radius": 0.5,
		"color": Color(0.75, 0.65, 0.5, 0.6), "color_end": Color(0.75, 0.65, 0.5, 0), "mat": "particle"})
	save_scene(chips, "res://scenes/effects/CrateBreak.tscn", "CrateBreak")

	var sparkle := with_script(node3d("Sparkle"), "effects/OneShotEffect.gd", {"lifetime": 1.5})
	particles("Sparks", sparkle, {"amount": 30, "lifetime": 1.0, "one_shot": true, "explosiveness": 0.8, "emitting": false,
		"radius": 1.6, "vel_min": 2.0, "vel_max": 4.0, "gravity": Vector3(0, 1, 0), "size": 0.15, "spread": 40.0,
		"color": Color(0.4, 0.95, 1.0), "color_end": Color(0.2, 0.6, 1.0, 0), "mat": "particle_glow"})
	save_scene(sparkle, "res://scenes/effects/Sparkle.tscn", "Sparkle")

	var landing := node3d("LandingMarker")
	sprite(landing, "Ring", "kenney_particles/circle_02", 3.8, Color(1.0, 0.15, 0.05, 0.9), Vector3(0, 0.04, 0))
	sprite(landing, "Centre", "kenney_icons/target", 1.2, Color(1.0, 0.25, 0.1, 0.8), Vector3(0, 0.06, 0))
	save_scene(landing, "res://scenes/effects/LandingMarker.tscn", "LandingMarker")


func _explosion(key: String, scale: float, sound: AudioStream) -> void:
	var root := with_script(node3d(key), "effects/OneShotEffect.gd", {"lifetime": 1.6, "sound": sound})
	particles("Fire", root, {"amount": int(28 * scale), "lifetime": 0.55, "one_shot": true, "explosiveness": 0.95, "emitting": false,
		"spread": 180.0, "vel_min": 3.0 * scale, "vel_max": 8.0 * scale, "gravity": Vector3(0, 1, 0), "damping": 6.0,
		"size": 0.45 * scale, "radius": 0.4 * scale, "color": Color(1, 0.85, 0.3), "color_end": Color(0.9, 0.2, 0.02, 0), "mat": "particle_glow"})
	particles("Smoke", root, {"amount": int(16 * scale), "lifetime": 1.3, "one_shot": true, "explosiveness": 0.9, "emitting": false,
		"spread": 180.0, "vel_min": 1.0, "vel_max": 3.0 * scale, "gravity": Vector3(0, 2.5, 0), "damping": 2.0,
		"size": 0.7 * scale, "radius": 0.5 * scale, "color": Color(0.25, 0.22, 0.2, 0.85), "color_end": Color(0.15, 0.15, 0.15, 0), "mat": "particle"})
	particles("Debris", root, {"amount": int(10 * scale), "lifetime": 1.0, "one_shot": true, "explosiveness": 1.0, "emitting": false,
		"spread": 70.0, "vel_min": 4.0, "vel_max": 9.0 * scale, "gravity": Vector3(0, -18, 0), "size": 0.18 * scale,
		"color": C.metal_dark, "mat": "particle_solid", "shrink": false})
	_fade_light(root, Color(1.0, 0.55, 0.2), 5.0 * scale, 9.0 * scale, 0.45)
	save_scene(root, "res://scenes/effects/%s.tscn" % key, key)


func _fade_light(parent: Node, color: Color, energy: float, light_range: float, duration: float) -> void:
	var light := omni(parent, Vector3(0, 1, 0), color, energy, light_range, "Flash")
	with_script(light, "effects/LightFade.gd", {"duration": duration})


# ==========================================================================
# Projectiles
# ==========================================================================

func build_projectiles() -> void:
	print("Projectiles")
	var bullet := with_script(make_area("Bullet", null, L_PLAYER_PROJ, L_WORLD | L_ENEMY | L_BREAKABLE), "projectiles/Bullet.gd",
		{"impact_effect": scenes["SmallImpact"]})
	bullet.set("monitorable", false)
	collision(bullet, sphere_shape(0.15))
	sprite(bullet, "Mesh", "kenney_particles/circle_05", 0.7, Color(1.0, 0.82, 0.3)).scale = Vector3(0.7, 1.0, 2.2)
	save_scene(bullet, "res://scenes/projectiles/Bullet.tscn", "Bullet")

	var rocket := with_script(make_area("Rocket", null, L_PLAYER_PROJ, L_WORLD | L_ENEMY | L_BREAKABLE), "projectiles/Rocket.gd",
		{"impact_effect": scenes["Explosion"], "default_splash_radius": 4.0, "edge_damage_ratio": 0.5})
	rocket.set("monitorable", false)
	collision(rocket, sphere_shape(0.25))
	kit_tilted(rocket, "Mesh", "bottle_A_brown", Vector3.ZERO, Vector3(0.32, 0.9, 0.32), -90.0)
	particles("Trail", rocket, {"amount": 24, "lifetime": 0.4, "spread": 10.0, "direction": Vector3(0, 0, 1), "vel_min": 1.0, "vel_max": 2.0,
		"gravity": Vector3(0, 1, 0), "size": 0.22, "color": Color(1, 0.8, 0.4), "color_end": Color(0.4, 0.4, 0.4, 0), "mat": "particle_glow"}, Vector3(0, 0, 0.35))
	var splash := make_area("SplashArea", rocket, 0, L_ENEMY | L_BREAKABLE)
	collision(splash, sphere_shape(3.5))
	save_scene(rocket, "res://scenes/projectiles/Rocket.tscn", "Rocket")

	var groups: Array[String] = ["player"]
	var fireball := with_script(make_area("EnemyFireball", null, L_ENEMY_PROJ, L_WORLD | L_PLAYER), "projectiles/Bullet.gd",
		{"impact_effect": scenes["FireImpact"], "hit_groups": groups})
	fireball.set("monitorable", false)
	collision(fireball, sphere_shape(0.3))
	sprite(fireball, "Mesh", "kenney_particles/fire_01", 1.3, Color(2.6, 1.2, 0.35), Vector3.ZERO, true)
	particles("Trail", fireball, {"amount": 20, "lifetime": 0.35, "spread": 25.0, "vel_min": 0.3, "vel_max": 0.8,
		"gravity": Vector3(0, 2, 0), "size": 0.25, "color": Color(1, 0.6, 0.15), "color_end": Color(0.6, 0.1, 0.02, 0), "mat": "particle_glow"})
	omni(fireball, Vector3.ZERO, Color(1, 0.5, 0.15), 1.5, 4.0)
	save_scene(fireball, "res://scenes/projectiles/EnemyFireball.tscn", "EnemyFireball")

	var shell := with_script(make_area("MortarShell", null, L_ENEMY_PROJ, L_WORLD | L_PLAYER), "projectiles/Rocket.gd",
		{"impact_effect": scenes["Explosion"], "hit_groups": groups, "default_splash_radius": 3.2, "knockback_force": 8.0, "align_to_velocity": false})
	shell.set("monitorable", false)
	collision(shell, sphere_shape(0.3))
	kit_node(shell, "Mesh", "keg", Vector3.ZERO, Vector3(0.55, 0.65, 0.55))
	particles("Trail", shell, {"amount": 20, "lifetime": 0.5, "spread": 15.0, "vel_min": 0.2, "vel_max": 0.6,
		"gravity": Vector3(0, 1, 0), "size": 0.25, "color": Color(0.7, 0.35, 1.0), "color_end": Color(0.2, 0.1, 0.3, 0), "mat": "particle_glow"})
	var shell_splash := make_area("SplashArea", shell, 0, L_PLAYER)
	collision(shell_splash, sphere_shape(3.2))
	save_scene(shell, "res://scenes/projectiles/MortarShell.tscn", "MortarShell")


# ==========================================================================
# Pickups, hazards and world pieces
# ==========================================================================

func build_hazards() -> void:
	print("Pickups & hazards")
	var scrap := with_script(node3d("ScrapPickup"), "hazards/ScrapPickup.gd", {"pickup_sound": sounds["pickup"]})
	var scrap_visual := node3d("Visual", scrap)
	kit_node(scrap_visual, "Mesh", "coin", Vector3.ZERO, Vector3(0.75, 0.27, 0.75)).rotation_degrees = Vector3(65, 0, 0)
	save_scene(scrap, "res://scenes/hazards/ScrapPickup.tscn", "ScrapPickup")

	var crate := RigidBody3D.new()
	crate.name = "LootCrate"
	crate.collision_layer = L_BREAKABLE
	crate.collision_mask = L_WORLD | L_ENEMY | L_BREAKABLE
	crate.mass = 12.0
	with_script(crate, "hazards/LootCrate.gd", {"max_health": 20.0, "scrap_value": 3, "scrap_pickup_scene": scenes["ScrapPickup"],
		"break_effect": scenes["CrateBreak"], "break_sound": sounds["crate"], "hit_sound": sounds["hit"]})
	collision(crate, box_shape(Vector3(1.4, 1.4, 1.4)))
	var touch := make_area("TouchArea", crate, 0, L_PLAYER)
	collision(touch, box_shape(Vector3(1.7, 1.7, 1.7)))
	kit_node(crate, "Mesh", "box_large", Vector3.ZERO, Vector3(1.4, 1.4, 1.4))
	save_scene(crate, "res://scenes/hazards/LootCrate.tscn", "LootCrate")

	# Treasure-vault only: a gold crate worth roughly half an upgrade.
	var gold := RigidBody3D.new()
	gold.name = "GoldCrate"
	gold.collision_layer = L_BREAKABLE
	gold.collision_mask = L_WORLD | L_ENEMY | L_BREAKABLE
	gold.mass = 20.0
	with_script(gold, "hazards/LootCrate.gd", {"max_health": 30.0, "scrap_value": 25, "scrap_pickup_scene": scenes["ScrapPickup"],
		"break_effect": scenes["Sparkle"], "break_sound": sounds["purchase"], "hit_sound": sounds["hit"]})
	collision(gold, box_shape(Vector3(1.4, 1.4, 1.4)))
	var gold_touch := make_area("TouchArea", gold, 0, L_PLAYER)
	collision(gold_touch, box_shape(Vector3(1.7, 1.7, 1.7)))
	kit_node(gold, "Mesh", "chest_gold", Vector3(0, -0.15, 0), Vector3(1.4, 1.1, 1.2))
	omni(gold, Vector3(0, 1.2, 0), Color(1.0, 0.8, 0.3), 1.2, 4.0)
	save_scene(gold, "res://scenes/hazards/GoldCrate.tscn", "GoldCrate")

	var spikes := with_script(node3d("SpikeTrap"), "hazards/SpikeTrap.gd", {"extend_sound": sounds["spike"], "damage": 15.0,
		"retracted_offset": Vector3(0, -0.85, 0), "warning_offset": Vector3(0, -0.62, 0)})
	kit_node(spikes, "Base", "floor_tile_big_spikes", Vector3(0, -0.02, 0), Vector3(3.0, 0.1, 3.0), 0.0, "floor_tile_big_spikes")
	var spike_node := node3d("Spikes", spikes)
	kit_node(spike_node, "Mesh", "floor_tile_big_spikes", Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 2.2), 0.0, "spikes")
	var hurt := make_area("HurtArea", spikes, L_TRIGGER, L_PLAYER | L_ENEMY)
	collision(hurt, box_shape(Vector3(2.8, 1.0, 2.8)), Vector3(0, 0.5, 0))
	var trigger := make_area("TriggerArea", spikes, L_TRIGGER, L_PLAYER)
	collision(trigger, box_shape(Vector3(4.6, 2.0, 4.6)), Vector3(0, 1, 0))
	var spike_audio := audio3d(spikes, "Audio", null, -4.0)
	spikes.set("audio_player", spike_audio)
	save_scene(spikes, "res://scenes/hazards/SpikeTrap.tscn", "SpikeTrap")

	var pad := with_script(make_area("BoostPad", null, L_TRIGGER, L_PLAYER), "hazards/BoostPad.gd", {"boost_speed": 30.0, "nitro_sound": sounds["boost"]})
	collision(pad, box_shape(Vector3(4.0, 0.8, 5.0)), Vector3(0, 0.4, 0))
	kit_node(pad, "Mesh", "floor_tile_big_grate", Vector3(0, 0.02, 0), Vector3(4.0, 0.12, 5.0))
	for i in 3:
		var chevron := Sprite3D.new()
		chevron.texture = load("res://assets/kenney_icons/up.png")
		chevron.axis = Vector3.AXIS_Y
		chevron.pixel_size = 0.022
		chevron.modulate = Color(0.45, 1.4, 1.8)
		chevron.shaded = false
		chevron.position = Vector3(0, 0.1, -1.5 + i * 1.4)
		attach(pad, chevron, "Chevron%d" % i)
	var pad_fx := particles("Effect", pad, {"amount": 24, "lifetime": 0.6, "one_shot": true, "explosiveness": 0.8, "emitting": false,
		"direction": Vector3(0, 0.5, -1), "spread": 20.0, "vel_min": 4.0, "vel_max": 8.0, "gravity": Vector3.ZERO, "radius": 1.2,
		"size": 0.15, "color": Color(0.4, 0.95, 1.0), "color_end": Color(0.2, 0.5, 1.0, 0), "mat": "particle_glow", "local_coords": true}, Vector3(0, 0.3, 0))
	pad.set("effect", pad_fx)
	pad.set("audio_player", audio3d(pad, "Audio"))
	omni(pad, Vector3(0, 0.8, 0), Color(0.3, 0.8, 1.0), 1.2, 5.0)
	save_scene(pad, "res://scenes/hazards/BoostPad.tscn", "BoostPad")

	var ramp := static_body("Ramp", null)
	# A wooden deck laid exactly along the collision slope, with a wall closing the high end and
	# painted stripes showing which way it climbs.
	var slope := rad_to_deg(atan(1.2 / 4.5))
	var deck_length := Vector2(4.5, 1.2).length()
	var deck_normal := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(slope))
	kit_tilted(ramp, "Deck", "floor_wood_large", Vector3(0, 0.6, 0) - deck_normal * 0.08, Vector3(8.0, 0.16, deck_length), slope)
	kit_node(ramp, "Back", "wall", Vector3(0, 0.52, -2.18), Vector3(8.0, 1.04, 0.14))
	for i in 5:
		var z := -1.8 + i * 0.9
		var stripe := flat_box(ramp, Vector3(0, 1.2 * (0.5 - z / 4.5) + 0.03, z), Vector3(7.4, 0.03, 0.3), C.yellow if i % 2 == 0 else C.black)
		stripe.rotation_degrees.x = slope
	var ramp_shape := ConvexPolygonShape3D.new()
	ramp_shape.points = PackedVector3Array([
		Vector3(-4, 0, -2.25), Vector3(4, 0, -2.25), Vector3(4, 0, 2.25), Vector3(-4, 0, 2.25),
		Vector3(-4, 1.2, -2.25), Vector3(4, 1.2, -2.25)])
	collision(ramp, ramp_shape)
	save_scene(ramp, "res://scenes/hazards/Ramp.tscn", "Ramp")

	var torch := node3d("Torch")
	kit_node(torch, "Mesh", "torch_mounted", Vector3(0, 0.1, 0.3), Vector3(0.45, 0.95, 0.55))
	particles("Flame", torch, {"amount": 10, "lifetime": 0.5, "spread": 12.0, "vel_min": 0.4, "vel_max": 0.9, "gravity": Vector3(0, 1, 0),
		"size": 0.14, "radius": 0.05, "color": Color(1, 0.75, 0.25), "color_end": Color(1, 0.2, 0.0, 0), "mat": "particle_glow"}, Vector3(0, 0.62, 0.45))
	var torch_light := omni(torch, Vector3(0, 0.6, 0.45), Color(1.0, 0.62, 0.3), 2.2, 11.0)
	with_script(torch_light, "effects/Flicker.gd")
	save_scene(torch, "res://scenes/world/props/Torch.tscn", "Torch")

	var brazier := node3d("Brazier")
	kit_node(brazier, "Stand", "column", Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0))
	kit_node(brazier, "Candles", "candle_triple", Vector3(0, 1.45, 0), Vector3(0.75, 0.5, 0.6))
	var brazier_light := omni(brazier, Vector3(0, 1.9, 0), Color(1.0, 0.55, 0.25), 2.8, 13.0)
	with_script(brazier_light, "effects/Flicker.gd")
	particles("Embers", brazier, {"amount": 10, "lifetime": 1.2, "spread": 20.0, "vel_min": 0.5, "vel_max": 1.5,
		"gravity": Vector3(0, 1, 0), "size": 0.08, "radius": 0.3, "color": Color(1, 0.7, 0.2), "color_end": Color(1, 0.2, 0.0, 0), "mat": "particle_glow"}, Vector3(0, 1.4, 0))
	save_scene(brazier, "res://scenes/world/props/Brazier.tscn", "Brazier")

	_build_door()
	_build_teleporter()


func _build_door() -> void:
	var door := with_script(node3d("Door"), "world/Door.gd", {"lock_sound": sounds["door"], "unlock_sound": sounds["door"],
		"open_offset": Vector3(0, -4.4, 0), "move_duration": 0.45})
	var frame := node3d("Frame", door)
	for x in [-4.55, 4.55]:
		kit_node(frame, "Post", "pillar", Vector3(x, 2.6, 0), Vector3(1.3, 5.2, 1.6))
	kit_node(frame, "Beam", "barrier", Vector3(0, 5.6, 0), Vector3(10.4, 1.0, 1.8))
	var gate := AnimatableBody3D.new()
	gate.collision_layer = L_WORLD
	gate.collision_mask = 0
	attach(door, gate, "Gate")
	# Tall so a locked gate can't be jumped; Door.gd disables it while the gate is open.
	collision(gate, box_shape(Vector3(8.0, 16.0, 0.5)), Vector3(0, 8.0, 0))
	for x in [-2.0, 2.0]:
		kit_node(gate, "Mesh", "wall_gated", Vector3(x, 2.0, 0), Vector3(4.0, 4.4, 0.4))
	var indicator := node3d("LockedLight", door, Vector3(0, 4.7, 0))
	var orb := SphereMesh.new()
	orb.radius = 0.25
	orb.height = 0.5
	orb.material = mats["glow_red"]
	mesh_node("Orb", orb, indicator)
	omni(indicator, Vector3.ZERO, Color(1, 0.15, 0.1), 2.5, 7.0)
	var audio := audio3d(door, "Audio", null, -2.0)
	set_props(door, {"gate": gate, "locked_indicator": indicator, "audio_player": audio})
	save_scene(door, "res://scenes/world/Door.tscn", "Door")


func _build_teleporter() -> void:
	var tp := with_script(make_area("Teleporter", null, L_TRIGGER, L_PLAYER), "world/Teleporter.gd",
		{"activate_sound": sounds["teleport"], "teleport_sound": sounds["teleport"]})
	var shape := CylinderShape3D.new()
	shape.radius = 1.7
	shape.height = 2.0
	collision(tp, shape, Vector3(0, 1, 0))
	var base := node3d("Base", tp)
	kit_node(base, "Plate", "floor_tile_big_grate", Vector3(0, 0.1, 0), Vector3(3.6, 0.2, 3.6))
	var posts: Array[Vector3] = []
	for i in 3:
		var angle := TAU * i / 3.0 + PI * 0.5
		posts.append(Vector3(cos(angle) * 2.0, 0.0, sin(angle) * 2.0))
		kit_node(base, "Post", "column", posts[i] + Vector3(0, 0.85, 0), Vector3(0.45, 1.7, 0.45))
	var active := node3d("ActiveVisual", tp)
	sprite(active, "Glow", "kenney_particles/magic_05", 3.8, Color(0.5, 1.8, 2.2), Vector3(0, 0.24, 0))
	for post in posts:
		sprite(active, "Tip", "kenney_particles/circle_05", 1.0, Color(0.5, 1.8, 2.2), post + Vector3(0, 1.95, 0), true)
	var ring := node3d("Ring", active, Vector3(0, 1.3, 0))
	with_script(ring, "effects/Spin.gd", {"speed": Vector3(0, 1.6, 0), "bob_height": 0.2})
	sprite(ring, "Mesh", "kenney_particles/circle_02", 3.2, Color(0.5, 1.8, 2.2))
	omni(active, Vector3(0, 1.5, 0), Color(0.3, 0.85, 1.0), 3.0, 10.0)
	particles("Motes", active, {"amount": 24, "lifetime": 1.4, "spread": 5.0, "vel_min": 1.0, "vel_max": 2.5, "gravity": Vector3.ZERO,
		"radius": 1.3, "size": 0.12, "color": Color(0.4, 0.95, 1.0), "color_end": Color(0.3, 0.7, 1.0, 0), "mat": "particle_glow"}, Vector3(0, 0.3, 0))
	var inactive := node3d("InactiveVisual", tp)
	sprite(inactive, "Dim", "kenney_particles/magic_05", 3.8, Color(0.15, 0.4, 0.45, 0.7), Vector3(0, 0.24, 0))
	save_scene(tp, "res://scenes/world/Teleporter.tscn", "Teleporter")


# ==========================================================================
# Weapons, player and enemies
# ==========================================================================

func build_weapons() -> void:
	print("Weapons")
	# [key, pack model, scale, keeps a stationary base (ground plate and pedestal)]
	for entry in [["autocannon", "GatelngGunTurret", 0.28, false], ["twin_cannon", "GunCannonTurret", 0.24, false],
			["rocket_pod", "MissileTurret", 0.23, false], ["auto_turret", "PlasmaTurret", 0.28, true]]:
		var node_name: String = entry[0].to_pascal_case() + "Model"
		var model := node3d(node_name)
		_turret(model, TURRETS + entry[1] + ".glb", entry[0], entry[2], entry[3])
		var model_path := "res://scenes/weapons/%s.tscn" % node_name
		keep_transforms(model, model_path, ["."])
		save_scene(model, model_path, entry[0] + "_model")

	var autocannon := WeaponResource.new()
	set_props(autocannon, {"weapon_name": "Autocannon", "projectile_scene": scenes["Bullet"], "damage": 10.0, "fire_rate": 4.0,
		"projectile_speed": 40.0, "projectile_lifetime": 0.625, "spread_degrees": 1.0,
		"fire_sound": sounds["shoot"], "model_scene": scenes["autocannon_model"]})
	scenes["weapon_autocannon"] = save_res(autocannon, "res://data/weapons/autocannon.tres")

	var twin := WeaponResource.new()
	set_props(twin, {"weapon_name": "Twin Cannon", "projectile_scene": scenes["Bullet"], "damage": 7.0, "fire_rate": 5.0,
		"projectile_speed": 45.0, "projectile_lifetime": 0.6, "projectiles_per_shot": 2, "spread_degrees": 3.0,
		"fire_sound": sounds["shoot"], "model_scene": scenes["twin_cannon_model"]})
	scenes["weapon_twin"] = save_res(twin, "res://data/weapons/twin_cannon.tres")

	var auto_turret := WeaponResource.new()
	set_props(auto_turret, {"weapon_name": "Auto Turret", "projectile_scene": scenes["Bullet"], "damage": 6.0, "fire_rate": 3.0,
		"projectile_speed": 45.0, "projectile_lifetime": 0.5, "spread_degrees": 1.5, "detection_range": 15.0,
		"turn_speed": 4.0, "fire_sound": sounds["shoot"], "model_scene": scenes["auto_turret_model"]})
	scenes["weapon_auto_turret"] = save_res(auto_turret, "res://data/weapons/auto_turret.tres")

	var rockets := WeaponResource.new()
	set_props(rockets, {"weapon_name": "Rocket Pod", "projectile_scene": scenes["Rocket"], "damage": 35.0, "fire_rate": 1.0 / 1.2,
		"projectile_speed": 30.0, "projectile_lifetime": 1.4, "spread_degrees": 0.0, "splash_radius": 4.0,
		"fire_sound": sounds["rocket"], "model_scene": scenes["rocket_pod_model"]})
	scenes["weapon_rockets"] = save_res(rockets, "res://data/weapons/rocket_pod.tres")

	for key in ["armor_plates", "spoiler", "ram_plow", "nitro_tanks"]:
		var visual := node3d(key.to_pascal_case())
		_upgrade_visual(key, visual)
		save_scene(visual, "res://scenes/upgrades/%s.tscn" % key.to_pascal_case(), key + "_visual")


func build_player() -> void:
	print("Player")
	var root := CharacterBody3D.new()
	root.name = "PlayerVehicle"
	root.collision_layer = L_PLAYER
	root.collision_mask = L_WORLD | L_ENEMY
	with_script(root, "player/PlayerVehicle.gd")
	collision(root, box_shape(Vector3(1.9, 1.0, 3.3)), Vector3(0, 0.5, 0))

	var visual := node3d("VisualRoot", root)
	var front: Array[Node3D] = []
	var rear: Array[Node3D] = []
	_player_model(visual, front, rear)

	var drift: Array[GPUParticles3D] = []
	for x in [-0.7, 0.7]:
		drift.append(particles("DriftSmoke" + ("L" if x < 0 else "R"), visual, {"amount": 40, "lifetime": 0.9, "emitting": false,
			"spread": 40.0, "vel_min": 0.5, "vel_max": 1.5, "gravity": Vector3(0, 1.2, 0), "size": 0.45, "radius": 0.2,
			"color": Color(0.8, 0.75, 0.7, 0.7), "color_end": Color(0.5, 0.48, 0.45, 0), "mat": "particle"}, Vector3(x, 0.15, 1.1)))
	var sparks: Array[GPUParticles3D] = []
	for x in [-0.7, 0.7]:
		sparks.append(particles("DriftSparks" + ("L" if x < 0 else "R"), visual, {"amount": 24, "lifetime": 0.25, "emitting": false,
			"direction": Vector3(0, 0.6, 1), "spread": 35.0, "vel_min": 2.0, "vel_max": 5.0, "gravity": Vector3(0, -9, 0), "size": 0.1,
			"radius": 0.1, "color": Color.WHITE, "color_end": Color(1, 1, 1, 0), "mat": "particle_glow"}, Vector3(x, 0.12, 1.45)))
	var boost := particles("BoostFlame", visual, {"amount": 36, "lifetime": 0.3, "emitting": false, "direction": Vector3(0, 0.4, 1),
		"spread": 12.0, "vel_min": 4.0, "vel_max": 7.0, "gravity": Vector3.ZERO, "size": 0.22, "radius": 0.08,
		"color": Color(0.5, 0.9, 1.0), "color_end": Color(1.0, 0.4, 0.1, 0), "mat": "particle_glow"}, Vector3(0, 1.45, 1.95))

	var mounts := node3d("Mounts", visual)
	node3d("FrontMount", mounts, Vector3(0, 0.62, -1.75))
	node3d("SideMounts", mounts, Vector3(0, 0.82, 0))
	node3d("RearMount", mounts, Vector3(0, 0.95, 1.6))
	node3d("TankMount", mounts, Vector3(0, 0.85, 1.35))

	var gun := MainGun.new()
	gun.name = "MainGun"
	gun.position = Vector3(0, 1.05, -0.95)
	visual.add_child(gun)
	var gun_muzzle := marker("Muzzle", gun, Vector3(0, 0.3, -0.7))
	var gun_flash := _muzzle_flash(gun_muzzle)
	var reticle := node3d("AimReticle", gun)
	reticle.visible = false
	sprite(reticle, "Mesh", "kenney_icons/target", 2.4, Color(0.4, 1.6, 2.0))
	set_props(gun, {"weapon": scenes["weapon_autocannon"], "slot_name": "main", "muzzle": gun_muzzle, "muzzle_flash": gun_flash,
		"audio_player": audio3d(gun, "FireSound", sounds["shoot"], -8.0)})

	var launcher := RocketLauncher.new()
	launcher.name = "RocketLauncher"
	launcher.position = Vector3(0, 1.5, 0.0)
	visual.add_child(launcher)
	var rocket_muzzle := marker("Muzzle", launcher, Vector3(0, 0.3, -0.4))
	set_props(launcher, {"weapon": scenes["weapon_rockets"], "slot_name": "rocket", "muzzle": rocket_muzzle,
		"audio_player": audio3d(launcher, "FireSound", sounds["rocket"], -3.0)})

	var turret := TurretController.new()
	turret.name = "RoofTurret"
	turret.position = Vector3(0, 1.1, 1.15)
	# Rests facing backward; its firing arc is centred on this yaw.
	turret.rotation.y = PI
	visual.add_child(turret)
	var muzzle := marker("Muzzle", turret, Vector3(0, 0.5, -0.7))
	var flash := _muzzle_flash(muzzle)
	var detection := make_area("DetectionArea", turret, 0, L_ENEMY | L_BREAKABLE)
	# A non-monitorable area counts as static in Godot Physics and never sees static bodies (dummies).
	detection.monitorable = true
	collision(detection, sphere_shape(15.0))
	set_props(turret, {"weapon": scenes["weapon_auto_turret"], "muzzle": muzzle, "muzzle_flash": flash,
		"audio_player": audio3d(turret, "FireSound", sounds["shoot"], -11.0), "detection_area": detection})

	for mount in [gun, launcher, turret]:
		var preview := WeaponPreview.new()
		preview.name = "WeaponPreview"
		mount.add_child(preview)

	var engine := audio3d(root, "EngineAudio", sounds["engine"], -16.0)
	set_props(root, {"visual_root": visual, "mounts_root": mounts, "drift_particles": drift, "spark_particles": sparks, "boost_particles": boost,
		"engine_audio": engine, "front_wheels": front, "rear_wheels": rear, "wheel_radius": 0.36, "death_effect": scenes["BigExplosion"]})
	var player_path := "res://scenes/player/PlayerVehicle.tscn"
	var placed: Array = []
	for mount in mounts.get_children():
		placed.append(root.get_path_to(mount))
	for mount in [gun, launcher, turret]:
		placed.append(root.get_path_to(mount))
		placed.append(root.get_path_to(mount.get_node("Muzzle")))
	keep_transforms(root, player_path, placed)
	save_scene(root, player_path, "PlayerVehicle")


## The player's truck: body meshes under "Body", each wheel under its own pivot so it can spin.
func _player_model(visual: Node3D, front: Array[Node3D], rear: Array[Node3D]) -> void:
	var parts := ModelImport.parts(VehicleCast.PLAYER)
	var box := ModelImport.bounds(parts)
	var fitted := ModelImport.fit(box, ModelImport.scale_for(box, 3.5, 1.95))
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load("res://assets/sami_truck/Truck.png")
	paint.ao_enabled = true
	paint.ao_texture = load("res://assets/sami_truck/Truck_AO.png")
	paint.roughness = 0.8
	paint = save_res(paint, "res://assets/derived/player/paint.tres")
	var body := node3d("Body", visual)
	for part in parts:
		var mesh := ModelImport.save_part(part["mesh"], "player", part["name"], paint)
		var xform: Transform3D = fitted * (part["xform"] as Transform3D)
		var lower := String(part["name"]).to_lower()
		if not (lower.contains("tire") or lower.contains("wheel")) or lower.contains("spare"):
			var piece := mesh_node(part["name"], mesh, body)
			piece.transform = xform
			continue
		# A part may hold both wheels of an axle or one; either way the pivot sits on the axle.
		var centre: Vector3 = (xform * mesh.get_aabb()).get_center()
		var is_front := centre.z < 0.0
		var pivot := node3d("Wheel%s%d" % ["F" if is_front else "R", front.size() + rear.size()], visual, centre)
		var wheel := mesh_node("Mesh", mesh, pivot)
		wheel.transform = Transform3D(Basis.IDENTITY, -centre) * xform
		(front if is_front else rear).append(pivot)
	if front.is_empty() or rear.is_empty():
		fail("player model: no front/rear wheels found")


## A turret from the pack standing on the weapon mount. With `has_base`, the ground plate and the
## pedestal go under a "Base" node that stays still while the mount turns; otherwise the plate is omitted.
func _turret(parent: Node3D, path: String, folder: String, scale: float, has_base: bool) -> void:
	var parts: Array[Dictionary] = []
	for part in ModelImport.parts(path):
		if has_base or not String(part["name"]).begins_with("Base"):
			parts.append(part)
	var box := ModelImport.bounds(parts)
	# Centre on the model's own turning axis, not on the box, which a long barrel pulls forward.
	var basis := ModelImport.TURN.scaled(Vector3.ONE * scale)
	var fitted := Transform3D(basis, -(basis * Vector3(0.0, box.position.y, 0.0)))
	var base: Node3D = node3d("Base", parent) if has_base else null
	for part in parts:
		var part_name := String(part["name"])
		var mesh: Mesh = part["mesh"]
		var xform := fitted * (part["xform"] as Transform3D)
		var holder: Node3D = base if has_base and part_name.begins_with("Base") else parent
		if has_base and part_name.begins_with("Middle"):
			var split := ModelImport.split_lowest(mesh, xform)
			mesh = split[1]
			var pedestal := mesh_node("Pedestal", ModelImport.save_part(split[0], folder, "Pedestal"), base)
			pedestal.transform = xform
		var piece := mesh_node(part_name, ModelImport.save_part(mesh, folder, part_name), holder)
		piece.transform = xform


# --------------------------------------------------------------------------
# KayKit pieces, stretched to fill a given box so gameplay sizes stay as they are
# --------------------------------------------------------------------------

## [{"mesh", "xform"}] placing the KayKit model `key` so it fills the box `center` / `size`
## (size is measured before the yaw). `only` keeps just the part with that name.
func kit_fit(key: String, center: Vector3, size: Vector3, yaw_degrees: float = 0.0, only: String = "") -> Array[Dictionary]:
	if not _kit_cache.has(key):
		var loaded := ModelImport.parts(KIT + key + ".gltf")
		for part in loaded:
			if _kit_material == null:
				_kit_material = save_res((part["mesh"] as Mesh).surface_get_material(0).duplicate(), ModelImport.DERIVED + "kaykit/dungeon.tres") as Material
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


func _muzzle_flash(muzzle: Node) -> GPUParticles3D:
	return particles("MuzzleFlash", muzzle, {"amount": 6, "lifetime": 0.08, "one_shot": true, "explosiveness": 1.0, "emitting": false,
		"direction": Vector3(0, 0, -1), "spread": 25.0, "vel_min": 2.0, "vel_max": 4.0, "gravity": Vector3.ZERO, "size": 0.18,
		"color": Color(1, 0.85, 0.4), "color_end": Color(1, 0.4, 0.1, 0), "mat": "particle_glow", "local_coords": true})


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


# ==========================================================================
# Shop upgrades
# ==========================================================================

func build_upgrades() -> void:
	print("Upgrades")
	var cat := UpgradeResource.Category
	var flat := UpgradeResource.ModifierMode.FLAT
	var percent := UpgradeResource.ModifierMode.PERCENT
	var list := [
		["engine_turbo", "Turbo Charger", "Bigger turbo, higher top speed.", cat.ENGINES, "top_speed", 2.5, flat, 70, 5, "bolt", C.orange, {"visual_scene": scenes["spoiler_visual"], "visual_attach_point": "RearMount"}],
		["engine_torque", "Torque Tune", "Faster acceleration out of corners.", cat.ENGINES, "acceleration", 4.0, flat, 60, 5, "bars_h", C.orange, {}],
		["nitro_tank", "Nitro Tanks", "Store more boost.", cat.ENGINES, "boost_capacity", 25.0, flat, 75, 3, "tank", C.blue, {"visual_scene": scenes["nitro_tanks_visual"], "visual_attach_point": "TankMount"}],
		["armor_plating", "Armor Plating", "More hull points.", cat.ARMOR, "max_health", 25.0, flat, 75, 5, "plus", C.red, {"visual_scene": scenes["armor_plates_visual"], "visual_attach_point": "SideMounts"}],
		["reactive_armor", "Bone Ram Plow", "Spiked plow. Shrugs off damage.", cat.ARMOR, "armor", 15.0, flat, 90, 4, "shield", C.bone, {"visual_scene": scenes["ram_plow_visual"], "visual_attach_point": "FrontMount"}],
		["grippy_tires", "Grippy Tires", "Corner harder with less slide.", cat.TIRES, "grip", 2.0, flat, 55, 4, "ring", C.metal, {}],
		["drift_tires", "Drift Compound", "Longer, looser drifts.", cat.TIRES, "drift_factor", 0.03, flat, 55, 3, "drift", C.yellow, {}],
		["hot_rounds", "Hot Rounds", "Every weapon hits harder.", cat.WEAPONS, "weapon_damage_multiplier", 0.15, flat, 85, 5, "flame", C.orange, {}],
		["rapid_loader", "Rapid Loader", "Weapons fire faster.", cat.WEAPONS, "fire_rate_multiplier", 0.1, percent, 85, 5, "bars_v", C.yellow, {}],
		["twin_cannon_unlock", "Twin Cannon", "Swap the main gun for a twin-barrel cannon.", cat.WEAPONS, "none", 0.0, flat, 160, 1, "twin", C.chrome, {"weapon_unlock": scenes["weapon_twin"], "weapon_slot": "main"}],
		["auto_turret", "Auto Turret", "A roof turret that picks and shoots nearby enemies on its own.", cat.WEAPONS, "none", 0.0, flat, 220, 1, "ring", C.red, {"unlock_flag": "auto_turret", "unlock_label": "Auto-targeting turret"}],
		["gunner_rig", "Gunner Rig", "Aim the main gun and rockets freely with the mouse, or the right stick on a gamepad.", cat.WEAPONS, "none", 0.0, flat, 160, 1, "crosshair", C.teal, {"unlock_flag": "gunner_rig", "unlock_label": "Manual aim"}],
		["scrap_magnet", "Scrap Magnet", "Scrap flies to you from farther away.", cat.UTILITY, "magnet_range", 12.0, flat, 50, 2, "magnet", C.red, {}],
		["scrap_vacuum", "Scrap Vacuum", "Every piece of scrap in the room you're in flies straight to you.", cat.UTILITY, "none", 0.0, flat, 130, 1, "magnet", C.purple, {"unlock_flag": "scrap_vacuum", "unlock_label": "Auto-collect scrap in your room"}],
	]
	for entry in list:
		var item := UpgradeResource.new()
		var icon := load("res://assets/kenney_icons/%s.png" % UPGRADE_ICONS[entry[0]]) as Texture2D
		set_props(item, {"id": entry[0], "display_name": entry[1], "description": entry[2], "category": entry[3],
			"target_stat": entry[4], "modifier_value": entry[5], "modifier_mode": entry[6], "base_cost": entry[7],
			"max_tier": entry[8], "icon": icon})
		set_props(item, entry[11])
		save_res(item, "res://data/upgrades/%s.tres" % entry[0])
