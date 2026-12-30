class_name ImageExtended
extends Image

## A custom [Image] class that implements support for indexed mode.
## Before implementing indexed mode, we just used the [Image] class.
## In indexed mode, each pixel is assigned to a number that references a palette color.
## This essentially means that the colors of the image are restricted to a specific palette,
## and they will automatically get updated when you make changes to that palette, or when
## you switch to a different one.

const TRANSPARENT := Color(0)
const SET_INDICES := preload("res://src/Shaders/SetIndices.gdshader")
const INDEXED_TO_RGB := preload("res://src/Shaders/IndexedToRGB.gdshader")

## Set while the indices of all images have already been adapted to a new order of the palette,
## so that the images do not have to be drawn again.
static var is_palette_rearranged := false

## If [code]true[/code], the image uses indexed mode.
var is_indexed := false
## The [Palette] the image is currently using for indexed mode.
var current_palette := Palettes.current_palette
## If set, the image always uses this palette, instead of the one that is selected.
## See [member Project.per_frame_palette].
var frame_palette: Palette
## An [Image] that contains the index of each pixel of the main image for indexed mode.
## The indices are stored in the red channel of this image, by diving each index by 255.
## This means that there can be a maximum index size of 255. 0 means that the pixel is transparent.
var indices_image := Image.create_empty(1, 1, false, Image.FORMAT_R8)
## A [PackedColorArray] containing all of the colors of the [member current_palette].
var palette := PackedColorArray()


func _init() -> void:
	indices_image.fill(TRANSPARENT)
	Palettes.palette_selected.connect(select_palette)


## Equivalent of [method Image.create_empty], but returns [ImageExtended] instead.
## If [param _is_indexed] is [code]true[/code], the image that is being returned uses indexed mode.
static func create_custom(
	width: int, height: int, mipmaps: bool, format: Image.Format, _is_indexed := false
) -> ImageExtended:
	var new_image := ImageExtended.new()
	new_image.crop(width, height)
	if mipmaps:
		new_image.generate_mipmaps()
	new_image.convert(format)
	new_image.fill(TRANSPARENT)
	new_image.is_indexed = _is_indexed
	if new_image.is_indexed:
		new_image.resize_indices()
		new_image.select_palette("", false)
	return new_image


static func create_from_image(image: Image, _is_indexed := false) -> ImageExtended:
	var new_image := ImageExtended.new()
	new_image.crop(image.get_width(), image.get_height())
	if image.has_mipmaps():
		new_image.generate_mipmaps()
	new_image.convert(image.get_format())
	new_image.copy_from(image)
	new_image.is_indexed = _is_indexed
	if new_image.is_indexed:
		new_image.resize_indices()
		new_image.select_palette("", false)
	return new_image


## Equivalent of [method Image.copy_from], but also handles the logic necessary for indexed mode.
## If [param _is_indexed] is [code]true[/code], the image is set to be using indexed mode.
func copy_from_custom(image: Image, indexed := is_indexed) -> void:
	is_indexed = indexed
	copy_from(image)
	if is_indexed:
		resize_indices()
		select_palette("", false)
		convert_rgb_to_indexed()


## Selects a new palette to use in indexed mode.
func select_palette(_name: String, convert_to_rgb := true) -> void:
	var new_palette := Palettes.current_palette
	if is_instance_valid(frame_palette):
		if not _name.is_empty() and new_palette != frame_palette:
			return  # The user selected a palette that this image does not use.
		new_palette = frame_palette
	if is_instance_valid(current_palette) and current_palette != new_palette:
		for callable: Callable in [update_palette, convert_indexed_to_rgb]:
			if current_palette.data_changed.is_connected(callable):
				current_palette.data_changed.disconnect(callable)
	var old_palette := current_palette
	var old_colors := palette.duplicate()
	current_palette = new_palette
	if not is_instance_valid(current_palette) or not is_indexed:
		return
	update_palette()
	if is_instance_valid(frame_palette) and old_palette == new_palette and old_colors == palette:
		convert_to_rgb = false
	if not current_palette.data_changed.is_connected(update_palette):
		current_palette.data_changed.connect(update_palette)
	if not current_palette.data_changed.is_connected(convert_indexed_to_rgb):
		current_palette.data_changed.connect(convert_indexed_to_rgb)
	if convert_to_rgb:
		convert_indexed_to_rgb()


## Changes [member frame_palette] and shows the same indices with its colors.
func set_frame_palette(new_palette: Palette) -> void:
	if frame_palette == new_palette:
		return
	frame_palette = new_palette
	select_palette("", false)
	refresh_colors()


## Shows the colors of the indices, in the way that is the fastest for the size of the image.
func refresh_colors() -> void:
	if not is_indexed:
		return
	if DisplayServer.get_name() == "headless" or get_width() * get_height() <= 16384:
		update_colors_from_indices()
	else:
		convert_indexed_to_rgb()


## Updates [member palette] to contain the colors of [member current_palette].
func update_palette() -> void:
	if not is_instance_valid(current_palette):
		return
	if palette.size() != current_palette.colors_max:
		palette.resize(current_palette.colors_max)
	palette.fill(TRANSPARENT)
	for i in current_palette.colors:
		# Due to the decimal nature of the color values, some values get rounded off
		# unintentionally.
		# Even though the decimal values change, the HTML code remains the same after the change.
		# So we're using this trick to convert the values back to how they are shown in
		# the palette.
		palette[i] = Color(current_palette.colors[i].color.to_html())


## Returns the colors of [member current_palette] as an image for the shaders,
## with the transparent index being fully transparent.
func _get_palette_image() -> Image:
	var palette_image := current_palette.convert_to_image(false)
	var transparent_index := current_palette.transparent_index
	if transparent_index >= 0 and transparent_index < palette_image.get_width():
		palette_image.set_pixel(transparent_index, 0, TRANSPARENT)
	return palette_image


## Displays the actual RGBA values of each pixel in the image from indexed mode.
func convert_indexed_to_rgb() -> void:
	if is_palette_rearranged:
		return
	if not is_indexed or not is_instance_valid(current_palette):
		return
	var palette_image := _get_palette_image()
	var palette_texture := ImageTexture.create_from_image(palette_image)
	var shader_image_effect := ShaderImageEffect.new()
	var indices_texture := ImageTexture.create_from_image(indices_image)
	var params := {"palette_texture": palette_texture, "indices_texture": indices_texture}
	shader_image_effect.generate_image(self, INDEXED_TO_RGB, params, get_size(), false)
	Global.canvas.queue_redraw()


## Automatically maps each color of the image's pixel to the closest color of the palette,
## by finding the palette color's index and storing it in [member indices_image].
func convert_rgb_to_indexed() -> void:
	if not is_indexed or not is_instance_valid(current_palette):
		return
	var palette_image := _get_palette_image()
	var palette_texture := ImageTexture.create_from_image(palette_image)
	var params := {
		"palette_texture": palette_texture, "rgb_texture": ImageTexture.create_from_image(self)
	}
	var shader_image_effect := ShaderImageEffect.new()
	shader_image_effect.generate_image(
		indices_image, SET_INDICES, params, indices_image.get_size(), false
	)
	convert_indexed_to_rgb()


## Resizes indices and calls [method convert_rgb_to_indexed] when the image's size changes
## and indexed mode is enabled.
func on_size_changed() -> void:
	if is_indexed:
		resize_indices()
		convert_rgb_to_indexed()


## Resizes [indices_image] to the image's size.
func resize_indices() -> void:
	indices_image.crop(get_width(), get_height())


## Equivalent of [method Image.set_pixel],
## but also handles the logic necessary for indexed mode.
func set_pixel_custom(x: int, y: int, color: Color) -> void:
	set_pixelv_custom(Vector2i(x, y), color)


## Equivalent of [method Image.set_pixelv],
## but also handles the logic necessary for indexed mode.
func set_pixelv_custom(point: Vector2i, color: Color, index_image_only := false) -> void:
	var new_color := color
	if is_indexed:
		var color_to_fill := TRANSPARENT
		var color_index := 0
		var transparent_index := -1
		if is_instance_valid(current_palette):
			transparent_index = current_palette.transparent_index
		if not color.is_equal_approx(TRANSPARENT):
			# The palette only has 8 bits per channel, so make sure exact matches are found.
			if not palette.has(color):
				color = Color.hex(color.to_rgba32())
			if palette.has(color):
				color_index = palette.find(color)
				# If the color selected in the palette is the same then it should take prioity.
				var selected_index = Palettes.current_palette_get_selected_color_index(
					Tools.active_button
				)
				if selected_index != -1:
					if palette[selected_index].is_equal_approx(color):
						color_index = selected_index
			else:  # Find the most similar color
				var smaller_distance := INF
				for i in palette.size():
					var swatch := palette[i]
					if is_zero_approx(swatch.a) or i == transparent_index:
						# Skip transparent colors
						continue
					var dist := color_distance(color, swatch)
					if dist < smaller_distance:
						smaller_distance = dist
						color_index = i
			if not indices_image.get_pixelv(point).r8 == color_index + 1:
				indices_image.set_pixelv(point, Color((color_index + 1) / 255.0, 0, 0, 0))
			if color_index != transparent_index:
				color_to_fill = palette[color_index]
			new_color = color_to_fill
		else:
			indices_image.set_pixelv(point, TRANSPARENT)
			new_color = TRANSPARENT
	if not index_image_only:
		set_pixelv(point, new_color)


## Changes all of the pixels that are visible in [param mask] to [param color].
## [param position] is where the top left corner of the mask is located in the image.
func fill_mask(mask: Image, position: Vector2i, color: Color) -> void:
	var rect := Rect2i(Vector2i.ZERO, mask.get_size())
	if is_indexed:
		# Every pixel gets the same index, so it only has to be found once.
		var first := mask.get_used_rect().position
		if not mask.get_used_rect().has_area():
			return
		while mask.get_pixelv(first).a == 0.0:
			first.x += 1
		set_pixelv_custom(position + first, color)
		color = get_pixelv(position + first)
		var indices := Image.create_empty(rect.size.x, rect.size.y, false, Image.FORMAT_R8)
		indices.fill(indices_image.get_pixelv(position + first))
		indices_image.blit_rect_mask(indices, mask, rect, position)
	var filled := Image.create_empty(rect.size.x, rect.size.y, false, get_format())
	filled.fill(color)
	blit_rect_mask(filled, mask, rect, position)


## Returns the palette index of a pixel in indexed mode, or -1 if nothing has been drawn there.
func get_palette_index(point: Vector2i) -> int:
	return indices_image.get_pixelv(point).r8 - 1


## Directly changes the palette index of a pixel in indexed mode. -1 clears the pixel.
func set_palette_index(point: Vector2i, index: int) -> void:
	indices_image.set_pixelv(point, Color((index + 1) / 255.0, 0, 0, 0))
	if index < 0 or index >= palette.size() or index == current_palette.transparent_index:
		set_pixelv(point, TRANSPARENT)
	else:
		set_pixelv(point, palette[index])


## Changes every palette index to [code]map[index][/code] in indexed mode.
## [param map] must contain 256 values. [param undrawn_index] is the index that is given
## to the pixels where nothing has been drawn, or -1 to leave them as they are.
## If [param mask] is given, only the pixels where [param mask], an image with an alpha channel,
## is visible are changed. The image's top left corner is at [param mask_offset] of the mask.
func remap_palette_indices(
	map: PackedInt32Array, undrawn_index := -1, mask: Image = null, mask_offset := Vector2i.ZERO
) -> void:
	if not is_indexed:
		return
	var stored_map := PackedByteArray([maxi(undrawn_index + 1, 0)])
	for i in 255:
		stored_map.append(clampi(map[i] + 1, 0, 255))
	var indices := indices_image.get_data()
	var image_width := get_width()
	if is_instance_valid(mask):
		var mask_rect := Rect2i(Vector2i.ZERO, mask.get_size())
		for i in indices.size():
			@warning_ignore("integer_division")
			var point := Vector2i(i % image_width, i / image_width) + mask_offset
			if mask_rect.has_point(point) and mask.get_pixelv(point).a > 0:
				indices[i] = stored_map[indices[i]]
	else:
		for i in indices.size():
			indices[i] = stored_map[indices[i]]
	indices_image.set_data(image_width, get_height(), false, Image.FORMAT_R8, indices)
	update_colors_from_indices()


## Replaces every stored index with the number at its position in [param stored_map], without
## changing the colors. Unlike most other methods, it can be used in a thread.
func move_stored_indices(stored_map: PackedByteArray) -> void:
	var indices := indices_image.get_data()
	for i in indices.size():
		indices[i] = stored_map[indices[i]]
	indices_image.set_data(
		indices_image.get_width(), indices_image.get_height(), false, Image.FORMAT_R8, indices
	)


## Does the same as [method convert_indexed_to_rgb], without needing the GPU.
func update_colors_from_indices() -> void:
	if not is_instance_valid(current_palette):
		return
	var stored_colors := PackedInt32Array()
	stored_colors.resize(256)
	for i in mini(palette.size(), 255):
		if i != current_palette.transparent_index:
			stored_colors[i + 1] = palette[i].to_abgr32()
	var indices := indices_image.get_data()
	var new_colors := PackedInt32Array()
	new_colors.resize(indices.size())
	for i in indices.size():
		new_colors[i] = stored_colors[indices[i]]
	var image_format := get_format()
	set_data(get_width(), get_height(), false, Image.FORMAT_RGBA8, new_colors.to_byte_array())
	if image_format != Image.FORMAT_RGBA8:
		self.convert(image_format)


## Finds the distance between colors [param c1] and [param c2].
func color_distance(c1: Color, c2: Color) -> float:
	var v1 := Vector4(c1.r, c1.g, c1.b, c1.a)
	var v2 := Vector4(c2.r, c2.g, c2.b, c2.a)
	return v2.distance_to(v1)


func pos_inside_image(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x <= get_width() - 1 and pos.y <= get_height() - 1


## Adds image data to a [param dict] [Dictionary]. Used for undo/redo.
func add_data_to_dictionary(dict: Dictionary, other_image: ImageExtended = null) -> void:
	# The order matters! Setting self's data first would make undo/redo appear to work incorrectly.
	if is_instance_valid(other_image):
		dict[other_image.indices_image] = indices_image.data
		dict[other_image] = data
	else:
		dict[indices_image] = indices_image.data
		dict[self] = data
