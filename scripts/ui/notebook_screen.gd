extends Screen
## The notebook: a diagram of every solved chamber - its walls, the two
## portals you used and the ball's flight into the goal - drawn like a page
## of lab notes. Unsolved chambers are blank pages.


class Page extends Control:
	var book: PuzzleBook
	var lid: String

	func _init(b: PuzzleBook, p: String) -> void:
		book = b
		lid = p
		custom_minimum_size = Vector2(150, 220)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Color("F4F1E6"), 10.0)
		for y in range(16, int(size.y), 14):
			draw_line(Vector2(8, y), Vector2(size.x - 8, y), Color(0.55, 0.65, 0.8, 0.25), 1.0)
		if not book.solved(lid):
			return
		var ch := book.chamber(lid)
		var e: Dictionary = book.s["solved"][lid]
		var k := minf((size.x - 20) / ch.w, (size.y - 20) / (ch.h + 20))
		var o := Vector2((size.x - ch.w * k) * 0.5, 10)
		draw_set_transform(o, 0.0, Vector2(k, k))
		var ink := Color("2B3E66")
		for b in ch.walls(e.get("spots", [])):
			draw_rect(b, Draw.alpha(ink, 0.25))
			draw_rect(b, ink, false, 2.0 / k)
		Draw.ring(self, ch.goal_at, ch.goal_r, Color("2E8B57"), 3.0 / k)
		var pr: Array = e.get("pair", [])
		for w in pr.size():
			if ch.valid_slot(int(pr[w])):
				var s: Dictionary = ch.slots[int(pr[w])]
				draw_line((s["at"] as Vector2) - (s["t"] as Vector2) * Chamber.PORTAL_HALF, (s["at"] as Vector2) + (s["t"] as Vector2) * Chamber.PORTAL_HALF, Pal.CYAN_DEEP if w == 0 else Pal.AMBER_DEEP, 6.0 / k)
		var pts := book.path(lid)
		for i in pts.size() - 1:
			if pts[i].distance_to(pts[i + 1]) < 80.0:
				draw_line(pts[i], pts[i + 1], Color("C0392B"), 2.5 / k, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _enter() -> void:
	App.set_state("HOME")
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
	var title := UI.fit(UI.title("Notebook", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var go := UI.icon_button("grid", 56.0, "primary")
	go.name = "ChambersButton"
	go.pressed.connect(func() -> void: App.go("map", {}))
	head.add_child(go)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	body.add_child(UI.label("%d solved flights" % book.solved_count(), 18, Pal.INK_SOFT, true))
	var grid := GridContainer.new()
	grid.name = "Pages"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for l in book.levels():
		var lid := str(l["id"])
		var box := UI.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pg := Page.new(book, lid)
		pg.name = "PageChamber%d" % (book.index_of(lid) + 1)
		box.add_child(pg)
		box.add_child(UI.label("%d. %s" % [book.index_of(lid) + 1, str(l["name"])] if book.solved(lid) else "%d. ?" % (book.index_of(lid) + 1), 16, Pal.INK if book.solved(lid) else Pal.INK_SOFT, true))
		grid.add_child(box)


func on_back() -> bool:
	App.go("home", {})
	return true
