class_name MainToolbar
extends PanelContainer
## A row of buttons below the main menu, that run commands of the menus.
## Which ones are shown, and in which order, can be changed with [ToolbarDialog].

signal items_changed

const SEPARATOR := "|"
const ZOOM_LEVEL := "zoom_level"  ## The button that shows the zoom level and a list of others.
const BRUSH_SIZE := "brush_size"  ## The [BrushSizeField].
const SPACE := ">"  ## Moves the items after it to the right end.
const DEFAULT_ITEMS: PackedStringArray = [
	BRUSH_SIZE,
	SEPARATOR,
	"mouse_controls",
	SEPARATOR,
	"new_file",
	"open_file",
	"save_file",
	SEPARATOR,
	"undo",
	"redo",
	SEPARATOR,
	"cut",
	"copy",
	"paste",
	SEPARATOR,
	"zoom_in",
	"zoom_out",
	ZOOM_LEVEL,
	SEPARATOR,
	"onion_skinning_toggle",
	"show_grid",
	"mirror_view",
	"flip_view_vertically",
	"rotate_view_counterclockwise",
	"rotate_view_clockwise",
	"tile_horizontally",
	"tile_vertically",
	SEPARATOR,
	"horizontal_mirror",
	"vertical_mirror",
	"diagonal_xy_mirror",
	"diagonal_x_minus_y_mirror",
	"mirror_options",
	"draw_from_center",
	"straight_line_mode",
	"pixel_perfect",
	"alpha_lock",
	"hidden_area_lock",
	"edit_unit",
	"edit_unit_options",
	"dynamics",
	SPACE,
	"toggle_color_panels",
	"toggle_layer_panel",
	"toggle_layer_properties_panel",
	"toggle_navigator_panel",
	"toggle_sprite_panel",
	"toggle_animation_preview_panel",
	"toggle_tool_options_panels",
]
## The items that did not exist in older versions. They are added once to customized toolbars.
const NEW_ITEMS: PackedStringArray = [
	SPACE,
	"toggle_color_panels",
	"toggle_layer_panel",
	"toggle_layer_properties_panel",
	"toggle_navigator_panel",
	"toggle_sprite_panel",
	"toggle_animation_preview_panel",
	"toggle_tool_options_panels",
]
## The new items that are added directly after another one, if it is there, and not at the end.
const PANEL_NEIGHBORS: Dictionary[String, String] = {
	"toggle_layer_properties_panel": "toggle_layer_panel",
}
## The items whose buttons belong to [GlobalToolOptions]. If they are new, they are added
## after [constant TOOL_OPTIONS_NEIGHBOR].
const TOOL_OPTIONS: PackedStringArray = [
	"mouse_controls",
	"horizontal_mirror",
	"vertical_mirror",
	"diagonal_xy_mirror",
	"diagonal_x_minus_y_mirror",
	"mirror_options",
	"draw_from_center",
	"straight_line_mode",
	"pixel_perfect",
	"alpha_lock",
	"hidden_area_lock",
	"edit_unit",
	"edit_unit_options",
	"dynamics",
]
## The buttons that are in one frame with the arrow of their options, if they are next to it.
const SPLIT_BUTTONS: Dictionary[String, Array] = {
	"mirror_options":
	["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"],
	"edit_unit_options": ["edit_unit"],
}
const TOOL_OPTIONS_NEIGHBOR := "tile_vertically"
## The tool options that are added directly after the last one of others, if any of them is there.
const NEIGHBORS: Dictionary[String, Array] = {
	"draw_from_center":
	[
		"horizontal_mirror",
		"vertical_mirror",
		"diagonal_xy_mirror",
		"diagonal_x_minus_y_mirror",
		"mirror_options",
	],
	"straight_line_mode":
	[
		"horizontal_mirror",
		"vertical_mirror",
		"diagonal_xy_mirror",
		"diagonal_x_minus_y_mirror",
		"mirror_options",
		"draw_from_center",
	],
}
const CONFIG_SECTION := "toolbars"
const CONFIG_KEY := "main"
const ADDED_ITEMS_CONFIG_KEY := "main_added_items"
## Whether the saved items have been compared with the default ones of older versions.
const MOVED_ITEMS_CONFIG_KEY := "main_has_moved_mouse_controls"

## The names of the input actions of the commands, [constant TOOL_OPTIONS],
## [constant SEPARATOR], [constant SPACE], [constant BRUSH_SIZE] or [constant ZOOM_LEVEL].
var items: PackedStringArray

var _container := HFlowContainer.new()
var _commands: Dictionary[String, Command] = {}
var _buttons: Dictionary[String, Button] = {}
var _option_buttons: Array[Button] = []  ## The buttons of [GlobalToolOptions].
var _split_buttons: Array[SplitButton] = []
var _zoom_button: MenuButton
var _brush_size_field: BrushSizeField
var _shown_state := []


## An item of one of the menus.
class Command:
	var action := ""
	var menu: PopupMenu
	var id := 0
	var category := ""  ## The name of the menu in the menu bar.

	func _init(_action: String, _menu: PopupMenu, _id: int, _category: String) -> void:
		action = _action
		menu = _menu
		id = _id
		category = _category

	func get_index() -> int:
		return menu.get_item_index(id)

	func get_text() -> String:
		return menu.get_item_text(get_index())

	func get_icon() -> Texture2D:
		return menu.get_item_icon(get_index())

	func is_checkable() -> bool:
		return menu.is_item_checkable(get_index())

	func is_checked() -> bool:
		return menu.is_item_checked(get_index())

	func is_disabled() -> bool:
		return menu.is_item_disabled(get_index())

	func run() -> void:
		if not is_disabled():
			menu.id_pressed.emit(id)


func _init() -> void:
	theme_type_variation = &"ToolbarPanel"
	name = "Main toolbar"


func _ready() -> void:
	_container.add_theme_constant_override("h_separation", 2)
	add_child(_container)
	resized.connect(_update_split_buttons)
	items = _load_items()
	# The menus of extensions are only available after they have been loaded.
	Global.pixelorama_opened.connect(_refresh_if_changed)
	refresh()


func _load_items() -> PackedStringArray:
	var saved_items = Global.config_cache.get_value(CONFIG_SECTION, CONFIG_KEY, null)
	if saved_items == null:
		return DEFAULT_ITEMS
	var loaded_items: PackedStringArray = saved_items
	var added_items: PackedStringArray = Global.config_cache.get_value(
		CONFIG_SECTION, ADDED_ITEMS_CONFIG_KEY, PackedStringArray()
	)
	for item in NEW_ITEMS:
		if item not in added_items and item not in loaded_items:
			var neighbor := loaded_items.find(PANEL_NEIGHBORS.get(item, ""))
			loaded_items.insert(neighbor + 1 if neighbor > -1 else loaded_items.size(), item)
	_add_tool_options(loaded_items, added_items)
	if BRUSH_SIZE not in added_items and BRUSH_SIZE not in loaded_items:
		loaded_items.insert(0, BRUSH_SIZE)
		if loaded_items.size() > 1 and loaded_items[1] not in [SEPARATOR, SPACE]:
			loaded_items.insert(1, SEPARATOR)
	if not Global.config_cache.get_value(CONFIG_SECTION, MOVED_ITEMS_CONFIG_KEY, false):
		if _is_previous_default(loaded_items):
			loaded_items = DEFAULT_ITEMS.duplicate()
	Global.config_cache.set_value(CONFIG_SECTION, CONFIG_KEY, loaded_items)
	_save_added_items()
	return loaded_items


func _save_added_items() -> void:
	var added_items := NEW_ITEMS + TOOL_OPTIONS + PackedStringArray([BRUSH_SIZE])
	Global.config_cache.set_value(CONFIG_SECTION, ADDED_ITEMS_CONFIG_KEY, added_items)
	Global.config_cache.set_value(CONFIG_SECTION, MOVED_ITEMS_CONFIG_KEY, true)


## Returns [code]true[/code] if the user has never changed the items, which have been saved
## when the button of the [MouseControls] was still beside the mirrors.
func _is_previous_default(saved_items: PackedStringArray) -> bool:
	var previous := DEFAULT_ITEMS.duplicate()
	var index := previous.find("mouse_controls")
	previous.remove_at(index)
	previous.remove_at(index)  # The separator.
	index = previous.find("horizontal_mirror")
	previous.insert(index, "mouse_controls")
	if saved_items == previous:
		return true
	# The version that added the button to saved items also added a separator.
	previous.insert(index + 1, SEPARATOR)
	return saved_items == previous


## Adds the tool options that did not exist in older versions, next to their [constant NEIGHBORS]
## or between two separators.
func _add_tool_options(loaded_items: PackedStringArray, added_items: PackedStringArray) -> void:
	var new_options := PackedStringArray()
	for item in TOOL_OPTIONS:
		if item in added_items or item in loaded_items:
			continue
		var last_neighbor := -1
		for neighbor: String in NEIGHBORS.get(item, []):
			last_neighbor = maxi(last_neighbor, loaded_items.find(neighbor))
		if last_neighbor > -1:
			loaded_items.insert(last_neighbor + 1, item)
		else:
			new_options.append(item)
	if new_options.is_empty():
		return
	var index := loaded_items.find(TOOL_OPTIONS_NEIGHBOR) + 1
	if index == 0:
		index = loaded_items.find(SPACE)
	if index == -1:
		index = loaded_items.size()
	if index > 0 and loaded_items[index - 1] != SEPARATOR:
		new_options.insert(0, SEPARATOR)
	if index < loaded_items.size() and loaded_items[index] not in [SEPARATOR, SPACE]:
		new_options.append(SEPARATOR)
	for i in new_options.size():
		loaded_items.insert(index + i, new_options[i])


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_update_states()


## Returns the commands that can be added to the toolbar, by the name of their action.
static func find_commands() -> Dictionary[String, Command]:
	var commands: Dictionary[String, Command] = {}
	var top := Global.top_menu_container
	for menu: PopupMenu in [
		top.file_menu,
		top.edit_menu,
		top.view_menu,
		top.project_menu,
		top.layer_menu,
		top.frame_menu,
		top.select_menu,
		top.zoom_menu,
		top.window_menu,
		top.help_menu
	]:
		_find_commands_in(menu, menu.name, commands)
	return commands


static func _find_commands_in(
	menu: PopupMenu, category: String, commands: Dictionary[String, Command]
) -> void:
	for i in menu.item_count:
		var submenu := menu.get_item_submenu_node(i)
		if is_instance_valid(submenu):
			_find_commands_in(submenu, category, commands)
			continue
		var shortcut := menu.get_item_shortcut(i)
		if shortcut == null or shortcut.events.is_empty():
			continue
		var event := shortcut.events[0] as InputEventAction
		if event and not event.action.is_empty() and not String(event.action) in commands:
			commands[String(event.action)] = Command.new(
				event.action, menu, menu.get_item_id(i), category
			)


func set_items(new_items: PackedStringArray) -> void:
	items = new_items
	Global.config_cache.set_value(CONFIG_SECTION, CONFIG_KEY, items)
	_save_added_items()
	Global.config_cache.save(Global.CONFIG_PATH)
	refresh()


## Creates the buttons again if the commands are different from the last time.
func _refresh_if_changed() -> void:
	if _shown_state != _get_commands_state():
		refresh()
		return
	for action in _buttons:
		_update_text(_buttons[action], _commands[action])
	items_changed.emit()
	_update_states()


## Returns everything of the commands that the buttons depend on, except for their texts.
func _get_commands_state() -> Array:
	var state := [items]
	var commands := find_commands()
	for action in commands:
		var command := commands[action]
		var icon := command.get_icon()
		state.append([action, command.menu, command.id, icon])
		state.append([command.is_checkable(), icon.get_size() if icon else Vector2.ZERO])
	return state


## Creates the buttons.
func refresh() -> void:
	_shown_state = _get_commands_state()
	var tool_options: GlobalToolOptions = Global.control.global_tool_options
	for button in _option_buttons:
		tool_options.take_back(button)
	_option_buttons.clear()
	for split_button in _split_buttons:
		split_button.release()
	_split_buttons.clear()
	for child in _container.get_children():
		_container.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_zoom_button = null
	_brush_size_field = null
	_commands = find_commands()
	for item in items:
		if item == SEPARATOR:
			_container.add_child(VSeparator.new())
		elif item == SPACE:
			var space := Control.new()
			space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			space.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_container.add_child(space)
		elif item == ZOOM_LEVEL:
			_add_zoom_button()
		elif item == BRUSH_SIZE:
			if not is_instance_valid(_brush_size_field):
				_brush_size_field = BrushSizeField.new()
				_container.add_child(_brush_size_field.label)
				_container.add_child(_brush_size_field)
		elif item in TOOL_OPTIONS:
			if (
				is_instance_valid(tool_options)
				and tool_options.buttons[item] not in _option_buttons
			):
				tool_options.buttons[item].reparent(_container, false)
				_option_buttons.append(tool_options.buttons[item])
		elif item in _commands and not item in _buttons:
			_add_button(_commands[item])
	_join_split_buttons()
	items_changed.emit()
	_update_states()


## Puts the arrows of the options into a frame with the buttons directly before them.
func _join_split_buttons() -> void:
	var tool_options: GlobalToolOptions = Global.control.global_tool_options
	for list_item in SPLIT_BUTTONS:
		if not is_instance_valid(tool_options):
			return
		var list_button := tool_options.buttons[list_item]
		if list_button not in _option_buttons:
			continue
		var candidates: Array[Button] = []
		for item: String in SPLIT_BUTTONS[list_item]:
			candidates.append(tool_options.buttons[item])
		var joined: Array[Button] = []
		for i in range(list_button.get_index() - 1, -1, -1):
			var button := _container.get_child(i) as Button
			if button not in candidates:
				break
			joined.push_front(button)
		if not joined.is_empty():
			_split_buttons.append(SplitButton.join(joined, list_button))
	_update_split_buttons()


## Returns the smallest width if the toolbar is on the left or right side of the window,
## where the parts of the frames are below each other.
func get_column_width() -> float:
	var width := 0.0
	for child: Control in _container.get_children():
		var parts: Array = child.get_parts() if child is SplitButton else [child]
		for part: Control in parts:
			width = maxf(width, part.get_combined_minimum_size().x)
	return width + get_theme_stylebox(&"panel").get_minimum_size().x


## A toolbar on the left or right side of the window has to stay narrow.
func _update_split_buttons() -> void:
	for split_button in _split_buttons:
		split_button.vertical = size.y > size.x


func is_empty() -> bool:
	if not _buttons.is_empty() or not _option_buttons.is_empty():
		return false
	return not is_instance_valid(_zoom_button) and not is_instance_valid(_brush_size_field)


func _add_zoom_button() -> void:
	_zoom_button = MenuButton.new()
	_zoom_button.custom_minimum_size = Vector2(64, 24)
	_zoom_button.flat = false
	_zoom_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zoom_button.add_theme_font_override(&"font", InterfaceFont.get_number_font())
	_zoom_button.tooltip_text = "Zoom level"
	_zoom_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var popup := _zoom_button.get_popup()
	popup.about_to_popup.connect(
		func():
			popup.clear()
			for level in Global.top_menu_container.zoom_menu.levels:
				popup.add_item("%s %%" % (level * 100), ZoomMenu.FIRST_LEVEL_ID + level)
	)
	popup.id_pressed.connect(func(id: int): Global.top_menu_container.zoom_menu.set_level(id))
	_container.add_child(_zoom_button)


func _add_button(command: Command) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(24, 24)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.toggle_mode = command.is_checkable()
	_update_text(button, command)
	KeyBadge.set_action(button, command.action)
	var icon := command.get_icon()
	if is_instance_valid(icon):
		var texture_rect := TextureRect.new()
		texture_rect.texture = icon
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		texture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_rect.modulate = Global.modulate_icon_color
		button.add_child(texture_rect)
		button.theme_type_variation = &"IconButton"
		button.add_to_group(&"UIButtons")
	button.pressed.connect(command.run)
	_buttons[command.action] = button
	_container.add_child(button)


## Buttons without an icon show the name of the command.
func _update_text(button: Button, command: Command) -> void:
	button.tooltip_text = command.get_text()
	if not is_instance_valid(command.get_icon()):
		button.text = command.get_text()


## Shows the same state as the menus, which can change at any time.
func _update_states() -> void:
	if is_instance_valid(_zoom_button) and Global.camera:
		_zoom_button.text = "%s %%" % roundi(Global.camera.zoom.x * 100)
	for action in _buttons:
		var command := _commands[action]
		if not is_instance_valid(command.menu) or command.get_index() == -1:
			continue
		var button := _buttons[action]
		var is_disabled := command.is_disabled()
		if button.disabled != is_disabled:
			button.disabled = is_disabled
			if button.get_child_count() > 0:
				button.get_child(0).modulate.a = 0.5 if is_disabled else 1.0
		if button.toggle_mode:
			button.set_pressed_no_signal(command.is_checked())
