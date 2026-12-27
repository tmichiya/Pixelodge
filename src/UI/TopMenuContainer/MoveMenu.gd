class_name MoveMenu
extends PopupMenu
## A submenu of the image menu that moves the pixels up, down, left or right.

enum Type { SHIFT, CYCLIC_SHIFT, MOVE }

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const DIRECTION_NAMES: PackedStringArray = [
	"Move 1 pixel up", "Move 1 pixel down", "Move 1 pixel left", "Move 1 pixel right"
]
## The names of the actions of each type end with the direction.
const ACTIONS: Dictionary[Type, String] = {
	Type.SHIFT: "shift_image_%s",
	Type.CYCLIC_SHIFT: "cyclic_shift_image_%s",
	Type.MOVE: "move_image_%s",
}
const ACTION_DIRECTIONS: PackedStringArray = ["up", "down", "left", "right"]
const EXTRA_ID := 4  ## The id of the item that is not a direction.

var type := Type.SHIFT
var _dialog: ConfirmationDialog
var _offset_slider: ValueSliderV2


func _init(menu_type := Type.SHIFT) -> void:
	type = menu_type


func _ready() -> void:
	for i in DIRECTIONS.size():
		var action := StringName(ACTIONS[type] % ACTION_DIRECTIONS[i])
		MenuBuilder.add_item(self, i, DIRECTION_NAMES[i], action, null, true)
	add_separator()
	add_item("Move to the center" if type == Type.MOVE else "Enter the amount...", EXTRA_ID)
	id_pressed.connect(_on_id_pressed)


func _on_id_pressed(id: int) -> void:
	if id != EXTRA_ID:
		_move(DIRECTIONS[id])
	elif type == Type.MOVE:
		ImageCommands.move_to_center()
	else:
		_show_dialog()


func _move(offset: Vector2i) -> void:
	match type:
		Type.SHIFT:
			ImageCommands.shift(offset, false)
		Type.CYCLIC_SHIFT:
			ImageCommands.shift(offset, true)
		Type.MOVE:
			ImageCommands.move(offset)


func _show_dialog() -> void:
	if not is_instance_valid(_dialog):
		_dialog = ConfirmationDialog.new()
		_dialog.title = "Cyclic shift" if type == Type.CYCLIC_SHIFT else "Shift"
		_offset_slider = preload("res://src/UI/Nodes/Sliders/ValueSliderV2.tscn").instantiate()
		_offset_slider.allow_greater = true
		_offset_slider.allow_lesser = true
		_dialog.add_child(_offset_slider)
		_dialog.confirmed.connect(func(): _move(Vector2i(_offset_slider.value)))
		_dialog.visibility_changed.connect(func(): Global.dialog_open(_dialog.visible))
		Global.control.get_node("Dialogs").add_child(_dialog)
	_offset_slider.min_value = -Global.current_project.size
	_offset_slider.max_value = Global.current_project.size
	_dialog.popup_centered_clamped(Vector2i(260, 120))
