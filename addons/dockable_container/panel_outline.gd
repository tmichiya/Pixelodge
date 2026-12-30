@tool
class_name PanelOutline
extends RefCounted
## The thin line inside of the edges of a panel. The content of the panel begins after it.

## The distance between the edges of the panel and the line. The frame of the active panel is there.
const DISTANCE := 1.0
## The space between the edges of the panel and its content.
const MARGIN := 4
const TYPE_BELOW_HEADER := &"PanelBelowHeader"
const TYPE_BESIDE_HEADER := &"PanelBesideHeader"
const TYPE_WITHOUT_HEADER := &"PanelWithoutHeader"


## Adds the types of [TabContainer]s that leave space for the line where they have no header.
static func add_to(theme: Theme) -> void:
	var sides: Dictionary[StringName, Array] = {
		TYPE_BELOW_HEADER: [SIDE_LEFT, SIDE_RIGHT, SIDE_BOTTOM],
		TYPE_BESIDE_HEADER: [SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM],
		TYPE_WITHOUT_HEADER: [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM],
	}
	for type in sides:
		var stylebox := theme.get_stylebox(&"panel", &"TabContainer").duplicate() as StyleBox
		for side: Side in sides[type]:
			stylebox.set_content_margin(side, maxf(stylebox.get_margin(side), MARGIN))
		theme.set_type_variation(type, &"TabContainer")
		theme.set_stylebox(&"panel", type, stylebox)
		for icon: StringName in [&"menu", &"menu_highlight"]:
			theme.set_icon(icon, type, theme.get_icon(&"padded_" + icon, &"TabContainer"))


## Draws the line of a panel with the area [param rect], while [param control] is being drawn.
static func draw(control: Control, rect: Rect2) -> void:
	if Engine.is_editor_hint():
		return
	var color := control.get_theme_color(&"line", &"Design")
	var frame := SharpFrame.new(color)
	frame.inset = DISTANCE
	control.draw_style_box(frame, rect)


## Adds the line to a panel that is not one of the panels of the [DockableContainer].
static func attach(panel: PanelContainer, type: StringName) -> void:
	panel.theme_type_variation = type
	panel.draw.connect(func(): draw(panel, Rect2(Vector2.ZERO, panel.size)))
