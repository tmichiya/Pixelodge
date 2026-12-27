class_name Edge3ShortcutProfile
## Creates a shortcut profile whose keys have been changed from the default ones.
##
## The default shortcuts are those of the manual of EDGE3. This profile shows how a user of EDGE3
## changed them, such as by moving between the layers and frames with W, A, S and D.

const PROFILE_NAME := "EDGE3 (customized)"
## The keys of the actions that are not the same as in the default profile.
const KEYS: Dictionary[StringName, Array] = {
	&"undo": ["Z", "Ctrl+Z"],
	&"redo": ["Ctrl+Y", "Ctrl+Shift+Z"],
	&"delete": ["Delete", "Shift+D"],
	&"zoom_in": ["Equal", "Kp Add"],
	&"zoom_out": ["Minus", "Kp Subtract"],
	&"left_colorpicker_tool": ["I"],
	&"left_paint_selection_tool": [],
	&"left_move_tool": ["V"],
	&"left_crop_tool": [],
	&"left_pencil_tool": ["B", "R"],
	&"left_spray_tool": [],
	&"left_spline_tool": [],
	&"left_gradient_tool": ["Shift+G"],
	&"left_ellipse_select_tool": [],
	&"left_polygon_select_tool": [],
	&"left_magic_wand_tool": ["Ctrl+W"],
	&"left_color_select_tool": [],
	&"close_project": [],
	&"new_group_layer": ["Alt+Shift+N"],
	&"go_to_next_layer": ["W"],
	&"go_to_previous_layer": ["S"],
	&"go_to_previous_frame": ["A"],
	&"go_to_next_frame": ["D"],
	&"clone_frame": [],
	&"save_file_copy": [],
	&"replace_color": ["Shift+R"],
	&"rotate_view_clockwise": [],
	&"toggle_auto_select_layer": ["Ctrl+F"],
	&"show_guides": [],
	&"flip_image_horizontally": ["Shift+H", "Shift+Q"],
	&"flip_image_vertically": ["Shift+V"],
	&"camera_left": [],
	&"camera_right": [],
	&"camera_up": [],
	&"camera_down": [],
	&"move_image_left": ["Left"],
	&"move_image_right": ["Right"],
	&"move_image_up": ["Up"],
	&"move_image_down": ["Down"],
	&"draw_snap_angle": ["Shift+Ctrl", "Ctrl+Shift"],
	&"shape_displace": [],
	&"shape_edit_unit_2": ["Alt"],
	&"transform_snap_grid": [],
	&"move_edit_unit_1": ["Ctrl"],
	&"move_edit_unit_2": ["Alt"],
}


static func create() -> ShortcutProfile:
	var profile := ShortcutProfile.new()
	profile.name = PROFILE_NAME
	profile.customizable = false
	# The events are not duplicated, since the profile only replaces them.
	profile.bindings = Keychain.DEFAULT_PROFILE.bindings.duplicate()
	for action in KEYS:
		var events := []
		for key: String in KEYS[action]:
			events.append(_create_key_event(key))
		# Only the keys are different, not the buttons of the mouse and of gamepads.
		if action in profile.bindings:
			var default_events: Array = profile.bindings[action]
			for event in default_events:
				if event != null and event is not InputEventKey:
					events.append(event)
		profile.bindings[action] = events
	return profile


static func _create_key_event(key: String) -> InputEventKey:
	var event := InputEventKey.new()
	var parts := key.split("+")
	event.keycode = OS.find_keycode_from_string(parts[-1])
	var modifiers := parts.slice(0, -1)
	event.alt_pressed = "Alt" in modifiers
	event.shift_pressed = "Shift" in modifiers
	if "Ctrl" in modifiers:
		event.command_or_control_autoremap = true
	return event
