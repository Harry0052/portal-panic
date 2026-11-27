class_name Pal
extends RefCounted
## Portal Panic palette. The four blueprint tokens are BLUE, CYAN, AMBER and
## WHITE; everything else is derived to sit with them. Portal A is cyan with a
## ring, portal B amber with a diamond: never colour alone.

const BLUE := Color("1D2944")
const CYAN := Color("5FD7EB")
const AMBER := Color("F6AE5F")
const WHITE := Color("EDF2F6")

const INK := Color("EEF3F8")
const INK_SOFT := Color("A9B7CB")
const INK_DARK := Color("14203A")
const BLUE_DEEP := Color("141E35")
const BLUE_SOFT := Color("2A3A5E")
const BLUE_PALE := Color("3B5080")
const CYAN_DEEP := Color("2A9FB5")
const AMBER_DEEP := Color("C27A2C")
const CORAL := Color("F2857A")
const MINT := Color("7FDBB0")
const GOAL := Color("7FDBB0")


static func ui() -> Dictionary:
	return {
		"bg": BLUE,
		"surface": BLUE_SOFT,
		"surface_alt": BLUE_PALE,
		"primary": AMBER,
		"on_primary": INK_DARK,
		"accent": CYAN,
		"on_accent": INK_DARK,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL,
		"success": MINT,
		"outline": Color(1, 1, 1, 0.16),
	}
