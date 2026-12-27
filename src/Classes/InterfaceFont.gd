class_name InterfaceFont
## Finds the font that the interface uses.

## The name that is saved if the font should be chosen automatically.
const AUTOMATIC := ""
## A font of Windows with narrow kana. It can't be bundled, so it is only used if it is installed.
const PREFERRED_SYSTEM_FONT := "Yu Gothic UI"
const BUNDLED_FONT := preload("res://assets/fonts/PixelodgeUIJP-Regular.woff2")
const ROBOTO := preload("res://assets/fonts/Roboto-Regular.ttf")
const BOLD_WEIGHT := 700
## How much fonts without a bold version are thickened.
const EMBOLDEN_STRENGTH := 0.6


## If there is no font with that name on this device, it is chosen automatically.
static func get_font(font_name: String) -> Font:
	var is_available := font_name in Global.get_available_font_names()
	if font_name == AUTOMATIC or not is_available:
		if not PREFERRED_SYSTEM_FONT in OS.get_system_fonts():
			return BUNDLED_FONT
		font_name = PREFERRED_SYSTEM_FONT
	if font_name == PREFERRED_SYSTEM_FONT:
		var system_font := SystemFont.new()
		system_font.font_names = [PREFERRED_SYSTEM_FONT]
		# The hints of the font make the thin lines of the kanji sharper.
		system_font.hinting = TextServer.HINTING_NORMAL
		# Contains the characters that are missing from the font.
		system_font.fallbacks = ROBOTO.fallbacks
		return system_font
	for font in Global.loaded_fonts:
		if font.get_font_name() == font_name:
			return font
	return Global.find_font_from_name(font_name)


## Returns the font of the interface with digits that all have the same width,
## so that numbers do not move while they change.
static func get_number_font() -> Font:
	var font := FontVariation.new()
	font.base_font = Global.theme_font
	if "subpixel_positioning" in Global.theme_font:
		# Without whole pixels, the right end of the numbers would move by a pixel.
		font.base_font = Global.theme_font.duplicate()
		font.base_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	return font


## Returns the font of selected tabs and titles.
static func get_bold_font() -> Font:
	var system_font := Global.theme_font as SystemFont
	if system_font and PREFERRED_SYSTEM_FONT in system_font.font_names:
		var bold_font := system_font.duplicate() as SystemFont
		bold_font.font_weight = BOLD_WEIGHT
		return bold_font
	var font := FontVariation.new()
	font.base_font = Global.theme_font
	font.variation_embolden = EMBOLDEN_STRENGTH
	return font


## The font used to be saved as its index in a list that depends on the fonts that are installed.
## Replaces the index by the name, or by [constant AUTOMATIC] if it was the default one.
static func convert_old_setting(config: ConfigFile) -> void:
	if not config.has_section_key("preferences", "theme_font_index"):
		return
	var index: int = config.get_value("preferences", "theme_font_index")
	config.erase_section_key("preferences", "theme_font_index")
	if index == 1 or config.has_section_key("preferences", "theme_font_name"):
		return
	var names := PackedStringArray()
	for font in Global.loaded_fonts:
		if font != BUNDLED_FONT:
			names.append(font.get_font_name())
	if index >= names.size():
		# The list did not contain the same name more than once.
		names = Global.get_available_font_names()
		names.remove_at(names.find(BUNDLED_FONT.get_font_name()))
	if index >= 0 and index < names.size():
		config.set_value("preferences", "theme_font_name", names[index])
