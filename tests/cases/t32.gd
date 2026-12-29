var seen := []
func alphas(tl): return Array(tl.frame_hbox.get_children()).map(func(b): return b.self_modulate.a > .9)
func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.frame_menu
	var pr = await fresh(Vector2i(8,6)); for i in 4: tl.add_frame(); await w(3)
	for i in 5: pr.selected_cels.clear(); pr.change_cel(i, 0); paint(dots({Vector2i(i,0): Color.RED})); await w(1)
	pr.fps = 20; pr.selected_cels = [[1,0],[2,0]]; pr.current_frame = 2; await p(m, "Include in the animation"); ok("two off", pr.frames.map(func(f): return f.is_included) == [true,false,false,true,true])
	pr.selected_cels.clear(); pr.change_cel(4, 0); await p(m, "Include in the animation"); m.about_to_popup.emit(); ok("unchecked", not m.is_item_checked(m.get_item_index(m.Options.INCLUDED))); ok("buttons %s" % [alphas(tl)], alphas(tl) == [true,false,false,true,false]); await shot("incl")
	Global.cel_switched.connect(func(): if seen.is_empty() or seen[-1] != pr.current_frame: seen.append(pr.current_frame))
	pr.selected_cels.clear(); pr.change_cel(0, 0); seen.clear(); tl.animation_loop = 1; tl.play_forward.button_pressed = true; await get_tree().create_timer(.6).timeout; tl.play_forward.button_pressed = false; ok("loop %s" % [seen], seen.size() > 3 and seen.all(func(x): return x in [0,3]))
	pr.selected_cels.clear(); pr.change_cel(4, 0); seen.clear(); tl.play_backwards.button_pressed = true; await get_tree().create_timer(.4).timeout; tl.play_backwards.button_pressed = false; ok("backwards %s" % [seen], seen.size() > 2 and seen.all(func(x): return x in [0,3]))
	seen.clear(); await p(m, "Play once from the start"); await get_tree().create_timer(.5).timeout; ok("once %s" % [seen], seen.slice(-2) == [0, 3])
	pr.export_profile.file_format = Export.FileFormat.GIF; ok("gif", Export._calculate_frames(pr) == [pr.frames[0], pr.frames[3]]); pr.export_profile.file_format = Export.FileFormat.PNG; ok("png", Export._calculate_frames(pr).size() == 5)
	await undo(); ok("undo", pr.frames[4].is_included); await redo()
	pr.selected_cels.clear(); pr.change_cel(1, 0); tl.move_frames(1, -1); await w(4); ok("move %s" % [alphas(tl)], alphas(tl) == [false,true,false,true,false]); tl._on_CopyFrame_pressed(); await w(4); ok("copy", not pr.frames[1].is_included)
	var path = ProjectSettings.globalize_path("user://incl.pxo"); OpenSave.save_pxo_file(path, true); OpenSave.open_pxo_file(path); await w(5); var q = Global.current_project; ok("pxo", q != pr and q.frames.map(func(f): return f.is_included) == pr.frames.map(func(f): return f.is_included)); DirAccess.remove_absolute(path)
	var bytes = Edge3Writer.new().write(q.file); var r = Edge3Parser.new().read(bytes, "x"); ok("edg3", r.frames.map(func(f): return f.is_included) == pr.frames.map(func(f): return f.is_included))
	done()
