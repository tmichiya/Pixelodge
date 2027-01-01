class_name Canvas
extends Node2D

const CURSOR_SPEED_RATE := 6.0

var current_pixel := Vector2.ZERO
var sprite_changed_this_frame := false  ## For optimization purposes
var update_all_layers := false
## For optimization purposes. A kind of override to force include a layer during canvas update.
## Used in Undo/Redo for FX and visibility changes
var mandatory_update_layers := PackedInt32Array()
var project_changed := false
var move_preview_location := Vector2i.ZERO
var layer_texture_array := Texture2DArray.new()
var layer_metadata_image := Image.new()
var layer_metadata_texture := ImageTexture.new()
## Images with the size of the project, that are shown instead of the ones of the cels. The cels
## keep their own images, so a preview can neither be saved, exported nor picked from.
var preview_images: Dictionary[PixelCel, ImageExtended] = {}:
	set(value):
		if value.is_empty() and preview_images.is_empty():
			return
		var cels := preview_images.keys() + value.keys()
		preview_images = value
		# Updating layers that did not change is slow in big files.
		var project := Global.current_project
		for cel: BaseCel in cels:
			var layer := project.frames[project.current_frame].cels.find(cel)
			if layer != -1:
				mandatory_update_layers.append(layer)
		queue_redraw()
## If [code]true[/code], a dialog uses the canvas to show its result, and only the view can change.
var is_locked := false:
	set(value):
		is_locked = value
		for node: CanvasItem in [indicators, previews, previews_sprite]:
			node.visible = not is_locked

## What is in every layer of [member layer_texture_array], so that only changes are uploaded.
var _uploaded_contents: Array[Array] = []
## True if a tool has changed the selected cels since the last time the layers were drawn.
var _is_drawing := false
## Used by [method _get_project_sized_image], to not create an image on every movement.
var _project_sized_image: Image

@onready var currently_visible_frame: SubViewport = $CurrentlyVisibleFrame
@onready var current_frame_drawer: Node2D = $CurrentlyVisibleFrame/CurrentFrameDrawer
@onready var tile_mode: Node2D = $TileMode
@onready var color_index: Node2D = $ColorIndex
@onready var selection: SelectionNode = $Selection
@onready var onion_past: Node2D = $OnionPast
@onready var onion_future: Node2D = $OnionFuture
@onready var crop_rect: CropRect = $CropRect
@onready var indicators: Node2D = $Indicators
@onready var previews: Node2D = $Previews
@onready var previews_sprite: Sprite2D = $PreviewsSprite
@onready var mouse_guide_container: Node2D = $MouseGuideContainer
@onready var gizmos_3d: Node2D = $Gizmos3D
@onready var measurements: Node2D = $Measurements
@onready var reference_image_container: Node2D = $ReferenceImages
@onready var tilemap_property_drawing: Node2D = $TilemapPropertyDrawing


func _ready() -> void:
	material.set_shader_parameter("layers", layer_texture_array)
	material.set_shader_parameter("metadata", layer_metadata_texture)
	Global.project_created.connect(camera_zoom)
	Global.project_about_to_switch.connect(_on_project_about_to_switch)
	Global.project_switched.connect(_on_project_switched)
	Global.cel_switched.connect(queue_redraw_all_layers)
	TouchGestures.multi_tap.connect(_on_multi_tap)
	onion_past.type = onion_past.PAST
	onion_past.blue_red_color = Global.onion_skinning_past_color
	onion_future.type = onion_future.FUTURE
	onion_future.blue_red_color = Global.onion_skinning_future_color
	await get_tree().process_frame
	camera_zoom()


func _draw() -> void:
	var project := Global.current_project
	draw_set_transform(position, rotation, scale)
	# Placeholder so we can have a material here
	var image_to_draw := project.empty_image_texture
	draw_texture(image_to_draw, Vector2.ZERO)
	draw_layers(project_changed)
	project_changed = false
	if Global.onion_skinning:
		refresh_onion()
	currently_visible_frame.size = project.size
	current_frame_drawer.queue_redraw()
	tile_mode.queue_redraw()
	draw_set_transform(position, rotation, scale)
	color_index.queue_redraw()


func _input(event: InputEvent) -> void:
	# Move the cursor with the keyboard (numpad keys by default)
	var mouse_movement := Input.get_vector(
		&"move_mouse_left", &"move_mouse_right", &"move_mouse_up", &"move_mouse_down"
	)
	# Don't process anything below if the input isn't a mouse event, a tool activation shortcut,
	# or the numpad keys that move the cursor.
	# This decreases CPU/GPU usage slightly.
	if event is not InputEventMouseMotion and event is not InputEventGesture:
		if (
			mouse_movement == Vector2.ZERO
			and not (
				event.is_action(&"activate_left_tool") or event.is_action(&"activate_right_tool")
			)
		):
			return
	if mouse_movement != Vector2.ZERO:
		var tmp_position := get_viewport().get_mouse_position()
		tmp_position += mouse_movement * CURSOR_SPEED_RATE
		get_viewport().warp_mouse(tmp_position)
	current_pixel = get_local_mouse_position()

	sprite_changed_this_frame = false
	Tools.handle_draw(Vector2i(current_pixel.floor()), event)

	if sprite_changed_this_frame:
		show_drawn_pixels()


## Has to be called after a tool has changed the images of the selected cels.
func show_drawn_pixels() -> void:
	_is_drawing = true
	queue_redraw()
	update_selected_cels_textures()


func queue_redraw_all_layers() -> void:
	project_changed = true
	var project := Global.current_project
	var current_cel := project.get_current_cel()
	if current_cel is Cel3D:
		var layer_3d := project.layers[project.current_layer] as Layer3D
		layer_3d.animation_player.speed_scale = project.fps
		layer_3d.animation.length = project.frames.size()
		layer_3d.animation_player.seek(project.current_frame, true)
		current_cel.update_texture()
	else:
		queue_redraw()


func camera_zoom(project := Global.current_project) -> void:
	await get_tree().process_frame
	for camera: CanvasCamera in get_tree().get_nodes_in_group("CanvasCameras"):
		camera.fit_to_frame(project.size)
		if camera.index != CanvasCamera.Cameras.SMALL and ZoomMenu.default_zoom > 0.0:
			camera.zoom = Vector2.ONE * ZoomMenu.default_zoom
	Global.transparent_checker.update_rect()


static func get_canvas_cel_image(cel: BaseCel, layer: BaseLayer, image: Image) -> void:
	var project := layer.project
	if layer.is_blender():
		var frame := project.frames[project.current_frame]
		var blended: Image = layer.blend_children(frame, false, Global.display_layer_effects)
		image.copy_from(blended)
	else:
		if Global.display_layer_effects:
			var animate_params := layer.index != project.current_layer
			image.copy_from(layer.display_effects(cel, animate_params))
			if layer.use_cel_image_for_effects:
				image.copy_from(project.crop_image_to_project_size(image, cel.offset))
		else:
			image.copy_from(project.crop_image_to_project_size(cel.get_image(), cel.offset))


func update_texture(
	layer_i: int, frame_i := -1, project := Global.current_project, undo := false
) -> void:
	if frame_i == -1:
		frame_i = project.current_frame

	if frame_i < project.frames.size() and layer_i < project.layers.size():
		var current_cel := project.frames[frame_i].cels[layer_i]
		current_cel.update_texture(undo)
		# Needed so that changes happening to the non-selected layer(s) are also visible
		# e.g. when undoing/redoing, when applying image effects to the entire frame, etc
		if frame_i != project.current_frame:
			# Don't update if the cel is on a different frame (can happen with undo/redo)
			return
		var layer := project.layers[layer_i].get_blender_ancestor()
		var l_tx_size := Vector2i(layer_texture_array.get_width(), layer_texture_array.get_height())
		if project.size == l_tx_size:
			_upload_layer(layer, project.ordered_layers.find(layer.index))


func update_selected_cels_textures(project := Global.current_project) -> void:
	for cel_index in project.selected_cels:
		var frame_index: int = cel_index[0]
		var layer_index: int = cel_index[1]
		if frame_index < project.frames.size() and layer_index < project.layers.size():
			var current_cel := project.frames[frame_index].cels[layer_index]
			current_cel.update_texture()


func draw_layers(force_recreate := false) -> void:
	var offsets: Dictionary[PixelCel, Vector2i] = {}
	for cel in preview_images:
		offsets[cel] = cel.offset
		cel.offset = Vector2i.ZERO
		cel.preview_image = preview_images[cel]
	_draw_layer_images(force_recreate)
	for cel in offsets:
		cel.offset = offsets[cel]
		cel.preview_image = null


func _draw_layer_images(force_recreate: bool) -> void:
	var project := Global.current_project
	var recreate_texture_array := (
		layer_texture_array.get_layers() != project.layers.size()
		or layer_texture_array.get_width() != project.size.x
		or layer_texture_array.get_height() != project.size.y
	)
	if recreate_texture_array:
		var textures: Array[Image] = []
		textures.resize(project.layers.size())
		textures.fill(Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8))
		layer_texture_array.create_from_images(textures)
		_uploaded_contents.clear()
		_uploaded_contents.resize(project.layers.size())
	if recreate_texture_array or force_recreate:
		# Nx4 texture, where N is the number of layers and the first row are the blend modes,
		# the second are the opacities, the third are the clipping mask booleans
		# and the fourth are the mask modes.
		layer_metadata_image = Image.create(project.layers.size(), 4, false, Image.FORMAT_R8)
		# Draw current frame layers
		for i in project.layers.size():
			_update_texture_array_layer(project, project.layers[i])
	else:  # Update the TextureArray
		if layer_texture_array.get_layers() > 0:
			# Groups are blended after the loop, so it only happens once for all of their children.
			var groups_to_update: Array[BaseLayer] = []
			for i in project.layers.size():
				var layer := project.layers[i]
				if not update_all_layers:
					var test_array := [project.current_frame, i]
					if not test_array in project.selected_cels:
						var include := false
						# Some layers are required for mandatory update because they are part of
						# an undo/redo action that is being performed right now. The may not be
						# currently selected but still require an update
						if i in mandatory_update_layers:
							include = true
						else:
							var parents := layer.get_ancestors()
							# Even if the layer itself is not changed, if it is part of a group layer
							# with passthrough mode, it will still need an update if it's group cel is
							# selected.
							for parent in parents:
								if not parent.is_blender():
									var test_array_parent := [project.current_frame, parent.index]
									if test_array_parent in project.selected_cels:
										include = true
						if not include:
							continue
				var parent_layer := layer.get_blender_ancestor()
				if parent_layer.is_blender():
					# True when the layer has parents. In that case, update its top-most parent.
					if not parent_layer in groups_to_update:
						groups_to_update.append(parent_layer)
				if layer != parent_layer or not layer.is_blender():
					_update_texture_array_layer(project, layer)
			for group in groups_to_update:
				_update_texture_array_layer(project, group)
	if layer_texture_array.get_layers() > 0:
		_update_metadata_texture(project)

	mandatory_update_layers = []
	update_all_layers = false
	_is_drawing = false


## The opacity of folders is found out every time, because it does not belong to a single layer.
## So is the one of all layers if there are keyframes, which can change without the layer.
func _update_metadata_texture(project: Project) -> void:
	var frame := project.frames[project.current_frame]
	if project.layers.any(func(layer): return not layer.animated_params["opacity"].is_empty()):
		for layer in project.layers:
			_update_layer_metadata(project, layer)
	var sections := FolderOpacity.get_sections(
		project.get_ordered_layers(), project.layers, frame, false
	)
	var metadata := FolderOpacity.add_to_metadata(layer_metadata_image, sections)
	if Vector2i(layer_metadata_texture.get_size()) == metadata.get_size():
		layer_metadata_texture.update(metadata)
	else:
		layer_metadata_texture.set_image(metadata)


func _update_texture_array_layer(project: Project, layer: BaseLayer) -> void:
	var ordered_index := project.ordered_layers.find(layer.index)
	# Layers inside of groups are only used if they are displayed directly, or highlighted.
	_upload_layer(layer, ordered_index)
	_update_layer_metadata(project, layer)


func _update_layer_metadata(project: Project, layer: BaseLayer) -> void:
	var ordered_index := project.ordered_layers.find(layer.index)
	var cel := project.frames[project.current_frame].cels[layer.index]
	DrawingAlgos.set_layer_metadata_image(
		layer, cel, layer_metadata_image, ordered_index, not layer.is_blended_by_ancestor(), false
	)


## Updates a layer of [member layer_texture_array], if its image has changed.
func _upload_layer(layer: BaseLayer, ordered_index: int) -> void:
	if ordered_index < 0 or ordered_index >= _uploaded_contents.size():
		return
	var project := layer.project
	var cel := project.frames[project.current_frame].cels[layer.index]
	var image := cel.get_image()
	var content := []
	if not is_instance_valid(image):
		return
	if not layer.is_blender() and not layer.has_visible_effects():
		if _is_drawing and [project.current_frame, layer.index] in project.selected_cels:
			# The image has changed for sure, so it does not have to be compared. Its data is not
			# remembered, because the next change would have to copy all of it.
			_uploaded_contents[ordered_index] = []
			layer_texture_array.update_layer(
				_get_project_sized_image(project, image, cel.offset), ordered_index
			)
			return
		# Compare the image of the cel itself, to avoid copying it if nothing has changed.
		content = [cel.offset, image.get_size(), image.get_format(), image.get_data()]
		if content == _uploaded_contents[ordered_index]:
			return
		image = _get_project_sized_image(project, image, cel.offset)
	else:
		image = Image.new()
		get_canvas_cel_image(cel, layer, image)
		content = [Vector2i.ZERO, image.get_size(), image.get_format(), image.get_data()]
		if content == _uploaded_contents[ordered_index]:
			return
	image.convert(Image.FORMAT_RGBA8)
	layer_texture_array.update_layer(image, ordered_index)
	_uploaded_contents[ordered_index] = content


## Returns [param image] itself if it covers the canvas exactly, to avoid copying it.
## Otherwise the result is only valid until the next call.
func _get_project_sized_image(project: Project, image: Image, offset: Vector2i) -> Image:
	var is_rgba := image.get_format() == Image.FORMAT_RGBA8 and not image.has_mipmaps()
	if is_rgba and offset == Vector2i.ZERO and image.get_size() == project.size:
		return image
	if not is_rgba:
		image = project.crop_image_to_project_size(image, offset)
		image.convert(Image.FORMAT_RGBA8)
		return image
	if not _project_sized_image or _project_sized_image.get_size() != project.size:
		_project_sized_image = Image.create_empty(
			project.size.x, project.size.y, false, Image.FORMAT_RGBA8
		)
	else:
		_project_sized_image.fill(Color(0, 0, 0, 0))
	_project_sized_image.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), offset)
	return _project_sized_image


func refresh_onion() -> void:
	onion_past.queue_redraw()
	onion_future.queue_redraw()


func _on_project_about_to_switch() -> void:
	var project := Global.current_project
	if project.resized.is_connected(camera_zoom):
		project.resized.disconnect(camera_zoom)


func _on_project_switched() -> void:
	var project := Global.current_project
	if not project.resized.is_connected(camera_zoom):
		project.resized.connect(camera_zoom.bind(project))


func _on_multi_tap(fingers: int, event_pos: Vector2):
	if is_locked or not get_viewport_rect().has_point(event_pos):
		return
	if fingers == 2 and Global.undo_with_tap:
		Global.current_project.file.undo()
	elif fingers == 3 and Global.redo_with_tap:
		Global.current_project.file.redo()
	elif fingers == 4 and Global.zen_with_tap:
		Global.zen_mode_toggled.emit()
