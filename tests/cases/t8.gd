func _ready():
	await start()
	var t = Global.top_menu_container; var fc = t.file_commands
	var R = Color.RED; var dir = OS.get_user_data_dir() + "/t8"; DirAccess.make_dir_recursive_absolute(dir)
	ok("no path", FileCommands.get_file_path() == ""); t._update_file_path_items(); ok("disabled", t.file_menu.is_item_disabled(t.file_menu.get_item_index(Global.FileMenu.COPY_PATH)))
	var pr = await fresh(); paint(dots({Vector2i(1,1): R})); pr.has_changed = true
	fc.save_copy(dir + "/copy"); await w(3); ok("copy saved", FileAccess.file_exists(dir + "/copy.pxo") and pr.save_path == "" and pr.has_changed)
	Global.control.save_project(dir + "/a.pxo", pr); await w(); ok("saved", pr.save_path == dir + "/a.pxo" and not pr.has_changed)
	fc.copy_path(); ok("path %s" % DisplayServer.clipboard_get(), DisplayServer.clipboard_get().ends_with("a.pxo"))
	var recents = t.recent_projects.size()
	await p(t.file_menu, "Duplicate"); var c = Global.current_project; ok("dup %s" % c.name, c != pr and c.save_path == "" and c.has_changed and c.backup_path == "" and at(1,1) == R and pr.save_path != ""); ok("recents", t.recent_projects.size() == recents)
	paint(dots({Vector2i(2,2): R})); pr.has_changed = true
	c.save_path = dir + "/b.pxo"
	await fc.save_all(); ok("save all", FileAccess.file_exists(dir + "/b.pxo") and not pr.has_changed and not c.has_changed and pr.save_path.ends_with("a.pxo") and pr.name == "a" and Global.current_project == c)
	# a file without a path asks for it
	var n = await fresh(); n.has_changed = true; Global.use_native_file_dialogs = false; fc.save_all(); await w(5); var sd = Global.control.save_sprite_dialog; ok("asks", sd.visible); sd.hide(); sd.file_selected.emit(dir + "/c.pxo"); await w(5); ok("saved new", n.save_path.ends_with("c.pxo") and not n.has_changed and not fc._is_saving_all)
	n.has_changed = true; await p(t.file_menu, "Close all"); ok("confirm", fc._close_dialog.visible and fc._close_dialog.dialog_text.contains("c")); await shot("closeall"); fc._close_dialog.hide(); ok("kept", Global.projects.size() == 4)
	fc._close_dialog.confirmed.emit(); await w(5); ok("closed %s %s" % [Global.projects.size(), Global.tabs.tab_count], Global.projects.size() == 1 and Global.tabs.tab_count == 1 and Global.current_project.is_empty())
	await key("Ctrl+Alt+S"); await w(5); ok("copy key", fc._copy_dialog != null and fc._copy_dialog.visible); fc._copy_dialog.hide()
	Global.canvas.queue_redraw(); await key("Shift+N"); ok("usable", Global.current_project.layers.size() == 2)
	done()
