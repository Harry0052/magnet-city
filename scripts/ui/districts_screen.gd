extends Screen
## The districts, in order: each card shows the target mass, your best and
## its stars; the next one opens when the one before reaches its target. Below
## them, the magnet skins (opened by stars) and the way to the museum.


class DistrictCard extends Button:
	var book: CityBook
	var did: String

	func _init(b: CityBook, p: String) -> void:
		book = b
		did = p
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 96)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var d := book.district(did)
		var open := book.unlocked(did)
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.WHITE if open else Pal.PAPER, 18.0)
		# a little strip of the district's street colours
		var strip := Rect2(r.position + Vector2(10, 10), Vector2(70, r.size.y - 20))
		Draw.rounded_rect(self, strip, Color(str(d["ground"])), 12.0)
		draw_rect(Rect2(strip.position + Vector2(18, 0), Vector2(34, strip.size.y)), Pal.ROAD if open else Pal.ROAD.lightened(0.4))
		for i in 3:
			draw_rect(Rect2(strip.position + Vector2(33, 8 + i * 26), Vector2(4, 14)), Pal.ROAD_LINE)
		var f := UI.font_display
		if f == null:
			return
		draw_string(f, Vector2(96, 36), str(d["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 110, 22, Pal.INK if open else Pal.INK_SOFT)
		var fb := UI.font
		var line := "Target %d   ·   best %d" % [int(d["target"]), book.best_mass(did)] if open else "Reach the target in %s to open" % str(book.districts()[book.index_of(did) - 1]["name"])
		var lines := fb.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, size.x - (110 if open else 150), 16)
		draw_multiline_string(fb, Vector2(96, 62), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - (110 if open else 150), 16, 2, Pal.INK_SOFT)
		if open:
			for i in 3:
				var c := Vector2(104 + i * 24, 80)
				Draw.star(self, c, 9.0, Pal.YELLOW_DEEP if i < book.stars(did) else Color(0.12, 0.2, 0.27, 0.2))
		else:
			draw_set_transform(Vector2(size.x - 40, size.y * 0.5 - 12), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class SkinButton extends Button:
	var sk: Dictionary
	var open: bool
	var chosen: bool

	func _init(p: Dictionary, p_open: bool, p_chosen: bool) -> void:
		sk = p
		open = p_open
		chosen = p_chosen
		flat = true
		focus_mode = Control.FOCUS_NONE
		disabled = not open
		custom_minimum_size = Vector2(60, 70)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.WHITE if open else Pal.PAPER, 14.0)
		if chosen:
			Draw.rounded_outline(self, r.grow(-1), Pal.BLUE, 14.0, 3.0)
		if open:
			CityArt.magnet(self, Vector2(size.x * 0.5, size.y * 0.58), minf(size.x, size.y) * 0.62, sk, 0.0)
		else:
			draw_set_transform(Vector2(size.x * 0.5 - 12, size.y * 0.5 - 20), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if UI.font_display != null:
				Draw.text(self, UI.font_display, Vector2(size.x * 0.5, size.y * 0.72), "%d" % int(sk["stars"]), 16, Pal.INK_SOFT)
				Draw.star(self, Vector2(size.x * 0.5 + 16, size.y * 0.72), 6.0, Pal.INK_SOFT)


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
	var title := UI.fit(UI.title("Districts", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var museum := UI.icon_button("star", 56.0, "secondary")
	museum.name = "MuseumButton"
	museum.tooltip_text = "Museum"
	museum.pressed.connect(func() -> void: App.go("museum", {}))
	head.add_child(museum)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	var stars := UI.label("%d of %d stars" % [book.total_stars(), book.districts().size() * 3], 18, Pal.INK_SOFT, true)
	stars.name = "StarCount"
	body.add_child(stars)
	var first := ""
	for d in book.districts():
		var did := str(d["id"])
		var card := DistrictCard.new(book, did)
		card.name = "%sButton" % did.to_pascal_case()
		card.disabled = not book.unlocked(did)
		card.pressed.connect(func() -> void: App.go("run", {"district": did}))
		body.add_child(card)
		if book.unlocked(did):
			first = did if book.best_mass(did) < int(d["target"]) and first == "" else first
	body.add_child(UI.label("Magnets", 20, Pal.INK, true))
	var row := UI.hbox(6)
	row.name = "Skins"
	body.add_child(row)
	for sk in book.skins():
		var kid := str(sk["id"])
		var b := SkinButton.new(sk, book.open_skins().has(kid), kid == str(book.skin()["id"]))
		b.name = "Skin%sButton" % kid.to_pascal_case()
		b.tooltip_text = str(sk["name"])
		b.pressed.connect(func() -> void:
			var bb := Progress.book(Save.data)
			if bb.set_skin(kid):
				Save.flush()
				Audio.play("clang", -8.0)
				App.go("districts", {}, true))
		row.add_child(b)
	var target := first if first != "" else str(book.districts()[0]["id"])
	var go := UI.button("Play %s" % str(book.district(target)["name"]), "primary", "play")
	go.name = "PlayNextButton"
	go.custom_minimum_size.y = 64
	go.pressed.connect(func() -> void: App.go("run", {"district": target}))
	col.add_child(go)


func on_back() -> bool:
	App.go("home", {})
	return true
