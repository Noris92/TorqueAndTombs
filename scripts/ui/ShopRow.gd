class_name ShopRow
extends PanelContainer
## One upgrade in the shop. The layout lives in ShopRow.tscn; ShopUI creates one per item.

signal buy_pressed(item: UpgradeResource)

@export var icon_rect: TextureRect
@export var name_label: Label
@export var description_label: Label
@export var effect_label: Label
@export var tier_label: Label
@export var buy_button: Button
## Button tint while the player can't pay for the next tier.
@export var unaffordable_tint: Color = Color(1.0, 0.55, 0.55)

var item: UpgradeResource


func setup(upgrade: UpgradeResource) -> void:
	item = upgrade
	icon_rect.texture = item.icon
	name_label.text = item.display_name
	description_label.text = item.description
	description_label.visible = item.description != ""
	effect_label.text = item.get_effect_text()
	effect_label.visible = effect_label.text != ""
	buy_button.pressed.connect(func() -> void: buy_pressed.emit(item))


func refresh() -> void:
	tier_label.text = "Tier %d / %d" % [PlayerData.get_upgrade_tier(item.get_id()), item.max_tier]
	if PlayerData.is_upgrade_maxed(item):
		buy_button.text = "MAXED"
		buy_button.disabled = true
		buy_button.modulate = Color.WHITE
		return
	var cost := PlayerData.get_upgrade_cost(item)
	buy_button.text = "Buy  -  %d scrap" % cost
	buy_button.disabled = false
	buy_button.modulate = Color.WHITE if PlayerData.can_afford(cost) else unaffordable_tint
