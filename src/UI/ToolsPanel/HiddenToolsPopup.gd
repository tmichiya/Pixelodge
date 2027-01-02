class_name HiddenToolsPopup
extends PopupPanel
## A list of the hidden tools, that are chosen with the left and the right mouse button
## like the ones of the tools panel. Below them are the other tools that have no button, because
## they can not be used on the current layer.

## The name of the button is the name of the tool.
signal tool_pressed(button: BaseButton)

const ROW_HEIGHT := 28
const ROW_MARGIN := 8
const MARGIN := 4  ## The distance to the button, and to the borders of the window.

var _scroll := ScrollContainer.new()
var _rows := VBoxContainer.new()


## A tool of the list.
class Row:
	extends Button
	var tool: Tools.Tool

	func _make_custom_tooltip(_for_text: String) -> Object:
		return ToolTooltip.new(tool, tool.icon, ButtonTooltip.get_background(self))


func _init() -> void:
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 0)
	_scroll.add_child(_rows)


## Shows the list next to [param button], with the last tool at the same height.
func open(button: Control) -> void:
	_fill()
	var window := button.get_window()
	# The window of the tools panel is usually narrower than the list, which has to leave it.
	force_native = window.force_native
	content_scale_factor = window.content_scale_factor if force_native else 1.0
	var area := button.get_viewport().get_visible_rect()
	var rect := button.get_global_rect()
	if force_native:
		area = DisplayServer.screen_get_usable_rect(window.current_screen)
		rect = Rect2(rect.position * content_scale_factor, rect.size * content_scale_factor)
		rect.position += Vector2(window.position)
	var margin := MARGIN * content_scale_factor
	area = area.grow(-margin)

	var content_size := _rows.get_combined_minimum_size()
	var frame := get_theme_stylebox(&"panel").get_minimum_size()
	var height := minf(content_size.y, area.size.y / content_scale_factor - frame.y)
	var bar := _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	_scroll.custom_minimum_size.y = height
	_scroll.custom_minimum_size.x = content_size.x + (bar if height < content_size.y else 0.0)
	reset_size()
	var pos := Vector2(rect.end.x + margin, rect.end.y - size.y)
	if pos.x + size.x > area.end.x:
		pos.x = rect.position.x - margin - size.x
	pos = pos.clamp(area.position, (area.end - Vector2(size)).max(area.position))
	popup(Rect2i(pos, size))
	for row in _rows.get_children():
		if row is Row and not row.disabled:
			row.grab_focus(true)
			break


func _fill() -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	var unavailable_tools: Array[Tools.Tool] = []
	for tool_name in Tools.get_tool_order():
		var tool := Tools.tools[tool_name]
		if tool.is_hidden:
			_rows.add_child(_create_row(tool))
		elif not Tools.can_use_tool(tool):
			unavailable_tools.append(tool)
	if _rows.get_child_count() > 0 and not unavailable_tools.is_empty():
		_rows.add_child(HSeparator.new())
	for tool in unavailable_tools:
		_rows.add_child(_create_row(tool))


func _create_row(tool: Tools.Tool) -> Button:
	var row := Row.new()
	row.tool = tool
	row.name = tool.name
	# The list already has the name and the keys.
	if not ToolHints.get_layer_hint(tool).is_empty():
		row.tooltip_text = tool.generate_hint_tooltip()
	row.accessibility_name = tool.get_text()
	row.theme_type_variation = &"IconButton"
	row.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
	row.disabled = not Tools.can_use_tool(tool)
	if not row.disabled:
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.pressed.connect(
		func():
			tool_pressed.emit(row)
			hide()
	)
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = ROW_MARGIN
	content.offset_right = -ROW_MARGIN
	content.add_theme_constant_override(&"separation", ROW_MARGIN)
	row.add_child(content)
	var icon := TextureRect.new()
	icon.texture = tool.icon
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.modulate = Global.modulate_icon_color
	content.add_child(icon)
	var label := Label.new()
	label.text = tool.get_text()
	label.theme_type_variation = &"ContentLabel"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(label)
	var keys := KeyBadge.create_row(ToolHints.get_shortcuts(tool))
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(keys)
	if row.disabled:
		content.modulate.a = 0.5
	# The content only has a size after it is in the tree, where it gets the theme.
	content.minimum_size_changed.connect(_update_row_size.bind(row, content))
	content.ready.connect(_update_row_size.bind(row, content))
	return row


func _update_row_size(row: Button, content: Control) -> void:
	var content_size := content.get_combined_minimum_size()
	row.custom_minimum_size = Vector2(
		content_size.x + ROW_MARGIN * 2, maxf(content_size.y, ROW_HEIGHT)
	)
