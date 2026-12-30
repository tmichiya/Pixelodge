class_name PenEffectOp
extends Drawer.ColorOp
## The Edge3-style effects of the pencil, that change how pixels get drawn.

enum Effect {
	NONE,
	BLEND,
	LIGHTEN,
	DARKEN,
	INDEX_ADD,
	INDEX_SUBTRACT,
	INDEX_ADD_CLAMPED,
	INDEX_SUBTRACT_CLAMPED,
	RGB_ADD,
	RGB_SUBTRACT,
	REPLACE,
}

const OPPOSITES: Dictionary[Effect, Effect] = {
	Effect.LIGHTEN: Effect.DARKEN,
	Effect.DARKEN: Effect.LIGHTEN,
	Effect.INDEX_ADD: Effect.INDEX_SUBTRACT,
	Effect.INDEX_SUBTRACT: Effect.INDEX_ADD,
	Effect.INDEX_ADD_CLAMPED: Effect.INDEX_SUBTRACT_CLAMPED,
	Effect.INDEX_SUBTRACT_CLAMPED: Effect.INDEX_ADD_CLAMPED,
	Effect.RGB_ADD: Effect.RGB_SUBTRACT,
	Effect.RGB_SUBTRACT: Effect.RGB_ADD,
}

var changed := false
var overwrite := false
var effect := Effect.NONE:
	set(value):
		effect = value
		uses_indices = (
			effect
			in [
				Effect.INDEX_ADD,
				Effect.INDEX_SUBTRACT,
				Effect.INDEX_ADD_CLAMPED,
				Effect.INDEX_SUBTRACT_CLAMPED
			]
		)
## How strong the effect is. A percentage for [constant Effect.BLEND], [constant Effect.LIGHTEN] and
## [constant Effect.DARKEN], or a number of indices or color levels.
var amount := 10
## The color that gets replaced by [constant Effect.REPLACE].
var color_to_replace := Color.WHITE

## The non-empty indices of the current palette in ascending order.
var _palette_indices: Array[int] = []
## The position of each index inside of [member _palette_indices].
var _index_positions: Dictionary[int, int] = {}
## The first index of each color of the palette, in RGBA32.
var _color_indices: Dictionary[int, int] = {}


## Returns [constant Effect.NONE] if [param from] has no opposite.
static func get_opposite(from: Effect) -> Effect:
	return OPPOSITES.get(from, Effect.NONE)


## Needs to be called before every stroke, as the palette may have changed.
func prepare() -> void:
	changed = false
	_palette_indices.clear()
	_index_positions.clear()
	_color_indices.clear()
	if not uses_indices or not is_instance_valid(Palettes.current_palette):
		return
	_palette_indices.assign(Palettes.current_palette.colors.keys())
	_palette_indices.sort()
	for i in _palette_indices.size():
		var index := _palette_indices[i]
		_index_positions[index] = i
		var color: Color = Palettes.current_palette.get_color(index)
		if not _color_indices.has(color.to_rgba32()):
			_color_indices[color.to_rgba32()] = index


func process(src: Color, dst: Color) -> Color:
	changed = true
	match effect:
		Effect.BLEND:
			src.a *= strength * amount / 100.0
			return dst.blend(src)
		Effect.REPLACE:
			return src if dst.to_rgba32() == color_to_replace.to_rgba32() else dst
		Effect.NONE:
			src.a *= strength
			return src if overwrite else dst.blend(src)
	if is_zero_approx(dst.a):
		return dst
	match effect:
		Effect.LIGHTEN:
			return dst.lightened(strength * amount / 100.0)
		Effect.DARKEN:
			return dst.darkened(strength * amount / 100.0)
		Effect.RGB_ADD:
			return _add_to_rgb(dst, amount / 255.0)
		Effect.RGB_SUBTRACT:
			return _add_to_rgb(dst, -amount / 255.0)
	return dst


func get_mode(src: Color) -> Mode:
	if effect != Effect.NONE:
		return Mode.OTHER
	if overwrite or src.a * strength == 1.0:
		return Mode.REPLACE
	# Images can not store the exact alpha of the color if the strength changes it.
	return Mode.BLEND if strength == 1.0 and src.a > 0.0 else Mode.OTHER


func get_replacement(src: Color) -> Color:
	return Color(src, src.a * strength)


func process_index(image: ImageExtended, position: Vector2i) -> void:
	changed = true
	var old_index := -1
	if image.is_indexed:
		old_index = image.get_palette_index(position)
	else:
		old_index = _color_indices.get(image.get_pixelv(position).to_rgba32(), -1)
	if not _index_positions.has(old_index):
		return
	var place := _index_positions[old_index]
	match effect:
		Effect.INDEX_ADD:
			place = posmod(place + amount, _palette_indices.size())
		Effect.INDEX_SUBTRACT:
			place = posmod(place - amount, _palette_indices.size())
		Effect.INDEX_ADD_CLAMPED:
			place = mini(place + amount, _palette_indices.size() - 1)
		Effect.INDEX_SUBTRACT_CLAMPED:
			place = maxi(place - amount, 0)
	var new_index := _palette_indices[place]
	if image.is_indexed:
		image.set_palette_index(position, new_index)
	else:
		image.set_pixelv(position, Palettes.current_palette.get_color(new_index))


func _add_to_rgb(color: Color, value: float) -> Color:
	color.r = clampf(color.r + value, 0.0, 1.0)
	color.g = clampf(color.g + value, 0.0, 1.0)
	color.b = clampf(color.b + value, 0.0, 1.0)
	return color
