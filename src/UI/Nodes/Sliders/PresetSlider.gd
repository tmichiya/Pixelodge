class_name PresetSlider
extends HBoxContainer
## A number that can be typed, dragged, and changed with the mouse wheel or the arrows,
## beside a button that opens a list of common values.

## Emitted whenever the user changes the value.
signal value_edited(value: float)
## Emitted before the user changes the value.
signal edit_started
## Emitted when the user has finished changing the value, for example by releasing the mouse.
signal edit_finished

const LIST_ICON := preload("res://assets/graphics/misc/value_arrow.svg")

## If [code]true[/code], the button is on the left of the number,
## so that the number is aligned to those of the sliders above and below it.
@export var is_list_first := false:
	set(value):
		is_list_first = value
		alignment = ALIGNMENT_END if value else ALIGNMENT_BEGIN
		move_child(list_button, 0 if value else -1)

var slider := ValueSlider.new()
var list_button := MenuButton.new()
var presets: PackedFloat32Array = []


func _init() -> void:
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override(&"separation", 0)
	slider.show_progress = false
	slider.hide_unneeded_decimals = true
	slider.value_changed.connect(func(value: float): value_edited.emit(value))
	slider.drag_started.connect(edit_started.emit)
	slider.drag_ended.connect(func(_has_changed: bool): edit_finished.emit())
	add_child(slider)
	list_button.icon = LIST_ICON
	list_button.custom_minimum_size = Vector2(24, 24)
	list_button.tooltip_text = "Common values"
	list_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var popup := list_button.get_popup()
	popup.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	popup.about_to_popup.connect(_fill_list)
	popup.id_pressed.connect(func(id: int): edit(presets[id]))
	add_child(list_button)


## Changes the value the way that the user does.
func edit(value: float) -> void:
	edit_started.emit()
	slider.value = value
	edit_finished.emit()


## Shows another value. Does not interrupt the user while a number is being typed.
func display(value: float) -> void:
	if slider.state != ValueSlider.TYPING:
		slider.set_value_no_signal_update_display(value)


func _fill_list() -> void:
	var popup := list_button.get_popup()
	popup.clear()
	for i in presets.size():
		popup.add_radio_check_item(slider.get_value_text(presets[i]), i)
		popup.set_item_checked(i, is_equal_approx(presets[i], slider.value))
