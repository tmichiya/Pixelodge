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
func px(f, l, x, y): var c = Global.current_project.frames[f].cels[l]; return c.image.get_pixel(x - c.offset.x, y - c.offset.y).to_html()
func _ready():
	await start(); pan = Global.control.find_child("Palettes", true, false); g = pan.palette_grid; Tools.picking_color_for = MOUSE_BUTTON_LEFT; var E = Palettes.editor; E.is_locked = false
	E.is_applied_to_image = false; pan.apply_to_image_button.set_pressed_no_signal(false); ok("off", not E.is_applied_to_image and not pan.apply_to_image_button.button_pressed)
	var pr = await fresh(Vector2i(8, 6)); await newpal("pp", {0: Color("ff0000"), 1: Color("00ff00"), 2: Color("ff0000")}, 4, 2); var d = dots({Vector2i(0, 0): Color("ff0000"), Vector2i(1, 0): Color("00ff00"), Vector2i(2, 0): Color("ff000080"), Vector2i(3, 0): Color("123456")})
	paint(d); Global.animation_timeline.add_frame(); await w(3); paint(d); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(4); paint(d); pr.layers[0].visible = false; pr.layers[0].locked = true
	pr.change_cel(0, 0); await w(3); await click(0); pick(Color("123456")); Palettes.editor.finish_editing(); await w(3); ok("off: image stays", px(0, 0, 0, 0) == "ff0000ff"); await undo()
	pan.apply_to_image_button.button_pressed = true; ok("on", E.is_applied_to_image); await shot("apply"); h0 = hist(); pick(Color("444444")); pick(Color("123456")); Palettes.editor.finish_editing(); await w(3)
	ok("all frames and layers", px(0, 0, 0, 0) == "123456ff" and px(1, 0, 0, 0) == "123456ff" and px(1, 1, 0, 0) == "123456ff"); ok("others stay %s" % px(0, 0, 2, 0), px(0, 0, 1, 0) == "00ff00ff" and px(0, 0, 2, 0) == "ff000080" and px(0, 0, 3, 0) == "123456ff" and px(0, 0, 5, 3) == "00000000"); ok("one step", hist() == h0 + 1 and cols()[0] == "123456")
	await undo(); ok("undo both", px(0, 0, 0, 0) == "ff0000ff" and px(1, 1, 0, 0) == "ff0000ff" and px(0, 0, 3, 0) == "123456ff" and cols()[0] == "ff0000"); await redo(); ok("redo both", px(1, 0, 0, 0) == "123456ff" and cols()[0] == "123456"); ok("texture", pr.frames[0].cels[0].image_texture.get_image().get_pixel(0, 0).to_html(false) == "123456"); await undo()
	pan.add_color_button.pressed.emit(); await w(2); Palettes.editor.arrange([0], 0, 6, 0); await w(3); ok("moving does not touch the image", px(0, 0, 0, 0) == "ff0000ff")
	# tilemap
	var tp = await fresh(Vector2i(8, 8)); await newpal("tt", {0: Color("ff0000")}, 4, 2); var ts = TileSetCustom.new(Vector2i(4, 4)); tp.tilesets.append(ts); var tl = LayerTileMap.new(tp, ts); Global.animation_timeline.add_layer(tl, tp); await w(4); var tc = tp.frames[0].cels[1]; ts.add_tile(dots({Vector2i(1, 1): Color("ff0000")}, Vector2i(4, 4)), null); tc.ensure_canvas_rect_in_bounds(Vector2i.ZERO, Vector2i(8, 8)); tc.set_index(tc.get_cell_at(Vector2i(1, 0)), 1, true, false, false, false); tc.update_cel_portions(); await w(3); var had = px(0, 1, 5, 1).left(6); await click(0); pick(Color("0000ff")); Palettes.editor.finish_editing(); await w(3); ok("tiles %s %s" % [had, px(0, 1, 5, 1).left(6)], ts.tiles[1].image.get_pixel(1, 1).to_html(false) == "0000ff" and had == "ff0000" and px(0, 1, 5, 1).left(6) == "0000ff"); await undo(); ok("undo tiles", ts.tiles[1].image.get_pixel(1, 1).to_html(false) == "ff0000" and px(0, 1, 5, 1).left(6) == "ff0000" and ts.tiles.size() == 2)
	# colors of palette files have 4 digits
	var rp = await fresh(Vector2i(8, 6)); var c4 = Color(0.851, 0.3412, 0.3882); var q4 = await newpal("four", {0: c4, 1: Color("010101")}, 4, 2); await stroke(1, Vector2i(0, 0), Vector2i(0, 0)); paint(dots({Vector2i(0, 0): c4, Vector2i(1, 0): Color(c4.to_html())})); var ra = px(0, 0, 0, 0); var rb = px(0, 0, 1, 0); print("DBG rounding ", ra, " ", rb); ok("used %s" % [PaletteColorTools.find_used_indices(rp, q4)], PaletteColorTools.find_used_indices(rp, q4) == PackedInt32Array([0]))
	pan.context_menu._select_in_image(c4); await w(2); ok("selected", rp.selection_map.is_pixel_selected(Vector2i(0, 0)) and rp.selection_map.is_pixel_selected(Vector2i(1, 0)) and not rp.selection_map.is_pixel_selected(Vector2i(2, 0))); await click(0); pick(Color("123456")); E.finish_editing(); await w(3); ok("rounded colors change", px(0, 0, 0, 0) == "123456ff" and px(0, 0, 1, 0) == "123456ff"); await undo(); ok("rounded colors are restored", px(0, 0, 0, 0) == ra and px(0, 0, 1, 0) == rb)
	# speed
	var big = await fresh(Vector2i(1000, 1000)); await newpal("bb", {0: Color("ff0000")}, 4, 2); var im = Image.create(1000, 1000, false, Image.FORMAT_RGBA8); im.fill(Color("ff0000")); paint(im); await click(0); var t0 = Time.get_ticks_msec(); E.edit_color(0, Color("00ff00"), true); E.finish_editing(); print("DBG 1 million pixels ms ", Time.get_ticks_msec() - t0); ok("big", px(0, 0, 999, 999) == "00ff00ff")
	Global.top_menu_container._color_mode_submenu_id_pressed(1); await w(4); ok("disabled when indexed", pan.apply_to_image_button.disabled); pan.apply_to_image_button.button_pressed = false; E.is_locked = true; done()
var h0
