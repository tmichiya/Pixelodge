class_name ToolbarDialog
extends ConfirmationDialog
## Changes the buttons of the [MainToolbar] and of the tools panel, and their order.

enum Toolbar { MAIN, TOOLS }

const LIST_SIZE := Vector2(240, 320)
const TOOL_OPTIONS_CATEGORY := "Tool options"

var toolbar_button := OptionButton.new()
var category_button := OptionButton.new()
var search_edit := LineEdit.new()
var available_list := ItemList.new()
var current_list := ItemList.new()
var separator_button := Button.new()

var _main_toolbar: MainToolbar
var _commands: Dictionary[String, MainToolbar.Command] = {}
var _items: Dictionary[Toolbar, PackedStringArray] = {}


func _init(main_toolbar: MainToolbar) -> void:
	_main_toolbar = main_toolbar
	title = "Customize toolbars"
	var container := VBoxContainer.new()
	add_child(container)
	toolbar_button.add_item("Main toolbar")
	toolbar_button.add_item("Tools")
	container.add_child(toolbar_button)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	var filters := HBoxContainer.new()
	left.add_child(filters)
	filters.add_child(category_button)
	search_edit.placeholder_text = "Search"
	search_edit.clear_button_enabled = true
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters.add_child(search_edit)
	left.add_child(available_list)

	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_child(buttons)
	buttons.add_child(_create_button("Add", add_selected))
	buttons.add_child(_create_button("Remove", remove_selected))
	buttons.add_child(_create_button("Up", move_selected.bind(-1)))
	buttons.add_child(_create_button("Down", move_selected.bind(1)))
	separator_button.text = "Separator"
	separator_button.pressed.connect(func(): _insert([MainToolbar.SEPARATOR]))
	buttons.add_child(separator_button)
	buttons.add_child(_create_button("Reset", reset_toolbar))
	columns.add_child(current_list)

	for list: ItemList in [available_list, current_list]:
		list.custom_minimum_size = LIST_SIZE
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.select_mode = ItemList.SELECT_MULTI
		list.set_drag_forwarding(
			_get_dragged_items.bind(list), _can_drop.bind(list), _drop.bind(list)
		)
	available_list.item_activated.connect(func(_index: int): add_selected())
	current_list.item_activated.connect(func(_index: int): remove_selected())
	toolbar_button.item_selected.connect(func(_index: int): _refresh_all())
	category_button.item_selected.connect(func(_index: int): _refresh_available())
	search_edit.text_changed.connect(func(_text: String): _refresh_available())
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(func(): Global.dialog_open(visible))


func open() -> void:
	_commands = MainToolbar.find_commands()
	for item in MainToolbar.TOOL_OPTIONS:
		_commands.erase(item)  # Some of them are also in a menu.
	_items[Toolbar.MAIN] = _main_toolbar.items.duplicate()
	var shown_tools := PackedStringArray()
	for tool_name in Tools.get_tool_order():
		if not Tools.tools[tool_name].is_hidden:
			shown_tools.append(tool_name)
	_items[Toolbar.TOOLS] = shown_tools
	search_edit.clear()
	_refresh_all()
	popup_centered_clamped(Vector2i(660, 440))


func add_selected() -> void:
	var added := PackedStringArray()
	for index in available_list.get_selected_items():
		added.append(available_list.get_item_metadata(index))
	_insert(added)


func remove_selected() -> void:
	var items := _get_items()
	var selected := current_list.get_selected_items()
	for i in range(selected.size() - 1, -1, -1):
		if _get_toolbar() == Toolbar.TOOLS and items.size() == 1:
			break  # At least one tool has to be shown.
		items.remove_at(selected[i])
	_set_items(items)


func move_selected(direction: int) -> void:
	var selected := current_list.get_selected_items()
	if selected.is_empty():
		return
	var target := selected[0] - 1 if direction < 0 else selected[-1] + 2
	_move(selected, clampi(target, 0, current_list.item_count))


func reset_toolbar() -> void:
	if _get_toolbar() == Toolbar.MAIN:
		_set_items(MainToolbar.DEFAULT_ITEMS)
	else:
		_set_items(Tools.get_default_tool_order())


func _create_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button


func _get_toolbar() -> Toolbar:
	return toolbar_button.selected as Toolbar


func _get_items() -> PackedStringArray:
	return _items[_get_toolbar()].duplicate()


func _set_items(items: PackedStringArray, selected := PackedInt32Array()) -> void:
	_items[_get_toolbar()] = items
	_refresh_current()
	_refresh_available()
	for index in selected:
		current_list.select(index, false)


## Adds items after the ones that are selected, or at the end.
func _insert(added: PackedStringArray, index := -1) -> void:
	if added.is_empty():
		return
	var items := _get_items()
	if index == -1:
		var selected := current_list.get_selected_items()
		index = items.size() if selected.is_empty() else selected[-1] + 1
	for i in added.size():
		items.insert(index + i, added[i])
	_set_items(items, PackedInt32Array(range(index, index + added.size())))


## Moves items in front of the one that is at the index [param to].
func _move(indices: PackedInt32Array, to: int) -> void:
	var items := _get_items()
	var moved := PackedStringArray()
	var target := to
	for i in range(indices.size() - 1, -1, -1):
		moved.insert(0, items[indices[i]])
		items.remove_at(indices[i])
		if indices[i] < to:
			target -= 1
	for i in moved.size():
		items.insert(target + i, moved[i])
	_set_items(items, PackedInt32Array(range(target, target + moved.size())))


func _refresh_all() -> void:
	var is_main := _get_toolbar() == Toolbar.MAIN
	separator_button.disabled = not is_main
	category_button.visible = is_main
	category_button.clear()
	category_button.add_item("All")
	for action in _commands:
		var category := _commands[action].category
		if category_button.get_item_text(category_button.item_count - 1) != category:
			category_button.add_item(category)
	category_button.add_item(TOOL_OPTIONS_CATEGORY)
	_refresh_current()
	_refresh_available()


func _refresh_available() -> void:
	available_list.clear()
	var items := _items[_get_toolbar()]
	var search := search_edit.text.strip_edges().to_lower()
	var category := ""
	if category_button.selected > 0:
		category = category_button.get_item_text(category_button.selected)
	var is_main := _get_toolbar() == Toolbar.MAIN
	if is_main and category.is_empty():
		for item: String in [MainToolbar.BRUSH_SIZE, MainToolbar.ZOOM_LEVEL, MainToolbar.SPACE]:
			if item not in items:
				_add_to_list(available_list, item)
	var all_items := PackedStringArray(Tools.tools.keys())
	if is_main:
		all_items = PackedStringArray(_commands.keys()) + MainToolbar.TOOL_OPTIONS
	for item in all_items:
		if item in items or (is_main and not category in ["", _get_category(item)]):
			continue
		if search.is_empty() or search in tr(_get_text(item)).to_lower():
			_add_to_list(available_list, item)


func _refresh_current() -> void:
	current_list.clear()
	for item in _items[_get_toolbar()]:
		_add_to_list(current_list, item)


func _get_category(item: String) -> String:
	return _commands[item].category if item in _commands else TOOL_OPTIONS_CATEGORY


func _get_text(item: String) -> String:
	if item == MainToolbar.SEPARATOR:
		return "――――"
	if item == MainToolbar.ZOOM_LEVEL:
		return "Zoom level"
	if item == MainToolbar.BRUSH_SIZE:
		return "Brush size"
	if item == MainToolbar.SPACE:
		return "Align the rest to the right"
	if _get_toolbar() == Toolbar.TOOLS:
		return Tools.tools[item].display_name
	if item in MainToolbar.TOOL_OPTIONS:
		return Global.control.global_tool_options.get_item_text(item)
	# Commands of extensions that are not enabled do not exist.
	return _commands[item].get_text() if item in _commands else item


func _add_to_list(list: ItemList, item: String) -> void:
	var icon: Texture2D = null
	if _get_toolbar() == Toolbar.TOOLS:
		icon = Tools.tools[item].icon
	elif item in MainToolbar.TOOL_OPTIONS:
		icon = Global.control.global_tool_options.get_item_icon(item)
	elif item in _commands:
		icon = _commands[item].get_icon()
	var index := list.add_item(_get_text(item), icon)
	list.set_item_icon_modulate(index, Global.modulate_icon_color)
	list.set_item_metadata(index, item)


func _get_dragged_items(at_position: Vector2, list: ItemList) -> Variant:
	var index := list.get_item_at_position(at_position, true)
	if index == -1:
		return null
	if not list.is_selected(index):
		list.select(index)
	var label := Label.new()
	label.text = list.get_item_text(index)
	list.set_drag_preview(label)
	return {"toolbar_list": list}


func _can_drop(_at_position: Vector2, data: Variant, list: ItemList) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("toolbar_list"):
		return false
	return list == current_list or data.toolbar_list == current_list


func _drop(at_position: Vector2, data: Variant, list: ItemList) -> void:
	if list == available_list:
		remove_selected()
		return
	var index := current_list.item_count
	if index > 0:
		index = current_list.get_item_at_position(at_position)
		var rect := current_list.get_item_rect(index)
		var scroll := current_list.get_v_scroll_bar().value
		if at_position.y + scroll > rect.get_center().y:
			index += 1
	if data.toolbar_list == current_list:
		_move(current_list.get_selected_items(), index)
		return
	var added := PackedStringArray()
	for selected in available_list.get_selected_items():
		added.append(available_list.get_item_metadata(selected))
	_insert(added, index)


func _on_confirmed() -> void:
	_main_toolbar.set_items(_items[Toolbar.MAIN])
	Tools.customize_tools(_items[Toolbar.TOOLS])
