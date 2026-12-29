func isel(x, y): var p = Global.current_project; return p.selection_map.is_pixel_selected(Vector2i(x, y))
func n():
	var c = 0; var s = Global.current_project.size
	for i in s.x * s.y: c += int(isel(i % s.x, i / s.x))
	return c
func _ready():
	await start()
	Global.use_native_file_dialogs = false
	var m = Global.top_menu_container.select_menu; var f = "user://sel_test.png"
	var pr = await fresh(Vector2i(12, 10)); await sel(Rect2i(3,3,2,2)); pr.selection_map.select_pixel(Vector2i(6,5)); pr.selection_map_changed(); await w()
	await p(m, "Save selection..."); await w(3); var d = m.find_children("*", "FileDialog", true, false)[0]; ok("dialog", d.visible and d.file_mode == FileDialog.FILE_MODE_SAVE_FILE); d.hide(); d.file_selected.emit(ProjectSettings.globalize_path("user://sel_test")); await w()
	ok("file", FileAccess.file_exists(f)); var img = Image.load_from_file(f); ok("content", img.get_size() == Vector2i(12,10) and img.get_pixel(3,3) == Color.WHITE and img.get_pixel(0,0).a == 0 and img.get_pixel(6,5) == Color.WHITE)
	await p(m, "Deselect"); await p(m, "Load selection..."); ok("load mode", d.file_mode == FileDialog.FILE_MODE_OPEN_FILE); d.hide(); d.file_selected.emit(ProjectSettings.globalize_path(f)); await w(); ok("loaded %s" % n(), n() == 5 and isel(6,5))
	await undo(); ok("undo", n() == 0)
	var bw = Image.create(20, 20, false, Image.FORMAT_RGB8); bw.fill_rect(Rect2i(10,8,5,5), Color.WHITE); bw.save_png("user://sel_test2.png"); SelectionCommands.load_selection(pr, ProjectSettings.globalize_path("user://sel_test2.png")); await w(); ok("black and white %s" % n(), n() == 4 and isel(11,9))
	SelectionCommands.load_selection(pr, "user://none.png"); await w(3); ok("missing file keeps", n() == 4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(f)); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://sel_test2.png"))
	done()
