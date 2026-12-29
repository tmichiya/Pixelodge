func px(x, y): await w(4); RenderingServer.force_draw(); var v = Global.camera.get_viewport(); var i = v.get_texture().get_image(); var q = v.canvas_transform * Vector2(x + .5, y + .3); return i.get_pixelv(Vector2i(q))
func is_c(c, r, g, b): return absf(c.r - r) < .06 and absf(c.g - g) < .06 and absf(c.b - b) < .06
func _ready():
	await start()
	var m = Global.top_menu_container.view_menu; var tl = Global.animation_timeline; Global.show_guides = false
	var pr = await fresh(Vector2i(6, 4)); paint(dots({Vector2i(1,1): Color.BLUE}, Vector2i(6,4))); tl.on_add_layer_list_id_pressed(0); await w(4); paint(dots({Vector2i(1,1): Color.RED, Vector2i(3,1): Color.RED}, Vector2i(6,4)))
	ok("top", is_c(await px(1,1), 1, 0, 0)); await p(m, "Check the lower layers"); ok("lower shown", is_c(await px(1,1), 0, 0, 1)); var o = await px(3,1); ok("top hidden", absf(o.r - o.b) < .05); ok("document unchanged", pr.layers[1].visible)
	await p(m, "Check the lower layers"); ok("back", is_c(await px(1,1), 1, 0, 0))
	await p(m, "Show the active layer directly"); await p(m, "Check the lower layers"); ok("with direct", is_c(await px(1,1), 0, 0, 1)); await p(m, "Check the lower layers"); ok("direct back", is_c(await px(1,1), 1, 0, 0) and Global.canvas.material.get_shader_parameter("direct_layer") == 1); await p(m, "Show the active layer directly")
	await p(m, "Check the lower layers"); pr.selected_cels.clear(); pr.change_cel(0, 0); ok("switching ends it", is_c(await px(1,1), 1, 0, 0) and Global.canvas.material.get_shader_parameter("hidden_layer") == -1)
	await p(m, "Check the lower layers"); o = await px(1,1); ok("bottom layer hidden", is_c(o, 1, 0, 0)); pr.layers[1].visible = false; Global.canvas.update_all_layers = true; Global.canvas.queue_redraw(); o = await px(1,1); ok("nothing left %s" % o, absf(o.r - o.b) < .05); await p(m, "Check the lower layers"); pr.layers[1].visible = true
	done()
