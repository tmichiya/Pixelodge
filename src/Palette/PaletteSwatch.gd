class_name PaletteSwatch
extends ColorRect

signal pressed(mouse_button: int)
signal double_clicked(mouse_button: int, position: Vector2)
signal dropped(source_index: int, new_index: int)

## What a swatch is while colors are being dragged: one of their places, or one that they can be
## dropped on.
enum DragRole { NONE, SOURCE, PLACE }

const DEFAULT_COLOR := Color(0.0, 0.0, 0.0, 0.0)
const TRANSPARENT_INDEX_COLOR := Color(0.1, 0.9, 0.2)
const DROP_WIDTH := 3.0
## The size of the corner of selected swatches, relative to that of the swatch.
const SELECTION_CORNER := 0.4
const EMPTY_BORDER_ALPHA := 0.3
## How much of the color of a dragged swatch is covered.
const SOURCE_COVER := 0.65
## The size of the color that would come to a dragged swatch, relative to that of the swatch.
const INCOMING_SIZE := 0.5
const FLASH_WIDTH := 4.0
const FLASH_TIME := 0.8

var index := -1
var color_index := -1
var show_left_highlight := false
var show_right_highlight := false
## If [code]true[/code], this swatch is the one shown as transparent in indexed mode.
var is_transparent_index := false:
	set(value):
		is_transparent_index = value
		queue_redraw()
## If [code]true[/code], this swatch is part of the color selection of the palette.
var is_selected := false:
	set(value):
		is_selected = value
		queue_redraw()
## The [enum PaletteArrangement.Mode] of a color that would be dropped here, or -1.
var drop_mode := -1:
	set(value):
		if drop_mode != value:
			drop_mode = value
			queue_redraw()
var drag_role := DragRole.NONE:
	set(value):
		if drag_role != value:
			drag_role = value
			queue_redraw()
## The [Color] that would come here if the dragged ones were dropped now, or [code]null[/code].
var incoming_color: Variant = null:
	set(value):
		if incoming_color != value:
			incoming_color = value
			queue_redraw()
var empty := true:
	set(value):
		empty = value
		if empty:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			color = Global.control.theme.get_stylebox("disabled", "Button").bg_color
		else:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
## The visibility of the frame that is shown for a short time by [method flash].
var _flash_alpha := 0.0:
	set(value):
		_flash_alpha = value
		queue_redraw()


func _init() -> void:
	color = DEFAULT_COLOR
	custom_minimum_size = Vector2(8, 8)
	size = Vector2(8, 8)
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gui_input.connect(_on_gui_input)


func _ready() -> void:
	var transparent_checker := TransparentChecker.new()
	transparent_checker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transparent_checker.show_behind_parent = true
	transparent_checker.visible = not is_equal_approx(color.a, 1.0)
	add_child(transparent_checker)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		if empty:
			empty = true


func set_swatch_color(new_color: Color) -> void:
	color = new_color
	if get_child_count() > 0:
		get_child(0).visible = not is_equal_approx(color.a, 1.0)


func set_swatch_size(swatch_size: Vector2) -> void:
	custom_minimum_size = swatch_size
	size = swatch_size


func _draw() -> void:
	var frame := SharpFrame.get_frame_around(self, Rect2(Vector2.ZERO, size))
	if not empty:
		# The frame may begin one pixel after the end of the color at scales such as 110%.
		var gap := frame.size - size
		draw_rect(Rect2(size.x, 0, gap.x * 0.6, size.y), color)
		draw_rect(Rect2(0, size.y, size.x + gap.x * 0.6, gap.y * 0.6), color)
		# Black border around swatches with a color
		_draw_frame(frame, Color.BLACK)
	else:
		var border_color := Color(get_theme_color(&"font_color", &"Label"), EMPTY_BORDER_ALPHA)
		_draw_frame(Rect2(Vector2.ZERO, size), border_color)

	if show_left_highlight:
		# Display outer border highlight
		_draw_frame(frame, Color.WHITE)
		_draw_frame(frame, Color.BLACK, 1)

	if show_right_highlight:
		# Display inner border highlight
		var margin := size / 4 - Vector2(2, 2)
		var inner_frame := Rect2(margin, size - margin * 2 - Vector2.ONE)
		_draw_frame(inner_frame, Color.WHITE)
		_draw_frame(inner_frame, Color.BLACK, 1)
	if is_selected:
		_draw_selection()
	if is_transparent_index:
		# Green frame, like in Edge3
		draw_rect(Rect2(Vector2.ONE, size), TRANSPARENT_INDEX_COLOR, false, 2)
	if drag_role == DragRole.SOURCE:
		draw_rect(
			Rect2(Vector2.ZERO, size),
			Color(get_theme_color(&"background", &"Design"), SOURCE_COVER)
		)
	elif drag_role == DragRole.PLACE and drop_mode == -1:
		var place := Rect2(Vector2.ZERO, size) if empty else frame
		_draw_frame(place, get_theme_color(&"drop", &"Design"))
	if incoming_color != null:
		_draw_incoming_color()
	if drop_mode != -1:
		_draw_drop_target()
	if _flash_alpha > 0:
		draw_rect(
			Rect2(Vector2.ZERO, size).grow(-FLASH_WIDTH / 2),
			Color(get_theme_color(&"mark", &"Design"), _flash_alpha),
			false,
			FLASH_WIDTH
		)
	if Global.show_pixel_indices:
		var text := str(color_index + 1)
		var font := Themes.get_font()
		var str_pos := Vector2(size.x / 2, size.y - 2)
		var text_color := Global.control.theme.get_color(&"font_color", &"Label")
		draw_string_outline(
			font,
			str_pos,
			text,
			HORIZONTAL_ALIGNMENT_RIGHT,
			-1,
			size.x / 2,
			1,
			text_color.inverted()
		)
		draw_string(font, str_pos, text, HORIZONTAL_ALIGNMENT_RIGHT, -1, size.x / 2, text_color)


func _draw_frame(rect: Rect2, frame_color: Color, inset := 0) -> void:
	var frame := SharpFrame.new(frame_color)
	frame.inset = inset
	draw_style_box(frame, rect)


## A thick frame with a filled corner, which is different from the thin one of the current color.
func _draw_selection() -> void:
	var color := get_theme_color(&"mark", &"Design")
	var length := size.x * SELECTION_CORNER
	var corner := PackedVector2Array(
		[Vector2(size.x, 0), Vector2(size.x, length), Vector2(size.x - length, 0)]
	)
	var line := PackedVector2Array([Vector2(size.x - length, 0), Vector2(size.x, length)])
	draw_rect(Rect2(Vector2.ONE * 2, size - Vector2.ONE * 4), Color.BLACK, false, 3)
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), color, false, 2)
	draw_colored_polygon(corner, color)
	draw_polyline(line, Color.BLACK, 1.0)


func _draw_incoming_color() -> void:
	var rect := Rect2(size * (1 - INCOMING_SIZE) / 2, size * INCOMING_SIZE)
	if incoming_color.a < 1.0:
		# The same as behind the swatches with transparent colors.
		var area := rect.grow(-1)
		draw_rect(area, Color(0.47, 0.47, 0.47))
		draw_rect(Rect2(area.position, area.size / 2), Color(0.35, 0.35, 0.35))
		draw_rect(Rect2(area.get_center(), area.size / 2), Color(0.35, 0.35, 0.35))
	var frame := SharpFrame.new(
		get_theme_color(&"drop", &"Design"), 0, Vector2i.ZERO, incoming_color
	)
	draw_style_box(frame, rect)


## A frame, with a plus if the color is copied, or a bar on the left if it is inserted.
func _draw_drop_target() -> void:
	var drop_color := get_theme_color(&"drop", &"Design")
	var rect := Rect2(Vector2.ZERO, size).grow(-DROP_WIDTH / 2)
	draw_rect(rect, Color.BLACK, false, DROP_WIDTH + 2)
	draw_rect(rect, drop_color, false, DROP_WIDTH)
	if drop_mode == PaletteArrangement.Mode.COPY:
		var length := size / 4
		for line_color: Color in [Color.BLACK, drop_color]:
			var width := DROP_WIDTH + 2 if line_color == Color.BLACK else DROP_WIDTH
			var center := size / 2
			draw_line(
				center - Vector2(length.x, 0), center + Vector2(length.x, 0), line_color, width
			)
			draw_line(
				center - Vector2(0, length.y), center + Vector2(0, length.y), line_color, width
			)
	elif drop_mode == PaletteArrangement.Mode.INSERT:
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x / 4 + DROP_WIDTH, size.y)), drop_color)


## Shows a bright frame that disappears again.
func flash() -> void:
	_flash_alpha = 1.0
	var tween := create_tween()
	for i in 2:
		tween.tween_property(self, "_flash_alpha", 0.2, FLASH_TIME / 4)
		tween.tween_property(self, "_flash_alpha", 1.0, FLASH_TIME / 4)
	tween.tween_property(self, "_flash_alpha", 0.0, FLASH_TIME / 4)


## Enables drawing of highlights which indicate selected swatches
func show_selected_highlight(new_value: bool, mouse_button: int) -> void:
	if not empty:
		match mouse_button:
			MOUSE_BUTTON_LEFT:
				show_left_highlight = new_value
			MOUSE_BUTTON_RIGHT:
				show_right_highlight = new_value
		queue_redraw()


func _get_drag_data(_position: Vector2) -> Variant:
	if DisplayServer.is_touchscreen_available() and not show_left_highlight:
		return null
	if empty:
		return null
	var drag_icon: PaletteSwatch = duplicate()
	drag_icon.show_left_highlight = false
	drag_icon.show_right_highlight = false
	drag_icon.is_transparent_index = false
	drag_icon.is_selected = false
	drag_icon.drop_mode = -1
	drag_icon.empty = false
	set_drag_preview(drag_icon)
	return ["Swatch", {source_index = index}]


func _can_drop_data(_position: Vector2, data) -> bool:
	if typeof(data) != TYPE_ARRAY:
		return false
	if data[0] != "Swatch":
		return false
	return true


func _drop_data(_position: Vector2, data) -> void:
	dropped.emit(data[1].source_index, index)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if not get_global_rect().has_point(event.global_position):
			return
		if event.double_click and not empty and event.button_index != MOUSE_BUTTON_MIDDLE:
			double_clicked.emit(event.button_index, get_global_rect().position)
		if event.is_released():
			if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
				pressed.emit(event.button_index)
		elif event.is_pressed():
			if DisplayServer.is_touchscreen_available() and show_left_highlight:
				accept_event()
