class_name SharpLine
extends StyleBox
## The line of separators, which is as thick as a [SharpFrame] at every display scale.
##
## A [StyleBoxLine] is sometimes one and sometimes two pixels thick at scales such as 140%.

@export var color := Color.WHITE:
	set(value):
		color = value
		emit_changed()
@export var is_vertical := false


## Replaces the lines of separators in [param theme].
static func add_to(theme: Theme) -> void:
	for type: StringName in [&"HSeparator", &"VSeparator"]:
		var old := theme.get_stylebox(&"separator", type) as StyleBoxLine
		if not old:
			continue
		var line := SharpLine.new()
		line.color = old.color
		line.is_vertical = old.vertical
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			line.set_content_margin(side, old.get_margin(side))
		theme.set_stylebox(&"separator", type, line)


## Returns [code]true[/code] if [param stylebox] has the property [code]color[/code].
static func has_color(stylebox: StyleBox) -> bool:
	return stylebox is StyleBoxLine or stylebox is SharpLine


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var axis := Vector2.AXIS_X if is_vertical else Vector2.AXIS_Y
	rect.position[axis] += (rect.size[axis] - SharpFrame.WIDTH) * 0.5
	rect.size[axis] = SharpFrame.WIDTH
	SharpFrame.draw_filled(get_current_item_drawn(), to_canvas_item, rect, axis, color)
