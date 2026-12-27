class_name Edge3KeysFile
## Reads and writes the keyboard shortcut files (.edg3keys) of EDGE3.
##
## The names of the commands and modifiers are the ones that are in such files. A file that has been
## imported is kept inside of the profile, so that everything that does not exist here
## is still there when the profile is exported again.

const COMMANDS: Dictionary[String, StringName] = {
	"FileNew": &"new_file",
	"FileOpen": &"open_file",
	"FileSave": &"save_file",
	"FileSaveAs": &"save_file_as",
	"Undo": &"undo",
	"Redo": &"redo",
	"EditSessionCommit": &"transformation_confirm",
	"EditSessionCancel": &"transformation_cancel",
	"EditCut": &"cut",
	"EditCopy": &"copy",
	"EditPaste": &"paste",
	"EditPasteToNewWindow": &"paste_in_new_window",
	"EditDelete": &"delete",
	"ZoomLevel_1": &"zoom_100",
	"ImageToolZoom": &"left_zoom_tool",
	"ImageToolHand": &"left_pan_tool",
	"ImageToolEyedropper": &"left_colorpicker_tool",
	"ImageToolMove": &"left_move_tool",
	"ImageToolDrawPen": &"left_pencil_tool",
	"ImageToolDrawEraser": &"left_eraser_tool",
	"ImageToolDrawLine": &"left_line_tool",
	"ImageToolDrawRectangle": &"left_rectangle_tool",
	"ImageToolDrawFilledRectangle": &"left_filled_rectangle_tool",
	"ImageToolDrawEllipse": &"left_ellipse_tool",
	"ImageToolDrawFilledEllipse": &"left_filled_ellipse_tool",
	"ImageToolDrawPolygon": &"left_polygon_tool",
	"ImageToolDrawFilledPolygon": &"left_filled_polygon_tool",
	"ImageToolDrawBezierCurve": &"left_curve_tool",
	"ImageToolDrawText": &"left_text_tool",
	"ImageToolDrawBucket": &"left_fill_tool",
	"ImageToolGradient": &"left_gradient_tool",
	"ImageToolSelectRectangle": &"left_rectangle_select_tool",
	"ImageToolSelectLasso": &"left_lasso_tool",
	"ImageToolSelectMagicWand": &"left_magic_wand_tool",
	"ImageToolOptionAutoSelectLayer": &"toggle_auto_select_layer",
	"ProjectCrop": &"crop_to_selection",
	"ImageMove1DotUp": &"move_image_up",
	"ImageMove1DotDown": &"move_image_down",
	"ImageMove1DotLeft": &"move_image_left",
	"ImageMove1DotRight": &"move_image_right",
	"ImageFlipHorizontal": &"flip_image_horizontally",
	"ImageFlipVertical": &"flip_image_vertically",
	"ImageColorReplace": &"replace_color",
	"ImageOutline": &"outline",
	"LayerAddImage": &"new_layer",
	"LayerAddGroup": &"new_group_layer",
	"LayerSelectAbove": &"go_to_next_layer",
	"LayerSelectBelow": &"go_to_previous_layer",
	"LayerMergeDown": &"merge_down_layer",
	"FrameAdd": &"add_frame",
	"FrameAddEmpty": &"add_empty_frame",
	"FramePlaybackToggle": &"play_forward",
	"FrameSelectFirst": &"go_to_first_frame",
	"FrameSelectPrev": &"go_to_previous_frame",
	"FrameSelectNext": &"go_to_next_frame",
	"SelectionSelectAll": &"select_all",
	"SelectionSelectOpaquePixels": &"select_opaque_pixels",
	"SelectionInvert": &"invert_selection",
	"SelectionDeselect": &"clear_selection",
	"WindowNext": &"next_project",
	"WindowPrevious": &"previous_project",
	"Manual": &"open_docs",
}
## Some actions belong to several modifiers of EDGE3. The first one decides which keys they get.
const TOOL_MODIFIERS: Dictionary[String, StringName] = {
	"PenLine": &"draw_create_line",
	"PenLineSnap": &"draw_snap_angle",
	"PenBucket": &"draw_fill_area",
	"BucketContiguous": &"change_tool_mode",
	"MovingSelectionLockAxis": &"transform_snap_axis",
	"ImageMoveLockAxis": &"transform_snap_axis",
	"ShapeAspectRatioSnap": &"shape_perfect",
	"ResizingSelectionAspectRatioSnap": &"shape_perfect",
	"ShapeFromCenter": &"shape_center",
	"ShapeEditUnit1": &"shape_edit_unit_1",
	"ShapeEditUnit2": &"shape_edit_unit_2",
	"MovingSelectionEditUnit1": &"move_edit_unit_1",
	"MovingSelectionEditUnit2": &"move_edit_unit_2",
	"RotatingSelectionAngleSnap": &"rotation_snap_90",
	"RotatingSelectionAngleIntegerSnap": &"rotation_snap_1",
	"DragDuplicate": &"drag_duplicate",
	"FrameDuplicateShare": &"drag_duplicate_linked",
	"SelectModeAdd": &"selection_add",
	"SelectModeSubtract": &"selection_subtract",
	"SelectModeIntersect": &"selection_intersect",
	"SelectModeMoveEdges": &"transform_move_selection_only",
	"SelectModeDuplicate": &"transform_copy_selection_content",
}
## Actions EDGE3 does not have, which are used at the same time as some of its modifiers.
## They lose the keys that a file gives to one of those.
const OTHER_MODIFIERS: Dictionary[StringName, Array] = {
	&"shape_displace": [&"shape_edit_unit_1", &"shape_edit_unit_2"],
	&"transform_snap_grid": [&"move_edit_unit_1", &"move_edit_unit_2", &"transform_snap_axis"],
	&"rotation_snap_22": [&"rotation_snap_90", &"rotation_snap_1"],
	&"drag_swap": [&"drag_duplicate", &"drag_duplicate_linked"],
}
## The keys whose names are not the same as those of Godot.
const KEY_NAMES: Dictionary[String, Key] = {
	"Del": KEY_DELETE,
	"Esc": KEY_ESCAPE,
	"Enter": KEY_ENTER,
	"Num'/'": KEY_KP_DIVIDE,
	"Num'*'": KEY_KP_MULTIPLY,
	"Num'-'": KEY_KP_SUBTRACT,
	"Num'+'": KEY_KP_ADD,
	"Num'.'": KEY_KP_PERIOD,
}
const MODIFIER_NAMES: PackedStringArray = ["Ctrl", "Shift", "Alt"]
const MODIFIER_KEYS: Array[Key] = [KEY_CTRL, KEY_SHIFT, KEY_ALT]


## Returns the content of a file, or an empty [Dictionary] if it is not a valid one.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()  # Unlike parse_string(), this does not print an error.
	if json.parse(text) != OK:
		return {}
	var data = _restore_integers(json.data)
	if data is not Dictionary:
		return {}
	var bindings := _get_list(data, "shortcuts", "bindings")
	var modifiers := _get_list(data, "toolModifiers", "toolModifiers")
	return {} if bindings.is_empty() and modifiers.is_empty() else data


## Creates a profile with the keys of [param data]. All other actions have their default keys,
## unless a command of the file uses the same one.
static func create_profile(data: Dictionary, profile_name: String) -> ShortcutProfile:
	var profile := ShortcutProfile.new()
	profile.name = profile_name
	profile.edge3_keys = to_text(data)
	profile.bindings = Keychain.DEFAULT_PROFILE.bindings.duplicate(true)
	var imported := _read_events(data)
	var used_keys: Dictionary[int, bool] = {}
	for action in imported:
		for event in imported[action]:
			if event.keycode not in MODIFIER_KEYS:
				used_keys[event.get_keycode_with_modifiers()] = true
	for action in profile.bindings:
		if action in imported or action.begins_with("ui_") or not _is_global(action):
			continue
		profile.bindings[action] = profile.bindings[action].filter(
			func(event: InputEvent) -> bool: return not _get_key_code(event) in used_keys
		)
	for action in OTHER_MODIFIERS:
		var codes := []
		for imported_action in OTHER_MODIFIERS[action]:
			codes.append_array(_get_key_codes(imported.get(imported_action, [])))
		profile.bindings[action] = profile.bindings.get(action, []).filter(
			func(event: InputEvent) -> bool: return not _get_key_code(event) in codes
		)
	for action in imported:
		var other_events: Array = profile.bindings.get(action, []).filter(
			func(event: InputEvent) -> bool: return event != null and event is not InputEventKey
		)
		profile.bindings[action] = imported[action] + other_events
	return profile


## Returns the text of a file with the keys of [param profile].
static func export_profile(profile: ShortcutProfile) -> String:
	var data := parse(profile.edge3_keys)
	# If the file did not contain a modifier, it only has to be written if it has been changed.
	var other_events: Dictionary = Keychain.DEFAULT_PROFILE.bindings
	if data.is_empty():
		other_events = {}
		data = {
			"schemaVersion": 1,
			"shortcuts": {"bindings": [], "schemaVersion": 1},
			"toolModifiers": {"schemaVersion": 1, "toolModifiers": []}
		}
	var saved_events := _read_events(data)
	var bindings := _get_list(data, "shortcuts", "bindings")
	for command in COMMANDS:
		var events: Array = profile.bindings.get(COMMANDS[command], [])
		if _is_same(events, saved_events.get(COMMANDS[command], [])):
			continue
		_replace_entries(bindings, "command", command, _get_bindings(command, events))
	var modifiers := _get_list(data, "toolModifiers", "toolModifiers")
	for id in TOOL_MODIFIERS:
		var action := TOOL_MODIFIERS[id]
		var events: Array = profile.bindings.get(action, [])
		var old_events = saved_events.get(action, other_events.get(action))
		if old_events != null and _is_same(events, old_events):
			continue
		var entry := {"id": id, "modifiers": _get_combinations(events)}
		_replace_entries(modifiers, "id", id, [entry])
	return to_text(data)


static func to_text(data: Dictionary) -> String:
	return JSON.stringify(data, "", false)


## Returns the commands and modifiers of [param data] that do not exist here,
## or whose key is unknown.
static func get_unsupported(data: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	for binding in _get_list(data, "shortcuts", "bindings"):
		var command := str(binding.get("command", ""))
		if not command in COMMANDS or _create_event(binding) == null:
			if not command in names:
				names.append(command)
	for modifier in _get_list(data, "toolModifiers", "toolModifiers"):
		if not modifier.get("id", "") in TOOL_MODIFIERS:
			names.append(str(modifier.get("id", "")))
	return names


## Returns the events of all actions that are in [param data].
static func _read_events(data: Dictionary) -> Dictionary[StringName, Array]:
	var events: Dictionary[StringName, Array] = {}
	for command in COMMANDS:  # A command that is not in the file does not have a key.
		events[COMMANDS[command]] = []
	for binding in _get_list(data, "shortcuts", "bindings"):
		var event := _create_event(binding)
		if event and binding.get("command", "") in COMMANDS:
			events[COMMANDS[binding.command]].append(event)
	var modifiers: Dictionary[String, Array] = {}
	for modifier in _get_list(data, "toolModifiers", "toolModifiers"):
		if modifier.get("modifiers") is Array:
			modifiers[str(modifier.get("id", ""))] = modifier.modifiers
	for id in TOOL_MODIFIERS:
		if id in modifiers and not TOOL_MODIFIERS[id] in events:
			var modifier_events := []
			for combination in modifiers[id]:
				modifier_events.append_array(_create_modifier_events(str(combination)))
			events[TOOL_MODIFIERS[id]] = modifier_events
	return events


static func _create_event(binding: Dictionary) -> InputEventKey:
	var key_name := str(binding.get("key", ""))
	var key: Key = KEY_NAMES.get(key_name, KEY_NONE)
	if key == KEY_NONE:
		key = OS.find_keycode_from_string(key_name)
	if key == KEY_NONE:
		return null
	return _create_key_event(key, str(binding.get("modifier", "")).split("+", false))


## Pressing several modifiers creates an event for the one that is pressed last.
static func _create_modifier_events(combination: String) -> Array[InputEventKey]:
	var events: Array[InputEventKey] = []
	var names := combination.split("+", false)
	for key_name in names:
		if key_name == "Space":
			events.append(_create_key_event(KEY_SPACE, names))
		elif key_name in MODIFIER_NAMES:
			var others := names.duplicate()
			others.remove_at(others.find(key_name))
			var key := MODIFIER_KEYS[MODIFIER_NAMES.find(key_name)]
			if not "Space" in names:
				events.append(_create_key_event(key, others))
	return events


static func _create_key_event(key: Key, modifiers: PackedStringArray) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.shift_pressed = "Shift" in modifiers
	event.alt_pressed = "Alt" in modifiers
	if "Ctrl" in modifiers:
		event.command_or_control_autoremap = true
	return event


static func _get_bindings(command: String, events: Array) -> Array:
	var bindings := []
	for event in events:
		if event is not InputEventKey:
			continue
		var key_name := _get_key_name(event.keycode if event.keycode else event.physical_keycode)
		if key_name.is_empty():
			continue
		var binding := {
			"command": command, "key": key_name, "modifier": "+".join(_get_modifier_names(event))
		}
		if not binding in bindings:
			bindings.append(binding)
	return bindings


static func _get_combinations(events: Array) -> Array:
	var combinations := []
	for event in events:
		if event is not InputEventKey:
			continue
		var key: Key = event.keycode if event.keycode else event.physical_keycode
		var names := _get_modifier_names(event)
		if key == KEY_SPACE:
			names.append("Space")
		elif key not in MODIFIER_KEYS:
			continue
		var text := "+".join(names)
		if not text in combinations:
			combinations.append(text)
	return combinations


static func _get_modifier_names(event: InputEventKey) -> PackedStringArray:
	var key: Key = event.keycode if event.keycode else event.physical_keycode
	var pressed: Array[bool] = [
		event.is_command_or_control_pressed() or key == KEY_CTRL,
		event.shift_pressed or key == KEY_SHIFT,
		event.alt_pressed or key == KEY_ALT
	]
	var names := PackedStringArray()
	for i in MODIFIER_NAMES.size():
		if pressed[i]:
			names.append(MODIFIER_NAMES[i])
	return names


## Returns an empty text if the name in a file of EDGE3 is not known.
static func _get_key_name(key: Key) -> String:
	var known_name = KEY_NAMES.find_key(key)
	if known_name != null:
		return known_name
	var is_letter_or_digit := (key >= KEY_A and key <= KEY_Z) or (key >= KEY_0 and key <= KEY_9)
	var is_function_key := key >= KEY_F1 and key <= KEY_F12
	if is_letter_or_digit or is_function_key:
		return OS.get_keycode_string(key)
	if key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_TAB]:
		return OS.get_keycode_string(key)
	return ""


## Puts [param new_entries] where the first entry with the same name has been.
static func _replace_entries(
	entries: Array, name_key: String, entry_name: String, new_entries: Array
) -> void:
	var index := entries.size()
	for i in range(entries.size() - 1, -1, -1):
		if entries[i] is Dictionary and entries[i].get(name_key) == entry_name:
			entries.remove_at(i)
			index = i
	for i in new_entries.size():
		entries.insert(index + i, new_entries[i])


static func _is_same(events_a: Array, events_b: Array) -> bool:
	return _get_key_codes(events_a) == _get_key_codes(events_b)


static func _get_key_codes(events: Array) -> Array:
	var codes := events.map(_get_key_code).filter(func(code: int) -> bool: return code != KEY_NONE)
	codes.sort()
	return codes


static func _get_key_code(event: InputEvent) -> int:
	if event is not InputEventKey:
		return KEY_NONE
	var code: int = event.get_keycode_with_modifiers()
	return code if event.keycode else event.get_physical_keycode_with_modifiers()


## The actions that are not global only work in some places, so they can have the same keys.
static func _is_global(action: StringName) -> bool:
	return not action in Keychain.actions or Keychain.actions[action].global


static func _get_list(data: Dictionary, section: String, list: String) -> Array:
	var values = data.get(section)
	if values is Dictionary and values.get(list) is Array:
		for value in values[list]:
			if value is not Dictionary:
				return []
		return values[list]
	return []


## All numbers of a JSON text are read as [float]s, but would be written as "1.0" instead of "1".
static func _restore_integers(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(_restore_integers)
	if value is Dictionary:
		for key in value:
			value[key] = _restore_integers(value[key])
	return value
