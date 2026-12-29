func big(root):
	var out = {}
	for c in root.find_children("*", "Control", true, false) + [root]:
		if not c is Control or not c.is_visible_in_tree(): continue
		for pr in c.get_property_list():
			if pr.name.begins_with("theme_override_styles/"):
				var sb = c.get(pr.name); if sb is StyleBoxFlat and sb.corner_radius_top_left > 2: out[str(c.name) + pr.name.get_file()] = sb.corner_radius_top_left
	return out
func lum(c): c = c.srgb_to_linear(); return c.r * .2126 + c.g * .7152 + c.b * .0722
func con(a, b): var x = lum(a) + .05; var y = lum(b) + .05; return maxf(x, y) / minf(x, y)
func near(a, b): return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < .1
func _ready():
	await start(); var host = PanelContainer.new(); var box = VBoxContainer.new(); host.add_child(box); host.position = Vector2(300, 200); host.custom_minimum_size = Vector2(300, 0); host.z_index = 90; Global.control.add_child(host); var ss = []
	for a in [["中", 0, 100, 60, true], ["負", -180, 180, -30, true], ["正", -180, 180, 90, true], ["零", -100, 100, 0, true], ["無", 0, 100, 60, false], ["最", 0, 100, 100, true], ["下", -50, 0, -20, true], ["最小", 5, 50, 5, true]]:
		var s = ValueSlider.new(); s.prefix = a[0]; s.min_value = a[1]; s.max_value = a[2]; s.value = a[3]; s.editable = a[4]; box.add_child(s); ss.append(s)
	await w(10); await shot("sl0"); var im = get_viewport().get_texture().get_image()
	var V = DesignColors.get_color("value"); var B = DesignColors.get_color("border"); var D = DesignColors.get_color("text_disabled"); var k = get_window().content_scale_factor
	var at = func(s, r): var l = s._get_line_rect(); return im.get_pixelv(Vector2i((s.global_position + Vector2(l.position.x + l.size.x * r, l.position.y + 2)) * k))
	ok("filled left", near(at.call(ss[0], .3), V) and near(at.call(ss[0], .85), B)); ok("negative from zero", near(at.call(ss[1], .2), B) and near(at.call(ss[1], .46), V) and near(at.call(ss[1], .7), B))
	ok("positive from zero", near(at.call(ss[2], .3), B) and near(at.call(ss[2], .6), V) and near(at.call(ss[2], .9), B)); ok("zero", near(at.call(ss[3], .3), B) and near(at.call(ss[3], .7), B))
	ok("disabled is gray", near(at.call(ss[4], .3), D)); ok("full", near(at.call(ss[5], .5), V)); ok("negative range", near(at.call(ss[6], .3), B) and near(at.call(ss[6], .8), V)); ok("minimum", near(at.call(ss[7], .4), B))
	var l0 = ss[0]._get_line_rect(); var th = 0
	for y in 26: if near(im.get_pixelv(Vector2i((ss[0].global_position + Vector2(l0.position.x + l0.size.x * .3, y)) * k)), V): th += 1
	ok("thickness %s" % th, th == 4)
	host.queue_free(); await w()
	for ax in [.5]:
		for i in Themes.themes.size():
			Global.theme_preset_index = i; await w(4); var t = Global.control.theme; var mx = {}
			for ty in t.get_stylebox_type_list():
				for n in t.get_stylebox_list(ty):
					var sb = t.get_stylebox(n, ty); if sb is StyleBoxFlat and sb.corner_radius_top_left > (8 if n in ["embedded_border", "embedded_unfocused_border"] or n == "panel" and ty in ["PopupMenu", "PopupPanel", "SettingsPopup"] else 4 if ty in ["Button", "IconButton", "PrimaryButton", "CelButton", "FrameNumberButton", "CheckBox", "CheckButton", "PopupMenu"] else 2) and not "ScrollBar" in ty: mx[ty + "/" + n] = sb.corner_radius_top_left
			ok("%s corners %s" % [Themes.themes[i].name, mx], mx.is_empty())
			var v = t.get_color("value", "Design"); var p = t.get_color("panel", "Design"); ok("%s line readable %.1f %.1f" % [Themes.themes[i].name, con(v, p), con(v, t.get_color("border", "Design"))], con(v, p) >= 3 and con(v, t.get_color("border", "Design")) >= 1.4)
			var vs = t.get_stylebox("grabber_area", "VSlider"); ok("preview slider", vs.bg_color == v and vs.get_minimum_size().x == 4)
			if i < 3 or i == 5: await shot("th%s" % i)
	Global.theme_preset_index = 0; await w(4); ok("overrides " + str(big(get_tree().root)), big(get_tree().root).is_empty())
	var shown = {}; var ui = Global.top_menu_container.main_ui; for n in ["Canvas Preview", "Reference Images"]: var c = ui.get_node_or_null(n); if c: ui.set_control_hidden(c, false); shown[c] = c.visible; c.visible = true
	await w(10); await shot("prev"); Global.top_menu_container.preferences_dialog.popup(); await w(10); await shot("prefs")
	for c in shown: c.visible = shown[c]
	done()
