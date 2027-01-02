class_name GradientTool
extends BaseTool

enum Shape { LINEAR, RADIAL }
enum Repeat { NONE, REPEAT, MIRROR, TRUNCATE }
enum FillArea { AREA, COLORS, SELECTION }

static var gradient_shader: Shader

var gradient_shader_inc := load("res://src/Shaders/Effects/Gradient.gdshaderinc")

var _shape := Shape.LINEAR
var _selected_dither_index := 0:
	set(value):
		_selected_dither_index = value
		if value > 0:
			_selected_dither_matrix = ShaderLoader.dither_matrices[value - 1]
var _selected_dither_matrix := ShaderLoader.dither_matrices[0]
var _repeat := Repeat.NONE
var _fill_area := FillArea.AREA
var _tolerance := 0.003

var _undo_data := {}
var _click_pos: Vector2
var _click_color: Color
var _offset := Vector2i.ZERO
var _drawing := false
## The area that gets filled is known, once the drag has been where it can be drawn.
var _has_area := false
var _displace_origin := false
var _selection_tex: ImageTexture
var _palette: Palette

@onready var gradient_edit: GradientEditNode = $GradientEdit
@onready var palette_colors_button: Button = %PaletteColorsButton
@onready var shape_option_button: OptionButton = %ShapeOptionButton
@onready var dithering_option_button: OptionButton = %DitheringOptionButton
@onready var repeat_option_button: OptionButton = %RepeatOptionButton


func _init() -> void:
	if gradient_shader == null:
		gradient_shader = ShaderLoader.generate_texture_blit_shader(gradient_shader_inc)


func _ready() -> void:
	for matrix in ShaderLoader.dither_matrices:
		dithering_option_button.add_item(matrix.name)
	super()
	palette_colors_button.pressed.connect(_on_palette_colors_button_pressed)
	_connect_palette.call_deferred()


func _input(event: InputEvent) -> void:
	if _drawing:
		if event.is_action_pressed(&"shape_displace"):
			_displace_origin = true
			get_viewport().set_input_as_handled()
		elif event.is_action_released(&"shape_displace"):
			_displace_origin = false
			get_viewport().set_input_as_handled()


func get_config() -> Dictionary:
	return {
		"gradient": GradientEditNode.serialize_gradient(gradient_edit.gradient),
		"shape": _shape,
		"selected_dither_index": _selected_dither_index,
		"repeat": _repeat,
		"fill_area": _fill_area,
		"tolerance": _tolerance,
	}


func set_config(config: Dictionary) -> void:
	var gradient_dict = config.get("gradient")
	if gradient_dict:
		var gradient := GradientEditNode.deserialize_gradient(gradient_dict)
		gradient_edit.set_gradient(gradient)
	_shape = config.get("shape", _shape)
	_selected_dither_index = config.get("selected_dither_index", _selected_dither_index)
	_repeat = config.get("repeat", _repeat)
	_fill_area = config.get("fill_area", _fill_area)
	_tolerance = config.get("tolerance", _tolerance)


func update_config() -> void:
	%ShapeOptionButton.selected = _shape
	%DitheringOptionButton.selected = _selected_dither_index
	%RepeatOptionButton.selected = _repeat
	_select_fill_area_optionbutton()
	%ToleranceSlider.value = _tolerance * 255.0


func draw_start(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super(pos)
	Global.transform_content_confirmed.emit()
	_undo_data = _get_undo_data()
	var project := Global.current_project
	_has_area = false
	_drawing = project.layers[project.current_layer].can_layer_get_drawn()
	if not _drawing:
		return
	_click_pos = pos
	_offset = pos
	if project.can_pixel_get_drawn(pos):
		_set_area(pos)
		apply_gradient(pos)
		Global.canvas.sprite_changed_this_frame = true


## Prepares the area that gets filled, using the color at [param pos].
func _set_area(pos: Vector2i) -> void:
	var project := Global.current_project
	_has_area = true
	var cel := project.get_current_cel()
	var source_image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
	if Rect2i(Vector2i.ZERO, project.size).has_point(pos):
		_click_color = source_image.get_pixelv(pos)
	_selection_tex = ImageTexture.new()
	if project.has_selection:
		var selection := project.selection_map.return_cropped_copy(project, project.size)
		_selection_tex = ImageTexture.create_from_image(selection)
	if _fill_area == FillArea.AREA:
		var draw_mask := SelectionMap.new()
		draw_mask.copy_from(project.selection_map)
		draw_mask.clear()
		var flood_fill_object := FloodFillObject.new()
		flood_fill_object.tolerance = _tolerance
		flood_fill_object.flood_fill(
			pos, source_image, draw_mask, project, _select_segments.bind(project.selection_map)
		)
		_selection_tex = ImageTexture.create_from_image(draw_mask)


## If the drag has started where it can not be drawn, the color of the first pixel that can be drawn
## between the last position and [param pos] is used. Filling the whole selection needs no color.
func _find_area(pos: Vector2i) -> void:
	if _has_area or pos == _offset:
		return
	if _fill_area == FillArea.SELECTION:
		_set_area(pos)
		return
	for point in Geometry2D.bresenham_line(_offset, pos):
		if Global.current_project.can_pixel_get_drawn(point):
			_set_area(point)
			return


func draw_move(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super(pos)
	if _drawing:
		_drag_to(pos)
		if _has_area:
			apply_gradient(pos)
			Global.canvas.sprite_changed_this_frame = true


func _drag_to(pos: Vector2i) -> void:
	_find_area(pos)
	if _displace_origin:
		_click_pos += Vector2(pos - _offset)
	_offset = pos


func draw_end(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super(pos)
	if _drawing:
		_drag_to(pos)
	if _has_area:
		apply_gradient(pos)
		commit_undo()
	_undo_data.clear()
	_reset_tool()


func cancel_tool() -> void:
	super()
	restore_undo_data(_undo_data)
	_undo_data.clear()
	_reset_tool()


func _restore_image_data() -> void:
	for data in _undo_data:
		if data is Image:
			var image_data = _undo_data[data]["data"]
			var image_size := Vector2i(_undo_data[data]["width"], _undo_data[data]["height"])
			if data.get_size() != image_size:
				data.crop(image_size.x, image_size.y)
			data.set_data(
				image_size.x, image_size.y, data.has_mipmaps(), data.get_format(), image_data
			)
		elif data is BaseCel:
			data.offset = _undo_data[data]["offset"]


func _reset_tool() -> void:
	_click_pos = Vector2.ZERO
	_drawing = false
	_has_area = false
	_displace_origin = false


func apply_gradient(pos: Vector2) -> void:
	var project := Global.current_project
	var radius := pos - _click_pos
	var direction := radius
	if Input.is_action_pressed(&"shape_perfect"):
		var angle := snappedf(direction.angle(), deg_to_rad(22.5))
		direction = Vector2.from_angle(angle) * direction.length()
		var square_size := maxi(absi(radius.x), absi(radius.y))
		radius = Vector2i(square_size, square_size)
	radius /= Vector2(project.size)
	var use_color_masking := _fill_area != FillArea.SELECTION
	var params := {
		"gradient_texture": gradient_edit.texture,
		"gradient_texture_no_interpolation": gradient_edit.get_gradient_texture_no_interpolation(),
		"gradient_offset_texture": gradient_edit.get_gradient_offsets_texture(),
		"use_dithering": dithering_option_button.selected > 0,
		"selection": _selection_tex,
		"shape": _shape,
		"repeat": _repeat,
		"center": _click_pos / Vector2(project.size),
		"radius": radius,
		"dither_texture": _selected_dither_matrix.texture,
		"use_color_masking": use_color_masking,
		"color_mask": _click_color,
		"tolerance": _tolerance
	}
	params.merge(_get_linear_params(direction))
	_restore_image_data()
	var cels := _get_selected_draw_cels(false)
	for cel: PixelCel in cels:
		var image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
		var gen := ShaderImageEffect.new()
		gen.generate_image(image, gradient_shader, params, project.size)
		_blit_to_cel(cel, image)


## Returns the parameters of the shader that place the whole gradient between the center of the
## pixel where the drag has started, and the center of the pixel that is [param direction] away.
func _get_linear_params(direction: Vector2) -> Dictionary:
	var image_size := Vector2(Global.current_project.size)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	# Keeps both ends on their side of the border when the gradient repeats or gets cut off there,
	# despite the limited precision of the shader.
	var precision := image_size[image_size.max_axis_index()] * 4e-7 / direction.length()
	var margin := clampf(precision, 1e-5, 1e-3)
	if _repeat == Repeat.NONE:
		margin = -margin
	var start := margin
	if _repeat == Repeat.MIRROR:
		# The shader mirrors only the positions after the start correctly, so the gradient begins
		# an even number of repetitions before the first pixel.
		var first := Vector2(
			0.0 if direction.x > 0.0 else image_size.x, 0.0 if direction.y > 0.0 else image_size.y
		)
		var distance := (_click_pos - first).dot(direction) / direction.length_squared()
		start += 2.0 * ceilf(maxf(distance, 0.0) / 2.0)
	# How much the position in the gradient changes from one side of the image to the other.
	var slope := direction * image_size / direction.length_squared() * (1.0 - 2.0 * margin)
	var angle := Vector2(slope.x, -slope.y).angle()
	var size := 1.0 / (slope.length() * (absf(cos(angle)) + absf(sin(angle))))
	return {
		"pivot": (_click_pos + Vector2(0.5, 0.5)) / image_size,
		"angle": rad_to_deg(angle),
		"size": size,
		# The shader has the middle of the gradient at the pivot.
		"position": (0.5 - start) * size,
	}


func commit_undo() -> void:
	var project := Global.current_project
	var tile_editing_mode := TileSetPanel.tile_editing_mode
	if TileSetPanel.placing_tiles:
		tile_editing_mode = TileSetPanel.TileEditingMode.STACK
	var used_tilesets := project.update_tilemaps(_undo_data, tile_editing_mode)
	var redo_data := _get_undo_data()
	var frame := -1
	var layer := -1
	if Global.animation_timeline.animation_timer.is_stopped() and project.selected_cels.size() == 1:
		frame = project.current_frame
		layer = project.current_layer

	project.undo_redo.create_action("Draw")
	var layers_to_update := PackedInt32Array()
	for l in Global.current_project.layers:
		if l is LayerTileMap:
			if l.tileset in used_tilesets:
				layers_to_update.append(l.index)
	project.deserialize_cel_undo_data(redo_data, _undo_data)
	# We may be on a different layer during undo/redo.
	project.undo_redo.add_do_property(Global.canvas, &"mandatory_update_layers", layers_to_update)
	project.undo_redo.add_undo_property(Global.canvas, &"mandatory_update_layers", layers_to_update)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false, frame, layer))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true, frame, layer))
	project.undo_redo.commit_action()
	_undo_data.clear()


func _get_undo_data() -> Dictionary:
	var data := {}
	if Global.animation_timeline.animation_timer.is_stopped():
		Global.current_project.serialize_cel_undo_data(_get_selected_draw_cels(), data)
	else:
		var cels: Array[BaseCel]
		for frame in Global.current_project.frames:
			var cel := frame.cels[Global.current_project.current_layer]
			if not cel is PixelCel:
				continue
			cels.append(cel)
		Global.current_project.serialize_cel_undo_data(cels, data)
	return data


func _select_fill_area_optionbutton() -> void:
	%FillAreaOptions.selected = _fill_area
	%ToleranceLabel.visible = (_fill_area != FillArea.SELECTION)
	%ToleranceSlider.visible = (_fill_area != FillArea.SELECTION)


## Used when the fill area is set to similar area.
func _select_segments(
	mask: SelectionMap, segments: Array[FloodFillObject.Segment], selection_map: SelectionMap
) -> void:
	var map_is_invisible := selection_map.is_invisible()
	for c in segments.size():
		var p := segments[c]
		for px in range(p.left_position, p.right_position + 1):
			# We don't have to check again whether the point being processed is within the bounds
			_set_bit(Vector2i(px, p.y), mask, selection_map, map_is_invisible)


## Used when the fill area is set to similar area.
func _set_bit(
	p: Vector2i, mask: SelectionMap, selection_map: SelectionMap, map_is_invisible: bool
) -> void:
	if map_is_invisible or selection_map.is_pixel_selected(p):
		mask.select_pixel(p, true)


func _on_gradient_edit_updated(_gradient: Gradient, _cc: bool) -> void:
	update_config()
	save_config()


func _on_shape_option_button_item_selected(index: Shape) -> void:
	_shape = index
	update_config()
	save_config()


func _on_repeat_option_button_item_selected(index: Repeat) -> void:
	_repeat = index
	update_config()
	save_config()


func _on_dithering_option_button_item_selected(index: int) -> void:
	_selected_dither_index = index
	update_config()
	save_config()


func _on_fill_area_options_item_selected(index: FillArea) -> void:
	_fill_area = index
	update_config()
	save_config()


func _on_tolerance_slider_value_changed(value: float) -> void:
	_tolerance = value / 255.0
	update_config()
	save_config()


## The panel of the palettes may not exist yet when the tool gets created.
func _connect_palette() -> void:
	_get_palette_grid().selection_changed.connect(_update_palette_colors_button)
	Palettes.palette_selected.connect(_on_palette_selected)
	_on_palette_selected()


func _get_palette_grid() -> PaletteGrid:
	return Global.top_menu_container.palette_panel.palette_grid


func _on_palette_selected(_palette_name := "") -> void:
	if is_instance_valid(_palette):
		_palette.data_changed.disconnect(_update_palette_colors_button)
	_palette = Palettes.current_palette
	if is_instance_valid(_palette):
		_palette.data_changed.connect(_update_palette_colors_button)
	_update_palette_colors_button()


## Returns the colors in the order in which they have been selected.
func _get_palette_colors() -> PackedColorArray:
	var colors := PackedColorArray()
	var palette_grid := _get_palette_grid()
	if not is_instance_valid(_palette) or palette_grid.current_palette != _palette:
		return colors
	for index in palette_grid.selected_indices:
		var color = _palette.get_color(index)
		if color != null:
			colors.append(color)
	return colors


func _update_palette_colors_button() -> void:
	var is_disabled := _get_palette_colors().size() < 2
	Global.disable_button(palette_colors_button, is_disabled)
	palette_colors_button.tooltip_text = (
		"Select at least two colors in the palette first."
		if is_disabled
		else palette_colors_button.text
	)


func _on_palette_colors_button_pressed() -> void:
	var colors := _get_palette_colors()
	if colors.size() >= 2:
		gradient_edit.set_colors(colors)
