func near(a, b): return a.distance_to(b) < .01
func _ready():
	await start()
	var t = Global.top_menu_container; var c = Global.camera; var M = ScrollModeMenu.ScrollMode
	var pr = await fresh(Vector2i(100, 60)); var v = c.get_viewport_rect().size
	c.zoom = Vector2(2,2); c.offset = Vector2(1000, 1000); ok("free", c.offset == Vector2(1000,1000))
	await p(t.view_menu, "Stop at the edges (align to the center)"); ok("center %s" % c.offset, near(c.offset, Vector2(50, 30)))
	c.offset = Vector2(-9, 5); ok("stays", near(c.offset, Vector2(50,30)))
	await p(t.view_menu, "Stop at the edges (align to the top left)"); ok("top left", near(c.offset - v / 4, Vector2.ZERO))
	c.zoom = Vector2(20, 20); c.offset = Vector2(-50, -50); ok("edge tl", near(c.offset - v / 40, Vector2.ZERO)); c.offset = Vector2(500, 500); ok("edge br", near(c.offset + v / 40, Vector2(100,60)))
	c.toggle_horizontal_flip(); c.camera_angle = PI/2; c.offset = Vector2(500, 500); var w2 = Vector2(v.y, v.x) / 40; ok("rotated %s" % c.offset, near(c.offset + w2, Vector2(100, 60)))
	c.reset_view_transform(); c.offset = Vector2(50, 30); c.offset = Vector2(50,30); await p(t.view_menu, "Scroll right by edit unit 1"); ok("unit %s %s" % [c.offset, Global.grids[0].grid_size], near(c.offset, Vector2(50 + Tools.edit_unit.get_block(1).size.x, 30)) or c.offset.x > 50)
	c.zoom = Vector2(1, 1); ok("zoom out aligns", near(c.offset, v / 2))
	await p(t.view_menu, "Scroll past the edges"); c.offset = Vector2(-300, 0); ok("free again", c.offset == Vector2(-300, 0))
	await p(t.view_menu, "Scroll up by edit unit 1"); ok("up", c.offset.y < 0)
	done()
