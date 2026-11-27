class_name LabArt
extends RefCounted
## The neon lab, drawn in code into a chamber's own units (360 x 560); callers
## set a transform. Walls in the theme's panel colours, glowing strips where
## portals can go, portal A cyan with a ring and portal B amber with a
## diamond (shape as well as colour), the goal, the launcher, pits,
## movable blockers (striped, with a grip), the ball and its trail.


static func chamber(ci: CanvasItem, ch: Chamber, theme: Dictionary, spots: Array, t: float) -> void:
	var back := Color(str(theme.get("back", "EDF2F6")))
	var wall := Color(str(theme.get("wall", "DCE4EC")))
	var line := Color(str(theme.get("line", "B5C2CF")))
	ci.draw_rect(Rect2(0, 0, ch.w, ch.h), back)
	# a faint grid
	var g := 40.0
	var x := g
	while x < ch.w:
		ci.draw_line(Vector2(x, 0), Vector2(x, ch.h), Draw.alpha(line, 0.35), 1.0)
		x += g
	var y := g
	while y < ch.h:
		ci.draw_line(Vector2(0, y), Vector2(ch.w, y), Draw.alpha(line, 0.35), 1.0)
		y += g
	# pits: dark gaps in the floor
	for p in ch.pits:
		ci.draw_rect(Rect2(float(p[0]), ch.h - 6, float(p[1]) - float(p[0]), 30), Pal.BLUE_DEEP)
		for k in range(int(float(p[0])) + 6, int(float(p[1])), 14):
			ci.draw_line(Vector2(k, ch.h + 2), Vector2(k + 6, ch.h + 12), Pal.CORAL, 2.0)
	for r in ch.boxes:
		ci.draw_rect(r, wall)
		ci.draw_rect(r, wall.darkened(0.25), false, 2.0)
	for i in ch.blockers.size():
		var b: Dictionary = ch.blockers[i]
		var k := int(spots[i]) if i < spots.size() else 0
		var spots_v: Array = b["spots"]
		for j in spots_v.size():
			if j != k:
				var ghost := Rect2((spots_v[j] as Vector2) - (b["size"] as Vector2) * 0.5, b["size"])
				Draw.dashed_line(ci, ghost.position, Vector2(ghost.end.x, ghost.position.y), Draw.alpha(Pal.AMBER_DEEP, 0.7), 2.0, 6.0, 5.0)
				Draw.dashed_line(ci, Vector2(ghost.position.x, ghost.end.y), ghost.end, Draw.alpha(Pal.AMBER_DEEP, 0.7), 2.0, 6.0, 5.0)
				Draw.dashed_line(ci, ghost.position, Vector2(ghost.position.x, ghost.end.y), Draw.alpha(Pal.AMBER_DEEP, 0.7), 2.0, 6.0, 5.0)
				Draw.dashed_line(ci, Vector2(ghost.end.x, ghost.position.y), ghost.end, Draw.alpha(Pal.AMBER_DEEP, 0.7), 2.0, 6.0, 5.0)
		var r2 := Rect2((spots_v[k] as Vector2) - (b["size"] as Vector2) * 0.5, b["size"])
		ci.draw_rect(r2, Color("5A6B8C"))
		var s := 0.0
		while s < r2.size.y:
			ci.draw_line(r2.position + Vector2(0, s), r2.position + Vector2(r2.size.x, minf(s + r2.size.x, r2.size.y)), Pal.AMBER, 3.0)
			s += 16.0
		ci.draw_rect(r2, Pal.AMBER_DEEP, false, 2.0)


static func slot(ci: CanvasItem, s: Dictionary, t: float, calm: bool) -> void:
	var c: Vector2 = s["at"]
	var tv: Vector2 = s["t"]
	var n: Vector2 = s["n"]
	var a := 0.5 + (0.0 if calm else 0.25 * sin(t * 3.0))
	var p0 := c - tv * Chamber.PORTAL_HALF + n * 3.0
	var p1 := c + tv * Chamber.PORTAL_HALF + n * 3.0
	ci.draw_line(p0, p1, Draw.alpha(Pal.CYAN, 0.25), 10.0, true)
	Draw.dashed_line(ci, p0, p1, Draw.alpha(Pal.CYAN_DEEP, a + 0.2), 4.0, 8.0, 6.0)


## A placed portal: A (index 0) cyan with rings, B (1) amber with a diamond.
static func portal(ci: CanvasItem, s: Dictionary, which: int, t: float, calm: bool) -> void:
	var c: Vector2 = s["at"]
	var tv: Vector2 = s["t"]
	var n: Vector2 = s["n"]
	var col := Pal.CYAN if which == 0 else Pal.AMBER
	var mid := c + n * 6.0
	var pts := PackedVector2Array()
	for i in 21:
		var u := -1.0 + 2.0 * i / 20.0
		pts.append(mid + tv * u * Chamber.PORTAL_HALF + n * (1.0 - u * u) * 10.0)
	ci.draw_polyline(pts, Draw.alpha(col, 0.35), 14.0, true)
	ci.draw_polyline(pts, col, 5.0, true)
	var mark := mid + n * 16.0
	var spin := 0.0 if calm else t * 1.5
	if which == 0:
		Draw.ring(ci, mark, 7.0, col, 3.0)
		Draw.ring(ci, mark, 3.0, col, 2.0)
	else:
		var d := PackedVector2Array([mark + Vector2(0, -8).rotated(spin * 0.0), mark + Vector2(8, 0), mark + Vector2(0, 8), mark + Vector2(-8, 0)])
		ci.draw_colored_polygon(d, col)


static func goal(ci: CanvasItem, at: Vector2, r: float, t: float, calm: bool) -> void:
	var k := 1.0 + (0.0 if calm else 0.06 * sin(t * 4.0))
	Draw.glow(ci, at, r * 1.6, Draw.alpha(Pal.GOAL, 0.35), 20)
	Draw.ring(ci, at, r * k, Pal.GOAL, 4.0)
	Draw.ring(ci, at, r * 0.55, Pal.GOAL, 3.0)
	ci.draw_circle(at, r * 0.2, Pal.GOAL)


static func launcher(ci: CanvasItem, at: Vector2, v: Vector2) -> void:
	var d := v.normalized() if v.length() > 0.0 else Vector2.RIGHT
	ci.draw_circle(at, 16.0, Color("5A6B8C"))
	ci.draw_line(at, at + d * 26.0, Color("5A6B8C"), 12.0, true)
	ci.draw_circle(at, 8.0, Pal.WHITE)
	# a little arrow showing where it fires
	var tip := at + d * 44.0
	ci.draw_line(at + d * 30.0, tip, Draw.alpha(Pal.CORAL, 0.8), 3.0, true)
	ci.draw_colored_polygon(PackedVector2Array([tip + d * 6.0, tip + d.orthogonal() * 5.0, tip - d.orthogonal() * 5.0]), Draw.alpha(Pal.CORAL, 0.8))


static func ball(ci: CanvasItem, at: Vector2, r: float) -> void:
	Draw.glow(ci, at, r * 2.6, Draw.alpha(Pal.CYAN, 0.45), 16)
	ci.draw_circle(at, r, Color("FFFFFF"))
	ci.draw_circle(at, r * 0.65, Color("C9F4FB"))


## A flight's trail (bright while flying, faint as a ghost of the last launch).
static func trail(ci: CanvasItem, pts: PackedVector2Array, ghost: bool) -> void:
	if pts.size() < 2:
		return
	if ghost:
		for i in pts.size() - 1:
			if pts[i].distance_to(pts[i + 1]) < 80.0:
				Draw.dashed_line(ci, pts[i], pts[i + 1], Draw.alpha(Pal.CORAL, 0.55), 2.5, 6.0, 5.0)
	else:
		var seg := PackedVector2Array()
		for i in pts.size():
			if i > 0 and pts[i].distance_to(pts[i - 1]) > 80.0:
				if seg.size() >= 2:
					ci.draw_polyline(seg, Draw.alpha(Pal.CYAN, 0.6), 3.0, true)
				seg = PackedVector2Array()
			seg.append(pts[i])
		if seg.size() >= 2:
			ci.draw_polyline(seg, Draw.alpha(Pal.CYAN, 0.6), 3.0, true)
