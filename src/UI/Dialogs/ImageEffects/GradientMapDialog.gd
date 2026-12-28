extends ImageEffect

var shader_inc := load("res://src/Shaders/Effects/GradientMap.gdshaderinc")
var shader: Shader
var palette_button := Button.new()

@onready var gradient_edit: GradientEditNode = $HSplitContainer/VBoxContainer/GradientEdit


func _ready() -> void:
	shader = ShaderLoader.generate_texture_blit_shader(shader_inc)
	super()
	var sm := ShaderMaterial.new()
	sm.shader = ShaderLoader.generate_canvas_item_shader(shader_inc)
	preview.set_material(sm)
	palette_button.text = "Use the selected colors of the palette"
	palette_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	palette_button.pressed.connect(_use_palette_colors)
	gradient_edit.add_sibling(palette_button)
	about_to_popup.connect(_update_palette_button)
	_update_palette_button()


func commit_action(cel: Image, project := Global.current_project) -> void:
	var selection_tex: ImageTexture
	if selection_checkbox.button_pressed and project.has_selection:
		var selection := project.selection_map.return_cropped_copy(project, project.size)
		selection_tex = ImageTexture.create_from_image(selection)

	var gradient_texture = gradient_edit.texture
	var params := {"selection": selection_tex, "gradient_map": gradient_texture}

	if !has_been_confirmed:
		for param in params:
			preview.material.set_shader_parameter(param, params[param])
	else:
		var gen := ShaderImageEffect.new()
		gen.generate_image(cel, shader, params, project.size)


## Returns the selected colors of the palette, or if there are none,
## those from the main color to the secondary color.
func _get_palette_colors() -> PackedColorArray:
	var colors := PackedColorArray()
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return colors
	var palette_grid: PaletteGrid = Global.top_menu_container.palette_panel.palette_grid
	for index in palette_grid.get_selection_or_range():
		var color = palette.get_color(index)
		if color != null:
			colors.append(color)
	return colors


func _use_palette_colors() -> void:
	var colors := _get_palette_colors()
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(i / float(colors.size() - 1))
	var gradient: Gradient = gradient_edit.gradient.duplicate()
	gradient.offsets = offsets
	gradient.colors = colors
	gradient_edit.set_gradient(gradient)


func _update_palette_button() -> void:
	Global.disable_button(palette_button, _get_palette_colors().size() < 2)
	palette_button.tooltip_text = (
		"Select at least two colors in the palette first." if palette_button.disabled else ""
	)


func _on_GradientEdit_updated(_gradient: Gradient, _cc: bool) -> void:
	update_preview()
