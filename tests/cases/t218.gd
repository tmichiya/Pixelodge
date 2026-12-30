# the column of the layers can be so narrow that only the icons are left, and a button hides the names
var tl; var pr; var col; var B
func row(i): return tl.layer_vbox.get_child(pr.layers.size() - 1 - i)
func center(c): return c.get_global_transform_with_canvas() * (c.size / 2)
func ev(pos, down = null):
	var e
	if down == null: e = InputEventMouseMotion.new(); e.button_mask = 1; e.relative = Vector2(1, 0)
	else: e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.button_mask = 1 if down else 0
	e.position = pos; e.global_position = pos; get_viewport().push_input(e, true); await w(1)
func click(pos): await ev(pos); await ev(pos, true); await ev(pos, false); await w(2)
func drag(to, header = false): # moves the divider so that the column has the width
	var split = tl.layer_frame_header_h_split if header else tl.layer_frame_h_split; var left = split.global_position.x; var y = split.global_position.y + split.size.y / 2; var a = Vector2(left + col.get_width() + 3, y)
	await ev(a); await ev(a, true); await ev(a.lerp(Vector2(left + to + 3, y), .5)); await ev(Vector2(left + to + 3, y)); await ev(Vector2(left + to + 3, y), false); await w(4)
func aligned(what):
	var a = tl.frame_hbox.get_child(0).global_position.x; var b = tl.cel_vbox.get_child(0).get_child(0).global_position.x; ok("%s: frames %s %s" % [what, a, b], absf(a - b) <= 1 and tl.layer_container.size.x == tl.layer_header_container.size.x and tl.layer_container.size.x == col.get_width())
	ok("%s: icons in one column" % what, range(pr.layers.size()).all(func(i): return absf(row(i).layer_type_texture_rect.global_position.x - row(0).layer_type_texture_rect.global_position.x) < 1))
func line(what): # the line of the current frame moved with the frames, nothing is left of the old one
	await get_tree().create_timer(.2).timeout; var im = get_viewport().get_texture().get_image(); var r = tl.frame_hbox.get_child(pr.current_frame).get_global_rect(); var color = DesignColors.get_color(&"current_line"); var found = []
	for x in range(int(r.position.x) - 60, int(r.position.x) + 300):
		var p = im.get_pixel(x, int(r.end.y) + 1); if absf(p.r - color.r) + absf(p.g - color.g) + absf(p.b - color.b) < .03: found.append(x)
	ok("%s: one line %s %s" % [what, found, r], found.size() == 2 and absf(found[0] + 1 - r.get_center().x) <= 1)
func icons(what): # nothing is cut off or covers something else, and the icon of the type is there
	var bad = []
	for i in pr.layers.size():
		var r = row(i); var area = r.main_button.get_global_rect(); var end = area.position.x - .1
		if not r.layer_type_texture_rect.visible: bad.append(["no icon", i])
		for c in r.layer_type_texture_rect.get_parent().get_children():
			if not c.visible: continue
			var q = c.get_global_rect(); if q.position.x < end - .1 or q.end.x > area.end.x + .1: bad.append([i, c.name, q, area])
			end = q.end.x
	ok("%s: icons %s" % [what, bad], bad.is_empty())
func names(): return range(pr.layers.size()).filter(func(i): return row(i).label.visible)
func icon(): return B.get_child(0).texture.resource_path.get_file()
func pic(n): await get_tree().create_timer(.35).timeout; get_viewport().get_texture().get_image().save_png("user://shot_t218_%s.png" % n)
func _ready():
	await start(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1500, 950); pr = await fresh(Vector2i(16, 16)); tl = Global.animation_timeline; col = tl.layer_column; B = tl.get_node("%LayerNamesButton"); var c = Global.config_cache; col.set_width(252); col._set_names_shown(true); await w(3)
	# layers in folders, with marks
	tl.on_add_layer_list_id_pressed(0); tl.on_add_layer_list_id_pressed(1); tl.on_add_layer_list_id_pressed(1); await w(4)
	pr.layers[0].parent = pr.layers[2]; pr.layers[1].parent = pr.layers[2]; pr.layers[2].parent = pr.layers[3]; pr.layers[1].clipping_mask = true; pr.layers[1].name = "a long name of a layer that does not fit"; pr.layers[1].add_effect(LayerEffect.new("Outline", preload("res://src/Shaders/Effects/OutlineInline.gdshaderinc"))); tl.project_changed(); await w(5)
	ok("at first %s" % col.get_width(), col.get_width() == 252 and col.shows_names and names() == [0, 1, 2, 3] and icon() == "layer_names_visible.svg"); aligned("at first"); icons("at first"); ok("marks", row(1).clipping_mask_icon.visible and row(1).layer_fx_texture_rect.visible and row(1).hierarchy_spacer.size.x == 48); await pic("first")
	ok("button at the right of the folder", B.get_index() == tl.get_node("%GlobalExpandButton").get_index() + 1 and B.size.x == 28 and B.is_visible_in_tree() and tr(B.tooltip_text) == "レイヤー名を表示")
	ok("only names that are cut off have a tooltip", row(1).main_button.tooltip_text == pr.layers[1].name and row(3).main_button.tooltip_text == "")
	# button
	await click(center(B)); ok("off", not col.shows_names and names().is_empty() and col.get_width() == 112 and icon() == "layer_names_hidden.svg"); aligned("off"); icons("off"); ok("tooltips", range(4).all(func(i): return row(i).main_button.tooltip_text == pr.layers[i].name)); await pic("off"); await line("off")
	ok("saved", c.get_value("timeline", "shows_layer_names") == false and c.get_value("timeline", "restored_layer_width") == 252)
	for i in [0, 2, 1, 3]: await click(center(row(i).layer_type_texture_rect)); ok("selects %s" % i, pr.current_layer == i)
	await click(center(B)); ok("on", col.shows_names and names() == [0, 1, 2, 3] and col.get_width() == 252)
	# divider
	await drag(330); ok("wider %s" % col.get_width(), col.get_width() == 330 and c.get_value("timeline", "layer_width") == 330); aligned("wider"); await line("wider")
	for x in [220, 180, 150, 130]: await drag(x, x == 180); ok("width %s %s" % [x, col.get_width()], col.get_width() == x and col.shows_names); icons("width %s" % x); aligned("width %s" % x)
	ok("some names are gone", names() == [3]); await pic("narrow"); await drag(300); await drag(60); ok("too narrow %s" % col.get_width(), col.get_width() == 112 and not col.shows_names and names().is_empty() and icon() == "layer_names_hidden.svg")
	await click(center(B)); ok("width before the drag", col.get_width() == 300 and col.shows_names); await click(center(B)); await drag(118); ok("not enough", col.get_width() == 112 and not col.shows_names); await drag(200); ok("wide enough", col.get_width() == 200 and col.shows_names and names().size() > 1)
	await drag(116); ok("almost nothing left", not col.shows_names and col.get_width() == 112 and col.restored_width == 200)
	# editing
	var r = row(1); r._show_rename_edit(); await w(3); var e = r.line_edit.get_global_rect(); var need = r._get_text_width(r.line_edit.get_theme_font("font"), r.line_edit)
	ok("editing above the frames %s %s" % [e, need], e.size.x >= need and e.position.x == r.main_button.global_position.x and absf(e.get_center().y - r.main_button.get_global_rect().get_center().y) <= 1 and not r.label.visible); await pic("edit")
	r.line_edit.text = "x"; await w(3); e = r.line_edit.get_global_rect(); await click(e.position + Vector2(e.size.x - 5, e.size.y / 2)); ok("click above a frame stays in the text field", r.line_edit.visible and r.line_edit.has_focus()); await w(2); ok("not too small", r.line_edit.size.x == 160)
	await key("Enter"); await w(2); ok("renamed", pr.layers[1].name == "x" and not r.line_edit.visible and not r.line_edit.top_level and not r.label.visible)
	await click(center(B)); r = row(3); r._show_rename_edit(); await w(2); ok("in the column if there is space %s" % r.label.size, r.line_edit.visible and (r.line_edit.top_level or r.main_button.get_global_rect().encloses(r.line_edit.get_global_rect()))); r._save_layer_name("y"); await w(2); ok("shown again", r.label.visible and r.label.text == "y")
	# keyframes
	await drag(240); tl._on_keyframe_timeline_button_pressed(); await w(5); ok("same width with keyframes", tl.layer_container.size.x == 240); await drag(200); tl._on_keyframe_timeline_button_pressed(); await w(5); ok("and back", col.get_width() == 200); aligned("after keyframes")
	# stored values
	for q in [[{"layer_size": 300}, 300, true], [{}, 252, true], [{"layer_size": 60}, 252, true], [{"layer_size": 60, "layer_width": 112, "restored_layer_width": 190, "shows_layer_names": false}, 112, false]]:
		for k in ["layer_size", "layer_width", "restored_layer_width", "shows_layer_names"]: if c.has_section_key("timeline", k): c.erase_section_key("timeline", k)
		for k in q[0]: c.set_value("timeline", k, q[0][k])
		var n = LayerColumn.new(tl); add_child(n); ok("stored %s %s" % [q[0], n.get_width()], n.get_width() == q[1] and n.shows_names == q[2]); if not q[2]: ok("restored", n.restored_width == 190); 
		n.free(); B.pressed.get_connections().filter(func(x): return not is_instance_valid(x["callable"].get_object())).map(func(x): B.pressed.disconnect(x["callable"]))
	col.set_width(252); col._set_names_shown(true); await w(4)
	# languages, scales, other timelines
	for s in [1.1, 1.4]: get_window().content_scale_factor = s; await w(8); await drag_to(150); icons("scale %s" % s); aligned("scale %s" % s); col.toggle_names(); await w(4); icons("off, scale %s" % s); aligned("off, scale %s" % s); col.toggle_names(); await w(4)
	get_window().content_scale_factor = 1; await w(8); done()
func drag_to(x): col.set_width(x); await w(4)
