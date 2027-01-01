extends BaseDrawTool

var _original_pos := Vector2i.ZERO
var _start := Vector2i.ZERO
var _offset := Vector2i.ZERO
var _dest := Vector2i.ZERO
var _drawing := false
var _displace_origin := false


func _init() -> void:
	_supports_even_lines = true
	_drawer.color_op = Drawer.ColorOp.new()
	update_indicator()


func update_indicator() -> void:
	var bitmap := BitMap.new()
	bitmap.create(Vector2i.ONE)
	bitmap.set_bit_rect(Rect2i(Vector2i.ZERO, Vector2i.ONE), true)
	_indicator = bitmap
	_polylines = _create_polylines(_indicator)


func get_config() -> Dictionary:
	var config := super.get_config()
	return config


func set_config(config: Dictionary) -> void:
	super.set_config(config)


func _input(event: InputEvent) -> void:
	if _drawing:
		if event.is_action_pressed("shape_displace"):
			_displace_origin = true
			get_viewport().set_input_as_handled()
		elif event.is_action_released("shape_displace"):
			_displace_origin = false
			get_viewport().set_input_as_handled()
	else:
		super(event)


func draw_start(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_start(pos)

	Global.transform_content_confirmed.emit()
	update_mask()

	_original_pos = pos
	_start = pos
	_offset = pos
	_dest = pos
	_drawing = true
	_is_line_even = false


func draw_move(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_move(pos)

	if _drawing:
		if _displace_origin:
			_original_pos += pos - _offset
		_offset = pos
		_is_line_even = Tools.straight_line_mode
		if _is_line_even:
			var step := 22.5 if Input.is_action_pressed("shape_perfect") else 0.0
			var ends := EvenLine.find_ends(
				_original_pos, pos, step, Tools.edit_unit, Tools.is_drawing_from_center()
			)
			_start = ends[0]
			_dest = ends[1]
			cursor_text = _get_angle_text(EvenLine.get_angle(_start, _dest))
			return
		var d := _line_angle_constraint(_original_pos, pos)
		_dest = d.position

		var corners: Array[Vector2i]
		if Tools.is_drawing_from_center():
			corners = Tools.edit_unit.expand_line_from_center(_original_pos, _dest)
		else:
			corners = Tools.edit_unit.expand(_original_pos, _dest, true)
		_start = corners[0]
		_dest = corners[1]
		cursor_text = d.text


func draw_end(pos: Vector2i) -> void:
	pos = snap_position(pos)

	if _drawing:
		_draw_shape()
		_reset_tool()
	super.draw_end(pos)


func cancel_tool() -> void:
	super()
	_reset_tool()


func _reset_tool() -> void:
	_original_pos = Vector2.ZERO
	_start = Vector2.ZERO
	_dest = Vector2.ZERO
	_drawing = false
	_clear_preview()
	_displace_origin = false
	cursor_text = ""


func draw_preview() -> void:
	if not _drawing:
		return
	if _is_preview_outdated([_start, _dest, _is_line_even]):
		var points := _get_line_points(_start, _dest)
		_show_preview(_painter.create_shape_mask(points, [], _get_preview_area()))


func _draw_shape() -> void:
	var points := _get_line_points(_start, _dest)
	prepare_undo()
	_prepare_tool()
	if not _painter.draw_points(points):
		for point in get_coords_to_draw(points):
			_set_pixel(point)

	commit_undo("Draw Shape")


func _line_angle_constraint(start: Vector2, end: Vector2) -> Dictionary:
	var result := {}
	var angle := rad_to_deg(start.angle_to_point(end))
	var distance := start.distance_to(end)
	if Input.is_action_pressed("shape_perfect"):
		angle = snappedf(angle, 22.5)
		if step_decimals(angle) != 0:
			var diff := end - start
			var v := Vector2(2, 1) if absf(diff.x) > absf(diff.y) else Vector2(1, 2)
			var p := diff.project(diff.sign() * v).abs().round()
			var f := p.y if absf(diff.x) > absf(diff.y) else p.x
			end = start + diff.sign() * v * f - diff.sign()
			angle = rad_to_deg(atan2(signi(diff.y) * v.y, signi(diff.x) * v.x))
		else:
			end = start + Vector2.RIGHT.rotated(deg_to_rad(angle)) * distance
	angle *= -1
	angle += 360 if angle < 0 else 0
	result.text = str(snappedf(angle, 0.01)) + "°"
	result.position = end.round()
	return result
