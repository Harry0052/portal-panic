extends Screen
## The chambers, set by set, with the stars earned; the next chamber opens
## when the one before is solved. The notebook holds the solved flights;
## themes open as chambers are solved.


class ChamberCard extends Button:
	var book: PuzzleBook
	var lid: String

	func _init(b: PuzzleBook, p: String) -> void:
		book = b
		lid = p
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(100, 104)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var open := book.unlocked(lid)
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.BLUE_SOFT if open else Pal.BLUE_DEEP, 16.0)
		if open and not book.solved(lid):
			Draw.rounded_outline(self, r.grow(-1), Pal.CYAN, 16.0, 2.5)
		if UI.font_display == null:
			return
		Draw.text(self, UI.font_display, Vector2(size.x * 0.5, 30), str(book.index_of(lid) + 1), 28, Pal.INK if open else Pal.INK_SOFT)
		if book.solved(lid):
			for i in 3:
				Draw.star(self, Vector2(size.x * 0.5 + (i - 1) * 22.0, size.y - 26), 9.0, Pal.AMBER if i < book.stars(lid) else Color(1, 1, 1, 0.18))
		elif not open:
			draw_set_transform(Vector2(size.x * 0.5 - 12, size.y - 40), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var book := Progress.book(Save.data)
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 56.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("Chambers", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var nb := UI.icon_button("book", 56.0, "secondary")
	nb.name = "NotebookButton"
	nb.tooltip_text = "Notebook"
	nb.pressed.connect(func() -> void: App.go("notebook", {}))
	head.add_child(nb)
	var count := UI.label("%d of %d chambers   ·   %d stars" % [book.solved_count(), book.levels().size(), book.total_stars()], 18, Pal.INK_SOFT, true)
	count.name = "ChamberCount"
	col.add_child(count)
	var body := UI.vbox(12)
	col.add_child(UI.scroll(body))
	var first := ""
	for st in GameData.db()["sets"]:
		body.add_child(UI.label(str(st["name"]), 22, Pal.CYAN, true))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for l in book.levels():
			if str(l["set"]) != str(st["id"]):
				continue
			var lid := str(l["id"])
			var box := UI.vbox(4)
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var card := ChamberCard.new(book, lid)
			card.name = "Chamber%dButton" % (book.index_of(lid) + 1)
			card.disabled = not book.unlocked(lid)
			card.pressed.connect(func() -> void: App.go("chamber", {"level": lid}))
			box.add_child(card)
			var name_l := UI.label(str(l["name"]) if book.unlocked(lid) else "Locked", 16, Pal.INK if book.unlocked(lid) else Pal.INK_SOFT, true)
			name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			name_l.custom_minimum_size.x = 60
			box.add_child(name_l)
			grid.add_child(box)
			if first == "" and book.unlocked(lid) and not book.solved(lid):
				first = lid
	body.add_child(UI.label("Themes", 22, Pal.CYAN, true))
	for th in book.themes():
		var tid := str(th["id"])
		var open := book.open_themes().has(tid)
		var b := UI.button(str(th["name"]) if open else "%s - solve %d chambers" % [str(th["name"]), int(th["opens_at"])], "primary" if tid == str(book.theme()["id"]) else "secondary")
		b.name = "Theme%sButton" % tid.to_pascal_case()
		b.disabled = not open
		b.custom_minimum_size.y = 52
		b.pressed.connect(func() -> void:
			var bk := Progress.book(Save.data)
			if bk.set_theme(tid):
				Save.flush()
				App.go("map", {}, true))
		body.add_child(b)
	var target := first if first != "" else str(book.levels()[0]["id"])
	var go := UI.button("Play chamber %d" % (book.index_of(target) + 1), "primary", "play")
	go.name = "PlayNextButton"
	go.custom_minimum_size.y = 64
	go.pressed.connect(func() -> void: App.go("chamber", {"level": target}))
	col.add_child(go)


func on_back() -> bool:
	App.go("home", {})
	return true
