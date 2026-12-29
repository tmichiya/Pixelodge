func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.layer_menu
	var pr = await fresh(); paint(dots({Vector2i(1,1): Color.RED})); pr.layers[0].name = "A"; pr.layers[0].opacity = .5
	m.about_to_popup.emit(); ok("nothing to paste", m.is_item_disabled(m.get_item_index(m.Options.PASTE)))
	tl.add_frame(); await w(3); paint(dots({Vector2i(2,2): Color.BLUE}))
	await p(m, "Copy layer"); paint(dots({Vector2i(3,3): Color.GREEN})); await p(m, "Paste layer")
	print("DBG ", pr.layers[1].name, pr.layers[1].opacity, pr.current_layer); ok("pasted", pr.layers.size() == 2 and pr.current_layer == 1 and pr.layers[1].name == "A (コピー)" and pr.layers[1].opacity == .5); ok("content", at(2,2) == Color.BLUE and at(3,3).a == 0)
	await undo(); ok("undo", pr.layers.size() == 1); await redo(); ok("redo", pr.layers.size() == 2)
	pr.selected_cels.clear(); pr.change_cel(0, 1); await w(); ok("frame 1", at(1,1) == Color.RED)
	await p(m, "Duplicate layer"); print("DBG ", pr.layers[2].name, at(1,1)); ok("duplicate", pr.layers.size() == 3 and pr.layers[2].name.begins_with("A (コピー) (") and at(1,1) == Color.RED)
	# a group with linked cels
	tl.on_add_layer_list_id_pressed(Global.LayerTypes.GROUP); await w(4); pr.layers[2].parent = pr.layers[3]; pr.layers[1].parent = pr.layers[3]
	pr.layers[2].link_cel(pr.frames[0].cels[2], {}); var ls = pr.frames[0].cels[2].link_set; pr.layers[2].link_cel(pr.frames[1].cels[2], ls); pr.frames[1].cels[2].set_content(pr.frames[0].cels[2].get_content(), pr.frames[0].cels[2].image_texture)
	await p(m, "Copy layer"); await p(m, "Paste layer"); ok("group", pr.layers.size() == 7 and pr.layers[4].parent == pr.layers[6] and pr.layers[6].parent == null)
	var a = pr.frames[0].cels[5]; var b = pr.frames[1].cels[5]; ok("links", a.link_set == b.link_set and a.image == b.image and a.link_set != ls and pr.layers[5].cel_link_sets.size() == 1)
	pr.selected_cels.clear(); pr.change_cel(0, 5); await p(m, "Duplicate layer"); ok("duplicate linked", pr.layers.size() == 8 and pr.frames[0].cels[6].image == pr.frames[1].cels[6].image); await undo()
	# another project: indexed, more frames, other size
	var p2 = await fresh(Vector2i(4, 3), true); tl.add_frame(); await w(3); tl.add_frame(); await w(3); p2.selected_cels.clear(); p2.change_cel(0, 0); await w()
	m.about_to_popup.emit(); ok("can paste", not m.is_item_disabled(m.get_item_index(m.Options.PASTE))); await p(m, "Paste layer"); ok("other project", p2.layers.size() == 4 and p2.frames[2].cels.size() == 4 and p2.layers[1].project == p2)
	p2.selected_cels.clear(); p2.change_cel(0, 1); await w(); var img = cel().image; ok("indexed %s" % at(1,1), img.is_indexed and at(1,1).r > .5 and p2.frames[2].cels[1].image.is_invisible())
	ok("source stays", pr.layers.size() == 7); await undo(); ok("undo 2", p2.layers.size() == 1); await redo(); await shot("lay")
	var d = p2.serialize(); ok("serialize", d.layers.size() == 4)
	done()
