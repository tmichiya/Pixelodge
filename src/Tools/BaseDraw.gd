class_name BaseDrawTool
extends BaseTool

const IMAGE_BRUSHES := [Brushes.FILE, Brushes.RANDOM_FILE, Brushes.CUSTOM]

var _brush := Brushes.get_default_brush()
var _brush_size := 1
var _brush_size_dynamics := 1
var _brush_density := 100
var _brush_flip_x := false
var _brush_flip_y := false
var _brush_transposed := false
var _cache_limit := 3
var _brush_interpolate := 0
var _brush_image := Image.new()
var _orignal_brush_image := Image.new()  ## Contains the original _brush_image, without resizing
var _brush_texture := ImageTexture.new()
var _brush_image_key := []  ## Everything that [member _brush_image] has been created from.
## True if every pixel of [member _brush_image] is either fully opaque or fully transparent.
var _is_brush_image_opaque := false
var _strength := 1.0
var _is_eraser := false

var _undo_data := {}
var _drawer := Drawer.new()
var _mask := PackedFloat32Array()
var _mirror_brushes := {}

var _draw_line := false
var _line_start := Vector2i.ZERO
var _line_end := Vector2i.ZERO
## Whether [member Tools.straight_line_mode] has an effect on the lines of this tool.
var _supports_even_lines := false
var _is_line_even := false  ## Whether the ends of the current line are from [EvenLine].

var _indicator := BitMap.new()
var _polylines := []
var _line_polylines := []
## The last indicator that has been created, with its polylines and what it depends on, which is
## the type and the size of the brush, and [member _brush_image_key].
var _cached_indicator := []
var _painter := BrushPainter.new(self)
var _preview_key := []  ## Everything that the current preview depends on.
var _preview_texture := ImageTexture.new()

# Memorize some stuff when doing brush strokes
var _stroke_project: Project
var _stroke_images: Dictionary[Image, Variant]
var _is_mask_size_zero := true
var _stroke_selection_rect := Rect2i()  ## The area that is selected in the selection map.
## Images in indexed mode that a brush has changed. Their indices still have to be updated.
var _unconverted_images: Dictionary[Image, bool] = {}
var _is_drawing_points := false  ## True if [method _convert_images] gets called afterwards.
var _mm_action: Keychain.MouseMovementInputAction
var _is_using_mm_action := false


func _ready() -> void:
	super._ready()
	if tool_slot.button == MOUSE_BUTTON_RIGHT:
		$Brush/BrushSize.allow_global_input_events = not Global.share_options_between_tools
		Global.share_options_between_tools_changed.connect(
			func(enabled): $Brush/BrushSize.allow_global_input_events = not enabled
		)
		_update_mm_action("mm_change_brush_size")
		Keychain.action_changed.connect(_update_mm_action)
		Keychain.profile_switched.connect(func(_prof): _update_mm_action("mm_change_brush_size"))
	else:
		_mm_action = Keychain.actions[&"mm_change_brush_size"] as Keychain.MouseMovementInputAction
	Global.cel_switched.connect(update_brush)
	Global.dynamics_changed.connect(_reset_dynamics)
	Tools.color_changed.connect(_on_Color_changed)
	Global.brushes_popup.brush_removed.connect(_on_Brush_removed)


func _input(event: InputEvent) -> void:
	if Input.is_action_just_released(&"mm_change_brush_size", true):
		_is_using_mm_action = false
	for action in [&"undo", &"redo"]:
		if Input.is_action_pressed(action):
			return
	# If options are being shared, no need to change the brush size on the right tool slots,
	# otherwise it will be changed twice on both left and right tools.
	if tool_slot.button == MOUSE_BUTTON_RIGHT and Global.share_options_between_tools:
		return

	# In the Edge3 mode, Control + Shift is for snapped lines that can be drawn without dragging.
	if Tools.edge3_pen.is_active() and Input.is_action_pressed(&"draw_create_line"):
		_is_using_mm_action = false
		return

	# Do not allow brush resizing at the same time as drawing.
	# Otherwise, we have cases such as drawing snapped lines using Control + Shift
	# and resizing brush at the same time, which is very annoying.
	if (
		Input.is_action_pressed(&"activate_left_tool")
		or Input.is_action_pressed(&"activate_right_tool")
	):
		_is_using_mm_action = false
		return
	if Input.is_action_just_pressed(&"mm_change_brush_size", true):
		_is_using_mm_action = true
	if _is_using_mm_action:
		var brush_size_value := _mm_action.get_action_distance_int(event, true)
		$Brush/BrushSize.value += brush_size_value


## Buttons do not run their shortcuts while the panel of the tool options is hidden.
func _shortcut_input(event: InputEvent) -> void:
	var container: Container = $TransformButtonsContainer
	if not container.visible or container.is_visible_in_tree() or not event.is_pressed():
		return
	for button: Button in container.get_children():
		if button.shortcut != null and button.shortcut.matches_event(event):
			button.pressed.emit()
			get_viewport().set_input_as_handled()
			return


func _on_BrushType_pressed() -> void:
	if not Global.brushes_popup.brush_selected.is_connected(_on_Brush_selected):
		Global.brushes_popup.brush_selected.connect(_on_Brush_selected, CONNECT_ONE_SHOT)
	# Now we set position and columns
	var tool_option_container = get_node("../../")
	var brush_button = $Brush/Type
	var pop_position = brush_button.global_position + Vector2(0, brush_button.size.y)
	var size_x = tool_option_container.size.x
	var size_y = tool_option_container.size.y - $Brush.position.y - $Brush.size.y
	var columns := int(size_x / 36) - 1  # 36 is the size of BrushButton.tscn
	var categories = Global.brushes_popup.get_node("Background/Brushes/Categories")
	for child in categories.get_children():
		if child is GridContainer:
			child.columns = columns
	var rect := Rect2(pop_position, Vector2(size_x, size_y))
	PopupPlace.open(Global.brushes_popup, brush_button, rect)
	Tools.flip_rotated.emit(_brush_flip_x, _brush_flip_y, _brush_transposed)


func _on_Brush_selected(brush: Brushes.Brush) -> void:
	_brush = brush
	_brush_flip_x = false
	_brush_flip_y = false
	_brush_transposed = false
	update_brush()
	save_config()


func get_brush_size() -> int:
	return _brush_size


func set_brush_size(brush_size: int) -> void:
	$Brush/BrushSize.value = brush_size


func _on_BrushSize_value_changed(value: float) -> void:
	_brush_size = int(value)
	_brush_size_dynamics = _brush_size
	_cache_limit = (_brush_size * _brush_size) * 3  # This equation seems the best match
	update_config()
	save_config()


func _reset_dynamics() -> void:
	_brush_size_dynamics = _brush_size
	_cache_limit = (_brush_size * _brush_size) * 3  # This equation seems the best match
	update_config()
	save_config()


func _on_density_value_slider_value_changed(value: int) -> void:
	_brush_density = value
	update_config()
	save_config()


func _on_InterpolateFactor_value_changed(value: float) -> void:
	_brush_interpolate = int(value)
	update_config()
	save_config()


func _on_Color_changed(_color_info: Dictionary, _button: int) -> void:
	update_brush()


func _on_Brush_removed(brush: Brushes.Brush) -> void:
	if brush == _brush:
		_brush = Brushes.get_default_brush()
		update_brush()
		save_config()


func get_config() -> Dictionary:
	return {
		"brush_type": _brush.type,
		"brush_index": _brush.index,
		"brush_size": _brush_size,
		"brush_density": _brush_density,
		"brush_interpolate": _brush_interpolate,
	}


func set_config(config: Dictionary) -> void:
	var type: int = config.get("brush_type", _brush.type)
	var index: int = config.get("brush_index", _brush.index)
	_brush = Global.brushes_popup.get_brush(type, index)
	_brush_size = config.get("brush_size", _brush_size)
	_brush_size_dynamics = _brush_size
	_brush_density = config.get("brush_density", _brush_density)
	_brush_interpolate = config.get("brush_interpolate", _brush_interpolate)


func update_config() -> void:
	$Brush/BrushSize.value = _brush_size
	$DensityValueSlider.value = _brush_density
	$ColorInterpolation.value = _brush_interpolate
	update_brush()


func update_brush() -> void:
	$Brush/BrushSize.suffix = "px"  # Assume we are using default brushes
	if Tools.is_placing_tiles():
		var tilemap_cel := Global.current_project.get_current_cel() as CelTileMap
		var tileset := tilemap_cel.tileset
		var tile_index := clampi(TileSetPanel.selected_tile_index, 0, tileset.tiles.size() - 1)
		var tile_image := tileset.tiles[tile_index].image
		tile_image = tilemap_cel.transform_tile(
			tile_image,
			TileSetPanel.is_flipped_h,
			TileSetPanel.is_flipped_v,
			TileSetPanel.is_transposed
		)
		_brush_image_key = []
		_brush_image.copy_from(tile_image)
		_brush_texture = ImageTexture.create_from_image(_brush_image)
	else:
		match _brush.type:
			Brushes.PIXEL:
				_brush_texture = ImageTexture.create_from_image(
					load("res://assets/graphics/pixel_image.png")
				)
				_stroke_dimensions = Vector2.ONE * _brush_size
			Brushes.CIRCLE:
				_brush_texture = ImageTexture.create_from_image(
					load("res://assets/graphics/circle_9x9.png")
				)
				_stroke_dimensions = Vector2.ONE * _brush_size
			Brushes.FILLED_CIRCLE:
				_brush_texture = ImageTexture.create_from_image(
					load("res://assets/graphics/circle_filled_9x9.png")
				)
				_stroke_dimensions = Vector2.ONE * _brush_size
			Brushes.FILE, Brushes.RANDOM_FILE, Brushes.CUSTOM:
				$Brush/BrushSize.suffix = "00 %"  # Use a different size convention on images
				if _brush.random.size() <= 1:
					_orignal_brush_image = _brush.image
				else:
					var random := randi() % _brush.random.size()
					_orignal_brush_image = _brush.random[random]
				_update_brush_image()
	_update_brush_indicator()
	$Brush/Type/Texture.texture = _brush_texture
	$DensityValueSlider.visible = _brush.type not in IMAGE_BRUSHES
	$ColorInterpolation.visible = _brush.type in IMAGE_BRUSHES
	$TransformButtonsContainer.visible = _brush.type in IMAGE_BRUSHES
	Global.canvas.indicators.queue_redraw()


func update_random_image() -> void:
	if _brush.type != Brushes.RANDOM_FILE:
		return
	var random := randi() % _brush.random.size()
	_brush_image_key = []
	_brush_image = _create_blended_brush_image(_brush.random[random])
	_orignal_brush_image = _brush_image
	update_brush_image_flip_and_rotate()
	_brush_texture = ImageTexture.create_from_image(_brush_image)
	_indicator = _create_brush_indicator()
	update_mirror_brush()


## Creates the image that gets drawn, if something that it depends on has changed.
func _update_brush_image() -> void:
	var original := _orignal_brush_image
	var key := [
		original.get_size(),
		original.get_format(),
		original.get_data(),
		_brush_size_dynamics,
		_brush_interpolate,
		tool_slot.color if _brush_interpolate > 0 else Color.WHITE,
		_brush_transposed,
		_brush_flip_x,
		_brush_flip_y
	]
	if key == _brush_image_key:
		return
	_brush_image_key = key
	_brush_image = _create_blended_brush_image(original)
	update_brush_image_flip_and_rotate()
	_brush_texture = ImageTexture.create_from_image(_brush_image)
	update_mirror_brush()
	_stroke_dimensions = _brush_image.get_size()


func update_mirror_brush() -> void:
	_mirror_brushes.clear()
	_mirror_brushes.x = _brush_image.duplicate()
	_mirror_brushes.x.flip_x()
	_mirror_brushes.y = _brush_image.duplicate()
	_mirror_brushes.y.flip_y()
	_mirror_brushes.xy = _mirror_brushes.x.duplicate()
	_mirror_brushes.xy.flip_y()


func update_brush_image_flip_and_rotate() -> void:
	if _brush_transposed == true:
		_brush_image.rotate_90(COUNTERCLOCKWISE)
	if _brush_flip_x == true:
		_brush_image.flip_x()
	if _brush_flip_y == true:
		_brush_image.flip_y()


func update_mask(can_skip := true) -> void:
	_painter.reset_stroke()
	_stroke_selection_rect = Rect2i()
	if can_skip and Tools.dynamics_alpha == Tools.Dynamics.NONE:
		if _mask:
			_mask = PackedFloat32Array()
		return
	_is_mask_size_zero = false
	_mask = PackedFloat32Array()
	_mask.resize(Global.current_project.size.x * Global.current_project.size.y)
	_mask.fill(0.0)


func update_line_polylines(start: Vector2i, end: Vector2i) -> void:
	var indicator := _create_line_indicator(_indicator, start, end)
	_line_polylines = _create_polylines(indicator)


func get_used_colors() -> Variant:
	if _is_eraser:
		return PackedColorArray()
	if Tools.is_placing_tiles() or not _is_drawing_with_color():
		return null
	if _brush.type == Brushes.RANDOM_FILE:
		return null
	if is_image_brush():
		var images: Array[Image] = [_brush_image]
		return CanvasColors.sort(CanvasColors.count(images))
	var colors := PackedColorArray([tool_slot.color])
	if Tools.dithering.is_enabled() and Tools.dithering.is_mixing_colors:
		var is_left := tool_slot.button == MOUSE_BUTTON_LEFT
		colors.append(
			Tools.get_assigned_color(MOUSE_BUTTON_RIGHT if is_left else MOUSE_BUTTON_LEFT)
		)
	return colors


func prepare_undo() -> void:
	Tools.hidden_area_lock.clear_cache()
	Palettes.registration.prepare_stroke(get_used_colors())
	_undo_data = _get_undo_data()


func commit_undo(action := "Draw") -> void:
	var project := Global.current_project
	var layer := project.layers[project.current_layer]
	if layer is Layer3D:
		var properties: Array[Layer3D.Property]
		for mat in materials_3d:
			var image := materials_3d[mat][0] as Image
			var surface_index := materials_3d[mat][1] as int
			var original_tex := ImageTexture.create_from_image(image)
			var new_tex := ImageTexture.create_from_image(mat.albedo_texture.get_image())
			mat.albedo_texture.update(image)
			var property_path := "mesh:surface_%s/material:albedo_texture" % surface_index
			if drawing_on_3d_node.mesh is PrimitiveMesh:
				property_path = "mesh:material:albedo_texture"
			var property := Layer3D.Property.new(property_path, new_tex, original_tex)
			properties.append(property)
		layer.update_animation_track(drawing_on_3d_node, properties, project.current_frame)
	else:
		Global.canvas.update_selected_cels_textures(project)
		var tile_editing_mode := TileSetPanel.tile_editing_mode
		if TileSetPanel.placing_tiles:
			tile_editing_mode = TileSetPanel.TileEditingMode.STACK
		var used_tilesets := project.update_tilemaps(_undo_data, tile_editing_mode)
		var redo_data := _get_undo_data()
		var frame_index := -1
		var layer_index := -1
		if (
			Global.animation_timeline.animation_timer.is_stopped()
			and project.selected_cels.size() == 1
		):
			frame_index = project.current_frame
			layer_index = project.current_layer
		var layers_to_update := PackedInt32Array()
		for l in Global.current_project.layers:
			if l is LayerTileMap:
				if l.tileset in used_tilesets:
					layers_to_update.append(l.index)
		project.undo_redo.create_action(action)
		Palettes.registration.note_colors(get_used_colors())
		project.deserialize_cel_undo_data(redo_data, _undo_data)
		# we may be on a different layer during undo/redo
		project.undo_redo.add_do_property(
			Global.canvas, "mandatory_update_layers", layers_to_update
		)
		project.undo_redo.add_undo_property(
			Global.canvas, "mandatory_update_layers", layers_to_update
		)
		project.undo_redo.add_do_method(Global.undo_or_redo.bind(false, frame_index, layer_index))
		project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true, frame_index, layer_index))
		project.undo_redo.commit_action()

	_undo_data.clear()


func draw_tool(pos: Vector2i) -> void:
	_prepare_tool()
	if not _painter.draw_points([pos]):
		_lock_selection(true)
		_is_drawing_points = true
		for coord in _draw_tool(pos):
			_set_pixel_no_cache(coord)
		_is_drawing_points = false
		_lock_selection(false)
		_convert_images()


func draw_end(pos: Vector2i) -> void:
	super.draw_end(pos)
	_reset_stroke()
	SteamManager.set_achievement("ACH_FIRST_PIXEL")


func cancel_tool() -> void:
	super()
	restore_undo_data(_undo_data)
	Palettes.registration.cancel_stroke()
	_undo_data.clear()
	for mat in materials_3d:
		mat.albedo_texture.update(materials_3d[mat][0])
	_draw_line = false
	cursor_text = ""
	_reset_stroke()


## Finding the area of the selection takes long, so only do it once for many pixels.
func _lock_selection(locked: bool) -> void:
	var project := Global.current_project
	if project.has_selection and project.selection_map.is_offset_negative(project):
		project.selection_map.lock_selection_rect(project, locked)


## Clears the data that are only needed during a stroke.
func _reset_stroke() -> void:
	_stroke_project = null
	_stroke_images = {}
	drawing_on_3d_node = null
	materials_3d = {}
	_brush_size_dynamics = _brush_size
	_stroke_selection_rect = Rect2i()
	if is_image_brush():
		_update_brush_image()
	_update_brush_indicator()


func draw_tile(pos: Vector2i) -> void:
	var mirrored_positions := Tools.get_mirrored_positions(pos, Global.current_project)
	var tile_index := 0 if _is_eraser else TileSetPanel.selected_tile_index
	for cel in _get_selected_draw_cels():
		if cel is not CelTileMap:
			return
		var tilemap_cel := cel as CelTileMap
		var tile_positions: Array[Vector2i] = []
		tile_positions.resize(mirrored_positions.size() + 1)
		tile_positions[0] = tilemap_cel.get_cell_position(pos, true)
		for i in mirrored_positions.size():
			tile_positions[i + 1] = tilemap_cel.get_cell_position(mirrored_positions[i], true)
		if TileSetPanel.autotiling_enabled:
			tilemap_cel.autotile(tile_positions, tile_index == 0)
		else:
			for tile_position in tile_positions:
				var cell := tilemap_cel.get_cell_at(tile_position)
				tilemap_cel.set_index(cell, tile_index)


func _prepare_tool() -> void:
	if !Global.current_project.layers[Global.current_project.current_layer].can_layer_get_drawn():
		return
	_brush_size_dynamics = _brush_size
	var strength := Tools.get_alpha_dynamic(_strength)
	var max_increment := maxi(1, _brush_size + Tools.brush_size_max_increment)
	if Tools.dynamics_size == Tools.Dynamics.PRESSURE:
		_brush_size_dynamics = roundi(lerpf(_brush_size, max_increment, Tools.pen_pressure))
	elif Tools.dynamics_size == Tools.Dynamics.VELOCITY:
		_brush_size_dynamics = roundi(lerpf(_brush_size, max_increment, Tools.mouse_velocity))
	_drawer.pixel_perfect = Tools.pixel_perfect if _brush_size == 1 else false
	_drawer.color_op.strength = strength
	_update_brush_indicator()
	# Memorize current project
	_stroke_project = Global.current_project
	# Memorize the frame/layer we are drawing on rather than fetching it on every pixel
	_stroke_images = _get_selected_draw_images()
	# This may prevent a few tests when setting pixels
	_is_mask_size_zero = _mask.size() == 0
	if is_image_brush():
		_update_brush_image()


## Make sure to always have invoked _prepare_tool() before this. This computes the coordinates to be
## drawn if it can (except for the generic brush, when it's actually drawing them)
func _draw_tool(pos: Vector2, draw_brush := true) -> PackedVector2Array:
	if !Global.current_project.layers[Global.current_project.current_layer].can_layer_get_drawn():
		return PackedVector2Array()  # empty fallback
	if Tools.is_placing_tiles():
		return _compute_draw_tool_pixel(pos)
	match _brush.type:
		Brushes.PIXEL:
			return _compute_draw_tool_pixel(pos)
		Brushes.CIRCLE, Brushes.FILLED_CIRCLE:
			return _compute_draw_tool_circle(pos)
		_:
			if draw_brush:
				draw_tool_brush(pos)
			else:
				return _compute_draw_tool_image(pos, _brush_image)
	return PackedVector2Array()  # empty fallback


func draw_fill_gap(start: Vector2i, end: Vector2i) -> void:
	var project := Global.current_project
	var pixel_coords := Geometry2D.bresenham_line(start, end)
	if _draw_line:
		pixel_coords = _get_line_points(start, end)
	pixel_coords.pop_front()
	if project.get_current_cel() is Cel3D:
		var layer := project.layers[project.current_layer] as Layer3D
		var object_coords: Array[Vector2i] = []
		for pos in pixel_coords:
			var draw_pos := draw_on_3d_object(pos, layer, false)
			if draw_pos != Vector2.INF:
				object_coords.append(Vector2i(draw_pos))
		if object_coords.is_empty():
			return
		pixel_coords = object_coords
	_prepare_tool()
	if not _painter.draw_points(pixel_coords):
		_lock_selection(true)
		_is_drawing_points = true
		for coord in get_coords_to_draw(pixel_coords):
			_set_pixel_no_cache(coord)
		_is_drawing_points = false
		_lock_selection(false)
		_convert_images()


func get_coords_to_draw(points: Array[Vector2i], draw_brush := true) -> PackedVector2Array:
	if _brush_size_dynamics == 1 and not _spacing_mode and not is_image_brush():
		return points
	# This needs to be a dictionary to ensure duplicate coordinates are not being added
	var coords_to_draw: Dictionary[Vector2, int] = {}
	for current_pixel_coord in points:
		if _spacing_mode:
			current_pixel_coord = get_spacing_position(current_pixel_coord)
		for coord in _draw_tool(current_pixel_coord, draw_brush):
			coords_to_draw[coord] = 0
	return coords_to_draw.keys()


## Returns [code]true[/code] if the preview of a shape has to be created again, because something
## of [param key], the brush, the mirrors or the project is different from the last time.
func _is_preview_outdated(key: Array) -> bool:
	var project := Global.current_project
	key = (
		key
		+ [
			_painter.get_brush(),
			project,
			project.size,
			Tools.horizontal_mirror,
			Tools.vertical_mirror,
			Tools.diagonal_xy_mirror,
			Tools.diagonal_x_minus_y_mirror,
			project.x_symmetry_point,
			project.y_symmetry_point,
			project.xy_symmetry_point,
			project.x_minus_y_symmetry_point,
		]
	)
	if key == _preview_key and Global.canvas.previews_sprite.texture == _preview_texture:
		return false
	_preview_key = key
	return true


## Returns the area where pixels are visible in the preview, either directly or in a mirror.
func _get_preview_area() -> Rect2i:
	var project := Global.current_project
	var area := Rect2i(Vector2i.ZERO, project.size)
	var last := project.size - Vector2i.ONE
	if Tools.horizontal_mirror:
		area = area.expand(Tools.calculate_mirror_horizontal(last, project))
		area = area.expand(
			Tools.calculate_mirror_horizontal(Vector2i.ZERO, project) + Vector2i.RIGHT
		)
	if Tools.vertical_mirror:
		area = area.expand(Tools.calculate_mirror_vertical(last, project))
		area = area.expand(Tools.calculate_mirror_vertical(Vector2i.ZERO, project) + Vector2i.DOWN)
	return area


## Shows the outline of [param mask] on the canvas, together with its mirrored copies.
func _show_preview(mask: DrawMask) -> void:
	var project := Global.current_project
	var canvas_rect := Rect2i(Vector2i.ZERO, project.size)
	if Tools.diagonal_xy_mirror or Tools.diagonal_x_minus_y_mirror:
		# Pixels outside of the canvas are not drawn in the mirrors.
		mask = mask.cropped(canvas_rect)
	var masks: Array[DrawMask] = [mask]
	for mirror in BrushPainter.get_mirrors(project):
		masks.append(mask.transformed(mirror[0], mirror[1], mirror[2]))
	var area := Rect2i()
	for i in masks.size():
		masks[i] = masks[i].cropped(canvas_rect).shrunk()
		if masks[i].rect.has_area():
			area = area.merge(masks[i].rect) if area.has_area() else masks[i].rect
	var sprite := Global.canvas.previews_sprite
	if not area.has_area():
		sprite.texture = null
		return
	# The outline is only drawn next to transparent pixels, except for the edges of the canvas.
	var preview := DrawMask.new(area.grow(1).intersection(canvas_rect))
	for part in masks:
		preview.add_mask(part)
	_preview_texture.set_image(preview.image)
	sprite.texture = _preview_texture
	sprite.position = preview.rect.position


func _clear_preview() -> void:
	_preview_key = []
	Global.canvas.previews_sprite.texture = null
	Global.canvas.previews_sprite.position = Vector2.ZERO


func is_image_brush() -> bool:
	return _brush.type in [Brushes.FILE, Brushes.RANDOM_FILE, Brushes.CUSTOM]


func draw_on_3d_object(pos: Vector2, layer: Layer3D, clear_mat := true) -> Vector2:
	var object_data := get_3d_node_uvs(pos, layer.camera)
	if object_data.is_empty():
		if clear_mat:
			drawing_on_3d_node = null
			materials_3d = {}
		return Vector2.INF
	var mesh_instance := object_data[0] as MeshInstance3D
	if mesh_instance.mesh.get_surface_count() == 0:
		if clear_mat:
			drawing_on_3d_node = null
			materials_3d = {}
		return Vector2.INF
	var uv := object_data[1] as Vector2
	var surface_index := object_data[2] as int
	var image: ImageExtended
	if mesh_instance.mesh.surface_get_material(surface_index) == null:
		var mat := StandardMaterial3D.new()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mesh_instance.mesh.surface_set_material(surface_index, mat)
		image = ImageExtended.create_custom(
			64, 64, false, Global.current_project.get_image_format(), false
		)
		mat.albedo_texture = ImageTexture.create_from_image(image)
		drawing_on_3d_node = mesh_instance
		materials_3d[mat] = [image, surface_index]
	else:
		var mat := mesh_instance.mesh.surface_get_material(surface_index) as BaseMaterial3D
		if not is_instance_valid(mat.albedo_texture):
			image = ImageExtended.create_custom(
				64, 64, false, Global.current_project.get_image_format(), false
			)
			image.fill(Color.WHITE)
			mat.albedo_texture = ImageTexture.create_from_image(image)
		var temp_image := mat.albedo_texture.get_image()
		image = ImageExtended.new()
		image.copy_from_custom(temp_image)
		if not materials_3d.has(mat):
			drawing_on_3d_node = mesh_instance
			materials_3d[mat] = [image, surface_index]
	return uv * Vector2(image.get_size())


func update_materials(images: Dictionary[Image, Variant]) -> void:
	for image in images:
		var mat = images[image]
		if mat is BaseMaterial3D:
			mat.albedo_texture.update(image)


## Calls [method Geometry2D.bresenham_line] and takes [param thickness] into account.
## Used by tools such as the line and the curve tool.
func bresenham_line_thickness(from: Vector2i, to: Vector2i, thickness: int) -> Array[Vector2i]:
	return _add_thickness(Geometry2D.bresenham_line(from, to), thickness)


func _add_thickness(pixels: Array[Vector2i], thickness: int) -> Array[Vector2i]:
	var array: Array[Vector2i] = []
	for pixel in pixels:
		var start := pixel - Vector2i.ONE * (thickness >> 1)
		var end := start + Vector2i.ONE * thickness
		for yy in range(start.y, end.y):
			for xx in range(start.x, end.x):
				array.append(Vector2i(xx, yy))
	return array


## Compute the array of coordinates that should be drawn.
func _compute_draw_tool_pixel(pos: Vector2) -> PackedVector2Array:
	var brush_size := _brush_size_dynamics
	if Tools.is_placing_tiles():
		brush_size = 1
	var result := PackedVector2Array()
	var start := pos - Vector2.ONE * (brush_size >> 1)
	var end := start + Vector2.ONE * brush_size
	for y in range(start.y, end.y):
		for x in range(start.x, end.x):
			result.append(Vector2(x, y))
	return result


## Compute the array of coordinates that should be drawn
func _compute_draw_tool_circle(pos: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for displacement in _painter.get_brush_points():
		result.append(pos + displacement)
	return result


## Compute the array of coordinates that should be drawn.
## Used for previewing only and NOT actual drawing.
func _compute_draw_tool_image(pos: Vector2i, image: Image) -> Array[Vector2i]:
	var brush_size := _brush_image.get_size()
	var dst := pos - (brush_size / 2)
	var result: Array[Vector2i]
	for x in image.get_width():
		for y in image.get_height():
			var pixel := image.get_pixel(x, y)
			if not is_zero_approx(pixel.a):
				result.append(dst + Vector2i(x, y))

	return result


func draw_tool_brush(brush_position: Vector2i) -> void:
	var project := Global.current_project
	# image brushes work differently, (we have to consider all 8 surrounding points)
	var central_point := project.tiles.get_canon_position(brush_position)
	var positions := project.tiles.get_point_in_tiles(central_point)
	if Global.current_project.has_selection and project.tiles.mode == Tiles.MODE.NONE:
		positions = Global.current_project.selection_map.get_point_in_tile_mode(central_point)

	var brush_size := _brush_image.get_size()
	var draw_rectangle := Rect2i(Vector2i.ZERO, project.size)
	if project.has_selection:
		if not _stroke_selection_rect.has_area():
			_stroke_selection_rect = _get_draw_rect()
		draw_rectangle = _stroke_selection_rect
	for i in positions.size():
		var pos := positions[i]
		var dst := pos - (brush_size / 2)
		var dst_rect := Rect2i(dst, brush_size)
		dst_rect = dst_rect.intersection(draw_rectangle)
		if dst_rect.size == Vector2i.ZERO:
			continue
		var src_rect := Rect2i(dst_rect.position - dst, dst_rect.size)
		var brush_image: Image = remove_unselected_parts_of_brush(_brush_image, dst)
		dst = dst_rect.position
		_draw_brush_image(brush_image, src_rect, dst)

		# Handle Mirroring
		var mirror_x := (project.x_symmetry_point + 1) - dst.x - src_rect.size.x
		var mirror_y := (project.y_symmetry_point + 1) - dst.y - src_rect.size.y

		if Tools.horizontal_mirror:
			var x_dst := Vector2i(mirror_x, dst.y)
			var mirror_brush_x := remove_unselected_parts_of_brush(_mirror_brushes.x, x_dst)
			_draw_brush_image(mirror_brush_x, _flip_rect(src_rect, brush_size, true, false), x_dst)
			if Tools.vertical_mirror:
				var xy_dst := Vector2i(mirror_x, mirror_y)
				var mirror_brush_xy := remove_unselected_parts_of_brush(_mirror_brushes.xy, xy_dst)
				_draw_brush_image(
					mirror_brush_xy, _flip_rect(src_rect, brush_size, true, true), xy_dst
				)
		if Tools.vertical_mirror:
			var y_dst := Vector2i(dst.x, mirror_y)
			var mirror_brush_y := remove_unselected_parts_of_brush(_mirror_brushes.y, y_dst)
			_draw_brush_image(mirror_brush_y, _flip_rect(src_rect, brush_size, false, true), y_dst)
		for mirror in BrushPainter.get_diagonal_mirrors(project):
			_draw_brush_in_mirror(mirror, dst_rect, dst_rect.position - src_rect.position)


## Draws the part of the brush that is inside of [param drawn_rect] in one of the mirrors of
## [method BrushPainter.get_mirrors]. [param position] is where the whole brush is located.
func _draw_brush_in_mirror(mirror: Array, drawn_rect: Rect2i, position: Vector2i) -> void:
	var key := [mirror[1], mirror[2]]
	if not _mirror_brushes.has(key):
		var mirrored := _brush_image.duplicate() as Image
		DrawMask.transform_image(mirrored, mirror[1], mirror[2])
		_mirror_brushes[key] = mirrored
	var brush: Image = _mirror_brushes[key]
	var whole := BrushPainter.mirror_rect(Rect2i(position, _brush_image.get_size()), mirror)
	var part := BrushPainter.mirror_rect(drawn_rect, mirror).intersection(
		Rect2i(Vector2i.ZERO, Global.current_project.size)
	)
	if not part.has_area():
		return
	if part != whole:
		brush = brush.get_region(Rect2i(part.position - whole.position, part.size))
	brush = remove_unselected_parts_of_brush(brush, part.position)
	_draw_brush_image(brush, Rect2i(Vector2i.ZERO, part.size), part.position)


func remove_unselected_parts_of_brush(brush: Image, dst: Vector2i) -> Image:
	var project := Global.current_project
	if !project.has_selection:
		return brush
	var brush_size := brush.get_size()
	var map := project.selection_map
	if project.tiles.mode == Tiles.MODE.NONE or not project.tiles.has_mask:
		var selected_brush := Image.create_empty(
			brush_size.x, brush_size.y, false, brush.get_format()
		)
		var visible_rect := Rect2i(dst, brush_size).intersection(
			Rect2i(Vector2i.ZERO, project.size)
		)
		if not visible_rect.has_area():
			return selected_brush
		var map_position := Vector2i.ZERO
		if map.is_offset_negative(project):
			map_position = map.get_selection_rect(project).position.min(Vector2i.ZERO)
		selected_brush.blit_rect_mask(
			brush,
			map.get_region(Rect2i(dst - map_position, brush_size)),
			Rect2i(visible_rect.position - dst, visible_rect.size),
			visible_rect.position - dst
		)
		return selected_brush
	var new_brush := Image.new()
	new_brush.copy_from(brush)

	for x in brush_size.x:
		for y in brush_size.y:
			var pos := Vector2i(x, y) + dst
			if !project.can_pixel_get_drawn(pos):
				new_brush.set_pixel(x, y, Color(0))
	return new_brush


func draw_indicator(left: bool) -> void:
	var color := ToolColors.get_line_color(left)
	var snapped_position := snap_position(_cursor)
	if Tools.is_placing_tiles():
		var tilemap_cel := Global.current_project.get_current_cel() as CelTileMap
		var grid_size := tilemap_cel.get_tile_size()
		@warning_ignore("integer_division")
		var half_grid := grid_size / 2
		var grid_center := Vector2()
		if tilemap_cel.get_tile_shape() != TileSet.TILE_SHAPE_SQUARE:
			var cell_position := tilemap_cel.get_cell_position(
				snapped_position - Vector2(tilemap_cel.offset)
			)
			grid_center = (
				tilemap_cel.get_pixel_coords(cell_position) + half_grid + tilemap_cel.offset
			)
		else:
			var offset := tilemap_cel.offset % grid_size
			var offset_pos := snapped_position - Vector2(half_grid) - Vector2(offset)
			grid_center = offset_pos.snapped(grid_size) + Vector2(half_grid) + Vector2(offset)
		snapped_position = grid_center.floor()
	draw_indicator_at(snapped_position, Vector2i.ZERO, color)
	if (
		Global.current_project.has_selection
		and Global.current_project.tiles.mode == Tiles.MODE.NONE
	):
		var pos := _line_start if _draw_line else _cursor
		var nearest_pos := Global.current_project.selection_map.get_nearest_position(pos)
		if nearest_pos != Vector2i.ZERO:
			var offset := nearest_pos
			draw_indicator_at(snapped_position, offset, Color.GREEN)
			return

	if Global.current_project.tiles.mode and Global.current_project.tiles.has_point(_cursor):
		var pos := _line_start if _draw_line else _cursor
		var nearest_tile := Global.current_project.tiles.get_nearest_tile(pos)
		if nearest_tile.position != Vector2i.ZERO:
			var offset := nearest_tile.position
			draw_indicator_at(snapped_position, offset, Color.GREEN)


func draw_indicator_at(pos: Vector2i, offset: Vector2i, color: Color) -> void:
	var canvas := Global.canvas.indicators
	if _brush.type in IMAGE_BRUSHES and not _draw_line or Tools.is_placing_tiles():
		pos -= _brush_image.get_size() / 2
		pos -= offset
		if _brush_texture:
			canvas.draw_texture(_brush_texture, pos)
	else:
		if _draw_line:
			pos.x = _line_end.x if _line_end.x < _line_start.x else _line_start.x
			pos.y = _line_end.y if _line_end.y < _line_start.y else _line_start.y
		pos -= _indicator.get_size() / 2
		pos -= offset
		canvas.draw_set_transform(pos, canvas.rotation, canvas.scale)
		var polylines := _line_polylines if _draw_line else _polylines
		for line in polylines:
			var pool := PackedVector2Array(line)
			canvas.draw_polyline(pool, color)
		canvas.draw_set_transform(canvas.position, canvas.rotation, canvas.scale)


func _set_pixel(pos: Vector2i, ignore_mirroring := false) -> void:
	if _stroke_project == null:
		return
	if pos in _draw_cache and _for_frame == _stroke_project.current_frame:
		return
	if _draw_cache.size() > _cache_limit or _for_frame != _stroke_project.current_frame:
		_draw_cache = []
		_for_frame = _stroke_project.current_frame
	_draw_cache.append(pos)  # Store the position of pixel
	# Invoke uncached version to actually draw the pixel
	_set_pixel_no_cache(pos, ignore_mirroring)


func _set_pixel_no_cache(pos: Vector2i, ignore_mirroring := false) -> void:
	if _stroke_project == null:
		return
	if randi() % 100 >= _brush_density:
		return
	pos = _stroke_project.tiles.get_canon_position(pos)
	if _stroke_project.has_selection:
		pos = _stroke_project.selection_map.get_canon_position(pos)
	if Tools.is_placing_tiles():
		draw_tile(pos)
		return
	if not _stroke_project.can_pixel_get_drawn(pos):
		return
	if _is_mask_size_zero:
		_drawer_set_pixel(pos, _stroke_images, ignore_mirroring)
	else:
		var i := pos.x + pos.y * _stroke_project.size.x
		var first_image := _stroke_images.keys()[0] as Image
		if _mask.size() >= i + 1:
			var alpha_dynamic := Tools.get_alpha_dynamic()
			var alpha := 1.0
			if pos.x < first_image.get_width() and pos.y < first_image.get_height():
				alpha = first_image.get_pixelv(pos).a
			if _mask[i] < alpha_dynamic:
				# Overwrite colors to avoid additive blending between strokes of
				# brushes that are larger than 1px
				# This is not a proper solution and it does not work if the pixels
				# in the background are not transparent
				var overwrite = _drawer.color_op.get("overwrite")
				if overwrite != null and _mask[i] > alpha:
					_drawer.color_op.overwrite = true
				_mask[i] = alpha_dynamic
				_drawer_set_pixel(pos, _stroke_images, ignore_mirroring)
				if overwrite != null:
					_drawer.color_op.overwrite = overwrite
		else:
			_drawer_set_pixel(pos, _stroke_images, ignore_mirroring)
	update_materials(_stroke_images)


func _drawer_set_pixel(
	pos: Vector2i, images: Dictionary[Image, Variant], ignore_mirroring := false
) -> void:
	for image in images:
		var variant = images[image]
		var pixel_cel: PixelCel
		if variant is PixelCel:
			pixel_cel = variant
		var mirrored_positions := Tools.get_mirrored_positions(pos, _stroke_project)
		if not Tools.hidden_area_lock.is_hidden(pixel_cel, pos):
			var local_pos := pos
			if pixel_cel:
				local_pos = pixel_cel.ensure_canvas_point_in_bounds(pos)
			_draw_dithered_pixel(image, local_pos, pos)
		if not ignore_mirroring:
			for i in mirrored_positions.size():
				var mirror_pos := mirrored_positions[i]
				if Tools.hidden_area_lock.is_hidden(pixel_cel, mirror_pos):
					continue
				if _stroke_project.can_pixel_get_drawn(mirror_pos):
					# If cel is a PixelCel, convert coordinates relative to project to be now
					# relative to cel's image coordinates.
					var local_mirror_pos := mirror_pos
					if pixel_cel:
						local_mirror_pos = pixel_cel.ensure_canvas_point_in_bounds(mirror_pos)
					_draw_dithered_pixel(image, local_mirror_pos, mirror_pos)


## Draws a pixel if it is a part of the pattern of [member Tools.dithering].
## The other pixels either do not change or get the color of the other mouse button.
func _draw_dithered_pixel(image: Image, local_pos: Vector2i, canvas_pos: Vector2i) -> void:
	if Tools.dithering.is_drawn(canvas_pos):
		_drawer.set_pixel(image, local_pos, tool_slot.color)
	elif Tools.dithering.is_mixing_colors and _is_drawing_with_color():
		var other_button := (
			MOUSE_BUTTON_LEFT if tool_slot.button == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_RIGHT
		)
		_drawer.set_pixel(image, local_pos, Tools.get_assigned_color(other_button))


## Returns [code]false[/code] if this tool changes the pixels in a different way.
func _is_drawing_with_color() -> bool:
	return true


func _draw_brush_image(
	brush_image: Image, src_rect: Rect2i, dst: Vector2i, overwrite := true
) -> void:
	var images := _get_selected_draw_images()
	for draw_image in images:
		var final_dst := dst
		var variant = images[draw_image]
		if variant is PixelCel:
			variant.ensure_canvas_rect_in_bounds(dst, brush_image.get_size())
			final_dst -= variant.offset
		var changed_rect := Rect2i(final_dst, src_rect.size)
		var before := _copy_before_drawing(draw_image, changed_rect)
		if Tools.alpha_locked:
			var mask := draw_image.get_region(Rect2i(final_dst, brush_image.get_size()))
			if overwrite:
				draw_image.blit_rect_mask(brush_image, mask, src_rect, final_dst)
			else:
				draw_image.blend_rect_mask(brush_image, mask, src_rect, final_dst)
		else:
			if overwrite:
				draw_image.blit_rect(brush_image, src_rect, final_dst)
			else:
				draw_image.blend_rect(brush_image, src_rect, final_dst)
		_restore_protected_pixels(draw_image, before, changed_rect, variant)
		if _is_drawing_points and _is_brush_image_opaque and not Tools.alpha_locked:
			_unconverted_images[draw_image] = true
		else:
			# Colors that get blended with the ones below have to be a part of the palette.
			draw_image.convert_rgb_to_indexed()
	update_materials(images)


## Updates the indices of the images that have been changed by an image brush.
func _convert_images() -> void:
	for image: ImageExtended in _unconverted_images:
		image.convert_rgb_to_indexed()
	_unconverted_images.clear()


## Returns the part of [param image] that [method _restore_protected_pixels] needs.
func _copy_before_drawing(image: Image, rect: Rect2i) -> Image:
	rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if rect.has_area() and (Tools.hidden_area_lock.enabled or Tools.dithering.is_enabled()):
		return image.get_region(rect)
	return null


## Brings back the pixels inside of [param rect] that must not be changed because of an option.
func _restore_protected_pixels(image: Image, before: Image, rect: Rect2i, cel: Variant) -> void:
	if before == null:
		return
	rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var whole := Rect2i(Vector2i.ZERO, rect.size)
	var position := rect.position
	if cel is PixelCel:
		position += cel.offset
	var changed := image.get_region(rect)
	if cel is PixelCel:
		Tools.hidden_area_lock.restore(cel, changed, before, position)
	Tools.dithering.restore(changed, before, whole, position)
	image.blit_rect(changed, whole, rect.position)


func _create_blended_brush_image(image: Image) -> Image:
	var brush_size := image.get_size() * _brush_size_dynamics
	var brush := Image.new()
	brush.copy_from(image)
	brush = _blend_image(brush, tool_slot.color, _brush_interpolate / 100.0)
	brush.resize(brush_size.x, brush_size.y, Image.INTERPOLATE_NEAREST)
	return brush


func _blend_image(image: Image, color: Color, factor: float) -> Image:
	var image_size := image.get_size()
	_is_brush_image_opaque = true
	for y in image_size.y:
		for x in image_size.x:
			var color_old := image.get_pixel(x, y)
			if color_old.a > 0:
				if color_old.a < 1:
					_is_brush_image_opaque = false
				if factor == 0.0:
					continue
				var color_new := color_old.lerp(color, factor)
				color_new.a = color_old.a
				image.set_pixel(x, y, color_new)
	return image


## Only creates a new indicator if the type or the size of the brush has changed.
func _update_brush_indicator() -> void:
	var key := [_brush.type, _brush_size_dynamics]
	if is_image_brush():
		key.append_array(_brush_image_key)
	if _cached_indicator and _cached_indicator[2] == key:
		_indicator = _cached_indicator[0]
		_polylines = _cached_indicator[1]
		return
	_indicator = _create_brush_indicator()
	_polylines = _create_polylines(_indicator)
	_cached_indicator = [_indicator, _polylines, key]
	if is_image_brush() and _brush_image_key.is_empty():
		_cached_indicator = []  # The image is not the one of the brush.


func _create_brush_indicator() -> BitMap:
	match _brush.type:
		Brushes.PIXEL:
			return _create_pixel_indicator(_brush_size_dynamics)
		Brushes.CIRCLE, Brushes.FILLED_CIRCLE:
			return _create_circle_indicator(_brush_size_dynamics)
		_:
			return _create_image_indicator(_brush_image)


func _create_image_indicator(image: Image) -> BitMap:
	var bitmap := BitMap.new()
	bitmap.create_from_image_alpha(image, 0.0)
	return bitmap


func _create_pixel_indicator(brush_size: int) -> BitMap:
	var bitmap := BitMap.new()
	bitmap.create(Vector2i.ONE * brush_size)
	bitmap.set_bit_rect(Rect2i(Vector2i.ZERO, Vector2i.ONE * brush_size), true)
	return bitmap


func _create_circle_indicator(brush_size: int) -> BitMap:
	var center := Vector2i(brush_size, brush_size)
	var mask := DrawMask.new(Rect2i(Vector2i.ZERO, center * 2 + Vector2i.ONE))
	mask.add_mask(_painter.get_brush(), center)
	return _create_image_indicator(mask.image)


func _create_line_indicator(indicator: BitMap, start: Vector2i, end: Vector2i) -> BitMap:
	var mask := DrawMask.new(Rect2i(Vector2i.ZERO, (end - start).abs() + indicator.get_size()))
	var offset := indicator.get_size() / 2
	var diff := end - start
	start.x = -diff.x if diff.x < 0 else 0
	end.x = 0 if diff.x < 0 else diff.x
	start.y = -diff.y if diff.y < 0 else 0
	end.y = 0 if diff.y < 0 else diff.y
	start += offset
	end += offset

	mask.add_brush(_painter.get_brush(), _get_line_points(start, end))
	return _create_image_indicator(mask.image)


## Returns the pixels of the line that the tool is drawing. The preview has to use them as well.
func _get_line_points(start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	if _is_line_even:
		return EvenLine.get_points(start, end)
	return Geometry2D.bresenham_line(start, end)


func _line_angle_constraint(start: Vector2, end: Vector2) -> Dictionary:
	var result := {}
	_is_line_even = _supports_even_lines and Tools.straight_line_mode
	if _is_line_even:
		var step := 0.0
		if Input.is_action_pressed("draw_snap_angle"):
			step = 22.5 if Tools.pixel_perfect else 15.0
		var ends := EvenLine.find_ends(start, end, step)
		result.text = _get_angle_text(EvenLine.get_angle(ends[0], ends[1]))
		result.position = ends[1]
		return result
	var angle := rad_to_deg(start.angle_to_point(end))
	var distance := start.distance_to(end)
	if Input.is_action_pressed("draw_snap_angle"):
		if Tools.pixel_perfect:
			angle = snappedf(angle, 22.5)
			if step_decimals(angle) != 0:
				var diff := end - start
				var v := Vector2(2, 1) if absf(diff.x) > absf(diff.y) else Vector2(1, 2)
				var p := diff.project(diff.sign() * v).abs().round()
				var f := p.y if absf(diff.x) > absf(diff.y) else p.x
				end = start + diff.sign() * v * f - diff.sign()
				angle = rad_to_deg(atan2(signi(diff.y) * v.y, signi(diff.x) * v.x))
			else:
				end = start + Vector2.RIGHT.rotated(deg_to_rad(angle)) * distance
		else:
			angle = snappedf(angle, 15)
			end = start + Vector2.RIGHT.rotated(deg_to_rad(angle)) * distance
	angle *= -1
	angle += 360 if angle < 0 else 0
	result.text = _get_angle_text(angle)
	result.position = Vector2i(end.round())
	return result


func _get_angle_text(angle: float) -> String:
	return str(snappedf(angle, 0.01)) + "°"


func _get_undo_data() -> Dictionary:
	var data := {}
	var project := Global.current_project
	var cels: Array[BaseCel] = []
	if Global.animation_timeline.animation_timer.is_stopped():
		for cel_index in project.selected_cels:
			cels.append(project.frames[cel_index[0]].cels[cel_index[1]])
	else:
		for frame in project.frames:
			var cel := frame.cels[project.current_layer]
			if not cel is PixelCel:
				continue
			cels.append(cel)
	project.serialize_cel_undo_data(cels, data)
	return data


func _on_flip_horizontal_button_pressed() -> void:
	_brush_flip_x = not _brush_flip_x
	update_brush()
	save_config()


func _on_flip_vertical_button_pressed() -> void:
	_brush_flip_y = not _brush_flip_y
	update_brush()
	save_config()


func _on_rotate_pressed(clockwise: bool) -> void:
	for i in TileSetPanel.ROTATION_MATRIX.size():
		var final_i := i
		if (
			_brush_flip_x == TileSetPanel.ROTATION_MATRIX[i * 3]
			&& _brush_flip_y == TileSetPanel.ROTATION_MATRIX[i * 3 + 1]
			&& _brush_transposed == TileSetPanel.ROTATION_MATRIX[i * 3 + 2]
		):
			if clockwise:
				@warning_ignore("integer_division")
				final_i = i / 4 * 4 + posmod(i - 1, 4)
			else:
				@warning_ignore("integer_division")
				final_i = i / 4 * 4 + (i + 1) % 4
			_brush_flip_x = TileSetPanel.ROTATION_MATRIX[final_i * 3]
			_brush_flip_y = TileSetPanel.ROTATION_MATRIX[final_i * 3 + 1]
			_brush_transposed = TileSetPanel.ROTATION_MATRIX[final_i * 3 + 2]
			break
	update_brush()
	save_config()


func _update_mm_action(action_name: String) -> void:
	if action_name != "mm_change_brush_size":
		return
	_mm_action = Keychain.actions[&"mm_change_brush_size"] as Keychain.MouseMovementInputAction
	var new_mm_action := Keychain.MouseMovementInputAction.new()
	new_mm_action.action_name = &"mm_change_brush_size"
	new_mm_action.mouse_dir = _mm_action.mouse_dir
	new_mm_action.sensitivity = _mm_action.sensitivity
	_mm_action = new_mm_action
