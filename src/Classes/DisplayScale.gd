class_name DisplayScale
extends RefCounted
## Determines the scale of the interface that is used until another one is set in the preferences.

## The default size on computers, relative to the usual size on the same screen.
const DESKTOP := 1.1
## The default scale on tablets, phones and in browsers.
const MOBILE := 1.4
## The pixel ratio of the tablets that [constant MOBILE] is made for. The interface has the same
## size in reality on screens with smaller pixels.
const TABLET_PIXEL_RATIO := 2.0
## The step of the slider in the preferences.
const STEP := 0.05


static func get_default() -> float:
	var screen_size := DisplayServer.screen_get_size()
	return calculate(
		OS.get_name(),
		DisplayServer.screen_get_max_scale(),
		DisplayServer.screen_get_dpi(),
		mini(screen_size.x, screen_size.y)
	)


## Returns the default scale for a screen. [param pixel_ratio] is only known on some systems,
## and [param smallest_dimension] is the width or the height of the screen in pixels.
static func calculate(
	os_name: String, pixel_ratio: float, dpi: int, smallest_dimension: int
) -> float:
	var scale := DESKTOP
	if os_name in ["Web", "iOS", "Android"]:
		scale = MOBILE * maxf(pixel_ratio / TABLET_PIXEL_RATIO, 1.0)
	elif os_name == "macOS":
		scale *= pixel_ratio
	elif dpi >= 192 and smallest_dimension >= 1400:
		scale *= 2.0
	elif smallest_dimension >= 1700:
		scale *= 1.5  # Likely a screen with small pixels, but the DPI is not always correct.
	return snappedf(scale, STEP)
