class_name FileCommands
extends Node
## Commands of the file menu that affect more than one file, or a copy of the current file.

var _copy_dialog: FileDialog
var _close_dialog: ConfirmationDialog
var _import_dialog: FileDialog
var _warning_dialog: SaveWarningDialog
var _is_importing_sequence := false
var _is_saving_all := false


## Returns the path of the project file, or of the image that [param project] was opened from.
## It is empty if the project has never been saved.
static func get_file_path(project := Global.current_project) -> String:
	if not project.save_path.is_empty():
		return project.save_path
	var profile := project.export_profile
	if not project.was_exported or profile.directory_path.is_empty():
		return ""
	var file_name := profile.file_name + Export.file_format_string(profile.file_format)
	var path := profile.directory_path.path_join(file_name)
	return path if FileAccess.file_exists(path) else ""


static func has_unsaved_changes(project: Project) -> bool:
	return project.file.assets.any(func(asset: Project) -> bool: return asset.has_changed)


func show_in_file_manager() -> void:
	var path := get_file_path()
	if not path.is_empty():
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))


func copy_path() -> void:
	var path := ProjectSettings.globalize_path(get_file_path())
	if OS.get_name() == "Windows":
		path = path.replace("/", "\\")
	DisplayServer.clipboard_set(path)
	Global.notification_label("Path copied")


## Closes all files, after asking if there are unsaved changes.
func close_all() -> void:
	var unsaved_projects := Global.projects.filter(has_unsaved_changes)
	if unsaved_projects.is_empty():
		_close_all_projects()
		return
	if not is_instance_valid(_close_dialog):
		_close_dialog = ConfirmationDialog.new()
		_close_dialog.title = "Close all"
		_close_dialog.ok_button_text = "Close without saving"
		_close_dialog.confirmed.connect(_close_all_projects)
		_close_dialog.visibility_changed.connect(func(): Global.dialog_open(_close_dialog.visible))
		add_child(_close_dialog)
	var names := unsaved_projects.map(func(project: Project) -> String: return project.name)
	_close_dialog.dialog_text = (
		tr("The changes of these files have not been saved:") + "\n" + "\n".join(names)
	)
	_close_dialog.popup_centered_clamped()


## Asks if the file should be saved at [param path] if something would be lost by that.
## The same question is only asked once for every file.
func confirm_losses(path: String, project := Global.current_project) -> SaveWarningDialog.Answer:
	var file := project.file
	var format := SaveFormats.get_format(path)
	var losses := SaveFormats.find_losses(file, format)
	var accepted_losses: PackedStringArray = file.accepted_losses.get(format, PackedStringArray())
	var has_new_losses := Array(losses).any(
		func(loss: String) -> bool: return loss not in accepted_losses
	)
	var unread_contents := PackedStringArray()
	if path == project.save_path:
		unread_contents = file.unread_contents
	if not has_new_losses and unread_contents.is_empty():
		return SaveWarningDialog.Answer.SAVE
	var answer := await _get_warning_dialog().ask_about_losses(path, losses, unread_contents)
	if answer == SaveWarningDialog.Answer.SAVE:
		file.accepted_losses[format] = accepted_losses + losses
		if not unread_contents.is_empty():
			file.unread_contents = PackedStringArray()
	return answer


## Returns the path that was chosen in a dialog, with the extension of a format. The dialog did not
## ask about overwriting the file if it had another name. Returns an empty string if it is kept.
func confirm_path(path: String, default_format: String) -> String:
	if path.is_empty():
		return ""
	# Another dialog cannot be opened before the last one is closed.
	await get_tree().process_frame
	var new_path := SaveFormats.fix_path(path, default_format)
	if new_path != path and FileAccess.file_exists(new_path):
		var answer := await _get_warning_dialog().ask_about_overwriting(new_path)
		if answer != SaveWarningDialog.Answer.SAVE:
			return ""
	return new_path


func _get_warning_dialog() -> SaveWarningDialog:
	if not is_instance_valid(_warning_dialog):
		_warning_dialog = SaveWarningDialog.new()
		add_child(_warning_dialog)
	return _warning_dialog


## Saves every file with changes. The files that have never been saved ask for a path.
func save_all() -> void:
	if _is_saving_all:
		return
	_is_saving_all = true
	var previous_project := Global.current_project
	for project: Project in Global.projects.duplicate():
		if not has_unsaved_changes(project):
			continue
		if project is ResourceProject:
			project.resource_updated.emit(project)
			project.has_changed = false
			continue
		if SaveFormats.get_format(project.save_path) != SaveFormats.PXO:
			# There can be a dialog about this file.
			Global.tabs.current_tab = Global.projects.find(project)
		if not await Global.control.save_project(project.save_path, project):
			break
	if previous_project in Global.projects:
		Global.tabs.current_tab = Global.projects.find(previous_project)
	_is_saving_all = false


## Asks for a path and saves the file there, without changing the path of the opened file.
func show_save_copy_dialog(format := SaveFormats.get_last_format()) -> void:
	if not is_instance_valid(_copy_dialog):
		_copy_dialog = FileDialog.new()
		_copy_dialog.title = "Save a copy"
		_copy_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		_copy_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_copy_dialog.file_selected.connect(save_copy)
		_copy_dialog.visibility_changed.connect(
			func(): Global.dialog_open(_copy_dialog.visible, true)
		)
		add_child(_copy_dialog)
	var project := Global.current_project
	_copy_dialog.use_native_dialog = Global.use_native_file_dialogs
	SaveFormats.setup_dialog(_copy_dialog, format)
	_copy_dialog.current_dir = project.export_profile.directory_path
	_copy_dialog.current_file = tr("%s copy") % project.name.validate_filename() + "." + format
	_copy_dialog.popup_centered_clamped(Vector2i(800, 500))


func save_copy(path: String) -> void:
	path = await confirm_path(path, SaveFormats.get_last_format())
	if path.is_empty():
		return
	SaveFormats.set_last_format(SaveFormats.get_format(path))
	var answer := await confirm_losses(path)
	if answer == SaveWarningDialog.Answer.SAVE_AS_PXO:
		show_save_copy_dialog(SaveFormats.PXO)
	elif answer == SaveWarningDialog.Answer.SAVE:
		if OpenSave.save_project_file(path, true):
			Global.notification_label("File saved")


## Opens a copy of the current file in a new tab. The copy is not saved.
func duplicate_file() -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit(project)
	var path := OS.get_cache_dir().path_join("pixelodge_copy_%s.pxo" % Time.get_ticks_usec())
	if not OpenSave.save_pxo_file(path, true):
		return
	OpenSave.open_pxo_file(path, true, false, false)
	DirAccess.remove_absolute(path)
	ExportFolders.forget(path)
	var copy := Global.current_project
	if copy == project:
		return
	copy.backup_path = ""
	copy.export_profile.directory_path = project.export_profile.directory_path
	copy.name = tr("%s copy") % project.name
	copy.has_changed = true


## Asks for the images to import. If [param is_sequence] is [code]true[/code], each image becomes
## a frame, otherwise the images are cut into frames.
func show_import_dialog(is_sequence: bool) -> void:
	_is_importing_sequence = is_sequence
	if not is_instance_valid(_import_dialog):
		_import_dialog = FileDialog.new()
		_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_import_dialog.filters = ["*.png, *.bmp, *.jpg, *.jpeg, *.webp, *.tga ; Image Files"]
		_import_dialog.current_dir = Global.config_cache.get_value("data", "current_dir", "")
		_import_dialog.files_selected.connect(_on_import_files_selected)
		_import_dialog.visibility_changed.connect(
			func(): Global.dialog_open(_import_dialog.visible, true)
		)
		add_child(_import_dialog)
	_import_dialog.title = "Import image sequence" if is_sequence else "Import spritesheet"
	_import_dialog.use_native_dialog = Global.use_native_file_dialogs
	_import_dialog.popup_centered_clamped(Vector2i(800, 500))


## Opens the images as the frames of a new file, in the order of the numbers in their names.
func import_image_sequence(paths: PackedStringArray) -> void:
	var sorted_paths := find_image_sequence(paths[0]) if paths.size() == 1 else Array(paths)
	sorted_paths.sort_custom(
		func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0
	)
	var images: Array[Image] = []
	var size := Vector2i.ZERO
	for path: String in sorted_paths:
		var image := Image.load_from_file(path)
		if not is_instance_valid(image) or image.is_empty():
			Global.popup_error(tr("Can't load file '%s'.") % path.get_file())
			continue
		images.append(image)
		size = size.max(image.get_size())
	if images.is_empty():
		return
	var first_path: String = sorted_paths[0]
	var project_name := first_path.get_file().get_basename().rstrip("0123456789")
	project_name = project_name.rstrip("_- .")
	if project_name.is_empty():
		project_name = first_path.get_base_dir().get_file()
	var project := Project.new([], project_name, size)
	project.layers.append(PixelLayer.new(project))
	for image in images:
		var frame := Frame.new()
		image.convert(project.get_image_format())
		var cel: PixelCel = project.layers[0].new_cel_from_image(image)
		cel.shrink_to_content()
		frame.cels.append(cel)
		project.frames.append(frame)
	project.export_profile.directory_path = first_path.get_base_dir()
	project.export_profile.file_name = project_name
	var previous_index := Global.current_project_index
	var was_empty := Global.current_project.is_empty()
	Global.projects.append(project)
	Global.tabs.current_tab = Global.tabs.tab_count - 1
	if was_empty:
		Global.tabs.delete_tab(previous_index)


## Returns the paths of the images in the same folder that only have another number at the end of
## their name than [param path].
static func find_image_sequence(path: String) -> Array:
	var prefix := path.get_file().get_basename()
	var stem := prefix.rstrip("0123456789")
	if stem == prefix:
		return [path]
	var paths := []
	for file in DirAccess.get_files_at(path.get_base_dir()):
		if file.get_extension().to_lower() != path.get_extension().to_lower():
			continue
		var file_stem := file.get_basename()
		if file_stem.begins_with(stem) and file_stem.trim_prefix(stem).is_valid_int():
			paths.append(path.get_base_dir().path_join(file))
	return paths


func _on_import_files_selected(paths: PackedStringArray) -> void:
	# The file dialog must be closed before another dialog can be opened.
	await get_tree().process_frame
	if _is_importing_sequence:
		import_image_sequence(paths)
		return
	OpenSave.last_dialog_option = ImportPreviewDialog.ImageImportOptions.SPRITESHEET_TAB
	for path in paths:
		OpenSave.handle_loading_file(path, true)


## There is always at least one project, so a new one replaces the closed ones.
func _close_all_projects() -> void:
	var tabs := Global.tabs
	var project := Project.new([], tr("untitled"), Global.current_project.size)
	project.fill_color = Color.TRANSPARENT
	project.layers.append(PixelLayer.new(project))
	project.frames.append(project.new_empty_frame())
	Global.projects.append(project)
	tabs.current_tab = tabs.tab_count - 1
	for i in range(tabs.tab_count - 2, -1, -1):
		tabs.delete_tab(i)
