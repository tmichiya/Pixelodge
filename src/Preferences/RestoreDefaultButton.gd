class_name RestoreDefaultButton
extends TextureButton

var setting_name: String
var value_type: String
var default_value
var require_restart := false
var node: Node


func _ready() -> void:
	set_disabled_status(true)
	add_to_group(&"UIButtons")
	modulate = Global.modulate_icon_color
	texture_normal = preload("res://assets/graphics/misc/icon_reload.png")
	texture_disabled = ImageTexture.new()
	size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pressed.connect(_on_pressed)


func set_disabled_status(disable: bool) -> void:
	disabled = disable
	if disable:
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		tooltip_text = ""
		focus_mode = Control.FOCUS_NONE
	else:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Restore default value"
		focus_mode = Control.FOCUS_ALL


## Returns the index of the item with the given [param value]. If it is a [String], it is
## the metadata of the item, otherwise it is the id.
static func find_option(option_button: OptionButton, value: Variant) -> int:
	if value is not String:
		return option_button.get_item_index(value)
	for i in option_button.item_count:
		if not option_button.is_item_separator(i) and option_button.get_item_metadata(i) == value:
			return i
	return -1


func _on_pressed() -> void:
	Global.set(setting_name, default_value)
	if not require_restart:
		Global.config_cache.set_value("preferences", setting_name, default_value)
	if node is OptionButton:
		var item_index := find_option(node, default_value)
		node.set(value_type, item_index)
		node.item_selected.emit(item_index)
	else:
		node.set(value_type, default_value)
	if node is LineEdit:
		node.text_changed.emit(default_value)
	elif node is ColorPickerButton:
		node.color_changed.emit(default_value)
