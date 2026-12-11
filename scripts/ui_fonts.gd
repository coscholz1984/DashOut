class_name UIFonts
extends RefCounted

## Shared font configuration for UI text and emoji.
const EMOJI_FONT: FontFile = preload(
	"res://fonts/NotoColorEmoji.ttf"
)


## Creates a font variation with an optional base font
## and the bundled emoji font as fallback.
static func with_emoji_fallback(
	base_font: Font = null
) -> FontVariation:
	var font := FontVariation.new()

	if base_font != null:
		font.base_font = base_font

	font.fallbacks = [EMOJI_FONT]

	return font
