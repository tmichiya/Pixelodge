class_name SpriteFramePanel
extends ScrollContainer
## Shows and plays the current [SpriteClip].

const PLAY_ICON := preload("res://assets/graphics/timeline/play.png")
const PAUSE_ICON := preload("res://assets/graphics/timeline/pause.png")
const NEXT_ICON := preload("res://assets/graphics/timeline/next_frame.png")
const PREVIOUS_ICON := preload("res://assets/graphics/timeline/previous_frame.png")

var view := SpriteFrameView.new()
var part_toolbar := PartToolbar.new()
var play_button: Button
var play_options := MenuButton.new()
var speed_slider := ValueSlider.new()
var zoom_label := Label.new()
var frame_label := Label.new()

var _sprites: SpriteClips
var _assets_key := 0
var _playback: Array[int] = []  ## The frames of the clip in the order in which they are played.
var _playback_position := 0
var _plays_once := false
var _time_left := 0.0


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var container := VBoxContainer.new()
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(container)
	var buttons := HFlowContainer.new()
	container.add_child(buttons)
	buttons.add_child(_create_icon_button(PREVIOUS_ICON, "Previous frame", func(): step(-1)))
	play_button = _create_icon_button(PLAY_ICON, "Play the sprite clip", _toggle_play)
	buttons.add_child(play_button)
	buttons.add_child(_create_icon_button(NEXT_ICON, "Next frame", func(): step(1)))
	play_options.text = "▼"
	play_options.flat = false
	play_options.tooltip_text = "Options"
	play_options.get_popup().add_item("Play once from the beginning")
	play_options.get_popup().id_pressed.connect(func(_id: int): play(true))
	buttons.add_child(play_options)
	speed_slider.min_value = 0.1
	speed_slider.max_value = 2
	speed_slider.step = 0.01
	speed_slider.value = 1
	speed_slider.prefix = "Speed:"
	speed_slider.suffix = "x"
	speed_slider.custom_minimum_size = Vector2(120, 24)
	buttons.add_child(speed_slider)
	var fit_button := Button.new()
	fit_button.text = "Fit"
	fit_button.tooltip_text = "Fit the clip to the panel"
	fit_button.pressed.connect(view.fit)
	buttons.add_child(fit_button)
	zoom_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	buttons.add_child(zoom_label)
	frame_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	buttons.add_child(frame_label)

	container.add_child(part_toolbar)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.zoom_changed.connect(func(): zoom_label.text = "%s%%" % (view.zoom * 100))
	container.add_child(view)
	visibility_changed.connect(_on_visibility_changed)
	Global.project_switched.connect(_on_project_switched)
	if is_instance_valid(Global.current_project):
		_on_project_switched()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _sprites == null:
		return
	if is_playing():
		_time_left -= delta * speed_slider.value
		if _time_left <= 0:
			_advance()
	var key := _sprites.renderer.get_assets_key()
	if key != _assets_key:
		_assets_key = key
		view.queue_redraw()


func is_playing() -> bool:
	return not _playback.is_empty()


## Plays from the current frame, or from the beginning if [param once] is [code]true[/code].
func play(once := false) -> void:
	var clip := _sprites.get_current()
	var playback := clip.get_playback(not once)
	if playback.is_empty():
		return
	_plays_once = once
	_playback_position = 0 if once else maxi(playback.find(clip.current_frame), 0)
	_playback = playback
	_show_playback_frame()
	play_button.icon = PAUSE_ICON


func stop() -> void:
	_playback = []
	play_button.icon = PLAY_ICON


## Shows the next frame that is part of the animation, or the previous one.
func step(direction: int) -> void:
	stop()
	var clip := _sprites.get_current()
	for i in clip.frames.size():
		var index := posmod(clip.current_frame + direction * (i + 1), clip.frames.size())
		if clip.frames[index].is_included:
			_sprites.select_cell(index, clip.current_layer)
			return


func update_view() -> void:
	var clip := _sprites.get_current()
	frame_label.text = (
		"%s / %s" % [mini(clip.current_frame + 1, clip.frames.size()), clip.frames.size()]
	)
	if is_playing() and _playback[_playback_position] != clip.current_frame:
		stop()  # Another frame or clip has been selected.
	view.queue_redraw()
	part_toolbar.refresh()


func _create_icon_button(icon: Texture2D, tooltip: String, action: Callable) -> Button:
	var button := Button.new()
	button.icon = icon
	button.tooltip_text = tooltip
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button


func _toggle_play() -> void:
	if is_playing():
		stop()
	else:
		play()


func _advance() -> void:
	if _plays_once and _playback_position == _playback.size() - 1:
		stop()
		return
	_playback_position = (_playback_position + 1) % _playback.size()
	_show_playback_frame()


func _show_playback_frame() -> void:
	var clip := _sprites.get_current()
	var frame_index := _playback[_playback_position]
	if frame_index >= clip.frames.size():
		stop()
		return
	_time_left = clip.get_frame_duration(frame_index, Global.current_project.fps)
	_sprites.select_cell(frame_index, clip.current_layer)


func _on_project_switched() -> void:
	var new_sprites := Global.current_project.file.sprites
	if new_sprites == _sprites:
		return
	stop()
	if _sprites:
		_sprites.changed.disconnect(update_view)
	_sprites = new_sprites
	_sprites.changed.connect(update_view)
	view.set_sprites(_sprites)
	part_toolbar.set_sprites(_sprites)
	update_view()


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		view.fit.call_deferred()
	else:
		stop()
