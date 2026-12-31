# panels with a locked size leave no space behind
var ui; var top
func n(k): return top.ui_elements.filter(func(e): return e.name == k)[0]
func r(k): return ui._get_panel_of(n(k)).get_full_rect()
func size(x, y): get_window().size = Vector2i(x, y); await w(12)
func locks(): return ui.layout.size_locks.duplicate(true)
func lock(names, on = true): ui.set_size_locked(names.map(n), on); await w(5)
# points between the panels that are further away from all of them than half of the usual space
func holes():
	var a = Rect2i(ui.get_global_rect()); var rects = ui._get_panels().map(func(p): return p.get_full_rect()) + [top.window_bar.panel.get_global_rect()]; rects = rects.map(func(x): return x.grow(1.1)); var count = 0
	for y in range(a.position.y + 1, a.end.y - 1, 2): for x in range(a.position.x + 1, a.end.x - 1, 3): count += int(not rects.any(func(q): return q.has_point(Vector2(x + .5, y + .5))))
	return count
func filled(text):
	var c = holes(); ok("%s: no holes %s" % [text, c], c == 0)
	ok("%s: whole positions" % text, ui._get_panels().all(func(p): return p.get_full_rect().position == p.get_full_rect().position.round()))
func _ready():
	await start(); await full_layouts(); top = Global.top_menu_container; ui = top.main_ui; await fresh(); get_window().mode = Window.MODE_WINDOWED; await size(1600, 1000); await filled("at first")
	var all = ui._get_panels().map(func(p): return String(p.get_contents()[0].name)).filter(func(k): return k != "Main Canvas"); var right = ["Palettes", "Color Picker", "Left Tool Options", "Right Tool Options"]
	await lock(all); await filled("locked"); var saved = locks(); var before = {}; for k in all: before[k] = r(k)
	# the space at the bottom goes to the last panels
	await size(1600, 1090); await filled("larger"); ok("the last ones grow", r("Left Tool Options").size.y == before["Left Tool Options"].size.y + 90 and r("Right Tool Options").size.y == before["Right Tool Options"].size.y + 90 and r("Tools").size.y == before["Tools"].size.y + 90)
	ok("the others do not", r("Palettes") == before["Palettes"] and r("Color Picker") == before["Color Picker"]); ok("the toolbars are thin", ["Main toolbar", "Brush size", "Dithering"].all(func(k): return r(k).size.y == before[k].size.y))
	ok("nothing is saved", locks() == saved); await lock(all); ok("locked again", locks() == saved)
	await size(1450, 860); await filled("smaller"); await size(1600, 1000); ok("the same again", all.all(func(k): return r(k) == before[k]) and locks() == saved)
	# sizes from a time when the space between the panels was larger
	for k in all: if ui.layout.size_locks[k].y > 60: ui.layout.size_locks[k].y -= 4
	ui.queue_sort(); await w(8); await filled("older layout"); await lock(all, false); await lock(all)
	# panels side by side: the last one is as wide as the column
	ui.layout.size_locks["Right Tool Options"].x -= 30; ui.queue_sort(); await w(8); await filled("row"); ok("the right one is wider", r("Right Tool Options").end.x == r("Palettes").end.x and r("Left Tool Options").size.x == before["Left Tool Options"].size.x)
	# a toolbar below a column of locked panels stays thin
	await lock(all, false); ui.layout.split_with_node(ui.layout.get_leaf_for_node(n("Tools")), n("Brush size"), 3, 0.9); ui._layout_dirty = true; ui.queue_sort(); await w(12); var below = r("Brush size").position.y > r("Tools").position.y and r("Brush size").position.x == r("Tools").position.x
	await lock(all); var thin = r("Brush size").size.y; var high = r("Tools").size.y; await size(1600, 1080); await filled("toolbar at the end"); ok("toolbar %s %s stays thin %s" % [below, thin, r("Brush size").size.y], below and r("Brush size").size.y == thin and r("Tools").size.y == high + 80)
	await size(1600, 1000); await lock(all, false); ok("unlocked", ui.layout.size_locks.is_empty()); done()
