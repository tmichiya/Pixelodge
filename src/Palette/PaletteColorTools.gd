class_name PaletteColorTools
extends RefCounted
## Cleans up duplicate and unused colors of a palette, and creates gradients.
##
## In indexed mode, the indices of the images change together with the palette,
## so the images keep looking the same.

## [constant Cleanup.MERGE_DUPLICATES]: Only keep the first of the colors that are the same.[br]
## [constant Cleanup.CLEAR_UNUSED]: Empty the swatches of the colors that are not used.[br]
## [constant Cleanup.COMPACT]: Remove the unused colors, and move the rest to the front.[br]
## [constant Cleanup.REDUCE]: The same as compact, and also make the palette smaller.
enum Cleanup { MERGE_DUPLICATES, CLEAR_UNUSED, COMPACT, REDUCE }

enum GradientMode { RGB, HSV, OKLAB }

## The hues in OKHSL that shadows and lights are shifted to.
const SHADOW_HUE := 264.0
const LIGHT_HUE := 110.0


## The contents that a palette will have after cleaning it up.
class Result:
	var colors: Dictionary[int, Palette.PaletteColor] = {}
	var width := 0
	var height := 0
	var transparent_index := -1
	## See [member Palette.added_rows].
	var added_rows := 0
	## The new index of every possible old index. -1 clears the pixel.
	var index_map := PackedInt32Array()
	var _is_transparent_index_moved := false

	## Makes the pixels that use [param old_index] use [param new_index].
	func move_index(old_index: int, new_index: int) -> void:
		if old_index < index_map.size():
			index_map[old_index] = new_index
		if transparent_index == old_index and not _is_transparent_index_moved:
			transparent_index = new_index
			_is_transparent_index_moved = true

	func has_same_contents(other: Result) -> bool:
		if (
			width != other.width
			or height != other.height
			or transparent_index != other.transparent_index
			or colors.size() != other.colors.size()
		):
			return false
		return colors.keys().all(
			func(index: int) -> bool:
				return other.colors.has(index) and other.colors[index].color == colors[index].color
		)

	## Adds rows until all colors are inside of the grid.
	func fit_height() -> void:
		var last_index: int = colors.keys().max() if not colors.is_empty() else 0
		@warning_ignore("integer_division")
		height = maxi(height, last_index / width + 1)

	## Also counts the rows that are added, and removes them again when they are empty.
	func fit_added_rows() -> void:
		var last_index: int = colors.keys().max() if not colors.is_empty() else 0
		@warning_ignore("integer_division")
		var new_height := maxi(height - added_rows, last_index / width + 1)
		added_rows += new_height - height
		height = new_height


## Returns the indices of [param palette] that are used by any cel of [param project],
## including the ones that are hidden, in other frames or in other image assets of the file.
## When not in indexed mode, the colors have to be exactly the same.
static func find_used_indices(project: Project, palette: Palette) -> PackedInt32Array:
	var used: Dictionary[int, bool] = {}
	if project.is_indexed():
		return find_stored_indices(get_images_of_file(project, palette), palette)
	else:
		var used_colors: Dictionary[int, bool] = {}
		for image in get_images_of_file(project, palette):
			var rgba_image: Image = image
			if image.get_format() != Image.FORMAT_RGBA8:
				rgba_image = Image.new()
				rgba_image.copy_from(image)
				rgba_image.convert(Image.FORMAT_RGBA8)
			for color in rgba_image.get_data().to_int32_array():
				used_colors[color] = true
		for i in palette.colors:
			# The same byte order as the image data.
			var color := PackedByteArray()
			color.resize(4)
			color.encode_u32(0, palette.colors[i].color.to_abgr32())
			if used_colors.has(color.decode_s32(0)):
				used[i] = true
	var indices := PackedInt32Array(used.keys())
	indices.sort()
	return indices


## Returns the indices of [param palette] that [param images] use in indexed mode.
static func find_stored_indices(images: Array[ImageExtended], palette: Palette) -> PackedInt32Array:
	var stored_indices := PackedByteArray()
	stored_indices.resize(256)
	for image in images:
		for stored_index in image.indices_image.get_data():
			stored_indices[stored_index] = 1
	var indices := PackedInt32Array()
	for i in palette.colors:
		if i < 255 and stored_indices[i + 1] == 1:
			indices.append(i)
	indices.sort()
	return indices


## Calculates the contents of a palette with [param colors] and as many columns as
## [param palette]. The colors of [param used_indices] and the transparent one are kept after them,
## so that images in indexed mode keep looking the same.
static func create_from_colors(
	colors: PackedColorArray, palette: Palette, used_indices := PackedInt32Array()
) -> Result:
	var result := Result.new()
	result.width = palette.width
	result.height = 1
	result.index_map.resize(256)
	result.index_map.fill(-1)
	var index_of_color: Dictionary[int, int] = {}
	for i in colors.size():
		index_of_color[colors[i].to_rgba32()] = i
		result.colors[i] = Palette.PaletteColor.new(colors[i], i)
	var indices := palette.colors.keys()
	indices.sort()
	for i: int in indices:
		var color := palette.colors[i].color
		var is_transparent := i == palette.transparent_index and not used_indices.is_empty()
		var key := color.to_rgba32()
		if is_transparent or (i in used_indices and not index_of_color.has(key)):
			var new_index := result.colors.size()
			result.colors[new_index] = Palette.PaletteColor.new(color, new_index)
			if is_transparent:
				result.transparent_index = new_index
				result.index_map[i] = new_index if i < 256 else -1
				continue
			index_of_color[key] = new_index
		if i < 256:
			result.index_map[i] = index_of_color.get(key, -1)
	result.fit_height()
	return result


static func find_unused_indices(project: Project, palette: Palette) -> PackedInt32Array:
	var used := find_used_indices(project, palette)
	var indices := PackedInt32Array()
	for i in palette.colors:
		if not i in used:
			indices.append(i)
	indices.sort()
	return indices


## Returns the indices of the colors that also exist in another swatch.
static func find_duplicate_indices(palette: Palette) -> PackedInt32Array:
	var indices_of_color: Dictionary[int, PackedInt32Array] = {}
	for i in palette.colors:
		var key := palette.colors[i].color.to_rgba32()
		var same: PackedInt32Array = indices_of_color.get(key, PackedInt32Array())
		same.append(i)
		indices_of_color[key] = same
	var indices := PackedInt32Array()
	for key in indices_of_color:
		if indices_of_color[key].size() > 1:
			indices.append_array(indices_of_color[key])
	indices.sort()
	return indices


## Calculates the result of a clean up, without changing anything yet.
static func calculate(mode: Cleanup, project: Project, palette: Palette) -> Result:
	var result := Result.new()
	result.width = palette.width
	result.height = palette.height
	result.transparent_index = palette.transparent_index
	result.index_map = PackedInt32Array(range(256))
	var indices := palette.colors.keys()
	indices.sort()
	# The transparent index has a meaning of its own in indexed mode, so it always stays.
	var transparent_index := palette.transparent_index if project.is_indexed() else -1
	if mode == Cleanup.MERGE_DUPLICATES:
		var first_index_of: Dictionary[int, int] = {}
		for i: int in indices:
			var key := palette.colors[i].color.to_rgba32()
			if i != transparent_index and first_index_of.has(key):
				if i < 256:
					result.index_map[i] = first_index_of[key]
				continue
			if i != transparent_index:
				first_index_of[key] = i
			result.colors[i] = palette.colors[i].duplicate()
		return result

	var used := find_used_indices(project, palette)
	var kept := indices.filter(func(i: int): return i in used or i == transparent_index)
	if mode == Cleanup.CLEAR_UNUSED:
		for i: int in kept:
			result.colors[i] = palette.colors[i].duplicate()
		return result

	result.index_map.fill(-1)
	result.transparent_index = kept.find(palette.transparent_index)
	for new_index in kept.size():
		var old_index: int = kept[new_index]
		result.colors[new_index] = Palette.PaletteColor.new(
			palette.colors[old_index].color, new_index
		)
		if old_index < 256:
			result.index_map[old_index] = new_index
	if mode == Cleanup.REDUCE:
		var color_count := maxi(kept.size(), 1)
		result.width = mini(palette.width, color_count)
		result.height = ceili(color_count / float(result.width))
	return result


## Returns every image of the project once, since linked cels share theirs.
## If the frames have their own palettes, only returns those that use [param palette].
static func get_images(project: Project, palette: Palette = null) -> Array[ImageExtended]:
	var images: Dictionary[ImageExtended, bool] = {}
	for cel in project.get_all_pixel_cels():
		var has_other_palette := project.uses_frame_palettes() and cel.frame_palette != null
		if palette == null or not has_other_palette or cel.frame_palette == palette:
			images[cel.get_image()] = true
	return images.keys()


## Also returns the images of the other image assets, since they share the palettes.
static func get_images_of_file(project: Project, palette: Palette) -> Array[ImageExtended]:
	var images: Array[ImageExtended] = []
	for asset in project.file.assets:
		if asset.is_indexed() == project.is_indexed():
			images.append_array(get_images(asset, palette))
	return images


## Changes the indices of every image of the project.
static func remap_images(project: Project, palette: Palette, index_map: PackedInt32Array) -> void:
	for image in get_images(project, palette):
		image.remap_palette_indices(index_map)
	update_canvas(project)


## Returns the indices of every image of the project, for [method restore_image_indices].
static func save_image_indices(
	project: Project, palette: Palette
) -> Dictionary[ImageExtended, PackedByteArray]:
	var saved_indices: Dictionary[ImageExtended, PackedByteArray] = {}
	for image in get_images(project, palette):
		saved_indices[image] = image.indices_image.get_data().compress(FileAccess.COMPRESSION_ZSTD)
	return saved_indices


static func restore_image_indices(
	project: Project, saved_indices: Dictionary[ImageExtended, PackedByteArray]
) -> void:
	for image in saved_indices:
		var data := saved_indices[image].decompress(
			image.get_width() * image.get_height(), FileAccess.COMPRESSION_ZSTD
		)
		image.indices_image.set_data(
			image.get_width(), image.get_height(), false, Image.FORMAT_R8, data
		)
		image.update_colors_from_indices()
	update_canvas(project)


## Finds the pixels with exactly this color in all layers and frames of the project,
## and in the tiles of its tilesets. Returns the positions of the pixels in the data of each image.
static func find_pixels(project: Project, color: Color) -> Dictionary[Image, PackedInt32Array]:
	var pixels: Dictionary[Image, PackedInt32Array] = {}
	var images: Array[Image] = []
	images.assign(get_images(project))
	for tileset in project.tilesets:
		for tile in tileset.tiles:
			images.append(tile.image)
	var target := get_stored_color(color)
	for image in images:
		if image.is_empty():
			continue
		var data := get_pixel_data(image)
		var positions := PackedInt32Array()
		var position := data.find(target)
		while position != -1:
			positions.append(position)
			position = data.find(target, position + 1)
		if not positions.is_empty():
			pixels[image] = positions
	return pixels


## Changes the color of the pixels that have been found by [method find_pixels].
static func set_pixels(
	project: Project, pixels: Dictionary[Image, PackedInt32Array], color: Color
) -> void:
	var new_color := get_stored_color(color)
	for image in pixels:
		var data := get_pixel_data(image)
		for position in pixels[image]:
			data[position] = new_color
		var image_format := image.get_format()
		image.set_data(
			image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data.to_byte_array()
		)
		if image_format != Image.FORMAT_RGBA8:
			image.convert(image_format)
	for tileset in project.tilesets:
		tileset.updated.emit()
	update_canvas(project)


static func get_pixel_data(image: Image) -> PackedInt32Array:
	if image.get_format() != Image.FORMAT_RGBA8:
		var rgba_image := Image.new()
		rgba_image.copy_from(image)
		rgba_image.convert(Image.FORMAT_RGBA8)
		image = rgba_image
	return image.get_data().to_int32_array()


## Returns the color as one of the numbers of [method get_pixel_data].
static func get_stored_color(color: Color) -> int:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, color.to_abgr32())
	return bytes.decode_s32(0)


static func update_canvas(project: Project) -> void:
	for cel in project.get_all_pixel_cels():
		cel.update_texture(true)
	if project == Global.current_project:
		Global.canvas.queue_redraw_all_layers()
		for canvas_preview in Global.get_tree().get_nodes_in_group("CanvasPreviews"):
			canvas_preview.queue_redraw()


## Returns [param count] colors that change gradually from [param from] to [param to],
## including both of them.
static func create_gradient(
	mode: GradientMode, from: Color, to: Color, count: int
) -> PackedColorArray:
	var colors := PackedColorArray()
	for i in count:
		var weight := i / float(maxi(count - 1, 1))
		match mode:
			GradientMode.HSV:
				colors.append(_lerp_hsv(from, to, weight))
			GradientMode.OKLAB:
				colors.append(_lerp_oklab(from, to, weight))
			_:
				colors.append(from.lerp(to, weight))
	if count > 0:
		colors[0] = from
	if count > 1:
		colors[-1] = to
	return colors


## Returns [param count] variations of [param color] from dark to light, with the color itself at
## [method get_original_shade_index]. [param brightness_range] is how close the first and the last
## one are to black and white. [param hue_shift] is by how many degrees their hues change,
## but they never go further than blue and yellow.
static func create_shades(
	color: Color, count: int, brightness_range: float, hue_shift: float
) -> PackedColorArray:
	var colors := PackedColorArray()
	var original_index := get_original_shade_index(count)
	for i in count:
		if i == original_index:
			colors.append(color)
			continue
		var is_shadow := i < original_index
		var steps := original_index if is_shadow else count - 1 - original_index
		var weight := absi(i - original_index) / float(steps)
		var lightness := lerpf(color.ok_hsl_l, 0.0 if is_shadow else 1.0, weight * brightness_range)
		var hue := rad_to_deg(
			rotate_toward(
				color.ok_hsl_h * TAU,
				deg_to_rad(SHADOW_HUE if is_shadow else LIGHT_HUE),
				deg_to_rad(hue_shift * weight)
			)
		)
		# Grays have no hue, and stay gray.
		var saturation := color.ok_hsl_s if color.s > 0 else 0.0
		colors.append(
			Color.from_ok_hsl(fposmod(hue / 360.0, 1.0), saturation, lightness, color.a).clamp()
		)
	return colors


static func get_original_shade_index(count: int) -> int:
	return count / 2


## Fills a rectangle by mixing the colors of its corners, which are in the order
## top left, top right, bottom left, bottom right. Returns the colors row by row.
static func mix_corners(corners: PackedColorArray, size: Vector2i) -> PackedColorArray:
	var colors := PackedColorArray()
	var left := create_gradient(GradientMode.OKLAB, corners[0], corners[2], size.y)
	var right := create_gradient(GradientMode.OKLAB, corners[1], corners[3], size.y)
	for y in size.y:
		colors.append_array(create_gradient(GradientMode.OKLAB, left[y], right[y], size.x))
	return colors


## The hue takes the shortest way around.
static func _lerp_hsv(from: Color, to: Color, weight: float) -> Color:
	# Colors without saturation have no hue, so use the one of the other color.
	var from_hue := from.h if from.s > 0 else to.h
	var to_hue := to.h if to.s > 0 else from.h
	var hue := fposmod(lerp_angle(from_hue * TAU, to_hue * TAU, weight) / TAU, 1.0)
	return Color.from_hsv(
		hue, lerpf(from.s, to.s, weight), lerpf(from.v, to.v, weight), lerpf(from.a, to.a, weight)
	)


## See https://bottosson.github.io/posts/oklab/
static func _lerp_oklab(from: Color, to: Color, weight: float) -> Color:
	var lab := _srgb_to_oklab(from).lerp(_srgb_to_oklab(to), weight)
	var l := pow(lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z, 3)
	var m := pow(lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z, 3)
	var s := pow(lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z, 3)
	var color := (
		Color(
			clampf(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, 0, 1),
			clampf(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, 0, 1),
			clampf(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s, 0, 1)
		)
		. linear_to_srgb()
	)
	color.a = lerpf(from.a, to.a, weight)
	return color


static func _srgb_to_oklab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1 / 3.0)
	return Vector3(
		0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
	)
