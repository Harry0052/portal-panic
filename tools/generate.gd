extends SceneTree
## Design helper: proposes random chambers and keeps the ones that make good
## puzzles - with no portals the ball misses; only 1 to `max_wins` portal pairs
## (out of every ordered pair, and every blocker arrangement) reach the goal;
## the winning flight goes through a portal and is short. Prints the keepers
## as JSON lines for data/chambers.json (named and ordered by hand).
##   godot --headless --path . --script res://tools/generate.gd -- seed=1 count=40 blockers=0

var rng := RandomNumberGenerator.new()
var W := 360.0
var H := 560.0


func _initialize() -> void:
	GameData.load_all()
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := str(a).split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	rng.seed = int(args.get("seed", "1"))
	var want := int(args.get("count", "10"))
	var with_blockers := int(args.get("blockers", "0")) > 0
	var max_wins := int(args.get("max_wins", "4"))
	var tun: Dictionary = GameData.db()["tuning"]
	var found := 0
	var tries := 0
	while found < want and tries < 4000:
		tries += 1
		var lv := _propose(with_blockers)
		var ch := Chamber.new(lv)
		var bad := false
		for i in ch.slots.size():
			if not ch.slot_on_wall(i):
				bad = true
		if bad:
			continue
		var arrangements: Array = [[]]
		for b in ch.blockers:
			var nxt: Array = []
			for a2 in arrangements:
				for k in (b["spots"] as Array).size():
					nxt.append(a2 + [k])
			arrangements = nxt
		var none_ok := true
		for spots in arrangements:
			if BallSolver.new(ch, tun, [], spots).run() == "goal":
				none_ok = false
		if not none_ok:
			continue
		var wins: Array = []
		for spots in arrangements:
			for i in ch.slots.size():
				for j in ch.slots.size():
					if i == j:
						continue
					var s := BallSolver.new(ch, tun, [i, j], spots)
					if s.run() == "goal" and s.teleports >= 1 and s.t <= 6.0:
						wins.append({"pair": [i, j], "spots": spots, "bounces": s.bounces, "t": snappedf(s.t, 0.01)})
		if wins.is_empty() or wins.size() > max_wins:
			continue
		found += 1
		var best: Dictionary = wins[0]
		for wv in wins:
			if int(wv["bounces"]) < int(best["bounces"]):
				best = wv
		lv["solution"] = {"pair": best["pair"], "spots": best["spots"]}
		lv["par_bounces"] = int(best["bounces"])
		print("KEEP wins=%d bounces=%d t=%.2f %s" % [wins.size(), int(best["bounces"]), float(best["t"]), JSON.stringify(lv)])
	print("done: %d of %d tries" % [found, tries])
	quit()


func _r(a: float, b: float, step: float = 10.0) -> float:
	return snappedf(rng.randf_range(a, b), step)


func _propose(with_blockers: bool) -> Dictionary:
	var walls: Array = []
	# a few shelves and barriers
	for k in rng.randi_range(1, 3):
		if rng.randf() < 0.5:
			walls.append([_r(0, 240), _r(110, 460), _r(90, 180), 20])        # a shelf
		else:
			walls.append([_r(90, 250), _r(0, 300), 20, _r(140, 320)])       # a barrier
	for wb in walls:
		wb[2] = minf(float(wb[2]), W - float(wb[0]))
	# the launcher: top left or top right, rolling or tossed
	var left := rng.randf() < 0.5
	var launcher := {"at": [40 if left else 320, _r(50, 120)], "v": [(1 if left else -1) * _r(60, 180), _r(-120, 40)]}
	# the goal: somewhere away from the launcher
	var goal := {"at": [_r(40, 320) if rng.randf() < 0.5 else (320 if left else 40), _r(100, 520)], "r": 24}
	# slots on frame and wall faces, 6 to 8 of them
	var faces: Array = []
	for x in [70, 140, 210, 280]:
		faces.append({"at": [x, 560], "face": "up"})
		faces.append({"at": [x, 0], "face": "down"})
	for y in [120, 220, 320, 420, 500]:
		faces.append({"at": [0, y], "face": "right"})
		faces.append({"at": [360, y], "face": "left"})
	for wb in walls:
		var x := float(wb[0])
		var y := float(wb[1])
		var w := float(wb[2])
		var h := float(wb[3])
		if w >= 60:
			faces.append({"at": [x + w * 0.5, y], "face": "up"})
			faces.append({"at": [x + w * 0.5, y + h], "face": "down"})
		if h >= 60:
			faces.append({"at": [x, y + h * 0.5], "face": "left"})
			faces.append({"at": [x + w, y + h * 0.5], "face": "right"})
	var slots: Array = []
	var n := rng.randi_range(6, 8)
	var guard := 0
	while slots.size() < n and guard < 200:
		guard += 1
		var f: Dictionary = faces[rng.randi_range(0, faces.size() - 1)]
		var dup := false
		for s in slots:
			if Vector2(float(s["at"][0]), float(s["at"][1])).distance_to(Vector2(float(f["at"][0]), float(f["at"][1]))) < 70.0:
				dup = true
		if not dup:
			slots.append(f)
	var lv := {"id": "gen", "walls": walls, "launcher": launcher, "goal": goal, "slots": slots}
	if rng.randf() < 0.35:
		lv["pits"] = [[_r(120, 220), _r(240, 300)]]
	if with_blockers:
		lv["blockers"] = [{"w": 20, "h": 100, "spots": [[_r(120, 240), _r(200, 460)], [_r(120, 240), _r(200, 460)]]}]
	return lv
