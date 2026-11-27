class_name PuzzleBook
extends RefCounted
## The player's progress (PuzzleSave): for every solved chamber the stars,
## the winning portal pair and the flight's path (the notebook draws it); the
## portals and blockers being tried in each chamber, and how many launches so
## far; the theme. Stars: one for solving, one for solving within two
## launches, one for a winning flight with no more than one bounce over the
## chamber's par. Stars never go down. Chambers open in order; themes open as
## chambers are solved. `s` is the "portal" dictionary in the save, edited in place.

var db: Dictionary
var s: Dictionary


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	repair()


func levels() -> Array:
	return db["levels"]


func level(lid: String) -> Dictionary:
	for l in levels():
		if str(l["id"]) == lid:
			return l
	return {}


func index_of(lid: String) -> int:
	for i in levels().size():
		if str(levels()[i]["id"]) == lid:
			return i
	return -1


func next_id(lid: String) -> String:
	var i := index_of(lid)
	return str(levels()[i + 1]["id"]) if i >= 0 and i + 1 < levels().size() else ""


func chamber(lid: String) -> Chamber:
	return Chamber.new(level(lid))


func solved(lid: String) -> bool:
	return (s["solved"] as Dictionary).has(lid)


func stars(lid: String) -> int:
	return int(s["solved"][lid]["stars"]) if solved(lid) else 0


func total_stars() -> int:
	var n := 0
	for l in levels():
		n += stars(str(l["id"]))
	return n


func solved_count() -> int:
	return (s["solved"] as Dictionary).size()


func unlocked(lid: String) -> bool:
	var i := index_of(lid)
	return i == 0 or (i > 0 and solved(str(levels()[i - 1]["id"])))


## The portals and blockers being tried: {"pair": [a, b] (-1 = not placed), "spots": [...], "launches": n}.
func edit(lid: String) -> Dictionary:
	var e: Dictionary = s["edits"]
	if typeof(e.get(lid)) != TYPE_DICTIONARY:
		e[lid] = {}
	_repair_edit(lid, e[lid])
	return e[lid]


## Stars for a win after `launches` launches with `bounces` bounces.
func stars_for(lid: String, launches: int, bounces: int) -> int:
	return 1 + int(launches <= 2) + int(bounces <= int(level(lid).get("par_bounces", 0)) + 1)


## Records a win. Returns {"stars", "best", "first", "themes"}. The same win twice changes nothing new.
func record(lid: String, pair: Array, spots: Array, launches: int, bounces: int, path: PackedVector2Array) -> Dictionary:
	var n := stars_for(lid, launches, bounces)
	var first := not solved(lid)
	var themes_before := open_themes()
	var before := stars(lid)
	if first or n > before:
		var pts: Array = []
		var step := maxi(1, path.size() / 160)
		for i in range(0, path.size(), step):
			pts.append([snappedf(path[i].x, 0.1), snappedf(path[i].y, 0.1)])
		if path.size() > 0:
			pts.append([snappedf(path[path.size() - 1].x, 0.1), snappedf(path[path.size() - 1].y, 0.1)])
		s["solved"][lid] = {"stars": maxi(n, before), "pair": pair.duplicate(), "spots": spots.duplicate(), "path": pts}
	var e := edit(lid)
	e["launches"] = 0
	var themes: Array = []
	for t in open_themes():
		if not themes_before.has(t):
			themes.append(t)
	return {"stars": n, "best": stars(lid), "first": first, "themes": themes}


func path(lid: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	if solved(lid):
		for p in s["solved"][lid]["path"]:
			out.append(Vector2(float(p[0]), float(p[1])))
	return out


# ---- themes ------------------------------------------------------------------------------------

func themes() -> Array:
	return db["themes"]


func open_themes() -> Array:
	return themes().filter(func(t: Dictionary) -> bool: return solved_count() >= int(t["opens_at"])).map(func(t: Dictionary) -> String: return str(t["id"]))


func theme() -> Dictionary:
	for t in themes():
		if str(t["id"]) == str(s["theme"]):
			return t
	return themes()[0]


func set_theme(tid: String) -> bool:
	if not open_themes().has(tid):
		return false
	s["theme"] = tid
	return true


# ---- repair ------------------------------------------------------------------------------------

func repair() -> void:
	for key in ["solved", "edits"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for lid in (s["solved"] as Dictionary).keys():
		var e: Variant = s["solved"][lid]
		var lv := level(str(lid))
		if lv.is_empty() or typeof(e) != TYPE_DICTIONARY:
			s["solved"].erase(lid)
			continue
		var st := _num(e.get("stars"))
		var pair: Array = e.get("pair", []) if typeof(e.get("pair")) == TYPE_ARRAY else []
		var spots: Array = e.get("spots", []) if typeof(e.get("spots")) == TYPE_ARRAY else []
		var pts: Array = []
		if typeof(e.get("path")) == TYPE_ARRAY:
			for p in e["path"]:
				if typeof(p) == TYPE_ARRAY and (p as Array).size() == 2 and typeof(p[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(p[1]) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(p[0])) and is_finite(float(p[1])):
					pts.append([float(p[0]), float(p[1])])
		(e as Dictionary).clear()
		e["stars"] = clampi(st, 1, 3)
		e["pair"] = pair.filter(func(x: Variant) -> bool: return typeof(x) in [TYPE_INT, TYPE_FLOAT]).map(func(x: Variant) -> int: return int(x))
		e["spots"] = spots.filter(func(x: Variant) -> bool: return typeof(x) in [TYPE_INT, TYPE_FLOAT]).map(func(x: Variant) -> int: return int(x))
		e["path"] = pts.slice(0, 400)
	for lid in (s["edits"] as Dictionary).keys():
		if level(str(lid)).is_empty() or typeof(s["edits"][lid]) != TYPE_DICTIONARY:
			s["edits"].erase(lid)
		else:
			_repair_edit(str(lid), s["edits"][lid])
	if typeof(s.get("theme")) != TYPE_STRING or not open_themes().has(str(s["theme"])):
		s["theme"] = str(themes()[0]["id"])


func _repair_edit(lid: String, e: Dictionary) -> void:
	var ch := chamber(lid)
	var pair: Array = [-1, -1]
	if typeof(e.get("pair")) == TYPE_ARRAY and (e["pair"] as Array).size() == 2:
		for k in 2:
			var v: Variant = e["pair"][k]
			pair[k] = int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and ch.valid_slot(int(v)) else -1
	if pair[0] >= 0 and pair[0] == pair[1]:
		pair[1] = -1
	var spots: Array = []
	for i in ch.blockers.size():
		var v: Variant = (e.get("spots", []) as Array)[i] if typeof(e.get("spots")) == TYPE_ARRAY and i < (e["spots"] as Array).size() else 0
		var k := int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
		spots.append(clampi(k, 0, (ch.blockers[i]["spots"] as Array).size() - 1))
	var launches := _num(e.get("launches"))
	e.clear()
	e["pair"] = pair
	e["spots"] = spots
	e["launches"] = launches


static func _num(v: Variant) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) and float(v) >= 0.0:
		return int(v)
	return 0
