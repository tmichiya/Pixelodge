extends BaseDrawTool

var _start := Vector2i.ZERO
var _offset := Vector2i.ZERO
var _dest := Vector2i.ZERO
var _fill_inside := false
var _drawing := false
var _displace_origin := false


func _init() -> void:
	_drawer.color_op = Drawer.ColorOp.new()
	update_indicator()


func update_indicator() -> void:
	var indicator := BitMap.new()
	var rect := _get_result_rect(_start, _dest)
	var points := _get_points(Vector2i.ZERO, rect.size)
	var t_offset := _brush_size - 1
	var t_offsetv := Vector2i(t_offset, t_offset)
	indicator.create(rect.size + t_offsetv)
	for point in points:
		indicator.set_bitv(point, 1)

	_indicator = indicator
	_polylines = _create_polylines(_indicator)


func _on_FillCheckbox_toggled(button_pressed: bool) -> void:
	_fill_inside = button_pressed
	update_config()
	save_config()


func set_fill_inside(fill_inside: bool) -> void:
	_on_FillCheckbox_toggled(fill_inside)


func get_config() -> Dictionary:
	var config := super()
	config["fill_inside"] = _fill_inside
	return config


func set_config(config: Dictionary) -> void:
	super(config)
	_fill_inside = config.get("fill_inside", _fill_inside)


func update_config() -> void:
	super()
	$FillCheckbox.button_pressed = _fill_inside


func _get_shape_points(_pos: Vector2i, _size: Vector2i) -> Array[Vector2i]:
	return []


## Returns the area inside of the outline that is returned by [method _get_shape_points],
## as a list of rectangles. They may also include the outline.
func _get_shape_filling(_pos: Vector2i, _size: Vector2i) -> Array[Rect2i]:
	return []


## Returns [code]true[/code] if every pixel of the filled shape that is next to another pixel
## outside of it is a part of [method _get_shape_points].
func _has_closed_outline() -> bool:
	return true


func _get_shape_points_filled(_pos: Vector2i, _size: Vector2i) -> Array[Vector2i]:
	return []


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

	_start = pos
	_offset = pos
	_dest = pos
	_drawing = true


func draw_move(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_move(pos)

	if _drawing:
		if _displace_origin:
			_start += pos - _offset
		_dest = pos
		_offset = pos
		_set_cursor_text(_get_result_rect(_start, pos))


func draw_end(pos: Vector2i) -> void:
	pos = snap_position(pos)

	if _drawing:
		_draw_shape(_start, pos)
		_reset_tool()
	super.draw_end(pos)


func cancel_tool() -> void:
	super()
	_reset_tool()


func _reset_tool() -> void:
	_start = Vector2i.ZERO
	_dest = Vector2i.ZERO
	_drawing = false
	_clear_preview()
	_displace_origin = false
	cursor_text = ""


func draw_preview() -> void:
	if not _drawing:
		return
	var rect := _get_result_rect(_start, _dest)
	if _is_preview_outdated([rect, get_config()]):
		_show_preview(_get_shape_mask(rect, _get_preview_area()))


func _draw_shape(origin: Vector2i, dest: Vector2i) -> void:
	var rect := _get_result_rect(origin, dest)
	prepare_undo()
	_prepare_tool()
	if _painter.can_draw_mask():
		_painter.draw_mask(_get_shape_mask(rect, _painter.get_drawable_area()))
	else:
		for point in get_coords_to_draw(_get_points(rect.position, rect.size)):
			_set_pixel(point)
	commit_undo("Draw Shape")


## Returns the pixels of the shape that are inside of [param area].
func _get_shape_mask(rect: Rect2i, area: Rect2i) -> DrawMask:
	var filling: Array[Rect2i] = []
	if _fill_inside:
		filling = _get_shape_filling(rect.position, rect.size)
	var outline := _get_shape_points(rect.position, rect.size)
	return _painter.create_shape_mask(outline, filling, area, _has_closed_outline())


## Given an origin point and destination point, returns a rect representing
## where the shape will be drawn and what is its size
func _get_result_rect(origin: Vector2i, dest: Vector2i) -> Rect2i:
	if _is_drawn_from_center():
		return _get_centered_rect(origin, dest)
	var corners := Tools.edit_unit.expand(origin, dest)
	origin = corners[0]
	dest = corners[1]
	var rect := Rect2i()
	# Make rect 1:1
	if Input.is_action_pressed(&"shape_perfect"):
		var square_size := mini(absi(origin.x - dest.x), absi(origin.y - dest.y))
		rect.position.x = origin.x if origin.x < dest.x else origin.x - square_size
		rect.position.y = origin.y if origin.y < dest.y else origin.y - square_size
		rect.size = Vector2i(square_size, square_size)
	# Get the rect without any modifications
	else:
		rect.position = Vector2i(mini(origin.x, dest.x), mini(origin.y, dest.y))
		rect.size = (origin - dest).abs()

	rect.size += Vector2i.ONE

	return rect


## The key changes to the other way of drawing while it is held.
func _is_drawn_from_center() -> bool:
	return Tools.draw_from_center != Input.is_action_pressed(&"shape_center")


## Returns a rect that reaches from [param dest] equally far to the other side of [param origin].
## With an edit unit, the center is the whole block that contains the origin.
func _get_centered_rect(origin: Vector2i, dest: Vector2i) -> Rect2i:
	var center := Tools.edit_unit.expand(origin, origin)
	var corners := Tools.edit_unit.expand(origin, dest)
	var center_size := center[1] - center[0] + Vector2i.ONE
	var shape_size := (corners[1] - corners[0]).abs() * 2 + Vector2i.ONE * 2 - center_size
	if Input.is_action_pressed(&"shape_perfect"):
		var square_size := maxi(shape_size.x, shape_size.y)
		shape_size = Vector2i(square_size, square_size)
	return Rect2i(center[0] - (shape_size - center_size) / 2, shape_size)


func _get_points(pos: Vector2i, shape_size: Vector2i) -> Array[Vector2i]:
	if _fill_inside:
		return _get_shape_points_filled(pos, shape_size)
	return _get_shape_points(pos, shape_size)


func _set_cursor_text(rect: Rect2i) -> void:
	var parts: PackedStringArray = [
		"⇱ %s, %s" % [rect.position.x, rect.position.y],
		"⇲ %s, %s" % [rect.end.x - 1, rect.end.y - 1],
		"(%s×%s)" % [rect.size.x, rect.size.y],
	]
	cursor_text = "  ".join(parts)
