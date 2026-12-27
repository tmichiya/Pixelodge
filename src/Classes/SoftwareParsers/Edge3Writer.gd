class_name Edge3Writer
extends RefCounted
## Saves all of the image assets, palettes and sprite clips of a [ProjectFile]
## as a project file of EDGE3. See [Edge3Parser].

const PROTOCOL_VERSION := 2
const TYPES := Edge3Parser.ChunkTypes
## The types of the headers of collections. They are not needed for reading the file,
## and only contain the ids and numbers that EDGE3 gives to the next things that are created.
const LAYERS_HEADER := 5
const CELS_HEADER := 13
const MOTIONS_HEADER := 20
const FRAMES_HEADER := 25
const PALETTES_HEADER := 32
const SPRITE_CLIPS_HEADER := 63
const SPRITE_LAYERS_HEADER := 68
const SPRITE_FRAMES_HEADER := 75
const ASSETS_HEADER := 111
const FRAME_TAGS_HEADER := 124
const MAX_COLORS := 256
## What compressing nothing results in.
const EMPTY_ZLIB_STREAM: PackedByteArray = [0x78, 0x9c, 0x03, 0, 0, 0, 0, 0x01]

var notes := PackedStringArray()  ## What could not be converted without changing it.

var _is_indexed := false
var _transparent_index := 0
var _color_count := 1
var _palettes: Array[Palette] = []
var _frame_ids: Dictionary[Frame, int] = {}
var _motion_ids: Dictionary[Motion, int] = {}


static func save_edg3_file(file: ProjectFile, path: String) -> void:
	var writer := Edge3Writer.new()
	var bytes := writer.write(file)
	var output := FileAccess.open(path, FileAccess.WRITE)
	var error := FileAccess.get_open_error()
	if output:
		output.store_buffer(bytes)
		error = output.get_error()
		output.close()
	if error != OK:
		Global.popup_error(
			Global.tr("File failed to save. Error code %s (%s)") % [error, error_string(error)]
		)
		return
	Global.notification_label("File(s) exported")
	for note in writer.notes:
		Global.popup_error(note)


func write(file: ProjectFile) -> PackedByteArray:
	_is_indexed = file.assets.all(func(asset: Project): return asset.is_indexed())
	if not _is_indexed and file.assets.any(func(asset: Project): return asset.is_indexed()):
		_add_note(tr("The images in indexed mode were converted, because not all images use it."))
	_find_palettes(file)

	var header := PackedByteArray([0 if _is_indexed else 1])
	header.append_array(_u16(_color_count))
	var per_frame_palette := file.assets.any(
		func(asset: Project): return asset.uses_frame_palettes()
	)
	header.append_array([_transparent_index, int(per_frame_palette and _is_indexed), 0])
	header.append_array([file.pixel_aspect_ratio.x, file.pixel_aspect_ratio.y, 0])

	var asset_count := file.assets.size() + 1
	var assets: Array[PackedByteArray] = [
		_chunk(ASSETS_HEADER, [_u32(asset_count), _u32(asset_count), _u32(1)])
	]
	for i in file.assets.size():
		assets.append(_write_image_asset(file.assets[i], i + 1))
	var root := _chunk(
		TYPES.PROJECT,
		[
			_chunk(TYPES.PROJECT_HEADER, [header]),
			_write_time_settings(file.assets[0].fps),
			_chunk(TYPES.ASSETS, assets),
			_write_palettes(),
			_write_sprite(file),
		]
	)
	var result := Edge3Parser.MAGIC.to_ascii_buffer()
	result.append(PROTOCOL_VERSION)
	result.resize(Edge3Parser.HEADER_SIZE)
	result.append_array(root)
	return result


func _add_note(text: String) -> void:
	if not text in notes:
		notes.append(text)


func _chunk(type: int, contents: Array[PackedByteArray]) -> PackedByteArray:
	var size := 0
	for content in contents:
		size += content.size()
	var bytes := PackedByteArray()
	bytes.resize(Edge3Parser.CHUNK_HEADER_SIZE)
	bytes.encode_u16(0, type)
	bytes.encode_u32(2, size & 0xffffffff)
	bytes[6] = size >> 32
	for content in contents:
		bytes.append_array(content)
	return bytes


## Returns a chunk with a text, or nothing if the text is empty.
func _text_chunk(type: int, text: String) -> PackedByteArray:
	return PackedByteArray() if text.is_empty() else _chunk(type, [text.to_utf8_buffer()])


func _u16(value: int) -> PackedByteArray:
	var bytes := PackedByteArray([0, 0])
	bytes.encode_u16(0, value)
	return bytes


## Also used for signed numbers, since their bytes are the same.
func _u32(value: int) -> PackedByteArray:
	var bytes := PackedByteArray([0, 0, 0, 0])
	bytes.encode_u32(0, value & 0xffffffff)
	return bytes


func _color(color: Color) -> PackedByteArray:
	return _u32(color.to_argb32() if color.a > 0.0 else 0)


func _vector(value: Vector2i) -> PackedByteArray:
	return _u32(value.x) + _u32(value.y)


func _duration_chunk(type: int, duration: float) -> PackedByteArray:
	var bytes := PackedByteArray([0, 0, 0, 0])
	bytes.encode_float(0, duration)
	return _chunk(type, [_chunk(TYPES.DURATION_HEADER, [bytes])])


func _get_blend_mode(blend_mode: BaseLayer.BlendModes) -> int:
	var index := Edge3Parser.BLEND_MODES.find(blend_mode)
	if index == -1:
		if blend_mode != BaseLayer.BlendModes.PASS_THROUGH:
			_add_note(tr("Blend modes that EDGE3 does not have were replaced by the normal one."))
		return 0
	return index


func _write_time_settings(fps: float) -> PackedByteArray:
	var unit := Edge3Parser.TIME_UNITS.find(1000)
	for i in unit:
		var ticks := Edge3Parser.TIME_UNITS[i] / fps
		if ticks >= 0.5 and absf(ticks - roundf(ticks)) < 0.0001:
			unit = i
			break
	var tick_count := clampi(roundi(Edge3Parser.TIME_UNITS[unit] / fps), 1, 60000)
	return _chunk(
		TYPES.DURATION_SETTINGS,
		[_chunk(TYPES.DURATION_SETTINGS_HEADER, [PackedByteArray([unit]), _u32(tick_count)])]
	)


## The index of a palette in [member _palettes] is its id minus 1. All of them need to have
## the same number of colors and the same transparent index.
func _find_palettes(file: ProjectFile) -> void:
	var first: Palette = file.assets[0].palettes.get(
		file.get_active_asset().project_current_palette_name
	)
	if first == null and _is_indexed:
		first = Palettes.current_palette
	if is_instance_valid(first):
		_palettes.append(first)
	for palette: Palette in file.assets[0].palettes.values():
		if not palette in _palettes:
			_palettes.append(palette)
	if _palettes.is_empty():
		_palettes.append(first if is_instance_valid(first) else Palette.new("", 2, 1))
	for palette in _palettes:
		for index in palette.colors:
			_color_count = clampi(index + 1, _color_count, MAX_COLORS)
	_transparent_index = _palettes[0].transparent_index
	if _transparent_index < 0:
		_transparent_index = 0
		if _is_indexed:
			# Pixels that nothing has been drawn on need an index that is not used by a color.
			# The last one of 256 is never in use.
			_transparent_index = mini(_color_count, MAX_COLORS - 1)
	elif _palettes.any(func(p: Palette): return p.transparent_index != _transparent_index):
		_add_note(tr("All palettes now have the transparent index of the first one."))
	_color_count = maxi(_color_count, _transparent_index + 1)


func _write_palettes() -> PackedByteArray:
	var chunks: Array[PackedByteArray] = [
		_chunk(PALETTES_HEADER, [_u32(_palettes.size() + 1), _u32(_palettes.size() + 1)])
	]
	for i in _palettes.size():
		var contents: Array[PackedByteArray] = [
			_chunk(TYPES.PALETTE_HEADER, [_u32(i + 1)]),
			_text_chunk(TYPES.PALETTE_NAME, _palettes[i].name),
			_duration_chunk(TYPES.DURATION, 1.0),
		]
		for index in _color_count:
			var color := Color.BLACK
			if index in _palettes[i].colors:
				color = _palettes[i].colors[index].color
			var bytes := PackedByteArray([0, color.r8, color.g8, color.b8, color.a8])
			contents.append(_chunk(TYPES.COLOR, [_chunk(TYPES.COLOR_HEADER, [bytes])]))
		chunks.append(_chunk(TYPES.PALETTE, contents))
	return _chunk(TYPES.PALETTES, chunks)


func _write_image_asset(asset: Project, id: int) -> PackedByteArray:
	# Give an id to every image. Linked cels have the same one.
	var cel_chunks: Array[PackedByteArray] = []
	var image_ids: Dictionary[Image, int] = {}
	var image_offsets: Dictionary[Image, Vector2i] = {}
	for frame in asset.frames:
		for cel in frame.cels:
			if cel is not PixelCel or cel.image in image_ids:
				continue
			var cel_id := image_ids.size() + 1
			image_ids[cel.image] = cel_id
			# Small images are placed in one that has the size of the canvas,
			# while the other ones can keep their offset, and what is outside of the canvas.
			var has_canvas_size: bool = cel.image.get_size() == asset.size
			var offset: Vector2i = Vector2i.ZERO if has_canvas_size else cel.offset
			image_offsets[cel.image] = offset
			cel_chunks.append(
				_chunk(
					TYPES.CEL,
					[_chunk(TYPES.CEL_HEADER, [_u32(cel_id)]), _write_image(asset, cel, offset)]
				)
			)
	cel_chunks.push_front(_chunk(CELS_HEADER, [_u32(image_ids.size() + 1)]))

	var motions := asset.get_motions()
	var motion_chunks: Array[PackedByteArray] = [
		_chunk(MOTIONS_HEADER, [_u32(motions.size() + 1), _u32(motions.size() + 1)])
	]
	for i in motions.size():
		_motion_ids[motions[i]] = i + 1
		motion_chunks.append(_write_motion(asset, motions[i], image_ids, image_offsets))

	var next_layer := asset.layers.size() + 1
	var layer_chunks: Array[PackedByteArray] = [
		_chunk(LAYERS_HEADER, [_u32(next_layer), _u32(next_layer), _u32(next_layer)])
	]
	layer_chunks.append_array(_write_layers(asset, null))
	return _chunk(
		TYPES.IMAGE_ASSET,
		[
			_chunk(TYPES.ASSET_HEADER, [_u32(id), _color(asset.label_color)]),
			_text_chunk(TYPES.ASSET_NAME, asset.asset_name),
			_chunk(TYPES.IMAGE_ASSET_HEADER, [_vector(asset.size)]),
			_chunk(TYPES.LAYERS, layer_chunks),
			_chunk(TYPES.CELS, cel_chunks),
			_chunk(TYPES.MOTIONS, motion_chunks),
		]
	)


func _can_write_layer(layer: BaseLayer) -> bool:
	return layer is PixelLayer or layer is GroupLayer


## The ids of the layers are their indices plus 1. They are sorted from top to bottom.
func _write_layers(asset: Project, parent: BaseLayer) -> Array[PackedByteArray]:
	var chunks: Array[PackedByteArray] = []
	for i in range(asset.layers.size() - 1, -1, -1):
		var layer := asset.layers[i]
		if layer.parent != parent:
			continue
		if not _can_write_layer(layer):
			_add_note(tr("Layers that are neither pixel layers nor groups were left out."))
			continue
		if not layer.effects.is_empty():
			_add_note(tr("Layer effects were left out."))
		var mask_mode := 0
		if layer.mask_mode == BaseLayer.MaskModes.SHOW:
			mask_mode = 2
		elif layer.mask_mode == BaseLayer.MaskModes.HIDE:
			mask_mode = 3
		elif layer.clipping_mask:
			mask_mode = 1
		var header := _u32(i + 1)
		header.append(int(layer.visible) | int(layer.locked) << 1)
		header.append(_get_blend_mode(layer.blend_mode))
		header.append(roundi(layer.opacity * 100))
		header.append_array(_color(layer.ui_color))
		header.append(mask_mode)
		var contents: Array[PackedByteArray] = [
			_chunk(TYPES.LAYER_HEADER, [header]),
			_text_chunk(TYPES.LAYER_NAME, layer.name),
		]
		if layer is GroupLayer:
			contents.append(
				_chunk(TYPES.GROUP_LAYER_HEADER, [PackedByteArray([int(layer.expanded)])])
			)
			contents.append_array(_write_layers(asset, layer))
			chunks.append(_chunk(TYPES.GROUP_LAYER, contents))
		else:
			contents.append(
				_chunk(TYPES.IMAGE_LAYER_HEADER, [PackedByteArray([int(layer.new_cels_linked)])])
			)
			chunks.append(_chunk(TYPES.IMAGE_LAYER, contents))
	return chunks


func _write_motion(
	asset: Project,
	motion: Motion,
	image_ids: Dictionary[Image, int],
	image_offsets: Dictionary[Image, Vector2i]
) -> PackedByteArray:
	var motion_range := asset.get_motion_range(motion)
	var frame_chunks: Array[PackedByteArray] = [
		_chunk(FRAMES_HEADER, [_u32(asset.frames.size() + 1)])
	]
	for frame_index in range(motion_range.x, motion_range.y + 1):
		var frame := asset.frames[frame_index]
		_frame_ids[frame] = frame_index + 1
		var palette_id := maxi(_palettes.find(frame.palette), 0) + 1
		var refs := PackedByteArray()
		var properties: Array[PackedByteArray] = []
		for i in asset.layers.size():
			if not _can_write_layer(asset.layers[i]):
				continue
			var cel := frame.cels[i]
			var offset := Vector2i.ZERO
			if cel is PixelCel:
				refs.append_array(_u32(i + 1) + _u32(image_ids[cel.image]))
				offset = cel.offset - image_offsets[cel.image]
			var mark := maxi(Edge3Parser.CEL_MARK_COLORS.find(cel.ui_color), 0)
			if cel.z_index == 0 and cel.opacity >= 1.0 and offset == Vector2i.ZERO and mark == 0:
				continue
			var property := _u32(i + 1) + _u16(cel.z_index & 0xffff)
			property.append(roundi(cel.opacity * 100))
			property.append_array(_vector(offset))
			property.append(mark)
			properties.append(
				_chunk(
					TYPES.FRAME_LAYER_PROPERTY,
					[_chunk(TYPES.FRAME_LAYER_PROPERTY_HEADER, [property])]
				)
			)
		var contents: Array[PackedByteArray] = [
			_chunk(
				TYPES.FRAME_HEADER,
				[
					_u32(frame_index + 1),
					_u32(palette_id),
					PackedByteArray([1 if frame.is_included else 0])
				]
			),
			_duration_chunk(TYPES.DURATION, frame.duration),
			_chunk(TYPES.FRAME_CEL_REFS, [refs]),
		]
		contents.append_array(properties)
		frame_chunks.append(_chunk(TYPES.FRAME, contents))

	var tags: Array[SpriteTag] = []
	for animation_tag in asset.animation_tags:
		var tag := SpriteTag.new()
		tag.name = animation_tag.name
		tag.color = animation_tag.color
		tag.play_order = animation_tag.play_order
		tag.repeat = animation_tag.repeat
		tag.from = maxi(animation_tag.from - 1, motion_range.x) - motion_range.x
		tag.to = mini(animation_tag.to - 1, motion_range.y) - motion_range.x
		if tag.from <= tag.to:
			tags.append(tag)
	return _chunk(
		TYPES.MOTION,
		[
			_chunk(
				TYPES.MOTION_HEADER,
				[
					_u32(_motion_ids[motion]),
					PackedByteArray([Edge3Parser.PLAY_ORDERS.find(motion.play_order)])
				]
			),
			_text_chunk(TYPES.MOTION_NAME, motion.name),
			_duration_chunk(TYPES.MOTION_DURATION, motion.duration_scale),
			_chunk(TYPES.FRAMES, frame_chunks),
			_write_tags(tags),
		]
	)


func _write_tags(tags: Array[SpriteTag]) -> PackedByteArray:
	var chunks: Array[PackedByteArray] = [_chunk(FRAME_TAGS_HEADER, [_u32(tags.size() + 1)])]
	for i in tags.size():
		var header := _u32(i + 1) + _u32(tags[i].from) + _u32(tags[i].to)
		header.append(Edge3Parser.PLAY_ORDERS.find(tags[i].play_order))
		header.append_array(_u16(tags[i].repeat) + _color(tags[i].color))
		chunks.append(
			_chunk(
				TYPES.FRAME_TAG,
				[
					_chunk(TYPES.FRAME_TAG_HEADER, [header]),
					_text_chunk(TYPES.FRAME_TAG_NAME, tags[i].name)
				]
			)
		)
	return _chunk(TYPES.FRAME_TAGS, chunks)


## Writes the image of a cel, placed at [param offset] of an image that is as large as the canvas.
func _write_image(asset: Project, cel: PixelCel, offset: Vector2i) -> PackedByteArray:
	var source: Image = cel.get_image()
	if _is_indexed:
		source = cel.get_image().indices_image
	elif source.get_format() != Image.FORMAT_RGBA8:
		source = source.duplicate()
		source.convert(Image.FORMAT_RGBA8)
	var image := Image.create_empty(asset.size.x, asset.size.y, false, source.get_format())
	image.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), offset)
	if not _is_indexed:
		image = Edge3Parser.swap_red_and_blue(image)

	const TILE_SIZE := Edge3Parser.TILE_SIZE
	var columns := ceili(asset.size.x / float(TILE_SIZE))
	var tile_count := columns * ceili(asset.size.y / float(TILE_SIZE))
	var allocated := PackedByteArray()
	allocated.resize(ceili(tile_count / 8.0))
	var fills := PackedByteArray()
	var pixels := PackedByteArray()
	var pixel_size := 1 if _is_indexed else 4
	for i in tile_count:
		@warning_ignore("integer_division")
		var tile_pos := Vector2i(i % columns, i / columns) * TILE_SIZE
		var rect := Rect2i(tile_pos, Vector2i(TILE_SIZE, TILE_SIZE)).intersection(
			Rect2i(Vector2i.ZERO, asset.size)
		)
		var tile := image.get_region(rect)
		var data := tile.get_data()
		if _is_indexed:
			for j in data.size():
				var index := data[j] - 1
				data[j] = index if index >= 0 and index < _color_count else _transparent_index
		var first_pixel := data.slice(0, pixel_size)
		if _is_filled(data, first_pixel):
			fills.append_array(first_pixel)
		else:
			allocated[i >> 3] |= 1 << (i & 7)
			pixels.append_array(data)
	var compressed := EMPTY_ZLIB_STREAM
	if not pixels.is_empty():
		compressed = pixels.compress(FileAccess.COMPRESSION_DEFLATE)
	return _chunk(
		TYPES.TILED_IMAGE,
		[
			_chunk(
				TYPES.TILED_IMAGE_HEADER,
				[_vector(asset.size), PackedByteArray([1 if _is_indexed else 2]), _u16(TILE_SIZE)]
			),
			_chunk(TYPES.TILED_IMAGE_TILES, [allocated, fills, compressed]),
		]
	)


## Returns [code]true[/code] if [param data] only consists of copies of [param pixel].
func _is_filled(data: PackedByteArray, pixel: PackedByteArray) -> bool:
	var filled := pixel.duplicate()
	while filled.size() < data.size():
		filled.append_array(filled)
	return filled.slice(0, data.size()) == data


func _write_sprite(file: ProjectFile) -> PackedByteArray:
	var clips := file.sprites.clips
	var chunks: Array[PackedByteArray] = [
		_chunk(SPRITE_CLIPS_HEADER, [_u32(clips.size() + 1), _u32(clips.size() + 1)])
	]
	for i in clips.size():
		var clip := clips[i]
		var next_layer := 1
		for layer in clip.layers:
			next_layer = maxi(next_layer, layer.id + 1)
		var layer_chunks: Array[PackedByteArray] = [
			_chunk(SPRITE_LAYERS_HEADER, [_u32(next_layer), _u32(next_layer), _u32(next_layer)])
		]
		layer_chunks.append_array(_write_sprite_layers(clip, 0))
		var next_frame := clip.frames.size() + 1
		var frame_chunks: Array[PackedByteArray] = [
			_chunk(SPRITE_FRAMES_HEADER, [_u32(next_frame), _u32(next_frame)])
		]
		for j in clip.frames.size():
			frame_chunks.append(_write_sprite_frame(file, clip, j))
		var header := _u32(i + 1)
		header.append(Edge3Parser.PLAY_ORDERS.find(clip.play_order))
		header.append_array(_vector(clip.size))
		header.append(clip.pivot)
		(
			chunks
			. append(
				_chunk(
					TYPES.SPRITE_CLIP,
					[
						_chunk(TYPES.SPRITE_CLIP_HEADER, [header]),
						_text_chunk(TYPES.SPRITE_CLIP_NAME, clip.name),
						_duration_chunk(TYPES.SPRITE_CLIP_DURATION, clip.duration_scale),
						_chunk(TYPES.SPRITE_LAYERS, layer_chunks),
						_chunk(TYPES.SPRITE_FRAMES, frame_chunks),
						_write_tags(clip.tags),
					]
				)
			)
		)
	return _chunk(TYPES.SPRITE, chunks)


func _write_sprite_layers(clip: SpriteClip, parent_id: int) -> Array[PackedByteArray]:
	var chunks: Array[PackedByteArray] = []
	for layer in clip.layers:
		if layer.parent_id != parent_id:
			continue
		var header := _u32(layer.id)
		header.append(int(layer.visible))
		header.append_array(_color(layer.label_color))
		var contents: Array[PackedByteArray] = [
			_chunk(TYPES.SPRITE_LAYER_HEADER, [header]),
			_text_chunk(TYPES.SPRITE_LAYER_NAME, layer.name),
		]
		if layer.is_group:
			var flags := PackedByteArray([int(layer.expanded)])
			contents.append(_chunk(TYPES.SPRITE_GROUP_LAYER_HEADER, [flags]))
			contents.append_array(_write_sprite_layers(clip, layer.id))
			chunks.append(_chunk(TYPES.SPRITE_GROUP_LAYER, contents))
		else:
			var flags := PackedByteArray([int(layer.inherits_parts)])
			contents.append(_chunk(TYPES.SPRITE_PART_LAYER_HEADER, [flags]))
			chunks.append(_chunk(TYPES.SPRITE_PART_LAYER, contents))
	return chunks


func _write_sprite_frame(file: ProjectFile, clip: SpriteClip, index: int) -> PackedByteArray:
	var frame := clip.frames[index]
	var flags := PackedByteArray([int(frame.is_included)])
	var chunks: Array[PackedByteArray] = [
		_chunk(TYPES.SPRITE_FRAME_HEADER, [_u32(index + 1), flags]),
		_duration_chunk(TYPES.DURATION, frame.duration),
	]
	for layer in clip.layers:
		var part: SpritePart = frame.parts.get(layer.id)
		if part == null or not part.has_source(file):
			continue
		var header := _u32(layer.id)
		header.append_array(_u32(file.assets.find(part.asset) + 1))
		header.append_array(_u32(_motion_ids[part.frame.motion]) + _u32(_frame_ids[part.frame]))
		header.append_array(_vector(part.rect.position) + _vector(part.rect.end))
		header.append_array(_vector(part.offset))
		header.append(int(part.flip_h) | int(part.flip_v) << 1)
		header.append(Edge3Parser.ROTATIONS.find(part.rotation))
		header.append(_get_blend_mode(part.blend_mode))
		header.append(roundi(part.opacity * 100))
		chunks.append(_chunk(TYPES.SPRITE_PART, [_chunk(TYPES.SPRITE_PART_HEADER, [header])]))
	return _chunk(TYPES.SPRITE_FRAME, chunks)
