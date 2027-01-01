class_name ShaderEffectDialog
extends CanvasImageEffect
## An image effect with a shader. The options can be created by the script.

var shader_inc: ShaderInclude
var _shader: Shader
var _options_container: VBoxContainer
## What is needed again for every change of an option, while the dialog is open.
var _source_textures: Dictionary[PixelCel, ImageTexture] = {}
var _selection_texture: ImageTexture


func _ready() -> void:
	_shader = ShaderLoader.generate_texture_blit_shader(shader_inc)
	super()
	_options_container = $HSplitContainer/VBoxContainer


func commit_action(cel: Image, project := Global.current_project) -> void:
	var params := _get_params()
	params["selection"] = _get_selection_texture(project)
	ShaderImageEffect.new().generate_image(cel, _shader, params, project.size)


## Returns the parameters of the shader. Meant to be replaced by the inherited scripts.
func _get_params() -> Dictionary:
	return {}


func _get_preview_image(cel: PixelCel) -> Image:
	var project := Global.current_project
	if project.size.x == 1 or project.size.y == 1:
		return super(cel)  # The shaders need larger images.
	if _source_textures.is_empty():
		_selection_texture = _get_selection_texture(project)
	if not _source_textures.has(cel):
		var image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
		_source_textures[cel] = ImageTexture.create_from_image(image)
	var params := _get_params()
	params["selection"] = _selection_texture
	return ShaderImageEffect.blit_texture(_source_textures[cel], _shader, params, project.size)


func _forget_sources() -> void:
	_source_textures.clear()
	_selection_texture = null
	super()


func _get_selection_texture(project: Project) -> ImageTexture:
	if not selection_checkbox.button_pressed or not project.has_selection:
		return null
	var selection := project.selection_map.return_cropped_copy(project, project.size)
	return ImageTexture.create_from_image(selection)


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
