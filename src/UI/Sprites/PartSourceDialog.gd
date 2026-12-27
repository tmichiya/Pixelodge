class_name PartSourceDialog
extends ConfirmationDialog
## Changes which area of which image a [SpritePart] shows.

var asset_button := OptionButton.new()
var frame_slider := ValueSlider.new()
var position_slider := _create_slider(0)
var size_slider := _create_slider(1)
var preview := TextureRect.new()

var _sprites: SpriteClips
var _part: SpritePart  ## A copy of the part that is being changed.


func _init() -> void:
	title = "Part properties"
	var grid := GridContainer.new()
	grid.columns = 2
	asset_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	frame_slider.min_value = 1
	frame_slider.custom_minimum_size = Vector2(200, 24)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.custom_minimum_size = Vector2(200, 128)
	var rows := {
		"Image asset:": asset_button,
		"Frame:": frame_slider,
		"Position:": position_slider,
		"Size:": size_slider,
		"Preview:": preview,
	}
	for text: String in rows:
		var label := Label.new()
		label.text = text
		grid.add_child(label)
		(rows[text] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rows[text])
	add_child(grid)
	asset_button.item_selected.connect(_on_asset_selected)
	frame_slider.value_changed.connect(_on_value_changed)
	position_slider.value_changed.connect(_on_value_changed)
	size_slider.value_changed.connect(_on_value_changed)
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(func(): Global.dialog_open(visible))


func open(sprites: SpriteClips) -> void:
	_sprites = sprites
	var clip := sprites.get_current()
	var part := clip.get_part(clip.current_frame, clip.layers[clip.current_layer])
	if part == null:
		return
	_part = part.duplicate()
	var assets := part.asset.file.assets
	asset_button.clear()
	for asset in assets:
		asset_button.add_item(asset.asset_name)
	asset_button.selected = assets.find(part.asset)
	frame_slider.max_value = part.asset.frames.size()
	frame_slider.set_value_no_signal_update_display(part.asset.frames.find(part.frame) + 1)
	position_slider.set_value_no_signal(part.rect.position)
	size_slider.set_value_no_signal(part.rect.size)
	_update_preview()
	popup_centered_clamped(Vector2i(360, 0))


func _create_slider(minimum: int) -> ValueSliderV2:
	var slider: ValueSliderV2 = (
		preload("res://src/UI/Nodes/Sliders/ValueSliderV2.tscn").instantiate()
	)
	slider.min_value = Vector2(minimum, minimum)
	slider.max_value = Vector2(1024, 1024)
	slider.allow_greater = true
	return slider


func _on_asset_selected(index: int) -> void:
	var asset := Global.current_project.file.assets[index]
	frame_slider.max_value = asset.frames.size()
	_on_value_changed()


func _on_value_changed(_value: Variant = null) -> void:
	_part.asset = Global.current_project.file.assets[asset_button.selected]
	_part.frame = _part.asset.frames[clampi(
		int(frame_slider.value) - 1, 0, _part.asset.frames.size() - 1
	)]
	_part.rect = Rect2i(position_slider.value, size_slider.value)
	_update_preview()


func _update_preview() -> void:
	preview.texture = _sprites.renderer.get_part_texture(_part)


func _on_confirmed() -> void:
	var clip := _sprites.get_current()
	var part := clip.get_part(clip.current_frame, clip.layers[clip.current_layer])
	if part == null:
		return
	var source := _part
	_sprites.edit(
		"Change part properties",
		func():
			part.asset = source.asset
			part.frame = source.frame
			part.rect = source.rect
	)
