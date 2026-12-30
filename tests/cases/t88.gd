var pan; var g
func _ready():
	await start(); var P = Palettes; await fresh(); P.add_palette(Palette.new("voll", 2, 1), "x"); await w(3); var p = P.current_palette; p.colors[0] = Palette.PaletteColor.new(Color.RED, 0); p.colors[1] = Palette.PaletteColor.new(Color.GREEN, 1)
	P.registration.set_enabled(true); Tools.assign_color(Color("445566"), MOUSE_BUTTON_LEFT); await w(2); await stroke(1, Vector2i(1, 1), Vector2i(3, 1)); await w(4); ok("auto add %s" % p.colors.size(), p.find_color(Color("445566")) == 2 and at(2, 1).to_html(false) == "445566"); await undo(); ok("undo %s" % p.colors.size(), p.colors.size() == 2 and at(2, 1).a == 0)
	P.registration.set_enabled(false); await stroke(1, Vector2i(1, 1), Vector2i(3, 1)); await w(3); ok("off", p.colors.size() == 2 and at(2, 1).a == 1)
	var api = ExtensionsApi.palette; api.create_palette_from_data("ext", {"colors": [{"color": "(1, 0, 0, 1)", "index": 0}], "width": 4, "height": 2, "comment": ""}, false); await w(3); ok("api", P.current_palette.name == "ext" and not P.palettes.has("ext"))
	Global.top_menu_container.preferences_dialog.popup(); await w(10); await shot("prefs"); Global.top_menu_container.preferences_dialog.node.hide(); ok("prefs open", true)
	Global.control.find_child("Palettes", true, false).create_palette_dialog.open(P.current_palette); await w(8); await shot("newpal"); done()
