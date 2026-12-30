class_name AnimationPreviewView
extends Control
## Shows a texture, which can be zoomed, moved, flipped, rotated and tiled.

signal zoom_changed

## The smaller levels are for textures that are larger than the panel.
const ZOOM_LEVELS: PackedFloat32Array = [
	0.05, 0.1, 0.25, 0.5, 0.75, 1, 2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 48, 64
]

var texture: Texture2D:
	set(value):
		if value != texture:
			texture = value
			queue_redraw()
## The size of the animation in pixels.
var texture_size := Vector2i.ONE:
	set(value):
		value = value.maxi(1)
		if value != texture_size:
			texture_size = value
			_on_shape_changed()
var flip_h := false:
	set(value):
		flip_h = value
		queue_redraw()
var flip_v := false:
	set(value):
		flip_v = value
		queue_redraw()
var quarter_turns := 0:  ## How often the picture is rotated clockwise by 90 degrees.
	set(value):
		quarter_turns = posmod(value, 4)
		_on_shape_changed()
var tile_h := false:  ## Repeats the picture to the left and to the right.
	set(value):
		tile_h = value
		queue_redraw()
var tile_v := false:
	set(value):
		tile_v = value
		queue_redraw()
var has_checker := true:
	set(value):
		has_checker = value
		queue_redraw()
var background_color := Color.BLACK:
	set(value):
		background_color = value
		queue_redraw()
var zoom := 1.0
## The position of the center of the picture, relative to the center of this control.
var offset := Vector2.ZERO

var _is_fitted := true
var _is_panning := false
var _checker_texture := ImageTexture.new()
var _touch_zoom := 1.0  ## The zoom before the fingers moved.
var _touch_point := Vector2.ZERO  ## What stays between the fingers, relative to the center.


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	custom_minimum_size = Vector2(80, 80)
	resized.connect(_on_shape_changed)
	add_to_group(TouchGestures.VIEW_GROUP)
	TouchGestures.second_finger_pressed.connect(func(): _is_panning = false)


func _draw() -> void:
	var picture_area := get_picture_area()
	var area := picture_area
	# The empty rows and columns of a tiled picture also have a background.
	if tile_h:
		area.position.x = 0
		area.size.x = size.x
	if tile_v:
		area.position.y = 0
		area.size.y = size.y
	if has_checker:
		_draw_checker(area, picture_area.position)
	else:
		draw_rect(area, background_color)
	if texture == null:
		return
	var picture_transform := _get_picture_transform()
	var visible_area := area.intersection(Rect2(Vector2.ZERO, size))
	if not visible_area.has_area():
		return
	var first := Vector2i.ZERO
	var last := Vector2i.ZERO
	var visible_pixels := (picture_transform.affine_inverse() * visible_area).abs()
	for axis in 2:
		var is_tiled := tile_h if (axis == 0) == (quarter_turns % 2 == 0) else tile_v
		if is_tiled:
			first[axis] = floori(visible_pixels.position[axis] / texture_size[axis])
			last[axis] = ceili(visible_pixels.end[axis] / texture_size[axis]) - 1
	draw_set_transform_matrix(picture_transform)
	var tiled_area := Rect2(first * texture_size, (last - first + Vector2i.ONE) * texture_size)
	if first == last:
		draw_texture_rect(texture, tiled_area, false)
	else:
		draw_texture_rect_region(
			texture,
			tiled_area,
			Rect2(Vector2.ZERO, tiled_area.size / Vector2(texture_size) * texture.get_size())
		)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
			_is_panning = event.pressed
			mouse_default_cursor_shape = CURSOR_DRAG if _is_panning else CURSOR_ARROW
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(event.position, 1)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(event.position, -1)
			accept_event()
	elif event is InputEventMouseMotion and _is_panning:
		_is_fitted = false
		offset += event.relative
		queue_redraw()
	elif event is InputEventMagnifyGesture and not TouchGestures.is_moving_view():
		zoom_at(event.position, signf(event.factor - 1))
		accept_event()


## Shows the whole picture as large as possible, even after the size of the panel changes.
func fit() -> void:
	_is_fitted = true
	var picture_size := _get_rotated_size()
	var ratio := size / picture_size
	var new_zoom := minf(ratio.x, ratio.y)
	# Pixels only have the same size at whole numbers.
	if new_zoom >= 1:
		new_zoom = floorf(new_zoom)
	zoom = clampf(new_zoom, ZOOM_LEVELS[0], ZOOM_LEVELS[-1])
	offset = Vector2.ZERO
	zoom_changed.emit()
	queue_redraw()


## Zooms in if [param direction] is 1, or out if it is -1,
## without moving the pixel at [param point].
func zoom_at(point: Vector2, direction: int) -> void:
	var new_zoom := zoom
	if direction > 0:
		for level in ZOOM_LEVELS:
			if level > zoom + 0.001:
				new_zoom = level
				break
	else:
		for level in ZOOM_LEVELS:
			if level < zoom - 0.001:
				new_zoom = level
	_is_fitted = false
	var distance := point - size / 2
	offset = distance - (distance - offset) * new_zoom / zoom
	zoom = new_zoom
	zoom_changed.emit()
	queue_redraw()


## See [code]TouchGestures[/code].
func get_touch_area() -> Control:
	return self


func start_touch(center: Vector2) -> void:
	_is_fitted = false
	_touch_zoom = zoom
	_touch_point = (center - size / 2 - offset) / zoom


func move_touch(center: Vector2, scale_factor: float, _angle: float) -> void:
	zoom = clampf(_touch_zoom * scale_factor, ZOOM_LEVELS[0], ZOOM_LEVELS[-1])
	if Global.integer_zoom:
		zoom = maxf(roundf(zoom), 1.0)
	offset = center - size / 2 - _touch_point * zoom
	zoom_changed.emit()
	queue_redraw()


## Returns the area of this control that the picture covers, without its repetitions.
func get_picture_area() -> Rect2:
	var picture_size := _get_rotated_size() * zoom
	return Rect2((size / 2 + offset - picture_size / 2).round(), picture_size)


func _get_rotated_size() -> Vector2:
	if quarter_turns % 2 == 1:
		return Vector2(texture_size.y, texture_size.x)
	return texture_size


## Converts the pixels of the picture to positions in this control.
func _get_picture_transform() -> Transform2D:
	var flip := Vector2(-1 if flip_h else 1, -1 if flip_v else 1)
	var result := Transform2D(0, get_picture_area().get_center())
	result *= Transform2D(0, flip * zoom, 0, Vector2.ZERO)
	# These directions are exact, so that the pixels are not blurry.
	var x_axis: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][quarter_turns]
	result *= Transform2D(x_axis, Vector2(-x_axis.y, x_axis.x), Vector2.ZERO)
	return result.translated_local(-Vector2(texture_size) / 2)


func _on_shape_changed() -> void:
	if _is_fitted:
		fit()
	queue_redraw()


func _draw_checker(area: Rect2, origin: Vector2) -> void:
	var checker := Image.create(2, 2, false, Image.FORMAT_RGB8)
	checker.fill(Global.checker_color_1)
	checker.set_pixel(1, 0, Global.checker_color_2)
	checker.set_pixel(0, 1, Global.checker_color_2)
	_checker_texture.set_image(checker)
	var texture_scale := Global.checker_size * 2.0
	draw_texture_rect_region(
		_checker_texture,
		area,
		Rect2((area.position - origin) / texture_scale * 2, area.size / texture_scale * 2)
	)
