class_name MainToolbar
extends PanelContainer
## A row of buttons below the main menu, that run commands of the menus.
## Which ones are shown, and in which order, can be changed with [ToolbarDialog].

signal items_changed

const SEPARATOR := "|"
const ZOOM_LEVEL := "zoom_level"  ## The button that shows the zoom level and a list of others.
const SPACE := ">"  ## Moves the items after it to the right end.
const DEFAULT_ITEMS: PackedStringArray = [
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
	SPACE,
	"toggle_color_panels",
	"toggle_layer_panel",
	"toggle_navigator_panel",
	"toggle_sprite_panel",
	"toggle_animation_preview_panel",
]
## The items that did not exist in older versions. They are added once to customized toolbars.
const NEW_ITEMS: PackedStringArray = [
	SPACE,
	"toggle_color_panels",
	"toggle_layer_panel",
	"toggle_navigator_panel",
	"toggle_sprite_panel",
	"toggle_animation_preview_panel",
]
const CONFIG_SECTION := "toolbars"
const CONFIG_KEY := "main"
const ADDED_ITEMS_CONFIG_KEY := "main_added_items"

## The names of the input actions of the commands, [constant SEPARATOR], [constant SPACE]
## or [constant ZOOM_LEVEL].
var items: PackedStringArray

var _container := HFlowContainer.new()
var _commands: Dictionary[String, Command] = {}
var _buttons: Dictionary[String, Button] = {}
var _zoom_button: MenuButton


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
	items = _load_items()
	# The menus of extensions are only available after they have been loaded.
	Global.pixelorama_opened.connect(refresh)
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
			loaded_items.append(item)
	Global.config_cache.set_value(CONFIG_SECTION, CONFIG_KEY, loaded_items)
	Global.config_cache.set_value(CONFIG_SECTION, ADDED_ITEMS_CONFIG_KEY, NEW_ITEMS)
	return loaded_items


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
	Global.config_cache.set_value(CONFIG_SECTION, ADDED_ITEMS_CONFIG_KEY, NEW_ITEMS)
	Global.config_cache.save(Global.CONFIG_PATH)
	refresh()


## Creates the buttons.
func refresh() -> void:
	for child in _container.get_children():
		_container.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_zoom_button = null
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
		elif item in _commands and not item in _buttons:
			_add_button(_commands[item])
	items_changed.emit()
	_update_states()


func is_empty() -> bool:
	return _buttons.is_empty() and not is_instance_valid(_zoom_button)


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
	button.tooltip_text = command.get_text()
	button.shortcut_in_tooltip = false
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
	else:
		button.text = command.get_text()
	button.pressed.connect(command.run)
	_buttons[command.action] = button
	_container.add_child(button)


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
