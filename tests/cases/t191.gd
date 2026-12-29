func raw(path, folder = ""):
	var z = ZIPReader.new(); z.open(path); var s = z.read_file(folder + "data.json").get_string_from_utf8(); z.close(); return s
func reopen(path):
	await fresh(); OpenSave.open_pxo_file(path); await w(5); return Global.current_project
func dir(pr): return pr.export_profile.directory_path
# Writes the folder into the file, like the versions before did.
func make_old(path, folder):
	var z = ZIPReader.new(); z.open(path); var data = {}
	for f in z.get_files(): data[f] = z.read_file(f)
	z.close(); var j = JSON.parse_string(data["data.json"].get_string_from_utf8()); j.export_profile["directory_path"] = var_to_str(folder); data["data.json"] = JSON.stringify(j).to_utf8_buffer()
	var p = ZIPPacker.new(); p.open(path)
	for f in data: p.start_file(f); p.write_file(data[f]); p.close_file()
	p.close()
func _ready():
	await start(); var U = ProjectSettings.globalize_path("user://"); var a = U.path_join("secret_a"); var b = U.path_join("secret_b"); var h = U.path_join("home")
	for d in [a, b, h]: DirAccess.make_dir_recursive_absolute(d)
	var path = h.path_join("one.pxo"); var pr = await fresh(); pr.export_profile.directory_path = a; pr.export_profile.file_format = Export.FileFormat.GIF
	ok("save", OpenSave.save_pxo_file(path, false)); ok("not in the file", not "secret" in raw(path) and not "directory_path" in raw(path)); ok("still set after saving", dir(pr) == a)
	Global.config_cache.set_value("data", "current_dir", b)
	var q = await reopen(path); ok("same folder after reopening " + dir(q), q != pr and dir(q) == a); ok("the other settings stay in the file", q.export_profile.file_format == Export.FileFormat.GIF)
	var c = ConfigFile.new(); c.load(Global.CONFIG_PATH); ok("stored on the disk", a in str(c.get_value("data", "export_folders", {})))
	# another computer
	Global.config_cache.erase_section_key("data", "export_folders"); q = await reopen(path); ok("unknown file: its own folder " + dir(q), dir(q) == h)
	# files of older versions
	make_old(path, a); ok("old file has it", "secret_a" in raw(path)); q = await reopen(path); ok("old file: folder is read", dir(q) == a)
	ok("save old", OpenSave.save_pxo_file(path, false)); ok("gone after saving", not "secret" in raw(path)); q = await reopen(path); ok("old file: remembered", dir(q) == a)
	make_old(path, b); q = await reopen(path); ok("folder of an older version is newer than the settings", dir(q) == b)
	# exporting without saving
	OpenSave.save_pxo_file(path, false); q.export_profile.directory_path = a; q.export_profile.file_format = Export.FileFormat.PNG; q.export_profile.file_name = "pic"; Export.cache_blended_frames(q); Export.process_data(q); await Export.export_processed_images(true, Global.control.find_child("ExportDialog", true, false), q); await w(5)
	ok("exported", DirAccess.get_files_at(a).size() > 0); q = await reopen(path); ok("export is remembered without saving " + dir(q), dir(q) == a)
	# a folder that is gone
	q.export_profile.directory_path = b; OpenSave.save_pxo_file(path, false); DirAccess.remove_absolute(b); q = await reopen(path); ok("missing folder: folder of the file", dir(q) == h); DirAccess.make_dir_absolute(b)
	# several images in one file
	q.export_profile.directory_path = a; var s = q.file.create_asset(); s.export_profile.directory_path = b; var dup = q.file.duplicate_asset(s); ok("copied image keeps the folder", dir(dup) == b)
	OpenSave.save_pxo_file(path, false); ok("additional image", not "secret" in raw(path, "assets/1/") and raw(path, "assets/1/") != ""); q = await reopen(path); ok("folders of the images %s" % [q.file.assets.map(dir)], q.file.assets.map(dir) == [a, b, b])
	# backups and copies
	OpenSave._on_Autosave_timeout(); ok("not in the backup", not "secret" in raw(q.backup_path)); var backup = q.backup_path; q = await reopen(backup); ok("backup keeps the folder", dir(q) == a)
	Global.top_menu_container.find_children("*", "FileCommands", true, false)[0].duplicate_file(); await w(5); var d = Global.current_project; ok("duplicate keeps the folder", d != q and dir(d) == a); ok("temporary file is forgotten", not "pixelodge_copy" in str(Global.config_cache.get_value("data", "export_folders")))
	for i in 520: ExportFolders.remember("C:/x/%s.pxo" % i, q.file.assets) if i > 515 or i % 40 == 0 else Global.config_cache.get_value("data", "export_folders").set("C:/x/%s.pxo" % i, PackedStringArray())
	ExportFolders.remember(path, q.file.assets); var all = Global.config_cache.get_value("data", "export_folders"); ok("limit %s" % all.size(), all.size() == 500 and all.keys()[-1].ends_with("one.pxo"))
	done()
