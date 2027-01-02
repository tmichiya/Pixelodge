class_name HiddenToolsButton
extends Button
## The last button of the tools panel, which opens a list of the tools that have no button,
## because they are hidden or can not be used on the current layer. It is only visible if there
## are any.

var popup: HiddenToolsPopup


func _ready() -> void:
	pressed.connect(open_popup)


func open_popup() -> void:
	if not popup:
		popup = HiddenToolsPopup.new()
		popup.tool_pressed.connect(get_parent()._on_tool_pressed)
		add_child(popup)
	popup.open(self)


## Has to be called when the type of the current layer has changed.
func refresh_popup() -> void:
	if popup and popup.visible:
		popup.open(self)
