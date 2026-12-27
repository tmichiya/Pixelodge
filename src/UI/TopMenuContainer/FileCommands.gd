class_name FileCommands
extends Node
## Commands of the file menu that affect more than one file, or a copy of the current file.

var _copy_dialog: FileDialog
var _close_dialog: ConfirmationDialog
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


## Saves every file with changes. The files that have never been saved ask for a path.
func save_all() -> void:
	if _is_saving_all:
		return
	_is_saving_all = true
	var main := Global.control
	var previous_project := Global.current_project
	for project: Project in Global.projects.duplicate():
		if not has_unsaved_changes(project):
			continue
		if project is ResourceProject:
			project.resource_updated.emit(project)
			project.has_changed = false
		elif not project.save_path.is_empty():
			main.save_project(project.save_path, project)
		else:
			Global.tabs.current_tab = Global.projects.find(project)
			main.show_save_dialog(project)
			var is_opened: bool = await main.save_file_dialog_opened
			while is_opened:
				is_opened = await main.save_file_dialog_opened
			if project.has_changed:
				break  # The dialog has been canceled.
			# The dialog must be closed before it can be opened for the next file.
			await get_tree().process_frame
	if previous_project in Global.projects:
		Global.tabs.current_tab = Global.projects.find(previous_project)
	_is_saving_all = false


## Asks for a path and saves the file there, without changing the path of the opened file.
func show_save_copy_dialog() -> void:
	if not is_instance_valid(_copy_dialog):
		_copy_dialog = FileDialog.new()
		_copy_dialog.title = "Save a copy"
		_copy_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		_copy_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_copy_dialog.filters = ["*.pxo ; Pixelorama Project"]
		_copy_dialog.file_selected.connect(save_copy)
		_copy_dialog.visibility_changed.connect(
			func(): Global.dialog_open(_copy_dialog.visible, true)
		)
		add_child(_copy_dialog)
	var project := Global.current_project
	_copy_dialog.use_native_dialog = Global.use_native_file_dialogs
	_copy_dialog.current_dir = project.export_profile.directory_path
	_copy_dialog.current_file = tr("%s copy") % project.name.validate_filename() + ".pxo"
	_copy_dialog.popup_centered_clamped(Vector2i(800, 500))


func save_copy(path: String) -> void:
	if path.get_extension().to_lower() != "pxo":
		path += ".pxo"
	# Autosaving does not change anything of the project itself.
	if OpenSave.save_pxo_file(path, true):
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
	var copy := Global.current_project
	if copy == project:
		return
	copy.backup_path = ""
	copy.export_profile.directory_path = project.export_profile.directory_path
	copy.name = tr("%s copy") % project.name
	copy.has_changed = true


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
