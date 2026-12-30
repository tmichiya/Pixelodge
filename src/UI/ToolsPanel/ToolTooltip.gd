class_name ToolTooltip
extends ButtonTooltip
## The tooltip of a tool, which has the keys and what they do from [ToolHints] below its name.


## [param background] is the color of the tooltips in the current theme.
func _init(tool: Tools.Tool, icon: Texture2D, background: Color) -> void:
	super(background)
	var lines := ToolHints.get_lines(tool)
	_add_header(tr(tool.display_name), icon, ToolHints.get_shortcuts(tool), lines.is_empty())
	if not lines.is_empty():
		_add_body(lines)


func _add_body(lines: Array[ToolHints.Line]) -> void:
	var rows := _add_rows()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 3)
	for line in lines:
		if line.input.is_empty() and line.keys.is_empty():
			rows.add_child(_create_label(line.text, _text_color))
			continue
		var input_control: Control
		if line.keys.is_empty():
			input_control = _create_label(line.input, Color(_text_color, 0.7))
		else:
			input_control = KeyBadge.create_row(line.keys)
		input_control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(input_control)
		grid.add_child(_create_label(line.text, _text_color))
	if grid.get_child_count() > 0:
		rows.add_child(grid)
	else:
		grid.free()
