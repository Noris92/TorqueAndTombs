class_name ShopTab
extends ScrollContainer
## One shop category page. The layout lives in ShopTab.tscn.

@export var list: VBoxContainer
## Shown while the page has no rows.
@export var empty_label: Label


func add_row(row: Control) -> void:
	list.add_child(row)
	empty_label.hide()
