func dis(sp): var i = sp.part_menu.get_item_index(8); return sp.part_menu.is_item_disabled(i)
func _ready():
	await start(); var top = Global.top_menu_container; var ui = top.main_ui; var sp = top.panel_toggles_menu._panels[3][0]; var pr = await fresh(Vector2i(32, 32)); for i in 3: Global.animation_timeline.add_frame()
	await w(5); if not top.panel_toggles_menu.are_shown(3): top.main_toolbar._buttons["toggle_sprite_panel"].pressed.emit()
	await w(8); var file = pr.file; var b = file.create_asset(); await w(5); b.frames.append(b.new_empty_frame()); print("ASSETS ", file.assets.size(), file.get_active_asset() == pr); if file.get_active_asset() != pr: file.set_active_asset(pr)
	await w(5); var mk = func(a, fr): var q = SpritePart.new(); q.asset = a; q.frame = a.frames[fr]; q.rect = Rect2i(0, 0, 32, 32); return q
	var s = file.sprites; var p1 = mk.call(pr, 2); var p2 = mk.call(b, 1); var cc = s.get_current()
	for k in 4:
		var f = SpriteClipFrame.new(); cc.frames.append(f)
		if k < 2: f.parts[cc.layers[0].id] = [p1, p2][k]
	s.changed.emit()
	await w(5)
	s.select_cell(0, 0); await w(2); sp._show_part_menu(); await w(3); ok("enabled", not dis(sp) and sp.part_menu.get_item_text(0) == "Edit the source image" and sp.part_menu.item_count == 9); await get_tree().create_timer(.4).timeout; await shot("es_menu"); if sp.part_menu.get_viewport() == null or not sp.part_menu.is_embedded(): sp.part_menu.get_texture().get_image().save_png("user://shot_es_pop.png")
	sp.part_menu.hide(); sp.part_menu.id_pressed.emit(8); await w(5); ok("same picture %s" % pr.current_frame, Global.current_project == pr and pr.current_frame == 2 and pr.selected_cels == [[2, 0]]); await shot("es1")
	s.select_cell(1, 0); sp.part_menu.id_pressed.emit(8); await w(5); await w(5); print('CAM ', Global.camera.zoom, Global.camera.offset); ok("visible", Global.camera.zoom.x > 5 and Global.camera.offset == Vector2(16, 16)); Global.camera.zoom = Vector2(7, 7); file.set_active_asset(pr); await w(5); file.set_active_asset(b); await w(5); ok("view is kept", Global.camera.zoom.x == 7); ok("other picture", Global.current_project == b and b.current_frame == 1 and b.selected_cels == [[1, 0]] and file.sprites == s and sp._sprites == s); Tools.assign_tool("Pencil", 1); await w(); Tools.assign_color(Color.RED, 1); await stroke(1, Vector2i(3, 3), Vector2i(5, 3)); ok("draws there", b.frames[1].cels[0].image.get_used_rect().size.x == 3); await w(3); ok("clip shows it", s.renderer.get_frame_image(s.get_current(), 1).get_pixel(s.get_current().get_part_rect(p2).position.x + 4, s.get_current().get_part_rect(p2).position.y + 3) == Color.RED); await shot("es2")
	s.select_cell(2, 0); sp._show_part_menu(); await w(2); ok("empty cell", dis(sp)); sp.part_menu.hide(); sp.edit_source(); await w(2); ok("nothing happens", Global.current_project == b)
	s.get_current().layers[0].inherits_parts = true; s.select_cell(3, 0); file.set_active_asset(pr); await w(3); sp._show_part_menu(); await w(2); ok("inherited", not dis(sp)); sp.part_menu.hide(); sp.edit_source(); await w(3); ok("inherited opens", Global.current_project == b)
	file.set_active_asset(pr); await w(3); b.frames.remove_at(1); s.select_cell(1, 0); sp._show_part_menu(); await w(2); ok("missing frame", dis(sp)); sp.part_menu.hide(); sp.edit_source(); ok("still here", Global.current_project == pr)
	done()
