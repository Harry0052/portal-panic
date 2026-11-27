extends SceneTree
## Design helper: every ordered portal pair (and every blocker arrangement) in every chamber,
## printing which win.

func _initialize() -> void:
	GameData.load_all()
	var db := GameData.db()
	for lv in db["levels"]:
		var ch := Chamber.new(lv)
		var wins: Array = []
		var arrangements: Array = [[]]
		for b in ch.blockers:
			var nxt: Array = []
			for a in arrangements:
				for k in (b["spots"] as Array).size():
					nxt.append(a + [k])
			arrangements = nxt
		var none := BallSolver.new(ch, db["tuning"], [], arrangements[0]).run()
		for spots in arrangements:
			for i in ch.slots.size():
				for j in ch.slots.size():
					if i == j:
						continue
					var s := BallSolver.new(ch, db["tuning"], [i, j], spots)
					if s.run() == "goal":
						wins.append("%d>%d%s b%d" % [i, j, str(spots) if not spots.is_empty() else "", s.bounces])
		var bad: Array = []
		for i in ch.slots.size():
			if not ch.slot_on_wall(i):
				bad.append(i)
		print("%-14s slots %d  no portals: %-7s  wins %d/%d: %s%s" % [lv["id"], ch.slots.size(), none, wins.size(), ch.slots.size() * (ch.slots.size() - 1) * arrangements.size(), " ".join(wins), "" if bad.is_empty() else "  SLOTS OFF WALL: %s" % str(bad)])
	quit()
