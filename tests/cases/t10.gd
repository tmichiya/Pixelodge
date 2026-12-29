func _ready():
	await start()
	var t = Global.top_menu_container
	var R = Color.RED; var B = Color.BLUE
	var pr = await fresh(); paint(dots({Vector2i(1,1): R, Vector2i(5,4): R})); await key("Shift+N"); paint(dots({Vector2i(2,1): B}))
	await p(t.edit_menu, "Copy the merged visible layers")
	await key("Ctrl+Shift+V"); await w(5); var n = Global.current_project; ok("window %s" % n.size, n != pr and n.size == Vector2i(5,4) and at(0,0) == R and at(1,0) == B and n.has_changed and n.layers.size() == 1)
	Global.tabs.current_tab = Global.projects.find(pr); await w(5)
	await sel(Rect2i(0,0,3,3)); await p(t.edit_menu, "Copy the merged visible layers"); Global.canvas.selection.clear_selection(true)
	await p(t.edit_menu, "Paste in a new layer"); ok("layer", pr.layers.size() == 3 and pr.current_layer == 2 and pr.has_selection); Global.transform_content_confirmed.emit(); await w(); ok("pasted in place %s" % cel().offset, at(1,1) == R and at(2,1) == B and at(5,4).a == 0)
	Global.canvas.selection.clear_selection(true)
	paint(dots({Vector2i(3,3): B})); cel().shrink_to_content(); await p(t.edit_menu, "Copy"); var assets = pr.file.assets.size()
	await p(t.edit_menu, "Paste in a new asset"); await w(5); n = Global.current_project; ok("asset %s" % n.size, n.file == pr.file and n.file.assets.size() == assets + 1 and n.size == Vector2i(1,1) and at(0,0) == B)
	await key("Shift+N"); await undo(); ok("undo in asset", n.layers.size() == 1)
	var acts = Keychain.actions; ok("actions", acts.has(&"levels") and acts.has(&"undo") and acts[&"levels"].group == "Image menu" and InputMap.has_action(&"levels")); await key("Ctrl+H"); await w(5); ok("ctrl h", t.replace_color_dialog.node.visible)
	done()
