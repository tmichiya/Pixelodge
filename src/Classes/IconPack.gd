class_name IconPack
extends RefCounted
## A set of images that replace the icons of the application.
##
## It is a folder, or a zip file, with a file named [constant INFO_FILE], and images that have
## the same paths as the original ones in [constant ICONS_DIRECTORY].
## Icons that are not in the pack are not changed.

const ICONS_DIRECTORY := "res://assets/graphics/"
const INFO_FILE := "icon_pack.json"
const INSTALLED_PATH := "user://icon_pack.zip"
const CONFIG_SECTION := "icon_pack"
const MAX_ICON_SIZE := 512

## The icon pack that is in use, or [code]null[/code].
static var current: IconPack
## The original images of the icons that have been replaced, by their path.
static var _original_images: Dictionary[String, Image] = {}
## The icons that have been replaced. They must not be loaded again as long as they are in use.
static var _replaced_icons: Dictionary[String, Texture2D] = {}
## The original contents of the replaced icons that are vector images.
static var _svg_sources: Dictionary[Texture2D, String] = {}

var name := ""
var version := ""
var author := ""
var note := ""
## If [code]true[/code], the icons are not drawn with the color of the theme.
var is_colored := false
var images: Dictionary[String, Image] = {}


## Uses the folder that was chosen for editing icons, or the installed icon pack.
static func load_active() -> void:
	var folder: String = Global.config_cache.get_value(CONFIG_SECTION, "folder", "")
	if not folder.is_empty():
		current = from_folder(folder)
	if current == null and FileAccess.file_exists(INSTALLED_PATH):
		current = from_file(INSTALLED_PATH)
	_apply()


## Uses the icon pack at [param path] from now on, which is either a file or a folder.
## Returns [code]false[/code] if it is not an icon pack.
static func use(path: String) -> bool:
	var is_folder := DirAccess.dir_exists_absolute(path)
	var pack := from_folder(path) if is_folder else from_file(path)
	if pack == null:
		return false
	if not is_folder:
		if DirAccess.copy_absolute(path, ProjectSettings.globalize_path(INSTALLED_PATH)) != OK:
			return false
	Global.config_cache.set_value(CONFIG_SECTION, "folder", path if is_folder else "")
	Global.config_cache.save(Global.CONFIG_PATH)
	current = pack
	_apply()
	Themes.update_icon_color()
	return true


## Uses the original icons again. The installed icon pack gets deleted.
static func reset() -> void:
	if FileAccess.file_exists(INSTALLED_PATH):
		DirAccess.remove_absolute(INSTALLED_PATH)
	Global.config_cache.set_value(CONFIG_SECTION, "folder", "")
	Global.config_cache.save(Global.CONFIG_PATH)
	current = null
	_apply()
	Themes.update_icon_color()


static func from_file(path: String) -> IconPack:
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return null
	var files := reader.get_files()
	var pack := _create(
		func(file: String): return reader.read_file(file) if file in files else PackedByteArray()
	)
	reader.close()
	return pack


static func from_folder(path: String) -> IconPack:
	return _create(
		func(file: String):
			var file_path := path.path_join(file)
			if not FileAccess.file_exists(file_path):
				return PackedByteArray()
			return FileAccess.get_file_as_bytes(file_path)
	)


## Creates an icon pack for editing in [param path], that contains all of the original icons.
## Files that already exist are not changed.
static func create_folder(path: String) -> Error:
	for icon_path in get_icon_paths():
		var file_path := path.path_join(icon_path)
		if FileAccess.file_exists(file_path):
			continue
		var image := get_original_image(icon_path)
		if image == null:
			continue
		var error := DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
		if error == OK:
			error = image.save_png(file_path)
		if error != OK:
			return error
	var info_path := path.path_join(INFO_FILE)
	if FileAccess.file_exists(info_path):
		return OK
	var file := FileAccess.open(info_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var info := {
		"name": path.get_file(), "version": "1.0", "author": "", "note": "", "is_colored": false
	}
	file.store_string(JSON.stringify(info, "\t", false))
	return file.get_error()


## Returns the paths of all icons, in [constant ICONS_DIRECTORY] and with the extension png.
static func get_icon_paths(folder := "") -> PackedStringArray:
	var paths := PackedStringArray()
	for file in ResourceLoader.list_directory(ICONS_DIRECTORY + folder):
		if file.ends_with("/"):
			if file not in ["pixelodge/", "splash_screen/"]:
				paths.append_array(get_icon_paths(folder + file))
		elif file.get_extension() in ["png", "svg"] and file != "splash.png":
			paths.append((folder + file).get_basename() + ".png")
	return paths


## Returns [code]null[/code] if the file is not used as a texture.
static func get_original_image(icon_path: String) -> Image:
	if icon_path in _original_images:
		return _original_images[icon_path]
	var texture := _load_icon(icon_path)
	if texture == null:
		return null
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Saves the icons that are different from the original ones as a file.
func save(path: String) -> Error:
	var packer := ZIPPacker.new()
	var error := packer.open(path)
	if error != OK:
		return error
	var info := {
		"name": name, "version": version, "author": author, "note": note, "is_colored": is_colored
	}
	packer.start_file(INFO_FILE)
	packer.write_file(JSON.stringify(info, "\t", false).to_utf8_buffer())
	packer.close_file()
	for icon_path in images:
		packer.start_file(icon_path)
		packer.write_file(images[icon_path].save_png_to_buffer())
		packer.close_file()
	return packer.close()


## [param read_file] returns the contents of a file, which are empty if it does not exist.
static func _create(read_file: Callable) -> IconPack:
	var info_bytes: PackedByteArray = read_file.call(INFO_FILE)
	var info: Variant = null
	if not info_bytes.is_empty():
		info = JSON.parse_string(info_bytes.get_string_from_utf8())
	if typeof(info) != TYPE_DICTIONARY:
		return null
	var pack := IconPack.new()
	pack.name = str(info.get("name", ""))
	pack.version = str(info.get("version", ""))
	pack.author = str(info.get("author", ""))
	pack.note = str(info.get("note", ""))
	pack.is_colored = info.get("is_colored", false) == true
	for icon_path in get_icon_paths():
		var bytes: PackedByteArray = read_file.call(icon_path)
		if bytes.is_empty():
			continue
		var image := Image.new()
		if image.load_png_from_buffer(bytes) != OK or image.is_empty():
			continue
		if maxi(image.get_width(), image.get_height()) > MAX_ICON_SIZE:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var original := get_original_image(icon_path)
		if original == null:
			continue
		if image.get_size() != original.get_size() or image.get_data() != original.get_data():
			pack.images[icon_path] = image
	return pack


static func _load_icon(icon_path: String) -> Texture2D:
	var path := ICONS_DIRECTORY + icon_path
	if not ResourceLoader.exists(path):
		path = path.get_basename() + ".svg"
	return load(path) as Texture2D


## Changes the contents of the textures, so everything that uses them does not need to know.
static func _apply() -> void:
	var new_images: Dictionary[String, Image] = {}
	if current:
		new_images = current.images
	for icon_path: String in _replaced_icons.keys():
		if not icon_path in new_images:
			_replace_texture(_replaced_icons[icon_path], _original_images[icon_path])
			_replaced_icons.erase(icon_path)
			_original_images.erase(icon_path)
	for icon_path: String in new_images:
		if not icon_path in _replaced_icons:
			_original_images[icon_path] = get_original_image(icon_path)
			_replaced_icons[icon_path] = _load_icon(icon_path)
		_replace_texture(_replaced_icons[icon_path], new_images[icon_path])


static func _replace_texture(texture: Texture2D, image: Image) -> void:
	if texture is DPITexture:
		# These get drawn again for every scale, so their source has to change.
		var original := _get_svg_source(texture)
		var is_original := image == _original_images[_replaced_icons.find_key(texture)]
		texture.set_source(original if is_original else _image_to_svg(image, texture.get_size()))
		return
	RenderingServer.texture_replace(texture.get_rid(), RenderingServer.texture_2d_create(image))


static func _get_svg_source(texture: DPITexture) -> String:
	if not texture in _svg_sources:
		_svg_sources[texture] = texture.get_source()
	return _svg_sources[texture]


## Draws every horizontal run of pixels that have the same color as a rectangle.
static func _image_to_svg(image: Image, size: Vector2) -> String:
	var rects := PackedStringArray()
	for y in image.get_height():
		var start := 0
		for x in range(1, image.get_width() + 1):
			var color := image.get_pixel(start, y)
			if x < image.get_width() and image.get_pixel(x, y) == color:
				continue
			if color.a > 0:
				rects.append(
					(
						'<rect x="%s" y="%s" width="%s" height="1" fill="#%s" fill-opacity="%s"/>'
						% [start, y, x - start, color.to_html(false), color.a]
					)
				)
			start = x
	return (
		'<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>'
		% [size.x, size.y, image.get_width(), image.get_height(), "".join(rects)]
	)
