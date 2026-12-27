class_name LabelColorMenu
extends PopupMenu
## Changes the color that the selected layers or cels have in the timeline.

signal other_selected  ## Emitted when a color that is not in the menu should be chosen.

const OTHER_ID := 100

## Returns the layers or cels to change. Each of them needs to have a ui_color property.
var _get_targets: Callable
var _action_name := ""


func _init(get_targets: Callable, action_name: String) -> void:
	_get_targets = get_targets
	_action_name = action_name
	for color_name in AssetPanel.LABEL_COLORS:
		var color := AssetPanel.LABEL_COLORS[color_name]
		add_radio_check_item(color_name, AssetPanel.LABEL_COLORS.values().find(color))
		if is_zero_approx(color.a):
			add_separator()
			continue
		var icon := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		icon.fill(color)
		set_item_icon(item_count - 1, ImageTexture.create_from_image(icon))
	add_separator()
	add_radio_check_item("Other...", OTHER_ID)
	about_to_popup.connect(_update_items)
	id_pressed.connect(_on_id_pressed)


func _update_items() -> void:
	var color: Color = _get_targets.call()[0].ui_color
	var checked_id := OTHER_ID
	var colors := AssetPanel.LABEL_COLORS.values()
	for i in colors.size():
		var are_transparent := is_zero_approx(color.a) and is_zero_approx(colors[i].a)
		if are_transparent or color.is_equal_approx(colors[i]):
			checked_id = i
	for i in item_count:
		if not is_item_separator(i):
			set_item_checked(i, get_item_id(i) == checked_id)


func _on_id_pressed(id: int) -> void:
	if id == OTHER_ID:
		other_selected.emit()
		return
	var color: Color = AssetPanel.LABEL_COLORS.values()[id]
	var project := Global.current_project
	project.undo_redo.create_action(_action_name)
	for target: RefCounted in _get_targets.call():
		project.undo_redo.add_do_property(target, "ui_color", color)
		project.undo_redo.add_undo_property(target, "ui_color", target.ui_color)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()
