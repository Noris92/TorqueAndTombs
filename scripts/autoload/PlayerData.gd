extends Node
## Autoload singleton "PlayerData".
## Holds persistent vehicle stats, upgrade tiers, unlocked weapons, scrap currency and save/load.
## Register in Project Settings > Globals > Autoload as "PlayerData" (above GameManager).

signal stats_changed
signal health_changed(current: float, maximum: float)
signal scrap_changed(amount: int)
signal player_died
signal upgrade_purchased(item: UpgradeResource)

const SAVE_VERSION: int = 1

## Test runners point this elsewhere, so they never touch the player's save.
var save_path: String = "user://torque_tombs_save.json"
## False once a scenario has replaced the save (test scenes). Nothing is written or deleted
## for the rest of the session.
var saving_enabled: bool = true

## Stats before upgrades.
@export var base_stats: PlayerStats

# --- Runtime stats: (base + flat modifiers) * (1 + percent modifiers). See PlayerStats. ---
var max_health: float
var current_health: float
var armor: float
var acceleration: float
var top_speed: float
var friction: float
var grip: float
var drift_factor: float
var boost_capacity: float
var weapon_damage_multiplier: float
var fire_rate_multiplier: float
var magnet_range: float

var scrap_currency: int = 0
var tutorial_completed: bool = false
## Successful runs so far; this is the "depth" that makes enemies tougher.
var runs_completed: int = 0
var best_score: int = 0

## upgrade id -> purchased tier
var purchased_tiers: Dictionary = {}
## weapon slot name -> WeaponResource path
var equipped_weapons: Dictionary = {}
## mount point name -> path of the UpgradeResource whose part is shown there
var attached_visuals: Dictionary = {}
## Feature unlocks bought in the shop (e.g. "gunner_rig") -> true
var unlocked_flags: Dictionary = {}

var _flat_modifiers: Dictionary = {}
var _percent_modifiers: Dictionary = {}


func _ready() -> void:
	load_game()
	recalculate_stats()
	heal_full()


# --------------------------------------------------------------------------
# Stats
# --------------------------------------------------------------------------

func recalculate_stats() -> void:
	for stat_name in base_stats.get_stat_names():
		var base_value: float = base_stats.get(stat_name)
		var flat: float = _flat_modifiers.get(stat_name, 0.0)
		var percent: float = _percent_modifiers.get(stat_name, 0.0)
		set(stat_name, (base_value + flat) * (1.0 + percent))
	drift_factor = clampf(drift_factor, 0.0, 0.98)
	current_health = minf(current_health, max_health)
	stats_changed.emit()
	health_changed.emit(current_health, max_health)


func get_stat(stat_name: String) -> float:
	return float(get(stat_name))


func add_stat_modifier(stat_name: String, value: float, is_percent: bool) -> void:
	if not base_stats.get_stat_names().has(stat_name):
		push_warning("PlayerData: unknown stat '%s'." % stat_name)
		return
	var target: Dictionary = _percent_modifiers if is_percent else _flat_modifiers
	target[stat_name] = float(target.get(stat_name, 0.0)) + value
	recalculate_stats()


# --------------------------------------------------------------------------
# Health
# --------------------------------------------------------------------------

## Applies armor and returns the damage actually taken.
func take_damage(amount: float) -> float:
	if current_health <= 0.0 or amount <= 0.0:
		return 0.0
	var reduced: float = amount * (100.0 / (100.0 + maxf(armor, 0.0)))
	current_health = maxf(current_health - reduced, 0.0)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		player_died.emit()
	return reduced


func heal(amount: float) -> void:
	if current_health <= 0.0:
		return
	current_health = minf(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


func heal_full() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


func is_dead() -> bool:
	return current_health <= 0.0


func reset_for_run() -> void:
	heal_full()


# --------------------------------------------------------------------------
# Scrap
# --------------------------------------------------------------------------

func add_scrap(amount: int) -> void:
	if amount == 0:
		return
	scrap_currency = maxi(scrap_currency + amount, 0)
	scrap_changed.emit(scrap_currency)


func can_afford(cost: int) -> bool:
	return scrap_currency >= cost


func spend_scrap(amount: int) -> bool:
	if amount <= 0:
		return true
	if not can_afford(amount):
		return false
	scrap_currency -= amount
	scrap_changed.emit(scrap_currency)
	return true


# --------------------------------------------------------------------------
# Upgrades
# --------------------------------------------------------------------------

func get_upgrade_tier(upgrade_id: String) -> int:
	return int(purchased_tiers.get(upgrade_id, 0))


func get_upgrade_cost(item: UpgradeResource) -> int:
	return item.get_cost(get_upgrade_tier(item.get_id()))


func is_upgrade_maxed(item: UpgradeResource) -> bool:
	return get_upgrade_tier(item.get_id()) >= item.max_tier


## Returns "" when the item can be bought, otherwise a short reason for the UI.
func get_purchase_block_reason(item: UpgradeResource) -> String:
	if item == null:
		return "Invalid item"
	if is_upgrade_maxed(item):
		return "Already maxed"
	if not can_afford(get_upgrade_cost(item)):
		return "Not enough scrap"
	return ""


func apply_upgrade(item: UpgradeResource) -> bool:
	if get_purchase_block_reason(item) != "":
		return false
	spend_scrap(get_upgrade_cost(item))
	_grant_upgrade(item)
	upgrade_purchased.emit(item)
	save_game()
	return true


## Adds one tier of an upgrade and everything it unlocks, without charging for it.
func _grant_upgrade(item: UpgradeResource) -> void:
	purchased_tiers[item.get_id()] = get_upgrade_tier(item.get_id()) + 1

	if item.has_stat_modifier():
		var previous_max_health: float = max_health
		add_stat_modifier(item.target_stat, item.modifier_value, item.modifier_mode == UpgradeResource.ModifierMode.PERCENT)
		if max_health > previous_max_health:
			heal(max_health - previous_max_health)
	if item.weapon_unlock != null:
		if item.weapon_unlock.resource_path.contains("::"):
			push_warning("PlayerData: '%s' embeds its weapon; save the WeaponResource as its own .tres so it persists between scenes." % item.get_id())
		equipped_weapons[item.weapon_slot] = item.weapon_unlock.resource_path
	if item.visual_scene != null:
		attached_visuals[item.visual_attach_point] = item.resource_path
	if item.unlock_flag != "":
		unlocked_flags[item.unlock_flag] = true


# --------------------------------------------------------------------------
# Scenarios (test scenes)
# --------------------------------------------------------------------------

## Replaces the loaded save with a scenario's state and turns saving off for the session.
## Called by ScenarioLoader before the scene's nodes are ready.
func begin_scenario(scenario: Scenario) -> void:
	saving_enabled = false
	_clear_progress()
	runs_completed = scenario.depth_level
	for item in scenario.purchases:
		if item == null or is_upgrade_maxed(item):
			push_warning("PlayerData: scenario '%s' lists an empty or already maxed upgrade." % scenario.resource_path)
			continue
		_grant_upgrade(item)
	scrap_currency = scenario.scrap
	recalculate_stats()
	current_health = max_health * scenario.health_ratio
	health_changed.emit(current_health, max_health)
	scrap_changed.emit(scrap_currency)


# --------------------------------------------------------------------------
# Save / Load
# --------------------------------------------------------------------------

func save_game() -> void:
	if not saving_enabled:
		return
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"scrap": scrap_currency,
		"tutorial_completed": tutorial_completed,
		"tiers": purchased_tiers,
		"flat_modifiers": _flat_modifiers,
		"percent_modifiers": _percent_modifiers,
		"equipped_weapons": equipped_weapons,
		"attached_visuals": attached_visuals,
		"unlocked_flags": unlocked_flags,
		"runs_completed": runs_completed,
		"best_score": best_score,
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("PlayerData: could not save (%s)." % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("PlayerData: save file is corrupt, starting fresh.")
		return false
	var data: Dictionary = parsed
	scrap_currency = int(data.get("scrap", 0))
	tutorial_completed = bool(data.get("tutorial_completed", false))
	purchased_tiers = _as_dictionary(data.get("tiers"))
	_flat_modifiers = _as_dictionary(data.get("flat_modifiers"))
	_percent_modifiers = _as_dictionary(data.get("percent_modifiers"))
	equipped_weapons = _as_dictionary(data.get("equipped_weapons"))
	attached_visuals = _as_dictionary(data.get("attached_visuals"))
	unlocked_flags = _as_dictionary(data.get("unlocked_flags"))
	runs_completed = int(data.get("runs_completed", 0))
	best_score = int(data.get("best_score", 0))
	_repair_weapon_paths()
	_migrate_weapon_upgrades()
	_migrate_visual_paths()
	recalculate_stats()
	scrap_changed.emit(scrap_currency)
	return true


func reset_save() -> void:
	_clear_progress()
	if saving_enabled and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	recalculate_stats()
	heal_full()
	scrap_changed.emit(scrap_currency)


## Back to a new game in memory. The save file is left alone.
func _clear_progress() -> void:
	scrap_currency = 0
	tutorial_completed = false
	purchased_tiers.clear()
	_flat_modifiers.clear()
	_percent_modifiers.clear()
	equipped_weapons.clear()
	attached_visuals.clear()
	unlocked_flags.clear()
	runs_completed = 0
	best_score = 0


## The part to show on an attach point, or null.
func get_attached_scene(point_name: String) -> PackedScene:
	var path := String(attached_visuals.get(point_name, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var item := load(path) as UpgradeResource
	return item.visual_scene if item != null else null


func has_flag(flag: String) -> bool:
	return bool(unlocked_flags.get(flag, false))


## Older saves stored weapons embedded inside upgrade files ("upgrade.tres::Resource_x"), which
## can't be loaded after the shop closes. Point them at the upgrade's real weapon file instead.
func _repair_weapon_paths() -> void:
	for slot in equipped_weapons.keys():
		var path := String(equipped_weapons[slot])
		if not path.contains("::"):
			continue
		var upgrade_path := path.get_slice("::", 0)
		var upgrade: UpgradeResource = null
		if ResourceLoader.exists(upgrade_path):
			upgrade = load(upgrade_path) as UpgradeResource
		if upgrade != null and upgrade.weapon_unlock != null and not upgrade.weapon_unlock.resource_path.contains("::"):
			equipped_weapons[slot] = upgrade.weapon_unlock.resource_path
		else:
			equipped_weapons.erase(slot)


## Saves from before the weapon rework: the Targeting Computer became the Gunner rig, and the
## Twin Cannon moved from the roof turret to the main gun.
func _migrate_weapon_upgrades() -> void:
	if purchased_tiers.has("targeting_computer"):
		purchased_tiers["gunner_rig"] = purchased_tiers["targeting_computer"]
		purchased_tiers.erase("targeting_computer")
	if unlocked_flags.has("rocket_mouse_aim"):
		unlocked_flags["gunner_rig"] = unlocked_flags["rocket_mouse_aim"]
		unlocked_flags.erase("rocket_mouse_aim")
	if equipped_weapons.has("turret"):
		equipped_weapons["main"] = equipped_weapons["turret"]
		equipped_weapons.erase("turret")


## Older saves stored the model's scene path, which went stale when an upgrade changed models.
func _migrate_visual_paths() -> void:
	var upgrades := UpgradeResource.load_folder("res://data/upgrades")
	for point_name in attached_visuals.keys():
		var path := String(attached_visuals[point_name])
		if not path.ends_with(".tscn"):
			continue
		attached_visuals.erase(point_name)
		for item in upgrades:
			if item.visual_scene != null and item.visual_scene.resource_path == path:
				attached_visuals[point_name] = item.resource_path
				break


func _as_dictionary(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}
