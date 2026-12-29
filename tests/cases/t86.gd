var g; var pan; var P
func cols():
	var d = {}
	for i in Palettes.current_palette.colors: d[i] = Palettes.current_palette.colors[i].color.to_html(false)
	d.sort(); return d
func click(i, btn = MOUSE_BUTTON_LEFT, k = 0):
	var s = g.swatches[i]; g.get_parent().ensure_control_visible(s); await w(2); var pos = s.get_global_rect().get_center()
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = true; Input.parse_input_event(e); await w(1)
	for d in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = btn; e.pressed = d; e.position = pos; e.global_position = pos; e.alt_pressed = k == KEY_ALT; e.ctrl_pressed = k == KEY_CTRL; e.shift_pressed = k == KEY_SHIFT; Input.parse_input_event(e); await w(2)
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = false; Input.parse_input_event(e); await w(1)
	await w(3)
func pick(c): var cp = Global.control.find_child("Color Picker", true, false); cp._on_color_picker_color_changed(c)
func hist(): return Global.current_project.undo_redo.get_current_action()
func newpal(n, cs, wd = 4, ht = 2):
	var p = Palette.new(n, wd, ht); p.is_project_palette = true
	for i in cs: p.colors[i] = Palette.PaletteColor.new(cs[i], i)
	p.name = n; Global.current_project.palettes[n] = p; Palettes.select_palette(n); Palettes.file_palettes_changed.emit(); await w(5); return p
func main(): return Tools.get_assigned_color(MOUSE_BUTTON_LEFT).to_html(false)
func subc(): return Tools.get_assigned_color(MOUSE_BUTTON_RIGHT).to_html(false)
func names(): return ",".join(Global.current_project.palettes.keys())
func tabs():
	var t = pan.palette_tabs; var a = []; for i in t.tab_count: a.append(t.get_tab_title(i))
	return "%s|%s" % [",".join(a), t.get_tab_title(t.current_tab)]
func rclick(c, pos, btn):
	for d in [true, false]: var e = InputEventMouseButton.new(); e.button_index = btn; e.pressed = d; e.position = pos; e.global_position = pos; Input.parse_input_event(e); await w(2)
func reg(n, cs):
	var p = Palette.new(n, 4, 2); for i in cs: p.colors[i] = Palette.PaletteColor.new(cs[i], i)
	Palettes.palettes[n] = p; Palettes.save_palette(p); return p
func edit_zip(path, f):
	var z = ZIPReader.new(); z.open(path); var files = {}; for n in z.get_files(): files[n] = z.read_file(n)
	z.close(); var d = JSON.parse_string(files["data.json"].get_string_from_utf8()); f.call(d); files["data.json"] = JSON.stringify(d).to_utf8_buffer()
	var o = ZIPPacker.new(); o.open(path); for n in files: o.start_file(n); o.write_file(files[n]); o.close_file()
	o.close()
func _ready():
	await start(); pan = Global.control.find_child("Palettes", true, false); g = pan.palette_grid; Tools.picking_color_for = MOUSE_BUTTON_LEFT; var P = Palettes; var E = P.editor; E.is_locked = true; var R = P.palettes_write_path
	var A = reg("regA", {0: Color("ff0000"), 1: Color("00ff00")}); reg("regB", {0: Color("0000ff")}); Global.config_cache.set_value("data", "last_palette", "regA")
	ok("start", P.current_palette.is_project_palette and P.current_palette in Global.current_project.palettes.values())
	var p1 = await fresh(); ok("a new file starts with a copy %s" % tabs(), names() == "regA" and tabs() == "regA|regA" and P.current_palette != A and P.current_palette.is_project_palette and cols() == {0: "ff0000", 1: "00ff00"}); ok("not marked as changed", not p1.has_changed)
	E.add_color(Color("123456"), 1); await w(3); ok("editing changes only the file", names() == "regA" and P.current_palette.colors.size() == 3 and A.colors.size() == 2 and not "123456" in FileAccess.get_file_as_string(R + "/regA.json"))
	var p2 = await fresh(); ok("another file has its own", names() == "regA" and P.current_palette.colors.size() == 2 and p1.palettes["regA"].colors.size() == 3); Global.tabs.current_tab = Global.projects.find(p1); await w(3); ok("back", P.current_palette.colors.size() == 3)
	# tabs
	P.use_registered_palette("regB"); await w(3); ok("called up %s" % tabs(), tabs() == "regA,regB|regB" and cols() == {0: "0000ff"}); await undo(); ok("undo %s" % tabs(), tabs() == "regA|regA" and P.current_palette.colors.size() == 3); await redo(); ok("redo", tabs() == "regA,regB|regB")
	P.use_registered_palette("regB"); ok("not added twice", tabs() == "regA,regB|regB"); P.use_registered_palette("regA"); await w(2); ok("a different palette with this name gets another name %s" % tabs(), tabs() == "regA,regB,regA copy|regA copy" ); await undo()
	var t = pan.palette_tabs; await rclick(t, t.get_global_position() + t.get_tab_rect(0).get_center(), MOUSE_BUTTON_LEFT); ok("click %s" % tabs(), tabs() == "regA,regB|regA" and P.current_palette == p1.palettes["regA"] and P.current_palette.colors.size() == 3); await w(10); await shot("tabs")
	pan.create_palette_dialog.open(P.current_palette); await w(5); ok("create dialog", pan.create_palette_dialog.visible); pan.create_palette_dialog.name_input.text = "neu"; pan.create_palette_dialog._on_CreatePaletteDialog_confirmed(); pan.create_palette_dialog.hide(); await w(3); ok("new %s" % tabs(), tabs() == "regA,neu,regB|neu"); ok("not registered", not P.palettes.has("neu"))
	pan.edit_palette_dialog.open(P.current_palette); await w(5); await shot("editpal"); pan.edit_palette_dialog.name_input.text = "umbenannt"; pan.edit_palette_dialog._on_EditPaletteDialog_confirmed(); pan.edit_palette_dialog.hide(); await w(3); ok("rename %s" % tabs(), tabs() == "regA,umbenannt,regB|umbenannt" and p1.project_current_palette_name == "umbenannt"); await undo(); ok("undo rename", tabs() == "regA,neu,regB|neu"); await redo()
	P.delete_palette(P.current_palette); await w(3); ok("delete %s" % tabs(), tabs() == "regA,regB|regA"); await undo(); ok("undo delete %s" % tabs(), tabs() == "regA,umbenannt,regB|umbenannt"); await redo()
	t._on_menu_id_pressed(PaletteTabs.DUPLICATE); await w(3); ok("duplicate %s" % tabs(), tabs() == "regA,regA copy,regB|regA copy" and P.current_palette.colors.size() == 3); await undo()
	await rclick(t, t.get_global_position() + t.get_tab_rect(1).get_center(), MOUSE_BUTTON_RIGHT); await w(3); ok("right click %s" % tabs(), t._menu.visible and tabs() == "regA,regB|regB"); t._menu.hide(); P.select_palette("regA"); await w(2)
	P.current_palette_edit("regA", "", 2, 1); await w(3); ok("smaller", P.current_palette.colors.size() == 2); await undo(); ok("undo restores the colors", P.current_palette.colors.size() == 3 and P.current_palette.width == 4 and P.current_palette.height == 2)
	# registering
	RegisteredPalettesButton.register_current_palette(); await w(2); ok("registered", P.palettes.has("regA copy") and P.palettes["regA copy"].colors.size() == 3 and FileAccess.file_exists(R + "/regA copy.json") and tabs() == "regA,regB|regA"); await undo(); ok("undo register", not P.palettes.has("regA copy") and not FileAccess.file_exists(R + "/regA copy.json")); await redo(); ok("redo register", FileAccess.file_exists(R + "/regA copy.json"))
	var rb = pan.registered_palettes_button; rb._update_menu(); ok("replace is offered", rb.get_popup().get_item_index(RegisteredPalettesButton.UPDATE) != -1); rb._on_id_pressed(RegisteredPalettesButton.UPDATE); await w(2); ok("replaced", P.palettes["regA"].colors.size() == 3 and "0.2039" in FileAccess.get_file_as_string(R + "/regA.json")); rb._update_menu(); ok("same now", rb.get_popup().get_item_index(RegisteredPalettesButton.UPDATE) == -1); await undo(); ok("undo replace", P.palettes["regA"].colors.size() == 2 and not "0.2039" in FileAccess.get_file_as_string(R + "/regA.json"))
	rb.show_popup(); await w(10); await shot("regmenu"); rb.get_popup().hide()
	DirAccess.remove_absolute(R + "/regB.json"); P.unregister_palette("regB"); await w(2); ok("unregister keeps the file's palette", not P.palettes.has("regB") and p1.palettes.has("regB")); await undo(); ok("undo unregister", P.palettes.has("regB") and FileAccess.file_exists(R + "/regB.json"))
	# sort into a new palette
	pan.sort_submenu.set_item_checked(0, true); pan.sort_pressed(P.SortOptions.REVERSE); await w(3); ok("sort %s" % tabs(), tabs() == "regA,regA copy,regB|regA copy"); await undo(); ok("undo sort", tabs() == "regA,regB|regA")
	# saving
	P.select_palette("regB"); var path = ProjectSettings.globalize_path("user://pal.pxo"); OpenSave.save_pxo_file(path, true, p1); OpenSave.open_pxo_file(path); await w(5); var q = Global.current_project; ok("pxo %s" % tabs(), q != p1 and tabs() == "regA,regB|regB" and q.palettes["regA"].colors.size() == 3)
	edit_zip(path, func(d): d["project_current_palette_name"] = ""); OpenSave.open_pxo_file(path); await w(5); ok("old pxo that used a global palette %s" % tabs(), Global.current_project != q and tabs() == "regA,regB|regA")
	edit_zip(path, func(d): d.erase("palettes"); d.erase("project_current_palette_name")); Global.config_cache.set_value("data", "last_palette", "regB"); OpenSave.open_pxo_file(path); await w(5); ok("old pxo without palettes %s" % tabs(), tabs() == "regB|regB")
	DirAccess.remove_absolute(path); var ep = path.replace(".pxo", ".edg3"); Global.tabs.current_tab = Global.projects.find(p1); await w(3)
	OpenSave.save_project_file(ep, true, p1); OpenSave.handle_loading_file(ep); await w(6); print("DBG edg3 ", tabs(), Global.current_project != p1); ok("edg3", Global.current_project != p1 and "regA" in names() and "regB" in names() and P.current_palette in Global.current_project.palettes.values()); DirAccess.remove_absolute(ep)
	# importing
	Global.tabs.current_tab = Global.projects.find(p1); await w(3); var src = ProjectSettings.globalize_path("user://regA.json"); var sp = Palette.new("x", 4, 2); sp.colors[0] = Palette.PaletteColor.new(Color("abcdef"), 0); sp.save_to_file(src); P.import_palette_from_path(src, true); await w(3); ok("import %s" % tabs(), FileAccess.file_exists(src) and P.palettes.has("regA copy 1") and P.palettes.has("regA") and cols() == {0: "abcdef"}); DirAccess.remove_absolute(src); await undo()
	# several image assets
	var as2 = p1.file.create_asset(); p1.file.set_active_asset(as2); await w(4); ok("shared by the assets %s" % tabs(), tabs() == "regA,regB|regB"); P.current_palette_edit("zwei", "", 4, 2); await w(3); p1.file.set_active_asset(p1); await w(4); ok("renamed in both %s" % tabs(), tabs() == "regA,zwei|zwei")
	# indexed
	Global.config_cache.set_value("data", "last_palette", "regB"); ok("not empty", not p1.is_empty()); var em = await fresh(); ok("empty", em.is_empty())
	var ix = await fresh(Vector2i(8, 6), true); ok("indexed", ix.is_indexed() and names() == "regB"); paint(dots({Vector2i(0, 0): Color("0000ff")})); await w(2); E.is_locked = false; await click(0); pick(Color("ffff00")); E.finish_editing(); await w(3); ok("indexed image follows", cel().image.get_pixel(0 - cel().offset.x, 0 - cel().offset.y).to_html(false) == "ffff00"); E.is_locked = true
	FramePaletteButton.toggle_per_frame_palette(); await w(3); P.delete_palette(P.current_palette); await w(2); ok("one palette stays", names() == "regB")
	var fb = get_tree().get_nodes_in_group("FramePaletteButtons")[0]; fb.set_palette(P.palettes["regA"]); await w(3); ok("frame palette %s" % tabs(), tabs() == "regB,regA|regA" and ix.frames[0].palette == ix.palettes["regA"]); await undo(); ok("undo frame palette %s" % tabs(), tabs() == "regB|regB")
	for n in ["regA", "regB", "regA copy", "regA copy 1"]: P.palettes.erase(n); DirAccess.remove_absolute(R + "/" + n + ".json")
	Global.config_cache.set_value("data", "last_palette", "Default"); done()
