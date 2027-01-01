func _ready():
	await start()
	var t = Global.top_menu_container
	var R = Color.RED; var B = Color.BLUE; var G = Color(0,1,0)
	var pr = await fresh(); paint(dots({Vector2i(0,0): R, Vector2i(1,0): B, Vector2i(5,3): R}))
	Tools.assign_color(R, MOUSE_BUTTON_LEFT); Tools.assign_color(B, MOUSE_BUTTON_RIGHT)
	await key("Ctrl+H"); await w(10); var d = t.replace_color_dialog.node
	ok("key", d != null and d.visible); ok("one pair", d._pairs.size() == 1 and d._pairs[0].target_button.color == R)
	ok("preview", Global.canvas.preview_images.values()[0].get_pixel(0,0) == B); await shot("replace"); d.confirmed.emit(); d.hide(); await w()
	ok("replaced", at(0,0) == B and at(5,3) == B and at(1,0) == B and at(3,3).a == 0); await undo(); ok("undo", at(0,0) == R)
	d.popup_centered(); d._swap_check_box.button_pressed = true; d.confirmed.emit(); d.hide(); await w(); ok("swap", at(0,0) == B and at(1,0) == R); await undo()
	d._swap_check_box.button_pressed = false
	await sel(Rect2i(0,0,2,2)); d.popup_centered(); d.confirmed.emit(); d.hide(); await w(); ok("sel", at(0,0) == B and at(5,3) == R); await undo(); Global.canvas.selection.clear_selection(true)
	await p(t.project_menu, "Replace multiple colors..."); d = t.replace_colors_dialog.node; await w(5); d._add_assigned_colors(); d._pairs[1].target_button.color = B; d._pairs[1].new_button.color = G; await shot("replacem"); d.confirmed.emit(); d.hide(); await w(); ok("multi", at(0,0) == B and at(1,0) == G)
	d._pairs[1].removed.emit(); await w(); ok("removed", d._pairs.size() == 1)
	var big = Image.create(1024,1024,false,Image.FORMAT_RGBA8); big.fill(R); var s = Time.get_ticks_msec(); d.replace_colors(big, d._get_new_colors()); ok("big %s ms" % (Time.get_ticks_msec()-s), big.get_pixel(1000,1000) == B)
	done()
