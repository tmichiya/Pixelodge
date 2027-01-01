extends ShaderEffectDialog

enum Animate { HUE, SATURATION, VALUE }

@onready var hue_slider: ValueSlider = $HSplitContainer/VBoxContainer/HueSlider
@onready var sat_slider: ValueSlider = $HSplitContainer/VBoxContainer/SaturationSlider
@onready var val_slider: ValueSlider = $HSplitContainer/VBoxContainer/ValueSlider
@onready var overflow_check_box: CheckBox = $HSplitContainer/VBoxContainer/OverflowCheckBox


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/HSV.gdshaderinc")
	super()
	# Set as in enum.
	animate_panel.add_float_property("Hue", hue_slider)
	animate_panel.add_float_property("Saturation", sat_slider)
	animate_panel.add_float_property("Value", val_slider)


func _about_to_popup() -> void:
	_reset()
	super._about_to_popup()


func _get_params() -> Dictionary:
	var hue = animate_panel.get_animated_value(commit_idx, Animate.HUE)
	var sat = animate_panel.get_animated_value(commit_idx, Animate.SATURATION)
	var val = animate_panel.get_animated_value(commit_idx, Animate.VALUE)
	return {
		"hue": hue,
		"saturation": sat,
		"value": val,
		"wrap_overflowing": overflow_check_box.button_pressed
	}


func _reset() -> void:
	hue_slider.value = 0
	sat_slider.value = 0
	val_slider.value = 0
	has_been_confirmed = false


func _on_HueSlider_value_changed(_value: float) -> void:
	update_preview()


func _on_SaturationSlider_value_changed(_value: float) -> void:
	update_preview()


func _on_ValueSlider_value_changed(_value: float) -> void:
	update_preview()


func _on_overflow_check_box_toggled(_toggled_on: bool) -> void:
	update_preview()
