class_name ProjectFile
extends RefCounted
## The contents of a tab, which get saved together in one pxo file.
##
## A file has one or more image assets. Each of them is a [Project], with its own size, layers,
## frames and undo history, and only the palettes are shared.
## [member Global.projects] only contains the active asset of every file, so everything that works
## with the open projects does not need to know about the other assets.

signal assets_changed

## The limit of both sides of [member pixel_aspect_ratio], which is the same as in EDGE3.
const MAX_PIXEL_ASPECT := 8

var assets: Array[Project] = []
## The width and the height that the pixels appear to have. The images themselves do not change.
var pixel_aspect_ratio := Vector2i.ONE:
	set(value):
		pixel_aspect_ratio = value.clampi(1, MAX_PIXEL_ASPECT)
## If [code]true[/code], [ColorRegistration] adds the colors that are drawn to the palette.
var registers_used_colors := false
var registered_colors_sort := RegisteredColors.Sort.HUE
## Created when needed, since every new project has its own file until it is added to another.
var sprites: SpriteClips:
	get:
		if sprites == null:
			sprites = SpriteClips.new(self)
		return sprites

## What was in the file that was opened, but not read. See [method SaveFormats.find_losses].
var unread_contents := PackedStringArray()
## What the user knows to be missing when saving, by format.
var accepted_losses: Dictionary[String, PackedStringArray] = {}


func _init(first_asset: Project) -> void:
	assets = [first_asset]


## Returns how much the canvas is enlarged on each axis to display [member pixel_aspect_ratio].
func get_pixel_stretch() -> Vector2:
	return Vector2(pixel_aspect_ratio) / pixel_aspect_ratio[pixel_aspect_ratio.min_axis_index()]


## Returns the asset that is shown in the tab of the file.
func get_active_asset() -> Project:
	for asset in assets:
		if asset in Global.projects:
			return asset
	return assets[0]


## Adds an asset that is not open in a tab yet. If [param index] is -1, it is added at the end.
func add_asset(asset: Project, index := -1) -> void:
	asset.file = self
	asset.palettes = assets[0].palettes
	if index < 0 or index > assets.size():
		index = assets.size()
	assets.insert(index, asset)
	assets_changed.emit()


## Shows [param asset] in the tab of the file.
func set_active_asset(asset: Project) -> void:
	var old_asset := get_active_asset()
	if asset == old_asset:
		return
	var tab_index := Global.projects.find(old_asset)
	# Do this first, since it can change the old asset.
	Global.transform_content_confirmed.emit()
	var has_changed := old_asset.has_changed
	Global.projects[tab_index] = asset
	# These belong to the file, and not to one of the assets.
	if asset.name != old_asset.name:
		var export_name := asset.export_profile.file_name
		asset.name = old_asset.name
		asset.export_profile.file_name = export_name
	asset.save_path = old_asset.save_path
	asset.backup_path = old_asset.backup_path
	asset.project_current_palette_name = old_asset.project_current_palette_name
	asset.has_changed = has_changed
	if tab_index == Global.current_project_index:
		var was_shown := asset.cameras_offset[0] != Vector2.ZERO
		Global.current_project_index = tab_index
		if not was_shown:
			Global.canvas.camera_zoom(asset)
	assets_changed.emit()


func create_asset() -> Project:
	var active_asset := get_active_asset()
	var asset := Project.new([], active_asset.name, active_asset.size, false)
	asset.palettes = active_asset.palettes
	asset.color_mode = active_asset.color_mode
	asset.fps = active_asset.fps
	asset.layers.append(PixelLayer.new(asset))
	asset.frames.append(asset.new_empty_frame())
	asset.asset_name = get_unused_name()
	asset.export_profile.file_name = asset.asset_name
	add_asset(asset, assets.find(active_asset) + 1)
	return asset


func duplicate_asset(asset: Project) -> Project:
	# Loading a saved copy makes sure that everything that belongs to an asset gets copied.
	var path := OS.get_cache_dir().path_join("pixelorama_asset_%s.tmp" % Time.get_ticks_usec())
	var zip_packer := ZIPPacker.new()
	if zip_packer.open(path) != OK:
		return null
	OpenSave.write_project_data(zip_packer, asset, JSON.stringify(asset.serialize()), "")
	zip_packer.close()
	var zip_reader := ZIPReader.new()
	var copy: Project = null
	if zip_reader.open(path) == OK:
		copy = OpenSave.read_asset(zip_reader, "", self)
		zip_reader.close()
	DirAccess.remove_absolute(path)
	if is_instance_valid(copy):
		copy.name = asset.name
		copy.asset_name = asset.asset_name
		copy.label_color = asset.label_color
		copy.export_profile.file_name = asset.asset_name
		copy.export_profile.directory_path = asset.export_profile.directory_path
		add_asset(copy, assets.find(asset) + 1)
	return copy


func remove_asset(asset: Project) -> void:
	if assets.size() == 1:
		return
	if asset == get_active_asset():
		var index := assets.find(asset)
		set_active_asset(assets[index + 1] if index + 1 < assets.size() else assets[index - 1])
	assets.erase(asset)
	asset.remove()
	mark_as_changed()
	assets_changed.emit()


func move_asset(asset: Project, to: int) -> void:
	assets.erase(asset)
	assets.insert(clampi(to, 0, assets.size()), asset)
	mark_as_changed()
	assets_changed.emit()


## Closes all assets of the file.
func remove() -> void:
	for asset: Project in assets.duplicate():
		asset.remove()
	assets.clear()
	sprites.remove()


## Undoes the last change of the sprite clips or of the active asset.
## Their histories are separate, so the one that was changed last gets used first.
func undo() -> void:
	Palettes.editor.finish_editing()
	var project := get_active_asset()
	if sprites.undo_redo.has_undo() and project.can_undo:
		if sprites.was_edited_last or not project.undo_redo.has_undo():
			sprites.undo()
			return
	project.commit_undo()


func redo() -> void:
	Palettes.editor.finish_editing()
	var project := get_active_asset()
	if sprites.undo_redo.has_redo() and project.can_undo:
		if sprites.was_edited_last or not project.undo_redo.has_redo():
			sprites.redo()
			return
	project.commit_redo()


## Changes to the list of assets are not part of an undo history.
func mark_as_changed() -> void:
	get_active_asset().has_changed = true


func get_unused_name() -> String:
	var names := assets.map(func(asset: Project): return asset.asset_name)
	var number := 1
	while tr("Image %s") % number in names:
		number += 1
	return tr("Image %s") % number


## Palettes can disappear by undoing in one asset, while the frames of another still use them.
func restore_missing_palettes() -> void:
	for asset in assets:
		if not asset.per_frame_palette:
			continue
		for frame in asset.frames:
			var palette := frame.palette
			if is_instance_valid(palette) and not palette in asset.palettes.values():
				palette.name = Palettes.get_valid_name(palette.name, asset)
				asset.palettes[palette.name] = palette


## Returns the names of the actions that [method undo] and [method redo] would affect.
## They are empty if there is nothing to undo or redo.
func get_undo_redo_names() -> PackedStringArray:
	var project_undo_redo := get_active_asset().undo_redo
	var sprites_undo_redo := sprites.undo_redo
	var undo_source := project_undo_redo
	if sprites_undo_redo.has_undo():
		if sprites.was_edited_last or not project_undo_redo.has_undo():
			undo_source = sprites_undo_redo
	var redo_source := project_undo_redo
	if sprites_undo_redo.has_redo():
		if sprites.was_edited_last or not project_undo_redo.has_redo():
			redo_source = sprites_undo_redo
	var names: PackedStringArray = ["", ""]
	if undo_source.has_undo():
		var index := undo_source.get_current_action()
		# The colors that were registered are undone together with what was drawn.
		while index > 0 and ColorRegistration.is_companion(undo_source, index):
			index -= 1
		names[0] = undo_source.get_action_name(index)
	if redo_source.has_redo():
		names[1] = redo_source.get_action_name(redo_source.get_current_action() + 1)
	return names
