class_name TextureAtlas
extends RefCounted
## Packs the parts of [SpriteClips] into as few images as possible, and creates the JSON data
## that is needed to put the frames together, in the format of EDGE3.

const BLEND_MODE_NAMES: Dictionary[BaseLayer.BlendModes, String] = {
	BaseLayer.BlendModes.NORMAL: "normal",
	BaseLayer.BlendModes.DARKEN: "darken",
	BaseLayer.BlendModes.MULTIPLY: "multiply",
	BaseLayer.BlendModes.COLOR_BURN: "color-burn",
	BaseLayer.BlendModes.LIGHTEN: "lighten",
	BaseLayer.BlendModes.SCREEN: "screen",
	BaseLayer.BlendModes.COLOR_DODGE: "color-dodge",
	BaseLayer.BlendModes.ADD: "add",
	BaseLayer.BlendModes.OVERLAY: "overlay",
	BaseLayer.BlendModes.SOFT_LIGHT: "soft-light",
	BaseLayer.BlendModes.HARD_LIGHT: "hard-light",
	BaseLayer.BlendModes.DIFFERENCE: "difference",
	BaseLayer.BlendModes.EXCLUSION: "exclusion",
	BaseLayer.BlendModes.HUE: "hue",
	BaseLayer.BlendModes.SATURATION: "saturation",
	BaseLayer.BlendModes.COLOR: "color",
	BaseLayer.BlendModes.LUMINOSITY: "luminosity",
	BaseLayer.BlendModes.SUBTRACT: "subtract",
}
const PLAY_ORDER_NAMES: Dictionary[Motion.PlayOrder, String] = {
	Motion.PlayOrder.FORWARD: "forward",
	Motion.PlayOrder.BACKWARDS: "reverse",
	Motion.PlayOrder.PING_PONG: "pingPong",
	Motion.PlayOrder.PING_PONG_BACKWARDS: "pingPongReverse",
}
const ROTATION_NAMES: PackedStringArray = ["none", "right90", "right180", "left90"]
const PIVOT_NAMES: PackedStringArray = ["topLeft", "center", "bottomCenter"]

var max_size := Vector2i(2048, 2048)
var allows_several_pages := true
var padding := 1
var extrudes_edges := false

var pages: Array[Image] = []
var clips: Array[Dictionary] = []  ## The data of the clips for the JSON file.

var _regions: Dictionary[String, Dictionary] = {}  ## The areas that the parts use.


## Creates the images and the data. Returns a message if this is not possible,
## or an empty string if it is.
func pack(sprites: SpriteClips) -> String:
	pages.clear()
	clips.clear()
	_regions.clear()
	for clip in sprites.clips:
		for frame_index in _get_included_frames(clip):
			for part in clip.get_visible_parts(frame_index):
				_regions[_get_region_key(part)] = {"part": part}
	if _regions.is_empty():
		return "There are no parts to export."
	var error := _arrange_regions()
	if not error.is_empty():
		return error
	_draw_pages(sprites)
	for clip in sprites.clips:
		if not _get_included_frames(clip).is_empty():
			clips.append(_get_clip_data(clip))
	return ""


## Returns the paths of the files that would be created. The last one is the JSON file.
func get_paths(path: String) -> PackedStringArray:
	var base := path.get_basename()
	var paths := PackedStringArray()
	for i in pages.size():
		paths.append("%s_%s.png" % [base, i] if pages.size() > 1 else base + ".png")
	paths.append(base + ".json")
	return paths


func save(path: String) -> Error:
	var paths := get_paths(path)
	for i in pages.size():
		var error := pages[i].save_png(paths[i])
		if error != OK:
			return error
	var file := FileAccess.open(paths[-1], FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(get_data(path), "\t", false))
	return file.get_error()


func get_data(path: String) -> Dictionary:
	var page_names := []
	for page_path in get_paths(path).slice(0, -1):
		page_names.append(page_path.get_file())
	return {
		"schemaVersion": 1,
		"type": "Edge3SpriteAnimationTextureAtlas",
		"pages": page_names,
		"clips": clips,
	}


## Puts the regions in rows, starting with the tallest ones.
func _arrange_regions() -> String:
	var keys := _regions.keys()
	keys.sort_custom(
		func(a: String, b: String):
			var size_a := (_regions[a].part as SpritePart).rect.size
			var size_b := (_regions[b].part as SpritePart).rect.size
			return size_a.y > size_b.y or (size_a.y == size_b.y and size_a.x > size_b.x)
	)
	# Every row is a rectangle, whose size is the part of it that is in use.
	var rows: Array[Dictionary] = []
	var page_heights: Array[int] = []
	for key: String in keys:
		var part_size: Vector2i = _regions[key].part.rect.size
		var needed := part_size + Vector2i(padding, padding) * 2
		if needed.x > max_size.x or needed.y > max_size.y:
			return "A part is larger than the maximum size."
		var row: Dictionary = {}
		for candidate in rows:
			if candidate.rect.end.x + needed.x <= max_size.x and candidate.rect.size.y >= needed.y:
				row = candidate
				break
		if row.is_empty():
			var page := 0
			while page < page_heights.size() and page_heights[page] + needed.y > max_size.y:
				page += 1
			if page == page_heights.size():
				if page > 0 and not allows_several_pages:
					return "The parts do not fit in one image of the maximum size."
				page_heights.append(0)
			row = {"page": page, "rect": Rect2i(0, page_heights[page], 0, needed.y)}
			page_heights[page] += needed.y
			rows.append(row)
		_regions[key].page = row.page
		_regions[key].rect = Rect2i(
			Vector2i(row.rect.end.x + padding, row.rect.position.y + padding), part_size
		)
		row.rect.size.x += needed.x
	for page in page_heights.size():
		var page_size := Vector2i(1, page_heights[page])
		for row in rows:
			if row.page == page:
				page_size.x = maxi(page_size.x, row.rect.end.x)
		pages.append(Image.create(page_size.x, page_size.y, false, Image.FORMAT_RGBA8))
	return ""


func _draw_pages(sprites: SpriteClips) -> void:
	for key in _regions:
		# The image without the transformation of the part.
		var source := SpritePart.new()
		source.asset = _regions[key].part.asset
		source.frame = _regions[key].part.frame
		source.rect = _regions[key].part.rect
		var image := sprites.renderer.get_part_image(source)
		var rect: Rect2i = _regions[key].rect
		var page := pages[_regions[key].page]
		page.blit_rect(image, Rect2i(Vector2i.ZERO, rect.size), rect.position)
		if not extrudes_edges:
			continue
		var outer := rect.grow(padding)
		for y in range(outer.position.y, outer.end.y):
			for x in range(outer.position.x, outer.end.x):
				var pos := Vector2i(x, y)
				if not rect.has_point(pos):
					page.set_pixelv(
						pos, page.get_pixelv(pos.clamp(rect.position, rect.end - Vector2i.ONE))
					)


func _get_included_frames(clip: SpriteClip) -> Array[int]:
	var included: Array[int] = []
	for i in clip.frames.size():
		if clip.frames[i].is_included:
			included.append(i)
	return included


func _get_region_key(part: SpritePart) -> String:
	return str([part.asset.get_instance_id(), part.frame.get_instance_id(), part.rect])


func _get_clip_data(clip: SpriteClip) -> Dictionary:
	var visible_layers := clip.layers.filter(
		func(layer: SpriteLayer): return not layer.is_group and clip.is_layer_visible(layer)
	)
	var included := _get_included_frames(clip)
	var frames := []
	for frame_index in included:
		var parts := []
		for layer_index in visible_layers.size():
			var part := clip.get_part(frame_index, visible_layers[layer_index], true)
			if part:
				parts.append(_get_part_data(part, layer_index))
		var fps := Global.current_project.fps
		var duration := roundi(clip.get_frame_duration(frame_index, fps) * 1000)
		frames.append({"duration": duration, "parts": parts})
	var tags := []
	for tag in clip.tags:
		var tagged := included.filter(func(index: int): return tag.has_frame(index))
		if tagged.is_empty():
			continue
		(
			tags
			. append(
				{
					"name": tag.name,
					"fromFrameIndex": included.find(tagged[0]),
					"toFrameIndex": included.find(tagged[-1]),
					"playOrder": PLAY_ORDER_NAMES[tag.play_order],
					"repeat": tag.repeat,
					"color": "#" + tag.color.to_html().to_upper(),
				}
			)
		)
	return {
		"name": clip.name,
		"playOrder": PLAY_ORDER_NAMES[clip.play_order],
		"frameTags": tags,
		"canvasSize": {"w": clip.size.x, "h": clip.size.y},
		"pivotPreset": PIVOT_NAMES[clip.pivot],
		"layers":
		visible_layers.map(func(layer: SpriteLayer): return {"path": _get_layer_path(clip, layer)}),
		"frames": frames,
	}


func _get_part_data(part: SpritePart, layer_index: int) -> Dictionary:
	var region := _regions[_get_region_key(part)]
	var rect: Rect2i = region.rect
	return {
		"layerIndex": layer_index,
		"pageIndex": region.page,
		"rect": {"x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y},
		"offset": {"x": part.offset.x, "y": part.offset.y},
		"flipH": part.flip_h,
		"flipV": part.flip_v,
		"rotate": ROTATION_NAMES[part.rotation],
		"blendMode": BLEND_MODE_NAMES.get(part.blend_mode, "normal"),
		"opacity": roundi(part.opacity * 100),
	}


func _get_layer_path(clip: SpriteClip, layer: SpriteLayer) -> Array[String]:
	var path: Array[String] = []
	while layer:
		path.push_front(layer.name)
		layer = clip.find_layer(layer.parent_id)
	return path
