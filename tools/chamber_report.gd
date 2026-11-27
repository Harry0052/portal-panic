extends SceneTree
## Content report (T06): every chamber, by the game's own rules -
##  - its reference portal pair reaches the goal, through a portal, at par;
##  - with no portals the ball misses (you need them);
##  - every ordered portal pair (and blocker arrangement) is flown: how many
##    distinct solutions there are (portals work both ways, so A-B and B-A are one);
##  - in all those flights the ball never sinks into a wall and every trip
##    through a portal keeps its speed (T02, T04);
##  - every slot sits on a real wall face.
##   godot --headless --path . --script res://tools/chamber_report.gd
## Writes docs/chamber_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var db := GameData.db()
	var tun: Dictionary = db["tuning"]
	var ok := true
	var flights := 0
	var worst_clip := INF
	var worst_speed := 0.0
	_say("Portal Panic content report: %d chambers in %d sets." % [(db["levels"] as Array).size(), (db["sets"] as Array).size()])
	_say("")
	for lv in db["levels"]:
		var ch := Chamber.new(lv)
		var problems: PackedStringArray = []
		for i in ch.slots.size():
			if not ch.slot_on_wall(i):
				problems.append("slot %d isn't on a wall" % i)
		var sol: Dictionary = lv["solution"]
		var ref := BallSolver.new(ch, tun, sol["pair"], sol.get("spots", []))
		if ref.run() != "goal" or ref.teleports < 1:
			problems.append("the reference pair doesn't reach the goal through a portal")
		elif ref.bounces != int(lv["par_bounces"]):
			problems.append("the reference flight bounces %d times, not par %d" % [ref.bounces, int(lv["par_bounces"])])
		var arrangements: Array = [[]]
		for b in ch.blockers:
			var nxt: Array = []
			for a in arrangements:
				for k in (b["spots"] as Array).size():
					nxt.append(a + [k])
			arrangements = nxt
		for spots in arrangements:
			if BallSolver.new(ch, tun, [], spots).run() == "goal":
				problems.append("the ball reaches the goal with no portals")
		var solutions := {}
		for spots in arrangements:
			for i in ch.slots.size():
				for j in ch.slots.size():
					if i == j:
						continue
					var s := BallSolver.new(ch, tun, [i, j], spots)
					while not s.done:
						s.step()
						worst_clip = minf(worst_clip, s.clearance())
						for ev in s.events:
							if str(ev["type"]) == "portal":
								worst_speed = maxf(worst_speed, absf(float(ev["speed"]) - float(ev["speed_in"])) / maxf(float(ev["speed_in"]), 1.0))
						s.events.clear()
					flights += 1
					if s.result == "goal":
						var key := "%d-%d%s" % [mini(i, j), maxi(i, j), str(spots)]
						solutions[key] = true
		if solutions.is_empty():
			problems.append("no portal pair solves it")
		if not problems.is_empty():
			ok = false
		_say("  %-14s %d slots%s  no portals: %-7s  reference: goal in %.1f s, %d bounce%s  solutions: %d  %s%s" % [str(lv["name"]), ch.slots.size(), (" + %d blocker" % ch.blockers.size()) if ch.blockers.size() > 0 else "",
			BallSolver.new(ch, tun, [], arrangements[0]).run(), ref.t, ref.bounces, "" if ref.bounces == 1 else "s", solutions.size(),
			"OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
	_say("")
	_say("%d flights in all: the ball's deepest overlap with a wall was %.2f units (radius %.0f), and the biggest change of speed going through a portal %.4f%%." % [flights, -minf(worst_clip, 0.0), float(tun["ball_r"]), worst_speed * 100.0])
	if worst_clip < -0.6 or worst_speed > 0.001:
		ok = false
	_say("RESULT: %s" % ("every chamber's reference portals reach the goal, no chamber can be done without portals, and in every flight the ball stays out of the walls and keeps its speed through portals" if ok else "content needs work"))
	var file := FileAccess.open("res://docs/chamber_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_out) + "\n")
	file.close()
	quit(0 if ok else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
