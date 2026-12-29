func near(a, b): return absf(a.r-b.r) < .012 and absf(a.g-b.g) < .012 and absf(a.b-b.b) < .012 and absf(a.a-b.a) < .012
func _ready():
	await start(); var t = Global.top_menu_container; var pr = await fresh(Vector2i(8, 6))
	var src = {Vector2i(0,0): Color.RED, Vector2i(1,0): Color(0.2, 0.6, 0.4), Vector2i(2,0): Color(.5,.5,.5), Vector2i(3,0): Color.WHITE, Vector2i(4,0): Color(0,0,1,.5)}
	paint(dots(src)); await p(t.project_menu, "Unify hue..."); await w(4); var d = t.unify_hue_dialog.node; ok("open", d.visible); await shot("hue")
	for h in [120, 200]:
		if h != 120: await p(t.project_menu, "Unify hue..."); await w(3)
		var s = d.find_children("*", "", true, false).filter(func(x): return x is ValueSlider and x.max_value == 359)[0]; s.value = h; await w(2); d.confirmed.emit(); d.hide(); await w(6)
		var good := true
		for k in src:
			var e = Color.from_hsv(h / 360.0, src[k].s, src[k].v, src[k].a)
			if not near(at(k.x, k.y), e): good = false; print("DBG ", k, at(k.x, k.y), e)
		ok("hue %s" % h, good); ok("empty stays", at(5,5).a == 0); await undo(); ok("undo", near(at(0,0), Color.RED))
	done()
