# palettes made of the colors of the canvas: which colors, their order, more than 256 colors, undo, and indexed mode
var pan; var cmd
func cols(p): var k = p.colors.keys(); k.sort(); return k.map(func(i): return p.colors[i].color.to_html(p.colors[i].color.a < 1))
func idle():
	await w(2)
	for i in 600:
		if not cmd._is_busy or dialog() != null: break
		await get_tree().process_frame
	await w(3)
func add(): cmd.press_menu_item(PaletteCanvasCommands.MenuId.ADD); await idle(); return Palettes.current_palette
func replace(): cmd.press_menu_item(PaletteCanvasCommands.MenuId.REPLACE); await idle(); return Palettes.current_palette
func dialog(): var d = pan.find_children("*", "ConfirmationDialog", false, false).filter(func(x): return x.visible and x.ok_button_text == "Reduce to 256 colors"); return d[0] if d else null
func layer(i):
	var im = Global.current_project.frames[0].cels[i].get_image(); var sz = Global.current_project.size
	if im.get_size() != sz: im.copy_from_custom(Image.create_empty(sz.x, sz.y, false, Image.FORMAT_RGBA8), im.is_indexed) # empty layers are smaller
	return im
func fill(image, rect, color): image.fill_rect(rect, color)
func look(): return Global.current_project.get_all_pixel_cels().map(func(c): return c.get_image().get_data())
func rgb():
	var pr = await fresh(Vector2i(16, 16)); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); ok("three layers", pr.layers.size() == 3)
	fill(layer(0), Rect2i(0, 0, 4, 4), Color.RED); fill(layer(0), Rect2i(4, 0, 8, 8), Color.GREEN); fill(layer(1), Rect2i(0, 0, 1, 2), Color(0, 0, 1, 0.5)); fill(layer(1), Rect2i(8, 8, 2, 2), Color.RED); fill(layer(2), Rect2i(0, 0, 16, 16), Color.YELLOW); pr.layers[2].visible = false
	var names = pr.palettes.keys(); var before = Palettes.current_palette; var width = before.width; var old = cols(before)
	var p = await add(); ok("by area, without hidden layers %s" % [cols(p)], cols(p) == ["00ff00", "ff0000", "0000ff80"]); ok("added after the current one and selected %s" % [pr.palettes.keys()], pr.palettes.size() == names.size() + 1 and p != before and p == pr.palettes[p.name] and p.is_project_palette)
	ok("named after the file: %s" % p.name, p.name == pr.name); ok("same columns", p.width == width and p.height == 1)
	var q = await add(); ok("numbered: %s" % q.name, q.name == pr.name + " 2"); undo(); await w(3); undo(); await w(3); ok("undone", pr.palettes.keys() == names and Palettes.current_palette == before and cols(before) == old); redo(); await w(3); ok("redone", cols(Palettes.current_palette) == ["00ff00", "ff0000", "0000ff80"]); undo(); await w(3)
	var name = before.name; p = await replace(); ok("replaced %s" % [cols(p)], p == before and p.name == name and p.width == width and cols(p) == ["00ff00", "ff0000", "0000ff80"] and pr.palettes.keys() == names); undo(); await w(3); ok("one step", cols(Palettes.current_palette) == old)
	pr.layers[0].opacity = 0.0; p = await replace(); ok("layers without opacity %s" % [cols(p)], cols(p) == ["ff0000", "0000ff80"]); undo(); await w(3); pr.layers[0].opacity = 1.0
	pr.frames[0].cels[0].offset = Vector2i(-4, 0); p = await replace(); ok("only inside of the canvas %s" % [cols(p)], cols(p) == ["00ff00", "ff0000", "0000ff80"]); undo(); await w(3); pr.frames[0].cels[0].offset = Vector2i.ZERO
	for l in pr.layers: l.visible = false
	var steps = pr.undo_redo.get_history_count(); await replace(); ok("no colors: %s" % Global.error_dialog.dialog_text, Global.error_dialog.visible and pr.undo_redo.get_history_count() == steps and not cmd._is_busy); Global.error_dialog.hide(); await w(2)
	for l in pr.layers: l.visible = true
func many():
	var pr = await fresh(Vector2i(64, 64)); var im = layer(0)
	for i in 256: im.set_pixel(i % 64, i / 64, Color.from_rgba8(i, 0, 0))
	var width = Palettes.current_palette.width; var p = await replace(); ok("256 without asking: %s, %s rows" % [p.colors.size(), p.height], dialog() == null and p.colors.size() == 256 and p.height == ceili(256.0 / width)); undo(); await w(3)
	for i in 1000: im.set_pixel(i % 64, 10 + i / 64, Color.from_rgba8(i % 10 * 20, i / 10 * 2, 7))
	im.fill_rect(Rect2i(0, 40, 64, 20), Color(1, 1, 1)); var old = cols(Palettes.current_palette); await replace(); var d = dialog(); ok("asks", d != null); if d == null: return
	ok("text: %s" % d.dialog_text, "1257" in d.dialog_text); await shot("many"); d.canceled.emit(); d.hide(); await w(4); ok("cancelled", cols(Palettes.current_palette) == old and not cmd._is_busy and Global.can_draw)
	await replace(); d = dialog(); d.confirmed.emit(); d.hide(); await idle(); p = Palettes.current_palette; var used = CanvasColors.count([im] as Array[Image]).keys().map(func(c): return Color.from_rgba8(c & 255, c >> 8 & 255, c >> 16 & 255, c >> 24 & 255).to_html(false))
	ok("256 colors of the image, white first: %s" % p.colors.size(), p.colors.size() == 256 and cols(p)[0] == "ffffff" and cols(p).all(func(c): return c in used))
func big():
	seed(1); var im = Image.create_empty(2048, 2048, false, Image.FORMAT_RGBA8); var d = PackedInt32Array(); d.resize(65536)
	for i in 65536: d[i] = randi() | 0xff000000
	var b = d.slice(0, 65536); var whole = PackedInt32Array(); for i in 64: whole.append_array(b)
	im.set_data(2048, 2048, false, Image.FORMAT_RGBA8, whole.to_byte_array()); var pr = await fresh(Vector2i(2048, 2048)); layer(0).copy_from(im)
	var t = Time.get_ticks_msec(); var last = t; var longest = 0; cmd.press_menu_item(PaletteCanvasCommands.MenuId.ADD)
	while cmd._is_busy and dialog() == null: await get_tree().process_frame; longest = maxi(longest, Time.get_ticks_msec() - last); last = Time.get_ticks_msec()
	print("DBG count ms ", Time.get_ticks_msec() - t, " longest frame ", longest); ok("large image", dialog() != null and Time.get_ticks_msec() - t < 8000); ok("the interface is not blocked", longest < 1000); if dialog() == null: return
	var q = dialog(); t = Time.get_ticks_msec(); last = t; longest = 0; q.confirmed.emit(); q.hide()
	while cmd._is_busy: await get_tree().process_frame; longest = maxi(longest, Time.get_ticks_msec() - last); last = Time.get_ticks_msec()
	await w(3); print("DBG merge ms ", Time.get_ticks_msec() - t, " longest frame ", longest); ok("merged %s" % Palettes.current_palette.colors.size(), Palettes.current_palette.colors.size() == 256 and Time.get_ticks_msec() - t < 12000)
func indexed():
	var pr = await fresh(Vector2i(16, 16), true); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); ok("two layers", pr.layers.size() == 2); var p = Palettes.current_palette
	var c = {}; for i in 12: c[i] = Palette.PaletteColor.new([Color.BLACK, Color.RED, Color.GREEN, Color.BLUE, Color.RED, Color.WHITE][i] if i < 6 else Color.from_rgba8(i, i, i), i)
	var t: Dictionary[int, Palette.PaletteColor] = {}; t.assign(c); p.replace_contents(t, 4, 3, 0); await w(3)
	var put = func(l, r, i): for y in range(r.position.y, r.end.y): for x in range(r.position.x, r.end.x): layer(l).set_palette_index(Vector2i(x, y), i)
	put.call(0, Rect2i(0, 0, 4, 4), 1); put.call(0, Rect2i(4, 0, 3, 3), 4); put.call(0, Rect2i(8, 0, 8, 8), 3); put.call(0, Rect2i(0, 8, 2, 2), 0); put.call(1, Rect2i(0, 0, 16, 16), 5); put.call(1, Rect2i(0, 0, 3, 3), 7); pr.layers[1].visible = false
	for x in 2: layer(x).update_colors_from_indices()
	var before = look(); var names = pr.palettes.keys(); ok("different", before[0] != before[1])
	var data = func(): return [layer(0).indices_image.get_data(), layer(1).indices_image.get_data()]
	var stored = data.call(); var old = cols(p)
	for mode in ["replace", "add"]:
		var q; if mode == "replace": q = await replace()
		else: q = await add()
		print("DBG ", cols(q), q.transparent_index)
		ok("%s: colors %s" % [mode, cols(q)], cols(q).slice(0, 2) == ["0000ff", "ff0000"] and q.colors.size() == 5 and "ffffff" in cols(q) and "070707" in cols(q)); ok(mode + ": transparent index kept", q.transparent_index >= 0 and q.colors[q.transparent_index].color == Color.BLACK)
		ok(mode + ": the image looks the same", look() == before); ok(mode + ": other palette", (q == p) == (mode == "replace")); for x in 2: layer(x).convert_indexed_to_rgb()
		await w(2); ok(mode + ": also after converting", look() == before)
		undo(); await w(4); ok(mode + ": undone", look() == before and data.call() == stored and Palettes.current_palette == p and cols(p) == old and p.transparent_index == 0 and pr.palettes.keys() == names)
		redo(); await w(4); ok(mode + ": redone", look() == before); undo(); await w(4)
func _ready():
	await start(); pan = Global.top_menu_container.palette_panel; cmd = pan.canvas_commands
	var ui = Global.top_menu_container.main_ui; var m = PopupMenu.new(); add_child(m); var a: Array[Control] = [pan]; ui._fill_menu(m, a); var tx = range(m.item_count).map(func(i): return tr(m.get_item_text(i))); var at = tx.find("現在のパレットを外部パレットに置き換え")
	ok("menu %s" % [tx], tx.slice(at + 1, at + 3) == ["キャンバスの色で新しいパレットを作成", "キャンバスの色で置き換え"]); await rgb(); await many(); await indexed(); await big()
	var pr = await fresh(Vector2i(8, 8)); fill(layer(0), Rect2i(0, 0, 2, 2), Color.RED); ui._on_menu_id_pressed(m.get_item_id(at + 1)); await idle(); ok("from the menu", cols(Palettes.current_palette) == ["ff0000"] and pr.palettes.size() == 2); m.free(); done()
