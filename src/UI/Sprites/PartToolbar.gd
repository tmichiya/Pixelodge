class_name PartToolbar
extends HFlowContainer
## Shows and changes the properties of the selected parts of the current [SpriteClip].

const FLIP_H_ICON := preload("res://assets/graphics/misc/mirror_x.svg")
const FLIP_V_ICON := preload("res://assets/graphics/misc/mirror_y.svg")
const BLEND_MODES: Dictionary[String, BaseLayer.BlendModes] = {
	"Normal": BaseLayer.BlendModes.NORMAL,
	"Darken": BaseLayer.BlendModes.DARKEN,
	"Multiply": BaseLayer.BlendModes.MULTIPLY,
	"Color burn": BaseLayer.BlendModes.COLOR_BURN,
	"Lighten": BaseLayer.BlendModes.LIGHTEN,
	"Screen": BaseLayer.BlendModes.SCREEN,
	"Color dodge": BaseLayer.BlendModes.COLOR_DODGE,
	"Add": BaseLayer.BlendModes.ADD,
	"Overlay": BaseLayer.BlendModes.OVERLAY,
	"Soft light": BaseLayer.BlendModes.SOFT_LIGHT,
	"Hard light": BaseLayer.BlendModes.HARD_LIGHT,
	"Difference": BaseLayer.BlendModes.DIFFERENCE,
	"Exclusion": BaseLayer.BlendModes.EXCLUSION,
	"Hue": BaseLayer.BlendModes.HUE,
	"Saturation": BaseLayer.BlendModes.SATURATION,
	"Color": BaseLayer.BlendModes.COLOR,
	"Luminosity": BaseLayer.BlendModes.LUMINOSITY,
	"Subtract": BaseLayer.BlendModes.SUBTRACT,
}

var x_edit := LineEdit.new()
var y_edit := LineEdit.new()
var flip_h_button := Button.new()
var flip_v_button := Button.new()
var rotation_button := OptionButton.new()
var blend_mode_button := OptionButton.new()
var opacity_slider := ValueSlider.new()

var _sprites: SpriteClips


func _init() -> void:
	for axis in 2:
		var label := Label.new()
		label.text = ["X:", "Y:"][axis]
		add_child(label)
		var edit: LineEdit = [x_edit, y_edit][axis]
		edit.custom_minimum_size.x = 48
		edit.tooltip_text = "The distance from the pivot"
		edit.text_submitted.connect(func(_text: String): _submit_offset(axis))
		edit.focus_exited.connect(_submit_offset.bind(axis))
		add_child(edit)
	flip_h_button.icon = FLIP_H_ICON
	flip_h_button.tooltip_text = "Flip horizontally"
	flip_h_button.pressed.connect(toggle_property.bind(&"flip_h"))
	flip_v_button.icon = FLIP_V_ICON
	flip_v_button.tooltip_text = "Flip vertically"
	flip_v_button.pressed.connect(toggle_property.bind(&"flip_v"))
	for button: Button in [flip_h_button, flip_v_button]:
		button.toggle_mode = true
		add_child(button)
	for text: String in ["No rotation", "Right 90°", "180°", "Left 90°"]:
		rotation_button.add_item(text)
	rotation_button.tooltip_text = "Rotation"
	rotation_button.item_selected.connect(func(index: int): set_property(&"rotation", index))
	add_child(rotation_button)
	for text in BLEND_MODES:
		blend_mode_button.add_item(BlendModeMenu.get_mode_text(text), BLEND_MODES[text])
	blend_mode_button.tooltip_text = "Blend mode"
	blend_mode_button.item_selected.connect(
		func(index: int): set_property(&"blend_mode", blend_mode_button.get_item_id(index))
	)
	add_child(blend_mode_button)
	opacity_slider.prefix = "Opacity:"
	opacity_slider.suffix = "%"
	opacity_slider.custom_minimum_size = Vector2(120, 24)
	opacity_slider.value_changed.connect(
		func(value: float): set_property(&"opacity", value / 100.0)
	)
	add_child(opacity_slider)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for i in blend_mode_button.item_count:
			var mode_name: String = BLEND_MODES.keys()[i]
			blend_mode_button.set_item_text(i, BlendModeMenu.get_mode_text(mode_name))


func set_sprites(sprites: SpriteClips) -> void:
	_sprites = sprites
	refresh()


## Has to be called when the clips or the selection have changed.
func refresh() -> void:
	var parts := _sprites.get_current().get_selected_parts()
	for control: Control in [flip_h_button, flip_v_button, rotation_button, blend_mode_button]:
		(control as BaseButton).disabled = parts.is_empty()
	opacity_slider.editable = not parts.is_empty()
	for axis in 2:
		var edit: LineEdit = [x_edit, y_edit][axis]
		edit.editable = not parts.is_empty()
		var values := parts.map(func(part: SpritePart): return part.offset[axis])
		var is_same: bool = not values.is_empty() and values.min() == values.max()
		edit.text = str(values[0]) if is_same else ""
		edit.set_meta(&"shown_text", edit.text)
	flip_h_button.set_pressed_no_signal(_are_all_set(parts, &"flip_h"))
	flip_v_button.set_pressed_no_signal(_are_all_set(parts, &"flip_v"))
	if parts.is_empty():
		return
	rotation_button.selected = parts[0].rotation
	blend_mode_button.selected = blend_mode_button.get_item_index(parts[0].blend_mode)
	opacity_slider.set_value_no_signal_update_display(parts[0].opacity * 100)


func set_property(property: StringName, value: Variant) -> void:
	var parts := _sprites.get_current().get_selected_parts()
	if parts.is_empty():
		return
	_sprites.edit(
		"Change part properties",
		func():
			for part in parts:
				part.set(property, value),
		true
	)


## Turns the property off if it is on for all of the selected parts. Otherwise, turns it on.
func toggle_property(property: StringName) -> void:
	set_property(property, not _are_all_set(_sprites.get_current().get_selected_parts(), property))


func _are_all_set(parts: Array[SpritePart], property: StringName) -> bool:
	return not parts.is_empty() and parts.all(func(part: SpritePart): return part.get(property))


func _submit_offset(axis: int) -> void:
	var edit: LineEdit = [x_edit, y_edit][axis]
	if edit.text == edit.get_meta(&"shown_text", "") or not edit.text.is_valid_int():
		return
	var parts := _sprites.get_current().get_selected_parts()
	var value := edit.text.to_int()
	_sprites.edit(
		"Change part properties",
		func():
			for part in parts:
				part.offset[axis] = value
	)
