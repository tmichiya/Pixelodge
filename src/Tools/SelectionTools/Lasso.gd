extends LassoSelectionTool

var _last_position := Vector2.INF


func draw_start(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_start(pos)
	if !_move and not _is_drag_ignored:
		_draw_points.append(pos)
		_last_position = pos


func draw_move(pos_i: Vector2i) -> void:
	if _should_ignore_drag():
		return
	var pos := _get_stabilized_position(pos_i)
	pos = snap_position(pos)
	super.draw_move(pos)
	if !_move:
		_draw_points.append_array(Geometry2D.bresenham_line(_last_position, pos))
		_last_position = pos
		_draw_points.append(Vector2i(pos))
		_offset = pos


func draw_end(pos: Vector2i) -> void:
	if _end_ignored_drag():
		return
	pos = snap_position(pos)
	super.draw_end(pos)


func cancel_tool() -> void:
	super()
	_reset_tool()


func _reset_tool() -> void:
	_draw_points.clear()
	_last_position = Vector2.INF
	_clear_preview()


func draw_preview() -> void:
	if _last_position != Vector2.INF and !_move:
		_show_preview()


func apply_selection(_position) -> void:
	super.apply_selection(_position)
	_apply_points()
	_reset_tool()
