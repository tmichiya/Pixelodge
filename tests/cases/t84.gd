var g; var pan; var P
func cols():
	var d = {}
	for i in Palettes.current_palette.colors: d[i] = Palettes.current_palette.colors[i].color.to_html(false)
	d.sort(); return d
func click(i, btn = MOUSE_BUTTON_LEFT, k = 0):
	var s = g.swatches[i]; g.get_parent().ensure_control_visible(s); await w(2); var pos = s.get_global_rect().get_center()
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = true; Input.parse_input_event(e); await w(1)
	for d in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = btn; e.pressed = d; e.position = pos; e.global_position = pos; e.alt_pressed = k == KEY_ALT; e.ctrl_pressed = k == KEY_CTRL; e.shift_pressed = k == KEY_SHIFT; Input.parse_input_event(e); await w(2)
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = false; Input.parse_input_event(e); await w(1)
	await w(3)
func pick(c): var cp = Global.control.find_child("Color Picker", true, false); cp._on_color_picker_color_changed(c)
func hist(): return Global.current_project.undo_redo.get_current_action()
func newpal(n, cs, wd = 4, ht = 2):
	var p = Palette.new(n, wd, ht); p.is_project_palette = true
	for i in cs: p.colors[i] = Palette.PaletteColor.new(cs[i], i)
	p.name = n; Global.current_project.palettes[n] = p; Palettes.select_palette(n); Palettes.file_palettes_changed.emit(); await w(5); return p
func main(): return Tools.get_assigned_color(MOUSE_BUTTON_LEFT).to_html(false)
func subc(): return Tools.get_assigned_color(MOUSE_BUTTON_RIGHT).to_html(false)
func center(i): return g.swatches[i].get_global_rect().get_center()
func ks(k, d): var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; Input.parse_input_event(e); await w(1)
func mv(pos, m = 1): var e = InputEventMouseMotion.new(); e.position = pos; e.global_position = pos; e.button_mask = m; e.relative = Vector2(6, 6); Input.parse_input_event(e); await w(2)
func bt(pos, d): var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = d; e.position = pos; e.global_position = pos; e.button_mask = 1 if d else 0; Input.parse_input_event(e); await w(2)
var marks
func drag(a, b, k = 0, pic = ""):
	var A = center(a); var B = center(b); await mv(A, 0); await bt(A, true); await mv(A + Vector2(8, 0)); await mv(A + Vector2(12, 0)); await mv(A.lerp(B, .5))
	if k: await ks(k, true)
	await mv(B - Vector2(2, 2)); await mv(B); await w(3); marks = g.swatches.filter(func(s): return s.drop_mode != -1).map(func(s): return [s.index, s.drop_mode])
	if pic: await shot(pic)
	await bt(B, false); await w(3)
	if k: await ks(k, false)
	await w(3)
func reset(): Global.current_project.undo_redo.clear_history(); pal.set_color_data(orig); pal.height = 3; pal.colors_max = 12; g.selected_indices = []; Global.palette_panel_updated.emit(); await w(3)
var pal; var orig
func _ready():
	await start(); pan = Global.control.find_child("Palettes", true, false); g = pan.palette_grid; Tools.picking_color_for = MOUSE_BUTTON_LEFT; Palettes.editor.is_locked = true
	get_window().size = Vector2i(1500, 950); get_window().position = Vector2i(6000, 100); await w(10)
	await fresh(); pal = await newpal("pp", {0: Color("a00000"), 1: Color("b00000"), 2: Color("c00000"), 3: Color("d00000"), 5: Color("e00000")}, 4, 3); orig = pal.get_color_data(); var o = cols()
	await drag(0, 6); ok("move to empty %s %s" % [cols(), marks], cols() == {1: "b00000", 2: "c00000", 3: "d00000", 5: "e00000", 6: "a00000"} and marks == [[6, 0]]); ok("marks removed", g.swatches.all(func(s): return s.drop_mode == -1)); await undo(); ok("undo move", cols() == o)
	await drag(0, 2); ok("swap %s" % cols(), cols() == {0: "c00000", 1: "b00000", 2: "a00000", 3: "d00000", 5: "e00000"}); await undo(); ok("undo swap", cols() == o)
	await drag(0, 2, KEY_CTRL, "drop_copy"); ok("copy %s %s" % [cols(), marks], cols() == {0: "a00000", 1: "b00000", 2: "a00000", 3: "d00000", 5: "e00000"} and marks == [[2, 1]]); await undo(); ok("undo copy", cols() == o)
	await drag(0, 2, KEY_SHIFT, "drop_insert"); ok("insert right %s %s" % [cols(), marks], cols() == {0: "b00000", 1: "c00000", 2: "a00000", 3: "d00000", 5: "e00000"} and marks == [[2, 2]]); await undo()
	await drag(5, 1, KEY_SHIFT); ok("insert left %s" % cols(), cols() == {0: "a00000", 1: "e00000", 2: "b00000", 3: "c00000", 4: "d00000"}); await undo(); ok("undo insert", cols() == o)
	# groups
	await click(0); await click(1, 1, KEY_CTRL); await click(0, 1, KEY_CTRL); ok("ctrl selects %s" % g.selected_indices, Array(g.selected_indices) == [1, 0] and cols() == o)
	await drag(0, 8, 0, "drop_group"); ok("group move %s %s" % [cols(), marks], cols() == {2: "c00000", 3: "d00000", 5: "e00000", 8: "a00000", 9: "b00000"} and marks == [[8, 0], [9, 0]]); ok("group stays selected", Array(g.selected_indices) == [8, 9]); await undo(); g.selected_indices = [0, 1]
	await drag(0, 1); ok("overlapping group %s" % cols(), cols() == {0: "c00000", 1: "a00000", 2: "b00000", 3: "d00000", 5: "e00000"}); await undo(); g.selected_indices = [0, 1]
	await drag(1, 3, KEY_SHIFT); ok("group insert %s" % cols(), cols() == {0: "c00000", 1: "d00000", 2: "a00000", 3: "b00000", 5: "e00000"}); await undo(); g.selected_indices = [2, 3]
	await drag(2, 11); ok("group beyond the end grows %s %s" % [cols(), pal.height], cols().get(12) == "d00000" and pal.height == 4); await undo(); ok("undo grow", pal.height == 3 and cols() == o)
	# escape
	await mv(center(0), 0); await bt(center(0), true); await mv(center(0) + Vector2(12, 0)); await mv(center(6)); await key("Escape"); await bt(center(6), false); ok("escape", cols() == o and g.swatches.all(func(s): return s.drop_mode == -1))
	# delete key
	g.selected_indices = [2, 3]; await mv(center(8), 0); await key("Delete"); ok("delete key %s" % cols(), cols() == {0: "a00000", 1: "b00000", 5: "e00000"} and g.selected_indices.is_empty()); await undo(); ok("undo delete", cols() == o)
	await click(5); await mv(center(8), 0); await key("Delete"); ok("delete one", not cols().has(5) and cols().size() == 4); await undo()
	await mv(Global.control.main_canvas_container.get_global_rect().get_center() if "main_canvas_container" in Global.control else Vector2(500, 300), 0); await key("Delete"); ok("delete elsewhere does not change the palette", cols() == o)
	# menu
	var m = pan.context_menu; Tools.assign_color(Color.WHITE, MOUSE_BUTTON_RIGHT); await click(1); await click(2, MOUSE_BUTTON_RIGHT); ok("menu opens, colors stay", m.visible and main() == "b00000" and subc() == "ffffff"); await shot("palette_menu"); if m.visible: m.get_texture().get_image().save_png("user://shot_palette_menu2.png")
	m.hide(); m.id_pressed.emit(m.SET_SECONDARY); await w(); ok("secondary", subc() == "c00000" and Palettes.right_selected_color == 2)
	m.open(2, []); m.hide(); m.id_pressed.emit(m.DUPLICATE); await w(4); ok("duplicate %s" % cols(), cols().get(4) == "c00000"); await undo()
	m.open(2, [2, 3]); m.hide(); m.id_pressed.emit(m.DELETE); await w(4); ok("delete group", cols().size() == 3); await undo()
	var clip = DisplayServer.clipboard_get(); m.open(3, []); m.hide(); m.id_pressed.emit(m.COPY_CODE); ok("copy", DisplayServer.clipboard_get() == "#d00000"); DisplayServer.clipboard_set(clip)
	m.open(3, []); m.hide(); m.id_pressed.emit(m.EDIT); await w(4); ok("edit", pan.hidden_color_picker.get_popup().visible and pan.edited_swatch_index == 3); pan.hidden_color_picker.get_popup().hide(); await w()
	paint(dots({Vector2i(1, 1): Color("d00000"), Vector2i(3, 2): Color("d00000"), Vector2i(4, 4): Color.WHITE})); m.open(3, []); m.hide(); m.id_pressed.emit(m.SELECT_IN_IMAGE); await w(4); var sm = Global.current_project.selection_map; ok("select in the image", sm.is_pixel_selected(Vector2i(1, 1)) and sm.is_pixel_selected(Vector2i(3, 2)) and not sm.is_pixel_selected(Vector2i(4, 4))); await undo(); ok("undo selection", not Global.current_project.has_selection)
	await click(9, MOUSE_BUTTON_RIGHT); ok("no menu on empty", not m.visible)
	# indexed
	await fresh(); pal = await newpal("ii", {0: Color.RED, 1: Color.GREEN, 5: Color.BLUE}, 4, 3); Global.top_menu_container._color_mode_submenu_id_pressed(1); await w(4); cel().resize_cel_image(Vector2i(8, 6), Vector2i.ZERO)
	for i in 3: cel().image.set_palette_index(Vector2i(i, 0), [0, 1, 5][i])
	var look = func(): return [at(0, 0), at(1, 0), at(2, 0)].map(func(c): return c.to_html(false))
	var idx = func(): return range(3).map(func(i): return cel().image.get_palette_index(Vector2i(i, 0)))
	await click(1, MOUSE_BUTTON_MIDDLE); var l0 = look.call(); await drag(1, 5); ok("indexed swap keeps the look %s %s" % [look.call(), idx.call()], look.call() == l0 and idx.call() == [0, 5, 1] and pal.transparent_index == 5); await undo(); ok("undo %s" % [idx.call()], look.call() == l0 and idx.call() == [0, 1, 5] and pal.transparent_index == 1)
	await drag(0, 7); ok("indexed move %s" % [idx.call()], look.call() == l0 and idx.call() == [7, 1, 5]); await undo(); await drag(5, 0, KEY_SHIFT); ok("indexed insert %s" % [idx.call()], look.call() == l0 and idx.call() == [1, 2, 0]); await undo(); ok("undo all", idx.call() == [0, 1, 5] and look.call() == l0); done()
