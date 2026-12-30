func grab(n): await get_tree().create_timer(.3).timeout; get_window().get_texture().get_image().save_png("user://d_%s.png" % n)
func px(im, p): return im.get_pixelv(Vector2i(p))
func _ready():
	await start(); var tl = Global.animation_timeline; var pr = await fresh(Vector2i(16, 16)); var im = Image.create(16, 16, false, Image.FORMAT_RGBA8); im.fill_rect(Rect2i(2, 2, 9, 9), Color.RED); paint(im)
	for i in 4: tl.add_frame(); await w(3)
	tl.on_add_layer_list_id_pressed(0); await w(3); tl.on_add_layer_list_id_pressed(1); await w(3)
	pr.selected_cels.assign([[1, 0]]); pr.change_cel(1, 0); await w(8); await grab("tl")
	var shot = get_window().get_texture().get_image(); var blue = DesignColors.get_color(&"current_line"); var close = func(a, b): return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < .04
	var fb = tl.frame_hbox.get_child(1); var x = roundf(fb.get_global_rect().get_center().x)
	ok("line below the number %s" % px(shot, Vector2(x, fb.get_global_rect().end.y + 1)), close.call(px(shot, Vector2(x, fb.get_global_rect().end.y + 1)), blue))
	var x0 = roundf(tl.frame_hbox.get_child(3).get_global_rect().get_center().x); ok("no line at others", not close.call(px(shot, Vector2(x0, fb.get_global_rect().end.y + 1)), blue))
	var row = tl.cel_vbox.get_child(tl.cel_vbox.get_child_count() - 1); var cb = row.get_child(0); var cr = cb.get_global_rect()
	print("DBG rows ", x, " ", cr, " ", [-3,-2,-1,0,1,2,3].map(func(d): return px(shot, Vector2(x, cr.position.y + d)).to_html(false))); ok("line between rows", close.call(px(shot, Vector2(x, roundf(cr.position.y) - 1)), blue)); 
	var filled = cb; ok("filled", filled._has_content and filled.get_theme_stylebox("normal").bg_color in [cb.get_theme_stylebox("filled", "CelButton").bg_color, cb.get_theme_stylebox("filled_guide", "CelButton").bg_color])
	ok("empty", not row.get_child(3)._has_content); ok("pressed", row.get_child(1).button_pressed)
	# content changes the color at once
	pr.selected_cels.assign([[3, 0]]); pr.change_cel(3, 0); await w(3); paint(im); await w(5); ok("filled after drawing", row.get_child(3)._has_content)
	im.fill(Color(0, 0, 0, 0)); paint(im); await w(5); ok("empty after erasing", not row.get_child(3)._has_content)
	# the whole area of a cel can still be clicked
	ok("no gaps between the buttons", row.get_child(1).position.x == row.get_child(0).get_rect().end.x and row.get_child(0).size.x >= 32)
	# line follows
	pr.change_cel(4, 0); await w(5); shot = get_window().get_texture().get_image(); x = roundf(tl.frame_hbox.get_child(4).get_global_rect().get_center().x); ok("line follows", close.call(px(shot, Vector2(x, fb.get_global_rect().end.y + 1)), blue))
	# left mark of the rows
	var folder = DesignColors.get_color(&"folder"); var sel = DesignColors.get_color(&"selected")
	for lb in tl.layer_vbox.get_children():
		if not lb.is_visible_in_tree() or not tl.layer_vbox.get_parent().get_parent().get_parent().get_parent().get_global_rect().has_point(lb.get_global_rect().get_center()): continue
		var c = px(shot, lb.get_global_rect().position + Vector2(1, 3)); ok("mark %s" % c, close.call(c, folder if pr.layers[lb.layer_index] is GroupLayer else sel))
	for i in Themes.themes.size(): Themes.change_theme(i); await w(4); var t = Global.control.theme; ok("theme %s" % Themes.themes[i].name, t.get_stylebox("filled", "CelButton").bg_color != t.get_stylebox("normal", "CelButton").bg_color and (t.get_stylebox("pressed", "CelButton") is SharpFrame or t.get_stylebox("pressed", "CelButton").bg_color != t.get_stylebox("filled", "CelButton").bg_color))
	Themes.change_theme(2); await grab("tl_light"); Themes.change_theme(11); await w(3)
	# many frames, for the speed
	var t0 = Time.get_ticks_usec(); for i in 60: pr.change_cel(i % 5, 0); await get_tree().process_frame
	print("DBG switch ms ", (Time.get_ticks_usec() - t0) / 60000.0); done()
