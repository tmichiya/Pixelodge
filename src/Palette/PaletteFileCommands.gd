class_name PaletteFileCommands
extends Node
## Loads palette files into the current file, and exports the current palette.
## Has to be a child of the palette panel, on which palette files can also be dropped.

var _import_dialog: FileDialog:
	get:
		if not is_instance_valid(_import_dialog):
			_import_dialog = _create_file_dialog(FileDialog.FILE_MODE_OPEN_FILE)
			_import_dialog.file_selected.connect(_on_import_file_selected)
		return _import_dialog
var _export_dialog: FileDialog:
	get:
		if not is_instance_valid(_export_dialog):
			_export_dialog = _create_file_dialog(FileDialog.FILE_MODE_SAVE_FILE)
			_export_dialog.file_selected.connect(export_file)
		return _export_dialog
var _is_replacing := false
## The window of the panel, if it is not the main one.
var _floating_window: Window


func _enter_tree() -> void:
	var window := get_window()
	if window != get_tree().root and not window.is_embedded():
		_floating_window = window
		_floating_window.files_dropped.connect(_on_floating_window_files_dropped)


func _exit_tree() -> void:
	if is_instance_valid(_floating_window):
		_floating_window.files_dropped.disconnect(_on_floating_window_files_dropped)
	_floating_window = null


## Prepares a dialog for exporting [param palette].
static func setup_export_dialog(dialog: FileDialog, palette: Palette) -> void:
	dialog.filters = PaletteFiles.get_export_filters()
	dialog.current_file = palette.name.validate_filename()
	# Native dialogs add the extension of the selected type themselves.
	if not dialog.use_native_dialog:
		dialog.current_file += "." + PaletteFiles.DEFAULT_EXTENSION


func open_import_dialog(is_replacing: bool) -> void:
	_is_replacing = is_replacing
	_import_dialog.filters = PaletteFiles.get_import_filters()
	_import_dialog.title = "Load and replace" if is_replacing else "Load and add"
	_popup(_import_dialog)


func open_export_dialog() -> void:
	if not is_instance_valid(Palettes.current_palette):
		return
	if OS.has_feature("web"):
		download()
		return
	setup_export_dialog(_export_dialog, Palettes.current_palette)
	_export_dialog.title = "Export to file"
	_popup(_export_dialog)


## Adds all of the palettes of a file to the current file.
func add_from_file(path: String) -> void:
	var palettes := PaletteFiles.load_file(path)
	if palettes.is_empty():
		Palettes.popup_load_error(path)
		return
	Palettes.add_palettes(palettes, "Load palette")


## Replaces the colors of the current palette, which keeps its name.
func replace_with_file(path: String) -> void:
	var palettes := PaletteFiles.load_file(path)
	if palettes.is_empty() or not is_instance_valid(Palettes.current_palette):
		Palettes.popup_load_error(path)
		return
	Palettes.editor.replace_colors(palettes[0])


## Asks before exporting if the format cannot store everything.
## [param dialog_parent] is the dialog that is open, if there is one.
func export_file(path: String, dialog_parent: Node = get_parent()) -> void:
	var palette := Palettes.current_palette
	var new_path := PaletteFiles.fix_export_path(path)
	var warnings := PackedStringArray()
	for loss in PaletteFiles.get_losses(palette, new_path.get_extension()):
		warnings.append(tr(loss))
	# The file dialog did not ask about overwriting it, because it had another name.
	if new_path != path and FileAccess.file_exists(new_path):
		warnings.append(tr("The file %s will be overwritten.") % new_path.get_file())
	if warnings.is_empty():
		_save(palette, new_path)
		return
	# Another dialog cannot be opened before the last one is closed.
	await get_tree().process_frame
	var dialog := ConfirmationDialog.new()
	dialog.title = "Export to file"
	dialog.ok_button_text = "Export to file"
	dialog.dialog_autowrap = true
	dialog.dialog_text = "\n".join(warnings)
	dialog.confirmed.connect(_save.bind(palette, new_path))
	dialog.visibility_changed.connect(
		func():
			if not dialog.visible:
				Global.dialog_open(dialog_parent is Window)
				dialog.queue_free()
	)
	dialog_parent.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(360, 0))
	Global.dialog_open(true)


## Lets the browser save an image of the palette.
func download() -> void:
	var palette := Palettes.current_palette
	JavaScriptBridge.download_buffer(
		palette.convert_to_image().save_png_to_buffer(), palette.name, "image/png"
	)


## Returns [code]true[/code] if the file has a palette and the mouse is above the panel.
func can_drop_file(path: String) -> bool:
	return _is_supported(path) and is_above_panel(DisplayServer.mouse_get_position())


## The position of the mouse that the viewport knows does not change while dragging a file.
func is_above_panel(screen_position: Vector2i) -> bool:
	var panel: Control = get_parent()
	if not panel.is_visible_in_tree():
		return false
	var window := panel.get_window()
	var point := Vector2(screen_position)
	if window.is_embedded():
		var root := get_tree().root
		point = root.get_final_transform().affine_inverse() * (point - Vector2(root.position))
	point = window.get_final_transform().affine_inverse() * (point - Vector2(window.position))
	return panel.get_global_rect().has_point(point)


func _is_supported(path: String) -> bool:
	var extension := path.get_extension().to_lower()
	return extension in PaletteFiles.PALETTE_EXTENSIONS + PaletteFiles.PROJECT_EXTENSIONS


func _save(palette: Palette, path: String) -> void:
	var error := PaletteFiles.save_file(palette, path)
	if error != OK:
		Global.popup_error(
			tr("File failed to save. Error code %s (%s)") % [error, error_string(error)]
		)


func _create_file_dialog(mode: FileDialog.FileMode) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = Global.use_native_file_dialogs
	dialog.add_to_group(&"FileDialogs")
	dialog.visibility_changed.connect(func(): Global.dialog_open(dialog.visible))
	get_parent().add_child(dialog)  # Only children of controls get their theme.
	return dialog


func _popup(dialog: FileDialog) -> void:
	dialog.popup_centered_clamped(Vector2i(640, 480))


func _on_import_file_selected(path: String) -> void:
	if _is_replacing:
		replace_with_file(path)
	else:
		add_from_file(path)


func _on_floating_window_files_dropped(files: PackedStringArray) -> void:
	for file in files:
		if _is_supported(file):
			add_from_file(file)
		else:
			OpenSave.handle_loading_file(file)
