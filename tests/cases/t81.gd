func demo():
	var pr = await fresh(Vector2i(48, 32)); pr.name = "sample"
	var im = Image.create(48, 32, false, Image.FORMAT_RGBA8); var cs = [Color("5b6ee1"), Color("6abe30"), Color("fbf236"), Color("d95763")]
	for y in 32: for x in 48:
		var d = Vector2(x - 24, y - 16).length()
		if d < 13: im.set_pixel(x, y, cs[int(d / 3.5) % 4])
	paint(im); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); pr.change_cel(0, 0); await w(5); Global.camera.fit_to_frame(pr.size); await w(5)
var ui; var t
func gr(c): return c.get_global_rect()
func panel_of(n):
	for i in range(0, ui._panel_container.get_child_count()):
		var q = ui._panel_container.get_child(i)
		if n in q.leaf.names: return q
func bars(): return t.window_bar.panel
func near(a, b): return absf(a - b) < 1.6
func column(n: String, edges = true):
	var b = gr(bars()); var c = gr(panel_of("Main Canvas"))
	ok(n + ": as wide as the window " + str(b), near(b.position.x, 0) and near(b.end.x, t.main.size.x))
	var tl = panel_of("Animation Timeline")
	if tl: ok(n + ": below the timeline", b.position.y >= gr(tl).end.y - 1 and gr(tl).position.y >= c.end.y - 1)
	ok(n + ": just above the status bar", near(b.end.y, gr(t.status_bar).position.y))
	if edges:
		ok(n + ": tools reach the tabs of the files", near(gr(panel_of("Tools")).end.y, b.position.y - 2))
		ok(n + ": right side reaches the tabs of the files", near(maxf(gr(panel_of("Palettes")).end.y, gr(panel_of("Left Tool Options")).end.y), b.position.y - 2))
	for bar in [t.dithering_toolbar, t.brush_size_toolbar]:
		var all = true
		for x in bar._container.get_children(): all = all and gr(bar).grow(1).encloses(gr(x))
		ok(n + ": all buttons inside " + bar.name, all)
	var above = [gr(panel_of("Main Canvas")).end.y]
	for q in ui._panel_container.get_children():
		if q.visible and gr(q).position.x > b.position.x - 1 and gr(q).end.x < b.end.x + 1: above.append(gr(q).end.y)
	ok(n + ": 2 pixels above the tabs of the files " + str(b.position.y - above.max()), is_equal_approx(b.position.y - above.max(), 2))
	var sp = t.status_bar.get_child(0); ok(n + ": 2 pixels above the status bar", is_equal_approx(gr(sp).position.y - b.end.y, 2) and is_equal_approx(b.position.y, gr(ui).end.y + 2))
	ok(n + ": status bar is full width", near(gr(sp).size.x, t.main.size.x) and near(gr(sp).end.y, t.main.size.y))
func _ready():
	await start(); await full_layouts(); t = Global.top_menu_container; ui = t.main_ui
	get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1920, 1080); get_window().position = Vector2i(6000, 100); await w(20); await demo()
	var ids = {}; for i in Global.layouts.size(): ids[Global.layouts[i].resource_path.get_file().get_basename()] = i
	for l in ["Default", "EDGE3"]:
		t.set_layout(ids[l]); await w(12); await column(l)
	ok("order", t.dithering_toolbar.global_position.y < t.brush_size_toolbar.global_position.y and t.brush_size_toolbar.global_position.y < t.window_bar.global_position.y)
	# splits
	var root = ui.layout.root.second; var old = root.percent; root.percent = .3; await w(8); await column("wider left"); root.percent = old
	var inner = root.second if root.second is DockableLayoutSplit and root.second.is_horizontal() else root.first
	if inner is DockableLayoutSplit:
		var o = inner.percent; inner.percent = .25; await w(8); await column("wider right"); await shot("bars_narrow"); inner.percent = o; await w(8)
	# narrow
	get_window().size = Vector2i(1000, 760); get_window().position = Vector2i(6000, 100); await w(12); await column("small window", false); await shot("bars_small")
	get_window().size = Vector2i(1920, 1080); get_window().position = Vector2i(6000, 100); await w(12); await column("large again")
	# scale
	get_window().content_scale_factor = 1.5; await w(12); await column("scale 1.5", false); await shot("bars_scale"); get_window().content_scale_factor = 1; await w(12)
	# floating and hidden
	var tl = ui.find_child("Animation Timeline", false)
	ui.make_floating(tl, Vector2i(6000, 1300)); await w(8); await column("floating timeline"); ui.make_docked(tl); await w(8); await column("docked timeline")
	ui.set_control_hidden(tl, true); await w(8); await column("hidden timeline"); ui.set_control_hidden(tl, false); await w(8)
	var mc = ui.find_child("Main Canvas", false)
	ui.make_floating(mc, Vector2i(6000, 1300)); await w(8)
	ok("floating canvas: bars as wide as the window", near(gr(bars()).size.x, t.main.size.x)); ui.make_docked(mc); await w(8); await column("docked canvas")
	var tools = ui.find_child("Tools", false); ui.set_control_hidden(tools, true); await w(8); ok("hidden tools: starts at the left " + str(gr(bars())), gr(bars()).position.x < 12); ui.set_control_hidden(tools, false); await w(8)
	# view menu
	var h = gr(bars()).size.y
	t._toggle_zen_mode(); await w(8); ok("zen: canvas fills " + str(gr(panel_of("Main Canvas"))), not bars().is_visible_in_tree() and near(gr(panel_of("Main Canvas")).end.y, gr(ui).end.y)); t._toggle_zen_mode(); await w(8); await column("after zen")
	var view = t.view_menu; var full = gr(ui).end.y; await p(view, "Status bar"); ok("hidden status bar: no space", near(gr(bars()).end.y, t.main.size.y)); await p(view, "Status bar"); await w(4); ok("status bar is back", near(gr(ui).end.y, full))
	for c in view.item_count: if view.get_item_id(c) == t.Bars.WINDOW: view.id_pressed.emit(view.get_item_id(c))
	await w(8); ok("hidden tabs: no space", not bars().is_visible_in_tree() and near(gr(ui).end.y, gr(t.status_bar).position.y) and near(gr(panel_of("Brush size")).end.y, gr(ui).end.y)); t._toggle_bar(t.Bars.WINDOW); await w(8); await column("tabs are back")
	for i in 25: var q = Project.new([], "a long file name %s" % i, Vector2i(4, 4)); q.layers.append(PixelLayer.new(q)); q.frames.append(q.new_empty_frame()); Global.projects.append(q)
	await w(10); await column("many files"); await shot("bars_files")
	t.set_layout(ids["Tallscreen"]); await w(12); await column("Tallscreen", false)
	get_window().size = Vector2i(800, 1000); get_window().position = Vector2i(6000, 100); await w(12); await column("Tallscreen tall", false); await shot("bars_tall")
	t.set_layout(ids["EDGE3"]); await w(5); done()
