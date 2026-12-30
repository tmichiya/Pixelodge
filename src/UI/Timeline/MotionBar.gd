class_name MotionBar
extends HBoxContainer
## The tabs above the timeline, that switch between the motions of the project.

enum MenuOptions { ADD, DUPLICATE, REMOVE, MOVE_LEFT, MOVE_RIGHT, PROPERTIES }

var add_button := Button.new()
var tab_bar := TabBar.new()
var popup_menu := PopupMenu.new()
var properties_dialog := ConfirmationDialog.new()
var name_edit := LineEdit.new()
var play_order_button := OptionButton.new()
var duration_slider := ValueSlider.new()

var _palette_button := FramePaletteButton.new()
var _motions: Array[Motion] = []
var _menu_motion: Motion


func _ready() -> void:
	add_button.text = "+"
	add_button.theme_type_variation = &"IconButton"
	add_button.tooltip_text = "Add a new motion"
	add_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_button.pressed.connect(func(): add_motion(Global.current_project.get_motions()[-1]))
	add_child(add_button)
	tab_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_bar.drag_to_rearrange_enabled = true
	tab_bar.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tab_bar.tab_clicked.connect(_on_tab_clicked)
	tab_bar.tab_rmb_clicked.connect(_on_tab_rmb_clicked)
	tab_bar.active_tab_rearranged.connect(_on_active_tab_rearranged)
	tab_bar.gui_input.connect(_on_tab_bar_gui_input)
	add_child(tab_bar)
	_palette_button.updated.connect(_update_visibility)
	add_child(_palette_button)

	popup_menu.add_item("Add a new motion", MenuOptions.ADD)
	popup_menu.add_item("Duplicate motion", MenuOptions.DUPLICATE)
	popup_menu.add_item("Remove motion", MenuOptions.REMOVE)
	popup_menu.add_separator()
	popup_menu.add_item("Move motion left", MenuOptions.MOVE_LEFT)
	popup_menu.add_item("Move motion right", MenuOptions.MOVE_RIGHT)
	popup_menu.add_separator()
	popup_menu.add_item("Motion properties", MenuOptions.PROPERTIES)
	popup_menu.id_pressed.connect(func(id: int): run_command(id, _menu_motion))
	add_child(popup_menu)
	_setup_properties_dialog()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), get_theme_color(&"band", &"Design"))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"go_to_next_motion"):
		select_adjacent_motion(1)
	elif event.is_action_pressed(&"go_to_previous_motion"):
		select_adjacent_motion(-1)


func _setup_properties_dialog() -> void:
	properties_dialog.title = "Motion properties"
	var grid := GridContainer.new()
	grid.columns = 2
	for option in ["Forward", "Backwards", "Ping-Pong", "Ping-Pong, backwards first"]:
		play_order_button.add_item(option)
	duration_slider.min_value = 0.01
	duration_slider.max_value = 10
	duration_slider.step = 0.01
	duration_slider.allow_greater = true
	duration_slider.suffix = "x"
	duration_slider.custom_minimum_size = Vector2(200, 24)
	var rows := {"Name:": name_edit, "Play order:": play_order_button, "Duration:": duration_slider}
	for text: String in rows:
		var label := Label.new()
		label.text = text
		grid.add_child(label)
		rows[text].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rows[text])
	properties_dialog.add_child(grid)
	properties_dialog.register_text_enter(name_edit)
	properties_dialog.confirmed.connect(_on_properties_dialog_confirmed)
	properties_dialog.visibility_changed.connect(
		func(): Global.dialog_open(properties_dialog.visible)
	)
	add_child(properties_dialog)


## Shows the motions of the current project.
func update_tabs() -> void:
	var project := Global.current_project
	_motions = project.get_motions()
	var current_tab := _motions.find(project.get_current_motion())
	if tab_bar.tab_count != _motions.size():
		tab_bar.clear_tabs()
		for motion in _motions:
			tab_bar.add_tab(motion.name)
	for i in _motions.size():
		tab_bar.set_tab_title(i, _motions[i].name)
	tab_bar.current_tab = current_tab
	tab_bar.ensure_tab_visible(current_tab)
	_update_visibility()


## The row only takes up space if there is something to choose. The first motion can be added
## with [FrameMenu].
func _update_visibility() -> void:
	visible = _motions.size() > 1 or _palette_button.visible


func select_motion(motion: Motion) -> void:
	var project := Global.current_project
	if motion == project.get_current_motion():
		return
	Global.transform_content_confirmed.emit()
	project.selected_cels.clear()
	project.change_cel(project.get_motion_range(motion).x)


## Selects the next motion if [param direction] is 1, or the previous one if it is -1.
func select_adjacent_motion(direction: int) -> void:
	var motions := Global.current_project.get_motions()
	var index := motions.find(Global.current_project.get_current_motion())
	select_motion(motions[posmod(index + direction, motions.size())])


## Adds a motion with one empty frame, after [param previous_motion].
func add_motion(previous_motion: Motion) -> void:
	var project := Global.current_project
	var motion := Motion.new(_get_unused_name(tr("Motion %s")))
	var frame := project.new_empty_frame()
	frame.motion = motion
	_insert_frames([frame], project.get_motion_range(previous_motion).y + 1, "Add motion")


## Copies all frames and tags of [param motion]. Shared cels are also shared in the copy,
## but not with the original.
func duplicate_motion(motion: Motion) -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit()
	var new_motion := motion.duplicate()
	new_motion.name = _get_unused_name(motion.name + " (%s)")
	var motion_range := project.get_motion_range(motion)
	var new_frames: Array[Frame] = []
	var first_cel_of_link_set := {}  # Layer index and first cel -> copied cel
	for frame_index in range(motion_range.x, motion_range.y + 1):
		var frame := project.frames[frame_index]
		var new_frame := Frame.new()
		new_frame.duration = frame.duration
		new_frame.user_data = frame.user_data
		new_frame.palette = frame.palette
		new_frame.motion = new_motion
		for cel in frame.cels:
			var new_cel := cel.duplicate_cel()
			var original: BaseCel = cel
			if cel.link_set != null and not cel.link_set.get("cels", []).is_empty():
				original = cel.link_set["cels"][0]
			if original != cel or cel.link_set != null:
				if first_cel_of_link_set.has(original):
					var first_cel: BaseCel = first_cel_of_link_set[original]
					new_cel.set_content(first_cel.get_content(), first_cel.image_texture)
					new_cel.link_set = first_cel.link_set
				else:
					new_cel.set_content(cel.copy_content())
					new_cel.link_set = {"cels": [], "hue": randf()}
					first_cel_of_link_set[original] = new_cel
			else:
				new_cel.set_content(cel.copy_content())
			new_frame.cels.append(new_cel)
		new_frames.append(new_frame)

	var new_tags: Array[AnimationTag] = []
	for tag in project.animation_tags:
		if tag.from - 1 >= motion_range.x and tag.to - 1 <= motion_range.y:
			var new_tag := tag.duplicate()
			new_tag.from += new_frames.size()
			new_tag.to += new_frames.size()
			new_tags.append(new_tag)
	_insert_frames(new_frames, motion_range.y + 1, "Duplicate motion", new_tags)


func remove_motion(motion: Motion) -> void:
	var project := Global.current_project
	if project.get_motions().size() == 1:
		return
	var motion_range := project.get_motion_range(motion)
	var frame_count := motion_range.y - motion_range.x + 1
	var indices := PackedInt32Array(range(motion_range.x, motion_range.y + 1))
	var removed_frames := project.frames.slice(motion_range.x, motion_range.y + 1)
	var new_tags: Array[AnimationTag] = []
	for tag in project.animation_tags:
		var new_tag := tag.duplicate()
		if tag.from - 1 > motion_range.y:
			new_tag.from -= frame_count
			new_tag.to -= frame_count
		elif tag.to - 1 >= motion_range.x:
			continue
		new_tags.append(new_tag)
	var new_current_frame := project.current_frame
	if new_current_frame > motion_range.y:
		new_current_frame -= frame_count
	elif new_current_frame >= motion_range.x:
		new_current_frame = mini(motion_range.x, project.frames.size() - frame_count - 1)
	project.undo_redo.create_action("Remove motion")
	project.undo_redo.add_do_method(project.remove_frames.bind(indices))
	project.undo_redo.add_undo_method(project.add_frames.bind(removed_frames, indices))
	_commit_frame_change(project, new_tags, new_current_frame)


## Moves [param motion] so that it becomes the motion number [param to].
func move_motion(motion: Motion, to: int) -> void:
	var project := Global.current_project
	var motions := project.get_motions()
	if to < 0 or to >= motions.size() or to == motions.find(motion):
		return
	var old_range := project.get_motion_range(motion)
	motions.erase(motion)
	motions.insert(to, motion)
	var offsets: Dictionary[Motion, int] = {}  # How many frames each motion moves to the right
	var position := 0
	for other_motion in motions:
		var other_range := project.get_motion_range(other_motion)
		offsets[other_motion] = position - other_range.x
		position += other_range.y - other_range.x + 1
	var new_tags: Array[AnimationTag] = []
	for tag in project.animation_tags:
		var new_tag := tag.duplicate()
		var offset := offsets[project.frames[tag.from - 1].motion]
		new_tag.from += offset
		new_tag.to += offset
		new_tags.append(new_tag)
	var from_indices := PackedInt32Array(range(old_range.x, old_range.y + 1))
	var new_start := old_range.x + offsets[motion]
	var to_indices := PackedInt32Array(range(new_start, new_start + from_indices.size()))
	var new_current_frame := project.current_frame + offsets[project.get_current_motion()]
	project.undo_redo.create_action("Move motion")
	project.undo_redo.add_do_method(project.move_frames.bind(from_indices, to_indices))
	project.undo_redo.add_undo_method(project.move_frames.bind(to_indices, from_indices))
	_commit_frame_change(project, new_tags, new_current_frame)


## Runs the command [param id] of [enum MenuOptions] on [param motion].
func run_command(id: int, motion: Motion) -> void:
	match id:
		MenuOptions.ADD:
			add_motion(motion)
		MenuOptions.DUPLICATE:
			duplicate_motion(motion)
		MenuOptions.REMOVE:
			remove_motion(motion)
		MenuOptions.MOVE_LEFT:
			move_motion(motion, _motions.find(motion) - 1)
		MenuOptions.MOVE_RIGHT:
			move_motion(motion, _motions.find(motion) + 1)
		MenuOptions.PROPERTIES:
			show_properties(motion)


func show_properties(motion: Motion) -> void:
	_menu_motion = motion
	name_edit.text = motion.name
	play_order_button.select(motion.play_order)
	duration_slider.value = motion.duration_scale
	properties_dialog.popup_centered_clamped(Vector2i(360, 0))
	name_edit.grab_focus()
	name_edit.select_all()


func _insert_frames(
	new_frames: Array[Frame], at: int, action_name: String, added_tags: Array[AnimationTag] = []
) -> void:
	var project := Global.current_project
	var new_tags: Array[AnimationTag] = []
	for tag in project.animation_tags:
		var new_tag := tag.duplicate()
		if tag.from - 1 >= at:
			new_tag.from += new_frames.size()
			new_tag.to += new_frames.size()
		new_tags.append(new_tag)
	new_tags.append_array(added_tags)
	var indices := PackedInt32Array(range(at, at + new_frames.size()))
	project.undo_redo.create_action(action_name)
	project.undo_redo.add_do_method(project.add_frames.bind(new_frames, indices))
	project.undo_redo.add_undo_method(project.remove_frames.bind(indices))
	_commit_frame_change(project, new_tags, at)


func _commit_frame_change(
	project: Project, new_tags: Array[AnimationTag], new_current_frame: int
) -> void:
	project.undo_redo.add_do_property(project, "animation_tags", new_tags)
	project.undo_redo.add_undo_property(project, "animation_tags", project.animation_tags)
	project.undo_redo.add_do_method(project.change_cel.bind(new_current_frame))
	project.undo_redo.add_undo_method(project.change_cel.bind(project.current_frame))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


## Replaces the %s of [param pattern] with the first number that gives a new name.
func _get_unused_name(pattern: String) -> String:
	var names := Global.current_project.get_motions().map(func(motion: Motion): return motion.name)
	var number := 2
	while pattern.replace("%s", str(number)) in names:
		number += 1
	return pattern.replace("%s", str(number))


func _on_tab_clicked(tab: int) -> void:
	if tab >= 0 and tab < _motions.size():
		select_motion(_motions[tab])


func _on_tab_rmb_clicked(tab: int) -> void:
	_menu_motion = _motions[tab]
	popup_menu.set_item_disabled(
		popup_menu.get_item_index(MenuOptions.REMOVE), _motions.size() == 1
	)
	popup_menu.set_item_disabled(popup_menu.get_item_index(MenuOptions.MOVE_LEFT), tab == 0)
	popup_menu.set_item_disabled(
		popup_menu.get_item_index(MenuOptions.MOVE_RIGHT), tab == _motions.size() - 1
	)
	popup_menu.popup_on_parent(Rect2(get_global_mouse_position(), Vector2.ONE))


func _on_active_tab_rearranged(to: int) -> void:
	# At this point, only the tab has moved.
	move_motion(Global.current_project.get_current_motion(), to)


func _on_tab_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.double_click:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var tab := tab_bar.get_tab_idx_at_point(event.position)
			if tab != -1:
				show_properties(_motions[tab])


func _on_properties_dialog_confirmed() -> void:
	var undo_redo := Global.current_project.undo_redo
	var new_name := name_edit.text.strip_edges()
	if new_name.is_empty():
		new_name = _menu_motion.name
	undo_redo.create_action("Change motion properties")
	var new_values := {
		"name": new_name,
		"play_order": play_order_button.selected,
		"duration_scale": duration_slider.value
	}
	for property: String in new_values:
		undo_redo.add_do_property(_menu_motion, property, new_values[property])
		undo_redo.add_undo_property(_menu_motion, property, _menu_motion.get(property))
	undo_redo.add_do_method(update_tabs)
	undo_redo.add_undo_method(update_tabs)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()
