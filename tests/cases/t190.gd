func grab(d, n):
	await get_tree().create_timer(.4).timeout; var im
	if d.is_embedded(): im = get_window().get_texture().get_image()
	else: im = d.get_texture().get_image()
	im.save_png("user://d_%s.png" % n)
func rows(d): return d.recent_files.get_children()
func inside(d):
	var r = Rect2(Vector2.ZERO, d.get_visible_rect().size); var bad = []
	for c in d.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c is ScrollBar or c.get_class() == "PopupMenu": continue
		var q = c.get_global_rect(); var sc = d.scroll_container
		if q.position.x < -1 or q.end.x > r.end.x + 1: bad.append([c.name, q])
		if not sc.is_ancestor_of(c) and q.end.y > r.end.y + 1: bad.append([c.name, q])
	return bad
func openit(size, shrink, n, pic = true):
	get_window().size = size; Global.shrink = shrink; Global.control.set_display_scale(); await w(8)
	var m = get_tree().current_scene; m.splash_dialog.hide(); await w(3)
	Global.top_menu_container.help_menu_id_pressed(Global.HelpMenu.VIEW_SPLASH_SCREEN); await w(8); var d = m.splash_dialog
	var full = get_window().get_visible_rect().size; print("DBG %s dialog %s of %s art %s embedded %s scale %s min lower %s scroll %s/%s" % [n, d.size, full, d.splash_art.size, d.is_embedded(), d.content_scale_factor, d.lower_part.size, d.scroll_container.size.y, d.columns.size.y])
	ok("%s inside %s" % [n, inside(d)], inside(d).is_empty())
	if d.is_embedded(): ok(n + " in window", Rect2(Vector2.ZERO, full).encloses(Rect2(d.position, d.size)))
	ok(n + " footer", d.show_on_startup.get_global_rect().end.y <= d.get_visible_rect().size.y)
	if pic: await grab(d, n)
	return d
func _ready():
	await start(); var t = Global.top_menu_container; var U = OS.get_user_data_dir(); var names = []
	t.recent_projects = []; Global.config_cache.erase_section_key("data", "recent_projects")
	var d = await openit(Vector2i(1400, 900), 1.0, "empty"); ok("nothing below the heading", rows(d).size() == 0 and d.recent_files.get_parent().get_children().filter(func(c): return c is Label and c.visible).size() == 1)
	var pr = await fresh(Vector2i(16, 16))
	for n in ["tree", "house_night", "player_walk", "tileset_snow", "coin", "enemy_slime_idle", "logo", "ui_buttons", "campfire", "title", "moon", "a_very_long_file_name_that_does_not_fit_into_the_list_of_files_at_all"]:
		var p = U + "/" + n + ".pxo"; OpenSave.save_pxo_file(p, false, pr); names.append(p); OpenSave.save_project_to_recent_list(p)
	await w(5); ok("ten %s" % t.recent_projects.size(), t.recent_projects.size() == 10 and t.recent_projects[-1] == names[-1] and t.recent_projects[0] == names[2]); ok("saved ten", Global.config_cache.get_value("data", "recent_projects").size() == 10); ok("menu ten", t.recent_projects_submenu.item_count == 10)
	DirAccess.remove_absolute(names[6])
	d = await openit(Vector2i(1400, 900), 1.0, "ten"); var r = rows(d); ok("rows", r.size() == 10 and r[0].tooltip_text == names[-1]); ok("dates", r[0].find_children("*", "Label", true, false)[1].text == "今日"); ok("missing", r[5].disabled and r[5].find_children("*", "Label", true, false)[1].text == "見つからない"); ok("not missing", r.filter(func(x): return x.disabled).size() == 1); ok("row height", r.all(func(x): return x.size.y == 26))
	ok("title", d.title == "Pixelodge " + Global.current_version and get_window().title.contains("Pixelodge")); ok("art 303 %s" % d.splash_art.size, d.splash_art.size.y == 303 and d.splash_art.size.x == 744)
	ok("no scroll", d.columns.size.y <= d.scroll_container.size.y); ok("name fits", r[0].get_global_rect().end.x <= d.get_visible_rect().size.x - 19)
	var now = int(Time.get_unix_time_from_system()); var D = RecentFileButton
	ok("yesterday", D.get_day_text(now - 86400) == "昨日"); var x = Time.get_datetime_dict_from_unix_time(now + Time.get_time_zone_from_system().bias * 60 - 4 * 86400); print("DBG ", D.get_day_text(now - 4 * 86400), " ", D.get_day_text(now - 400 * 86400)); ok("day", D.get_day_text(now - 4 * 86400).ends_with("%d月%d日" % [x.month, x.day]) and ("年" in D.get_day_text(now - 4 * 86400)) == (x.year != Time.get_datetime_dict_from_system().year)); ok("year", "年" in D.get_day_text(now - 400 * 86400))
	r[1].pressed.emit(); await w(6); ok("opens", not d.visible and Global.current_project.save_path == names[-2]); ok("moved up", t.recent_projects[-1] == names[-2])
	for c in [[Vector2i(1280, 720), 1.0, "720"], [Vector2i(1400, 900), 1.25, "s125"], [Vector2i(1400, 900), 1.5, "s150"], [Vector2i(1400, 900), 2.0, "s200"], [Vector2i(1920, 1000), 2.0, "s200big"], [Vector2i(640, 480), 1.0, "small"]]: await openit(c[0], c[1], c[2])
	d = await openit(Vector2i(1400, 900), 1.0, "again", false)
	d.show_on_startup.button_pressed = true; ok("stored", Global.config_cache.get_value("preferences", "startup") == false); d.show_on_startup.button_pressed = false; ok("stored 2", Global.config_cache.get_value("preferences", "startup") == true)
	var e = InputEventKey.new(); e.keycode = KEY_ESCAPE; e.physical_keycode = KEY_ESCAPE; e.pressed = true; d.push_input(e); await w(3); print("DBG esc push ", d.visible); d.window_input.emit(e); await w(3); ok("escape", not d.visible)
	for i in [2, 7, 9]: Themes.change_theme(i); await w(3); await openit(Vector2i(1400, 900), 1.0, "th%d" % i)
	Global.set_locale("en_US"); await w(5); d = await openit(Vector2i(1400, 900), 1.0, "en"); Global.set_locale("de_DE"); await w(5); await openit(Vector2i(1400, 900), 1.0, "de")
	Global.set_locale("ja_JP"); await w(3); d.hide()
	# other pictures
	d = get_tree().current_scene.splash_dialog
	for s in [Vector2i(100, 400), Vector2i(4000, 500), Vector2i(1600, 1600)]:
		var im = Image.create(s.x, s.y, false, Image.FORMAT_RGBA8); im.fill(Color.DARK_GREEN); im.fill_rect(Rect2i(s / 4, s / 2), Color.ORANGE); var tx = ImageTexture.create_from_image(im); d.splash_art.texture = tx; d.get_node("Contents/SplashArt/Logo").texture = tx; d.get_node("Contents/SplashArt/LogoText").texture = tx; await openit(Vector2i(1400, 900), 1.0, "pic%d" % s.x); d._update_art_filter(); ok("art size", d.splash_art.size == Vector2(744, 303)); ok("filter", (d.splash_art.texture_filter == 1) == (s.x == 100))
	d.hide()
	var ab = t.about_dialog; t.help_menu_id_pressed(Global.HelpMenu.ABOUT_PIXELORAMA); await w(6); var n = ab.node; await grab(n, "about"); ok("about", "Pixelodge" in n.title and n.donors_container != null); n.hide()
	var hi = t.help_menu; for i in hi.item_count: if hi.get_item_text(i) == "About Pixelodge": ok("icon", hi.get_item_icon(i).get_width() == 16)
	done()
