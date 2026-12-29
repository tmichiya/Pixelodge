extends Node
## Finds out if there is nothing below the mouse when its right button is pressed in a panel,
## so that the menu of the panel can be opened there.
##
## Controls that use the right button keep it. A control whose script has [code]_gui_input[/code]
## can have a method [code]is_empty_at(point: Vector2) -> bool[/code], which tells whether
## its own right click does nothing at that position.

## Emitted when the right button is pressed, with the control that is below the mouse.
signal pressed(control: Control, at_position: Vector2)

const EMPTY_METHOD := &"is_empty_at"


func _input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_RIGHT or get_viewport().gui_is_dragging():
		return
	var control := get_viewport().gui_get_hovered_control()
	if control:
		pressed.emit(control, event.position)


## Returns [code]true[/code] if a right click at [param point], which is a position
## of the viewport, does nothing in [param control] and in its parents up to [param content].
static func is_empty(control: Control, content: Control, point: Vector2) -> bool:
	var node: Node = control
	while node:
		if node is Control and not _is_control_empty(node, point):
			return false
		if node == content:
			return true
		node = node.get_parent()
	return false


static func _is_control_empty(control: Control, point: Vector2) -> bool:
	var local_point := control.get_global_transform_with_canvas().affine_inverse() * point
	if control.has_method(EMPTY_METHOD):
		return control.call(EMPTY_METHOD, local_point)
	if control is TabBar:
		return control.get_tab_idx_at_point(local_point) == -1
	if control is ItemList:
		return control.get_item_at_position(local_point, true) == -1
	if control is Tree:
		return control.get_item_at_position(local_point) == null
	if (
		control is BaseButton
		or control is Range
		or control is LineEdit
		or control is TextEdit
		or control is RichTextLabel
		or control is SubViewportContainer
		or control is MenuBar
		or control.get_class() == "SplitContainerDragger"
	):
		return false
	var script := control.get_script() as Script
	if script and script.get_script_method_list().any(func(m): return m.name == "_gui_input"):
		return false
	# Containers only use the input to scroll their content or to move its parts.
	return control is Container or not control.has_connections(&"gui_input")
