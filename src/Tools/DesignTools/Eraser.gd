extends BaseDrawTool

var _last_position := Vector2.INF
var _clear_image: Image
var _changed := false


class EraseOp:
	extends Drawer.ColorOp
	var changed := false

	func process(_src: Color, dst: Color) -> Color:
		changed = true
		if EraseColorMenu.is_secondary():
			var color := EraseColorMenu.get_color()
			if is_zero_approx(dst.a):
				return Color(color, color.a * strength)
			return dst.lerp(color, strength)
		dst.a -= strength
		if dst.a <= 0:
			dst = Color(0, 0, 0, 0)
		return dst

	func get_mode(_src: Color) -> Mode:
		# Mixing with the secondary color rounds the result differently for every pixel.
		if strength < 1.0 or EraseColorMenu.is_secondary():
			return Mode.OTHER
		return Mode.REPLACE

	func get_replacement(_src: Color) -> Color:
		return Color(0, 0, 0, 0)


func _init() -> void:
	_drawer.color_op = EraseOp.new()
	_is_eraser = true
	_clear_image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	_clear_image.fill(Color(0, 0, 0, 0))


func get_config() -> Dictionary:
	var config := super.get_config()
	config["strength"] = _strength
	return config


func set_config(config: Dictionary) -> void:
	super.set_config(config)
	_strength = config.get("strength", _strength)


func draw_start(pos: Vector2i) -> void:
	pos = snap_position(pos)
	super.draw_start(pos)
	Global.transform_content_confirmed.emit()
	prepare_undo()
	update_mask(_strength == 1)
	_changed = false
	_drawer.color_op.changed = false
	_drawer.reset()

	_draw_line = Input.is_action_pressed("draw_create_line")
	if _draw_line:
		_line_start = pos
		_line_end = pos
		update_line_polylines(_line_start, _line_end)
	else:
		draw_tool(pos)
		_last_position = pos
		Global.canvas.sprite_changed_this_frame = true
	cursor_text = ""


func draw_move(pos_i: Vector2i) -> void:
	var pos := _get_stabilized_position(pos_i)
	pos = snap_position(pos)
	super.draw_move(pos)

	if _draw_line:
		var d := _line_angle_constraint(_line_start, pos)
		_line_end = d.position
		cursor_text = d.text
		update_line_polylines(_line_start, _line_end)
	else:
		draw_fill_gap(_last_position, pos)
		_last_position = pos
		cursor_text = ""
		Global.canvas.sprite_changed_this_frame = true


func draw_end(pos: Vector2i) -> void:
	pos = snap_position(pos)

	if _draw_line:
		draw_tool(_line_start)
		draw_fill_gap(_line_start, _line_end)
		_draw_line = false
	for image in _stroke_images:
		var variant = _stroke_images[image]
		if variant is PixelCel:
			variant.shrink_to_content()
	super.draw_end(pos)
	commit_undo()
	SteamManager.set_achievement("ACH_ERASE_PIXEL")
	cursor_text = ""
	update_random_image()


func _draw_brush_image(image: Image, src_rect: Rect2i, dst: Vector2i, _overwrite := true) -> void:
	_changed = true
	if _strength == 1:
		var brush_size := image.get_size()
		if _clear_image.get_size() != brush_size:
			_clear_image.resize(brush_size.x, brush_size.y, Image.INTERPOLATE_NEAREST)
		_clear_image.fill(EraseColorMenu.get_color())

		var images := _get_selected_draw_images()
		for draw_image in images:
			var final_dst := dst
			var variant = images[draw_image]
			if variant is PixelCel:
				if EraseColorMenu.is_secondary():
					variant.ensure_canvas_rect_in_bounds(dst, image.get_size())
				final_dst -= variant.offset
			var before := Image.new()
			if Tools.hidden_area_lock.enabled or Tools.dithering.is_enabled():
				before.copy_from(draw_image)
			draw_image.blit_rect_mask(_clear_image, image, src_rect, final_dst)
			if variant is PixelCel and Tools.hidden_area_lock.enabled:
				Tools.hidden_area_lock.restore(variant, draw_image, before, variant.offset)
			Tools.dithering.restore(
				draw_image, before, Rect2i(final_dst, src_rect.size), dst - final_dst
			)
			draw_image.convert_rgb_to_indexed()
	else:
		for xx in image.get_size().x:
			for yy in image.get_size().y:
				if image.get_pixel(xx, yy).a > 0:
					var pos := Vector2i(xx, yy) + dst - src_rect.position
					_set_pixel(pos, true)


func _on_Opacity_value_changed(value: float) -> void:
	_strength = value / 255
	update_config()
	save_config()


func update_config() -> void:
	super.update_config()
	$OpacitySlider.value = _strength * 255


func update_brush() -> void:
	super.update_brush()
	$ColorInterpolation.visible = false


func _is_drawing_with_color() -> bool:
	return false
