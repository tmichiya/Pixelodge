class_name WindowCorners
extends Control
## Makes the area outside of the round corners of a window transparent, no matter what is there.
##
## It has to be above the content. The window needs a transparent background.

const SHADER := preload("res://src/Shaders/WindowCorners.gdshader")

var _window: Window


## Returns [code]false[/code] if the system always fills the corners of windows.
static func is_supported() -> bool:
	return (
		DisplayServer.has_feature(DisplayServer.FEATURE_WINDOW_TRANSPARENCY)
		and DisplayServer.is_window_transparency_available()
	)


func _init(window: Window) -> void:
	_window = window
	_window.transparent = true
	_window.transparent_bg = true
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	texture_filter = TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	material.shader = SHADER
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	var radius := ThemeShapes.WINDOW_RADIUS
	material.set_shader_parameter(&"radius", float(radius))
	material.set_shader_parameter(&"area", size)
	material.set_shader_parameter(&"display_scale", _window.content_scale_factor)
	var corner := Vector2.ONE * radius
	for x: float in [0.0, size.x - radius]:
		for y: float in [0.0, size.y - radius]:
			draw_rect(Rect2(Vector2(x, y), corner), Color.WHITE)
