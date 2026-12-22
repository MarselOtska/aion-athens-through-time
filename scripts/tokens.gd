## Design tokens shared by the game UI (mirrors docs/DESIGN_SYSTEM.md).
extends RefCounted

const BRONZE := Color("b0793a")
const BRONZE_LIGHT := Color("e2b06a")
const PARCHMENT := Color("efe6d2")
const INK := Color("1b1712")
const TERRACOTTA := Color("b4532a")
const AEGEAN := Color("2e5e7e")
const OLIVE := Color("6b7041")

const MODERN := 0
const CLASSICAL := 1
const SHARED := 0.5

const LAYER_SHARED := 1
const LAYER_MODERN := 2
const LAYER_CLASSICAL := 4
const LAYER_PLAYER := 8

const ERA_TITLES := {
	0: "ΣΗΜΕΡΑ  ·  Athens, present day",
	1: "430 BCE  ·  Classical Athens",
}

## Reconstruction confidence vocabulary (see docs/HISTORICAL_RESEARCH.md).
const CONFIDENCE_COLORS := {
	"DOCUMENTED": Color("8fb38a"),
	"RECONSTRUCTED": Color("e2b06a"),
	"HYPOTHETICAL": Color("c9906b"),
	"FICTIONAL": Color("a99cc4"),
}

static var _serif: SystemFont
static var _serif_italic: SystemFont
static var _sans: SystemFont


static func era_bit(era: int) -> int:
	return LAYER_MODERN if era == MODERN else LAYER_CLASSICAL


static func serif() -> SystemFont:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Iowan Old Style", "Palatino", "Georgia", "Noto Serif", "serif"])
	return _serif


static func serif_italic() -> SystemFont:
	if _serif_italic == null:
		_serif_italic = SystemFont.new()
		_serif_italic.font_names = PackedStringArray(["Iowan Old Style", "Palatino", "Georgia", "Noto Serif", "serif"])
		_serif_italic.font_italic = true
	return _serif_italic


static func sans() -> SystemFont:
	if _sans == null:
		_sans = SystemFont.new()
		_sans.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Noto Sans", "sans-serif"])
		_sans.font_weight = 500
	return _sans
