extends BaseDrawTool
## Randomly scatters single pixels inside of the area of the brush.

var _last_position := Vector2i(Vector2.INF)
## The percentage of the pixels that get filled in the area that the brush passes over.
var _probability := 10


func _init() -> void:
	_drawer.color_op = PenEffectOp.new()


func _on_probability_value_changed(value: float) -> void:
	_probability = int(value)
	update_config()
	save_config()


func get_config() -> Dictionary:
	var config := super.get_config()
	config["probability"] = _probability
	return config


func set_config(config: Dictionary) -> void:
	super.set_config(config)
	_probability = config.get("probability", _probability)


func update_config() -> void:
	super.update_config()
	$Probability.value = _probability


func update_brush() -> void:
	super()
	# The brush only defines the area, so these options have no effect.
	$DensityValueSlider.visible = false
	$ColorInterpolation.visible = false


func draw_start(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_start(pos)
	Global.transform_content_confirmed.emit()
	prepare_undo()
	update_mask(true)
	_drawer.reset()
	_prepare_tool()
	_scatter([pos], _probability / 100.0)
	_last_position = pos


func draw_move(pos_i: Vector2i) -> void:
	var pos := Vector2i(snap_position(_get_stabilized_position(pos_i)))
	super.draw_move(pos)
	if _last_position == Vector2i(Vector2.INF) or pos == _last_position:
		return
	_prepare_tool()
	var points := Geometry2D.bresenham_line(_last_position, pos)
	points.pop_front()
	# Every pixel gets covered by the brush about as many times as its size while dragging,
	# so lower the probability in order to have the requested amount in the end.
	var brush_length := maxf(_get_brush_length(), 1.0)
	_scatter(points, 1.0 - pow(1.0 - _probability / 100.0, 1.0 / brush_length))
	_last_position = pos


func draw_end(pos: Vector2i) -> void:
	commit_undo()
	_last_position = Vector2i(Vector2.INF)
	super.draw_end(pos)


func cancel_tool() -> void:
	super()
	_last_position = Vector2i(Vector2.INF)


func _get_brush_length() -> float:
	if is_image_brush():
		return (_brush_image.get_width() + _brush_image.get_height()) / 2.0
	return _brush_size_dynamics


func _scatter(points: Array[Vector2i], probability: float) -> void:
	for point in points:
		for coord in _draw_tool(point, false):
			if randf() < probability:
				_set_pixel_no_cache(coord)
	Global.canvas.sprite_changed_this_frame = true
