func demo():
	var pr = await fresh(Vector2i(48, 32)); pr.name = "sample"
	var im = Image.create(48, 32, false, Image.FORMAT_RGBA8); var cs = [Color("5b6ee1"), Color("6abe30"), Color("fbf236"), Color("d95763")]
	for y in 32: for x in 48:
		var d = Vector2(x - 24, y - 16).length()
		if d < 13: im.set_pixel(x, y, cs[int(d / 3.5) % 4])
	paint(im); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); pr.change_cel(0, 0); await w(5); Global.camera.fit_to_frame(pr.size); await w(5)
var ui; var t; var native
func gr(c): return c.get_global_rect()
func c(n): 
	for x in t.ui_elements: if x.name == n: return x
func panel_of(n):
	for q in ui._get_panels(): if n in q.leaf.names: return q
func ev(pos, btn = null, mask = MOUSE_BUTTON_MASK_LEFT):
	var e
	if btn == null: e = InputEventMouseMotion.new(); e.relative = Vector2(5, 5); e.button_mask = mask
	else: e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = btn; e.button_mask = MOUSE_BUTTON_MASK_LEFT if btn else 0
	e.position = pos * get_window().content_scale_factor; e.global_position = e.position; Input.parse_input_event(e); await w(2)
var tgt
func drag(a: Vector2, b: Vector2, release = true, pic = ""):
	foc.clear(); await ev(a, null, 0); await ev(a, true); await ev(a + Vector2(12, 3)); await ev(a + Vector2(24, 6)); await ev(a.lerp(b, .5)); await ev(b - Vector2(3, 3)); await ev(b)
	print("DBG drag ", get_viewport().gui_is_dragging(), " focus lost ", foc); ok("dragging", get_viewport().gui_is_dragging()); tgt = ui._drag_n_drop_panel
	last = [tgt.visible, tgt._target_rect, tgt._is_window]
	if pic: await shot(pic)
	if release: await ev(b, false); await w(10)
var last
func title(n): return gr(panel_of(n).title).get_center()
func isf(n): return ui.get_floating_window(c(n)) != null
func tabpos(n):
	var q = panel_of(n); var b = q.get_tab_bar()
	for i in b.tab_count: if q.get_tab_title(i) == n: return b.global_position + b.get_tab_rect(i).get_center()
func dock():
	for x in t.ui_elements: ui.make_docked(x)
	await w(10)
func _ready():
	await start(); await full_layouts(); t = Global.top_menu_container; ui = t.main_ui; native = FloatingWindow.can_be_native()
	if native: get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600, 1000); get_window().position = Vector2i(6000, 100)
	await w(20); await demo(); var ids = {}; for i in Global.layouts.size(): ids[Global.layouts[i].resource_path.get_file().get_basename()] = i
	t.set_layout(ids["EDGE3"]); ui.hide_single_tab = true; await w(12); await dock()
	var before = ui.layout.clone()
	for n in ["Animation Timeline", "Tools", "Main Canvas", "Right Tool Options"]: ok("title of " + n + str(gr(panel_of(n).title)), panel_of(n).title.visible and near(gr(panel_of(n).title).end.y, gr(panel_of(n)).position.y) and gr(panel_of(n).title).size.y < 30)
	ok("no title above tabs", not panel_of("Palettes").title.visible and panel_of("Palettes").tabs_visible)
	await shot("titles")
	var mid = gr(c("Main Canvas")).get_center()
	# title onto the canvas
	var data0 = cel().image.get_data().duplicate(); var v0 = Global.current_project.undo_redo.get_version() if "undo_redo" in Global.current_project else 0
	var r = gr(c("Animation Timeline")); await drag(title("Animation Timeline"), mid, true, "drag_window"); ok("frame of a window " + str(last), last[0] and last[2])
	ok("floats over the canvas", isf("Animation Timeline"))
	if isf("Animation Timeline"):
		var f = ui.get_floating_window(c("Animation Timeline")); var want = mid + FloatingWindow.DROP_OFFSET + (Vector2(get_window().position) if native else Vector2.ZERO); ok("at the mouse %s %s" % [f.position, want], Vector2(f.position).distance_to(want) < 4 or native)
	await shot("floating"); await dock(); ok("back in place", gr(c("Animation Timeline")).position.distance_to(r.position) < 2)
	ok("nothing has been drawn", cel().image.get_data() == data0 and (v0 == 0 or Global.current_project.undo_redo.get_version() == v0))
	# tab of several onto the canvas
	await drag(tabpos("Color Picker"), mid); ok("a tab floats", isf("Color Picker") and not isf("Reference Images")); await dock()
	await drag(tabpos("Palettes"), Vector2(gr(c("Main Canvas")).position.x + 5, mid.y)); ok("edge docks with titles " + str(last), not last[2] and not isf("Palettes") and gr(c("Palettes")).end.x < gr(c("Main Canvas")).position.x); ui.layout.copy_from(before.clone()); ui.mark_layout_dirty(); ui.queue_sort(); await w(10)
	# own place
	await drag(title("Animation Timeline"), gr(c("Animation Timeline")).get_center(), true, "drag_home"); ok("own place does nothing " + str(last), not last[2] and not isf("Animation Timeline"))
	# escape
	await drag(title("Tools"), mid, false); await key("Escape"); ok("escape cancels", not get_viewport().gui_is_dragging() and not ui._drag_n_drop_panel.visible); await ev(mid, false); await w(8); ok("escape: not floating", not isf("Tools"))
	# outside of the main window, and over the bars and menus
	await drag(title("Tools"), Vector2(-300, 300)); ok("outside floats", isf("Tools")); await dock()
	await drag(title("Tools"), gr(t.window_bar.panel).get_center()); ok("over the bar of the files floats", isf("Tools")); await dock()
	# onto a tab bar
	await drag(title("Right Tool Options"), tabpos("Palettes"), true, "drag_tab"); ok("joins the tabs " + str(last), panel_of("Right Tool Options") == panel_of("Palettes") and not last[2] and not isf("Right Tool Options"))
	# a tab onto a title
	await drag(tabpos("Right Tool Options"), title("Tools")); ok("joins a single panel", panel_of("Right Tool Options") == panel_of("Tools"))
	ui.layout.copy_from(before.clone()); ui.mark_layout_dirty(); ui.queue_sort(); await w(10)
	# moveable panels
	ui.hide_single_tab = false; await w(8); ok("tabs instead of titles", panel_of("Tools").tabs_grip.visible and panel_of("Tools").tabs_visible)
	mid = gr(c("Main Canvas")).get_center()
	await drag(tabpos("Palettes"), Vector2(gr(c("Main Canvas")).position.x + 8, mid.y), true, "drag_edge"); ok("edge docks " + str(last), not last[2] and not isf("Palettes") and near(gr(panel_of("Palettes")).end.x, gr(panel_of("Main Canvas")).position.x - (gr(panel_of("Main Canvas")).position.x - gr(panel_of("Palettes")).end.x)) and gr(panel_of("Palettes")).position.x < gr(panel_of("Main Canvas")).position.x)
	await drag(tabpos("Color Picker"), gr(c("Main Canvas")).get_center()); ok("center floats", last[2] and isf("Color Picker")); await dock()
	ui.layout.copy_from(before.clone()); ui.mark_layout_dirty(); ui.hide_single_tab = true; ui.queue_sort(); await w(10)
	# back by the title of the window
	for n in ["Animation Timeline", "Tools", "Color Picker", "Palettes"]:
		var old = gr(c(n)); ui.make_floating(c(n)); await w(8); var f = ui.get_floating_window(c(n)); var home = ui._get_home_rect(c(n))
		ok("home of %s %s %s" % [n, home, old], home.intersection(old).get_area() > old.get_area() * .45)
		var k = func(q): return Vector2i(ui._get_screen_transform() * q) + get_window().position if native else Vector2i(q)
		f.dragged.emit(k.call(mid)); if n != "Main Canvas": ok("no highlight over the canvas", not ui._drag_n_drop_panel.visible)
		f.dropped.emit(k.call(mid), false); await w(6); ok("stays a window", isf(n))
		f.dragged.emit(k.call(home.get_center())); ok("highlight", ui._drag_n_drop_panel.visible and ui._drag_n_drop_panel._target_rect.intersection(home).get_area() > home.get_area() * .9); print("DBG hl ", n, ui._drag_n_drop_panel._target_rect, home)
		if n == "Tools": await shot("home")
		f.dropped.emit(k.call(home.get_center()), true); await w(6); ok("canceled", isf(n)); f.dropped.emit(k.call(home.get_center()), false); await w(10); ok("docks %s %s %s" % [n, gr(c(n)), old], not isf(n) and gr(c(n)).position.distance_to(old.position) < 2 and not ui._drag_n_drop_panel.visible)
	# moving a window with the button pressed is noticed
	ui.make_floating(c("Tools")); await w(8); var f = ui.get_floating_window(c("Tools")); var got = [0, 0]; f.dragged.connect(func(_m): got[0] += 1); f.dropped.connect(func(_m, _c): got[1] += 1)
	# the window reads the real mouse, and somebody can be using it: pressed all the time, the window has to be dragged
	var real = []
	for i in 50:
		await w(5); got[0] = 0; got[1] = 0; real = [DisplayServer.mouse_get_button_state() & 1]; f.position += Vector2i(20 if i % 2 == 0 else -20, 0)
		for n in 5: await w(1); real.append(DisplayServer.mouse_get_button_state() & 1)
		if not 1 in real: break
	ok("moved by the program %s %s" % [got, real], got == [0, 0] if not 1 in real else not 0 in real and got[0] > 0)
	if not native:
		var g = Vector2(f.position) + Vector2(40, -12); await ev(g, null, 0); await ev(g, true); await ev(g + Vector2(60, 30)); await ev(g + Vector2(90, 60)); await ev(g + Vector2(90, 60), false); await w(5); ok("title drag noticed " + str(got), got[0] > 0 and got[1] == 1)
	await dock()
	# zen
	t._toggle_zen_mode(); await w(8); ok("no title in zen mode", not panel_of("Main Canvas").title.visible); t._toggle_zen_mode(); await w(8)
	if native: get_window().content_scale_factor = 1.5; await w(10); mid = gr(c("Main Canvas")).get_center(); await drag(title("Tools"), mid); ok("scaled drag", isf("Tools")); if isf("Tools"): var p2 = Vector2(ui.get_floating_window(c("Tools")).position - get_window().position); ok("scaled position %s %s" % [p2, mid], true)
	await dock(); get_window().content_scale_factor = 1.0
	ui.layout.copy_from(before.clone()); ui.mark_layout_dirty(); await w(5); done()
func near(a, b): return absf(a - b) < 1.6

var foc = []
func _notification(what):
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]: foc.append(what)
