class_name ToolCycleMenu
extends PopupMenu
## Selects the next tool of a list each time that the same item, or its shortcut, is used.

const CYCLE_COUNT := 4
const CUSTOMIZE_ID := CYCLE_COUNT
const DEFAULT_CYCLES: Array[PackedStringArray] = [
	["Pencil", "Eraser"],
	["LineTool", "RectangleTool", "EllipseTool", "PolygonTool"],
	["RectSelect", "EllipseSelect", "PolygonSelect", "Lasso"],
	["Bucket", "Gradient"],
]


func _init() -> void:
	for i in CYCLE_COUNT:
		MenuBuilder.add_item(self, i, "", StringName("cycle_tools_%s" % (i + 1)))
	add_separator()
	MenuBuilder.add_item(self, CUSTOMIZE_ID, "Customize...")
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(_update_items)


func _ready() -> void:
	_update_items()


## Returns the names of the tools of a list, without the ones that do not exist.
static func get_cycle(index: int) -> PackedStringArray:
	var names: PackedStringArray = Global.config_cache.get_value(
		"tools", "cycle_%s" % index, DEFAULT_CYCLES[index]
	)
	var cycle := PackedStringArray()
	for tool_name in names:
		if tool_name in Tools.tools:
			cycle.append(tool_name)
	return cycle


static func set_cycle(index: int, tool_names: PackedStringArray) -> void:
	Global.config_cache.set_value("tools", "cycle_%s" % index, tool_names)


## Selects the tool that comes after the current one, or the first one of the list if the current
## tool is not a part of it. Tools that can not be used on the current layer are skipped.
static func select_next_tool(index: int) -> void:
	var available := PackedStringArray()
	var current := String(Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node.name)
	for tool_name in get_cycle(index):
		if Tools.can_use_tool(Tools.tools[tool_name]) or tool_name == current:
			available.append(tool_name)
	if available.is_empty():
		return
	var next := (available.find(current) + 1) % available.size()
	Tools.assign_tool(available[next], MOUSE_BUTTON_LEFT)


func _on_id_pressed(id: int) -> void:
	if id != CUSTOMIZE_ID:
		select_next_tool(id)
		return
	var dialog := ToolCycleDialog.new()
	add_child(dialog)
	dialog.visibility_changed.connect(
		func():
			if not dialog.visible:
				dialog.queue_free()
	)
	dialog.popup_centered_clamped()


func _update_items() -> void:
	for i in CYCLE_COUNT:
		var names := PackedStringArray()
		for tool_name in get_cycle(i):
			names.append(tr(Tools.tools[tool_name].display_name))
		set_item_text(get_item_index(i), "%s: %s" % [i + 1, " → ".join(names)])
		set_item_disabled(get_item_index(i), names.is_empty())
