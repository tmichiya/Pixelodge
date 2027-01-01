class_name ViewRenderer
extends Node2D
## Draws a frame of any project, for the views that are not being edited.

const REFRESH_INTERVAL := 1.0 / 30.0

var state: ViewState
var view_size := Vector2.ZERO
var _needs_refresh := true
var _time_since_refresh := 0.0
var _checker_texture: ImageTexture


func _ready() -> void:
	material = ShaderMaterial.new()
	material.shader = DrawingAlgos.blend_layers_shader
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Global.canvas.draw.connect(queue_refresh)
	Global.cel_switched.connect(queue_refresh)


func _process(delta: float) -> void:
	_time_since_refresh += delta
	if _needs_refresh and _time_since_refresh >= REFRESH_INTERVAL and is_visible_in_tree():
		refresh()


## Refreshes what is shown soon, no matter how often this gets called in the meantime.
func queue_refresh() -> void:
	_needs_refresh = true


func refresh() -> void:
	_needs_refresh = false
	_time_since_refresh = 0.0
	if state == null:
		return
	state.validate()
	transform = state.get_view_transform(view_size)
	_update_layers()
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	draw_texture(state.project.empty_image_texture, Vector2.ZERO)


func _update_layers() -> void:
	var project := state.project
	var frame := state.frame
	# The images are shown with the palette that is selected in this view.
	var changed_cels: Array[PixelCel] = []
	if project.is_indexed() and not project.per_frame_palette:
		if state.palette != Palettes.current_palette:
			for cel in frame.cels:
				if cel is PixelCel and cel is not CelTileMap:
					changed_cels.append(cel)
					cel.frame_palette = state.palette
	var previous_ordered_layers := project.ordered_layers
	project.order_layers(project.frames.find(frame))
	var textures: Array[Image] = []
	# See [method DrawingAlgos.set_layer_metadata_image].
	var metadata_image := Image.create(project.layers.size(), 4, false, Image.FORMAT_R8)
	for i in project.layers.size():
		var layer := project.layers[project.ordered_layers[i]]
		var cel := frame.cels[layer.index]
		var cel_image: Image
		if layer.is_blended_by_ancestor():
			# The image is already a part of the one of the group, and will not be drawn.
			cel_image = Image.create_empty(
				project.size.x, project.size.y, false, Image.FORMAT_RGBA8
			)
		elif layer.is_blender():
			cel_image = layer.blend_children(frame, true, Global.display_layer_effects)
		elif Global.display_layer_effects:
			cel_image = layer.display_effects(cel)
			if layer.use_cel_image_for_effects:
				cel_image = project.crop_image_to_project_size(cel_image, cel.offset)
		else:
			cel_image = project.crop_image_to_project_size(cel.get_image(), cel.offset)
		textures.append(cel_image)
		DrawingAlgos.set_layer_metadata_image(
			layer, cel, metadata_image, i, not layer.is_blended_by_ancestor()
		)
	metadata_image = FolderOpacity.add_to_metadata(
		metadata_image,
		FolderOpacity.get_sections(project.get_ordered_layers(), project.layers, frame)
	)
	project.ordered_layers = previous_ordered_layers
	for cel in changed_cels:
		cel.frame_palette = null
		cel.get_image()
	if project.uses_frame_palettes():
		# Linked cels may have been changed to the palette of this frame.
		for cel in Global.current_project.frames[Global.current_project.current_frame].cels:
			cel.get_image()
	if DisplayServer.get_name() == "headless":
		return
	var texture_array := Texture2DArray.new()
	texture_array.create_from_images(textures)
	material.set_shader_parameter("layers", texture_array)
	material.set_shader_parameter("metadata", ImageTexture.create_from_image(metadata_image))


## Draws the background of transparent areas on [param canvas_item], in its coordinates.
func draw_checker(canvas_item: CanvasItem) -> void:
	if state == null:
		return
	if _checker_texture == null:
		_checker_texture = ImageTexture.new()
	var checker := Image.create(2, 2, false, Image.FORMAT_RGB8)
	checker.fill(Global.checker_color_1)
	checker.set_pixel(1, 0, Global.checker_color_2)
	checker.set_pixel(0, 1, Global.checker_color_2)
	_checker_texture.set_image(checker)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var canvas_size := Vector2(state.project.size)
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var point := transform * (corner * canvas_size)
		points.append(point)
		uvs.append(point / (Global.checker_size * 2.0))
	canvas_item.draw_colored_polygon(points, Color.WHITE, uvs, _checker_texture)
