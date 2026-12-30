class_name CanvasCamera
extends Node2D

signal zoom_changed
signal rotation_changed
signal offset_changed
signal flip_changed

enum Cameras { MAIN, SECOND, SMALL }

const CAMERA_SPEED_RATE := 15.0
const WHEEL_SCROLL_STEP := 60.0  ## In screen pixels.
const DRAG_ZOOM_BASE := 1.01  ## How much a drag of one pixel zooms.
const RIGHT_ANGLE := PI / 2.0
const ROTATION_SNAP := deg_to_rad(5.0)

@export var index := 0

var zoom := Vector2.ONE:
	set(value):
		zoom = value
		Global.current_project.cameras_zoom[index] = zoom
		zoom_changed.emit()
		if index != Cameras.SMALL and ScrollModeMenu.scroll_mode != ScrollModeMenu.ScrollMode.FREE:
			offset = offset
		else:
			_update_viewport_transform()
var camera_angle := 0.0:
	set(value):
		camera_angle = wrapf(value, -PI, PI)
		camera_angle_degrees = rad_to_deg(camera_angle)
		Global.current_project.cameras_rotation[index] = camera_angle
		rotation_changed.emit()
		_update_viewport_transform()
var camera_angle_degrees := 0.0
var offset := Vector2.ZERO:
	set(value):
		offset = value
		if index != Cameras.SMALL and is_instance_valid(viewport):
			offset = ScrollModeMenu.limit_offset(value, self)
		Global.current_project.cameras_offset[index] = offset
		offset_changed.emit()
		_update_viewport_transform()
## Is -1 on the axes that the view is flipped. This only affects how the canvas is displayed
## by this camera, the image itself does not change.
var flip := Vector2.ONE:
	set(value):
		flip = value
		Global.current_project.cameras_flip[index] = flip
		_update_viewport_transform()
		flip_changed.emit()
var camera_screen_center := Vector2.ZERO
var zoom_in_max := Vector2(500, 500)
var zoom_out_max := Vector2(0.01, 0.01)
var viewport_container: SubViewportContainer
var transparent_checker: ColorRect
var mouse_pos := Vector2.ZERO
var drag := false
var rotation_slider: ValueSlider
var zoom_slider: ValueSlider
var should_tween := true
var auto_release_gui_focus := true

var _touch_point := Vector2.ZERO  ## The point of the canvas that stays between the fingers.
var _touch_center := Vector2.ZERO  ## Where that point is on the screen.
var _touch_zoom := 1.0  ## The zoom before the fingers moved.
var _touch_angle := 0.0  ## The angle before the fingers moved.
var _touch_zoom_target := 1.0
var _touch_tween: Tween
var _is_left_button_drag := false
var _middle_drag := MouseControls.MiddleDrag.NONE  ## What the held middle button does.

@onready var viewport := get_viewport()


func _ready() -> void:
	viewport.size_changed.connect(func(): offset = offset)
	Global.project_switched.connect(_project_switched)
	add_to_group(TouchGestures.VIEW_GROUP)
	if not DisplayServer.is_touchscreen_available():
		set_process_input(false)
	if index == Cameras.MAIN:
		rotation_slider = Global.top_menu_container.get_node("%RotationSlider")
		rotation_slider.value_changed.connect(_rotation_slider_value_changed)
		zoom_slider = Global.top_menu_container.get_node("%ZoomSlider")
		zoom_slider.value_changed.connect(_zoom_slider_value_changed)
	zoom_changed.connect(_zoom_changed)
	rotation_changed.connect(_rotation_changed)
	viewport_container = get_viewport().get_parent()
	transparent_checker = get_viewport().get_node("TransparentChecker")
	update_transparent_checker_offset()


func _input(event: InputEvent) -> void:
	if not DisplayServer.is_touchscreen_available() and auto_release_gui_focus:
		get_window().gui_release_focus()
	if !Global.can_draw:
		drag = false
		_middle_drag = MouseControls.MiddleDrag.NONE
		return
	mouse_pos = viewport_container.get_local_mouse_position()
	if event is InputEventGesture and TouchGestures.is_moving_view():
		return
	if _is_emulated_by_finger(event) and TouchGestures.has_two_fingers():
		return
	if _handle_edge3_input(event):
		return
	if event is InputEventKey and Global.is_writing_text():
		return
	if event.is_action_pressed(&"pan"):
		drag = true
	elif event.is_action_released(&"pan"):
		drag = false
	elif event.is_action_pressed(&"zoom_in", false, true):  # Wheel Up Event
		zoom_camera(1)
	elif event.is_action_pressed(&"zoom_out", false, true):  # Wheel Down Event
		zoom_camera(-1)
	elif event.is_action_pressed(&"rotate_right", false, true):  # Wheel Up Event
		rotate_camera(1)
	elif event.is_action_pressed(&"rotate_left", false, true):  # Wheel Down Event
		rotate_camera(-1)

	elif event is InputEventMagnifyGesture:  # Zoom gesture on touchscreens
		var scale_factor := (event as InputEventMagnifyGesture).factor
		var zoom_strength := log(scale_factor) * 8.0
		zoom_camera(zoom_strength, event.position)
	elif event is InputEventPanGesture and Global.move_canvas_with_swipe:
		# Pan gesture on touchscreens
		offset = offset + screen_to_canvas_direction(event.delta) * 2.0 / zoom
	elif event is InputEventMouseMotion:
		var move_with_touch := _is_emulated_by_finger(event) and not Global.draw_with_finger
		if drag or move_with_touch:
			offset = offset - screen_to_canvas_direction(event.relative) / zoom
			update_transparent_checker_offset()
	else:
		var dir := Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
		var root := get_tree().current_scene
		if (
			dir != Vector2.ZERO
			and not Tools.selection_tool_has_selection()
			and not root.is_writing_text
		):
			offset = offset + (screen_to_canvas_direction(dir) / zoom) * CAMERA_SPEED_RATE


## Returns [code]true[/code] if a drag with the left mouse button should move the canvas,
## because the keyboard shortcut of the pan action is being held.
static func is_pan_key_pressed() -> bool:
	return (
		Input.is_action_pressed(&"pan") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
	)


func rotate_camera(dir: float) -> void:
	camera_angle += PI / 180 * dir


## Rotates the view by 90 degrees, after snapping it to the nearest right angle.
func rotate_right_angle(clockwise: bool) -> void:
	var steps := roundf(camera_angle / RIGHT_ANGLE)
	camera_angle = (steps + (-1.0 if clockwise else 1.0)) * RIGHT_ANGLE


## Flips what is displayed on the screen horizontally, around the center of the view.
func toggle_horizontal_flip() -> void:
	flip.x = -flip.x


## Flips what is displayed on the screen vertically, around the center of the view.
func toggle_vertical_flip() -> void:
	flip.y = -flip.y


func reset_view_transform() -> void:
	flip = Vector2.ONE
	camera_angle = 0.0


## Converts a direction on the screen to a direction on the canvas, without applying the zoom.
func screen_to_canvas_direction(direction: Vector2) -> Vector2:
	return direction.rotated(camera_angle) * flip / get_pixel_stretch()


## The opposite of [method screen_to_canvas_direction].
func canvas_to_screen_direction(direction: Vector2) -> Vector2:
	return (direction * flip * get_pixel_stretch()).rotated(-camera_angle)


## Returns how much the pixels are enlarged to display the pixel aspect ratio of the file.
func get_pixel_stretch() -> Vector2:
	return Global.current_project.file.get_pixel_stretch()


## Returns [method get_pixel_stretch] along the horizontal and vertical axes of the screen.
func get_screen_stretch() -> Vector2:
	var stretch := get_pixel_stretch()
	return stretch if absf(cos(camera_angle)) >= sqrt(0.5) else Vector2(stretch.y, stretch.x)


## Returns a transform for drawing on the canvas at [param pos],
## so that the result is neither rotated nor flipped on the screen.
func get_upright_transform(pos: Vector2, draw_scale: Vector2) -> Transform2D:
	return Transform2D(
		screen_to_canvas_direction(Vector2.RIGHT) * draw_scale.x,
		screen_to_canvas_direction(Vector2.DOWN) * draw_scale.y,
		pos
	)


func zoom_camera(dir: float, event_pos := mouse_pos) -> void:
	var viewport_size := viewport_container.size
	if Global.smooth_zoom:
		var zoom_margin := zoom * dir / 5
		var new_zoom := zoom + zoom_margin
		if Global.integer_zoom:
			if dir < 0:
				new_zoom = new_zoom.floor()
			else:
				new_zoom = new_zoom.ceil()
		if new_zoom < zoom_in_max && new_zoom > zoom_out_max:
			var new_offset := (
				offset
				+ (
					screen_to_canvas_direction(-0.5 * viewport_size + event_pos)
					* (Vector2.ONE / zoom - Vector2.ONE / new_zoom)
				)
			)
			var tween := create_tween().set_parallel()
			tween.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
			tween.tween_property(self, "zoom", new_zoom, 0.05)
			tween.tween_property(self, "offset", new_offset, 0.05)
	else:
		var prev_zoom := zoom
		var zoom_margin := zoom * dir / 10
		if zoom + zoom_margin <= zoom_in_max:
			zoom += zoom_margin
		if Global.integer_zoom:
			if dir < 0:
				zoom = zoom.floor()
			else:
				zoom = zoom.ceil()
		if zoom < zoom_out_max:
			if Global.integer_zoom:
				zoom = Vector2.ONE
			else:
				zoom = zoom_out_max
		offset = (
			offset
			+ (
				screen_to_canvas_direction(-0.5 * viewport_size + event_pos)
				* (Vector2.ONE / prev_zoom - Vector2.ONE / zoom)
			)
		)


## See [code]TouchGestures[/code]. The canvas does not move while a guide is being dragged.
func get_touch_area() -> Control:
	return viewport_container if Global.can_draw else null


func start_touch(center: Vector2) -> void:
	drag = false
	if _touch_tween:
		_touch_tween.kill()
	_touch_center = center
	var distance := center - viewport_container.size * 0.5
	_touch_point = offset + screen_to_canvas_direction(distance) / zoom
	_touch_zoom = zoom.x
	_touch_zoom_target = zoom.x
	_touch_angle = camera_angle


func move_touch(center: Vector2, scale_factor: float, angle: float) -> void:
	if Global.move_canvas_with_swipe:
		_touch_center = center
	if Global.rotate_canvas_with_twist and angle != 0.0:
		camera_angle = _snapped_angle(_touch_angle - angle)
	var new_zoom := clampf(_touch_zoom * scale_factor, zoom_out_max.x, zoom_in_max.x)
	if Global.integer_zoom:
		new_zoom = maxf(roundf(new_zoom), 1.0)
	if not is_equal_approx(new_zoom, _touch_zoom_target):
		_touch_zoom_target = new_zoom
		if _touch_tween:
			_touch_tween.kill()
		if Global.smooth_zoom and Global.integer_zoom:
			# Without the steps of whole numbers, the fingers already zoom smoothly.
			_touch_tween = create_tween()
			_touch_tween.tween_method(_set_touch_zoom, zoom.x, new_zoom, 0.05)
		else:
			zoom = Vector2.ONE * new_zoom
	_follow_touch()


func zoom_100() -> void:
	zoom = Vector2.ONE
	offset = Global.current_project.size / 2


func fit_to_frame(size: Vector2) -> void:
	viewport_container = get_viewport().get_parent()
	var stretched_size := size * get_pixel_stretch()
	var h_ratio := viewport_container.size.x / stretched_size.x
	var v_ratio := viewport_container.size.y / stretched_size.y
	var ratio := minf(h_ratio, v_ratio)
	if ratio == 0 or !viewport_container.visible:
		return
	# Temporarily disable integer zoom.
	var reset_integer_zoom := Global.integer_zoom
	if reset_integer_zoom:
		Global.integer_zoom = !Global.integer_zoom
	offset = size / 2

	# Adjust to the rotated size:
	if camera_angle != 0.0:
		# Calculating the rotated corners of the frame to find its rotated size.
		var a := Vector2.ZERO  # Top left
		var b := Vector2(size.x, 0).rotated(camera_angle)  # Top right.
		var c := Vector2(0, size.y).rotated(camera_angle)  # Bottom left.
		var d := Vector2(size.x, size.y).rotated(camera_angle)  # Bottom right.

		# Find how far apart each opposite point is on each axis, and take the longer one.
		size.x = maxf(absf(a.x - d.x), absf(b.x - c.x))
		size.y = maxf(absf(a.y - d.y), absf(b.y - c.y))

	ratio = clampf(ratio, 0.1, ratio)
	zoom = Vector2(ratio, ratio)
	if reset_integer_zoom:
		Global.integer_zoom = !Global.integer_zoom


func update_transparent_checker_offset() -> void:
	var o := get_global_transform_with_canvas().get_origin()
	var s := get_global_transform_with_canvas().get_scale()
	transparent_checker.update_offset(o, s)


## Updates the viewport's canvas transform, which is the area of the canvas that is
## currently visible. Called every time the camera's zoom, rotation or origin changes.
func _update_viewport_transform() -> void:
	if not is_instance_valid(viewport):
		return
	var zoom_scale := Vector2.ONE / zoom
	var viewport_size := get_viewport_rect().size
	var half_size := viewport_size * 0.5
	var xform := get_upright_transform(offset, zoom_scale)
	xform.origin -= xform.basis_xform(half_size)
	camera_screen_center = xform * half_size
	viewport.canvas_transform = xform.affine_inverse()


## Handles the wheel and the middle button as chosen in [MouseControls], and pans by dragging with
## the left button while holding the pan shortcut.
## Returns [code]true[/code] if [param event] has been consumed.
func _handle_edge3_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.is_action(&"pan"):
		return true  # Nothing moves until the left button is pressed.
	if event is InputEventPanGesture and event.ctrl_pressed:
		zoom_camera(-event.delta.y * 0.5)
		return true
	if event is InputEventMouseMotion and _middle_drag != MouseControls.MiddleDrag.NONE:
		_handle_middle_drag(event)
		return true
	if event is not InputEventMouseButton:
		return false
	if event.button_index == MOUSE_BUTTON_MIDDLE and index != Cameras.SMALL:
		_middle_drag = MouseControls.MiddleDrag.NONE
		if event.pressed:
			_middle_drag = Tools.mouse_controls.middle_drag
		return true
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and is_pan_key_pressed():
			drag = true
			_is_left_button_drag = true
		elif not event.pressed and _is_left_button_drag:
			drag = false
			_is_left_button_drag = false
		return false
	if index == Cameras.SMALL:
		return _handle_small_wheel(event)
	if not Tools.mouse_controls.handle_wheel(event, self):
		return false
	# Do not let the shortcuts that also use the wheel react to this.
	viewport_container.get_viewport().set_input_as_handled()
	return true


## Moves the view by the steps of the wheel in [param direction].
func scroll(direction: Vector2, factor: float) -> void:
	factor = clampf(factor, 0.5, 4.0)
	offset += screen_to_canvas_direction(direction) * WHEEL_SCROLL_STEP * factor / zoom
	update_transparent_checker_offset()


func _handle_middle_drag(event: InputEventMouseMotion) -> void:
	match _middle_drag:
		MouseControls.MiddleDrag.MOVE_CANVAS:
			offset -= screen_to_canvas_direction(event.relative) / zoom
			update_transparent_checker_offset()
		MouseControls.MiddleDrag.ZOOM:
			var new_zoom := zoom * pow(DRAG_ZOOM_BASE, -event.relative.y)
			zoom = new_zoom.clamp(zoom_out_max, zoom_in_max)
		MouseControls.MiddleDrag.ROTATE:
			var to := event.position - get_viewport_rect().size * 0.5
			camera_angle -= (to - event.relative).angle_to(to)


## The wheel of the navigator always scrolls, and zooms with Ctrl.
func _handle_small_wheel(event: InputEventMouseButton) -> bool:
	if event.alt_pressed or event.meta_pressed:
		return false
	var direction := Vector2.ZERO
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			direction = Vector2.UP
		MOUSE_BUTTON_WHEEL_DOWN:
			direction = Vector2.DOWN
		MOUSE_BUTTON_WHEEL_LEFT:
			direction = Vector2.LEFT
		MOUSE_BUTTON_WHEEL_RIGHT:
			direction = Vector2.RIGHT
		_:
			return false
	if not event.pressed:
		return true
	if event.ctrl_pressed:
		if direction.y != 0.0:
			zoom_camera(-direction.y)
			# Do not let the shortcuts that also use the wheel react to this.
			viewport_container.get_viewport().set_input_as_handled()
		return true
	# Some systems already turn Shift + wheel into a horizontal scroll.
	if event.shift_pressed and direction.x == 0.0:
		direction = Vector2(direction.y, 0.0)
	# The factor is 0 on systems that do not support it, and can be tiny on slow turns.
	scroll(direction, event.factor if event.factor > 0.0 else 1.0)
	return true


func _zoom_changed() -> void:
	update_transparent_checker_offset()
	if index == Cameras.MAIN:
		should_tween = false
		zoom_slider.set_value_no_signal_update_display(zoom.x * 100.0)
		should_tween = true
		for guide in Global.current_project.guides:
			guide.width = 1.0 / zoom.x * 2


func _rotation_changed() -> void:
	if index == Cameras.MAIN:
		# Negative to make going up in value clockwise, and match the spinbox which does the same
		rotation_slider.value = -camera_angle_degrees


func _is_emulated_by_finger(event: InputEvent) -> bool:
	return event is InputEventMouseMotion and event.device == InputEvent.DEVICE_ID_EMULATION


## Moves the view so that [member _touch_point] is between the fingers.
func _follow_touch() -> void:
	var distance := _touch_center - viewport_container.size * 0.5
	offset = _touch_point - screen_to_canvas_direction(distance) / zoom
	update_transparent_checker_offset()


func _set_touch_zoom(value: float) -> void:
	zoom = Vector2.ONE * value
	_follow_touch()


func _snapped_angle(angle: float) -> float:
	var nearest_right_angle := roundf(angle / RIGHT_ANGLE) * RIGHT_ANGLE
	return nearest_right_angle if absf(angle - nearest_right_angle) < ROTATION_SNAP else angle


func _zoom_slider_value_changed(value: float) -> void:
	if value <= 0:
		value = 1
	var new_zoom := Vector2(value, value) / 100.0
	if zoom.is_equal_approx(new_zoom):
		return
	if Global.smooth_zoom and should_tween:
		var tween := create_tween().set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
		tween.tween_property(self, "zoom", new_zoom, 0.05)
	else:
		zoom = new_zoom


func _rotation_slider_value_changed(value: float) -> void:
	# Negative makes going up rotate clockwise
	var angle := deg_to_rad(-value)
	var difference := angle - camera_angle
	var canvas_center: Vector2 = Global.current_project.size / 2
	var stretch := get_pixel_stretch()
	offset = (
		((offset - canvas_center) * stretch * flip).rotated(difference) * flip / stretch
		+ canvas_center
	)
	camera_angle = angle


func _project_switched() -> void:
	offset = Global.current_project.cameras_offset[index]
	camera_angle = Global.current_project.cameras_rotation[index]
	zoom = Global.current_project.cameras_zoom[index]
	flip = Global.current_project.cameras_flip[index]


func _rotate_camera_around_point(degrees: float, point: Vector2) -> void:
	var angle := deg_to_rad(degrees)
	var stretch := get_pixel_stretch()
	offset = ((offset - point) * stretch * flip).rotated(angle) * flip / stretch + point
	camera_angle = camera_angle + angle
