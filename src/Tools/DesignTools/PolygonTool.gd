extends "res://src/Tools/BaseShapeDrawer.gd"
## Draws a polygon from the points that are clicked.
##
## A double click or a click on the first point finishes the polygon, and the other mouse button
## removes the last point.

var _points: Array[Vector2i] = []
var _close_shape := true  ## If [code]true[/code], the last point is connected to the first one.

@onready var _double_click_timer: Timer = $DoubleClickTimer


func _init() -> void:
	# To prevent the tool from remaining active when switching projects.
	Global.project_about_to_switch.connect(_reset_tool)


func update_indicator() -> void:
	_indicator = BitMap.new()
	_indicator.create(Vector2i.ONE)
	_indicator.set_bit(0, 0, true)
	_polylines = _create_polylines(_indicator)


func get_config() -> Dictionary:
	var config := super()
	config["close_shape"] = _close_shape
	return config


func set_config(config: Dictionary) -> void:
	super(config)
	_close_shape = config.get("close_shape", _close_shape)


func update_config() -> void:
	super()
	$CloseCheckbox.set_pressed_no_signal(_close_shape or _fill_inside)
	$CloseCheckbox.disabled = _fill_inside


func _on_close_checkbox_toggled(toggled_on: bool) -> void:
	_close_shape = toggled_on
	update_config()
	save_config()


func _input(event: InputEvent) -> void:
	if not _drawing:
		super(event)
		return
	if event is InputEventMouseMotion:
		_dest = _get_next_point(Vector2i(Global.canvas.current_pixel.floor()))
	elif event is InputEventMouseButton:
		if event.double_click and event.button_index == tool_slot.button and Global.can_draw:
			_double_click_timer.start()
			_finish()
	elif event.is_action_pressed(&"transformation_cancel"):
		_reset_tool()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"transformation_confirm"):
		_finish()
		get_viewport().set_input_as_handled()


func draw_start(pos: Vector2i) -> void:
	if not _double_click_timer.is_stopped():
		return
	if _drawing:
		_dest = _get_next_point(pos)
		return
	super(pos)
	# The quick tools can not be used while points are being added.
	Tools.active_multi_state_tools += 1
	_points = [_start]


func draw_move(pos: Vector2i) -> void:
	if _drawing:
		_dest = _get_next_point(pos)


func draw_end(pos: Vector2i) -> void:
	if not _drawing:
		super(pos)
		return
	var point := _get_next_point(pos)
	_dest = point
	if point == _points[0] and _points.size() > 1:
		_finish()
	elif point != _points[-1]:
		_points.append(point)


## Keeps the points that have been added before the current drag.
func cancel_tool() -> void:
	if _points.size() <= 1:
		super()


## Removes the last point, or cancels the polygon if there is no other one.
func handle_opposite_click() -> bool:
	if not _drawing:
		return false
	_points.pop_back()
	if _points.is_empty():
		_reset_tool()
	return true


func draw_preview() -> void:
	if not _drawing:
		return
	var points := _points.duplicate()
	points.append(_dest)
	if _is_preview_outdated([points]):
		var outline := _get_outline(points, false)
		_show_preview(_painter.create_shape_mask(outline, [], _get_preview_area()))


## Returns where a click at [param pos] adds a point.
func _get_next_point(pos: Vector2i) -> Vector2i:
	pos = snap_position(pos)
	if _points.is_empty() or not Input.is_action_pressed(&"shape_perfect"):
		return pos
	# Only allow multiples of 45 degrees.
	var difference := pos - _points[-1]
	var length := maxi(absi(difference.x), absi(difference.y))
	var direction := Vector2.from_angle(snappedf(Vector2(difference).angle(), PI / 4))
	return _points[-1] + Vector2i(direction.round()) * length


func _finish() -> void:
	var points := _points.duplicate()
	_reset_tool()
	var outline := _get_outline(points, _close_shape or _fill_inside)
	var filling: Array[Rect2i] = []
	if _fill_inside:
		filling = _get_filling(points)
	prepare_undo()
	_prepare_tool()
	if _painter.can_draw_mask():
		_painter.draw_mask(
			_painter.create_shape_mask(outline, filling, _painter.get_drawable_area())
		)
	else:
		for coord in get_coords_to_draw(_get_filled(outline, filling)):
			_set_pixel(coord)
	commit_undo("Draw Shape")


func _reset_tool() -> void:
	if _drawing:
		Tools.active_multi_state_tools -= 1
		Global.current_project.can_undo = true
		is_moving = false
	_points.clear()
	super()


## Returns the pixels of the lines between the points, without duplicates.
func _get_outline(points: Array[Vector2i], is_closed: bool) -> Array[Vector2i]:
	var pixels: Dictionary[Vector2i, bool] = {points[0]: true}
	for i in range(1, points.size()):
		for pixel in Geometry2D.bresenham_line(points[i - 1], points[i]):
			pixels[pixel] = true
	if is_closed:
		for pixel in Geometry2D.bresenham_line(points[-1], points[0]):
			pixels[pixel] = true
	return pixels.keys()


## Returns the [param outline] together with all of the pixels of [param filling].
func _get_filled(outline: Array[Vector2i], filling: Array[Rect2i]) -> Array[Vector2i]:
	var pixels: Dictionary[Vector2i, bool] = {}
	for pixel in outline:
		pixels[pixel] = true
	for area in filling:
		for x in range(area.position.x, area.end.x):
			pixels[Vector2i(x, area.position.y)] = true
	return pixels.keys()


## Returns the area between the lines, as rectangles with a height of one pixel.
## The areas that the lines enclose an even number of times stay empty.
func _get_filling(points: Array[Vector2i]) -> Array[Rect2i]:
	var filling: Array[Rect2i] = []
	var top := points[0].y
	var bottom := points[0].y
	for point in points:
		top = mini(top, point.y)
		bottom = maxi(bottom, point.y)
	for y in range(top, bottom + 1):
		var crossings := PackedFloat32Array()
		for i in points.size():
			var a := points[i - 1]
			var b := points[i]
			if (a.y <= y) != (b.y <= y):
				crossings.append(a.x + float(y - a.y) * (b.x - a.x) / (b.y - a.y))
		crossings.sort()
		for i in range(0, crossings.size() - 1, 2):
			var start := ceili(crossings[i])
			var end := floori(crossings[i + 1]) + 1
			if end > start:
				filling.append(Rect2i(start, y, end - start, 1))
	return filling


func _exit_tree() -> void:
	_reset_tool()
	super()
