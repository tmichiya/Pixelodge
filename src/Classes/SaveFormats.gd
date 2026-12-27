class_name SaveFormats
extends RefCounted
## The types of files that a [ProjectFile] can be saved as. Only pxo files keep everything.

const PXO := "pxo"
const EDG3 := "edg3"
const ASEPRITE := "aseprite"
const FORMATS: PackedStringArray = [PXO, EDG3, ASEPRITE]
const NAMES: Dictionary[String, String] = {
	PXO: "Pixelorama Project", EDG3: "EDGE3 Project", ASEPRITE: "Aseprite Project"
}


## Returns the format of the file at [param path], or an empty string if it is not one of them.
static func get_format(path: String) -> String:
	var extension := path.get_extension().to_lower()
	if extension == "ase":
		return ASEPRITE
	return extension if extension in FORMATS else ""


static func get_project_name(path: String) -> String:
	var file_name := path.uri_decode().get_file()
	return file_name.get_basename() if not get_format(file_name).is_empty() else file_name


## The format that has been chosen the last time.
static func get_last_format() -> String:
	var format: String = Global.config_cache.get_value("data", "save_format", PXO)
	return format if format in FORMATS else PXO


static func set_last_format(format: String) -> void:
	Global.config_cache.set_value("data", "save_format", format)
	Global.config_cache.save(Global.CONFIG_PATH)


## Returns [param path] with the extension of a format. The file dialogs add the extension of the
## selected type even if there already is one of another type, which is the one that is kept.
static func fix_path(path: String, default_format: String) -> String:
	if get_format(path).is_empty():
		return path + "." + default_format
	var typed_path := path.get_basename()
	return path if get_format(typed_path).is_empty() else typed_path


## Returns the contents of the file as a format that is not pxo.
static func get_file_bytes(file: ProjectFile, format: String) -> PackedByteArray:
	if format == EDG3:
		return Edge3Writer.new().write(file)
	return AsepriteExporter.get_file_bytes(file.get_active_asset())


## Returns the translated names of everything in [param file] that [param format] cannot store.
static func find_losses(file: ProjectFile, format: String) -> PackedStringArray:
	var losses := PackedStringArray()
	if format == PXO:
		return losses
	if format == ASEPRITE:
		_find_aseprite_file_losses(file, losses)
	else:
		_find_edg3_file_losses(file, losses)
	# Aseprite files only have one image.
	var assets := file.assets
	if format == ASEPRITE:
		assets = [file.get_active_asset()]
	for asset: Project in assets:
		_find_project_losses(asset, format, losses)
		for layer in asset.layers:
			_find_layer_losses(layer, format, losses)
		for frame in asset.frames:
			_find_frame_losses(asset, frame, format, losses)
	return losses


static func _add(losses: PackedStringArray, condition: bool, text: String) -> void:
	text = Global.tr(text)
	if condition and not text in losses:
		losses.append(text)


static func _find_aseprite_file_losses(file: ProjectFile, losses: PackedStringArray) -> void:
	var asset := file.get_active_asset()
	_add(losses, file.assets.size() > 1, "Image assets other than the current one")
	_add(losses, not file.sprites.is_empty(), "Sprite clips")
	_add(losses, asset.palettes.size() > 1, "Palettes other than the current one")
	var motions := asset.get_motions()
	_add(
		losses,
		(
			motions.size() > 1
			or motions[0].duration_scale != 1.0
			or motions[0].play_order != Motion.PlayOrder.FORWARD
		),
		"Motions"
	)


static func _find_edg3_file_losses(file: ProjectFile, losses: PackedStringArray) -> void:
	var is_indexed := func(asset: Project) -> bool: return asset.is_indexed()
	_add(
		losses,
		file.assets.any(is_indexed) and not file.assets.all(is_indexed),
		"Indexed mode, because not all image assets use it"
	)
	var transparent_index := -2
	for palette: Palette in file.assets[0].palettes.values():
		if transparent_index == -2:
			transparent_index = palette.transparent_index
		_add(
			losses,
			palette.transparent_index != transparent_index,
			"Different transparent colors of the palettes"
		)


static func _find_project_losses(
	project: Project, format: String, losses: PackedStringArray
) -> void:
	_add(losses, not project.reference_images.is_empty(), "Reference images")
	_add(losses, not project.brushes.is_empty(), "Project brushes")
	_add(losses, not project.vanishing_points.is_empty(), "Perspective guides")
	_add(losses, project.tiles.has_mask, "Tile mode mask")
	var is_user_guide := func(guide: Guide) -> bool:
		return is_instance_valid(guide) and guide is not SymmetryGuide
	_add(losses, project.guides.any(is_user_guide), "Guides")
	var is_after_last := func(index: int) -> bool: return index >= 256
	for palette: Palette in project.palettes.values():
		var has_too_many := palette.colors.keys().any(is_after_last)
		_add(losses, has_too_many, "Palette colors after the first 256")
	var objects_with_text: Array = project.get_motions()
	if format == EDG3:
		objects_with_text.append(project)
		objects_with_text.append_array(project.animation_tags)
	for object: Object in objects_with_text:
		_add(losses, not str(object.get("user_data")).is_empty(), "User data")


static func _find_layer_losses(layer: BaseLayer, format: String, losses: PackedStringArray) -> void:
	_add(losses, layer is Layer3D, "3D layers")
	_add(losses, layer is AudioLayer, "Audio layers")
	_add(losses, not layer.effects.is_empty(), "Layer effects")
	_add(losses, _is_animated(layer), "Animated properties of layers")
	if format == EDG3:
		_add(losses, layer is LayerTileMap, "Tilemap layers")
		_add(losses, not layer.user_data.is_empty(), "User data")
		_add(
			losses,
			layer.blend_mode not in Edge3Parser.BLEND_MODES + [BaseLayer.BlendModes.PASS_THROUGH],
			"Some blend modes"
		)
		return
	_add(losses, layer.mask_mode != BaseLayer.MaskModes.NONE or layer.clipping_mask, "Masks")
	if layer is GroupLayer:
		_add(
			losses,
			layer.opacity < 1.0 or layer.blend_mode != BaseLayer.BlendModes.PASS_THROUGH,
			"Opacity and blend modes of groups"
		)
	else:
		var saved_mode := AsepriteParser.match_blend_modes(
			AsepriteExporter.get_aseprite_blend_mode(layer.blend_mode)
		)
		_add(losses, saved_mode != layer.blend_mode, "Some blend modes")
	if layer is LayerTileMap:
		_add(losses, layer.place_only_mode, "Tilemap layers where tiles overlap")
		_add(
			losses,
			layer.tileset.tile_shape != TileSet.TILE_SHAPE_SQUARE,
			"Tilesets that are not rectangular"
		)


static func _is_animated(layer: BaseLayer) -> bool:
	return layer.animated_params.values().any(
		func(keyframes: Dictionary) -> bool: return not keyframes.is_empty()
	)


static func _find_frame_losses(
	project: Project, frame: Frame, format: String, losses: PackedStringArray
) -> void:
	_add(losses, not frame.user_data.is_empty(), "User data")
	if format == ASEPRITE:
		_add(losses, not frame.is_included, "Frames that are not included in the animation")
		return
	for cel in frame.cels:
		_add(losses, not cel.user_data.is_empty(), "User data")
		_add(
			losses,
			cel.ui_color.a > 0.0 and cel.ui_color not in Edge3Parser.CEL_MARK_COLORS,
			"Some colors of cels"
		)
		# Images of another size are placed in one that has the size of the canvas.
		if cel is PixelCel and cel.image.get_size() != project.size:
			var used_rect: Rect2i = cel.image.get_used_rect()
			used_rect.position += cel.offset
			_add(
				losses,
				(
					used_rect.has_area()
					and not Rect2i(Vector2i.ZERO, project.size).encloses(used_rect)
				),
				"Pixels outside of the canvas"
			)


## Lets [param dialog] choose between all formats, starting with [param format].
static func setup_dialog(dialog: FileDialog, format: String) -> void:
	var formats := Array(FORMATS)
	if dialog.use_native_dialog:
		# The first type is always the one that native dialogs start with.
		formats.erase(format)
		formats.push_front(format)
	dialog.filters = formats.map(
		func(f: String) -> String: return "*.%s ; %s" % [f, Global.tr(NAMES[f])]
	)
	var filter_button := _get_filter_button(dialog)
	if not is_instance_valid(filter_button):
		return
	var select_format := func(new_format: String) -> void:
		for i in filter_button.item_count:
			if filter_button.get_item_text(i).ends_with("(*.%s)" % new_format):
				filter_button.select(i)
	select_format.call(format)
	var line_edit := dialog.get_line_edit()
	if line_edit.has_meta(&"selects_format"):
		return
	line_edit.set_meta(&"selects_format", true)
	line_edit.text_changed.connect(
		func(text: String):
			if not get_format(text).is_empty():
				select_format.call(get_format(text))
	)


static func _get_filter_button(dialog: FileDialog) -> OptionButton:
	for button: OptionButton in dialog.find_children("*", "OptionButton", true, false):
		for i in button.item_count:
			if button.get_item_text(i).ends_with("(*.%s)" % PXO):
				return button
	return null
