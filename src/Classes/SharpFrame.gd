class_name SharpFrame
extends StyleBox
## A thin, rounded frame that is aligned to the pixels of the screen at every display scale.
##
## The border of a [StyleBoxFlat] is between two pixels at scales such as 125%, so it is blurry.

const WIDTH := 1.0

var background := Color.TRANSPARENT
var color := Color.WHITE
var radius := 0
## The distance between the edges of the area and the frame. It is always the same number of pixels
## of the screen, so a frame with the inset [constant WIDTH] touches one without it.
var inset := 0.0

var _stylebox := StyleBoxFlat.new()


func _init(
	new_color := Color.WHITE,
	new_radius := 0,
	margin := Vector2i.ZERO,
	new_background := Color.TRANSPARENT
) -> void:
	color = new_color
	radius = new_radius
	background = new_background
	content_margin_left = margin.x
	content_margin_right = margin.x
	content_margin_top = margin.y
	content_margin_bottom = margin.y


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var transform := Transform2D.IDENTITY
	var item := get_current_item_drawn()
	if is_instance_valid(item) and item.is_inside_tree():
		transform = item.get_viewport_transform() * item.get_global_transform()
	var scale := transform.get_scale()
	if scale.x <= 0.0 or scale.y <= 0.0 or not is_zero_approx(transform.get_rotation()):
		transform = Transform2D.IDENTITY
		scale = Vector2.ONE
	var start := (transform * rect.position).round()
	var end := (transform * rect.end).round()
	var pixels := Vector2.ONE * roundf(inset * scale.x)
	start += pixels
	end -= pixels
	_stylebox.bg_color = background
	_stylebox.border_color = color
	_stylebox.set_border_width_all(maxi(roundi(WIDTH * scale.x), 1))
	_stylebox.set_corner_radius_all(roundi(radius * scale.x))
	# One unit is one pixel of the screen while the frame is being drawn.
	RenderingServer.canvas_item_add_set_transform(
		to_canvas_item,
		Transform2D(0.0, Vector2.ONE / scale, 0.0, transform.affine_inverse() * start)
	)
	_stylebox.draw(to_canvas_item, Rect2(Vector2.ZERO, end - start))
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D.IDENTITY)
