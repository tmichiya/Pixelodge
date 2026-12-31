class_name WindowRow
extends MarginContainer
## A row below all panels, which is as wide as the window.
## There is the same space above it as between two panels, which is gone while it is hidden.

const SplitHandle := preload("res://addons/dockable_container/split_handle.gd")

var panel := PanelContainer.new()


func _init(row_name: String, theme_type: StringName) -> void:
	name = row_name
	for side in ["left", "right", "bottom"]:
		add_theme_constant_override("margin_" + side, 0)
	add_theme_constant_override(&"margin_top", SplitHandle.SEPARATION)
	PanelOutline.attach(panel, theme_type)
	add_child(panel)
