extends ShaderEffectDialog

enum Animate {
	RED_SHIFT,
	GREEN_SHIFT,
	BLUE_SHIFT,
	BRIGHTNESS,
	CONTRAST,
	SATURATION,
	RED,
	GREEN,
	BLUE,
	TINT_EFFECT_FACTOR
}

@onready var overflow_check_box: CheckBox = $HSplitContainer/VBoxContainer/OverflowCheckBox


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/BrightnessContrast.gdshaderinc")
	super()
	animate_panel.add_float_property("Red shift", $HSplitContainer/VBoxContainer/RedShift)
	animate_panel.add_float_property("Green shift", $HSplitContainer/VBoxContainer/GreenShift)
	animate_panel.add_float_property("Blue shift", $HSplitContainer/VBoxContainer/BlueShift)
	animate_panel.add_float_property("Brightness", $HSplitContainer/VBoxContainer/BrightnessSlider)
	animate_panel.add_float_property("Contrast", $HSplitContainer/VBoxContainer/ContrastSlider)
	animate_panel.add_float_property("Saturation", $HSplitContainer/VBoxContainer/SaturationSlider)
	animate_panel.add_float_property("Red contribution", $HSplitContainer/VBoxContainer/RedSlider)
	animate_panel.add_float_property(
		"Green contribution", $HSplitContainer/VBoxContainer/GreenSlider
	)
	animate_panel.add_float_property("Blue contribution", $HSplitContainer/VBoxContainer/BlueSlider)
	animate_panel.add_float_property(
		"Tint effect factor", $HSplitContainer/VBoxContainer/TintSlider
	)


func _get_params() -> Dictionary:
	var red_shift := animate_panel.get_animated_value(commit_idx, Animate.RED_SHIFT) / 255.0
	var green_shift := animate_panel.get_animated_value(commit_idx, Animate.GREEN_SHIFT) / 255.0
	var blue_shift := animate_panel.get_animated_value(commit_idx, Animate.BLUE_SHIFT) / 255.0
	var brightness := animate_panel.get_animated_value(commit_idx, Animate.BRIGHTNESS) / 100.0
	var contrast := animate_panel.get_animated_value(commit_idx, Animate.CONTRAST) / 100.0
	var saturation := animate_panel.get_animated_value(commit_idx, Animate.SATURATION) / 100.0
	var red := animate_panel.get_animated_value(commit_idx, Animate.RED) / 100.0
	var green := animate_panel.get_animated_value(commit_idx, Animate.GREEN) / 100.0
	var blue := animate_panel.get_animated_value(commit_idx, Animate.BLUE) / 100.0
	var tint_color: Color = $HSplitContainer/VBoxContainer/TintColorContainer/TintColor.color
	var tint_effect_factor := (
		animate_panel.get_animated_value(commit_idx, Animate.TINT_EFFECT_FACTOR) / 100.0
	)
	return {
		"red_shift": red_shift,
		"green_shift": green_shift,
		"blue_shift": blue_shift,
		"brightness": brightness,
		"contrast": contrast,
		"saturation": saturation,
		"red_value": red,
		"blue_value": blue,
		"green_value": green,
		"tint_color": tint_color,
		"tint_effect_factor": tint_effect_factor,
		"wrap_overflowing": overflow_check_box.button_pressed
	}


func _on_red_shift_value_changed(_value: float) -> void:
	update_preview()


func _on_green_shift_value_changed(_value: float) -> void:
	update_preview()


func _on_blue_shift_value_changed(_value: float) -> void:
	update_preview()


func _on_brightness_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_contrast_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_saturation_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_red_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_green_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_blue_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_tint_color_color_changed(_color: Color) -> void:
	update_preview()


func _on_tint_slider_value_changed(_value: float) -> void:
	update_preview()


func _on_overflow_check_box_toggled(_toggled_on: bool) -> void:
	update_preview()
