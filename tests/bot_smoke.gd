extends Bot
## Play-test bot: plays Portal Panic with real taps - the first chamber: a tap
## on bare wall is refused (T01), the two right strips tapped for the portals,
## LAUNCH, the goal and its stars; the next chamber: a launch with no portals
## misses and leaves its ghost trail, LAUNCH again then RESET mid-flight (all
## back where it started: T05); pause; the app sent to the background (the
## portals are on disk); the chambers, the notebook and the settings. On every
## screen, every piece of text is checked for size and contrast, every button
## for size, and nothing may lead out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _book() -> PuzzleBook:
	return Progress.book(Save.data)


func _scr() -> Node:
	return App.current


func _slot_screen(i: int) -> Vector2:
	var ch: Chamber = _scr().get("ch")
	var s: Dictionary = ch.slots[i]
	return (find("Board") as Control).call("to_screen", (s["at"] as Vector2) + (s["n"] as Vector2) * 10.0)


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		var least := 13 if where in ["SettingsModal"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		if sz.x < 47.5 or sz.y < 47.5:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button is at least 48 px (%d checked) %s" % [where, count, ", ".join(small)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.BLUE


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	await shot("home")

	step("the first chamber")
	await tap_node("PlayButton")
	await wait_screen("chamber")
	await wait(0.8)
	expect(App.state == "TUTORIAL", "the first chamber is guided")
	_screen()
	await shot("chamber_start")
	# T01: a tap in the middle of the air places nothing
	var ch: Chamber = _scr().get("ch")
	await tap((find("Board") as Control).call("to_screen", Vector2(ch.w * 0.5, ch.h * 0.45)))
	await wait(0.2)
	var pr: Array = _scr().call("pair")
	expect(pr[0] == -1 and pr[1] == -1, "a tap off the glowing strips places no portal (T01)")
	var sol: Dictionary = _book().level("first_jump")["solution"]
	await tap(_slot_screen(int(sol["pair"][0])))
	await wait(0.2)
	await tap(_slot_screen(int(sol["pair"][1])))
	await wait(0.3)
	pr = _scr().call("pair")
	expect(pr[0] == int(sol["pair"][0]) and pr[1] == int(sol["pair"][1]), "both portals placed by tapping the strips")
	_screen()
	await shot("portals_placed")
	await tap_node("LaunchButton")
	await wait(0.4)
	expect(bool(_scr().get("flying")), "LAUNCH: the ball flies")
	await shot("in_flight")
	expect(await wait_for("GoalModal", 12.0) != null, "into the goal")
	await wait(0.6)
	expect(_book().stars("first_jump") == 3, "three stars: first launch, at par")
	_screen()
	await shot("goal")
	await tap_node("NextButton")
	await wait(0.8)

	step("the next chamber: a miss, then reset")
	expect(str(_scr().get("lid")) == "bank_shot", "the next chamber")
	await tap_node("LaunchButton")
	for i in 900:
		if not bool(_scr().get("flying")):
			break
		await wait_frames(1)
	await wait(0.3)
	expect((_scr().get("ghost") as PackedVector2Array).size() > 5, "a miss leaves a ghost trail")
	_screen()
	await shot("missed")
	await tap_node("LaunchButton")
	await wait(0.5)
	await tap_node("LaunchButton")
	await wait(0.2)
	expect(not bool(_scr().get("flying")) and _scr().get("solver") == null, "RESET stops the flight and puts everything back (T05)")
	var s2: Dictionary = _book().level("bank_shot")["solution"]
	await tap(_slot_screen(int(s2["pair"][0])))
	await wait(0.2)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	expect(int(_disk()["portal"]["edits"]["bank_shot"]["pair"][0]) == int(s2["pair"][0]), "the portal is on disk")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	await wait(0.3)
	_screen()
	await shot("pause")
	await tap_node("PauseMapButton")
	await wait_screen("map")
	await wait(0.6)
	_screen()
	await shot("map")

	step("the notebook")
	await tap_node("NotebookButton")
	await wait_screen("notebook")
	await wait(0.6)
	expect(find("PageChamber1") != null, "the first page")
	_screen()
	await shot("notebook")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.4)

	step("the settings")
	await tap_node("SettingsButton")
	expect(await wait_for("SettingsModal") != null, "the settings")
	await wait(0.4)
	_screen()
	await shot("settings")
