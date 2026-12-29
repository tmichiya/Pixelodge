class_name DitheringToolbar
extends PanelContainer
## A row of buttons that choose the pattern of [member Tools.dithering], and its other options.

## The space before the sliders, so that their names are not too close to the previous arrows.
const SLIDER_MARGIN := 3

var _container := HFlowContainer.new()
var _level_buttons: Array[Button] = []
var _offset_sliders: Array[ValueSlider] = []
var _mix_button := CheckBox.new()


func _init() -> void:
	theme_type_variation = &"ToolbarPanel"
	name = "Dithering"


func _ready() -> void:
	_container.add_theme_constant_override("h_separation", 2)
	add_child(_container)
	for level in range(1, PenDithering.MAX_LEVEL + 1):
		var button := Button.new()
		button.toggle_mode = true
		button.theme_type_variation = &"IconButton"
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = tr("Dithering: %s") % ("%s/%s" % [level, PenDithering.MAX_LEVEL])
		button.pressed.connect(_on_level_pressed.bind(level))
		_container.add_child(button)
		_level_buttons.append(button)
	for axis in 2:
		var slider := ValueSlider.new()
		slider.custom_minimum_size = Vector2(64, 24)
		slider.max_value = PenDithering.SIZE - 1
		slider.prefix = ["X:", "Y:"][axis]
		slider.tooltip_text = "Moves the dithering pattern"
		slider.value_changed.connect(_on_offset_changed.bind(axis))
		var margin := MarginContainer.new()
		margin.add_theme_constant_override(&"margin_left", SLIDER_MARGIN)
		for side: StringName in [&"margin_top", &"margin_right", &"margin_bottom"]:
			margin.add_theme_constant_override(side, 0)
		margin.add_child(slider)
		_container.add_child(margin)
		_offset_sliders.append(slider)
	_mix_button.text = "Mix colors"
	_mix_button.tooltip_text = "Draws the other pixels with the color of the other mouse button"
	KeyBadge.set_action(_mix_button, &"dithering_mix_colors")
	_mix_button.focus_mode = Control.FOCUS_NONE
	_mix_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mix_button.toggled.connect(
		func(toggled_on: bool): Tools.dithering.is_mixing_colors = toggled_on
	)
	_container.add_child(_mix_button)
	Tools.dithering.changed.connect(_update_buttons)
	_update_icons()
	_update_buttons()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_update_icons()


func _update_icons() -> void:
	for i in _level_buttons.size():
		var color := _level_buttons[i].get_theme_color(&"font_color", &"Button")
		if DesignColors.is_outlined():
			color = Color.WHITE  # The button has different colors for its icon.
		_level_buttons[i].icon = PenDithering.create_icon(i + 1, color)


func _update_buttons() -> void:
	for i in _level_buttons.size():
		_level_buttons[i].set_pressed_no_signal(i + 1 == Tools.dithering.level)
	for axis in 2:
		_offset_sliders[axis].set_value_no_signal_update_display(Tools.dithering.offset[axis])
	_mix_button.set_pressed_no_signal(Tools.dithering.is_mixing_colors)


## Pressing the current pattern again turns the dithering off.
func _on_level_pressed(level: int) -> void:
	Tools.dithering.level = PenDithering.MAX_LEVEL if level == Tools.dithering.level else level


func _on_offset_changed(value: float, axis: int) -> void:
	var offset := Tools.dithering.offset
	offset[axis] = int(value)
	Tools.dithering.offset = offset
