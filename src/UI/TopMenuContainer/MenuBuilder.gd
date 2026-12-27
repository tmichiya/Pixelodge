class_name MenuBuilder
## Helper functions to fill the menus of the menu bar.
##
## The items of a menu are found by their id, and never by their index. This way they can be in any
## order, and in any submenu, without having to change the code that handles them.

## The first id of the submenus, which must not be the same as the id of an item.
const FIRST_SUBMENU_ID := 1000
## The first id of the items that are added by extensions.
const FIRST_EXTENSION_ID := 2000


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


static func _finish_item(menu: PopupMenu, text: String, icon: Texture2D = null) -> void:
	var index := menu.item_count - 1
	menu.set_item_text(index, text)
	if is_instance_valid(icon):
		menu.set_item_icon(index, icon)


static func _create_shortcut(action: StringName) -> Shortcut:
	var event := InputEventAction.new()
	event.action = action
	var shortcut := Shortcut.new()
	shortcut.events.append(event)
	return shortcut
