class_name CanvasDialogInput
extends Node
## Gets the input of a window while a dialog shows its result directly on the canvas.
##
## The view can still be moved, zoomed and rotated, but nothing else of the window can be used.
## Has to be the last child of the window, so that it gets the events before all other nodes.

signal canvas_clicked(point: Vector2i)  ## Emitted for clicks of the left button on the canvas.
signal escape_pressed
signal enter_pressed

const VIEW_ACTIONS: Array[StringName] = [
	&"pan", &"zoom_in", &"zoom_out", &"rotate_left", &"rotate_right"
]
const EDIT_BUTTONS: Array[MouseButton] = [
	MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2
]
## How far a finger can move on the screen until it moves the canvas, instead of clicking it.
const TAP_DISTANCE := 8.0

var _blocked_buttons: Array[MouseButton] = []  ## The buttons whose release is not needed either.
var _tap_position := Vector2.INF  ## Where a finger has touched the canvas.


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if _handle_mouse_button(event):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if event.position.distance_to(_tap_position) > TAP_DISTANCE:
			_tap_position = Vector2.INF
		# Some nodes ask if a button has just been pressed when the mouse moves.
		if not _blocked_buttons.is_empty() and not _is_finger(event):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if VIEW_ACTIONS.any(func(action: StringName): return event.is_action(action)):
			return
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo:
			return
		if event.keycode == KEY_ESCAPE:
			escape_pressed.emit()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			enter_pressed.emit()
	elif event is InputEventJoypadButton or event is InputEventAction:
		get_viewport().set_input_as_handled()


## Returns [code]true[/code] if other nodes should not get [param event].
func _handle_mouse_button(event: InputEventMouseButton) -> bool:
	var container := _get_canvas_container(event)
	if event.button_index not in EDIT_BUTTONS:
		return event.pressed and not is_instance_valid(container)
	if not event.pressed:
		if event.button_index not in _blocked_buttons:
			return false
		_blocked_buttons.erase(event.button_index)
		if _tap_position != Vector2.INF and is_instance_valid(container) and not event.canceled:
			_click(container, event.position)
		_tap_position = Vector2.INF
		return true
	_tap_position = Vector2.INF
	var is_left := event.button_index == MOUSE_BUTTON_LEFT
	if is_left and is_instance_valid(container) and CanvasCamera.is_pan_key_pressed():
		return false
	if event.button_index not in _blocked_buttons:
		_blocked_buttons.append(event.button_index)
	if is_left and is_instance_valid(container):
		if _is_finger(event):
			# It is not known yet if a second finger follows, or if the finger moves the canvas.
			_tap_position = event.position
		else:
			_click(container, event.position)
	return true


func _click(container: SubViewportContainer, position: Vector2) -> void:
	if TouchGestures.has_two_fingers():
		return
	var viewport := container.get_child(0) as SubViewport
	var point := container.get_global_transform().affine_inverse() * position
	point *= Vector2(viewport.size) / container.size
	var to_canvas := (viewport.get_final_transform() * viewport.canvas_transform).affine_inverse()
	canvas_clicked.emit(Vector2i((to_canvas * point).floor()))


## Returns the container that shows the canvas below the mouse, or [code]null[/code].
func _get_canvas_container(event: InputEventMouseButton) -> SubViewportContainer:
	var container := get_viewport().gui_get_hovered_control() as SubViewportContainer
	if _is_finger(event) and Global.main_viewport.get_viewport() == get_viewport():
		container = Global.main_viewport  # Fingers do not hover anything before they touch it.
	if not is_instance_valid(container) or not container.is_visible_in_tree():
		return null
	if not container.get_global_rect().has_point(event.position):
		return null
	var viewport := container.get_child(0) as SubViewport
	if not is_instance_valid(viewport) or viewport.world_2d != Global.canvas.get_world_2d():
		return null
	return container


func _is_finger(event: InputEventMouse) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION
