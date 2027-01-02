# gdlint: ignore=max-public-methods
extends Node

## Emitted when the user has shown, hidden or moved the buttons of the tools.
signal tool_buttons_customized
signal tool_changed(tool_name: String, button: int)
signal picking_color_for_changed
signal color_changed(color_info: Dictionary, button: int)
@warning_ignore("unused_signal")
signal selected_tile_index_changed(tile_index: int)
signal config_changed(slot_idx: int, config: Dictionary)
@warning_ignore("unused_signal")
signal flip_rotated(flip_x: bool, flip_y: bool, transposed: bool)
signal options_reset

enum Dynamics { NONE, PRESSURE, VELOCITY }

const XY_LINE := Vector2(-0.70710677, 0.70710677)
const X_MINUS_Y_LINE := Vector2(0.70710677, 0.70710677)

var active_multi_state_tools := 0:
	set(value):
		active_multi_state_tools = clamp(value, 0, 2)
var active_button := -1
var edge3_pen := Edge3PenInput.new()
var mouse_controls := MouseControls.new()
## The mouse button whose color is changed by the color picker.
var picking_color_for := MOUSE_BUTTON_LEFT:
	set(value):
		if picking_color_for == value:
			return
		picking_color_for = value
		picking_color_for_changed.emit()
var horizontal_mirror := false
var vertical_mirror := false
var diagonal_xy_mirror := false
var diagonal_x_minus_y_mirror := false
## Makes the first point of lines, rectangles, ellipses and of selections with these shapes
## their center.
var draw_from_center := false
## Lines can only have steps that are equally long. See [EvenLine].
var straight_line_mode := false
var pixel_perfect := false
var alpha_locked := false
var hidden_area_lock := HiddenAreaLock.new()
var dithering := PenDithering.new()
var edit_unit := EditUnit.new()
var part_registration: PartRegistration
var prev_tool_names: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "",
	MOUSE_BUTTON_RIGHT: "",
}

# Dynamics
var stabilizer_enabled := false
var stabilizer_value := 16
var dynamics_alpha := Dynamics.NONE
var dynamics_size := Dynamics.NONE
var pen_pressure := 1.0
var pen_pressure_min := 0.2
var pen_pressure_max := 0.8
var pressure_buf := [0, 0]  # past pressure value buffer
var pen_inverted := false
var mouse_velocity := 0.0
var mouse_velocity_min_thres := 0.2
var mouse_velocity_max_thres := 0.8
var mouse_velocity_max := 1000.0
var alpha_min := 0.1
var alpha_max := 1.0
var brush_size_max_increment := 4

var tools: Dictionary[String, Tool] = {
	"RectSelect":
	Tool.new(
		"RectSelect",
		"Rectangular Selection",
		"rectangle_select",
		"res://src/Tools/SelectionTools/RectSelect.tscn"
	),
	"EllipseSelect":
	Tool.new(
		"EllipseSelect",
		"Elliptical Selection",
		"ellipse_select",
		"res://src/Tools/SelectionTools/EllipseSelect.tscn"
	),
	"PolygonSelect":
	Tool.new(
		"PolygonSelect",
		"Polygonal Selection",
		"polygon_select",
		"res://src/Tools/SelectionTools/PolygonSelect.tscn",
		[]
	),
	"ColorSelect":
	Tool.new(
		"ColorSelect",
		"Select By Color",
		"color_select",
		"res://src/Tools/SelectionTools/ColorSelect.tscn"
	),
	"MagicWand":
	Tool.new(
		"MagicWand", "Magic Wand", "magic_wand", "res://src/Tools/SelectionTools/MagicWand.tscn"
	),
	"Lasso":
	Tool.new(
		"Lasso", "Lasso / Free Select Tool", "lasso", "res://src/Tools/SelectionTools/Lasso.tscn"
	),
	"PaintSelect":
	Tool.new(
		"PaintSelect",
		"Select by Drawing",
		"paint_selection",
		"res://src/Tools/SelectionTools/PaintSelect.tscn"
	),
	"Crop": Tool.new("Crop", "Crop", "crop", "res://src/Tools/UtilityTools/CropTool.tscn", []),
	"Move":
	Tool.new(
		"Move",
		"Move",
		"move",
		"res://src/Tools/UtilityTools/Move.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.GROUP, Global.LayerTypes.TILEMAP]
	),
	"Zoom": Tool.new("Zoom", "Zoom", "zoom", "res://src/Tools/UtilityTools/Zoom.tscn"),
	"Pan": Tool.new("Pan", "Pan", "pan", "res://src/Tools/UtilityTools/Pan.tscn"),
	"Text":
	Tool.new(
		"Text",
		"Text",
		"text",
		"res://src/Tools/UtilityTools/Text.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"ColorPicker":
	Tool.new(
		"ColorPicker",
		"Color Picker",
		"colorpicker",
		"res://src/Tools/UtilityTools/ColorPicker.tscn",
		[]
	),
	"Pencil":
	Tool.new(
		"Pencil",
		"Pencil",
		"pencil",
		"res://src/Tools/DesignTools/Pencil.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP, Global.LayerTypes.THREE_D]
	),
	"Spray":
	Tool.new(
		"Spray",
		"Spray",
		"spray",
		"res://src/Tools/DesignTools/Spray.tscn",
		[Global.LayerTypes.PIXEL]
	),
	"Blur":
	Tool.new(
		"Blur",
		"Blur Tool",
		"blur",
		"res://src/Tools/DesignTools/Blur.tscn",
		[Global.LayerTypes.PIXEL]
	),
	"Eraser":
	Tool.new(
		"Eraser",
		"Eraser",
		"eraser",
		"res://src/Tools/DesignTools/Eraser.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"Bucket":
	Tool.new(
		"Bucket",
		"Bucket",
		"fill",
		"res://src/Tools/DesignTools/Bucket.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"Gradient":
	Tool.new(
		"Gradient",
		"Gradient",
		"gradient",
		"res://src/Tools/DesignTools/Gradient.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"Shading":
	Tool.new(
		"Shading",
		"Shading Tool",
		"shading",
		"res://src/Tools/DesignTools/Shading.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"LineTool":
	Tool.new(
		"LineTool",
		"Line Tool",
		"line",
		"res://src/Tools/DesignTools/LineTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"CurveTool":
	Tool.new(
		"CurveTool",
		"Curve Tool",
		"curve",
		"res://src/Tools/DesignTools/CurveTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"SplineTool":
	Tool.new(
		"SplineTool",
		"Spline Tool",
		"spline",
		"res://src/Tools/DesignTools/SplineTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"RectangleTool":
	Tool.new(
		"RectangleTool",
		"Rectangle Tool",
		"rectangle",
		"res://src/Tools/DesignTools/RectangleTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"EllipseTool":
	Tool.new(
		"EllipseTool",
		"Ellipse Tool",
		"ellipse",
		"res://src/Tools/DesignTools/EllipseTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"PolygonTool":
	Tool.new(
		"PolygonTool",
		"Polygon Tool",
		"polygon",
		"res://src/Tools/DesignTools/PolygonTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"IsometricBoxTool":
	Tool.new(
		"IsometricBoxTool",
		"Isometric Box Tool",
		"isometric_box",
		"res://src/Tools/DesignTools/IsometricBoxTool.tscn",
		[Global.LayerTypes.PIXEL, Global.LayerTypes.TILEMAP]
	),
	"3DShapeEdit":
	Tool.new(
		"3DShapeEdit",
		"3D Shape Edit",
		"3dshapeedit",
		"res://src/Tools/3DTools/3DShapeEdit.tscn",
		[Global.LayerTypes.THREE_D]
	),
	"TilesPropertyPainter":
	Tool.new(
		"TilesPropertyPainter",
		"Tiles Property Painter",
		"tilespropertypainter",
		"res://src/Tools/UtilityTools/TilePropertyPainter.tscn",
		[Global.LayerTypes.TILEMAP]
	)
}

## The button that started the current drag. Pressing the opposite button cancels the drag.
var _drag_button := -1
## [code]true[/code] after a drag has been canceled with the opposite mouse button.
## New drags are ignored until all of the buttons have been released.
var _ignore_until_release := false
var _tool_button_scene := preload("res://src/UI/ToolsPanel/ToolButton.tscn")
var _slots: Dictionary[MouseButton, Slot] = {}
var _panels: Dictionary[MouseButton, Control] = {}
var _curr_layer_type := Global.LayerTypes.PIXEL
var _left_tools_per_layer_type := {
	Global.LayerTypes.PIXEL: "Pencil",
	Global.LayerTypes.TILEMAP: "Pencil",
	Global.LayerTypes.THREE_D: "3DShapeEdit",
}
var _right_tools_per_layer_type := {
	Global.LayerTypes.PIXEL: "Eraser",
	Global.LayerTypes.TILEMAP: "Eraser",
	Global.LayerTypes.THREE_D: "Pan",
}
var _tool_buttons: Node
## The names of all tools. The hidden ones keep their place, in case that they are shown again.
var _tool_order: PackedStringArray = []
var _last_position := Vector2i(Vector2.INF)


class Tool:
	var name := ""
	var display_name := ""
	var scene_path: String
	var scene: PackedScene
	var icon: Texture2D
	var cursor_icon: Texture2D
	var shortcut := ""
	var layer_types: PackedInt32Array = []
	var extra_hint := ""
	var extra_shortcuts: PackedStringArray = []
	var is_hidden := false
	var button_node: BaseButton

	func _init(
		_name: String,
		_display_name: String,
		_shortcut: String,
		_scene_path: String,
		_layer_types: PackedInt32Array = [],
		_extra_hint := "",
		_extra_shortcuts: PackedStringArray = []
	) -> void:
		name = _name
		display_name = _display_name
		shortcut = _shortcut
		scene_path = _scene_path
		layer_types = _layer_types
		extra_hint = _extra_hint
		extra_shortcuts = _extra_shortcuts
		icon = _load_icon(name.to_lower())
		cursor_icon = _load_icon("cursors/" + name.to_lower())
		is_hidden = Global.config_cache.get_value("tools", "%s_hidden" % name, is_hidden)

	## Returns the translated name.
	func get_text() -> String:
		return ContextText.translate(display_name, ContextText.TOOL)

	## The icons of extensions can also be png files.
	func _load_icon(file_name: String) -> Texture2D:
		var path := "res://assets/graphics/tools/" + file_name
		var extension := ".svg" if ResourceLoader.exists(path + ".svg") else ".png"
		return load(path + extension)

	func instantiate_scene() -> Node:
		if not is_instance_valid(scene):
			scene = load(scene_path)
		return scene.instantiate()

	## The same content as [ToolTooltip], as a plain text.
	func generate_hint_tooltip() -> String:
		var name_line := PackedStringArray([get_text()])
		name_line.append_array(ToolHints.get_shortcuts(self))
		var hint := "  ".join(name_line)
		for line in ToolHints.get_lines(self):
			var input := line.input if line.keys.is_empty() else " / ".join(line.keys)
			hint += "\n" + (line.text if input.is_empty() else input + "  " + line.text)
		return hint

	func set_hidden_status(new_status: bool) -> void:
		is_hidden = new_status
		Global.config_cache.set_value("tools", "%s_hidden" % name, is_hidden)
		Global.config_cache.save(Global.CONFIG_PATH)


class Slot:
	var name: String
	var kname: String
	var tool_node: Node = null
	var button: int
	var color: Color

	func _init(slot_name: String) -> void:
		name = slot_name
		kname = name.replace(" ", "_").to_lower()


func _ready() -> void:
	options_reset.connect(reset_options)
	Global.cel_switched.connect(_cancel_edge3_pen)
	Global.project_about_to_switch.connect(_cancel_edge3_pen)
	Global.cel_switched.connect(_cel_switched)
	Global.single_tool_mode_changed.connect(_on_single_tool_mode_changed)
	_tool_buttons = Global.control.find_child("ToolButtons")
	for t in tools:
		add_tool_button(tools[t])
		var tool_shortcut: String = tools[t].shortcut
		var left_tool_shortcut := "left_%s_tool" % tool_shortcut
		if InputMap.has_action(left_tool_shortcut):
			Keychain.actions[left_tool_shortcut] = Keychain.InputAction.new("", "Left")
		var right_tool_shortcut := "right_%s_tool" % tool_shortcut
		if InputMap.has_action(right_tool_shortcut):
			Keychain.actions[right_tool_shortcut] = Keychain.InputAction.new("", "Right")
		var quick_tool_shortcut := "quick_%s_tool" % tool_shortcut
		if InputMap.has_action(quick_tool_shortcut):
			Keychain.actions[quick_tool_shortcut] = Keychain.InputAction.new("", "Quick tools")
	for action: StringName in _tool_buttons.FILLED_SHAPE_TOOLS:
		Keychain.actions[action] = Keychain.InputAction.new("", "Left")
	_sort_tools(Global.config_cache.get_value("toolbars", "tools", get_default_tool_order()))

	_slots[MOUSE_BUTTON_LEFT] = Slot.new("Left tool")
	_slots[MOUSE_BUTTON_RIGHT] = Slot.new("Right tool")
	_panels[MOUSE_BUTTON_LEFT] = Global.control.find_child("LeftPanelContainer", true, false)
	_panels[MOUSE_BUTTON_RIGHT] = Global.control.find_child("RightPanelContainer", true, false)

	var default_left_tool: String = _left_tools_per_layer_type[0]
	var default_right_tool: String = _right_tools_per_layer_type[0]
	var tool_name: String = Global.config_cache.get_value(
		_slots[MOUSE_BUTTON_LEFT].kname, "tool", default_left_tool
	)
	if not tool_name in tools or not is_tool_available(Global.LayerTypes.PIXEL, tools[tool_name]):
		tool_name = default_left_tool
	set_tool(tool_name, MOUSE_BUTTON_LEFT)
	tool_name = Global.config_cache.get_value(
		_slots[MOUSE_BUTTON_RIGHT].kname, "tool", default_right_tool
	)
	if not tool_name in tools or not is_tool_available(Global.LayerTypes.PIXEL, tools[tool_name]):
		tool_name = default_right_tool
	set_tool(tool_name, MOUSE_BUTTON_RIGHT)
	update_tool_buttons()

	horizontal_mirror = Global.config_cache.get_value("tools", "horizontal_mirror", false)
	vertical_mirror = Global.config_cache.get_value("tools", "vertical_mirror", false)
	diagonal_xy_mirror = Global.config_cache.get_value("tools", "diagonal_xy_mirror", false)
	diagonal_x_minus_y_mirror = Global.config_cache.get_value(
		"tools", "diagonal_x_minus_y_mirror", false
	)
	draw_from_center = Global.config_cache.get_value("tools", "draw_from_center", false)
	straight_line_mode = Global.config_cache.get_value("tools", "straight_line_mode", false)
	pixel_perfect = Global.config_cache.get_value("tools", "pixel_perfect", false)
	alpha_locked = Global.config_cache.get_value("tools", "alpha_locked", false)
	mouse_controls.load_config()
	edit_unit.load_config()
	dithering.load_config()
	hidden_area_lock.enabled = Global.config_cache.get_value("tools", "hidden_area_lock", false)

	# Await is necessary for the color picker nodes to update their color values
	await get_tree().process_frame
	var color_value: Color = Global.config_cache.get_value(
		_slots[MOUSE_BUTTON_LEFT].kname, "color", Color.BLACK
	)
	assign_color(color_value, MOUSE_BUTTON_LEFT, false)
	color_value = Global.config_cache.get_value(
		_slots[MOUSE_BUTTON_RIGHT].kname, "color", Color.WHITE
	)
	assign_color(color_value, MOUSE_BUTTON_RIGHT, false)
	update_tool_cursors()

	# Await is necessary to hide tools irrelevant to the current layer (That may have been
	# added by extensions), And to make sure projects loaded at startup have correct visible tools
	await get_tree().process_frame
	var layer := Global.current_project.layers[Global.current_project.current_layer]
	var layer_type := layer.get_layer_type()
	show_relevant_tools(layer_type)


func _input(event: InputEvent) -> void:
	edit_unit.handle_input(event)
	if event is InputEventKey and Global.is_writing_text():
		return
	if event.is_action_pressed("swap_tools"):
		swap_tools()
	if event.is_action_released("swap_tools") and Global.reset_swap_on_shortcut_release:
		swap_tools()


## Syncs the other tool using the config of tool located at [param from_idx].[br]
## NOTE: For optimization, if there is already a ready made config available, then we will use that
## instead of re-calculating the config, else we have no choice but to re-generate it
func attempt_config_share(from_idx: int, config: Dictionary = {}) -> void:
	if not Global.share_options_between_tools and not Global.single_tool_mode:
		return
	if _slots.is_empty():
		return
	if config.is_empty() and _slots[from_idx]:
		var from_slot: Slot = _slots.get(from_idx, null)
		if from_slot:
			var from_tool = from_slot.tool_node
			if from_tool.has_method("get_config"):
				config = from_tool.get_config()
	var target_slot: Slot = _slots.get(MOUSE_BUTTON_LEFT, null)
	if from_idx == MOUSE_BUTTON_LEFT:
		target_slot = _slots.get(MOUSE_BUTTON_RIGHT, null)
	if is_instance_valid(target_slot):
		if (
			target_slot.tool_node.has_method("set_config")
			and target_slot.tool_node.has_method("update_config")
		):
			target_slot.tool_node.set("is_syncing", true)
			target_slot.tool_node.set_config(config)
			target_slot.tool_node.update_config()
			target_slot.tool_node.set("is_syncing", false)


func reset_options() -> void:
	default_color()
	assign_tool(get_tool(MOUSE_BUTTON_LEFT).tool_node.name, MOUSE_BUTTON_LEFT, true)
	assign_tool(get_tool(MOUSE_BUTTON_RIGHT).tool_node.name, MOUSE_BUTTON_RIGHT, true)


func add_tool_button(t: Tool, insert_pos := -1) -> void:
	var tool_button: BaseButton = _tool_button_scene.instantiate()
	tool_button.name = t.name
	tool_button.get_node("BackgroundLeft").modulate = Global.left_tool_color
	tool_button.get_node("BackgroundRight").modulate = Global.right_tool_color
	tool_button.get_node("ToolIcon").texture = t.icon
	tool_button.get_node("ToolIcon").modulate = Global.modulate_icon_color
	tool_button.tooltip_text = t.generate_hint_tooltip()
	t.button_node = tool_button
	_tool_buttons.add_child(tool_button)
	if insert_pos > -1:
		_tool_order.insert(mini(insert_pos, _tool_order.size()), t.name)
	else:
		_tool_order.append(t.name)
	_arrange_tool_buttons()
	tool_button.pressed.connect(_tool_buttons._on_tool_pressed.bind(tool_button))


## Returns the names of all tools in the order that they have if it has not been customized.
func get_default_tool_order() -> PackedStringArray:
	var order := PackedStringArray()
	for tool_name in TopMenuContainer.TOOLS:
		if tool_name in tools:
			order.append(tool_name)
	for tool_name: String in tools:
		if not tool_name in order:
			order.append(tool_name)
	return order


## Returns the names of all tools, including the hidden ones, in the order that the user has chosen.
func get_tool_order() -> PackedStringArray:
	return _tool_order.duplicate()


## Only shows the tools in [param shown_tools], in this order. The others can still be used,
## see [HiddenToolsButton].
func customize_tools(shown_tools: PackedStringArray) -> void:
	if shown_tools.is_empty():
		return
	for tool_name in tools:
		if tools[tool_name].is_hidden == (tool_name in shown_tools):
			tools[tool_name].set_hidden_status(not tools[tool_name].is_hidden)
	_sort_tools(shown_tools)
	Global.config_cache.set_value("toolbars", "tools", get_tool_order())
	Global.config_cache.save(Global.CONFIG_PATH)
	update_tool_buttons()
	tool_buttons_customized.emit()


## Changes the order of all tools, and which ones are hidden, without choosing other tools.
## Names that do not exist are ignored, and tools that are not in [param order] come last.
func set_tool_buttons(order: PackedStringArray, hidden_tools: PackedStringArray) -> void:
	for t: Tool in tools.values():
		t.is_hidden = t.name in hidden_tools
	_sort_tools(order)
	if tools.values().all(func(t: Tool): return t.is_hidden):
		tools[_tool_order[0]].is_hidden = false
		_arrange_tool_buttons()
	for t: Tool in tools.values():
		Global.config_cache.set_value("tools", "%s_hidden" % t.name, t.is_hidden)
	Global.config_cache.set_value("toolbars", "tools", get_tool_order())
	Global.config_cache.save(Global.CONFIG_PATH)
	update_tool_buttons()


## Shows or hides the button of a tool. The last one that is shown cannot be hidden.
func set_tool_shown(tool_name: String, is_shown: bool) -> void:
	var t := tools[tool_name]
	if t.is_hidden != is_shown or is_last_shown_tool(tool_name):
		return
	t.set_hidden_status(not is_shown)
	_arrange_tool_buttons()
	update_tool_buttons()
	tool_buttons_customized.emit()


func is_last_shown_tool(tool_name: String) -> bool:
	return not tools.values().any(func(t: Tool): return not t.is_hidden and t.name != tool_name)


## Returns [code]true[/code] if there are tools without a button while a layer of this type is
## selected, because they are hidden or can not be used on it. [HiddenToolsPopup] lists them.
func has_unlisted_tools(layer_type: int = _curr_layer_type) -> bool:
	return tools.values().any(
		func(t: Tool): return t.is_hidden or not is_tool_available(layer_type, t)
	)


## Moves the tools in [param order] to the start. Other tools come after them.
func _sort_tools(order: PackedStringArray) -> void:
	var new_order := PackedStringArray()
	for tool_name in order + _tool_order:
		if tool_name in tools and not tool_name in new_order:
			new_order.append(tool_name)
	_tool_order = new_order
	_arrange_tool_buttons()


## The hidden tools come last, because their buttons are visible while they are in use.
func _arrange_tool_buttons() -> void:
	var index := 0
	for is_hidden: bool in [false, true]:
		for tool_name in _tool_order:
			if tools[tool_name].is_hidden == is_hidden:
				_tool_buttons.move_child(tools[tool_name].button_node, index)
				index += 1
	if _tool_buttons.is_node_ready():
		_tool_buttons.update_button_size()


func remove_tool(t: Tool) -> void:
	t.button_node.queue_free()
	tools.erase(t.name)
	_tool_order.erase(t.name)
	_arrange_tool_buttons()


func set_tool(tool_name: String, button: int) -> void:
	# To prevent any unintentional syncing, we will temporarily disconnect the signal
	if config_changed.is_connected(attempt_config_share):
		config_changed.disconnect(attempt_config_share)
	var slot: Slot = _slots[button]
	var panel: Node = _panels[button]
	var node: Node = tools[tool_name].instantiate_scene()
	var config_slot := MOUSE_BUTTON_LEFT if button == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_RIGHT
	if button == MOUSE_BUTTON_LEFT:  # As guides are only moved with left mouse
		if tool_name == "Pan":  # tool you want to give more access at guides
			Global.move_guides_on_canvas = true
		else:
			Global.move_guides_on_canvas = false
	node.name = tool_name
	node.tool_slot = slot
	slot.tool_node = node
	slot.button = button
	panel.add_child(slot.tool_node)

	if _curr_layer_type == Global.LayerTypes.GROUP:
		return
	if button == MOUSE_BUTTON_LEFT:
		_left_tools_per_layer_type[_curr_layer_type] = tool_name
	elif button == MOUSE_BUTTON_RIGHT:
		_right_tools_per_layer_type[_curr_layer_type] = tool_name

	# Wait for config to get loaded, then re-connect and sync
	await get_tree().process_frame
	if not config_changed.is_connected(attempt_config_share):
		config_changed.connect(attempt_config_share)
	attempt_config_share(config_slot)  # Sync it with the other tool
	tool_changed.emit(tool_name, button)


func get_tool(button: int) -> Slot:
	return _slots[button]


func assign_tool(tool_name: String, button: int, allow_refresh := false) -> void:
	if Global.single_tool_mode and button == MOUSE_BUTTON_LEFT:
		assign_tool(tool_name, MOUSE_BUTTON_RIGHT, allow_refresh)
	var slot := _slots[button]
	var panel := _panels[button]

	if slot.tool_node != null:
		if slot.tool_node.name == tool_name and not allow_refresh:
			return
		_cancel_edge3_pen()
		panel.remove_child(slot.tool_node)
		slot.tool_node.queue_free()

	set_tool(tool_name, button)
	update_tool_buttons()
	update_tool_cursors()
	Global.config_cache.set_value(slot.kname, "tool", tool_name)


func quick_assign_tool(tool_name: String, button: int, allow_refresh := false) -> void:
	if prev_tool_names[button].is_empty():
		prev_tool_names[button] = get_tool(button).tool_node.name
	assign_tool(tool_name, button, allow_refresh)


func quick_assign_tool_revert(button: int, allow_refresh := false) -> void:
	if not prev_tool_names[button].is_empty():
		assign_tool(prev_tool_names[button], button, allow_refresh)
	prev_tool_names[button] = ""


func revert_quick_tools() -> void:
	quick_assign_tool_revert(MOUSE_BUTTON_RIGHT)
	quick_assign_tool_revert(MOUSE_BUTTON_LEFT)


func default_color() -> void:
	assign_color(Color.BLACK, MOUSE_BUTTON_LEFT)
	assign_color(Color.WHITE, MOUSE_BUTTON_RIGHT)


func swap_color() -> void:
	var left := _slots[MOUSE_BUTTON_LEFT].color
	var right := _slots[MOUSE_BUTTON_RIGHT].color
	assign_color(right, MOUSE_BUTTON_LEFT, false)
	assign_color(left, MOUSE_BUTTON_RIGHT, false)


func swap_tools() -> void:
	if MOUSE_BUTTON_LEFT and MOUSE_BUTTON_RIGHT in _slots.keys():
		var left_slot: Slot = _slots[MOUSE_BUTTON_LEFT]
		var right_slot: Slot = _slots[MOUSE_BUTTON_RIGHT]
		if left_slot.tool_node:
			if (
				left_slot.tool_node.has_method("get_config")
				and right_slot.tool_node.has_method("get_config")
				and left_slot.tool_node.has_method("set_config")
				and right_slot.tool_node.has_method("set_config")
				and left_slot.tool_node.has_method("update_config")
				and right_slot.tool_node.has_method("update_config")
			):
				var left_name := left_slot.tool_node.name
				var right_name := right_slot.tool_node.name
				var left_config: Dictionary = left_slot.tool_node.get_config()
				var right_config: Dictionary = right_slot.tool_node.get_config()
				# Now interchange tools
				assign_tool(left_name, MOUSE_BUTTON_RIGHT)
				assign_tool(right_name, MOUSE_BUTTON_LEFT)
				_slots[MOUSE_BUTTON_LEFT].tool_node.set_config(right_config)
				_slots[MOUSE_BUTTON_RIGHT].tool_node.set_config(left_config)
				_slots[MOUSE_BUTTON_LEFT].tool_node.update_config()
				_slots[MOUSE_BUTTON_RIGHT].tool_node.update_config()
				if Global.swap_color_on_tool_swap:
					Tools.swap_color()


func assign_color(color: Color, button: int, change_alpha := true, index: int = -1) -> void:
	var c: Color = _slots[button].color
	# This was requested by Issue #54 on GitHub
	if color.a == 0 and change_alpha:
		if color.r != c.r or color.g != c.g or color.b != c.b:
			color.a = 1
	_slots[button].color = color
	Global.config_cache.set_value(_slots[button].kname, "color", color)
	var color_info := {"color": color, "index": index}
	color_changed.emit(color_info, button)


func get_assigned_color(button: int) -> Color:
	if !_slots.has(button):  # Failsafe
		return Color(0, 0, 0, 0)
	return _slots[button].color


func get_mirrored_positions(
	pos: Vector2i, project := Global.current_project, offset := 0
) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	if horizontal_mirror:
		var mirror_x := calculate_mirror_horizontal(pos, project, offset)
		positions.append(mirror_x)
		if vertical_mirror:
			positions.append(calculate_mirror_vertical(mirror_x, project, offset))
		else:
			if diagonal_xy_mirror:
				positions.append(calculate_mirror_diagonal(mirror_x, project))
			if diagonal_x_minus_y_mirror:
				positions.append(calculate_mirror_diagonal(mirror_x, project, true))
	if vertical_mirror:
		var mirror_y := calculate_mirror_vertical(pos, project, offset)
		positions.append(mirror_y)
		if diagonal_xy_mirror:
			positions.append(calculate_mirror_diagonal(mirror_y, project))
		if diagonal_x_minus_y_mirror:
			positions.append(calculate_mirror_diagonal(mirror_y, project, true))
	if diagonal_xy_mirror:
		var mirror_diagonal := calculate_mirror_diagonal(pos, project)
		positions.append(mirror_diagonal)
		if not horizontal_mirror and not vertical_mirror and diagonal_x_minus_y_mirror:
			positions.append(calculate_mirror_diagonal(mirror_diagonal, project, true))
	if diagonal_x_minus_y_mirror:
		positions.append(calculate_mirror_diagonal(pos, project, true))
	return positions


func calculate_mirror_horizontal(pos: Vector2i, project: Project, offset := 0) -> Vector2i:
	return Vector2i(project.x_symmetry_point - pos.x + offset, pos.y)


func calculate_mirror_vertical(pos: Vector2i, project: Project, offset := 0) -> Vector2i:
	return Vector2i(pos.x, project.y_symmetry_point - pos.y + offset)


func calculate_mirror_diagonal(pos: Vector2i, project: Project, flipped := false) -> Vector2i:
	var symmetry_point := project.x_minus_y_symmetry_point if flipped else project.xy_symmetry_point
	# Every pixel has to be rounded in the same direction, so avoid the errors of Vector2.reflect().
	if flipped:
		var distance := floori(symmetry_point.x - symmetry_point.y + 0.5)
		var distance_y := floori(symmetry_point.y - symmetry_point.x + 0.5)
		return Vector2i(pos.y + distance, pos.x + distance_y)
	var sum := floori(symmetry_point.x + symmetry_point.y - 0.5)
	return Vector2i(sum - pos.y, sum - pos.x)


func is_placing_tiles() -> bool:
	if Global.current_project.frames.size() == 0 or Global.current_project.layers.size() == 0:
		return false
	return Global.current_project.get_current_cel() is CelTileMap and TileSetPanel.placing_tiles


func selection_tool_has_selection() -> bool:
	if not Global.current_project.has_selection:
		return false
	for mouse_button in _slots:
		var slot := _slots[mouse_button]
		if slot.tool_node is BaseSelectionTool:
			return true
	return false


func _get_closest_point_to_grid(pos: Vector2, distance: float, grid_pos: Vector2) -> Vector2:
	# If the cursor is close to the start/origin of a grid cell, snap to that
	var snap_distance := distance * Vector2.ONE
	var closest_point := Vector2.INF
	var rect := Rect2()
	rect.position = pos - (snap_distance / 4.0)
	rect.end = pos + (snap_distance / 4.0)
	if rect.has_point(grid_pos):
		closest_point = grid_pos
		return closest_point
	# If the cursor is far from the grid cell origin but still close to a grid line
	# Look for a point close to a horizontal grid line
	var grid_start_hor := Vector2(0, grid_pos.y)
	var grid_end_hor := Vector2(Global.current_project.size.x, grid_pos.y)
	var closest_point_hor := get_closest_point_to_segment(
		pos, distance, grid_start_hor, grid_end_hor
	)
	# Look for a point close to a vertical grid line
	var grid_start_ver := Vector2(grid_pos.x, 0)
	var grid_end_ver := Vector2(grid_pos.x, Global.current_project.size.y)
	var closest_point_ver := get_closest_point_to_segment(
		pos, distance, grid_start_ver, grid_end_ver
	)
	# Snap to the closest point to the closest grid line
	var horizontal_distance := (closest_point_hor - pos).length()
	var vertical_distance := (closest_point_ver - pos).length()
	if horizontal_distance < vertical_distance:
		closest_point = closest_point_hor
	elif horizontal_distance > vertical_distance:
		closest_point = closest_point_ver
	elif horizontal_distance == vertical_distance and closest_point_hor != Vector2.INF:
		closest_point = grid_pos
	return closest_point


func get_closest_point_to_segment(
	pos: Vector2, distance: float, s1: Vector2, s2: Vector2
) -> Vector2:
	var test_line := (s2 - s1).rotated(deg_to_rad(90)).normalized()
	var from_a := pos - test_line * distance
	var from_b := pos + test_line * distance
	var closest_point := Vector2.INF
	if Geometry2D.segment_intersects_segment(from_a, from_b, s1, s2):
		closest_point = Geometry2D.get_closest_point_to_segment(pos, s1, s2)
	return closest_point


func snap_to_rectangular_grid_boundary(
	pos: Vector2, grid_size: Vector2i, grid_offset: Vector2, snapping_distance := 9999.0
) -> Vector2:
	## Get the closest grid intersection
	var grid_pos := (pos - grid_offset).snapped(grid_size)  # Get closest box without offset
	grid_pos += Vector2(grid_offset)  # apply offset
	## Get the point on boundary of grid box (that contains the intersection)
	var grid_point := _get_closest_point_to_grid(pos, snapping_distance, grid_pos)
	if grid_point != Vector2.INF:
		pos = grid_point.floor()
	return pos


func snap_to_rectangular_grid_center(
	pos: Vector2, grid_size: Vector2i, grid_offset: Vector2i, snapping_distance := 9999.0
) -> Vector2:
	var grid_center := pos.snapped(grid_size) + Vector2(grid_size / 2)

	# keeping grid_center as is would have been fine but this adds extra accuracy as to
	# which snap point (from the list below) is closest to mouse and occupy THAT point
	var t_l := grid_center + Vector2(-grid_size.x, -grid_size.y)
	var t_c := grid_center + Vector2(0, -grid_size.y)  # t_c is for "top centre" and so on...
	var t_r := grid_center + Vector2(grid_size.x, -grid_size.y)
	var m_l := grid_center + Vector2(-grid_size.x, 0)
	var m_c := grid_center
	var m_r := grid_center + Vector2(grid_size.x, 0)
	var b_l := grid_center + Vector2(-grid_size.x, grid_size.y)
	var b_c := grid_center + Vector2(0, grid_size.y)
	var b_r := grid_center + Vector2(grid_size.x, grid_size.y)
	var vec_arr: PackedVector2Array = [t_l, t_c, t_r, m_l, m_c, m_r, b_l, b_c, b_r]
	for vec in vec_arr:
		if vec.distance_to(pos) < grid_center.distance_to(pos):
			grid_center = vec

	grid_center += Vector2(grid_offset)
	if snapping_distance < 0:
		pos = grid_center.floor()
	else:
		if grid_center.distance_to(pos) <= snapping_distance:
			pos = grid_center.floor()
	return pos


func snap_to_guide(
	snap_to: Vector2, pos: Vector2, distance: float, s1: Vector2, s2: Vector2
) -> Vector2:
	var closest_point := Tools.get_closest_point_to_segment(pos, distance, s1, s2)
	if closest_point == Vector2.INF:  # Is not close to a guide
		return Vector2.INF
	# Snap to the closest guide
	if snap_to == Vector2.INF or (snap_to - pos).length() > (closest_point - pos).length():
		snap_to = closest_point

	return snap_to


func set_button_size(_button_size: int) -> void:
	if not is_instance_valid(_tool_buttons):
		await get_tree().process_frame
	_tool_buttons.update_button_size()


func update_tool_buttons() -> void:
	for tool_name in tools:
		var t := tools[tool_name]
		var child := t.button_node
		var left_background: NinePatchRect = child.get_node("BackgroundLeft")
		var right_background: NinePatchRect = child.get_node("BackgroundRight")
		var is_left_tool := _slots[MOUSE_BUTTON_LEFT].tool_node.name == child.name
		var is_right_tool := _slots[MOUSE_BUTTON_RIGHT].tool_node.name == child.name
		left_background.visible = is_left_tool
		if Global.single_tool_mode:
			right_background.visible = false
			left_background.anchor_right = 1.0
		else:
			right_background.visible = is_right_tool
			left_background.anchor_right = 0.5
		child.visible = can_use_tool(t) and (not t.is_hidden or is_left_tool or is_right_tool)
		child.queue_redraw()
	_tool_buttons.update_hidden_tools_button()


func update_hint_tooltips() -> void:
	for tool_name in tools:
		var t: Tool = tools[tool_name]
		t.button_node.tooltip_text = t.generate_hint_tooltip()


func update_tool_cursors() -> void:
	var left_tool: Tool = tools[_slots[MOUSE_BUTTON_LEFT].tool_node.name]
	Global.control.left_cursor.texture = left_tool.cursor_icon
	var right_tool: Tool = tools[_slots[MOUSE_BUTTON_RIGHT].tool_node.name]
	if edge3_pen.is_active() and not mouse_controls.uses_right_tool():
		right_tool = tools["ColorPicker"]
	Global.control.right_cursor.texture = right_tool.cursor_icon


func draw_indicator() -> void:
	if (
		Global.right_square_indicator_visible
		and not Global.single_tool_mode
		and (not edge3_pen.is_active() or mouse_controls.uses_right_tool())
	):
		_slots[MOUSE_BUTTON_RIGHT].tool_node.draw_indicator(false)
	if Global.left_square_indicator_visible:
		_slots[MOUSE_BUTTON_LEFT].tool_node.draw_indicator(true)


func draw_preview() -> void:
	_slots[MOUSE_BUTTON_LEFT].tool_node.draw_preview()
	_slots[MOUSE_BUTTON_RIGHT].tool_node.draw_preview()
	edge3_pen.draw_preview()


func handle_draw(position: Vector2i, event: InputEvent) -> void:
	if not Global.can_draw:
		return
	if event is InputEventMouse and not Global.draw_with_finger:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return

	# Cancel the tool if a gesture is detected,
	# or if we switched from a finger to a pen.
	if event is InputEventGesture or (event is InputEventMouseButton and event.canceled):
		cancel_active_tool()

	if is_instance_valid(part_registration) and part_registration.handle_input(position, event):
		return

	var button := edge3_pen.get_event_button(event)
	var is_pressed := event.is_pressed()
	if button != -1 and is_pressed:
		if _cancel_with_opposite_button(event, button):
			return
		if not is_dragging():
			hidden_area_lock.clear_cache()
			_drag_button = button
			var other_button := (
				MOUSE_BUTTON_RIGHT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_LEFT
			)
			if _slots[other_button].tool_node.handle_opposite_click():
				ignore_until_release()
				return
		if button == MOUSE_BUTTON_LEFT and CanvasCamera.is_pan_key_pressed():
			return  # The drag moves the canvas instead.

	var draw_pos := position
	# The combinations of the pencil can be changed in the settings of the mouse.
	var is_pen_click := button == MOUSE_BUTTON_LEFT and edge3_pen.is_active()
	if is_pen_click and mouse_controls.get_left_click_action() != -1:
		pass
	elif Input.is_action_pressed(&"change_layer_automatically", true):
		if event.is_action(&"activate_left_tool"):
			if _slots[MOUSE_BUTTON_LEFT].tool_node is not BaseSelectionTool:
				change_layer_automatically(draw_pos)
				return
		elif event.is_action(&"activate_right_tool"):
			if _slots[MOUSE_BUTTON_RIGHT].tool_node is not BaseSelectionTool:
				change_layer_automatically(draw_pos)
				return

	elif button == MOUSE_BUTTON_LEFT and is_pressed and active_button == -1:
		if mouse_controls.should_select_layer(_slots[MOUSE_BUTTON_LEFT].tool_node):
			change_layer_automatically(draw_pos)
			return

	if button != -1 and edge3_pen.handle_button(button, is_pressed, draw_pos):
		return
	if button != -1:
		if is_pressed and active_button == -1:
			if button == MOUSE_BUTTON_LEFT:
				active_button = MOUSE_BUTTON_RIGHT if pen_inverted else MOUSE_BUTTON_LEFT
			elif not pen_inverted:
				active_button = MOUSE_BUTTON_RIGHT
			if active_button != -1:
				_slots[active_button].tool_node.draw_start(draw_pos)
		elif not is_pressed and active_button != -1:
			if active_button == MOUSE_BUTTON_RIGHT or button == MOUSE_BUTTON_LEFT:
				_slots[active_button].tool_node.draw_end(draw_pos)
				active_button = -1

	if event is InputEventMouseMotion:
		pen_pressure = event.pressure
		# Workaround https://github.com/godotengine/godot/issues/53033#issuecomment-930409407
		# If a pressure value of 1 is encountered, "correct" the value by
		# extrapolating from the delta of the past two values. This will
		# correct the jumping to 1 error while also allowing values that
		# are "supposed" to be 1.
		if pen_pressure == 1 && pressure_buf[0] != 0:
			pen_pressure = minf(1, pressure_buf[0] + pressure_buf[0] - pressure_buf[1])
		pressure_buf.pop_back()
		pressure_buf.push_front(pen_pressure)
		pen_pressure = remap(pen_pressure, pen_pressure_min, pen_pressure_max, 0.0, 1.0)
		pen_pressure = clampf(pen_pressure, 0.0, 1.0)

		pen_inverted = event.pen_inverted
		mouse_velocity = event.velocity.length() / mouse_velocity_max
		mouse_velocity = remap(
			mouse_velocity, mouse_velocity_min_thres, mouse_velocity_max_thres, 0.0, 1.0
		)
		mouse_velocity = clampf(mouse_velocity, 0.0, 1.0)
		if dynamics_alpha != Dynamics.PRESSURE and dynamics_size != Dynamics.PRESSURE:
			pen_pressure = 1.0
		if dynamics_alpha != Dynamics.VELOCITY and dynamics_size != Dynamics.VELOCITY:
			mouse_velocity = 1.0
		if active_button == -1:  # there is no meaning of velocity without an active tool
			mouse_velocity = 0.0
		edge3_pen.handle_motion()
		if not position == _last_position:
			_last_position = position
			_slots[MOUSE_BUTTON_LEFT].tool_node.cursor_move(position)
			_slots[MOUSE_BUTTON_RIGHT].tool_node.cursor_move(position)
			if active_button != -1 and not edge3_pen.handle_move(draw_pos):
				_slots[active_button].tool_node.draw_move(draw_pos)

	var project := Global.current_project
	var parts: PackedStringArray = [
		"⛶ %s×%s" % [project.size.x, project.size.y],
		"✛ %s, %s" % [position.x, position.y],
	]
	var block_index := edit_unit.get_block_index(position)
	if block_index >= 0:
		parts.append("▦ %s" % block_index)
	for mouse_button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var cursor_text: String = _slots[mouse_button].tool_node.cursor_text
		if not cursor_text.is_empty():
			parts.append(cursor_text)

	Global.on_cursor_position_text_changed.emit("    ".join(parts))


## Cancels the current drag, if there is any, and restores the state from before it started.
func cancel_active_tool() -> void:
	edge3_pen.cancel()
	if active_button == -1:
		return
	_slots[active_button].tool_node.cancel_tool()
	active_button = -1
	# The canvas only updates itself after the mouse events that it handles.
	Global.canvas.update_selected_cels_textures()
	Global.canvas.queue_redraw()


## Ignores new tool activations until all of the tool buttons have been released.
func ignore_until_release() -> void:
	_ignore_until_release = true


func is_dragging() -> bool:
	return active_button != -1 or edge3_pen.is_busy()


## Cancels the current drag if [param button], which just got pressed, is not the one that
## started the drag. Returns [code]true[/code] if [param event] has been consumed.
func _cancel_with_opposite_button(event: InputEvent, button: int) -> bool:
	if _ignore_until_release:
		var is_left_event := event.is_action(&"activate_left_tool")
		var other := &"activate_right_tool" if is_left_event else &"activate_left_tool"
		if Input.is_action_pressed(other):
			return true
		_ignore_until_release = false
	if not Global.cancel_drag_with_opposite_button or not is_dragging():
		return false
	if button == _drag_button:
		return false
	cancel_active_tool()
	ignore_until_release()
	return true


## Cancels operations that should not continue on another tool, cel or project.
func _cancel_edge3_pen() -> void:
	if edge3_pen.is_busy():
		cancel_active_tool()


## The key changes to the other way of drawing while [param is_key_held] is [code]true[/code].
func is_drawing_from_center(is_key_held := Input.is_action_pressed(&"shape_center")) -> bool:
	return draw_from_center != is_key_held


## Returns [code]true[/code] if [member alpha_locked] is [code]true[/code]
## and the [param image]'s pixel at [param position] is transparent.
func check_alpha_lock(image: Image, position: Vector2i) -> bool:
	return alpha_locked and is_zero_approx(image.get_pixelv(position).a)


func get_alpha_dynamic(strength := 1.0) -> float:
	if dynamics_alpha == Dynamics.PRESSURE:
		strength *= lerpf(alpha_min, alpha_max, pen_pressure)
	elif dynamics_alpha == Dynamics.VELOCITY:
		strength *= lerpf(alpha_min, alpha_max, mouse_velocity)
	return strength


func _cel_switched() -> void:
	var layer := Global.current_project.layers[Global.current_project.current_layer]
	var layer_type := layer.get_layer_type()
	# Do not make any changes when its the same type of layer, or an audio layer
	if layer_type == _curr_layer_type or layer_type in [Global.LayerTypes.AUDIO]:
		return
	quick_assign_tool_revert(MOUSE_BUTTON_RIGHT)
	quick_assign_tool_revert(MOUSE_BUTTON_LEFT)
	show_relevant_tools(layer_type)


func show_relevant_tools(layer_type: Global.LayerTypes) -> void:
	var fallback_available_tool := ""
	for tool_name in _tool_order:
		var t := tools[tool_name]
		if not is_tool_available(layer_type, t):
			continue
		if not t.is_hidden or fallback_available_tool.is_empty():
			fallback_available_tool = tool_name

	# Assign new tools if the layer type has changed
	_curr_layer_type = layer_type
	var tools_per_layer_type: Dictionary[MouseButton, Dictionary] = {
		MOUSE_BUTTON_LEFT: _left_tools_per_layer_type,
		MOUSE_BUTTON_RIGHT: _right_tools_per_layer_type,
	}
	for button in tools_per_layer_type:
		if layer_type == Global.LayerTypes.GROUP and _can_move_folders(_slots[button].tool_node):
			continue
		assign_tool(tools_per_layer_type[button].get(layer_type, fallback_available_tool), button)
	update_tool_buttons()
	_tool_buttons.hidden_tools_button.refresh_popup()


## These tools are kept when a folder gets selected, because they move the layers inside of it.
func _can_move_folders(tool_node: Node) -> bool:
	return (
		is_instance_valid(tool_node)
		and (tool_node.name == "Move" or tool_node is BaseSelectionTool)
	)


## Returns [code]true[/code] if the tool can be used on layers of this type, even if it is hidden.
func is_tool_available(layer_type: int, t: Tool) -> bool:
	return t.layer_types.is_empty() or layer_type in t.layer_types


## Returns [code]true[/code] if the tool can be used on the current layer, even if it is hidden.
func can_use_tool(t: Tool) -> bool:
	return is_tool_available(_curr_layer_type, t)


func _on_single_tool_mode_changed(mode: bool) -> void:
	_tool_buttons.update_button_size()
	if mode:
		assign_tool(get_tool(MOUSE_BUTTON_LEFT).tool_node.name, MOUSE_BUTTON_RIGHT, true)
	else:
		update_tool_buttons()


## Selects the topmost visible layer that has a color at [param pos], if there is any.
func change_layer_automatically(pos: Vector2i) -> void:
	var project := Global.current_project
	pos = project.tiles.get_canon_position(pos)
	if pos.x < 0 or pos.y < 0:
		return
	if pos.x > project.size.x - 1 or pos.y > project.size.y - 1:
		return
	var curr_frame := project.frames[project.current_frame]
	for layer in project.layers.size():
		var layer_index := (project.layers.size() - 1) - layer
		if project.layers[layer_index].is_visible_in_hierarchy():
			var cel := curr_frame.cels[layer_index]
			var image := cel.get_image()
			if image == null or _is_transparent_in_hierarchy(cel, project.layers[layer_index]):
				continue
			var cel_rect := cel.get_cel_rect()
			if not cel_rect.has_point(pos):
				continue
			var local_pos := Vector2i(pos) - cel.offset
			var color := image.get_pixelv(local_pos)
			if not is_zero_approx(color.a):
				# Change layer.
				project.selected_cels.clear()
				var frame_layer := [project.current_frame, layer_index]
				if !project.selected_cels.has(frame_layer):
					project.selected_cels.append(frame_layer)

				project.change_cel(-1, layer_index)
				break


func _is_transparent_in_hierarchy(cel: BaseCel, layer: BaseLayer) -> bool:
	if is_zero_approx(cel.get_final_opacity(layer)):
		return true
	var frame := layer.project.frames[layer.project.current_frame]
	for group in layer.get_ancestors():
		if is_zero_approx(frame.cels[group.index].get_final_opacity(group)):
			return true
	return false
