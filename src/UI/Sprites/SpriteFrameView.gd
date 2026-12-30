class_name SpriteFrameView
extends Control
## Shows the current frame of the current [SpriteClip], and lets the user move its parts.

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
var _is_moving := false
var _is_selecting := false
var _drag_start := Vector2.ZERO
var _drag_end := Vector2.ZERO
var _layers_before_drag: Array[int] = []
var _moved_parts: Dictionary[SpritePart, Vector2i] = {}  ## The offsets before the drag.
var _movement := Vector2i.ZERO
var _checker_texture := ImageTexture.new()
var _touch_zoom := 1.0  ## The zoom before the fingers moved.
var _touch_point := Vector2.ZERO  ## The point of the clip that stays between the fingers.


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	custom_minimum_size = Vector2(100, 120)
	add_to_group(TouchGestures.VIEW_GROUP)
	TouchGestures.second_finger_pressed.connect(_cancel_drag)


func _draw() -> void:
	if _sprites == null:
		return
	var clip := _sprites.get_current()
	var area := Rect2(origin, clip.size * zoom)
	_draw_checker(area)
	if not clip.frames.is_empty():
		if clip.onion_skin.enabled and not clip.onion_skin.is_in_front:
			_draw_onion_skin(clip, area)
		draw_texture_rect(
			_sprites.renderer.get_frame_texture(clip, clip.current_frame), area, false
		)
		if clip.onion_skin.enabled and clip.onion_skin.is_in_front:
			_draw_onion_skin(clip, area)
	draw_rect(area.grow(1), Color(get_theme_color(&"font_color", &"Label"), 0.4), false)
	for layer_index in clip.selected_layers:
		var part := clip.get_part(clip.current_frame, clip.layers[layer_index])
		if part:
			var part_rect := Rect2(clip.get_part_rect(part))
			var outline := Rect2(origin + part_rect.position * zoom, part_rect.size * zoom)
			draw_rect(outline.grow(1), Color.BLACK, false, 3)
			draw_rect(outline.grow(1), Color.WHITE, false, 1)
	if _is_selecting:
		draw_rect(Rect2(_drag_start, _drag_end - _drag_start).abs(), Color(0.3, 0.6, 1, 0.3))
		draw_rect(Rect2(_drag_start, _drag_end - _drag_start).abs(), Color.WHITE, false)


func _gui_input(event: InputEvent) -> void:
	if _sprites == null:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = event.pressed
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(event)
			else:
				_release()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel_drag()
		elif event.pressed and _handle_wheel(event):
			accept_event()
	elif event is InputEventMouseMotion:
		if _is_panning:
			origin += event.relative
			queue_redraw()
		elif _is_moving:
			_move_to(event)
		elif _is_selecting:
			_select_to(event.position)
	elif event is InputEventKey and event.pressed:
		_handle_key(event)


func set_sprites(sprites: SpriteClips) -> void:
	_cancel_drag()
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


## See [code]TouchGestures[/code].
func get_touch_area() -> Control:
	return null if _sprites == null else self


func start_touch(center: Vector2) -> void:
	_touch_zoom = zoom
	_touch_point = (center - origin) / zoom


## The zoom is always a whole number here.
func move_touch(center: Vector2, scale_factor: float, _angle: float) -> void:
	var new_zoom := clampi(roundi(_touch_zoom * scale_factor), 1, MAX_ZOOM)
	if new_zoom != zoom:
		zoom = new_zoom
	origin = (center - _touch_point * zoom).round()
	queue_redraw()


func get_clip_position(point: Vector2) -> Vector2i:
	return Vector2i(((point - origin) / zoom).floor())


## Returns the index of the topmost layer that has a part at [param point], or -1.
## Inherited parts can only be changed in the frame that they come from.
func get_layer_at(point: Vector2) -> int:
	var clip := _sprites.get_current()
	var clip_position := get_clip_position(point)
	for i in clip.layers.size():
		var part := clip.get_part(clip.current_frame, clip.layers[i])
		if part and clip.is_layer_visible(clip.layers[i]):
			if clip.get_part_rect(part).has_point(clip_position):
				return i
	return -1


func move_selected_parts(movement: Vector2i) -> void:
	var parts := _sprites.get_current().get_selected_parts()
	if parts.is_empty() or movement == Vector2i.ZERO:
		return
	_sprites.edit(
		"Change part position",
		func():
			for part in parts:
				part.offset += movement
	)


func _press(event: InputEventMouseButton) -> void:
	var clip := _sprites.get_current()
	var layer_index := get_layer_at(event.position)
	var toggles := event.is_command_or_control_pressed() or event.shift_pressed
	_drag_start = event.position
	_drag_end = event.position
	if layer_index == -1:
		_layers_before_drag = []
		if toggles:
			_layers_before_drag = clip.selected_layers.duplicate()
		_is_selecting = true
		return
	var layers := clip.selected_layers.duplicate()
	if toggles and layer_index in layers and layers.size() > 1:
		layers.erase(layer_index)
		clip.current_layer = layers[-1]
		_sprites.set_selection(clip.selected_frames, layers)
		return
	if not layer_index in layers:
		if not toggles:
			layers = [] as Array[int]
		layers.append(layer_index)
	clip.current_layer = layer_index
	_sprites.set_selection(clip.selected_frames, layers)
	_is_moving = true
	_movement = Vector2i.ZERO
	_moved_parts.clear()
	for part in clip.get_selected_parts():
		_moved_parts[part] = part.offset


## The parts are only changed temporarily until the button gets released.
func _move_to(event: InputEventMouseMotion) -> void:
	var movement := Vector2i(((event.position - _drag_start) / zoom).round())
	if event.shift_pressed:
		if absi(movement.x) >= absi(movement.y):
			movement.y = 0
		else:
			movement.x = 0
	var unit := 0
	if event.is_command_or_control_pressed():
		unit = 1
	elif event.alt_pressed:
		unit = 2
	var block := Tools.edit_unit.get_block(unit).size
	if block.x > 0 and block.y > 0:
		movement = Vector2i(Vector2(movement).snapped(block))
	_movement = movement
	for part in _moved_parts:
		part.offset = _moved_parts[part] + movement
	queue_redraw()


func _select_to(point: Vector2) -> void:
	_drag_end = point
	var clip := _sprites.get_current()
	var from := get_clip_position(_drag_start)
	var area := Rect2i(from, Vector2i.ZERO).expand(get_clip_position(point))
	area.size += Vector2i.ONE
	var layers := _layers_before_drag.duplicate()
	for i in clip.layers.size():
		var part := clip.get_part(clip.current_frame, clip.layers[i])
		if part and clip.is_layer_visible(clip.layers[i]) and not i in layers:
			if clip.get_part_rect(part).intersects(area):
				layers.append(i)
	if not layers.is_empty():
		clip.current_layer = layers[0]
		_sprites.set_selection(clip.selected_frames, layers)
	queue_redraw()


func _release() -> void:
	var movement := _movement
	var was_moving := _is_moving
	_cancel_drag()
	if was_moving:
		move_selected_parts(movement)


func _cancel_drag() -> void:
	for part in _moved_parts:
		part.offset = _moved_parts[part]
	_moved_parts.clear()
	_movement = Vector2i.ZERO
	_is_moving = false
	_is_selecting = false
	queue_redraw()


func _handle_key(event: InputEventKey) -> void:
	var movements := {
		KEY_LEFT: Vector2i.LEFT,
		KEY_RIGHT: Vector2i.RIGHT,
		KEY_UP: Vector2i.UP,
		KEY_DOWN: Vector2i.DOWN,
	}
	if event.keycode == KEY_ESCAPE and (_is_moving or _is_selecting):
		_cancel_drag()
	elif event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		_sprites.remove_parts()
	elif event.keycode in movements and not event.is_command_or_control_pressed():
		move_selected_parts(movements[event.keycode])
	else:
		return
	accept_event()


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


func _draw_onion_skin(clip: SpriteClip, area: Rect2) -> void:
	var onion_skin := clip.onion_skin
	for direction: int in [-1, 1]:
		var is_shown := (
			onion_skin.direction == SpriteOnionSkin.Direction.BOTH
			or (onion_skin.direction == SpriteOnionSkin.Direction.PREVIOUS) == (direction == -1)
		)
		var frame_index := clip.get_adjacent_frame(clip.current_frame, direction, onion_skin.loops)
		if not is_shown or frame_index == -1:
			continue
		var color := Color.WHITE
		if onion_skin.is_tinted:
			color = (
				Global.onion_skinning_past_color
				if direction == -1
				else Global.onion_skinning_future_color
			)
		color.a = onion_skin.opacity
		draw_texture_rect(
			_sprites.renderer.get_frame_texture(clip, frame_index), area, false, color
		)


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
