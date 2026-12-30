@tool
extends Control

const SPLIT_THEME_CLASS: PackedStringArray = [
	"HSplitContainer",  # SPLIT_THEME_CLASS[DockableLayoutSplit.Direction.HORIZONTAL]
	"VSplitContainer",  # SPLIT_THEME_CLASS[DockableLayoutSplit.Direction.VERTICAL]
]

const SPLIT_MOUSE_CURSOR_SHAPE: Array[Control.CursorShape] = [
	Control.CURSOR_HSPLIT,  # SPLIT_MOUSE_CURSOR_SHAPE[DockableLayoutSplit.Direction.HORIZONTAL]
	Control.CURSOR_VSPLIT,  # SPLIT_MOUSE_CURSOR_SHAPE[DockableLayoutSplit.Direction.VERTICAL]
]

const SizeLock := preload("size_lock.gd")
const Columns := preload("columns.gd")

## The distance between two panels.
const SEPARATION := 2
## The size of the area that can be dragged, which overlaps the panels.
const GRAB_SIZE := 8

## Moves the borders between columns, which only change the two columns beside them.
var columns: Columns
var layout_split: DockableLayoutSplit:
	set(value):
		layout_split = value
		if is_instance_valid(layout_split):
			mouse_default_cursor_shape = SPLIT_MOUSE_CURSOR_SHAPE[layout_split.direction]
var first_minimum_size: Vector2
var second_minimum_size: Vector2
var first_lock: SizeLock
var second_lock: SizeLock
var size_lock: SizeLock

var _parent_rect: Rect2
var _offset := 0.0
var _mouse_hovering := false
var _dragging := false


func _draw() -> void:
	var theme_class := SPLIT_THEME_CLASS[layout_split.direction]
	var icon := get_theme_icon("grabber", theme_class)
	var autohide := bool(get_theme_constant("autohide", theme_class))
	if not icon or is_locked() or (autohide and not _mouse_hovering):
		return

	draw_texture(icon, (size - icon.get_size()) * 0.5)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.is_pressed()
		if event.double_click and not (columns and columns.center_border(layout_split)):
			layout_split.percent = 0.5
	elif _dragging and event is InputEventMouseMotion:
		var mouse_in_parent: Vector2 = get_transform() * event.position
		if columns and columns.move_border(layout_split, mouse_in_parent.x):
			return
		if layout_split.is_horizontal():
			layout_split.percent = (
				(mouse_in_parent.x - _parent_rect.position.x) / _parent_rect.size.x
			)
		else:
			layout_split.percent = (
				(mouse_in_parent.y - _parent_rect.position.y) / _parent_rect.size.y
			)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		_mouse_hovering = true
		if bool(get_theme_constant("autohide", SPLIT_THEME_CLASS[layout_split.direction])):
			queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		_mouse_hovering = false
		if bool(get_theme_constant("autohide", SPLIT_THEME_CLASS[layout_split.direction])):
			queue_redraw()
	elif what == NOTIFICATION_FOCUS_EXIT:
		_dragging = false


func get_layout_minimum_size() -> Vector2:
	if not layout_split:
		return Vector2.ZERO
	var separation := SEPARATION
	if layout_split.is_horizontal():
		return Vector2(
			first_minimum_size.x + separation + second_minimum_size.x,
			maxf(first_minimum_size.y, second_minimum_size.y)
		)
	else:
		return Vector2(
			maxf(first_minimum_size.x, second_minimum_size.x),
			first_minimum_size.y + separation + second_minimum_size.y
		)


## Updates what is locked. The border cannot be dragged if this would resize a locked panel.
func update_lock() -> void:
	size_lock = SizeLock.combine(first_lock, second_lock, _get_axis(), SEPARATION)
	mouse_filter = MOUSE_FILTER_IGNORE if is_locked() else MOUSE_FILTER_STOP
	if is_locked():
		_dragging = false


func is_locked() -> bool:
	var axis := _get_axis()
	return first_lock.strength[axis] != SizeLock.NONE or second_lock.strength[axis] != SizeLock.NONE


## Makes the current position of the border the one that it has without locked panels.
func keep_position() -> void:
	var length := _parent_rect.size[_get_axis()]
	if length > 0:
		layout_split.percent = (_offset + SEPARATION * 0.5) / length


func _get_axis() -> int:
	return Vector2.AXIS_X if layout_split.is_horizontal() else Vector2.AXIS_Y


## Returns the length of the first part. Panels with a locked size only become smaller
## if there is no space left that could be taken from the others.
## Panels begin at whole pixels, so that the space between them always has the same size.
func _get_split_offset(length: float) -> float:
	var axis := _get_axis()
	var offset := length * layout_split.percent - SEPARATION * 0.5
	var space := length - SEPARATION
	if is_locked():
		if first_lock.keeps_length(axis, second_lock):
			offset = first_lock.length[axis]
		else:
			offset = space - second_lock.length[axis]
	var first := first_minimum_size[axis]
	var second := second_minimum_size[axis]
	var first_locked := first_lock.minimum_size[axis]
	var second_locked := second_lock.minimum_size[axis]
	if first_locked + second_locked <= space:
		var largest := maxf(floorf(space - second_locked), first_locked)
		return clampf(roundf(offset), first_locked, largest)
	if first + second >= space:
		return clampf(offset, first, space - second)
	var missing := first_locked + second_locked - first - second
	return roundf(first + (first_locked - first) * (space - first - second) / missing)


## Makes the space between two panels large enough to be dragged.
func get_grab_rect(rect: Rect2) -> Rect2:
	var extra := (GRAB_SIZE - SEPARATION) * 0.5
	if layout_split.is_horizontal():
		return rect.grow_individual(extra, 0, extra, 0)
	return rect.grow_individual(0, extra, 0, extra)


func get_split_rects(rect: Rect2) -> Dictionary:
	_parent_rect = rect
	var separation := SEPARATION
	var origin := rect.position
	_offset = _get_split_offset(rect.size[_get_axis()])
	if layout_split.is_horizontal():
		var split_offset := _offset
		var second_width := rect.size.x - split_offset - separation

		return {
			"first": Rect2(origin.x, origin.y, split_offset, rect.size.y),
			"self": Rect2(origin.x + split_offset, origin.y, separation, rect.size.y),
			"second":
			Rect2(origin.x + split_offset + separation, origin.y, second_width, rect.size.y),
		}
	else:
		var split_offset := _offset
		var second_height := rect.size.y - split_offset - separation

		return {
			"first": Rect2(origin.x, origin.y, rect.size.x, split_offset),
			"self": Rect2(origin.x, origin.y + split_offset, rect.size.x, separation),
			"second":
			Rect2(origin.x, origin.y + split_offset + separation, rect.size.x, second_height),
		}
