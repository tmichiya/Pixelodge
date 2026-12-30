# while drawing, the canvas and the timeline show exactly what is in the cels, and undoing also updates them
const RED = Color(.9, .1, .2); var node
func layer_shows(project, index): # the uploaded layer has the pixels of the cel
	var c = project.frames[project.current_frame].cels[index]; var wanted = Image.create(project.size.x, project.size.y, false, Image.FORMAT_RGBA8); wanted.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset)
	var got = Global.canvas.layer_texture_array.get_layer_data(project.ordered_layers.find(index)); return got.get_data() == wanted.get_data()
func thumbnail_shows(c): var t = c.image_texture.get_image(); return t.get_size() == c.image.get_size() and t.get_data() == c.image.get_data()
func draw(n, points, project): # like Canvas._input, but not at the position of the real mouse
	var same = true; var c = project.get_current_cel(); node.draw_start(points[0]); Global.canvas.show_drawn_pixels()
	for p in points.slice(1): await w(2); same = same and layer_shows(project, project.current_layer) and thumbnail_shows(c); node.draw_move(p); Global.canvas.show_drawn_pixels()
	await w(2); same = same and layer_shows(project, project.current_layer) and thumbnail_shows(c); ok("shown while drawing, " + n, same); node.draw_end(points[-1]); await w(2)
	ok("shown afterwards, " + n, layer_shows(project, project.current_layer) and thumbnail_shows(c))
	var drawn = c.image.get_data(); await undo(); ok("shown after undo, " + n, c.image.get_data() != drawn and layer_shows(project, project.current_layer) and thumbnail_shows(c)); await redo(); ok("shown after redo, " + n, c.image.get_data() == drawn and layer_shows(project, project.current_layer) and thumbnail_shows(c))
func _ready():
	await start(); if Tools.get_tool(1).tool_node.name != "Pencil": Tools.assign_tool("Pencil", 1); await w(2)
	node = Tools.get_tool(1).tool_node; Tools.assign_color(RED, 1); node.set_config({"brush_type": 2, "brush_index": 2, "brush_size": 9, "brush_density": 100, "overwrite": false, "effect": 0, "fill_inside": false, "spacing_mode": false}); node.update_config()
	var line = [Vector2i(10, 10), Vector2i(30, 12), Vector2i(50, 40), Vector2i(70, 52), Vector2i(5, 30)]; var p = await fresh(Vector2i(64, 48))
	await draw("an empty cel", line, p)
	var img = Image.create(64, 48, false, Image.FORMAT_RGBA8); img.fill(Color(.2, .4, .8, .5)); paint(img); await w(3); await draw("a full cel", line, p)
	paint(img.get_region(Rect2i(0, 0, 9, 7)), Vector2i(20, 15)); await w(3); await draw("a small cel", line, p)
	paint(Image.create_from_data(80, 60, false, Image.FORMAT_RGBA8, PackedByteArray([9, 200, 90, 255]) + Image.create(80, 60, false, Image.FORMAT_RGBA8).get_data().slice(4)), Vector2i(-6, -5)); await w(3); await draw("a cel larger than the canvas", line, p)
	Global.animation_timeline.add_layer(PixelLayer.new(p), p); await w(3); await draw("a second layer", line, p); ok("the other layer is still shown", layer_shows(p, 0))
	# another change right after a stroke must be shown, too
	node.draw_start(line[0]); Global.canvas.show_drawn_pixels(); await w(2); node.draw_end(line[0]); await w(2); cel().image.set_pixel(3, 3, Color.GREEN); Global.canvas.update_texture(p.current_layer); await w(2); ok("a change after the stroke is shown", layer_shows(p, p.current_layer))
	cel().image.set_pixel(4, 4, Color.GREEN); Global.canvas.queue_redraw(); await w(2); ok("a change without a tool is shown", layer_shows(p, p.current_layer))
	var q = await fresh(Vector2i(30, 20), true); await draw("indexed mode", line, q)
	done()
