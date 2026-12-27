class_name CrossCursor
extends RefCounted
## Creates the cross that is shown instead of the mouse cursor on the canvas.

const ARM_START := 2  ## The distance of the arms from the center.
const ARM_END := 5


## Returns a small cross with an outline. The pixel in its center is transparent.
static func create_image(line_width: int) -> Image:
	var center := Vector2i(ARM_END + 1, ARM_END + 1)
	var image := Image.create(center.x * 2 + 1, center.y * 2 + 1, false, Image.FORMAT_RGBA8)
	for grow: int in [1, 0]:  # The outline is below the cross.
		for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var start := Rect2i(center + direction * ARM_START, Vector2i.ONE)
			var arm := start.merge(Rect2i(center + direction * ARM_END, Vector2i.ONE))
			image.fill_rect(arm.grow(grow), Color.WHITE if grow == 1 else Color.BLACK)
	image.set_pixelv(center, Color.TRANSPARENT)
	image.resize(
		image.get_width() * line_width, image.get_height() * line_width, Image.INTERPOLATE_NEAREST
	)
	return image
