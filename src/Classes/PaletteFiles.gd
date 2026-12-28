class_name PaletteFiles
extends RefCounted
## Reads and writes the files that contain palettes.

## Used in GPL files to tell that the color slot is empty.
const EMPTY_SLOT_TAG := "PixeloramaEmptySlot"
## The width of the palettes of file types that always have up to 256 colors.
const INDEXED_PALETTE_WIDTH := 16
const ACT_COLOR_COUNT := 256
const ACT_COLORS_SIZE := ACT_COLOR_COUNT * 3
## The colors are followed by how many there are, and by the index of the transparent one.
const ACT_FULL_SIZE := ACT_COLORS_SIZE + 4
## These contain nothing but palettes.
const PALETTE_EXTENSIONS: PackedStringArray = ["edg3pal", "gpl", "act", "pal", "json"]
## Only the palette is read from these.
const PROJECT_EXTENSIONS: PackedStringArray = ["ase", "aseprite"]
const DEFAULT_EXTENSION := "edg3pal"
const EXTENSIONS_WITHOUT_ALPHA: PackedStringArray = ["gpl", "act", "pal"]
const EXTENSIONS_WITH_MAX_COLORS: PackedStringArray = ["edg3pal", "act"]
const MAX_COLORS := 256
const EXPORT_FILTERS: PackedStringArray = [
	"*.edg3pal ; EDGE3 palette",
	"*.gpl ; GIMP palette",
	"*.act ; Adobe Color Table",
	"*.pal ; JASC Palette",
	"*.json ; Pixelorama palette",
	"*.png ; PNG Image",
	"*.jpg,*.jpeg ; JPEG Image",
	"*.webp ; WebP Image",
]


static func get_import_filters() -> PackedStringArray:
	var patterns := PackedStringArray()
	for extension in PALETTE_EXTENSIONS + PROJECT_EXTENSIONS + PackedStringArray(["png"]):
		patterns.append("*." + extension)
	var filters := PackedStringArray([",".join(patterns) + " ; All palette files"])
	filters.append_array(EXPORT_FILTERS.slice(0, PALETTE_EXTENSIONS.size()))
	filters.append("*.ase,*.aseprite ; Aseprite Project")
	filters.append("*.png ; PNG Image")
	return _translate_filters(filters)


static func get_export_filters() -> PackedStringArray:
	return _translate_filters(EXPORT_FILTERS)


## Native dialogs do not translate the names of the types.
static func _translate_filters(filters: PackedStringArray) -> PackedStringArray:
	var translated := PackedStringArray()
	for filter in filters:
		var parts := filter.split(" ; ")
		translated.append("%s ; %s" % [parts[0], Global.tr(parts[1])])
	return translated


## Returns [param path] with an extension that can be exported. The file dialogs add the extension
## of the selected type even if there already is one of another type, which is the one that is kept.
static func fix_export_path(path: String) -> String:
	if not _can_export(path):
		return "%s.%s" % [path, DEFAULT_EXTENSION]
	var typed_path := path.get_basename()
	return typed_path if _can_export(typed_path) else path


static func _can_export(path: String) -> bool:
	var pattern := "*." + path.get_extension().to_lower()
	return Array(EXPORT_FILTERS).any(
		func(filter: String): return pattern in filter.get_slice(" ;", 0).split(",")
	)


## Returns the palettes of a file, or an empty array if it is damaged or has no colors.
static func load_file(path: String) -> Array[Palette]:
	var result: Array[Palette] = []
	if not FileAccess.file_exists(path):
		return result
	var palette_name := path.get_file().get_basename()
	var extension := path.get_extension().to_lower()
	var palette: Palette = null
	if extension in Global.SUPPORTED_IMAGE_TYPES:
		var image := Image.new()
		if image.load(path) == OK:
			palette = _read_image(image, palette_name)
	match extension:
		"edg3pal":
			result = Edge3Parser.new().read_palette_file(FileAccess.get_file_as_bytes(path))
		"act":
			palette = _read_act(FileAccess.get_file_as_bytes(path), palette_name)
		"gpl":
			palette = _read_gpl(FileAccess.get_file_as_string(path), palette_name)
		"pal":
			palette = _read_pal(FileAccess.get_file_as_string(path), palette_name)
		"json":
			palette = _read_json(FileAccess.get_file_as_string(path), palette_name)
		"ase", "aseprite":
			palette = AsepriteParser.read_palette(path)
	if is_instance_valid(palette):
		result.append(palette)
	return result


## Saves [param palette] in the format that belongs to the extension of [param path].
static func save_file(palette: Palette, path: String) -> Error:
	match path.get_extension().to_lower():
		"png":
			return palette.convert_to_image().save_png(path)
		"jpg", "jpeg":
			return palette.convert_to_image().save_jpg(path)
		"webp":
			return palette.convert_to_image().save_webp(path)
		"json":
			var copy := palette.duplicate()  # The ones of a project are not saved.
			return copy.save_to_file(path)
		"pal":
			return _store(path, _write_pal(palette).to_utf8_buffer())
		"gpl":
			return _store(path, _write_gpl(palette).to_utf8_buffer())
		"act":
			return _store(path, _write_act(palette))
		"edg3pal":
			return _store(path, Edge3Writer.new().write_palette_file(palette))
	return ERR_FILE_UNRECOGNIZED


## Returns what would be lost by saving [param palette] with the given extension.
static func get_losses(palette: Palette, extension: String) -> PackedStringArray:
	var losses := PackedStringArray()
	extension = extension.to_lower()
	var colors := palette.colors.values()
	if extension in EXTENSIONS_WITHOUT_ALPHA:
		if colors.any(func(color: Palette.PaletteColor): return color.color.a8 < 255):
			losses.append("This format can't store transparency. All colors will be opaque.")
	if extension in EXTENSIONS_WITH_MAX_COLORS:
		if palette.colors.keys().any(func(index: int): return index >= MAX_COLORS):
			losses.append("This format can only store the first 256 colors.")
	return losses


static func _store(path: String, bytes: PackedByteArray) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not is_instance_valid(file):
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	return file.get_error()


## Reads the first three numbers of a line. Returns an empty array if it does not have them.
static func _read_color_line(line: String) -> PackedColorArray:
	var parts := line.replace("\t", " ").split(" ", false, 3)
	if parts.size() < 3:
		return []
	var channels := PackedInt32Array()
	for i in 3:
		var text := parts[i].strip_edges()
		if not text.is_valid_float():
			return []
		channels.append(clampi(roundi(text.to_float()), 0, 255))
	return [Color.from_rgba8(channels[0], channels[1], channels[2])]


## Refer to app/core/gimppalette-load.c of the GNU Image Manipulation Program for the "living spec"
static func _read_gpl(text: String, palette_name: String) -> Palette:
	var lines := text.split("\n")
	if not "GIMP Palette" in lines[0]:
		return null
	var comments := ""
	var columns := 0
	var empty_slots := PackedInt32Array()
	var colors := PackedColorArray()
	for line in lines.slice(1):
		line = line.strip_edges()
		if line.begins_with("#"):
			# Some programs output palette name in a comment for old format
			if line.begins_with("#Palette Name:"):
				palette_name = line.trim_prefix("#Palette Name:").strip_edges()
			comments += line.trim_prefix("#") + "\n"
		elif line.begins_with("Name:"):
			var new_name := line.trim_prefix("Name:").strip_edges()
			if not new_name.is_empty():
				palette_name = new_name
		elif line.begins_with("Columns:"):
			columns = line.trim_prefix("Columns:").strip_edges().to_int()
		else:
			var color := _read_color_line(line)
			if color.is_empty():
				continue
			if line.ends_with(EMPTY_SLOT_TAG):
				empty_slots.append(colors.size())
			colors.append_array(color)
	if colors.is_empty():
		return null
	return Palettes.fill_imported_palette_with_colors(
		palette_name, colors, comments, columns, empty_slots
	)


static func _write_gpl(palette: Palette) -> String:
	var lines := PackedStringArray(["GIMP Palette"])
	lines.append("Name: " + palette.name.replace("\n", " ").replace("\r", ""))
	if palette.width < 255:
		lines.append("Columns: %s" % palette.width)
	lines.append("#Description: " + palette.comment.replace("\n", " ").replace("\r", ""))
	lines.append("#Colors: %s" % palette.colors_max)
	for i in palette.colors_max:
		var color := Color.BLACK
		var comment := EMPTY_SLOT_TAG
		if i in palette.colors:
			color = palette.colors[i].color
			comment = color.to_html(false)
		lines.append("%s\t%s\t%s\t%s" % [color.r8, color.g8, color.b8, comment])
	return "\n".join(lines) + "\n"


static func _read_pal(text: String, palette_name: String) -> Palette:
	var lines := text.split("\n")
	if lines.size() < 4 or not "JASC-PAL" in lines[0] or not "0100" in lines[1]:
		return null
	var colors := PackedColorArray()
	for line in lines.slice(3, 3 + clampi(lines[2].to_int(), 0, lines.size())):
		colors.append_array(_read_color_line(line))
	if colors.is_empty():
		return null
	return Palettes.fill_imported_palette_with_colors(palette_name, colors)


static func _write_pal(palette: Palette) -> String:
	var lines := PackedStringArray(["JASC-PAL", "0100", str(palette.colors.size())])
	var indices := palette.colors.keys()
	indices.sort()
	for i: int in indices:
		var color := palette.colors[i].color
		lines.append("%s %s %s" % [color.r8, color.g8, color.b8])
	return "\n".join(lines) + "\n"


static func _read_act(bytes: PackedByteArray, palette_name: String) -> Palette:
	if bytes.size() != ACT_COLORS_SIZE and bytes.size() != ACT_FULL_SIZE:
		return null
	var color_count := ACT_COLOR_COUNT
	var transparent_index := -1
	if bytes.size() == ACT_FULL_SIZE:
		# The most significant byte comes first.
		color_count = bytes[ACT_COLORS_SIZE] << 8 | bytes[ACT_COLORS_SIZE + 1]
		transparent_index = bytes[ACT_COLORS_SIZE + 2] << 8 | bytes[ACT_COLORS_SIZE + 3]
		if color_count == 0 or color_count > ACT_COLOR_COUNT:
			color_count = ACT_COLOR_COUNT
		if transparent_index >= color_count:
			transparent_index = -1
	var colors := PackedColorArray()
	for i in color_count:
		colors.append(Color.from_rgba8(bytes[i * 3], bytes[i * 3 + 1], bytes[i * 3 + 2]))
	var palette := Palettes.fill_imported_palette_with_colors(
		palette_name, colors, "", INDEXED_PALETTE_WIDTH
	)
	palette.transparent_index = transparent_index
	return palette


static func _write_act(palette: Palette) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(ACT_COLORS_SIZE)  # Everything is black.
	for i in palette.colors:
		if i < ACT_COLOR_COUNT:
			var color := palette.colors[i].color
			bytes[i * 3] = color.r8
			bytes[i * 3 + 1] = color.g8
			bytes[i * 3 + 2] = color.b8
	return bytes


static func _read_json(text: String, palette_name: String) -> Palette:
	var data: Variant = JSON.parse_string(text)
	if data is not Dictionary or data.get("colors") is not Array:
		return null
	var palette := Palette.new(palette_name)
	palette.deserialize_from_dictionary(data)
	return palette


static func _read_image(image: Image, palette_name: String) -> Palette:
	var colors: Dictionary[Color, bool] = {}  # Keeps the order.
	for y in image.get_height():
		for x in image.get_width():
			colors[image.get_pixel(x, y)] = true
	return Palettes.fill_imported_palette_with_colors(palette_name, colors.keys())
