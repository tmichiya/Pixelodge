func _ready():
	await start()
	var m = Global.top_menu_container.project_menu
	var R = Color.RED; var B = Color.BLUE
	var subs = []
	for i in m.item_count:
		var s = m.get_item_submenu_node(i)
		if s is MoveMenu: subs.append(s)
	ok("3 menus", subs.size() == 3)
	var pr = await fresh(); paint(dots({Vector2i(0,0): R, Vector2i(7,2): B}))
	subs[0].id_pressed.emit(3); await w(); ok("shift", at(1,0) == R and at(7,2).a == 0 and at(0,2).a == 0); await undo(); ok("undo", at(7,2) == B)
	subs[1].id_pressed.emit(3); await w(); ok("cyclic", at(1,0) == R and at(0,2) == B); await undo()
	subs[1].id_pressed.emit(0); await w(); ok("cyclic up", at(0,5) == R and at(7,1) == B); await undo()
	await sel(Rect2i(0,0,3,3)); ImageCommands.shift(Vector2i(-1,-1), true); await w(); ok("sel cyclic", at(2,2) == R and at(7,2) == B); await undo(); ok("undo2", at(0,0) == R)
	subs[2].id_pressed.emit(1); subs[2].id_pressed.emit(1); await w(); Global.transform_content_confirmed.emit(); await w(); ok("move sel %s" % pr.selection_map.get_used_rect(), at(0,2) == R and pr.selection_map.get_used_rect().position == Vector2i(0,2))
	await undo(); ok("one undo", at(0,0) == R)
	Global.canvas.selection.clear_selection(true); await w()
	subs[2].id_pressed.emit(3); await w(); ok("move cel", at(1,0) == R and at(8,2) == B); await undo(); ok("undo3", at(0,0) == R)
	pr = await fresh(); paint(dots({Vector2i(0,0): R})); cel().shrink_to_content(); subs[2].id_pressed.emit(4); await w(); ok("center %s" % cel().offset, at(3,2) == R)
	await sel(Rect2i(3,2,2,2)); ImageCommands.move(Vector2i(3,2)); subs[2].id_pressed.emit(4); Global.transform_content_confirmed.emit(); await w(); ok("center sel %s" % pr.selection_map.get_used_rect(), pr.selection_map.get_used_rect().position == Vector2i(3,2) and at(3,2) == R)
	subs[0].id_pressed.emit(4); await w(); ok("dialog", subs[0]._dialog.visible); subs[0]._offset_slider.value = Vector2(1, 1); await shot("shift"); subs[0]._dialog.hide(); subs[0]._dialog.confirmed.emit(); await w(); ok("dialog shift", at(4,3) == R)
	pr = await fresh(Vector2i(8,6), true); cel().resize_cel_image(Vector2i(8,6), Vector2i.ZERO); cel().image.set_palette_index(Vector2i(7,0), 3); ImageCommands.shift(Vector2i(1,0), true); await w(); ok("idx", cel().image.get_palette_index(Vector2i(0,0)-cel().offset) == 3)
	done()
