@tool
extends Control
## The three dots that a panel can be dragged with, and the name of the panel if there is space.
## It is above the panel, on its left side, or beside the tabs if there are several of them.

## Emitted when the menu of the panel should be opened, at a position of the viewport.
signal menu_requested(at_position: Vector2)
## Emitted when the button at the right side is pressed. The menu ends at the position.
signal menu_button_pressed(at_position: Vector2)

const DRAG_TYPE := "dockable_panel"
const LOCKED_TEXT := "The window is locked, so it cannot be moved."
const MARGIN := 4
const LOCKED_ALPHA := 0.25
const MENU_BUTTON_WIDTH := 32.0
const COMPACT_MENU_BUTTON_WIDTH := 24.0
## Buttons on toolbars that are lower than this have a smaller icon, like those in titles.
const SMALL_ICON_HEIGHT := 20.0
## The dots would cover the line of the panel if they were further to the left.
const SMALLEST_DOTS_POSITION := 10.0
const INACTIVE_ALPHA := 0.7
const DOT_SIZE := 2.0
const DOT_DISTANCE := 5.0
## The width of the area with the dots. The last dot ends there,
## so the space to the name is the margin of the tabs, with and without tabs.
const DOTS_LENGTH := 20.0
## The center of the dots.
const DOTS_POSITION := 13.0
## The width of the title at the left side of a low panel. There are 6 pixels between its dots
## and the line of the panel, and about as many between the dots and the content.
const SIDE_WIDTH := 17.0
## The space for the button at the right end of a panel whose title is on its left side.
const END_WIDTH := 24.0
const SMALLEST_TEXT_WIDTH := 48.0

var panel: TabContainer
## [constant SIDE_TOP] or [constant SIDE_LEFT].
var side := SIDE_TOP:
	set(value):
		side = value
		update_menu_button()
		queue_redraw()
## The width of the panel with its title.
var panel_width := 0.0:
	set(value):
		panel_width = value
		update_menu_button()
## If [code]true[/code], the panel is too narrow for its name, so only the dots are shown.
var is_compact := false
## If [code]true[/code], there is not enough space for titles that are as high as tabs.
var is_low := false
## If [code]true[/code], this is beside the tabs and moves all of them.
var is_beside_tabs := false

## If [code]true[/code], the panel cannot be dragged.
var is_locked := false:
	set(value):
		if is_locked == value:
			return
		is_locked = value
		mouse_default_cursor_shape = CURSOR_ARROW if is_locked else CURSOR_MOVE
		tooltip_text = LOCKED_TEXT if is_locked else ""
		queue_redraw()

var _is_hovered := false
var _menu_button: Button


func _init(new_panel: TabContainer, new_is_beside_tabs := false) -> void:
	panel = new_panel
	is_beside_tabs = new_is_beside_tabs
	if is_beside_tabs:
		custom_minimum_size.x = DOTS_LENGTH
	else:
		_menu_button = create_menu_button()
		_menu_button.pressed.connect(
			func(): menu_button_pressed.emit(get_menu_position(_menu_button))
		)
		# The title of a narrow panel would be too small for the mouse without the button.
		_menu_button.set_drag_forwarding(_get_drag_data, Callable(), Callable())
		_menu_button.gui_input.connect(_on_menu_button_gui_input)
		add_child(_menu_button)
		resized.connect(update_menu_button)
	mouse_default_cursor_shape = CURSOR_MOVE


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT:
			_is_hovered = what == NOTIFICATION_MOUSE_ENTER
			queue_redraw()
		NOTIFICATION_THEME_CHANGED, NOTIFICATION_TRANSLATION_CHANGED:
			queue_redraw()


func _draw() -> void:
	if panel.get_tab_count() == 0:
		return
	var text_color := get_theme_color(&"font_color", &"BoldLabel")
	var color := text_color
	if is_locked:
		color.a *= LOCKED_ALPHA
	elif not _is_hovered:
		color.a *= INACTIVE_ALPHA
	var dots_center := Vector2(DOTS_POSITION, floorf(size.y / 2))
	if side == SIDE_LEFT:
		draw_dots(self, size / 2, true, color)
		return
	if is_beside_tabs:
		draw_dots(self, dots_center, false, color)
		return
	if not has_space_for_text(size.x):
		var center := Vector2(size.x - _get_menu_button_width(), size.y) / 2
		center.x = maxf(center.x, SMALLEST_DOTS_POSITION)
		draw_dots(self, center, false, color)
		return
	draw_dots(self, dots_center, false, color)
	draw_name(self, tr(panel.get_tab_title(0)), text_color, _get_menu_button_width())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			menu_requested.emit(get_global_transform_with_canvas() * event.position)
		accept_event()


func _on_menu_button_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			menu_requested.emit(_menu_button.get_global_transform_with_canvas() * event.position)
		_menu_button.accept_event()


func _get_drag_data(_position: Vector2) -> Variant:
	if is_locked:
		return null
	var preview := Label.new()
	var names := PackedStringArray()
	for i in panel.get_tab_count():
		names.append(tr(panel.get_tab_title(i)))
	preview.text = " / ".join(names)
	preview.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	set_drag_preview(preview)
	return {"type": DRAG_TYPE, "from_path": panel.get_tab_bar().get_path()}


## Returns the height of the title, or its width if it is on the left side.
func get_thickness() -> float:
	if side == SIDE_LEFT:
		return SIDE_WIDTH
	if is_compact or is_low:
		return _get_font_size() + MARGIN
	return get_tab_height(self)


## Returns the width of the area at the other end of the panel, which contains the button.
func get_end_thickness() -> float:
	return END_WIDTH if side == SIDE_LEFT else 0.0


func has_space_for_text(width: float) -> bool:
	var text_width := width - get_text_position(self) - MARGIN
	if _is_menu_button_visible():
		text_width -= MENU_BUTTON_WIDTH
	return text_width >= SMALLEST_TEXT_WIDTH


## The button is above the panel, or beside it if the title is on the left side.
## Tabs have their own one.
func update_menu_button() -> void:
	if not _menu_button:
		return
	_menu_button.visible = _is_menu_button_visible()
	if side == SIDE_LEFT:
		_menu_button.position = Vector2(panel_width - END_WIDTH, 0)
		_menu_button.size = Vector2(END_WIDTH, size.y)
		return
	var width := _get_menu_button_width()
	_menu_button.position = Vector2(size.x - width, 0)
	_menu_button.size = Vector2(width, size.y)


func _is_menu_button_visible() -> bool:
	return not is_beside_tabs and not panel.tabs_visible


func _get_menu_button_width() -> float:
	if not _is_menu_button_visible():
		return 0.0
	return MENU_BUTTON_WIDTH if has_space_for_text(size.x) else COMPACT_MENU_BUTTON_WIDTH


## Returns a button with the same small icon as the one beside the tabs of a panel.
## It has no minimum size, since some titles are low.
static func create_menu_button() -> Button:
	var button := Button.new()
	button.theme_type_variation = &"IconButton"
	button.tooltip_text = "Settings"
	button.focus_mode = FOCUS_NONE
	button.draw.connect(
		func():
			var is_hovered := button.is_hovered() or button.button_pressed
			var icon_name := &"menu_highlight" if is_hovered else &"menu"
			var is_on_toolbar: bool = button.get_parent().get(&"side") == SIDE_LEFT
			if not is_on_toolbar or button.size.y < SMALL_ICON_HEIGHT:
				icon_name = &"small_" + icon_name
			var icon := button.get_theme_icon(icon_name, &"TabContainer")
			var icon_position := ((button.size - icon.get_size()) / 2).ceil()
			# The tip of the icon is blurred at scales such as 150%, so it needs one more pixel.
			icon_position.y = maxf(icon_position.y, PanelOutline.DISTANCE + SharpFrame.WIDTH + 1)
			button.draw_texture(icon, icon_position, Color(1, 1, 1, 1.0 if is_hovered else 0.6))
	)
	return button


## Returns the lower right corner of [param button] in its viewport.
static func get_menu_position(button: Button) -> Vector2:
	return button.get_global_transform_with_canvas() * button.size


## Returns the height of tabs, which titles have too. [param type] is that of the tabs.
static func get_tab_height(control: Control, type := &"TabBar") -> float:
	var stylebox := control.get_theme_stylebox(&"tab_selected", type)
	var font := control.get_theme_font(&"font", &"TabBar")
	var font_size := control.get_theme_font_size(&"font_size", &"TabBar")
	return ceilf(font.get_height(font_size) + stylebox.get_minimum_size().y)


## Returns the distance between the left side of a panel and its name.
static func get_text_position(control: Control) -> float:
	var stylebox := control.get_theme_stylebox(&"tab_selected", &"TabBar")
	return DOTS_LENGTH + stylebox.get_margin(SIDE_LEFT)


## Draws the name of a panel beside the dots. It is cut off if [param control] is too narrow.
## [param end] is the space at the right side that is used by something else.
static func draw_name(control: Control, text: String, color: Color, end := 0.0) -> void:
	var line := TextLine.new()
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_string(
		text,
		control.get_theme_font(&"font", &"BoldLabel"),
		control.get_theme_font_size(&"font_size", &"Label")
	)
	var text_position := get_text_position(control)
	line.width = maxf(control.size.x - text_position - MARGIN - end, 1.0)
	var y := floorf((control.size.y - line.get_size().y) / 2)
	line.draw(control.get_canvas_item(), Vector2(text_position, y), color)


static func draw_dots(control: Control, center: Vector2, is_vertical: bool, color: Color) -> void:
	var direction := Vector2.DOWN if is_vertical else Vector2.RIGHT
	for i in range(-1, 2):
		var dot_center := (center + direction * DOT_DISTANCE * i).floor()
		control.draw_rect(Rect2(dot_center, Vector2.ONE * DOT_SIZE), color)


func _get_font_size() -> int:
	return get_theme_font_size(&"font_size", &"Label")
