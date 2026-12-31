# registering the used colors: strokes, other changes, the dialog, the order, protected colors, indexed mode, saving
var pan; var R; var P; var said = []
func c(x): return Color(x)
func cols():
	var p = P.current_palette; var k = p.colors.keys(); k.sort(); var d = {}
	for i in k: d[i] = p.colors[i].color.to_html(p.colors[i].color.a < 1)
	return d
func regs(): var p = P.current_palette; var k = p.colors.keys(); k.sort(); return k.filter(func(i): return p.colors[i].registered_order > 0)
func hist(): return Global.current_project.undo_redo.get_history_count()
func color(x): Tools.assign_color(c(x), MOUSE_BUTTON_LEFT); await w(2)
func tool(x): Tools.assign_tool(x, MOUSE_BUTTON_LEFT); await w(2); Tools.get_tool(1).tool_node.set_brush_size(1)
func line(y): await stroke(1, Vector2i(1, y), Vector2i(3, y)); await w(3)
func dlg(): return R.dialog if is_instance_valid(R.dialog) and R.dialog.visible else null
func idle():
	await w(2)
	for i in 600:
		if not R._is_searching or dlg(): break
		await get_tree().process_frame
	await w(2)
func answer(yes):
	var d = dlg()
	if d == null: ok("a dialog", false); return
	if yes: d.confirmed.emit()
	else: d.canceled.emit()
	await w(6)
func palette(width, height, given):
	var q = Palette.new("reg%s" % Time.get_ticks_usec(), width, height); for i in given: q.colors[i] = Palette.PaletteColor.new(c(given[i]), i)
	P.add_palette(q, "x"); await w(3)
func begin(width, height, given, on = true, indexed = false):
	var pr = await fresh(Vector2i(8, 6), indexed); await palette(width, height, given); pan.lock_grid.button_pressed = true
	if on: pan.register_colors_button.button_pressed = true; await idle()
	said.clear(); await tool("Eraser"); await tool("Pencil"); return pr
func strokes():
	P.editor.is_applied_to_image = false; pan._update_apply_to_image_button()
	var pr = await begin(4, 2, {0: "ff0000", 6: "00ff00"}, false); ok("off at first", not R.is_enabled() and not pan.register_colors_button.button_pressed)
	await color("445566"); await line(1); ok("off: nothing", cols().size() == 2)
	pan.register_colors_button.button_pressed = true; await idle(); var d = dlg(); ok("asks when enabled: %s" % (d.dialog_text if d else ""), d != null and "1" in d.dialog_text and not "%" in d.dialog_text); await shot("rg_dialog"); await answer(false); ok("stays enabled", R.is_enabled() and cols().size() == 2)
	ok("the image changes too", pan.apply_to_image_button.disabled and pan.apply_to_image_button.button_pressed and P.editor.changes_image_colors() and not P.editor.is_applied_to_image)
	var h = hist(); await color("0000ff"); await line(2); ok("row without other colors %s" % cols(), cols() == {0: "ff0000", 6: "00ff00", 8: "0000ff"} and P.current_palette.height == 3); ok("not selected", P.left_selected_color == -1); ok("said %s" % [said], said == [1]); ok("notice", pan.notice.visible and pan.notice.label.text == tr("A new color has been registered")); await shot("rg_notice")
	await line(2); ok("only once", cols().size() == 3); await undo(); ok("nothing more to undo there", cols().size() == 3)
	await undo(); ok("one step back %s" % cols(), cols().size() == 2 and at(2, 2).a == 0 and P.current_palette.height == 2); await redo(); ok("one step forward", cols().size() == 3 and at(2, 2) == Color.BLUE and regs() == [8])
	await color("0000ff80"); await line(3); ok("semi-transparent", "0000ff80" in cols().values()); await color("ff000080"); await line(2); ok("not the mixed color, and not the one below %s" % cols(), cols().size() == 4 and "ff000080" in cols().values())
	await color("445566"); await line(1); ok("used again, although it was not wanted", "445566" in cols().values())
	var n = cols().size(); Tools.assign_tool("Eraser", MOUSE_BUTTON_LEFT); await color("123456"); await line(1); ok("not by the eraser", cols().size() == n - 1 and at(2, 1).a == 0); ok("erased colors go away", not "445566" in cols().values())
	Tools.assign_tool("Bucket", MOUSE_BUTTON_LEFT); await w(2); await color("abcdef"); await stroke(1, Vector2i(6, 5), Vector2i(6, 5)); await w(3); ok("bucket", "abcdef" in cols().values())
	n = cols().size(); for i in 5: Tools.assign_color(Color.from_hsv(i / 5.0, .5, .5), MOUSE_BUTTON_LEFT); await w(1)
	ok("not by choosing colors", cols().size() == n)
	await undo(); pan.register_colors_button.button_pressed = false; await w(3); ok("back to the old setting", not pan.apply_to_image_button.disabled and not pan.apply_to_image_button.button_pressed)
func order():
	await begin(3, 3, {1: "ffffff", 6: "777777"}); var list = ["404040", "0000ff", "ff8080", "800000", "000080", "00ff00"]
	for i in list.size(): await color(list[i]); await line(i % 6)
	ok("by hue, grays last %s" % cols(), cols() == {1: "ffffff", 6: "777777", 3: "800000", 4: "ff8080", 5: "00ff00", 9: "000080", 10: "0000ff", 11: "404040"})
	var S = RegisteredColors.Sort; P.current_palette_select_color(MOUSE_BUTTON_LEFT, 10); pan.palette_grid.selected_indices = PackedInt32Array([9]); await w(2); var h = hist()
	R.set_sort(S.OFF); await w(3); ok("as registered %s" % cols(), [3, 4, 5, 9, 10, 11].map(func(i): return cols()[i]) == list); ok("the selection moves too", P.left_selected_color == 4 and pan.palette_grid.swatches[4].show_left_highlight and not pan.palette_grid.swatches[10].show_left_highlight and Array(pan.palette_grid.selected_indices) == [10]); ok("one step", hist() == h + 1)
	await undo(); ok("undo the order", cols()[3] == "800000" and Global.current_project.file.registered_colors_sort == S.HUE and P.left_selected_color == 10); await redo(); ok("redo", cols()[3] == "404040" and Global.current_project.file.registered_colors_sort == S.OFF)
	R.set_sort(S.LIGHTNESS); await w(3); var l = [3, 4, 5, 9, 10, 11].map(func(i): return c(cols()[i]).ok_hsl_l); var m = l.duplicate(); m.sort(); ok("dark first", l == m)
	R.set_sort(S.SATURATION); await w(3); ok("dull first %s" % cols(), cols()[3] == "404040" and cols()[1] == "ffffff" and cols()[6] == "777777")
	R.set_sort(S.HUE); await w(3); P.editor.edit_color(3, c("0000f0")); P.editor.finish_editing(); await w(3); ok("a changed color belongs to the user", not 3 in regs() and at(2, 3).to_html(false) == "0000f0")
	await color("00ffff"); await line(0); ok("and stays %s" % cols(), cols()[3] == "0000f0" and not "404040" in cols().values() and regs() == [9, 10, 11, 12, 13]); P.editor.arrange([9], 9, 12, PaletteArrangement.Mode.MOVE); await w(3); ok("moved ones too %s" % [regs()], not 9 in regs() and not 12 in regs() and 10 in regs()); ok("both rows %s" % cols(), cols().size() == 8)
func other():
	var pr = await begin(4, 2, {0: "ff0000"}); await color("ff0000"); await line(1); ok("known", cols().size() == 1); var im = dots({Vector2i(1, 1): c("112233"), Vector2i(2, 1): c("445566"), Vector2i(3, 1): Color.RED})
	var h = hist(); var layer = PixelLayer.new(pr); var cl = layer.new_cel_from_image(im); var u = pr.undo_redo; u.create_action("Add Layer"); u.add_do_method(pr.add_layers.bind([layer], [1], [[cl]])); u.add_undo_method(pr.remove_layers.bind([1])); u.add_do_method(Global.undo_or_redo.bind(false)); u.add_undo_method(Global.undo_or_redo.bind(true)); u.commit_action(); await w(6)
	ok("new layer %s" % cols(), cols().size() == 3 and said == [2]); ok("text %s" % pan.notice.label.text, "2" in pan.notice.label.text); await undo(); ok("undone together", cols().size() == 1 and pr.layers.size() == 1); await redo(); ok("redone together", cols().size() == 3 and pr.layers.size() == 2)
	pr.change_cel(0, 1); pr.selected_cels = [[0, 1]]; await w(3)
	var before = {}; pr.serialize_cel_undo_data([cel()] as Array[BaseCel], before); var q = Image.create_empty(8, 6, false, Image.FORMAT_RGBA8)
	for i in 20: q.set_pixel(i % 8, i / 8, Color.from_rgba8(i * 10, 7, 99))
	paint(q); var after = {}; pr.serialize_cel_undo_data([cel()] as Array[BaseCel], after); u.create_action("Draw"); pr.deserialize_cel_undo_data(after, before); u.add_do_method(Global.undo_or_redo.bind(false)); u.add_undo_method(Global.undo_or_redo.bind(true)); u.commit_action(); await w(5)
	ok("asks from 17 colors on: %s" % (dlg().dialog_text if dlg() else ""), dlg() != null and "20" in dlg().dialog_text); var n = cols().size(); await answer(true); ok("20 more, without the 2 old ones", cols().size() == n + 18); await undo(); ok("one step", cols().size() == n)
	await redo(); ok("redone", cols().size() == n + 18); await undo()
	paint(q); await w(2); pr.layers[1].visible = false; pr.known_images.clear(); R.add_missing_colors(); await idle(); ok("hidden layers too", dlg() != null and "20" in dlg().dialog_text); await answer(true); ok("added", cols().size() == n + 20); R.add_missing_colors(); await idle(); ok("none left", dlg() == null and pan.notice.label.text == tr("There are no unregistered colors")); await undo(); ok("one step back", cols().size() == n)
	pan.register_colors_button.button_pressed = false; await w(2); R.add_missing_colors(); await idle(); ok("also while it is off", dlg() != null and not R.is_enabled()); await answer(false); ok("not added", cols().size() == n)
	pan.register_colors_button.button_pressed = true; await idle(); await answer(false); await palette(4, 1, {0: "ff0000"}); await idle(); ok("asks for another palette", dlg() != null); await answer(true); ok("its own colors", cols().size() >= 21); await undo(); await w(3); await undo(); await idle(); ok("not when undoing", dlg() == null)
	var many = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8); for i in 400: many.set_pixel(i % 64, i / 64, Color.from_rgba8(i % 256, i / 256 * 90, 50))
	await fresh(Vector2i(64, 64)); paint(many); R.add_missing_colors(); await idle(); ok("more than 256: %s" % (dlg().dialog_text if dlg() else ""), dlg() != null and dlg().ok_button_text == "Reduce to 256 colors" and "256" in dlg().dialog_text); n = cols().size(); await answer(true); await w(20); ok("reduced", cols().size() > n + 200 and cols().size() <= n + 256)
func kept():
	var pr = await begin(4, 2, {0: "ff0000", 1: "00ff00", 2: "0000ff", 3: "ffffff"}); await color("ff0000"); await line(1); await color("abc123"); await line(2); var i = regs()[0]; var h = hist(); said.clear()
	pan.remove_colors([i]); await w(3); ok("used color stays", cols()[i] == "abc123" and hist() == h and said == [-1]); ok("told: %s" % pan.notice.label.text, pan.notice.label.text == tr("Colors that the image uses can't be removed")); await shot("rg_kept")
	pan.remove_colors([0, 1, i]); await w(3); ok("only the others %s" % cols(), cols() == {0: "ff0000", 2: "0000ff", 3: "ffffff", i: "abc123"}); await undo(); ok("undo", cols().size() == 5)
	P.editor.arrange([3], 3, 0, PaletteArrangement.Mode.COPY); await w(3); ok("not overwritten", cols()[0] == "ff0000"); P.editor.arrange([3], 3, 1, PaletteArrangement.Mode.COPY); await w(3); ok("others are", cols()[1] == "ffffff"); await undo()
	P.current_palette_edit(P.current_palette.name, "", 2, 1); await w(3); ok("not cut off %s" % cols(), "abc123" in cols().values() and "ff0000" in cols().values()); await undo(); var q = Palette.new("new", 4, 1); q.colors[0] = Palette.PaletteColor.new(c("010203"), 0); P.editor.replace_colors(q); await w(3); ok("replaced, but kept %s" % cols(), cols()[0] == "010203" and "abc123" in cols().values() and "ff0000" in cols().values() and cols().size() == 3); await undo()
	pr.layers[0].visible = false; pan.remove_colors([0]); await w(3); ok("hidden layers count", cols().has(0)); pr.layers[0].visible = true
	Tools.assign_tool("Eraser", MOUSE_BUTTON_LEFT); await line(2); pan.remove_colors([i]); await w(3); ok("not used any more", not cols().has(i)); pan.register_colors_button.button_pressed = false; pan.remove_colors([0]); await w(3); ok("off: not protected", not cols().has(0))
func unlocked():
	await begin(4, 2, {0: "ff0000"}); pan.lock_grid.button_pressed = false; await w(2); await pick("00ff00"); ok("no swatch", P.left_selected_color == -1); await line(1); await pick("0000ff"); ok("registered colors do not follow the picker %s" % cols(), cols().values() == ["ff0000", "00ff00"] and at(2, 1) == Color.GREEN); await pick("00ff00"); await pick("ffff00"); ok("also if it is the same color", cols().values() == ["ff0000", "00ff00"])
	pan.palette_grid.swatch_pressed.emit(MOUSE_BUTTON_LEFT, 4); await w(2); ok("chosen", P.left_selected_color == 4); await pick("00ffff"); P.editor.finish_editing(); await w(3); ok("chosen ones do, with the image %s" % cols(), cols()[4] == "00ffff" and at(2, 1).to_html(false) == "00ffff"); pan.lock_grid.button_pressed = true
func indexed():
	var pr = await begin(4, 2, {0: "ff0000", 1: "00ff00"}, true, true); ok("indexed", pr.is_indexed()); var list = ["404040", "0000ff", "800000"]
	for i in 3: await color(list[i]); await line(i); ok("drawn with the new color %s: %s" % [list[i], at(2, i).to_html(false)], at(2, i).to_html(false) == list[i])
	ok("sorted %s" % cols(), cols() == {0: "ff0000", 1: "00ff00", 4: "800000", 5: "0000ff", 6: "404040"})
	var index = func(y): return cel().image.get_palette_index(Vector2i(2, y) - cel().offset)
	ok("numbers %s" % [[0, 1, 2].map(index)], [0, 1, 2].map(index) == [6, 5, 4])
	var look = func():
		cel().image.update_colors_from_indices()
		return [0, 1, 2].map(func(y): return at(2, y).to_html(false))
	ok("same look", look.call() == list); await undo(); ok("undo %s" % cols(), cols().size() == 4 and at(2, 2).a == 0 and [0, 1].map(index) == [5, 4] and look.call().slice(0, 2) == list.slice(0, 2)); await undo(); await undo(); ok("all undone", cols().size() == 2)
	await redo(); await redo(); await redo(); ok("all redone %s" % [[0, 1, 2].map(index)], [0, 1, 2].map(func(y): return at(2, y).to_html(false)) == list and [0, 1, 2].map(index) == [6, 5, 4]); R.set_sort(RegisteredColors.Sort.OFF); await w(3); ok("other order", [0, 1, 2].map(index) == [4, 5, 6] and look.call() == list); await undo(); ok("undone", [0, 1, 2].map(index) == [6, 5, 4] and look.call() == list)
	var n = Tools.get_tool(1).tool_node; await color("fedcba"); n.draw_start(Vector2i(5, 5)); await w(1); n.cancel_tool(); await w(3); ok("cancelled", cols().size() == 5); pan.remove_colors([5]); await w(3); ok("protected", cols().has(5) and look.call() == list)
	var full = {}; for i in 255: full[i] = Color.from_rgba8(i, 1, 2).to_html(false)
	pr = await begin(16, 16, full, true, true); await color("00ff00"); await line(1); ok("no space %s" % pan.notice.label.text, cols().size() == 255 and pan.notice.label.text == tr("There is no space for more colors in indexed mode"))
func saving():
	var pr = await begin(4, 2, {0: "ff0000"}); await color("00ff00"); await line(1); R.set_sort(RegisteredColors.Sort.SATURATION); var path = "user://t214.pxo"; OpenSave.save_pxo_file(path, false, pr); await w(3); var old = cols(); OpenSave.open_pxo_file(path); await w(8)
	ok("saved in the file", Global.current_project != pr and R.is_enabled() and pan.register_colors_button.button_pressed and Global.current_project.file.registered_colors_sort == RegisteredColors.Sort.SATURATION and cols() == old and regs() == [4]); ok("no question", dlg() == null); await fresh(); ok("other files are off", not R.is_enabled() and not pan.register_colors_button.button_pressed)
	ok("copies belong to the user", P.copy_palette(pr.palettes.values()[-1]).colors.values().all(func(x): return x.registered_order == 0)); DirAccess.remove_absolute(path)
func pick(x):
	var cp = Global.control.find_child("Color Picker", true, false); cp._on_color_picker_color_changed(c(x)); await w(2)
func looks():
	var window = get_window().size; get_window().size = Vector2i(1600, 900); await w(6)
	await begin(8, 4, {0: "ff0000"}); var row = pan.register_colors_button.get_parent().get_parent().get_parent(); var ys = row.get_children().filter(func(x): return x.visible).map(func(x): return x.position.y); ok("one row %s" % [ys], ys.max() == ys.min()); get_window().size = window; await w(6); ok("1px", row.get_theme_constant("h_separation") == 1)
	await color("00ff00"); await line(1); var n = pan.notice; var last = pan.palette_grid.swatches[-1].get_global_rect(); ok("4px below %s" % n.get_global_rect(), absf(n.global_position.y - last.end.y - 4) < 1 and absf(n.global_position.x - pan.palette_grid.global_position.x) < 1 and absf(n.size.y - 25) < 0.6); ok("ignores the mouse", n.find_children("*", "Control", true, false).all(func(x): return x.mouse_filter == Control.MOUSE_FILTER_IGNORE)); await shot("rg_row")
	pan.register_colors_menu.about_to_popup.emit(); pan.register_colors_list_button.pressed.emit(); await w(3); await shot("rg_menu"); ok("menu", pan.register_colors_menu.visible and pan.register_colors_menu.is_item_checked(3)); pan.register_colors_menu.hide(); await w(2)
	await palette(8, 40, {0: "ff0000"}); await idle(); if dlg(): await answer(true)
	var sc = pan.palette_grid.get_parent(); var v = sc.scroll_vertical; await color("ff00ff"); await line(2); ok("inside of the panel", n.get_global_rect().end.y <= sc.get_global_rect().end.y + 1 and sc.scroll_vertical == v); await shot("rg_long"); Global.control.main_ui.set_control_hidden(pan, true); await w(4); await color("ffff00"); await line(3); ok("over the canvas", n.visible and n.is_visible_in_tree() and Global.main_viewport.get_global_rect().encloses(n.get_global_rect())); await shot("rg_canvas"); Global.control.main_ui.set_control_hidden(pan, false); await get_tree().create_timer(2.6).timeout; ok("disappears", not n.visible)
func fast():
	var pr = await fresh(Vector2i(1024, 1024)); await palette(8, 4, {0: "ff0000"}); for i in 19: var f = pr.new_empty_frame(); f.cels[0].image.copy_from_custom(Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)); f.cels[0].image.fill(Color.RED); pr.frames.append(f)
	pan.register_colors_button.button_pressed = true; await idle(); await color("00ff00"); var t = Time.get_ticks_usec(); R._register_stroke(pr, PackedColorArray([c("00ff00")]), true); t = Time.get_ticks_usec() - t; print("DBG stroke ms ", t / 1000.0); ok("fast", t < 60000)
	t = Time.get_ticks_usec(); pan.remove_colors([0]); print("DBG protect ms ", (Time.get_ticks_usec() - t) / 1000.0); ok("kept", cols().has(0)); Global.top_menu_container._color_mode_submenu_id_pressed(1); await w(5); if not pr.is_indexed(): return
	t = Time.get_ticks_usec(); R._commit(pr, P.current_palette, PackedColorArray([c("300000")]), PaletteEditor.create_result(P.current_palette), true); t = Time.get_ticks_usec() - t; print("DBG indexed ms, 20 large frames ", t / 1000.0); ok("indexed", t < 3000000)
func _ready():
	await start(); P = Palettes; R = P.registration; pan = Global.control.find_child("Palettes", true, false); R.colors_registered.connect(func(x): said.append(x.size())); R.colors_protected.connect(func(_x): said.append(-1))
	for f in [strokes, order, other, kept, unlocked, indexed, saving, looks, fast]: await f.call()
	done()
