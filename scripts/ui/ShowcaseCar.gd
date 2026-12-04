class_name ShowcaseCar
extends Node3D
## The main menu's display car: the visuals of PlayerVehicle.tscn with every gameplay script
## removed, dressed with any combination of weapons and shop parts. Preview only, it reads
## PlayerData but never changes it.

## A slot now shows a different part.
signal changed

enum Kind { WEAPON, TURRET, ATTACHMENT }

## Children of the car's VisualRoot that only matter while playing.
const GAMEPLAY_NODES: Array[String] = ["DetectionArea", "FireSound", "AimReticle", "WeaponPreview"]


class Option:
	var title: String
	## Null for the stock weapon and for an empty slot.
	var upgrade: UpgradeResource
	var weapon: WeaponResource
	## Model shown on the mount; null = nothing.
	var scene: PackedScene

	func is_owned() -> bool:
		return upgrade == null or PlayerData.get_upgrade_tier(upgrade.get_id()) > 0


class Slot:
	var title: String
	var kind: int
	## PlayerData key: weapon slot name, turret flag or attach point name.
	var key: String
	var mount: Node3D
	var options: Array[Option] = []
	var selected: int = 0
	var model: Node

	func current() -> Option:
		return options[selected]


@export var car_scene: PackedScene
@export_dir var upgrades_folder: String = "res://data/upgrades"

var slots: Array[Slot] = []


func _ready() -> void:
	_build()
	show_saved_loadout()


## Moves a slot `step` options along, wrapping at both ends.
func cycle(slot: Slot, step: int) -> void:
	if slot.options.size() < 2:
		return
	slot.selected = posmod(slot.selected + step, slot.options.size())
	_apply(slot)
	changed.emit()


## Dresses the car the way the save has it.
func show_saved_loadout() -> void:
	for slot in slots:
		slot.selected = get_saved_index(slot)
		_apply(slot)
	changed.emit()


func is_showing_saved_loadout() -> bool:
	for slot in slots:
		if slot.selected != get_saved_index(slot):
			return false
	return true


## The option the player really has equipped in this slot.
func get_saved_index(slot: Slot) -> int:
	for i in slot.options.size():
		var option := slot.options[i]
		match slot.kind:
			Kind.WEAPON:
				if option.weapon.resource_path == String(PlayerData.equipped_weapons.get(slot.key, "")):
					return i
			Kind.TURRET:
				if option.upgrade != null and PlayerData.has_flag(slot.key):
					return i
			Kind.ATTACHMENT:
				if option.scene != null and option.scene.resource_path == String(PlayerData.attached_visuals.get(slot.key, "")):
					return i
	return 0


func _build() -> void:
	if car_scene == null:
		push_error("ShowcaseCar: assign car_scene.")
		return
	var upgrades := UpgradeResource.load_folder(upgrades_folder)
	upgrades.sort_custom(func(a: UpgradeResource, b: UpgradeResource) -> bool: return a.base_cost < b.base_cost)

	# The car never enters the tree, so none of its scripts run.
	var car := car_scene.instantiate()
	var visual := car.get_node("VisualRoot") as Node3D
	_add_weapon_slot("Main gun", visual.get_node("MainGun") as WeaponMount, upgrades)
	_add_turret_slot("Roof turret", visual.get_node("RoofTurret") as TurretController, upgrades)
	_add_weapon_slot("Rockets", visual.get_node("RocketLauncher") as WeaponMount, upgrades)
	for point in visual.get_node("Mounts").get_children():
		_add_attachment_slot(point as Node3D, upgrades)

	car.remove_child(visual)
	car.free()
	_strip_gameplay(visual)
	add_child(visual)


func _add_weapon_slot(title: String, mount: WeaponMount, upgrades: Array[UpgradeResource]) -> void:
	var slot := _new_slot(title, Kind.WEAPON, mount.slot_name, mount)
	slot.options.append(_weapon_option(mount.weapon, null))
	for item in upgrades:
		if item.weapon_unlock != null and item.weapon_slot == mount.slot_name:
			slot.options.append(_weapon_option(item.weapon_unlock, item))
	slots.append(slot)


func _add_turret_slot(title: String, turret: TurretController, upgrades: Array[UpgradeResource]) -> void:
	var slot := _new_slot(title, Kind.TURRET, turret.enabled_flag, turret)
	slot.options.append(_empty_option())
	for item in upgrades:
		if item.unlock_flag == turret.enabled_flag:
			var option := _weapon_option(turret.weapon, item)
			option.title = item.display_name
			slot.options.append(option)
	slots.append(slot)


func _add_attachment_slot(point: Node3D, upgrades: Array[UpgradeResource]) -> void:
	var title := String(point.name).trim_suffix("s").trim_suffix("Mount")
	var slot := _new_slot(title, Kind.ATTACHMENT, String(point.name), point)
	slot.options.append(_empty_option())
	for item in upgrades:
		if item.visual_scene != null and item.visual_attach_point == slot.key:
			var option := Option.new()
			option.title = item.display_name
			option.upgrade = item
			option.scene = item.visual_scene
			slot.options.append(option)
	if slot.options.size() > 1:
		slots.append(slot)


func _new_slot(title: String, kind: Kind, key: String, mount: Node3D) -> Slot:
	var slot := Slot.new()
	slot.title = title
	slot.kind = kind
	slot.key = key
	slot.mount = mount
	return slot


func _weapon_option(weapon: WeaponResource, item: UpgradeResource) -> Option:
	var option := Option.new()
	option.title = item.display_name if item != null else weapon.weapon_name
	option.upgrade = item
	option.weapon = weapon
	option.scene = weapon.model_scene
	return option


func _empty_option() -> Option:
	var option := Option.new()
	option.title = "None"
	return option


func _strip_gameplay(node: Node) -> void:
	for child in node.get_children():
		if GAMEPLAY_NODES.has(String(child.name)):
			node.remove_child(child)
			child.free()
		else:
			_strip_gameplay(child)
	node.set_script(null)


func _apply(slot: Slot) -> void:
	if slot.model != null:
		slot.mount.remove_child(slot.model)
		slot.model.queue_free()
		slot.model = null
	var scene := slot.current().scene
	if scene != null:
		slot.model = scene.instantiate()
		slot.mount.add_child(slot.model)
