class_name KeyframeMark
## Marks the keyframe button of a property whose value has been changed after its keyframe.
##
## Besides the color of the button, there is a dot in its corner.

const META := &"is_value_changed"
const RADIUS := 2.5


static func set_changed(button: TextureButton, is_changed: bool) -> void:
	if not button.has_meta(META):
		button.draw.connect(_draw.bind(button))
	button.set_meta(META, is_changed)
	var color := Color.WHITE
	if is_changed:
		color = DesignColors.get_color(&"mark")
	elif DesignColors.is_outlined() and button.modulate == Color.WHITE:
		color = DesignColors.get_color(&"icon")
	button.self_modulate = color
	button.queue_redraw()


static func _draw(button: TextureButton) -> void:
	if button.get_meta(META):
		button.draw_circle(Vector2(button.size.x - RADIUS, RADIUS), RADIUS, Color.WHITE)
