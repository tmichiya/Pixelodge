class_name ColorSlider
extends ValueSlider
## Changes one channel of a color. In place of the line of other sliders,
## it has a band with the colors that the values result in.

const BAND_HEIGHT := 20.0
const HANDLE_SIZE := Vector2(6, 24)
const SLIDER_HEIGHT := 28
const NAME_WIDTH := 18.0
const SMALLEST_WIDTH := 118
const CHECKER_SIZE := 5.0

## One letter
var channel_name := "":
	set(value):
		channel_name = value
		queue_redraw()
## The colors at the same distances from each other, from the lowest to the highest value.
var colors := PackedColorArray():
	set(value):
		colors = value
		queue_redraw()


func _init() -> void:
	super()
	custom_minimum_size = Vector2(SMALLEST_WIDTH, SLIDER_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step = 1.0
	snap_step = 5.0


func _draw() -> void:
	if state == TYPING:
		return
	var area := _get_text_area()
	var center_y := area.get_center().y
	var name_line := TextLine.new()
	name_line.add_string(
		channel_name, get_theme_font(&"font", &"Label"), get_theme_font_size(&"font_size", &"Label")
	)
	_draw_line(
		name_line,
		area.position.x,
		center_y,
		name_line.get_line_width(),
		get_theme_color(&"text_sub", &"Design")
	)
	var value_line := _create_value_line(value)
	var value_width := value_line.get_line_width()
	_draw_line(
		value_line,
		area.end.x - value_width,
		center_y,
		value_width,
		get_theme_color(&"value", &"Design")
	)
	_draw_band()
	var handle := Rect2(Vector2(_get_band_x(ratio), center_y) - HANDLE_SIZE / 2, HANDLE_SIZE)
	draw_rect(handle, Color.WHITE)
	draw_rect(handle.grow(-0.5), Color.BLACK, false, 1.0)


func _gui_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
		and editable
		and state == NORMAL
		and get_band_rect().grow_individual(HANDLE_SIZE.x / 2, 4, HANDLE_SIZE.x / 2, 4).has_point(
			event.position
		)
	):
		_start_band_drag(event)
		return
	super(event)


func get_own_line_bounds() -> Vector2:
	var area := _get_text_area()
	return Vector2(area.position.x + NAME_WIDTH, area.end.x - _longest_value_width - SPACE)


## The band without the parts of the handle that can be outside of it.
func get_band_rect() -> Rect2:
	var line := _get_line_rect()
	var start := line.position.x
	var end := line.end.x
	if is_layout_rtl():
		var old_start := start
		start = size.x - end
		end = size.x - old_start
	return Rect2(start, (size.y - BAND_HEIGHT) / 2, maxf(end - start, 1.0), BAND_HEIGHT)


## The value jumps to the mouse, and then follows it like in other sliders.
func _start_band_drag(event: InputEventMouseButton) -> void:
	drag_started.emit()
	var band := get_band_rect()
	var new_ratio := clampf((event.position.x - band.position.x) / band.size.x, 0.0, 1.0)
	if is_layout_rtl():
		new_ratio = 1.0 - new_ratio
	ratio = new_ratio
	state = SLIDING
	_start_value = value
	set_meta("mouse_start_position", get_local_mouse_position())
	set_meta("drag_length", band.size.x)
	set_meta("shift_pressed", event.shift_pressed)
	set_meta("start_ratio", ratio)


func _get_band_x(at_ratio: float) -> float:
	var band := get_band_rect()
	if is_layout_rtl():
		at_ratio = 1.0 - at_ratio
	return band.position.x + band.size.x * at_ratio


func _draw_band() -> void:
	var band := get_band_rect()
	if colors.size() < 2:
		return
	if Array(colors).any(func(color: Color): return color.a < 1.0):
		_draw_checker(band)
	var top := band.position.y
	var bottom := band.end.y
	for i in colors.size() - 1:
		var x1 := _get_band_x(i / float(colors.size() - 1))
		var x2 := _get_band_x((i + 1) / float(colors.size() - 1))
		draw_polygon(
			[Vector2(x1, top), Vector2(x2, top), Vector2(x2, bottom), Vector2(x1, bottom)],
			[colors[i], colors[i + 1], colors[i + 1], colors[i]]
		)


func _draw_checker(rect: Rect2) -> void:
	draw_rect(rect, Color.WHITE)
	for x in ceili(rect.size.x / CHECKER_SIZE):
		for y in ceili(rect.size.y / CHECKER_SIZE):
			if (x + y) % 2 == 0:
				var checker := Rect2(rect.position + Vector2(x, y) * CHECKER_SIZE, Vector2.ONE * 5)
				draw_rect(checker.intersection(rect), Color(0.7, 0.7, 0.7))
