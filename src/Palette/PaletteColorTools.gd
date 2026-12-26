class_name PaletteColorTools
extends RefCounted
## Finds duplicate and unused colors of a palette, and cleans them up.
##
## In indexed mode, the indices of the images change together with the palette,
## so the images keep looking the same.

## [constant Cleanup.MERGE_DUPLICATES]: Only keep the first of the colors that are the same.[br]
## [constant Cleanup.CLEAR_UNUSED]: Empty the swatches of the colors that are not used.[br]
## [constant Cleanup.COMPACT]: Remove the unused colors, and move the rest to the front.[br]
## [constant Cleanup.REDUCE]: The same as compact, and also make the palette smaller.
enum Cleanup { MERGE_DUPLICATES, CLEAR_UNUSED, COMPACT, REDUCE }


## The contents that a palette will have after cleaning it up.
class Result:
	var colors: Dictionary[int, Palette.PaletteColor] = {}
	var width := 0
	var height := 0
	var transparent_index := -1
	## The new index of every possible old index. -1 clears the pixel.
	var index_map := PackedInt32Array()


## Returns the indices of [param palette] that are used by any cel of [param project],
## including the ones that are hidden or in other frames.
## When not in indexed mode, the colors have to be exactly the same.
static func find_used_indices(project: Project, palette: Palette) -> PackedInt32Array:
	var used: Dictionary[int, bool] = {}
	if project.is_indexed():
		var stored_indices := PackedByteArray()
		stored_indices.resize(256)
		for image in get_images(project):
			for stored_index in image.indices_image.get_data():
				stored_indices[stored_index] = 1
		for i in palette.colors:
			if i < 255 and stored_indices[i + 1] == 1:
				used[i] = true
	else:
		var used_colors: Dictionary[int, bool] = {}
		for image in get_images(project):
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
static func get_images(project: Project) -> Array[ImageExtended]:
	var images: Dictionary[ImageExtended, bool] = {}
	for cel in project.get_all_pixel_cels():
		images[cel.get_image()] = true
	return images.keys()


## Changes the indices of every image of the project.
static func remap_images(project: Project, index_map: PackedInt32Array) -> void:
	for image in get_images(project):
		image.remap_palette_indices(index_map)
	_update_canvas(project)


## Returns the indices of every image of the project, for [method restore_image_indices].
static func save_image_indices(project: Project) -> Dictionary[ImageExtended, PackedByteArray]:
	var saved_indices: Dictionary[ImageExtended, PackedByteArray] = {}
	for image in get_images(project):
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
	_update_canvas(project)


static func _update_canvas(project: Project) -> void:
	for cel in project.get_all_pixel_cels():
		cel.update_texture(true)
	if project == Global.current_project:
		Global.canvas.queue_redraw_all_layers()
		for canvas_preview in Global.get_tree().get_nodes_in_group("CanvasPreviews"):
			canvas_preview.queue_redraw()
