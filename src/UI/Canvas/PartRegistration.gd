class_name PartRegistration
extends Node2D
## Lets the user choose areas of the canvas, instead of drawing on it,
## and registers them as parts of the current sprite clip.

signal active_changed

enum SizeMode { SAME_AS_FIRST, ALWAYS_DRAG, CLIP_SIZE, FIXED }

var is_active := false:
	set(value):
		if is_active == value:
			return
		if value:
			Global.transform_content_confirmed.emit()
		is_active = value
		_first_size = Vector2i.ZERO
		_is_dragging = false
		visible = is_active
		active_changed.emit()
var size_mode := SizeMode.SAME_AS_FIRST:
	set(value):
		size_mode = value
		_first_size = Vector2i.ZERO
var fixed_size := Vector2i(16, 16)

var _first_size := Vector2i.ZERO  ## Zero until the first part has been registered.
var _is_dragging := false
var _drag_start := Vector2i.ZERO
var _rect := Rect2i()


func _init() -> void:
	visible = false


func _ready() -> void:
	Global.project_switched.connect(_on_project_switched)


func _draw() -> void:
	if not _rect.has_area():
		return
	var width := 1.5 * Global.camera.zoom.x if Global.camera.zoom.x < 1 else 1.0
	width = minf(width, 1.0 / Global.camera.zoom.x)
	draw_rect(Rect2(_rect), Color(0.2, 0.6, 1, 0.25))
	draw_rect(Rect2(_rect), Color.BLACK, false, width * 3)
	draw_rect(Rect2(_rect), Color.WHITE, false, width)


## Handles the mouse events of the canvas. Returns [code]true[/code] if no tool should use them.
func handle_input(pos: Vector2i, event: InputEvent) -> bool:
	if not is_active:
		return false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_is_dragging = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if CanvasCamera.is_pan_key_pressed():
				return true
			if _get_size() == Vector2i.ZERO:
				_is_dragging = true
				_drag_start = pos
			else:
				_update_rect(pos)
				_register()
	elif event is InputEventMouseButton and _is_dragging:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_update_rect(pos)
			_is_dragging = false
			_register()
	_update_rect(pos)
	return true


func _register() -> void:
	var project := Global.current_project
	if not _rect.has_area():
		return
	_first_size = _rect.size
	project.file.sprites.register_part(project, project.frames[project.current_frame], _rect)


func _update_rect(pos: Vector2i) -> void:
	var canvas_rect := Rect2i(Vector2i.ZERO, Global.current_project.size)
	var rect_size := _get_size()
	if _is_dragging:
		var corners := Tools.edit_unit.expand(_drag_start, pos)
		_rect = Rect2i(corners[0], Vector2i.ZERO).expand(corners[1])
		_rect.size += Vector2i.ONE
		_rect = _rect.intersection(canvas_rect)
	elif rect_size == Vector2i.ZERO:
		var corners := Tools.edit_unit.expand(pos, pos)
		_rect = Rect2i(corners[0], corners[1] - corners[0] + Vector2i.ONE).intersection(canvas_rect)
	else:
		if Tools.edit_unit.is_active(Tools.edit_unit.get_active(EditUnit.SHAPE_ACTIONS)):
			_rect.position = Tools.edit_unit.expand(pos, pos)[0]
		else:
			_rect.position = pos - rect_size / 2
			_rect.position = _rect.position.min(canvas_rect.end - rect_size).max(Vector2i.ZERO)
		_rect.size = rect_size
	queue_redraw()


## Returns the size of the next part, or zero if it has to be dragged.
func _get_size() -> Vector2i:
	match size_mode:
		SizeMode.SAME_AS_FIRST:
			return _first_size
		SizeMode.CLIP_SIZE:
			return Global.current_project.file.sprites.get_current().size
		SizeMode.FIXED:
			return fixed_size
	return Vector2i.ZERO


func _on_project_switched() -> void:
	_is_dragging = false
	_rect = Rect2i()
	queue_redraw()
