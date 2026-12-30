extends Node
var fails := 0
var finished := false
func ok(n, c):
	print("PASS " if c else "FAIL ", n)
	if not c: fails += 1
func w(n := 3):
	for i in n: await get_tree().process_frame
func press(m, text):
	for i in m.item_count:
		var s = m.get_item_submenu_node(i)
		if m.get_item_text(i) == text and s == null:
			m.id_pressed.emit(m.get_item_id(i)); return true
		if s:
			if press(s, text): return true
	return false
func p(m, t):
	if not press(m, t): ok("item exists " + t, false)
	await w()
func key(k: String):
	var parts = k.split("+")
	for down in [true, false]:
		var e = InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(parts[-1]); e.physical_keycode = e.keycode; e.pressed = down
		if parts[-1].length() == 1 and parts.size() == 1: e.unicode = parts[-1].to_lower().unicode_at(0)
		e.ctrl_pressed = "Ctrl" in parts; e.shift_pressed = "Shift" in parts; e.alt_pressed = "Alt" in parts
		Input.parse_input_event(e); await w(2)
func shot(n):
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(.4).timeout
		get_viewport().get_texture().get_image().save_png("user://shot_%s.png" % n)
func start():
	if not Global.pixelorama_has_loaded: await Global.pixelorama_opened
	await w(3)
	for x in get_tree().root.find_children("*", "Window", true, false):
		if x.visible and not x is PopupMenu: x.hide()
	Global.pause_when_unfocused = false; get_tree().paused = false
	Global.dialog_open(false); Global.can_draw = true
	Keychain.change_profile(Keychain.profiles.find_custom(func(p): return p.name == "Default"))
# layouts with more panels than the default ones, for tests of the panels; the runner takes them back
func full_layouts():
	for l in Global.layouts:
		var p = "res://tests/runner/layouts/" + l.resource_path.get_file()
		if ResourceLoader.exists(p): l.layout_reset_path = p; l.reset()
	Global.top_menu_container.set_layout(Global.top_menu_container.selected_layout); await w(12)
func done():
	print("FAILS ", fails); finished = true
func fresh(sz := Vector2i(8, 6), indexed := false):
	var pr = Project.new([], "t%s" % Time.get_ticks_usec(), sz)
	pr.layers.append(PixelLayer.new(pr)); pr.frames.append(pr.new_empty_frame())
	Global.projects.append(pr); pr.change_project()
	Global.tabs.current_tab = Global.tabs.tab_count - 1; await w(5)
	if indexed: Global.top_menu_container._color_mode_submenu_id_pressed(1); await w(3)
	return pr
func cel(): return Global.current_project.get_current_cel()
func paint(img: Image, ofs := Vector2i.ZERO):
	var c = cel(); c.image.copy_from_custom(img, c.image.is_indexed); c.change_offset(ofs); Global.canvas.update_texture(Global.current_project.current_layer)
func at(x, y):
	var c = cel(); var q = Vector2i(x, y) - c.offset
	return c.image.get_pixelv(q) if Rect2i(Vector2i.ZERO, c.image.get_size()).has_point(q) else Color(0)
func dots(d: Dictionary, sz := Vector2i(8, 6)):
	var i = Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	for k in d: i.set_pixelv(k, d[k])
	return i
func undo(): Global.current_project.file.undo(); await w()
func redo(): Global.current_project.file.redo(); await w()
func sel(r: Rect2i): Global.canvas.selection.select_all(); Global.current_project.selection_map.clear(); Global.current_project.selection_map.select_rect(r); Global.current_project.selection_map_changed(); await w()
func stroke(tool, a: Vector2i, b: Vector2i):
	var n = Tools.get_tool(tool).tool_node
	n.draw_start(a); await w(1); n.draw_move(b); await w(1); n.draw_end(b); await w(2)
