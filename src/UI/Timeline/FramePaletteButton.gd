class_name FramePaletteButton
extends OptionButton
## Chooses the palette of the selected frames, if every frame of the project has its own.
## See [member Project.per_frame_palette].

signal updated

var _palettes: Array[Palette] = []


func _ready() -> void:
	add_to_group(&"FramePaletteButtons")
	tooltip_text = "The palette of the selected frames"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fit_to_longest_item = false
	clip_text = true
	custom_minimum_size.x = 160
	item_selected.connect(func(index: int): set_palette(_palettes[index]))
	get_popup().about_to_popup.connect(update)
	Global.project_switched.connect(update)
	Global.project_color_mode_changed.connect(update)
	Global.cel_switched.connect(update)
	Palettes.palette_selected.connect(func(_palette_name: String): update.call_deferred())
	update()


## Updates all buttons, also if the current palette did not change.
static func update_all() -> void:
	Global.get_tree().call_group(&"FramePaletteButtons", &"update")


func _make_custom_tooltip(for_text: String) -> Object:
	# The items are not translated, but the tooltip is.
	var label := Label.new()
	label.text = tr(for_text)
	return label


func update() -> void:
	var project := Global.current_project
	visible = is_instance_valid(project) and project.uses_frame_palettes()
	updated.emit()
	if not visible:
		return
	clear()
	_palettes.clear()
	for palette: Palette in project.palettes.values():
		_palettes.append(palette)
		add_item(palette.name)
	# These are copied to the file once they are chosen.
	for palette: Palette in Palettes.palettes.values():
		_palettes.append(palette)
		add_item("%s (%s)" % [palette.name, tr("registered palette")])
	select(_palettes.find(project.frames[project.current_frame].palette))


## Uses [param palette] in all of the selected frames.
func set_palette(palette: Palette) -> void:
	var project := Global.current_project
	var frames: Array[Frame] = [project.frames[project.current_frame]]
	for cel_index in project.selected_cels:
		if not project.frames[cel_index[0]] in frames:
			frames.append(project.frames[cel_index[0]])
	project.undo_redo.create_action("Change frame palette")
	_add_palette_change(project, frames, palette)


## Turns [member Project.per_frame_palette] on or off.
## When it gets turned on, all frames start with the current palette.
static func toggle_per_frame_palette() -> void:
	var project := Global.current_project
	if not project.is_indexed() or not is_instance_valid(Palettes.current_palette):
		return
	var undo_redo := project.undo_redo
	undo_redo.create_action("Change palette per frame")
	undo_redo.add_do_property(project, "per_frame_palette", not project.per_frame_palette)
	undo_redo.add_undo_property(project, "per_frame_palette", project.per_frame_palette)
	_add_palette_change(project, project.frames, Palettes.current_palette)


static func _add_palette_change(project: Project, frames: Array[Frame], palette: Palette) -> void:
	var undo_redo := project.undo_redo
	if not palette.is_project_palette:
		# The frames can only use palettes that are saved together with them.
		palette = palette.duplicate()
		Palettes.undo_redo_add_palette(palette)
	for frame in frames:
		undo_redo.add_do_property(frame, "palette", palette)
		undo_redo.add_undo_property(frame, "palette", frame.palette)
	undo_redo.add_do_method(project.apply_frame_palettes)
	undo_redo.add_undo_method(project.apply_frame_palettes)
	undo_redo.add_do_method(project.select_frame_palette)
	undo_redo.add_undo_method(project.select_frame_palette)
	undo_redo.add_do_method(update_all)
	undo_redo.add_undo_method(update_all)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()
