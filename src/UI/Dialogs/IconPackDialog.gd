class_name IconPackDialog
extends AcceptDialog
## Installs and creates an [IconPack].

enum FileAction { INSTALL, CREATE, OPEN_FOLDER, SAVE }

const FILE_FILTER := "*.pxiconpack,*.zip ; Icon pack"

var info_label := Label.new()
var reload_button := Button.new()
var save_button := Button.new()
var reset_button := Button.new()
var file_dialog := FileDialog.new()

var _file_action := FileAction.INSTALL


func _init() -> void:
	title = "Icon pack"
	ok_button_text = "Close"
	var container := VBoxContainer.new()
	add_child(container)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	info_label.custom_minimum_size = Vector2(380, 110)
	container.add_child(info_label)
	container.add_child(
		_create_button("Install an icon pack...", _show_file_dialog.bind(FileAction.INSTALL))
	)
	reset_button = _create_button("Use the standard icons", _reset)
	container.add_child(reset_button)
	container.add_child(HSeparator.new())
	container.add_child(
		_create_button(
			"Create a folder with the standard icons...", _show_file_dialog.bind(FileAction.CREATE)
		)
	)
	container.add_child(
		_create_button(
			"Use the icons in a folder...", _show_file_dialog.bind(FileAction.OPEN_FOLDER)
		)
	)
	reload_button = _create_button("Load the folder again", _reload)
	container.add_child(reload_button)
	save_button = _create_button(
		"Save the folder as icon pack...", _show_file_dialog.bind(FileAction.SAVE)
	)
	container.add_child(save_button)
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.file_selected.connect(run_file_action)
	file_dialog.dir_selected.connect(run_file_action)
	add_child(file_dialog)
	visibility_changed.connect(func(): Global.dialog_open(visible))


func open() -> void:
	update_info()
	popup_centered_clamped(Vector2i(400, 0))


func update_info() -> void:
	var pack := IconPack.current
	var folder := _get_folder()
	reset_button.disabled = pack == null
	reload_button.disabled = folder.is_empty()
	save_button.disabled = folder.is_empty() or pack == null or pack.images.is_empty()
	if pack == null:
		info_label.text = tr("The standard icons are in use.")
		return
	var lines := PackedStringArray(["%s %s" % [pack.name, pack.version]])
	if not pack.author.is_empty():
		lines.append(tr("Author: %s") % pack.author)
	if not pack.note.is_empty():
		lines.append(pack.note)
	lines.append(tr("Changed icons: %s") % pack.images.size())
	if not folder.is_empty():
		lines.append(tr("Folder: %s") % folder)
	info_label.text = "\n".join(lines)


func run_file_action(path: String, action := _file_action) -> void:
	var is_ok := true
	match action:
		FileAction.INSTALL, FileAction.OPEN_FOLDER:
			is_ok = IconPack.use(path)
		FileAction.CREATE:
			is_ok = IconPack.create_folder(path) == OK and IconPack.use(path)
		FileAction.SAVE:
			is_ok = IconPack.current.save(path) == OK
	if not is_ok:
		if action == FileAction.INSTALL or action == FileAction.OPEN_FOLDER:
			Global.popup_error(tr("This is not an icon pack."))
		else:
			Global.popup_error(tr("The icon pack could not be saved."))
	update_info()


func _create_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button


func _get_folder() -> String:
	return Global.config_cache.get_value(IconPack.CONFIG_SECTION, "folder", "")


func _show_file_dialog(action: FileAction) -> void:
	_file_action = action
	file_dialog.use_native_dialog = Global.use_native_file_dialogs
	file_dialog.filters = []
	match action:
		FileAction.INSTALL:
			file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
			file_dialog.filters = [FILE_FILTER]
		FileAction.SAVE:
			file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
			file_dialog.filters = ["*.pxiconpack ; Icon pack"]
			file_dialog.current_file = _get_folder().get_file() + ".pxiconpack"
		_:
			file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	file_dialog.popup_centered_clamped(Vector2i(800, 500))


func _reset() -> void:
	IconPack.reset()
	update_info()


func _reload() -> void:
	run_file_action(_get_folder(), FileAction.OPEN_FOLDER)
