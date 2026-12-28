@tool
extends Control
## The three dots that a panel can be dragged with, and the name of the panel if there is space.
## It is above the panel, on its left side, or beside the tabs if there are several of them.

## Emitted when the menu of the panel should be opened, at a position of the viewport.
signal menu_requested(at_position: Vector2)

const DRAG_TYPE := "dockable_panel"
const MARGIN := 4
const INACTIVE_ALPHA := 0.7
const DOT_SIZE := 2.0
const DOT_DISTANCE := 5.0
## The width of the area with the dots. The last dot ends there,
## so the space to the name is the margin of the tabs, with and without tabs.
const DOTS_LENGTH := 20.0
## The center of the dots.
const DOTS_POSITION := 13.0
const SIDE_WIDTH := 9.0
const SMALLEST_TEXT_WIDTH := 48.0

var panel: TabContainer
## [constant SIDE_TOP] or [constant SIDE_LEFT].
var side := SIDE_TOP:
	set(value):
		side = value
		queue_redraw()
## If [code]true[/code], this is beside the tabs and moves all of them.
var is_beside_tabs := false

var _text_line := TextLine.new()
var _is_hovered := false


func _init(new_panel: TabContainer, new_is_beside_tabs := false) -> void:
	panel = new_panel
	is_beside_tabs = new_is_beside_tabs
	if is_beside_tabs:
		custom_minimum_size.x = DOTS_LENGTH
	mouse_default_cursor_shape = CURSOR_MOVE
	tooltip_text = "Drag to move the panel. Right-click for more options."
	_text_line.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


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
	if not is_beside_tabs:
		draw_style_box(
			get_theme_stylebox(&"tabbar_background", &"TabContainer"), Rect2(Vector2.ZERO, size)
		)
	if not _is_hovered:
		color.a *= INACTIVE_ALPHA
	var dots_center := Vector2(DOTS_POSITION, floorf(size.y / 2))
	if side == SIDE_LEFT:
		draw_dots(self, size / 2, true, color)
		return
	if is_beside_tabs:
		draw_dots(self, dots_center, false, color)
		return
	_text_line.clear()
	_text_line.add_string(
		tr(panel.get_tab_title(0)), get_theme_font(&"font", &"BoldLabel"), _get_font_size()
	)
	var text_left := get_text_position()
	var text_width := size.x - text_left - MARGIN
	if text_width < SMALLEST_TEXT_WIDTH:
		draw_dots(self, size / 2, false, color)
		return
	draw_dots(self, dots_center, false, color)
	_text_line.width = text_width
	var text_position := Vector2(text_left, (size.y - _text_line.get_size().y) / 2)
	_text_line.draw(get_canvas_item(), text_position, text_color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			menu_requested.emit(get_global_transform_with_canvas() * event.position)
		accept_event()


func _get_drag_data(_position: Vector2) -> Variant:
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
	return _get_font_size() + MARGIN


## Returns the distance between the left side of the panel and its name.
func get_text_position() -> float:
	return DOTS_LENGTH + get_theme_stylebox(&"tab_selected", &"TabBar").get_margin(SIDE_LEFT)


static func draw_dots(control: Control, center: Vector2, is_vertical: bool, color: Color) -> void:
	var direction := Vector2.DOWN if is_vertical else Vector2.RIGHT
	for i in range(-1, 2):
		var dot_center := (center + direction * DOT_DISTANCE * i).floor()
		control.draw_rect(Rect2(dot_center, Vector2.ONE * DOT_SIZE), color)


func _get_font_size() -> int:
	return get_theme_font_size(&"font_size", &"Label")
