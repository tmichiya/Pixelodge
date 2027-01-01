var U = "user://pf"; var S = OS.get_environment("PALETTE_SAMPLES") + "/" # a.gpl, b.ase and c.edg3pal, which are the same palette
func cols(p): var k = p.colors.keys(); k.sort(); return k.map(func(i): return p.colors[i].color.to_rgba32())
func pos(p): var k = p.colors.keys(); k.sort(); return k
func put(n, b):
	var f = FileAccess.open(U + "/" + n, FileAccess.WRITE); f.store_buffer(b); f.close(); return U + "/" + n
func names(): return Global.current_project.palettes.keys()
func menu(): var d = Global.top_menu_container.main_ui; var m = PopupMenu.new(); add_child(m); var a: Array[Control] = [Global.top_menu_container.palette_panel]; d._fill_menu(m, a); return m
func _ready():
	if not OS.get_environment("PALETTE_SAMPLES"): print("SKIP no palette files"); await start(); done(); return
	await start(); if DirAccess.dir_exists_absolute(U): for q in DirAccess.get_files_at(U): DirAccess.remove_absolute(U + "/" + q)
	DirAccess.make_dir_recursive_absolute(U); var pan = Global.top_menu_container.palette_panel; var fc = pan.file_commands
	var pr = await fresh(Vector2i(8, 8)); await w(5)
	# samples
	var g = PaletteFiles.load_file(S + "a.gpl"); var a = PaletteFiles.load_file(S + "b.ase"); var e = PaletteFiles.load_file(S + "c.edg3pal")
	ok("samples load", g.size() == 1 and a.size() == 1 and e.size() == 1)
	ok("256 colors %s %s %s" % [g[0].colors.size(), a[0].colors.size(), e[0].colors.size()], g[0].colors.size() == 256 and a[0].colors.size() == 256 and e[0].colors.size() == 256)
	ok("same colors", cols(a[0]) == cols(g[0]) and a[0].transparent_index == 0); ok("width", g[0].width == 16 and e[0].width == 16)
	var own = []
	for l in FileAccess.get_file_as_string(S + "a.gpl").split("\n").slice(3):
		var q = l.split(" "); if q.size() == 3: own.append(Color.from_rgba8(int(q[0]), int(q[1]), int(q[2])).to_rgba32())
	ok("order of the file %s" % own.size(), own == cols(g[0]))
	ok("name " + g[0].name + e[0].name, g[0].name == "パレット 1" and e[0].name == "パレット 1")
	var wr = Edge3Writer.new().write_palette_file(e[0]); var orig = FileAccess.get_file_as_bytes(S + "c.edg3pal"); var diff = []
	for i in mini(wr.size(), orig.size()): if wr[i] != orig[i]: diff.append(i)
	ok("same bytes as the sample %s %s %s" % [wr.size(), orig.size(), diff], wr.size() == orig.size() and diff.size() <= 2)
	# write and read
	seed(4); var c = PackedColorArray(); for i in 37: c.append(Color.from_rgba8(randi() % 256, randi() % 256, randi() % 256))
	c[0] = Color.BLACK; c[5] = c[4]; var p = Palettes.fill_imported_palette_with_colors("Té/st", c, "", 10)
	for x in ["gpl", "pal", "json", "edg3pal", "act"]:
		ok("saved " + x, PaletteFiles.save_file(p, U + "/w." + x) == OK); var r = PaletteFiles.load_file(U + "/w." + x)
		ok("read back " + x, r.size() == 1 and cols(r[0]).slice(0, 37) == cols(p) and pos(r[0]).slice(0, 37) == pos(p))
		if x in ["edg3pal", "act"]: ok("filled with black " + x, r[0].colors.size() == 256 and cols(r[0]).slice(37).all(func(v): return v == 255))
		else: ok("count " + x, r[0].colors.size() == 37)
	ok("act size", FileAccess.get_file_as_bytes(U + "/w.act").size() == 768); ok("gpl keeps name", PaletteFiles.load_file(U + "/w.gpl")[0].name == "Té/st" and PaletteFiles.load_file(U + "/w.gpl")[0].width == 10)
	p.colors.erase(3); PaletteFiles.save_file(p, U + "/h.gpl"); ok("empty slot", pos(PaletteFiles.load_file(U + "/h.gpl")[0]) == pos(p))
	p.colors[2].color.a8 = 100; PaletteFiles.save_file(p, U + "/h.edg3pal"); PaletteFiles.save_file(p, U + "/h.json"); ok("alpha kept", PaletteFiles.load_file(U + "/h.edg3pal")[0].colors[2].color.a8 == 100 and PaletteFiles.load_file(U + "/h.json")[0].colors[2].color.a8 == 100)
	ok("losses", PaletteFiles.get_losses(p, "GPL").size() == 1 and PaletteFiles.get_losses(p, "act").size() == 1 and PaletteFiles.get_losses(p, "edg3pal").is_empty() and PaletteFiles.get_losses(g[0], "act").is_empty() and PaletteFiles.get_losses(g[0], "gpl").is_empty())
	var act = FileAccess.get_file_as_bytes(U + "/w.act"); var t = PaletteFiles.load_file(put("t.act", act + PackedByteArray([0, 37, 0, 4])))[0]; ok("act with count", cols(t) == cols(PaletteFiles.load_file(U + "/w.json")[0]) and t.transparent_index == 4)
	t = PaletteFiles.load_file(put("t.act", act + PackedByteArray([0, 0, 255, 255])))[0]; ok("act 256", t.colors.size() == 256 and t.transparent_index == -1)
	ok("gpl crlf, tabs, names", cols(PaletteFiles.load_file(put("r.gpl", "GIMP Palette\r\nName:X\r\nColumns:2\r\n#c\r\n\r\n0 0 0\r\n 30\t36  69\tdark blue\r\n1 2 3 4\r\nabc def ghi jkl\r\n".to_utf8_buffer()))[0]) == [0xff, 0x1e2445ff, 0x010203ff])
	# damaged
	var files = {"gpl": PackedByteArray(FileAccess.get_file_as_bytes(S + "a.gpl")), "ase": FileAccess.get_file_as_bytes(S + "b.ase"), "edg3pal": orig, "act": act, "pal": FileAccess.get_file_as_bytes(U + "/w.pal"), "json": FileAccess.get_file_as_bytes(U + "/w.json")}
	for x in files:
		var n = 0; var cnt = 0
		for k in 60:
			var b = files[x].duplicate(); if k % 2 == 0: b = b.slice(0, randi() % b.size())
			for m in k % 5 + 1: if b.size() > 0: b[randi() % (b.size() if k % 3 else mini(b.size(), 180))] = randi() % 256
			n += PaletteFiles.load_file(put("bad." + x, b)).size(); cnt += 1
		ok("damaged %s %s of %s" % [x, n, cnt], cnt == 60)
	for x in files: ok("empty and text " + x, PaletteFiles.load_file(put("no." + x, PackedByteArray())).is_empty() and PaletteFiles.load_file(put("no." + x, "hello".to_utf8_buffer())).is_empty())
	for s in ['{"colors":[1,{"color":"zz","index":0},{"color":"(1,0,0,1)","index":"a"},{"color":"(1, 0, 0, 1)","index":1}],"width":"x","height":-3}', '[]', '{"colors":3}']: PaletteFiles.load_file(put("j.json", s.to_utf8_buffer()))
	# add, replace, undo
	var before = names(); var sel = Palettes.current_palette; var reg = Palettes.palettes.size()
	fc.add_from_file(S + "c.edg3pal"); await w(); ok("added " + str(names()), names().size() == before.size() + 1 and Palettes.current_palette.name == "パレット 1" and cols(Palettes.current_palette) == cols(e[0]) and Palettes.palettes.size() == reg)
	pr.undo_redo.undo(); await w(); ok("undone", names() == before and Palettes.current_palette == sel); pr.undo_redo.redo(); await w(); ok("redone", Palettes.current_palette.name == "パレット 1")
	fc.add_from_file(S + "a.gpl"); await w(); ok("other name " + Palettes.current_palette.name, Palettes.current_palette.name != "パレット 1"); pr.undo_redo.undo(); await w()
	# two in one file
	var two = Edge3Writer.new(); var q2: Array[Palette] = [p, g[0]]; two._palettes = q2; two._color_count = 37; put("two.edg3pal", Edge3Parser.PALETTES_MAGIC.to_ascii_buffer() + two._write_palettes())
	var n0 = names(); fc.add_from_file(U + "/two.edg3pal"); await w(); ok("two " + str(names()), names().size() == n0.size() + 2 and Palettes.current_palette.name == "Té/st" and names().find("Té/st") < names().size() - 1 or names()[-1] != "Té/st"); pr.undo_redo.undo(); await w(); ok("two undone", names() == n0)
	Palettes.select_palette(before[0]); await w(); var old = cols(Palettes.current_palette); fc.replace_with_file(S + "a.gpl"); await w()
	ok("replaced", names() == n0 and Palettes.current_palette.name == before[0] and cols(Palettes.current_palette) == cols(g[0]) and Palettes.current_palette.width == 16); await shot("pal_replaced")
	pr.undo_redo.undo(); await w(); ok("replace undone", cols(Palettes.current_palette) == old); fc.replace_with_file(put("s.gpl", "GIMP Palette\n1 2 3\n".to_utf8_buffer())); await w(); ok("small one", cols(Palettes.current_palette) == [0x010203ff]); pr.undo_redo.undo(); await w(); ok("and back", cols(Palettes.current_palette) == old)
	fc.replace_with_file(U + "/no.gpl"); await w(); ok("error shown", Global.error_dialog.visible and cols(Palettes.current_palette) == old); Global.error_dialog.hide()
	fc.add_from_file(U + "/no.act"); await w(); ok("error shown 2", Global.error_dialog.visible); Global.error_dialog.hide()
	# menu
	var m = menu(); var tx = []; tx.assign(range(m.item_count).map(func(i): return tr(m.get_item_text(i)))); ok("menu " + str(tx), tx.slice(-5) == ["外部パレットを追加", "現在のパレットを外部パレットに置き換え", "キャンバスの色で新しいパレットを作成", "キャンバスの色で置き換え", "書き出し"])
	for x in [["Load and add", "_import_dialog"], ["Load and replace", "_import_dialog"], ["Export to file", "_export_dialog"]]:
		Global.use_native_file_dialogs = false; m = menu(); m.id_pressed.connect(Global.top_menu_container.main_ui._on_menu_id_pressed); await p2(m, x[0]); var d = fc.get(x[1]); ok("dialog " + x[0] + tr(d.title), d.visible); if d == fc._export_dialog: ok("file name " + d.current_file, d.current_file.length() > 0)
		await shot("dlg" + x[1]); d.hide(); await w()
	fc.open_import_dialog(false); fc._import_dialog.file_selected.emit(S + "a.gpl"); fc._import_dialog.hide(); await w(); ok("by dialog", cols(Palettes.current_palette) == cols(g[0]))
	fc.open_import_dialog(true); fc._import_dialog.file_selected.emit(U + "/h.edg3pal"); fc._import_dialog.hide(); await w(); ok("replace by dialog", Palettes.current_palette.colors[2].color.a8 == 100 and Palettes.current_palette.colors.size() == 256)
	# export with warning
	DirAccess.remove_absolute(U + "/x.gpl"); fc.export_file(U + "/x.gpl"); await w(); var cd = pan.find_children("*", "ConfirmationDialog", false, false).filter(func(v): return v.visible and not v is FileDialog); ok("asks", cd.size() == 1 and cd[0].visible and not FileAccess.file_exists(U + "/x.gpl")); await shot("ask")
	cd[0].hide(); await w(); ok("cancelled", not FileAccess.file_exists(U + "/x.gpl") and Global.can_draw); fc.export_file(U + "/x.gpl"); await w(); cd = pan.find_children("*", "ConfirmationDialog", false, false).filter(func(v): return v.visible and not v is FileDialog); cd[0].get_ok_button().pressed.emit(); await w(); ok("exported after asking", PaletteFiles.load_file(U + "/x.gpl").size() == 1)
	fc.export_file(U + "/x.edg3pal"); await w(); ok("no question", FileAccess.file_exists(U + "/x.edg3pal") and pan.find_children("*", "ConfirmationDialog", false, false).filter(func(v): return v.visible and not v is FileDialog).is_empty())
	fc.export_file(U + "/none/x.edg3pal"); await w(); ok("cannot save " + Global.error_dialog.dialog_text, Global.error_dialog.visible); Global.error_dialog.hide()
	pan.edit_palette_dialog.open(Palettes.current_palette); await w(); pan.edit_palette_dialog.exported.emit(U + "/y.act"); await w(); cd = pan.edit_palette_dialog.find_children("*", "ConfirmationDialog", false, false).filter(func(v): return not v is FileDialog and v.visible); ok("asks in the edit dialog", cd.size() == 1); await shot("ask2"); if cd: cd[0].get_ok_button().pressed.emit()
	await w(); ok("saved from the edit dialog", FileAccess.file_exists(U + "/y.act")); pan.edit_palette_dialog.hide(); await w()
	# extensions
	var F = PaletteFiles; ok("fix path", F.fix_export_path("a/b") == "a/b.edg3pal" and F.fix_export_path("a/b.gpl.edg3pal") == "a/b.gpl" and F.fix_export_path("a/b.GPL") == "a/b.GPL" and F.fix_export_path("a/v1.5") == "a/v1.5.edg3pal" and F.fix_export_path("a/b.jpeg") == "a/b.jpeg")
	put("ov.act", PackedByteArray([1])); fc.export_file(U + "/ov.act.edg3pal"); await w(); cd = pan.find_children("*", "ConfirmationDialog", false, false).filter(func(v): return not v is FileDialog and v.visible); ok("overwrite " + (cd[0].dialog_text if cd else ""), cd.size() == 1 and FileAccess.get_file_as_bytes(U + "/ov.act").size() == 1); if cd: cd[0].hide()
	fc.open_export_dialog(); await w(); var xd = fc._export_dialog; xd.current_dir = ProjectSettings.globalize_path(U); ok("default name " + xd.current_file, xd.current_file.ends_with(".edg3pal")); xd.current_file = "typed.edg3pal"; ok("filters " + str(xd.filters), "EDGE3パレット" in xd.filters[0]); xd.get_ok_button().pressed.emit(); await w(6); ok("typed", FileAccess.file_exists(U + "/typed.edg3pal") and not xd.visible); await shot("typed"); xd.hide(); Global.error_dialog.hide(); await w()
	fc.open_export_dialog(); await w(); xd.current_file = "typed2.act"; xd.get_ok_button().pressed.emit(); await w(6); ok("typed act", FileAccess.file_exists(U + "/typed2.act") or pan.find_children("*", "ConfirmationDialog", false, false).any(func(v): return not v is FileDialog and v.visible)); xd.hide()
	for v in pan.find_children("*", "ConfirmationDialog", false, false): v.hide()
	await w(); var pb = xd.find_children("*", "OptionButton", true, false).filter(func(v): return v.item_count > 5); fc.open_export_dialog(); await w(); pb[0].select(2); pb[0].item_selected.emit(2); await w(); ok("name follows type " + xd.current_file, xd.current_file.ends_with(".gpl")); xd.current_file = "bare"; xd.get_ok_button().pressed.emit(); await w(6); xd.hide(); var ls = DirAccess.get_files_at(U); ok("type added " + str(Array(ls).filter(func(v): return v.begins_with("bare"))), "bare.gpl" in ls or pan.find_children("*", "ConfirmationDialog", false, false).any(func(v): return not v is FileDialog and v.visible)); for v in pan.find_children("*", "ConfirmationDialog", false, false): v.hide()
	await w(); pan.edit_palette_dialog.open(Palettes.current_palette); pan.edit_palette_dialog._on_EditPaletteDialog_custom_action(&"export"); await w(); ok("edit dialog name " + pan.edit_palette_dialog.export_file_dialog.current_file, pan.edit_palette_dialog.export_file_dialog.filters.size() == 8 and pan.edit_palette_dialog.export_file_dialog.visible); pan.edit_palette_dialog.export_file_dialog.hide(); pan.edit_palette_dialog.hide(); await w(); ok("themed", is_equal_approx(xd.get_theme_default_font_size(), pan.get_theme_default_font_size()) and xd.get_theme_default_font() == pan.get_theme_default_font())
	# drop
	var win = get_window(); var pt = Vector2(win.position) + win.get_final_transform() * pan.get_global_rect().get_center(); ok("above", fc.is_above_panel(Vector2i(pt)) and not fc.is_above_panel(win.position + Vector2i(300, 400)))
	ok("supported", fc._is_supported("a/B.ASE") and fc._is_supported("x.act") and not fc._is_supported("a.png") and not fc._is_supported("a.edg3"))
	var ui = Global.top_menu_container.main_ui; ui.make_floating(pan) if ui.has_method("make_floating") else ui.show_in_window(pan); await w(12); ok("floating window", fc._floating_window != null and fc._floating_window == pan.get_window()); n0 = names()
	if fc._floating_window:
		pt = Vector2(pan.get_window().position) + pan.get_window().get_final_transform() * pan.get_global_rect().get_center(); ok("above floating", fc.is_above_panel(Vector2i(pt)))
		fc._floating_window.files_dropped.emit(PackedStringArray([ProjectSettings.globalize_path(U + "/w.act"), S + "b.ase"])); await w(); ok("dropped on floating " + str(names()), names().size() == n0.size() + 2)
	ui.make_docked(pan); await w(12); ok("docked", fc._floating_window == null)
	# opening like before: also registered
	var pc = Global.projects.size(); OpenSave.handle_loading_file(S + "c.edg3pal"); await w(); ok("opened as registered", Palettes.palettes.has("パレット 1") and cols(Palettes.palettes["パレット 1"]) == cols(e[0]) and Global.projects.size() == pc)
	OpenSave.handle_loading_file(S + "a.gpl"); await w(); ok("not overwritten " + str(Palettes.palettes.keys().slice(-3)), Palettes.palettes.has("パレット 1 copy")); OpenSave.handle_loading_file(U + "/h.gpl"); await w(); ok("slash in name", Palettes.palettes.has("Té_st"))
	OpenSave.handle_loading_file(S + "b.ase"); await w(8); ok("ase opens as project", Global.projects.size() == pc + 1 and cols(Palettes.current_palette).slice(1) == cols(a[0]).slice(1))
	# indexed
	pr = await fresh(Vector2i(8, 8), true); var img = Image.create(8, 8, false, Image.FORMAT_RGBA8); img.fill(Palettes.current_palette.colors[9].color); paint(img); await w(); var im = cel().image; im.convert_rgb_to_indexed(); var idx = im.indices_image.get_pixel(0, 0).r8 - 1
	var was = Palettes.current_palette.colors[idx].color; fc.replace_with_file(U + "/s.gpl"); await w(); ok("used color stays %s" % idx, idx > 0 and Palettes.current_palette.colors.size() == 2 and Palettes.current_palette.colors[idx].color == was and Palettes.current_palette.colors[0].color.to_rgba32() == 0x010203ff)
	done()
func p2(m, t):
	for i in m.item_count: if m.get_item_text(i) == t: m.id_pressed.emit(m.get_item_id(i))
	await w(6)
