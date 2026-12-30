class_name HiddenToolsButton
extends Button
## The last button of the tools panel, which opens a list of the tools that have no button.
## It is only visible if there are any.

var popup: HiddenToolsPopup


func _ready() -> void:
	pressed.connect(open_popup)


func open_popup() -> void:
	if not popup:
		popup = HiddenToolsPopup.new()
		popup.tool_pressed.connect(get_parent()._on_tool_pressed)
		add_child(popup)
	popup.open(self)
