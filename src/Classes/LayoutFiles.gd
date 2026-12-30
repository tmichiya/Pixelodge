class_name LayoutFiles
extends RefCounted
## Converts layouts of the panels to files that can be used on another computer, and back.
## The files contain JSON, and nothing about the computer or the user.

const EXTENSION := "pxlayout"
const FORMAT := "Pixelodge layout"
const VERSION := 1
const MAX_FILE_SIZE := 1 << 20
const MAX_DEPTH := 64
const MAX_LENGTH := 100000.0
const SMALLEST_WINDOW := Vector2i(120, 40)
const DIRECTIONS: Dictionary[String, DockableLayoutSplit.Direction] = {
	"horizontal": DockableLayoutSplit.Direction.HORIZONTAL,
	"vertical": DockableLayoutSplit.Direction.VERTICAL,
}

## The reason why the file cannot be used. It is empty if there is none.
var error := ""
var layout: DockableLayout
var _known_names: PackedStringArray
var _used_names: Dictionary[String, bool] = {}


static func to_text(source: DockableLayout) -> String:
	var windows := []
	for window_name in source.windows:
		var data: Dictionary = source.windows[window_name]
		var window := {"name": String(window_name)}
		for key in ["position", "size"]:
			if data.has(key):
				window[key] = [data[key].x, data[key].y]
		if data.has("tabs"):
			window["tabs"] = Array(data["tabs"])
		windows.append(window)
	var size_locks := {}
	for panel_name in source.size_locks:
		var size: Vector2 = source.size_locks[panel_name]
		size_locks[String(panel_name)] = [size.x, size.y]
	var hidden := Array(source.get_names()).filter(source.is_tab_hidden)
	var data := {
		"format": FORMAT,
		"version": VERSION,
		"panels": _node_to_data(source.root),
		"hidden": hidden,
		"windows": windows,
		"window_locks": source.window_locks.keys().map(_to_string_value),
		"size_locks": size_locks,
		"small_margins": source.has_small_margins,
	}
	if not source.tool_order.is_empty():
		data["tools"] = {"order": Array(source.tool_order), "hidden": Array(source.hidden_tools)}
	return JSON.stringify(data, "\t", false)


## Creates a layout out of the content of a file. Panels that are not in [param known_names] are
## ignored. If the file is not valid, [member error] is set instead of [member layout].
static func from_text(text: String, known_names: PackedStringArray) -> LayoutFiles:
	var result := LayoutFiles.new()
	result._known_names = known_names
	result._parse(text)
	if not result.error.is_empty():
		result.layout = null
	return result


static func load_file(path: String, known_names: PackedStringArray) -> LayoutFiles:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		var result := LayoutFiles.new()
		result.error = error_string(FileAccess.get_open_error())
		return result
	if file.get_length() > MAX_FILE_SIZE:
		return from_text("", known_names)
	var bytes := file.get_buffer(file.get_length())
	# Other bytes would print errors.
	if bytes.has(0):
		return from_text("", known_names)
	return from_text(bytes.get_string_from_utf8(), known_names)


## Adds the panels that are not in the file, but hides them. They are placed beside the panels
## that they have the same tabs with in [param default_layout].
static func add_missing_panels(
	target: DockableLayout, default_layout: DockableLayout, names: PackedStringArray, main: String
) -> void:
	target.hidden_tabs.erase(main)
	target.size_locks.erase(main)
	if main not in target.get_names():
		var percent := 0.6
		target.split_with_leaf(target.root, DockableLayout.MARGIN_LEFT, percent).push_name(main)
	for panel_name in names:
		if panel_name in target.get_names():
			continue
		target.hidden_tabs[panel_name] = true
		var neighbors := PackedStringArray()
		for leaf in _get_leaves(default_layout.root):
			if panel_name in leaf.names:
				neighbors = leaf.names
		var new_leaf: DockableLayoutPanel
		for leaf in _get_leaves(target.root):
			if main not in leaf.names and Array(leaf.names).any(neighbors.has):
				new_leaf = leaf
		if not new_leaf:
			new_leaf = target.split_with_leaf(target.root, DockableLayout.MARGIN_RIGHT, 0.8)
		new_leaf.push_name(panel_name)


## Moves the windows of [param target] into the [param areas] of the screens.
static func move_windows_inside(target: DockableLayout, areas: Array[Rect2i]) -> void:
	if areas.is_empty():
		return
	for window_name in target.windows:
		var data: Dictionary = target.windows[window_name]
		if not data.has("position"):
			continue
		var rect := Rect2i(data["position"], data.get("size", SMALLEST_WINDOW))
		var best := areas[0]
		for area in areas:
			if area.intersection(rect).get_area() > best.intersection(rect).get_area():
				best = area
		rect.size = rect.size.min(best.size)
		rect.position = rect.position.clamp(best.position, best.end - rect.size)
		data["position"] = rect.position
		if data.has("size"):
			data["size"] = rect.size


## Returns [param wanted_name], with a number if it is already in [param used_names].
static func get_unused_name(wanted_name: String, used_names: PackedStringArray) -> String:
	var lower_names := Array(used_names).map(func(n: String): return n.to_lower())
	var result := wanted_name
	var number := 2
	while result.to_lower() in lower_names:
		result = "%s (%s)" % [wanted_name, number]
		number += 1
	return result


func _parse(text: String) -> void:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or json.data is not Dictionary:
		error = "The file is damaged, or it is not a layout file."
		return
	var data: Dictionary = json.data
	if (
		data.get("format") is not String
		or data["format"] != FORMAT
		or not _is_number(data, "version")
	):
		error = "The file is damaged, or it is not a layout file."
		return
	if data["version"] > VERSION:
		error = "The file has been created by a newer version."
		return
	layout = DockableLayout.new()
	var root := _parse_node(data.get("panels"), 0)
	if error.is_empty() and not root:
		error = "The file does not contain any panel."
	if not error.is_empty():
		return
	layout.root = root
	for panel_name in _parse_names(data.get("hidden", [])):
		layout.hidden_tabs[panel_name] = true
	for panel_name in _parse_names(data.get("window_locks", [])):
		layout.window_locks[panel_name] = true
	_parse_size_locks(data.get("size_locks", {}))
	layout.has_small_margins = data.get("small_margins", false) == true
	_parse_windows(data.get("windows", []))
	if data.has("tools"):
		_parse_tools(data["tools"])


## Returns [code]null[/code] if the node does not contain a known panel, or if there is an error.
func _parse_node(data: Variant, depth: int) -> DockableLayoutNode:
	if data is not Dictionary or depth > MAX_DEPTH:
		return _fail()
	if data.has("tabs"):
		var panel := DockableLayoutPanel.new()
		for panel_name in _parse_names(data["tabs"]):
			if panel_name in _used_names:
				return _fail()
			_used_names[panel_name] = true
			panel.push_name(panel_name)
		var current: Variant = data.get("current", "")
		if current is not String:
			return _fail()
		panel.current_tab = maxi(panel.find_name(current), 0)
		return null if panel.is_empty() else panel
	if data.get("split") is not String or data["split"] not in DIRECTIONS:
		return _fail()
	if not _is_number(data, "percent") or data["percent"] < 0.0 or data["percent"] > 1.0:
		return _fail()
	var first := _parse_node(data.get("first"), depth + 1)
	var second := _parse_node(data.get("second"), depth + 1)
	if not first or not second:
		return first if first else second
	var split := DockableLayoutSplit.new()
	split.direction = DIRECTIONS[data["split"]]
	split.percent = data["percent"]
	split.first = first
	split.second = second
	return split


func _parse_size_locks(data: Variant) -> void:
	if data is not Dictionary:
		_fail()
		return
	for panel_name in data:
		var size := _parse_vector(data[panel_name])
		if size.x < 0.0 or size.y < 0.0:
			_fail()
		elif panel_name in _known_names:
			layout.size_locks[panel_name] = size


func _parse_windows(data: Variant) -> void:
	if data is not Array:
		_fail()
		return
	var names_in_windows: Dictionary[String, bool] = {}
	for window_data: Variant in data:
		if window_data is not Dictionary or window_data.get("name") is not String:
			_fail()
			return
		var tabs := _parse_names(window_data.get("tabs", [window_data["name"]]))
		var window := {}
		for key in ["position", "size"]:
			if window_data.has(key):
				window[key] = Vector2i(_parse_vector(window_data[key]))
		if window.has("size") and (window["size"].x < 1 or window["size"].y < 1):
			_fail()
			return
		for panel_name in tabs:
			if panel_name in names_in_windows:
				_fail()
				return
			names_in_windows[panel_name] = true
		if tabs.is_empty() or window.is_empty():
			continue
		if tabs.size() > 1:
			window["tabs"] = tabs
		layout.windows[StringName(tabs[0])] = window


func _parse_tools(data: Variant) -> void:
	if data is not Dictionary:
		_fail()
		return
	var tool_names := PackedStringArray(Tools.tools.keys())
	for tool_name in _parse_names(data.get("order"), tool_names):
		if tool_name not in layout.tool_order:
			layout.tool_order.append(tool_name)
	for tool_name in _parse_names(data.get("hidden", []), tool_names):
		if tool_name not in layout.hidden_tools:
			layout.hidden_tools.append(tool_name)


## Returns the known names in an array. All others have to be strings too.
func _parse_names(data: Variant, known_names := _known_names) -> PackedStringArray:
	var names := PackedStringArray()
	if data is not Array:
		_fail()
		return names
	for panel_name: Variant in data:
		if panel_name is not String:
			_fail()
		elif panel_name in known_names:
			names.append(panel_name)
	return names


func _parse_vector(data: Variant) -> Vector2:
	if data is Array and data.size() == 2:
		if data.all(func(n): return n is float and is_finite(n) and absf(n) <= MAX_LENGTH):
			return Vector2(data[0], data[1])
	_fail()
	return Vector2.ONE


func _fail() -> DockableLayoutNode:
	error = "The file is damaged, or it is not a layout file."
	return null


static func _is_number(data: Dictionary, key: String) -> bool:
	return data.get(key) is float and is_finite(data[key])


static func _to_string_value(value: Variant) -> String:
	return String(value)


static func _node_to_data(node: DockableLayoutNode) -> Dictionary:
	if node is DockableLayoutSplit:
		return {
			"split": DIRECTIONS.find_key(node.direction),
			"percent": node.percent,
			"first": _node_to_data(node.first),
			"second": _node_to_data(node.second),
		}
	var data := {"tabs": Array(node.names)}
	if not node.names.is_empty():
		data["current"] = node.names[node.current_tab]
	return data


static func _get_leaves(node: DockableLayoutNode) -> Array[DockableLayoutPanel]:
	var leaves: Array[DockableLayoutPanel] = []
	if node is DockableLayoutSplit:
		leaves.append_array(_get_leaves(node.first))
		leaves.append_array(_get_leaves(node.second))
	elif node is DockableLayoutPanel:
		leaves.append(node)
	return leaves
