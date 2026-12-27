class_name ColorUsageDialog
extends ConfirmationDialog
## Shows where a color is being used in the current frame, by blinking the pixels on the canvas.
## The pixels can also be selected.

const BLINK_TIME := 0.4

## An image of the project's size, that is white where the color is used.
var usage_image: Image
var _sprite := Sprite2D.new()
var _timer := Timer.new()


func _init() -> void:
	title = "Color Usage"
	ok_button_text = "Select area"
	cancel_button_text = "Close"
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(_on_visibility_changed)
	_timer.wait_time = BLINK_TIME
	_timer.timeout.connect(_blink)
	add_child(_timer)
	_sprite.centered = false
	_sprite.visible = false


## Finds the pixels of the visible layers of [param frame] that use [param color].
## In indexed mode, it looks for [param palette_index] instead of the color.
static func find_usage(color: Color, palette_index: int, project: Project, frame: Frame) -> Image:
	var size := project.size
	var usage := PackedByteArray()
	usage.resize(size.x * size.y * 2)
	usage.fill(0)
	var canvas_rect := Rect2i(Vector2i.ZERO, size)
	var target := color.to_abgr32()
	for layer in project.layers:
		var cel := frame.cels[layer.index]
		if cel is not PixelCel or not layer.is_visible_in_hierarchy():
			continue
		var image := (cel as PixelCel).get_image()
		var image_width := image.get_width()
		var cel_rect := Rect2i(cel.offset, image.get_size()).intersection(canvas_rect)
		var data: PackedByteArray
		if project.is_indexed():
			if palette_index == -1:
				continue
			data = image.indices_image.get_data()
		else:
			var rgba_image := Image.new()
			rgba_image.copy_from(image)
			rgba_image.convert(Image.FORMAT_RGBA8)
			data = rgba_image.get_data()
		for y in range(cel_rect.position.y, cel_rect.end.y):
			for x in range(cel_rect.position.x, cel_rect.end.x):
				var i := (y - cel.offset.y) * image_width + x - cel.offset.x
				var is_used := false
				if project.is_indexed():
					is_used = data[i] == palette_index + 1
				else:
					is_used = data.decode_u32(i * 4) == target
				if is_used:
					var usage_i := (y * size.x + x) * 2
					usage[usage_i] = 255
					usage[usage_i + 1] = 255
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_LA8, usage)


## Returns the palette index of the left or right color, or -1 if it is not in the palette.
static func get_palette_index(mouse_button: int, color: Color) -> int:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return -1
	var selected_index := Palettes.current_palette_get_selected_color_index(mouse_button)
	if palette.colors.has(selected_index):
		if palette.colors[selected_index].color.to_rgba32() == color.to_rgba32():
			return selected_index
	var indices := palette.colors.keys()
	indices.sort()
	for i: int in indices:
		if palette.colors[i].color.to_rgba32() == color.to_rgba32():
			return i
	return -1


func open(mouse_button: int) -> void:
	Global.transform_content_confirmed.emit()
	var project := Global.current_project
	var color := Tools.get_assigned_color(mouse_button)
	usage_image = find_usage(
		color,
		get_palette_index(mouse_button, color),
		project,
		project.frames[project.current_frame]
	)
	if usage_image.is_invisible():
		Global.popup_error(tr("This color is not used in the visible layers of this frame."))
		return
	if not _sprite.is_inside_tree():
		Global.canvas.add_child(_sprite)
	_sprite.texture = ImageTexture.create_from_image(usage_image)
	dialog_text = tr("The pixels that use this color are blinking on the canvas.")
	popup_centered_clamped()


func _blink() -> void:
	_sprite.modulate = Color.BLACK if _sprite.modulate == Color.WHITE else Color.WHITE


func _on_confirmed() -> void:
	Global.canvas.selection.select_visible_pixels(usage_image)


func _on_visibility_changed() -> void:
	_sprite.visible = visible
	if visible:
		_sprite.modulate = Color.WHITE
		_timer.start()
	else:
		_timer.stop()


func _exit_tree() -> void:
	if is_instance_valid(_sprite) and not _sprite.is_inside_tree():
		_sprite.free()
