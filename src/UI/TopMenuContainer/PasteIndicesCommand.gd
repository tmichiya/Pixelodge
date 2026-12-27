class_name PasteIndicesCommand
## Pastes the palette indices of the copied pixels, instead of finding the closest colors.
## This is only possible if both the original and the current file use indexed mode.

const MENU_ID := 200


static func add_menu_item(menu: PopupMenu) -> void:
	MenuBuilder.add_item(menu, MENU_ID, "Paste color indices", &"paste_color_indices")
	menu.id_pressed.connect(
		func(id: int):
			if id == MENU_ID:
				run()
	)


static func run() -> void:
	if not Global.canvas.selection.paste(false, true):
		Global.notification_label("Color indices can only be pasted between indexed images")


## Returns an image with the indices of [param image], which is a copy of the pixels that are at
## [param position] of the canvas. As in [member ImageExtended.indices_image], 0 is transparent.
## If [param is_changed] is [code]true[/code], [param image] is not the same as the current cel.
## Returns [code]null[/code] if the project does not use indexed mode.
static func get_indices(
	image: Image, project: Project, position: Vector2i, is_changed: bool
) -> Image:
	var cel := project.get_current_cel() as PixelCel
	if image.is_empty() or cel == null or not cel.image.is_indexed:
		return null
	var size := image.get_size()
	var indices := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	if not is_changed:
		var source := cel.image.indices_image
		indices.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), cel.offset - position)
		return indices
	for y in size.y:
		for x in size.x:
			var color := image.get_pixel(x, y)
			if color.a > 0.0:
				var index := cel.image.palette.find(Color.hex(color.to_rgba32()))
				indices.set_pixel(x, y, Color((index + 1) / 255.0, 0, 0))
	return indices


## Returns [param image] with the colors that [param indices] have in the current palette.
## The indices that the palette does not have are transparent.
static func apply_indices(image: Image, indices: Image, project: Project) -> Image:
	var cel := project.get_current_cel() as PixelCel
	if cel == null or not cel.image.is_indexed:
		return null
	var palette := cel.image.palette
	var result := Image.create_empty(
		image.get_width(), image.get_height(), false, project.get_image_format()
	)
	for y in image.get_height():
		for x in image.get_width():
			var index := indices.get_pixel(x, y).r8 - 1
			if index < 0 or index >= palette.size() or is_zero_approx(image.get_pixel(x, y).a):
				continue
			if index != cel.image.current_palette.transparent_index:
				result.set_pixel(x, y, palette[index])
	return result
