class_name CurrentFrameLine
extends Node
## Marks the column of the current frame with a vertical line.
##
## The line is behind the cels, so it is only visible between the rows, and between the numbers
## of the frames and the first row. It never covers the pictures of the cels.

const LINE_WIDTH := 2.0

var _frame_container: Container
var _cel_container: Container
## The control that contains the numbers of the frames and the cels.
var _body: Control


func _init(frame_container: Container, cel_container: Container, body: Control) -> void:
	_frame_container = frame_container
	_cel_container = cel_container
	_body = body


func _ready() -> void:
	_body.draw.connect(_draw_below_numbers)
	_cel_container.draw.connect(_draw_between_cels)
	for control: Control in [_body, _cel_container, _frame_container]:
		control.item_rect_changed.connect(queue_redraw)
		if control is Container:
			control.sort_children.connect(queue_redraw)
	# The numbers also move together with the containers around them.
	var ancestor := _frame_container.get_parent() as Control
	while ancestor != _body:
		ancestor.item_rect_changed.connect(queue_redraw)
		ancestor = ancestor.get_parent() as Control
	Global.cel_switched.connect(queue_redraw)
	Themes.theme_switched.connect(queue_redraw)


func queue_redraw() -> void:
	_body.queue_redraw()
	_cel_container.queue_redraw()


func _draw_between_cels() -> void:
	var button := _get_frame_button()
	if button:
		var x := button.position.x + button.size.x / 2
		_draw_line(_cel_container, x, 0.0, _cel_container.size.y)


func _draw_below_numbers() -> void:
	var button := _get_frame_button()
	if not button or not _cel_container.is_visible_in_tree():
		return
	var rect := button.get_global_rect()
	var visible_area := (_frame_container.get_parent().get_parent() as Control).get_global_rect()
	var center := rect.get_center().x
	if center < visible_area.position.x or center > visible_area.end.x:
		return
	var top := rect.end.y - _body.global_position.y
	var scroll_area := _get_scroll_container().get_global_rect()
	var bottom := maxf(_cel_container.global_position.y, scroll_area.position.y)
	_draw_line(_body, center - _body.global_position.x, top, bottom - _body.global_position.y)


func _draw_line(control: Control, x: float, top: float, bottom: float) -> void:
	if bottom > top:
		var rect := Rect2(roundf(x - LINE_WIDTH / 2), top, LINE_WIDTH, bottom - top)
		control.draw_rect(rect, DesignColors.get_color(&"current_line"))


func _get_frame_button() -> Control:
	var frame := Global.current_project.current_frame
	if frame >= _frame_container.get_child_count():
		return null
	var button := _frame_container.get_child(frame) as Control
	return button if button.is_visible_in_tree() else null


func _get_scroll_container() -> ScrollContainer:
	var node: Node = _cel_container
	while not node is ScrollContainer:
		node = node.get_parent()
	return node
