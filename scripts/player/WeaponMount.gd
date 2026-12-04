class_name WeaponMount
extends Node3D
## Base for anything that fires a WeaponResource: cooldown, PlayerData damage/fire-rate
## multipliers, spread, muzzle flash, sound, weapon swaps bought in the shop and the weapon model.
## Use TurretController, MainGun or RocketLauncher on actual nodes.

signal fired(weapon: WeaponResource)
signal weapon_changed(weapon: WeaponResource)

@export var weapon: WeaponResource
## Key in PlayerData.equipped_weapons ("main", "rocket"...). Shop weapon unlocks for this
## slot replace `weapon`. Leave empty for mounts that should never change.
@export var slot_name: String = ""
## Projectiles spawn here travelling along its -Z. Defaults to the child named "Muzzle".
@export var muzzle: Marker3D
@export var muzzle_flash: GPUParticles3D
@export var audio_player: AudioStreamPlayer3D
## Apply PlayerData.weapon_damage_multiplier / fire_rate_multiplier.
@export var use_player_stats: bool = true

var _cooldown: float = 0.0
var _owner_body: CollisionObject3D
var _weapon_model: Node3D
## The weapon model's "Base" node, which stays put while the mount turns (may be absent).
var _static_base: Node3D
var _static_base_rest: Transform3D
## The mount's yaw as placed in the scene.
var _rest_yaw: float = 0.0


func _ready() -> void:
	if muzzle == null:
		muzzle = get_node_or_null("Muzzle") as Marker3D
	_owner_body = _find_owner_body()
	_rest_yaw = rotation.y
	set_notify_local_transform(true)
	refresh_weapon()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		_hold_base_still()


func refresh_weapon() -> void:
	if slot_name != "" and PlayerData.equipped_weapons.has(slot_name):
		var path := String(PlayerData.equipped_weapons[slot_name])
		if ResourceLoader.exists(path):
			var unlocked := load(path) as WeaponResource
			if unlocked != null:
				weapon = unlocked
	_update_weapon_model()
	weapon_changed.emit(weapon)


func can_fire() -> bool:
	return weapon != null and weapon.projectile_scene != null and _cooldown <= 0.0


func get_damage() -> float:
	var multiplier: float = PlayerData.weapon_damage_multiplier if use_player_stats else 1.0
	return weapon.damage * multiplier


func get_fire_interval() -> float:
	var multiplier: float = PlayerData.fire_rate_multiplier if use_player_stats else 1.0
	return 1.0 / maxf(weapon.fire_rate * multiplier, 0.01)


## Seconds until the weapon can fire again.
func get_reload_left() -> float:
	return _cooldown


## Where projectiles appear.
func get_shot_origin() -> Vector3:
	return muzzle.global_position if muzzle != null else global_position


## Where the first sweep of a projectile begins.
func get_sweep_start() -> Vector3:
	return get_shot_origin()


## Fires along `direction` (or the muzzle's -Z when zero). Returns false while on cooldown.
func fire(direction: Vector3 = Vector3.ZERO) -> bool:
	if not can_fire():
		return false
	_cooldown = get_fire_interval()
	var origin: Transform3D = muzzle.global_transform if muzzle != null else global_transform
	var base_direction := direction.normalized() if direction != Vector3.ZERO else -origin.basis.z.normalized()
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root

	for _i in maxi(weapon.projectiles_per_shot, 1):
		var projectile := weapon.projectile_scene.instantiate() as Bullet
		if projectile == null:
			push_warning("WeaponMount: projectile_scene root must use Bullet.gd or Rocket.gd.")
			return false
		parent.add_child(projectile)
		projectile.global_position = get_shot_origin()
		var spread := deg_to_rad(randf_range(-weapon.spread_degrees, weapon.spread_degrees))
		projectile.setup(base_direction.rotated(Vector3.UP, spread), weapon.projectile_speed, get_damage(), weapon.projectile_lifetime, weapon.splash_radius, _owner_body)
		projectile.sweep_start = get_sweep_start()

	if audio_player != null:
		if weapon.fire_sound != null:
			audio_player.stream = weapon.fire_sound
		audio_player.play()
	if muzzle_flash != null:
		muzzle_flash.restart()
	fired.emit(weapon)
	return true


func _update_weapon_model() -> void:
	if _weapon_model != null:
		_weapon_model.queue_free()
		_weapon_model = null
		_static_base = null
	if weapon != null and weapon.model_scene != null:
		_weapon_model = weapon.model_scene.instantiate() as Node3D
		if _weapon_model != null:
			add_child(_weapon_model)
			_static_base = _weapon_model.get_node_or_null("Base") as Node3D
			if _static_base != null:
				_static_base_rest = _static_base.transform
				_hold_base_still()


## Undoes the mount's swivel on the model's base, so only the parts above it appear to turn.
func _hold_base_still() -> void:
	if _static_base == null:
		return
	var undo := Transform3D(Basis(Vector3.UP, _rest_yaw - rotation.y))
	var model := _weapon_model.transform
	_static_base.transform = model.affine_inverse() * undo * model * _static_base_rest


func _find_owner_body() -> CollisionObject3D:
	var node := get_parent()
	while node != null:
		if node is CollisionObject3D:
			return node as CollisionObject3D
		node = node.get_parent()
	return null
