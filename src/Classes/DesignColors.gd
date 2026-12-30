class_name DesignColors
## The colors of the interface, by the names that are used in DESIGN.md.
##
## Every theme has all of them. Controls get them with [method get_color],
## and never contain the values themselves.

const THEME_TYPE := &"Design"
## The place of a new column of panels, which has the same color in all themes.
const DROP_COLUMN := Color("4a90e2")
## The values of the default theme.
const PIXELODGE: Dictionary[String, Color] = {
	"background": Color("0c0c0d"),
	"panel": Color("1d1d1e"),
	"inset": Color("161617"),
	"empty": Color("19191a"),
	"band": Color("262628"),
	"line": Color("2b2b2d"),
	"border": Color("3a3a3d"),
	"hover": Color("303033"),
	"text": Color("d0d0d4"),
	"text_sub": Color("85858c"),
	"text_disabled": Color("5c5c63"),
	"icon": Color("a8a8ae"),
	"selected": Color("8c8c92"),
	"selected_fill": Color("1d1d1e00"),
	"selected_text": Color("d0d0d4"),
	"selected_row": Color("38383b"),
	"check": Color("58585d"),
	"filled": Color("2c2c2f"),
	"value": Color("d0d0d4"),
	"current_line": Color("8c8c92"),
	"shared": Color("77777d"),
	"shared_selected": Color("d0d0d4"),
	"left_tool": Color("6e6e74"),
	"right_tool": Color("47474b"),
	"mark": Color("ededef"),
	"drop": Color("d0d0d4"),
	"drop_area": Color("d0d0d459"),
	"drop_column": DROP_COLUMN,
	"folder": Color("a8a8ae"),
	"danger": Color("e5645c"),
}
## The colors of the tools in the other themes, and of the lines that they draw on the canvas,
## where the gray ones would be hard to see.
const LEFT_TOOL := Color("3674b8")
const RIGHT_TOOL := Color("7a4526")


static func get_color(name: StringName) -> Color:
	return Global.control.theme.get_color(name, THEME_TYPE)


## Returns [code]true[/code] if selected buttons of the current theme only have an outline.
static func is_outlined() -> bool:
	return get_color(&"selected_fill").a == 0.0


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
		"band": panel.lerp(border, 0.3),
		"line": panel.lerp(border, 0.5),
		"border": border,
		"hover": inset.lerp(border, 0.6),
		"text": _make_readable(panel.lerp(text, 0.85), text, panel, 4.5),
		"text_sub": _make_readable(panel.lerp(text, 0.65), text, panel, 3.0),
		"text_disabled": panel.lerp(text, 0.4),
		"icon": palette[5],
		"selected": pressed,
		"selected_fill": pressed,
		"selected_text": Color.WHITE if pressed.get_luminance() < 0.5 else Color.BLACK,
		"check": pressed,
		"selected_row": panel.lerp(pressed, 0.5),
		"filled": panel.lerp(pressed, 0.6),
		"value": _make_readable(accent, text, panel, 3.0),
		"shared": panel.lerp(palette[5], 0.65),
		"shared_selected": Color(palette[5], 1.0),
		"left_tool": LEFT_TOOL,
		"right_tool": RIGHT_TOOL,
		"mark": Color.ORANGE,
		"drop": Color(0.2, 0.8, 1.0),
		"drop_area": Color(0.0, 0.741, 1.0, 0.5),
		"drop_column": DROP_COLUMN,
		"folder": Color("c98a3c"),
		"danger": PIXELODGE["danger"],
	}
	colors["current_line"] = colors["value"]
	for name in colors:
		theme.set_color(name, THEME_TYPE, fixed_colors.get(name, colors[name]))


## Mixes [param color] with [param text] until it is readable on [param background].
static func _make_readable(
	color: Color, text: Color, background: Color, min_contrast: float
) -> Color:
	for i in 10:
		var mixed := color.lerp(text, i / 10.0)
		if get_contrast(mixed, background) >= min_contrast:
			return mixed
	return text


static func get_contrast(a: Color, b: Color) -> float:
	var luminance_a := a.srgb_to_linear().get_luminance() + 0.05
	var luminance_b := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(luminance_a, luminance_b) / minf(luminance_a, luminance_b)
