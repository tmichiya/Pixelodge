# the version of Pixelodge, and the one of Pixelorama that is kept for the files and the extensions
func lines_of(path, start): # the values of all lines of a file that start like this
	var found = []
	for l in FileAccess.get_file_as_string("res://" + path).split("\n"): if l.begins_with(start): found.append(l.trim_prefix(start).strip_edges().trim_prefix("\"").trim_suffix("\""))
	return found
func _ready():
	await start(); var v = Global.current_version; var base = ProjectSettings.get_setting("application/config/Pixelorama_Version"); var number = v.trim_prefix("v"); var r = RegEx.create_from_string("^v\\d+\\.\\d+\\.\\d+$")
	ok("version %s, based on %s" % [v, base], r.search(v) != null and base.begins_with("v1.") and base != v)
	# Misc/set_version.py writes them
	for c in [["export_presets.cfg", "application/file_version=", number + ".0", 2], ["export_presets.cfg", "application/product_version=", number + ".0", 2], ["export_presets.cfg", "application/short_version=", number, 1], ["export_presets.cfg", "application/version=", number, 1], ["export_presets.cfg", "version/name=", number, 1], ["installer/pixelorama.nsi", "  !define APPVERSION ", v, 1], [".github/workflows/release.yml", "  TAG: ", v, 1]]:
		var found = lines_of(c[0], c[1]); ok("%s %s%s" % [c[0], c[1], found], found.size() == c[3] and found.all(func(x): return x == c[2]))
	var log_text = FileAccess.get_file_as_string("res://CHANGELOG.md"); ok("first in the changelog", log_text.substr(log_text.find("\n## [")).begins_with("\n## [Pixelodge %s]" % v) and "\n## [v1.2.5] - 2026-12-22" in log_text)
	# what is shown
	var pr = await fresh(Vector2i(20, 12)); ok("title " + get_window().title, get_window().title.ends_with("- Pixelodge " + v)); ok("log", Global.get_system_info().begins_with("Pixelodge " + v + " ")); ok("extensions", ExtensionsApi.general.get_pixelorama_version() == base)
	var t = Global.top_menu_container; t.help_menu_id_pressed(Global.HelpMenu.ABOUT_PIXELORAMA); await w(6); var about = t.about_dialog.node; var label = about.get_node("%BaseVersionLabel"); await shot("about"); var inside = Rect2(Vector2.ZERO, about.size).encloses(label.get_global_rect())
	ok("about %s, %s" % [about.title, label.text], about.title.ends_with(" " + v) and label.text == "Pixelorama %sをもとに作成" % base and label.is_visible_in_tree() and inside); about.hide(); await w(2)
	var splash = Global.control.splash_dialog; ok("splash", splash != null); splash.popup_centered(); await w(4); await shot("splash"); ok("splash %s %s" % [splash.title, splash.version_label.text], splash.title == "Pixelodge " + v and splash.version_label.text == v); splash.hide(); await w(2)
	# files
	var data = pr.serialize(); ok("saved versions", data.pixelorama_version == base and data.pixelodge_version == v); paint(Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, [255, 0, 0, 255])); var path = "user://t253.pxo"; OpenSave.save_pxo_file(path, false, pr); await w(2)
	for old in [false, true]: # also the ones from before Pixelodge had a version
		var zip = ZIPReader.new(); zip.open(path); var names = zip.get_files(); var files = {}; for n in names: files[n] = zip.read_file(n)
		zip.close(); var saved = JSON.parse_string(files["data.json"].get_string_from_utf8()); ok("in the file", saved.pixelorama_version == base and saved.pixelodge_version == v); var to = path
		if old:
			to = "user://t253_old.pxo"; saved.erase("pixelodge_version"); saved.pixelorama_version = "v1.2.5"; files["data.json"] = JSON.stringify(saved).to_utf8_buffer(); var packer = ZIPPacker.new(); packer.open(to)
			for n in names: packer.start_file(n); packer.write_file(files[n]); packer.close_file()
			packer.close()
		OpenSave.open_pxo_file(to); await w(3); var p = Global.current_project; ok("opens, old %s" % old, p != pr and p.file != pr.file and p.size == Vector2i(20, 12) and at(0, 0).is_equal_approx(Color.RED));
	for f in ["t253", "t253_old"]: DirAccess.remove_absolute("user://%s.pxo" % f)
	done()
