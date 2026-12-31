# the registered colors that no image uses any more are removed, and the others move together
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
func erase(y): await tool("Eraser"); await line(y); await idle(); await tool("Pencil")
func height(): return P.current_palette.height
func add_image(im, what):
	var pr = Global.current_project; var u = pr.undo_redo
	if what == "layer":
		var layer = PixelLayer.new(pr); var list = []; for f in pr.frames.size(): list.append(layer.new_cel_from_image(im) if f == 0 else layer.new_empty_cel())
		u.create_action("Add Layer"); u.add_do_method(pr.add_layers.bind([layer], [pr.layers.size()], [list])); u.add_undo_method(pr.remove_layers.bind([pr.layers.size()]))
	else:
		var f = pr.new_empty_frame(); f.cels[0] = pr.layers[0].new_cel_from_image(im); u.create_action("Add Frame"); u.add_do_method(pr.add_frames.bind([f], [pr.frames.size()])); u.add_undo_method(pr.remove_frames.bind([pr.frames.size()]))
	u.add_do_method(Global.undo_or_redo.bind(false)); u.add_undo_method(Global.undo_or_redo.bind(true)); u.commit_action(); await w(5)
func basics():
	await begin(4, 2, {0: "ff0000", 6: "00ff00"}); R.set_sort(RegisteredColors.Sort.OFF); await w(2)
	for i in 5: await color(["111111", "0000ff", "222222", "ffff00", "333333"][i]); await line(i)
	ok("five colors %s" % cols(), regs() == [8, 9, 10, 11, 12] and height() == 4); var h = hist(); await color("0000ff"); await erase(1); var gone = {0: "ff0000", 6: "00ff00", 8: "111111", 9: "222222", 10: "ffff00", 11: "333333"}
	ok("removed, no gap, same order %s" % cols(), cols() == gone); ok("the empty row too", height() == 3 and P.current_palette.added_rows == 1); ok("still drawn with %s" % Tools.get_assigned_color(1), Tools.get_assigned_color(MOUSE_BUTTON_LEFT) == Color.BLUE)
	await undo(); ok("one step back %s" % cols(), cols().size() == 7 and cols()[9] == "0000ff" and cols()[12] == "333333" and height() == 4 and at(2, 1) == Color.BLUE); await redo(); ok("one step forward", cols() == gone and at(2, 1).a == 0 and height() == 3)
	await line(1); await idle(); ok("registered again, last %s" % cols(), cols()[12] == "0000ff" and at(2, 1) == Color.BLUE and height() == 4)
	await color("ff0000"); await line(5); await erase(5); ok("colors of the user stay", cols()[0] == "ff0000" and cols()[6] == "00ff00"); await color("abcdef"); await line(0); await idle(); ok("drawn over: one in, one out %s" % cols(), "abcdef" in cols().values() and not "111111" in cols().values() and cols().size() == 7)
	await undo(); ok("undone together", "111111" in cols().values() and not "abcdef" in cols().values() and at(2, 0).to_html(false) == "111111")
	P.editor.arrange([9], 9, 4, PaletteArrangement.Mode.MOVE); await w(3); var moved = cols()[4]; var y = ["111111", "0000ff", "222222", "ffff00", "333333"].find(moved); await erase(y); ok("a moved color belongs to the user %s" % moved, cols()[4] == moved)
	for i in 6: await erase(i)
	ok("none left %s" % cols(), regs().is_empty() and cols().size() == 3 and height() == 2 and P.current_palette.added_rows == 0); for i in 8: await undo()
	pan.register_colors_button.button_pressed = false; await w(2); var n = cols().size(); for i in 6: await erase(i)
	ok("off: all stay", cols().size() == n and n > 4); pan.register_colors_button.button_pressed = true; await idle(); ok("not by enabling it", cols().size() == n); await color("ff0000"); await line(0); await idle(); ok("with the next change", regs().is_empty())
func sorted_and_selected():
	await begin(3, 3, {1: "ffffff"}); for i in 4: await color(["ff0000", "ffff00", "00ff00", "0000ff"][i]); await line(i)
	ok("by hue %s" % cols(), [3, 4, 5, 6].map(func(i): return cols()[i]) == ["ff0000", "ffff00", "00ff00", "0000ff"]); ok("fits, no new row", height() == 3); P.current_palette_select_color(MOUSE_BUTTON_LEFT, 6); P.current_palette_select_color(MOUSE_BUTTON_RIGHT, 4); pan.palette_grid.selected_indices = PackedInt32Array([4, 5]); await w(2); await erase(1)
	ok("sorted %s" % cols(), cols() == {1: "ffffff", 3: "ff0000", 4: "00ff00", 5: "0000ff"}); ok("selection follows %s %s" % [P.left_selected_color, P.right_selected_color], P.left_selected_color == 5 and P.right_selected_color == -1 and Array(pan.palette_grid.selected_indices) == [4]); ok("the color stays", Tools.get_assigned_color(MOUSE_BUTTON_RIGHT).to_html(false) == "ffff00"); ok("rows of the user stay", height() == 3)
func everywhere():
	var pr = await begin(4, 1, {0: "ff0000"}); var layers = {"layer": "112233", "frame": "445566"}
	for what in layers: await add_image(dots({Vector2i(5, 5): c(layers[what])}), what); await idle(); ok("%s registered" % what, layers[what] in cols().values())
	await color("112233"); await line(1); await color("445566"); await line(2); pr.layers[1].visible = false; await w(2); await erase(1); await erase(2); ok("hidden layer and other frame %s" % cols(), cols().size() == 3); pr.layers[1].visible = true
	pr.undo_redo.create_action("Remove Layer"); var layer = pr.layers[1]; var cels = pr.frames.map(func(f): return f.cels[1]); pr.undo_redo.add_do_method(pr.remove_layers.bind([1])); pr.undo_redo.add_undo_method(pr.add_layers.bind([layer], [1], [cels])); pr.undo_redo.add_do_method(Global.undo_or_redo.bind(false)); pr.undo_redo.add_undo_method(Global.undo_or_redo.bind(true)); pr.undo_redo.commit_action(); await w(5); await idle()
	ok("removed layer %s" % cols(), cols().values() == ["ff0000", "445566"]); await undo(); ok("undone", cols().size() == 3 and pr.layers.size() == 2); await redo(); ok("redone", cols().size() == 2)
	# another sprite with the same palettes
	var other = pr.file.create_asset(); await w(5); ok("another sprite", pr.file.assets.size() == 2 and other.palettes == pr.palettes); pr.file.set_active_asset(other); await w(5); await color("abcdef"); await line(1); await idle(); ok("registered there %s" % cols(), "abcdef" in cols().values() and "445566" in cols().values()); pr.file.set_active_asset(pr); await w(5); await color("abcdef"); await line(1); await erase(1); ok("used by the other sprite %s" % cols(), "abcdef" in cols().values()); pr.file.set_active_asset(other); await w(5); await erase(1); ok("used nowhere %s" % cols(), not "abcdef" in cols().values() and "445566" in cols().values())
	pan.register_colors_button.button_pressed = true; await add_image(dots({Vector2i(4, 4): c("987654")}), "frame"); await idle(); ok("last frame", "987654" in cols().values())
func while_drawing():
	await begin(4, 1, {0: "ff0000"}); await color("00ff00"); await line(1); await color("0000ff"); var n = Tools.get_tool(1).tool_node; n.draw_start(Vector2i(1, 1)); n.draw_move(Vector2i(3, 1)); await w(4); ok("not during the stroke %s" % cols(), "00ff00" in cols().values()); n.draw_end(Vector2i(3, 1)); await w(4); ok("after it %s" % cols(), cols().values() == ["ff0000", "0000ff"])
func indexed():
	await begin(4, 1, {0: "ff0000", 1: "00ff00"}, true, true); var list = ["404040", "0000ff", "800000", "ffff00", "00ffff"]
	for i in 5: await color(list[i]); await line(i)
	var look = func():
		cel().image.update_colors_from_indices(); return [0, 1, 2, 3, 4].map(func(y): return at(2, y).to_html(false) if at(2, y).a > 0 else "")
	var index = func(y): return cel().image.get_palette_index(Vector2i(2, y) - cel().offset)
	ok("drawn %s" % cols(), look.call() == list and cols().size() == 7); var before = [0, 1, 2, 3, 4].map(index); await erase(2); var rest = ["404040", "0000ff", "", "ffff00", "00ffff"]; ok("same look %s %s" % [look.call(), cols()], look.call() == rest and cols().size() == 6 and not "800000" in cols().values()); ok("numbers have moved", [0, 1, 3, 4].map(index) != [0, 1, 3, 4].map(func(i): return before[i])); ok("no gaps", regs() == [4, 5, 6, 7])
	await undo(); ok("undo %s" % [look.call()], look.call() == list and [0, 1, 2, 3, 4].map(index) == before); await redo(); ok("redo", look.call() == rest and cols().size() == 6); await undo(); await undo(); await redo(); await redo(); ok("again", look.call() == rest)
	await color("800000"); await line(2); await idle(); ok("registered again", look.call() == list)
func saving():
	var pr = await begin(4, 2, {0: "ff0000", 4: "00ff00"}); await color("0000ff"); await line(1); ok("a row more", height() == 3); var path = "user://t235.pxo"; OpenSave.save_pxo_file(path, false, pr); await w(3); OpenSave.open_pxo_file(path); await w(8); ok("opened", Global.current_project != pr and R.is_enabled() and P.current_palette.added_rows == 1 and regs() == [8])
	await color("ffff00"); await line(1); await erase(1); ok("removed after opening %s" % cols(), cols().size() == 2 and height() == 2); ok("copies have no added rows", P.copy_palette(pr.palettes.values()[-1]).added_rows == 0); DirAccess.remove_absolute(path)
func fast():
	var pr = await fresh(Vector2i(1024, 1024)); await palette(8, 4, {0: "ff0000"}); var im = Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8); im.fill(Color.RED); for i in 30: im.set_pixel(i, 0, Color.from_hsv(i / 30.0, .5, .5))
	for i in 20: var f = pr.new_empty_frame(); f.cels[0].image.copy_from_custom(im); pr.frames.append(f)
	pan.register_colors_button.button_pressed = true; await idle(); if dlg(): await answer(true)
	ok("many colors %s" % regs().size(), regs().size() >= 28); await color("00ff00"); await line(1); await w(30); Tools.assign_tool("Eraser", MOUSE_BUTTON_LEFT); var n = Tools.get_tool(1).tool_node; await w(2)
	var best = INF; for k in 3: # other tests can slow it down
		n.draw_start(Vector2i(1, 1)); n.draw_move(Vector2i(3, 1)); var t = Time.get_ticks_usec(); n.draw_end(Vector2i(3, 1)); print("DBG commit ms ", (Time.get_ticks_usec() - t) / 1000.0); var longest = 0
		for i in 40: t = Time.get_ticks_usec(); await get_tree().process_frame; longest = maxi(longest, Time.get_ticks_usec() - t)
		print("DBG longest frame ms ", longest / 1000.0); best = minf(best, longest)
		if best < 150000: break
	ok("not blocked, longest frame %s ms" % (best / 1000.0), best < 150000)
	ok("removed %s" % regs().size(), not "00ff00" in cols().values() and regs().size() >= 28)
func _ready():
	await start(); P = Palettes; R = P.registration; pan = Global.control.find_child("Palettes", true, false); R.colors_registered.connect(func(x): said.append(x.size()))
	for f in [basics, sorted_and_selected, everywhere, while_drawing, indexed, saving, fast]: print("DBG == ", f.get_method()); await f.call()
	done()
