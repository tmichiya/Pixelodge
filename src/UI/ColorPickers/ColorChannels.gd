class_name ColorChannels
extends RefCounted
## The values of a color in one of the color models, as they are shown by sliders.
## It remembers the hue and the saturation of gray and black colors, which do not have them.

enum Model { HSV, RGB, HSL, OKHSL }

const MODEL_NAMES: PackedStringArray = ["HSV", "RGB", "HSL", "OKHSL"]
const LETTERS: PackedStringArray = ["HSVA", "RGBA", "HSLA", "HSLA"]
const MAX_HUE := 360.0
const MAX_VALUE := 255.0
const BAND_COLOR_COUNT := 25

var model := Model.HSV:
	set(value):
		if model == value:
			return
		var color := get_color()
		model = value
		values = _convert(color)
var values := PackedFloat32Array([0, 0, 0, MAX_VALUE])


func has_hue() -> bool:
	return model != Model.RGB


func get_maximum(channel: int) -> float:
	return MAX_HUE if channel == 0 and has_hue() else MAX_VALUE


func get_letter(channel: int) -> String:
	return LETTERS[model][channel]


## The name of a channel, for its tooltip.
func get_channel_name(channel: int) -> String:
	if channel == 3:
		return "Alpha"
	if model == Model.RGB:
		return ["Red", "Green", "Blue"][channel]
	return ["Hue", "Saturation", "Color value" if model == Model.HSV else "Color lightness"][channel]


func get_color() -> Color:
	return _create_color(values)


## Nothing changes if the values already result in [param color], which only has 8 bits.
func set_color(color: Color) -> void:
	if get_color().to_rgba32() == color.to_rgba32():
		return
	var old_values := values
	values = _convert(color)
	if not has_hue():
		return
	# Black and white have neither a hue nor a saturation, and gray does not have a hue.
	var is_extreme := values[2] <= 0.0 or (model != Model.HSV and values[2] >= MAX_VALUE - 0.01)
	if is_extreme:
		values[1] = old_values[1]
	if is_extreme or color.s <= 0.0:
		values[0] = old_values[0]


## Returns the colors that changing only one channel would result in.
func get_band_colors(channel: int) -> PackedColorArray:
	var colors := PackedColorArray()
	var band_values := values.duplicate()
	if channel != 3:
		band_values[3] = MAX_VALUE
	if channel == 0 and has_hue():
		# It has to be visible that the hue can be changed, even if the color is black.
		band_values[1] = MAX_VALUE
		band_values[2] = [MAX_VALUE, 0.0, MAX_VALUE / 2, MAX_VALUE * 0.65][model]
	for i in BAND_COLOR_COUNT:
		band_values[channel] = get_maximum(channel) * i / (BAND_COLOR_COUNT - 1)
		colors.append(_create_color(band_values))
	return colors


func _create_color(from: PackedFloat32Array) -> Color:
	var x := from[0] / get_maximum(0)
	var y := from[1] / MAX_VALUE
	var z := from[2] / MAX_VALUE
	var alpha := from[3] / MAX_VALUE
	match model:
		Model.HSV:
			return Color.from_hsv(x, y, z, alpha)
		Model.HSL:
			var value := z + y * minf(z, 1.0 - z)
			var saturation := 0.0 if value <= 0.0 else 2.0 * (1.0 - z / value)
			return Color.from_hsv(x, saturation, value, alpha)
		Model.OKHSL:
			return Color.from_ok_hsl(x, y, z, alpha).clamp()
	return Color(x, y, z, alpha)


func _convert(color: Color) -> PackedFloat32Array:
	var result := Vector3(color.r, color.g, color.b)
	match model:
		Model.HSV:
			result = Vector3(color.h, color.s, color.v)
		Model.HSL:
			var lightness := color.v * (1.0 - color.s / 2.0)
			var smallest := minf(lightness, 1.0 - lightness)
			var saturation := 0.0 if smallest <= 0.0 else (color.v - lightness) / smallest
			result = Vector3(color.h, saturation, lightness)
		Model.OKHSL:
			result = Vector3(color.ok_hsl_h, color.ok_hsl_s, color.ok_hsl_l)
	if not result.is_finite():  # OKHSL divides by zero for some black and white colors.
		result = Vector3(0.0, 0.0, color.get_luminance())
	result = result.clampf(0.0, 1.0)
	return [
		result.x * get_maximum(0), result.y * MAX_VALUE, result.z * MAX_VALUE, color.a * MAX_VALUE
	]
