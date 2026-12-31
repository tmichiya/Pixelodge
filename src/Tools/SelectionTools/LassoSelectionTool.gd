class_name LassoSelectionTool
extends BaseSelectionTool
## The parts that the lasso and the polygon selection have in common.

var _draw_points: Array[Vector2i] = []

## The lines that are shown until the selection is applied. Only the pixels that have been added
## since the last time are drawn.
var _preview_image: Image
var _preview_texture: ImageTexture
var _preview_count := 0  ## The number of points that are a part of the image.
var _preview_state := []  ## The image has to be drawn again if something of this changes.
var _preview_line: Array[Vector2i] = []
## The pixels that only belong to the line to the mouse.
var _preview_line_pixels: Array[Vector2i] = []


## Shows the points that have been drawn, and [param line], which can change every time.
func _show_preview(line: Array[Vector2i] = []) -> void:
	var project := Global.current_project
	var state := [
		project,
		project.size,
		Tools.horizontal_mirror,
		Tools.vertical_mirror,
		BrushPainter.get_diagonal_mirrors(project),
		project.x_symmetry_point,
		project.y_symmetry_point
	]
	var is_new := (
		_preview_image == null or state != _preview_state or _preview_count > _draw_points.size()
	)
	if is_new:
		_clear_preview()
		_preview_state = state
		_preview_image = Image.create(project.size.x, project.size.y, false, Image.FORMAT_LA8)
	if is_new or _preview_count < _draw_points.size() or line != _preview_line:
		for pixel in _preview_line_pixels:
			_preview_image.set_pixelv(pixel, Color(0))
		_draw_preview_pixels(_draw_points.slice(_preview_count))
		_preview_line_pixels = _draw_preview_pixels(line)
		_preview_count = _draw_points.size()
		_preview_line = line
		if is_new:
			_preview_texture = ImageTexture.create_from_image(_preview_image)
		else:
			_preview_texture.update(_preview_image)
	Global.canvas.previews_sprite.texture = _preview_texture


## Returns the pixels that have not been drawn before.
func _draw_preview_pixels(points: Array[Vector2i]) -> Array[Vector2i]:
	var new_pixels: Array[Vector2i] = []
	var area := Rect2i(Vector2i.ZERO, _preview_image.get_size())
	for pixel in points + mirror_array(points):
		if area.has_point(pixel) and _preview_image.get_pixelv(pixel).a == 0:
			_preview_image.set_pixelv(pixel, Color.WHITE)
			new_pixels.append(pixel)
	return new_pixels


func _clear_preview() -> void:
	_preview_image = null
	_preview_texture = null
	_preview_count = 0
	_preview_state.clear()
	_preview_line = []
	_preview_line_pixels.clear()
	Global.canvas.previews_sprite.texture = null


func _apply_points() -> void:
	var project := Global.current_project
	var previous_selection_map := SelectionMap.new()  # Used for intersect
	previous_selection_map.copy_from(project.selection_map)
	if not _add and not _subtract and not _intersect:
		Global.canvas.selection.clear_selection()
	if _draw_points.size() > 3:
		if _intersect:
			project.selection_map.clear()
		_select_polygon(_draw_points, project, previous_selection_map)
		# Handle mirroring
		mirror_array(_draw_points, _select_polygon.bind(project, previous_selection_map))
	elif _add or _subtract or _intersect:
		Global.canvas.selection.clear_selection()
	Global.canvas.selection.commit_undo("Select", undo_data)


func _select_polygon(
	points: Array[Vector2i], project: Project, previous_selection_map: SelectionMap
) -> void:
	var selection_map := project.selection_map
	var map_area := Rect2i(Vector2i.ZERO, selection_map.get_size())
	var tilemap: CelTileMap
	var area := map_area
	if Tools.is_placing_tiles():
		tilemap = project.get_current_cel() as CelTileMap
		# If the layer has been moved, a pixel outside of the canvas can select a tile that is inside.
		area = area.grow_individual(
			maxi(tilemap.offset.x, 0) + tilemap.get_tile_size().x,
			maxi(tilemap.offset.y, 0) + tilemap.get_tile_size().y,
			maxi(-tilemap.offset.x, 0),
			maxi(-tilemap.offset.y, 0)
		)
	var bounds := Rect2i(points[0], Vector2i.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var rects := DrawingAlgos.get_polygon_filling(points, bounds.intersection(area))
	for point in points:
		if map_area.has_point(point):
			rects.append(Rect2i(point, Vector2i.ONE))
	if not _intersect:
		for rect in rects:
			selection_map.select_rect(rect, not _subtract)
		if tilemap:
			_select_cells(tilemap, rects, selection_map)
		return
	var used := bounds.grow_individual(0, 0, 1, 1).intersection(map_area)
	if not used.has_area():
		return
	# The pixels that are inside of the polygon as well as the previous selection.
	var shape := SelectionMap.new()
	shape.copy_from(selection_map)
	shape.clear()
	for rect in rects:
		shape.select_rect(rect)
	var shift := Vector2i.ZERO
	if previous_selection_map.is_offset_negative(project):
		shift = previous_selection_map.get_selection_rect(project).position.min(Vector2i.ZERO)
	var both := SelectionMap.new()
	both.copy_from(selection_map)
	both.clear()
	var white := SelectionMap.new()
	white.copy_from(both)
	white.select_all()
	# Both images have to be at the same place.
	var previous := SelectionMap.new()
	previous.copy_from(both)
	previous.blit_rect(
		previous_selection_map, Rect2i(used.position - shift, used.size), used.position
	)
	both.blit_rect_mask(previous, shape, used, used.position)
	selection_map.blit_rect_mask(white, both, used, used.position)
	if tilemap:
		_select_cells(tilemap, _get_selected_rects(both, used), selection_map)


## Selects the tiles that contain a pixel of [param rects].
func _select_cells(tilemap: CelTileMap, rects: Array[Rect2i], selection_map: SelectionMap) -> void:
	var cells: Dictionary[Vector2i, bool] = {}
	var tile_size := tilemap.get_tile_size()
	if tilemap.get_tile_shape() == TileSet.TILE_SHAPE_SQUARE:
		for rect in rects:
			var first := tilemap.get_cell_position(rect.position)
			var last := tilemap.get_cell_position(rect.end - Vector2i.ONE)
			for x in range(first.x, last.x + 1):
				for y in range(first.y, last.y + 1):
					cells[Vector2i(x, y)] = true
	else:
		var layer := tilemap.create_tilemap_layer_dull_node()
		@warning_ignore("integer_division")
		var center := tile_size / 2
		for rect in rects:
			for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
					cells[layer.local_to_map(Vector2i(x, y) - center)] = true
		layer.free()
	for cell in cells:
		select_tilemap_cell(tilemap, cell * tile_size, selection_map, not _subtract)


static func _get_selected_rects(map: SelectionMap, area: Rect2i) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	var data := map.get_data()
	var width := map.get_width()
	for y in range(area.position.y, area.end.y):
		var start := -1
		for x in range(area.position.x, area.end.x + 1):
			# Every pixel has a byte for the lightness and one for the alpha.
			var is_selected := x < area.end.x and data[(y * width + x) * 2 + 1] > 0
			if is_selected and start < 0:
				start = x
			elif not is_selected and start >= 0:
				rects.append(Rect2i(start, y, x - start, 1))
				start = -1
	return rects
