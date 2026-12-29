func px(x, y): # color of a canvas pixel on the screen
	await w(4); RenderingServer.force_draw(); var v = Global.camera.get_viewport(); var i = v.get_texture().get_image(); var q = v.canvas_transform * Vector2(x + .5, y + .3); return i.get_pixelv(Vector2i(q))
func is_c(c, r, g, b): return absf(c.r - r) < .06 and absf(c.g - g) < .06 and absf(c.b - b) < .06
func _ready():
	await start()
	var m = Global.top_menu_container.view_menu; var tl = Global.animation_timeline; Global.show_guides = false
	var pr = await fresh(Vector2i(6, 4)); paint(dots({Vector2i(1,1): Color.BLUE}, Vector2i(6,4))); tl.on_add_layer_list_id_pressed(0); await w(4)
	pr.selected_cels.clear(); pr.change_cel(0, 0); ok("off", is_c(await px(1,1), 0, 0, 1))
	await p(m, "Highlight the layer when switching"); pr.selected_cels.clear(); pr.change_cel(0, 1); await get_tree().create_timer(.7).timeout
	pr.selected_cels.clear(); pr.change_cel(0, 0); var c = await px(1,1); ok("highlighted %s" % c, c.r > .3 and c.b < .8); var o = await px(3,1); ok("others not %s" % o, absf(o.r - o.b) < .05)
	await get_tree().create_timer(.8).timeout; ok("fades", is_c(await px(1,1), 0, 0, 1) and Global.canvas.material.get_shader_parameter("highlighted_layer") == -1)
	tl.add_frame(); await w(3); ok("not for frames", Global.canvas.material.get_shader_parameter("highlighted_layer") == -1)
	await p(m, "Highlight the layer when switching"); pr.selected_cels.clear(); pr.change_cel(0, 1); ok("off again", Global.canvas.material.get_shader_parameter("highlighted_layer") == -1)
	done()
