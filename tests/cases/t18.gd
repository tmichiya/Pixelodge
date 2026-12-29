func ops(pr, l := 0): return pr.frames.map(func(f): return snappedf(f.cels[l].opacity, .01))
func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.frame_menu
	var pr = await fresh(); for i in 4: tl.add_frame(); await w(2)
	tl.on_add_layer_list_id_pressed(0); await w(4)
	pr.selected_cels.clear(); pr.change_cel(2, 0); await w()
	m.cel_submenu.about_to_popup.emit(); await p(m, "Fade the opacity..."); var d = m._opacity_fade_dialog; await shot("fade"); ok("info " + d.info_label.text, "1" in d.info_label.text and "5" in d.info_label.text)
	d.get_ok_button().pressed.emit(); await w(4); ok("linear %s" % [ops(pr)], ops(pr) == [1.0, .75, .5, .25, 0.0]); ok("other layer", ops(pr, 1) == [1.0,1.0,1.0,1.0,1.0]); ok("closed", Global.can_draw)
	await undo(); ok("undo", ops(pr) == [1.0,1.0,1.0,1.0,1.0]); await redo(); ok("redo", ops(pr)[3] == .25); await undo()
	pr.selected_cels = [[1,1],[3,1]]; m.cel_submenu.about_to_popup.emit(); await p(m, "Fade the opacity..."); d.from_slider.value = 0; d.to_slider.value = 80; d.easing_button.select(1); d.get_ok_button().pressed.emit(); await w(4)
	ok("selected only %s" % [ops(pr, 1)], ops(pr, 1) == [1.0, 0.0, 1.0, .8, 1.0])
	ok("easing", CelOpacityFadeDialog.ease_weight(.5, 1) == .25 and CelOpacityFadeDialog.ease_weight(.5, 2) == .75 and CelOpacityFadeDialog.ease_weight(.5, 3) == .5)
	done()
