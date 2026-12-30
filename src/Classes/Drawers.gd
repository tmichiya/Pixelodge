class_name Drawer

const NUMBER_OF_DRAWERS := 8

var pixel_perfect := false:
	set(value):
		pixel_perfect = value
		if pixel_perfect:
			drawers = pixel_perfect_drawers.duplicate()
		else:
			_create_simple_drawers()
var color_op := ColorOp.new()

var simple_drawer := SimpleDrawer.new()
var pixel_perfect_drawers: Array[PixelPerfectDrawer] = []
var drawers := []


class ColorOp:
	## How [method process] changes a pixel. [constant REPLACE] always results in the color of
	## [method get_replacement], [constant BLEND] is the same as [method Color.blend],
	## and [constant OTHER] is anything else.
	enum Mode { OTHER, REPLACE, BLEND }

	var strength := 1.0
	## If [code]true[/code], [method process_index] is used instead of [method process].
	var uses_indices := false

	func process(src: Color, _dst: Color) -> Color:
		return src

	## Returns how [method process] works for [param _src], so that many pixels can be changed at once.
	## Needs to be overridden together with [method process] in order to be fast.
	func get_mode(_src: Color) -> Mode:
		return Mode.REPLACE if get_script() == ColorOp else Mode.OTHER

	## Returns the color of every pixel if the mode is [constant REPLACE].
	func get_replacement(src: Color) -> Color:
		return src

	## Changes a pixel of [param image] based on its palette index, instead of its color.
	func process_index(_image: ImageExtended, _position: Vector2i) -> void:
		pass


class SimpleDrawer:
	func set_pixel(image: ImageExtended, position: Vector2i, color: Color, op: ColorOp) -> void:
		if op.uses_indices:
			op.process_index(image, position)
			return
		var color_old := image.get_pixelv(position)
		var color_str := color.to_html()
		var color_new := op.process(Color(color_str), color_old)
		if not color_new.is_equal_approx(color_old):
			image.set_pixelv_custom(position, color_new)
		else:
			image.set_pixelv_custom(position, color_new, image.is_indexed)


class PixelPerfectDrawer:
	const NEIGHBOURS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]
	const CORNERS: Array[Vector2i] = [Vector2i.ONE, -Vector2i.ONE, Vector2i(-1, 1), Vector2i(1, -1)]
	var last_pixels := [null, null]

	func reset() -> void:
		last_pixels = [null, null]

	func set_pixel(image: ImageExtended, position: Vector2i, color: Color, op: ColorOp) -> void:
		var color_old := image.get_pixelv(position)
		var color_str := color.to_html()
		last_pixels.push_back([position, color_old])
		if op.uses_indices:
			op.process_index(image, position)
		else:
			image.set_pixelv_custom(position, op.process(Color(color_str), color_old))

		var corner = last_pixels.pop_front()
		var neighbour = last_pixels[0]

		if corner == null or neighbour == null:
			return

		if position - corner[0] in CORNERS and position - neighbour[0] in NEIGHBOURS:
			image.set_pixel_custom(neighbour[0].x, neighbour[0].y, neighbour[1])
			last_pixels[0] = corner


func _init() -> void:
	drawers.resize(NUMBER_OF_DRAWERS)
	pixel_perfect_drawers.resize(NUMBER_OF_DRAWERS)
	for i in NUMBER_OF_DRAWERS:
		drawers[i] = simple_drawer
		pixel_perfect_drawers[i] = PixelPerfectDrawer.new()


func _create_simple_drawers() -> void:
	drawers = []
	drawers.resize(NUMBER_OF_DRAWERS)
	for i in NUMBER_OF_DRAWERS:
		drawers[i] = simple_drawer


func reset() -> void:
	for drawer in pixel_perfect_drawers:
		drawer.reset()


func set_pixel(image: Image, position: Vector2i, color: Color) -> void:
	if not Tools.check_alpha_lock(image, position):
		drawers[0].set_pixel(image, position, color, color_op)
