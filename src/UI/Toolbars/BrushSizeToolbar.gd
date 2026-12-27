class_name BrushSizeToolbar
extends PanelContainer
## A row of buttons that change the size of the brush.
## The left mouse button changes the left tool, and the right one changes the right tool.

const MAX_SIZE := 15

var _container := HFlowContainer.new()


func _init() -> void:
	theme_type_variation = &"ToolbarPanel"
	name = "Brush size"


func _ready() -> void:
	_container.add_theme_constant_override("h_separation", 2)
	add_child(_container)
	for brush_size in range(1, MAX_SIZE + 1):
		var button := Button.new()
		button.text = str(brush_size)
		button.theme_type_variation = &"IconButton"
		button.custom_minimum_size = Vector2(28, 0)
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
		button.tooltip_text = tr("Brush size: %s px") % brush_size
		button.pressed.connect(_on_button_pressed.bind(brush_size))
		_container.add_child(button)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var tool_node := _get_draw_tool(MOUSE_BUTTON_LEFT)
	for button: Button in _container.get_children():
		button.disabled = tool_node == null and _get_draw_tool(MOUSE_BUTTON_RIGHT) == null
		button.set_pressed_no_signal(
			tool_node != null and tool_node.get_brush_size() == button.get_index() + 1
		)


func _on_button_pressed(brush_size: int) -> void:
	var is_right := Input.is_action_just_released(&"right_mouse")
	var tool_node := _get_draw_tool(MOUSE_BUTTON_RIGHT if is_right else MOUSE_BUTTON_LEFT)
	if tool_node != null:
		tool_node.set_brush_size(brush_size)


func _get_draw_tool(button: MouseButton) -> BaseDrawTool:
	return Tools.get_tool(button).tool_node as BaseDrawTool
