class_name ColorPickerPanel
extends Container

const SHAPE_NAMES: Dictionary[ColorPicker.PickerShapeType, String] = {
	ColorPicker.SHAPE_HSV_WHEEL: "Wheel and square",
	ColorPicker.SHAPE_HSV_RECTANGLE: "Square and hue bar",
	ColorPicker.SHAPE_VHS_CIRCLE: "Circle and value bar",
	ColorPicker.SHAPE_OKHSL_CIRCLE: "OKHSL circle",
	ColorPicker.SHAPE_OK_HS_RECTANGLE: "OK HS square",
	ColorPicker.SHAPE_OK_HL_RECTANGLE: "OK HL square",
}
const DEFAULT_SHAPE := ColorPicker.SHAPE_HSV_WHEEL
## The ids of the items that are added to the menu of the panel.
const FIRST_MODEL_ID := 50
const FIRST_SHAPE_ID := 60
const LAST_MENU_ID := 70
## If the panel is not as wide as this, the colors are below the sliders.
const SMALLEST_WIDTH_FOR_ONE_ROW := 200
const SMALLEST_SHAPE_HEIGHT := 92

## The HBoxContainer parent of the picker shapes.
var shapes_container: HBoxContainer
## The internal control node of the HSV Rectangle of the [ColorPicker] node.
var hsv_rectangle: Control
## The internal control node of the HSV Wheel of the [ColorPicker] node.
var hsv_wheel: Control
## The internal control node of the VHS Circle of the [ColorPicker] node.
var vhs_circle: Control
## The internal control node of OKHSL VHS Circle of the [ColorPicker] node.
var okhsl_circle: Control
## The internal control node of the OK HS Rectangle of the [ColorPicker] node.
var ok_hs_rectangle: Control
## The internal control node of the OK HL Rectangle of the [ColorPicker] node.
var ok_hl_rectangle: Control
## The internal swatches button of the [ColorPicker] node.
## Used to ensure that swatches are always invisible.
var swatches_button: HBoxContainer
var _skip_color_picker_update := false
var _channels := ColorChannels.new()
var _sliders: Array[ColorSlider] = []
var _model_buttons: Array[Button] = []
var _color_usage_menu := PopupMenu.new()
var _color_usage_dialog := ColorUsageDialog.new()

@onready var color_picker: ColorPicker = %ColorPicker
@onready var scroll_container: ScrollContainer = %ScrollContainer
@onready var top_container: BoxContainer = %Top
@onready var sliders_container: VBoxContainer = %Sliders
@onready var color_buttons: BoxContainer = %ColorButtons
@onready var tools_container: GridContainer = %Tools
@onready var models_container: HFlowContainer = %Models
@onready var hex_edit: LineEdit = %HexEdit
@onready var left_color_rect: ColorRect = %LeftColorRect
@onready var right_color_rect: ColorRect = %RightColorRect
@onready var average_color: ColorRect = %AverageColor
@onready var hide_picker_button: Button = %HidePickerButton
@onready var color_picker_popup_panel: PopupPanel = $ColorPickerPopupPanel
@onready var color_picker_popup: ColorPicker = $ColorPickerPopupPanel/ColorPickerPopup

@onready
var _mm_change_hue := Keychain.actions[&"mm_color_change_hue"] as Keychain.MouseMovementInputAction
@onready var _mm_change_sat := (
	Keychain.actions[&"mm_color_change_saturation"] as Keychain.MouseMovementInputAction
)
@onready var _mm_change_value := (
	Keychain.actions[&"mm_color_change_value"] as Keychain.MouseMovementInputAction
)
@onready var _mm_change_alpha := (
	Keychain.actions[&"mm_color_change_alpha"] as Keychain.MouseMovementInputAction
)


func _ready() -> void:
	Tools.options_reset.connect(reset_options)
	Tools.color_changed.connect(update_color)
	Tools.picking_color_for_changed.connect(_on_picking_color_for_changed)
	_color_usage_menu.id_pressed.connect(_color_usage_dialog.open)
	add_child(_color_usage_menu)
	add_child(_color_usage_dialog)
	_average(left_color_rect.color, right_color_rect.color)
	_create_sliders()
	_create_model_buttons()
	hex_edit.text_submitted.connect(_on_hex_edit_text_submitted)
	hex_edit.focus_exited.connect(_update_hex)
	scroll_container.resized.connect(_update_layout)
	_update_layout()
	_channels.set_color(left_color_rect.color)
	set_model(Global.config_cache.get_value("color_picker", "model", ColorChannels.Model.HSV))
	color_picker.picker_shape = Global.config_cache.get_value(
		"color_picker", "shape", DEFAULT_SHAPE
	)
	color_picker.presets_visible = true  # The recent colors
	# Make changes to the UI of the color picker by modifying its internal children
	await get_tree().process_frame
	# The MarginContainer that contains all of the color picker nodes.
	var picker_margin_container := color_picker.get_child(0, true) as MarginContainer
	picker_margin_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var picker_vbox_container := picker_margin_container.get_child(0, true) as VBoxContainer

	shapes_container = picker_vbox_container.get_child(0, true)
	shapes_container.custom_minimum_size.y = SMALLEST_SHAPE_HEIGHT
	shapes_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shapes_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hsv_rectangle = shapes_container.get_child(0, true) as Control
	hsv_rectangle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The HBoxContainer of the screen color picker, the color preview rectangle and the
	# button that lets users change the picker shape. Only the first one is used,
	# since the menu of the panel is what changes the shape.
	var sampler_cont := picker_vbox_container.get_child(1, true) as HBoxContainer
	sampler_cont.visible = false
	var pick_button := sampler_cont.get_child(0, true) as Button
	sampler_cont.remove_child(pick_button)
	pick_button.custom_minimum_size = Vector2(26, 26)
	tools_container.add_child(pick_button)
	tools_container.move_child(pick_button, 0)
	# The types of sliders, and the sliders, which are replaced by the ones above.
	(picker_vbox_container.get_child(2, true) as Control).visible = false
	(picker_vbox_container.get_child(3, true) as Control).visible = false
	swatches_button = picker_vbox_container.get_child(5, true).get_child(0, true) as HBoxContainer
	swatches_button.visible = false
	# The GridContainer that contains the swatch buttons. These are not visible in our case
	# but for some reason its h_separation needs to be set to a value larger than 4,
	# otherwise a weird bug occurs with the Recent Colors where, adding new colors
	# increases the size of the color buttons.
	var presets_container := (
		picker_vbox_container.get_child(5, true).get_child(2, true) as GridContainer
	)
	presets_container.add_theme_constant_override("h_separation", 5)
	_on_shape_changed(color_picker.picker_shape)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(left_color_rect):
		_average(left_color_rect.color, right_color_rect.color)


func _input(event: InputEvent) -> void:
	var hue_value := _mm_change_hue.get_action_distance(event)
	var sat_value := _mm_change_sat.get_action_distance(event)
	var value_value := _mm_change_value.get_action_distance(event)
	var alpha_value := _mm_change_alpha.get_action_distance(event)
	if (
		is_zero_approx(hue_value)
		and is_zero_approx(sat_value)
		and is_zero_approx(value_value)
		and is_zero_approx(alpha_value)
	):
		return
	var c: Color = Tools._slots[Tools.picking_color_for].color
	c.h += hue_value
	c.s += sat_value
	c.v += value_value
	c.a += alpha_value
	_assign_color(c)


func _on_color_picker_color_changed(color: Color) -> void:
	# Due to the decimal nature of the color values, some values get rounded off
	# unintentionally before entering this method.
	# Even though the decimal values change, the HTML code remains the same after the change.
	# So we're using this trick to convert the values back to how they are shown in
	# the color picker's UI.
	color = Color(color.to_html())
	_skip_color_picker_update = true
	# This was requested by Issue #54 on GitHub
	# Do it here instead of in Tools.assign_color in order to ensure that the
	# color picker's color value changes.
	var c: Color = Tools._slots[Tools.picking_color_for].color
	if color.a == 0:
		if color.r != c.r or color.g != c.g or color.b != c.b:
			color.a = 1
			color_picker.color.a = 1
	_assign_color(color)


## Changes the chosen color, and also its swatch if the palette is not locked.
func _assign_color(color: Color) -> void:
	var button := Tools.picking_color_for
	var palette_index := Palettes.editor.edit_selected_color(button, color)
	Tools.assign_color(color, button, false, palette_index)


func _on_shape_changed(id: ColorPicker.PickerShapeType) -> void:
	Global.config_cache.set_value("color_picker", "shape", color_picker.picker_shape)
	# All of this is needed so that the shape controls scale well when resized.
	# The internal AspectRatioContainer was removed in Godot 4.5 so we have to add our own
	# for the non-rectangular shapes.
	_hide_shape_controls()
	if id == ColorPicker.SHAPE_HSV_WHEEL:
		if is_instance_valid(hsv_wheel):
			hsv_wheel.get_parent().visible = true
		else:
			hsv_wheel = shapes_container.get_child(-1, true)
			_modify_color_shapes(hsv_wheel, false)
	elif id == ColorPicker.SHAPE_VHS_CIRCLE:
		if is_instance_valid(vhs_circle):
			vhs_circle.get_parent().visible = true
		else:
			vhs_circle = shapes_container.get_child(-2, true)
			_modify_color_shapes(vhs_circle, false)
	elif id == ColorPicker.SHAPE_OKHSL_CIRCLE:
		if is_instance_valid(okhsl_circle):
			okhsl_circle.get_parent().visible = true
		else:
			okhsl_circle = shapes_container.get_child(-2, true)
			_modify_color_shapes(okhsl_circle, false)
	elif id == ColorPicker.SHAPE_OK_HS_RECTANGLE and not is_instance_valid(ok_hs_rectangle):
		ok_hs_rectangle = shapes_container.get_child(-2, true)
		_modify_color_shapes(ok_hs_rectangle, true)
	elif id == ColorPicker.SHAPE_OK_HL_RECTANGLE and not is_instance_valid(ok_hl_rectangle):
		ok_hl_rectangle = shapes_container.get_child(-2, true)
		_modify_color_shapes(ok_hl_rectangle, true)


func _modify_color_shapes(node: Control, rectangle: bool) -> void:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not rectangle:
		var aspect_ratio_container := AspectRatioContainer.new()
		aspect_ratio_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aspect_ratio_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var node_index := node.get_index(true)
		shapes_container.remove_child(node)
		aspect_ratio_container.add_child(node)
		shapes_container.add_child(aspect_ratio_container)
		shapes_container.move_child(aspect_ratio_container, node_index)


func _hide_shape_controls() -> void:
	if is_instance_valid(hsv_wheel):
		hsv_wheel.get_parent().visible = false
	if is_instance_valid(vhs_circle):
		vhs_circle.get_parent().visible = false
	if is_instance_valid(okhsl_circle):
		okhsl_circle.get_parent().visible = false


func _on_left_color_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		Tools.picking_color_for = MOUSE_BUTTON_LEFT
		color_picker.color = left_color_rect.color
	else:
		Tools.picking_color_for = MOUSE_BUTTON_RIGHT
		color_picker.color = right_color_rect.color
	# The frame of the chosen color must not be covered.
	(left_color_rect if toggled_on else right_color_rect).get_parent().move_to_front()
	_channels.set_color(color_picker.color)
	_update_sliders()
	_average(left_color_rect.color, right_color_rect.color)


func _on_picking_color_for_changed() -> void:
	var is_left := Tools.picking_color_for == MOUSE_BUTTON_LEFT
	var color_rect := left_color_rect if is_left else right_color_rect
	(color_rect.get_parent() as Button).button_pressed = true


func reset_options() -> void:
	set_model(ColorChannels.Model.HSV)
	set_shape(DEFAULT_SHAPE)
	hide_picker_button.button_pressed = true


func set_model(model: ColorChannels.Model) -> void:
	_channels.model = model
	Global.config_cache.set_value("color_picker", "model", model)
	for i in _model_buttons.size():
		_model_buttons[i].set_pressed_no_signal(i == model)
	_update_sliders()


func set_shape(shape: ColorPicker.PickerShapeType) -> void:
	color_picker.picker_shape = shape
	_on_shape_changed(shape)


## Adds the color models and the shapes to the menu of the panel.
func fill_menu(menu: PopupMenu) -> void:
	menu.add_separator()
	for model in ColorChannels.MODEL_NAMES.size():
		menu.add_radio_check_item(ColorChannels.MODEL_NAMES[model], FIRST_MODEL_ID + model)
		menu.set_item_checked(-1, model == _channels.model)
	menu.add_separator()
	for shape in SHAPE_NAMES:
		menu.add_radio_check_item(SHAPE_NAMES[shape], FIRST_SHAPE_ID + shape)
		menu.set_item_checked(-1, shape == color_picker.picker_shape)


func press_menu_item(id: int) -> void:
	if id >= FIRST_SHAPE_ID:
		set_shape(id - FIRST_SHAPE_ID)
	else:
		set_model(id - FIRST_MODEL_ID)


func _create_sliders() -> void:
	for channel in 4:
		var slider := ColorSlider.new()
		_sliders.append(slider)
		sliders_container.add_child(slider)
		slider.value_changed.connect(_on_slider_value_changed.bind(channel))
		slider.drag_ended.connect(
			func(_value_has_changed: bool): color_picker.add_recent_preset(_channels.get_color())
		)


func _create_model_buttons() -> void:
	var group := ButtonGroup.new()
	for model in ColorChannels.MODEL_NAMES.size():
		var button := Button.new()
		button.text = ColorChannels.MODEL_NAMES[model]
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.theme_type_variation = &"IconButton"
		button.toggle_mode = true
		button.button_group = group
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(set_model.bind(model))
		_model_buttons.append(button)
		models_container.add_child(button)
		models_container.move_child(button, model)


func _update_sliders() -> void:
	for channel in _sliders.size():
		var slider := _sliders[channel]
		slider.channel_name = _channels.get_letter(channel)
		slider.tooltip_text = _channels.get_channel_name(channel)
		slider.set_block_signals(true)
		slider.max_value = _channels.get_maximum(channel)
		slider.set_block_signals(false)
		slider.set_value_no_signal_update_display(_channels.values[channel])
		slider.colors = _channels.get_band_colors(channel)
	if not hex_edit.has_focus():
		_update_hex()


func _update_hex() -> void:
	var color := _channels.get_color()
	hex_edit.text = "#" + color.to_html(color.a8 < 255).to_upper()


func _on_slider_value_changed(value: float, channel: int) -> void:
	_channels.values[channel] = value
	var color := _channels.get_color()
	# The shape can only show the hue and the saturation of colors that have them.
	var picker_color := color
	if _channels.model == ColorChannels.Model.HSV:
		var hsv := _channels.values
		picker_color = Color.from_hsv(
			hsv[0] / ColorChannels.MAX_HUE,
			maxf(hsv[1] / ColorChannels.MAX_VALUE, 0.0005),
			maxf(hsv[2] / ColorChannels.MAX_VALUE, 0.0005),
			color.a
		)
	color_picker.color = picker_color
	_on_color_picker_color_changed(color)
	_update_sliders()


func _on_hex_edit_text_submitted(text: String) -> void:
	hex_edit.release_focus()
	var color := Color.from_string(text.strip_edges(), _channels.get_color())
	color_picker.color = color
	_on_color_picker_color_changed(color)
	color_picker.add_recent_preset(color)
	_update_hex()


## Places the colors below the sliders if there is not enough space beside them.
func _update_layout() -> void:
	var is_narrow := scroll_container.size.x < SMALLEST_WIDTH_FOR_ONE_ROW
	top_container.vertical = is_narrow
	color_buttons.vertical = not is_narrow
	var separation := 0 if is_narrow else 4
	color_buttons.add_theme_constant_override(&"separation", separation)
	tools_container.add_theme_constant_override(&"h_separation", separation)


func update_color(color_info: Dictionary, button: int) -> void:
	var color = color_info.get("color", Color.WHITE)
	if Tools.picking_color_for == button and not _skip_color_picker_update:
		color_picker.color = color
	if button == MOUSE_BUTTON_RIGHT:
		right_color_rect.color = color
	else:
		left_color_rect.color = color
	if Tools.picking_color_for == button:
		_channels.set_color(color)
		_update_sliders()
	_average(left_color_rect.color, right_color_rect.color)
	_skip_color_picker_update = false


func _on_ColorSwitch_pressed() -> void:
	Tools.swap_color()


func _on_ColorDefaults_pressed() -> void:
	Tools.default_color()


func _average(color_1: Color, color_2: Color) -> void:
	var average := (color_1 + color_2) / 2.0
	var copy_button := average_color.get_parent() as Control
	copy_button.tooltip_text = str(tr("Average Color:"), "\n#", average.to_html())
	average_color.color = average


func _on_CopyAverage_button_down() -> void:
	average_color.visible = false


func _on_CopyAverage_button_up() -> void:
	average_color.visible = true


func _on_copy_average_gui_input(event: InputEvent) -> void:
	if event.is_action_released(&"left_mouse"):
		Tools.assign_color(average_color.color, MOUSE_BUTTON_LEFT)
	elif event.is_action_released(&"right_mouse"):
		Tools.assign_color(average_color.color, MOUSE_BUTTON_RIGHT)


func _on_hide_picker_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		Global.change_button_texturerect(hide_picker_button.get_child(0), "value_arrow.svg")
	else:
		Global.change_button_texturerect(hide_picker_button.get_child(0), "value_arrow_right.svg")
	shapes_container.visible = toggled_on


func _on_color_button_gui_input(event: InputEvent, source: Control) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_color_usage_menu.clear()
			if source == left_color_rect.get_parent():
				_color_usage_menu.add_item("Show where the left color is used", MOUSE_BUTTON_LEFT)
			else:
				_color_usage_menu.add_item("Show where the right color is used", MOUSE_BUTTON_RIGHT)
			_color_usage_menu.reset_size()
			_color_usage_menu.popup_on_parent(
				Rect2(source.get_global_mouse_position(), Vector2.ONE)
			)
			return
	if hide_picker_button.button_pressed:
		return
	if event is not InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		color_picker_popup.color = Tools._slots[Tools.picking_color_for].color
		color_picker_popup.picker_shape = color_picker.picker_shape
		var rect := source.get_global_rect()
		rect.position.x -= 300
		color_picker_popup_panel.popup_on_parent(rect)


func _on_color_picker_popup_color_changed(color: Color) -> void:
	_on_color_picker_color_changed(color)
	color_picker.color = color
	color_picker.picker_shape = color_picker_popup.picker_shape
	_on_shape_changed(color_picker.picker_shape)
