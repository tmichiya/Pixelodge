class_name LayoutTools
## Keeps which tools have a button, and their order, separately for every layout.


## Shows the tools of [param layout]. Layouts that have been saved by a version, or in a file,
## without the tools get the ones that are shown now.
static func apply(layout: DockableLayout) -> void:
	# All of them at once, so that they do not depend on what happens to the other ones later.
	for other: DockableLayout in Global.layouts + [layout]:
		if other.tool_order.is_empty():
			store(other)
	if layout.tool_order != Tools.get_tool_order() or layout.hidden_tools != _get_hidden_tools():
		Tools.set_tool_buttons(layout.tool_order, layout.hidden_tools)


## Applies the current layout to the tool of an extension, that is added after the layout.
static func apply_to_new_tool(tool_name: String) -> void:
	var layout := Global.control.main_ui.layout as DockableLayout
	if layout and tool_name in layout.tool_order:
		Tools.set_tool_buttons(layout.tool_order, layout.hidden_tools)


## Saves the tools that are shown now in [param layout].
static func store(layout: DockableLayout) -> void:
	var order := Tools.get_tool_order()
	var hidden_tools := _get_hidden_tools()
	# The tools of extensions that are not enabled now keep their place.
	for i in layout.tool_order.size():
		var tool_name := layout.tool_order[i]
		if tool_name in Tools.tools:
			continue
		order.insert(order.find(layout.tool_order[i - 1]) + 1 if i > 0 else 0, tool_name)
		if tool_name in layout.hidden_tools:
			hidden_tools.append(tool_name)
	layout.tool_order = order
	layout.hidden_tools = hidden_tools
	layout.emit_changed()


## Shows all tools in their first order when the layout is used the next time.
static func reset(layout: DockableLayout) -> void:
	layout.tool_order = Tools.get_default_tool_order()
	layout.hidden_tools = PackedStringArray()
	layout.emit_changed()


static func _get_hidden_tools() -> PackedStringArray:
	var hidden_tools := PackedStringArray()
	for tool_name in Tools.get_tool_order():
		if Tools.tools[tool_name].is_hidden:
			hidden_tools.append(tool_name)
	return hidden_tools
