class_name ShaderEffectDialog
extends ImageEffect
## An image effect with a shader, whose options are created by the script.

var shader_inc: ShaderInclude
var _shader: Shader
var _options_container: VBoxContainer


func _ready() -> void:
	_shader = ShaderLoader.generate_texture_blit_shader(shader_inc)
	super()
	var preview_material := ShaderMaterial.new()
	preview_material.shader = ShaderLoader.generate_canvas_item_shader(shader_inc)
	preview.material = preview_material
	_options_container = $HSplitContainer/VBoxContainer


func commit_action(cel: Image, project := Global.current_project) -> void:
	var params := _get_params()
	if selection_checkbox.button_pressed and project.has_selection:
		var selection := project.selection_map.return_cropped_copy(project, project.size)
		params["selection"] = ImageTexture.create_from_image(selection)
	else:
		params["selection"] = null
	if has_been_confirmed:
		ShaderImageEffect.new().generate_image(cel, _shader, params, project.size)
	else:
		for param: String in params:
			preview.material.set_shader_parameter(param, params[param])


## Returns the parameters of the shader. Meant to be replaced by the inherited scripts.
func _get_params() -> Dictionary:
	return {}


## Adds a slider whose value can also be animated.
## Its value is returned by [method AnimatePanel.get_animated_value].
func _add_slider(
	property_name: String, min_value: float, max_value: float, value: float, step := 1.0
) -> ValueSlider:
	var slider: ValueSlider = preload("res://src/UI/Nodes/Sliders/ValueSlider.tscn").instantiate()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.snap_step = step
	slider.value = value
	slider.prefix = tr(property_name) + ":"
	slider.custom_minimum_size.y = 24
	_options_container.add_child(slider)
	slider.value_changed.connect(func(_value: float): update_preview())
	animate_panel.add_float_property(property_name, slider)
	return slider
