extends Button
## A button that chooses a tool. Its name is the name of the tool.


func _make_custom_tooltip(_for_text: String) -> Object:
	if not String(name) in Tools.tools:
		return null
	var stylebox := get_theme_stylebox(&"panel", &"TooltipPanel") as StyleBoxFlat
	var background := stylebox.bg_color if stylebox else Color.BLACK
	var icon: TextureRect = $ToolIcon
	return ToolTooltip.new(Tools.tools[String(name)], icon.texture, background)
