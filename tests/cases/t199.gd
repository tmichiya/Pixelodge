# the outer corners of menus, popups, dialogs and separate windows are round, and the small settings popups look like the other dialogs
const R = 8
func image(win):
	await w(4)
	for i in 40:
		var im = win.get_texture().get_image() if win.visible else null
		if im and im.get_size() == win.size and im.get_pixelv(im.get_size() / 2).a > .9: im.convert(Image.FORMAT_RGBA8); return im
		await w(2)
	return null
## Returns how many transparent pixels are in the corners, and outside of them.
func holes(im, r):
	var d = im.get_data(); var s = im.get_size(); var res = [0, 0]
	for y in s.y:
		var in_row = y < r or y >= s.y - r; var x = 0; var row = y * s.x * 4 + 3
		while x < s.x:
			if d[row + x * 4] < 255: res[0 if in_row and (x < r or x >= s.x - r) else 1] += 1
			x += 1
	return res
func radii(b): return [b.corner_radius_top_left, b.corner_radius_top_right, b.corner_radius_bottom_left, b.corner_radius_bottom_right]
func themes():
	var before = Themes.theme_index if "theme_index" in Themes else 0
	for i in [2, 11, 0]:
		Themes.change_theme(i); await w(4); var th = Global.control.theme
		for t in [[&"panel", &"PopupMenu"], [&"panel", &"PopupPanel"], [&"panel", &"SettingsPopup"], [&"embedded_border", &"Window"], [&"embedded_unfocused_border", &"Window"]]:
			var b = th.get_stylebox(t[0], t[1]); ok("theme %s: %s %s" % [i, t[1], radii(b)], radii(b) == [R, R, R, R] and b.shadow_size > 0)
		ok("theme %s: panels stay as they were" % i, radii(th.get_stylebox(&"panel", &"Panel")).max() <= 1 and radii(th.get_stylebox(&"panel", &"TooltipPanel")).max() <= 2)
		var p = th.get_stylebox(&"panel", &"SettingsPopup"); var q = th.get_stylebox(&"panel", &"PopupMenu"); ok("theme %s: settings have the colors of menus" % i, p.bg_color == q.bg_color and p.border_color == q.border_color and p.bg_color.a == 1)
		ok("theme %s: margins %s" % [i, p.content_margin_left], p.content_margin_left == 14 and p.content_margin_right == 14 and p.content_margin_top == 12 and p.content_margin_bottom == 12)
func separate(ui, p, n):
	ui.make_floating(p); await w(10); var f = ui.get_floating_window(p); f.size = Vector2i(700, 260); await w(4)
	var im = await image(f); if im == null: ok("%s is drawn %s" % [n, f.size], false); return
	var a = holes(im, R); ok(n + ": only the corners are transparent %s" % [a], a[0] > 40 and a[0] < 4 * R * R / 2 and a[1] == 0)
	ok(n + ": all of the corners", [Vector2i(0, 0), Vector2i(699, 0), Vector2i(0, 259), Vector2i(699, 259)].all(func(c): return im.get_pixelv(c).a == 0))
	var line = f.get_theme_color(&"border", &"Design"); ok(n + ": the border follows them", im.get_pixel(210, 0).to_html(false) == line.to_html(false) and im.get_pixel(2, 2).a > .5)
	f._frame.toggle_maximized(); await w(8); im = await image(f); a = holes(im, R) if im else [-1, -1]; ok(n + ": square while it is maximized %s" % [a], a == [0, 0]); f._frame.toggle_maximized(); await w(6)
	im = await image(f); a = holes(im, R) if im else [-1, -1]; ok(n + ": round again %s" % [a], a[0] > 40 and a[1] == 0); return f
func dialog(d, n):
	d.popup_centered(); await w(4); var im = await image(d); if im == null: ok("%s is drawn %s" % [n, d.size], false); return
	var a = holes(im, R); ok(n + ": only the corners are transparent %s" % [a], a[0] > 40 and a[1] == 0); d.hide(); await w(3)
func settings():
	var tl = Global.animation_timeline; var s = tl.timeline_settings; s.popup(Rect2i(200, 150, 10, 10)); await w(6)
	ok("the settings of the timeline have a background", s is PopupPanel and s.theme_type_variation == &"SettingsPopup")
	var rights = {}; var texts = {}
	for n in ["CelSizeSlider", "SettingsFrameRate", "PastOnionSkinning", "FutureOnionSkinning", "PastPlacement", "FuturePlacement", "OnionSkinningOpacity"]:
		var c = tl.get_node("%" + n); rights[c.get_global_rect().end.x] = n
		if c is PresetSlider: c = c.slider
		if c is ValueSlider: texts[c.get_global_rect().end.x] = n
	ok("right edges %s" % rights, rights.size() == 1); ok("numbers %s" % texts, texts.size() == 1)
	var labels = s.find_children("*", "Label", true, false).filter(func(l): return l.get_parent() is GridContainer); ok("%s names with a colon" % labels.size(), labels.size() == 7 and labels.all(func(l): return l.text.ends_with(":")))
	var list = tl.get_node("%SettingsFrameRate"); ok("the list of frame rates is left of the number", list.list_button.get_global_rect().end.x <= list.slider.get_global_rect().position.x + 1 and tl.fps_slider.list_button.get_index() == 1); s.hide(); await w(2)
	var locale = TranslationServer.get_locale(); TranslationServer.set_locale("ja")
	for t in ["Onion Skinning", "Frames", "Playback speed:", "Past frames:", "Future frames:"]: ok("%s is translated" % t, tr(t) != t)
	TranslationServer.set_locale(locale)
	ok("popups with a background", Global.brushes_popup is PopupPanel and Global.control.find_child("Tiles", true, false).options is PopupPanel)
	var e = load("res://src/UI/Dialogs/ImageEffects/OffsetScaleImage.tscn").instantiate(); ok("also for animated effects", e.get_node("AnimateDialog") is PopupPanel and e.get_node("AnimateDialog").theme_type_variation == &"SettingsPopup"); e.free()
func old_settings():
	var path = Global.OVERRIDE_FILE; var had = FileAccess.file_exists(path); var old = FileAccess.get_file_as_string(path) if had else ""; var before = Global.window_transparency
	for v in [true, false]:
		Global.window_transparency = not v; var f = FileAccess.open(path, FileAccess.WRITE); f.store_string("[display]\n\nwindow/subwindows/embed_subwindows=true\nwindow/per_pixel_transparency/allowed=%s\n" % v); f.close()
		Global._load_window_transparency(); await w(3); var c = ConfigFile.new(); c.load(path); ok("the preference is kept: %s" % v, Global.window_transparency == v and c.get_value("display", "window/per_pixel_transparency/main_window") == v and not c.has_section_key("display", "window/per_pixel_transparency/allowed"))
	Global.window_transparency = before; await w(2)
	if had: var f = FileAccess.open(path, FileAccess.WRITE); f.store_string(old); f.close()
	else: DirAccess.remove_absolute(path)
func _ready():
	await start(); await fresh(Vector2i(32, 32)); await themes(); await settings(); await old_settings()
	ok("windows can be transparent", WindowCorners.is_supported()); ok("the main window is not", not get_window().transparent_bg)
	var ui = Global.top_menu_container.main_ui; await separate(ui, Global.animation_timeline, "timeline")
	var f = await separate(ui, Global.control.find_child("Main Canvas", true, false), "canvas"); Global.transparent_checker.update_transparency(1.0); await w(3); var im = await image(f); ok("still round after the opacity was set", im and holes(im, R)[0] > 40)
	Global.shrink = 1.5; Global.control.set_display_scale(); await w(8); im = await image(f); var a = holes(im, R * 3 / 2) if im else [-1, -1]; ok("150%%: %s" % [a], a[0] > 100 and a[1] == 0); Global.shrink = 1.0; Global.control.set_display_scale(); await w(8)
	var root = get_tree().root; var embedded = root.gui_embed_subwindows; root.gui_embed_subwindows = false
	for n in ["Dialogs/SplashDialog", "Dialogs/ImageEffects/InvertColorsDialog"]:
		var d = load("res://src/UI/%s.tscn" % n).instantiate(); Global.control.add_child(d); await w(4); await dialog(d, n); d.queue_free(); await w(2)
	root.gui_embed_subwindows = embedded; done()
