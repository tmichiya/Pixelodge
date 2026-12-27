class_name ClipSizeDialog
extends ConfirmationDialog
## Changes the canvas size of a [SpriteClip], without moving its parts away from an edge.

const ANCHORS := [
	"Top left",
	"Top center",
	"Top right",
	"Center left",
	"Center",
	"Center right",
	"Bottom left",
	"Bottom center",
	"Bottom right"
]

var size_slider: ValueSliderV2 = (
	preload("res://src/UI/Nodes/Sliders/ValueSliderV2.tscn").instantiate()
)
var anchor_buttons: Array[Button] = []

var _sprites: SpriteClips


func _init() -> void:
	title = "Change the clip size"
	size_slider.min_value = Vector2.ONE
	size_slider.max_value = Vector2(1024, 1024)
	size_slider.allow_greater = true
	size_slider.suffix_x = "px"
	size_slider.suffix_y = "px"
	var container := VBoxContainer.new()
	container.add_child(size_slider)
	var label := Label.new()
	label.text = "Anchor:"
	container.add_child(label)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var group := ButtonGroup.new()
	for i in ANCHORS.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = ANCHORS[i]
		button.custom_minimum_size = Vector2(32, 32)
		button.button_pressed = i == 4
		anchor_buttons.append(button)
		grid.add_child(button)
	container.add_child(grid)
	add_child(container)
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(func(): Global.dialog_open(visible))


func open(sprites: SpriteClips) -> void:
	_sprites = sprites
	size_slider.value = sprites.get_current().size
	popup_centered_clamped(Vector2i(280, 0))


func _on_confirmed() -> void:
	var anchor := 0
	for i in anchor_buttons.size():
		if anchor_buttons[i].button_pressed:
			anchor = i
	var clip := _sprites.get_current()
	var new_size := Vector2i(size_slider.value)
	var space := Vector2(new_size - clip.size)
	var factor := Vector2(anchor % 3, anchor / 3) / 2.0
	_sprites.resize_clip(new_size, Vector2i((space * factor).floor()))
