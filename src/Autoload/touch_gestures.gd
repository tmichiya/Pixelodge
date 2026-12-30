extends Node
## Recognizes taps with multiple fingers, and lets two fingers move, zoom and rotate a view.
##
## Only Android and the touchpads of some systems send [InputEventMagnifyGesture] and
## [InputEventPanGesture], so the movement is calculated from the positions of the fingers.
## [br]The nodes of the group [constant VIEW_GROUP] are the views. They need these methods:
## [br]- [code]get_touch_area() -> Control[/code]: the area in which it reacts to fingers, or
## [code]null[/code]
## [br]- [code]start_touch(center: Vector2) -> void[/code]
## [br]- [code]move_touch(center: Vector2, scale: float, angle: float) -> void[/code]: the scale
## and the angle are relative to the start. The positions are in the coordinates of the area.

signal multi_tap(fingers: int, position: Vector2)
## Drags that began with the first finger should be undone, because a gesture could start.
signal second_finger_pressed

const VIEW_GROUP := &"TouchGestureViews"
const TAP_TIME_LIMIT := 0.25
const TAP_MOVE_LIMIT := 20.0
const TAP_RELEASE_WINDOW := 0.12
## How far a finger has to move until the view moves, after the time of a tap has passed.
const MOVE_DEADZONE := 8.0
## How far the fingers have to be twisted until the view is rotated,
## because they are always twisted a bit when they zoom.
const TWIST_DEADZONE := deg_to_rad(15.0)
## Small movements of fingers that are closer than this would zoom and rotate too much.
const MIN_SPREAD := 40.0

var _presses: Dictionary[int, Vector2] = {}
var _last: Dictionary[int, Vector2] = {}
var _viewports: Dictionary[int, Viewport] = {}  ## The viewports in which the fingers are.
var _press_time := 0.0
var _moved := false
var _last_release_time := -1.0

var _tap_fingers := 0
var _tap_center := Vector2.ZERO

var _pair: Array[int] = []  ## The two fingers that move the view.
var _pair_time := 0.0
var _pair_start: Array[Vector2] = []
var _view: Node  ## The view that the fingers move.
var _has_started := false
var _is_moved_by_system := false  ## The system sends its own events for this gesture.
var _start_spread := 0.0
var _last_angle := 0.0
var _twist := 0.0
var _twist_start := NAN


func _ready() -> void:
	set_process(false)
	get_tree().node_added.connect(_on_node_added)


func _input(event: InputEvent) -> void:
	_handle(event, get_tree().root)


## The movements of both fingers are used at once, right before the frame is drawn.
func _process(_delta: float) -> void:
	set_process(false)
	_update_view()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# The fingers may be lifted without an event.
		_presses.clear()
		_last.clear()
		_viewports.clear()
		_update_pair()


## Returns [code]true[/code] while at least two fingers are on the screen. The mouse that is
## emulated by the first finger should not move anything then.
func has_two_fingers() -> bool:
	return _presses.size() >= 2


## Returns [code]true[/code] while the fingers move a view, so that the events that some systems
## send for the same gesture do not move it twice.
func is_moving_view() -> bool:
	return _has_started


## Windows that are embedded in the main window get the events instead of it.
func _on_node_added(node: Node) -> void:
	if node is Window and node != get_tree().root:
		var callable := _on_window_input.bind(node)
		if not node.window_input.is_connected(callable):
			node.window_input.connect(callable)


func _on_window_input(event: InputEvent, window: Window) -> void:
	if (
		event is InputEventScreenTouch
		or event is InputEventScreenDrag
		or event is InputEventGesture
	):
		_handle(event.xformed_by(window.get_final_transform().affine_inverse()), window)


func _handle(event: InputEvent, viewport: Viewport) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event, viewport)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMagnifyGesture or event is InputEventPanGesture:
		if not _has_started:
			_is_moved_by_system = true


func _on_touch(event: InputEventScreenTouch, viewport: Viewport) -> void:
	if event.pressed:
		if _presses.is_empty():
			_press_time = _get_time()
			_moved = false
			_last_release_time = -1.0
			_tap_fingers = 0
			_tap_center = Vector2.ZERO
		_presses[event.index] = event.position
		_last[event.index] = event.position
		_viewports[event.index] = viewport
		_tap_fingers = _presses.size()
		if _tap_fingers >= 2:
			_cancel_active_stroke()
			if _tap_fingers == 2:
				second_finger_pressed.emit()
		if viewport != get_tree().root:
			_moved = true  # Taps are only for the main window.
		_tap_center = (_tap_center * (_tap_fingers - 1) + event.position) / _tap_fingers
	else:
		if not _presses.has(event.index):
			return
		if is_processing():
			_process(0.0)
		if event.position.distance_to(_presses[event.index]) > TAP_MOVE_LIMIT:
			_moved = true
		_presses.erase(event.index)
		_last.erase(event.index)
		_viewports.erase(event.index)
		_last_release_time = _get_time()

		if _presses.is_empty() and not event.canceled:
			_emit_tap_attempt()
	_update_pair()


func _emit_tap_attempt() -> void:
	var held := _get_time() - _press_time
	var quick_release := _last_release_time - _press_time <= TAP_RELEASE_WINDOW
	if not _moved and held <= TAP_TIME_LIMIT and quick_release:
		multi_tap.emit(_tap_fingers, _tap_center)


func _on_drag(event: InputEventScreenDrag) -> void:
	if not _presses.has(event.index):
		return
	_last[event.index] = event.position
	if event.position.distance_to(_presses[event.index]) > TAP_MOVE_LIMIT:
		_moved = true
	if event.index in _pair and is_instance_valid(_view):
		set_process(true)


## The first two of the fingers that are on the screen move the view.
func _update_pair() -> void:
	var pair := _presses.keys().slice(0, 2)
	if pair.size() < 2:
		pair.clear()
	if pair == _pair:
		return
	_pair.assign(pair)
	_has_started = false
	_is_moved_by_system = false
	_view = null
	if _pair.is_empty():
		return
	_pair_time = _get_time()
	_pair_start = [_last[_pair[0]], _last[_pair[1]]]
	_twist = 0.0
	_twist_start = NAN
	_last_angle = (_pair_start[1] - _pair_start[0]).angle()
	if _viewports[_pair[0]] == _viewports[_pair[1]]:
		_view = _find_view(_viewports[_pair[0]])


## Returns the view between the fingers. At least one of them has to touch it.
func _find_view(viewport: Viewport) -> Node:
	var center := (_pair_start[0] + _pair_start[1]) * 0.5
	for view in get_tree().get_nodes_in_group(VIEW_GROUP):
		var area: Control = view.get_touch_area()
		if area == null or not area.is_visible_in_tree() or area.get_viewport() != viewport:
			continue
		if (
			_is_inside(area, center)
			and _pair_start.any(func(at: Vector2): return _is_inside(area, at))
		):
			return view
	return null


func _is_inside(area: Control, point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, area.size).has_point(_to_local(area, point))


func _to_local(area: Control, point: Vector2) -> Vector2:
	return area.get_global_transform_with_canvas().affine_inverse() * point


func _update_view() -> void:
	if not is_instance_valid(_view) or _is_moved_by_system:
		return
	var area: Control = _view.get_touch_area()
	if area == null:
		return
	var from := _last[_pair[0]]
	var to := _last[_pair[1]]
	var center := _to_local(area, (from + to) * 0.5)
	var spread := maxf(from.distance_to(to), MIN_SPREAD)
	if from.distance_to(to) >= MIN_SPREAD:
		var angle := (to - from).angle()
		_twist += wrapf(angle - _last_angle, -PI, PI)
		_last_angle = angle
	if not _has_started:
		var distance := maxf(from.distance_to(_pair_start[0]), to.distance_to(_pair_start[1]))
		var is_tap_possible := _get_time() - _pair_time <= TAP_TIME_LIMIT
		if distance <= (TAP_MOVE_LIMIT if is_tap_possible else MOVE_DEADZONE):
			return
		_has_started = true
		_moved = true
		_start_spread = spread
		_view.start_touch(center)
	if is_nan(_twist_start) and absf(_twist) > TWIST_DEADZONE:
		_twist_start = _twist
	var rotation := 0.0 if is_nan(_twist_start) else _twist - _twist_start
	_view.move_touch(center, spread / _start_spread, rotation)


func _cancel_active_stroke() -> void:
	Tools.cancel_active_tool()


func _get_time() -> float:
	return Time.get_ticks_msec() / 1000.0
