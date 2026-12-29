func pal(cols):
	var q = Palette.new("p%s" % Time.get_ticks_usec(), 4, 2)
	for i in cols.size(): q.add_color(cols[i], i)
	return q
func idx(x, y): var c = cel(); return c.image.get_palette_index(Vector2i(x,y) - c.offset)
func _ready():
	await start(); var m = Global.top_menu_container.edit_menu; var S = Global.canvas.selection
	var A = pal([Color.RED, Color.GREEN, Color.BLUE, Color.WHITE]); var B = pal([Color.BLACK, Color.YELLOW, Color.CYAN])
	A.name = "ta"; B.name = "tb"; Palettes.palettes["ta"] = A; Palettes.palettes["tb"] = B; var idxd = func(n): await fresh(Vector2i(8,6)); Palettes.use_registered_palette(n); await w(3); Global.top_menu_container._color_mode_submenu_id_pressed(1); await w(3); return Global.current_project
	var pr = await idxd.call("ta"); paint(dots({Vector2i(1,1): Color.GREEN, Vector2i(2,1): Color.BLUE, Vector2i(3,1): Color.WHITE, Vector2i(1,2): Color.RED}))
	ok("src idx %s" % [[idx(1,1), idx(2,1), idx(3,1), idx(1,2)]], [idx(1,1), idx(2,1), idx(3,1), idx(1,2)] == [1,2,3,0])
	await sel(Rect2i(1,1,3,2)); S.copy(); S.clear_selection(); await w()
	var q = await idxd.call("tb"); ok("dest palette", cel().image.palette[1] == Color.YELLOW)
	await p(m, "Paste color indices"); S.transformation_handles.preview_transform.origin = Vector2(1, 1); S.transform_content_confirm(); await w(3)
	ok("pasted %s %s %s %s" % [at(1,1), at(2,1), at(3,1), at(1,2)], at(1,1) == Color.YELLOW and at(2,1) == Color.CYAN and at(3,1).a == 0 and at(1,2) == Color.BLACK); ok("indices", idx(1,1) == 1 and idx(2,1) == 2 and idx(1,2) == 0)
	await undo(); ok("undo", at(1,1).a == 0)
	S.clear_selection(); S.paste(); S.transformation_handles.preview_transform.origin = Vector2(1, 1); S.transform_content_confirm(); await w(3); ok("normal paste converts %s" % at(3,1), at(3,1).a > 0)
	S.clear_selection(true); await w(); S.copy(true); await p(m, "Paste color indices"); ok("merged copy", S.is_pasting); S.transform_content_cancel(); await w()
	var r = await fresh(Vector2i(8,6)); ok("rgba dest refused", not S.paste(false, true) and not S.transformation_handles.is_transforming()); paint(dots({Vector2i(1,1): Color.GREEN})); S.copy(); await w()
	Global.tabs.current_tab = Global.projects.find(q); await w(3); ok("rgba source refused", not S.paste(false, true)); ok("normal still ok", S.paste()); S.transform_content_cancel()
	Palettes.palettes.erase("ta"); Palettes.palettes.erase("tb"); done()
