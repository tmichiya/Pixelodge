var n := 0
func run(tl, s):
	n = 0; tl.play_forward.button_pressed = true; await get_tree().create_timer(s).timeout; tl.play_forward.button_pressed = false; return n
func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline
	var pr = await fresh(); tl.add_frame(); await w(3); tl.add_frame(); await w(3); pr.fps = 8; tl.animation_loop = 1
	Global.cel_switched.connect(func(): n += 1)
	var a = await run(tl, 2.0)
	await p(t.frame_menu, "2x"); var b = await run(tl, 2.0)
	await p(t.frame_menu, "0.5x"); var c = await run(tl, 2.0)
	ok("speeds %s" % [[a, b, c]], abs(a - 16) <= 2 and abs(b - 32) <= 3 and abs(c - 8) <= 1)
	ok("duration unchanged", is_equal_approx(pr.frames[0].get_duration_in_seconds(8), .125))
	var m = t.frame_menu.find_children("*", "PopupMenu", true, false).filter(func(x): return x is PlaybackSpeedMenu)[0]; m.about_to_popup.emit(); ok("checked", m.is_item_checked(1) and not m.is_item_checked(2))
	tl.on_add_layer_list_id_pressed(Global.LayerTypes.AUDIO); await w(5); var wav = AudioStreamWAV.new(); var by = PackedByteArray(); by.resize(400000); wav.format = 1; wav.data = by; pr.layers[1].audio = wav; pr.selected_cels.clear(); pr.change_cel(0); await w(3); tl.play_forward.button_pressed = true; await w(3)
	var pl = tl.layer_vbox.find_children("*", "AudioStreamPlayer", true, false); ok("audio %s" % [pl.map(func(x): return [x.pitch_scale, x.playing, x.stream])], pl.size() == 1 and is_equal_approx(pl[0].pitch_scale, .5) and pl[0].playing)
	tl.play_forward.button_pressed = false; await p(t.frame_menu, "1x"); ok("back", PlaybackSpeedMenu.speed == 1); t.frame_menu.popup(Rect2i(300, 40, 10, 10)); await shot("speed")
	done()
