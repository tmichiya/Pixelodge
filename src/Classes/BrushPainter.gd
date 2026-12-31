class_name BrushPainter
extends RefCounted
## Draws all of the pixels of a stroke or a shape at once, instead of one after the other.
##
## The result is the same as calling [method BaseDrawTool._set_pixel_no_cache] for each of them.
## What can not be done this way returns [code]false[/code] without changing anything,
## and the tool has to draw the pixels one by one.

## Long strokes are split into parts, so that their masks do not cover many empty pixels.
const MAX_PART_AREA := 65536

var _tool: BaseDrawTool
var _brush: DrawMask
var _brush_points: Array[Vector2i] = []
var _brush_key := []
## The pixels that have already been drawn during the current stroke.
var _drawn: DrawMask


func _init(tool: BaseDrawTool) -> void:
	_tool = tool


## Has to be called when a new stroke starts.
func reset_stroke() -> void:
	_drawn = null


## Returns the pixels that the brush covers when it is at [constant Vector2i.ZERO].
func get_brush() -> DrawMask:
	var type := _tool._brush.type
	var size := _tool._brush_size_dynamics
	var is_image := _tool.is_image_brush()
	if Tools.is_placing_tiles():
		type = Brushes.PIXEL
		size = 1
		is_image = false
	var key := [type, _tool._brush_image if is_image else null, size]
	if key == _brush_key:
		return _brush
	_brush_key = key
	_brush_points = []
	if is_image:
		_brush = DrawMask.create_from_alpha(
			_tool._brush_image, -(_tool._brush_image.get_size() / 2)
		)
		return _brush
	var half := Vector2i.ONE * (size >> 1)
	_brush = DrawMask.new(Rect2i(-half, Vector2i.ONE * size))
	if type == Brushes.PIXEL:
		_brush.add_rect(_brush.rect)
	else:
		_brush.add_points(DrawingAlgos.get_ellipse_points(-half, _brush.rect.size))
		if type == Brushes.FILLED_CIRCLE:
			for area in DrawingAlgos.get_ellipse_filling(-half, _brush.rect.size):
				_brush.add_rect(area)
	return _brush


## Returns the same pixels as [method get_brush].
func get_brush_points() -> Array[Vector2i]:
	var brush := get_brush()
	if _brush_points.is_empty():
		_brush_points = brush.get_points()
	return _brush_points


## Draws with the brush at every point.
func draw_points(points: Array[Vector2i]) -> bool:
	if not _can_draw():
		return false
	if _tool._spacing_mode:
		var snapped_points: Dictionary[Vector2i, bool] = {}
		for point in points:
			snapped_points[_tool.get_spacing_position(point)] = true
		points = snapped_points.keys()
	if points.is_empty():
		return true
	var brush := get_brush()
	var drawable_area := get_drawable_area()
	if not _can_mirror(drawable_area):
		return false
	if _is_simple():
		_draw_simple_points(points, brush, drawable_area)
		return true
	var parts: Array[Array] = [[]]
	var area := Rect2i(points[0], Vector2i.ONE)
	var can_split := not _tool._is_mask_size_zero or _is_always_replacing()
	for point in points:
		var new_area := area.expand(point)
		if can_split and new_area.get_area() > MAX_PART_AREA:
			new_area = Rect2i(point, Vector2i.ONE)
			parts.append([])
		area = new_area
		parts[-1].append(point)
	for part in parts:
		var part_points: Array[Vector2i] = []
		part_points.assign(part)
		_draw_mask(create_mask(part_points, brush, drawable_area))
	return true


## Draws every pixel of [param mask], which already includes the shape of the brush.
func draw_mask(mask: DrawMask) -> bool:
	if not _can_draw() or not _can_mirror(get_drawable_area()):
		return false
	_draw_mask(mask.cropped(get_drawable_area()))
	return true


## Draws the shape of [param image], without its colors, once per stroke and without any mirrors.
## [param position] is where its top left corner is located in the canvas.
func draw_image_shape(image: Image, position: Vector2i) -> bool:
	if _tool._is_mask_size_zero or not _can_draw(false):
		return false
	var mask := DrawMask.create_from_alpha(image, position)
	_draw_mask(mask.cropped(get_drawable_area()), false)
	return true


## Returns [code]true[/code] if [method draw_mask] can be used.
func can_draw_mask() -> bool:
	return _can_draw() and _can_mirror(get_drawable_area())


## Returns the pixels that the brush covers when it is moved over a shape, inside of [param area].
## [param outline] contains the pixels of the lines, and [param filling] what is inside of them.
## [param is_closed] has to be [code]false[/code] if the lines may not go around all of the filling.
func create_shape_mask(
	outline: Array[Vector2i], filling: Array[Rect2i], area: Rect2i, is_closed := true
) -> DrawMask:
	var brush := get_brush()
	if filling.is_empty() or outline.is_empty():
		return create_mask(outline, brush, area)
	var is_pixel := brush.rect == Rect2i(0, 0, 1, 1)
	if _tool._brush.type not in [Brushes.PIXEL, Brushes.FILLED_CIRCLE]:
		is_closed = false  # The brush has gaps, so it could be around a line without touching it.
	if not is_pixel and not is_closed:
		var shape := _create_filled_mask(
			outline,
			filling,
			brush,
			area.grow_individual(
				brush.rect.end.x, brush.rect.end.y, -brush.rect.position.x, -brush.rect.position.y
			),
			Vector2i.ZERO
		)
		shape.add_points(outline)
		outline = shape.get_points() if _tool.is_image_brush() else shape.get_border()
	var first_pixel := get_brush_points()[0] if get_brush_points() else Vector2i.ZERO
	var mask := _create_filled_mask(outline, filling, brush, area, first_pixel)
	if is_pixel:
		mask.add_points(outline)
	else:
		# Everything that the brush covers without touching the outline is filled already.
		mask.add_brush(brush, outline)
	return mask


## Returns the pixels that [param brush] covers at the [param points] inside of [param area].
static func create_mask(points: Array[Vector2i], brush: DrawMask, area: Rect2i) -> DrawMask:
	if points.is_empty():
		return DrawMask.new(Rect2i())
	var bounds := Rect2i(points[0], Vector2i.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	bounds = Rect2i(bounds.position + brush.rect.position, bounds.size + brush.rect.size)
	var mask := DrawMask.new(bounds.intersection(area))
	if brush.rect.size == Vector2i.ONE and brush.rect.position == Vector2i.ZERO:
		mask.add_points(points)
	else:
		mask.add_brush(brush, points)
	return mask


## Returns a mask of [param filling] that has space for the brush at every pixel of the outline.
func _create_filled_mask(
	outline: Array[Vector2i],
	filling: Array[Rect2i],
	brush: DrawMask,
	area: Rect2i,
	offset: Vector2i
) -> DrawMask:
	var bounds := filling[0]
	for rect in filling:
		bounds = bounds.merge(rect)
	for point in outline:
		bounds = bounds.expand(point)
	bounds = Rect2i(bounds.position + brush.rect.position, bounds.size + brush.rect.size)
	var mask := DrawMask.new(bounds.intersection(area))
	for rect in filling:
		mask.add_rect(Rect2i(rect.position + offset, rect.size))
	return mask


## Returns the functions that move a pixel to its mirrored positions. Each one contains the
## parameters of [method DrawMask.transformed].
static func get_mirrors(project: Project) -> Array[Array]:
	var origins := Tools.get_mirrored_positions(Vector2i.ZERO, project)
	var ends_x := Tools.get_mirrored_positions(Vector2i.RIGHT, project)
	var ends_y := Tools.get_mirrored_positions(Vector2i.DOWN, project)
	var mirrors: Array[Array] = []
	for i in origins.size():
		mirrors.append([origins[i], ends_x[i] - origins[i], ends_y[i] - origins[i]])
	return mirrors


## Returns the functions of [method get_mirrors] that are not only horizontal or vertical.
static func get_diagonal_mirrors(project: Project) -> Array[Array]:
	if not Tools.diagonal_xy_mirror and not Tools.diagonal_x_minus_y_mirror:
		return []
	var mirrors := get_mirrors(project)
	if Tools.horizontal_mirror or Tools.vertical_mirror:
		mirrors = mirrors.filter(func(mirror: Array) -> bool: return mirror[1].x == 0)
	return mirrors


## Returns the copies of [param rect] in all mirrors.
static func get_mirrored_rects(rect: Rect2i, project: Project) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	for mirror in get_mirrors(project):
		rects.append(mirror_rect(rect, mirror))
	return rects


## Returns the copy of [param rect] in one of the mirrors of [method get_mirrors].
static func mirror_rect(rect: Rect2i, mirror: Array) -> Rect2i:
	var x_axis: Vector2i = mirror[1]
	var y_axis: Vector2i = mirror[2]
	# The end of a pixel is the start of its mirrored copy if the axis is flipped.
	var origin: Vector2i = mirror[0] - (x_axis + y_axis).min(Vector2i.ZERO)
	var start := origin + rect.position.x * x_axis + rect.position.y * y_axis
	var end := origin + rect.end.x * x_axis + rect.end.y * y_axis
	return Rect2i(start, end - start).abs()


## Returns the area outside of which nothing can be drawn.
func get_drawable_area() -> Rect2i:
	var project := _tool._stroke_project
	if project.tiles.mode != Tiles.MODE.NONE:
		return project.tiles.get_bounding_rect()
	return Rect2i(Vector2i.ZERO, project.size)


func _can_draw(needs_plain_brush := true) -> bool:
	var project := _tool._stroke_project
	if project == null or _tool._stroke_images.is_empty():
		return false
	if needs_plain_brush and _tool.is_image_brush():
		return false
	if Tools.is_placing_tiles() or _tool._drawer.pixel_perfect:
		return false
	for image in _tool._stroke_images:
		if _tool._stroke_images[image] is not PixelCel or image is not ImageExtended:
			return false
	if project.has_selection and SelectionNode.flag_tilemode:
		return false
	if project.tiles.mode != Tiles.MODE.NONE:
		var tiles := project.tiles
		if (
			tiles.has_mask
			or tiles.x_basis != Vector2i(project.size.x, 0)
			or tiles.y_basis != Vector2i(0, project.size.y)
		):
			return false
		# The same pixel may be drawn more than once.
		if _tool._is_mask_size_zero and not _is_always_replacing():
			return false
	if Tools.dynamics_alpha != Tools.Dynamics.NONE and not _tool._is_mask_size_zero:
		# Overwriting depends on what has been drawn at the mirrored pixels before.
		if _can_overwrite() and not Tools.get_mirrored_positions(Vector2i.ZERO, project).is_empty():
			return false
	return true


## The positions of diagonal mirrors are rounded, so make sure that all of them move the same way.
func _can_mirror(area: Rect2i) -> bool:
	var project := _tool._stroke_project
	var mirrors := get_mirrors(project)
	if mirrors.is_empty():
		return true
	for mirror in mirrors:
		var x_axis: Vector2i = mirror[1]
		var y_axis: Vector2i = mirror[2]
		if x_axis.length_squared() != 1 or y_axis.length_squared() != 1:
			return false
		if x_axis.x * y_axis.x + x_axis.y * y_axis.y != 0:
			return false
	var last := area.end - Vector2i.ONE
	for point: Vector2i in [area.position, last, Vector2i(area.position.x, last.y), area.size / 2]:
		var positions := Tools.get_mirrored_positions(point, project)
		for i in mirrors.size():
			var mirrored: Vector2i = (
				mirrors[i][0] + point.x * mirrors[i][1] + point.y * mirrors[i][2]
			)
			if positions[i] != mirrored:
				return false
	return true


func _can_overwrite() -> bool:
	return _tool._drawer.color_op.get("overwrite") != null


## Returns [code]true[/code] if drawing a pixel twice does the same as drawing it once.
func _is_always_replacing() -> bool:
	var op := _tool._drawer.color_op
	if op.get_mode(_get_color()) != Drawer.ColorOp.Mode.REPLACE:
		return false
	if not Tools.dithering.is_enabled() or not Tools.dithering.is_mixing_colors:
		return true
	return op.get_mode(_get_other_color()) == Drawer.ColorOp.Mode.REPLACE


## Returns [code]true[/code] if the brush can be drawn on the images directly.
func _is_simple() -> bool:
	var project := _tool._stroke_project
	if _tool._brush_density < 100 or not _tool._is_mask_size_zero or project.has_selection:
		return false
	if project.tiles.mode != Tiles.MODE.NONE or Tools.dithering.is_enabled():
		return false
	if Tools.alpha_locked or Tools.hidden_area_lock.enabled:
		return false
	if not Tools.get_mirrored_positions(Vector2i.ZERO, project).is_empty():
		return false
	for image: ImageExtended in _tool._stroke_images:
		if image.is_indexed:
			return false
	return _tool._drawer.color_op.get_mode(_get_color()) == Drawer.ColorOp.Mode.REPLACE


## Drawers only use colors with 8 bits per channel.
func _get_color() -> Color:
	return Color(_tool.tool_slot.color.to_html())


func _get_other_color() -> Color:
	var is_left := _tool.tool_slot.button == MOUSE_BUTTON_LEFT
	var other_button := MOUSE_BUTTON_RIGHT if is_left else MOUSE_BUTTON_LEFT
	return Color(Tools.get_assigned_color(other_button).to_html())


func _draw_simple_points(points: Array[Vector2i], brush: DrawMask, area: Rect2i) -> void:
	var bounds := Rect2i(points[0], Vector2i.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	bounds = Rect2i(bounds.position + brush.rect.position, bounds.size + brush.rect.size)
	bounds = bounds.intersection(area)
	if not bounds.has_area():
		return
	var op := _tool._drawer.color_op
	var color := op.get_replacement(_get_color())
	var is_square := brush.is_filled()
	for image: ImageExtended in _tool._stroke_images:
		var cel := _tool._stroke_images[image] as PixelCel
		cel.ensure_canvas_rect_in_bounds(bounds.position, bounds.size)
		var brush_color: Image
		if not is_square:
			brush_color = DrawMask.create_filled_image(brush.rect.size, image.get_format(), color)
		for point in points:
			var rect := Rect2i(point + brush.rect.position, brush.rect.size)
			var visible_rect := rect.intersection(area)
			if not visible_rect.has_area():
				continue
			var local_rect := Rect2i(visible_rect.position - cel.offset, visible_rect.size)
			if is_square:
				image.fill_rect(local_rect, color)
			else:
				var source := Rect2i(visible_rect.position - rect.position, visible_rect.size)
				image.blit_rect_mask(brush_color, brush.image, source, local_rect.position)


func _draw_mask(mask: DrawMask, has_mirrors := true) -> void:
	var project := _tool._stroke_project
	if _tool._brush_density < 100:
		_remove_random_pixels(mask)
	if project.tiles.mode != Tiles.MODE.NONE:
		mask = _join_tiles(mask)
	if project.has_selection:
		_keep_selected(mask)
	mask = mask.shrunk()
	if not mask.rect.has_area():
		return
	var op := _tool._drawer.color_op
	if _tool._is_mask_size_zero:
		_draw_mask_and_mirrors(mask, has_mirrors)
	elif Tools.dynamics_alpha == Tools.Dynamics.NONE:
		if _drawn == null:
			_drawn = DrawMask.new(Rect2i(Vector2i.ZERO, project.size))
		mask.remove_mask(_drawn)
		_drawn.add_mask(mask)
		_draw_mask_and_mirrors(mask, has_mirrors)
	else:
		var overwritten := _remove_stronger_pixels(mask)
		_draw_mask_and_mirrors(mask, has_mirrors)
		if not overwritten.is_empty():
			var old_overwrite: bool = op.overwrite
			op.overwrite = true
			_draw_mask_and_mirrors(overwritten, has_mirrors)
			op.overwrite = old_overwrite


## Moves the pixels of all tiles to the canvas.
func _join_tiles(mask: DrawMask) -> DrawMask:
	var canvas_rect := Rect2i(Vector2i.ZERO, _tool._stroke_project.size)
	var positions: Array[Vector2i] = Global.canvas.tile_mode.get_tile_positions()
	positions.append(Vector2i.ZERO)
	var area := Rect2i()
	for position in positions:
		var part := Rect2i(mask.rect.position - position, mask.rect.size)
		part = part.intersection(canvas_rect)
		if part.has_area():
			area = area.merge(part) if area.has_area() else part
	var joined := DrawMask.new(area)
	for position in positions:
		joined.add_mask(mask, -position)
	return joined


func _keep_selected(mask: DrawMask) -> void:
	var project := _tool._stroke_project
	var position := Vector2i.ZERO
	if project.selection_map.is_offset_negative(project):
		position = project.selection_map.get_selection_rect(project).position.min(position)
	mask.keep_visible(project.selection_map, position)


func _remove_random_pixels(mask: DrawMask) -> void:
	for point in mask.get_points():
		if randi() % 100 >= _tool._brush_density:
			mask.image.set_pixelv(point - mask.rect.position, Color(0))


## Removes the pixels of [param mask] that have already been drawn with at least the current alpha.
## Returns the pixels that have to be overwritten instead of blended, to avoid blending twice.
func _remove_stronger_pixels(mask: DrawMask) -> DrawMask:
	var overwritten := DrawMask.new(mask.rect)
	var can_overwrite := _can_overwrite()
	var alpha_dynamic := Tools.get_alpha_dynamic()
	var first_image := _tool._stroke_images.keys()[0] as Image
	var image_rect := Rect2i(Vector2i.ZERO, first_image.get_size())
	var width := _tool._stroke_project.size.x
	for point in mask.get_points():
		var i := point.x + point.y * width
		if i >= _tool._mask.size():
			continue
		var old_alpha := _tool._mask[i]
		if old_alpha < alpha_dynamic:
			_tool._mask[i] = alpha_dynamic
			if not can_overwrite or old_alpha <= 0.0:
				continue
			var alpha := first_image.get_pixelv(point).a if image_rect.has_point(point) else 1.0
			if old_alpha <= alpha:
				continue
			overwritten.image.set_pixelv(point - mask.rect.position, Color.WHITE)
		mask.image.set_pixelv(point - mask.rect.position, Color(0))
	return overwritten


func _draw_mask_and_mirrors(mask: DrawMask, has_mirrors := true) -> void:
	var project := _tool._stroke_project
	var masks: Array[DrawMask] = [mask]
	var mirrors: Array[Array] = []
	if has_mirrors:
		mirrors = get_mirrors(project)
	for mirror in mirrors:
		var mirrored := mask.transformed(mirror[0], mirror[1], mirror[2])
		mirrored = mirrored.cropped(Rect2i(Vector2i.ZERO, project.size))
		if project.has_selection:
			_keep_selected(mirrored)
		masks.append(mirrored)
	for image: ImageExtended in _tool._stroke_images:
		for part in masks:
			_draw_on_image(part, image, _tool._stroke_images[image])


func _draw_on_image(mask: DrawMask, image: ImageExtended, cel: PixelCel) -> void:
	if not mask.rect.has_area():
		return
	var other: DrawMask
	if Tools.hidden_area_lock.enabled or Tools.dithering.is_enabled():
		mask = mask.duplicate_mask()
		if Tools.hidden_area_lock.enabled:
			mask.remove_visible(Tools.hidden_area_lock.get_mask(cel), Vector2i.ZERO)
		if Tools.dithering.is_enabled():
			var pattern := Tools.dithering.get_mask(_tool._stroke_project.size)
			if Tools.dithering.is_mixing_colors and _tool._is_drawing_with_color():
				other = mask.duplicate_mask()
				other.remove_visible(pattern, Vector2i.ZERO)
			mask.keep_visible(pattern, Vector2i.ZERO)
	_draw_with_color(mask, image, cel, _get_color())
	if other != null:
		_draw_with_color(other, image, cel, _get_other_color())


func _draw_with_color(mask: DrawMask, image: ImageExtended, cel: PixelCel, color: Color) -> void:
	mask = mask.shrunk()
	if not mask.rect.has_area():
		return
	if Tools.alpha_locked:
		mask = mask.duplicate_mask()
		mask.keep_visible(image, cel.offset)
	else:
		cel.ensure_canvas_rect_in_bounds(mask.rect.position, mask.rect.size)
	var local_position := mask.rect.position - cel.offset
	var op := _tool._drawer.color_op
	var mode := op.get_mode(color)
	if mode == Drawer.ColorOp.Mode.REPLACE:
		image.fill_mask(mask.image, local_position, op.get_replacement(color))
	elif mode == Drawer.ColorOp.Mode.BLEND and not image.is_indexed:
		image.blend_rect_mask(
			DrawMask.create_filled_image(mask.rect.size, image.get_format(), color),
			mask.image,
			Rect2i(Vector2i.ZERO, mask.rect.size),
			local_position
		)
	else:
		for point in mask.get_points():
			_tool._drawer.simple_drawer.set_pixel(image, point - cel.offset, color, op)
