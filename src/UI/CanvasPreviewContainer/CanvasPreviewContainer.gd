extends PanelContainer

const FRAME_ICON := preload("res://assets/graphics/misc/visible_area.svg")
const FIT_ICON := preload("res://assets/graphics/misc/fit.svg")
const CONFIG_SECTION := "canvas_preview"

var speed_slider := PlaybackSpeedSlider.new()
var frame_button := Button.new()
var fit_button := Button.new()
var visible_area_frame := VisibleAreaFrame.new()

@onready var preview_zoom_slider: VSlider = $VBox/HBox/VBoxContainer/PreviewZoomSlider
@onready var canvas_preview: Node2D = $"%CanvasPreview"
@onready var camera: CanvasCamera = $"%CameraPreview"
@onready var play_button: Button = $"%PlayButton"
@onready var start_frame: ValueSlider = $"%StartFrame"
@onready var end_frame: ValueSlider = $"%EndFrame"


func _ready() -> void:
	camera.zoom_changed.connect(_zoom_changed)
	visible_area_frame.preview_camera = camera
	$VBox/HBox/PreviewViewportContainer.add_child(visible_area_frame)
	_setup_buttons()


## The right button does nothing here, see [DockableContainer].
func is_empty_at(_point: Vector2) -> bool:
	return true


func _gui_input(event: InputEvent) -> void:
	var checker: ColorRect = $VBox/HBox/PreviewViewportContainer/SubViewport/TransparentChecker
	if event is InputEventMouseButton:
		var mouse_pos := checker.get_local_mouse_position()
		if (
			mouse_pos.x >= 0
			and mouse_pos.y >= 0
			and mouse_pos.x <= checker.size.x
			and mouse_pos.y <= checker.size.y
		):
			if event.double_click:
				if canvas_preview.mode == canvas_preview.Mode.SPRITESHEET:
					var sprite_sheet_idx = canvas_preview.frame_index
					var x: int = sprite_sheet_idx % canvas_preview.h_frames
					var y: int = sprite_sheet_idx / canvas_preview.v_frames
					mouse_pos += Vector2(x, y) * checker.size
				Global.camera.offset = mouse_pos


## Shows the whole picture.
func fit() -> void:
	var picture_size: Vector2 = Global.current_project.size
	if canvas_preview.mode == canvas_preview.Mode.SPRITESHEET:
		picture_size /= Vector2(canvas_preview.h_frames, canvas_preview.v_frames)
	camera.fit_to_frame(picture_size)


func _setup_buttons() -> void:
	speed_slider.value_edited.connect(func(value: float): canvas_preview.speed = value)
	frame_button.icon = FRAME_ICON
	frame_button.toggle_mode = true
	frame_button.tooltip_text = "Frame of the visible area\nDrag it to move the view"
	frame_button.button_pressed = Global.config_cache.get_value(
		CONFIG_SECTION, "show_visible_area", true
	)
	frame_button.toggled.connect(_on_frame_button_toggled)
	fit_button.icon = FIT_ICON
	fit_button.tooltip_text = "Fit to the panel"
	fit_button.pressed.connect(fit)
	var buttons := $VBox/Animation
	buttons.add_child(speed_slider)
	buttons.move_child(speed_slider, 1)
	for button: Button in [frame_button, fit_button]:
		button.custom_minimum_size = Vector2(24, 24)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		buttons.add_child(button)
	_update_frame_visibility()


func _on_frame_button_toggled(is_enabled: bool) -> void:
	Global.config_cache.set_value(CONFIG_SECTION, "show_visible_area", is_enabled)
	_update_frame_visibility()


## A part of a spritesheet is not displayed where it is on the canvas.
func _update_frame_visibility() -> void:
	visible_area_frame.visible = (
		frame_button.button_pressed and canvas_preview.mode == canvas_preview.Mode.TIMELINE
	)


func _zoom_changed() -> void:
	# Large pictures are smaller than the range of the slider allows.
	preview_zoom_slider.set_value_no_signal(camera.zoom.x)
	preview_zoom_slider.queue_redraw()


func _on_PreviewZoomSlider_value_changed(value: float) -> void:
	camera.zoom = Vector2(value, value)
	camera.update_transparent_checker_offset()


func _on_PlayButton_toggled(button_pressed: bool) -> void:
	if button_pressed:
		if canvas_preview.mode == canvas_preview.Mode.TIMELINE:
			if Global.current_project.frames.size() <= 1:
				play_button.button_pressed = false
				return
		else:
			if start_frame.value == end_frame.value:
				play_button.button_pressed = false
				return
		canvas_preview.animation_timer.start()
		Global.change_button_texturerect(play_button.get_child(0), "pause.svg")
	else:
		canvas_preview.animation_timer.stop()
		Global.change_button_texturerect(play_button.get_child(0), "play.svg")


func _on_OptionButton_item_selected(index: int) -> void:
	play_button.button_pressed = false
	canvas_preview.mode = index
	_update_frame_visibility()
	if index == 0:
		$VBox/Options.visible = false
		canvas_preview.transparent_checker.fit_rect(
			Rect2(Vector2.ZERO, Global.current_project.size)
		)
	else:
		$VBox/Options.visible = true
	canvas_preview.queue_redraw()


func _on_HFrames_value_changed(value: float) -> void:
	canvas_preview.h_frames = value
	var frames: int = canvas_preview.h_frames * canvas_preview.v_frames
	start_frame.max_value = frames
	end_frame.max_value = frames
	canvas_preview.queue_redraw()


func _on_VFrames_value_changed(value: float) -> void:
	canvas_preview.v_frames = value
	var frames: int = canvas_preview.h_frames * canvas_preview.v_frames
	start_frame.max_value = frames
	end_frame.max_value = frames
	canvas_preview.queue_redraw()


func _on_StartFrame_value_changed(value: float) -> void:
	canvas_preview.frame_index = value - 1
	canvas_preview.start_sprite_sheet_frame = value
	if end_frame.value < value:
		end_frame.value = value
	canvas_preview.queue_redraw()


func _on_EndFrame_value_changed(value: float) -> void:
	canvas_preview.end_sprite_sheet_frame = value
	if start_frame.value > value:
		start_frame.value = value
		canvas_preview.frame_index = value - 1
	canvas_preview.queue_redraw()


func _on_PreviewViewportContainer_mouse_entered() -> void:
	camera.set_process_input(true)


func _on_PreviewViewportContainer_mouse_exited() -> void:
	camera.set_process_input(false)
