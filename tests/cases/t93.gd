func st():
	var pr = Global.current_project; return " ".join(pr.layers.map(func(l): return "%s%s" % [l.name, "<" + l.parent.name if l.parent else ""]))
func okst(): # the interface and the indices match the layers
	var pr = Global.current_project; var tl = Global.animation_timeline; var n = pr.layers.size(); var r = tl.layer_vbox.get_child_count() == n and tl.cel_vbox.get_child_count() == n
	for i in n: var b = tl.layer_vbox.get_child(n - 1 - i); r = r and pr.layers[i].index == i and b.layer_index == i and b.label.text == pr.layers[i].name and pr.frames.all(func(f): return f.cels.size() == n and (f.cels[i] is GroupCel) == (pr.layers[i] is GroupLayer))
	return r
func imgs(): return Global.current_project.layers.map(func(l): return [l.name, l.clipping_mask, l.mask_mode, l.cel_link_sets.size(), Global.current_project.frames.map(func(f): return [f.cels[l.index].get_instance_id(), f.cels[l.index].get_image().get_data().hex_encode().sha1_text() if l is PixelLayer else ""])]).filter(func(x): return x[0].length() == 1)
func mouse(pos, btn = null, mask = 1):
	var e; if btn == null: e = InputEventMouseMotion.new(); e.relative = Vector2(5, 5)
	else: e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = btn
	e.button_mask = mask; e.position = pos; e.global_position = pos; Input.parse_input_event(e); Input.flush_buffered_events(); await w(2)
func _ready():
	await start(); var pr = Project.new([], "g", Vector2i(4, 4)); var G = GroupLayer.new(pr, "G")
	for n in ["A", "B", "C", "D"]: pr.layers.append(PixelLayer.new(pr, n))
	pr.layers[1].parent = G; pr.layers[2].parent = G; pr.layers.insert(3, G); pr.layers.append(PixelLayer.new(pr, "E"))  # A [B C] G D E
	for i in 6: pr.layers[i].index = i
	for f in 3: pr.frames.append(pr.new_empty_frame())
	for l in pr.layers: for f in 3: if l is PixelLayer: pr.frames[f].cels[l.index].image.copy_from_custom(dots({Vector2i(l.index % 4, f): Color.from_hsv(l.index / 7.0, 1, 1)}, Vector2i(4, 4)))
	pr.layers[4].clipping_mask = true; pr.layers[5].mask_mode = BaseLayer.MaskModes.HIDE
	pr.layers[0].link_cel(pr.frames[0].cels[0], {}); pr.layers[0].link_cel(pr.frames[1].cels[0], pr.frames[0].cels[0].link_set); pr.frames[1].cels[0].set_content(pr.frames[0].cels[0].get_content(), pr.frames[0].cels[0].image_texture)
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5)
	var tl = Global.animation_timeline; var s0 = st(); var i0 = imgs(); ok("start " + s0, okst())
	var ng = tl.find_child("NewGroup"); var names = ng.get_parent().get_children().map(func(c): return c.name); ok("order %s" % [names], names.slice(0, 8) == [&"AddLayerGroup", &"CloneLayer", &"FrameSeparator", &"AddFrame", &"CopyFrame", &"LayerSeparator", &"NewGroup", &"GroupSeparator"] and names.size() == 9)
	var cases = {[4]: "A B<G C<G G D<X X E", [0, 5]: "B<G C<G G D A<X E<X X", [0, 1]: "C<G A<G B<G G D E", [2, 1]: "A B<X C<X X<G G D E", [1, 2, 3, 0]: "A<X B<G C<G G<X X D E", [0, 2, 4]: "B<G G A<X C<X D<X X E", [0, 1, 2, 3, 4, 5]: "A<X B<G C<G G<X D<X E<X X"}
	cases[[0, 1]] = "A<X B<X X<G C<G G D E"
	for c in cases:
		pr.selected_cels = c.map(func(i): return [1, i]); pr.change_cel(1, c[0]); var cur = pr.current_layer
		NewGroupButton.group_layers(pr, PackedInt32Array(c)); await w(3); var g = pr.layers[pr.current_layer]; var gn = g.name; g.name = "X"; await w(1)
		ok("%s -> %s" % [c, st()], st() == cases[c] and okst() and g is GroupLayer and g.expanded and pr.current_frame == 1); g.name = gn
		var i1 = imgs(); ok("contents", i1.size() == i0.size() and i0.all(func(x): return x in i1))
		await undo(); ok("undo", st() == s0 and imgs() == i0 and okst() and pr.current_layer == cur); await redo(); ok("redo", pr.layers[pr.current_layer] == g and okst()); await undo()
	# clicking
	pr.selected_cels.clear(); pr.change_cel(0, 4); await w(2); ng.pressed.emit(); await w(3); ok("click " + st(), pr.layers.size() == 7 and pr.layers[5] is GroupLayer and okst()); await undo()
	# a real drag of two layers
	pr.selected_cels = [[0, 4], [0, 5]]; pr.change_cel(0, 5); await w(3); var b = tl.layer_vbox.get_child(0).main_button; tl.timeline_scroll.ensure_control_visible(b); await w(3)
	var a = b.get_global_rect().get_center(); var to = ng.get_global_rect().get_center()
	await mouse(a, null, 0); await mouse(a, true); await mouse(a + Vector2(20, 0)); await mouse(a + Vector2(40, 0)); await mouse(to - Vector2(3, 0)); await mouse(to); await w(5)
	print("DBG dragging ", get_viewport().gui_is_dragging(), " ", get_viewport().gui_get_drag_data()); var hl = tl.drag_highlight; ok("highlight", hl.visible and hl.get_global_rect().is_equal_approx(ng.get_global_rect())); await shot("drag")
	await mouse(to + Vector2(0, -300)); await w(3); ok("highlight gone", not hl.visible); await mouse(to); await w(2); await mouse(to, false, 0); await w(4)
	ok("dropped " + st(), pr.layers.size() == 7 and pr.layers[6] is GroupLayer and pr.layers[4].parent == pr.layers[6] and pr.layers[5].parent == pr.layers[6] and not hl.visible and okst()); var gb = tl.layer_vbox.get_child(0); await get_tree().create_timer(.2).timeout; ok("group is in view", tl.timeline_scroll.get_global_rect().grow(1).encloses(gb.main_button.get_global_rect()) and gb.main_button.button_pressed); await shot("group"); await undo(); ok("one undo", st() == s0 and okst())
	# duplicating several layers
	pr.selected_cels = [[0, 0], [0, 3]]; pr.change_cel(0, 3); tl._on_CloneLayer_pressed(); await w(3); print("DBG clone ", st()); ok("clone several", pr.layers.size() == 10 and pr.layers[4].parent == null and pr.layers[7] is GroupLayer and pr.layers[5].parent == pr.layers[7] and pr.layers[6].parent == pr.layers[7] and okst() and pr.frames[2].cels[4].image.get_data() == pr.frames[2].cels[0].image.get_data() and pr.frames[0].cels[4].image == pr.frames[1].cels[4].image and pr.frames[0].cels[4].image != pr.frames[0].cels[0].image); await undo(); ok("clone undo", st() == s0 and imgs() == i0)
	pr.selected_cels.clear(); pr.change_cel(0, 1); tl._on_CloneLayer_pressed(); await w(3); ok("clone one " + st(), pr.layers.size() == 7 and pr.layers[2].parent == pr.layers[4] and okst()); await undo()
	done()
