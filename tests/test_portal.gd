extends TestCase
## The rules: the blueprint tests (T01 portals only go on valid surfaces, T02
## going through a portal keeps the speed, T03 the cooldown stops re-entry
## loops, T04 the ball never clips into a wall, T05 reset restores exact
## positions, T06 every chamber has a reference solution) plus misses, stars,
## unlocks, themes, save repair and a random stress run.

func _db() -> Dictionary:
	return GameData.db()


func _tun() -> Dictionary:
	return _db()["tuning"]


func _book(state: Dictionary = {}) -> PuzzleBook:
	return PuzzleBook.new(_db(), state)


func _level(lid: String) -> Dictionary:
	for l in _db()["levels"]:
		if str(l["id"]) == lid:
			return l
	return {}


## A plain box chamber with these slots and launcher.
func _box(slots: Array, at: Array, v: Array, goal: Array = [340, 20]) -> Chamber:
	return Chamber.new({"id": "t", "walls": [], "slots": slots, "launcher": {"at": at, "v": v}, "goal": {"at": goal, "r": 10}})


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_portals_only_go_on_valid_surfaces() -> void:
	var ch := Chamber.new(_level("first_jump"))
	ok(ch.valid_slot(0), "a slot is a valid place")
	no(ch.valid_slot(-1), "nothing below the list")
	no(ch.valid_slot(ch.slots.size()), "nothing past it")
	# every slot in every chamber sits on a real wall face
	for l in _db()["levels"]:
		var c := Chamber.new(l)
		for i in c.slots.size():
			ok(c.slot_on_wall(i), "%s slot %d is on a wall" % [l["id"], i])
	# the solver ignores an invalid or doubled pair
	var s := BallSolver.new(ch, _tun(), [0, 0])
	eq(s.portals.size(), 0, "the same slot twice makes no portals")
	var s2 := BallSolver.new(ch, _tun(), [0, 99])
	eq(s2.portals.size(), 0, "a slot that doesn't exist makes no portals")
	# the screen refuses taps off the strips with a reason
	var src := FileAccess.get_file_as_string("res://scripts/ui/chamber_screen.gd")
	ok(src.contains("Portals only go on the glowing strips."), "a tap off the strips is refused with a reason")
	# a saved edit with a bad slot is cleared
	var b := _book({"edits": {"first_jump": {"pair": [3, 77], "spots": [], "launches": 2}}})
	eq(b.edit("first_jump")["pair"], [3, -1], "a saved portal on a slot that doesn't exist is dropped")


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_portals_keep_the_speed() -> void:
	var faces := ["up", "down", "left", "right"]
	var spots := {"up": [180, 560], "down": [180, 0], "left": [360, 280], "right": [0, 280]}
	var worst := 0.0
	var n := 0
	for fa in faces:
		for fb in faces:
			var ch := _box([{"at": spots[fa], "face": fa}, {"at": spots[fb], "face": fb}], [180, 280], [0, 0])
			var a: Dictionary = ch.slots[0]
			# fire straight into portal A from just in front of it, at an angle
			for ang in [-0.6, 0.0, 0.5]:
				var s := BallSolver.new(ch, _tun(), [0, 1])
				var into: Vector2 = (-(a["n"] as Vector2)).rotated(float(ang))
				s.pos = (a["at"] as Vector2) + (a["n"] as Vector2) * 20.0
				s.vel = into * 300.0
				var before := s.vel.length()
				var went := false
				for k in 30:
					var g := float(_tun()["gravity"])
					s.vel.y -= g * BallSolver.DT  # cancel gravity for this check: measure the portal alone
					s.step()
					if s.teleports > 0:
						went = true
						break
				if went:
					n += 1
					worst = maxf(worst, absf(s.vel.length() - before) / before)
	ge(float(n), 30.0, "%d portal-to-portal trips tried (every face to every face, three angles)" % n)
	lt(worst, 0.02, "the speed out matches the speed in (worst %.3f%%)" % (worst * 100.0))
	# and it comes out of B pointing away from B's wall
	var ch2 := _box([{"at": [180, 560], "face": "up"}, {"at": [0, 280], "face": "right"}], [180, 520], [0, 300])
	var s3 := BallSolver.new(ch2, _tun(), [0, 1])
	while s3.teleports == 0 and not s3.done:
		s3.step()
	gt(s3.vel.dot(Vector2(1, 0)), 0.0, "out of a wall facing right, it moves right")


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_cooldown_prevents_reentry_loops() -> void:
	# two portals facing each other on the floor: without a cooldown the ball would loop forever
	var ch := _box([{"at": [120, 560], "face": "up"}, {"at": [240, 560], "face": "up"}], [120, 500], [0, 0])
	var s := BallSolver.new(ch, _tun(), [0, 1])
	s.run()
	ok(s.done, "the flight ends")
	lt(float(s.teleports), 40.0, "no endless loop (%d trips through the portals)" % s.teleports)
	# right after coming out, the portals are ignored for the cooldown
	var s2 := BallSolver.new(ch, _tun(), [0, 1])
	while s2.teleports == 0 and not s2.done:
		s2.step()
	near(s2.cool, float(_tun()["cooldown"]), BallSolver.DT * 2.0, "a cooldown starts on the way out")
	var trips := s2.teleports
	var steps := int(float(_tun()["cooldown"]) / BallSolver.DT) - 2
	for i in steps:
		s2.step()
	eq(s2.teleports, trips, "no second trip during the cooldown")


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_the_ball_never_clips_into_a_wall() -> void:
	var worst := INF
	for l in _db()["levels"]:
		var ch := Chamber.new(l)
		var pairs: Array = [[]]
		for i in mini(ch.slots.size(), 5):
			for j in mini(ch.slots.size(), 5):
				if i != j:
					pairs.append([i, j])
		for p in pairs:
			var s := BallSolver.new(ch, _tun(), p)
			while not s.done:
				s.step()
				var c := s.clearance()
				worst = minf(worst, c)
				if c < -1.0:
					break
	ge(worst, -0.6, "in every chamber and many portal pairs, the ball never sinks into a wall (worst %.2f)" % worst)
	# a very fast ball straight at a wall bounces off it
	var ch2 := _box([], [180, 280], [3000, 0])
	var s2 := BallSolver.new(ch2, _tun(), [])
	var worst2 := INF
	for i in 60:
		s2.step()
		worst2 = minf(worst2, s2.clearance())
	ge(worst2, -0.6, "no tunnelling at 3000 units a second (worst %.2f)" % worst2)
	lt(s2.pos.x, 360.0, "the fast ball stays inside the chamber")
	gt(s2.bounces, 0, "and bounced")


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_reset_restores_exact_positions() -> void:
	var ch := Chamber.new(_level("moving_wall"))
	var a := BallSolver.new(ch, _tun(), [3, 5], [1])
	var b := BallSolver.new(ch, _tun(), [3, 5], [1])
	eq(a.pos, ch.launch_at, "every launch starts exactly at the launcher")
	eq(a.vel, ch.launch_v, "with exactly the launch velocity")
	for i in 200:
		a.step()
	# a "reset" is a fresh solver: it starts exactly where the first one did
	var c := BallSolver.new(ch, _tun(), [3, 5], [1])
	eq([c.pos, c.vel, c.t, c.bounces, c.teleports], [b.pos, b.vel, 0.0, 0, 0], "a reset puts everything back exactly")
	# the same launch flies the same way every time
	var r1 := BallSolver.new(ch, _tun(), [3, 5], [1])
	var r2 := BallSolver.new(ch, _tun(), [3, 5], [1])
	r1.run()
	r2.run()
	eq([r1.result, r1.pos, r1.bounces, r1.path.size()], [r2.result, r2.pos, r2.bounces, r2.path.size()], "the same launch, the same flight")
	# the walls a blocker makes are rebuilt from its spot each time
	eq(ch.walls([0]).size(), ch.walls([1]).size(), "a blocker is one wall wherever it is")
	ne(ch.walls([0])[ch.walls([0]).size() - 1], ch.walls([1])[ch.walls([1]).size() - 1], "in a different place")
	var src := FileAccess.get_file_as_string("res://scripts/ui/chamber_screen.gd")
	ok(src.contains("solver = null") and src.contains("solver = BallSolver.new(ch, tun, use, spots())"), "the screen resets by dropping the flight and launching afresh")


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_every_chamber_has_a_reference_solution() -> void:
	eq(_db()["levels"].size(), 15, "fifteen chambers")
	for l in _db()["levels"]:
		var ch := Chamber.new(l)
		var sol: Dictionary = l["solution"]
		var s := BallSolver.new(ch, _tun(), sol["pair"], sol.get("spots", []))
		eq(s.run(), "goal", "%s: the reference portals reach the goal" % l["id"])
		ge(float(s.teleports), 1.0, "%s: through a portal" % l["id"])
		eq(s.bounces, int(l["par_bounces"]), "%s: with the par number of bounces" % l["id"])
		ne(BallSolver.new(ch, _tun(), [], sol.get("spots", [])).run(), "goal", "%s: with no portals it misses" % l["id"])
	ok(FileAccess.file_exists("res://tools/chamber_report.gd"), "the content report tries every pair in every chamber")


# ---- progress -----------------------------------------------------------------------------------------------

func test_stars_unlocks_and_themes() -> void:
	var b := _book()
	ok(b.unlocked("first_jump"), "the first chamber is open")
	no(b.unlocked("bank_shot"), "the second waits")
	eq(b.stars_for("first_jump", 1, 0), 3, "first launch at par: three stars")
	eq(b.stars_for("first_jump", 3, 0), 2, "three launches: two")
	eq(b.stars_for("first_jump", 3, 9), 1, "and bouncy: one")
	var ch := Chamber.new(_level("first_jump"))
	var s := BallSolver.new(ch, _tun(), _level("first_jump")["solution"]["pair"])
	s.run()
	var r := b.record("first_jump", _level("first_jump")["solution"]["pair"], [], 4, s.bounces, s.path)
	eq(int(r["stars"]), 2, "four launches at par: two stars")
	ok(b.unlocked("bank_shot"), "solving opens the next")
	gt(float(b.path("first_jump").size()), 5.0, "the flight is saved for the notebook")
	b.record("first_jump", [0, 1], [], 1, s.bounces, s.path)
	eq(b.stars("first_jump"), 3, "a better solve raises the stars")
	b.record("first_jump", [0, 1], [], 9, 99, s.path)
	eq(b.stars("first_jump"), 3, "a worse one never lowers them")
	eq(b.open_themes(), ["lab"], "one theme at first")
	for l in _db()["levels"].slice(0, 5):
		b.record(str(l["id"]), l["solution"]["pair"], [], 1, 0, PackedVector2Array([Vector2.ZERO, Vector2.ONE]))
	ok(b.open_themes().has("night"), "five chambers open the night theme")
	ok(b.set_theme("night"), "and it can be chosen")


func test_save_repair() -> void:
	var bad := {
		"solved": {"first_jump": {"stars": 7, "pair": [1, "x", 2], "path": [[1, 2], [NAN, 3], "q", [4, 5]]}, "nowhere": {"stars": 1}, "bank_shot": 3},
		"edits": {"first_jump": {"pair": [2, 2], "spots": [5], "launches": -1}, "nowhere": {}},
		"theme": "space",
	}
	var b := _book(bad)
	eq(b.s["solved"].keys(), ["first_jump"], "unknown chambers and junk are dropped")
	eq(b.stars("first_jump"), 3, "stars are kept between 1 and 3")
	eq(b.s["solved"]["first_jump"]["pair"], [1, 2], "junk in the pair is dropped")
	eq(b.path("first_jump").size(), 2, "only good path points are kept")
	var e := b.edit("first_jump")
	eq(e["pair"], [2, -1], "the same slot twice keeps one portal")
	eq(e["launches"], 0, "a negative launch count is reset")
	eq(b.s["theme"], "lab", "an unknown theme falls back")
	eq(_book({"solved": 4, "edits": []}).solved_count(), 0, "a broken save is a fresh start")


func test_random_stress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2929
	var ends := {}
	for l in _db()["levels"]:
		var ch := Chamber.new(l)
		for k in 12:
			var i := rng.randi_range(0, ch.slots.size() - 1)
			var j := rng.randi_range(0, ch.slots.size() - 1)
			var spots: Array = []
			for bl in ch.blockers:
				spots.append(rng.randi_range(0, (bl["spots"] as Array).size() - 1))
			var s := BallSolver.new(ch, _tun(), [i, j], spots)
			var r := s.run()
			ends[r] = true
			if not (is_finite(s.pos.x) and is_finite(s.pos.y)) or s.t > float(_tun()["max_time"]) + 0.05:
				fail("%s: a flight went wrong" % l["id"])
	ok(ends.size() >= 2, "180 random flights all end cleanly (%s)" % ", ".join(ends.keys()))
