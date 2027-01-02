# gdlint: ignore=max-public-methods
class_name Project
extends RefCounted
## A class for project properties.

signal removed
signal serialized(dict: Dictionary)
signal about_to_deserialize(dict: Dictionary)
signal resized
signal selection_changed
signal fps_changed
signal layers_updated
signal frames_updated
signal tags_changed

const INDEXED_MODE := -1

const WARNING_LOADING_3D_LAYERS_MSG := """Projects with 3D layers exported with a Pixelorama version
older than 1.2 are no longer compatible with current versions. If you want to keep the 3D data
of this project, please close it and finish your work using version 1.1.9.
Do NOT save over this file using version 1.2 and on, otherwise your 3D data will be lost!"""
var name := "":
	set(value):
		name = value
		var project_index := Global.projects.find(self)
		if project_index < Global.tabs.tab_count and project_index > -1:
			Global.tabs.set_tab_title(project_index, name)
		export_profile.file_name = name
var size: Vector2i:
	set = _size_changed
var undo_redo := UndoRedo.new()
## Increases every time something is changed, undone or redone.
var content_version := 0
var tiles: Tiles
var can_undo := true
## The cel images that [ColorRegistration] has already seen, by their instance ID.
var known_images: Dictionary[int, bool] = {}
## The images of the cels after the last change, by their instance ID.
var current_images: Dictionary[int, bool] = {}
## If [code]true[/code], [ColorRegistration] looks for all of the registered colors after the next
## change, and not only for the ones that it has removed from an image.
var checks_all_registered_colors := true
## The colors that the user did not want to have in the palette, as numbers of the image data.
var ignored_colors: Dictionary[int, bool] = {}
var color_mode: int = Image.FORMAT_RGBA8:
	set(value):
		if color_mode != value:
			color_mode = value
			for cel in get_all_pixel_cels():
				cel.set_indexed_mode(is_indexed())
			if self == Global.current_project:
				Global.project_color_mode_changed.emit()
		Global.canvas.color_index.queue_redraw()
var fill_color := Color(0)
var has_changed := false:
	set(value):
		has_changed = value
		var tab_index := Global.projects.find(self)
		if tab_index == -1:
			return
		if value:
			Global.project_data_changed.emit(self)
			Global.tabs.set_tab_title(tab_index, "●" + name)
			JavaScriptBridge.eval("setUnsavedChanges(true);")
		else:
			Global.tabs.set_tab_title(tab_index, name)
			JavaScriptBridge.eval("setUnsavedChanges(false);")
# frames and layers Arrays should generally only be modified directly when
# opening/creating a project. When modifying the current project, use
# the add/remove/move/swap_frames/layers methods
var frames: Array[Frame] = []
var layers: Array[BaseLayer] = []
var current_frame := 0
var current_layer := 0
var selected_cels := [[0, 0]]  ## Array of Arrays of 2 integers (frame & layer)
## Array that contains the order of the [BaseLayer] indices that are being drawn.
## Takes into account each [BaseCel]'s invidiual z-index. If all z-indexes are 0, then the
## array just contains the indices of the layers in increasing order.
## See [method order_layers].
var ordered_layers: Array[int] = [0]
var next_keyframe_id := 0
## Used as a placeholder to allow canvas drawing.
var empty_image_texture: ImageTexture

var animation_tags: Array[AnimationTag] = []:
	set(value):
		animation_tags = value
		tags_changed.emit()
var guides: Array[Guide] = []
var brushes: Array[Image] = []
## The file that this project is saved in, together with its other image assets.
var file := ProjectFile.new(self)
var asset_name := ""  ## The name of the project as an image asset of its [member file].
var label_color := Color.TRANSPARENT  ## The color of the image asset in the list of assets.
## The folder inside of the pxo file that contains the data of the project.
## It is empty for the first image asset, so that other versions can open that one.
var folder_in_file := ""
## The project palettes. All image assets of a file share this dictionary.
var palettes: Dictionary[String, Palette] = {}
## Name of selected palette (for "project" palettes only)
var project_current_palette_name: String = ""
## If [code]true[/code], every frame has its own palette in indexed mode.
## See [member Frame.palette].
var per_frame_palette := false
var reference_images: Array[ReferenceImage] = []
var reference_index: int = -1  ## The currently selected index ReferenceImage
var vanishing_points: Array[Dictionary] = []  ## Array of Vanishing Points data.
var fps := 6.0:
	set(value):
		fps = value
		fps_changed.emit()
## If [code]true[/code], blended images are included in the pxo files.
var include_blended_images := false
var license := ""  ## The license of the project, set in the project properties.
var user_data := ""  ## User defined data, set in the project properties.
var author_display_name := ""  ## The displayed name of the project author.
var author_real_name := ""  ## The real name of the project author.
var author_contact := ""  ## The contact info of the project author.
var author_company := ""  ## The company name of the project author.

var x_symmetry_point: float
var y_symmetry_point: float
var xy_symmetry_point: Vector2
var x_minus_y_symmetry_point: Vector2
var x_symmetry_axis := SymmetryGuide.new()
var y_symmetry_axis := SymmetryGuide.new()
var diagonal_xy_symmetry_axis := SymmetryGuide.new()
var diagonal_x_minus_y_symmetry_axis := SymmetryGuide.new()

var selection_map := SelectionMap.new()
var prev_selection_map := SelectionMap.new()
## This is useful for when the selection is outside of the canvas boundaries,
## on the left and/or above (negative coords)
var selection_offset := Vector2i.ZERO:
	set(value):
		selection_offset = value
		Global.canvas.selection.marching_ants_outline.offset = selection_offset
var has_selection := false
var tilesets: Array[TileSetCustom]

## For every camera (currently there are 3)
var cameras_rotation: PackedFloat32Array = [0.0, 0.0, 0.0]
var cameras_zoom: PackedVector2Array = [
	Vector2(0.15, 0.15), Vector2(0.15, 0.15), Vector2(0.15, 0.15)
]
var cameras_offset: PackedVector2Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var cameras_flip: PackedVector2Array = [Vector2.ONE, Vector2.ONE, Vector2.ONE]

var save_path := ""  ## Path the pxo gets saved to (or is loaded from)
var was_exported := false
var export_overwrite := false
var backup_path := ""
var export_profile := Export.ExportProfile.new()


func _init(
	_frames: Array[Frame] = [], _name := tr("untitled"), _size := Vector2i(64, 64), add_tab := true
) -> void:
	frames = _frames
	name = _name
	size = _size
	tiles = Tiles.new(size)
	selection_map.copy_from(Image.create(size.x, size.y, false, Image.FORMAT_LA8))
	asset_name = file.get_unused_name()
	if add_tab:
		Global.tabs.add_tab(name)
	undo_redo.max_steps = Global.max_undo_steps
	undo_redo.version_changed.connect(_on_undo_redo_version_changed)

	x_symmetry_point = size.x - 1
	y_symmetry_point = size.y - 1
	xy_symmetry_point = size * 0.5
	x_minus_y_symmetry_point = xy_symmetry_point
	x_symmetry_axis.type = Guide.Types.HORIZONTAL
	x_symmetry_axis.project = self
	x_symmetry_axis.add_point(Vector2(-19999, y_symmetry_point / 2 + 0.5))
	x_symmetry_axis.add_point(Vector2(19999, y_symmetry_point / 2 + 0.5))
	Global.canvas.add_child(x_symmetry_axis)

	y_symmetry_axis.type = Guide.Types.VERTICAL
	y_symmetry_axis.project = self
	y_symmetry_axis.add_point(Vector2(x_symmetry_point / 2 + 0.5, -19999))
	y_symmetry_axis.add_point(Vector2(x_symmetry_point / 2 + 0.5, 19999))
	Global.canvas.add_child(y_symmetry_axis)

	diagonal_xy_symmetry_axis.type = Guide.Types.XY
	diagonal_xy_symmetry_axis.project = self
	diagonal_xy_symmetry_axis.add_point(Vector2(19999, -19999))
	diagonal_xy_symmetry_axis.add_point(Vector2(-19999, 19999) + xy_symmetry_point * 2.0)
	Global.canvas.add_child(diagonal_xy_symmetry_axis)

	diagonal_x_minus_y_symmetry_axis.type = Guide.Types.X_MINUS_Y
	diagonal_x_minus_y_symmetry_axis.project = self
	diagonal_x_minus_y_symmetry_axis.add_point(Vector2(-19999, -19999))
	diagonal_x_minus_y_symmetry_axis.add_point(
		Vector2(19999, 19999) + x_minus_y_symmetry_point * 2.0
	)
	Global.canvas.add_child(diagonal_x_minus_y_symmetry_axis)
	empty_image_texture = ImageTexture.create_from_image(new_empty_image())
	if OS.get_name() == "Web":
		export_profile.directory_path = "user://"
	else:
		export_profile.directory_path = Global.config_cache.get_value(
			"data", "current_dir", OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
		)
	initialize_attribution_data()
	Global.project_created.emit(self)


func remove() -> void:
	undo_redo.free()
	for ri in reference_images:
		ri.queue_free()
	for guide in guides:
		guide.queue_free()
	for frame in frames:
		for l in layers.size():
			var cel := frame.cels[l]
			cel.on_remove()
	# Prevents memory leak (due to the layers' project reference stopping ref counting from freeing)
	layers.clear()
	Global.projects.erase(self)
	file.assets.erase(self)
	removed.emit()


func commit_undo() -> void:
	if not can_undo:
		return
	if Global.canvas.selection.transformation_handles.is_transforming():
		Global.transform_content_canceled.emit(self)
	else:
		Palettes.registration.undo(undo_redo)


func commit_redo() -> void:
	if not can_undo:
		return
	Global.control.redone = true
	Palettes.registration.redo(undo_redo)
	Global.control.redone = false


func _on_undo_redo_version_changed() -> void:
	content_version += 1
	if undo_redo.is_committing_action():
		Palettes.registration.on_action_committed(self)
	else:
		checks_all_registered_colors = true
	if is_instance_valid(file):
		file.sprites.was_edited_last = false


func new_empty_frame() -> Frame:
	var frame := Frame.new()
	var bottom_layer := true
	for l in layers:  # Create as many cels as there are layers
		var cel := l.new_empty_cel()
		if cel is PixelCel and bottom_layer and fill_color.a > 0:
			cel.image.fill(fill_color)
			cel.update_texture()
		frame.cels.append(cel)
		bottom_layer = false
	return frame


## Returns a new [Image] of size [member size] and format [method get_image_format].
func new_empty_image() -> Image:
	return Image.create(size.x, size.y, false, get_image_format())


## Returns the currently selected [BaseCel].
func get_current_cel() -> BaseCel:
	return frames[current_frame].cels[current_layer]


func get_image_format() -> Image.Format:
	if is_indexed():
		return Image.FORMAT_RGBA8
	return color_mode as Image.Format


func is_indexed() -> bool:
	return color_mode == INDEXED_MODE


func selection_map_changed() -> void:
	has_selection = !selection_map.is_invisible()
	if has_selection:
		prev_selection_map.copy_from(selection_map)
	var transformation_handles := Global.canvas.selection.transformation_handles
	if has_selection:
		var used_map := SelectionMap.new()
		used_map.copy_from(selection_map.get_region(selection_map.get_used_rect()))
		transformation_handles.set_selection(used_map, selection_map.get_selection_rect(self))
	else:
		transformation_handles.set_selection(null, Rect2i())
	selection_changed.emit()


func change_project() -> void:
	animation_tags = animation_tags
	# Change the project brushes
	Brushes.clear_project_brush()
	for brush in brushes:
		Brushes.add_project_brush(brush)
	Global.transparent_checker.update_rect()
	Global.get_window().title = "%s - Pixelodge %s" % [name, Global.current_version]
	if has_changed:
		Global.get_window().title = Global.get_window().title + "(*)"
	selection_map_changed()


func serialize() -> Dictionary:
	var layer_data := []
	for layer in layers:
		layer_data.append(layer.serialize())
		layer_data[-1]["metadata"] = _serialize_metadata(layer)
	var palette_data := []
	for palette_name in palettes:
		var data: String = palettes[palette_name].serialize()
		palette_data.append({palette_name: data})
	var tag_data := []
	for tag in animation_tags:
		tag_data.append(tag.serialize())
	var guide_data := []
	for guide in guides:
		if guide is SymmetryGuide:
			continue
		if !is_instance_valid(guide):
			continue
		var coords := guide.points[0].x
		if guide.type == Guide.Types.HORIZONTAL:
			coords = guide.points[0].y
		guide_data.append({"type": guide.type, "pos": coords})

	var frame_data := []
	for frame in frames:
		var cel_data := []
		for cel in frame.cels:
			cel_data.append(cel.serialize())
			cel_data[-1]["metadata"] = _serialize_metadata(cel)

		var current_frame_data := {
			"cels": cel_data, "duration": frame.duration, "metadata": _serialize_metadata(frame)
		}
		if not frame.user_data.is_empty():
			current_frame_data["user_data"] = frame.user_data
		if not frame.is_included:
			current_frame_data["is_included"] = false
		if per_frame_palette:
			current_frame_data["palette"] = palettes.values().find(frame.palette)
		frame_data.append(current_frame_data)
	var motion_data := []
	for motion in get_motions():
		var motion_range := get_motion_range(motion)
		motion_data.append(motion.serialize())
		motion_data[-1]["frame_count"] = motion_range.y - motion_range.x + 1
	var brush_data := []
	for brush in brushes:
		brush_data.append({"size_x": brush.get_size().x, "size_y": brush.get_size().y})

	var reference_image_data := []
	for reference_image in reference_images:
		if reference_image.texture:
			reference_image_data.append(reference_image.serialize())
	var tileset_data := []
	for tileset in tilesets:
		tileset_data.append(tileset.serialize())

	var metadata := _serialize_metadata(self)
	var project_data := {
		"pixelorama_version": ProjectSettings.get_setting("application/config/Pixelorama_Version"),
		"pixelodge_version": Global.current_version,
		"pxo_version": ProjectSettings.get_setting("application/config/Pxo_Version"),
		"size_x": size.x,
		"size_y": size.y,
		"color_mode": color_mode,
		"tile_mode_x_basis_x": tiles.x_basis.x,
		"tile_mode_x_basis_y": tiles.x_basis.y,
		"tile_mode_y_basis_x": tiles.y_basis.x,
		"tile_mode_y_basis_y": tiles.y_basis.y,
		"layers": layer_data,
		"next_keyframe_id": next_keyframe_id,
		"tags": tag_data,
		"guides": guide_data,
		"symmetry_points":
		[
			# Sort in same order as SymmetryGuide.Types
			x_symmetry_point,
			y_symmetry_point,
			var_to_str(xy_symmetry_point),
			var_to_str(x_minus_y_symmetry_point)
		],
		"frames": frame_data,
		"motions": motion_data,
		"current_frame": current_frame,
		"current_layer": current_layer,
		"brushes": brush_data,
		"palettes": palette_data,
		"per_frame_palette": per_frame_palette,
		"project_current_palette_name": project_current_palette_name,
		"reference_images": reference_image_data,
		"tilesets": tileset_data,
		"vanishing_points": vanishing_points,
		"fps": fps,
		"include_blended_images": include_blended_images,
		"license": license,
		"user_data": user_data,
		"author_display_name": author_display_name,
		"author_real_name": author_real_name,
		"author_contact": author_contact,
		"author_company": author_company,
		"metadata": metadata,
		"export_profile": export_profile.serialize()
	}

	serialized.emit(project_data)
	return project_data


func deserialize(dict: Dictionary, zip_reader: ZIPReader = null, file: FileAccess = null) -> void:
	about_to_deserialize.emit(dict)
	var pxo_version = dict.get("pxo_version", 1)
	if dict.has("size_x") and dict.has("size_y"):
		size = Vector2i(dict.size_x, dict.size_y)
		selection_map.crop(size.x, size.y)
	color_mode = dict.get("color_mode", color_mode)
	if pxo_version <= 5:
		# Compatibility for older projects with indexed mode
		if color_mode == 40 or color_mode == 48:
			color_mode = -1
	if dict.has("tile_mode_x_basis_x") and dict.has("tile_mode_x_basis_y"):
		tiles.x_basis.x = dict.tile_mode_x_basis_x
		tiles.x_basis.y = dict.tile_mode_x_basis_y
	if dict.has("tile_mode_y_basis_x") and dict.has("tile_mode_y_basis_y"):
		tiles.y_basis.x = dict.tile_mode_y_basis_x
		tiles.y_basis.y = dict.tile_mode_y_basis_y
	if dict.has("tilesets"):
		for saved_tileset in dict["tilesets"]:
			var tile_size = str_to_var("Vector2i" + saved_tileset.get("tile_size"))
			var tile_shape = dict.get("tile_shape", TileSet.TILE_SHAPE_SQUARE)
			var tileset := TileSetCustom.new(tile_size, "", tile_shape, false)
			tileset.deserialize(saved_tileset)
			tilesets.append(tileset)
	if not dict.get("palettes", []).is_empty():
		palettes.clear()  # An empty project already has a default palette.
		for palette_entry: Dictionary in dict["palettes"]:
			if palette_entry.keys().size() == 1:  # Failsafe
				var palette_name: String = palette_entry.keys()[0]
				var palette := Palette.new(palette_name)
				palette.is_project_palette = true
				palette.deserialize(palette_entry[palette_name])
				palettes[palette_name] = palette
		project_current_palette_name = dict.get("project_current_palette_name", "")
	if dict.has("frames") and dict.has("layers"):
		var layers_3d_count := 0
		var audio_layers := 0
		for saved_layer in dict.layers:
			match int(saved_layer.get("type", Global.LayerTypes.PIXEL)):
				Global.LayerTypes.PIXEL:
					layers.append(PixelLayer.new(self))
				Global.LayerTypes.GROUP:
					layers.append(GroupLayer.new(self))
				Global.LayerTypes.THREE_D:
					var layer := Layer3D.new(self, "", true)
					layers.append(layer)
					var scene_path_zip := folder_in_file + "scene/%s" % layers_3d_count
					if not zip_reader.file_exists(scene_path_zip):
						layer.generate_nodes(size)
						layers_3d_count += 1
						Global.popup_error(WARNING_LOADING_3D_LAYERS_MSG)
						continue
					var scene_data := zip_reader.read_file(scene_path_zip)
					var scene_data_text := scene_data.get_string_from_utf8()
					if 'resource type="Script"' in scene_data_text:
						# If a script is detected inside the scene, it's possible someone
						# may have injected malicious code. To prevent the users,
						# refuse to load scenes with scripts on them.
						print("Script detected, there may be malicious code in the scene.")
						layer.generate_nodes(size)
						layers_3d_count += 1
						continue
					DirAccess.make_dir_absolute(Export.temp_path)
					var scene_path_file := (
						Export.temp_path.path_join(str(layers_3d_count)) + ".tscn"
					)
					var scene_file := FileAccess.open(scene_path_file, FileAccess.WRITE)
					scene_file.store_buffer(scene_data)
					scene_file.close()
					var scene := load(scene_path_file) as PackedScene
					layer.load_scene(scene)
					DirAccess.remove_absolute(scene_path_file)
					DirAccess.remove_absolute(Export.temp_path)
					layers_3d_count += 1
				Global.LayerTypes.TILEMAP:
					layers.append(LayerTileMap.new(self, null))
				Global.LayerTypes.AUDIO:
					var layer := AudioLayer.new(self)
					var audio_path := folder_in_file + "audio/%s" % audio_layers
					if zip_reader.file_exists(audio_path):
						var audio_data := zip_reader.read_file(audio_path)
						var stream: AudioStream
						if saved_layer.get("audio_type", "") == "AudioStreamMP3":
							stream = AudioStreamMP3.new()
							stream.data = audio_data
						elif saved_layer.get("audio_type", "") == "AudioStreamWAV":
							stream = AudioStreamWAV.load_from_buffer(audio_data)
						layer.audio = stream
					layers.append(layer)
					audio_layers += 1

		var frame_i := 0
		for frame in dict.frames:
			var cels: Array[BaseCel] = []
			var cel_i := 0
			for cel in frame.cels:
				var layer := layers[cel_i]
				var image_size := size
				if cel.has("image_size"):
					image_size = str_to_var(cel["image_size"])
				match layer.get_layer_type():
					Global.LayerTypes.PIXEL:
						var image := _load_image_from_pxo(
							frame_i, cel_i, image_size, zip_reader, file
						)
						var new_cel := PixelCel.new(image)
						if pxo_version < 8:
							new_cel.shrink_to_content()
						cels.append(new_cel)
					Global.LayerTypes.GROUP:
						cels.append(GroupCel.new())
					Global.LayerTypes.THREE_D:
						if is_instance_valid(file):  # For pxo files saved in 0.x
							# Don't do anything with it, just read it so that the file can move on
							file.get_buffer(size.x * size.y * 4)
						cels.append(layer.new_empty_cel())
					Global.LayerTypes.TILEMAP:
						var new_image_size := Vector2i.ONE
						var tile_shape: int = dict.layers[cel_i].tile_shape
						if tile_shape in [TileSet.TILE_SHAPE_ISOMETRIC, TileSet.TILE_SHAPE_HEXAGON]:
							new_image_size = size
						var image := ImageExtended.create_custom(
							new_image_size.x,
							new_image_size.y,
							false,
							get_image_format(),
							is_indexed()
						)
						var tileset_index = dict.layers[cel_i].tileset_index
						var tileset := tilesets[tileset_index]
						var new_cel := CelTileMap.new(tileset, image)
						cels.append(new_cel)
					Global.LayerTypes.AUDIO:
						cels.append(AudioCel.new())
				cel["pxo_version"] = pxo_version
				cels[cel_i].deserialize(cel)
				if cels[cel_i] is CelTileMap and pxo_version < 8:
					cels[cel_i].shrink_to_content.call_deferred()
				_deserialize_metadata(cels[cel_i], cel)
				cel_i += 1
			var duration := 1.0
			if frame.has("duration"):
				duration = frame.duration
			elif dict.has("frame_duration"):
				duration = dict.frame_duration[frame_i]

			var frame_class := Frame.new(cels, duration)
			frame_class.user_data = frame.get("user_data", "")
			frame_class.is_included = frame.get("is_included", true)
			var palette_index: int = frame.get("palette", -1)
			if palette_index >= 0 and palette_index < palettes.size():
				frame_class.palette = palettes.values()[palette_index]
			_deserialize_metadata(frame_class, frame)
			frames.append(frame_class)
			frame_i += 1

		# Parent references to other layers are created when deserializing
		# a layer, so loop again after creating them:
		for layer_i in dict.layers.size():
			var layer := layers[layer_i]
			layer.index = layer_i
			var layer_dict: Dictionary = dict.layers[layer_i]
			# Ensure that loaded pxo files from v1.0-v1.0.3 have the correct
			# blend mode, after the addition of the Erase mode in v1.0.4.
			if pxo_version < 4 and layer_dict.has("blend_mode"):
				var blend_mode: int = layer_dict.get("blend_mode")
				if blend_mode >= BaseLayer.BlendModes.ERASE:
					blend_mode += 1
				layer_dict["blend_mode"] = blend_mode
			layer.deserialize(layer_dict)
			_deserialize_metadata(layer, dict.layers[layer_i])
			if layer is LayerTileMap:
				for frame in frames:
					for cel_i in frame.cels.size():
						if cel_i == layer_i:
							# Call deferred to ensure the tileset has been loaded first
							layer.pass_variables_to_cel.call_deferred(frame.cels[cel_i])
	per_frame_palette = dict.get("per_frame_palette", false)
	apply_frame_palettes()
	if dict.has("motions"):
		var motion_frame_i := 0
		for saved_motion: Dictionary in dict.motions:
			var motion := Motion.new()
			motion.deserialize(saved_motion)
			for i in int(saved_motion.get("frame_count", 0)):
				if motion_frame_i < frames.size():
					frames[motion_frame_i].motion = motion
				motion_frame_i += 1
	if dict.has("tags"):
		for tag in dict.tags:
			var new_tag := AnimationTag.new(tag.name, Color(tag.color), tag.from, tag.to)
			new_tag.deserialize(tag)
			animation_tags.append(new_tag)
		animation_tags = animation_tags
	if dict.has("guides"):
		for g in dict.guides:
			var guide := Guide.new()
			guide.type = g.type
			if guide.type == Guide.Types.HORIZONTAL:
				guide.add_point(Vector2(-99999, g.pos))
				guide.add_point(Vector2(99999, g.pos))
			else:
				guide.add_point(Vector2(g.pos, -99999))
				guide.add_point(Vector2(g.pos, 99999))
			guide.has_focus = false
			guide.project = self
			Global.canvas.add_child(guide)
	if dict.has("reference_images"):
		for g in dict.reference_images:
			var ri := ReferenceImage.new()
			ri.project = self
			ri.deserialize(g)
			Global.canvas.reference_image_container.add_child(ri)
	if dict.has("vanishing_points"):
		vanishing_points = Array(dict.vanishing_points, TYPE_DICTIONARY, &"", null)
	if dict.has("symmetry_points"):
		for i in dict.symmetry_points.size():
			match i:
				SymmetryGuide.Types.HORIZONTAL:
					x_symmetry_point = dict.symmetry_points[i]
					continue
				SymmetryGuide.Types.VERTICAL:
					y_symmetry_point = dict.symmetry_points[i]
					continue
				SymmetryGuide.Types.XY:
					xy_symmetry_point = str_to_var(dict.symmetry_points[i])
					continue
				SymmetryGuide.Types.X_MINUS_Y:
					x_minus_y_symmetry_point = str_to_var(dict.symmetry_points[i])
					continue
		for point in x_symmetry_axis.points.size():
			var new_pos := x_symmetry_axis.points[point]
			new_pos.y = snappedf((y_symmetry_point + 1) / 2, 0.5)
			x_symmetry_axis.set_point_position(point, new_pos)
		for point in y_symmetry_axis.points.size():
			var new_pos := y_symmetry_axis.points[point]
			new_pos.x = snappedf((x_symmetry_point + 1) / 2, 0.5)
			y_symmetry_axis.set_point_position(point, new_pos)
		if diagonal_xy_symmetry_axis.points.size() == 2:
			var half_dist := (
				diagonal_xy_symmetry_axis.points[0].distance_to(diagonal_xy_symmetry_axis.points[1])
				/ 2
			)
			diagonal_xy_symmetry_axis.set_point_position(
				0, xy_symmetry_point + Tools.XY_LINE * half_dist
			)
			diagonal_xy_symmetry_axis.set_point_position(
				1, xy_symmetry_point - Tools.XY_LINE * half_dist
			)
		if diagonal_x_minus_y_symmetry_axis.points.size() == 2:
			var half_dist := (
				diagonal_x_minus_y_symmetry_axis.points[0].distance_to(
					diagonal_x_minus_y_symmetry_axis.points[1]
				)
				/ 2
			)
			diagonal_x_minus_y_symmetry_axis.set_point_position(
				0, x_minus_y_symmetry_point + Tools.X_MINUS_Y_LINE * half_dist
			)
			diagonal_x_minus_y_symmetry_axis.set_point_position(
				1, x_minus_y_symmetry_point - Tools.X_MINUS_Y_LINE * half_dist
			)
	next_keyframe_id = dict.get("next_keyframe_id", next_keyframe_id)
	var exp_settings = dict.get("export_profile", {})
	if typeof(exp_settings) == TYPE_DICTIONARY:
		if not exp_settings.is_empty():
			export_profile.directory_path = ""  # ExportFolders sets it, if the file has none.
		export_profile.deserialize(exp_settings)
	if not DirAccess.dir_exists_absolute(export_profile.directory_path):
		export_profile.directory_path = ""
	if export_profile.file_name.is_empty() or export_profile.file_name == "untitled":
		export_profile.file_name = name
	fps = dict.get("fps", fps)
	include_blended_images = dict.get("include_blended_images", include_blended_images)
	license = dict.get("license", license)
	author_display_name = dict.get("author_display_name", "")
	author_real_name = dict.get("author_real_name", "")
	author_contact = dict.get("author_contact", "")
	author_company = dict.get("author_company", "")
	user_data = dict.get("user_data", user_data)
	var loaded_current_frame = dict.get("current_frame", current_frame)
	var loaded_current_layer = dict.get("current_layer", current_layer)
	_deserialize_metadata(self, dict)
	order_layers()
	selected_cels.clear()
	change_cel.call_deferred(loaded_current_frame, loaded_current_layer)


func _serialize_metadata(object: Object) -> Dictionary:
	var metadata := {}
	for meta in object.get_meta_list():
		metadata[meta] = object.get_meta(meta)
	return metadata


func _deserialize_metadata(object: Object, dict: Dictionary) -> void:
	if not dict.has("metadata"):
		return
	var metadata: Dictionary = dict["metadata"]
	for meta in metadata.keys():
		object.set_meta(meta, metadata[meta])


## Called by [method deserialize], this method loads an image at
## a given [param frame_i] frame index and a [param cel_i] cel index from a pxo file,
## and returns it as an [ImageExtended].
## If the pxo file is saved with Pixelorama version 1.0 and on,
## the [param zip_reader] is used to load the image. Otherwise, [param file] is used.
func _load_image_from_pxo(
	frame_i: int, cel_i: int, image_size: Vector2i, zip_reader: ZIPReader, file: FileAccess
) -> ImageExtended:
	var image: Image
	var indices_data := PackedByteArray()
	if is_instance_valid(zip_reader):  # For pxo files saved in 1.0+
		var frame_path := folder_in_file + "image_data/frames/%s/" % (frame_i + 1)
		var path := frame_path + "layer_%s" % (cel_i + 1)
		var image_data := zip_reader.read_file(path)
		image = Image.create_from_data(
			image_size.x, image_size.y, false, get_image_format(), image_data
		)
		var indices_path := frame_path + "indices_layer_%s" % (cel_i + 1)
		if zip_reader.file_exists(indices_path):
			indices_data = zip_reader.read_file(indices_path)
	elif is_instance_valid(file):  # For pxo files saved in 0.x
		var buffer := file.get_buffer(size.x * size.y * 4)
		image = Image.create_from_data(size.x, size.y, false, get_image_format(), buffer)
	var pixelorama_image := ImageExtended.new()
	pixelorama_image.is_indexed = is_indexed()
	if not indices_data.is_empty() and is_indexed():
		pixelorama_image.indices_image = Image.create_from_data(
			image_size.x, image_size.y, false, Image.FORMAT_R8, indices_data
		)
	pixelorama_image.copy_from(image)
	pixelorama_image.select_palette("", true)
	return pixelorama_image


func _size_changed(value: Vector2i) -> void:
	if not is_instance_valid(tiles):
		size = value
		return
	if size.x != 0:
		@warning_ignore("integer_division")
		tiles.x_basis = tiles.x_basis * value.x / size.x
	else:
		tiles.x_basis = Vector2i(value.x, 0)
	if size.y != 0:
		@warning_ignore("integer_division")
		tiles.y_basis = tiles.y_basis * value.y / size.y
	else:
		tiles.y_basis = Vector2i(0, value.y)
	tiles.tile_size = value
	size = value
	Global.canvas.crop_rect.reset()
	empty_image_texture.set_image(new_empty_image())
	resized.emit()


## Returns the motions of the project, in the order of their frames. There is always at least one.
func get_motions() -> Array[Motion]:
	var motions: Array[Motion] = []
	for i in frames.size():
		if not is_instance_valid(frames[i].motion):
			frames[i].motion = Motion.new(tr("Motion %s") % 1) if i == 0 else frames[i - 1].motion
		if motions.is_empty() or motions[-1] != frames[i].motion:
			motions.append(frames[i].motion)
	return motions


func get_current_motion() -> Motion:
	if frames.is_empty():
		return null
	var frame := frames[clampi(current_frame, 0, frames.size() - 1)]
	if not is_instance_valid(frame.motion):
		get_motions()  # Assigns motions to all frames
	return frame.motion


## Returns the indices of the first and the last frame of [param motion].
func get_motion_range(motion := get_current_motion()) -> Vector2i:
	var first := 0
	while first < frames.size() - 1 and frames[first].motion != motion:
		first += 1
	var last := first
	while last < frames.size() - 1 and frames[last + 1].motion == motion:
		last += 1
	return Vector2i(first, last)


## Returns the first and last frames that get played, which are the ones of the current motion,
## or of the current tag, if only tags should be played.
func get_playback_range() -> Vector2i:
	var playback_range := get_motion_range()
	if Global.play_only_tags:
		for tag in animation_tags:
			if tag.has_frame(current_frame):
				playback_range.x = maxi(playback_range.x, tag.from - 1)
				playback_range.y = mini(playback_range.y, tag.to - 1)
	# The range starts and ends with frames that are included in the animation.
	while playback_range.x < playback_range.y and not frames[playback_range.x].is_included:
		playback_range.x += 1
	while playback_range.x < playback_range.y and not frames[playback_range.y].is_included:
		playback_range.y -= 1
	return playback_range


## Returns the closest frame after or before [param from], depending on [param direction],
## that is included in the animation.
func get_next_included_frame(from: int, direction: int) -> int:
	var playback_range := get_playback_range()
	var frame_index := from + direction
	while frame_index > playback_range.x and frame_index < playback_range.y:
		if frames[frame_index].is_included:
			break
		frame_index += direction
	return clampi(frame_index, playback_range.x, playback_range.y)


## Assigns a motion to a frame that is about to be inserted at [param index],
## so that the frames of each motion always stay together.
func _assign_motion(frame: Frame, index: int) -> void:
	if is_instance_valid(frame.motion) or frames.is_empty():
		return
	var current_motion := get_current_motion()
	var previous := frames[index - 1].motion if index > 0 else frames[0].motion
	var next := frames[index].motion if index < frames.size() else previous
	frame.motion = next if next == current_motion else previous


## Returns [code]true[/code] if every frame is currently shown with its own palette.
func uses_frame_palettes() -> bool:
	return per_frame_palette and is_indexed()


## Tells all cels which palette they should use.
## Has to be called when frames, cels or their palettes have changed.
func apply_frame_palettes() -> void:
	for i in frames.size():
		var frame := frames[i]
		if per_frame_palette and not is_instance_valid(frame.palette):
			frame.palette = frames[i - 1].palette if i > 0 else null
			if not is_instance_valid(frame.palette) and not palettes.is_empty():
				frame.palette = palettes.values()[0]
		for cel in frame.cels:
			# The images of tilemaps are made of tiles, which are shared by all frames.
			if cel is not PixelCel or cel is CelTileMap:
				continue
			var pixel_cel := cel as PixelCel
			var new_palette := frame.palette if per_frame_palette else null
			if pixel_cel.frame_palette != new_palette:
				pixel_cel.frame_palette = new_palette
				pixel_cel.update_texture()


## Selects the palette of the current frame, and keeps the selected swatches.
func select_frame_palette() -> void:
	if not uses_frame_palettes() or self != Global.current_project:
		return
	var palette := frames[current_frame].palette
	if not is_instance_valid(palette) or palette == Palettes.current_palette:
		return
	var selected_colors: Dictionary[int, int] = {
		MOUSE_BUTTON_LEFT: Palettes.left_selected_color,
		MOUSE_BUTTON_RIGHT: Palettes.right_selected_color
	}
	Palettes.select_palette(palette.name)
	for button in selected_colors:
		if palette.colors.has(selected_colors[button]):
			Palettes.current_palette_select_color(button, selected_colors[button])


## Returns [code]true[/code] if another image asset of the file shows its indices with
## [param palette].
func is_palette_used_by_other_assets(palette: Palette) -> bool:
	return file.assets.any(
		func(asset: Project):
			if asset == self or not asset.is_indexed():
				return false
			if not asset.per_frame_palette:
				return true
			return asset.frames.any(func(frame: Frame): return frame.palette == palette)
	)


## Returns [code]true[/code] if there are linked cels in both a frame with [param palette]
## and a frame with another palette.
func shares_images_with_other_palettes(palette: Palette) -> bool:
	if not uses_frame_palettes():
		return false
	var palette_of_image: Dictionary[ImageExtended, Palette] = {}
	for cel in get_all_pixel_cels():
		var other: Palette = palette_of_image.get(cel.image, cel.frame_palette)
		if other != cel.frame_palette and palette in [other, cel.frame_palette]:
			return true
		palette_of_image[cel.image] = cel.frame_palette
	return false


func change_cel(new_frame: int, new_layer := -1) -> void:
	if new_frame < 0:
		new_frame = current_frame
	if new_layer < 0:
		new_layer = current_layer
	Global.transform_content_confirmed.emit(self)

	if selected_cels.is_empty():
		selected_cels.append([new_frame, new_layer])

	if new_frame != current_frame:  # If the frame has changed
		current_frame = new_frame
		select_frame_palette()

	if new_layer != current_layer:  # If the layer has changed
		current_layer = new_layer

	order_layers()
	Global.transparent_checker.update_rect()
	Global.cel_switched.emit()


func is_empty() -> bool:
	return (
		file.assets.size() == 1
		and frames.size() == 1
		and layers.size() == 1
		and layers[0] is PixelLayer
		and frames[0].cels[0].image.is_invisible()
		and animation_tags.size() == 0
		and file.sprites.is_empty()
		and not Palettes.has_changed_palettes(self)
	)


func can_pixel_get_drawn(pixel: Vector2i, image := selection_map) -> bool:
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= size.x or pixel.y >= size.y:
		return false

	if tiles.mode != Tiles.MODE.NONE and !tiles.has_point(pixel):
		return false

	if has_selection:
		return image.is_pixel_selected(pixel)
	else:
		return true


## Loops through all of the cels until it finds a drawable (non-[GroupCel]) [BaseCel]
## in the specified [param frame] and returns it. If no drawable cel is found,
## meaning that all of the cels are [GroupCel]s, the method returns null.
## If no [param frame] is specified, the method will use the current frame.
func find_first_drawable_cel(frame := frames[current_frame]) -> BaseCel:
	var result: BaseCel
	var cel := frame.cels[0]
	var i := 0
	while (cel is GroupCel or cel is AudioCel) and i < layers.size():
		cel = frame.cels[i]
		i += 1
	if cel is not GroupCel and cel is not AudioCel:
		result = cel
	return result


func crop_image_to_project_size(image: Image, offset: Vector2i) -> Image:
	if not image:
		return null
	var canvas_image := Image.create_empty(size.x, size.y, image.has_mipmaps(), image.get_format())
	canvas_image.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), offset)
	return canvas_image


## Returns an [Array] of type [PixelCel] containing all of the pixel cels of the project.
func get_all_pixel_cels() -> Array[PixelCel]:
	var cels: Array[PixelCel]
	for frame in frames:
		for cel in frame.cels:
			if cel is PixelCel:
				cels.append(cel)
	return cels


## Returns the given [param indices] of layers, together with the ones of all of their children,
## in ascending order.
func get_indices_with_children(indices: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	for i in layers.size():
		var ancestors := layers[i].get_ancestors()
		if i in indices or ancestors.any(func(l: BaseLayer): return l.index in indices):
			result.append(i)
	return result


func get_all_3d_layers() -> Array[Layer3D]:
	var layers_3d: Array[Layer3D]
	for layer in layers:
		if layer is Layer3D:
			layers_3d.append(layer)
	return layers_3d


func get_all_audio_layers(only_valid_streams := true) -> Array[AudioLayer]:
	var audio_layers: Array[AudioLayer]
	for layer in layers:
		if layer is AudioLayer:
			if only_valid_streams:
				if is_instance_valid(layer.audio):
					audio_layers.append(layer)
			else:
				audio_layers.append(layer)
	return audio_layers


## Reads data from [param cels] and appends them to [param data],
## to be used for the undo/redo system.
## It adds data such as the images of [PixelCel]s,
## and calls [method CelTileMap.serialize_undo_data] for [CelTileMap]s.
func serialize_cel_undo_data(cels: Array[BaseCel], data: Dictionary) -> void:
	var cels_to_serialize := cels
	if not TileSetPanel.placing_tiles:
		cels_to_serialize = find_same_tileset_tilemap_cels(cels)
	for cel in cels_to_serialize:
		if not cel is PixelCel:
			continue
		var image := (cel as PixelCel).get_image()
		image.add_data_to_dictionary(data)
		if cel is CelTileMap:
			data[cel] = (cel as CelTileMap).serialize_undo_data()
		else:
			data[cel] = {}
		data[cel]["offset"] = cel.offset


## Loads data from [param redo_data] and param [undo_data],
## to be used for the undo/redo system.
## It calls [method Global.undo_redo_compress_images], and
## [method CelTileMap.deserialize_undo_data] for [CelTileMap]s.
func deserialize_cel_undo_data(redo_data: Dictionary, undo_data: Dictionary) -> void:
	Global.undo_redo_compress_images(redo_data, undo_data, self)
	for cel in redo_data:
		if cel is PixelCel:
			(cel as PixelCel).deserialize_undo_data(redo_data[cel], undo_redo, false)
	for cel in undo_data:
		if cel is PixelCel:
			(cel as PixelCel).deserialize_undo_data(undo_data[cel], undo_redo, true)


## Returns all [BaseCel]s in [param cels], and for every [CelTileMap],
## this methods finds all other [CelTileMap]s that share the same [TileSetCustom],
## and appends them in the array that is being returned by this method.
func find_same_tileset_tilemap_cels(cels: Array[BaseCel]) -> Array[BaseCel]:
	var tilemap_cels: Array[BaseCel]
	var current_tilesets: Array[TileSetCustom]
	for cel in cels:
		tilemap_cels.append(cel)
		if cel is not CelTileMap:
			continue
		current_tilesets.append((cel as CelTileMap).tileset)
	for cel in get_all_pixel_cels():
		if cel is not CelTileMap:
			continue
		if (cel as CelTileMap).tileset in current_tilesets:
			if cel not in cels:
				tilemap_cels.append(cel)
	return tilemap_cels


func has_selected_folder() -> bool:
	return selected_cels.any(func(cel_index): return layers[cel_index[1]] is GroupLayer)


## Returns the selected cels that can be moved. If a folder is selected, these are the cels of
## all of the layers inside of it, even the hidden ones, except for the ones that are locked.
## Linked cels share their content. If [param one_per_link] is [code]true[/code],
## only the first one of them is returned.
func get_movable_cels(one_per_link := false) -> Array[BaseCel]:
	var cels: Array[BaseCel] = []
	var link_sets := []
	for cel_index in selected_cels:
		var layer := layers[cel_index[1]]
		if not layer.can_layer_be_moved():
			continue
		var moved_layers: Array[BaseLayer] = [layer]
		if layer is GroupLayer:
			moved_layers = layer.get_children(true)
		for moved_layer in moved_layers:
			var cel := frames[cel_index[0]].cels[moved_layer.index]
			if cel is not PixelCel or moved_layer.is_locked_in_hierarchy() or cel in cels:
				continue
			if one_per_link and cel.link_set != null:
				if link_sets.any(func(link_set): return is_same(link_set, cel.link_set)):
					continue
				link_sets.append(cel.link_set)
			cels.append(cel)
	return cels


## Re-order layers to take each cel's z-index into account. If all z-indexes are 0,
## then the order of drawing is the same as the order of the layers itself.
func order_layers(frame_index := current_frame) -> void:
	ordered_layers = []
	for i in layers.size():
		ordered_layers.append(i)
	ordered_layers.sort_custom(_z_index_sort.bind(frame_index))


## Returns the layers in the order in which they are blended.
func get_ordered_layers() -> Array[BaseLayer]:
	var result: Array[BaseLayer] = []
	for layer_index in ordered_layers:
		result.append(layers[layer_index])
	return result


## Used as a [Callable] for [method Array.sort_custom] to sort layers
## while taking each cel's z-index into account.
func _z_index_sort(a: int, b: int, frame_index: int) -> bool:
	var z_index_a := frames[frame_index].cels[a].z_index
	var z_index_b := frames[frame_index].cels[b].z_index
	var layer_index_a := layers[a].index + z_index_a
	var layer_index_b := layers[b].index + z_index_b
	if layer_index_a < layer_index_b:
		return true
	if layer_index_a == layer_index_b and z_index_a < z_index_b:
		return true
	return false


# Timeline modifications
# Modifying layers or frames Arrays on the current project should generally only be done
# through these methods.
# These allow you to add/remove/move/swap frames/layers/cels. It updates the Animation Timeline
# UI, and updates indices. These are designed to be reversible, meaning that to undo an add, you
# use remove, and vice versa. To undo a move or swap, use move or swap with the parameters swapped.


# indices should be in ascending order
func add_frames(new_frames: Array, indices: PackedInt32Array) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	for i in new_frames.size():
		# For each linked cel in the frame, update its layer's cel_link_sets
		for l in layers.size():
			var cel: BaseCel = new_frames[i].cels[l]
			if cel.link_set != null:
				if not layers[l].cel_link_sets.has(cel.link_set):
					layers[l].cel_link_sets.append(cel.link_set)
				cel.link_set["cels"].append(cel)
		# Add frame
		_assign_motion(new_frames[i], indices[i])
		if per_frame_palette and not is_instance_valid(new_frames[i].palette):
			new_frames[i].palette = frames[current_frame].palette
		frames.insert(indices[i], new_frames[i])
		Global.animation_timeline.project_frame_added(indices[i])
	frames_updated.emit()


func remove_frames(indices: PackedInt32Array) -> void:  # indices should be in ascending order
	Global.transform_content_confirmed.emit(self)
	indices.sort()
	selected_cels.clear()
	for i in indices.size():
		# With each removed index, future indices need to be lowered, so subtract by i
		# For each linked cel in the frame, update its layer's cel_link_sets
		for l in layers.size():
			var cel := frames[indices[i] - i].cels[l]
			cel.on_remove()
			if cel.link_set != null:
				cel.link_set["cels"].erase(cel)
				if cel.link_set["cels"].is_empty():
					layers[l].cel_link_sets.erase(cel.link_set)
		# Remove frame
		frames.remove_at(indices[i] - i)
		Global.animation_timeline.project_frame_removed(indices[i] - i)
	frames_updated.emit()


# from_indices and to_indicies should be in ascending order
func move_frames(from_indices: PackedInt32Array, to_indices: PackedInt32Array) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	var removed_frames := []
	for i in from_indices.size():
		# With each removed index, future indices need to be lowered, so subtract by i
		removed_frames.append(frames.pop_at(from_indices[i] - i))
		Global.animation_timeline.project_frame_removed(from_indices[i] - i)
	for i in to_indices.size():
		frames.insert(to_indices[i], removed_frames[i])
		Global.animation_timeline.project_frame_added(to_indices[i])
	frames_updated.emit()


func swap_frame(a_index: int, b_index: int) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	var temp := frames[a_index]
	frames[a_index] = frames[b_index]
	frames[b_index] = temp
	Global.animation_timeline.project_frame_removed(a_index)
	Global.animation_timeline.project_frame_added(a_index)
	Global.animation_timeline.project_frame_removed(b_index)
	Global.animation_timeline.project_frame_added(b_index)
	Global.animation_timeline.set_timeline_first_and_last_frames()


func reverse_frames(frame_indices: PackedInt32Array) -> void:
	Global.transform_content_confirmed.emit(self)
	@warning_ignore("integer_division")
	for i in frame_indices.size() / 2:
		var index := frame_indices[i]
		var reverse_index := frame_indices[-i - 1]
		var temp := frames[index]
		frames[index] = frames[reverse_index]
		frames[reverse_index] = temp
		Global.animation_timeline.project_frame_removed(index)
		Global.animation_timeline.project_frame_added(index)
		Global.animation_timeline.project_frame_removed(reverse_index)
		Global.animation_timeline.project_frame_added(reverse_index)
	Global.animation_timeline.set_timeline_first_and_last_frames()
	change_cel(-1)


## [param cels] is 2d Array of [BaseCel]s
func add_layers(new_layers: Array, indices: PackedInt32Array, cels: Array) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	for i in indices.size():
		layers.insert(indices[i], new_layers[i])
		for f in frames.size():
			frames[f].cels.insert(indices[i], cels[i][f])
		new_layers[i].project = self
		Global.animation_timeline.project_layer_added(indices[i])
	layers_updated.emit()


func remove_layers(indices: PackedInt32Array) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	for i in indices.size():
		# With each removed index, future indices need to be lowered, so subtract by i
		var layer_index := indices[i] - i
		layers.remove_at(layer_index)
		for frame in frames:
			frame.cels[layer_index].on_remove()
			frame.cels.remove_at(layer_index)
		Global.animation_timeline.project_layer_removed(layer_index)
	layers_updated.emit()


# from_indices and to_indicies should be in ascending order
func move_layers(
	from_indices: PackedInt32Array, to_indices: PackedInt32Array, to_parents: Array
) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	var removed_layers := []
	var removed_cels := []  # 2D array of cels (an array for each layer removed)

	for i in from_indices.size():
		# With each removed index, future indices need to be lowered, so subtract by i
		removed_layers.append(layers.pop_at(from_indices[i] - i))
		removed_layers[i].parent = to_parents[i]  # parents must be set before UI created in next loop
		removed_cels.append([])
		for frame in frames:
			removed_cels[i].append(frame.cels.pop_at(from_indices[i] - i))
		if Global.current_project == self:
			Global.animation_timeline.project_layer_removed(from_indices[i] - i)
	for i in to_indices.size():
		layers.insert(to_indices[i], removed_layers[i])
		for f in frames.size():
			frames[f].cels.insert(to_indices[i], removed_cels[i][f])
		if Global.current_project == self:
			Global.animation_timeline.project_layer_added(to_indices[i])
	if Global.current_project == self:
		layers_updated.emit()


# "a" and "b" should both contain "from", "to", and "to_parents" arrays.
# (Using dictionaries because there seems to be a limit of 5 arguments for do/undo method calls)
func swap_layers(a: Dictionary, b: Dictionary) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	var a_layers := []
	var b_layers := []
	var a_cels := []  # 2D array of cels (an array for each layer removed)
	var b_cels := []  # 2D array of cels (an array for each layer removed)
	for i in a.from.size():
		a_layers.append(layers.pop_at(a.from[i] - i))
		Global.animation_timeline.project_layer_removed(a.from[i] - i)
		a_layers[i].parent = a.to_parents[i]  # All parents must be set early, before creating buttons
		a_cels.append([])
		for frame in frames:
			a_cels[i].append(frame.cels.pop_at(a.from[i] - i))
	for i in b.from.size():
		var index = (b.from[i] - i) if a.from[0] > b.from[0] else (b.from[i] - i - a.from.size())
		b_layers.append(layers.pop_at(index))
		Global.animation_timeline.project_layer_removed(index)
		b_layers[i].parent = b.to_parents[i]  # All parents must be set early, before creating buttons
		b_cels.append([])
		for frame in frames:
			b_cels[i].append(frame.cels.pop_at(index))

	for i in a_layers.size():
		var index = a.to[i] if a.to[0] < b.to[0] else (a.to[i] - b.to.size())
		layers.insert(index, a_layers[i])
		for f in frames.size():
			frames[f].cels.insert(index, a_cels[i][f])
		Global.animation_timeline.project_layer_added(index)
	for i in b_layers.size():
		layers.insert(b.to[i], b_layers[i])
		for f in frames.size():
			frames[f].cels.insert(b.to[i], b_cels[i][f])
		Global.animation_timeline.project_layer_added(b.to[i])
	layers_updated.emit()


## Moves multiple cels between different frames, but on the same layer.
## TODO: Perhaps figure out a way to optimize this. Right now it copies all of the cels of
## a layer into a temporary array, sorts it and then copies it into each frame's `cels` array
## on that layer. This was done in order to replicate the code from [method move_frames].
## TODO: Make a method like this, but for moving cels between different layers, on the same frame.
func move_cels_same_layer(
	from_indices: PackedInt32Array, to_indices: PackedInt32Array, layer: int
) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	var cels: Array[BaseCel] = []
	for frame in frames:
		cels.append(frame.cels[layer])
	var removed_cels: Array[BaseCel] = []
	for i in from_indices.size():
		# With each removed index, future indices need to be lowered, so subtract by i
		removed_cels.append(cels.pop_at(from_indices[i] - i))
	for i in to_indices.size():
		cels.insert(to_indices[i], removed_cels[i])
	for i in frames.size():
		var new_cel := cels[i]
		frames[i].cels[layer] = new_cel

	for i in from_indices.size():
		# With each removed index, future indices need to be lowered, so subtract by i
		Global.animation_timeline.project_cel_removed(from_indices[i] - i, layer)
	for i in to_indices.size():
		Global.animation_timeline.project_cel_added(to_indices[i], layer)

	# Update the cel buttons for this layer:
	Global.animation_timeline.update_cel_button_ui(layer)


func swap_cel(a_frame: int, a_layer: int, b_frame: int, b_layer: int) -> void:
	Global.transform_content_confirmed.emit(self)
	selected_cels.clear()
	var temp := frames[a_frame].cels[a_layer]
	frames[a_frame].cels[a_layer] = frames[b_frame].cels[b_layer]
	frames[b_frame].cels[b_layer] = temp
	Global.animation_timeline.project_cel_removed(a_frame, a_layer)
	Global.animation_timeline.project_cel_added(a_frame, a_layer)
	Global.animation_timeline.project_cel_removed(b_frame, b_layer)
	Global.animation_timeline.project_cel_added(b_frame, b_layer)


## Change the current reference image
func set_reference_image_index(new_index: int) -> void:
	reference_index = clamp(-1, new_index, reference_images.size() - 1)
	Global.canvas.reference_image_container.update_index(reference_index)


## Returns the reference image based on reference_index
func get_current_reference_image() -> ReferenceImage:
	return get_reference_image(reference_index)


## Returns the reference image based on the index or null if index < 0
func get_reference_image(index: int) -> ReferenceImage:
	if index < 0 or index > reference_images.size() - 1:
		return null
	return reference_images[index]


## Reorders the position of the reference image in the tree / reference_images array
func reorder_reference_image(from: int, to: int) -> void:
	var ri: ReferenceImage = reference_images.pop_at(from)
	reference_images.insert(to, ri)
	Global.canvas.reference_image_container.move_child(ri, to)


## Adds a new [param tileset] to [member tilesets].
func add_tileset(tileset: TileSetCustom) -> void:
	tilesets.append(tileset)


## Loops through all cels in [param cel_dictionary], and for [CelTileMap]s,
## it calls [method CelTileMap.update_tilemap]. Returns an array of used tilesets that can be used
## as reference to update layers during undo/redo.
func update_tilemaps(
	cel_dictionary: Dictionary, tile_editing_mode := TileSetPanel.tile_editing_mode
) -> Array[TileSetCustom]:
	var used_tilesets: Array[TileSetCustom]
	for cel in cel_dictionary:
		if cel is CelTileMap:
			(cel as CelTileMap).update_tilemap(tile_editing_mode)
			if cel.tileset and not cel.tileset in used_tilesets:
				used_tilesets.append(cel.tileset)
	return used_tilesets


func initialize_attribution_data() -> void:
	author_display_name = Global.author_display_name
	author_real_name = Global.author_real_name
	author_contact = Global.author_contact
	author_company = Global.author_company
	license = Global.default_licence


func clear_attribution_data() -> void:
	author_display_name = ""
	author_real_name = ""
	author_contact = ""
	author_company = ""
	license = ""
