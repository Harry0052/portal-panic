class_name Progress
extends RefCounted
## SaveV1: the chambers solved (stars, the winning pair, the flight path for
## the notebook), what's being tried in each chamber, and the theme. Nothing
## personal is stored.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and PuzzleBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"portal": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("portal")) != TYPE_DICTIONARY:
		d["portal"] = {}
	var b := PuzzleBook.new(GameData.db(), d["portal"])
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for lid in b.s["solved"]:
			if not (d["completed_level_ids"] as Array).has(str(lid)):
				(d["completed_level_ids"] as Array).append(str(lid))


static func book(d: Dictionary) -> PuzzleBook:
	return PuzzleBook.new(GameData.db(), d["portal"])
