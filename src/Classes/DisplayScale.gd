class_name DisplayScale
extends RefCounted
## Determines the default scale of the interface, and the scales with which its text is sharp.
##
## Godot draws the letters with a whole number of pixels, and then stretches them to the size that
## they should have. Rows of pixels would get lost, so the only scales are those with which
## the font size is a whole number of pixels.

## The default size on computers, relative to the usual size on the same screen.
const DESKTOP := 1.0
## The default scale on tablets, phones and in browsers.
const MOBILE := 1.0
## The pixel ratio of the tablets that [constant MOBILE] is made for. The interface has the same
## size in reality on screens with smaller pixels.
const TABLET_PIXEL_RATIO := 2.0
const STEP := 0.05
## The smallest and the greatest scale in the preferences.
const MIN := 0.5
const MAX := 4.0
## All windows are in this group.
const WINDOWS_GROUP := &"AllWindows"


static func get_default() -> float:
	var screen_size := DisplayServer.screen_get_size()
	return calculate(
		OS.get_name(),
		DisplayServer.screen_get_max_scale(),
		DisplayServer.screen_get_dpi(),
		mini(screen_size.x, screen_size.y)
	)


## Returns the default scale for a screen. [param pixel_ratio] is only known on some systems,
## and [param smallest_dimension] is the width or the height of the screen in pixels.
static func calculate(
	os_name: String, pixel_ratio: float, dpi: int, smallest_dimension: int
) -> float:
	var scale := DESKTOP
	if os_name in ["Web", "iOS", "Android"]:
		scale = MOBILE * maxf(pixel_ratio / TABLET_PIXEL_RATIO, 1.0)
	elif os_name == "macOS":
		scale *= pixel_ratio
	elif dpi >= 192 and smallest_dimension >= 1400:
		scale *= 2.0
	elif smallest_dimension >= 1700:
		scale *= 1.5  # Likely a screen with small pixels, but the DPI is not always correct.
	return snappedf(scale, STEP)


## Returns the closest scale with which the text is sharp.
static func get_sharp(scale: float, font_size := Global.font_size) -> float:
	return maxf(roundf(scale * font_size), 1.0) / font_size


## Returns the scale in percent, like it is shown and saved.
static func get_sharp_percent(scale: float) -> float:
	return roundf(get_sharp(scale) * 100.0)


## Returns all scales that can be chosen in the preferences, in percent.
static func get_percents(font_size := Global.font_size) -> PackedFloat64Array:
	var percents := PackedFloat64Array()
	for pixels in range(ceili(MIN * font_size), floori(MAX * font_size) + 1):
		percents.append(roundf(pixels * 100.0 / font_size))
	return percents


## Dialogs blend neighboring pixels by default, which makes their text blurry
## if it is not at a whole pixel.
static func update_window(window: Window) -> void:
	window.add_to_group(WINDOWS_GROUP)
	const ORIGINAL := &"original_texture_filter"
	if not window.has_meta(ORIGINAL):
		window.set_meta(ORIGINAL, window.canvas_item_default_texture_filter)
	var is_whole := is_equal_approx(Global.shrink, roundf(Global.shrink))
	window.canvas_item_default_texture_filter = (
		window.get_meta(ORIGINAL)
		if is_whole
		else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	)
