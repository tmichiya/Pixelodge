class_name Edge3Parser
extends RefCounted
## Opens the project files of EDGE3 (.edg3), with their image assets, palettes and sprite clips.
##
## Based on https://edge3.takabosoft.com/en/technical/edg3-file-format/
## Version 1 of the format is not documented. It has a single image, whose layers, cels and
## motions are directly in the project, and the size of the image is in the project header.

enum ChunkTypes {
	PROJECT = 1,
	PROJECT_HEADER_V1 = 2,
	LAYERS = 4,
	LAYER_HEADER = 6,
	LAYER_NAME = 7,
	GROUP_LAYER = 8,
	GROUP_LAYER_HEADER = 9,
	IMAGE_LAYER = 10,
	IMAGE_LAYER_HEADER = 11,
	CELS = 12,
	CEL = 14,
	CEL_HEADER = 15,
	TILED_IMAGE = 16,
	TILED_IMAGE_HEADER = 17,
	TILED_IMAGE_TILES = 18,
	MOTIONS = 19,
	MOTION = 21,
	MOTION_HEADER = 22,
	MOTION_NAME = 23,
	FRAMES = 24,
	FRAME = 26,
	FRAME_HEADER = 27,
	FRAME_CEL_REFS = 28,
	DURATION = 29,
	DURATION_HEADER = 30,
	PALETTES = 31,
	PALETTE = 33,
	PALETTE_HEADER = 34,
	PALETTE_NAME = 35,
	COLOR = 36,
	COLOR_HEADER = 37,
	DURATION_SETTINGS = 48,
	DURATION_SETTINGS_HEADER = 49,
	SPRITE = 62,
	SPRITE_CLIP = 64,
	SPRITE_CLIP_HEADER = 65,
	SPRITE_CLIP_NAME = 66,
	SPRITE_LAYERS = 67,
	SPRITE_LAYER_HEADER = 69,
	SPRITE_LAYER_NAME = 70,
	SPRITE_GROUP_LAYER = 71,
	SPRITE_GROUP_LAYER_HEADER = 72,
	SPRITE_PART_LAYER = 73,
	SPRITE_FRAMES = 74,
	SPRITE_FRAME = 76,
	SPRITE_FRAME_HEADER = 77,
	SPRITE_PART = 78,
	MOTION_DURATION = 96,
	SPRITE_CLIP_DURATION = 97,
	PROJECT_HEADER = 108,
	ASSETS = 110,
	ASSET_HEADER = 112,
	ASSET_NAME = 113,
	GROUP_ASSET = 114,
	IMAGE_ASSET = 116,
	IMAGE_ASSET_HEADER = 117,
	SPRITE_PART_HEADER = 119,
	SPRITE_PART_LAYER_HEADER = 120,
	FRAME_LAYER_PROPERTY = 121,
	FRAME_LAYER_PROPERTY_HEADER = 122,
	FRAME_TAGS = 123,
	FRAME_TAG = 125,
	FRAME_TAG_HEADER = 126,
	FRAME_TAG_NAME = 127,
}

const MAGIC := "TAKABO SOFT EDGE3 PROJECT 000"
## Palette files begin with this, directly followed by the chunks.
const PALETTES_MAGIC := "TAKABO SOFT EDGE3 PALETTES 000"
const PROTOCOL_VERSIONS: PackedInt32Array = [1, 2]
const HEADER_SIZE := 38
const CHUNK_HEADER_SIZE := 7
const TILE_SIZE := 32
const MAX_IMAGE_SIZE := 16384
const MAX_CHUNK_DEPTH := 64
## The frames per second of the time units.
const TIME_UNITS: PackedInt32Array = [10, 15, 20, 24, 30, 60, 100, 1000, 3000]
const PLAY_ORDERS: Array[Motion.PlayOrder] = [
	Motion.PlayOrder.FORWARD,
	Motion.PlayOrder.PING_PONG,
	Motion.PlayOrder.BACKWARDS,
	Motion.PlayOrder.PING_PONG_BACKWARDS,
]
const BLEND_MODES: Array[BaseLayer.BlendModes] = [
	BaseLayer.BlendModes.NORMAL,
	BaseLayer.BlendModes.DARKEN,
	BaseLayer.BlendModes.MULTIPLY,
	BaseLayer.BlendModes.COLOR_BURN,
	BaseLayer.BlendModes.LIGHTEN,
	BaseLayer.BlendModes.SCREEN,
	BaseLayer.BlendModes.COLOR_DODGE,
	BaseLayer.BlendModes.ADD,
	BaseLayer.BlendModes.OVERLAY,
	BaseLayer.BlendModes.SOFT_LIGHT,
	BaseLayer.BlendModes.HARD_LIGHT,
	BaseLayer.BlendModes.DIFFERENCE,
	BaseLayer.BlendModes.EXCLUSION,
	BaseLayer.BlendModes.HUE,
	BaseLayer.BlendModes.SATURATION,
	BaseLayer.BlendModes.COLOR,
	BaseLayer.BlendModes.LUMINOSITY,
	BaseLayer.BlendModes.SUBTRACT,
]
## Rotations to the left by 90, 180 and 270 degrees, followed by the ones to the right.
const ROTATIONS: Array[SpritePart.Rotation] = [
	SpritePart.Rotation.NONE,
	SpritePart.Rotation.COUNTERCLOCKWISE,
	SpritePart.Rotation.HALF,
	SpritePart.Rotation.CLOCKWISE,
	SpritePart.Rotation.CLOCKWISE,
	SpritePart.Rotation.HALF,
	SpritePart.Rotation.COUNTERCLOCKWISE,
]
const CEL_MARK_COLORS: PackedColorArray = [
	Color.TRANSPARENT, Color.RED, Color.HOT_PINK, Color.YELLOW, Color.CYAN, Color.BLUE
]

var error := ""  ## Is not empty if the file could not be read.
var notes := PackedStringArray()  ## What could not be converted without changing it.
## What is in the file but not in the project, and would be lost by overwriting the file.
var unread_contents := PackedStringArray()

var _is_indexed := false
var _transparent_index := 0
var _per_frame_palette := false
var _fps := 30.0
var _palettes: Dictionary[int, Palette] = {}
var _first_palette_name := ""
var _projects: Array[Project] = []
## The frames, by the id of their image asset, their motion, and the frame itself.
var _frames: Dictionary[Vector3i, Frame] = {}


## A part of the file, that can contain other chunks.
class Chunk:
	var type := 0
	var bytes: PackedByteArray  ## The bytes of the entire file.
	var start := 0
	var end := 0

	func _init(_type: int, _bytes: PackedByteArray, _start: int, _end: int) -> void:
		type = _type
		bytes = _bytes
		start = _start
		end = _end

	func get_size() -> int:
		return end - start

	## Returns the chunks that are inside of this one, in the order in which they are saved.
	func get_children() -> Array[Chunk]:
		var children: Array[Chunk] = []
		var pos := start
		while pos + CHUNK_HEADER_SIZE <= end:
			var child_start := pos + CHUNK_HEADER_SIZE
			var child_size := bytes.decode_u32(pos + 2) | (bytes[pos + 6] << 32)
			if child_size > end - child_start:
				break
			children.append(
				Chunk.new(bytes.decode_u16(pos), bytes, child_start, child_start + child_size)
			)
			pos = child_start + child_size
		return children

	func find_all(child_type: ChunkTypes) -> Array[Chunk]:
		return get_children().filter(func(child: Chunk): return child.type == child_type)

	## Returns an empty chunk if there is none of the given type.
	func find(child_type: ChunkTypes) -> Chunk:
		for child in get_children():
			if child.type == child_type:
				return child
		return Chunk.new(0, bytes, end, end)

	## The methods below return the given default value if the chunk is too short.
	func get_u8(offset: int, default := 0) -> int:
		return bytes[start + offset] if offset + 1 <= get_size() else default

	func get_u16(offset: int, default := 0) -> int:
		return bytes.decode_u16(start + offset) if offset + 2 <= get_size() else default

	func get_s16(offset: int, default := 0) -> int:
		return bytes.decode_s16(start + offset) if offset + 2 <= get_size() else default

	func get_u32(offset: int, default := 0) -> int:
		return bytes.decode_u32(start + offset) if offset + 4 <= get_size() else default

	func get_s32(offset: int, default := 0) -> int:
		return bytes.decode_s32(start + offset) if offset + 4 <= get_size() else default

	func get_float(offset: int, default := 0.0) -> float:
		return bytes.decode_float(start + offset) if offset + 4 <= get_size() else default

	func get_color(offset: int) -> Color:
		return Color.hex(_argb_to_rgba(get_u32(offset)))

	func get_string() -> String:
		return bytes.slice(start, end).get_string_from_utf8()

	func get_bytes(from := 0) -> PackedByteArray:
		return bytes.slice(mini(start + from, end), end)

	func _argb_to_rgba(argb: int) -> int:
		return ((argb << 8) | (argb >> 24)) & 0xffffffff


static func open_edg3_file(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		var open_error := FileAccess.get_open_error()
		Global.popup_error(
			(
				Global.tr("File failed to open. Error code %s (%s)")
				% [open_error, error_string(open_error)]
			)
		)
		return
	var parser := Edge3Parser.new()
	var project := parser.read(bytes, path.uri_decode().get_file().get_basename())
	if not is_instance_valid(project):
		Global.popup_error(
			Global.tr("Can't load file '%s'.") % path.get_file() + "\n" + parser.error
		)
		return
	Global.projects.append(project)
	project.file.unread_contents = parser.unread_contents
	OpenSave.set_new_project_tab(project, path)
	for note in parser.notes:
		Global.popup_error(note)


## Returns the first image asset of the file, or [code]null[/code] if there was an error.
func read(bytes: PackedByteArray, project_name: String) -> Project:
	if bytes.size() < HEADER_SIZE or bytes.slice(0, MAGIC.length()) != MAGIC.to_ascii_buffer():
		return _fail(tr("This is not an EDGE3 project file."))
	var version := bytes[MAGIC.length()]
	if not version in PROTOCOL_VERSIONS:
		return _fail(tr("This version of the EDGE3 file format is not supported."))
	var file_chunk := Chunk.new(0, bytes, HEADER_SIZE, bytes.size())
	var root := file_chunk.find(ChunkTypes.PROJECT)
	var header := root.find(ChunkTypes.PROJECT_HEADER)
	if version == 1:
		# After the size of the image, it is the same as in version 2.
		header = root.find(ChunkTypes.PROJECT_HEADER_V1)
		header.start = mini(header.start + 8, header.end)
	if header.get_size() < 5:
		return _fail(tr("The file is damaged."))
	_is_indexed = header.get_u8(0) == 0
	_transparent_index = header.get_u8(3)
	_per_frame_palette = header.get_u8(4) == 1 and _is_indexed

	var time_settings := root.find(ChunkTypes.DURATION_SETTINGS).find(
		ChunkTypes.DURATION_SETTINGS_HEADER
	)
	var time_unit := clampi(time_settings.get_u8(0, 4), 0, TIME_UNITS.size() - 1)
	_fps = TIME_UNITS[time_unit] / float(clampi(time_settings.get_s32(1, 1), 1, 60000))

	var asset_chunks: Array[Chunk] = [root]
	if version == 2:
		asset_chunks = _find_image_assets(root.find(ChunkTypes.ASSETS))
	if asset_chunks.is_empty():
		return _fail(tr("The file does not contain any images."))
	# Check all of them before creating anything, since projects add tabs and nodes.
	for chunk in asset_chunks:
		var size := _get_asset_size(chunk)
		if mini(size.x, size.y) < 1 or maxi(size.x, size.y) > MAX_IMAGE_SIZE:
			return _fail(tr("The file is damaged."))
	var images: Array[Dictionary] = []
	for chunk in asset_chunks:
		images.append(_read_images(chunk))
		if not error.is_empty():
			return null

	for i in asset_chunks.size():
		var size := _get_asset_size(asset_chunks[i])
		var project := Project.new([], project_name, size, i == 0)
		_projects.append(project)
		project.clear_attribution_data()
		project.fps = _fps
		if i == 0:
			project.file.pixel_aspect_ratio = Vector2i(header.get_u8(6, 1), header.get_u8(7, 1))
			_read_palettes(root.find(ChunkTypes.PALETTES), project)
		else:
			_projects[0].file.add_asset(project)
		project.project_current_palette_name = _first_palette_name
		_read_image_asset(asset_chunks[i], project, images[i])
	_read_sprite(root.find(ChunkTypes.SPRITE))
	return _projects[0]


## Returns the palettes of a palette file (.edg3pal), or an empty array if it is damaged.
func read_palette_file(bytes: PackedByteArray) -> Array[Palette]:
	var result: Array[Palette] = []
	var magic := PALETTES_MAGIC.to_ascii_buffer()
	if bytes.slice(0, magic.size()) != magic:
		return result
	var file_chunk := Chunk.new(0, bytes, magic.size(), bytes.size())
	for chunk in file_chunk.find(ChunkTypes.PALETTES).find_all(ChunkTypes.PALETTE):
		var palette := _read_palette(chunk)
		if not is_instance_valid(palette):
			continue
		if palette.name.is_empty():
			palette.name = tr("Palette") + " %s" % (result.size() + 1)
		result.append(palette)
	return result


func _fail(message: String) -> Project:
	error = message
	return null


func _add_note(text: String) -> void:
	if not text in notes:
		notes.append(text)


## Returns all images, including the ones that are inside of groups.
func _find_image_assets(parent: Chunk, depth := 0) -> Array[Chunk]:
	var found: Array[Chunk] = []
	for chunk in parent.get_children():
		if chunk.type == ChunkTypes.IMAGE_ASSET:
			found.append(chunk)
		elif chunk.type == ChunkTypes.GROUP_ASSET and depth < MAX_CHUNK_DEPTH:
			if unread_contents.is_empty():
				unread_contents.append("Folders of image assets")
			found.append_array(_find_image_assets(chunk, depth + 1))
	return found


func _get_asset_size(chunk: Chunk) -> Vector2i:
	var header := chunk.find(ChunkTypes.IMAGE_ASSET_HEADER)
	if chunk.type == ChunkTypes.PROJECT:
		header = chunk.find(ChunkTypes.PROJECT_HEADER_V1)
	return Vector2i(header.get_s32(0), header.get_s32(4))


func _get_duration(parent: Chunk, type := ChunkTypes.DURATION) -> float:
	var duration := parent.find(type).find(ChunkTypes.DURATION_HEADER).get_float(0, 1.0)
	return clampf(duration, 0.0, 1000.0) if is_finite(duration) else 1.0


func _get_blend_mode(value: int) -> BaseLayer.BlendModes:
	return BLEND_MODES[value] if value < BLEND_MODES.size() else BaseLayer.BlendModes.NORMAL


func _get_play_order(value: int) -> Motion.PlayOrder:
	return PLAY_ORDERS[value] if value < PLAY_ORDERS.size() else Motion.PlayOrder.FORWARD


func _read_palettes(parent: Chunk, project: Project) -> void:
	for chunk in parent.find_all(ChunkTypes.PALETTE):
		var palette := _read_palette(chunk)
		if not is_instance_valid(palette):
			continue
		if palette.name.is_empty():
			palette.name = tr("Palette") + " %s" % (_palettes.size() + 1)
		palette.name = Palettes.get_valid_name(palette.name, project)
		palette.is_project_palette = true
		if _is_indexed:
			palette.transparent_index = _transparent_index
		_palettes[chunk.find(ChunkTypes.PALETTE_HEADER).get_u32(0)] = palette
		project.palettes[palette.name] = palette
		if _first_palette_name.is_empty():
			_first_palette_name = palette.name


## Returns [code]null[/code] if the palette has no colors.
func _read_palette(chunk: Chunk) -> Palette:
	var colors := PackedColorArray()
	for color_chunk in chunk.find_all(ChunkTypes.COLOR):
		colors.append(_read_color(color_chunk.find(ChunkTypes.COLOR_HEADER)))
	if colors.is_empty():
		return null
	var palette_name := chunk.find(ChunkTypes.PALETTE_NAME).get_string()
	return Palettes.fill_imported_palette_with_colors(palette_name, colors, "", 16)


func _read_color(header: Chunk) -> Color:
	if header.get_u8(0) == 0:
		return Color.from_rgba8(
			header.get_u8(1), header.get_u8(2), header.get_u8(3), header.get_u8(4)
		)
	var hue := header.get_u16(1) / 360.0
	var saturation := header.get_u8(3) / 255.0
	var value := header.get_u8(4) / 255.0
	var alpha := header.get_u8(5) / 255.0
	if header.get_u8(0) == 2:  # HSL
		var lightness := value
		value = lightness + saturation * minf(lightness, 1.0 - lightness)
		saturation = 0.0 if is_zero_approx(value) else 2.0 * (1.0 - lightness / value)
	var color := Color.from_hsv(hue, saturation, value, alpha)
	return Color.from_rgba8(color.r8, color.g8, color.b8, color.a8)


## Returns the images of the cels, by the id of the cel.
func _read_images(asset_chunk: Chunk) -> Dictionary[int, Image]:
	var images: Dictionary[int, Image] = {}
	for chunk in asset_chunk.find(ChunkTypes.CELS).find_all(ChunkTypes.CEL):
		var image := _read_tiled_image(chunk.find(ChunkTypes.TILED_IMAGE))
		if not is_instance_valid(image):
			_fail(tr("The file is damaged."))
			break
		images[chunk.find(ChunkTypes.CEL_HEADER).get_u32(0)] = image
	return images


## Returns an RGBA8 image, or an R8 one like [member ImageExtended.indices_image] in indexed mode.
func _read_tiled_image(chunk: Chunk) -> Image:
	var header := chunk.find(ChunkTypes.TILED_IMAGE_HEADER)
	var tiles := chunk.find(ChunkTypes.TILED_IMAGE_TILES)
	var size := Vector2i(header.get_s32(0), header.get_s32(4))
	var pixel_size := 1 if _is_indexed else 4
	if (
		mini(size.x, size.y) < 1
		or maxi(size.x, size.y) > MAX_IMAGE_SIZE
		or header.get_u8(8) != (1 if _is_indexed else 2)
		or header.get_u16(9) != TILE_SIZE
	):
		return null
	var columns := ceili(size.x / float(TILE_SIZE))
	var tile_count := columns * ceili(size.y / float(TILE_SIZE))
	var image_format := Image.FORMAT_R8 if _is_indexed else Image.FORMAT_RGBA8
	var image := Image.create_empty(size.x, size.y, false, image_format)
	var image_rect := Rect2i(Vector2i.ZERO, size)
	var allocated: Array[Rect2i] = []
	var allocated_size := 0
	var fill_offset := ceili(tile_count / 8.0)
	for i in tile_count:
		@warning_ignore("integer_division")
		var tile_pos := Vector2i(i % columns, i / columns) * TILE_SIZE
		var rect := Rect2i(tile_pos, Vector2i(TILE_SIZE, TILE_SIZE)).intersection(image_rect)
		if tiles.get_u8(i >> 3) & (1 << (i & 7)):
			allocated.append(rect)
			allocated_size += rect.get_area() * pixel_size
			continue
		if fill_offset + pixel_size > tiles.get_size():
			return null
		if _is_indexed:
			var stored := _get_stored_index(tiles.get_u8(fill_offset))
			image.fill_rect(rect, Color.from_rgba8(stored, 0, 0))
		else:
			# The channels are swapped below, together with the ones of the other tiles.
			var fill := Color.from_rgba8(
				tiles.get_u8(fill_offset),
				tiles.get_u8(fill_offset + 1),
				tiles.get_u8(fill_offset + 2),
				tiles.get_u8(fill_offset + 3)
			)
			image.fill_rect(rect, fill)
		fill_offset += pixel_size
	if not allocated.is_empty():
		var data := tiles.get_bytes(fill_offset).decompress(
			allocated_size, FileAccess.COMPRESSION_DEFLATE
		)
		if data.size() != allocated_size:
			return null
		if _is_indexed:
			for i in data.size():
				data[i] = _get_stored_index(data[i])
		var pos := 0
		for rect in allocated:
			var tile_end := pos + rect.get_area() * pixel_size
			var tile := Image.create_from_data(
				rect.size.x, rect.size.y, false, image_format, data.slice(pos, tile_end)
			)
			image.blit_rect(tile, Rect2i(Vector2i.ZERO, rect.size), rect.position)
			pos = tile_end
	return image if _is_indexed else swap_red_and_blue(image)


## Returns what [member ImageExtended.indices_image] contains for a palette index.
func _get_stored_index(index: int) -> int:
	if index == _transparent_index:
		return 0
	if index == 255:
		_add_note(tr("The color with the index 255 is not supported, and was replaced by 254."))
		return 255
	return index + 1


## Converts between BGRA and RGBA. TGA files contain BGRA data, so by pretending that the image
## is one of them, the engine does all of the work, which is a lot faster than using a loop.
static func swap_red_and_blue(image: Image) -> Image:
	var header := PackedByteArray()
	header.resize(18)
	header[2] = 2  # Uncompressed colors
	header.encode_u16(12, image.get_width())
	header.encode_u16(14, image.get_height())
	header[16] = 32  # Bits per pixel
	header[17] = 0x28  # Starts at the top, and has 8 bits of alpha
	var result := Image.new()
	result.load_tga_from_buffer(header + image.get_data())
	result.convert(Image.FORMAT_RGBA8)
	return result


func _read_image_asset(chunk: Chunk, project: Project, images: Dictionary) -> void:
	var asset_header := chunk.find(ChunkTypes.ASSET_HEADER)
	var asset_name := chunk.find(ChunkTypes.ASSET_NAME).get_string()
	if not asset_name.is_empty():
		project.asset_name = asset_name
	project.label_color = asset_header.get_color(4)
	project.export_profile.file_name = project.asset_name
	if _is_indexed:
		project.color_mode = Project.INDEXED_MODE
	var layer_ids: Array[int] = []
	_read_layers(chunk.find(ChunkTypes.LAYERS), project, null, layer_ids)
	if project.layers.is_empty():
		project.layers.append(PixelLayer.new(project))
		layer_ids.append(0)
	for i in project.layers.size():
		project.layers[i].index = i

	for motion_chunk in chunk.find(ChunkTypes.MOTIONS).find_all(ChunkTypes.MOTION):
		_read_motion(motion_chunk, project, images, layer_ids, asset_header.get_u32(0))
	if project.frames.is_empty():
		project.frames.append(project.new_empty_frame())
	project.per_frame_palette = _per_frame_palette
	project.apply_frame_palettes()
	project.order_layers()


## Adds the layers of [param parent_chunk], where they are sorted from top to bottom,
## to [param project], where they are sorted from bottom to top, and groups follow their children.
func _read_layers(
	parent_chunk: Chunk, project: Project, parent: GroupLayer, ids: Array[int], depth := 0
) -> void:
	var chunks := parent_chunk.get_children()
	chunks.reverse()
	for chunk in chunks:
		var layer: BaseLayer
		var layer_name := chunk.find(ChunkTypes.LAYER_NAME).get_string()
		if chunk.type == ChunkTypes.GROUP_LAYER and depth < MAX_CHUNK_DEPTH:
			layer = GroupLayer.new(project, layer_name)
			layer.expanded = chunk.find(ChunkTypes.GROUP_LAYER_HEADER).get_u8(0, 1) & 1 == 1
			_read_layers(chunk, project, layer, ids, depth + 1)
		elif chunk.type == ChunkTypes.IMAGE_LAYER:
			layer = PixelLayer.new(project, layer_name)
			var flags := chunk.find(ChunkTypes.IMAGE_LAYER_HEADER).get_u8(0)
			layer.new_cels_linked = flags & 1 == 1
		else:
			continue
		var header := chunk.find(ChunkTypes.LAYER_HEADER)
		layer.parent = parent
		layer.visible = header.get_u8(4, 1) & 1 == 1
		layer.locked = header.get_u8(4) & 2 == 2
		layer.blend_mode = _get_blend_mode(header.get_u8(5))
		layer.opacity = mini(header.get_u8(6, 100), 100) / 100.0
		layer.ui_color = header.get_color(7)
		match header.get_u8(11):
			1:
				layer.clipping_mask = true
			2:
				layer.mask_mode = BaseLayer.MaskModes.SHOW
			3:
				layer.mask_mode = BaseLayer.MaskModes.HIDE
		project.layers.append(layer)
		ids.append(header.get_u32(0))


func _read_motion(
	chunk: Chunk, project: Project, images: Dictionary, layer_ids: Array[int], asset_id: int
) -> void:
	var header := chunk.find(ChunkTypes.MOTION_HEADER)
	var motion := Motion.new(chunk.find(ChunkTypes.MOTION_NAME).get_string())
	motion.play_order = _get_play_order(header.get_u8(4))
	motion.duration_scale = maxf(_get_duration(chunk, ChunkTypes.MOTION_DURATION), 0.01)
	var first_frame := project.frames.size()
	# The first cel that uses an image, so that the other ones can be linked to it.
	var used_images: Dictionary[int, Dictionary] = {}
	for frame_chunk in chunk.find(ChunkTypes.FRAMES).find_all(ChunkTypes.FRAME):
		var frame_header := frame_chunk.find(ChunkTypes.FRAME_HEADER)
		var frame := Frame.new([], _get_duration(frame_chunk))
		frame.motion = motion
		if _per_frame_palette:
			frame.palette = _palettes.get(frame_header.get_u32(4))
		frame.is_included = frame_header.get_u8(8, 1) & 1 == 1
		_read_cels(frame_chunk, frame, project, images, layer_ids, used_images)
		project.frames.append(frame)
		_frames[Vector3i(asset_id, header.get_u32(0), frame_header.get_u32(0))] = frame
	for tag in _read_tags(chunk, project.frames.size() - first_frame):
		var animation_tag := AnimationTag.new(
			tag.name, tag.color, first_frame + tag.from + 1, first_frame + tag.to + 1
		)
		animation_tag.play_order = tag.play_order
		animation_tag.repeat = tag.repeat
		project.animation_tags.append(animation_tag)


func _read_cels(
	frame_chunk: Chunk,
	frame: Frame,
	project: Project,
	images: Dictionary,
	layer_ids: Array[int],
	used_images: Dictionary[int, Dictionary]
) -> void:
	var refs := frame_chunk.find(ChunkTypes.FRAME_CEL_REFS)
	var image_ids: Dictionary[int, int] = {}
	for offset in range(0, refs.get_size() - 7, 8):
		image_ids[refs.get_u32(offset)] = refs.get_u32(offset + 4)
	var properties: Dictionary[int, Chunk] = {}
	for property_chunk in frame_chunk.find_all(ChunkTypes.FRAME_LAYER_PROPERTY):
		var property := property_chunk.find(ChunkTypes.FRAME_LAYER_PROPERTY_HEADER)
		properties[property.get_u32(0)] = property
	for i in project.layers.size():
		var layer := project.layers[i]
		var cel := layer.new_empty_cel()
		var image_id: int = image_ids.get(layer_ids[i], 0)
		if cel is PixelCel and image_id in images:
			if image_id in used_images and used_images[image_id].layer == layer:
				var first: PixelCel = used_images[image_id].cel
				if first.link_set == null:
					layer.link_cel(first, {})
				layer.link_cel(cel, first.link_set)
				cel.set_content(first.get_content(), first.image_texture)
			else:
				_set_image(cel, images[image_id])
				used_images[image_id] = {"layer": layer, "cel": cel}
		if layer_ids[i] in properties:
			var property := properties[layer_ids[i]]
			cel.z_index = property.get_s16(4)
			cel.opacity = mini(property.get_u8(6, 100), 100) / 100.0
			cel.offset = Vector2i(property.get_s32(7), property.get_s32(11))
			cel.ui_color = CEL_MARK_COLORS[mini(property.get_u8(15), CEL_MARK_COLORS.size() - 1)]
		frame.cels.append(cel)


func _set_image(cel: PixelCel, source: Image) -> void:
	var image := cel.get_image()
	if _is_indexed:
		image.crop(source.get_width(), source.get_height())
		image.indices_image.copy_from(source)
		image.refresh_colors()
	else:
		image.copy_from(source)
	cel.image_texture.set_image(image)


## The tags of the image assets and of the sprite clips are saved in the same way.
func _read_tags(parent: Chunk, frame_count: int) -> Array[SpriteTag]:
	var tags: Array[SpriteTag] = []
	for chunk in parent.find(ChunkTypes.FRAME_TAGS).find_all(ChunkTypes.FRAME_TAG):
		var header := chunk.find(ChunkTypes.FRAME_TAG_HEADER)
		var tag := SpriteTag.new()
		tag.name = chunk.find(ChunkTypes.FRAME_TAG_NAME).get_string()
		tag.from = header.get_s32(4)
		tag.to = header.get_s32(8)
		tag.play_order = _get_play_order(header.get_u8(12))
		tag.repeat = header.get_u16(13, 1)
		tag.color = header.get_color(15)
		if tag.from >= 0 and tag.from <= tag.to and tag.to < frame_count:
			tags.append(tag)
	return tags


func _read_sprite(sprite_chunk: Chunk) -> void:
	var clips: Array[SpriteClip] = []
	for chunk in sprite_chunk.find_all(ChunkTypes.SPRITE_CLIP):
		var header := chunk.find(ChunkTypes.SPRITE_CLIP_HEADER)
		var clip := SpriteClip.new(chunk.find(ChunkTypes.SPRITE_CLIP_NAME).get_string())
		clip.play_order = _get_play_order(header.get_u8(4))
		clip.size = Vector2i(header.get_s32(5, 128), header.get_s32(9, 128)).clampi(
			1, MAX_IMAGE_SIZE
		)
		clip.pivot = mini(header.get_u8(13, 1), SpriteClip.Pivot.size() - 1) as SpriteClip.Pivot
		clip.duration_scale = maxf(_get_duration(chunk, ChunkTypes.SPRITE_CLIP_DURATION), 0.01)
		_read_sprite_layers(chunk.find(ChunkTypes.SPRITE_LAYERS), clip, 0)
		if clip.layers.all(func(layer: SpriteLayer): return layer.is_group):
			clip.layers.append(clip.create_layer(tr("Parts %s") % 1))
		for frame_chunk in chunk.find(ChunkTypes.SPRITE_FRAMES).find_all(ChunkTypes.SPRITE_FRAME):
			var frame := SpriteClipFrame.new()
			frame.duration = _get_duration(frame_chunk)
			frame.is_included = (
				frame_chunk.find(ChunkTypes.SPRITE_FRAME_HEADER).get_u8(4, 1) & 1 == 1
			)
			for part_chunk in frame_chunk.find_all(ChunkTypes.SPRITE_PART):
				_read_part(part_chunk.find(ChunkTypes.SPRITE_PART_HEADER), clip, frame)
			clip.frames.append(frame)
		clip.tags = _read_tags(chunk, clip.frames.size())
		for i in clip.layers.size():
			if not clip.layers[i].is_group:
				clip.select_cell(0, i)
				break
		clips.append(clip)
	if not clips.is_empty():
		_projects[0].file.sprites.set_clips(clips)


func _read_sprite_layers(parent_chunk: Chunk, clip: SpriteClip, parent_id: int, depth := 0) -> void:
	for chunk in parent_chunk.get_children():
		var is_group := chunk.type == ChunkTypes.SPRITE_GROUP_LAYER
		if not is_group and chunk.type != ChunkTypes.SPRITE_PART_LAYER:
			continue
		var header := chunk.find(ChunkTypes.SPRITE_LAYER_HEADER)
		var layer := SpriteLayer.new()
		layer.id = header.get_u32(0)
		layer.name = chunk.find(ChunkTypes.SPRITE_LAYER_NAME).get_string()
		layer.visible = header.get_u8(4, 1) & 1 == 1
		layer.label_color = header.get_color(5)
		layer.parent_id = parent_id
		layer.is_group = is_group
		clip.layers.append(layer)
		if is_group:
			layer.expanded = chunk.find(ChunkTypes.SPRITE_GROUP_LAYER_HEADER).get_u8(0, 1) & 1 == 1
			if depth < MAX_CHUNK_DEPTH:
				_read_sprite_layers(chunk, clip, layer.id, depth + 1)
		else:
			var flags := chunk.find(ChunkTypes.SPRITE_PART_LAYER_HEADER).get_u8(0)
			layer.inherits_parts = flags & 1 == 1


func _read_part(header: Chunk, clip: SpriteClip, frame: SpriteClipFrame) -> void:
	var source: Frame = _frames.get(
		Vector3i(header.get_u32(4), header.get_u32(8), header.get_u32(12))
	)
	if source == null or clip.find_layer(header.get_u32(0)) == null:
		_add_note(tr("Some sprite parts refer to images that do not exist, and were left out."))
		return
	var part := SpritePart.new()
	part.frame = source
	for project in _projects:
		if source in project.frames:
			part.asset = project
	var top_left := Vector2i(header.get_s32(16), header.get_s32(20))
	part.rect = Rect2i(top_left, Vector2i(header.get_s32(24), header.get_s32(28)) - top_left)
	part.rect.size = part.rect.size.clampi(1, MAX_IMAGE_SIZE)
	part.offset = Vector2i(header.get_s32(32), header.get_s32(36))
	part.flip_h = header.get_u8(40) & 1 == 1
	part.flip_v = header.get_u8(40) & 2 == 2
	part.rotation = ROTATIONS[header.get_u8(41) % ROTATIONS.size()]
	part.blend_mode = _get_blend_mode(header.get_u8(42))
	part.opacity = mini(header.get_u8(43, 100), 100) / 100.0
	frame.parts[header.get_u32(0)] = part
