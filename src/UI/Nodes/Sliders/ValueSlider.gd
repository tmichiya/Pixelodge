@tool
class_name ValueSlider
extends TextureProgressBar
## Custom node that combines the behavior of a Slider and a SpinBox.
## Initial version made by MrTriPie, has been modified by Overloaded.

## Emitted when the grabber starts being dragged.
## This is emitted before the corresponding [signal Range.value_changed] signal.
signal drag_started
## Emitted when the grabber stops being dragged.
## If value_has_changed is true, [member Range.value] is different from the value
## when the dragging was started.
signal drag_ended(value_has_changed: bool)

enum { NORMAL, HELD, SLIDING, TYPING }
## Where the line is. All of the sliders of a column have the same form.
enum LineForm { NONE, BESIDE_TEXT, BELOW_TEXT }

const VALUE_ARROW_ICON := preload("uid://ct8wn8m6x4m54")
const VALUE_ARROW_HOVER_ICON := preload("uid://bq8h66v4ie8xl")
const VALUE_ARROW_PRESS_ICON := preload("uid://hhxenhteahv6")
const VALUE_SLIDER_ICON := preload("uid://c7u0yofrpm50a")
## The space of the arrows and beside them, which the text does not use.
## There are 8 pixels between the number and the arrows.
const ARROW_WIDTH := 18
const TEXT_MARGIN := 2.0
const MINIMUM_HEIGHT := 26
const SPACE := 8.0
const LINE_WIDTH := float(ThemeShapes.SLIDER_LINE_WIDTH)
const GRABBER_RADIUS := 4.0
## If a column has less space between the names and the values, the lines are drawn below them.
const SMALLEST_LINE_LENGTH := 32.0
## Smaller sliders only show the value. They can still be dragged.
const SMALLEST_WIDTH_WITH_LINE := 80.0

@export var editable := true:
	set(v):
		editable = v
		queue_redraw()
@export var prefix: String:
	set(v):
		prefix = v
		_reset_display()
@export var suffix: String:
	set(v):
		suffix = v
		_reset_display()
## Size of additional snapping (applied in addition to Range's step).
## This should always be larger than step.
@export var snap_step := 1.0
## If snap_by_default is true, snapping is enabled when Control is NOT held (used for sliding in
## larger steps by default, and smaller steps when holding Control).
## If false, snapping is enabled when Control IS held (used for sliding in smaller steps by
## default, and larger steps when holding Control).
@export var snap_by_default := false
## If show_progress is true it will show the colored progress bar, good for values with a specific
## range. False will hide it, which is good for values that can be any number.
@export var show_progress := true:
	set(v):
		show_progress = v
		_queue_column_update()
		queue_redraw()
@export var show_arrows := true:
	set(v):
		show_arrows = v
		if not _line_edit:
			return
		_value_up_button.visible = v
		_value_down_button.visible = v
		_update_minimum_width()
## If true, the arrows also change the value by snap_step, unless Control is held.
@export var arrows_snap := false
## If true, whole numbers are displayed without decimals.
@export var hide_unneeded_decimals := false
@export var echo_arrow_time := 0.075
@export var allow_global_input_events := false:
	set(v):
		allow_global_input_events = v
		set_process_unhandled_input(allow_global_input_events)
@export var global_increment_action := ""  ## Global shortcut to increment
@export var global_decrement_action := ""  ## Global shortcut to decrement

## If this is not empty, only these values can be chosen. They have to be sorted.
var allowed_values := PackedFloat64Array()
var text_server := TextServerManager.get_primary_interface()
var state := NORMAL
var arrow_is_held := 0  ## Used for arrow button echo behavior. Is 1 for ValueUp, -1 for ValueDown.

var _start_value := value
var _line_edit := LineEdit.new()
var _value_up_button := TextureButton.new()
var _value_down_button := TextureButton.new()
var _timer := Timer.new()
var _is_hovered := false
## The width that has been chosen from the outside, without the space that the numbers need.
var _chosen_minimum_width := 0.0
var _needed_minimum_width := -1.0
var _name_width := 0.0
var _longest_value_width := 0.0
var _line_form := LineForm.NONE
var _line_bounds := Vector2.ZERO  ## The start and the end of the line. Chosen by the column.
var _columns_id := 0  ## See [SliderColumns].
var _last_x := NAN
## What the display depended on when the theme was applied the last time.
var _applied_theme := []


func _init() -> void:
	nine_patch_stretch = true
	stretch_margin_left = 3
	stretch_margin_top = 3
	stretch_margin_right = 3
	stretch_margin_bottom = 3
	theme_type_variation = "ValueSlider"
	if is_layout_rtl():
		fill_mode = FILL_RIGHT_TO_LEFT
	else:
		fill_mode = FILL_LEFT_TO_RIGHT


func _ready() -> void:
	value_changed.connect(_on_value_changed)
	changed.connect(_update_minimum_width)
	changed.connect(_update_text_widths)
	set_process_unhandled_input(allow_global_input_events)
	_reset_display(true)
	if not Engine.is_editor_hint():  # Pixelorama specific code
		_value_up_button.modulate = Global.modulate_icon_color
		_value_down_button.modulate = Global.modulate_icon_color
	_setup_nodes()


func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		_notify_column(what)
	if what == NOTIFICATION_THEME_CHANGED:
		# While the application starts, this often happens without a different theme.
		if state == TYPING or _applied_theme.is_empty() or _applied_theme != _get_theme_state():
			_reset_display(true)
		else:
			queue_redraw()
	elif what == NOTIFICATION_TRANSLATION_CHANGED:
		_reset_display(false)
		if is_layout_rtl():
			fill_mode = FILL_RIGHT_TO_LEFT
		else:
			fill_mode = FILL_LEFT_TO_RIGHT
	elif what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		_is_hovered = what == NOTIFICATION_MOUSE_ENTER
		queue_redraw()


## Draws the name on the left, the value on the right, and a line with a grabber between them.
func _draw() -> void:
	if state == TYPING or Engine.is_editor_hint():
		return
	if _is_hovered and editable:
		var hover := get_theme_stylebox(&"hover", &"IconButton")
		draw_style_box(hover, Rect2(Vector2.ZERO, size))
	var name_color := &"text_sub" if editable else &"text_disabled"
	var value_color := &"value" if editable else &"text_disabled"
	var area := _get_text_area()
	var value_line := _create_value_line(value)
	var value_width := value_line.get_line_width()
	var name_line := TextLine.new()
	name_line.add_string(
		tr(prefix).trim_suffix(":").trim_suffix("："),
		get_theme_font(&"font", &"Label"),
		get_theme_font_size(&"font_size", &"Label")
	)
	name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_line.width = clampf(area.size.x - value_width - SPACE, 1.0, name_line.get_line_width() + 1)
	var y := area.get_center().y
	var line := _get_line_rect()
	var has_line := show_progress and _line_form != LineForm.NONE
	if has_line and _line_form == LineForm.BELOW_TEXT:
		y -= GRABBER_RADIUS - 1
	_draw_line(
		name_line, area.position.x, y, name_line.width, get_theme_color(name_color, &"Design")
	)
	_draw_line(
		value_line,
		area.end.x - value_width,
		y,
		value_width,
		get_theme_color(value_color, &"Design")
	)
	if not has_line:
		return
	var grabber := Vector2(line.position.x + line.size.x * ratio, line.position.y)
	line.size.y = LINE_WIDTH
	_draw_rounded_line(line, get_theme_color(&"border", &"Design"))
	var progress := line
	var start_x := line.position.x + line.size.x * _get_zero_ratio()
	progress.position.x = minf(start_x, grabber.x)
	progress.size.x = absf(grabber.x - start_x)
	if progress.has_area():
		_draw_rounded_line(progress, get_theme_color(value_color, &"Design"))
	grabber.y += LINE_WIDTH / 2
	if is_layout_rtl():
		grabber.x = size.x - grabber.x
	draw_circle(
		grabber,
		GRABBER_RADIUS,
		get_theme_color(&"text" if editable else &"text_disabled", &"Design"),
		true,
		-1.0,
		true
	)


func _unhandled_input(event: InputEvent) -> void:
	if not editable or not (is_visible_in_tree() or is_shown_in_tool()):
		return
	if (
		not global_increment_action.is_empty()
		and event.is_action_pressed(global_increment_action, true)
	):
		_change_value(1, event.ctrl_pressed != snap_by_default)
	elif (
		not global_decrement_action.is_empty()
		and event.is_action_pressed(global_decrement_action, true)
	):
		_change_value(-1, event.ctrl_pressed != snap_by_default)


## Returns [code]true[/code] if this is one of the options of a tool, even if the panel that
## contains the tool is hidden.
func is_shown_in_tool() -> bool:
	var node: Node = self
	while node is Control and node.visible:
		if node.is_in_group(&"ToolNodes"):
			return true
		node = node.get_parent()
	return false


func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	if state == NORMAL:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				state = HELD
				set_meta("mouse_start_position", get_local_mouse_position())
				set_meta("drag_length", _get_drag_length())
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				drag_started.emit()
				_start_value = value
				_change_value(1, event.ctrl_pressed != snap_by_default)
				drag_ended.emit(not is_equal_approx(_start_value, value))
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				drag_started.emit()
				_start_value = value
				_change_value(-1, event.ctrl_pressed != snap_by_default)
				drag_ended.emit(not is_equal_approx(_start_value, value))
				get_viewport().set_input_as_handled()
	elif state == HELD:
		if event.is_action_released("left_mouse"):
			_line_edit.grab_focus()
		elif event is InputEventMouseMotion:
			if get_meta("mouse_start_position").distance_to(get_local_mouse_position()) > 2:
				state = SLIDING
				drag_started.emit()
				set_meta("shift_pressed", event.shift_pressed)
				set_meta("start_ratio", ratio)
				_start_value = value
	elif state == SLIDING:
		if event.is_action_released("left_mouse"):
			state = NORMAL
			drag_ended.emit(not is_equal_approx(_start_value, value))
			remove_meta("mouse_start_position")
			remove_meta("start_ratio")
			remove_meta("shift_pressed")
		if event is InputEventMouseMotion:
			# When pressing/releasing Shift, reset starting values to prevent slider jumping around
			if get_meta("shift_pressed") != event.shift_pressed:
				set_meta("mouse_start_position", get_local_mouse_position())
				set_meta("start_ratio", ratio)
				_start_value = value
				set_meta("shift_pressed", event.shift_pressed)
			var x_delta := 0.0
			if is_layout_rtl():
				x_delta = get_meta("mouse_start_position").x - get_local_mouse_position().x
			else:
				x_delta = get_local_mouse_position().x - get_meta("mouse_start_position").x
			# Slow down to allow for more precision
			if event.shift_pressed:
				x_delta *= 0.1
			if show_progress:
				# NOTE: changing ratio can only happen between [0,1]. We need to increment value
				# even when the bounds have reached
				var new_ratio: float = get_meta("start_ratio") + x_delta / get_meta("drag_length")
				var new_value: float = (
					_start_value + (max_value - min_value) * (new_ratio - get_meta("start_ratio"))
				)
				value = _get_allowed_value(new_value)
			else:
				value = _start_value + x_delta * step
			# Snap when snap_by_default is true, do the opposite when Control is pressed
			if allowed_values.is_empty() and event.ctrl_pressed != snap_by_default:
				value = roundf(value / snap_step) * snap_step
			get_viewport().set_input_as_handled()


## Changes the value by one step in [param direction], which is 1 or -1.
func _change_value(direction: int, uses_snap_step: bool) -> void:
	if allowed_values.is_empty():
		value += (snap_step if uses_snap_step else step) * direction
		return
	var index := allowed_values.bsearch(value, direction < 0)
	if direction < 0:
		index -= 1
	value = allowed_values[clampi(index, 0, allowed_values.size() - 1)]


func _get_allowed_value(new_value: float) -> float:
	var closest := new_value
	var distance := INF
	for allowed_value in allowed_values:
		if absf(allowed_value - new_value) < distance:
			distance = absf(allowed_value - new_value)
			closest = allowed_value
	return closest


## Only called once on _ready().
func _setup_nodes() -> void:
	focus_mode = Control.FOCUS_NONE
	if not Engine.is_editor_hint():
		custom_minimum_size.y = maxf(custom_minimum_size.y, MINIMUM_HEIGHT)
	_line_edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line_edit.self_modulate.a = 0.0
	_line_edit.set_anchors_preset(Control.PRESET_FULL_RECT)
	_line_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_edit.focus_mode = Control.FOCUS_ALL
	_line_edit.text_submitted.connect(_on_line_edit_text_entered)
	_line_edit.focus_entered.connect(_on_line_edit_focus_entered)
	_line_edit.focus_exited.connect(_confirm_text)
	_line_edit.gui_input.connect(_on_line_edit_gui_input)
	add_child(_line_edit)

	_value_up_button.scale.y = -1
	_value_up_button.anchor_left = 1
	_value_up_button.anchor_right = 1
	_value_up_button.focus_mode = Control.FOCUS_NONE
	_value_up_button.add_to_group("UIButtons")
	_value_up_button.button_down.connect(_on_value_button_down.bind(1))
	_value_up_button.button_up.connect(_on_value_button_up)
	add_child(_value_up_button)

	_value_down_button.anchor_left = 1
	_value_down_button.anchor_top = 1
	_value_down_button.anchor_right = 1
	_value_down_button.anchor_bottom = 1
	_value_down_button.focus_mode = Control.FOCUS_NONE
	_value_down_button.add_to_group("UIButtons")
	_value_down_button.button_down.connect(_on_value_button_down.bind(-1))
	_value_down_button.button_up.connect(_on_value_button_up)
	add_child(_value_down_button)
	_place_arrows()

	_timer.timeout.connect(_on_timer_timeout)
	add_child(_timer)


## The arrows are in the corners on the right side. Their size depends on the theme.
func _place_arrows() -> void:
	var up_size := _value_up_button.get_combined_minimum_size()
	_value_up_button.offset_left = -up_size.x
	_value_up_button.offset_right = 0
	_value_up_button.offset_top = up_size.y
	_value_up_button.offset_bottom = up_size.y * 2
	var down_size := _value_down_button.get_combined_minimum_size()
	_value_down_button.offset_left = -down_size.x
	_value_down_button.offset_right = 0
	_value_down_button.offset_top = -down_size.y
	_value_down_button.offset_bottom = 0


func _on_value_changed(_value: float) -> void:
	_reset_display()


func _on_line_edit_gui_input(event: InputEvent) -> void:
	if state == TYPING:
		if event is InputEventKey and event.keycode == KEY_ESCAPE:
			_confirm_text(false)  # Cancel
			_line_edit.release_focus()


## When pressing enter, release focus, which will call _confirm_text on focus_exited signal
func _on_line_edit_text_entered(_new_text: String) -> void:
	_line_edit.release_focus()


func _on_line_edit_focus_entered() -> void:
	state = TYPING
	drag_started.emit()
	_start_value = value
	_line_edit.text = _format_float_string(true)
	_line_edit.editable = true
	_line_edit.selecting_enabled = true
	_line_edit.select_all()
	_line_edit.caret_column = _line_edit.text.length()
	_line_edit.self_modulate.a = 1.0
	queue_redraw()


## Called on LineEdit's focus_exited signal
## If confirm is false it will cancel setting value
func _confirm_text(confirm := true) -> void:
	if state != TYPING:
		return
	state = NORMAL
	if confirm:
		var expression := Expression.new()
		var error := expression.parse(_line_edit.text, [])
		if error != OK:
			_reset_display(true)
			return
		var result = expression.execute([], null, true)
		if expression.has_execute_failed() or not (result is int or result is float):
			_reset_display(true)
			return
		value = _get_allowed_value(result)
	drag_ended.emit(not is_equal_approx(_start_value, value))
	_reset_display(true)


## Uses the number that is being typed, if there is one.
func finish_typing() -> void:
	if state == TYPING:
		_line_edit.release_focus()


func set_value_no_signal_update_display(new_value: float) -> void:
	set_value_no_signal(new_value)
	_reset_display()


func _reset_display(theme_has_changed := false) -> void:
	_line_edit.selecting_enabled = false  # Remove the selection
	_line_edit.editable = false
	_line_edit.self_modulate.a = 0.0
	queue_redraw()
	if theme_has_changed and not Engine.is_editor_hint():
		if has_theme_icon(&"texture_under", &"ValueSlider"):
			texture_under = get_theme_icon(&"texture_under", &"ValueSlider")
		else:
			texture_under = VALUE_SLIDER_ICON

#		texture_over = get_theme_icon("texture_over", "ValueSlider")
		if has_theme_icon(&"texture_under", &"ValueSlider"):
			texture_progress = get_theme_icon(&"texture_progress", &"ValueSlider")
		else:
			texture_progress = VALUE_SLIDER_ICON
		if has_theme_icon(&"arrow_normal", &"ValueSlider"):
			_value_up_button.texture_normal = get_theme_icon(&"arrow_normal", &"ValueSlider")
			_value_down_button.texture_normal = get_theme_icon(&"arrow_normal", &"ValueSlider")
		else:
			_value_up_button.texture_normal = VALUE_ARROW_ICON
			_value_down_button.texture_normal = VALUE_ARROW_ICON
		if has_theme_icon(&"arrow_pressed", &"ValueSlider"):
			_value_up_button.texture_pressed = get_theme_icon(&"arrow_pressed", &"ValueSlider")
			_value_down_button.texture_pressed = get_theme_icon(&"arrow_pressed", &"ValueSlider")
		else:
			_value_up_button.texture_pressed = VALUE_ARROW_PRESS_ICON
			_value_down_button.texture_pressed = VALUE_ARROW_PRESS_ICON
		if has_theme_icon(&"arrow_pressed", &"ValueSlider"):
			_value_up_button.texture_hover = get_theme_icon(&"arrow_pressed", &"ValueSlider")
			_value_down_button.texture_hover = get_theme_icon(&"arrow_pressed", &"ValueSlider")
		else:
			_value_up_button.texture_hover = VALUE_ARROW_HOVER_ICON
			_value_down_button.texture_hover = VALUE_ARROW_HOVER_ICON

		_line_edit.add_theme_font_override(&"font", get_theme_font(&"font", &"ValueSlider"))
		_line_edit.add_theme_font_size_override(
			&"font_size", get_theme_font_size(&"font_size", &"ValueSlider")
		)
		_place_arrows()
		editable = editable  # Call the setter
		# Everything is drawn by this class.
		tint_under = Color.TRANSPARENT
		tint_progress = Color.TRANSPARENT
		var line_edit_style_box := get_theme_stylebox(&"normal", &"LineEdit").duplicate()
		line_edit_style_box.content_margin_top = 0
		line_edit_style_box.content_margin_bottom = 0
		line_edit_style_box.content_margin_left = 4
		line_edit_style_box.content_margin_right = ARROW_WIDTH + 2 if show_arrows else 4
		for item: StringName in [&"normal", &"read_only"]:
			_line_edit.add_theme_stylebox_override(item, line_edit_style_box)
	_line_edit.text = _format_float_string()
	_update_minimum_width()
	_update_text_widths()
	if theme_has_changed:
		_applied_theme = _get_theme_state()


## Returns everything that [method _reset_display] uses.
func _get_theme_state() -> Array:
	var theme_state := [
		is_inside_tree(),
		custom_minimum_size.x,
		[min_value, max_value, value, step, snap_step],
		[tr(prefix), tr(suffix), show_arrows, hide_unneeded_decimals, localize_numeral_system],
		get_theme_font(&"font", &"ValueSlider"),
		get_theme_font_size(&"font_size", &"ValueSlider"),
		get_theme_font(&"font", &"Label"),
		get_theme_font_size(&"font_size", &"Label"),
		get_theme_stylebox(&"normal", &"LineEdit"),
	]
	for icon_name: StringName in [
		&"texture_under", &"texture_progress", &"arrow_normal", &"arrow_pressed"
	]:
		var has_icon := has_theme_icon(icon_name, &"ValueSlider")
		var icon := get_theme_icon(icon_name, &"ValueSlider") if has_icon else null
		theme_state.append([icon, icon.get_size() if icon else Vector2.ZERO])
	return theme_state


func _get_text_area() -> Rect2:
	var width := size.x - (ARROW_WIDTH if show_arrows else 0) - TEXT_MARGIN * 2
	return Rect2(TEXT_MARGIN, 0.0, maxf(width, 1.0), size.y)


## Makes the slider wide enough for the longest number of its range,
## so that numbers are not cut off, and the width does not change together with the value.
func _update_minimum_width() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if custom_minimum_size.x != _needed_minimum_width:
		_chosen_minimum_width = custom_minimum_size.x
	var width := _get_longest_value_width() + TEXT_MARGIN * 2
	if show_arrows:
		width += ARROW_WIDTH
	_needed_minimum_width = maxf(_chosen_minimum_width, ceilf(width))
	custom_minimum_size.x = _needed_minimum_width


func _get_longest_value_width() -> float:
	var width := 0.0
	for number: float in [min_value, max_value, value]:
		width = maxf(width, _create_value_line(number).get_line_width())
	return width


## Tells the column about everything that can change the places of the lines.
func _notify_column(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			set_notify_transform(true)
			_columns_id = SliderColumns.add(self)
		NOTIFICATION_EXIT_TREE:
			SliderColumns.remove(self, _columns_id)
			_columns_id = 0
		NOTIFICATION_RESIZED, NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_TRANSLATION_CHANGED:
			_queue_column_update()
		NOTIFICATION_LAYOUT_DIRECTION_CHANGED:
			_queue_column_update()
		NOTIFICATION_TRANSFORM_CHANGED:
			if global_position.x != _last_x:  # Not while scrolling.
				_last_x = global_position.x
				_queue_column_update()


func _queue_column_update() -> void:
	if _columns_id != 0:
		SliderColumns.queue_update(_columns_id)


func _update_text_widths() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var name_width := 0.0
	var display_name := tr(prefix).trim_suffix(":").trim_suffix("：")
	if not display_name.is_empty():
		var font := get_theme_font(&"font", &"Label")
		var font_size := get_theme_font_size(&"font_size", &"Label")
		name_width = font.get_string_size(display_name, 0, -1, font_size).x + SPACE
	var value_width := _get_longest_value_width()
	if name_width == _name_width and value_width == _longest_value_width:
		return
	_name_width = name_width
	_longest_value_width = value_width
	_queue_column_update()


## Returns the start and the end of the line that fits between the texts of this slider,
## measured from the side where the text starts.
func get_own_line_bounds() -> Vector2:
	var area := _get_text_area()
	return Vector2(
		area.position.x + _name_width + GRABBER_RADIUS,
		area.end.x - _longest_value_width - SPACE - GRABBER_RADIUS
	)


## Like [method get_own_line_bounds], but for a line that is below the texts.
func get_wide_line_bounds() -> Vector2:
	var area := _get_text_area()
	return Vector2(area.position.x + GRABBER_RADIUS, area.end.x - GRABBER_RADIUS)


func has_space_for_line() -> bool:
	return _get_text_area().size.x >= SMALLEST_WIDTH_WITH_LINE


## Called by [SliderColumns] with the place that all of the lines of the column have.
func set_line(form: LineForm, bounds: Vector2) -> void:
	if form == _line_form and bounds.is_equal_approx(_line_bounds):
		return
	_line_form = form
	_line_bounds = bounds
	queue_redraw()


## Returns the area of the line, without its thickness.
func _get_line_rect() -> Rect2:
	SliderColumns.update_if_queued(_columns_id)
	var y := (size.y - LINE_WIDTH) / 2
	if _line_form != LineForm.BESIDE_TEXT:
		y = size.y - GRABBER_RADIUS - LINE_WIDTH / 2
	return Rect2(_line_bounds.x, y, maxf(_line_bounds.y - _line_bounds.x, 1), 0)


## The grabber follows the mouse if the line is being dragged.
## Dragging the texts needs longer movements, which is more precise.
func _get_drag_length() -> float:
	var line := _get_line_rect()
	var x := get_local_mouse_position().x
	if is_layout_rtl():
		x = size.x - x
	if (
		x >= line.position.x - SPACE
		and x <= line.end.x + SPACE
		and line.size.x > SMALLEST_LINE_LENGTH
	):
		return line.size.x
	return size.x


## Returns [param number] the way it is displayed, including the unit.
func get_value_text(number: float) -> String:
	return (_format_number(number) + " " + tr(suffix)).strip_edges()


func _create_value_line(number: float) -> TextLine:
	var line := TextLine.new()
	line.add_string(
		get_value_text(number),
		get_theme_font(&"font", &"ValueSlider"),
		get_theme_font_size(&"font_size", &"ValueSlider")
	)
	return line


func _draw_line(line: TextLine, x: float, center_y: float, width: float, color: Color) -> void:
	if is_layout_rtl():
		x = size.x - x - width
	line.draw(get_canvas_item(), Vector2(x, center_y - line.get_size().y / 2).round(), color)


func _draw_rounded_line(rect: Rect2, color: Color) -> void:
	if is_layout_rtl():
		rect.position.x = size.x - rect.end.x
	var radius := maxf(minf(LINE_WIDTH, rect.size.x) / 2, 0.6)
	var inner := rect.grow_individual(-radius, 0, -radius, 0)
	# Style boxes with such small corners look like they have none. The soft edge of the circles
	# is outside of their radius.
	for x: float in [inner.position.x, inner.end.x]:
		draw_circle(Vector2(x, rect.get_center().y), radius - 0.5, color, true, -1.0, true)
	draw_rect(inner, color)


## Where the colored part of the line begins, which is at 0 if there are negative values.
func _get_zero_ratio() -> float:
	if min_value >= 0 or is_equal_approx(min_value, max_value):
		return 0.0
	return inverse_lerp(min_value, max_value, minf(0.0, max_value))


## Format the value string so that integers won't appear as floats.
func _format_float_string(is_typing := false) -> String:
	var float_str := _format_number(value)
	if is_typing:
		return float_str
	return str(tr(prefix), " ", float_str, " ", tr(suffix)).strip_edges()


func _format_number(number: float) -> String:
	var format_string := "%*.*f"
	var split_str := str(minf(step, snap_step)).split(".")
	var n_of_decimals := 0
	if split_str.size() > 1:
		var decimal_str := split_str[1]
		if str_to_var(decimal_str) != 0:
			n_of_decimals = split_str[1].length()
	if hide_unneeded_decimals and is_equal_approx(number, roundf(number)):
		n_of_decimals = 0
	var float_str := format_string % [0, n_of_decimals, number]
	if localize_numeral_system:
		float_str = text_server.format_number(float_str)
	return float_str


func _on_value_button_down(direction: int) -> void:
	if not editable:
		return
	_start_value = value
	drag_started.emit()
	# Direction is either 1 or -1
	_change_value(direction, _do_arrows_snap())
	arrow_is_held = direction
	_timer.wait_time = echo_arrow_time * 8  # 0.6 with the default value
	_timer.one_shot = true
	_timer.start()


func _on_value_button_up() -> void:
	drag_ended.emit(not is_equal_approx(_start_value, value))
	arrow_is_held = 0
	_timer.stop()


func _do_arrows_snap() -> bool:
	return Input.is_action_pressed("ctrl") != arrows_snap


## Echo behavior. If the user keeps pressing the button, the value keeps changing.
func _on_timer_timeout() -> void:
	if arrow_is_held == 0:
		_timer.stop()
		return
	_change_value(arrow_is_held, _do_arrows_snap())
	if _timer.one_shot:
		_timer.wait_time = echo_arrow_time
		_timer.one_shot = false
		_timer.start()
