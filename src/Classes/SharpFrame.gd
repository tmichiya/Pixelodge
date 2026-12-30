class_name SharpFrame
extends StyleBox
## A thin, rounded frame that is aligned to the pixels of the screen at every display scale.
##
## The border of a [StyleBoxFlat] is between two pixels at scales such as 125%, so it is blurry.
## Its smooth edges are also on both sides of the border, so thin borders look thicker and brighter
## in the corners. This class uses textures in which each pixel has the part that the shape covers.
## The names of the properties are the same as those of [StyleBoxFlat].

const WIDTH := 1.0
## The number of positions in each column of pixels where the height of the shape is measured.
const SAMPLES := 16

## The textures by the size of the corners, the thickness, the size and the opacity of the frame.
static var _textures: Dictionary[Array, ImageTexture] = {}
## The positions between two pixels at which items have been drawn, by their instance ID.
static var _drawn_items: Dictionary[int, Vector2] = {}

@export var bg_color := Color.TRANSPARENT:
	set(value):
		bg_color = value
		emit_changed()
@export var border_color := Color.WHITE:
	set(value):
		border_color = value
		emit_changed()
@export var radius := 0:
	set(value):
		radius = value
		emit_changed()
## The distance between the edges of the area and the frame. It is always the same number of pixels
## of the screen, so a frame with the inset [constant WIDTH] touches one without it.
@export var inset := 0.0

var corner_radius_top_left: int:
	get:
		return radius
var corner_radius_top_right: int:
	get:
		return radius
var corner_radius_bottom_left: int:
	get:
		return radius
var corner_radius_bottom_right: int:
	get:
		return radius


func _init(
	color := Color.WHITE,
	corner_radius := 0,
	margin := Vector2i.ZERO,
	background := Color.TRANSPARENT
) -> void:
	border_color = color
	radius = corner_radius
	bg_color = background
	content_margin_left = margin.x
	content_margin_right = margin.x
	content_margin_top = margin.y
	content_margin_bottom = margin.y


## Returns [code]true[/code] if [param stylebox] has the properties
## [code]bg_color[/code] and [code]border_color[/code].
static func has_colors(stylebox: StyleBox) -> bool:
	return stylebox is StyleBoxFlat or stylebox is SharpFrame


## Returns the frame of a control that fills [param area] with a color. The frame begins inside
## of the area and ends just outside of it, without a gap at any display scale.
static func get_frame_around(item: CanvasItem, area: Rect2) -> Rect2:
	var transform := item.get_viewport_transform() * item.get_global_transform()
	var scale := transform.get_scale()
	if scale.x <= 0.0 or scale.y <= 0.0 or not is_zero_approx(transform.get_rotation()):
		return area.grow_individual(0, 0, WIDTH, WIDTH)
	var end := (transform * area.end).round() + Vector2.ONE * get_pixel_width(scale)
	return Rect2(area.position, transform.affine_inverse() * end - area.position)


## Draws a line that is as thick as a frame on the axis [param axis].
static func draw_filled(
	item: CanvasItem, to_canvas_item: RID, rect: Rect2, axis: int, color: Color
) -> void:
	var transform := _get_drawn_transform(item)
	var scale := transform.get_scale()
	var start := (transform * rect.position).round()
	var end := (transform * rect.end).round()
	end[axis] = start[axis] + get_pixel_width(scale)
	var inverse := transform.affine_inverse()
	rect = Rect2(inverse * start, (end - start) / scale)
	RenderingServer.canvas_item_add_rect(to_canvas_item, rect, color)


## Returns the thickness of frames in pixels of the screen.
static func get_pixel_width(scale: Vector2) -> int:
	return maxi(roundi(WIDTH * scale.x), 1)


## Returns the transform to the screen of the item that is being drawn.
static func _get_drawn_transform(item: CanvasItem) -> Transform2D:
	if not is_instance_valid(item) or not item.is_inside_tree():
		return Transform2D.IDENTITY
	var transform := item.get_viewport_transform() * item.get_global_transform()
	_track(item, transform)
	var scale := transform.get_scale()
	if scale.x <= 0.0 or scale.y <= 0.0 or not is_zero_approx(transform.get_rotation()):
		return Transform2D.IDENTITY
	return transform


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var transform := _get_drawn_transform(get_current_item_drawn())
	var scale := transform.get_scale()
	var start := (transform * rect.position).round()
	var end := (transform * rect.end).round()
	var pixels := Vector2.ONE * roundf(inset * scale.x)
	start += pixels
	end -= pixels
	var size := Vector2i(end - start)
	if size.x <= 0 or size.y <= 0:
		return
	# One unit is one pixel of the screen while the frame is being drawn.
	RenderingServer.canvas_item_add_set_transform(
		to_canvas_item,
		Transform2D(0.0, Vector2.ONE / scale, 0.0, transform.affine_inverse() * start)
	)
	var width := get_pixel_width(scale)
	var corner := mini(roundi(radius * scale.x), floori(mini(size.x, size.y) / 2.0))
	if bg_color.a > 0.0:
		_draw_part(to_canvas_item, size, corner, width, bg_color, border_color.a8)
	if border_color.a > 0.0:
		_draw_part(to_canvas_item, size, corner, width, border_color, -1)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D.IDENTITY)


## Items are not drawn again if they only move. That is only a problem at scales such as 125%,
## where they can have another position between two pixels afterwards.
static func _track(item: CanvasItem, transform: Transform2D) -> void:
	if transform.get_scale().is_equal_approx(transform.get_scale().round()):
		_drawn_items.erase(item.get_instance_id())
		return
	_drawn_items[item.get_instance_id()] = _get_fraction(transform)
	if not RenderingServer.frame_pre_draw.is_connected(_update_moved_items):
		RenderingServer.frame_pre_draw.connect(_update_moved_items)


static func _update_moved_items() -> void:
	for id: int in _drawn_items.keys():
		var item := instance_from_id(id) as CanvasItem
		if not is_instance_valid(item) or not item.is_inside_tree():
			_drawn_items.erase(id)
		elif item.is_visible_in_tree():
			var transform := item.get_viewport_transform() * item.get_global_transform()
			if not _get_fraction(transform).is_equal_approx(_drawn_items[id]):
				_drawn_items.erase(id)
				item.queue_redraw()


static func _get_fraction(transform: Transform2D) -> Vector2:
	return transform.origin - transform.origin.round()


## Draws the border if [param border_alpha] is negative, and what is inside of it otherwise.
static func _draw_part(
	to_canvas_item: RID, size: Vector2i, corner: int, width: int, color: Color, border_alpha: int
) -> void:
	# Everything between the margins is stretched. The pixels next to them are the same.
	var margin := maxi(corner, width) + 1
	var texture_size := size.min(Vector2i.ONE * (margin * 2 + 1))
	var key := [corner, width, texture_size, border_alpha]
	if not _textures.has(key):
		_textures[key] = _create_texture(corner, width, texture_size, border_alpha)
	var top_left := Vector2i(mini(margin, texture_size.x / 2), mini(margin, texture_size.y / 2))
	var bottom_right := (texture_size - top_left).min(Vector2i.ONE * margin)
	RenderingServer.canvas_item_add_nine_patch(
		to_canvas_item,
		Rect2(Vector2.ZERO, size),
		Rect2(Vector2.ZERO, texture_size),
		_textures[key].get_rid(),
		top_left,
		bottom_right,
		RenderingServer.NINE_PATCH_STRETCH,
		RenderingServer.NINE_PATCH_STRETCH,
		border_alpha >= 0,
		color
	)


static func _create_texture(
	corner: int, width: int, size: Vector2i, border_alpha: int
) -> ImageTexture:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_LA8)
	for y in size.y:
		for x in size.x:
			var from_edge := Vector2i(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y))
			var inside := _get_coverage(from_edge, corner, width)
			var alpha := _get_coverage(from_edge, corner, 0) - inside
			if border_alpha >= 0:
				# The border is drawn over this, so it already hides a part of these pixels.
				var visible_part := 1.0 - alpha * border_alpha / 255.0
				alpha = minf(inside / visible_part, 1.0) if visible_part > 0.0 else 0.0
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


## Returns how much of [param pixel], counted from the nearest corner of the frame,
## is inside of a line that has the distance [param inner] to the outline.
static func _get_coverage(pixel: Vector2i, corner: int, inner: int) -> float:
	if pixel.x < inner or pixel.y < inner:
		return 0.0
	if pixel.x >= corner or pixel.y >= corner:
		return 1.0
	var circle := corner - inner
	if circle <= 0:
		return 1.0
	var covered := 0.0
	for i in SAMPLES:
		var x := corner - (pixel.x + (i + 0.5) / SAMPLES)
		if x < circle:
			var top := corner - sqrt(circle * circle - x * x)
			covered += clampf(pixel.y + 1 - top, 0.0, 1.0)
	return covered / SAMPLES
