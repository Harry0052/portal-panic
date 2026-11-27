extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _book() -> PuzzleBook:
	return Progress.book(Save.data)


func _scr() -> Node:
	return App.current


## Solves every chamber before this one with its reference portals (chambers open in order).
func _open_up_to(lid: String) -> void:
	var b := _book()
	for l in b.levels():
		if str(l["id"]) == lid:
			break
		if not b.solved(str(l["id"])):
			var ch := Chamber.new(l)
			var sol: Dictionary = l["solution"]
			var s := BallSolver.new(ch, GameData.db()["tuning"], sol["pair"], sol.get("spots", []))
			s.run()
			b.record(str(l["id"]), sol["pair"], sol.get("spots", []), 1, s.bounces, s.path)
	Save.data["tutorial_complete"] = true
	Save.flush()


## Opens a chamber with its reference portals (and blockers) in place.
func _stage(lid: String, with_portals: bool = true) -> void:
	_open_up_to(lid)
	var e := _book().edit(lid)
	var sol: Dictionary = _book().level(lid)["solution"]
	e["pair"] = sol["pair"].duplicate() if with_portals else [-1, -1]
	e["spots"] = sol.get("spots", []).duplicate()
	Save.flush()
	App.go("chamber", {"level": lid}, true)
	await wait_screen("chamber")
	await wait(0.8)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_portal_panic", SIZE)
	await _stage("first_jump")
	await shot_hires("02_place_two_portals", SIZE)
	await _stage("ricochet")
	_scr().call("launch")
	for i in 600:
		var s: BallSolver = _scr().get("solver")
		if s == null or s.teleports > 0 and s.t > 0.0:
			break
		await wait_frames(1)
	await wait(0.25)
	await shot_hires("03_in_one_out_the_other", SIZE)
	await _stage("two_rooms", false)
	_scr().call("launch")
	for i in 900:
		if not bool(_scr().get("flying")):
			break
		await wait_frames(1)
	await wait(0.3)
	await shot_hires("04_see_where_it_went", SIZE)
	await _stage("mind_the_gap")
	_scr().call("launch")
	expect(await wait_for("GoalModal", 12.0) != null, "the goal")
	await wait(1.0)
	await shot_hires("05_three_stars", SIZE)
	App.go("map", {})
	await wait_screen("map")
	await wait(1.0)
	await shot_hires("06_fifteen_chambers", SIZE)
	App.go("notebook", {})
	await wait_screen("notebook")
	await wait(1.0)
	await shot_hires("07_a_notebook_of_flights", SIZE)
	_open_up_to("grand_finale")
	_book().set_theme("night")
	Save.flush()
	await _stage("gatekeeper")
	_scr().call("launch")
	for i in 600:
		var s2: BallSolver = _scr().get("solver")
		if s2 == null or s2.t > 2.2:
			break
		await wait_frames(1)
	await shot_hires("08_slide_walls_and_change_themes", SIZE)
