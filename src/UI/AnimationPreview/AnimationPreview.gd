class_name AnimationPreview
extends ScrollContainer
## Plays a motion or a [SpriteClip] while the user keeps drawing.
##
## The frame, the zoom and the position of the canvas are not affected by it.
## Everything that is drawn can be seen here immediately.

const PLAY_ICON := preload("res://assets/graphics/timeline/play.svg")
const PAUSE_ICON := preload("res://assets/graphics/timeline/pause.svg")
const NEXT_ICON := preload("res://assets/graphics/timeline/next_frame.svg")
const PREVIOUS_ICON := preload("res://assets/graphics/timeline/previous_frame.svg")
const LIST_ICON := preload("res://assets/graphics/misc/value_arrow.svg")
const FLIP_H_ICON := preload("res://assets/graphics/toolbar/flip_horizontal.svg")
const FLIP_V_ICON := preload("res://assets/graphics/toolbar/flip_vertical.svg")
const ROTATE_ICON := preload("res://assets/graphics/toolbar/rotate_right.svg")
const TILE_H_ICON := preload("res://assets/graphics/toolbar/tile_horizontal.svg")
const TILE_V_ICON := preload("res://assets/graphics/toolbar/tile_vertical.svg")
const CHECKER_ICON := preload("res://assets/graphics/misc/checkerboard.svg")
const FIT_ICON := preload("res://assets/graphics/misc/fit.svg")
const SPEEDS: PackedFloat32Array = [0.5, 0.75, 1, 1.5, 2]
const CURRENT_MOTION_ID := 0
const FIRST_MOTION_ID := 1
const FIRST_CLIP_ID := 100000
const CONFIG_SECTION := "animation_preview"
## The images of other frames are created again if they need more memory than this.
const MAX_CACHED_BYTES := 256 * 1024 * 1024
## How often sprite clips are updated while the user is drawing, in milliseconds.
const CLIP_UPDATE_INTERVAL := 100

var playback := AnimationPlayback.new()
var view := AnimationPreviewView.new()
var play_button: Button
var frame_rate_slider := FrameRateSlider.new()
var speed_slider := PresetSlider.new()
var source_button := MenuButton.new()
var checker_button: Button
var color_button := ColorPickerButton.new()
var frame_label := Label.new()
var zoom_label := Label.new()

## Always shows the current frame of the project, without the aids of the canvas.
var _live_viewport := SubViewport.new()
var _live_drawer := Node2D.new()
var _live_frame: Frame  ## The frame that the viewport shows.
var _textures: Dictionary[Frame, Texture2D] = {}
var _texture_keys: Dictionary[Frame, int] = {}
var _is_drawing_new := false  ## If true, sprite clips do not show the latest changes yet.
var _last_clip_update := 0


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var container := VBoxContainer.new()
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(container)
	container.add_child(_create_playback_buttons())
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.zoom_changed.connect(_update_zoom_label)
	container.add_child(view)
	container.add_child(_create_view_buttons())
	_setup_live_viewport()
	Global.canvas.draw.connect(_on_canvas_draw)
	Global.project_switched.connect(_on_project_switched)
	_load_background()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(Global.current_project):
		return
	if Global.current_project.frames.is_empty():
		return
	playback.refresh()
	playback.advance(delta)
	_update_view()


func _create_playback_buttons() -> Control:
	var buttons := HFlowContainer.new()
	buttons.add_child(_create_button(PREVIOUS_ICON, "Previous frame", _step.bind(-1)))
	play_button = _create_button(PLAY_ICON, "Play the animation", _toggle_play)
	buttons.add_child(play_button)
	buttons.add_child(_create_button(NEXT_ICON, "Next frame", _step.bind(1)))
	var play_options := MenuButton.new()
	play_options.icon = LIST_ICON
	play_options.custom_minimum_size = Vector2(24, 24)
	play_options.tooltip_text = "Options"
	play_options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play_options.get_popup().add_item("Play once from the beginning")
	play_options.get_popup().id_pressed.connect(func(_id: int): playback.play_once())
	buttons.add_child(play_options)
	buttons.add_child(frame_rate_slider)

	speed_slider.presets = SPEEDS
	speed_slider.slider.min_value = SPEEDS[0]
	speed_slider.slider.max_value = SPEEDS[-1]
	speed_slider.slider.step = 0.05
	speed_slider.slider.snap_step = 0.25
	speed_slider.slider.suffix = "x"
	speed_slider.slider.custom_minimum_size = Vector2(64, 24)
	speed_slider.slider.tooltip_text = "Speed of the preview"
	speed_slider.display(1)
	speed_slider.value_edited.connect(func(value: float): playback.speed = value)
	buttons.add_child(speed_slider)

	buttons.add_child(
		_create_toggle(FLIP_H_ICON, "Flip horizontally", func(on: bool): view.flip_h = on)
	)
	buttons.add_child(
		_create_toggle(FLIP_V_ICON, "Flip vertically", func(on: bool): view.flip_v = on)
	)
	buttons.add_child(
		_create_button(ROTATE_ICON, "Rotate 90° clockwise", func(): view.quarter_turns += 1)
	)
	buttons.add_child(
		_create_toggle(TILE_H_ICON, "Tile horizontally", func(on: bool): view.tile_h = on)
	)
	buttons.add_child(
		_create_toggle(TILE_V_ICON, "Tile vertically", func(on: bool): view.tile_v = on)
	)
	return buttons


func _create_view_buttons() -> Control:
	var buttons := HFlowContainer.new()
	source_button.flat = false
	source_button.icon = LIST_ICON
	source_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	source_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	source_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	source_button.custom_minimum_size = Vector2(148, 26)
	source_button.tooltip_text = "Animation to play"
	source_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	source_button.get_popup().about_to_popup.connect(_fill_source_list)
	source_button.get_popup().id_pressed.connect(_on_source_selected)
	buttons.add_child(source_button)
	for label: Label in [frame_label, zoom_label]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_child(frame_label)
	buttons.add_child(_create_button(FIT_ICON, "Fit to the panel", view.fit))
	buttons.add_child(zoom_label)
	checker_button = _create_toggle(CHECKER_ICON, "Checkerboard background", _set_checker)
	buttons.add_child(checker_button)
	color_button.custom_minimum_size = Vector2(28, 24)
	color_button.tooltip_text = "Background color"
	color_button.edit_alpha = false
	color_button.color_changed.connect(_set_background_color)
	color_button.pressed.connect(func(): _set_background_color(color_button.color))
	buttons.add_child(color_button)
	return buttons


func _create_button(icon: Texture2D, tooltip: String, action: Callable) -> Button:
	var button := Button.new()
	button.icon = icon
	button.custom_minimum_size = Vector2(24, 24)
	button.tooltip_text = tooltip
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _create_toggle(icon: Texture2D, tooltip: String, action: Callable) -> Button:
	var button := _create_button(icon, tooltip, Callable())
	button.toggle_mode = true
	button.toggled.connect(action)
	return button


func _setup_live_viewport() -> void:
	_live_viewport.disable_3d = true
	_live_viewport.transparent_bg = true
	_live_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var live_material := ShaderMaterial.new()
	live_material.shader = DrawingAlgos.blend_layers_shader
	live_material.set_shader_parameter(&"layers", Global.canvas.layer_texture_array)
	live_material.set_shader_parameter(&"metadata", Global.canvas.layer_metadata_texture)
	_live_drawer.material = live_material
	# The texture is only needed because of its size.
	_live_drawer.draw.connect(
		func(): _live_drawer.draw_texture(Global.current_project.empty_image_texture, Vector2.ZERO)
	)
	_live_viewport.add_child(_live_drawer)
	add_child(_live_viewport, false, Node.INTERNAL_MODE_BACK)


## The canvas is drawn again whenever something about the current frame has changed.
func _on_canvas_draw() -> void:
	if not is_visible_in_tree():
		_live_frame = null
		return
	var project := Global.current_project
	_live_frame = project.frames[project.current_frame]
	if _live_viewport.size != project.size:
		_live_viewport.size = project.size
	_live_drawer.queue_redraw()
	_live_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_is_drawing_new = true


func _update_view() -> void:
	var project := Global.current_project
	var clip := playback.get_clip()
	if clip:
		view.texture_size = clip.size
		_update_clip_sources(project)
		if clip.frames.is_empty():
			view.texture = null
		else:
			view.texture = project.file.sprites.renderer.get_frame_texture(
				clip, playback.frame_index
			)
	else:
		view.texture_size = project.size
		view.texture = _get_frame_texture(project, playback.get_project_frame())
	var count := playback.get_frame_count()
	frame_label.text = "%s / %s" % [mini(playback.frame_index + 1, count), count]
	var source_name := clip.name if clip else playback.get_motion().name
	if playback.source == AnimationPlayback.Source.CURRENT_MOTION:
		source_name = tr("Current motion")
	if source_button.text != source_name:
		source_button.text = source_name
	var icon := PAUSE_ICON if playback.is_playing else PLAY_ICON
	if play_button.icon != icon:
		play_button.icon = icon


func _get_frame_texture(project: Project, frame: Frame) -> Texture2D:
	if frame == project.frames[project.current_frame]:
		if frame != _live_frame:
			Global.canvas.queue_redraw()  # The panel has been hidden until now.
		else:
			return _live_viewport.get_texture()
	var key := project.file.sprites.renderer.get_source_key(project, frame)
	if _texture_keys.get(frame) != key or frame not in _textures:
		var bytes := project.size.x * project.size.y * 4
		if _textures.size() * bytes > MAX_CACHED_BYTES:
			_clear_textures()
		var image := Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
		DrawingAlgos.blend_layers(image, frame, Vector2i.ZERO, project)
		_textures[frame] = ImageTexture.create_from_image(image)
		_texture_keys[frame] = key
	return _textures[frame]


## The parts of the clip can come from the frame that is being drawn on.
func _update_clip_sources(project: Project) -> void:
	if _is_drawing_new and Time.get_ticks_msec() - _last_clip_update >= CLIP_UPDATE_INTERVAL:
		_last_clip_update = Time.get_ticks_msec()
		_is_drawing_new = false
		project.file.sprites.renderer.refresh_frame(project.frames[project.current_frame])


func _clear_textures() -> void:
	_textures.clear()
	_texture_keys.clear()


func _toggle_play() -> void:
	if playback.is_playing:
		playback.stop()
	else:
		playback.play()


func _step(direction: int) -> void:
	playback.refresh()
	playback.step(direction)


func _fill_source_list() -> void:
	var popup := source_button.get_popup()
	popup.clear()
	popup.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	popup.add_radio_check_item(tr("Current motion"), CURRENT_MOTION_ID)
	popup.set_item_checked(0, playback.source == AnimationPlayback.Source.CURRENT_MOTION)
	popup.add_separator(tr("Motion list"))
	var motions := Global.current_project.get_motions()
	for i in motions.size():
		popup.add_radio_check_item(motions[i].name, FIRST_MOTION_ID + i)
		var is_motion := playback.source == AnimationPlayback.Source.MOTION
		popup.set_item_checked(-1, is_motion and playback.get_motion() == motions[i])
	popup.add_separator(tr("Sprite Clips"))
	var clips := Global.current_project.file.sprites.clips
	for i in clips.size():
		popup.add_radio_check_item(clips[i].name, FIRST_CLIP_ID + i)
		popup.set_item_checked(-1, playback.get_clip() == clips[i])


func _on_source_selected(id: int) -> void:
	if id >= FIRST_CLIP_ID:
		playback.select_clip(Global.current_project.file.sprites.clips[id - FIRST_CLIP_ID])
	elif id >= FIRST_MOTION_ID:
		playback.select_motion(Global.current_project.get_motions()[id - FIRST_MOTION_ID])
	else:
		playback.select_current_motion()


func _on_project_switched() -> void:
	_clear_textures()
	_live_frame = null


func _load_background() -> void:
	var config := Global.config_cache
	view.background_color = config.get_value(CONFIG_SECTION, "background_color", Color.BLACK)
	view.has_checker = config.get_value(CONFIG_SECTION, "has_checker", true)
	color_button.color = view.background_color
	checker_button.set_pressed_no_signal(view.has_checker)


func _set_checker(is_enabled: bool) -> void:
	view.has_checker = is_enabled
	Global.config_cache.set_value(CONFIG_SECTION, "has_checker", is_enabled)


func _set_background_color(color: Color) -> void:
	view.background_color = color
	Global.config_cache.set_value(CONFIG_SECTION, "background_color", color)
	checker_button.button_pressed = false


func _update_zoom_label() -> void:
	zoom_label.text = "%s%%" % roundi(view.zoom * 100)
