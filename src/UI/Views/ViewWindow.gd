class_name ViewWindow
extends Window
## A window outside of the main one, that shows views of the open projects.

const TITLE := "Pixelorama"

var host := ViewHost.new()


func _init() -> void:
	title = TITLE
	visible = false  # The property below cannot be changed otherwise.
	# Even if the dialogs are embedded in the main window, this has to be able to leave it.
	force_native = true
	gui_embed_subwindows = true
	min_size = Vector2i(160, 120)
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	add_to_group(FloatingWindow.SCALED_WINDOWS_GROUP)
	host.forwards_keys = true
	add_child(host)


func _ready() -> void:
	content_scale_factor = get_tree().root.content_scale_factor
