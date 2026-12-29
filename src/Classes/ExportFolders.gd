class_name ExportFolders
extends RefCounted
## Remembers the last export folders of the pxo files in the settings of this computer.
## They are not part of the files, since they can contain the name of the user.

const SECTION := "data"
const KEY := "export_folders"
## The folders of the files that were not used for the longest time are forgotten.
const MAX_FILES := 500


## Stores the folder of every image asset in [param assets] for the file in [param path].
static func remember(path: String, assets: Array[Project]) -> void:
	var folders := PackedStringArray()
	for asset in assets:
		folders.append(asset.export_profile.directory_path)
	var files := _get_files()
	var key := _get_key(path)
	var has_changed: bool = files.get(key) != folders
	files.erase(key)
	files[key] = folders
	while files.size() > MAX_FILES:
		files.erase(files.keys()[0])
	Global.config_cache.set_value(SECTION, KEY, files)
	if has_changed:
		Global.config_cache.save(Global.CONFIG_PATH)


static func forget(path: String) -> void:
	var files := _get_files()
	if files.erase(_get_key(path)):
		Global.config_cache.set_value(SECTION, KEY, files)
		Global.config_cache.save(Global.CONFIG_PATH)


## Sets the export folders of the [param assets] that have none. This is the case for all files,
## except for those that have been saved by a version that stored the folder inside of them.
static func restore(path: String, assets: Array[Project]) -> void:
	var folders: PackedStringArray = _get_files().get(_get_key(path), PackedStringArray())
	for i in assets.size():
		var profile := assets[i].export_profile
		if not profile.directory_path.is_empty():
			continue
		var folder := folders[i] if i < folders.size() else ""
		if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
			folder = path.get_base_dir()
		profile.directory_path = folder


static func _get_files() -> Dictionary:
	return Global.config_cache.get_value(SECTION, KEY, {})


static func _get_key(path: String) -> String:
	return ProjectSettings.globalize_path(path).simplify_path()
