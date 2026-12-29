var pan; var g
var O = OS.get_environment("TEST_FILES") + "/old_projects/"
func names(): return ",".join(Global.current_project.palettes.keys())
func col(x): var c = cel(); return c.image.get_pixel(x - c.offset.x, -c.offset.y).to_html(false)
func _ready():
	await start(); var P = Palettes; Global.config_cache.set_value("data", "last_palette", "Pixelorama")
	for f in ["rgb_shared.pxo", "rgb_copy.pxo", "idx.pxo", "rgb_shared.edg3", "rgb_copy.edg3", "idx.edg3"]:
		var before = Global.current_project; await fresh(); paint(dots({Vector2i(0, 0): Color.WHITE})); OpenSave.handle_loading_file(O + f); await w(6); var pr = Global.current_project
		print("DBG ", f, " [", names(), "] ", P.current_palette.name, " ", P.current_palette.colors.size(), " ", col(0), " ", col(1), " indexed ", pr.is_indexed())
		ok(f, pr != before and col(0) == "ff0000" and col(1) == "00ff00" and P.current_palette in pr.palettes.values() and pr.is_indexed() == f.begins_with("idx") and not pr.has_changed)
		if f.begins_with("idx"): ok(f + " indices", cel().image.indices_image.get_pixel(0 - cel().offset.x, 0 - cel().offset.y).r8 == 1 and P.current_palette.get_color(0).to_html(false) == "ff0000")
		if f.begins_with("rgb_copy"): ok(f + " colors", P.current_palette.find_color(Color("0000ff")) != -1)
	done()
