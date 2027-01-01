extends ShaderEffectDialog

var red := true
var green := true
var blue := true
var alpha := false


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/Desaturate.gdshaderinc")
	super()


func _get_params() -> Dictionary:
	return {"red": red, "blue": blue, "green": green, "alpha": alpha}


func _on_RButton_toggled(button_pressed: bool) -> void:
	red = button_pressed
	update_preview()


func _on_GButton_toggled(button_pressed: bool) -> void:
	green = button_pressed
	update_preview()


func _on_BButton_toggled(button_pressed: bool) -> void:
	blue = button_pressed
	update_preview()


func _on_AButton_toggled(button_pressed: bool) -> void:
	alpha = button_pressed
	update_preview()
