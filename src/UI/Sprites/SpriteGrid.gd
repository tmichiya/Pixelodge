class_name SpriteGrid
extends Control
## Shows the layers and frames of the current [SpriteClip] as a table of parts.

signal frame_menu_requested
signal layer_menu_requested
signal cell_menu_requested
signal layer_properties_requested(layer: SpriteLayer)
signal tag_menu_requested(tag: SpriteTag)
signal tag_properties_requested(tag: SpriteTag)

enum Area { NONE, NUMBERS, DURATIONS, INCLUSION, TAGS, VISIBILITY, LAYERS, CELLS }
enum Drag { NONE, INCLUSION, VISIBILITY, FRAMES, LAYERS, PARTS, SCRUB, LAYER_WIDTH, TAG }
enum TagPart { WHOLE, START, END }

const NUMBER_HEIGHT := 20
const DURATION_HEIGHT := 18
const INCLUSION_HEIGHT := 14
const TAG_HEIGHT := 16
const FRAME_HEADER_HEIGHT := NUMBER_HEIGHT + DURATION_HEIGHT + INCLUSION_HEIGHT
const VISIBILITY_WIDTH := 22
const GROUP_HEIGHT := 22
const INDENT := 10
const DRAG_THRESHOLD := 6.0
const VISIBLE_ICON := preload("res://assets/graphics/layers/layer_visible.svg")
const INVISIBLE_ICON := preload("res://assets/graphics/layers/layer_invisible.svg")
const EXPANDED_ICON := preload("res://assets/graphics/layers/group_expanded.svg")
const COLLAPSED_ICON := preload("res://assets/graphics/layers/group_collapsed.svg")

var cell_size := 48
var layer_width := 110
var scroll := Vector2.ZERO
var header_height := FRAME_HEADER_HEIGHT  ## Includes the tags.
var h_scroll_bar := HScrollBar.new()
var v_scroll_bar := VScrollBar.new()
var duration_edit := LineEdit.new()

var _sprites: SpriteClips
var _drag := Drag.NONE
var _drag_start := Vector2.ZERO
var _drag_value := false
var _is_drag_active := false  ## Turns true when the cursor has moved far enough.
var _drop_position := Vector2.ZERO
var _click_was_on_selection := false
var _tag_rows: Dictionary[SpriteTag, int] = {}
var _dragged_tag: SpriteTag
var _dragged_tag_part := TagPart.WHOLE
var _dragged_tag_range := Vector2i.ZERO  ## What the range is going to be after the drag.


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(200, 100)
	for bar: ScrollBar in [h_scroll_bar, v_scroll_bar]:
		bar.value_changed.connect(_on_scrolled)
		add_child(bar)
	duration_edit.visible = false
	duration_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	duration_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	duration_edit.text_changed.connect(_on_duration_edit_text_changed)
	duration_edit.gui_input.connect(_on_duration_edit_gui_input)
	duration_edit.focus_exited.connect(duration_edit.hide)
	add_child(duration_edit)
	resized.connect(refresh)


func _draw() -> void:
	if _sprites == null:
		return
	var clip := _sprites.get_current()
	var font := get_theme_font(&"font", &"Label")
	var font_size := 12
	var text_color := get_theme_color(&"font_color", &"Label")
	var line_color := Color(text_color, 0.15)
	var selection_color := Color(text_color, 0.15)
	var current_color := Color(text_color, 0.3)
	var rows := get_rows()
	# The cells are drawn first, and get covered by the headers.
	for layer_index in rows:
		var row := rows[layer_index]
		if row.end.y < header_height or row.position.y > size.y:
			continue
		_draw_cells(clip, layer_index, row, line_color)
	var background := get_theme_stylebox(&"panel", &"Panel")
	draw_style_box(background, Rect2(0, 0, get_cells_left(), size.y))
	for layer_index in rows:
		var row := rows[layer_index]
		if row.end.y < header_height or row.position.y > size.y:
			continue
		var layer := clip.layers[layer_index]
		if layer.label_color.a > 0:
			draw_rect(Rect2(0, row.position.y, VISIBILITY_WIDTH, row.size.y), layer.label_color)
		if layer_index == clip.current_layer:
			draw_rect(row, current_color)
		elif layer_index in clip.selected_layers:
			draw_rect(row, selection_color)
		var center := row.position.y + row.size.y / 2
		var alpha := 1.0 if clip.is_layer_visible(layer) else 0.4
		_draw_icon(
			VISIBLE_ICON if layer.visible else INVISIBLE_ICON,
			Vector2(VISIBILITY_WIDTH / 2.0, center),
			alpha
		)
		var left := VISIBILITY_WIDTH + clip.get_layer_depth(layer) * INDENT + 4.0
		if layer.is_group:
			_draw_icon(
				EXPANDED_ICON if layer.expanded else COLLAPSED_ICON, Vector2(left + 9, center)
			)
			left += 22
		var text := layer.name + (" →" if layer.inherits_parts else "")
		draw_string(
			font,
			Vector2(left, center + font_size / 2.0 - 2),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(get_cells_left() - left - 4, 1),
			font_size,
			Color(text_color, alpha)
		)
		draw_line(Vector2(0, row.end.y), Vector2(get_cells_left(), row.end.y), line_color)
	draw_style_box(background, Rect2(0, 0, size.x, header_height))
	for frame_index in clip.frames.size():
		var column := get_column(frame_index)
		if column.end.x < get_cells_left() or column.position.x > size.x:
			continue
		var frame := clip.frames[frame_index]
		if frame_index == clip.current_frame:
			draw_rect(column, current_color)
		elif frame_index in clip.selected_frames:
			draw_rect(column, selection_color)
		var texts := [str(frame_index + 1), String.num(frame.duration, 2)]
		for i in 2:
			draw_string(
				font,
				Vector2(column.position.x, [NUMBER_HEIGHT, NUMBER_HEIGHT + DURATION_HEIGHT][i] - 5),
				texts[i],
				HORIZONTAL_ALIGNMENT_CENTER,
				cell_size,
				font_size - i,
				Color(text_color, 1.0 if frame.is_included else 0.4)
			)
		var circle_center := Vector2(
			column.get_center().x, FRAME_HEADER_HEIGHT - INCLUSION_HEIGHT / 2.0
		)
		if frame.is_included:
			draw_circle(circle_center, 4, text_color)
		draw_line(Vector2(column.end.x, 0), Vector2(column.end.x, header_height), line_color)
	_draw_tags(clip, font)
	# Covers the headers of the frames that are scrolled out of view.
	draw_style_box(background, Rect2(0, 0, get_cells_left(), header_height))
	draw_line(Vector2(0, header_height), Vector2(size.x, header_height), current_color)
	draw_line(Vector2(get_cells_left(), 0), Vector2(get_cells_left(), size.y), current_color)
	_draw_drop_position(text_color)


## The right button does nothing where there is no frame, layer or tag.
func is_empty_at(point: Vector2) -> bool:
	var clip := _sprites.get_current()
	var frame_index := get_frame_at(point)
	var has_frame := frame_index >= 0 and frame_index < clip.frames.size()
	match get_area_at(point):
		Area.NONE:
			return true
		Area.NUMBERS:
			return false
		Area.TAGS:
			return not clip.tags.any(func(tag): return get_tag_rect(tag).has_point(point))
		Area.VISIBILITY, Area.LAYERS:
			return get_layer_at(point) == -1
		Area.CELLS:
			return get_layer_at(point) == -1 or not has_frame
	return not has_frame


func _gui_input(event: InputEvent) -> void:
	if _sprites == null:
		return
	if event is InputEventMouseButton:
		if event.pressed:
			if not _handle_wheel(event):
				_press(event)
		elif _drag != Drag.NONE:
			_release(event)
		accept_event()
	elif event is InputEventMouseMotion:
		if _drag != Drag.NONE:
			_drag_to(event)
		mouse_default_cursor_shape = (
			Control.CURSOR_HSPLIT
			if absf(event.position.x - get_cells_left()) < 3
			else Control.CURSOR_ARROW
		)


func set_sprites(sprites: SpriteClips) -> void:
	_sprites = sprites
	_drag = Drag.NONE
	refresh()


## Has to be called when the clips have changed.
func refresh() -> void:
	if _sprites == null:
		return
	var clip := _sprites.get_current()
	_update_tag_rows(clip)
	var content := Vector2(clip.frames.size() * cell_size, 0)
	for i in clip.layers.size():
		if clip.is_layer_shown_in_list(clip.layers[i]):
			content.y += _get_row_height(clip.layers[i])
	var bar_size := 8.0
	var view := size - Vector2(get_cells_left(), header_height)
	h_scroll_bar.position = Vector2(get_cells_left(), size.y - bar_size)
	h_scroll_bar.size = Vector2(view.x, bar_size)
	v_scroll_bar.position = Vector2(size.x - bar_size, header_height)
	v_scroll_bar.size = Vector2(bar_size, view.y)
	h_scroll_bar.max_value = content.x + cell_size
	h_scroll_bar.page = view.x
	h_scroll_bar.visible = h_scroll_bar.max_value > view.x
	v_scroll_bar.max_value = content.y + GROUP_HEIGHT
	v_scroll_bar.page = view.y
	v_scroll_bar.visible = v_scroll_bar.max_value > view.y
	_on_scrolled()


func ensure_current_cell_visible() -> void:
	var clip := _sprites.get_current()
	var column := get_column(clip.current_frame)
	if column.position.x < get_cells_left():
		h_scroll_bar.value += column.position.x - get_cells_left()
	elif column.end.x > size.x:
		h_scroll_bar.value += column.end.x - size.x
	var rows := get_rows()
	if clip.current_layer in rows:
		var row := rows[clip.current_layer]
		if row.position.y < header_height:
			v_scroll_bar.value += row.position.y - header_height
		elif row.end.y > size.y:
			v_scroll_bar.value += row.end.y - size.y


func get_cells_left() -> float:
	return VISIBILITY_WIDTH + layer_width


## Returns the areas that the layers have in the list, without the ones in collapsed groups.
func get_rows() -> Dictionary[int, Rect2]:
	var clip := _sprites.get_current()
	var rows: Dictionary[int, Rect2] = {}
	var y := header_height - scroll.y
	for i in clip.layers.size():
		if clip.is_layer_shown_in_list(clip.layers[i]):
			var height := _get_row_height(clip.layers[i])
			rows[i] = Rect2(0, y, get_cells_left(), height)
			y += height
	return rows


## Returns the area of a frame in the header.
func get_column(frame_index: int) -> Rect2:
	return Rect2(get_cells_left() + frame_index * cell_size - scroll.x, 0, cell_size, header_height)


func get_area_at(point: Vector2) -> Area:
	if point.x >= get_cells_left():
		if point.y < NUMBER_HEIGHT:
			return Area.NUMBERS
		if point.y < NUMBER_HEIGHT + DURATION_HEIGHT:
			return Area.DURATIONS
		if point.y < FRAME_HEADER_HEIGHT:
			return Area.INCLUSION
		return Area.TAGS if point.y < header_height else Area.CELLS
	if point.y < header_height:
		return Area.NONE
	return Area.VISIBILITY if point.x < VISIBILITY_WIDTH else Area.LAYERS


## Returns the area of a tag in the header.
func get_tag_rect(tag: SpriteTag) -> Rect2:
	var tag_range := Vector2i(tag.from, tag.to)
	if _drag == Drag.TAG and tag == _dragged_tag:
		tag_range = _dragged_tag_range
	var start := get_column(tag_range.x).position.x
	return Rect2(
		start,
		FRAME_HEADER_HEIGHT + _tag_rows.get(tag, 0) * TAG_HEIGHT,
		get_column(tag_range.y).end.x - start,
		TAG_HEIGHT
	)


## Returns the index of the frame at the horizontal position of [param point].
## The result can be outside of the range of existing frames.
func get_frame_at(point: Vector2) -> int:
	return floori((point.x - get_cells_left() + scroll.x) / cell_size)


## Returns -1 if there is no layer.
func get_layer_at(point: Vector2) -> int:
	var rows := get_rows()
	for layer_index in rows:
		if point.y >= rows[layer_index].position.y and point.y < rows[layer_index].end.y:
			return layer_index
	return -1


func edit_duration(frame_index: int) -> void:
	var clip := _sprites.get_current()
	if frame_index < 0 or frame_index >= clip.frames.size():
		return
	if not frame_index in clip.selected_frames:
		_sprites.select_cell(frame_index, clip.current_layer)
	var column := get_column(frame_index)
	duration_edit.show()
	duration_edit.position = Vector2(column.position.x, NUMBER_HEIGHT - 4)
	duration_edit.size = Vector2(cell_size, DURATION_HEIGHT)
	duration_edit.text = String.num(clip.frames[frame_index].duration, 2)
	duration_edit.set_meta(&"frame", frame_index)
	duration_edit.grab_focus()
	duration_edit.select_all()


func _draw_cells(clip: SpriteClip, layer_index: int, row: Rect2, line_color: Color) -> void:
	var layer := clip.layers[layer_index]
	for frame_index in clip.frames.size():
		var column := get_column(frame_index)
		if column.end.x < get_cells_left() or column.position.x > size.x:
			continue
		var cell := Rect2(column.position.x, row.position.y, cell_size, row.size.y)
		var is_selected := (
			frame_index in clip.selected_frames and layer_index in clip.selected_layers
		)
		if is_selected:
			draw_rect(cell, Color(line_color, 0.25))
		if not layer.is_group:
			var part := clip.get_part(frame_index, layer, true)
			if part:
				var is_inherited := not layer.id in clip.frames[frame_index].parts
				_draw_part(part, cell.grow(-3), is_inherited)
				if is_inherited:
					draw_string(
						get_theme_font(&"font", &"Label"), cell.position + Vector2(3, 13), "→"
					)
		draw_rect(cell, line_color, false)
		if frame_index == clip.current_frame and layer_index == clip.current_layer:
			draw_rect(cell.grow(-1), get_theme_color(&"font_color", &"Label"), false, 2)


## Tags that overlap are put in different rows.
func _update_tag_rows(clip: SpriteClip) -> void:
	_tag_rows.clear()
	var row_count := 0
	for tag in clip.tags:
		var row := 0
		while _tag_rows.keys().any(
			func(other: SpriteTag):
				return _tag_rows[other] == row and other.from <= tag.to and other.to >= tag.from
		):
			row += 1
		_tag_rows[tag] = row
		row_count = maxi(row_count, row + 1)
	header_height = FRAME_HEADER_HEIGHT + row_count * TAG_HEIGHT


func _draw_tags(clip: SpriteClip, font: Font) -> void:
	for tag in clip.tags:
		var rect := get_tag_rect(tag).grow_individual(-1, -1, -1, -1)
		draw_rect(rect, tag.color)
		var text_color := Color.BLACK if tag.color.get_luminance() > 0.5 else Color.WHITE
		draw_string(
			font,
			rect.position + Vector2(4, TAG_HEIGHT - 5),
			tag.name,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(rect.size.x - 6, 1),
			11,
			text_color
		)


func _draw_part(part: SpritePart, area: Rect2, is_inherited: bool) -> void:
	var texture := _sprites.renderer.get_part_texture(part)
	var texture_size := texture.get_size()
	var ratio := minf(area.size.x / texture_size.x, area.size.y / texture_size.y)
	var draw_size := texture_size * minf(ratio, 4.0)
	draw_texture_rect(
		texture,
		Rect2(area.get_center() - draw_size / 2, draw_size),
		false,
		Color(1, 1, 1, 0.35 if is_inherited else 1.0)
	)


func _draw_icon(icon: Texture2D, center: Vector2, alpha := 1.0) -> void:
	var color := Color(Global.modulate_icon_color, alpha)
	draw_texture(icon, (center - icon.get_size() / 2).round(), color)


func _draw_drop_position(color: Color) -> void:
	if not _is_drag_active:
		return
	match _drag:
		Drag.FRAMES:
			var x := get_column(_get_frame_gap(_drop_position)).position.x
			draw_line(Vector2(x, 0), Vector2(x, size.y), color, 3)
		Drag.PARTS:
			var clip := _sprites.get_current()
			var rows := get_rows()
			var move := _get_cell_movement(_drop_position)
			for layer_index in clip.selected_layers:
				if not layer_index + move.y in rows:
					continue
				for frame_index in clip.selected_frames:
					var column := get_column(frame_index + move.x)
					var row := rows[layer_index + move.y]
					draw_rect(
						Rect2(column.position.x, row.position.y, cell_size, row.size.y),
						color,
						false,
						3
					)
		Drag.LAYERS:
			var drop := _get_layer_drop(_drop_position)
			if drop.is_empty():
				return
			if drop.inside:
				draw_rect(drop.row, color, false, 3)
			else:
				var y: float = drop.row.end.y if drop.below else drop.row.position.y
				draw_line(Vector2(VISIBILITY_WIDTH, y), Vector2(get_cells_left(), y), color, 3)


func _handle_wheel(event: InputEventMouseButton) -> bool:
	var direction := 0
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
		direction = -1
	elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
		direction = 1
	if direction == 0:
		return false
	if event.is_command_or_control_pressed():
		cell_size = clampi(cell_size - direction * 8, 24, 160)
		refresh()
	elif (
		event.shift_pressed
		or event.button_index in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
	):
		h_scroll_bar.value += direction * cell_size / 2.0
	else:
		v_scroll_bar.value += direction * cell_size / 2.0
	return true


func _press(event: InputEventMouseButton) -> void:
	var clip := _sprites.get_current()
	var frame_index := get_frame_at(event.position)
	var layer_index := get_layer_at(event.position)
	var has_frame := frame_index >= 0 and frame_index < clip.frames.size()
	var is_right := event.button_index == MOUSE_BUTTON_RIGHT
	if event.button_index != MOUSE_BUTTON_LEFT and not is_right:
		return
	_drag_start = event.position
	_is_drag_active = false
	_click_was_on_selection = false
	if not is_right and absf(event.position.x - get_cells_left()) < 3:
		_drag = Drag.LAYER_WIDTH
		return
	match get_area_at(event.position):
		Area.NUMBERS:
			if has_frame:
				_select_frame(frame_index, event)
				_drag = Drag.SCRUB if is_right else Drag.FRAMES
			elif is_right:
				frame_menu_requested.emit()
		Area.DURATIONS:
			if has_frame and not is_right:
				edit_duration(frame_index)
		Area.INCLUSION:
			if has_frame and not is_right:
				_drag = Drag.INCLUSION
				_drag_value = not clip.frames[frame_index].is_included
				_set_included(frame_index)
		Area.TAGS:
			_press_tag(event)
		Area.VISIBILITY:
			if layer_index != -1 and not is_right:
				_drag = Drag.VISIBILITY
				_drag_value = not clip.layers[layer_index].visible
				_set_layer_visible(layer_index)
		Area.LAYERS:
			if layer_index != -1:
				_press_layer(layer_index, event)
		Area.CELLS:
			if layer_index != -1 and has_frame:
				_press_cell(frame_index, layer_index, event)


func _press_tag(event: InputEventMouseButton) -> void:
	for tag in _sprites.get_current().tags:
		var rect := get_tag_rect(tag)
		if not rect.has_point(event.position):
			continue
		if event.button_index == MOUSE_BUTTON_RIGHT:
			tag_menu_requested.emit(tag)
			return
		_dragged_tag = tag
		_dragged_tag_range = Vector2i(tag.from, tag.to)
		_dragged_tag_part = TagPart.WHOLE
		if event.position.x < rect.position.x + 6:
			_dragged_tag_part = TagPart.START
		elif event.position.x > rect.end.x - 6:
			_dragged_tag_part = TagPart.END
		_drag = Drag.TAG
		return


func _drag_tag(point: Vector2) -> void:
	var last_frame := _sprites.get_current().frames.size() - 1
	var frame_index := clampi(get_frame_at(point), 0, last_frame)
	var from := _dragged_tag.from
	var to := _dragged_tag.to
	match _dragged_tag_part:
		TagPart.START:
			from = mini(frame_index, to)
		TagPart.END:
			to = maxi(frame_index, from)
		TagPart.WHOLE:
			var movement := clampi(frame_index - get_frame_at(_drag_start), -from, last_frame - to)
			from += movement
			to += movement
	_dragged_tag_range = Vector2i(from, to)


func _press_layer(layer_index: int, event: InputEventMouseButton) -> void:
	var clip := _sprites.get_current()
	var layer := clip.layers[layer_index]
	var is_right := event.button_index == MOUSE_BUTTON_RIGHT
	var arrow_left := VISIBILITY_WIDTH + clip.get_layer_depth(layer) * INDENT
	if layer.is_group and not is_right:
		if event.position.x > arrow_left and event.position.x < arrow_left + 24:
			layer.expanded = not layer.expanded
			refresh()
			return
	if event.double_click and not is_right:
		layer_properties_requested.emit(layer)
		return
	_select_layer(layer_index, event)
	if is_right:
		layer_menu_requested.emit()
	else:
		_drag = Drag.LAYERS


func _press_cell(frame_index: int, layer_index: int, event: InputEventMouseButton) -> void:
	var clip := _sprites.get_current()
	var is_selected := frame_index in clip.selected_frames and layer_index in clip.selected_layers
	if event.shift_pressed:
		_sprites.set_selection(
			_get_range(clip.current_frame, frame_index), _get_range(clip.current_layer, layer_index)
		)
	elif is_selected:
		_click_was_on_selection = true
		clip.current_frame = frame_index
		clip.current_layer = layer_index
		_sprites.changed.emit()
	else:
		_sprites.select_cell(frame_index, layer_index)
	_drag = Drag.SCRUB if event.button_index == MOUSE_BUTTON_RIGHT else Drag.PARTS


func _drag_to(event: InputEventMouseMotion) -> void:
	if event.position.distance_to(_drag_start) > DRAG_THRESHOLD:
		_is_drag_active = true
	_drop_position = event.position
	match _drag:
		Drag.LAYER_WIDTH:
			layer_width = clampi(int(event.position.x) - VISIBILITY_WIDTH, 40, int(size.x) - 80)
			refresh()
		Drag.INCLUSION:
			_set_included(get_frame_at(event.position))
		Drag.VISIBILITY:
			_set_layer_visible(get_layer_at(event.position))
		Drag.TAG:
			_drag_tag(event.position)
		Drag.SCRUB:
			if _is_drag_active:
				var clip := _sprites.get_current()
				var frame_index := clampi(get_frame_at(event.position), 0, clip.frames.size() - 1)
				if frame_index != clip.current_frame:
					_sprites.select_cell(frame_index, clip.current_layer)
	queue_redraw()


func _release(event: InputEventMouseButton) -> void:
	var drag := _drag
	var was_active := _is_drag_active
	_drag = Drag.NONE
	_is_drag_active = false
	queue_redraw()
	var copy := event.is_command_or_control_pressed()
	var clip := _sprites.get_current()
	if not was_active:
		if drag == Drag.SCRUB:
			if get_area_at(event.position) == Area.NUMBERS:
				frame_menu_requested.emit()
			else:
				cell_menu_requested.emit()
		elif drag == Drag.TAG:
			tag_properties_requested.emit(_dragged_tag)
		elif drag == Drag.PARTS and _click_was_on_selection and not event.shift_pressed:
			_sprites.select_cell(clip.current_frame, clip.current_layer)
		return
	match drag:
		Drag.FRAMES:
			_sprites.move_frames(_get_frame_gap(event.position), copy)
		Drag.PARTS:
			_sprites.move_parts(_get_cell_movement(event.position), copy)
		Drag.LAYERS:
			_drop_layers(event.position)
		Drag.TAG:
			var tag := _dragged_tag
			var tag_range := _dragged_tag_range
			if tag_range == Vector2i(tag.from, tag.to):
				return
			_sprites.edit(
				"Change tag properties",
				func():
					tag.from = tag_range.x
					tag.to = tag_range.y
			)


func _drop_layers(point: Vector2) -> void:
	var drop := _get_layer_drop(point)
	if drop.is_empty():
		return
	var clip := _sprites.get_current()
	var index: int = drop.index
	var layer := clip.layers[index]
	if drop.inside:
		# Goes to the top of the group.
		var has_children := clip.get_layer_end(index) > index + 1
		var target_index := index + 1
		if not has_children and target_index >= clip.layers.size():
			_sprites.move_layers(null, layer.id)
		else:
			_sprites.move_layers(clip.layers[target_index], layer.id)
	elif drop.below:
		var end := clip.get_layer_end(index)
		var target: SpriteLayer = clip.layers[end] if end < clip.layers.size() else null
		_sprites.move_layers(target, layer.parent_id)
	else:
		_sprites.move_layers(layer, layer.parent_id)


## Returns where layers get dropped: next to a layer, or inside of it if it is a group.
func _get_layer_drop(point: Vector2) -> Dictionary:
	var rows := get_rows()
	if rows.is_empty():
		return {}
	var index := get_layer_at(point)
	if index == -1:
		index = rows.keys()[0] if point.y < header_height else rows.keys()[-1]
	var row := rows[index]
	var ratio := (point.y - row.position.y) / row.size.y
	var is_group := _sprites.get_current().layers[index].is_group
	return {
		"index": index,
		"row": row,
		"inside": is_group and ratio > 0.25 and ratio < 0.75,
		"below": ratio >= 0.5,
	}


func _get_cell_movement(point: Vector2) -> Vector2i:
	var layer_index := get_layer_at(point)
	if layer_index == -1:
		layer_index = get_layer_at(_drag_start)
	return Vector2i(
		get_frame_at(point) - get_frame_at(_drag_start), layer_index - get_layer_at(_drag_start)
	)


## Returns the index of the frame that comes after the closest space between two frames.
func _get_frame_gap(point: Vector2) -> int:
	return clampi(
		get_frame_at(point + Vector2(cell_size / 2.0, 0)), 0, _sprites.get_current().frames.size()
	)


func _select_frame(frame_index: int, event: InputEventMouseButton) -> void:
	var clip := _sprites.get_current()
	var frames := clip.selected_frames.duplicate()
	if event.shift_pressed:
		frames = _get_range(clip.current_frame, frame_index)
	elif event.is_command_or_control_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		if frame_index in frames and frames.size() > 1:
			frames.erase(frame_index)
			clip.current_frame = frames[-1]
		else:
			if not frame_index in frames:
				frames.append(frame_index)
			clip.current_frame = frame_index
	else:
		if not frame_index in frames:
			frames = [frame_index] as Array[int]
		clip.current_frame = frame_index
	_sprites.set_selection(frames, clip.selected_layers)


func _select_layer(layer_index: int, event: InputEventMouseButton) -> void:
	var clip := _sprites.get_current()
	var layers := clip.selected_layers.duplicate()
	if event.shift_pressed:
		layers = _get_range(clip.current_layer, layer_index)
	elif event.is_command_or_control_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		if layer_index in layers and layers.size() > 1:
			layers.erase(layer_index)
			clip.current_layer = layers[-1]
		else:
			if not layer_index in layers:
				layers.append(layer_index)
			clip.current_layer = layer_index
	else:
		if not layer_index in layers or event.button_index == MOUSE_BUTTON_LEFT:
			layers = [layer_index] as Array[int]
		clip.current_layer = layer_index
	_sprites.set_selection(clip.selected_frames, layers)


func _get_range(from: int, to: int) -> Array[int]:
	var result: Array[int] = []
	result.assign(range(mini(from, to), maxi(from, to) + 1))
	return result


func _set_included(frame_index: int) -> void:
	var clip := _sprites.get_current()
	if frame_index < 0 or frame_index >= clip.frames.size():
		return
	var frame := clip.frames[frame_index]
	if frame.is_included != _drag_value:
		_sprites.edit("Change frame properties", func(): frame.is_included = _drag_value, true)


func _set_layer_visible(layer_index: int) -> void:
	if layer_index == -1:
		return
	var layer := _sprites.get_current().layers[layer_index]
	if layer.visible != _drag_value:
		_sprites.set_layer_property(layer, &"visible", _drag_value)


func _get_row_height(layer: SpriteLayer) -> int:
	return GROUP_HEIGHT if layer.is_group else cell_size


func _on_scrolled(_value := 0.0) -> void:
	var new_scroll := Vector2(h_scroll_bar.value, v_scroll_bar.value).round()
	if new_scroll != scroll:
		scroll = new_scroll
		duration_edit.hide()
	queue_redraw()


func _on_duration_edit_text_changed(text: String) -> void:
	if text.is_valid_float() and text.to_float() > 0:
		_sprites.set_frame_property(&"duration", text.to_float())


func _on_duration_edit_gui_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		duration_edit.hide()
		duration_edit.accept_event()
	elif event.is_command_or_control_pressed() and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		var clip := _sprites.get_current()
		var direction := 1 if event.keycode == KEY_RIGHT else -1
		var index: int = duration_edit.get_meta(&"frame") + direction
		while index >= 0 and index < clip.frames.size() and not clip.frames[index].is_included:
			index += direction
		if index >= 0 and index < clip.frames.size():
			_sprites.select_cell(index, clip.current_layer)
			edit_duration(index)
		duration_edit.accept_event()
