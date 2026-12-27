extends Node

signal palette_selected(palette_name: String)
## Emitted when palettes are added to the current file, removed or renamed.
signal file_palettes_changed

enum SortOptions {NEW_PALETTE, REVERSE, HUE, SATURATION, VALUE, LIGHTNESS, RED, GREEN, BLUE, ALPHA}
## Presets for creating a new palette
enum NewPalettePresetType {EMPTY, FROM_CURRENT_PALETTE, FROM_CURRENT_SPRITE, FROM_CURRENT_SELECTION}
## Color options when user creates a new palette from current sprite or selection
enum GetColorsFrom { CURRENT_FRAME, CURRENT_CEL, ALL_FRAMES }
const DEFAULT_PALETTE_NAME := "Default"
## Used to mark empty slots during some export formats like gpl.
const EMPTY_SLOT_TAG := "PixeloramaEmptySlot"
## Maximum allowed width of imported palettes.
const MAX_IMPORT_PAL_WIDTH := 1 << 14
var palettes_write_path := Global.home_data_directory.path_join("Palettes")
## The registered palettes. They are saved in [member palettes_write_path], and can be used in every
## file. A file never changes them, since it has its own palettes in [member Project.palettes].
var palettes: Dictionary[String, Palette] = {}
## Currently displayed palette. It is one of [member Project.palettes].
var current_palette: Palette = null
var auto_add_colors := false
var editor := PaletteEditor.new()

# Indexes of colors that are selected in palette
# by left and right mouse button
var left_selected_color := -1
var right_selected_color := -1


func _ready() -> void:
	add_child(editor)
	_load_palettes()
	select_file_palette()
	# This class is connected before the interface, so that the palettes are up to date there.
	Global.project_switched.connect(select_file_palette)


## Looks for the name in the palettes of the file of [param project],
## or if it is [code]null[/code], in the registered palettes.
func does_palette_exist(palette_name: String, project := Global.current_project) -> bool:
	return palette_name in (project.palettes if is_instance_valid(project) else palettes)


## Selects a palette of the current file.
func select_palette(palette_name: String) -> void:
	editor.finish_editing()
	var project := Global.current_project
	if not project.palettes.has(palette_name):
		palette_name = "" if project.palettes.is_empty() else project.palettes.keys()[0]
	project.project_current_palette_name = palette_name
	current_palette = project.palettes.get(palette_name)
	_clear_selected_colors()
	palette_selected.emit(palette_name)


## Selects the palette that has been used the last time in the current file.
## A file without any palettes starts with a copy of a registered palette.
func select_file_palette() -> void:
	var project := Global.current_project
	if not is_instance_valid(project):
		return
	if project.palettes.is_empty():
		var palette := _create_default_palette()
		project.palettes[palette.name] = palette
		project.project_current_palette_name = palette.name
	select_palette(project.project_current_palette_name)


## Returns [code]false[/code] if the file only has the palette that new files start with.
func has_changed_palettes(project: Project) -> bool:
	if project.palettes.size() != 1:
		return not project.palettes.is_empty()
	var palette: Palette = project.palettes.values()[0]
	var registered_palette: Palette = palettes.get(palette.name)
	if is_instance_valid(registered_palette):
		return not palette.has_same_contents(registered_palette)
	return not palette.is_empty()


## Returns a copy of the registered palette that has been used the last time.
func _create_default_palette() -> Palette:
	var last_name: String = Global.config_cache.get_value(
		"data", "last_palette", DEFAULT_PALETTE_NAME
	)
	var palette_names := [last_name, get_name_without_suffix(last_name), DEFAULT_PALETTE_NAME]
	palette_names.append_array(palettes.keys())
	for palette_name: String in palette_names:
		if palettes.has(palette_name):
			return copy_palette(palettes[palette_name], palette_name)
	var palette := Palette.new(DEFAULT_PALETTE_NAME)
	palette.is_project_palette = true
	return palette


## Returns a copy that can be added to a file.
func copy_palette(palette: Palette, palette_name := palette.name) -> Palette:
	var new_palette := palette.duplicate()
	new_palette.name = palette_name
	new_palette.is_project_palette = true
	return new_palette


## Copies a registered palette to the current file and selects it.
## If the file already has exactly the same palette, it only gets selected.
func use_registered_palette(palette_name: String) -> void:
	var registered_palette: Palette = palettes.get(palette_name)
	if not is_instance_valid(registered_palette):
		return
	Global.config_cache.set_value("data", "last_palette", palette_name)
	var file_palette: Palette = Global.current_project.palettes.get(palette_name)
	if is_instance_valid(file_palette):
		if file_palette.has_same_contents(registered_palette):
			select_palette(palette_name)
			return
	add_palette(copy_palette(registered_palette, palette_name), "Use registered palette")


## Saves a copy of [param palette], so that it can be used in other files.
## A registered palette with the same name is replaced.
func register_palette(palette: Palette, palette_name: String, action_name: String) -> void:
	editor.finish_editing()
	var new_palette := palette.duplicate()
	new_palette.name = palette_name
	_change_registered_palette(palette_name, new_palette, action_name)
	Global.config_cache.set_value("data", "last_palette", palette_name)


## The files that use copies of the palette do not change.
func unregister_palette(palette_name: String) -> void:
	_change_registered_palette(palette_name, null, "Delete registered palette")


func _change_registered_palette(
	palette_name: String, new_palette: Palette, action_name: String
) -> void:
	var undo_redo := Global.current_project.undo_redo
	undo_redo.create_action(action_name)
	undo_redo.add_do_method(_set_registered_palette.bind(palette_name, new_palette))
	undo_redo.add_undo_method(
		_set_registered_palette.bind(palette_name, palettes.get(palette_name), false)
	)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()


func _set_registered_palette(palette_name: String, palette: Palette, use_trash := true) -> void:
	if is_instance_valid(palette):
		palettes[palette_name] = palette
		save_palette(palette)
	elif palettes.has(palette_name):
		var path := palettes[palette_name].path
		if FileAccess.file_exists(path):
			var err := OS.move_to_trash(path) if use_trash else DirAccess.remove_absolute(path)
			if err != OK:
				Global.popup_error(
					(
						tr("Failed to delete the palette. Error code %s (%s)")
						% [err, error_string(err)]
					)
				)
				return
		palettes.erase(palette_name)


func is_any_palette_selected() -> bool:
	if is_instance_valid(current_palette):
		return true
	return false


func _ensure_palette_directory_exists() -> void:
	var dir := DirAccess.open(Global.home_data_directory)
	if is_instance_valid(dir) and not dir.dir_exists(palettes_write_path):
		dir.make_dir(palettes_write_path)


func save_palette(palette: Palette = current_palette) -> void:
	if palette.is_project_palette:  # Failsafe
		return
	_ensure_palette_directory_exists()
	if not is_instance_valid(palette):
		return
	var old_name := palette.path.get_basename().get_file()
	# If the palette's name has changed, remove the old palette file
	if not old_name.is_empty() and old_name != palette.name:
		DirAccess.remove_absolute(palette.path)
		palettes.erase(old_name)

	# Save palette
	var save_path := palettes_write_path.path_join(palette.name) + ".json"
	palette.path = save_path
	var err := palette.save_to_file()
	if err != OK:
		Global.popup_error("Failed to save palette. Error code %s (%s)" % [err, error_string(err)])


## Adds [param new_palette] to the current file as one step of the undo history.
func add_palette(new_palette: Palette, action_name: String) -> void:
	editor.finish_editing()
	var undo_redo := Global.current_project.undo_redo
	undo_redo.create_action(action_name)
	undo_redo_add_palette(new_palette)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()


## Adds the given palette to the current file, after the current palette, and selects it.
## An undo action must be created before calling this.
func undo_redo_add_palette(new_palette: Palette) -> void:
	var project := Global.current_project
	new_palette.is_project_palette = true
	new_palette.name = get_valid_name(new_palette.name)
	var index := project.palettes.values().find(current_palette) + 1
	project.undo_redo.add_do_method(_insert_palette.bind(project, new_palette, index))
	project.undo_redo.add_undo_method(_remove_palette.bind(project, new_palette, current_palette))


## Removes a palette from the current file.
func delete_palette(palette: Palette) -> void:
	editor.finish_editing()
	var project := Global.current_project
	if project.palettes.size() <= 1:
		Global.popup_error(tr("This is the only palette of the file, so it can't be deleted."))
		return
	for asset in project.file.assets:
		if asset.per_frame_palette:
			if asset.frames.any(func(f: Frame): return f.palette == palette):
				Global.popup_error(tr("This palette can't be deleted, because some frames use it."))
				return
	var file_palettes := _get_file_palettes(project)
	var index := file_palettes.find(palette)
	var next_palette := file_palettes[index - 1 if index > 0 else 1]
	var undo_redo := project.undo_redo
	undo_redo.create_action("Delete palette")
	undo_redo.add_do_method(_remove_palette.bind(project, palette, next_palette))
	undo_redo.add_undo_method(_insert_palette.bind(project, palette, index))
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()


func _get_file_palettes(project: Project) -> Array[Palette]:
	var file_palettes: Array[Palette] = []
	file_palettes.assign(project.palettes.values())
	return file_palettes


func _insert_palette(project: Project, palette: Palette, index: int) -> void:
	var file_palettes := _get_file_palettes(project)
	if not palette in file_palettes:
		file_palettes.insert(mini(index, file_palettes.size()), palette)
	_set_file_palettes(project, file_palettes, palette)


func _remove_palette(project: Project, palette: Palette, next_palette: Palette) -> void:
	var file_palettes := _get_file_palettes(project)
	if file_palettes.size() > 1:
		file_palettes.erase(palette)
	_set_file_palettes(project, file_palettes, next_palette)


## Changes the palettes of a file, and updates their names in all of its image assets.
func _set_file_palettes(
	project: Project, file_palettes: Array[Palette], selected_palette: Palette
) -> void:
	var asset_palettes: Dictionary[Project, Palette] = {}
	for asset in project.file.assets:
		asset_palettes[asset] = asset.palettes.get(asset.project_current_palette_name)
	project.palettes.clear()
	for palette in file_palettes:
		palette.name = get_valid_name(palette.name, project)
		project.palettes[palette.name] = palette
	for asset in asset_palettes:
		if asset_palettes[asset] in file_palettes:
			asset.project_current_palette_name = asset_palettes[asset].name
	if Global.current_project.file != project.file:
		return
	select_palette(selected_palette.name if is_instance_valid(selected_palette) else "")
	file_palettes_changed.emit()


func get_valid_name(initial_palette_name: String, project := Global.current_project) -> String:
	if not does_palette_exist(initial_palette_name, project):
		return initial_palette_name
	var copies := 0
	# Remove any previous suffixes
	initial_palette_name = get_name_without_suffix(initial_palette_name)
	var palette_name := initial_palette_name
	while does_palette_exist(palette_name, project):
		var final_suffix = " copy" + (str(" ", copies) if copies != 0 else "")
		palette_name = initial_palette_name + final_suffix
		copies += 1
	return palette_name


func get_name_without_suffix(palette_name: String, include_count := false) -> String:
	# Remove any previous suffixes
	var result := palette_name
	if palette_name.contains("copy") and palette_name != "copy":
		result = palette_name.substr(0, palette_name.rfind("copy")).strip_edges()
		if include_count:
			var start = palette_name.rfind("copy") + 4  # NOTE: (4 == "copy".length())
			var length = palette_name.length() - start
			result += " " + palette_name.substr(start, length).strip_edges()
	return result


func create_new_palette(
	preset: int,
	palette_name: String,
	comment: String,
	width: int,
	height: int,
	add_alpha_colors: bool,
	get_colors_from: int
) -> void:
	editor.finish_editing()
	_check_palette_settings_values(palette_name, width, height)
	match preset:
		NewPalettePresetType.EMPTY:
			_create_new_empty_palette(palette_name, comment, width, height)
		NewPalettePresetType.FROM_CURRENT_PALETTE:
			_create_new_palette_from_current_palette(palette_name, comment)
		NewPalettePresetType.FROM_CURRENT_SPRITE:
			_create_new_palette_from_current_sprite(
				palette_name, comment, width, height, add_alpha_colors, get_colors_from
			)
		NewPalettePresetType.FROM_CURRENT_SELECTION:
			_create_new_palette_from_current_selection(
				palette_name, comment, width, height, add_alpha_colors, get_colors_from
			)


func _create_new_empty_palette(
	palette_name: String, comment: String, width: int, height: int
) -> void:
	var new_palette := Palette.new(palette_name, width, height, comment)
	add_palette(new_palette, "Create new palette")


func _create_new_palette_from_current_palette(palette_name: String, comment: String) -> void:
	if !current_palette:
		return
	var new_palette := copy_palette(current_palette, palette_name)
	new_palette.comment = comment
	add_palette(new_palette, "Create new palette")


func _create_new_palette_from_current_selection(
	palette_name: String,
	comment: String,
	width: int,
	height: int,
	add_alpha_colors: bool,
	get_colors_from: int
) -> void:
	var new_palette := Palette.new(palette_name, width, height, comment)
	var current_project := Global.current_project
	var pixels: Array[Vector2i] = []
	for x in current_project.size.x:
		for y in current_project.size.y:
			var pos := Vector2i(x, y)
			if current_project.selection_map.is_pixel_selected(pos):
				pixels.append(pos)
	_fill_new_palette_with_colors(pixels, new_palette, add_alpha_colors, get_colors_from)


func _create_new_palette_from_current_sprite(
	palette_name: String,
	comment: String,
	width: int,
	height: int,
	add_alpha_colors: bool,
	get_colors_from: int
) -> void:
	var new_palette := Palette.new(palette_name, width, height, comment)
	var current_project := Global.current_project
	var pixels: Array[Vector2i] = []
	for x in current_project.size.x:
		for y in current_project.size.y:
			pixels.append(Vector2i(x, y))
	_fill_new_palette_with_colors(pixels, new_palette, add_alpha_colors, get_colors_from)


## Fills [param new_palette] with the colors of the [param pixels] of the current sprite.
## Used when creating a new palette from the UI.
func _fill_new_palette_with_colors(
	pixels: Array[Vector2i], new_palette: Palette, add_alpha_colors: bool, get_colors_from: int
) -> void:
	var current_project := Global.current_project
	var cels: Array[BaseCel] = []
	match get_colors_from:
		GetColorsFrom.CURRENT_CEL:
			for cel_index in current_project.selected_cels:
				var cel := current_project.frames[cel_index[0]].cels[cel_index[1]]
				cels.append(cel)
		GetColorsFrom.CURRENT_FRAME:
			for cel in current_project.frames[current_project.current_frame].cels:
				cels.append(cel)
		GetColorsFrom.ALL_FRAMES:
			for frame in current_project.frames:
				for cel in frame.cels:
					cels.append(cel)
	var start_index := 0
	for cel in cels:
		var cel_image := Image.new()
		cel_image.copy_from(cel.get_image())
		if cel_image.is_invisible():
			continue
		var cel_rect := cel.get_cel_rect()
		for i in pixels:
			if not cel_rect.has_point(i):
				continue
			var color_pos := i - cel.offset
			var color := cel_image.get_pixelv(color_pos.abs())
			if color.a > 0:
				if not add_alpha_colors:
					color.a = 1
				if not new_palette.has_theme_color(color):
					new_palette.add_color(color, start_index)
					start_index += 1
	add_palette(new_palette, "Create new palette")


func current_palette_edit(palette_name: String, comment: String, width: int, height: int) -> void:
	editor.finish_editing()
	_check_palette_settings_values(palette_name, width, height)
	var project := Global.current_project
	var palette := current_palette
	var undo_redo := project.undo_redo
	undo_redo.create_action("Edit Palette")
	undo_redo.add_do_method(palette.edit.bind(palette_name, width, height, comment))
	undo_redo.add_undo_method(
		palette.edit.bind(palette.name, palette.width, palette.height, palette.comment)
	)
	# Making the palette smaller moves or removes colors.
	undo_redo.add_undo_method(
		palette.replace_contents.bind(
			palette.get_color_data(), palette.width, palette.height, palette.transparent_index
		)
	)
	undo_redo.add_do_method(_update_palette_names.bind(project, palette))
	undo_redo.add_undo_method(_update_palette_names.bind(project, palette))
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()


func _update_palette_names(project: Project, selected_palette: Palette) -> void:
	_set_file_palettes(project, _get_file_palettes(project), selected_palette)


func current_palette_get_color(index: int) -> Color:
	return current_palette.get_color(index)


func current_palette_get_selected_color_index(mouse_button: int) -> int:
	match mouse_button:
		MOUSE_BUTTON_LEFT:
			return left_selected_color
		MOUSE_BUTTON_RIGHT:
			return right_selected_color
		_:
			return -1


func current_palette_select_color(mouse_button: int, index: int) -> void:
	var color := current_palette_get_color(index)
	if color == null:
		return

	_select_color(mouse_button, index)

	match mouse_button:
		MOUSE_BUTTON_LEFT:
			Tools.assign_color(color, mouse_button, true, left_selected_color)
		MOUSE_BUTTON_RIGHT:
			Tools.assign_color(color, mouse_button, true, right_selected_color)


func _select_color(mouse_button: int, index: int) -> void:
	if mouse_button == Tools.picking_color_for:
		editor.last_index = index
	match mouse_button:
		MOUSE_BUTTON_LEFT:
			left_selected_color = index
		MOUSE_BUTTON_RIGHT:
			right_selected_color = index


func _clear_selected_colors() -> void:
	left_selected_color = -1
	right_selected_color = -1


func _check_palette_settings_values(palette_name: String, width: int, height: int) -> bool:
	# Just in case. These values should be not allowed in gui.
	if palette_name.length() <= 0 or width <= 0 or height <= 0:
		printerr("Palette width, height and name length must be greater than 0!")
		return false
	return true


func _load_palettes() -> void:
	_ensure_palette_directory_exists()
	var search_locations := Global.path_join_array(Global.data_directories, "Palettes")
	var priority_ordered_files := _get_palette_priority_file_map(search_locations)

	# Iterate backwards, so any palettes defined in default files
	# get overwritten by those of the same name in user files
	search_locations.reverse()
	priority_ordered_files.reverse()
	for i in range(search_locations.size()):
		var base_directory := search_locations[i]
		var palette_files := priority_ordered_files[i]
		for file_name in palette_files:
			var path := base_directory.path_join(file_name)
			import_palette_from_path(path, false, true)


## This returns an array of arrays, with priorities.
## In particular, it takes an array of paths to look for
## arrays in, in order of file and palette override priority
## such that the files in the first directory override the second, third, etc.
## It returns an array of arrays, where each output array
## corresponds to the given input array at the same index, and
## contains the (relative to the given directory) palette files
## to load, excluding all ones already existing in higher-priority directories.
## This also means you can run backwards on the result
## so that palettes with the given palette name in the higher priority
## directories override those set in lower priority directories.
func _get_palette_priority_file_map(looking_paths: PackedStringArray) -> Array[PackedStringArray]:
	var final_list: Array[PackedStringArray] = []
	# Holds pattern files already found
	var working_file_set: Dictionary = {}
	for search_directory in looking_paths:
		if not DirAccess.dir_exists_absolute(search_directory):
			final_list.append([])
			continue

		var to_add_files: PackedStringArray = []
		for maybe_to_add in DirAccess.get_files_at(search_directory):
			if not maybe_to_add in working_file_set:
				to_add_files.append(maybe_to_add)
				working_file_set[maybe_to_add] = true

		final_list.append(to_add_files)
	return final_list


## Adds a palette file to the registered palettes. Unless [param is_initialising] is
## [code]true[/code], the palette is also added to the current file.
func import_palette_from_path(path: String, make_copy := false, is_initialising := false) -> void:
	var is_duplicate := false
	if does_palette_exist(path.get_basename().get_file(), null):
		is_duplicate = true

	var palette: Palette = null
	if FileAccess.file_exists(path):
		var palette_ext := path.to_lower().get_extension()
		if palette_ext in Global.SUPPORTED_IMAGE_TYPES:
			var image := Image.new()
			var err := image.load(path)
			if !err:
				palette = _import_image_palette(path, image)
		elif palette_ext == "gpl":
			var text := FileAccess.open(path, FileAccess.READ).get_as_text()
			palette = _import_gpl(path, text)
		elif palette_ext == "pal":
			var text := FileAccess.open(path, FileAccess.READ).get_as_text()
			palette = _import_pal_palette(path, text)
		elif palette_ext == "json":
			var text := FileAccess.open(path, FileAccess.READ).get_as_text()
			palette = Palette.new(path.get_basename().get_file())
			palette.path = path
			palette.deserialize(text)

	if is_instance_valid(palette):
		if is_duplicate:
			# Change name for duplicate entries
			palette.name = get_valid_name(palette.name, null)
		if make_copy:
			palette.path = ""  # Do not change the original file
			save_palette(palette)  # Makes a copy of the palette
		palettes[palette.name] = palette
		if not is_initialising:
			use_registered_palette(palette.name)
	else:
		Global.popup_error(tr("Can't load file '%s'.\nThis is not a valid palette file.") % [path])


func export_gpl(palette: Palette, path: String) -> void:
	var palette_file := FileAccess.open(path, FileAccess.WRITE)
	if FileAccess.get_open_error() != OK:
		return
	palette_file.store_line("GIMP Palette")
	# Metadata
	palette_file.store_line("#Palette Name: %s" % palette.name)
	palette_file.store_line(
		"#Description: %s" % palette.comment.replace("\n", " ").replace("\r", "")
	)
	palette_file.store_line("#Colors: %s" % palette.colors_max)
	# Set columns
	if palette.width < 255:
		palette_file.store_line("Columns: %s" % str(palette.width))
	# Colors
	for i in palette.colors_max:
		var color := Color.BLACK
		var comment: String = EMPTY_SLOT_TAG
		if i in palette.colors:
			color = palette.colors[i].color
			comment = color.to_html(false)
		palette_file.store_line(str(color.r8, "\t", color.g8, "\t", color.b8, "\t", comment))
	palette_file.close()


## Refer to app/core/gimppalette-load.c of the GNU Image Manipulation Program for the "living spec"
func _import_gpl(path: String, text: String) -> Palette:
	var result: Palette = null
	var lines := text.split("\n")
	var line_number := 0
	var palette_name := path.get_basename().get_file()
	var comments := ""
	var columns := 0
	var empty_slots := PackedInt32Array()
	var colors := PackedColorArray()

	for line in lines:
		# Check if the file is a valid palette
		if line_number == 0:
			if not "GIMP Palette" in line:
				return result

		# Comments
		if line.begins_with("#"):
			comments += line.trim_prefix("#") + "\n"
			# Some programs output palette name in a comment for old format
			if line.begins_with("#Palette Name: "):
				palette_name = line.replace("#Palette Name: ", "").strip_edges()
		elif line.begins_with("Name: "):
			palette_name = line.replace("Name: ", "").strip_edges()
		elif line.begins_with("Columns: "):
			# The width of the palette.
			line = line.trim_prefix("Columns: ").strip_edges()
			if !line.is_valid_int():
				continue
			columns = line.to_int()
		elif line_number > 0 && line.length() >= 9:
			line = line.replace("\t", " ")
			var color_data: PackedStringArray = line.split(" ", false, 4)
			var red: float = color_data[0].to_float() / 255.0
			var green: float = color_data[1].to_float() / 255.0
			var blue: float = color_data[2].to_float() / 255.0
			var color := Color(red, green, blue)
			if color_data.size() >= 4:
				colors.append(color)
				if color_data[3] == EMPTY_SLOT_TAG:
					empty_slots.append(colors.size() - 1)  # Pixelorama is meant to ignore this slot
			else:
				colors.append(color)
		line_number += 1

	if line_number > 0:
		return fill_imported_palette_with_colors(
			palette_name, colors, comments, columns, empty_slots
		)
	return result


func export_pal_palette(palette: Palette, path: String) -> void:
	var palette_file := FileAccess.open(path, FileAccess.WRITE)
	if FileAccess.get_open_error() != OK:
		return
	palette_file.store_line("JASC-PAL")
	palette_file.store_line("0100")
	palette_file.store_line(str(palette.colors.size()))
	var palette_indices := palette.colors.keys()
	palette_indices.sort()
	for i in palette_indices:
		var color: Color = palette.colors[i].color
		palette_file.store_line(str(color.r8, " ", color.g8, " ", color.b8))
	palette_file.close()


func _import_pal_palette(path: String, text: String) -> Palette:
	var result: Palette = null
	var colors := PackedColorArray()
	var lines := text.split("\n")

	if not "JASC-PAL" in lines[0] or not "0100" in lines[1]:
		return result

	var num_colors := int(lines[2])

	for i in range(3, num_colors + 3):
		if i >= lines.size():
			printerr("Pal palette has less colors than expected")
			break
		if lines[i].strip_edges().is_empty():
			continue
		var color_data := lines[i].split(" ")
		var red := color_data[0].to_float() / 255.0
		var green := color_data[1].to_float() / 255.0
		var blue := color_data[2].to_float() / 255.0

		var color := Color(red, green, blue)
		colors.append(color)

	return fill_imported_palette_with_colors(path.get_basename().get_file(), colors)


func _import_image_palette(path: String, image: Image) -> Palette:
	var colors: PackedColorArray = []
	var height := image.get_height()
	var width := image.get_width()

	# Iterate all pixels and store unique colors to palette
	for y in range(0, height):
		for x in range(0, width):
			var color := image.get_pixel(x, y)
			if !colors.has(color):
				colors.append(color)

	return fill_imported_palette_with_colors(path.get_basename().get_file(), colors)


## Fills a new [Palette] with colors. Used when importing files. Dimensions are
## determined by taking colors as a one-dimensional array that is wrapped by
## width.
func fill_imported_palette_with_colors(
	palette_name: String,
	colors: PackedColorArray,
	comment := "",
	width := Palette.DEFAULT_WIDTH,
	empty_indices := PackedInt32Array()
) -> Palette:
	if width <= 0:
		width = Palette.DEFAULT_WIDTH
	width = clampi(width, 1, MAX_IMPORT_PAL_WIDTH)
	var height := ceili(colors.size() / float(width))
	if height == 1:
		width = colors.size()
	var result := Palette.new(palette_name, width, height, comment)
	var start_idx := 0
	for color in colors:
		# ignore color if the index it fills is meant to be empty
		if not start_idx in empty_indices:
			result.add_color(color, start_idx)
		start_idx += 1

	return result


func import_lospec_palette(url: String) -> void:
	var palette_name := url.get_slice("://", 1)
	var api_url := "https://lospec.com/palette-list/" + palette_name + ".json"
	print("Importing palette:", palette_name)

	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_lospec_palette_downloaded.bind(http))
	var err := http.request(api_url)
	if err != OK:
		push_error("Failed to request palette: %s" % palette_name)


func _on_lospec_palette_downloaded(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	http: HTTPRequest
) -> void:
	http.queue_free()
	if response_code != 200 or result != HTTPRequest.RESULT_SUCCESS:
		push_error("Palette download failed: %s" % response_code)
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not data or not typeof(data) == TYPE_DICTIONARY:
		push_error("Palette download failed")
	var colors_hex = data.colors
	var colors: PackedColorArray = []
	for color_hex in colors_hex:
		var color := Color(color_hex)
		colors.append(color)
	var palette := fill_imported_palette_with_colors(data["name"], colors, data["author"])
	save_palette(palette)
	palettes[palette.name] = palette
	use_registered_palette(palette.name)
