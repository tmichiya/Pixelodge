class_name CrossCursor
extends RefCounted
## Creates the cross that is shown instead of the mouse cursor on the canvas.

const SIZE := 11.2  ## The size of the cross with its outline, without the display scale.
const ARMS := "M0-4.3V-1.9M0 1.9V4.3M-4.3 0H-1.9M1.9 0H4.3"
## The outline is below the white lines, like in the icons of the tools next to it.
const SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}">
<g transform="translate({center} {center}) scale({scale})" fill="none" stroke-linecap="round">
<path d="{arms}" stroke="#000" stroke-width="2.6"/>
<path d="{arms}" stroke="#fff" stroke-width="1.2"/></g></svg>"""


## Returns a small white cross with a thin outline and an empty center.
## The number of its pixels is odd, so that the pixel in its center is the one of the mouse.
static func create_image(scale: float) -> Image:
	var size := ceili(SIZE * scale) | 1
	var values := {"size": size, "center": size / 2.0, "scale": scale, "arms": ARMS}
	var image := Image.new()
	image.load_svg_from_string(SVG.format(values))
	return image


## Returns the scale of the image that is given to the system as the mouse cursor.
static func get_system_scale() -> float:
	if OS.get_name() == "macOS":
		# There, a pixel of the image is a point of the screen, instead of a pixel.
		return Global.shrink / DisplayServer.screen_get_max_scale()
	return Global.shrink
