class_name Chamber
extends RefCounted
## One chamber (PortalSurface): its walls, the wall slots where portals may go,
## the launcher, the goal, pits (gaps the ball can fall out of) and movable
## blockers. Walls are axis-aligned boxes; every box edge facing open space is
## a wall surface the ball bounces off. A portal can only be placed on a slot
## (T01): a highlighted stretch of a wall face with its outward normal.
##
## Level data (world units; the chamber is `w` x `h`, y down):
##   "walls":    [[x, y, w, h], ...]                 solid boxes (the outer frame is added)
##   "slots":    [{"at": [x, y], "face": "up|down|left|right"}, ...]   portal places, on a wall face
##   "launcher": {"at": [x, y], "v": [vx, vy]}
##   "goal":     {"at": [x, y], "r": 26}
##   "pits":     [[x0, x1], ...]                     gaps in the floor (the ball falls out: a miss)
##   "blockers": [{"w": 20, "h": 90, "spots": [[x, y], ...]}]   boxes you tap to move between spots

const FACES := {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}
const PORTAL_HALF := 28.0

var id: String
var w: float = 360.0
var h: float = 560.0
var boxes: Array[Rect2] = []          # fixed walls (including the frame)
var slots: Array = []                  # {"at": Vector2, "n": Vector2, "t": Vector2}
var launch_at: Vector2
var launch_v: Vector2
var goal_at: Vector2
var goal_r: float = 26.0
var pits: Array = []                   # [x0, x1]
var blockers: Array = []               # {"size": Vector2, "spots": Array[Vector2]}


func _init(level: Dictionary) -> void:
	id = str(level.get("id", ""))
	w = float(level.get("w", 360.0))
	h = float(level.get("h", 560.0))
	var t := 16.0
	# the frame: floor broken by pits, two side walls and a ceiling
	boxes.append(Rect2(-t, -t, w + 2 * t, t))           # ceiling
	boxes.append(Rect2(-t, 0, t, h))                    # left
	boxes.append(Rect2(w, 0, t, h))                     # right
	pits = level.get("pits", [])
	var x := 0.0
	var gaps: Array = pits.duplicate()
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for g in gaps:
		if float(g[0]) > x:
			boxes.append(Rect2(x, h, float(g[0]) - x, t))
		x = float(g[1])
	if x < w:
		boxes.append(Rect2(x, h, w - x, t))
	for b in level.get("walls", []):
		boxes.append(Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])))
	for s in level.get("slots", []):
		var n: Vector2 = FACES[str(s["face"])]
		slots.append({"at": Vector2(float(s["at"][0]), float(s["at"][1])), "n": n, "t": Vector2(-n.y, n.x)})
	var l: Dictionary = level["launcher"]
	launch_at = Vector2(float(l["at"][0]), float(l["at"][1]))
	launch_v = Vector2(float(l["v"][0]), float(l["v"][1]))
	var g2: Dictionary = level["goal"]
	goal_at = Vector2(float(g2["at"][0]), float(g2["at"][1]))
	goal_r = float(g2.get("r", 26.0))
	for b in level.get("blockers", []):
		var spots: Array[Vector2] = []
		for p in b["spots"]:
			spots.append(Vector2(float(p[0]), float(p[1])))
		blockers.append({"size": Vector2(float(b["w"]), float(b["h"])), "spots": spots})


## Is this slot index a place a portal can go? (T01: anything else is refused.)
func valid_slot(i: int) -> bool:
	return i >= 0 and i < slots.size()


## The walls for a given blocker arrangement (`spots[i]` = which spot blocker i is in).
func walls(spots: Array = []) -> Array[Rect2]:
	var out: Array[Rect2] = boxes.duplicate()
	for i in blockers.size():
		var b: Dictionary = blockers[i]
		var k := int(spots[i]) if i < spots.size() else 0
		var c: Vector2 = (b["spots"] as Array)[clampi(k, 0, (b["spots"] as Array).size() - 1)]
		var sz: Vector2 = b["size"]
		out.append(Rect2(c - sz * 0.5, sz))
	return out


## A wall face exists under a slot (used by the content report to check level data).
func slot_on_wall(i: int) -> bool:
	var s: Dictionary = slots[i]
	var p: Vector2 = s["at"] - (s["n"] as Vector2) * 2.0
	for r in boxes:
		if r.grow(0.5).has_point(p):
			return true
	return false
