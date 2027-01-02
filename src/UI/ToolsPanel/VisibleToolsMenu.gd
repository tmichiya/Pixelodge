class_name VisibleToolsMenu
extends PopupMenu
## Chooses which tools have a button in the tools panel. Stays open, to change many of them.

const MENU_NAME := "VisibleTools"


func _init() -> void:
	name = MENU_NAME
	setup(self)


## Adds this as a submenu. [param menu] can be cleared and filled again.
static func add_to(menu: PopupMenu) -> void:
	var submenu := menu.get_node_or_null(MENU_NAME) as PopupMenu
	if not submenu:
		submenu = VisibleToolsMenu.new()
	MenuBuilder.add_submenu(menu, "Visible tools", submenu)


## Makes the menu of another button have the same items.
static func setup(menu: PopupMenu) -> void:
	menu.hide_on_checkable_item_selection = false
	menu.about_to_popup.connect(_fill.bind(menu))
	menu.index_pressed.connect(
		func(index: int):
			var tool_name: String = menu.get_item_metadata(index)
			Tools.set_tool_shown(tool_name, Tools.tools[tool_name].is_hidden)
			_update_items(menu)
	)


static func _fill(menu: PopupMenu) -> void:
	menu.clear()
	for tool_name in Tools.get_tool_order():
		var tool := Tools.tools[tool_name]
		menu.add_icon_check_item(tool.icon, tool.get_text())
		menu.set_item_icon_modulate(-1, Global.modulate_icon_color)
		menu.set_item_metadata(-1, tool_name)
		menu.set_item_tooltip(-1, ToolHints.get_layer_hint(tool))
	_update_items(menu)


static func _update_items(menu: PopupMenu) -> void:
	for i in menu.item_count:
		var tool_name: String = menu.get_item_metadata(i)
		menu.set_item_checked(i, not Tools.tools[tool_name].is_hidden)
		menu.set_item_disabled(i, Tools.is_last_shown_tool(tool_name))
