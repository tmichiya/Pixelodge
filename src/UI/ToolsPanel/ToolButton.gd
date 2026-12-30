class_name ToolButton
extends Button
## A button that chooses a tool. Its name is the name of the tool.


## Returns [code]true[/code] if this is the tool of one of the mouse buttons.
func is_tool_selected() -> bool:
	return $BackgroundLeft.visible or $BackgroundRight.visible


func _make_custom_tooltip(_for_text: String) -> Object:
	if not String(name) in Tools.tools:
		return null
	var stylebox := get_theme_stylebox(&"panel", &"TooltipPanel")
	var background := Color.BLACK
	if SharpFrame.has_colors(stylebox):
		background = stylebox.bg_color
	var icon: TextureRect = $ToolIcon
	return ToolTooltip.new(Tools.tools[String(name)], icon.texture, background)
