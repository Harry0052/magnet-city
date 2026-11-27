class_name Pal
extends RefCounted
## Magnet City palette. The four blueprint tokens are BLUE, YELLOW, CORAL and
## PALE; everything else is derived to sit with them. Tiers also carry their
## number, never colour alone.

const BLUE := Color("375D78")
const YELLOW := Color("FBC05E")
const CORAL := Color("E9715B")
const PALE := Color("C8DEE7")

const INK := Color("1E3446")          # text on light backgrounds
const INK_SOFT := Color("41596C")
const WHITE := Color("FFFFFF")
const PAPER := Color("EAF3F7")
const BLUE_DEEP := Color("27465C")
const BLUE_SOFT := Color("5C809B")
const YELLOW_DEEP := Color("9A6A12")
const CORAL_DEEP := Color("B4483A")
const ROAD := Color("5E6E7B")
const ROAD_LINE := Color("F4F1E8")
const KERB := Color("D7DDE1")
const SIDEWALK := Color("E8E4DA")
const SHADOW := Color(0.06, 0.12, 0.18, 0.28)
const STEEL := Color("AEBCC7")
const TIN := Color("E3E7EA")
const BRASS := Color("E4B860")
const MINT := Color("4FB79A")

const TIER := {1: Color("8FB8CF"), 2: Color("4FB79A"), 3: Color("FBC05E"), 4: Color("E9715B")}


static func ui() -> Dictionary:
	return {
		"bg": PALE,
		"surface": WHITE,
		"surface_alt": PAPER,
		"primary": YELLOW,
		"on_primary": INK,
		"accent": BLUE,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL_DEEP,
		"success": MINT,
		"outline": Color(0.12, 0.2, 0.27, 0.16),
	}
