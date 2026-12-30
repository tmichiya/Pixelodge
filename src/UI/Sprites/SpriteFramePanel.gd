class_name SpriteFramePanel
extends ScrollContainer
## Shows and plays the current [SpriteClip].

enum OnionOption { PREVIOUS, NEXT, BOTH, LOOP, IN_FRONT, TINT, OPACITY }

const ONION_OPACITIES: PackedInt32Array = [30, 50, 70]
const ONION_ICON := preload("res://assets/graphics/timeline/onion_skinning.svg")
const PLAY_ICON := preload("res://assets/graphics/timeline/play.svg")
const PAUSE_ICON := preload("res://assets/graphics/timeline/pause.svg")
const NEXT_ICON := preload("res://assets/graphics/timeline/next_frame.svg")
const PREVIOUS_ICON := preload("res://assets/graphics/timeline/previous_frame.svg")

var view := SpriteFrameView.new()
var part_toolbar := PartToolbar.new()
var play_button: Button
var play_options := MenuButton.new()
var speed_slider := ValueSlider.new()
var onion_button: Button
var onion_options := MenuButton.new()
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
	var previous_button := _create_icon_button(PREVIOUS_ICON, "Previous frame", func(): step(-1))
	play_button = _create_icon_button(PLAY_ICON, "Play the sprite clip", _toggle_play)
	var next_button := _create_icon_button(NEXT_ICON, "Next frame", func(): step(1))
	play_options.icon = SplitButton.LIST_ICON
	play_options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play_options.tooltip_text = "Options"
	play_options.get_popup().add_item("Play once from the beginning")
	play_options.get_popup().id_pressed.connect(func(_id: int): play(true))
	var playback_buttons: Array[Button] = [previous_button, play_button, next_button]
	buttons.add_child(SplitButton.new(playback_buttons, play_options))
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
	onion_button = _create_icon_button(
		ONION_ICON,
		"Onion skinning",
		func(): _set_onion_property(&"enabled", not _sprites.get_current().onion_skin.enabled)
	)
	onion_button.toggle_mode = true
	_setup_onion_options()
	buttons.add_child(SplitButton.new([onion_button], onion_options))
	zoom_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	buttons.add_child(zoom_label)
	frame_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	buttons.add_child(frame_label)

	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.zoom_changed.connect(func(): zoom_label.text = "%s%%" % (view.zoom * 100))
	container.add_child(view)
	container.add_child(part_toolbar)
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
	var playback := clip.get_playback(false) if once else clip.get_loop_at(clip.current_frame)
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
	onion_button.set_pressed_no_signal(clip.onion_skin.enabled)
	view.queue_redraw()
	part_toolbar.refresh()


func _create_icon_button(icon: Texture2D, tooltip: String, action: Callable) -> Button:
	var button := Button.new()
	button.icon = icon
	button.tooltip_text = tooltip
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button


func _setup_onion_options() -> void:
	onion_options.icon = SplitButton.LIST_ICON
	onion_options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	onion_options.tooltip_text = "Options"
	var popup := onion_options.get_popup()
	popup.add_radio_check_item("Show the previous frame", OnionOption.PREVIOUS)
	popup.add_radio_check_item("Show the next frame", OnionOption.NEXT)
	popup.add_radio_check_item("Show both frames", OnionOption.BOTH)
	popup.add_separator()
	popup.add_check_item("Loop", OnionOption.LOOP)
	popup.add_check_item("In front of the current frame", OnionOption.IN_FRONT)
	popup.add_check_item("Previous frame in red, next frame in blue", OnionOption.TINT)
	popup.add_separator("Opacity")
	for opacity in ONION_OPACITIES:
		popup.add_radio_check_item("%s%%" % opacity, OnionOption.OPACITY + opacity)
	popup.about_to_popup.connect(_update_onion_options)
	popup.id_pressed.connect(_on_onion_options_id_pressed)


func _update_onion_options() -> void:
	var popup := onion_options.get_popup()
	var onion_skin := _sprites.get_current().onion_skin
	for i in 3:
		popup.set_item_checked(popup.get_item_index(i), onion_skin.direction == i)
	popup.set_item_checked(popup.get_item_index(OnionOption.LOOP), onion_skin.loops)
	popup.set_item_checked(popup.get_item_index(OnionOption.IN_FRONT), onion_skin.is_in_front)
	popup.set_item_checked(popup.get_item_index(OnionOption.TINT), onion_skin.is_tinted)
	for opacity in ONION_OPACITIES:
		popup.set_item_checked(
			popup.get_item_index(OnionOption.OPACITY + opacity),
			roundi(onion_skin.opacity * 100) == opacity
		)


## This only changes how the clip is shown, so it can't be undone.
func _set_onion_property(property: StringName, value: Variant) -> void:
	_sprites.get_current().onion_skin.set(property, value)
	_sprites.changed.emit()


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


func _on_onion_options_id_pressed(id: int) -> void:
	var onion_skin := _sprites.get_current().onion_skin
	if id <= OnionOption.BOTH:
		_set_onion_property(&"direction", id)
	elif id == OnionOption.LOOP:
		_set_onion_property(&"loops", not onion_skin.loops)
	elif id == OnionOption.IN_FRONT:
		_set_onion_property(&"is_in_front", not onion_skin.is_in_front)
	elif id == OnionOption.TINT:
		_set_onion_property(&"is_tinted", not onion_skin.is_tinted)
	else:
		_set_onion_property(&"opacity", (id - OnionOption.OPACITY) / 100.0)
	if not onion_skin.enabled:
		_set_onion_property(&"enabled", true)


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
