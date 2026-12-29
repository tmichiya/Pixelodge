class_name StatusBar
extends MarginContainer
## Shows the name of the last action on the left, and information about the project on the right.
## There is the same space above it as between two panels, which is gone while it is hidden.

const SplitHandle := preload("res://addons/dockable_container/split_handle.gd")

var action_label := Label.new()
var cursor_label := Label.new()
var zoom_label := Label.new()
var size_label := Label.new()
var color_mode_label := Label.new()


func _ready() -> void:
	name = "StatusBar"
	for side in ["left", "right", "bottom"]:
		add_theme_constant_override("margin_" + side, 0)
	add_theme_constant_override(&"margin_top", SplitHandle.SEPARATION)
	var panel := PanelContainer.new()
	PanelOutline.attach(panel, &"StatusBarPanel")
	add_child(panel)
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", 16)
	panel.add_child(container)
	action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for label: Label in [action_label, cursor_label, zoom_label, size_label, color_mode_label]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		container.add_child(label)
	Global.on_cursor_position_text_changed.connect(func(text: String): cursor_label.text = text)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var project := Global.current_project
	action_label.text = _get_action_text(project.undo_redo.get_current_action_name())
	zoom_label.text = "%s %%" % roundi(Global.camera.zoom.x * 100)
	size_label.text = "%s × %s" % [project.size.x, project.size.y]
	color_mode_label.text = tr("Indexed") if project.is_indexed() else "RGBA"


## Some names only have a translation together with the text of the undo notification.
func _get_action_text(action_name: String) -> String:
	if action_name.is_empty():
		return ""
	return MenuBuilder.get_undo_text("Undo", action_name).split(": ", true, 1)[-1]
