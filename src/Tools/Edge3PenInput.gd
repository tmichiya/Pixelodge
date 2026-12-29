class_name Edge3PenInput
extends RefCounted
## Edge3-style mouse operations of the pencil tool. Active when the left tool is the pencil,
## regardless of the tool of the right slot, unless [method MouseControls.is_pen_plain].
## [br]- What a right click, a right double-click, a right drag, and a left click with Ctrl do is
## chosen in [MouseControls].
## [br]- Colors are picked from all layers. A right click that picks a color removes the stamp.
## [br]- Filling and erasing use the options of the left bucket and eraser tools.
## [br]- Shift + left click starts a line. Either drag, or click again to set its end point.

enum DragState { NONE, PRESSED, STAMP, MOVE_CANVAS }
enum LineState { NONE, WAITING, SECOND_CLICK }

const DOUBLE_CLICK_MSEC := 400

var _drag_state := DragState.NONE
var _drag_button := MOUSE_BUTTON_RIGHT
## What happens once the mouse has been dragged far enough while a button is being held.
var _drag_action := MouseControls.PenAction.NONE
var _drag_start := Vector2.ZERO  ## Where the button got pressed, in canvas coordinates.
var _drag_end := Vector2.ZERO
var _last_click_time := -DOUBLE_CLICK_MSEC
var _last_click_position := Vector2.ZERO
## The colors and their palette indices by the mouse button, from before the last right click.
var _colors_before_click: Dictionary[int, Array] = {}
var _helper: BaseTool  ## Only exists while filling or erasing.
var _helper_button := MOUSE_BUTTON_LEFT  ## The button that is being held for [member _helper].
## Used for drawing a line by clicking on its two points, instead of dragging.
var _line_state := LineState.NONE
## macOS turns Ctrl + left click into a right click. This is [code]true[/code] while
## such a click is held, so that it can be handled as a left click.
var _ctrl_click_held := false
## [code]true[/code] while the right button is drawing with the opposite pen effect.
var _drawing_opposite := false


func is_active() -> bool:
	return (
		not Tools.pen_inverted
		and _get_left_tool().name == &"Pencil"
		and not Tools.mouse_controls.is_pen_plain()
	)


## Returns [code]true[/code] if there is an ongoing operation that is not a normal drag.
func is_busy() -> bool:
	return _drag_state != DragState.NONE or has_helper() or is_waiting_for_line_end()


## Returns [code]true[/code] while an area is being filled or erased.
func has_helper() -> bool:
	return is_instance_valid(_helper)


func is_waiting_for_line_end() -> bool:
	return _line_state == LineState.WAITING


## Returns the button that [param event] should be handled as, which is only different from
## the actual one for Ctrl + left clicks on macOS. Returns -1 if it's not a tool button.
func get_event_button(event: InputEvent) -> int:
	if event.is_echo():
		return -1
	if event.is_action(&"activate_left_tool"):
		return MOUSE_BUTTON_LEFT
	if not event.is_action(&"activate_right_tool"):
		return -1
	if not event.is_pressed():
		if _ctrl_click_held:
			_ctrl_click_held = false
			return MOUSE_BUTTON_LEFT
	elif _is_macos_ctrl_click(event):
		_ctrl_click_held = true
		return MOUSE_BUTTON_LEFT
	return MOUSE_BUTTON_RIGHT


## Handles a press or a release of a tool button.
## Returns [code]true[/code] if the event has been consumed.
func handle_button(button: int, pressed: bool, pos: Vector2i) -> bool:
	if _drawing_opposite:
		if button == MOUSE_BUTTON_RIGHT and not pressed:
			_drawing_opposite = false
			_get_left_tool().draw_end(pos)
			Tools.active_button = -1
		return true
	if _drag_state != DragState.NONE:
		if button == _drag_button and not pressed:
			_release_drag()
		return true
	if has_helper():
		if button == _helper_button and not pressed:
			_helper.draw_end(pos)
			_free_helper()
		return true
	if is_waiting_for_line_end():
		if button == MOUSE_BUTTON_LEFT and pressed:
			_line_state = LineState.SECOND_CLICK
		return true
	if button == MOUSE_BUTTON_LEFT and not pressed:
		var should_wait: bool = (
			Tools.active_button == MOUSE_BUTTON_LEFT
			and _line_state == LineState.NONE
			and is_active()
			and _get_left_tool().is_line_empty()
		)
		_line_state = LineState.WAITING if should_wait else LineState.NONE
		return should_wait
	if not pressed or Tools.active_button != -1 or not is_active():
		return false
	if button == MOUSE_BUTTON_RIGHT:
		if _get_left_tool().use_opposite_effect():
			_drawing_opposite = true
			Tools.active_button = MOUSE_BUTTON_LEFT
			_get_left_tool().draw_start(pos)
			return true
		if _get_left_tool().switch_to_opposite_effect():
			return true
		var actions := Tools.mouse_controls.pen
		var drag_action: MouseControls.PenAction = actions[MouseControls.PenInput.RIGHT_DRAG]
		if (
			drag_action == MouseControls.PenAction.RIGHT_TOOL
			and actions[MouseControls.PenInput.RIGHT_CLICK] == drag_action
		):
			return false
		_start_drag(MOUSE_BUTTON_RIGHT, drag_action)
		return true
	var action := Tools.mouse_controls.get_left_click_action()
	if action == -1:
		# The action does not have to be assigned to one of the combinations of the settings.
		if (
			Input.is_action_pressed(&"draw_fill_area")
			and not Input.is_action_pressed(&"draw_create_line")
			and not Input.is_key_pressed(KEY_CTRL)
		):
			_start_helper("Bucket", MOUSE_BUTTON_LEFT, pos)
			return true
		return false
	return _press_left(action, pos)


func handle_motion() -> void:
	if _drag_state == DragState.NONE:
		return
	_drag_end = Global.canvas.current_pixel
	if _drag_state != DragState.PRESSED:
		return
	if _get_screen_distance(_drag_start, _drag_end) <= Global.stamp_drag_threshold:
		return
	match _drag_action:
		MouseControls.PenAction.STAMP:
			if not Tools.is_placing_tiles():
				_drag_state = DragState.STAMP
		MouseControls.PenAction.MOVE_CANVAS:
			_drag_state = DragState.MOVE_CANVAS
			Global.camera.drag = true
		MouseControls.PenAction.ERASE:
			_drag_state = DragState.NONE
			_start_helper("Eraser", _drag_button, _drag_start.floor())
		MouseControls.PenAction.RIGHT_TOOL:
			_drag_state = DragState.NONE
			_start_right_tool(_drag_start.floor())


## Continues the operation at [param pos]. Returns [code]true[/code] if the tools of the slots
## should not do it.
func handle_move(pos: Vector2i) -> bool:
	if not has_helper():
		return false
	if _helper is not BaseDrawTool:
		return true  # Only the point where it started is filled.
	_helper.draw_move(pos)
	return true


func cancel() -> void:
	_drawing_opposite = false
	if _drag_state == DragState.MOVE_CANVAS:
		Global.camera.drag = false
	_drag_state = DragState.NONE
	_line_state = LineState.NONE
	if has_helper():
		_helper.cancel_tool()
		_free_helper()


## Draws the outline of the area that is going to be captured as a stamp.
func draw_preview() -> void:
	if _drag_state == DragState.STAMP:
		var rect := _get_rect(_drag_start.floor(), _drag_end.floor())
		Global.canvas.previews.draw_rect(rect, Color.BLACK, false)


func _get_left_tool() -> Node:
	return Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node


func _is_macos_ctrl_click(event: InputEvent) -> bool:
	return (
		OS.get_name() == "macOS"
		and event is InputEventMouseButton
		and event.ctrl_pressed
		and not _ctrl_click_held
		and _drag_state == DragState.NONE
		and not Input.is_action_pressed(&"activate_left_tool")
		and is_active()
	)


func _start_drag(button: MouseButton, action: MouseControls.PenAction) -> void:
	_drag_state = DragState.PRESSED
	_drag_button = button
	_drag_action = action
	_drag_start = Global.canvas.current_pixel
	_drag_end = _drag_start


## Does what the left button does with the keys that are being held.
## Returns [code]false[/code] if the pencil should draw.
func _press_left(action: MouseControls.PenAction, pos: Vector2i) -> bool:
	match action:
		MouseControls.PenAction.NONE:
			return false
		MouseControls.PenAction.STAMP:
			_start_drag(MOUSE_BUTTON_LEFT, action)
		MouseControls.PenAction.MOVE_CANVAS:
			_start_drag(MOUSE_BUTTON_LEFT, action)
			_drag_state = DragState.MOVE_CANVAS
			Global.camera.drag = true
		MouseControls.PenAction.ERASE:
			_start_helper("Eraser", MOUSE_BUTTON_LEFT, pos)
		MouseControls.PenAction.FILL:
			_start_helper("Bucket", MOUSE_BUTTON_LEFT, pos)
		MouseControls.PenAction.RIGHT_TOOL:
			_start_right_tool(pos)
		_:
			_drag_start = Global.canvas.current_pixel
			_click(action)
	return true


func _release_drag() -> void:
	var state := _drag_state
	_drag_state = DragState.NONE
	if state == DragState.MOVE_CANVAS:
		Global.camera.drag = false
		return
	if state == DragState.STAMP:
		_capture_stamp()
		return
	if _drag_button == MOUSE_BUTTON_LEFT:
		_get_left_tool().clear_stamp()
		return
	var actions := Tools.mouse_controls.pen
	var time := Time.get_ticks_msec()
	var is_double_click := (
		actions[MouseControls.PenInput.RIGHT_DOUBLE_CLICK] != MouseControls.PenAction.NONE
		and time - _last_click_time <= DOUBLE_CLICK_MSEC
		and _get_screen_distance(_last_click_position, _drag_start) <= Global.stamp_drag_threshold
	)
	if is_double_click:
		# The first click of the double-click may have changed a color, so bring it back.
		for button in _colors_before_click:
			var color := _colors_before_click[button]
			Tools.assign_color(color[0], button, false, color[1])
		_last_click_time = -DOUBLE_CLICK_MSEC
		_click(actions[MouseControls.PenInput.RIGHT_DOUBLE_CLICK])
		return
	_last_click_time = time
	_last_click_position = _drag_start
	_colors_before_click.clear()
	var action: MouseControls.PenAction = actions[MouseControls.PenInput.RIGHT_CLICK]
	if (
		action
		in [MouseControls.PenAction.PICK_LEFT_COLOR, MouseControls.PenAction.PICK_RIGHT_COLOR]
	):
		var button := (
			MOUSE_BUTTON_LEFT
			if action == MouseControls.PenAction.PICK_LEFT_COLOR
			else MOUSE_BUTTON_RIGHT
		)
		_colors_before_click[button] = [
			Tools.get_assigned_color(button),
			Palettes.current_palette_get_selected_color_index(button)
		]
		_get_left_tool().clear_stamp()
	_click(action)


## Does an [param action] that does not need a drag, at the point where the button got pressed.
func _click(action: MouseControls.PenAction) -> void:
	var pos := Vector2i(_drag_start.floor())
	match action:
		MouseControls.PenAction.PICK_LEFT_COLOR:
			_pick_color(MOUSE_BUTTON_LEFT)
		MouseControls.PenAction.PICK_RIGHT_COLOR:
			_pick_color(MOUSE_BUTTON_RIGHT)
		MouseControls.PenAction.SELECT_LAYER:
			Tools.change_layer_automatically(pos)
		MouseControls.PenAction.FILL:
			_start_helper("Bucket", _drag_button, pos)
			if has_helper():
				_helper.draw_end(pos)
				_free_helper()
		MouseControls.PenAction.RIGHT_TOOL:
			_start_right_tool(pos)
			Tools.get_tool(MOUSE_BUTTON_RIGHT).tool_node.draw_end(pos)
			Tools.active_button = -1


func _start_right_tool(pos: Vector2i) -> void:
	Tools.active_button = MOUSE_BUTTON_RIGHT
	Tools.get_tool(MOUSE_BUTTON_RIGHT).tool_node.draw_start(pos)


func _pick_color(button: int) -> void:
	var color_picker := _create_helper_tool("ColorPicker")
	color_picker.pick_top_color(_mirror_position(_drag_start.floor()), button)
	color_picker.queue_free()


func _capture_stamp() -> void:
	var project := Global.current_project
	var cel := project.get_current_cel()
	var cel_image := cel.get_image()
	if not is_instance_valid(cel_image):
		return
	var rect := _get_rect(
		_mirror_position(_drag_start.floor()), _mirror_position(_drag_end.floor())
	)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, project.size))
	if not rect.has_area():
		return
	var stamp := Image.new()
	stamp.copy_from(project.crop_image_to_project_size(cel_image, cel.offset).get_region(rect))
	if not stamp.is_invisible():
		_get_left_tool().set_stamp(stamp)


func _start_helper(tool_name: String, button: MouseButton, pos: Vector2i) -> void:
	var project := Global.current_project
	if project.get_current_cel() is not PixelCel:
		return
	if not project.layers[project.current_layer].can_layer_get_drawn():
		return
	if tool_name == "Bucket" and not project.can_pixel_get_drawn(pos):
		return
	_helper = _create_helper_tool(tool_name)
	_helper_button = button
	Tools.active_button = MOUSE_BUTTON_LEFT
	_helper.draw_start(pos)


func _free_helper() -> void:
	_helper.queue_free()
	_helper = null
	Tools.active_button = -1


## Creates a hidden tool that uses the options and the color of the left slot,
## without replacing the current tool.
func _create_helper_tool(tool_name: String) -> BaseTool:
	var tool_node := Tools.tools[tool_name].instantiate_scene() as BaseTool
	tool_node.name = tool_name
	tool_node.tool_slot = Tools.get_tool(MOUSE_BUTTON_LEFT)
	tool_node.is_syncing = true  # Do not share its options with the right tool.
	tool_node.visible = false
	Tools.add_child(tool_node)
	tool_node.set_process_input(false)
	return tool_node


func _get_rect(from: Vector2i, to: Vector2i) -> Rect2i:
	var top_left := from.min(to)
	return Rect2i(top_left, from.max(to) - top_left + Vector2i.ONE)


func _mirror_position(pos: Vector2i) -> Vector2i:
	return pos


func _get_screen_distance(from: Vector2, to: Vector2) -> float:
	return from.distance_to(to) * Global.camera.zoom.x
