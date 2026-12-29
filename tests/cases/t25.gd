func isel(x, y): var p = Global.current_project; return p.selection_map.is_pixel_selected(Vector2i(x, y))
func n():
	var c = 0; var s = Global.current_project.size
	for i in s.x * s.y: c += int(isel(i % s.x, i / s.x))
	return c
func _ready():
	await start()
	var m = Global.top_menu_container.select_menu
	var pr = await fresh(Vector2i(12, 10)); paint(dots({Vector2i(3,3): Color.RED})); m.about_to_popup.emit(); ok("disabled", m.is_item_disabled(m.get_item_index(200)) and m.is_item_disabled(m.get_item_index(201)))
	await sel(Rect2i(3,3,2,2)); pr.selection_map.select_pixel(Vector2i(6,5)); pr.selection_map_changed()
	await p(m, "Copy selection"); await p(m, "Deselect"); ok("cleared", n() == 0)
	await p(m, "Paste selection"); ok("pasted %s" % n(), n() == 5 and isel(3,3) and isel(6,5) and not isel(6,4)); ok("image same", at(3,3) == Color.RED)
	await undo(); ok("undo", n() == 0); await redo(); ok("redo", n() == 5)
	var p2 = await fresh(Vector2i(5, 5)); await p(m, "Paste selection"); ok("smaller %s" % n(), n() == 4 and isel(4,4))
	var p3 = await fresh(Vector2i(3, 3)); await p(m, "Paste selection"); ok("outside moves %s" % n(), n() == 4 and isel(0,0))
	m.about_to_popup.emit(); ok("enabled", not m.is_item_disabled(m.get_item_index(201))); await p(m, "Select all"); ok("other items", n() == 9)
	done()
