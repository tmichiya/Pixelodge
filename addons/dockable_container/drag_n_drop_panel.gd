@tool
extends Control
## Covers the main window while a panel is being dragged, and shows what happens
## if it is dropped: the frame of a window, or a filled area inside of the layout.

const WINDOW_TITLE_HEIGHT := 24
const LINE_WIDTH := 2
const FILL_ALPHA := 0.3
## New columns have a thicker frame in another color than places beside a single panel.
const COLUMN_LINE_WIDTH := 4

## The areas that handle the dropped tabs themselves.
var tab_bar_rects: Array[Rect2] = []

var _target_rect := Rect2()
var _is_window := false
var _is_column := false


func _init() -> void:
	top_level = true
	visible = false


func _has_point(point: Vector2) -> bool:
	for rect in tab_bar_rects:
		if rect.has_point(point):
			return false
	return Rect2(Vector2.ZERO, size).has_point(point)


func _draw() -> void:
	if not _target_rect.has_area():
		return
	var color := get_theme_color(&"font_selected_color", &"TabContainer")
	var fill_color := Color(color, FILL_ALPHA)
	if _is_window:
		var title_rect := Rect2(_target_rect.position, Vector2(_target_rect.size.x, 0))
		draw_rect(title_rect.grow_side(SIDE_TOP, WINDOW_TITLE_HEIGHT), fill_color)
		draw_rect(_target_rect.grow_side(SIDE_TOP, WINDOW_TITLE_HEIGHT), color, false, LINE_WIDTH)
	elif _is_column:
		color = get_theme_color(&"drop_column", &"Design")
		draw_rect(_target_rect, Color(color, FILL_ALPHA))
		draw_rect(_target_rect.grow(-COLUMN_LINE_WIDTH * 0.5), color, false, COLUMN_LINE_WIDTH)
	else:
		draw_rect(_target_rect, fill_color)
		draw_rect(_target_rect.grow(-LINE_WIDTH * 0.5), color, false, LINE_WIDTH)


## If [param catches_mouse] is [code]false[/code], this only shows the target.
func enable(catches_mouse: bool) -> void:
	mouse_filter = MOUSE_FILTER_PASS if catches_mouse else MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = get_viewport_rect().size
	show()


func disable() -> void:
	hide()
	tab_bar_rects.clear()
	show_target(Rect2(), false)


func show_target(rect: Rect2, is_window: bool, is_column := false) -> void:
	_target_rect = rect
	_is_window = is_window
	_is_column = is_column
	queue_redraw()
