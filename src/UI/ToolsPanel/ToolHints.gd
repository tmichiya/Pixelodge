class_name ToolHints
## The short texts that the tooltips of the tools show below the name of the tool.
##
## Every line has the name of an input action, or a mouse operation, and what it does.
## The first text is empty if the line describes the tool itself.
## Tools whose name already explains everything are not in the list.

const MAX_LINES := 3
## How many keys of an action are shown.
const MAX_KEYS := 3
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
const LAYER_NAMES: Dictionary[Global.LayerTypes, String] = {
	Global.LayerTypes.GROUP: "folders",
	Global.LayerTypes.THREE_D: "3D layers",
	Global.LayerTypes.TILEMAP: "tilemap layers",
	Global.LayerTypes.AUDIO: "audio layers",
}


## A line of a tooltip.
class Line:
	var input := ""  ## The mouse operation. Can be empty.
	var keys: PackedStringArray  ## The keys, if this is not a mouse operation.
	var text := ""

	func _init(_input: String, _keys: PackedStringArray, _text: String) -> void:
		input = _input
		keys = _keys
		text = _text


## Returns the translated lines of [param tool]. Lines of keys that are not assigned are left out.
static func get_lines(tool: Tools.Tool) -> Array[Line]:
	var lines: Array[Line] = []
	for hint: Array in HINTS.get(tool.name, []):
		var input: String = hint[0]
		var keys := PackedStringArray()
		if InputMap.has_action(input):
			keys = get_keys(input)
			if keys.is_empty():
				continue
			input = ""
		elif not input.is_empty():
			input = _translate(input)
		lines.append(Line.new(input, keys, _translate(hint[1])))
	lines.append_array(_get_mouse_lines(tool).slice(0, MAX_LINES - lines.size()))
	# The tools of extensions have a text with placeholders for the keys.
	if not tool.extra_hint.is_empty():
		var key_texts: Array[String] = []
		for action in tool.extra_shortcuts:
			var keys := get_keys(action)
			key_texts.append(_translate("None") if keys.is_empty() else " / ".join(keys))
		var text := _translate(tool.extra_hint)
		if not key_texts.is_empty():
			text = text % key_texts
		lines.append(Line.new("", PackedStringArray(), text))
	var layer_hint := get_layer_hint(tool)
	if not layer_hint.is_empty():
		lines.append(Line.new("", PackedStringArray(), layer_hint))
	return lines


## Returns on which layers [param tool] can be used, if it can not be used on normal ones.
static func get_layer_hint(tool: Tools.Tool) -> String:
	if Tools.is_tool_available(Global.LayerTypes.PIXEL, tool):
		return ""
	var names := PackedStringArray()
	for layer_type in tool.layer_types:
		names.append(_translate(LAYER_NAMES[layer_type]))
	return _translate("Can only be used on %s") % " / ".join(names)


## Returns what a left click with Ctrl does, which can be changed in [MouseControls] for the pencil.
static func _get_mouse_lines(tool: Tools.Tool) -> Array[Line]:
	var lines: Array[Line] = []
	var actions: Dictionary[String, int] = {}
	if tool.name == "Pencil":
		var pen := Tools.mouse_controls.pen
		actions["Ctrl + click"] = pen[MouseControls.PenInput.CTRL_LEFT_CLICK]
		actions["Ctrl + Alt + click"] = pen[MouseControls.PenInput.CTRL_ALT_LEFT_CLICK]
	elif StringName(tool.name) in MouseControls.LAYER_SELECT_TOOLS:
		actions["Ctrl + click"] = MouseControls.PenAction.SELECT_LAYER
	for input in actions:
		if actions[input] == MouseControls.PenAction.NONE:
			continue
		var text := MouseControlsPopup.PEN_ACTIONS[actions[input]]
		if actions[input] == MouseControls.PenAction.SELECT_LAYER:
			text = "Select the layer"
		lines.append(Line.new(_translate(input), PackedStringArray(), _translate(text)))
	return lines


## Returns the keys that are assigned to [param action], but not more than [constant MAX_KEYS].
## Those that the user has chosen come before the default ones. Buttons of the mouse and of
## gamepads have long names, so the default ones are only shown if there is no key.
static func get_keys(action: StringName) -> PackedStringArray:
	if not InputMap.has_action(action):
		return PackedStringArray()
	var default_ids := PackedStringArray()
	for event in _get_default_events(action):
		if event != null:
			default_ids.append(_get_event_id(event))
	var ids := PackedStringArray()
	var custom := PackedStringArray()
	var default_keys := PackedStringArray()
	var others := PackedStringArray()
	for event in InputMap.action_get_events(action):
		var id := _get_event_id(event)
		if id.is_empty() or id in ids:
			continue
		ids.append(id)
		if not id in default_ids:
			custom.append(get_event_text(event))
		elif event is InputEventKey:
			default_keys.append(get_event_text(event))
		else:
			others.append(get_event_text(event))
	var keys := custom + default_keys
	return (others if keys.is_empty() else keys).slice(0, MAX_KEYS)


static func _get_default_events(action: StringName) -> Array:
	if action in Keychain.DEFAULT_PROFILE.bindings:
		return Keychain.DEFAULT_PROFILE.bindings[action]
	# The profile does not have the actions of newer versions and of extensions.
	var setting: Dictionary = ProjectSettings.get_setting("input/%s" % action, {})
	return setting.get("events", [])


## The same for Shift+Ctrl and Ctrl+Shift, which are different events.
static func _get_event_id(event: InputEvent) -> String:
	var parts := get_event_text(event).split("+", false)
	parts.sort()
	return "+".join(parts)


static func get_event_text(event: InputEvent) -> String:
	return event.as_text().trim_suffix(" - Physical").trim_suffix(" (Physical)")


## Returns the keys that choose [param tool], for the left and for the right mouse button.
static func get_shortcuts(tool: Tools.Tool) -> PackedStringArray:
	var shortcuts := get_keys("left_%s_tool" % tool.shortcut)
	if Global.single_tool_mode:  # The keys of the right mouse button do nothing.
		return shortcuts
	for key in get_keys("right_%s_tool" % tool.shortcut):
		shortcuts.append(_translate("Right: %s") % key)
	return shortcuts


static func _translate(text: String) -> String:
	return TranslationServer.translate(text)
