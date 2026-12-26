class_name SpriteTagDialog
extends ConfirmationDialog
## Changes the properties of a [SpriteTag], or adds a new one.

var name_edit := LineEdit.new()
var from_slider := ValueSlider.new()
var to_slider := ValueSlider.new()
var play_order_button := OptionButton.new()
var repeat_slider := ValueSlider.new()
var color_button := ColorPickerButton.new()

var _sprites: SpriteClips
var _tag: SpriteTag
var _is_new := false


func _init() -> void:
	for text: String in ["Forward", "Backwards", "Ping-Pong", "Ping-Pong, backwards first"]:
		play_order_button.add_item(text)
	from_slider.min_value = 1
	to_slider.min_value = 1
	repeat_slider.max_value = 20
	repeat_slider.allow_greater = true
	repeat_slider.tooltip_text = "0 repeats the tag endlessly if the animation starts inside of it"
	var grid := GridContainer.new()
	grid.columns = 2
	var rows := {
		"Name:": name_edit,
		"From:": from_slider,
		"To:": to_slider,
		"Play order:": play_order_button,
		"Repeat:": repeat_slider,
		"Color:": color_button,
	}
	for text: String in rows:
		var label := Label.new()
		label.text = text
		grid.add_child(label)
		var control: Control = rows[text]
		control.custom_minimum_size = Vector2(200, 24)
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(control)
	add_child(grid)
	register_text_enter(name_edit)
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(func(): Global.dialog_open(visible))


## Creates a tag that covers all frames from the first to the last selected one.
func open_new(sprites: SpriteClips) -> void:
	var clip := sprites.get_current()
	var tag := SpriteTag.new()
	tag.name = tr("Tag %s") % (clip.tags.size() + 1)
	tag.from = clip.selected_frames.min()
	tag.to = clip.selected_frames.max()
	tag.color = Color.from_ok_hsl(fmod(clip.tags.size() * 0.19 + 0.7, 1.0), 0.7, 0.6)
	open(sprites, tag)
	title = "Add tag"
	_is_new = true


func open(sprites: SpriteClips, tag: SpriteTag) -> void:
	title = "Tag properties"
	_sprites = sprites
	_tag = tag
	_is_new = false
	var frame_count := sprites.get_current().frames.size()
	name_edit.text = tag.name
	from_slider.max_value = frame_count
	to_slider.max_value = frame_count
	from_slider.value = tag.from + 1
	to_slider.value = tag.to + 1
	play_order_button.selected = tag.play_order
	repeat_slider.value = tag.repeat
	color_button.color = tag.color
	popup_centered_clamped(Vector2i(320, 0))
	name_edit.grab_focus()
	name_edit.select_all()


func _on_confirmed() -> void:
	var tag := _tag
	var set_properties := func():
		tag.name = name_edit.text
		tag.from = int(minf(from_slider.value, to_slider.value)) - 1
		tag.to = int(maxf(from_slider.value, to_slider.value)) - 1
		tag.play_order = play_order_button.selected as Motion.PlayOrder
		tag.repeat = int(repeat_slider.value)
		tag.color = color_button.color
	if _is_new:
		set_properties.call()
		_sprites.add_tag(tag)
	else:
		_sprites.edit("Change tag properties", set_properties)
