class_name WindowFrame
extends Control
## Replaces the title bar and the borders of the system in a window outside of the main one,
## so that all of it has the look of the theme.
##
## It covers the whole window, but only its title bar and the edges receive the mouse.

## The space between the edges of the window and its content, where the window can be resized.
const MARGIN := 4.0
const CORNER_LENGTH := 12.0
const DRAG_THRESHOLD := 4.0
## The cursors of the edges, in the order of [enum DisplayServer.WindowResizeEdge].
const EDGE_CURSORS: Array[CursorShape] = [
	CURSOR_FDIAGSIZE,
	CURSOR_VSIZE,
	CURSOR_BDIAGSIZE,
	CURSOR_HSIZE,
	CURSOR_HSIZE,
	CURSOR_BDIAGSIZE,
	CURSOR_VSIZE,
	CURSOR_FDIAGSIZE,
]

## If [code]true[/code], the window fills the screen without the task bar.
var is_maximized := false
## If [code]true[/code], the window cannot be moved with its title bar.
var is_window_locked := false
var is_size_locked := false:
	set(value):
		if is_size_locked != value:
			is_size_locked = value
			update_layout()

var _window: Window
var _edges: Array[Control] = []
var _restored_rect := Rect2i()
var _press_position := Vector2.INF
## It is [code]null[/code] if the corners cannot be transparent.
var _corners: WindowCorners


func _init(window: Window) -> void:
	_window = window
	_window.borderless = true
	# Dialogs do not resize controls that are at the top level.
	top_level = true
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in EDGE_CURSORS.size():
		var edge := Control.new()
		edge.mouse_default_cursor_shape = EDGE_CURSORS[i]
		edge.gui_input.connect(_on_edge_gui_input.bind(i))
		add_child(edge, false, INTERNAL_MODE_BACK)
		_edges.append(edge)
	if WindowCorners.is_supported():
		_corners = WindowCorners.new(window)
		add_child(_corners, false, INTERNAL_MODE_BACK)
	_window.size_changed.connect(update_layout)


func _ready() -> void:
	update_layout()


func _draw() -> void:
	if is_maximized:
		return
	var radius := ThemeShapes.WINDOW_RADIUS if _corners else 0
	var border := SharpFrame.new(get_theme_color(&"border", &"Design"), radius)
	draw_style_box(border, Rect2(Vector2.ZERO, size))


## Returns a button with one of the icons that the theme has for windows.
static func create_button(icon_name: StringName, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"IconButton"
	button.tooltip_text = text
	button.focus_mode = FOCUS_NONE
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(28, 24)
	button.pressed.connect(action)
	button.theme_changed.connect(func(): button.icon = button.get_theme_icon(icon_name, &"Window"))
	return button


## Does the same as the button of the system.
static func request_close(window: Window) -> void:
	window.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	window.close_requested.emit()


## Returns the space at the sides and at the bottom, which is not needed in maximized windows.
func get_margin() -> float:
	return 0.0 if is_maximized else MARGIN


## Returns the position and the size that the window has when it is not maximized.
func get_restored_rect() -> Rect2i:
	return _restored_rect if is_maximized else Rect2i(_window.position, _window.size)


func update_layout() -> void:
	position = Vector2.ZERO
	size = Vector2(_window.size) / _window.content_scale_factor
	var inner := size - Vector2.ONE * CORNER_LENGTH * 2
	var far := size - Vector2.ONE * MARGIN
	var corner := Vector2.ONE * CORNER_LENGTH
	var rects: Array[Rect2] = [
		Rect2(Vector2.ZERO, corner),
		Rect2(CORNER_LENGTH, 0, inner.x, MARGIN),
		Rect2(size.x - CORNER_LENGTH, 0, CORNER_LENGTH, CORNER_LENGTH),
		Rect2(0, CORNER_LENGTH, MARGIN, inner.y),
		Rect2(far.x, CORNER_LENGTH, MARGIN, inner.y),
		Rect2(0, size.y - CORNER_LENGTH, CORNER_LENGTH, CORNER_LENGTH),
		Rect2(CORNER_LENGTH, far.y, inner.x, MARGIN),
		Rect2(size - corner, corner),
	]
	for i in _edges.size():
		_edges[i].position = rects[i].position
		_edges[i].size = rects[i].size
		_edges[i].visible = not is_maximized and not _is_unresizable()
	if _corners:
		_corners.visible = not is_maximized
		_corners.queue_redraw()
	queue_redraw()


## Handles the input of the parts of the title bar that move the window.
func handle_title_input(event: InputEvent) -> void:
	if is_window_locked:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press_position = Vector2.INF
		if not event.pressed:
			return
		if event.double_click:
			toggle_maximized()
		elif is_maximized:
			_press_position = event.global_position
		else:
			_window.start_drag()
	elif event is InputEventMouseMotion and _press_position != Vector2.INF:
		if event.global_position.distance_to(_press_position) >= DRAG_THRESHOLD:
			_press_position = Vector2.INF
			_restore_at(event.global_position)
			_window.start_drag()


func toggle_maximized() -> void:
	if is_size_locked:
		return
	if is_maximized:
		_set_rect(_restored_rect, false)
	elif not _window.unresizable:
		_restored_rect = get_restored_rect()
		var screen := DisplayServer.window_get_current_screen(_window.get_window_id())
		var rect := DisplayServer.screen_get_usable_rect(screen)
		# If a borderless window fills all of the area, the engine treats it as maximized or as
		# full screen by itself, and it would not be possible to restore its size.
		rect.size.y -= 1
		_set_rect(rect, true)


## Restores a maximized window that is being dragged, so that its title bar stays at the mouse.
func _restore_at(mouse: Vector2) -> void:
	var rect := _restored_rect
	var pixels := mouse * _window.content_scale_factor
	var x := pixels.x * rect.size.x / maxf(_window.size.x, 1.0)
	rect.position = _window.position + Vector2i(roundi(pixels.x - x), 0)
	_set_rect(rect, false)


func _is_unresizable() -> bool:
	return _window.unresizable or is_size_locked


func _set_rect(rect: Rect2i, new_is_maximized: bool) -> void:
	is_maximized = new_is_maximized
	_window.position = rect.position
	_window.size = rect.size
	# The size of the content depends on the state too, not only on the size of the window.
	_window.size_changed.emit()


func _on_edge_gui_input(event: InputEvent, edge: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_window.start_resize(edge)
		accept_event()
