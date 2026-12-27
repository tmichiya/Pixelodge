extends ShaderEffectDialog


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/UnifyHue.gdshaderinc")
	super()
	_add_slider("Hue", 0, 359, 0)


func _get_params() -> Dictionary:
	return {"hue": animate_panel.get_animated_value(commit_idx, 0) / 360.0}
