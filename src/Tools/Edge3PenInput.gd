class_name Edge3PenInput
extends RefCounted
## Edge3-style mouse operations of the pencil tool. Active when [member Global.edge3_pen_mouse]
## is enabled and the left tool is the pencil, regardless of the tool of the right slot.
## [br]- Right click picks the left color from all layers, right double-click picks the right color.
## [br]- Right drag captures an area of the current cel as a stamp, a right click removes it.
## [br]- Ctrl + left click fills an area, using the options of the left bucket tool.
## [br]- Shift + left click starts a line. Either drag, or click again to set its end point.

enum RightState { NONE, PRESSED, STAMP }
enum LineState { NONE, WAITING, SECOND_CLICK }

const DOUBLE_CLICK_MSEC := 400

var _right_state := RightState.NONE
var _right_start := Vector2.ZERO  ## Where the right button got pressed, in canvas coordinates.
var _right_end := Vector2.ZERO
var _last_click_time := -DOUBLE_CLICK_MSEC
var _last_click_position := Vector2.ZERO
## The left color and its palette index, from before the last right click.
var _color_before_click := []
var _bucket: BaseTool  ## Only exists while filling with Ctrl + left click.
## Used for drawing a line by clicking on its two points, instead of dragging.
var _line_state := LineState.NONE
## macOS turns Ctrl + left click into a right click. This is [code]true[/code] while
## such a click is held, so that it can be handled as a left click.
var _ctrl_click_held := false
## [code]true[/code] while the right button is drawing with the opposite pen effect.
var _drawing_opposite := false


func is_active() -> bool:
	return Global.edge3_pen_mouse and not Tools.pen_inverted and _get_left_tool().name == &"Pencil"


## Returns [code]true[/code] if there is an ongoing operation that is not a normal drag.
func is_busy() -> bool:
	return _right_state != RightState.NONE or is_filling() or is_waiting_for_line_end()


func is_filling() -> bool:
	return is_instance_valid(_bucket)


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
	if _right_state != RightState.NONE:
		if button == MOUSE_BUTTON_RIGHT and not pressed:
			_release_right()
		return true
	if is_filling():
		if button == MOUSE_BUTTON_LEFT and not pressed:
			_bucket.draw_end(pos)
			_free_bucket()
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
		_right_state = RightState.PRESSED
		_right_start = Global.canvas.current_pixel
		_right_end = _right_start
		return true
	if (
		Input.is_action_pressed(&"draw_fill_area")
		and not Input.is_action_pressed(&"draw_create_line")
		and Global.current_project.get_current_cel() is PixelCel
	):
		_start_fill(pos)
		return true
	return false


func handle_motion() -> void:
	if _right_state == RightState.NONE:
		return
	_right_end = Global.canvas.current_pixel
	if _right_state == RightState.PRESSED and not Tools.is_placing_tiles():
		if _get_screen_distance(_right_start, _right_end) > Global.stamp_drag_threshold:
			_right_state = RightState.STAMP


func cancel() -> void:
	_drawing_opposite = false
	_right_state = RightState.NONE
	_line_state = LineState.NONE
	if is_filling():
		_bucket.cancel_tool()
		_free_bucket()


## Draws the outline of the area that is going to be captured as a stamp.
func draw_preview() -> void:
	if _right_state == RightState.STAMP:
		var rect := _get_rect(_right_start.floor(), _right_end.floor())
		Global.canvas.previews.draw_rect(rect, Color.BLACK, false)


func _get_left_tool() -> Node:
	return Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node


func _is_macos_ctrl_click(event: InputEvent) -> bool:
	return (
		OS.get_name() == "macOS"
		and event is InputEventMouseButton
		and event.ctrl_pressed
		and not _ctrl_click_held
		and _right_state == RightState.NONE
		and not Input.is_action_pressed(&"activate_left_tool")
		and is_active()
	)


func _release_right() -> void:
	var state := _right_state
	_right_state = RightState.NONE
	if state == RightState.STAMP:
		_capture_stamp()
		return
	var time := Time.get_ticks_msec()
	var is_double_click := (
		time - _last_click_time <= DOUBLE_CLICK_MSEC
		and (
			_get_screen_distance(_last_click_position, _right_start) <= Global.stamp_drag_threshold
		)
	)
	if is_double_click:
		# The first click of the double-click has changed the left color, so bring it back.
		Tools.assign_color(_color_before_click[0], MOUSE_BUTTON_LEFT, false, _color_before_click[1])
		_pick_color(MOUSE_BUTTON_RIGHT)
		_last_click_time = -DOUBLE_CLICK_MSEC
		return
	_last_click_time = time
	_last_click_position = _right_start
	_color_before_click = [
		Tools.get_assigned_color(MOUSE_BUTTON_LEFT),
		Palettes.current_palette_get_selected_color_index(MOUSE_BUTTON_LEFT)
	]
	_get_left_tool().clear_stamp()
	_pick_color(MOUSE_BUTTON_LEFT)


func _pick_color(button: int) -> void:
	var color_picker := _create_helper_tool("ColorPicker")
	color_picker.pick_top_color(_mirror_position(_right_start.floor()), button)
	color_picker.queue_free()


func _capture_stamp() -> void:
	var project := Global.current_project
	var cel := project.get_current_cel()
	var cel_image := cel.get_image()
	if not is_instance_valid(cel_image):
		return
	var rect := _get_rect(
		_mirror_position(_right_start.floor()), _mirror_position(_right_end.floor())
	)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, project.size))
	if not rect.has_area():
		return
	var stamp := Image.new()
	stamp.copy_from(project.crop_image_to_project_size(cel_image, cel.offset).get_region(rect))
	if not stamp.is_invisible():
		_get_left_tool().set_stamp(stamp)


func _start_fill(pos: Vector2i) -> void:
	var project := Global.current_project
	if not project.layers[project.current_layer].can_layer_get_drawn():
		return
	if not project.can_pixel_get_drawn(pos):
		return
	_bucket = _create_helper_tool("Bucket")
	Tools.active_button = MOUSE_BUTTON_LEFT
	_bucket.draw_start(pos)


func _free_bucket() -> void:
	_bucket.queue_free()
	_bucket = null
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
