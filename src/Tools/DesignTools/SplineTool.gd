extends "res://src/Tools/DesignTools/CurveTool.gd"
## Draws a smooth curve that passes through all of the points that have been clicked.

var _remove_corners := false


func _on_remove_corners_toggled(toggled_on: bool) -> void:
	_remove_corners = toggled_on
	update_config()
	save_config()


func get_config() -> Dictionary:
	var config := super.get_config()
	config["remove_corners"] = _remove_corners
	return config


func set_config(config: Dictionary) -> void:
	super.set_config(config)
	_bezier_mode = Bezier.CHAINED
	_remove_corners = config.get("remove_corners", _remove_corners)


func update_config() -> void:
	super.update_config()
	$RemoveCorners.button_pressed = _remove_corners


## The point that was just added follows the mouse until the button gets released.
func draw_move(pos: Vector2i) -> void:
	if not _drawing:
		return
	pos = snap_position(pos)
	_curve.set_point_position(_curve.point_count - 1, Vector2(pos) + Vector2(0.5, 0.5))


## Removes the last added point.
func handle_opposite_click() -> bool:
	if not _drawing:
		return false
	_curve.remove_point(_curve.point_count - 1)
	if _curve.point_count == 0:
		bezier_option_button.disabled = false
		_clear()
	return true


func _bezier() -> Array[Vector2i]:
	var positions := PackedVector2Array()
	for i in _curve.point_count:
		var point := _curve.get_point_position(i)
		if positions.is_empty() or not positions[-1].is_equal_approx(point):
			positions.append(point)
	# When the curve is being confirmed, the mouse is already on top of the last point.
	var mouse := Vector2(snap_position(Global.canvas.current_pixel.floor())) + Vector2(0.5, 0.5)
	if $DoubleClickTimer.is_stopped() and Tools.active_button != tool_slot.button:
		if positions.is_empty() or not positions[-1].is_equal_approx(mouse):
			positions.append(mouse)
	var pixels: Array[Vector2i] = []
	if positions.size() == 1:
		pixels.append(Vector2i(positions[0].floor()))
		return pixels
	var points := _create_spline(positions).get_baked_points()
	for i in points.size() - 1:
		for pixel in Geometry2D.bresenham_line(points[i].floor(), points[i + 1].floor()):
			if pixels.is_empty() or pixels[-1] != pixel:
				pixels.append(pixel)
	if _remove_corners:
		_remove_corner_pixels(pixels)
	return pixels


## Returns a curve that passes through [param positions]. The direction of the curve at a point is
## parallel to the line between its neighbors, and the handles are a third of each segment.
func _create_spline(positions: PackedVector2Array) -> Curve2D:
	var spline := Curve2D.new()
	spline.bake_interval = 1.0
	var last := positions.size() - 1
	for i in positions.size():
		var handle_in := Vector2.ZERO
		var handle_out := Vector2.ZERO
		if i > 0 and i < last:
			var to_previous := positions[i].distance_to(positions[i - 1])
			var to_next := positions[i].distance_to(positions[i + 1])
			# Closer neighbors affect the direction more, which is what makes the curve rounder.
			var direction := (
				(
					(positions[i] - positions[i - 1]) / to_previous * to_next
					+ (positions[i + 1] - positions[i]) / to_next * to_previous
				)
				. normalized()
			)
			handle_in = -direction * to_previous / 3.0
			handle_out = direction * to_next / 3.0
		spline.add_point(positions[i], handle_in, handle_out)
	if last >= 2:
		# Make the ends bend towards the handles of their neighbors, instead of being straight.
		var first_target := positions[1] + spline.get_point_in(1)
		spline.set_point_out(0, (first_target - positions[0]) / 2.0)
		var last_target := positions[last - 1] + spline.get_point_out(last - 1)
		spline.set_point_in(last, (last_target - positions[last]) / 2.0)
	return spline


## Removes the pixels that make the line look jagged, by turning horizontal or vertical steps
## into diagonal ones.
func _remove_corner_pixels(pixels: Array[Vector2i]) -> void:
	var i := 1
	while i < pixels.size() - 1:
		var difference := (pixels[i + 1] - pixels[i - 1]).abs()
		if difference == Vector2i.ONE:
			pixels.remove_at(i)
		i += 1
