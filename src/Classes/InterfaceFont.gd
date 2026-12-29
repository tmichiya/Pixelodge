class_name InterfaceFont
## Finds the font that the interface uses.

## The name that is saved if the font should be chosen automatically.
const AUTOMATIC := ""
## A font of Windows with narrow kana. It can't be bundled, so it is only used if it is installed.
const PREFERRED_SYSTEM_FONT := "Yu Gothic UI"
const BUNDLED_FONT := preload("res://assets/fonts/PixelodgeUIJP-Regular.woff2")
const ROBOTO := preload("res://assets/fonts/Roboto-Regular.ttf")
const BOLD_WEIGHT := 700
## How much the normal text is thickened. The regular fonts look thin on a dark background.
const TEXT_EMBOLDEN_STRENGTH := 0.4
## How much fonts without a bold version are thickened.
const EMBOLDEN_STRENGTH := 0.6
## The same for the bundled font, whose normal text is thickened already.
const BUNDLED_EMBOLDEN_STRENGTH := 0.8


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


## Returns the font of normal text, which is slightly thicker than [member Global.theme_font].
## Other fonts that the user has chosen are not changed.
static func get_text_font() -> Font:
	if not _is_thin(Global.theme_font):
		return Global.theme_font
	var font := FontVariation.new()
	font.base_font = Global.theme_font
	font.variation_embolden = TEXT_EMBOLDEN_STRENGTH
	return font


static func _is_thin(font: Font) -> bool:
	return font == BUNDLED_FONT or _is_preferred_system_font(font)


static func _is_preferred_system_font(font: Font) -> bool:
	return font is SystemFont and PREFERRED_SYSTEM_FONT in (font as SystemFont).font_names


## Returns the font of the interface with digits that all have the same width,
## so that numbers do not move while they change.
static func get_number_font() -> Font:
	var font := FontVariation.new()
	font.base_font = Global.theme_font
	if "subpixel_positioning" in Global.theme_font:
		# Without whole pixels, the right end of the numbers would move by a pixel.
		font.base_font = Global.theme_font.duplicate()
		font.base_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	if _is_thin(Global.theme_font):
		font.variation_embolden = TEXT_EMBOLDEN_STRENGTH
	font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	return font


## Returns the font of selected tabs and titles. It is thickened like the normal text,
## or else both of them would look the same.
static func get_bold_font() -> Font:
	var font := FontVariation.new()
	font.base_font = Global.theme_font
	font.variation_embolden = EMBOLDEN_STRENGTH
	if _is_preferred_system_font(Global.theme_font):
		var bold_font := Global.theme_font.duplicate() as SystemFont
		bold_font.font_weight = BOLD_WEIGHT
		font.base_font = bold_font
		font.variation_embolden = TEXT_EMBOLDEN_STRENGTH
	elif Global.theme_font == BUNDLED_FONT:
		font.variation_embolden = BUNDLED_EMBOLDEN_STRENGTH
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
