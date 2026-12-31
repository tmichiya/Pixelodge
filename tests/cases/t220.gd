# cels that share their content have a thin frame, one for all neighbors
var tl; var pr; var frames
func btn(f, l): return tl.cel_vbox.get_child(pr.layers.size() - 1 - l).get_child(f)
func area(a, b, l): # from the frame a to b
	var o = frames.global_position; return Rect2(btn(a, l).global_position - o, Vector2.ZERO).merge(Rect2(btn(b, l).global_position - o, btn(b, l).size)).grow(-3)
func same(what, expected): # [first frame, last frame, layer, bright]
	await w(3); var got = frames.get_areas(); var good = got.size() == expected.size()
	for e in expected: var a = area(e[0], e[1], e[2]); good = good and got.has(a) and got[a] == e[3]
	ok("%s %s" % [what, got], good)
func menu(f, l, id, cels = []):
	pr.selected_cels.clear()
	for c in cels: pr.selected_cels.append([c, l])
	btn(f, l)._on_PopupMenu_id_pressed(id); await w(3)
func pixel(p): return get_viewport().get_texture().get_image().get_pixelv(Vector2i((p * get_window().content_scale_factor).floor()))
func _ready():
	await start(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1500, 950); await full_layouts(); pr = await fresh(Vector2i(16, 16)); tl = Global.animation_timeline
	tl.layer_column.set_width(252); tl.on_add_layer_list_id_pressed(0); await w(3)
	for i in 5: tl.add_frame(); await w(2)
	frames = tl.cel_vbox.get_parent().get_child(-1, true); ok("above the cels", frames is SharedCelFrames and frames.get_global_rect() == tl.cel_vbox.get_global_rect() and frames.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	await same("nothing is shared", [])
	pr.change_cel(5, 0); await menu(0, 0, 5, [0, 1, 2]); pr.selected_cels = [[5, 0]]; pr.change_cel(5, 0); await same("three neighbors", [[0, 2, 0, false]])
	await menu(0, 0, 5, [0, 4]); pr.selected_cels = [[5, 0]]; pr.change_cel(5, 0); await same("a distant one", [[0, 2, 0, false], [4, 4, 0, false]])
	pr.selected_cels = [[4, 0]]; pr.change_cel(4, 0); await same("both are bright", [[0, 2, 0, true], [4, 4, 0, true]]); pr.selected_cels = [[4, 1]]; pr.change_cel(4, 1); await same("not with another layer", [[0, 2, 0, false], [4, 4, 0, false]])
	await menu(5, 0, 5, [5, 3]); pr.selected_cels = [[3, 0]]; pr.change_cel(3, 0); await same("other sets beside it", [[0, 2, 0, false], [3, 3, 0, true], [4, 4, 0, false], [5, 5, 0, true]])
	await undo(); pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1); await same("undo", [[0, 2, 0, false], [4, 4, 0, false]]); await redo(); pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1); await same("redo", [[0, 2, 0, false], [3, 3, 0, false], [4, 4, 0, false], [5, 5, 0, false]]); await undo()
	await menu(1, 0, 6, [1]); pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1); await same("one is not shared anymore", [[0, 0, 0, false], [2, 2, 0, false], [4, 4, 0, false]]); await undo(); pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1)
	# frames and layers
	tl.delete_frames([1]); await w(5); pr.selected_cels = [[0, 1]]; pr.change_cel(0, 1); await same("frame deleted", [[0, 1, 0, false], [3, 3, 0, false]]); await undo(); pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1); await same("and back", [[0, 2, 0, false], [4, 4, 0, false]])
	pr.move_frames([4], [3]); await same("frame moved", [[0, 3, 0, false]]); pr.swap_frame(3, 4); await same("swapped back", [[0, 2, 0, false], [4, 4, 0, false]])
	tl.on_add_layer_list_id_pressed(0); await same("layer added", [[0, 2, 0, false], [4, 4, 0, false]]); await undo(); await same("layer removed", [[0, 2, 0, false], [4, 4, 0, false]])
	# the size of the cels and of the interface
	pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1); var old = tl.cel_size; var scale = Global.shrink
	for s in [60, 36]: tl.cel_size = s; await same("size %s" % s, [[0, 2, 0, false], [4, 4, 0, false]]); var t = btn(0, 0).cel_texture; ok("not on the picture", t.position.x >= 4 and btn(0, 0).size.x - t.get_rect().end.x >= 4)
	for s in [.9, 1.0, 1.1, 1.4]:
		Global.shrink = s; Global.control.set_display_scale(); s = Global.shrink; await w(8); await same("scale %s" % s, [[0, 2, 0, false], [4, 4, 0, false]])
		pr.selected_cels = [[4, 0]]; pr.change_cel(4, 0); await get_tree().create_timer(.3).timeout; tl.timeline_scroll.ensure_control_visible(tl.layer_vbox.get_child(-1)); await w(3); await get_tree().create_timer(.2).timeout
		var b = btn(1, 0); var y = b.global_position.y + b.size.y / 2; var gap = b.global_position.x; var im = get_viewport().get_texture().get_image(); var bright = DesignColors.get_color(&"shared_selected"); var x = int(gap * s) + 1; var lines = []
		for q in range(int(b.global_position.y * s) - 1, int((b.global_position.y + b.size.y) * s) + 1): if im.get_pixel(x, q).is_equal_approx(bright): lines.append(q)
		ok("two thin lines through the gap at %s: %s" % [s, lines], lines.size() == 2 and absf(lines[1] - lines[0] - (b.size.y - 6) * s) <= 2); im.save_png("user://shot_t220_%s.png" % s)
		pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1)
	tl.cel_size = old; Global.shrink = scale; Global.control.set_display_scale(); await w(5)
	# scrolling moves the frames with the cels
	for i in 30: tl.add_frame()
	await w(5); tl.frame_scroll_bar.value = 100; await w(4); ok("scrolled", tl.frame_scroll_bar.value > 0 and frames.global_position == tl.cel_vbox.global_position); pr.selected_cels = [[5, 1]]; pr.change_cel(5, 1); await same("after scrolling", [[0, 2, 0, false], [4, 4, 0, false]])
	var ja = load("res://Translations/ja_JP.po")
	for q in [["Link cels to", "セルを共有"], ["Unlink cels", "セルの共有を解除"], ["Unlink Cel", "セルの共有を解除"], ["This palette is used by cels that are linked to frames with another palette.", "このパレットを使用するセルが、別のパレットのフレームと共有されています。"]]: ok(q[1], ja.get_message(q[0]) == q[1])
	ok("no other word", not "セルのリンク" in FileAccess.get_file_as_string("res://Translations/ja_JP.po")); done()
