class_name DrawMask
extends RefCounted
## A set of pixels, which is stored as an image so that many of them can be changed at once.
## The pixels that belong to the mask are white and all of the other ones are transparent.

const FORMAT := Image.FORMAT_LA8

## Only covers [member rect].
var image: Image
## The area of the canvas that the mask covers. There are never any pixels outside of it.
var rect := Rect2i()


func _init(area: Rect2i) -> void:
	rect = area
	if rect.has_area():
		image = Image.create_empty(rect.size.x, rect.size.y, false, FORMAT)
	else:
		rect.size = Vector2i.ZERO


## Returns a mask with the pixels of [param from] that are not transparent.
static func create_from_alpha(from: Image, position := Vector2i.ZERO) -> DrawMask:
	var mask := DrawMask.new(Rect2i(position, from.get_size()))
	if mask.rect.has_area():
		mask.image.blit_rect_mask(
			create_filled_image(mask.rect.size, FORMAT, Color.WHITE),
			from,
			mask._get_whole(),
			Vector2i.ZERO
		)
	return mask


static func create_filled_image(size: Vector2i, format: Image.Format, color: Color) -> Image:
	var filled := Image.create_empty(size.x, size.y, false, format)
	filled.fill(color)
	return filled


func duplicate_mask() -> DrawMask:
	return cropped(rect)


func is_empty() -> bool:
	return image == null or image.is_invisible()


func has_pixel(point: Vector2i) -> bool:
	return rect.has_point(point) and image.get_pixelv(point - rect.position).a > 0.0


func add_points(points: Array[Vector2i]) -> void:
	var position := rect.position
	for point in points:
		if rect.has_point(point):
			image.set_pixelv(point - position, Color.WHITE)


func add_rect(area: Rect2i) -> void:
	area = area.intersection(rect)
	if area.has_area():
		image.fill_rect(Rect2i(area.position - rect.position, area.size), Color.WHITE)


## Adds the pixels of [param brush] at every point. [param brush] is placed relative to them.
func add_brush(brush: DrawMask, points: Array[Vector2i]) -> void:
	if image == null or brush.image == null:
		return
	var source := brush._get_whole()
	var offset := brush.rect.position - rect.position
	if brush.is_filled():
		for point in points:
			image.fill_rect(Rect2i(point + offset, source.size), Color.WHITE)
	else:
		for point in points:
			image.blit_rect_mask(brush.image, brush.image, source, point + offset)


## Adds all of the pixels of [param other], after moving it by [param offset].
func add_mask(other: DrawMask, offset := Vector2i.ZERO) -> void:
	if image != null and other.image != null:
		image.blit_rect_mask(
			other.image,
			other.image,
			other._get_whole(),
			other.rect.position + offset - rect.position
		)


func remove_mask(other: DrawMask) -> void:
	if other.image != null:
		remove_visible(other.image, other.rect.position)


## Removes the pixels where [param other] is visible.
## [param position] is where its top left corner is located in the canvas.
func remove_visible(other: Image, position: Vector2i) -> void:
	if image == null:
		return
	var region := _get_region_of(other, position)
	image.blit_rect_mask(
		Image.create_empty(rect.size.x, rect.size.y, false, FORMAT),
		region,
		_get_whole(),
		Vector2i.ZERO
	)


## Removes the pixels where [param other] is transparent, or where there is nothing of it.
## [param position] is where its top left corner is located in the canvas.
func keep_visible(other: Image, position: Vector2i) -> void:
	if image == null:
		return
	var kept := Image.create_empty(rect.size.x, rect.size.y, false, FORMAT)
	kept.blit_rect_mask(image, _get_region_of(other, position), _get_whole(), Vector2i.ZERO)
	image = kept


## Returns a mask with only the pixels that are inside of [param area].
func cropped(area: Rect2i) -> DrawMask:
	area = area.intersection(rect)
	var result := DrawMask.new(Rect2i())
	if area.has_area():
		result.rect = area
		result.image = image.get_region(Rect2i(area.position - rect.position, area.size))
	return result


## Returns a mask that only covers the area with pixels.
func shrunk() -> DrawMask:
	if image == null:
		return self
	var used := image.get_used_rect()
	if used.size == rect.size:
		return self
	return cropped(Rect2i(used.position + rect.position, used.size))


## Returns the mask after moving every pixel to
## [code]origin + pixel.x * x_axis + pixel.y * y_axis[/code].
## One of the axes has to be horizontal, the other one vertical, and both have a length of 1.
func transformed(origin: Vector2i, x_axis: Vector2i, y_axis: Vector2i) -> DrawMask:
	var result := DrawMask.new(Rect2i())
	if image == null:
		return result
	var last := rect.end - Vector2i.ONE
	var corner_a := origin + rect.position.x * x_axis + rect.position.y * y_axis
	var corner_b := origin + last.x * x_axis + last.y * y_axis
	result.rect = Rect2i(corner_a.min(corner_b), (corner_a - corner_b).abs() + Vector2i.ONE)
	result.image = image.get_region(_get_whole())
	transform_image(result.image, x_axis, y_axis)
	return result


## Flips and rotates [param target] like the pixels of [method transformed].
static func transform_image(target: Image, x_axis: Vector2i, y_axis: Vector2i) -> void:
	if x_axis.x == 0:  # Swap the axes.
		target.rotate_90(CLOCKWISE)
		target.flip_x()
	if x_axis.x + y_axis.x < 0:
		target.flip_x()
	if x_axis.y + y_axis.y < 0:
		target.flip_y()


## Returns [code]true[/code] if every pixel of [member rect] belongs to the mask.
func is_filled() -> bool:
	return image != null and image.get_data().count(0) == 0


## Returns the pixels that have at least one pixel next to them, also diagonally,
## that does not belong to the mask.
func get_border() -> Array[Vector2i]:
	if image == null:
		return []
	var outside := DrawMask.new(rect.grow(1))
	outside.add_rect(outside.rect)
	outside.remove_mask(self)
	var border := DrawMask.new(rect)
	for y in range(-1, 2):
		for x in range(-1, 2):
			border.add_mask(outside, Vector2i(x, y))
	border.keep_visible(image, rect.position)
	return border.get_points()


## Returns the pixels of the mask, from top to bottom.
func get_points() -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	if image == null:
		return points
	var data := image.get_data()
	var width := rect.size.x
	var i := data.find(255)
	while i != -1:
		@warning_ignore("integer_division")
		var index := i / 2
		@warning_ignore("integer_division")
		points.append(rect.position + Vector2i(index % width, index / width))
		i = data.find(255, i + 2)
	return points


func _get_whole() -> Rect2i:
	return Rect2i(Vector2i.ZERO, rect.size)


## Returns the part of [param other] that is behind the mask, in the size of the mask.
func _get_region_of(other: Image, position: Vector2i) -> Image:
	if position == rect.position and other.get_size() == rect.size:
		return other
	return other.get_region(Rect2i(rect.position - position, rect.size))
