class_name MenuBuilder
## Helper functions to fill the menus of the menu bar.
##
## The items of a menu are found by their id, and never by their index. This way they can be in any
## order, and in any submenu, without having to change the code that handles them.

## The first id of the submenus, which must not be the same as the id of an item.
const FIRST_SUBMENU_ID := 1000
## The first id of the items that are added by extensions.
const FIRST_EXTENSION_ID := 2000
const MAX_ICON_WIDTH := 16


## Adds an item that also runs when the shortcut of [param action] is pressed.
static func add_item(
	menu: PopupMenu, id: int, text: String, action := &"", icon: Texture2D = null, echo := false
) -> void:
	if action.is_empty():
		menu.add_item(text, id)
	else:
		menu.add_shortcut(_create_shortcut(action), id, false, echo)
	_finish_item(menu, text, icon)


static func add_check_item(
	menu: PopupMenu, id: int, text: String, action := &"", icon: Texture2D = null
) -> void:
	if action.is_empty():
		menu.add_check_item(text, id)
	else:
		menu.add_check_shortcut(_create_shortcut(action), id)
	_finish_item(menu, text, icon)


## Adds an item that only displays the shortcut of [param action],
## because another node already runs the command when it is pressed.
static func add_labeled_item(
	menu: PopupMenu, id: int, text: String, action: StringName, icon: Texture2D = null
) -> void:
	add_item(menu, id, text, action, icon)
	menu.set_item_shortcut_disabled(menu.item_count - 1, true)


static func add_submenu(menu: PopupMenu, text: String, submenu: PopupMenu) -> void:
	menu.add_submenu_node_item(text, submenu, FIRST_SUBMENU_ID + menu.item_count)


## Shows the names of the actions that can be undone and redone while [param menu] is open.
static func show_undo_names(menu: PopupMenu, undo_id: int, redo_id: int) -> void:
	menu.about_to_popup.connect(
		func():
			var names := Global.current_project.file.get_undo_redo_names()
			menu.set_item_text(menu.get_item_index(undo_id), get_undo_text("Undo", names[0]))
			menu.set_item_text(menu.get_item_index(redo_id), get_undo_text("Redo", names[1]))
	)
	# Other controls, such as the toolbar, take the names of their commands from the menu.
	menu.popup_hide.connect(
		func():
			menu.set_item_text(menu.get_item_index(undo_id), "Undo")
			menu.set_item_text(menu.get_item_index(redo_id), "Redo")
	)


## Returns the translated text of [param command], which is "Undo" or "Redo", with the name of its
## action.
static func get_undo_text(command: String, action_name: String) -> String:
	if action_name.is_empty():
		return command
	var text := "%s: %s" % [command, action_name]
	var translation := TranslationServer.translate(text)
	if translation != text:
		return translation
	# Only the most common actions have a translation of the whole text.
	return (
		"%s: %s" % [TranslationServer.translate(command), TranslationServer.translate(action_name)]
	)


static func _finish_item(menu: PopupMenu, text: String, icon: Texture2D = null) -> void:
	var index := menu.item_count - 1
	menu.set_item_text(index, text)
	if is_instance_valid(icon):
		menu.set_item_icon(index, icon)
		if icon.get_width() > MAX_ICON_WIDTH:
			menu.set_item_icon_max_width(index, MAX_ICON_WIDTH)


static func _create_shortcut(action: StringName) -> Shortcut:
	var event := InputEventAction.new()
	event.action = action
	var shortcut := Shortcut.new()
	shortcut.events.append(event)
	return shortcut
