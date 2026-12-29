# layouts as files
func n(k): return top.ui_elements.filter(func(e): return e.name == k)[0]
var ui; var top; var lc; var dir = OS.get_user_data_dir()
func item(m, text): for i in m.item_count: if m.get_item_text(i) == text: return i
func write(text, file = "damaged.pxlayout"): var f = FileAccess.open(dir.path_join(file), FileAccess.WRITE); f.store_string(text); f.close(); return dir.path_join(file)
func names(): return Global.layouts.map(func(l): return l.resource_path.get_file())
func _ready():
	await start(); top = Global.top_menu_container; ui = top.main_ui; lc = top.layout_commands; await fresh(); var first = top.selected_layout; var m = top.layouts_submenu; var count = Global.layouts.size()
	ok("items at the end", m.get_item_text(m.item_count - 2) == "Export..." and m.get_item_text(m.item_count - 1) == "Import..." and m.is_item_separator(m.item_count - 3)); ok("reset item", m.get_item_text(count + 3) == tr("Reset %s") % ui.layout.resource_path.get_file().get_basename())
	top.zen_mode = true; m.about_to_popup.emit(); ok("not in zen mode", m.is_item_disabled(m.item_count - 2)); top.zen_mode = false; m.about_to_popup.emit(); ok("on again", not m.is_item_disabled(m.item_count - 2))
	var pal = n("Palettes"); var cp = n("Color Picker"); var screen = DisplayServer.screen_get_usable_rect(get_window().current_screen)
	ui.set_window_locked([pal], true); ui.set_size_locked([pal], true); ui.set_control_hidden(n("Brush size"), true); ui.make_floating(cp, screen.position + Vector2i(60, 60)); await w(8)
	var path = dir.path_join("My layout.pxlayout"); lc.export_file(path); var text = FileAccess.get_file_as_string(path); var data = JSON.parse_string(text); ok("json", data is Dictionary and data.version == 1 and data.windows.any(func(x): return x.name == "Color Picker")); ok("nothing about the user", not text.contains("user://") and not text.contains(OS.get_environment("USERNAME")) and not text.contains("/"))
	lc.export_file(dir.path_join("No extension")); ok("extension", FileAccess.file_exists(dir.path_join("No extension.pxlayout")))
	# back
	top.set_layout(first); ui.layout.reset(); ui.restore_windows(); await w(8); ok("before", not ui.is_window_locked(pal) and ui.get_floating_window(cp) == null)
	lc.import_file(path); await w(8); ok("added and used", names().size() == count + 1 and ui.layout.resource_path.get_file() == "My layout.tres" and m.is_item_checked(top.selected_layout) and m.get_item_text(top.selected_layout) == "My layout")
	ok("everything is there", ui.is_window_locked(pal) and ui.is_size_locked(pal) and ui.is_control_hidden(n("Brush size")) and ui.get_floating_window(cp) != null); ok("the same again", LayoutFiles.to_text(ui.layout) == text); ok("saved", FileAccess.file_exists("user://layouts/My layout.tres") and ui.layout.save_on_change)
	lc.import_file(path); await w(5); lc.import_file(path); await w(5); ok("numbers %s" % [names()], "My layout (2).tres" in names() and "My layout (3).tres" in names()); ok("no reset", m.is_item_disabled(Global.layouts.size() + 3))
	# not valid: a reason and no changes
	var good = {"format": "Pixelodge layout", "version": 1, "panels": {"split": "horizontal", "percent": .3, "first": {"tabs": ["Tools"]}, "second": {"tabs": ["Main Canvas"]}}}; var bad = {"empty": "", "text": "abc", "cut": text.left(400), "list": "[1]", "number": "3", "binary": "\u0001\u0002{", "deep": "[".repeat(3000)}
	var add = func(k, change): var g = good.duplicate(true); change.call(g); bad[k] = JSON.stringify(g)
	add.call("format", func(g): g.format = "x"); add.call("version", func(g): g.version = "1"); add.call("newer", func(g): g.version = 2); add.call("no panels", func(g): g.erase("panels")); add.call("percent", func(g): g.panels.percent = 7); add.call("no percent", func(g): g.panels.erase("percent")); add.call("direction", func(g): g.panels.split = "up"); add.call("no second", func(g): g.panels.erase("second")); add.call("twice", func(g): g.panels.first.tabs = ["Main Canvas"]); add.call("tab", func(g): g.panels.first.tabs = [3]); add.call("tabs", func(g): g.panels.first.tabs = "Tools"); add.call("unknown only", func(g): g.panels = {"tabs": ["Nonsense"]})
	add.call("hidden", func(g): g.hidden = {"a": 1}); add.call("windows", func(g): g.windows = "a"); add.call("window", func(g): g.windows = [{"name": "Tools", "position": [1], "size": [3, 4]}]); add.call("window size", func(g): g.windows = [{"name": "Tools", "position": [1, 1], "size": [-3, 4]}]); add.call("window twice", func(g): g.windows = [{"name": "Tools", "position": [1, 1]}, {"name": "Tools", "position": [1, 1]}]); add.call("size lock", func(g): g.size_locks = {"Tools": "big"}); add.call("huge", func(g): g.size_locks = {"Tools": [1e30, 4]}); add.call("window locks", func(g): g.window_locks = 4)
	var state = [names(), top.selected_layout, LayoutFiles.to_text(ui.layout), DirAccess.get_files_at("user://layouts")]
	for k in bad: lc.import_file(write(bad[k])); await w(1); ok("%s: %s" % [k, Global.error_dialog.dialog_text.split("\n")[-1]], Global.error_dialog.visible and tr("The layout %s could not be imported.") % "damaged.pxlayout" in Global.error_dialog.dialog_text and [names(), top.selected_layout, LayoutFiles.to_text(ui.layout), DirAccess.get_files_at("user://layouts")] == state); Global.error_dialog.hide()
	lc.import_file(dir.path_join("missing.pxlayout")); await w(1); ok("missing file", Global.error_dialog.visible and names() == state[0]); Global.error_dialog.hide(); await w(2); Global.dialog_open(false)
	ok("japanese reasons", ["The file is damaged, or it is not a layout file.", "The file has been created by a newer version.", "The file does not contain any panel."].all(func(x): return tr(x) != x))
	# unknown and missing panels, windows outside of the screens
	var g = good.duplicate(true); g.panels.first.tabs.append("Nonsense"); g.panels = {"split": "vertical", "percent": .9, "first": g.panels, "second": {"tabs": ["Gone"]}}; g.hidden = ["Gone", "Main Canvas"]; g.window_locks = ["Gone", "Tools"]; g.size_locks = {"Gone": [3, 3], "Main Canvas": [100, 100]}; g.windows = [{"name": "Tools", "position": [90000, -90000], "size": [300, 9000]}, {"name": "Gone", "position": [1, 1], "size": [300, 300]}]
	lc.import_file(write(JSON.stringify(g), "Parts.pxlayout")); await w(10); var l = ui.layout; ok("used", l.resource_path.get_file() == "Parts.tres" and not Global.error_dialog.visible); ok("unknown ones are ignored", not "Gone" in l.get_names() and not l.window_locks.has("Gone") and l.window_locks.has("Tools") and l.size_locks.is_empty()); ok("canvas is shown", n("Main Canvas").is_visible_in_tree())
	ok("all panels", top.ui_elements.all(func(e): return String(e.name) in l.get_names())); ok("missing ones are hidden", ui.is_control_hidden(pal) and ui.is_control_hidden(cp)); ok("toolbars are shown", not ui.is_control_hidden(n("Main toolbar")))
	var tw = ui.get_floating_window(n("Tools")); ok("window is on a screen %s" % [Rect2i(tw.position, tw.size)], tw != null and range(DisplayServer.get_screen_count()).any(func(i): return DisplayServer.screen_get_usable_rect(i).encloses(Rect2i(tw.position, tw.size))))
	ui.set_control_hidden(pal, false); ui.set_control_hidden(cp, false); await w(6); ok("can be shown", pal.is_visible_in_tree() and cp.is_visible_in_tree() and not "Palettes" in l.get_leaf_for_node(n("Main Canvas")).names)
	# without the canvas
	lc.import_file(write(JSON.stringify({"format": "Pixelodge layout", "version": 1, "panels": {"tabs": ["Tools"]}}), "No canvas.pxlayout")); await w(8); ok("canvas is added", n("Main Canvas").is_visible_in_tree() and n("Main Canvas").size.x > 200 and n("Tools").is_visible_in_tree()); await shot("nocanvas")
	# deleting still works
	var last = ui.layout.resource_path; top._on_delete_layout_confirmation_confirmed(); await w(3); ok("deleted", not FileAccess.file_exists(last) and not last.get_file() in names())
	top.layout_name_line_edit.text = "Added"; top.layout_from_option_button.select(0); top._on_add_layout_confirmation_confirmed(); await w(3); ok("adding", ui.layout.resource_path == "user://layouts/Added.tres" and FileAccess.file_exists("user://layouts/Added.tres"))
	for k in names(): if not k in ["Default.tres", "EDGE3.tres", "Tallscreen.tres"]: DirAccess.remove_absolute("user://layouts/" + k)
	Global.layouts = Global.layouts.filter(func(x): return x.resource_path.get_file() in ["Default.tres", "EDGE3.tres", "Tallscreen.tres"]); top.populate_layouts_submenu(); top.set_layout(first); await w(4)
	for k in ["My layout", "No extension", "damaged", "Parts", "No canvas"]: DirAccess.remove_absolute(dir.path_join(k + ".pxlayout"))
	done()
