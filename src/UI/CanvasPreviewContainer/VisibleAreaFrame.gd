class_name VisibleAreaFrame
extends Control
## Shows which part of the canvas can be seen in the main view. Dragging it moves that view.

const LINE_WIDTH := 2.0

var preview_camera: CanvasCamera
var _corners := PackedVector2Array()
var _is_dragging := false
var _offset_before_drag := Vector2.ZERO


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	visibility_changed.connect(func(): _is_dragging = false)
	TouchGestures.second_finger_pressed.connect(_cancel_drag)


## Both views can be moved, zoomed, rotated and flipped in many ways.
func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var corners := _find_corners()
	if corners != _corners:
		_corners = corners
		queue_redraw()


func _draw() -> void:
	if _corners.is_empty():
		return
	var line := _corners.duplicate()
	line.append(_corners[0])
	# The dark line makes the frame visible on every color.
	draw_polyline(line, Color(0, 0, 0, 0.6), LINE_WIDTH + 2)
	draw_polyline(line, get_theme_color(&"value", &"Design"), LINE_WIDTH)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Dragging with the pan shortcut moves the preview itself.
		_is_dragging = event.pressed and not CanvasCamera.is_pan_key_pressed()
		_offset_before_drag = Global.camera.offset
		if _is_dragging and not event.double_click:
			if not Geometry2D.is_point_in_polygon(event.position, _find_corners()):
				Global.camera.offset = _get_canvas_point(event.position)
				_update_camera()
	elif event is InputEventMouseMotion and _is_dragging:
		var movement := _get_canvas_point(event.relative) - _get_canvas_point(Vector2.ZERO)
		Global.camera.offset += movement
		_update_camera()
		accept_event()


## Two fingers move the preview, so the first one should not move the main view.
func _cancel_drag() -> void:
	if _is_dragging:
		_is_dragging = false
		Global.camera.offset = _offset_before_drag
		_update_camera()


func _update_camera() -> void:
	Global.camera.update_transparent_checker_offset()


func _get_canvas_point(point: Vector2) -> Vector2:
	return preview_camera.get_viewport().canvas_transform.affine_inverse() * point


## Returns the corners of the main view, as positions in this control.
func _find_corners() -> PackedVector2Array:
	var main_viewport := Global.camera.get_viewport()
	var view := main_viewport.get_visible_rect()
	var corners := PackedVector2Array(
		[
			view.position,
			Vector2(view.end.x, view.position.y),
			view.end,
			Vector2(view.position.x, view.end.y)
		]
	)
	var to_preview := (
		preview_camera.get_viewport().canvas_transform
		* main_viewport.canvas_transform.affine_inverse()
	)
	return to_preview * corners
