class_name PaletteNotice
extends PanelContainer
## A small box right below the swatches, which tells what has happened to the colors by itself.
##
## It never takes the mouse. A new message replaces the old one. While the palette can't be seen,
## it appears at the bottom of the canvas instead.

const DURATION := 2.0
const FADE_DURATION := 0.4
const HEIGHT := 25.0
const SWATCH_SIZE := 12.0
const DISTANCE := 4.0
const CANVAS_DISTANCE := 12.0
const MAX_SWATCHES := 4

var label := Label.new()
var swatches := HBoxContainer.new()
var _panel: PalettePanel
var _tween: Tween


func _init(panel: PalettePanel) -> void:
	_panel = panel
	top_level = true
	visible = false
	custom_minimum_size.y = HEIGHT
	mouse_filter = MOUSE_FILTER_IGNORE
	var container := HBoxContainer.new()
	container.add_theme_constant_override(&"separation", 6)
	container.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(container)
	swatches.add_theme_constant_override(&"separation", 2)
	swatches.mouse_filter = MOUSE_FILTER_IGNORE
	container.add_child(swatches)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.theme_type_variation = &"ContentLabel"
	container.add_child(label)


func _ready() -> void:
	var registration := Palettes.registration
	registration.colors_registered.connect(_on_colors_registered)
	registration.colors_protected.connect(
		func(colors: PackedColorArray) -> void:
			show_message(tr("Colors that the image uses can't be removed"), colors)
	)
	registration.no_colors_found.connect(
		func() -> void: show_message(tr("There are no unregistered colors"))
	)
	registration.limit_reached.connect(
		func() -> void: show_message(tr("There is no space for more colors in indexed mode"))
	)


func _process(_delta: float) -> void:
	_update_position()


func show_message(text: String, colors := PackedColorArray()) -> void:
	var parent: Node = _panel if _panel.is_visible_in_tree() else Global.control
	if get_parent() != parent:
		reparent(parent, false)
	label.text = text
	for child in swatches.get_children():
		swatches.remove_child(child)
		child.queue_free()
	for i in mini(colors.size(), MAX_SWATCHES):
		var swatch := PaletteSwatch.new()
		swatch.mouse_filter = MOUSE_FILTER_IGNORE
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.set_swatch_size(Vector2.ONE * SWATCH_SIZE)
		swatch.empty = false
		swatches.add_child(swatch)
		swatch.set_swatch_color(colors[i])
	swatches.visible = not colors.is_empty()
	reset_size()
	modulate.a = 1.0
	_update_style()
	show()
	_update_position()
	if is_instance_valid(_tween):
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(DURATION)
	_tween.tween_property(self, ^"modulate:a", 0.0, FADE_DURATION)
	_tween.tween_callback(hide)


func _on_colors_registered(colors: PackedColorArray) -> void:
	if colors.size() == 1:
		show_message(tr("A new color has been registered"), colors)
	else:
		show_message(tr("%s colors have been registered") % colors.size(), colors)


## The rows of the palette can change while the box is visible.
func _update_position() -> void:
	if not visible:
		return
	size = get_combined_minimum_size()
	if get_parent() != _panel:
		var canvas_rect := Global.main_viewport.get_global_rect()
		position = Vector2(
			canvas_rect.get_center().x - size.x / 2, canvas_rect.end.y - size.y - CANVAS_DISTANCE
		)
		return
	var grid := _panel.palette_grid
	var visible_rect := (grid.get_parent() as Control).get_global_rect()
	var bottom := grid.global_position.y
	if not grid.swatches.is_empty():
		bottom = grid.swatches[-1].get_global_rect().end.y
	position = Vector2(
		visible_rect.position.x, minf(bottom + DISTANCE, visible_rect.end.y - size.y)
	)


func _update_style() -> void:
	var style := SharpFrame.new(
		DesignColors.get_color(&"border"),
		ThemeShapes.CONTROL_RADIUS,
		Vector2i(8, 0),
		DesignColors.get_color(&"band")
	)
	add_theme_stylebox_override(&"panel", style)
	label.add_theme_font_size_override(&"font_size", maxi(Themes.get_font_size() - 1, 10))
