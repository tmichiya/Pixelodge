class_name FrameMenu
extends PopupMenu
## The menu with the commands for the selected frames and cels, and for the motions.

enum Options {
	ADD,
	ADD_EMPTY,
	ADD_TAG,
	IMPORT_TAG,
	DUPLICATE,
	REMOVE,
	MOVE_LEFT,
	MOVE_RIGHT,
	REVERSE,
	CENTER,
	PROPERTIES,
	PLAY,
	PLAY_ONCE,
	PLAY_BACKWARDS,
	SELECT_FIRST,
	SELECT_PREVIOUS,
	SELECT_NEXT,
	SELECT_LAST,
	PALETTE_PER_FRAME,
	INCLUDED,
}
## The items of the cel menu that are not in the menu of the buttons of the cels.
enum CelOptions { OPACITY_FADE = 100 }

const FrameButton := preload("res://src/UI/Timeline/FrameButton.gd")
const CelButton := preload("res://src/UI/Timeline/CelButton.gd")

var select_submenu := PopupMenu.new()
var cel_submenu := PopupMenu.new()
var motion_submenu := PopupMenu.new()
var select_motion_submenu := PopupMenu.new()
var cel_mark_submenu := LabelColorMenu.new(_get_selected_cels, "Change Cel Mark")
var _opacity_fade_dialog: CelOpacityFadeDialog


func _ready() -> void:
	MenuBuilder.add_labeled_item(self, Options.ADD, "Add new frame", &"add_frame")
	MenuBuilder.add_item(self, Options.ADD_EMPTY, "Add an empty frame", &"add_empty_frame")
	MenuBuilder.add_item(self, Options.ADD_TAG, "Add tag...")
	MenuBuilder.add_item(self, Options.IMPORT_TAG, "Import Tag")
	add_separator()
	MenuBuilder.add_labeled_item(self, Options.DUPLICATE, "Duplicate frame", &"clone_frame")
	MenuBuilder.add_labeled_item(self, Options.REMOVE, "Delete frame", &"remove_frame")
	MenuBuilder.add_labeled_item(self, Options.MOVE_LEFT, "Move frame left", &"move_frame_left")
	MenuBuilder.add_labeled_item(self, Options.MOVE_RIGHT, "Move frame right", &"move_frame_right")
	MenuBuilder.add_item(self, Options.REVERSE, "Reverse Frames")
	MenuBuilder.add_item(self, Options.CENTER, "Center Frames")
	MenuBuilder.add_item(self, Options.PROPERTIES, "Frame properties...", &"frame_properties")
	add_separator()
	MenuBuilder.add_check_item(
		self, Options.INCLUDED, "Include in the animation", &"include_frame_in_animation"
	)
	add_separator()
	MenuBuilder.add_labeled_item(self, Options.PLAY, "Play", &"play_forward")
	MenuBuilder.add_item(self, Options.PLAY_ONCE, "Play once from the start", &"play_once")
	MenuBuilder.add_submenu(self, "Playback speed", PlaybackSpeedMenu.new())
	MenuBuilder.add_labeled_item(self, Options.PLAY_BACKWARDS, "Play backwards", &"play_backwards")
	add_separator()
	MenuBuilder.add_labeled_item(
		select_submenu, Options.SELECT_FIRST, "Select the first frame", &"go_to_first_frame"
	)
	MenuBuilder.add_labeled_item(
		select_submenu,
		Options.SELECT_PREVIOUS,
		"Select the previous frame",
		&"go_to_previous_frame"
	)
	MenuBuilder.add_labeled_item(
		select_submenu, Options.SELECT_NEXT, "Select the next frame", &"go_to_next_frame"
	)
	MenuBuilder.add_labeled_item(
		select_submenu, Options.SELECT_LAST, "Select the last frame", &"go_to_last_frame"
	)
	select_submenu.id_pressed.connect(_on_id_pressed)
	MenuBuilder.add_submenu(self, "Select frame", select_submenu)
	add_separator()
	MenuBuilder.add_check_item(self, Options.PALETTE_PER_FRAME, "Specify a palette per frame")
	add_separator()
	cel_submenu.about_to_popup.connect(_update_cel_submenu)
	cel_submenu.id_pressed.connect(_on_cel_id_pressed)
	cel_mark_submenu.other_selected.connect(
		func(): _get_cel_button().popup_menu.id_pressed.emit(CelButton.MenuOptions.PROPERTIES)
	)
	MenuBuilder.add_submenu(self, "Cel", cel_submenu)
	_setup_motion_submenu()
	about_to_popup.connect(_update_items)
	id_pressed.connect(_on_id_pressed)


func _setup_motion_submenu() -> void:
	motion_submenu.add_item("Add a new motion", MotionBar.MenuOptions.ADD)
	motion_submenu.add_item("Duplicate motion", MotionBar.MenuOptions.DUPLICATE)
	motion_submenu.add_item("Remove motion", MotionBar.MenuOptions.REMOVE)
	motion_submenu.add_item("Move motion left", MotionBar.MenuOptions.MOVE_LEFT)
	motion_submenu.add_item("Move motion right", MotionBar.MenuOptions.MOVE_RIGHT)
	motion_submenu.add_item("Motion properties", MotionBar.MenuOptions.PROPERTIES)
	motion_submenu.add_separator()
	select_motion_submenu.id_pressed.connect(_on_select_motion_id_pressed)
	MenuBuilder.add_submenu(motion_submenu, "Select motion", select_motion_submenu)
	motion_submenu.about_to_popup.connect(_update_motion_submenu)
	motion_submenu.id_pressed.connect(
		func(id: int):
			Global.animation_timeline.motion_bar.run_command(
				id, Global.current_project.get_current_motion()
			)
	)
	MenuBuilder.add_submenu(self, "Motion", motion_submenu)


func _update_items() -> void:
	var project := Global.current_project
	var timeline := Global.animation_timeline
	var is_single_frame := project.get_motion_range().x == project.get_motion_range().y
	var is_disabled: Dictionary[Options, bool] = {
		Options.REMOVE: is_single_frame,
		Options.MOVE_LEFT: timeline.move_frame_left.disabled,
		Options.MOVE_RIGHT: timeline.move_frame_right.disabled,
		Options.REVERSE: is_single_frame or project.selected_cels.size() <= 1,
		Options.PLAY: is_single_frame,
		Options.PLAY_ONCE: is_single_frame,
		Options.PLAY_BACKWARDS: is_single_frame,
		Options.PALETTE_PER_FRAME: not project.is_indexed(),
	}
	for option in is_disabled:
		set_item_disabled(get_item_index(option), is_disabled[option])
	var frame := project.frames[project.current_frame]
	set_item_checked(get_item_index(Options.INCLUDED), frame.is_included)
	set_item_checked(get_item_index(Options.PALETTE_PER_FRAME), project.per_frame_palette)


## Shows the same items as the menu of the button of the current cel, except for its shortcuts.
func _update_cel_submenu() -> void:
	cel_submenu.clear()
	var cel_button := _get_cel_button()
	if not is_instance_valid(cel_button):
		return
	var source := cel_button.popup_menu
	for i in source.item_count:
		cel_submenu.add_item(source.get_item_text(i), source.get_item_id(i))
	cel_submenu.add_separator()
	cel_submenu.add_item("Fade the opacity...", CelOptions.OPACITY_FADE)
	MenuBuilder.add_submenu(cel_submenu, "Cel mark", cel_mark_submenu)


func _update_motion_submenu() -> void:
	var project := Global.current_project
	var motions := project.get_motions()
	var current := motions.find(project.get_current_motion())
	motion_submenu.set_item_disabled(
		motion_submenu.get_item_index(MotionBar.MenuOptions.REMOVE), motions.size() == 1
	)
	motion_submenu.set_item_disabled(
		motion_submenu.get_item_index(MotionBar.MenuOptions.MOVE_LEFT), current == 0
	)
	motion_submenu.set_item_disabled(
		motion_submenu.get_item_index(MotionBar.MenuOptions.MOVE_RIGHT),
		current == motions.size() - 1
	)
	select_motion_submenu.clear()
	for i in motions.size():
		select_motion_submenu.add_radio_check_item(motions[i].name, i)
		select_motion_submenu.set_item_auto_translate_mode(i, Node.AUTO_TRANSLATE_MODE_DISABLED)
		select_motion_submenu.set_item_checked(i, i == current)


func _on_select_motion_id_pressed(id: int) -> void:
	Global.animation_timeline.motion_bar.select_motion(Global.current_project.get_motions()[id])


func _on_cel_id_pressed(id: int) -> void:
	if id == CelOptions.OPACITY_FADE:
		if not is_instance_valid(_opacity_fade_dialog):
			_opacity_fade_dialog = CelOpacityFadeDialog.new()
			Global.control.add_child(_opacity_fade_dialog)
		_opacity_fade_dialog.popup_centered()
		return
	_get_cel_button().popup_menu.id_pressed.emit(id)


func _on_id_pressed(id: int) -> void:
	var timeline := Global.animation_timeline
	var frame_options: Dictionary[int, int] = {
		Options.ADD_TAG: FrameButton.NEW_TAG,
		Options.IMPORT_TAG: FrameButton.IMPORT_TAG,
		Options.REVERSE: FrameButton.REVERSE,
		Options.CENTER: FrameButton.CENTER,
		Options.PROPERTIES: FrameButton.PROPERTIES,
	}
	if id in frame_options:
		_get_frame_button().popup_menu.id_pressed.emit(frame_options[id])
		return
	match id:
		Options.ADD:
			timeline.add_frame()
		Options.ADD_EMPTY:
			timeline.add_frame(true)
		Options.DUPLICATE:
			timeline._on_CopyFrame_pressed()
		Options.REMOVE:
			timeline.delete_frames()
		Options.MOVE_LEFT:
			timeline._on_MoveLeft_pressed()
		Options.MOVE_RIGHT:
			timeline._on_MoveRight_pressed()
		Options.INCLUDED:
			_toggle_included()
		Options.PLAY:
			timeline.play_forward.button_pressed = not timeline.play_forward.button_pressed
		Options.PLAY_ONCE:
			timeline.play_once()
		Options.PLAY_BACKWARDS:
			timeline.play_backwards.button_pressed = not timeline.play_backwards.button_pressed
		Options.SELECT_FIRST:
			timeline._on_FirstFrame_pressed()
		Options.SELECT_PREVIOUS:
			timeline._on_PreviousFrame_pressed()
		Options.SELECT_NEXT:
			timeline._on_NextFrame_pressed()
		Options.SELECT_LAST:
			timeline._on_LastFrame_pressed()
		Options.PALETTE_PER_FRAME:
			FramePaletteButton.toggle_per_frame_palette()


## Changes all selected frames to the opposite of the current one.
func _toggle_included() -> void:
	var project := Global.current_project
	var value := not project.frames[project.current_frame].is_included
	var frames: Array[Frame] = [project.frames[project.current_frame]]
	for cel_index in project.selected_cels:
		if project.frames[cel_index[0]] not in frames:
			frames.append(project.frames[cel_index[0]])
	project.undo_redo.create_action("Change the frames of the animation")
	for frame in frames:
		project.undo_redo.add_do_property(frame, "is_included", value)
		project.undo_redo.add_undo_property(frame, "is_included", frame.is_included)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


func _get_selected_cels() -> Array[BaseCel]:
	var project := Global.current_project
	var cels: Array[BaseCel] = [project.get_current_cel()]
	for cel_index in project.selected_cels:
		var cel := project.frames[cel_index[0]].cels[cel_index[1]]
		if cel not in cels:
			cels.append(cel)
	return cels


func _get_frame_button() -> FrameButton:
	for button: FrameButton in Global.animation_timeline.frame_hbox.get_children():
		if button.frame == Global.current_project.current_frame:
			return button
	return null


func _get_cel_button() -> CelButton:
	var timeline := Global.animation_timeline
	if not is_instance_valid(timeline) or not timeline.is_node_ready():
		return null
	var project := Global.current_project
	for cel_hbox in timeline.cel_vbox.get_children():
		for button: CelButton in cel_hbox.get_children():
			if button.frame == project.current_frame and button.layer == project.current_layer:
				return button
	return null
