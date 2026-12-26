class_name SpriteExportDialog
extends ConfirmationDialog
## Exports the [SpriteClips] of the current file, either the current clip as an animated GIF,
## or all of them as a texture atlas.

enum ExportType { GIF, ATLAS }

const TITLES: PackedStringArray = ["Export the clip as GIF", "Export the clips as texture atlas"]
const EXTENSIONS: PackedStringArray = ["gif", "png"]

var export_type := ExportType.GIF
var preview := TextureRect.new()
var info_label := Label.new()
var gif_grid := GridContainer.new()
var atlas_grid := GridContainer.new()
var scale_slider := ValueSlider.new()
var loop_button := CheckBox.new()
var transparent_button := CheckBox.new()
var background_button := ColorPickerButton.new()
var max_size_slider: ValueSliderV2 = (
	preload("res://src/UI/Nodes/Sliders/ValueSliderV2.tscn").instantiate()
)
var pages_button := CheckBox.new()
var padding_slider := ValueSlider.new()
var extrude_button := CheckBox.new()
var path_edit := LineEdit.new()
var file_dialog := FileDialog.new()
var overwrite_dialog := ConfirmationDialog.new()

var _sprites: SpriteClips
var _atlas := TextureAtlas.new()
var _playback: Array[int] = []
var _playback_position := 0
var _playback_time := 0.0
var _is_saving := false


func _init() -> void:
	ok_button_text = "Export"
	dialog_hide_on_ok = false
	var container := VBoxContainer.new()
	add_child(container)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.custom_minimum_size = Vector2(360, 200)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.add_child(preview)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	container.add_child(info_label)

	_setup_slider(scale_slider, 1, 50, "x")
	loop_button.text = "On"
	loop_button.button_pressed = true
	transparent_button.text = "On"
	transparent_button.button_pressed = true
	background_button.color = Color.WHITE
	background_button.edit_alpha = false
	_fill_grid(
		gif_grid,
		{
			"Scale:": scale_slider,
			"Loop:": loop_button,
			"Transparent background:": transparent_button,
			"Background color:": background_button,
		}
	)
	container.add_child(gif_grid)

	max_size_slider.min_value = Vector2.ONE
	max_size_slider.max_value = Vector2(8192, 8192)
	max_size_slider.value = Vector2(2048, 2048)
	max_size_slider.show_ratio = false
	max_size_slider.suffix_x = "px"
	max_size_slider.suffix_y = "px"
	pages_button.text = "On"
	pages_button.button_pressed = true
	_setup_slider(padding_slider, 0, 16, "px")
	extrude_button.text = "On"
	extrude_button.tooltip_text = "Repeat the outermost pixels of the parts in the padding"
	_fill_grid(
		atlas_grid,
		{
			"Maximum size:": max_size_slider,
			"Split into several images:": pages_button,
			"Padding:": padding_slider,
			"Extrude edges:": extrude_button,
		}
	)
	container.add_child(atlas_grid)

	var path_container := HBoxContainer.new()
	path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_container.add_child(path_edit)
	var browse_button := Button.new()
	browse_button.text = "Browse"
	browse_button.pressed.connect(_on_browse_pressed)
	path_container.add_child(browse_button)
	container.add_child(path_container)

	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	# The question whether to overwrite files is asked when exporting.
	file_dialog.overwrite_warning_enabled = false
	file_dialog.file_selected.connect(func(path: String): path_edit.text = path)
	add_child(file_dialog)
	overwrite_dialog.ok_button_text = "Overwrite"
	overwrite_dialog.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	overwrite_dialog.confirmed.connect(save)
	add_child(overwrite_dialog)

	scale_slider.value_changed.connect(_on_value_changed)
	loop_button.toggled.connect(_on_value_changed)
	transparent_button.toggled.connect(_on_value_changed)
	background_button.color_changed.connect(_on_value_changed)
	max_size_slider.value_changed.connect(_on_value_changed)
	pages_button.toggled.connect(_on_value_changed)
	padding_slider.value_changed.connect(_on_value_changed)
	extrude_button.toggled.connect(_on_value_changed)
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(_on_visibility_changed)


func _process(delta: float) -> void:
	if not visible or export_type != ExportType.GIF or _playback.is_empty():
		return
	var clip := _sprites.get_current()
	_playback_time += delta
	var duration := clip.get_frame_duration(
		_playback[_playback_position], Global.current_project.fps
	)
	if _playback_time < duration:
		return
	_playback_time = 0.0
	if _playback_position < _playback.size() - 1 or loop_button.button_pressed:
		_playback_position = (_playback_position + 1) % _playback.size()
	preview.texture = _sprites.renderer.get_frame_texture(clip, _playback[_playback_position])


static func fill_menu(menu: PopupMenu) -> void:
	for i in TITLES.size():
		menu.add_item(TITLES[i], i)


func open(sprites: SpriteClips, new_type: ExportType) -> void:
	_sprites = sprites
	export_type = new_type
	title = TITLES[export_type]
	gif_grid.visible = export_type == ExportType.GIF
	atlas_grid.visible = export_type == ExportType.ATLAS
	_load_settings(sprites.export_settings.get(ExportType.keys()[export_type].to_lower(), {}))
	_update()
	popup_centered_clamped(Vector2i(420, 480))


func save() -> void:
	var path := _get_path()
	_is_saving = true
	get_ok_button().disabled = true
	var error := OK
	if export_type == ExportType.GIF:
		var exporter := _create_gif_exporter()
		var frames := exporter.get_frames(_sprites, _sprites.get_current())
		var progress := [0]
		exporter.progressed.connect(
			func():
				progress[0] += 1
				info_label.text = "%s / %s" % [progress[0], frames.size()]
		)
		error = await exporter.save(frames, path)
	else:
		error = _atlas.save(path)
	_is_saving = false
	if error == OK:
		_sprites.export_settings[ExportType.keys()[export_type].to_lower()] = _get_settings()
		Global.notification_label("File(s) exported")
		hide()
	else:
		Global.popup_error(
			tr("File failed to save. Error code %s (%s)") % [error, error_string(error)]
		)
		_update()


func _setup_slider(slider: ValueSlider, minimum: int, maximum: int, suffix: String) -> void:
	slider.min_value = minimum
	slider.max_value = maximum
	slider.value = 1
	slider.suffix = suffix
	slider.custom_minimum_size = Vector2(200, 24)


func _fill_grid(grid: GridContainer, rows: Dictionary) -> void:
	grid.columns = 2
	for text: String in rows:
		var label := Label.new()
		label.text = text
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		(rows[text] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rows[text])


func _create_gif_exporter() -> SpriteGIFExporter:
	var exporter := SpriteGIFExporter.new()
	exporter.scale = int(scale_slider.value)
	exporter.loops = loop_button.button_pressed
	exporter.is_transparent = transparent_button.button_pressed
	exporter.background_color = background_button.color
	return exporter


func _update() -> void:
	var error := ""
	background_button.disabled = transparent_button.button_pressed
	extrude_button.disabled = padding_slider.value < 1
	if export_type == ExportType.GIF:
		var clip := _sprites.get_current()
		_playback = clip.get_playback(loop_button.button_pressed)
		_playback_position = 0
		_playback_time = 0.0
		var size := clip.size * int(scale_slider.value)
		if _playback.is_empty():
			error = "There are no frames to export."
			preview.texture = null
		elif maxi(size.x, size.y) > SpriteGIFExporter.MAX_IMAGE_SIZE:
			error = "The image is too large."
		else:
			preview.texture = _sprites.renderer.get_frame_texture(clip, _playback[0])
			info_label.text = "%s×%s, %s" % [size.x, size.y, tr("Frames: %s") % _playback.size()]
	else:
		_atlas.max_size = Vector2i(max_size_slider.value)
		_atlas.allows_several_pages = pages_button.button_pressed
		_atlas.padding = int(padding_slider.value)
		_atlas.extrudes_edges = extrude_button.button_pressed and _atlas.padding > 0
		error = _atlas.pack(_sprites)
		preview.texture = null
		if error.is_empty():
			preview.texture = ImageTexture.create_from_image(_atlas.pages[0])
			var sizes := PackedStringArray()
			for page in _atlas.pages:
				sizes.append("%s×%s" % [page.get_width(), page.get_height()])
			info_label.text = tr("Images: %s") % ", ".join(sizes)
	if not error.is_empty():
		info_label.text = error
	get_ok_button().disabled = not error.is_empty()


func _get_settings() -> Dictionary:
	var settings := {"path": path_edit.text}
	if export_type == ExportType.GIF:
		settings["scale"] = scale_slider.value
		settings["loops"] = loop_button.button_pressed
		settings["is_transparent"] = transparent_button.button_pressed
		settings["background_color"] = background_button.color.to_html(false)
	else:
		settings["max_size"] = [max_size_slider.value.x, max_size_slider.value.y]
		settings["allows_several_pages"] = pages_button.button_pressed
		settings["padding"] = padding_slider.value
		settings["extrudes_edges"] = extrude_button.button_pressed
	return settings


func _load_settings(settings: Dictionary) -> void:
	path_edit.text = settings.get("path", _get_default_path())
	scale_slider.set_value_no_signal_update_display(settings.get("scale", 1))
	loop_button.set_pressed_no_signal(settings.get("loops", true))
	transparent_button.set_pressed_no_signal(settings.get("is_transparent", true))
	background_button.color = Color(settings.get("background_color", "ffffff"))
	var max_size: Array = settings.get("max_size", [2048, 2048])
	max_size_slider.set_value_no_signal(Vector2(max_size[0], max_size[1]))
	pages_button.set_pressed_no_signal(settings.get("allows_several_pages", true))
	padding_slider.set_value_no_signal_update_display(settings.get("padding", 1))
	extrude_button.set_pressed_no_signal(settings.get("extrudes_edges", false))


func _get_default_path() -> String:
	var project := Global.current_project
	var directory: String = project.export_profile.directory_path
	if directory.is_empty():
		directory = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	var file_name := project.name
	if export_type == ExportType.GIF:
		file_name += " " + _sprites.get_current().name
	return directory.path_join(file_name.validate_filename() + "." + EXTENSIONS[export_type])


func _get_path() -> String:
	var path := path_edit.text.strip_edges()
	if path.get_extension().to_lower() != EXTENSIONS[export_type]:
		path += "." + EXTENSIONS[export_type]
	return path


func _on_value_changed(_value: Variant) -> void:
	if _sprites and not _is_saving:
		_update()


func _on_browse_pressed() -> void:
	file_dialog.use_native_dialog = Global.use_native_file_dialogs
	file_dialog.filters = ["*." + EXTENSIONS[export_type]]
	file_dialog.current_path = _get_path()
	file_dialog.popup_centered_clamped(Vector2i(800, 500))


func _on_confirmed() -> void:
	if _is_saving:
		return
	var path := _get_path()
	if not path.is_absolute_path() or not DirAccess.dir_exists_absolute(path.get_base_dir()):
		Global.popup_error(tr("The folder does not exist."))
		return
	var paths := (
		PackedStringArray([path]) if export_type == ExportType.GIF else _atlas.get_paths(path)
	)
	var existing := PackedStringArray()
	for file_path in paths:
		if FileAccess.file_exists(file_path):
			existing.append(file_path.get_file())
	if existing.is_empty():
		save()
		return
	overwrite_dialog.title = tr("Overwrite")
	overwrite_dialog.dialog_text = (
		tr("These files already exist. Overwrite them?") + "\n\n" + "\n".join(existing)
	)
	overwrite_dialog.popup_centered_clamped(Vector2i(300, 0))


func _on_visibility_changed() -> void:
	Global.dialog_open(visible)
	if not visible:
		_playback.clear()
