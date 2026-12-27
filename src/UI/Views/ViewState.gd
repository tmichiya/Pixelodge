class_name ViewState
extends RefCounted
## What a view shows: an image asset, one of its frames and layers, a palette, and the camera.
##
## Nothing in here belongs to the document, so it is neither saved with it nor part of
## the undo history.

var project: Project
var frame: Frame
var layer: BaseLayer
var palette: Palette
var zoom := Vector2.ONE
var offset := Vector2.ZERO
var angle := 0.0
var flip := Vector2.ONE


## Returns the state of the view that can currently be edited.
static func from_current() -> ViewState:
	var state := ViewState.new()
	state.project = Global.current_project
	state.frame = state.project.frames[state.project.current_frame]
	state.layer = state.project.layers[state.project.current_layer]
	state.palette = Palettes.current_palette
	state.zoom = Global.camera.zoom
	state.offset = Global.camera.offset
	state.angle = Global.camera.camera_angle
	state.flip = Global.camera.flip
	return state


func duplicate() -> ViewState:
	var state := ViewState.new()
	for property: StringName in [
		&"project", &"frame", &"layer", &"palette", &"zoom", &"offset", &"angle", &"flip"
	]:
		state.set(property, get(property))
	return state


## Makes sure that everything this state refers to still exists,
## since it could have been closed or deleted in another view.
func validate() -> void:
	# Closed files do not have any assets.
	if not is_instance_valid(project) or not project in project.file.assets:
		project = Global.current_project
		offset = project.size / 2
	if not frame in project.frames:
		frame = project.frames[project.current_frame]
	if not layer in project.layers:
		layer = project.layers[project.current_layer]
	if not is_instance_valid(palette) or not palette in _get_available_palettes():
		palette = Palettes.current_palette


## Makes everything that this state refers to the current one.
func apply() -> void:
	validate()
	# Switching the project changes the camera, so remember these values.
	var target := duplicate()
	var active_asset := project.file.get_active_asset()
	if active_asset != Global.current_project:
		Global.tabs.current_tab = Global.projects.find(active_asset)
	project.file.set_active_asset(project)
	var frame_index := project.frames.find(target.frame)
	var layer_index := project.layers.find(target.layer)
	if frame_index != project.current_frame or layer_index != project.current_layer:
		project.selected_cels.clear()
		project.change_cel(frame_index, layer_index)
	if target.palette != Palettes.current_palette and is_instance_valid(target.palette):
		Palettes.select_palette(target.palette.name)
	Global.camera.flip = target.flip
	Global.camera.camera_angle = target.angle
	Global.camera.zoom = target.zoom
	Global.camera.offset = target.offset


## Returns the transform from canvas pixels to a view with the size of [param view_size].
## See [method CanvasCamera.screen_to_canvas_direction].
func get_view_transform(view_size: Vector2) -> Transform2D:
	var stretch := project.file.get_pixel_stretch()
	var xform := Transform2D(
		Vector2.RIGHT.rotated(angle) * flip / stretch / zoom.x,
		Vector2.DOWN.rotated(angle) * flip / stretch / zoom.y,
		offset
	)
	xform.origin -= xform.basis_xform(view_size * 0.5)
	return xform.affine_inverse()


func _get_available_palettes() -> Array:
	return Palettes.palettes.values() + project.palettes.values()
