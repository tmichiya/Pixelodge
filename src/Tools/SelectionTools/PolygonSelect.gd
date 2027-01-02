extends LassoSelectionTool

var _last_position := Vector2i(Vector2.INF)
var _ready_to_apply := false


func _init() -> void:
	# To prevent tool from remaining active when switching projects
	Global.project_about_to_switch.connect(_clear)


func _input(event: InputEvent) -> void:
	if _move:
		return
	if event is InputEventMouseMotion:
		_last_position = Global.canvas.current_pixel.floor()
	elif event is InputEventMouseButton:
		if event.double_click and event.button_index == tool_slot.button and _draw_points:
			$DoubleClickTimer.start()
			_draw_points.append_array(Geometry2D.bresenham_line(_draw_points[-1], _draw_points[0]))
			_ready_to_apply = true
			apply_selection(Vector2i.ZERO)  # Argument doesn't matter
	else:
		if event.is_action_pressed("transformation_cancel") and _ongoing_selection:
			_clear()


func draw_start(pos: Vector2i) -> void:
	if !$DoubleClickTimer.is_stopped():
		_is_drag_ignored = true
		return
	pos = snap_position(pos)
	super.draw_start(pos)
	if !_move and !_draw_points and not _is_drag_ignored:
		# NOTE: We need the quick tools to be disabled, while we are adding control points
		Tools.active_multi_state_tools += 1
		_ongoing_selection = true
		_draw_points.append(pos)
		_last_position = pos


func draw_move(pos: Vector2i) -> void:
	if _should_ignore_drag():
		return
	pos = snap_position(pos)
	super.draw_move(pos)


func draw_end(pos: Vector2i) -> void:
	if _end_ignored_drag():
		return
	pos = snap_position(pos)
	if !_move and _draw_points:
		if _draw_points.size() > 1 or _draw_points[-1] != pos:
			_draw_points.append_array(Geometry2D.bresenham_line(_draw_points[-1], pos))
		if pos == _draw_points[0] and _draw_points.size() > 1:
			_ready_to_apply = true

	super.draw_end(pos)


## Keeps the previous points of the polygon, unless the current drag added the first one.
func cancel_tool() -> void:
	super()
	if _draw_points.size() <= 1:
		_clear()


func draw_preview() -> void:
	if _ongoing_selection and !_move:
		_show_preview(Geometry2D.bresenham_line(_draw_points[-1], _last_position))
		var circle_radius := Vector2.ONE * (10.0 / Global.camera.zoom.x)
		if _last_position == _draw_points[0] and _draw_points.size() > 1:
			var canvas := Global.canvas.previews
			draw_empty_circle(
				canvas, Vector2(_draw_points[0]) + Vector2.ONE * 0.5, circle_radius, Color.BLACK
			)


func apply_selection(pos: Vector2i) -> void:
	super.apply_selection(pos)
	if !_ready_to_apply:
		return
	_apply_points()
	_clear()


func _clear() -> void:
	if _ongoing_selection:
		_ongoing_selection = false
		Tools.active_multi_state_tools -= 1
	_clear_preview()
	_draw_points.clear()
	_ready_to_apply = false
	Global.canvas.previews.queue_redraw()


# Thanks to
# https://www.reddit.com/r/godot/comments/3ktq39/drawing_empty_circles_and_curves/cv0f4eo/
func draw_empty_circle(
	canvas: CanvasItem, circle_center: Vector2, circle_radius: Vector2, color: Color
) -> void:
	var draw_counter := 1
	var line_origin := Vector2()
	var line_end := Vector2()
	line_origin = circle_radius + circle_center

	while draw_counter <= 360:
		line_end = circle_radius.rotated(deg_to_rad(draw_counter)) + circle_center
		canvas.draw_line(line_origin, line_end, color)
		draw_counter += 1
		line_origin = line_end

	line_end = circle_radius.rotated(TAU) + circle_center
	canvas.draw_line(line_origin, line_end, color)


func _exit_tree() -> void:
	_clear()
	super()
