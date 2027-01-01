extends ShaderEffectDialog

var palette_button := Button.new()

@onready var gradient_edit: GradientEditNode = $HSplitContainer/VBoxContainer/GradientEdit


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/GradientMap.gdshaderinc")
	super()
	palette_button.text = "Use the selected colors of the palette"
	palette_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	palette_button.pressed.connect(_use_palette_colors)
	gradient_edit.add_sibling(palette_button)
	gradient_edit.updated.connect(func(_gradient: Gradient, _cc: bool): update_preview())
	about_to_popup.connect(_update_palette_button)
	_update_palette_button()


func _get_params() -> Dictionary:
	# The texture itself is only updated at the end of the frame.
	return {"gradient_map": ImageTexture.create_from_image(gradient_edit.texture.get_image())}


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
