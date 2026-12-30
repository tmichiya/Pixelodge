# what the swatches of the palette look like while colors are being dragged
var g; var pal
func center(i): return g.swatches[i].get_global_rect().get_center()
func ks(k, d): var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; Input.parse_input_event(e); await w(3)
func mv(pos, m = 1): var s = get_window().content_scale_factor; var e = InputEventMouseMotion.new(); e.position = pos * s; e.global_position = pos * s; e.button_mask = m; e.relative = Vector2(6, 6); Input.parse_input_event(e); await w(2)
func bt(pos, d): var s = get_window().content_scale_factor; var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = d; e.position = pos * s; e.global_position = pos * s; e.button_mask = 1 if d else 0; Input.parse_input_event(e); await w(2)
func begin(a): await mv(center(a), 0); await bt(center(a), true); await mv(center(a) + Vector2(8, 0)); await mv(center(a) + Vector2(12, 0)); await w(2)
func over(b): await mv(center(b) - Vector2(2, 2)); await mv(center(b)); await w(3)
func role(r): return g.swatches.filter(func(s): return s.drag_role == r).map(func(s): return s.index)
func inc():
	var d = {}
	for s in g.swatches: if s.incoming_color != null: d[s.index] = s.incoming_color.to_html(false)
	return d
func clean(): return g.swatches.all(func(s): return s.drag_role == 0 and s.incoming_color == null and s.drop_mode == -1)
func im(): await get_tree().create_timer(.3).timeout; return get_window().get_texture().get_image()
func newpal(n, cs, wd, ht):
	var p = Palette.new(n, wd, ht); p.is_project_palette = true
	for i in cs: p.colors[i] = Palette.PaletteColor.new(cs[i], i)
	Global.current_project.palettes[n] = p; Palettes.select_palette(n); Palettes.file_palettes_changed.emit(); await w(6); return p
# the colors of the frame of a swatch: pixels of the screen from the middle of a side to the inside
func side(i, img): var t = g.swatches[i].get_global_transform_with_canvas(); var s = get_window().content_scale_factor; var p = Vector2i((g.swatches[i].global_position * s).round()) + Vector2i(0, int(g.swatches[i].size.y * s / 4)); return range(5).map(func(x): return img.get_pixelv(p + Vector2i(x, 0)).to_html(false))
func _ready():
	await start(); g = Global.control.find_child("Palettes", true, false).palette_grid; Palettes.editor.is_locked = true; await fresh(); var drop = DesignColors.get_color(&"drop").to_html(false)
	pal = await newpal("pd", {0: Color("a03000"), 1: Color("00b050"), 2: Color("2040c0"), 3: Color("ffffff"), 5: Color(1, .5, 0, .5)}, 4, 3); var S = PaletteSwatch.DragRole.SOURCE; var P = PaletteSwatch.DragRole.PLACE
	ok("before", clean()); await begin(1); ok("source", role(S) == [1]); ok("places, also empty ones", role(P) == [0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11] and inc() == {})
	await over(2); ok("exchange", inc() == {1: "2040c0"} and g.swatches[2].drop_mode == 0); await shot("pd_exchange")
	await ks(KEY_CTRL, true); ok("copy", inc() == {} and g.swatches[2].drop_mode == 1 and role(S) == [1]); await ks(KEY_CTRL, false); ok("exchange again", inc() == {1: "2040c0"}); await ks(KEY_SHIFT, true); ok("insert", inc() == {} and g.swatches.any(func(s): return s.drop_mode == 2)); await ks(KEY_SHIFT, false); ok("and again", inc() == {1: "2040c0"})
	await over(6); ok("empty", inc() == {} and g.swatches[6].drop_mode == 0); await over(1); ok("itself", inc() == {} and role(S) == [1]); await over(5); ok("transparent", inc().size() == 1 and g.swatches[1].incoming_color.a < .6); await shot("pd_alpha")
	await mv(Vector2(500, 300)); await w(3); ok("outside", inc() == {} and role(S) == [1]); await over(2); await bt(center(2), false); await w(4); ok("dropped", clean() and pal.colors[1].color.to_html(false) == "2040c0" and pal.colors[2].color.to_html(false) == "00b050")
	await begin(0); await over(2); get_viewport().gui_cancel_drag(); await w(3); ok("canceled", clean() and pal.colors[0].color.to_html(false) == "a03000"); await bt(center(2), false); await w(2)
	# many colors
	g.selected_indices = PackedInt32Array([0, 1, 7]); await begin(0); ok("many", role(S) == [0, 1] and 7 in role(P)); await over(2); ok("both are exchanged %s" % [inc()], inc() == {0: "00b050", 1: "ffffff"}); await shot("pd_many"); await over(1); ok("moved by one %s" % [inc()], inc() == {0: "00b050"}); await over(8); ok("empty places", inc() == {}); get_viewport().gui_cancel_drag(); await w(3); ok("clean", clean()); await bt(center(8), false); g.selected_indices = PackedInt32Array()
	# one pixel at every scale
	if DisplayServer.get_name() != "headless":
		var old = get_window().content_scale_factor
		for s in [1.0, 1.1, 1.25, 1.4, 1.5]:
			get_window().content_scale_factor = s; await w(10); g.get_parent().ensure_control_visible(g.swatches[6]); await w(3); await begin(1); await over(2); var i = await im(); var width = SharpFrame.get_pixel_width(Vector2.ONE * s); i.save_png("user://shot_pd_%s.png" % roundi(s * 100))
			for k in [0, 6]: var x = side(k, i); var at = x.find(drop); ok("frame of %s at %s: %s" % [k, s, x], at in [0, 1] and x.slice(at, at + width).all(func(c): return c == drop) and x[at + width] != drop)
			get_viewport().gui_cancel_drag(); await w(2); await bt(center(2), false)
		get_window().content_scale_factor = old; await w(8)
	# a big palette
	var cs = {}; for i in 1024: cs[i] = Color.from_hsv(i / 1024.0, .7, .8)
	await newpal("big", cs, 32, 32); await begin(5); var worst = 0; for i in 60: var t0 = Time.get_ticks_usec(); g.show_drop_target(40 + i, 0); worst = maxi(worst, Time.get_ticks_usec() - t0)
	print("DBG worst ms ", worst / 1000.0); ok("fast %s" % worst, worst < 16000); var t1 = Time.get_ticks_usec(); g._mark_dragged_swatches(); ok("marks are fast", Time.get_ticks_usec() - t1 < 16000); await over(7); await shot("pd_big"); get_viewport().gui_cancel_drag(); await w(3); ok("clean at the end", clean()); await bt(center(7), false); done()
