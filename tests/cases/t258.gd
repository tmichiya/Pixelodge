# Merging masks with each other, and layers that are clipped to the same layer: the picture stays the same
const SZ := Vector2i(12, 9); const SHOW = BaseLayer.MaskModes.SHOW; const HIDE = BaseLayer.MaskModes.HIDE
var rng = RandomNumberGenerator.new(); var pr; var tl
func rimg(alphas = [0, 0, 255, 255, 255]):
	var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8)
	for y in SZ.y: for x in SZ.x: i.set_pixel(x, y, Color8(rng.randi() % 256, rng.randi() % 256, rng.randi() % 256, alphas[rng.randi() % alphas.size()]))
	return i
func make(list, frames = 1, indexed = false, alphas = [0, 0, 255, 255, 255], build = null): # [mask mode, or "clip"], from the bottom to the top
	pr = Project.new([], "m", SZ); if indexed: pr.color_mode = Project.INDEXED_MODE
	for e in list:
		var l = PixelLayer.new(pr, "L%s" % pr.layers.size()); l.index = pr.layers.size(); pr.layers.append(l)
		if e is String: l.clipping_mask = true
		else: l.mask_mode = e
	if build: build.call()
	for f in frames: pr.frames.append(pr.new_empty_frame())
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(3)
	for f in frames: for l in pr.layers.filter(func(x): return x is PixelLayer):
		var i = rimg(alphas)
		if indexed: var own = Palettes.current_palette; for y in SZ.y: for x in SZ.x: if i.get_pixel(x, y).a > 0: i.set_pixel(x, y, own.get_color(rng.randi() % 8))
		pr.frames[f].cels[l.index].blit_image_to_cel(i)
	Global.canvas.queue_redraw_all_layers(); await w(2)
func seen(): # all frames, as they are exported
	return range(pr.frames.size()).map(func(f): var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); DrawingAlgos.blend_layers(i, pr.frames[f], Vector2i.ZERO, pr); return i)
func canvas(): Global.canvas.update_all_layers = true; Global.canvas.queue_redraw(); await w(3); return Global.canvas.currently_visible_frame.get_texture().get_image()
func diff(a, b):
	var d = 0.0
	for y in SZ.y: for x in SZ.x:
		var p = a.get_pixel(x, y); var q = b.get_pixel(x, y); d = maxf(d, maxf(absf(p.a - q.a), maxf(absf(p.r * p.a - q.r * q.a), maxf(absf(p.g * p.a - q.g * q.a), absf(p.b * p.a - q.b * q.a)))))
	return d * 255
func most(a, b): return range(a.size()).map(func(i): return diff(a[i], b[i])).max()
func state(): return pr.layers.map(func(l): return [l.name, l.mask_mode, l.clipping_mask, l.visible, pr.frames.map(func(f): return f.cels[l.index].get_image().get_data())])
func merge(n, idx, count, mode, clip = false, visible = true, limit = 3.0, only_visible = false):
	var before = seen(); var shown = await canvas(); var s = state(); var steps = pr.undo_redo.get_current_action(); pr.selected_cels = [[0, idx[0]]]; pr.change_cel(0, idx[0])
	if idx.size() == 2 and idx[1] == idx[0] + 1 and not only_visible: tl.merge_down(idx[1])
	else: tl.flatten_layers(PackedInt32Array(idx), only_visible)
	await w(3); var l = pr.layers[idx[0]]; var d = most(before, seen()); ok("%s: %.1f" % [n, d], d <= limit); ok(n + " canvas", diff(shown, await canvas()) <= limit)
	ok("%s: %s layers, %s %s %s" % [n, pr.layers.size(), l.mask_mode, l.clipping_mask, l.visible], pr.layers.size() == count and l.mask_mode == mode and l.clipping_mask == clip and l.visible == visible and l.opacity == 1)
	var after = state(); ok(n + " one step", pr.undo_redo.get_current_action() == steps + 1); await undo(); ok(n + " undo", state() == s and most(before, seen()) == 0); await redo(); ok(n + " redo", state() == after); return l
func px(l, q, f = 0): var c = pr.frames[f].cels[l.index]; var p = q - c.offset; return c.image.get_pixelv(p) if Rect2i(Vector2i.ZERO, c.image.get_size()).has_point(p) else Color(0, 0, 0, 0)
func group(children, mode = 0): var g = GroupLayer.new(pr, "G"); g.index = pr.layers.size(); g.mask_mode = mode; pr.layers.append(g); for i in children: pr.layers[i].parent = g
func part(i, r, color): var im = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); im.fill_rect(r, color); pr.frames[0].cels[i].image.copy_from_custom(im)
func _ready():
	await start(); rng.seed = 9; tl = Global.animation_timeline; Global.canvas.currently_visible_frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Which pixels are in the result: red on the left, blue at the top
	for c in [[HIDE, HIDE, HIDE], [SHOW, SHOW, SHOW], [SHOW, HIDE, SHOW], [HIDE, SHOW, SHOW]]:
		await make([0, c[0], c[1]]); part(1, Rect2i(0, 0, 6, 9), Color.RED); part(2, Rect2i(0, 0, 12, 4), Color.BLUE); var l = await merge("pixels %s %s" % [c[0], c[1]], [1, 2], 2, c[2])
		var got = [px(l, Vector2i(9, 7)), px(l, Vector2i(2, 7)), px(l, Vector2i(9, 1)), px(l, Vector2i(2, 1))]; var no = Color(0, 0, 0, 0)
		var want = {[HIDE, HIDE]: [no, Color.RED, Color.BLUE, Color.BLUE], [SHOW, SHOW]: [no, no, no, Color.BLUE], [SHOW, HIDE]: [no, Color.RED, no, no], [HIDE, SHOW]: [no, no, Color.BLUE, no]}[[c[0], c[1]]]
		ok("colors %s" % [got], range(4).all(func(i): return got[i] == want[i]))
	# Random pictures, two frames, opacity, folders, and layers around them
	for c in [[HIDE, HIDE], [SHOW, SHOW], [SHOW, HIDE], [HIDE, SHOW]]:
		var mode = SHOW if SHOW in c else HIDE; var n = str(c)
		await make([0, 0] + c + [0], 2, false, [0, 60, 128, 255]); pr.layers[2].opacity = .5; pr.frames[1].cels[3].opacity = .3; pr.layers[2].blend_mode = BaseLayer.BlendModes.ERASE; pr.layers[3].blend_mode = BaseLayer.BlendModes.MULTIPLY; await merge(n + " opacity", [2, 3], 4, mode)
		await make([0, c[0], c[1], c[0], 0]); await merge(n + " only two of three", [1, 2], 4, mode); await make([0, c[0], c[1], c[0], 0]); await merge(n + " not next to each other", [1, 3], 4, mode if c[0] == SHOW else HIDE)
		await make([0] + c + [0]); pr.layers[1].visible = false; await merge(n + " lower one is hidden", [1, 2], 3, c[1]); await make([0] + c + [0]); pr.layers[2].visible = false; await merge(n + " upper one is hidden", [1, 2], 3, c[0])
		await make([0] + c); pr.layers[1].visible = false; pr.layers[2].visible = false; var l = await merge(n + " both are hidden", [1, 2], 2, mode, false, false); l.visible = true; var one = seen(); await undo(); pr.layers[1].visible = true; pr.layers[2].visible = true; ok(n + " shown again", most(one, seen()) < 3)
		await make([0] + c + [0], 2, true); ok("indexed", pr.is_indexed()); await merge(n + " indexed", [1, 2], 3, mode, false, true, 0.0)
		await make([0] + c); pr.layers[0].visible = false; await merge(n + " below it is hidden", [1, 2], 2, mode); await make([0] + c); await merge(n + " together with the layer", [0, 1, 2], 1, 0); await make([0] + c); await merge(n + " lowest mask", [0, 1], 2, 0)
		await make([0] + c); var fx = LayerEffect.new("Outline", load("res://src/Shaders/Effects/OutlineInline.gdshaderinc"), "Procedural", {"color": Color.BLACK, "width": 1.0, "brush": 0}); part(1, Rect2i(4, 4, 2, 2), Color.RED); pr.layers[1].effects.append(fx); pr.layers[1].effects_enabled = true; await merge(n + " effect", [1, 2], 2, mode)
		# a folder is the upper mask, and everything is inside of another folder
		for outer in [false, true]:
			await make([0, c[0], 0, 0], 1, false, [0, 0, 255, 255, 255], func():
				group([2, 3], c[1]); pr.layers[4].opacity = .5; if outer: group([0, 1, 4]))
			l = await merge("%s folder %s" % [n, outer], [1, 2, 3, 4], 3 if outer else 2, mode); ok("parent", (l.parent != null) == outer)
	# Only a folder that is a mask: its layers become one mask
	await make([0, 0, 0], 1, false, [0, 0, 255, 255, 255], func(): group([1, 2], HIDE)); await merge("folder", [1, 2, 3], 2, HIDE)
	# Clipped layers
	await make([0, 0, "clip", "clip", 0]); await merge("clipped", [2, 3], 4, 0, true); await make([0, 0, "clip", "clip", "clip"]); await merge("three clipped", [2, 3, 4], 3, 0, true)
	await make([0, "clip", HIDE, "clip"]); await merge("clipped, with a mask", [1, 2, 3], 2, 0, true); await make([0, "clip", HIDE, "clip"]); pr.layers[2].visible = false; await merge("clipped, with a hidden mask", [1, 2, 3], 2, 0, true)
	await make([0, "clip", "clip"]); pr.layers[0].opacity = .5; part(1, Rect2i(0, 0, 6, 9), Color.RED); part(2, Rect2i(6, 0, 6, 9), Color.BLUE); await merge("clipped to a transparent layer", [1, 2], 2, 0, true); await make([0, "clip", "clip"]); await merge("with the layer", [0, 1, 2], 1, 0); await make([0, "clip", "clip"]); await merge("with the lowest", [0, 1], 2, 0)
	await make([0, 0, "clip", "clip"]); var was = seen(); pr.layers[1].visible = false; var l3 = await merge("the layer is hidden", [2, 3], 3, 0, true); pr.layers[1].visible = true; ok("its pixels are kept %.1f" % most(was, seen()), most(was, seen()) < 3)
	# Visible layers, the lowest one is hidden and not merged
	await make([0, HIDE, HIDE, SHOW]); pr.layers[0].visible = false; tl.flatten_layers(PackedInt32Array([0, 1, 2, 3]), true); await w(3); pr.layers[0].visible = true; var v = seen(); await undo(); pr.layers[0].visible = true; ok("visible masks", most(v, seen()) < 3)
	await make([0, HIDE, HIDE, 0]); await merge("everything", [0, 1, 2, 3], 1, 0, false, true, 3.0, true)
	done()
