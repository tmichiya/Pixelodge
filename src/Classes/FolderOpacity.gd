class_name FolderOpacity
extends RefCounted
## The opacity of folders that are set to pass through.
##
## The layers inside of them are blended directly with everything that is behind the folder.
## To fade the folder as a whole, the result is mixed with what has been there before its first
## layer. Folders with other blend modes don't need this, because they are blended as one image.

## The first rows are described in [code]BlendLayers.gdshader[/code].
const METADATA_ROWS := 4
const MAX_LEVELS := 16  ## Has to be the same as the one in [code]BlendLayers.gdshader[/code].


## Layers of the same folder that are blended one after another.
class Section:
	var folder: BaseLayer
	var level := 0  ## The number of sections that this one is inside of.
	var start := 0
	var end := 0  ## The index of the last layer.
	var opacity := 1.0

	func _init(_folder: BaseLayer, _level: int, _index: int, _opacity: float) -> void:
		folder = _folder
		level = _level
		start = _index
		end = _index
		opacity = _opacity


## Returns the sections of [param layers], which have to be in the order they are blended in.
## Sections come after the ones that they are inside of. Only [param folders] are taken into
## account. If [param animated] is [code]false[/code], the current layer uses the opacity that is
## shown in its properties, even if it is different from the one of its keyframes.
static func get_sections(
	layers: Array[BaseLayer], folders: Array[BaseLayer], frame: Frame, animated := true
) -> Array[Section]:
	var sections: Array[Section] = []
	var opacities := _get_opacities(folders, frame, animated)
	if opacities.is_empty():
		return sections
	var open_sections: Array[Section] = []
	for i in layers.size():
		var hierarchy: Array[BaseLayer] = []
		for ancestor in layers[i].get_ancestors():
			if ancestor.is_blender() and ancestor in folders:
				hierarchy.clear()  # These are already a part of the image of the ancestor.
			elif opacities.has(ancestor):
				hierarchy.push_front(ancestor)
		for level in mini(hierarchy.size(), MAX_LEVELS):
			if level < open_sections.size():
				if open_sections[level].folder == hierarchy[level]:
					open_sections[level].end = i
					continue
				open_sections.resize(level)
			var section := Section.new(hierarchy[level], level, i, opacities[hierarchy[level]])
			open_sections.append(section)
			sections.append(section)
		open_sections.resize(mini(open_sections.size(), hierarchy.size()))
	return sections


## Returns how visible [param layer] is because of all of the folders it is inside of,
## for when it is not blended together with the other layers.
static func get_total(layer: BaseLayer, frame: Frame) -> float:
	var total := 1.0
	var opacities := _get_opacities(layer.get_ancestors(), frame, true)
	for folder in opacities:
		total *= opacities[folder]
	return total


## Returns [param metadata] with two more rows for each level, if there are any sections.
static func add_to_metadata(metadata: Image, sections: Array[Section]) -> Image:
	if sections.is_empty():
		return metadata
	var level_count := 0
	for section in sections:
		level_count = maxi(level_count, section.level + 1)
	var width := metadata.get_width()
	var result := Image.create_empty(
		width, METADATA_ROWS + level_count * 2, false, metadata.get_format()
	)
	result.blit_rect(metadata, Rect2i(0, 0, width, METADATA_ROWS), Vector2i.ZERO)
	for section in sections:
		var row := METADATA_ROWS + section.level * 2
		result.set_pixel(section.end, row, Color(section.opacity, 0.0, 0.0))
		# 0.25 is where a section starts, 0.5 where it ends, and 0.75 is for a single layer.
		if section.start == section.end:
			result.set_pixel(section.start, row + 1, Color(0.75, 0.0, 0.0))
		else:
			result.set_pixel(section.start, row + 1, Color(0.25, 0.0, 0.0))
			result.set_pixel(section.end, row + 1, Color(0.5, 0.0, 0.0))
	return result


## Does the same as the shader, for when there is no rendering device.
static func fade_image(behind: Image, image: Image, opacity: float) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var old := behind.get_pixel(x, y)
			var new := image.get_pixel(x, y)
			if old == new:
				continue
			var alpha := lerpf(old.a, new.a, opacity)
			if alpha > 0.0:
				var weight := new.a * opacity / alpha
				new = old.lerp(new, weight)
			new.a = alpha
			image.set_pixel(x, y, new)


static func _get_opacities(
	folders: Array[BaseLayer], frame: Frame, animated: bool
) -> Dictionary[BaseLayer, float]:
	var opacities: Dictionary[BaseLayer, float] = {}
	for folder in folders:
		if folder is not GroupLayer or folder.is_blender():
			continue
		var frame_index := folder.project.frames.find(frame)
		var opacity := folder.get_opacity(frame_index)
		if not animated:
			opacity = folder.get_shown_opacity(frame_index)
		opacity *= frame.cels[folder.index].opacity
		if opacity < 1.0:
			opacities[folder] = opacity
	return opacities
