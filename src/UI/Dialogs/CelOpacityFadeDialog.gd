class_name CelOpacityFadeDialog
extends ConfirmationDialog
## Changes the opacity of cels little by little from the first to the last frame.

enum Easing { LINEAR, EASE_IN, EASE_OUT, EASE_IN_OUT }

const EASING_NAMES: PackedStringArray = ["Linear", "Ease in", "Ease out", "Ease in and out"]

var from_slider := ValueSlider.new()
var to_slider := ValueSlider.new()
var easing_button := OptionButton.new()
var info_label := Label.new()


func _init() -> void:
	title = "Fade the opacity of cels"
	var grid := GridContainer.new()
	grid.columns = 2
	for easing_name in EASING_NAMES:
		easing_button.add_item(easing_name)
	for slider: ValueSlider in [from_slider, to_slider]:
		slider.suffix = "%"
		slider.custom_minimum_size = Vector2(200, 24)
	from_slider.value = 100
	to_slider.value = 0
	var rows: Dictionary[String, Control] = {
		"From:": from_slider, "To:": to_slider, "Change:": easing_button
	}
	for text in rows:
		var label := Label.new()
		label.text = text
		grid.add_child(label)
		rows[text].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rows[text])
	var vbox := VBoxContainer.new()
	vbox.add_child(grid)
	vbox.add_child(info_label)
	add_child(vbox)
	about_to_popup.connect(_update_info)
	visibility_changed.connect(func(): Global.dialog_open(visible))
	confirmed.connect(_on_confirmed)


## Returns the cels that change on each frame. If the selected cels are all on one frame,
## the whole motion changes instead, on the layers of the selected cels.
static func get_cels(project: Project) -> Dictionary[int, Array]:
	var frames: Dictionary[int, bool] = {}
	var layers: Dictionary[int, bool] = {}
	for cel_index in project.selected_cels:
		frames[cel_index[0]] = true
		layers[cel_index[1]] = true
	var result: Dictionary[int, Array] = {}
	if frames.size() > 1:
		for cel_index in project.selected_cels:
			result.get_or_add(cel_index[0], []).append(cel_index[1])
	else:
		var motion_range := project.get_motion_range()
		for frame in range(motion_range.x, motion_range.y + 1):
			result[frame] = layers.keys()
	result.sort()
	return result


static func ease_weight(weight: float, easing: Easing) -> float:
	match easing:
		Easing.EASE_IN:
			return weight * weight
		Easing.EASE_OUT:
			return 1.0 - (1.0 - weight) * (1.0 - weight)
		Easing.EASE_IN_OUT:
			return smoothstep(0.0, 1.0, weight)
	return weight


func _update_info() -> void:
	var frames := get_cels(Global.current_project).keys()
	info_label.text = tr("Frames: %s to %s") % [frames[0] + 1, frames[-1] + 1]


func _on_confirmed() -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit(project)
	var cels := get_cels(project)
	var frames := cels.keys()
	var length := maxi(frames[-1] - frames[0], 1)
	project.undo_redo.create_action("Change Cel Opacity")
	for frame: int in frames:
		var weight := ease_weight(float(frame - frames[0]) / length, easing_button.selected)
		var opacity := lerpf(from_slider.value, to_slider.value, weight) / 100.0
		for layer: int in cels[frame]:
			var cel := project.frames[frame].cels[layer]
			project.undo_redo.add_do_property(cel, "opacity", opacity)
			project.undo_redo.add_undo_property(cel, "opacity", cel.opacity)
	project.undo_redo.add_do_property(Global.canvas, "update_all_layers", true)
	project.undo_redo.add_undo_property(Global.canvas, "update_all_layers", true)
	project.undo_redo.add_do_method(Global.canvas.queue_redraw)
	project.undo_redo.add_undo_method(Global.canvas.queue_redraw)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()
