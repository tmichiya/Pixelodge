class_name DesignColors
## The colors of the interface, by the names that are used in DESIGN.md.
##
## Every theme has all of them. Controls get them with [method get_color],
## and never contain the values themselves.

const THEME_TYPE := &"Design"
## The values of the default theme.
const PIXELODGE: Dictionary[String, Color] = {
	"background": Color("0c0c0d"),
	"panel": Color("1d1d1e"),
	"inset": Color("161617"),
	"empty": Color("19191a"),
	"line": Color("2b2b2d"),
	"border": Color("3a3a3d"),
	"hover": Color("303033"),
	"text": Color("ededef"),
	"text_sub": Color("a1a1a8"),
	"text_disabled": Color("6b6b73"),
	"selected": Color("3674b8"),
	"selected_row": Color("233449"),
	"filled": Color("2c4d70"),
	"value": Color("4c9bf5"),
	"folder": Color("c98a3c"),
	"danger": Color("e5645c"),
}
const LEFT_TOOL := Color("3674b8")
const RIGHT_TOOL := Color("7a4526")


static func get_color(name: StringName) -> Color:
	return Global.control.theme.get_color(name, THEME_TYPE)


## Adds the colors to [param theme]. The ones that are not in [param fixed_colors] are determined
## by [param palette], see [method ThemeUtils.generate_palette].
static func add_to(
	theme: Theme, palette: PackedColorArray, frame: Color, pressed: Color, fixed_colors: Dictionary
) -> void:
	var inset := palette[0]
	var panel := palette[1]
	var border := palette[2]
	var accent := palette[3]
	var text := Color(palette[5], 1.0)
	var colors: Dictionary[String, Color] = {
		"background": frame,
		"panel": panel,
		"inset": inset,
		"empty": panel.lerp(frame, 0.5),
		"line": panel.lerp(border, 0.5),
		"border": border,
		"hover": inset.lerp(border, 0.6),
		"text": _make_readable(panel.lerp(text, 0.85), text, panel, 4.5),
		"text_sub": _make_readable(panel.lerp(text, 0.65), text, panel, 3.0),
		"text_disabled": panel.lerp(text, 0.4),
		"selected": pressed,
		"selected_row": panel.lerp(pressed, 0.5),
		"filled": panel.lerp(pressed, 0.6),
		"value": _make_readable(accent, text, panel, 3.0),
		"folder": PIXELODGE["folder"],
		"danger": PIXELODGE["danger"],
	}
	for name in colors:
		theme.set_color(name, THEME_TYPE, fixed_colors.get(name, colors[name]))


## Mixes [param color] with [param text] until it is readable on [param background].
static func _make_readable(
	color: Color, text: Color, background: Color, min_contrast: float
) -> Color:
	for i in 10:
		var mixed := color.lerp(text, i / 10.0)
		if _get_contrast(mixed, background) >= min_contrast:
			return mixed
	return text


static func _get_contrast(a: Color, b: Color) -> float:
	var luminance_a := a.srgb_to_linear().get_luminance() + 0.05
	var luminance_b := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(luminance_a, luminance_b) / minf(luminance_a, luminance_b)
