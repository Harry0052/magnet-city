extends Screen
## Home: the title, a magnet rolling along pulling screws in, one big
## PLAY/CONTINUE button, the museum, and the settings.


class Demo extends Control:
	var skin: Dictionary
	var kinds: Dictionary
	var _t: float = 0.0

	func _init(p: Dictionary, k: Dictionary) -> void:
		skin = p
		kinds = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 200)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.62)
		Draw.ellipse(self, c + Vector2(0, 40), Vector2(size.x * 0.42, 26), Color(1, 1, 1, 0.45), 32)
		var calm := App.reduced_motion()
		var ids := ["screw", "can", "paperclip", "wrench", "cap", "bike"]
		for i in ids.size():
			var a := TAU * i / ids.size() + (0.0 if calm else _t * 0.5)
			var k := 0.0 if calm else fmod(_t * 0.35 + i / float(ids.size()), 1.0)
			var far := Vector2(cos(a) * size.x * 0.38, sin(a) * 60.0 - 20.0)
			var p := c + far * (1.0 - k * 0.75)
			if not calm:
				Draw.dashed_line(self, p, c, Draw.alpha(Pal.BLUE, 0.3), 2.0, 5.0, 5.0)
			CityArt.item(self, kinds[ids[i]], p, 1.6 if ids[i] != "bike" else 1.1, a)
		CityArt.magnet(self, c, 96.0, skin, _t)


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
	var badge := UI.badge("%d of %d stars" % [book.total_stars(), book.districts().size() * 3], Pal.WHITE, Pal.INK, 17)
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
	logo.add_child(UI.snug(UI.fit(UI.title("MAGNET", 60.0 / UI.text_scale, Pal.CORAL_DEEP)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("CITY", 60.0 / UI.text_scale, Pal.BLUE)), 0.8))
	var kinds := {}
	for it in GameData.db()["items"]:
		kinds[str(it["id"])] = it
	col.add_child(Demo.new(book.skin(), kinds))
	var started := int(book.s["runs"]) > 0
	var play := UI.button("CONTINUE" if started else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(func() -> void:
		if not started:
			App.go("run", {"district": str(book.districts()[0]["id"])})
		else:
			App.go("districts", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var museum := UI.button("Museum", "secondary", "star")
	museum.name = "MuseumButton"
	museum.custom_minimum_size.y = 64
	museum.pressed.connect(func() -> void: App.go("museum", {}))
	col.add_child(museum)


func on_back() -> bool:
	return false
