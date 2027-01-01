# the line between the button of the layer folders and the one of the keyframes
func _ready():
	await start(); var tl = Global.animation_timeline; var bar = tl.find_child("NewGroup").get_parent(); var names = ["LayerSeparator", "NewGroup", "GroupSeparator", "KeyframeTimelineButton"]; var scale = Global.shrink; var root = get_tree().root; var size = root.size
	var first = bar.get_node("FrameSeparator"); var line = bar.get_node("GroupSeparator"); ok("the same kind of line", line.get_class() == first.get_class() and line.theme_type_variation == first.theme_type_variation and line.get_theme_stylebox("separator") == first.get_theme_stylebox("separator"))
	for s in [1.0, 1.23, 1.38]:
		Global.shrink = s; Global.control.set_display_scale(); await w(6)
		for width in [1400, 900, 640]:
			root.size = Vector2i(width, 900); await w(8)
			for keys in [false, true]:
				if keys: tl.keyframe_timeline_button.pressed.emit(); await w(6)
				var r = names.map(func(n): return bar.get_node(n).get_global_rect()); var gaps = range(3).map(func(i): return r[i + 1].position.x - r[i].end.x); var n = "%s %s keyframes %s" % [s, width, keys]
				ok("%s gaps %s" % [n, gaps], gaps.all(func(g): return absf(g - gaps[0]) < .01) and gaps[0] >= 0); ok(n + " size", r[2].size == r[0].size and r[2].position.y == r[0].position.y and r[1].size.x >= 24 and line.is_visible_in_tree())
				var play = tl.find_child("PlayForward", true, false); var clip = play.get_parent_control(); while clip and not clip is ScrollContainer: clip = clip.get_parent_control()
				ok(n + " nothing on top of it", clip == null or clip.get_global_rect().position.x >= r[3].end.x - .01)
				if keys: tl.keyframe_timeline_button.pressed.emit(); await w(6)
	root.size = size; Global.shrink = scale; Global.control.set_display_scale(); await w(6); done()
