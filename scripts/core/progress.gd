class_name Progress
extends RefCounted
## SaveV1: each district's best mass, score and stars; all the scrap ever
## collected (by kind); the magnet skin. Nothing personal is stored.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and CityBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"city": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("city")) != TYPE_DICTIONARY:
		d["city"] = {}
	var b := CityBook.new(GameData.db(), d["city"])
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for did in b.s["best"]:
			if b.best_mass(str(did)) >= int(b.district(str(did))["target"]) and not (d["completed_level_ids"] as Array).has(str(did)):
				(d["completed_level_ids"] as Array).append(str(did))


static func book(d: Dictionary) -> CityBook:
	return CityBook.new(GameData.db(), d["city"])
