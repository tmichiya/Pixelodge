class_name ImageCommands
## Commands of the image menu that change the pixels directly, without a dialog.
##
## If there is a selection, only the selected pixels of the selected cels change.
## When they are flipped, rotated or scaled, they can still be moved afterwards, until they are
## confirmed in the same way as any other transformation of the selection.
## In the indexed color mode the indices are moved along with the pixels, so they stay the same
## even if the palette has the same color more than once.


## The pixels of a cel, in an area that has the canvas in its center.
class Pixels:
	var image: Image
	var indices: Image  ## Is [code]null[/code] if the cel is not indexed.
	var area: Rect2i
	var frame_palette: Palette

	func _init(cel: PixelCel, canvas_size: Vector2i) -> void:
		var source := cel.get_image()
		var cel_rect := cel.get_cel_rect()
		# The parts of the cel that are outside of the canvas should not get lost.
		var margin := (-cel_rect.position).max(cel_rect.end - canvas_size).max(Vector2i.ZERO)
		area = Rect2i(-margin, canvas_size + margin * 2)
		image = _get_area(source, cel_rect)
		frame_palette = source.frame_palette
		if source.is_indexed:
			indices = _get_area(source.indices_image, cel_rect)

	func get_images() -> Array[Image]:
		var images: Array[Image] = [image]
		if is_instance_valid(indices):
			images.append(indices)
		return images

	func write_to(cel: PixelCel) -> void:
		var target := cel.get_image()
		if cel is CelTileMap:
			target.fill(Color.TRANSPARENT)
			var canvas_image := image.get_region(
				Rect2i(-area.position, Global.current_project.size)
			)
			cel.blit_image_to_cel(canvas_image)
			return
		var used_rect := image.get_used_rect()
		if not used_rect.has_area():
			used_rect = Rect2i(0, 0, 1, 1)
		target.copy_from(image.get_region(used_rect))
		if is_instance_valid(indices):
			target.indices_image.copy_from(indices.get_region(used_rect))
		elif target.is_indexed:  # The colors have changed.
			target.resize_indices()
			target.convert_rgb_to_indexed()
		cel.change_offset(used_rect.position + area.position)

	func _get_area(source: Image, cel_rect: Rect2i) -> Image:
		var result := Image.create_empty(area.size.x, area.size.y, false, source.get_format())
		var source_rect := Rect2i(Vector2i.ZERO, source.get_size())
		result.blit_rect(source, source_rect, cel_rect.position - area.position)
		return result


## Rotates the selected pixels by 90 degrees, or the entire canvas if there is no selection.
static func rotate_90(direction: ClockDirection) -> void:
	var project := Global.current_project
	var rotate := func(image: Image) -> void: image.rotate_90(direction)
	if _change_floating(rotate, Callable(), _rotate_cells.bind(direction), 1):
		return
	Global.transform_content_confirmed.emit(project)
	if project.has_selection:
		_transform_selection("Rotate Image", rotate)
		return
	rotate_canvas(1 if direction == CLOCKWISE else 3)


## Rotates the entire canvas, and the selection with it, clockwise by 90 degrees for each of the
## [param quarter_turns], which can be from 1 to 3.
static func rotate_canvas(quarter_turns: int) -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit(project)
	var new_size := project.size
	if quarter_turns != 2:
		new_size = Vector2i(project.size.y, project.size.x)
	var rotate := func(image: Image) -> void:
		if quarter_turns == 2:
			image.rotate_180()
		else:
			image.rotate_90(CLOCKWISE if quarter_turns == 1 else COUNTERCLOCKWISE)
	var get_offset := func(cel: PixelCel) -> Vector2i:
		var rect := cel.get_cel_rect()
		match quarter_turns:
			1:
				return Vector2i(project.size.y - rect.end.y, rect.position.x)
			2:
				return project.size - rect.end
			_:
				return Vector2i(rect.position.y, project.size.x - rect.end.x)
	_transform_canvas(new_size, rotate, get_offset)


static func flip(horizontally: bool) -> void:
	var project := Global.current_project
	var flip_image := func(image: Image) -> void:
		if horizontally:
			image.flip_x()
		else:
			image.flip_y()
	if _change_floating(flip_image, Callable(), _flip_cells.bind(horizontally)):
		return
	Global.transform_content_confirmed.emit(project)
	if project.has_selection:
		_transform_selection("Flip Image", flip_image)
		return
	_change_pixels(
		"Flip Image",
		func(pixels: Pixels) -> void:
			for image in pixels.get_images():
				flip_image.call(image)
	)


## Scales the selected pixels, or the entire canvas if there is no selection.
static func scale(factor: float) -> void:
	scale_to(Vector2i((Vector2(get_scalable_size()) * factor).ceil()).max(Vector2i.ONE))


## Returns the size of the selection, or of the canvas if there is no selection.
static func get_scalable_size() -> Vector2i:
	var project := Global.current_project
	var handles := Global.canvas.selection.transformation_handles
	if project.has_selection and handles.is_transforming():
		return handles.get_shown_size()
	if project.has_selection:
		var selection := project.selection_map.return_cropped_copy(project, project.size)
		return selection.get_used_rect().size
	return project.size


## Scales the selected pixels, or the entire canvas if there is no selection, to [param new_size].
## [param interpolation] is from [enum Image.Interpolation] or [enum DrawingAlgos.Interpolation].
static func scale_to(new_size: Vector2i, interpolation := 0) -> void:
	var project := Global.current_project
	if not project.has_selection:
		Global.transform_content_confirmed.emit(project)
		DrawingAlgos.scale_project(new_size.x, new_size.y, interpolation)
		return
	var resize_nearest := func(image: Image) -> void:
		image.resize(new_size.x, new_size.y, Image.INTERPOLATE_NEAREST)
	var resize := func(image: Image) -> void:
		image.copy_from(DrawingAlgos.resize_image(image, new_size.x, new_size.y, interpolation))
	if interpolation == Image.INTERPOLATE_NEAREST:
		resize = Callable()
	if _change_floating(resize_nearest, resize, Callable(), 0, true):
		return
	Global.transform_content_confirmed.emit(project)
	_transform_selection("Scale Image", resize_nearest, resize)


## Fills the selected pixels, or the entire canvas if there is no selection.
static func fill(color: Color, all_selected_cels := true, clears_selection := false) -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit(project)
	var mask := project.selection_map.return_cropped_copy(project, project.size)
	if not project.has_selection:
		mask.select_all()
	var change := func(pixels: Pixels) -> void:
		var pixel := ImageExtended.create_custom(1, 1, false, pixels.image.get_format())
		if is_instance_valid(pixels.indices):
			pixel.frame_palette = pixels.frame_palette
			pixel.is_indexed = true
			pixel.select_palette("", false)
			pixel.set_pixelv_custom(Vector2i.ZERO, color)
			color = pixel.get_pixelv(Vector2i.ZERO)
			_fill_image(pixels.indices, pixel.indices_image.get_pixel(0, 0), mask, pixels.area)
		_fill_image(pixels.image, color, mask, pixels.area)
	var change_selection := func() -> void:
		if clears_selection and project.has_selection:
			project.selection_map.crop(project.size.x, project.size.y)
			project.selection_map.clear()
			project.selection_offset = Vector2i.ZERO
	_change_pixels("Fill", change, change_selection, all_selected_cels)


static func _fill_image(image: Image, color: Color, mask: Image, area: Rect2i) -> void:
	var filled := Image.create_empty(mask.get_width(), mask.get_height(), false, image.get_format())
	filled.fill(color)
	var mask_rect := Rect2i(Vector2i.ZERO, mask.get_size())
	image.blit_rect_mask(filled, mask, mask_rect, -area.position)


## Every channel gets the luminance of the color.
static func make_grayscale() -> void:
	var luminance := Vector3(0.299, 0.587, 0.114)
	_mix_channels("Grayscale", [luminance, luminance, luminance])


## Swaps two channels, that are 0 for red, 1 for green and 2 for blue.
static func swap_channels(channel_a: int, channel_b: int) -> void:
	var sources: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var source_a := sources[channel_a]
	sources[channel_a] = sources[channel_b]
	sources[channel_b] = source_a
	_mix_channels("Swap Channels", sources)


static func _mix_channels(action: String, sources: Array[Vector3]) -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit(project)
	var shader := ShaderLoader.generate_texture_blit_shader(
		load("res://src/Shaders/Effects/ChannelMixer.gdshaderinc")
	)
	var params := {"red_source": sources[0], "green_source": sources[1], "blue_source": sources[2]}
	_change_pixels(
		action,
		func(pixels: Pixels) -> void:
			if project.has_selection:
				var mask := project.selection_map.return_cropped_copy(project, project.size)
				var area_mask := Image.create_empty(
					pixels.area.size.x, pixels.area.size.y, false, mask.get_format()
				)
				var mask_rect := Rect2i(Vector2i.ZERO, project.size)
				area_mask.blit_rect(mask, mask_rect, -pixels.area.position)
				params["selection"] = ImageTexture.create_from_image(area_mask)
			var effect := ShaderImageEffect.new()
			effect.generate_image(pixels.image, shader, params, pixels.area.size)
			pixels.indices = null
	)


## Moves the pixels inside of the selection, or of the canvas if there is no selection.
## The pixels that leave this area return from its other side if [param cyclic] is
## [code]true[/code], otherwise they are deleted.
static func shift(offset: Vector2i, cyclic: bool) -> void:
	if offset == Vector2i.ZERO:
		return
	var project := Global.current_project
	Global.transform_content_confirmed.emit(project)
	var selection := project.selection_map.return_cropped_copy(project, project.size)
	if not project.has_selection:
		selection.select_all()
	var rect := selection.get_used_rect()
	if not rect.has_area():
		return
	var mask := selection.get_region(rect)
	_change_pixels(
		"Shift",
		func(pixels: Pixels) -> void:
			var content := _cut_pixels(pixels, rect, mask)
			for image in content:
				_shift_image(image, offset, cyclic, mask)
			_paste_pixels(pixels, content, content[0], rect.position)
	)


## Moves the selection with its pixels, or the selected cels if there is no selection.
static func move(offset: Vector2i) -> void:
	var project := Global.current_project
	if project.has_selection:
		if not project.layers[project.current_layer].can_layer_be_moved():
			return
		var handles := Global.canvas.selection.transformation_handles
		handles.begin_transform()
		handles.move_transform(offset)
		return
	var cels := project.get_movable_cels(true)
	if cels.is_empty():
		return
	project.undo_redo.create_action("Move Cels")
	# Another layer may be selected when this is undone.
	project.undo_redo.add_do_property(Global.canvas, "update_all_layers", true)
	project.undo_redo.add_undo_property(Global.canvas, "update_all_layers", true)
	for cel in cels:
		project.undo_redo.add_do_method(cel.change_offset.bind(cel.offset + offset))
		project.undo_redo.add_undo_method(cel.change_offset.bind(cel.offset))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


static func move_to_center() -> void:
	var project := Global.current_project
	if project.has_selection:
		if not project.layers[project.current_layer].can_layer_get_drawn():
			return
		var handles := Global.canvas.selection.transformation_handles
		var size := Vector2(handles.transformed_selection_map.get_size())
		var target := ((Vector2(project.size) - size) / 2.0).floor()
		move(Vector2i(target - handles.preview_transform.origin))
		return
	var indices := []
	for cel_index in project.selected_cels:
		if project.layers[cel_index[1]].can_layer_get_drawn():
			indices.append(cel_index)
	if not indices.is_empty():
		DrawingAlgos.center_cels(indices)


static func _shift_image(image: Image, offset: Vector2i, cyclic: bool, mask: Image) -> void:
	var size := image.get_size()
	var rect := Rect2i(Vector2i.ZERO, size)
	var shifted := Image.create_empty(size.x, size.y, false, image.get_format())
	if cyclic:
		var start := Vector2i(posmod(offset.x, size.x), posmod(offset.y, size.y))
		for x: int in [start.x - size.x, start.x]:
			for y: int in [start.y - size.y, start.y]:
				shifted.blit_rect(image, rect, Vector2i(x, y))
	else:
		shifted.blit_rect(image, rect, offset)
	image.fill(Color.TRANSPARENT)
	image.blit_rect_mask(shifted, mask, rect, Vector2i.ZERO)


static func _transform_canvas(
	new_size: Vector2i, transform: Callable, get_offset: Callable
) -> void:
	var project := Global.current_project
	var redo_data := {}
	var undo_data := {}
	var tilesets: Array[TileSetCustom] = []
	for cel in project.get_all_pixel_cels():
		var cel_image := cel.get_image()
		var new_image := ImageExtended.new()
		new_image.frame_palette = cel_image.frame_palette
		new_image.copy_from(cel_image)
		transform.call(new_image)
		new_image.is_indexed = cel_image.is_indexed
		if new_image.is_indexed:
			new_image.indices_image.copy_from(cel_image.indices_image)
			transform.call(new_image.indices_image)
		var new_offset: Vector2i = get_offset.call(cel)
		if cel is CelTileMap:
			var tilemap_cel := cel as CelTileMap
			var is_first_cel := not tilesets.has(tilemap_cel.tileset)
			tilemap_cel.serialize_undo_data_source_image(
				new_image, redo_data, undo_data, new_offset - cel.offset, is_first_cel
			)
			tilesets.append(tilemap_cel.tileset)
		else:
			redo_data[cel] = {"offset": new_offset}
			undo_data[cel] = {"offset": cel.offset}
		new_image.add_data_to_dictionary(redo_data, cel_image)
		cel_image.add_data_to_dictionary(undo_data)
	if project.has_selection:
		var selection := project.selection_map.return_cropped_copy(project, project.size)
		transform.call(selection)
		redo_data[project.selection_map] = selection.data
	DrawingAlgos.general_do_and_undo_scale(new_size.x, new_size.y, redo_data, undo_data)


## Changes the selected pixels and the selection without confirming them, so that they can still be
## moved. The pixels begin to float, if they do not do it already.
## Returns [code]false[/code] if there is no selection, or if this is not possible with its tiles.
## See [method TransformationHandles.change_content] for the parameters.
static func _change_floating(
	transform: Callable,
	transform_colors := Callable(),
	transform_cells := Callable(),
	quarter_turns := 0,
	scales := false
) -> bool:
	var project := Global.current_project
	if not project.has_selection:
		return false
	var selection_node := Global.canvas.selection
	var handles := selection_node.transformation_handles
	if not handles.can_change_content(quarter_turns, scales):
		return false
	if not handles.is_transforming():
		var selection := project.selection_map.return_cropped_copy(project, project.size)
		if selection.is_invisible() or selection_node.get_transformed_cels(false).is_empty():
			return true
		handles.begin_transform(null, project, true)
	handles.change_content(transform, transform_colors, transform_cells)
	return true


## Flips an array of columns of serialized [CelTileMap.Cell]s.
static func _flip_cells(cells: Array[Array], horizontally: bool) -> Array[Array]:
	var result: Array[Array] = []
	for column in cells:
		var new_column := []
		for cell: Dictionary in column:
			var new_cell := cell.duplicate()
			if cell.index != 0:
				var key := "flip_h" if horizontally else "flip_v"
				new_cell[key] = not cell[key]
			new_column.append(new_cell)
		if not horizontally:
			new_column.reverse()
		result.append(new_column)
	if horizontally:
		result.reverse()
	return result


## Rotates an array of columns of serialized [CelTileMap.Cell]s. A rotation is the same as
## transposing first and then flipping.
static func _rotate_cells(cells: Array[Array], direction: ClockDirection) -> Array[Array]:
	var transposed: Array[Array] = []
	for y in cells[0].size():
		var new_column := []
		for column in cells:
			var new_cell: Dictionary = column[y].duplicate()
			if new_cell.index != 0:
				new_cell.flip_h = column[y].flip_v
				new_cell.flip_v = column[y].flip_h
				new_cell.transpose = not column[y].transpose
			new_column.append(new_cell)
		transposed.append(new_column)
	return _flip_cells(transposed, direction == CLOCKWISE)


## Changes the selected pixels with [param transform] and moves them back around the same center.
## The selection changes in the same way.
## If [param transform_colors] is set, it transforms the pixels instead of [param transform], and it
## can create new colors.
static func _transform_selection(
	action: String, transform: Callable, transform_colors := Callable()
) -> void:
	var project := Global.current_project
	var selection := project.selection_map.return_cropped_copy(project, project.size)
	var rect := selection.get_used_rect()
	if not rect.has_area():
		return
	var mask := selection.get_region(rect)
	var new_mask := mask.duplicate() as Image
	transform.call(new_mask)
	@warning_ignore("integer_division")
	var new_position := rect.position + (rect.size - new_mask.get_size()) / 2
	var new_rect := Rect2i(Vector2i.ZERO, new_mask.get_size())

	var change := func(pixels: Pixels) -> void:
		if transform_colors.is_valid():
			pixels.indices = null  # The new colors are converted to indices afterwards.
		var content := _cut_pixels(pixels, rect, mask)
		for image in content:
			if transform_colors.is_valid():
				transform_colors.call(image)
			else:
				transform.call(image)
		_paste_pixels(pixels, content, content[0], new_position)
	var change_selection := func() -> void:
		project.selection_map.crop(project.size.x, project.size.y)
		project.selection_map.clear()
		project.selection_map.blit_rect(new_mask, new_rect, new_position)
		project.selection_offset = Vector2i.ZERO
	_change_pixels(action, change, change_selection)


## Clears the pixels of [param rect] that are visible in [param mask], and returns them.
static func _cut_pixels(pixels: Pixels, rect: Rect2i, mask: Image) -> Array[Image]:
	var content: Array[Image] = []
	var local_rect := Rect2i(rect.position - pixels.area.position, rect.size)
	var content_rect := Rect2i(Vector2i.ZERO, rect.size)
	for image in pixels.get_images():
		var region := image.get_region(local_rect)
		var part := Image.create_empty(rect.size.x, rect.size.y, false, image.get_format())
		var empty := part.duplicate() as Image
		part.blit_rect_mask(region, mask, content_rect, Vector2i.ZERO)
		image.blit_rect_mask(empty, mask, content_rect, local_rect.position)
		content.append(part)
	return content


static func _paste_pixels(
	pixels: Pixels, content: Array[Image], mask: Image, canvas_position: Vector2i
) -> void:
	var images := pixels.get_images()
	var content_rect := Rect2i(Vector2i.ZERO, content[0].get_size())
	for i in images.size():
		images[i].blit_rect_mask(
			content[i], mask, content_rect, canvas_position - pixels.area.position
		)


## Calls [param change] with the [ImageCommands.Pixels] of each selected cel, as one undo step.
static func _change_pixels(
	action: String, change: Callable, change_selection := Callable(), all_selected_cels := true
) -> void:
	var project := Global.current_project
	var cels: Array[BaseCel] = []
	var changed_images: Array[Image] = []
	for cel in Global.canvas.selection.get_selected_draw_cels():
		if not all_selected_cels and cel != project.get_current_cel():
			continue
		if cel is CelTileMap and (cel as CelTileMap).place_only_mode:
			continue
		if cel.get_image() in changed_images:
			continue  # Linked cels have the same image.
		changed_images.append(cel.get_image())
		cels.append(cel)
	if cels.is_empty():
		return
	var undo_data := _get_undo_data(cels)
	for cel: PixelCel in cels:
		var pixels := Pixels.new(cel, project.size)
		change.call(pixels)
		pixels.write_to(cel)
	if change_selection.is_valid():
		change_selection.call()
	project.update_tilemaps(undo_data, TileSetPanel.TileEditingMode.AUTO)
	var redo_data := _get_undo_data(cels)
	project.undo_redo.create_action(action)
	project.deserialize_cel_undo_data(redo_data, undo_data)
	project.undo_redo.add_do_property(project, "selection_offset", redo_data["outline_offset"])
	project.undo_redo.add_undo_property(project, "selection_offset", undo_data["outline_offset"])
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false, -1, -1, project))
	project.undo_redo.add_do_method(project.selection_map_changed)
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true, -1, -1, project))
	project.undo_redo.add_undo_method(project.selection_map_changed)
	project.undo_redo.commit_action()


static func _get_undo_data(cels: Array[BaseCel]) -> Dictionary:
	var project := Global.current_project
	var data := {}
	data[project.selection_map] = project.selection_map.data
	data["outline_offset"] = project.selection_offset
	project.serialize_cel_undo_data(cels, data)
	return data
