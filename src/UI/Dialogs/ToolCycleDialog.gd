class_name ToolCycleDialog
extends ConfirmationDialog
## Changes which tools are in the lists of the [ToolCycleMenu].

const LIST_SIZE := Vector2(260, 340)

var cycle_button := OptionButton.new()
var tool_list := Tree.new()

var _cycles: Array[PackedStringArray] = []


func _init() -> void:
	title = "Tool cycles"
	visible = false
	for i in ToolCycleMenu.CYCLE_COUNT:
		cycle_button.add_item(str(i + 1))
		_cycles.append(ToolCycleMenu.get_cycle(i))
	cycle_button.item_selected.connect(func(_index: int): _update_list())
	tool_list.custom_minimum_size = LIST_SIZE
	tool_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tool_list.hide_root = true
	tool_list.item_edited.connect(_on_item_edited)
	var reset_button := Button.new()
	reset_button.text = "Reset"
	reset_button.pressed.connect(_reset_cycle)
	var row := HBoxContainer.new()
	cycle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cycle_button)
	row.add_child(reset_button)
	var container := VBoxContainer.new()
	container.add_child(row)
	container.add_child(tool_list)
	add_child(container)
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(func(): Global.dialog_open(visible))


func _ready() -> void:
	_update_list()


## Sets if a tool is in the selected list. The tools are always in the order of the toolbar.
func set_tool_enabled(tool_name: String, is_enabled: bool) -> void:
	var cycle := PackedStringArray()
	for other_name in Tools.get_default_tool_order():
		var is_included := other_name in _cycles[cycle_button.selected]
		if other_name == tool_name:
			is_included = is_enabled
		if is_included:
			cycle.append(other_name)
	_cycles[cycle_button.selected] = cycle


func _reset_cycle() -> void:
	_cycles[cycle_button.selected] = ToolCycleMenu.DEFAULT_CYCLES[cycle_button.selected]
	_update_list()


func _update_list() -> void:
	tool_list.clear()
	var root := tool_list.create_item()
	for tool_name in Tools.get_default_tool_order():
		var tool: Tools.Tool = Tools.tools[tool_name]
		var item := tool_list.create_item(root)
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_text(0, tool.display_name)
		item.set_icon(0, tool.icon)
		item.set_metadata(0, tool_name)
		item.set_checked(0, tool_name in _cycles[cycle_button.selected])


func _on_item_edited() -> void:
	var item := tool_list.get_edited()
	set_tool_enabled(item.get_metadata(0), item.is_checked(0))


func _on_confirmed() -> void:
	for i in _cycles.size():
		ToolCycleMenu.set_cycle(i, _cycles[i])
	Global.config_cache.save(Global.CONFIG_PATH)
