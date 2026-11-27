extends Screen
## The scrap museum: seven sculptures built from everything you've ever
## pulled in - every run counts, cleared or not. A finished sculpture stands
## complete (and opens its eyes); an unfinished one shows the pieces so far,
## a progress bar, and exactly what it still needs.


class Exhibit extends Control:
	var book: CityBook
	var sc: Dictionary
	var kinds: Dictionary

	func _init(b: CityBook, p: Dictionary, k: Dictionary) -> void:
		book = b
		sc = p
		kinds = k
		custom_minimum_size = Vector2(150, 160)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var done := book.progress(str(sc["id"]))
		Draw.rounded_rect(self, Rect2(Vector2.ZERO, size), Pal.WHITE if done >= 1.0 else Pal.PAPER, 16.0)
		var s := minf(size.x / 150.0, size.y / 150.0)
		CityArt.sculpture(self, str(sc["id"]), kinds, Vector2(size.x * 0.5, size.y * 0.42), s, done)
		var bar := Rect2(Vector2(14, size.y - 18), Vector2(size.x - 28, 8))
		Draw.rounded_rect(self, bar, Color(0.12, 0.2, 0.27, 0.12), 4.0)
		Draw.rounded_rect(self, Rect2(bar.position, Vector2(maxf(8.0, bar.size.x * done), bar.size.y)), Pal.MINT if done >= 1.0 else Pal.BLUE, 4.0)


func _enter() -> void:
	App.set_state("HOME")
	var book := Progress.book(Save.data)
	var kinds := {}
	for it in GameData.db()["items"]:
		kinds[str(it["id"])] = it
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
	var title := UI.fit(UI.title("Scrap museum", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var go := UI.icon_button("grid", 56.0, "primary")
	go.name = "DistrictsButton"
	go.pressed.connect(func() -> void: App.go("districts", {}))
	head.add_child(go)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	var count := UI.label("%d of %d sculptures finished" % [book.built().size(), book.sculptures().size()], 18, Pal.INK_SOFT, true)
	count.name = "SculptureCount"
	body.add_child(count)
	var grid := GridContainer.new()
	grid.name = "Sculptures"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for sc in book.sculptures():
		var box := UI.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ex := Exhibit.new(book, sc, kinds)
		ex.name = "Sculpture%s" % str(sc["id"]).to_pascal_case()
		box.add_child(ex)
		box.add_child(UI.label(str(sc["name"]), 18, Pal.INK, true))
		if book.progress(str(sc["id"])) < 1.0:
			var need: PackedStringArray = []
			for id in sc["needs"]:
				need.append("%s %d/%d" % [str(kinds[str(id)]["name"]), mini(book.scrap(str(id)), int(sc["needs"][id])), int(sc["needs"][id])])
			var l := UI.body(", ".join(need), 16, Pal.INK_SOFT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(l)
		grid.add_child(box)


func on_back() -> bool:
	App.go("home", {})
	return true
