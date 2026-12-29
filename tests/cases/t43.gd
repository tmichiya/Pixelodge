func _ready():
	await start(); var m = Global.top_menu_container.project_menu; var tl = Global.animation_timeline
	var r = m.get_children().filter(func(c): return c is CanvasRotationMenu)[0]
	for idxd in [false, true]:
		var pr = await fresh(Vector2i(8, 6), idxd); paint(dots({Vector2i(1,0): Color.RED})); tl.add_frame(); await w(4); paint(dots({Vector2i(7,5): Color.WHITE}))
		var C1 = Color.RED if not idxd else null
		await sel(Rect2i(0, 0, 3, 1))
		r.id_pressed.emit(1); await w(3); ok("right size", pr.size == Vector2i(6, 8)); ok("right f2", at(0, 7).a > .5); ok("selection %s" % pr.selection_map.get_used_rect(), pr.has_selection and pr.selection_map.get_used_rect() == Rect2i(5, 0, 1, 3))
		pr.selected_cels.clear(); pr.change_cel(0, 0); ok("right f1", at(5, 1).a > .5)
		await undo(); ok("undo", pr.size == Vector2i(8, 6) and at(1, 0).a > .5 and pr.selection_map.get_used_rect() == Rect2i(0, 0, 3, 1))
		r.id_pressed.emit(3); await w(3); ok("left", pr.size == Vector2i(6, 8) and at(0, 6).a > .5 and pr.selection_map.get_used_rect() == Rect2i(0, 5, 1, 3)); await undo()
		r.id_pressed.emit(2); await w(3); ok("180", pr.size == Vector2i(8, 6) and at(6, 5).a > .5 and pr.selection_map.get_used_rect() == Rect2i(5, 5, 3, 1)); await undo(); ok("undo 180", at(1, 0).a > .5)
		Global.canvas.selection.clear_selection(true); await w(3); await p(m, "Rotate 90° right"); ok("old command", pr.size == Vector2i(6, 8) and at(5, 1).a > .5 and not pr.has_selection); await undo()
	DrawingAlgos.resize_canvas(10, 10, 0, 0); await w(3); ok("resize still works", Global.current_project.size == Vector2i(10, 10)); await undo()
	done()
