extends BaseDrawTool

## What a right click does when the current effect has an opposite one.
## Only relevant while [method Edge3PenInput.is_active].
enum RightClick { NONE, APPLY_OPPOSITE, SWITCH_TO_OPPOSITE }

const PERCENTAGE_EFFECTS: Array[PenEffectOp.Effect] = [
	PenEffectOp.Effect.BLEND, PenEffectOp.Effect.LIGHTEN, PenEffectOp.Effect.DARKEN
]
const RGB_EFFECTS: Array[PenEffectOp.Effect] = [
	PenEffectOp.Effect.RGB_ADD, PenEffectOp.Effect.RGB_SUBTRACT
]

var _prev_mode := false
var _last_position := Vector2i(Vector2.INF)
var _changed := false
var _overwrite := false
var _fill_inside := false
var _fill_inside_rect := Rect2i()  ## The bounding box that surrounds the area that gets filled.
var _draw_points := PackedVector2Array()
var _old_spacing_mode := false  ## Needed to reset spacing mode in case we change it
## The brush options from before using a stamp. Empty if the current brush is not a stamp.
var _pre_stamp_options := {}
var _effect := PenEffectOp.Effect.NONE
var _last_effect := PenEffectOp.Effect.LIGHTEN  ## The last effect that was not NONE.
var _effect_percentage := 10
var _effect_index_amount := 1
var _effect_rgb_amount := 16
var _effect_right_click := RightClick.APPLY_OPPOSITE
var _using_opposite_effect := false


func _init() -> void:
	_supports_even_lines = true
	_drawer.color_op = PenEffectOp.new()


func _on_Overwrite_toggled(button_pressed: bool) -> void:
	_overwrite = button_pressed
	update_config()
	save_config()


func _on_FillInside_toggled(button_pressed: bool) -> void:
	_fill_inside = button_pressed
	update_config()
	save_config()


func _on_SpacingMode_toggled(button_pressed: bool) -> void:
	# This acts as an interface to access the intrinsic spacing_mode feature
	# BaseTool holds the spacing system, but for a tool to access them it's recommended to do it in
	# their own script
	_spacing_mode = button_pressed
	update_config()
	save_config()


func _on_Spacing_value_changed(value: Vector2) -> void:
	_spacing = value
	save_config()


func _on_effect_item_selected(index: int) -> void:
	set_effect(index as PenEffectOp.Effect)


## Right clicking the effect button toggles between no effect and the last one that was used.
func _on_effect_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			var is_none := _effect == PenEffectOp.Effect.NONE
			set_effect(_last_effect if is_none else PenEffectOp.Effect.NONE)
			accept_event()


func _on_effect_amount_value_changed(value: float) -> void:
	if _effect in PERCENTAGE_EFFECTS:
		_effect_percentage = int(value)
	elif _effect in RGB_EFFECTS:
		_effect_rgb_amount = int(value)
	else:
		_effect_index_amount = int(value)
	save_config()


func _on_effect_right_click_item_selected(index: int) -> void:
	_effect_right_click = index as RightClick
	save_config()


func set_effect(effect: PenEffectOp.Effect) -> void:
	_effect = effect
	if effect != PenEffectOp.Effect.NONE:
		_last_effect = effect
	update_config()
	save_config()


## Should be called when the right button gets pressed.
## Returns [code]true[/code] if a stroke with the opposite effect should start.
func use_opposite_effect() -> bool:
	var opposite := PenEffectOp.get_opposite(_effect)
	if (
		opposite == PenEffectOp.Effect.NONE
		or _effect_right_click != RightClick.APPLY_OPPOSITE
		or Tools.is_placing_tiles()
	):
		return false
	_using_opposite_effect = true
	return true


## Returns [code]true[/code] if a right click has switched the current effect to its opposite.
func switch_to_opposite_effect() -> bool:
	var opposite := PenEffectOp.get_opposite(_effect)
	if opposite == PenEffectOp.Effect.NONE or _effect_right_click != RightClick.SWITCH_TO_OPPOSITE:
		return false
	set_effect(opposite)
	return true


func _get_effect_amount() -> int:
	if _effect in PERCENTAGE_EFFECTS:
		return _effect_percentage
	if _effect in RGB_EFFECTS:
		return _effect_rgb_amount
	return _effect_index_amount


func _prepare_effect() -> void:
	var op := _drawer.color_op as PenEffectOp
	op.effect = PenEffectOp.get_opposite(_effect) if _using_opposite_effect else _effect
	op.amount = _get_effect_amount()
	var other_button := (
		MOUSE_BUTTON_RIGHT if tool_slot.button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_LEFT
	)
	op.color_to_replace = Tools.get_assigned_color(other_button)
	op.prepare()


func _input(event: InputEvent) -> void:
	super(event)
	if tool_slot.button == MOUSE_BUTTON_LEFT and Tools.edge3_pen.is_active():
		return  # Control is used for filling areas and snapping lines.
	var overwrite_button: CheckBox = $Overwrite

	if event.is_action_pressed("change_tool_mode"):
		_prev_mode = overwrite_button.button_pressed
	if event.is_action("change_tool_mode"):
		overwrite_button.set_pressed_no_signal(!_prev_mode)
		_overwrite = overwrite_button.button_pressed
	if event.is_action_released("change_tool_mode"):
		overwrite_button.set_pressed_no_signal(_prev_mode)
		_overwrite = overwrite_button.button_pressed


func get_config() -> Dictionary:
	var config := super.get_config()
	config["overwrite"] = _overwrite
	config["fill_inside"] = _fill_inside
	config["spacing_mode"] = _spacing_mode
	config["spacing"] = _spacing
	config["effect"] = _effect
	config["effect_percentage"] = _effect_percentage
	config["effect_index_amount"] = _effect_index_amount
	config["effect_rgb_amount"] = _effect_rgb_amount
	config["effect_right_click"] = _effect_right_click
	# Stamps are temporary, so they don't get saved.
	if not _pre_stamp_options.is_empty():
		config["brush_type"] = _pre_stamp_options["brush"].type
		config["brush_index"] = _pre_stamp_options["brush"].index
		config["brush_size"] = _pre_stamp_options["brush_size"]
		config["brush_interpolate"] = _pre_stamp_options["brush_interpolate"]
	return config


func set_config(config: Dictionary) -> void:
	super.set_config(config)
	_pre_stamp_options = {}
	_overwrite = config.get("overwrite", _overwrite)
	_fill_inside = config.get("fill_inside", _fill_inside)
	_spacing_mode = config.get("spacing_mode", _spacing_mode)
	_spacing = config.get("spacing", _spacing)
	_effect = config.get("effect", _effect)
	if _effect != PenEffectOp.Effect.NONE:
		_last_effect = _effect
	_effect_percentage = config.get("effect_percentage", _effect_percentage)
	_effect_index_amount = config.get("effect_index_amount", _effect_index_amount)
	_effect_rgb_amount = config.get("effect_rgb_amount", _effect_rgb_amount)
	_effect_right_click = config.get("effect_right_click", _effect_right_click)


func update_config() -> void:
	super.update_config()
	$Overwrite.button_pressed = _overwrite
	$FillInside.button_pressed = _fill_inside
	$SpacingMode.button_pressed = _spacing_mode
	$Spacing.visible = _spacing_mode
	$Spacing.value = _spacing
	$Effect.select(_effect)
	var amount_slider := $EffectAmount as ValueSlider
	amount_slider.visible = (
		_effect != PenEffectOp.Effect.NONE and _effect != PenEffectOp.Effect.REPLACE
	)
	amount_slider.max_value = 100 if _effect in PERCENTAGE_EFFECTS else 255
	amount_slider.suffix = "%" if _effect in PERCENTAGE_EFFECTS else ""
	amount_slider.set_value_no_signal_update_display(_get_effect_amount())
	var has_opposite := PenEffectOp.get_opposite(_effect) != PenEffectOp.Effect.NONE
	$EffectRightClick.visible = has_opposite and tool_slot.button == MOUSE_BUTTON_LEFT
	$EffectRightClick.select(_effect_right_click)


func _on_Brush_selected(brush: Brushes.Brush) -> void:
	clear_stamp()
	super(brush)


## Temporarily uses [param image] as the brush, until [method clear_stamp] is called.
func set_stamp(image: Image) -> void:
	if _pre_stamp_options.is_empty():
		_pre_stamp_options = {
			"brush": _brush, "brush_size": _brush_size, "brush_interpolate": _brush_interpolate
		}
	_brush = Brushes.Brush.new()
	_brush.type = Brushes.CUSTOM
	_brush.image = image
	_brush_size = 1
	_brush_size_dynamics = 1
	_brush_interpolate = 0
	_brush_flip_x = false
	_brush_flip_y = false
	_brush_transposed = false
	update_config()


## Goes back to the brush that was being used before the stamp.
func clear_stamp() -> void:
	if _pre_stamp_options.is_empty():
		return
	_brush = _pre_stamp_options["brush"]
	_brush_size = _pre_stamp_options["brush_size"]
	_brush_size_dynamics = _brush_size
	_brush_interpolate = _pre_stamp_options["brush_interpolate"]
	_pre_stamp_options = {}
	update_config()


## Returns [code]true[/code] if a line is being drawn, but its end is still at its start.
func is_line_empty() -> bool:
	return _draw_line and _line_start == _line_end


func draw_start(pos: Vector2i) -> void:
	_old_spacing_mode = _spacing_mode
	pos = snap_position(pos)
	super.draw_start(pos)

	Global.transform_content_confirmed.emit()
	prepare_undo()
	var can_skip_mask := true
	if (tool_slot.color.a < 1 and !_overwrite) or _effect != PenEffectOp.Effect.NONE:
		can_skip_mask = false
	update_mask(can_skip_mask)
	_changed = false
	_drawer.color_op.overwrite = _overwrite
	_prepare_effect()
	_draw_points = []

	_drawer.reset()

	_draw_line = Input.is_action_pressed("draw_create_line")
	# The stroke may start outside of the objects of a 3D layer, and enter them later.
	_line_start = pos
	_line_end = pos
	_last_position = pos
	if _fill_inside and not _draw_line:
		_draw_points.append(pos)
		_fill_inside_rect = Rect2i(pos, Vector2i.ZERO)
	if _draw_line:
		_spacing_mode = false  # spacing mode is disabled during line mode
		update_line_polylines(_line_start, _line_end)
	var project := Global.current_project
	var draw_pos := pos
	if project.get_current_cel() is Cel3D:
		var layer := project.layers[project.current_layer] as Layer3D
		draw_pos = draw_on_3d_object(pos, layer)
		if draw_pos == Vector2i(Vector2.INF):
			cursor_text = ""
			return
	if not _draw_line:
		draw_tool(draw_pos)
		Global.canvas.sprite_changed_this_frame = true
	cursor_text = ""


func draw_move(pos_i: Vector2i) -> void:
	var pos := _get_stabilized_position(pos_i)
	pos = snap_position(pos)
	super.draw_move(pos)

	if _draw_line:
		_spacing_mode = false  # spacing mode is disabled during line mode
		var d := _line_angle_constraint(_line_start, pos)
		_line_end = d.position
		cursor_text = d.text
		update_line_polylines(_line_start, _line_end)
	else:
		draw_fill_gap(_last_position, pos)
		_last_position = pos
		cursor_text = ""
		Global.canvas.sprite_changed_this_frame = true
		if _fill_inside:
			_draw_points.append(pos)
			_fill_inside_rect = _fill_inside_rect.expand(pos)


func draw_end(pos: Vector2i) -> void:
	pos = snap_position(pos)

	if _draw_line:
		_spacing_mode = false  # spacing mode is disabled during line mode
		_draw_line_start()
		draw_fill_gap(_line_start, _line_end)
		_draw_line = false
	else:
		if _fill_inside:
			_draw_points.append(pos)
			if _draw_points.size() > 3:
				_draw_filling()

	_fill_inside_rect = Rect2i()
	commit_undo()
	super.draw_end(pos)
	cursor_text = ""
	update_random_image()
	_spacing_mode = _old_spacing_mode
	_using_opposite_effect = false


func _draw_line_start() -> void:
	var project := Global.current_project
	var draw_pos := _line_start
	if project.get_current_cel() is Cel3D:
		var layer := project.layers[project.current_layer] as Layer3D
		draw_pos = draw_on_3d_object(_line_start, layer, false)
		if draw_pos == Vector2i(Vector2.INF):
			return
	draw_tool(draw_pos)


func _draw_filling() -> void:
	if _spacing_mode:
		var polygon := PackedVector2Array(_draw_points)
		var v := Vector2i()
		for x in _fill_inside_rect.size.x:
			v.x = x + _fill_inside_rect.position.x
			for y in _fill_inside_rect.size.y:
				v.y = y + _fill_inside_rect.position.y
				if Geometry2D.is_point_in_polygon(v, polygon):
					# use of get_spacing_position() in Pencil.gd is a rare case
					# (you would ONLY need _spacing_mode and _spacing in most cases)
					v = get_spacing_position(v)
					draw_tool(v)
		return
	var filling := DrawingAlgos.get_polygon_filling(_draw_points, _fill_inside_rect)
	if filling.is_empty():
		return
	_prepare_tool()
	if _brush_density == 100 and _painter.can_draw_mask():
		var area := _painter.get_drawable_area()
		var first: Array[Vector2i] = [filling[0].position]
		_painter.draw_mask(_painter.create_shape_mask(first, filling, area, false))
		return
	for rect in filling:
		for x in range(rect.position.x, rect.end.x):
			draw_tool(Vector2i(x, rect.position.y))


func cancel_tool() -> void:
	super()
	_draw_points.clear()
	_fill_inside_rect = Rect2i()
	_spacing_mode = _old_spacing_mode
	_using_opposite_effect = false


func _draw_brush_image(
	brush_image: Image, src_rect: Rect2i, dst: Vector2i, overwrite := _overwrite
) -> void:
	_changed = true
	if _effect != PenEffectOp.Effect.NONE:
		_draw_brush_image_with_effect(brush_image, src_rect, dst)
		return
	super(brush_image, src_rect, dst, overwrite)


## Applies the current effect once per stroke to every pixel the brush covers.
func _draw_brush_image_with_effect(brush_image: Image, src_rect: Rect2i, dst: Vector2i) -> void:
	var width := Global.current_project.size.x
	for y in src_rect.size.y:
		for x in src_rect.size.x:
			var color := brush_image.get_pixelv(src_rect.position + Vector2i(x, y))
			if is_zero_approx(color.a):
				continue
			var pos := dst + Vector2i(x, y)
			var mask_index := pos.x + pos.y * width
			if mask_index < 0 or mask_index >= _mask.size() or _mask[mask_index] > 0:
				continue
			_mask[mask_index] = 1.0
			for image in _stroke_images:
				var local_pos := pos
				if Tools.hidden_area_lock.is_hidden(_stroke_images[image] as PixelCel, pos):
					continue
				if not Tools.dithering.is_drawn(pos):
					continue
				if _stroke_images[image] is PixelCel:
					local_pos = _stroke_images[image].ensure_canvas_point_in_bounds(pos)
				_drawer.set_pixel(image, local_pos, color)
	update_materials(_stroke_images)


func _is_drawing_with_color() -> bool:
	return _effect == PenEffectOp.Effect.NONE
