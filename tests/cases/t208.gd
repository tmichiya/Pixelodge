# blend modes in the properties of layers, and the row of the tags of the timeline
func modes(): return Global.current_project.layers.map(func(l): return l.blend_mode)
func _ready():
	await start(); var B = BaseLayer.BlendModes; var pr = Project.new([], "m", Vector2i(8, 8)); var g = GroupLayer.new(pr, "G"); var h = GroupLayer.new(pr, "H")
	for n in ["A", "B", "C"]: pr.layers.append(PixelLayer.new(pr, n))
	pr.layers[2].parent = g; pr.layers.append(g); pr.layers.append(h); g.blend_mode = 0; h.blend_mode = 0
	for i in 5: pr.layers[i].index = i
	pr.frames.append(pr.new_empty_frame()); pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5)
	var tl = Global.animation_timeline; var btn = func(i): return tl.layer_vbox.get_children().filter(func(b): return b.layer_index == i)[0]
	var props = Global.control.find_child("LayerProperties"); var ob: OptionButton = props.editor.blend_modes_button; var ur = pr.undo_redo; var N = B.NORMAL
	var pick = func(id): ob.select(ob.get_item_index(id)); ob.item_selected.emit(ob.get_item_index(id))
	var select = func(a): pr.selected_cels.assign(a.map(func(i): return [0, i])); pr.change_cel(0, a[0]); await w(2)
	var open = func(i): btn.call(i).popup_menu.id_pressed.emit(0); await w(3)
	ok("no dropdown in the timeline", tl.find_children("*", "OptionButton", true, false).filter(func(x): return tl.get_node("%LayerTools").is_ancestor_of(x)).is_empty())
	await select.call([1]); await open.call(1); var names = range(ob.item_count).filter(func(i): return ob.is_item_separator(i)).map(func(i): return ob.get_item_text(i))
	ok("groups %s" % [names], names == ["Darken", "Lighten", "Contrast", "Inversion", "Component", "Masking"] and ob.item_count == 29 and ob.get_item_index(B.PASS_THROUGH) == -1 and ob.get_selected_id() == N)
	await shot("bl_props")
	var bad = []
	for m in B.values():
		if m == B.PASS_THROUGH: continue
		pick.call(m); await w(1)
		if modes() != [0, m, 0, 0, 0]: bad.append(m)
		BlendModeMenu.fill_button(ob, props.editor.layers); if ob.get_selected_id() != m: bad.append(-m)
	ok("all modes %s" % [bad], bad.is_empty() and ur.get_current_action_name() == "Set Blend Mode"); pick.call(N); await w(1)
	# the picture
	props.hide(); await w(2); pr.frames[0].cels[0].image.fill(Color(.5, .5, .5)); pr.frames[0].cels[1].image.fill(Color(.5, .5, .5)); for i in 2: pr.frames[0].cels[i].update_texture()
	Global.canvas.queue_redraw_all_layers(); await w(3)
	var pic = func(): var im = Image.create_empty(8, 8, false, Image.FORMAT_RGBA8); DrawingAlgos.blend_layers(im, pr.frames[0]); return im.get_pixel(0, 0).r
	await select.call([1]); await open.call(1); var c = ur.get_current_action(); pick.call(B.MULTIPLY); await w(3); ok("picture %s" % pic.call(), absf(pic.call() - .25) < .01 and ur.get_current_action() == c + 1)
	pick.call(B.MULTIPLY); ok("same mode adds no step", ur.get_current_action() == c + 1); props.hide(); await undo(); ok("undo %s" % [modes()], modes() == [0, 0, 0, 0, 0] and absf(pic.call() - .5) < .01); await redo(); ok("redo", modes() == [0, B.MULTIPLY, 0, 0, 0]); await undo()
	# more than one layer
	pr.layers[2].blend_mode = B.SCREEN; pr.layers[0].blend_mode = B.ADD; await select.call([2, 0]); await open.call(0); ok("shows the current layer %s" % ob.get_selected_id(), ob.get_selected_id() == B.SCREEN)
	c = ur.get_current_action(); pick.call(B.HUE); await w(2); ok("both %s" % [modes()], modes() == [B.HUE, 0, B.HUE, 0, 0] and ur.get_current_action() == c + 1); props.hide(); await undo(); ok("undo both", modes() == [B.ADD, 0, B.SCREEN, 0, 0])
	await open.call(1); pick.call(B.DARKEN); await w(2); ok("not selected layer only %s" % [modes()], modes() == [B.ADD, B.DARKEN, B.SCREEN, 0, 0]); props.hide(); await undo()
	# groups
	await select.call([3, 4]); await open.call(3); ok("pass through first", ob.get_item_id(0) == B.PASS_THROUGH and tr(ob.get_item_text(0)) != ""); pick.call(B.PASS_THROUGH); await w(2); ok("groups pass through", modes().slice(3) == [B.PASS_THROUGH, B.PASS_THROUGH]); props.hide()
	await select.call([3, 1]); await open.call(3); ok("not for other layers", ob.get_item_index(B.PASS_THROUGH) == -1 and ob.selected == -1); props.hide(); await undo(); ok("undo groups", modes().slice(3) == [0, 0])
	# without undo
	Global.layer_blend_mode_undoable = false; await select.call([1, 2]); await open.call(1); c = ur.get_current_action(); var v = ur.get_version(); pick.call(B.OVERLAY); await w(2); ok("without undo", modes() == [B.ADD, B.OVERLAY, B.OVERLAY, 0, 0] and ur.get_current_action() == c and ur.get_version() == v); props.hide(); Global.layer_blend_mode_undoable = true
	# the menu
	var menu = Global.top_menu_container.find_children("*", "PopupMenu", true, false).filter(func(x): return "blend_mode_submenu" in x)[0].blend_mode_submenu; menu.about_to_popup.emit()
	var on = range(menu.item_count).filter(func(i): return menu.is_item_checked(i)); ok("menu %s %s" % [menu.item_count, on], menu.item_count == 29 and on.size() == 1 and menu.get_item_id(on[0]) == B.OVERLAY)
	menu.index_pressed.emit(menu.get_item_index(N)); await w(2); ok("menu changes", modes() == [B.ADD, 0, 0, 0, 0]); await undo(); ok("menu undo", modes() == [B.ADD, B.OVERLAY, B.OVERLAY, 0, 0])
	# the row of the tags
	var row = tl.tag_row; var body = tl.timeline_scroll; await w(5); var y0 = body.size.y; ok("no tags, no row", not row.visible); await shot("bl_notags")
	for i in 3: tl.add_frame(); await w(2)
	var tag = AnimationTag.new("run", Color.RED, 2, 3); var a: Array[AnimationTag] = [tag]; pr.animation_tags = a; await w(6)
	var chip = tl.tag_container.get_child(0); ok("row with tags %s %s" % [y0, body.size.y], row.visible and row.size.y >= 24 and body.size.y < y0 - 20)
	ok("above its frames %s %s" % [chip.global_position.x, tl.frame_hbox.get_child(1).global_position.x], absf(chip.global_position.x - tl.frame_hbox.get_child(1).global_position.x) <= 3 and row.get_global_rect().end.x <= tl.get_global_rect().end.x and tl.tag_scroll_container.global_position.x >= tl.layer_vbox.get_global_rect().end.x); await shot("bl_tags")
	tl.keyframe_timeline_button.pressed.emit(); await w(4); ok("no row with keyframes", not row.visible); pr.animation_tags = a; await w(3); ok("still no row", not row.visible); tl.keyframe_timeline_button.pressed.emit(); await w(5); ok("row is back", row.visible)
	tl.motion_bar.add_motion(pr.get_motions()[-1]); await w(6); ok("other motion, no row", pr.get_motions().size() == 2 and pr.get_current_motion() == pr.get_motions()[1] and not row.visible)
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(6); ok("first motion, row", row.visible); var none: Array[AnimationTag] = []; pr.animation_tags = none; tl.motion_bar.remove_motion(pr.get_motions()[1]); await w(6); ok("tags removed %s %s" % [y0, body.size.y], not row.visible and body.size.y == y0)
	pr.animation_tags = a; await w(4); await fresh(); await w(6); ok("other project, no row", not Global.animation_timeline.tag_row.visible); Global.tabs.current_tab = Global.projects.find(pr); await w(6); ok("back in the project, row", row.visible)
	# narrow
	get_window().size = Vector2i(900, 700); await w(10); var tools = tl.get_node("%LayerTools"); var over = tools.find_children("*", "Button", true, false).filter(func(x): return x.is_visible_in_tree() and not tl.get_global_rect().encloses(x.get_global_rect())); print("DBG narrow ", tl.size, tl.get_combined_minimum_size(), tools.size); ok("narrow", over.is_empty()); await shot("bl_narrow")
	get_window().size = Vector2i(1400, 900); await w(5); done()
