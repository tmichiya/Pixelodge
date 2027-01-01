class_name MouseControls
extends RefCounted
## What the mouse does on the canvas: the wheel with modifier keys, the buttons while the pencil
## is the left tool, and dragging with the middle button. The user can change it in
## [MouseControlsPopup].
##
## A combination of the wheel that is in the list always wins against the shortcuts that use the
## wheel. The combinations that are not in it are left to the shortcuts.

signal changed

enum Modifier { CTRL = 1, SHIFT = 2, ALT = 4, SPACE = 8 }
enum WheelAction {
	NONE,
	ZOOM,
	SCROLL_VERTICALLY,
	SCROLL_HORIZONTALLY,
	BRUSH_SIZE,
	OPACITY,
	ROTATE,
	FRAME,
	LAYER,
	PALETTE_COLOR,
}
enum PenInput { RIGHT_CLICK, RIGHT_DOUBLE_CLICK, RIGHT_DRAG, CTRL_LEFT_CLICK, CTRL_ALT_LEFT_CLICK }
enum PenAction {
	NONE,
	PICK_LEFT_COLOR,
	PICK_RIGHT_COLOR,
	STAMP,
	FILL,
	ERASE,
	MOVE_CANVAS,
	RIGHT_TOOL,
	SELECT_LAYER,
}
enum MiddleDrag { NONE, MOVE_CANVAS, ZOOM, ROTATE }

const CONFIG_SECTION := "mouse_controls"
const DEFAULT_WHEEL: Dictionary[int, int] = {
	0: WheelAction.ZOOM,
	Modifier.CTRL: WheelAction.BRUSH_SIZE,
	Modifier.SHIFT: WheelAction.SCROLL_HORIZONTALLY,
	Modifier.ALT: WheelAction.SCROLL_VERTICALLY,
	Modifier.SPACE: WheelAction.ZOOM,
	Modifier.CTRL | Modifier.SHIFT: WheelAction.BRUSH_SIZE,
}
const DEFAULT_PEN: Dictionary[int, int] = {
	PenInput.RIGHT_CLICK: PenAction.PICK_LEFT_COLOR,
	PenInput.RIGHT_DOUBLE_CLICK: PenAction.PICK_RIGHT_COLOR,
	PenInput.RIGHT_DRAG: PenAction.STAMP,
	PenInput.CTRL_LEFT_CLICK: PenAction.SELECT_LAYER,
	PenInput.CTRL_ALT_LEFT_CLICK: PenAction.FILL,
}
## The buttons work like those of the other tools.
const PLAIN_PEN: Dictionary[int, int] = {
	PenInput.RIGHT_CLICK: PenAction.RIGHT_TOOL,
	PenInput.RIGHT_DOUBLE_CLICK: PenAction.NONE,
	PenInput.RIGHT_DRAG: PenAction.RIGHT_TOOL,
	PenInput.CTRL_LEFT_CLICK: PenAction.NONE,
	PenInput.CTRL_ALT_LEFT_CLICK: PenAction.SELECT_LAYER,
}
const LEFT_CLICK_ACTIONS: Array[PenAction] = [
	PenAction.SELECT_LAYER,
	PenAction.FILL,
	PenAction.PICK_LEFT_COLOR,
	PenAction.PICK_RIGHT_COLOR,
	PenAction.STAMP,
	PenAction.ERASE,
	PenAction.MOVE_CANVAS,
	PenAction.RIGHT_TOOL,
	PenAction.NONE,
]
## The actions that can be done with each input. A click cannot do what needs a drag.
const PEN_ACTIONS: Dictionary[PenInput, Array] = {
	PenInput.RIGHT_CLICK:
	[
		PenAction.PICK_LEFT_COLOR,
		PenAction.PICK_RIGHT_COLOR,
		PenAction.FILL,
		PenAction.SELECT_LAYER,
		PenAction.RIGHT_TOOL,
		PenAction.NONE,
	],
	PenInput.RIGHT_DOUBLE_CLICK:
	[
		PenAction.PICK_LEFT_COLOR,
		PenAction.PICK_RIGHT_COLOR,
		PenAction.FILL,
		PenAction.SELECT_LAYER,
		PenAction.NONE,
	],
	PenInput.RIGHT_DRAG:
	[
		PenAction.STAMP,
		PenAction.ERASE,
		PenAction.MOVE_CANVAS,
		PenAction.RIGHT_TOOL,
		PenAction.NONE,
	],
	PenInput.CTRL_LEFT_CLICK: LEFT_CLICK_ACTIONS,
	PenInput.CTRL_ALT_LEFT_CLICK: LEFT_CLICK_ACTIONS,
}
## The tools that select the layer at the cursor with Ctrl + left click. The others already use
## Ctrl for something else when a drag starts.
const LAYER_SELECT_TOOLS: Array[StringName] = [
	&"Spray",
	&"Blur",
	&"Eraser",
	&"Gradient",
	&"LineTool",
	&"SplineTool",
	&"RectangleTool",
	&"EllipseTool",
	&"PolygonTool",
	&"Text",
	&"Move",
]
const WHEEL_BUTTONS: Array[MouseButton] = [
	MOUSE_BUTTON_WHEEL_UP,
	MOUSE_BUTTON_WHEEL_DOWN,
	MOUSE_BUTTON_WHEEL_LEFT,
	MOUSE_BUTTON_WHEEL_RIGHT,
]
const ROTATION_STEP := 5.0  ## In degrees.
const OPACITY_STEP := 0.05

## The actions of the wheel by the combination of [enum Modifier]. Keeps the order of the list.
var wheel: Dictionary[int, int] = DEFAULT_WHEEL.duplicate()
var pen: Dictionary[int, int] = DEFAULT_PEN.duplicate()
var middle_drag := MiddleDrag.MOVE_CANVAS

## Fine wheels send several events for each step.
var _step_remainder := 0.0


func load_config() -> void:
	var config := Global.config_cache
	if not config.has_section(CONFIG_SECTION):
		# Older versions could only turn all of the operations of the pencil off.
		if not config.get_value("preferences", "edge3_pen_mouse", true):
			pen = PLAIN_PEN.duplicate()
			_save_config()
		return
	var saved_wheel: Dictionary = config.get_value(CONFIG_SECTION, "wheel", DEFAULT_WHEEL)
	for modifiers in saved_wheel:
		if saved_wheel[modifiers] in WheelAction.values():
			wheel[modifiers] = saved_wheel[modifiers]
	var saved_pen: Dictionary = config.get_value(CONFIG_SECTION, "pen", DEFAULT_PEN)
	for input in saved_pen:
		if saved_pen[input] in PEN_ACTIONS.get(input, []):
			pen[input] = saved_pen[input]
	middle_drag = config.get_value(CONFIG_SECTION, "middle_drag", middle_drag)


func reset() -> void:
	wheel = DEFAULT_WHEEL.duplicate()
	pen = DEFAULT_PEN.duplicate()
	middle_drag = MiddleDrag.MOVE_CANVAS
	_update()


func set_wheel_action(modifiers: int, action: WheelAction) -> void:
	wheel[modifiers] = action
	_update()


func remove_wheel_action(modifiers: int) -> void:
	wheel.erase(modifiers)
	_update()


func set_pen_action(input: PenInput, action: PenAction) -> void:
	pen[input] = action
	_update()


func set_middle_drag(value: MiddleDrag) -> void:
	middle_drag = value
	_update()


## Returns [code]true[/code] if the buttons do the same with the pencil as with the other tools.
func is_pen_plain() -> bool:
	return pen == PLAIN_PEN


func uses_right_tool() -> bool:
	return PenAction.RIGHT_TOOL in pen.values()


## Returns the action of a left click of the pencil with the keys that are being held,
## or -1 if they are not one of the combinations.
func get_left_click_action() -> int:
	if not Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT):
		return -1
	if Input.is_key_pressed(KEY_ALT):
		return pen[PenInput.CTRL_ALT_LEFT_CLICK]
	return pen[PenInput.CTRL_LEFT_CLICK]


## Returns [code]true[/code] if a left click with [param tool_node] should select a layer.
func should_select_layer(tool_node: Node) -> bool:
	if not Input.is_key_pressed(KEY_CTRL) or tool_node.name not in LAYER_SELECT_TOOLS:
		return false
	if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_ALT):
		return false
	if tool_node.name == &"Move" and Global.current_project.has_selection:
		return false  # The selected content is moved instead.
	# These tools need several clicks for one shape, or edit a text.
	if tool_node.get("_drawing") == true or is_instance_valid(tool_node.get("text_edit")):
		return false
	var points = tool_node.get("_points")
	return points == null or points.is_empty()


## Returns the translated name of the keys, such as "Ctrl+Shift".
static func get_modifiers_text(modifiers: int) -> String:
	var names := PackedStringArray()
	var keys: Dictionary[int, String] = {
		Modifier.CTRL: "Ctrl", Modifier.SHIFT: "Shift", Modifier.ALT: "Alt", Modifier.SPACE: "Space"
	}
	for key in keys:
		if modifiers & key:
			names.append(keys[key])
	return "+".join(names)


## Handles a turn of the wheel over the canvas of [param camera].
## Returns [code]true[/code] if [param event] has been consumed.
func handle_wheel(event: InputEventMouseButton, camera: CanvasCamera) -> bool:
	if event.button_index not in WHEEL_BUTTONS or event.meta_pressed:
		return false
	var modifiers := (
		(Modifier.CTRL if event.ctrl_pressed else 0)
		| (Modifier.SHIFT if event.shift_pressed else 0)
		| (Modifier.ALT if event.alt_pressed else 0)
		| (Modifier.SPACE if Input.is_key_pressed(KEY_SPACE) else 0)
	)
	var is_vertical := event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	var direction := (
		1 if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] else -1
	)
	# The factor is 0 on systems that do not support it, and can be tiny on slow turns.
	var factor := event.factor if event.factor > 0.0 else 1.0
	# Some systems already turn Shift + wheel into a horizontal scroll.
	if not is_vertical and not event.shift_pressed:
		if event.pressed:
			camera.scroll(Vector2(-direction, 0.0), factor)
		return true
	if modifiers not in wheel:
		return false
	if not event.pressed:
		return true
	match wheel[modifiers]:
		WheelAction.ZOOM:
			camera.zoom_camera(direction)
		WheelAction.SCROLL_VERTICALLY:
			camera.scroll(Vector2(0.0, -direction), factor)
		WheelAction.SCROLL_HORIZONTALLY:
			camera.scroll(Vector2(-direction, 0.0), factor)
		WheelAction.ROTATE:
			camera.rotate_camera(direction * ROTATION_STEP)
		WheelAction.NONE:
			pass
		_:
			if not Tools.is_dragging():
				_run_steps(wheel[modifiers], _get_steps(direction * factor))
	return true


func _get_steps(amount: float) -> int:
	if signf(amount) != signf(_step_remainder):
		_step_remainder = 0.0
	_step_remainder += amount
	var steps := int(_step_remainder + 0.001 * signf(amount))
	_step_remainder -= steps
	return steps


func _run_steps(action: WheelAction, steps: int) -> void:
	if steps == 0 or Global.canvas.is_locked:
		return
	if action in [WheelAction.BRUSH_SIZE, WheelAction.OPACITY]:
		Tools.revert_quick_tools()  # One of the keys may also be the one of a quick tool.
	match action:
		WheelAction.BRUSH_SIZE:
			_change_brush_size(steps)
		WheelAction.OPACITY:
			_change_opacity(steps)
		WheelAction.FRAME:
			var project := Global.current_project
			var frame := clampi(project.current_frame - steps, 0, project.frames.size() - 1)
			if frame != project.current_frame:
				project.selected_cels.clear()
				project.change_cel(frame, -1)
		WheelAction.LAYER:
			for i in absi(steps):
				LayerMenu.select_closest_layer(signi(steps), false)
		WheelAction.PALETTE_COLOR:
			_change_palette_color(-steps)


func _change_brush_size(steps: int) -> void:
	for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		for slider in Tools.get_tool(button).tool_node.find_children("*", "", true, false):
			if (
				slider is ValueSlider
				and slider.global_increment_action == "brush_size_increment"
				and slider.allow_global_input_events
				and slider.editable
			):
				slider.value += steps


## Changes the opacity of the tool, or the one of the left color if it does not have any.
func _change_opacity(steps: int) -> void:
	var slider := Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node.get_node_or_null(^"OpacitySlider")
	if slider is ValueSlider:
		slider.value += steps * OPACITY_STEP * slider.max_value
		return
	var color := Tools.get_assigned_color(MOUSE_BUTTON_LEFT)
	color.a = clampf(snappedf(color.a + steps * OPACITY_STEP, OPACITY_STEP), 0.0, 1.0)
	Tools.assign_color(color, MOUSE_BUTTON_LEFT, false)


func _change_palette_color(steps: int) -> void:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette) or palette.colors.is_empty():
		return
	var indices := palette.colors.keys()
	indices.sort()
	var index := indices.find(Palettes.current_palette_get_selected_color_index(MOUSE_BUTTON_LEFT))
	index = 0 if index == -1 else clampi(index + steps, 0, indices.size() - 1)
	Palettes.current_palette_select_color(MOUSE_BUTTON_LEFT, indices[index])


func _update() -> void:
	_save_config()
	Tools.cancel_active_tool()
	Tools.update_tool_cursors()
	Tools.update_hint_tooltips()
	changed.emit()


func _save_config() -> void:
	Global.config_cache.set_value(CONFIG_SECTION, "wheel", Dictionary(wheel))
	Global.config_cache.set_value(CONFIG_SECTION, "pen", Dictionary(pen))
	Global.config_cache.set_value(CONFIG_SECTION, "middle_drag", middle_drag)
	Global.config_cache.save(Global.CONFIG_PATH)
