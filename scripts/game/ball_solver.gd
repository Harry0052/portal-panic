class_name BallSolver
extends RefCounted
## The ball (BallKinematicSolver + VelocityTransform + ExitCooldown +
## GoalTrigger). Pure and fixed-step, so a launch always flies the same way.
##
## Each step the ball falls under gravity and moves in small sub-steps (never
## more than a third of its radius at a time), so it can't skip through a
## wall: after each sub-step it is pushed out of any wall it touches and its
## velocity reflected off the wall's surface, keeping `bounce` of it (T04).
## Touching a portal while moving into its wall instead carries the ball to
## the other portal: the velocity is rotated from portal A's "into the wall"
## direction onto portal B's "out of the wall" normal, so its speed is kept
## exactly (T02). For `cooldown` seconds after coming out, portals are
## ignored, so the ball can't bounce straight back in and loop (T03).
## The flight ends in the goal (win), down a pit or out of the chamber, or when
## the ball stops or time runs out (a miss).

const DT := 1.0 / 120.0

var ch: Chamber
var tun: Dictionary
var walls: Array[Rect2]
var portals: Array = []          # [A, B]: {"at", "n", "t"} or empty
var pos: Vector2
var vel: Vector2
var r: float
var t: float = 0.0
var cool: float = 0.0
var bounces: int = 0
var teleports: int = 0
var still: float = 0.0
var done: bool = false
var result: String = ""          # "goal" | "pit" | "out" | "stopped" | "time"
var path: PackedVector2Array = PackedVector2Array()
var events: Array[Dictionary] = []


## `pair` = [slot index A, slot index B] (or [] for no portals); `spots` = blocker positions.
func _init(p_ch: Chamber, p_tun: Dictionary, pair: Array, spots: Array = []) -> void:
	ch = p_ch
	tun = p_tun
	walls = ch.walls(spots)
	if pair.size() == 2 and ch.valid_slot(int(pair[0])) and ch.valid_slot(int(pair[1])) and int(pair[0]) != int(pair[1]):
		portals = [ch.slots[int(pair[0])], ch.slots[int(pair[1])]]
	r = float(tun["ball_r"])
	pos = ch.launch_at
	vel = ch.launch_v
	path.append(pos)


func speed() -> float:
	return vel.length()


func step() -> void:
	if done:
		return
	t += DT
	cool = maxf(0.0, cool - DT)
	vel.y += float(tun["gravity"]) * DT
	var move := vel * DT
	var n := maxi(1, int(ceil(move.length() / (r / 3.0))))
	for i in n:
		pos += move / float(n)
		if _portal_check():
			break  # out of the far portal: carry on from there next step
		_collide()
	if int(t / DT) % 4 == 0:
		path.append(pos)
	# the goal, pits, leaving the chamber, stopping, time
	if pos.distance_to(ch.goal_at) <= ch.goal_r:
		_end("goal")
	elif pos.y > ch.h + r * 2.0:
		_end("pit")
	elif pos.x < -60.0 or pos.x > ch.w + 60.0 or pos.y < -80.0:
		_end("out")
	else:
		still = still + DT if vel.length() < float(tun["stop_speed"]) else 0.0
		if still >= 0.6:
			_end("stopped")
		elif t >= float(tun["max_time"]):
			_end("time")


func _end(why: String) -> void:
	done = true
	result = why
	path.append(pos)
	events.append({"type": "end", "result": why})


## Runs the whole flight; returns the result.
func run() -> String:
	while not done:
		step()
	return result


## Into a portal? Then out of the other one, speed kept (T02), with a cooldown (T03).
func _portal_check() -> bool:
	if portals.size() != 2 or cool > 0.0:
		return false
	for k in 2:
		var a: Dictionary = portals[k]
		var b: Dictionary = portals[1 - k]
		var an: Vector2 = a["n"]
		var rel: Vector2 = pos - (a["at"] as Vector2)
		var along := rel.dot(a["t"])
		var out := rel.dot(an)            # how far in front of the wall face
		if absf(along) <= Chamber.PORTAL_HALF and out <= r and out > -r and vel.dot(an) < 0.0:
			# rotate the frame: -an (into A) onto bn (out of B)
			var bn: Vector2 = b["n"]
			var ang := (-an).angle_to(bn)
			var speed_in := vel.length()
			vel = vel.rotated(ang)
			var off := (rel - an * out).rotated(ang)
			pos = (b["at"] as Vector2) + off + bn * (r + 1.0)
			# next to a corner, keeping the sideways offset could put the ball inside the
			# neighbouring wall: then it comes out of the portal's middle instead (T04)
			if _inside_wall():
				pos = (b["at"] as Vector2) + bn * (r + 1.0)
			_collide()
			cool = float(tun["cooldown"])
			teleports += 1
			events.append({"type": "portal", "from": k, "speed_in": speed_in, "speed": vel.length()})
			path.append(pos)
			return true
	return false


## Pushes the ball out of any wall it overlaps and bounces it off the surface (T04).
func _collide() -> void:
	for rect in walls:
		var q := Vector2(clampf(pos.x, rect.position.x, rect.end.x), clampf(pos.y, rect.position.y, rect.end.y))
		var d := pos - q
		var dist := d.length()
		if dist >= r:
			continue
		var nrm: Vector2
		if dist > 0.0001:
			nrm = d / dist
		else:
			# the centre is inside the box: out through the nearest side
			var left := pos.x - rect.position.x
			var right := rect.end.x - pos.x
			var top := pos.y - rect.position.y
			var bottom := rect.end.y - pos.y
			var m := minf(minf(left, right), minf(top, bottom))
			nrm = Vector2(-1, 0) if m == left else (Vector2(1, 0) if m == right else (Vector2(0, -1) if m == top else Vector2(0, 1)))
			dist = -m
		pos += nrm * (r - dist + 0.01)
		var vn := vel.dot(nrm)
		if vn < 0.0:
			vel -= nrm * vn * (1.0 + float(tun["bounce"]))
			vel *= float(tun["slide"])
			if absf(vn) > 40.0:
				bounces += 1
				events.append({"type": "bounce", "at": pos})


func _inside_wall() -> bool:
	for rect in walls:
		var q := Vector2(clampf(pos.x, rect.position.x, rect.end.x), clampf(pos.y, rect.position.y, rect.end.y))
		if pos.distance_to(q) < r - 0.5:
			return true
	return false


## The distance from the ball to the nearest wall surface (negative = inside one): for tests.
func clearance() -> float:
	var best := INF
	for rect in walls:
		var q := Vector2(clampf(pos.x, rect.position.x, rect.end.x), clampf(pos.y, rect.position.y, rect.end.y))
		if rect.has_point(pos):
			best = minf(best, -1.0)
		else:
			best = minf(best, pos.distance_to(q) - r)
	return best
