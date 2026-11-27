extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the first chamber, guided: TUTORIAL) -> a tap off the strips
## (refused) -> both portals placed (saved at once) -> LAUNCH -> the goal card
## (stars and the notebook path saved) -> the next chamber -> a miss (the ghost
## trail) -> RESET mid-flight -> the app closed and reopened (the portals are
## where they were) -> pause -> the chambers -> the notebook -> settings ->
## reset progress.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func _modal(n: String) -> bool:
	return await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == n)


func _scr() -> Node:
	return App.current


func _fly() -> bool:
	return await _wait(func() -> bool: return not bool(_scr().get("flying")), 3000)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("chamber"), "the first chamber")
	eq(App.state, "TUTORIAL", "the first chamber is guided")
	var ch: Chamber = _scr().get("ch")
	_scr().call("tap_at", Vector2(ch.w * 0.5, ch.h * 0.45))
	eq(_scr().call("pair"), [-1, -1], "a tap off the strips places nothing")
	var sol: Array = Progress.book(Save.data).level("first_jump")["solution"]["pair"]
	ok(_scr().call("place", int(sol[0])), "cyan portal")
	ok(_scr().call("place", int(sol[1])), "amber portal")
	eq(_disk()["portal"]["edits"]["first_jump"]["pair"], [int(sol[0]), int(sol[1])], "saved at once")
	ok(await _press("LaunchButton"), "LAUNCH")
	ok(bool(_scr().get("flying")), "flying")
	ok(await _modal("GoalModal"), "the goal")
	eq(App.state, "RESULTS", "RESULTS")
	var bk := Progress.book(Save.data)
	eq(bk.stars("first_jump"), 3, "three stars")
	gt(float(bk.path("first_jump").size()), 5.0, "the path is in the notebook")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	ok(await _press("NextButton"), "Next chamber")
	ok(await _wait(func() -> bool: return App.screen_name == "chamber" and not App.transitioning and str(_scr().get("lid")) == "bank_shot"), "Bank Shot")

	# ---- a miss, then reset mid-flight
	ok(await _press("LaunchButton"), "launch with no portals")
	ok(await _fly(), "the flight ends")
	gt(float((_scr().get("ghost") as PackedVector2Array).size()), 5.0, "a ghost trail of the miss")
	ok(await _press("LaunchButton"), "launch again")
	for i in 10:
		await tree.process_frame
	ok(await _press("LaunchButton"), "RESET mid-flight")
	no(bool(_scr().get("flying")), "stopped")
	eq(_scr().get("solver"), null, "the flight is gone: everything is back at the start")
	var s2: Array = Progress.book(Save.data).level("bank_shot")["solution"]["pair"]
	_scr().call("place", int(s2[0]))

	# ---- closed and reopened
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("map"), "the chambers")
	ok(await _press("Chamber2Button"), "chamber 2")
	ok(await _on("chamber"), "the chamber")
	eq(_scr().call("pair")[0], int(s2[0]), "the portal is where it was")
	eq(int(_scr().get("edit")["launches"]), 2, "and the launches counted")

	# ---- pause
	App.pause()
	eq(App.state, "PAUSED", "paused")
	ok(tree.paused, "the scene tree is frozen")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")

	# ---- the notebook
	App.go("notebook", {})
	ok(await _on("notebook"), "the notebook")
	ok(tree.root.find_children("PageChamber1", "", true, false).size() == 1, "a page per chamber")

	# ---- settings
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _modal("SettingsModal"), "the settings")

	# ---- reset progress
	Save.reset_progress()
	var b3 := Progress.book(Save.data)
	eq(b3.solved_count(), 0, "nothing solved after a reset")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
