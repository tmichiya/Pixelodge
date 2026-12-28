class_name ToolHints
## The short texts that the tooltips of the tools show below the name of the tool.
##
## Every line has the name of an input action, or a mouse operation, and what it does.
## The first text is empty if the line describes the tool itself.
## Tools whose name already explains everything are not in the list.

const MAX_LINES := 3
const HINTS: Dictionary[String, Array] = {
	"PolygonSelect": [["Double-click", "Finish"]],
	"Crop": [["", "Resize the canvas"]],
	"ColorPicker": [["", "Pick a color"]],
	"Pencil": [["draw_create_line", "Draw a line"]],
	"Spray": [["", "Scatter random pixels"]],
	"Eraser": [["draw_create_line", "Erase a line"]],
	"Shading": [["change_tool_mode", "Switch lighten/darken"]],
	"LineTool":
	[
		["shape_perfect", "Snap the angle"],
		["shape_center", "Draw from the center"],
		["shape_displace", "Move the shape"],
	],
	"CurveTool":
	[
		["Drag", "Adjust the curvature"],
		["Double-click", "Finish"],
		["change_tool_mode", "Remove the last point"],
	],
	"SplineTool":
	[
		["Click", "Add a point"],
		["Double-click", "Finish"],
		["Other button", "Remove the last point"],
	],
	"RectangleTool":
	[
		["shape_perfect", "Keep it square"],
		["shape_center", "Draw from the center"],
		["shape_displace", "Move the shape"],
	],
	"EllipseTool":
	[
		["shape_perfect", "Keep it circular"],
		["shape_center", "Draw from the center"],
		["shape_displace", "Move the shape"],
	],
	"PolygonTool":
	[
		["Double-click", "Finish"],
		["Other button", "Remove the last point"],
		["shape_perfect", "Snap to 45° steps"],
	],
	"IsometricBoxTool":
	[
		["shape_perfect", "Snap the angle"],
		["shape_displace", "Move the shape"],
		["change_tool_mode", "Remove the last point"],
	],
}


## A line of a tooltip.
class Line:
	var input := ""  ## The key or the mouse operation. Can be empty.
	var is_key := false
	var text := ""

	func _init(_input: String, _is_key: bool, _text: String) -> void:
		input = _input
		is_key = _is_key
		text = _text


## Returns the translated lines of [param tool]. Lines of keys that are not assigned are left out.
static func get_lines(tool: Tools.Tool) -> Array[Line]:
	var lines: Array[Line] = []
	for hint: Array in HINTS.get(tool.name, []):
		var input: String = hint[0]
		var is_key := InputMap.has_action(input)
		if is_key:
			input = get_key(input)
			if input.is_empty():
				continue
		elif not input.is_empty():
			input = _translate(input)
		lines.append(Line.new(input, is_key, _translate(hint[1])))
	# The tools of extensions have a text with placeholders for the keys.
	if not tool.extra_hint.is_empty():
		var keys: Array[String] = []
		for action in tool.extra_shortcuts:
			var key := get_key(action)
			keys.append(_translate("None") if key.is_empty() else key)
		var text := _translate(tool.extra_hint)
		if not keys.is_empty():
			text = text % keys
		lines.append(Line.new("", false, text))
	return lines


## Returns the first key that is assigned to [param action], or an empty text.
static func get_key(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	return get_event_text(events[0])


static func get_event_text(event: InputEvent) -> String:
	return event.as_text().trim_suffix(" - Physical").trim_suffix(" (Physical)")


## Returns the keys that choose [param tool], for the left and for the right mouse button.
static func get_shortcuts(tool: Tools.Tool) -> PackedStringArray:
	var shortcuts := PackedStringArray()
	var left := get_key("left_%s_tool" % tool.shortcut)
	if not left.is_empty():
		shortcuts.append(left)
	var right := get_key("right_%s_tool" % tool.shortcut)
	if not right.is_empty():
		shortcuts.append(_translate("Right: %s") % right)
	return shortcuts


static func _translate(text: String) -> String:
	return TranslationServer.translate(text)
