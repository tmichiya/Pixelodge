class_name SpriteFrameView
extends Control
## Shows the current frame of the current [SpriteClip], with all of its parts.

signal zoom_changed

const MAX_ZOOM := 64

var zoom := 2:
	set(value):
		zoom = clampi(value, 1, MAX_ZOOM)
		zoom_changed.emit()
		queue_redraw()
## The position of the top left corner of the clip.
var origin := Vector2.ZERO

var _sprites: SpriteClips
var _is_panning := false
var _checker_texture := ImageTexture.new()


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	custom_minimum_size = Vector2(100, 100)


func _draw() -> void:
	if _sprites == null:
		return
	var clip := _sprites.get_current()
	var area := Rect2(origin, clip.size * zoom)
	_draw_checker(area)
	if not clip.frames.is_empty():
		draw_texture_rect(
			_sprites.renderer.get_frame_texture(clip, clip.current_frame), area, false
		)
	draw_rect(area.grow(1), Color(get_theme_color(&"font_color", &"Label"), 0.4), false)


func _gui_input(event: InputEvent) -> void:
	if _sprites == null:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = event.pressed
			accept_event()
		elif event.pressed and _handle_wheel(event):
			accept_event()
	elif event is InputEventMouseMotion and _is_panning:
		origin += event.relative
		queue_redraw()


func set_sprites(sprites: SpriteClips) -> void:
	_sprites = sprites
	fit()


## Shows the whole clip as large as possible.
func fit() -> void:
	if _sprites == null:
		return
	var clip_size := Vector2(_sprites.get_current().size)
	var ratio := size / clip_size
	zoom = floori(minf(ratio.x, ratio.y))
	origin = ((size - clip_size * zoom) / 2).round()
	queue_redraw()


func zoom_at(point: Vector2, new_zoom: int) -> void:
	var clip_point := (point - origin) / zoom
	zoom = new_zoom
	origin = (point - clip_point * zoom).round()
	queue_redraw()


func get_clip_position(point: Vector2) -> Vector2i:
	return Vector2i(((point - origin) / zoom).floor())


func _handle_wheel(event: InputEventMouseButton) -> bool:
	var movement := Vector2.ZERO
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			movement = Vector2.DOWN
		MOUSE_BUTTON_WHEEL_DOWN:
			movement = Vector2.UP
		MOUSE_BUTTON_WHEEL_LEFT:
			movement = Vector2.RIGHT
		MOUSE_BUTTON_WHEEL_RIGHT:
			movement = Vector2.LEFT
		_:
			return false
	if event.is_command_or_control_pressed():
		var step := maxi(zoom / 4, 1)
		zoom_at(event.position, zoom + step * int(movement.y))
	else:
		if event.shift_pressed:
			movement = Vector2(movement.y, movement.x)
		origin += movement * 40
		queue_redraw()
	return true


func _draw_checker(area: Rect2) -> void:
	var checker := Image.create(2, 2, false, Image.FORMAT_RGB8)
	checker.fill(Global.checker_color_1)
	checker.set_pixel(1, 0, Global.checker_color_2)
	checker.set_pixel(0, 1, Global.checker_color_2)
	_checker_texture.set_image(checker)
	var points := PackedVector2Array(
		[area.position, Vector2(area.end.x, area.position.y), area.end]
	)
	points.append(Vector2(area.position.x, area.end.y))
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append((point - origin) / (Global.checker_size * 2.0))
	draw_colored_polygon(points, Color.WHITE, uvs, _checker_texture)
