class_name BrushSizeField
extends ValueSlider
## The size of the left tool as a number in the main toolbar. It always has the same value as
## the slider in the options of the tool, which can be hidden.

const INCREMENT_ACTION := "brush_size_increment"

## The name is separate, so that it can be above the number in vertical toolbars.
var label := Label.new()

var _source: ValueSlider


func _init() -> void:
	super()
	custom_minimum_size = Vector2(64, 24)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	show_progress = false
	allow_greater = true
	min_value = 1
	max_value = 25
	label.text = "Size"
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	suffix = "px"
	tooltip_text = "Brush size"
	value_changed.connect(_on_value_edited)


func _ready() -> void:
	super()
	_update()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_update_label_color()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_update()


## Returns the slider with the size of the tool, or [code]null[/code] if it does not have any.
static func find_source(button: MouseButton) -> ValueSlider:
	var tool_node := Tools.get_tool(button).tool_node
	if not is_instance_valid(tool_node):
		return null
	for slider in tool_node.find_children("*", "", true, false):
		if not slider is ValueSlider:
			continue
		if slider.global_increment_action != INCREMENT_ACTION and slider.name != &"BrushSize":
			continue
		if slider.is_shown_in_tool():
			return slider
	return null


func _update_label_color() -> void:
	var color := get_theme_color(&"text_sub" if editable else &"text_disabled", &"Design")
	label.add_theme_color_override(&"font_color", color)


func _update() -> void:
	_source = find_source(MOUSE_BUTTON_LEFT)
	var can_edit := _source != null and _source.editable
	if editable != can_edit:
		editable = can_edit
		_update_label_color()
	if _source == null or state == TYPING:
		return
	if min_value != _source.min_value or max_value != _source.max_value:
		set_block_signals(true)
		min_value = _source.min_value
		max_value = _source.max_value
		set_block_signals(false)
	if suffix != _source.suffix:
		suffix = _source.suffix
	if value != _source.value:
		set_value_no_signal_update_display(_source.value)


func _on_value_edited(new_value: float) -> void:
	if is_instance_valid(_source) and _source.editable:
		_source.value = new_value
