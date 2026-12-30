extends BaseDrawTool
## Blurs the pixels that the brush passes over. Every pixel gets blurred once per stroke.

var _last_position := Vector2i(Vector2.INF)
## The standard deviation of the gaussian blur in pixels, like the one of CSS.
var _blur_amount := 1.0
var _kernel := PackedFloat32Array()
var _sources: Dictionary[Image, BlurSource] = {}
var _blurred: DrawMask  ## The pixels that have already been blurred during the current stroke.


## The state of an image from before the stroke started.
class BlurSource:
	var image := Image.new()
	var offset := Vector2i.ZERO  ## The position of the image inside of the canvas.
	var area := Rect2i()  ## The colors at the edges of this area get repeated outside of it.
	var kernel := PackedFloat32Array()
	## The results of the horizontal pass. The colors have premultiplied alpha.
	var _horizontal_cache: Dictionary[Vector2i, Color] = {}

	func _init(from: Image, _offset: Vector2i, _area: Rect2i, _kernel: PackedFloat32Array) -> void:
		image.copy_from(from)
		offset = _offset
		area = _area
		kernel = _kernel

	func get_blurred(pos: Vector2i) -> Color:
		var sum := Color(0)
		@warning_ignore("integer_division")
		var radius := kernel.size() / 2
		for i in kernel.size():
			var y := clampi(pos.y + i - radius, area.position.y, area.end.y - 1)
			sum += _get_horizontal(Vector2i(pos.x, y)) * kernel[i]
		if sum.a < 0.5 / 255.0:
			return Color(0)
		return Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, sum.a).clamp()

	func _get_horizontal(pos: Vector2i) -> Color:
		if _horizontal_cache.has(pos):
			return _horizontal_cache[pos]
		var sum := Color(0)
		@warning_ignore("integer_division")
		var radius := kernel.size() / 2
		for i in kernel.size():
			var x := clampi(pos.x + i - radius, area.position.x, area.end.x - 1)
			var local := Vector2i(x, pos.y) - offset
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(local):
				continue
			var color := image.get_pixelv(local)
			sum += (
				Color(color.r * color.a, color.g * color.a, color.b * color.a, color.a) * kernel[i]
			)
		_horizontal_cache[pos] = sum
		return sum


func _on_blur_amount_value_changed(value: float) -> void:
	_blur_amount = value
	update_config()
	save_config()


func get_config() -> Dictionary:
	var config := super.get_config()
	config["blur_amount"] = _blur_amount
	return config


func set_config(config: Dictionary) -> void:
	super.set_config(config)
	_blur_amount = config.get("blur_amount", _blur_amount)


func update_config() -> void:
	super.update_config()
	$BlurAmount.value = _blur_amount


func get_used_colors() -> Variant:
	return null


func update_brush() -> void:
	super()
	$ColorInterpolation.visible = false


func draw_start(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_start(pos)
	Global.transform_content_confirmed.emit()
	prepare_undo()
	update_mask(true)
	_drawer.reset()
	_kernel = _create_kernel(_blur_amount)
	_sources.clear()
	_blurred = null
	_prepare_tool()
	_blur([pos])
	_last_position = pos


func draw_move(pos_i: Vector2i) -> void:
	var pos := Vector2i(snap_position(_get_stabilized_position(pos_i)))
	super.draw_move(pos)
	if _last_position == Vector2i(Vector2.INF) or pos == _last_position:
		return
	_prepare_tool()
	var points := Geometry2D.bresenham_line(_last_position, pos)
	points.pop_front()
	_blur(points)
	_last_position = pos


func draw_end(pos: Vector2i) -> void:
	commit_undo()
	_last_position = Vector2i(Vector2.INF)
	_sources.clear()
	super.draw_end(pos)


func cancel_tool() -> void:
	super()
	_last_position = Vector2i(Vector2.INF)
	_sources.clear()


func _blur(points: Array[Vector2i]) -> void:
	Global.canvas.sprite_changed_this_frame = true
	if _can_skip_blurred():
		var canvas_rect := Rect2i(Vector2i.ZERO, _stroke_project.size)
		var mask := BrushPainter.create_mask(points, _painter.get_brush(), canvas_rect)
		if _blurred == null:
			_blurred = DrawMask.new(canvas_rect)
		mask.remove_mask(_blurred)
		_blurred.add_mask(mask)
		for coord in mask.get_points():
			_set_pixel_no_cache(coord)
		return
	var coords: Dictionary[Vector2i, bool] = {}
	for point in points:
		for coord in _draw_tool(point, false):
			coords[Vector2i(coord)] = true
	for coord in coords:
		_set_pixel_no_cache(coord)


## The result does not depend on what has been drawn during the stroke, so blurring a pixel again
## changes nothing. The exceptions are options that draw at other pixels, or only at some of them.
func _can_skip_blurred() -> bool:
	if _stroke_project == null or _brush_density < 100 or Tools.is_placing_tiles():
		return false
	if _stroke_project.has_selection and SelectionNode.flag_tilemode:
		return false
	return _stroke_project.tiles.mode == Tiles.MODE.NONE


func _drawer_set_pixel(
	pos: Vector2i, images: Dictionary[Image, Variant], ignore_mirroring := false
) -> void:
	var positions: Array[Vector2i] = [pos]
	if not ignore_mirroring:
		for mirrored in Tools.get_mirrored_positions(pos, _stroke_project):
			if _stroke_project.can_pixel_get_drawn(mirrored):
				positions.append(mirrored)
	for image in images:
		var cel := images[image] as PixelCel
		if not _sources.has(image):
			var offset := cel.offset if cel else Vector2i.ZERO
			var area := Rect2i(Vector2i.ZERO, _stroke_project.size if cel else image.get_size())
			_sources[image] = BlurSource.new(image, offset, area, _kernel)
		for position in positions:
			_blur_pixel(image, cel, position)


func _blur_pixel(image: ImageExtended, cel: PixelCel, pos: Vector2i) -> void:
	if Tools.hidden_area_lock.is_hidden(cel, pos) or not Tools.dithering.is_drawn(pos):
		return
	var color := _sources[image].get_blurred(pos)
	var local_pos := pos - cel.offset if cel else pos
	var is_inside := Rect2i(Vector2i.ZERO, image.get_size()).has_point(local_pos)
	if not is_inside and (is_zero_approx(color.a) or Tools.alpha_locked):
		return
	if cel:
		local_pos = cel.ensure_canvas_point_in_bounds(pos)
	if Tools.alpha_locked:
		var old_alpha := image.get_pixelv(local_pos).a
		if is_zero_approx(old_alpha):
			return
		color.a = old_alpha
	image.set_pixelv_custom(local_pos, color)


func _create_kernel(deviation: float) -> PackedFloat32Array:
	var kernel := PackedFloat32Array()
	var radius := ceili(deviation * 3.0)
	var sum := 0.0
	for i in range(-radius, radius + 1):
		var weight := 1.0 if radius == 0 else exp(-(i * i) / (2.0 * deviation * deviation))
		kernel.append(weight)
		sum += weight
	for i in kernel.size():
		kernel[i] /= sum
	return kernel
