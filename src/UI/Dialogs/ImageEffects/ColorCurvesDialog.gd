extends ShaderEffectDialog

enum Channel { RGB, RED, GREEN, BLUE, ALPHA, HUE, SATURATION, VALUE }

var curves: Array[Curve]
@onready var channel_option_button: OptionButton = %ChannelOptionButton
@onready var curve_edit: CurveEdit = $HSplitContainer/VBoxContainer/CurveEdit


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/ColorCurves.gdshaderinc")
	super()
	for i in channel_option_button.item_count:
		var curve := Curve.new()
		CurveEdit.set_curve_preset(curve, 0)
		curve.changed.connect(update_preview)
		curves.append(curve)
	curve_edit.curve = curves[Channel.RGB]


func _get_params() -> Dictionary:
	return {
		"curve_rgb": CurveEdit.to_texture(curves[Channel.RGB]),
		"curve_red": CurveEdit.to_texture(curves[Channel.RED]),
		"curve_green": CurveEdit.to_texture(curves[Channel.GREEN]),
		"curve_blue": CurveEdit.to_texture(curves[Channel.BLUE]),
		"curve_alpha": CurveEdit.to_texture(curves[Channel.ALPHA]),
		"curve_hue": CurveEdit.to_texture(curves[Channel.HUE]),
		"curve_sat": CurveEdit.to_texture(curves[Channel.SATURATION]),
		"curve_value": CurveEdit.to_texture(curves[Channel.VALUE])
	}


func _on_channel_option_button_item_selected(index: int) -> void:
	curve_edit.curve = curves[index]
