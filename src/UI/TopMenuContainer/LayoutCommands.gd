class_name LayoutCommands
extends Node
## Adds layouts of the panels, and exports and imports them as files.

var _top_menu: TopMenuContainer
var _export_id := -1
var _import_id := -1
var _export_dialog: FileDialog:
	get:
		if not is_instance_valid(_export_dialog):
			_export_dialog = _create_file_dialog(FileDialog.FILE_MODE_SAVE_FILE)
			_export_dialog.title = "Export layout"
			_export_dialog.file_selected.connect(export_file)
		return _export_dialog
var _import_dialog: FileDialog:
	get:
		if not is_instance_valid(_import_dialog):
			_import_dialog = _create_file_dialog(FileDialog.FILE_MODE_OPEN_FILE)
			_import_dialog.title = "Import layout"
			_import_dialog.file_selected.connect(import_file)
		return _import_dialog


func _init(top_menu: TopMenuContainer) -> void:
	_top_menu = top_menu


## Adds the items to the end of the menu of the layouts.
func add_items(menu: PopupMenu) -> void:
	menu.add_separator()
	menu.add_item("Export...")
	_export_id = menu.get_item_id(menu.item_count - 1)
	menu.add_item("Import...")
	_import_id = menu.get_item_id(menu.item_count - 1)
	if not menu.id_pressed.is_connected(_on_id_pressed):
		menu.id_pressed.connect(_on_id_pressed)
		# The panels are only hidden for a while in this mode.
		menu.about_to_popup.connect(
			func(): menu.set_item_disabled(menu.get_item_index(_export_id), _top_menu.zen_mode)
		)


func open_export_dialog() -> void:
	var layout := _top_menu.main_ui.layout
	var file_name := _get_name(layout) + "." + LayoutFiles.EXTENSION
	if OS.has_feature("web"):
		var bytes := LayoutFiles.to_text(layout).to_utf8_buffer()
		JavaScriptBridge.download_buffer(bytes, file_name, "application/json")
		return
	_export_dialog.current_file = file_name
	_export_dialog.popup_centered_clamped(Vector2i(640, 480))


func export_file(path: String) -> void:
	if path.get_extension().to_lower() != LayoutFiles.EXTENSION:
		path += "." + LayoutFiles.EXTENSION
		# The dialog did not ask about overwriting it, because it had another name.
		if FileAccess.file_exists(path):
			Global.popup_error(tr("The file %s already exists.") % path.get_file())
			return
	var file := FileAccess.open(path, FileAccess.WRITE)
	var error := FileAccess.get_open_error()
	if file:
		file.store_string(LayoutFiles.to_text(_top_menu.main_ui.layout))
		error = file.get_error()
	if error != OK:
		_show_save_error(error)


## Adds the layout of the file to the list, and uses it. Nothing changes if it is not valid.
func import_file(path: String) -> void:
	var panel_names := PackedStringArray()
	for panel in _top_menu.ui_elements:
		if is_instance_valid(panel):
			panel_names.append(panel.name)
	var result := LayoutFiles.load_file(path, panel_names)
	if not result.error.is_empty():
		var text := tr("The layout %s could not be imported.") % path.get_file()
		Global.popup_error(text + "\n" + tr(result.error))
		return
	var layout := result.layout
	MissingPanels.add_to_layout(layout)
	var toolbar_names := _top_menu.main_ui.toolbar_names
	LayoutFiles.add_missing_panels(
		layout,
		Global.default_layouts[0],
		Array(panel_names).filter(func(n: String): return n not in toolbar_names),
		DockedToolbars.CANVAS_PANEL
	)
	_top_menu.docked_toolbars.add_to_layout(layout)
	LayoutFiles.move_windows_inside(layout, _get_screen_areas())
	var layout_name := path.get_file().get_basename().validate_filename().strip_edges()
	if layout_name.is_empty():
		layout_name = "Layout"
	var used_names := PackedStringArray(Global.layouts.map(_get_name))
	for file_name in DirAccess.get_files_at(Global.LAYOUT_DIR):
		used_names.append(file_name.get_basename())
	add_layout(layout, LayoutFiles.get_unused_name(layout_name, used_names))


## Saves a new layout, adds it to the list and uses it.
func add_layout(layout: DockableLayout, layout_name: String) -> void:
	var path := Global.LAYOUT_DIR.path_join(layout_name + ".tres")
	layout.resource_name = layout_name
	var error := ResourceSaver.save(layout, path)
	if error != OK:
		_show_save_error(error)
		return
	layout.take_over_path(path)
	Global.layouts.append(layout)
	# Save the layout every time it changes
	layout.save_on_change = true
	Global.layouts.sort_custom(
		func(a: DockableLayout, b: DockableLayout):
			return a.resource_path.get_file() < b.resource_path.get_file()
	)
	_top_menu.populate_layouts_submenu()
	_top_menu.set_layout(Global.layouts.find(layout))


func delete_layout_file(file_name: String) -> void:
	var dir := DirAccess.open(Global.LAYOUT_DIR)
	if is_instance_valid(dir):
		dir.remove(Global.LAYOUT_DIR.path_join(file_name))


func _get_name(layout: DockableLayout) -> String:
	return layout.resource_path.get_file().get_basename()


## Returns where the windows of the panels can be. The first one is the screen of the main window.
func _get_screen_areas() -> Array[Rect2i]:
	if not FloatingWindow.can_be_native():
		return [Rect2i(_top_menu.get_viewport_rect())]
	var current := _top_menu.get_window().current_screen
	var areas: Array[Rect2i] = [DisplayServer.screen_get_usable_rect(current)]
	for i in DisplayServer.get_screen_count():
		if i != current:
			areas.append(DisplayServer.screen_get_usable_rect(i))
	return areas


func _show_save_error(error: Error) -> void:
	Global.popup_error(tr("File failed to save. Error code %s (%s)") % [error, error_string(error)])


func _create_file_dialog(mode: FileDialog.FileMode) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = ["*.%s;Pixelodge layout" % LayoutFiles.EXTENSION]
	# The other dialog cannot open files of the user in a browser.
	dialog.use_native_dialog = Global.use_native_file_dialogs or OS.has_feature("web")
	dialog.add_to_group(&"FileDialogs")
	dialog.visibility_changed.connect(func(): Global.dialog_open(dialog.visible))
	_top_menu.add_child(dialog)  # Only children of controls get their theme.
	return dialog


func _on_id_pressed(id: int) -> void:
	if id == _export_id:
		open_export_dialog()
	elif id == _import_id:
		_import_dialog.popup_centered_clamped(Vector2i(640, 480))
