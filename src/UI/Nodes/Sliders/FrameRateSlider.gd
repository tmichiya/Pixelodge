class_name FrameRateSlider
extends PresetSlider
## Changes how many frames of the current project are played per second.
## All of these sliders always show the same value.

const FRAME_RATES: PackedFloat32Array = [6, 8, 12, 15, 24, 30, 60]

var _project: Project
var _fps_before := 0.0
var _is_editing := false


func _init() -> void:
	super()
	presets = FRAME_RATES
	slider.min_value = 0.1
	slider.max_value = 60
	slider.allow_greater = true
	slider.step = 0.1
	slider.snap_step = 1.0
	slider.snap_by_default = true
	slider.arrows_snap = true
	slider.suffix = "FPS"
	slider.custom_minimum_size = Vector2(80, 24)
	slider.tooltip_text = "Frames per second"
	edit_started.connect(_on_edit_started)
	value_edited.connect(_on_value_edited)
	edit_finished.connect(_on_edit_finished)


func _ready() -> void:
	Global.project_about_to_switch.connect(slider.finish_typing)
	Global.project_switched.connect(_on_project_switched)
	if is_instance_valid(Global.current_project):
		_on_project_switched()


func _on_project_switched() -> void:
	if is_instance_valid(_project) and _project.fps_changed.is_connected(_update_value):
		_project.fps_changed.disconnect(_update_value)
	_is_editing = false
	_project = Global.current_project
	_project.fps_changed.connect(_update_value)
	_update_value()


func _update_value() -> void:
	display(_project.fps)


func _on_edit_started() -> void:
	_is_editing = true
	_fps_before = _project.fps


## The animations already use the new value while it is being dragged.
func _on_value_edited(value: float) -> void:
	if not _is_editing:
		_fps_before = _project.fps
	_project.fps = value
	if not _is_editing:
		_commit()


func _on_edit_finished() -> void:
	if _is_editing:
		_is_editing = false
		_commit()


## Changes that are made shortly after each other, such as with the mouse wheel,
## are undone together.
func _commit() -> void:
	if is_equal_approx(_project.fps, _fps_before):
		return
	var undo_redo := _project.undo_redo
	undo_redo.create_action("Change frame rate", UndoRedo.MERGE_ENDS)
	undo_redo.add_do_property(_project, "fps", _project.fps)
	undo_redo.add_undo_property(_project, "fps", _fps_before)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.commit_action()
