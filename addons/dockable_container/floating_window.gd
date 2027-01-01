class_name FloatingWindow
extends Window

## Emitted when the window's position or size changes, or when it's closed.
signal data_changed
## Emitted while the window is being moved by its title bar. [param mouse] uses pixels of the
## screen if the window is native, and coordinates of the main window otherwise.
signal dragged(mouse: Vector2i)
## Emitted when the title bar is released.
signal dropped(mouse: Vector2i, is_canceled: bool)
## Emitted when the menu of [param contents] should be opened, at a position of the window.
signal menu_requested(contents: Array[Control], at_position: Vector2)
## Emitted when the button of the menu is pressed. The menu is next to it.
signal menu_button_pressed(contents: Array[Control], button: Control)

## The windows of this group have the same scale as the main window.
const SCALED_WINDOWS_GROUP := &"ScaledWindows"
const SMALLEST_SIZE := Vector2i(120, 40)
## The size of a window without saved data, if the content is smaller.
const SMALLEST_DEFAULT_SIZE := Vector2i(240, 160)
## The position of a new window relative to the mouse, which is then on its header.
const DROP_OFFSET := Vector2(-40, -12)
## The same for a window inside of the main one, whose title bar is above it.
const EMBEDDED_DROP_OFFSET := Vector2(-40, 12)
## The part of the window, in pixels, that has to be on a screen so that it can be moved.
const SMALLEST_VISIBLE_SIZE := Vector2i(64, 16)
## The height of the grip without a name. The small icon of the menu has to fit in it.
const GRIP_HEIGHT := 16.0
const PanelTitle := preload("panel_title.gd")
const EmptyArea := preload("empty_area.gd")

## The panels of the window. If there are several of them, they have tabs.
var contents: Array[Control] = []
## The panel that is shown.
var window_content: Control
## The name that the window is saved with. The name of the node is a different one
## if it has been created before the previous window of the same panel was freed.
var data_name := &""
var prevent_data_erasure := false
## The panels that show the image, which use the right button to draw.
var main_names := PackedStringArray()
var smallest_default_size := SMALLEST_DEFAULT_SIZE
## If [code]false[/code], the dots of the window are on a thin strip without a name,
## unless this is where the button that closes the window is.
var has_title := true:
	set(value):
		has_title = value
		_grip.is_high = value or is_instance_valid(_frame)
var _is_initialized := false
var _hidden_contents: Array[Control] = []
var _shown_tabs: Array[Control] = []
var _owners: Dictionary[Control, Node] = {}
var _background := Panel.new()
var _header := HBoxContainer.new()
var _frame: WindowFrame  ## Only windows outside of the main one have it.
var _grip := WindowGrip.new()
var _menu_button := PanelTitle.create_menu_button()
var _is_window_locked := false
var _tab_bar := TabBar.new()
var _save_timer := Timer.new()
var _last_rect := Rect2i()
var _drag_start := Vector2i.ZERO
var _is_dragged := false
## If it is not zero, the window has never been shown yet. It appears with this size, which does
## not include the display scale, at the center of the main window.
var _first_size := Vector2i.ZERO


## The dots and the name at the top of the window, which move it and have a menu.
class WindowGrip:
	extends Control

	signal menu_requested(at_position: Vector2)

	## The name of the panel. It is empty if there are tabs, and for toolbars.
	var text := "":
		set(value):
			text = value
			queue_redraw()
	## If [code]true[/code], the grip is as high as tabs. Otherwise it is only a thin strip.
	var is_high := true:
		set(value):
			is_high = value
			_update_height()

	var is_locked := false:
		set(value):
			is_locked = value
			mouse_default_cursor_shape = CURSOR_ARROW if value else CURSOR_MOVE
			tooltip_text = PanelTitle.LOCKED_TEXT if value else ""
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(PanelTitle.DOTS_LENGTH, GRIP_HEIGHT)
		mouse_default_cursor_shape = CURSOR_MOVE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED:
			_update_height()
		elif what == NOTIFICATION_TRANSLATION_CHANGED:
			queue_redraw()

	func _draw() -> void:
		var color := get_theme_color(&"font_color", &"Label")
		if is_locked:
			color.a *= PanelTitle.LOCKED_ALPHA
		var center := Vector2(PanelTitle.DOTS_POSITION, floorf(size.y / 2))
		PanelTitle.draw_dots(self, center, false, color)
		if not text.is_empty():
			PanelTitle.draw_name(self, tr(text), get_theme_color(&"font_color", &"BoldLabel"))

	func _update_height() -> void:
		if is_inside_tree():
			custom_minimum_size.y = PanelTitle.get_tab_height(self) if is_high else GRIP_HEIGHT

	func _gui_input(event: InputEvent) -> void:
		if event is not InputEventMouseButton or not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			menu_requested.emit(get_global_transform_with_canvas() * event.position)


## Returns [code]true[/code] if windows outside of the main window can be created.
static func can_be_native() -> bool:
	return (
		DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS)
		and not Engine.is_embedded_in_editor()
	)


## Returns the position of a new window relative to the mouse.
static func get_drop_offset() -> Vector2:
	return DROP_OFFSET if can_be_native() else EMBEDDED_DROP_OFFSET


## [param default_rect] is used if [param data] does not have a position and a size.
func _init(new_contents: Array[Control], data := {}, default_rect := Rect2i()) -> void:
	contents = new_contents.duplicate()
	for content in contents:
		_owners[content] = content.owner
	window_content = contents[0]
	title = window_content.name
	name = window_content.name
	data_name = window_content.name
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
	# The same color as behind the docked panels. A [Panel] has the one between them.
	_background.theme_type_variation = &"FilledPanel"
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	_header.add_theme_constant_override(&"separation", 0)
	_grip.menu_requested.connect(
		func(at_position: Vector2): menu_requested.emit(get_visible_contents(), at_position)
	)
	_header.add_child(_grip)
	_tab_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_bar.select_with_rmb = true
	_tab_bar.tab_changed.connect(_on_tab_changed)
	_tab_bar.tab_rmb_clicked.connect(_on_tab_rmb_clicked)
	_header.add_child(_tab_bar)
	_menu_button.custom_minimum_size.x = PanelTitle.MENU_BUTTON_WIDTH
	_menu_button.pressed.connect(
		func():
			var content: Array[Control] = [window_content]
			menu_button_pressed.emit(content, _menu_button)
	)
	_header.add_child(_menu_button)
	add_child(_header)
	_header.minimum_size_changed.connect(window_size_changed, CONNECT_DEFERRED)
	var empty_area := EmptyArea.new()
	empty_area.pressed.connect(_on_empty_area_pressed)
	add_child(empty_area)
	if force_native:
		_frame = WindowFrame.new(self)
		_grip.gui_input.connect(_frame.handle_title_input)
		_tab_bar.gui_input.connect(_on_tab_bar_gui_input)
		_header.add_child(
			WindowFrame.create_button(&"close", "Close", WindowFrame.request_close.bind(self))
		)
		add_child(_frame, false, INTERNAL_MODE_BACK)
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.3
	_save_timer.timeout.connect(save_data)
	add_child(_save_timer)
	ready.connect(_deserialize.bind(data, default_rect))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_POSITION_CHANGED:
		_queue_save()


## While the window is moved by the system or by the main window, there are no events.
func _process(_delta: float) -> void:
	if not _is_initialized:
		return
	if _is_window_locked and is_embedded() and position != _last_rect.position:
		position = _last_rect.position  # The title bar of the engine would still move it.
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
	var rect := Rect2i(position, size)
	if is_instance_valid(_frame):
		rect = _frame.get_restored_rect()
	var data := {"size": rect.size, "position": rect.position}
	if contents.size() > 1:
		data["tabs"] = PackedStringArray(contents.map(func(c: Control): return c.name))
	return data


## Emits [signal data_changed] if the window has been moved or resized.
func save_data() -> void:
	if _first_size != Vector2i.ZERO:
		return
	_save_timer.stop()
	if _is_initialized:
		data_changed.emit(data_name, serialize())


func _queue_save() -> void:
	if is_instance_valid(_frame) and _frame.is_maximized:
		return
	if _is_initialized and _save_timer.is_inside_tree():
		_save_timer.start()


func _deserialize(data: Dictionary, default_rect: Rect2i) -> void:
	if data.has("size") and not data.has("position"):
		_first_size = data.size
	for content in contents:
		content.get_parent().remove_child(content)
		add_child(content)
	if force_native:
		content_scale_factor = get_tree().root.content_scale_factor
	_update_contents()
	size_changed.connect(window_size_changed)
	var margin := _get_margin()
	var frame_size := Vector2(margin * 2, _get_header_height() + margin) * content_scale_factor
	var default_size := default_rect.size + Vector2i(frame_size.ceil())
	default_size = default_size.max(smallest_default_size)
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
	var title_bar := Rect2i(rect.position, Vector2i(rect.size.x, 32))
	if not force_native:
		title_bar.position.y -= 16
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
	var content_rect := Rect2(Vector2.ZERO, Vector2(size) / content_scale_factor)
	var header_height := _get_header_height()
	_header.position = Vector2.ZERO
	var margin := _get_margin()
	# The button at the right end is not in the round corner.
	_header.size = Vector2(content_rect.size.x - margin, header_height)
	content_rect = content_rect.grow_individual(-margin, -header_height, -margin, -margin)
	var padded_rect := DockableReferenceControl.get_padded_rect(
		window_content, content_rect.size, _get_padding()
	)
	window_content.position = content_rect.position + padded_rect.position
	window_content.size = padded_rect.size
	_queue_save()


func _place_at_first() -> void:
	if _first_size == Vector2i.ZERO or not _is_initialized:
		return
	size = Vector2i(_first_size * content_scale_factor)
	position = _get_main_rect().get_center() - size / 2
	_first_size = Vector2i.ZERO
	_last_rect = Rect2i(position, size)
	_queue_save()


func _get_header_height() -> float:
	return _header.get_combined_minimum_size().y


## Returns the space at the sides and at the bottom, where the window can be resized.
func _get_margin() -> float:
	return _frame.get_margin() if is_instance_valid(_frame) else 0.0


## Returns the space at the sides of contents that need it, if there is no frame.
func _get_padding() -> float:
	return maxf(PanelOutline.MARGIN - _get_margin(), 0.0)


## The window can also be moved by the empty part beside the tabs.
func _on_tab_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and _tab_bar.get_tab_idx_at_point(event.position) == -1:
		_frame.handle_title_input(event)


## Prevents that the user moves the window, or changes its size.
func update_locks(is_window_locked: bool, is_size_locked: bool) -> void:
	_is_window_locked = is_window_locked
	_grip.is_locked = is_window_locked
	if is_instance_valid(_frame):
		_frame.is_window_locked = is_window_locked
		_frame.is_size_locked = is_size_locked
	else:
		unresizable = is_size_locked


func get_visible_contents() -> Array[Control]:
	return contents.filter(func(c: Control): return c not in _hidden_contents)


## Returns the owner that the panel had before it was added to the window.
func get_content_owner(content: Control) -> Node:
	return _owners.get(content)


## The window is hidden if all of its panels are hidden.
func set_content_hidden(content: Control, is_hidden: bool) -> void:
	_hidden_contents.erase(content)
	if is_hidden:
		_hidden_contents.append(content)
	else:
		window_content = content
	_update_contents()


func show_content(content: Control) -> void:
	window_content = content
	_update_contents()


## Removes a panel, which the caller has to add somewhere else.
func take_content(content: Control) -> void:
	if contents.size() == 1:
		remove_child(content)
		contents.clear()
		destroy()
		return
	if not prevent_data_erasure:
		data_changed.emit(data_name, {})
	remove_child(content)
	contents.erase(content)
	_hidden_contents.erase(content)
	name = contents[0].name
	data_name = contents[0].name
	_update_contents()
	if not prevent_data_erasure:
		save_data()


## Updates the tabs, the title and the size after the panels have changed.
func _update_contents() -> void:
	if not is_inside_tree():
		return
	var visible_contents := get_visible_contents()
	if not visible_contents.is_empty() and window_content not in visible_contents:
		window_content = visible_contents[0]
	for content in contents:
		content.visible = content == window_content
	title = window_content.name
	_tab_bar.set_block_signals(true)
	if _shown_tabs != visible_contents:
		_shown_tabs = visible_contents
		_tab_bar.clear_tabs()
		for content in visible_contents:
			_tab_bar.add_tab(content.name)
	if not visible_contents.is_empty():
		_tab_bar.current_tab = visible_contents.find(window_content)
	_tab_bar.set_block_signals(false)
	_tab_bar.visible = visible_contents.size() > 1
	var has_tabs := _tab_bar.visible
	var has_name := has_title or is_instance_valid(_frame)
	_grip.text = window_content.name if has_name and not has_tabs else &""
	_grip.size_flags_horizontal = Control.SIZE_FILL if has_tabs else Control.SIZE_EXPAND_FILL
	var smallest_size := window_content.get_combined_minimum_size()
	smallest_size += Vector2(_get_margin() * 2, _get_header_height() + _get_margin())
	if window_content.is_in_group(DockableReferenceControl.PADDED_GROUP):
		smallest_size.x += _get_padding() * 2
	min_size = Vector2i(smallest_size * content_scale_factor).max(SMALLEST_SIZE)
	if not visible_contents.is_empty():
		_place_at_first()
	visible = not visible_contents.is_empty()
	window_size_changed()


func _on_tab_changed(tab: int) -> void:
	show_content(get_visible_contents()[tab])


func _on_tab_rmb_clicked(tab: int) -> void:
	var content: Array[Control] = [get_visible_contents()[tab]]
	menu_requested.emit(content, get_mouse_position())


## Opens the menu if the right button has been pressed where the panel has nothing else.
func _on_empty_area_pressed(control: Control, at_position: Vector2) -> void:
	var root: Control
	for part: Control in [window_content, _header, _background]:
		if part == control or part.is_ancestor_of(control):
			root = part
			break
	if not root or _grip == control:
		return
	if root != _header and window_content.name in main_names:
		return
	if EmptyArea.is_empty(control, root, at_position):
		set_input_as_handled()
		var content: Array[Control] = [window_content]
		menu_requested.emit(content, at_position)


## Removes the window without its panels, and also its saved position,
## unless [member prevent_data_erasure] is [code]true[/code].
func destroy() -> void:
	_is_initialized = false
	size_changed.disconnect(window_size_changed)
	if not prevent_data_erasure:
		data_changed.emit(data_name, {})
	queue_free()
