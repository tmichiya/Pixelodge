class_name CanvasColors
extends RefCounted
## Counts the colors of an image, without looking at every pixel in GDScript.

const MAX_COLORS := 256
## If there are more colors, very similar ones are put together before looking for the closest ones.
const MAX_EXACT_COLORS := 8192


## Several colors that become a single one.
class Box:
	var colors: PackedInt32Array
	var axis := 0
	## The greatest difference between the colors in one of their channels.
	var length := 0
	var middle := 0

	func _init(new_colors: PackedInt32Array) -> void:
		colors = new_colors
		var smallest := PackedInt32Array([255, 255, 255, 255])
		var greatest := PackedInt32Array([0, 0, 0, 0])
		for color in colors:
			for channel in 4:
				var value := (color >> (channel * 8)) & 0xff
				smallest[channel] = mini(smallest[channel], value)
				greatest[channel] = maxi(greatest[channel], value)
		for channel in 4:
			if greatest[channel] - smallest[channel] > length:
				axis = channel
				length = greatest[channel] - smallest[channel]
				@warning_ignore("integer_division")
				middle = (greatest[channel] + smallest[channel]) / 2

	func split() -> Array[Box]:
		var lower := PackedInt32Array()
		var upper := PackedInt32Array()
		for color in colors:
			if (color >> (axis * 8)) & 0xff <= middle:
				lower.append(color)
			else:
				upper.append(color)
		return [Box.new(lower), Box.new(upper)]


## Returns the parts of the cels of the visible layers that are inside of the canvas.
static func get_visible_images(project: Project, frame: Frame) -> Array[Image]:
	var images: Array[Image] = []
	var canvas_rect := Rect2i(Vector2i.ZERO, project.size)
	for layer in project.layers:
		var cel := frame.cels[layer.index]
		if cel is not PixelCel and cel is not Cel3D:
			continue
		if not layer.is_visible_in_hierarchy() or layer.is_active_mask():
			continue
		if is_zero_approx(cel.get_final_opacity(layer)):
			continue
		var image := cel.get_image()
		if not is_instance_valid(image) or image.is_empty():
			continue
		var rect := Rect2i(cel.offset, image.get_size()).intersection(canvas_rect)
		if rect.has_area():
			images.append(image.get_region(Rect2i(rect.position - cel.offset, rect.size)))
	return images


## Returns how many pixels have each color. The colors are the numbers of the image data, from
## which [method Color.to_abgr32] can be read. Fully transparent pixels are not counted.
## This can be used in a thread.
static func count(images: Array[Image]) -> Dictionary[int, int]:
	var counts: Dictionary[int, int] = {}
	for image in images:
		var used_rect := image.get_used_rect()
		if not used_rect.has_area():
			continue
		var used_image := image.get_region(used_rect)
		used_image.convert(Image.FORMAT_RGBA8)
		# Sorting is fast, and afterwards only one step is needed for each color.
		var data := used_image.get_data().to_int32_array()
		data.sort()
		var i := 0
		while i < data.size():
			var color := data[i]
			var end := i + 1
			if end < data.size() and data[end] == color:
				end = data.bsearch(color, false)
			if color & 0xff000000 != 0:
				counts[color] = counts.get(color, 0) + end - i
			i = end
	return counts


## Returns the colors from the one with the most pixels to the one with the fewest.
## If there are more than [param limit], similar colors are replaced by the most used one of them.
## This can be used in a thread.
static func sort(counts: Dictionary[int, int], limit := MAX_COLORS) -> PackedColorArray:
	if counts.size() > limit:
		counts = _merge(counts, limit)
	var sorted_colors := counts.keys()
	sorted_colors.sort_custom(
		func(a: int, b: int): return a < b if counts[a] == counts[b] else counts[a] > counts[b]
	)
	var colors := PackedColorArray()
	for color: int in sorted_colors:
		colors.append(
			Color.from_rgba8(
				color & 0xff, (color >> 8) & 0xff, (color >> 16) & 0xff, (color >> 24) & 0xff
			)
		)
	return colors


static func _merge(counts: Dictionary[int, int], limit: int) -> Dictionary[int, int]:
	var groups: Dictionary[int, PackedInt32Array] = {}
	if counts.size() > MAX_EXACT_COLORS:
		counts = _merge_similar(counts)
	var boxes: Array[Box] = [Box.new(PackedInt32Array(counts.keys()))]
	while boxes.size() < limit:
		var longest := 0
		for i in boxes.size():
			if boxes[i].length > boxes[longest].length:
				longest = i
		if boxes[longest].length == 0:
			break
		boxes.append_array(boxes.pop_at(longest).split())
	for i in boxes.size():
		groups[i] = boxes[i].colors
	return _replace_groups(counts, groups)


## Puts the colors together that are the same without the last bits of their channels.
static func _merge_similar(counts: Dictionary[int, int]) -> Dictionary[int, int]:
	var groups: Dictionary[int, PackedInt32Array] = {}
	for color in counts:
		var key := color & 0xe0f0f0f0
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		groups[key].append(color)
	return _replace_groups(counts, groups)


## Only keeps the most used color of each group, which gets all of the pixels.
static func _replace_groups(
	counts: Dictionary[int, int], groups: Dictionary[int, PackedInt32Array]
) -> Dictionary[int, int]:
	var new_counts: Dictionary[int, int] = {}
	for colors: PackedInt32Array in groups.values():
		var sum := 0
		var best := colors[0]
		for color in colors:
			sum += counts[color]
			if counts[color] > counts[best]:
				best = color
		new_counts[best] = sum
	return new_counts
