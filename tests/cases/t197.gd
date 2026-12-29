# the band of the timeline: buttons and numbers in its center, narrow panels, and the opacity in the properties of the layer
var tl; var ui; var tw
func picture(win): await get_tree().create_timer(.35).timeout; return win.get_texture().get_image()
func near(a: Color, b: Color): return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < .02
# how far the drawn part of the control is from the center of the band, in pixels
func off(img, c: Control, bg: Color, s: float):
	var r = Rect2(c.get_global_rect().position * s, c.size * s); var top = 99999; var bottom = -1
	for y in range(ceili(r.position.y), floori(r.end.y)):
		for x in range(ceili(r.position.x), floori(r.end.x)):
			if absf(img.get_pixel(x, y).v - bg.v) > .25: top = mini(top, y); bottom = maxi(bottom, y)
	return (top + bottom + 1) / 2.0 - tl._header._row.get_global_rect().get_center().y * s
func band(n, win, s := 1.0):
	var img = await picture(win); var color = DesignColors.get_color(&"band"); var row = tl._header._row.get_global_rect(); var t = tl.get_global_rect()
	var y = int((row.position.y + 2) * s); ok("%s: the band reaches both ends" % n, near(img.get_pixel(ceili(t.position.x * s) + 1, y), color) and near(img.get_pixel(floori(t.end.x * s) - 2, y), color))
	ok("%s: other color than the layers" % n, not near(color, img.get_pixel(ceili(t.position.x * s) + 1, int((row.end.y + 5) * s))))
	var offs = []
	for c in ["GlobalVisibilityButton", "GlobalLockButton", "GlobalExpandButton", "AddFrame", "CopyFrame"]: offs.append(off(img, tl.get_node("%" + c), color, s))
	for c in tl.frame_hbox.get_children():
		if t.encloses(c.get_global_rect()): offs.append(off(img, c, color, s))
	ok("%s: centers %s" % [n, offs], offs.size() >= 6 and offs.all(func(o): return absf(o) <= .5 * ceilf(s) + .01))
	var f = tl.frame_hbox.get_child(Global.current_project.current_frame)
	if t.encloses(f.get_global_rect()):
		var x = int(f.get_global_rect().get_center().x * s); var line = DesignColors.get_color(&"current_line"); var gaps = 0
		for q in range(ceili(f.get_global_rect().end.y * s), floori(row.end.y * s)): gaps += int(not near(img.get_pixel(x, q), line))
		ok("%s: line without gaps %s" % [n, gaps], gaps == 0)
func fits(n):
	var t = tl.get_global_rect(); var layers = tl.layer_vbox.get_global_rect(); var cel = tl.cel_vbox.get_child(0).get_child(0).get_global_rect()
	ok("%s: starts at the left edge" % n, tl.get_node("TimelineContainer").position.x == 0 and tl.get_node("%GlobalVisibilityButton").global_position.x >= t.position.x)
	ok("%s: layers and first cel %s %s %s" % [n, t, layers, cel], t.grow(.5).encloses(Rect2(layers.position.x, t.position.y, layers.size.x, 1)) and cel.position.x >= layers.end.x and cel.end.x <= t.end.x + .5)
func _ready():
	await start(); ui = Global.top_menu_container.main_ui; var pr = await fresh(Vector2i(16, 16)); tl = Global.animation_timeline
	get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1500, 900); await w(15)
	# frames
	var add = tl.get_node("%AddFrame"); var copy = tl.get_node("%CopyFrame"); var numbers = tl.frame_hbox.get_global_rect()
	ok("left of the numbers", add.global_position.x < copy.global_position.x and copy.get_global_rect().end.x <= numbers.position.x + 1 and numbers.position.x - copy.get_global_rect().end.x < 14)
	add.pressed.emit(); await w(4); ok("adds", pr.frames.size() == 2); copy.pressed.emit(); await w(4); ok("copies", pr.frames.size() == 3)
	for b in [add, copy]:
		var action = b.shortcut.events[0].action; var before = pr.frames.size(); await key(InputMap.action_get_events(action)[0].as_text_keycode()); await w(4); ok("shortcut %s %s" % [action, pr.frames.size()], pr.frames.size() == before + 1)
	# without the band
	tl._on_keyframe_timeline_button_pressed(); await w(6); ok("next to the other buttons", add.is_visible_in_tree() and copy.is_visible_in_tree() and add.get_parent() == tl.get_node("%FrameButtons") and add.get_index() == 0 and copy.get_index() == 2)
	add.pressed.emit(); await w(4); ok("adds without the band", pr.frames.size() == 6); tl._on_keyframe_timeline_button_pressed(); await w(6); ok("back in the band", add.get_parent() == copy.get_parent() and copy.get_index() == 1 and copy.global_position.x > tl.get_node("%GlobalExpandButton").global_position.x)
	# opacity
	ok("no opacity in the band", tl.find_child("OpacitySlider", true, false) == null)
	var d = Global.control.find_child("LayerProperties"); var o = d.opacity_slider; var k = d.opacity_keyframe_button; var l = pr.layers[0]
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(3); var version = pr.undo_redo.get_version()
	d.layer_indices = PackedInt32Array([0]); d.popup_centered(); await w(4); ok("opens without a change", pr.undo_redo.get_version() == version and o.value == 100)
	ok("button at the right", k.is_visible_in_tree() and k.size.x == 16 and k.get_global_rect().position.x >= o.get_global_rect().end.x and absf(k.get_global_rect().get_center().y - o.get_global_rect().get_center().y) <= 1)
	k.pressed.emit(); await w(3); ok("keyframe", l.animated_params["opacity"].has(0) and k.texture_normal == KeyframeButton.KEYFRAME_ICON and not k.get_meta(KeyframeMark.META))
	o.value = 40; await w(3); ok("dot", k.get_meta(KeyframeMark.META) and is_equal_approx(l.opacity, .4)); d.hide(); await w(3)
	pr.selected_cels.clear(); pr.change_cel(4, 0); await w(3); d.layer_indices = PackedInt32Array([0]); d.popup_centered(); await w(4); ok("hollow", k.texture_normal == ShaderLoader.KEYFRAME_HOLLOW_ICON)
	o.value = 20; await w(2); ok("not recorded yet", k.get_meta(KeyframeMark.META)); k.pressed.emit(); await w(3); ok("recorded", is_equal_approx(l.animated_params["opacity"][4]["value"], .2) and not k.get_meta(KeyframeMark.META)); d.hide(); await w(3)
	pr.selected_cels.clear(); pr.change_cel(2, 0); await w(3); d.layer_indices = PackedInt32Array([0]); d.popup_centered(); await w(4); ok("opacity of the current frame %s" % o.value, absf(o.value - 60) < 1); d.hide(); await w(3)
	pr.selected_cels.clear(); pr.change_cel(4, 0); await w(3); await undo(); ok("undo", not l.animated_params["opacity"].has(4)); await redo(); ok("redo", l.animated_params["opacity"].has(4))
	# the color of the cels and the band
	pr.selected_cels.clear(); pr.change_cel(1, 0); await w(5); await band("docked", get_window())
	# floating
	ui.make_floating(tl); await w(15); tw = ui.get_floating_window(tl); tw.position = Vector2i(5000, 100); tw.size = Vector2i(900, 340); await w(15)
	ok("everything", tl.fps_slider.visible and not tl.playback_scroll_container.get_h_scroll_bar().visible); fits("wide"); await band("wide", tw)
	tw.size = Vector2i(660, 340); await w(15); ok("first without the frame rate", not tl.fps_slider.visible and not tl.playback_scroll_container.get_h_scroll_bar().visible); fits("middle")
	tw.size = Vector2i(440, 340); await w(15); ok("then fewer buttons", not tl.fps_slider.visible and tl.playback_scroll_container.get_h_scroll_bar().visible); fits("narrow")
	tw.size = Vector2i(100, 340); await w(15); fits("narrowest"); await band("narrowest", tw)
	var s = tl.get_node("%SettingsFrameRate"); tl.timeline_settings.popup(Rect2i(5000, 100, 10, 10)); await w(5); ok("frame rate in the settings", s.is_visible_in_tree() and s.slider.value == pr.fps); s.slider.value = 24; await w(3); ok("changes %s" % pr.fps, pr.fps == 24 and tl.fps_slider.slider.value == 24); tl.timeline_settings.hide(); await w(3)
	tw.size = Vector2i(900, 340); await w(15); ok("back", tl.fps_slider.visible and not tl.playback_scroll_container.get_h_scroll_bar().visible)
	# larger text
	Global.font_size = 20; Themes.apply_font_size(Global.control.theme); await w(10); fits("large text"); await band("large text", tw)
	tw.size = Vector2i(100, 340); await w(15); fits("large text, narrowest"); tw.size = Vector2i(900, 340)
	Global.font_size = 13; Themes.apply_font_size(Global.control.theme); await w(10); ui.make_docked(tl); await w(15)
	for x in [1.5, 2.0]: get_window().content_scale_factor = x; await w(15); await band("scale %s" % x, get_window(), x)
	get_window().content_scale_factor = 1; await w(8); done()
