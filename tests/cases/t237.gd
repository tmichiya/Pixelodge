# the tabs of the open files are as wide as the window, below all panels
var ui; var t
func gr(c): return c.get_global_rect()
func check(n):
	var win = Rect2(Vector2.ZERO, get_window().get_visible_rect().size); var bar = gr(t.window_bar.panel); var status = gr(t.status_bar.panel); var panels = ui._get_panels().map(func(p): return p.get_full_rect())
	ok("%s: from the left to the right %s" % [n, bar], bar.position.x == 0 and bar.end.x == win.end.x and bar.size.y == height)
	ok("%s: directly above the status bar" % n, status.position.y - bar.end.y == 2 and status.end.y == win.end.y)
	var last = panels.map(func(r): return r.end.y).max(); ok("%s: %s panels end above it %s" % [n, panels.size(), last], bar.position.y - last == 2)
	# every place at the lower end is a panel or a border between two panels
	var gaps = 0; for x in range(0, int(win.end.x)): if not panels.any(func(r): return r.end.y == last and r.grow_individual(1.1, 0, 1.1, 0).has_point(Vector2(x + .5, r.end.y - 1))): gaps += 1
	ok("%s: no gap at the lower end %s" % [n, gaps], gaps == 0)
var height
func _ready():
	await start(); await full_layouts(); t = Global.top_menu_container; ui = t.main_ui; get_window().size = Vector2i(1600, 1000); await w(12); height = gr(t.window_bar.panel).size.y; var tabs = Global.tabs
	for i in Global.layouts.size(): t.set_layout(i); await w(12); await check("layout %s" % i); await shot("t237_%s" % i)
	t.set_layout(0); await w(12); var before = ui.layout.clone()
	for s in [Vector2i(1000, 700), Vector2i(2200, 1200), Vector2i(1600, 1000)]: get_window().size = s; await w(12); await check("size %s" % s)
	# panels at other places, hidden, in windows and with a locked size
	var tl = Global.animation_timeline; var names = ["Palettes", "Color Picker", "Animation Timeline"]
	for n in names: var c = ui.get_node(n); ui.set_control_hidden(c, true); await w(8); await check("%s hidden" % n); ui.set_control_hidden(c, false); await w(8)
	for n in names + ["Tools"]: var c = ui.get_node(n); ui.make_floating(c); await w(8); await check("%s in a window" % n); ui.make_docked(c); await w(8)
	for m in [DockableLayout.MARGIN_LEFT, DockableLayout.MARGIN_RIGHT, DockableLayout.MARGIN_TOP, DockableLayout.MARGIN_BOTTOM]:
		var copy = before.clone(); copy.remove_node(ui.get_node("Palettes")); var leaf = copy.split_with_leaf(copy.root, m, .3 if m in [DockableLayout.MARGIN_LEFT, DockableLayout.MARGIN_TOP] else .7); leaf.push_name("Palettes"); ui.layout.copy_from(copy); ui.mark_layout_dirty(); ui.queue_sort(); await w(12); await check("palettes at side %s" % m)
	ui.layout.copy_from(before.clone()); ui.mark_layout_dirty(); ui.queue_sort(); await w(12); await check("back")
	# hidden rows leave no space
	var end = ui.get_global_rect().end.y; t._toggle_bar(t.Bars.WINDOW); await w(8); ok("no space while it is hidden", not t.window_bar.visible and ui.get_global_rect().end.y == end + height + 2 and gr(t.status_bar.panel).position.y - ui.get_global_rect().end.y == 2)
	t._toggle_bar(t.Bars.STATUS); await w(8); ok("both hidden", ui.get_global_rect().end.y == get_window().get_visible_rect().end.y); t._toggle_bar(t.Bars.WINDOW); await w(8); ok("at the lower end without the status bar", gr(t.window_bar.panel).end.y == get_window().get_visible_rect().end.y)
	t._toggle_bar(t.Bars.STATUS); await w(8); await check("shown again"); ok("not a panel", "WindowBar" not in ui.layout.get_names() and ui.find_child("WindowBar", true, false) == null)
	# tabs
	for i in 3: await fresh(Vector2i(8, 8))
	await w(5); var n = tabs.tab_count; ok("a tab for every file", n == Global.projects.size() and n >= 3)
	var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = tabs.global_position + tabs.get_tab_rect(1).get_center(); e.global_position = e.position; e.pressed = true; get_viewport().push_input(e); await w(2); e = e.duplicate(); e.pressed = false; get_viewport().push_input(e); await w(4); ok("a click changes the file", Global.current_project_index == 1 and tabs.current_tab == 1)
	for i in 30: tabs.add_tab("file with a long name %s" % i)
	await w(6); ok("many tabs do not make the window wider %s" % tabs.size, gr(t.window_bar.panel).size.x == get_window().get_visible_rect().size.x and tabs.get_offset_buttons_visible()); await check("many tabs"); for i in 30: tabs.remove_tab(tabs.tab_count - 1)
	done()
