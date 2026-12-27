class_name Edge3KeysMenu
extends MenuButton
## Imports and exports the shortcut profiles as files of EDGE3.

## Emitted after the profile has been added to [member Keychain.profiles].
signal profile_imported(profile: ShortcutProfile)

enum { IMPORT, EXPORT }

var _file_dialog := FileDialog.new()
var _message_dialog := AcceptDialog.new()


func _init() -> void:
	text = "EDGE3"
	flat = false
	tooltip_text = "Import or export the keyboard shortcuts of EDGE3 (.edg3keys)"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	get_popup().add_item("Import .edg3keys...", IMPORT)
	get_popup().add_item("Export .edg3keys...", EXPORT)
	get_popup().id_pressed.connect(_show_file_dialog)
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.edg3keys;EDGE3"])
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)
	_message_dialog.dialog_autowrap = true
	_message_dialog.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_message_dialog)


func import_file(path: String) -> void:
	var data := Edge3KeysFile.parse(FileAccess.get_file_as_string(path))
	if data.is_empty():
		_show_message(tr("The file could not be read."))
		return
	var profile := Edge3KeysFile.create_profile(data, _get_free_name(path))
	profile.resource_path = Keychain.PROFILES_PATH.path_join(profile.name + ".tres")
	if not profile.save():
		_show_message(tr("The profile could not be saved."))
		return
	Keychain.profiles.append(profile)
	profile_imported.emit(profile)
	var message := tr('The shortcuts have been imported as the profile "%s".') % profile.name
	var unsupported := Edge3KeysFile.get_unsupported(data)
	if not unsupported.is_empty():
		message += "\n\n" + tr("These do not exist here, but are kept when exporting again:")
		message += "\n" + ", ".join(unsupported)
	_show_message(message)


func export_file(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_show_message(tr("The file could not be saved."))
		return
	file.store_string(Edge3KeysFile.export_profile(Keychain.selected_profile))


func _show_file_dialog(id: int) -> void:
	_file_dialog.use_native_dialog = Global.use_native_file_dialogs
	_file_dialog.file_mode = (
		FileDialog.FILE_MODE_OPEN_FILE if id == IMPORT else FileDialog.FILE_MODE_SAVE_FILE
	)
	if id == EXPORT:
		_file_dialog.current_file = Keychain.selected_profile.name + ".edg3keys"
	_file_dialog.popup_centered_clamped(Vector2i(640, 480))


func _on_file_selected(path: String) -> void:
	if _file_dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE:
		import_file(path)
	else:
		export_file(path)


func _show_message(message: String) -> void:
	_message_dialog.dialog_text = message
	_message_dialog.popup_centered_clamped(Vector2i(480, 0))


## An imported profile never replaces another one.
func _get_free_name(path: String) -> String:
	var base_name := path.get_file().get_basename()
	var used_names := Keychain.profiles.map(func(profile: ShortcutProfile): return profile.name)
	var free_name := base_name
	var number := 2
	while free_name in used_names:
		free_name = "%s %s" % [base_name, number]
		number += 1
	return free_name
