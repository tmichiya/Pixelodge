class_name KeyBadge
extends Label
## A key on a dark, rounded background, which is shown next to a name in tooltips.
## Its look is the type variation of the same name in the theme, see [method add_to].

const TYPE := &"KeyBadge"
const MARGIN := Vector2i(6, 0)
## How much smaller than the font size of the interface the keys are, and their smallest size.
const FONT_SIZE_DIFFERENCE := 2
const MIN_FONT_SIZE := 10
const NAME_SEPARATION := 8
const KEY_SEPARATION := 4
## See [method set_action].
const ACTION_META := &"key_action"
## How bright the background can be, compared to the strip of [ToolTooltip].
const MAX_BRIGHTNESS := 0.75
const MIN_CONTRAST := 4.5


func _init(key: String) -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	theme_type_variation = TYPE
	text = key
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Adds the look of the keys to [param theme], which needs to have the [DesignColors] already.
static func add_to(theme: Theme) -> void:
	var background := theme.get_color(&"background", DesignColors.THEME_TYPE)
	var text_color := theme.get_color(&"text_sub", DesignColors.THEME_TYPE)
	var hover := theme.get_color(&"hover", DesignColors.THEME_TYPE)
	# The keys are dark in every theme, also on the strip that has the name of a tool.
	var strip := ToolTooltip.get_header_color(hover)
	if background.get_luminance() > strip.get_luminance() * MAX_BRIGHTNESS:
		background = strip.darkened(1.0 - MAX_BRIGHTNESS)
	if DesignColors.get_contrast(text_color, background) < MIN_CONTRAST:
		text_color = background.lerp(ToolTooltip.HEADER_TEXT, 0.7)
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = background
	stylebox.set_corner_radius_all(ThemeShapes.CONTROL_RADIUS)
	stylebox.content_margin_left = MARGIN.x
	stylebox.content_margin_right = MARGIN.x
	stylebox.content_margin_top = MARGIN.y
	stylebox.content_margin_bottom = MARGIN.y
	theme.set_type_variation(TYPE, &"Label")
	theme.set_stylebox(&"normal", TYPE, stylebox)
	theme.set_color(&"font_color", TYPE, text_color)


## Returns the texts of the keys of [param shortcut], see [method ToolHints.get_keys].
static func get_shortcut_keys(shortcut: Shortcut) -> PackedStringArray:
	var keys := PackedStringArray()
	for event in shortcut.events:
		var event_keys := PackedStringArray()
		if event is InputEventAction:
			event_keys = ToolHints.get_keys(event.action)
		elif event is InputEvent:
			event_keys.append(ToolHints.get_event_text(event))
		for key in event_keys:
			if not key.is_empty() and not key in keys:
				keys.append(key)
	return keys.slice(0, ToolHints.MAX_KEYS)


## Returns a row with a badge for every one of [param keys].
static func create_row(keys: PackedStringArray) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", KEY_SEPARATION)
	for key in keys:
		row.add_child(KeyBadge.new(key))
	return row


## Shows the keys of [param action] in the tooltip of [param button], which does the same.
## Unlike with [member BaseButton.shortcut], the keys do not press the button.
## Scenes can set the metadata [constant ACTION_META] instead.
static func set_action(button: BaseButton, action: StringName) -> void:
	button.set_meta(ACTION_META, action)


## Buttons with a shortcut have a tooltip of the engine, with the key as a text in brackets.
## Shows the name and the keys next to each other instead, and further lines below.
## Has to be called before [param panel] is ready, because its size is determined after that.
static func replace_tooltip(panel: PopupPanel) -> void:
	var button := panel.get_parent() as BaseButton
	if not button:
		return
	var has_shortcut := button.shortcut and button.shortcut_in_tooltip
	if not has_shortcut and not button.has_meta(ACTION_META):
		return
	var label := panel.get_child(0) as Label if panel.get_child_count() > 0 else null
	if not label:  # The button has its own tooltip.
		return
	var tooltip := button.atr(button.tooltip_text)
	if tooltip.is_empty() and button is Button:
		tooltip = button.atr(button.text)
	var keys := PackedStringArray()
	if has_shortcut:
		keys = get_shortcut_keys(button.shortcut)
	else:
		keys = ToolHints.get_keys(button.get_meta(ACTION_META))
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = tooltip
	if keys.is_empty():
		return
	var lines := tooltip.split("\n", true, 1)
	label.text = lines[0]
	panel.remove_child(label)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", NAME_SEPARATION)
	rows.add_child(row)
	if not label.text.is_empty():
		row.add_child(label)
	else:
		label.queue_free()
	row.add_child(create_row(keys))
	if lines.size() > 1:
		var details := Label.new()
		details.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		details.theme_type_variation = label.theme_type_variation
		details.text = lines[1]
		rows.add_child(details)
	panel.add_child(rows)
