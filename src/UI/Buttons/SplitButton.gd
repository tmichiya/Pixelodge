class_name SplitButton
extends BoxContainer
## One frame around a button, or several ones, and the arrow on their right that opens their list.
## If it is [member BoxContainer.vertical], the arrow is below them.
##
## The buttons themselves have no background. Everything is drawn by this container, so that the
## frame is not interrupted. If there is only one button and it is turned on, the whole frame is
## brighter. If there are several ones, each of them has its own outline inside of the frame.

const LIST_ICON := preload("res://assets/graphics/misc/value_arrow.svg")
const MAIN_TYPE := &"SplitMainButton"
const LIST_TYPE := &"SplitListButton"
const LIST_WIDTH := 20
const MIN_HEIGHT := 24
## The distance between the ends of the line beside the arrow, and the frame.
const LINE_MARGIN := 5

var buttons: Array[Button] = []
var list_button: Button


func _init(_buttons: Array[Button], _list_button: Button) -> void:
	buttons = _buttons
	list_button = _list_button
	add_theme_constant_override(&"separation", 0)
	for button in buttons:
		button.theme_type_variation = MAIN_TYPE
	list_button.theme_type_variation = LIST_TYPE
	list_button.custom_minimum_size = Vector2(LIST_WIDTH, MIN_HEIGHT)
	for button in get_parts():
		# Not all changes of the state have a signal, but all of them draw the button again.
		button.draw.connect(queue_redraw)
		if button.get_parent():
			button.get_parent().remove_child(button)
		add_child(button)


## Puts buttons that are already in the interface into a frame, which gets the place of the first.
static func join(joined_buttons: Array[Button], joined_list_button: Button) -> SplitButton:
	var first := joined_buttons[0]
	var parent := first.get_parent()
	var index := first.get_index()
	var split_button := SplitButton.new(joined_buttons, joined_list_button)
	split_button.name = first.name + "Group"
	split_button.size_flags_horizontal = first.size_flags_horizontal
	split_button.size_flags_vertical = first.size_flags_vertical
	parent.add_child(split_button)
	parent.move_child(split_button, index)
	return split_button


## The parts have no background, see [method _draw].
static func add_to(theme: Theme) -> void:
	for type: StringName in [MAIN_TYPE, LIST_TYPE]:
		theme.set_type_variation(type, &"IconButton")
		for item: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var stylebox := StyleBoxEmpty.new()
			for side in [SIDE_LEFT, SIDE_RIGHT]:
				var margin := ThemeShapes.CONTROL_MARGIN.x if type == MAIN_TYPE else 2
				stylebox.set_content_margin(side, margin)
			for side in [SIDE_TOP, SIDE_BOTTOM]:
				stylebox.set_content_margin(side, ThemeShapes.CONTROL_MARGIN.y)
			theme.set_stylebox(item, type, stylebox)


## Returns all buttons, and the arrow as the last one.
func get_parts() -> Array[Button]:
	var parts := buttons.duplicate()
	parts.append(list_button)
	return parts


## Takes the buttons out of the frame, for example because they get another place.
func release() -> void:
	for button in get_parts():
		if button.get_parent() == self:
			remove_child(button)
		if button.draw.is_connected(queue_redraw):
			button.draw.disconnect(queue_redraw)
		button.theme_type_variation = &"IconButton"
	list_button.custom_minimum_size.x = MIN_HEIGHT


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_SORT_CHILDREN:
		queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var item := get_canvas_item()
	var border := DesignColors.get_color(&"border")
	var selected := DesignColors.get_color(&"selected")
	_draw_fill(area, DesignColors.get_color(&"band"))
	for button in buttons:
		if _is_on(button) and not DesignColors.is_outlined():
			_draw_fill(_get_rect_of(button), DesignColors.get_color(&"selected_fill"))
		elif button.is_hovered() and not button.disabled:
			_draw_fill(_get_rect_of(button), DesignColors.get_color(&"hover"))
	if list_button.is_hovered() or _is_on(list_button):
		_draw_fill(_get_rect_of(list_button), DesignColors.get_color(&"hover"))
	var line := _get_rect_of(list_button)
	if vertical:
		line = line.grow_individual(-LINE_MARGIN, 0, -LINE_MARGIN, 0)
	else:
		line = line.grow_individual(0, -LINE_MARGIN, 0, -LINE_MARGIN)
		if is_layout_rtl():
			line.position.x = line.end.x - SharpFrame.WIDTH
	var axis := Vector2.AXIS_Y if vertical else Vector2.AXIS_X
	SharpFrame.draw_filled(self, item, line, axis, border)
	var is_on := buttons.size() == 1 and _is_on(buttons[0])
	var frame := SharpFrame.new(selected if is_on else border, ThemeShapes.BUTTON_RADIUS)
	draw_style_box(frame, area)
	if buttons.size() > 1 and DesignColors.is_outlined():
		for button in buttons:
			if _is_on(button):
				var outline := SharpFrame.new(selected, ThemeShapes.BUTTON_RADIUS)
				draw_style_box(outline, _get_rect_of(button))


func _is_on(button: Button) -> bool:
	var mode := button.get_draw_mode()
	return mode in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] or button.button_pressed


func _get_rect_of(button: Button) -> Rect2:
	return Rect2(button.position, button.size)


## Only the corners of the frame are rounded. The edges are below the line of the frame.
func _draw_fill(rect: Rect2, color: Color) -> void:
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = color
	var edges: Array[bool] = [
		rect.position.x <= 0.0,
		rect.position.y <= 0.0,
		rect.end.x >= size.x,
		rect.end.y >= size.y,
	]
	for side in edges.size():
		stylebox.set_expand_margin(side, -SharpFrame.WIDTH / 2.0 if edges[side] else 0.0)
		# The corner between this side and the next one, clockwise.
		if edges[side] and edges[(side + 1) % edges.size()]:
			stylebox.set_corner_radius(side, ThemeShapes.BUTTON_RADIUS)
	draw_style_box(stylebox, rect)
