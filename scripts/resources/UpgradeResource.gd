@tool
class_name UpgradeResource
extends Resource
## One item in the Garage shop. Save .tres files in the ShopUI's upgrades_folder
## (default res://data/upgrades) and they appear in the shop automatically.

enum Category { WEAPONS, ENGINES, ARMOR, TIRES, UTILITY }
enum ModifierMode { FLAT, PERCENT }

## Unique key used in the save file. Leave empty to use the file name.
@export var id: String = ""
@export var display_name: String = "New Upgrade"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var category: Category = Category.ENGINES

@export_group("Stat Modifier")
## Stat the modifier changes, or "none". The Inspector's choices come from PlayerStats.
@export var target_stat: String = "top_speed"
## FLAT adds this value per tier. PERCENT adds this fraction per tier (0.1 = +10%).
@export var modifier_value: float = 2.0
@export var modifier_mode: ModifierMode = ModifierMode.FLAT

@export_group("Cost")
@export var base_cost: int = 50
@export_range(1, 10) var max_tier: int = 3
@export var cost_multiplier_per_tier: float = 1.5

@export_group("Unlocks")
## Optional weapon that replaces the weapon in `weapon_slot` when bought.
@export var weapon_unlock: WeaponResource
## Matches the slot_name on a MainGun / RocketLauncher ("main", "rocket").
@export var weapon_slot: String = "main"
## Optional mesh scene attached to the buggy (in the garage and during runs).
@export var visual_scene: PackedScene
## Name of a Node3D under PlayerVehicle's Mounts node (e.g. "RoofMount", "FrontMount", "SideMounts").
@export var visual_attach_point: String = "RoofMount"
## Optional feature switch stored in PlayerData.unlocked_flags (e.g. "gunner_rig").
@export var unlock_flag: String = ""
## Shown in the shop for flag unlocks, e.g. "Manual aim".
@export var unlock_label: String = ""


func _validate_property(property: Dictionary) -> void:
	if property["name"] == "target_stat":
		var choices := PackedStringArray(["none"])
		choices.append_array(PlayerStats.new().get_stat_names())
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = ",".join(choices)


## Every upgrade saved directly in `path`, in file name order.
static func load_folder(path: String) -> Array[UpgradeResource]:
	var items: Array[UpgradeResource] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return items
	for file_name in dir.get_files():
		# Exported builds list "name.tres.remap".
		var clean_name := file_name.trim_suffix(".remap")
		if not (clean_name.ends_with(".tres") or clean_name.ends_with(".res")):
			continue
		var item := load(path.path_join(clean_name)) as UpgradeResource
		if item != null:
			items.append(item)
	return items


func get_id() -> String:
	if id != "":
		return id
	return resource_path.get_file().get_basename()


func get_cost(current_tier: int) -> int:
	return int(round(base_cost * pow(cost_multiplier_per_tier, current_tier)))


func has_stat_modifier() -> bool:
	return target_stat != "" and target_stat != "none" and not is_zero_approx(modifier_value)


func get_effect_text() -> String:
	var parts: PackedStringArray = []
	if has_stat_modifier():
		var stat_label := target_stat.capitalize()
		if modifier_mode == ModifierMode.PERCENT:
			parts.append("%+d%% %s" % [roundi(modifier_value * 100.0), stat_label])
		elif absf(modifier_value) < 1.0:
			parts.append("%+.2f %s" % [modifier_value, stat_label])
		else:
			parts.append("%+.1f %s" % [modifier_value, stat_label])
	if weapon_unlock != null:
		parts.append("Equips %s" % weapon_unlock.weapon_name)
	if unlock_label != "":
		parts.append("Unlocks: %s" % unlock_label)
	return " | ".join(parts)
