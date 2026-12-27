class_name FloatingWindow
extends Window

## Emitted when the window's position or size changes, or when it's closed.
signal data_changed
## Emitted while the window is being moved by its title bar. [param mouse] uses pixels of the
## screen if the window is native, and coordinates of the main window otherwise.
signal dragged(mouse: Vector2i)
## Emitted when the title bar is released.
signal dropped(mouse: Vector2i, is_canceled: bool)

## The windows of this group have the same scale as the main window.
const SCALED_WINDOWS_GROUP := &"ScaledWindows"
const SMALLEST_SIZE := Vector2i(120, 80)
## The size of a window without saved data, if the content is smaller.
const SMALLEST_DEFAULT_SIZE := Vector2i(240, 160)
## The position of a new window relative to the mouse, which is then on the title bar.
const DROP_OFFSET := Vector2(-40, 12)
## The part of the window, in pixels, that has to be on a screen so that it can be moved.
const SMALLEST_VISIBLE_SIZE := Vector2i(64, 16)

var window_content: Control
var content_owner: Node
var prevent_data_erasure := false
var _is_initialized := false
var _background := Panel.new()
var _save_timer := Timer.new()
var _last_rect := Rect2i()
var _drag_start := Vector2i.ZERO
var _is_dragged := false


## Returns [code]true[/code] if windows outside of the main window can be created.
static func can_be_native() -> bool:
	return (
		DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS)
		and not Engine.is_embedded_in_editor()
	)


## [param default_rect] is used if [param data] does not have a position and a size.
func _init(content: Control, data := {}, default_rect := Rect2i()) -> void:
	window_content = content
	content_owner = content.owner
	title = window_content.name
	name = window_content.name
	unresizable = false
	min_size = SMALLEST_SIZE
	if can_be_native():
		visible = false  # The property below cannot be changed otherwise.
		# Even if the dialogs are embedded in the main window, this has to be able to leave it.
		force_native = true
		transient = true
		add_to_group(SCALED_WINDOWS_GROUP)
	else:
		always_on_top = true
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.3
	_save_timer.timeout.connect(save_data)
	add_child(_save_timer)
	ready.connect(_deserialize.bind(data, default_rect))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_POSITION_CHANGED:
		_queue_save()


## The title bar belongs to the system or to the main window, which do not send its events.
func _process(_delta: float) -> void:
	if not _is_initialized:
		return
	var rect := Rect2i(position, size)
	var is_pressed := _is_mouse_pressed()
	if rect.size != _last_rect.size:
		_is_dragged = false
	elif is_pressed and rect.position != _last_rect.position:
		if not _is_dragged:
			_drag_start = _last_rect.position
		_is_dragged = true
		dragged.emit(_get_mouse_position())
	if _is_dragged and not is_pressed:
		_is_dragged = false
		dropped.emit(_get_mouse_position(), position == _drag_start)
	_last_rect = rect


func _is_mouse_pressed() -> bool:
	if force_native:
		return bool(DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT)
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _get_mouse_position() -> Vector2i:
	if force_native:
		return DisplayServer.mouse_get_position()
	return Vector2i(get_tree().root.get_mouse_position())


func _input(event: InputEvent) -> void:
	# Windows inside of the main one are not told that they have been moved.
	if event is InputEventMouse and is_embedded():
		_queue_save()


func _unhandled_key_input(event: InputEvent) -> void:
	# The keyboard shortcuts are handled by the main window.
	# An embedded window would receive the event again.
	if not is_embedded():
		get_tree().root.push_input(event)
		set_input_as_handled()


func serialize() -> Dictionary:
	return {"size": size, "position": position}


## Emits [signal data_changed] if the window has been moved or resized.
func save_data() -> void:
	_save_timer.stop()
	if _is_initialized:
		data_changed.emit(name, serialize())


func _queue_save() -> void:
	if _is_initialized and _save_timer.is_inside_tree():
		_save_timer.start()


func _deserialize(data: Dictionary, default_rect: Rect2i) -> void:
	window_content.get_parent().remove_child(window_content)
	window_content.visible = true
	add_child(window_content)
	if force_native:
		content_scale_factor = get_tree().root.content_scale_factor
	var smallest_size := window_content.get_combined_minimum_size() * content_scale_factor
	min_size = Vector2i(smallest_size).max(SMALLEST_SIZE)
	size_changed.connect(window_size_changed)
	var default_size := default_rect.size.max(SMALLEST_DEFAULT_SIZE)
	var rect := Rect2i(data.get("position", default_rect.position), data.get("size", default_size))
	if not _is_reachable(rect):
		rect.position = _get_main_rect().get_center() - rect.size / 2
	position = rect.position
	size = rect.size
	_last_rect = rect
	window_size_changed()
	_is_initialized = true
	save_data()


## Returns [code]false[/code] if the title bar would be outside of all screens,
## for example because a screen has been disconnected.
func _is_reachable(rect: Rect2i) -> bool:
	var title_bar := Rect2i(rect.position - Vector2i(0, 16), Vector2i(rect.size.x, 32))
	var areas: Array[Rect2i] = []
	if force_native:
		for i in DisplayServer.get_screen_count():
			areas.append(DisplayServer.screen_get_usable_rect(i))
	else:
		areas.append(_get_main_rect())
	for area in areas:
		var visible_size := area.intersection(title_bar).size
		if visible_size.x >= SMALLEST_VISIBLE_SIZE.x and visible_size.y >= SMALLEST_VISIBLE_SIZE.y:
			return true
	return false


func _get_main_rect() -> Rect2i:
	var root := get_tree().root
	return Rect2i(root.position if force_native else Vector2i.ZERO, root.size)


func window_size_changed() -> void:
	window_content.position = Vector2.ZERO
	window_content.size = Vector2(size) / content_scale_factor
	_queue_save()


## Removes the window without its content, and also its saved position,
## unless [member prevent_data_erasure] is [code]true[/code].
func destroy() -> void:
	_is_initialized = false
	size_changed.disconnect(window_size_changed)
	if not prevent_data_erasure:
		data_changed.emit(name, {})
	queue_free()
