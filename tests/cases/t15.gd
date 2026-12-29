func _ready():
	await start()
	var t = Global.top_menu_container
	var pr = await fresh(); paint(dots({Vector2i(1,1): Color.RED})); pr.layers[0].new_cels_linked = true
	await p(t.frame_menu, "Add an empty frame"); ok("2 frames", pr.frames.size() == 2 and pr.current_frame == 1); ok("empty", at(1,1).a == 0 and cel().link_set == null)
	await undo(); ok("undo", pr.frames.size() == 1); await redo(); ok("redo", pr.frames.size() == 2)
	pr.change_cel(0); await w(); await p(t.frame_menu, "Add new frame"); ok("normal is linked", at(1,1) == Color.RED)
	await key("Alt+B"); ok("key", pr.frames.size() == 4 and at(1,1).a == 0)
	done()
