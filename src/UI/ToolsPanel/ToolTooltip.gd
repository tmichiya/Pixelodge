class_name ToolTooltip
extends VBoxContainer
## The tooltip of a tool: its name on a dark strip, and [ToolHints] below.

const HEADER_MARGIN := Vector2i(8, 4)
const BODY_MARGIN := Vector2i(8, 5)
const KEY_MARGIN := Vector2i(5, 0)
const KEY_RADIUS := 3
## Backgrounds that are darker than this get lighter, or else the strip could not be darker.
const MIN_LUMINANCE := 0.012
const HEADER_TEXT := Color(0.93, 0.93, 0.93)

var _body_color: Color
var _header_color: Color
var _text_color: Color


## [param background] is the color of the tooltips in the current theme.
func _init(tool: Tools.Tool, icon: Texture2D, background: Color) -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_theme_constant_override(&"separation", 0)
	_body_color = get_body_color(background)
	_header_color = get_header_color(background)
	_text_color = Color(0.1, 0.1, 0.1) if _is_light(_body_color) else Color(0.86, 0.86, 0.86)
	var lines := ToolHints.get_lines(tool)
	_add_header(tool, icon, lines.is_empty())
	if not lines.is_empty():
		_add_body(lines)


func _enter_tree() -> void:
	# The strip has to reach the borders of the window.
	var panel := get_parent() as PopupPanel
	if not panel:
		return
	var stylebox := panel.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	if not stylebox:
		return
	stylebox.bg_color = _body_color
	stylebox.set_content_margin_all(1)
	panel.add_theme_stylebox_override(&"panel", stylebox)


static func get_body_color(background: Color) -> Color:
	var color := Color(background, 1.0)
	if color.srgb_to_linear().get_luminance() < MIN_LUMINANCE:
		return color.lerp(Color.WHITE, 0.14)
	return color


static func get_header_color(background: Color) -> Color:
	var body := get_body_color(background)
	return body.darkened(0.72 if _is_light(body) else 0.45)


static func _is_light(color: Color) -> bool:
	return color.srgb_to_linear().get_luminance() > 0.2


func _add_header(tool: Tools.Tool, icon: Texture2D, is_alone: bool) -> void:
	var radius := ThemeShapes.CONTROL_RADIUS - 1
	var stylebox := _create_stylebox(_header_color, HEADER_MARGIN)
	stylebox.corner_radius_top_left = radius
	stylebox.corner_radius_top_right = radius
	if is_alone:
		stylebox.set_corner_radius_all(radius)
	var panel := PanelContainer.new()
	panel.name = "Header"
	panel.add_theme_stylebox_override(&"panel", stylebox)
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	panel.add_child(row)
	var texture_rect := TextureRect.new()
	texture_rect.texture = icon
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	if not (IconPack.current and IconPack.current.is_colored):
		texture_rect.modulate = HEADER_TEXT
	row.add_child(texture_rect)
	var name_label := _create_label(tr(tool.display_name), HEADER_TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var shortcuts := ToolHints.get_shortcuts(tool)
	if not shortcuts.is_empty():
		var space := Control.new()
		space.custom_minimum_size.x = 8
		row.add_child(space)
		row.add_child(_create_label("  ".join(shortcuts), Color(HEADER_TEXT, 0.7)))


func _add_body(lines: Array[ToolHints.Line]) -> void:
	var margin := MarginContainer.new()
	margin.name = "Body"
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, BODY_MARGIN.x)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, BODY_MARGIN.y)
	add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 3)
	margin.add_child(rows)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 3)
	for line in lines:
		if line.input.is_empty():
			rows.add_child(_create_label(line.text, _text_color))
			continue
		var input_label := _create_label(line.input, Color(_text_color, 0.7))
		if line.is_key:
			input_label.add_theme_color_override(&"font_color", _text_color)
			var stylebox := _create_stylebox(_body_color.darkened(0.16), KEY_MARGIN)
			stylebox.set_corner_radius_all(KEY_RADIUS)
			input_label.add_theme_stylebox_override(&"normal", stylebox)
		input_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(input_label)
		grid.add_child(_create_label(line.text, _text_color))
	if grid.get_child_count() > 0:
		rows.add_child(grid)
	else:
		grid.free()


func _create_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	return label


func _create_stylebox(color: Color, margin: Vector2i) -> StyleBoxFlat:
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = color
	stylebox.content_margin_left = margin.x
	stylebox.content_margin_right = margin.x
	stylebox.content_margin_top = margin.y
	stylebox.content_margin_bottom = margin.y
	return stylebox
