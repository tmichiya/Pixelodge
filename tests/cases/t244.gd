# The opacity of folders that are set to pass through
const SZ := Vector2i(16, 12); const P = BaseLayer.BlendModes.PASS_THROUGH; const M = BaseLayer.BlendModes.MULTIPLY; const N = BaseLayer.BlendModes.NORMAL
var rng = RandomNumberGenerator.new(); var view; var preview; var pr
func blank(c = Color(0, 0, 0, 0)): var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); i.fill(c); return i
func rimg(alphas = [0, 128, 255, 255]):
	var i = blank()
	for y in SZ.y: for x in SZ.x: i.set_pixel(x, y, Color8(rng.randi() % 256, rng.randi() % 256, rng.randi() % 256, alphas[rng.randi() % alphas.size()]))
	return i
func add(l, parent = null, mode = N, opacity = 1.0): l.parent = parent; l.blend_mode = mode; l.opacity = opacity; pr.layers.append(l); return l
func show_project(frames = 2):
	for i in pr.layers.size(): pr.layers[i].index = i
	for f in frames: pr.frames.append(pr.new_empty_frame())
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(3)
func fill(l, im, f = 0): pr.frames[f].cels[l.index].image.copy_from_custom(im)
func draw_with(mat): var i = blank(); ShaderImageEffect.new().generate_image(i, DrawingAlgos.blend_layers_shader, {"layers": mat.get_shader_parameter("layers"), "metadata": mat.get_shader_parameter("metadata")}, SZ); return i
func canvas(): Global.canvas.update_all_layers = true; Global.canvas.queue_redraw(); await w(2); return draw_with(Global.canvas.material)
func export_img(f = 0): var i = blank(); DrawingAlgos.blend_layers(i, pr.frames[f], Vector2i.ZERO, pr); return i
func draw_everywhere(): # the same picture, from everything that shows or saves the blended layers
	var all = {"canvas": await canvas(), "export": export_img()}
	view.state = ViewState.from_current(); view._update_layers(); all["view"] = draw_with(view.material)
	preview.frame_index = 1; preview._draw_layers(); all["preview"] = draw_with(preview.animation_material); preview.frame_index = 0
	var indices = PackedInt32Array(pr.layers.filter(func(l): return l.is_visible_in_hierarchy()).map(func(l): return l.index)); all["merged"] = DrawingAlgos.flatten_layers(pr, pr.frames[0], indices, false)
	all["effect"] = blank(); effect.blend_layers(all.effect, pr.frames[0], {"offset": Vector2.ZERO, "wrap_around": false}); return all
var effect
func mix(a, b, o):
	var i = blank()
	for y in SZ.y: for x in SZ.x:
		var p = a.get_pixel(x, y); var q = b.get_pixel(x, y); var alpha = lerpf(p.a, q.a, o); if alpha <= 0: continue
		var c = (p * p.a * (1 - o) + q * q.a * o) / alpha; c.a = alpha; i.set_pixel(x, y, c)
	return i
func diff(a, b):
	var d = 0.0
	for y in SZ.y: for x in SZ.x:
		var p = a.get_pixel(x, y); var q = b.get_pixel(x, y); d = maxf(d, maxf(absf(p.a - q.a), maxf(absf(p.r * p.a - q.r * q.a), maxf(absf(p.g * p.a - q.g * q.a), absf(p.b * p.a - q.b * q.a)))))
	return d * 255
func same(n, a, b): var d = diff(a, b); ok("%s %.1f" % [n, d], d <= 3)
func height(): return Global.canvas.layer_metadata_texture.get_height()
func _ready():
	await start(); OS.low_processor_usage_mode = false; rng.seed = 5; preview = get_tree().get_first_node_in_group("CanvasPreviews")
	view = ViewRenderer.new(); add_child(view); view.visible = false; effect = preload("res://src/UI/Dialogs/ImageEffects/OffsetScaleImage.tscn").instantiate(); Global.control.add_child(effect); await w(2)
	# the layers do not show through each other, and multiply affects what is behind the folder
	pr = Project.new([], "plain", SZ); var back = add(PixelLayer.new(pr)); var folder = GroupLayer.new(pr); var a = add(PixelLayer.new(pr), folder); var b = add(PixelLayer.new(pr), folder); var c = add(PixelLayer.new(pr), folder, M); add(folder, null, P); await show_project()
	fill(back, blank(Color8(200, 100, 40))); fill(a, blank(Color.BLUE)); var half = blank(); half.fill_rect(Rect2i(0, 0, 8, 12), Color.GREEN); fill(b, half); half = blank(); half.fill_rect(Rect2i(0, 0, 16, 6), Color8(128, 128, 128)); fill(c, half)
	for l in [back, a, b, c]: fill(l, pr.frames[0].cels[l.index].image, 1)
	var full = await draw_everywhere(); ok("no extra rows at 100%%", height() == 4); folder.opacity = .5; var faded = await draw_everywhere(); ok("two more rows", height() == 6)
	for n in full: var q = faded[n]; var want = [Color8(100, 114, 20), Color8(100, 50, 84), Color8(100, 178, 20), Color8(100, 50, 148)]; var got = [q.get_pixel(2, 2), q.get_pixel(12, 2), q.get_pixel(2, 9), q.get_pixel(12, 9)]; ok("overlapping layers, %s %s" % [n, got], range(4).all(func(i): return absf(got[i].r8 - want[i].r8) < 3 and absf(got[i].g8 - want[i].g8) < 3 and absf(got[i].b8 - want[i].b8) < 3 and got[i].a8 == 255))
	ok("the opacity of the layers is not changed", a.opacity == 1 and b.opacity == 1 and c.opacity == 1); a.visible = false; b.visible = false; var q = await canvas(); ok("multiply %s" % q.get_pixel(2, 2), absf(q.get_pixel(2, 2).r8 - 150) < 3 and absf(q.get_pixel(2, 2).g8 - 75) < 3); a.visible = true; b.visible = true
	# merging only the folder
	var merged = DrawingAlgos.flatten_layers(pr, pr.frames[0], PackedInt32Array([1, 2, 3, 4]), false); ok("merged folder %s" % merged.get_pixel(2, 9), merged.get_pixel(2, 9).a8 in [127, 128] and merged.get_pixel(2, 9).g8 > 250)
	merged = DrawingAlgos.flatten_layers(pr, pr.frames[0], PackedInt32Array([1, 2]), false); ok("merged layers inside of the folder", merged.get_pixel(2, 9).a8 == 255)
	# moving a layer behind one of the folder splits it, but does not fade the other layer
	pr.frames[0].cels[back.index].z_index = 2; pr.order_layers(); q = await canvas(); ok("z-index %s" % q.get_pixel(12, 9), absf(q.get_pixel(12, 9).r8 - 200) < 3 and q.get_pixel(12, 9).a8 == 255); pr.frames[0].cels[back.index].z_index = 0; pr.order_layers()
	# the slider, and the opacity of the cel
	pr.selected_cels = [[0, 4]]; pr.change_cel(0, 4); await w(2); var properties = get_tree().root.find_children("*", "LayerProperties", true, false); var dialog = properties[0] if properties else Global.control.find_child("LayerProperties", true, false)
	dialog.layer_indices = PackedInt32Array([4]); for v in [80, 20]: dialog.editor._on_opacity_slider_value_changed(v); await w(2); same("slider %s" % v, draw_with(Global.canvas.material), export_img()); ok("the value of the slider", is_equal_approx(folder.opacity, v / 100.0))
	folder.opacity = 1; pr.frames[0].cels[4].opacity = .5; same("the opacity of the cel", await canvas(), faded.export); same("export, the opacity of the cel", export_img(), faded.export); pr.frames[0].cels[4].opacity = 1
	# keyframes, also while another layer is selected
	var want = {}; for o in [.25, .75]: folder.opacity = o; want[o] = export_img()
	folder.add_keyframe("opacity", 0, pr, .25); folder.add_keyframe("opacity", 1, pr, .75)
	for l in [0, 4]: for f in [1, 0]: pr.selected_cels = [[f, l]]; pr.change_cel(f, l); await w(3); same("keyframe %s, layer %s" % [f, l], await canvas(), want[[.25, .75][f]]); same("export of it", export_img(f), want[[.25, .75][f]])
	# onion skinning
	ok("onion skinning %s" % FolderOpacity.get_total(a, pr.frames[0]), is_equal_approx(FolderOpacity.get_total(a, pr.frames[0]), .25) and FolderOpacity.get_total(back, pr.frames[0]) == 1); folder.blend_mode = N; ok("other folders", FolderOpacity.get_total(a, pr.frames[0]) == 1)
	# random layers: a folder is the mixture of the picture with and without it
	for t in 12:
		pr = Project.new([], "r%s" % t, SZ); var modes = [N, N, M, BaseLayer.BlendModes.SCREEN, BaseLayer.BlendModes.ADD, BaseLayer.BlendModes.ERASE, BaseLayer.BlendModes.LUMINOSITY]
		var r = func(): return modes[rng.randi() % modes.size()]
		back = add(PixelLayer.new(pr), null, r.call()); folder = GroupLayer.new(pr); var inner = GroupLayer.new(pr); var deep = GroupLayer.new(pr)
		for i in 2: add(PixelLayer.new(pr), deep, r.call(), [1, .4][rng.randi() % 2])
		add(deep, inner, P, .6); add(PixelLayer.new(pr), inner, r.call()).clipping_mask = t % 2 == 1; add(inner, folder, [P, N][t / 2 % 2], .7); add(PixelLayer.new(pr), folder, r.call())
		if t % 3 == 0: add(PixelLayer.new(pr), folder).mask_mode = BaseLayer.MaskModes.SHOW
		if t % 3 == 1: add(PixelLayer.new(pr), folder, r.call()).clipping_mask = true
		add(folder, null, P); add(PixelLayer.new(pr), null, r.call()); await show_project()
		for f in 2: for l in pr.layers: if l is PixelLayer: fill(l, rimg([255] if l == back and t % 4 else [0, 128, 255, 255]), f)
		var with = await draw_everywhere(); folder.opacity = .35; var got = await draw_everywhere(); folder.opacity = 0; var none = await draw_everywhere(); folder.opacity = 1; folder.visible = false; var without = await draw_everywhere(); folder.visible = true
		pr.layers[-1].visible = false; var under = await draw_everywhere(); folder.opacity = .35; var half_under = await draw_everywhere(); folder.visible = false; var nothing = await draw_everywhere()
		for n in with: same("random %s, %s" % [t, n], half_under[n], mix(nothing[n], under[n], .35)); same("random %s at 0%%, %s" % [t, n], none[n], without[n])
		if t == 0: var image = under.export.duplicate(); FolderOpacity.fade_image(nothing.export, image, .35); same("without a rendering device", image, half_under.export)
		folder.visible = true; folder.opacity = .35; pr.layers[-1].visible = true; await w(1); same("canvas = export %s" % t, got.canvas, got.export); same("view %s" % t, got.view, got.export); same("merged %s" % t, got.merged, got.export)
	done()
