# Duplicating layers with the menu of the right click
func st():
	var pr = Global.current_project; return " ".join(pr.layers.map(func(l): return "%s%s" % [l.name, "<" + l.parent.name if l.parent else ""]))
func okst(): # the interface and the indices match the layers
	var pr = Global.current_project; var tl = Global.animation_timeline; var n = pr.layers.size(); var r = tl.layer_vbox.get_child_count() == n and tl.cel_vbox.get_child_count() == n
	for i in n: var b = tl.layer_vbox.get_child(n - 1 - i); r = r and pr.layers[i].index == i and b.layer_index == i and b.label.text == pr.layers[i].name and pr.frames.all(func(f): return f.cels.size() == n and (f.cels[i] is GroupCel) == (pr.layers[i] is GroupLayer))
	return r
func imgs(): return Global.current_project.layers.map(func(l): return [l.name, l.clipping_mask, l.mask_mode, l.cel_link_sets.size(), Global.current_project.frames.map(func(f): return [f.cels[l.index].get_instance_id(), f.cels[l.index].get_image().get_data().hex_encode().sha1_text() if l is PixelLayer else ""])]).filter(func(x): return x[0].length() == 1)
var pr; var tl
func row(i): return tl.layer_vbox.get_children().filter(func(b): return b.layer_index == i)[0]
func right_click(i): # opens the menu like the mouse does
	var b = row(i); var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_RIGHT; e.pressed = true; b.main_button.gui_input.emit(e); await w(2); return b.popup_menu
func look(): return [st(), pr.current_layer, pr.layers.map(func(l): return pr.frames.map(func(f): return f.cels[l.index].get_image().get_data() if l is PixelLayer else null))]
func choose(list, frame = 1): pr.selected_cels = list.map(func(i): return [frame, i]); pr.change_cel(frame, list[0]); await w(3)
func _ready():
	await start(); pr = Project.new([], "d", Vector2i(4, 4)); var G = GroupLayer.new(pr, "G")
	for n in ["A", "B", "C", "D"]: pr.layers.append(PixelLayer.new(pr, n))
	pr.layers[1].parent = G; pr.layers[2].parent = G; pr.layers.insert(3, G); pr.layers.append(PixelLayer.new(pr, "E"))  # A [B C] G D E
	for i in 6: pr.layers[i].index = i
	for f in 3: pr.frames.append(pr.new_empty_frame())
	for l in pr.layers: for f in 3: if l is PixelLayer: pr.frames[f].cels[l.index].image.copy_from_custom(dots({Vector2i(l.index % 4, f): Color.from_hsv(l.index / 7.0, 1, 1)}, Vector2i(4, 4)))
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5); tl = Global.animation_timeline; var s0 = look(); ok("start " + st(), okst())
	var m = await right_click(4); var n = m.item_count; ok("below the line and above deleting", m.visible and m.is_item_separator(n - 3) and m.get_item_text(n - 2) == "Duplicate layer" and m.get_item_text(n - 1) == "Delete layer" and m.get_item_id(n - 1) == LayerButton.MenuOptions.REMOVE)
	ok("name", tr(m.get_item_text(n - 2)) == "レイヤーを複製"); await shot("layer_menu"); m.hide(); var id = m.get_item_id(n - 2)
	ok("the other items", range(n - 3).map(func(i): return m.get_item_id(i)) == [0, 1, 4, 2, 3]); ok("folders", (await right_click(3)).get_item_index(id) > 0); row(3).popup_menu.hide()
	# selected layers, clicked layer, layers that should be duplicated
	for c in [[[0], 4, [4]], [[4], 4, [4]], [[0, 5], 2, [2]], [[0, 4], 4, [0, 4]], [[0, 4], 0, [0, 4]], [[5], 3, [3]], [[3, 0], 3, [3, 0]], [[1, 2], 1, [1, 2]], [[2, 3], 2, [2, 3]], [[5], 0, [0]]]:
		await choose(c[2]); tl._on_CloneLayer_pressed(); await w(3); var expected = look(); await undo(); await choose(c[0]); var cur = pr.current_layer
		var steps = pr.undo_redo.get_current_action(); m = await right_click(c[1]); m.hide(); m.id_pressed.emit(id); await w(3); var t = "%s, click %s: " % [c[0], c[1]]
		ok(t + st(), look() == expected and okst() and pr.layers.size() > 6 and pr.current_frame == 1); ok(t + "one step", pr.undo_redo.get_current_action() == steps + 1)
		await undo(); ok(t + "undone", st() == s0[0] and look()[2] == s0[2] and okst() and pr.current_layer == cur); await redo(); ok(t + "redone", look() == expected and okst()); await undo()
	# the copies do not share their picture
	await choose([0]); m = await right_click(4); m.hide(); m.id_pressed.emit(id); await w(3); ok("copy " + st(), pr.layers[5].name.begins_with("D (")); pr.frames[0].cels[5].image.fill(Color.RED); ok("is independent", pr.frames[0].cels[4].image.get_data() == s0[2][4][0])
	done()
