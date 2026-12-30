class_name ButtonTooltip
extends VBoxContainer
## The tooltip of a button: its icon, name and keys on a dark strip, and a description below.
##
## [Themes] shows it instead of the tooltips of the engine for all buttons, see [method replace].
## The first line of [member Control.tooltip_text] is the name, the others are the description.

const HEADER_MARGIN := Vector2i(8, 4)
const BODY_MARGIN := Vector2i(8, 5)
## Longer lines are wrapped. The unit is the size of the font.
const MAX_LINE_WIDTH := 24.0
## Bigger pictures, for example those of brushes, are not icons.
const MAX_ICON_SIZE := 24.0
## Backgrounds that are darker than this get lighter, or else the strip could not be darker.
const MIN_LUMINANCE := 0.012
const HEADER_TEXT := Color(0.93, 0.93, 0.93)

var _body_color: Color
var _header_color: Color
var _text_color: Color
var _header_text_color := HEADER_TEXT


## [param background] is the color of the tooltips in the current theme.
func _init(background: Color) -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	theme = Global.control.theme  # Some dialogs do not inherit it.
	add_theme_constant_override(&"separation", 0)
	_body_color = get_body_color(background)
	_header_color = get_header_color(background)
	_text_color = Color(0.1, 0.1, 0.1) if _is_light(_body_color) else Color(0.86, 0.86, 0.86)
	if DesignColors.is_outlined():
		_text_color = DesignColors.get_color(&"text")
		_header_text_color = _text_color


func _enter_tree() -> void:
	# The strip has to reach the borders of the window.
	var panel := get_parent() as PopupPanel
	if not panel:
		return
	var stylebox := panel.get_theme_stylebox(&"panel").duplicate() as StyleBox
	if not SharpFrame.has_colors(stylebox):
		return
	stylebox.bg_color = _body_color
	stylebox.set_content_margin_all(1)
	panel.add_theme_stylebox_override(&"panel", stylebox)


## Replaces the tooltip of the engine in [param panel], if it is the one of a button.
## Has to be called before [param panel] is ready, because its size is determined after that.
static func replace(panel: PopupPanel) -> void:
	var button := panel.get_parent() as BaseButton
	var label := panel.get_child(0) as Label if panel.get_child_count() > 0 else null
	if not button or not label:  # Tools have their own tooltip.
		return
	# The engine adds the keys to the text.
	var has_shortcut := button.shortcut and button.shortcut_in_tooltip
	var tooltip := button.atr(button.tooltip_text)
	if tooltip.is_empty() and button is Button:
		tooltip = button.atr(button.text)
	if not has_shortcut:
		tooltip = label.atr(label.text)
	var keys := PackedStringArray()
	if has_shortcut:
		keys = KeyBadge.get_shortcut_keys(button.shortcut)
	elif button.has_meta(KeyBadge.ACTION_META):
		keys = ToolHints.get_keys(button.get_meta(KeyBadge.ACTION_META))
	tooltip = tooltip.strip_edges()
	if tooltip.is_empty() and keys.is_empty():
		return
	var lines := tooltip.split("\n", true, 1)
	var description := lines[1].strip_edges() if lines.size() > 1 else ""
	var content := ButtonTooltip.new(get_background(button))
	content._add_header(lines[0], find_icon(button), keys, description.is_empty())
	if not description.is_empty():
		content._add_rows().add_child(content._create_label(description, content._text_color))
	panel.remove_child(label)
	label.queue_free()
	panel.add_child(content)


static func get_background(control: Control) -> Color:
	var stylebox := control.get_theme_stylebox(&"panel", &"TooltipPanel")
	return stylebox.bg_color if SharpFrame.has_colors(stylebox) else Color.BLACK


## Returns the icon that [param button] shows, or [code]null[/code].
static func find_icon(button: BaseButton) -> Texture2D:
	var icon: Texture2D
	if button is TextureButton:
		icon = button.texture_normal
	elif button is Button:
		icon = button.icon
	if not icon and button.is_in_group(&"UIButtons"):
		for child in button.get_children():
			if child is TextureRect and child.name != "Background":
				icon = child.texture
				break
	if icon and maxf(icon.get_width(), icon.get_height()) > MAX_ICON_SIZE:
		return null
	return icon


static func get_body_color(background: Color) -> Color:
	var color := Color(background, 1.0)
	if color.srgb_to_linear().get_luminance() < MIN_LUMINANCE:
		return color.lerp(Color.WHITE, 0.14)
	return color


static func get_header_color(background: Color) -> Color:
	var body := get_body_color(background)
	return body.darkened(0.72 if _is_light(body) else 0.45)


## Adds line breaks to [param text], since the size of the window depends on the size of the text.
static func break_lines(text: String, font: Font, font_size: int) -> String:
	var lines := PackedStringArray()
	for line in text.split("\n"):
		var paragraph := TextParagraph.new()
		paragraph.width = MAX_LINE_WIDTH * font_size
		# Paths can only be broken inside of a word.
		paragraph.break_flags = (
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		)
		paragraph.add_string(line, font, font_size)
		if paragraph.get_line_count() <= 1:
			lines.append(line)
			continue
		for i in paragraph.get_line_count():
			var line_range := paragraph.get_line_range(i)
			lines.append(line.substr(line_range.x, line_range.y - line_range.x).strip_edges())
	return "\n".join(lines)


static func _is_light(color: Color) -> bool:
	return color.srgb_to_linear().get_luminance() > 0.2


func _add_header(title: String, icon: Texture2D, keys: PackedStringArray, is_alone: bool) -> void:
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
	if icon:
		var texture_rect := TextureRect.new()
		texture_rect.texture = icon
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		if not (IconPack.current and IconPack.current.is_colored):
			texture_rect.modulate = _header_text_color
		row.add_child(texture_rect)
	if not title.is_empty():
		var name_label := _create_label(title, _header_text_color)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
	if not keys.is_empty():
		if not title.is_empty():
			var space := Control.new()
			space.custom_minimum_size.x = 8
			row.add_child(space)
		row.add_child(KeyBadge.create_row(keys))


## Adds the part below the strip, and returns the container of its rows.
func _add_rows() -> VBoxContainer:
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
	return rows


func _create_label(text: String, color: Color) -> Label:
	var label := Label.new()
	var theme_of_labels: Theme = Global.control.theme
	label.text = break_lines(
		text, theme_of_labels.default_font, theme_of_labels.get_font_size(&"font_size", &"Label")
	)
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
