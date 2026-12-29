func near(a, b): return absf(a.r-b.r)<.01 and absf(a.g-b.g)<.01 and absf(a.b-b.b)<.01 and absf(a.a-b.a)<.01
func _ready():
	await start()
	var t = Global.top_menu_container; var m = t.project_menu
	var C = Color8(200, 100, 50)
	var pr = await fresh(); paint(dots({Vector2i(0,0): C, Vector2i(3,2): C}))
	await p(m, "Swap red and blue"); ok("rb %s" % at(0,0), near(at(0,0), Color8(50,100,200))); await undo(); ok("undo", near(at(0,0), C))
	await p(m, "Swap red and green"); ok("rg", near(at(0,0), Color8(100,200,50))); await undo()
	await p(m, "Swap blue and green"); ok("gb", near(at(0,0), Color8(200,50,100))); await undo()
	await sel(Rect2i(0,0,2,2)); await p(m, "Grayscale"); ok("gray %s" % at(0,0), near(at(0,0), Color8(124,124,124)) and near(at(3,2), C)); await undo()
	Global.canvas.selection.clear_selection(true)
	await p(m, "Adjust RGB"); await w(10); var d = t.rgb_dialog.node; ok("rgb dlg", d.visible); d._sliders[0].value = 40; d._sliders[2].value = -100; await shot("rgb"); d.confirmed.emit(); d.hide(); await w(); ok("rgb %s" % at(0,0), near(at(0,0), Color8(240,100,0))); await undo()
	await p(m, "Levels"); await w(10); d = t.levels_dialog.node; ok("hist", d._histogram.get_count(200) == 2 and d._histogram.get_count(100) == 2)
	d._sliders[0].value = 50; d._sliders[2].value = 150; await shot("levels"); d.confirmed.emit(); d.hide(); await w(); ok("levels %s" % at(0,0), near(at(0,0), Color8(255,128,0))); await undo(); ok("undo levels", near(at(0,0), C))
	d._sliders[0].value = 200; ok("black<white", d._sliders[2].value == 201)
	pr = await fresh(Vector2i(8,6), true); cel().resize_cel_image(Vector2i(8,6), Vector2i.ZERO); cel().image.set_palette_index(Vector2i(0,0), 3); await p(m, "Grayscale"); var i = cel().image.get_palette_index(Vector2i(0,0)); ok("indexed gray %s" % i, i >= 0 and near(at(0,0), cel().image.palette[i])); await undo(); ok("idx undo", cel().image.get_palette_index(Vector2i(0,0)) == 3)
	done()
