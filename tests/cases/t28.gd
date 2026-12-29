func px(x, y): # color of a canvas pixel on the screen
	await w(4); RenderingServer.force_draw(); var v = Global.camera.get_viewport(); var i = v.get_texture().get_image(); var q = v.canvas_transform * Vector2(x + .5, y + .3); return i.get_pixelv(Vector2i(q))
func is_c(c, r, g, b): return absf(c.r - r) < .06 and absf(c.g - g) < .06 and absf(c.b - b) < .06
func _ready():
	await start()
	var m = Global.top_menu_container.view_menu; var tl = Global.animation_timeline; Global.show_guides = false
	var pr = await fresh(Vector2i(6, 4)); var full = Image.create(6,4,false,Image.FORMAT_RGBA8); full.fill(Color.RED); paint(full)
	tl.on_add_layer_list_id_pressed(0); await w(4); full.fill(Color.WHITE); paint(full); tl.on_add_layer_list_id_pressed(0); await w(4); paint(dots({Vector2i(5,1): Color.BLUE}, Vector2i(6,4)))
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(4); ok("covered %s" % await px(1,1), is_c(await px(1,1), 1, 1, 1))
	await p(m, "Show the active layer directly"); await p(m, "None"); ok("direct", is_c(await px(1,1), 1, 0, 0) and is_c(await px(5,1), 1, 0, 0))
	pr.layers[0].visible = false; Global.canvas.queue_redraw_all_layers(); ok("hidden layer", is_c(await px(1,1), 1, 0, 0))
	pr.selected_cels.clear(); pr.change_cel(0, 2); ok("only its pixels", is_c(await px(5,1), 0, 0, 1) and not is_c(await px(1,1), 1, 1, 1)); await p(m, "50%"); var c = await px(1,1); ok("50 %s" % c, c.r > .6 and c.r < .85); await shot("aid")
	var ex = pr.new_empty_image(); DrawingAlgos.blend_layers(ex, pr.frames[0]); ok("export same", ex.get_pixel(1,1) == Color.WHITE)
	await p(m, "Show the active layer directly"); ok("off", is_c(await px(1,1), 1, 1, 1))
	await p(m, "Display Layer Effects"); ok("effects item", not Global.display_layer_effects); await p(m, "Display Layer Effects")
	done()
