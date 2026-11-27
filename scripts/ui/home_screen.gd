extends Screen
## Home: the title over a ball dropping into a portal on the floor and
## shooting out of one on the wall, one big PLAY/CONTINUE button, the
## notebook, and the settings.


class Demo extends Control:
	var _t: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 200)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var floor_y := h - 20.0
		draw_rect(Rect2(0, floor_y, w, 8), Pal.BLUE_PALE)
		draw_rect(Rect2(w - 16, 0, 8, h), Pal.BLUE_PALE)
		var a := {"at": Vector2(w * 0.3, floor_y), "n": Vector2(0, -1), "t": Vector2(1, 0)}
		var b := {"at": Vector2(w - 16, h * 0.35), "n": Vector2(-1, 0), "t": Vector2(0, -1)}
		var calm := App.reduced_motion()
		LabArt.portal(self, a, 0, _t, calm)
		LabArt.portal(self, b, 1, _t, calm)
		if calm:
			LabArt.ball(self, Vector2(w * 0.3, floor_y - 60), 10.0)
			return
		var k := fmod(_t * 0.6, 1.0)
		if k < 0.5:
			var u := k / 0.5
			LabArt.ball(self, Vector2(w * 0.3, lerpf(10.0, floor_y - 10.0, u * u)), 10.0)
		else:
			var u := (k - 0.5) / 0.5
			var p := Vector2(w - 26.0 - u * w * 0.7, h * 0.35 + u * u * h * 0.4)
			LabArt.ball(self, p, 10.0)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var book := Progress.book(Save.data)
	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(12)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.badge("%d of %d chambers" % [book.solved_count(), book.levels().size()], Pal.BLUE_SOFT, Pal.INK, 17)
	badge.name = "ProgressBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 56.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	logo.add_child(UI.snug(UI.fit(UI.title("PORTAL", 60.0 / UI.text_scale, Pal.CYAN)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("PANIC", 60.0 / UI.text_scale, Pal.AMBER)), 0.8))
	col.add_child(Demo.new())
	var started := book.solved_count() > 0
	var play := UI.button("CONTINUE" if started else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(func() -> void:
		if not started:
			App.go("chamber", {"level": str(book.levels()[0]["id"])})
		else:
			App.go("map", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var nb := UI.button("Notebook", "secondary", "book")
	nb.name = "NotebookButton"
	nb.custom_minimum_size.y = 64
	nb.pressed.connect(func() -> void: App.go("notebook", {}))
	col.add_child(nb)


func on_back() -> bool:
	return false
