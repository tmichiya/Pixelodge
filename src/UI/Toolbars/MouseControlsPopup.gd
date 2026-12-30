class_name MouseControlsPopup
extends PopupPanel
## The settings of [MouseControls].

const OPTION_WIDTH := 220
const SCREEN_MARGIN := 80  ## The part of the height of the window that the popup leaves free.
const WHEEL_ACTIONS: Dictionary[int, String] = {
	MouseControls.WheelAction.ZOOM: "Zoom in and out",
	MouseControls.WheelAction.SCROLL_VERTICALLY: "Scroll vertically",
	MouseControls.WheelAction.SCROLL_HORIZONTALLY: "Scroll horizontally",
	MouseControls.WheelAction.BRUSH_SIZE: "Pen size",
	MouseControls.WheelAction.OPACITY: "Opacity",
	MouseControls.WheelAction.ROTATE: "Rotate the canvas",
	MouseControls.WheelAction.FRAME: "Previous or next frame",
	MouseControls.WheelAction.LAYER: "Previous or next layer",
	MouseControls.WheelAction.PALETTE_COLOR: "Previous or next color of the palette",
	MouseControls.WheelAction.NONE: "None",
}
const PEN_INPUTS: Dictionary[int, String] = {
	MouseControls.PenInput.RIGHT_CLICK: "Right click:",
	MouseControls.PenInput.RIGHT_DOUBLE_CLICK: "Right double-click:",
	MouseControls.PenInput.RIGHT_DRAG: "Right drag:",
	MouseControls.PenInput.CTRL_LEFT_CLICK: "Ctrl + left click:",
	MouseControls.PenInput.CTRL_ALT_LEFT_CLICK: "Ctrl + Alt + left click:",
}
const PEN_ACTIONS: Dictionary[int, String] = {
	MouseControls.PenAction.NONE: "None",
	MouseControls.PenAction.PICK_LEFT_COLOR: "Pick the left color",
	MouseControls.PenAction.PICK_RIGHT_COLOR: "Pick the right color",
	MouseControls.PenAction.STAMP: "Capture a stamp",
	MouseControls.PenAction.FILL: "Fill",
	MouseControls.PenAction.ERASE: "Eraser",
	MouseControls.PenAction.MOVE_CANVAS: "Move the canvas",
	MouseControls.PenAction.RIGHT_TOOL: "Use the right tool",
	MouseControls.PenAction.SELECT_LAYER: "Select the layer at the cursor",
}
const MIDDLE_DRAGS: Dictionary[int, String] = {
	MouseControls.MiddleDrag.MOVE_CANVAS: "Move the canvas",
	MouseControls.MiddleDrag.ZOOM: "Zoom in and out",
	MouseControls.MiddleDrag.ROTATE: "Rotate the canvas",
	MouseControls.MiddleDrag.NONE: "None",
}

var add_button := MenuButton.new()
var reset_button := Button.new()
var wheel_grid := _create_grid()
var pen_grid := _create_grid()
var middle_grid := _create_grid()

var _scroll := ScrollContainer.new()
var _content := VBoxContainer.new()


func _init() -> void:
	theme_type_variation = &"SettingsPopup"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override(&"separation", 8)
	_scroll.add_child(_content)
	_content.add_child(_create_header("Wheel"))
	_content.add_child(wheel_grid)
	add_button.text = "Add a combination"
	add_button.flat = false
	add_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_button.about_to_popup.connect(_list_combinations)
	add_button.get_popup().id_pressed.connect(_on_combination_pressed)
	_content.add_child(add_button)
	_content.add_child(_create_header("Buttons of the pencil"))
	_content.add_child(pen_grid)
	_content.add_child(_create_header("Middle button"))
	_content.add_child(middle_grid)
	reset_button.text = "Restore the defaults"
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_content.add_child(reset_button)


func _ready() -> void:
	reset_button.pressed.connect(
		func():
			Tools.mouse_controls.reset()
			refresh()
	)


## Shows the settings below [param button], or in the center if it is not visible.
func open(button: Control) -> void:
	refresh()
	if button.is_visible_in_tree():
		var pos := button.global_position + Vector2(0, button.size.y + 4)
		PopupPlace.open(self, button, Rect2(pos, get_contents_minimum_size()))
	else:
		popup_centered(size)


func refresh() -> void:
	for grid: GridContainer in [wheel_grid, pen_grid, middle_grid]:
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
	var controls := Tools.mouse_controls
	for modifiers in controls.wheel:
		var keys := MouseControls.get_modifiers_text(modifiers)
		var text := tr("Wheel:") if keys.is_empty() else tr("%s + wheel:") % keys
		var option := _add_row(wheel_grid, text, WHEEL_ACTIONS, controls.wheel[modifiers])
		option.item_selected.connect(
			func(index: int): controls.set_wheel_action(modifiers, option.get_item_id(index))
		)
		if modifiers not in MouseControls.DEFAULT_WHEEL:
			_add_remove_button(wheel_grid.get_child(-2), modifiers)
	for input in PEN_INPUTS:
		var actions: Dictionary[int, String] = {}
		for action in MouseControls.PEN_ACTIONS[input]:
			actions[action] = PEN_ACTIONS[action]
		var option := _add_row(pen_grid, tr(PEN_INPUTS[input]), actions, controls.pen[input])
		option.item_selected.connect(
			func(index: int): controls.set_pen_action(input, option.get_item_id(index))
		)
	var middle_option := _add_row(
		middle_grid, tr("Middle drag:"), MIDDLE_DRAGS, controls.middle_drag
	)
	middle_option.item_selected.connect(
		func(index: int): controls.set_middle_drag(middle_option.get_item_id(index))
	)
	add_button.disabled = _get_free_combinations().is_empty()
	_update_size()


## Everything is visible at once if there is enough space.
func _update_size() -> void:
	var available := get_parent().get_window().get_visible_rect().size.y - SCREEN_MARGIN
	var content_size := _content.get_combined_minimum_size()
	_scroll.custom_minimum_size.y = minf(content_size.y, available)
	var bar := _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	_scroll.custom_minimum_size.x = content_size.x + (bar if content_size.y > available else 0.0)
	reset_size()


func _create_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 6)
	return grid


func _create_header(text: String) -> HBoxContainer:
	var header := HBoxContainer.new()
	var label := Label.new()
	label.theme_type_variation = &"HeaderSmall"
	label.text = text
	header.add_child(label)
	var line := HSeparator.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(line)
	return header


func _add_row(
	grid: GridContainer, text: String, actions: Dictionary[int, String], selected: int
) -> OptionButton:
	var name_box := HBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = text
	name_box.add_child(label)
	grid.add_child(name_box)
	var option := OptionButton.new()
	option.custom_minimum_size.x = OPTION_WIDTH
	option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for action in actions:
		option.add_item(actions[action], action)
	option.select(option.get_item_index(selected))
	grid.add_child(option)
	return option


func _add_remove_button(name_box: Control, modifiers: int) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(24, 24)
	button.tooltip_text = "Remove the combination"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.theme_type_variation = &"IconButton"
	button.add_to_group(&"UIButtons")
	var texture_rect := TextureRect.new()
	texture_rect.texture = preload("res://assets/graphics/misc/close.svg")
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	texture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_rect.modulate = Global.modulate_icon_color
	button.add_child(texture_rect)
	button.pressed.connect(
		func():
			Tools.mouse_controls.remove_wheel_action(modifiers)
			refresh()
	)
	name_box.add_child(button)


func _get_free_combinations() -> PackedInt32Array:
	var combinations := PackedInt32Array()
	for modifiers in range(1, 16):
		if modifiers not in Tools.mouse_controls.wheel:
			combinations.append(modifiers)
	return combinations


func _list_combinations() -> void:
	var menu := add_button.get_popup()
	menu.clear()
	for modifiers in _get_free_combinations():
		menu.add_item(tr("%s + wheel") % MouseControls.get_modifiers_text(modifiers), modifiers)


func _on_combination_pressed(modifiers: int) -> void:
	Tools.mouse_controls.set_wheel_action(modifiers, MouseControls.WheelAction.NONE)
	refresh()
