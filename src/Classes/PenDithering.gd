class_name PenDithering
extends RefCounted
## Only lets the drawing tools change some of the pixels, in an ordered 4×4 pattern.

signal changed

const SIZE := 4
## The number of pixels of the pattern that get drawn when there is no dithering.
const MAX_LEVEL := SIZE * SIZE
## The order in which the pixels get filled when the level is raised.
const MATRIX: PackedInt32Array = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

## How many of the 16 pixels of the pattern are drawn. This does not get saved, so that the tools
## always draw normally after the application starts.
var level := MAX_LEVEL:
	set(value):
		level = clampi(value, 1, MAX_LEVEL)
		changed.emit()
## Moves the pattern.
var offset := Vector2i.ZERO:
	set(value):
		offset = Vector2i(posmod(value.x, SIZE), posmod(value.y, SIZE))
		changed.emit()
		Global.config_cache.set_value("tools", "dithering_offset", offset)
## If [code]true[/code], the other pixels are drawn with the color of the other mouse button.
var is_mixing_colors := false:
	set(value):
		is_mixing_colors = value
		changed.emit()
		Global.config_cache.set_value("tools", "dithering_mixes_colors", value)


func load_config() -> void:
	offset = Global.config_cache.get_value("tools", "dithering_offset", offset)
	is_mixing_colors = Global.config_cache.get_value(
		"tools", "dithering_mixes_colors", is_mixing_colors
	)


func is_enabled() -> bool:
	return level < MAX_LEVEL


## Returns [code]true[/code] if the pixel at [param canvas_pos] is a part of the pattern.
func is_drawn(canvas_pos: Vector2i) -> bool:
	if level == MAX_LEVEL:
		return true
	var x := posmod(canvas_pos.x - offset.x, SIZE)
	var y := posmod(canvas_pos.y - offset.y, SIZE)
	return MATRIX[y * SIZE + x] < level


## Brings back the pixels of [param image] that are not a part of the pattern.
## [param before] is the same image from before [param rect] was changed,
## and [param position] is where both of them are located in the canvas.
func restore(image: Image, before: Image, rect: Rect2i, position: Vector2i) -> void:
	if not is_enabled():
		return
	rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not is_drawn(Vector2i(x, y) + position):
				image.set_pixel(x, y, before.get_pixel(x, y))


## Returns an image of the pattern with the given level, which is used as an icon.
static func create_icon(icon_level: int, color: Color) -> ImageTexture:
	var image := Image.create_empty(SIZE * 2, SIZE * 2, false, Image.FORMAT_RGBA8)
	for y in SIZE * 2:
		for x in SIZE * 2:
			if MATRIX[(y % SIZE) * SIZE + x % SIZE] < icon_level:
				image.set_pixel(x, y, color)
	image.resize(SIZE * 4, SIZE * 4, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)
