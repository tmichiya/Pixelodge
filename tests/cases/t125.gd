var root
func mouse(pos: Vector2, button := 0, down := true, mask := 0, rel := Vector2.ZERO, shift := false):
	var e
	if button: e = InputEventMouseButton.new(); e.button_index = button; e.pressed = down
	else: e = InputEventMouseMotion.new(); e.relative = rel
	e.position = pos; e.global_position = pos; e.button_mask = mask; e.shift_pressed = shift
	Input.parse_input_event(e); await w(3)
func grab(n): await get_tree().create_timer(.3).timeout; get_window().get_texture().get_image().save_png("user://d_%s.png" % n)
func tc(n): return Global.control.find_child(n, true, false)
func drags():
	var v = SubViewport.new(); v.size = Vector2i(400, 100); add_child(v); var s = ValueSlider.new(); s.prefix = "Size:"; s.size = Vector2(300, 26); v.add_child(s); s.value = 50; await w(3)
	for t in [[Vector2(10, 13), 90.0, 80.0], [s._get_line_rect().position + Vector2(s._get_line_rect().size.x * .5, 0), s._get_line_rect().size.x * .25, 75.0]]:
		s.value = 50; var moves = [[t[0], 1, true], [t[0] + Vector2(4, 0), 0, true], [t[0] + Vector2(t[1], 0), 0, true], [t[0] + Vector2(t[1], 0), 1, false]]
		for m in moves:
			var e = InputEventMouseButton.new() if m[1] else InputEventMouseMotion.new()
			if m[1]: e.button_index = 1; e.pressed = m[2]
			e.position = m[0]; e.global_position = m[0]; e.button_mask = 1 if m[2] else 0; v.push_input(e, true); await w(1)
		ok("drag %s expected %s" % [s.value, t[2]], absf(s.value - t[2]) < 3)
	v.free()
func _ready():
	await start(); await full_layouts(); await w(20)
	# sliders keep every way of changing the value
	var dens = Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node.find_child("DensityValueSlider", true, false)
	ok("density slider", dens != null)
	dens.value = 50; await w(3); var r: Rect2 = dens.get_global_rect(); var c = r.get_center()
	await mouse(c, MOUSE_BUTTON_WHEEL_UP); await mouse(c, MOUSE_BUTTON_WHEEL_UP, false); ok("wheel up %s" % dens.value, dens.value > 50)
	await mouse(c, MOUSE_BUTTON_WHEEL_DOWN); await mouse(c, MOUSE_BUTTON_WHEEL_DOWN, false); ok("wheel down", dens.value == 50)
	await drags()
	await mouse(c, MOUSE_BUTTON_LEFT, true, 1); await mouse(c, MOUSE_BUTTON_LEFT, false); ok("typing", dens._line_edit.has_focus() and dens._line_edit.editable); await grab("typing")
	dens._line_edit.text = "33"; dens._line_edit.text_submitted.emit("33"); await w(3); ok("typed %s" % dens.value, dens.value == 33)
	var up: Rect2 = dens._value_up_button.get_global_rect(); ok("arrow visible", dens._value_up_button.visible)
	await mouse(Vector2(r.end.x - 8, r.position.y + 7), 0); await mouse(Vector2(r.end.x - 8, r.position.y + 7), MOUSE_BUTTON_LEFT, true, 1); await mouse(Vector2(r.end.x - 8, r.position.y + 7), MOUSE_BUTTON_LEFT, false); ok("arrow up %s" % dens.value, dens.value == 34)
	await mouse(Vector2(r.end.x - 8, r.end.y - 7), MOUSE_BUTTON_LEFT, true, 1); await mouse(Vector2(r.end.x - 8, r.end.y - 7), MOUSE_BUTTON_LEFT, false); ok("arrow down %s" % dens.value, dens.value == 33); dens.value = 100
	for s in get_tree().root.find_children("*", "TextureProgressBar", true, false):
		if s is ValueSlider and s.is_visible_in_tree(): ok("height " + s.name, s.size.y >= 24)
	# active panel
	var dc = Global.control.find_child("DockableContainer"); var frame = tc("ActivePanelFrame"); if frame == null: frame = dc.get_parent().get_node("ActivePanelFrame")
	var pal = tc("Palettes"); await mouse(pal.get_global_rect().end - Vector2(6, 6), MOUSE_BUTTON_LEFT, true, 1); await mouse(pal.get_global_rect().end - Vector2(6, 6), MOUSE_BUTTON_LEFT, false)
	ok("palette panel is active", frame._panel != null and frame._panel.get_full_rect().has_point(pal.get_global_rect().get_center())); await grab("active")
	var tl = Global.animation_timeline; await mouse(tl.get_global_rect().end - Vector2(200, 30), MOUSE_BUTTON_LEFT, true, 1); await mouse(tl.get_global_rect().end - Vector2(200, 30), MOUSE_BUTTON_LEFT, false)
	ok("timeline is active", frame._panel.get_full_rect().has_point(tl.get_global_rect().get_center())); ok("frame lets the mouse through", frame.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	# tool buttons
	get_window().size = Vector2i(1400, 920); await w(10) # 900 is too low for all tools
	var tb = Tools._tool_buttons; for b in tb.get_children(): if b.visible: ok("tool hit area %s %s" % [b.name, b.size], b.size.x >= 28 and b.size.y >= 28)
	get_window().size = Vector2i(1400, 1000); await w(10); ok("large %s" % tb.get_child(3).size, tb.get_child(3).size == Vector2(32, 31))
	get_window().size = Vector2i(1000, 600); await w(10); ok("scrolled %s" % tb.get_child(3).size, tb.get_child(3).size.x >= 24 and tb.get_child(3).size.y >= 24); ok("no sideways scrolling", not tb.scroll_container.get_h_scroll_bar().visible)
	get_window().size = Vector2i(1400, 900); await w(10)
	Global.tool_button_size = Global.ButtonSize.BIG; await w(5); ok("big", tb.get_child(3).size == Vector2(36, 36)); Global.tool_button_size = Global.ButtonSize.SMALL; await w(5); ok("small", tb.get_child(3).size == Vector2(28, 28))
	# buttons without borders if they have no text
	var gto = Global.control.global_tool_options; ok("icon button", gto.pixel_perfect.theme_type_variation == &"IconButton" and gto.horizontal_mirror.theme_type_variation == SplitButton.MAIN_TYPE); ok("one row", gto.buttons.values().all(func(b): return b.global_position.y == gto.horizontal_mirror.global_position.y))
	# dialogs
	var tm = Global.top_menu_container
	var d = ConfirmationDialog.new(); d.dialog_text = "a"; add_child(d); d.popup_centered(Vector2i(300, 120)); await w(5)
	ok("primary", d.get_ok_button().theme_type_variation == &"PrimaryButton"); ok("ok is right of cancel", d.get_ok_button().global_position.x > d.get_cancel_button().global_position.x); ok("at the right", d.get_ok_button().get_global_rect().end.x > 300 - 24)
	var extra = d.add_button("Other"); await w(3); ok("other button", extra.get_global_rect().end.x <= d.get_cancel_button().global_position.x + 400 and d.get_ok_button().get_global_rect().end.x > 300 - 40)
	d.confirmed.connect(func(): set_meta("c", true)); d.get_ok_button().pressed.emit(); await w(3); ok("confirm", has_meta("c") and not d.visible); d.free()
	var f = FileDialog.new(); add_child(f); await w(2); ok("file dialog", f.get_ok_button().theme_type_variation == &"PrimaryButton"); f.free()
	# all themes
	for i in Themes.themes.size():
		Themes.change_theme(i); await w(4); var th = Global.control.theme; var bg = th.get_stylebox("panel", "PanelContainer").bg_color
		for q in [["font_color", "BoldLabel"], ["font_color", "Label"], ["font_unselected_color", "TabBar"], ["font_color", "ValueSlider"]]:
			var col = th.get_color(q[0], q[1]); var a = maxf(col.get_luminance(), 0); ok("theme %s %s %s" % [Themes.themes[i].name, q[1], absf(col.srgb_to_linear().get_luminance() - bg.srgb_to_linear().get_luminance())], (maxf(col.srgb_to_linear().get_luminance(), bg.srgb_to_linear().get_luminance()) + .05) / (minf(col.srgb_to_linear().get_luminance(), bg.srgb_to_linear().get_luminance()) + .05) > 3.0)
		var pb = th.get_stylebox("normal", "PrimaryButton").bg_color; var pt = th.get_color("font_color", "PrimaryButton"); ok("primary readable", absf(pb.get_luminance() - pt.get_luminance()) > .4)
		if i in [3, 5, 8]: await grab("theme%s" % i)
	Themes.change_theme(11); await w(3)
	Global.set_locale("ar_SA") if "ar_SA" in Global.loaded_locales else null; await w(10); await grab("rtl"); done()
