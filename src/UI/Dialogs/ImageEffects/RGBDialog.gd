extends ShaderEffectDialog

var _sliders: Array[ValueSlider] = []


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/BrightnessContrast.gdshaderinc")
	super()
	for channel: String in ["Red", "Green", "Blue"]:
		_sliders.append(_add_slider(channel, -255, 255, 0))


func _about_to_popup() -> void:
	for slider in _sliders:
		slider.value = 0
	super()


func _get_params() -> Dictionary:
	var params := {
		"brightness": 0.0,
		"contrast": 1.0,
		"saturation": 1.0,
		"red_value": 1.0,
		"green_value": 1.0,
		"blue_value": 1.0,
		"tint_color": Color.WHITE,
		"tint_effect_factor": 0.0,
		"wrap_overflowing": false,
	}
	for i in 3:
		var parameter: String = ["red_shift", "green_shift", "blue_shift"][i]
		params[parameter] = animate_panel.get_animated_value(commit_idx, i) / 255.0
	return params
