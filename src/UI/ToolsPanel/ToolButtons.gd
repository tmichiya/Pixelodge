extends FlowContainer

## The actions that select a tool together with its option to fill the shapes.
const FILLED_SHAPE_TOOLS: Dictionary[StringName, String] = {
	&"left_filled_rectangle_tool": "RectangleTool",
	&"left_filled_ellipse_tool": "EllipseTool",
	&"left_filled_polygon_tool": "PolygonTool",
}
const BUTTON_SIZE := Vector2(32, 31)
## The size of the buttons if they do not fit in one column with [constant BUTTON_SIZE].
const COMPACT_BUTTON_SIZE := Vector2(28, 28)
## The buttons get lower one pixel at a time to fit in one column, but not lower than this.
const MIN_BUTTON_HEIGHT := 27
## Leaves space for the scroll bar.
const SCROLLED_BUTTON_SIZE := Vector2(24, 28)
const BIG_BUTTON_SIZE := Vector2(36, 36)

var pen_inverted := false

@onready var scroll_container: ScrollContainer = $"../.."
@onready var hidden_tools_button: HiddenToolsButton = $HiddenTools


func _ready() -> void:
	scroll_container.resized.connect(update_button_size)
	child_entered_tree.connect(func(_child: Node): update_button_size.call_deferred())
	update_button_size()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pen_inverted = event.pen_inverted
		return
	if not Global.can_draw:
		return
	if Global.is_writing_text():
		return
	# Alt alone is a quick tool, but the pencil has its own operation for Ctrl + Alt.
	if event is InputEventKey and event.pressed and event.keycode == KEY_CTRL:
		if Input.is_key_pressed(KEY_ALT) and Tools.prev_tool_names[MOUSE_BUTTON_LEFT] == "Pencil":
			Tools.revert_quick_tools()
	var tool_activated := Tools.active_multi_state_tools > 0

	for action in FILLED_SHAPE_TOOLS:
		var shape_tool := FILLED_SHAPE_TOOLS[action]
		if (
			Tools.can_use_tool(Tools.tools[shape_tool])
			and event.is_action_pressed(action, false, true)
		):
			_assign_shape_tool(shape_tool, true)
			return

	for tool_name in Tools.tools:  # Handle tool shortcuts
		var t: Tools.Tool = Tools.tools[tool_name]
		if not Tools.can_use_tool(t):
			continue
		var right_tool_shortcut := "right_" + t.shortcut + "_tool"
		if not Global.single_tool_mode and InputMap.has_action(right_tool_shortcut):
			if event.is_action_pressed(right_tool_shortcut, false, true):
				# Shortcut for right button (with Alt)
				Tools.assign_tool(t.name, MOUSE_BUTTON_RIGHT)
				Tools.prev_tool_names[MOUSE_BUTTON_RIGHT] = ""
				return
		var left_tool_shortcut := "left_" + t.shortcut + "_tool"
		if InputMap.has_action(left_tool_shortcut):
			if event.is_action_pressed(left_tool_shortcut, false, true):
				# Shortcut for left button
				if t.name in FILLED_SHAPE_TOOLS.values():
					_assign_shape_tool(t.name, false)
				else:
					Tools.assign_tool(t.name, MOUSE_BUTTON_LEFT)
				Tools.prev_tool_names[MOUSE_BUTTON_LEFT] = ""
				return

		var quick_tool_shortcut := "quick_" + t.shortcut + "_tool"
		if InputMap.has_action(quick_tool_shortcut) and not Tools.selection_tool_has_selection():
			if event.is_action_pressed(quick_tool_shortcut, false, true) and not tool_activated:
				Tools.quick_assign_tool(t.name, MOUSE_BUTTON_LEFT)
				Tools.quick_assign_tool(t.name, MOUSE_BUTTON_RIGHT)
				return
			if event.is_action_released(quick_tool_shortcut):
				Tools.quick_assign_tool_revert(MOUSE_BUTTON_RIGHT)
				Tools.quick_assign_tool_revert(MOUSE_BUTTON_LEFT)
				return


## Uses the amount of tools of pixel layers, so that the size does not depend on the current layer.
## If there are hidden tools, there is always space for the ones that both mouse buttons can have.
func update_button_size() -> void:
	var tool_count := 0
	var hidden_count := 0
	for t: Tools.Tool in Tools.tools.values():
		if Tools.is_tool_available(Global.LayerTypes.PIXEL, t):
			if t.is_hidden:
				hidden_count += 1
			else:
				tool_count += 1
	tool_count += mini(hidden_count, 1 if Global.single_tool_mode else 2)
	if Tools.has_unlisted_tools(Global.LayerTypes.PIXEL):
		tool_count += 1
	update_hidden_tools_button()
	var new_size := BUTTON_SIZE
	if Global.tool_button_size == Global.ButtonSize.BIG:
		new_size = BIG_BUTTON_SIZE
	else:
		var available_height := scroll_container.size.y - ThemeShapes.TOOLS_MARGIN.y * 2
		var height := floorf(available_height / tool_count)
		if height < MIN_BUTTON_HEIGHT:
			new_size = SCROLLED_BUTTON_SIZE
		else:
			if height <= COMPACT_BUTTON_SIZE.y:
				new_size = COMPACT_BUTTON_SIZE
			new_size.y = minf(height, new_size.y)
	for button: Control in get_children():
		button.custom_minimum_size = new_size
	scroll_container.custom_minimum_size.x = (
		maxf(new_size.x, COMPACT_BUTTON_SIZE.x) + ThemeShapes.TOOLS_MARGIN.x * 2
	)


func update_hidden_tools_button() -> void:
	if is_node_ready():
		hidden_tools_button.visible = Tools.has_unlisted_tools()


func _assign_shape_tool(tool_name: String, is_filled: bool) -> void:
	Tools.assign_tool(tool_name, MOUSE_BUTTON_LEFT)
	Tools.prev_tool_names[MOUSE_BUTTON_LEFT] = ""
	Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node.set_fill_inside(is_filled)
	if Global.single_tool_mode:
		Tools.get_tool(MOUSE_BUTTON_RIGHT).tool_node.set_fill_inside(is_filled)


func _on_tool_pressed(tool_pressed: BaseButton) -> void:
	var button := MOUSE_BUTTON_LEFT
	if not Global.single_tool_mode:
		button = (
			MOUSE_BUTTON_RIGHT
			if (
				Input.is_action_just_released("right_mouse")
				or (pen_inverted and Input.is_action_just_released("left_mouse"))
			)
			else button
		)
	if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		Tools.assign_tool(tool_pressed.name, button)
