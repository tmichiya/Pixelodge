func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.layer_menu
	var pr = await fresh(); paint(dots({Vector2i(1,1): Color.RED})); for i in 3: tl.on_add_layer_list_id_pressed(0); await w(4)
	pr.layers[2].visible = false; paint(dots({Vector2i(4,4): Color.BLUE}))
	await p(m, "Above (no loop)"); ok("stops", pr.current_layer == 3)
	await p(m, "Below (no loop)"); ok("skips hidden", pr.current_layer == 1)
	await p(m, "Above (including hidden layers, no loop)"); ok("hidden", pr.current_layer == 2)
	await p(m, "Below (including hidden layers, no loop)"); await p(m, "Below (no loop)"); await p(m, "Below (no loop)"); ok("bottom", pr.current_layer == 0 and pr.selected_cels == [[0, 0]])
	Global.canvas.current_pixel = Vector2(4.5, 4.5); await p(m, "Select from the position of the cursor"); ok("cursor", pr.current_layer == 3)
	Global.canvas.current_pixel = Vector2(1.5, 1.5); m.id_pressed.emit(m.Options.SELECT_FROM_CURSOR); ok("cursor 2", pr.current_layer == 0)
	Global.canvas.current_pixel = Vector2(-5, 60); m.id_pressed.emit(m.Options.SELECT_FROM_CURSOR); ok("outside", pr.current_layer == 0)
	await p(m, "Select the layer below"); ok("loop version", pr.current_layer == 3)
	done()
