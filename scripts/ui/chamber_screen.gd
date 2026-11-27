extends Screen
## A chamber. Tap a glowing strip to put a portal there (cyan first, then
## amber); tap a portal to pick it up; anywhere else is refused with a reason
## (T01). Tap a striped wall to slide it to its other place. LAUNCH fires the
## ball; while it flies the button becomes RESET, which stops it and puts
## everything back exactly where it started (T05). A miss leaves the flight's
## path as a faint ghost trail. Reaching the goal gives the stars and draws the
## path into the notebook.

var book: PuzzleBook
var lid: String = ""
var lv: Dictionary
var ch: Chamber
var tun: Dictionary
var edit: Dictionary
var solver: BallSolver
var flying: bool = false
var ghost: PackedVector2Array = PackedVector2Array()
var _acc: float = 0.0
var _t: float = 0.0
var _done: bool = false
var _leaving: bool = false
var _board: Board
var _info: Label
var _status: Label
var _launch: KitButton
var _clear: KitButton
var _coach: Coach
var _coach_wait: float = 0.0
var _launches_text: String = ""


class Board extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 300)

	func geometry() -> Array:
		var c: Chamber = screen.ch
		var k := minf((size.x - 8.0) / c.w, (size.y - 8.0) / (c.h + 20.0))
		var origin := ((size - Vector2(c.w, c.h + 20.0) * k) * 0.5).floor()
		return [origin, k]

	func to_chamber(local: Vector2) -> Vector2:
		var g := geometry()
		return (local - (g[0] as Vector2)) / float(g[1])

	func to_screen(p: Vector2) -> Vector2:
		var g := geometry()
		return get_global_rect().position + (g[0] as Vector2) + p * float(g[1])

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			screen.tap_at(to_chamber((event as InputEventMouseButton).position))
			accept_event()

	func _draw() -> void:
		screen.draw_board(self)


func _enter() -> void:
	book = Progress.book(Save.data)
	lid = str(screen_args.get("level", ""))
	if book.level(lid).is_empty() or not book.unlocked(lid):
		lid = str(book.levels()[0]["id"])
	lv = book.level(lid)
	ch = book.chamber(lid)
	tun = GameData.db()["tuning"]
	edit = book.edit(lid)
	Save.flush()
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) and book.index_of(lid) == 0 else "PLAYING")
	Audio.play_music("theme")
	var safe := UI.safe_area(10.0, 640.0)
	add_child(safe)
	var col := UI.vbox(6)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var pause := UI.icon_button("pause", 56.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	var title := UI.fit(UI.title("%d. %s" % [book.index_of(lid) + 1, str(lv["name"])], 24, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_clear = UI.icon_button("trash", 56.0, "secondary")
	_clear.name = "ClearButton"
	_clear.tooltip_text = "Pick up both portals"
	_clear.pressed.connect(clear_portals)
	top.add_child(_clear)
	_info = UI.label("", 16, Pal.INK_SOFT, true)
	_info.name = "InfoLine"
	col.add_child(_info)
	_status = UI.body("", 17, Pal.CYAN)
	_status.name = "StatusLine"
	_status.custom_minimum_size.y = 48
	col.add_child(_status)
	_board = Board.new(self)
	_board.name = "Board"
	col.add_child(_board)
	_launch = UI.button("LAUNCH", "primary", "play")
	_launch.name = "LaunchButton"
	_launch.custom_minimum_size.y = 68
	_launch.pressed.connect(launch_or_reset)
	col.add_child(_launch)
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK_DARK
	add_child(_coach)
	_say_default()
	_refresh()


func pair() -> Array:
	return edit["pair"]


func spots() -> Array:
	return edit["spots"]


# ---- placing ------------------------------------------------------------------------------------------------

## The slot under a point (chamber units), or -1.
func slot_at(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in ch.slots.size():
		var s: Dictionary = ch.slots[i]
		var rel: Vector2 = p - (s["at"] as Vector2)
		var along := absf(rel.dot(s["t"]))
		var off := absf(rel.dot(s["n"]))
		if along <= Chamber.PORTAL_HALF + 12.0 and off <= 30.0 and rel.length() < best_d:
			best = i
			best_d = rel.length()
	return best


func tap_at(p: Vector2) -> void:
	if flying or _done or _leaving or App.modal_count() > 0:
		return
	var i := slot_at(p)
	if i >= 0:
		place(i)
		return
	for b in ch.blockers.size():
		var bl: Dictionary = ch.blockers[b]
		var k := int(spots()[b])
		var r := Rect2(((bl["spots"] as Array)[k] as Vector2) - (bl["size"] as Vector2) * 0.5, bl["size"]).grow(14.0)
		if r.has_point(p):
			spots()[b] = (k + 1) % (bl["spots"] as Array).size()
			ghost = PackedVector2Array()
			Audio.play("slide", -4.0)
			Save.flush()
			_say("The wall slid across.")
			_refresh()
			return
	_say("Portals only go on the glowing strips.")
	Audio.play("boop", -8.0)


## Places a portal on slot i (cyan first, then amber); tapping a portal picks it up. Refuses anything that isn't a slot (T01).
func place(i: int) -> bool:
	if not ch.valid_slot(i):
		_say("Portals only go on the glowing strips.")
		return false
	var p := pair()
	if p[0] == i:
		p[0] = -1
		Audio.play("back", -6.0)
	elif p[1] == i:
		p[1] = -1
		Audio.play("back", -6.0)
	elif p[0] < 0:
		p[0] = i
		Audio.play("place_a", -4.0)
	elif p[1] < 0:
		p[1] = i
		Audio.play("place_b", -4.0)
	else:
		p[1] = i
		Audio.play("place_b", -4.0)
	ghost = PackedVector2Array()
	Save.flush()
	_say_default()
	_refresh()
	return true


func clear_portals() -> void:
	if flying or _done:
		return
	edit["pair"] = [-1, -1]
	ghost = PackedVector2Array()
	Audio.play("swish", -6.0)
	Save.flush()
	_say_default()
	_refresh()


# ---- launching ----------------------------------------------------------------------------------------------

func launch_or_reset() -> void:
	if _done or _leaving:
		return
	if flying:
		reset_flight()
	else:
		launch()


func launch() -> void:
	if flying or _done:
		return
	var p := pair()
	var use: Array = p if p[0] >= 0 and p[1] >= 0 else []
	solver = BallSolver.new(ch, tun, use, spots())
	flying = true
	_acc = 0.0
	edit["launches"] = int(edit["launches"]) + 1
	Save.flush()
	Audio.play("launch")
	_say("" if not use.is_empty() else "No portals yet - let's see where it goes.")
	_refresh()


## Stops the flight and puts everything back exactly as it started (T05).
func reset_flight() -> void:
	if not flying:
		return
	flying = false
	if solver != null:
		ghost = solver.path
	solver = null
	Audio.play("back", -6.0)
	_say("Back to the start. Move a portal and launch again.")
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	if flying and solver != null:
		_acc += minf(delta, 0.1)
		var n := 0
		while _acc >= BallSolver.DT and n < 8 and not solver.done:
			solver.step()
			_acc -= BallSolver.DT
			n += 1
		for e in solver.events:
			match str(e["type"]):
				"portal":
					Audio.play("whoosh", -4.0)
					App.haptic(12)
				"bounce":
					Audio.play("bounce", -10.0)
		solver.events.clear()
		if solver.done:
			_landed()
	_coach_wait -= delta
	if _coach_wait <= 0.0:
		_coach_wait = 0.3
		_update_coach()
	_board.queue_redraw()


func _landed() -> void:
	flying = false
	var s := solver
	if s.result == "goal":
		_win(s)
		return
	ghost = s.path
	Audio.play("miss", -4.0)
	match s.result:
		"pit":
			_say("Down the pit! The faint trail shows the way it went.")
		"out":
			_say("It flew out of the chamber.")
		"stopped":
			_say("It came to a stop. The faint trail shows the way it went.")
		_:
			_say("Out of time. The faint trail shows the way it went.")
	solver = null
	_refresh()


func _win(s: BallSolver) -> void:
	_done = true
	var used := int(edit["launches"])
	_launches_text = "%d launch%s" % [used, "" if used == 1 else "es"]
	var res := book.record(lid, pair(), spots(), used, s.bounces, s.path)
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
	Save.flush()
	App.set_state("RESULTS")
	Audio.play("goal")
	App.haptic(30)
	await get_tree().create_timer(0.2 if App.reduced_motion() else 0.7).timeout
	if not is_inside_tree():
		return
	var m := KitModal.new("Goal!", false, 370.0)
	m.name = "GoalModal"
	var row := Stars.new(int(res["stars"]))
	row.name = "Stars"
	m.add(row)
	var l := UI.body("Solved in %s with %d bounce%s (par %d). The flight is in your notebook." % [_launches_text, s.bounces, "" if s.bounces == 1 else "s", int(lv.get("par_bounces", 0))], 18, Pal.INK)
	l.name = "GoalLine"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(l)
	for t in res["themes"]:
		for th in book.themes():
			if str(th["id"]) == str(t):
				m.add(UI.label("New theme: %s!" % str(th["name"]), 18, Pal.AMBER, true))
	var next := book.next_id(lid)
	if next != "":
		m.add_button("Next chamber", "primary", "next", Callable(), "play")
	m.add_button("Try it again", "secondary", "again", Callable(), "undo")
	m.add_button("Chambers", "ghost", "map", Callable(), "grid")
	App.push_modal(m)
	var choice: String = await m.closed
	if not is_inside_tree():
		return
	_leaving = true
	match choice:
		"next":
			App.go("chamber", {"level": next}, true)
		"again":
			App.go("chamber", {"level": lid}, true)
		_:
			App.go("map", {})


class Stars extends Control:
	var n: int

	func _init(p: int) -> void:
		n = p
		custom_minimum_size = Vector2(200, 62)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 3:
			var c := Vector2(size.x * 0.5 + (i - 1) * 56.0, size.y * 0.5)
			if i < n:
				Draw.star(self, c, 24.0, Pal.AMBER_DEEP)
				Draw.star(self, c, 19.0, Pal.AMBER)
			else:
				Draw.star(self, c, 24.0, Color(1, 1, 1, 0.16))


func leave_to_map() -> void:
	if _leaving:
		return
	_leaving = true
	Save.flush()
	App.go("map", {})


func on_back() -> bool:
	App.pause()
	return true


# ---- view --------------------------------------------------------------------------------------------------

func _say(t: String) -> void:
	_status.text = t


func _say_default() -> void:
	var p := pair()
	if p[0] < 0:
		_say("Tap a glowing strip to place the cyan portal.")
	elif p[1] < 0:
		_say("Now tap another strip for the amber portal.")
	else:
		_say("In one, out the other. Press LAUNCH!")


func _refresh() -> void:
	if _info == null:
		return
	_info.text = "Launches %d   ·   par %d bounce%s%s" % [int(edit["launches"]), int(lv.get("par_bounces", 0)), "" if int(lv.get("par_bounces", 0)) == 1 else "s", ("   ·   best %d star%s" % [book.stars(lid), "" if book.stars(lid) == 1 else "s"]) if book.solved(lid) else ""]
	_launch.text = "RESET" if flying else "LAUNCH"
	_launch.set_icon("undo" if flying else "play")
	_launch.disabled = _done
	_clear.disabled = flying or _done or (pair()[0] < 0 and pair()[1] < 0)
	_board.queue_redraw()


func _update_coach() -> void:
	if _coach == null or not is_inside_tree():
		return
	if App.state != "TUTORIAL" or flying or _done or App.modal_count() > 0 or _board.size.y < 10.0:
		_coach.hide_hint()
		return
	var sol: Dictionary = lv.get("solution", {})
	var want: Array = sol.get("pair", [])
	var p := pair()
	_coach.gap = 60.0
	if want.size() == 2 and p[0] != int(want[0]) and p[1] != int(want[0]):
		_coach.show_hint("Tap this glowing strip", _board.to_screen(ch.slots[int(want[0])]["at"]), "tap", "above")
	elif want.size() == 2 and p[0] != int(want[1]) and p[1] != int(want[1]):
		_coach.show_hint("And this one", _board.to_screen(ch.slots[int(want[1])]["at"]), "tap", "above")
	else:
		_coach.gap = 40.0
		_coach.show_hint("Launch!", _launch.get_global_rect().get_center(), "tap", "above")


func draw_board(ci: Control) -> void:
	if ch == null:
		return
	var g: Array = ci.call("geometry")
	var origin: Vector2 = g[0]
	var k: float = g[1]
	var calm := App.reduced_motion()
	ci.draw_set_transform(origin, 0.0, Vector2(k, k))
	LabArt.chamber(ci, ch, book.theme(), spots(), _t)
	var p := pair()
	for i in ch.slots.size():
		if i != p[0] and i != p[1]:
			LabArt.slot(ci, ch.slots[i], _t, calm)
	for w in 2:
		if p[w] >= 0:
			LabArt.portal(ci, ch.slots[p[w]], w, _t, calm)
	LabArt.goal(ci, ch.goal_at, ch.goal_r, _t, calm)
	LabArt.launcher(ci, ch.launch_at, ch.launch_v)
	if not flying and ghost.size() > 1:
		LabArt.trail(ci, ghost, true)
	if flying and solver != null:
		LabArt.trail(ci, solver.path, false)
		LabArt.ball(ci, solver.pos, solver.r)
	elif not _done:
		LabArt.ball(ci, ch.launch_at, float(tun["ball_r"]))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
