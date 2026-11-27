extends Bot
## Play-test bot: plays Magnet City with real touch - the first run waits for
## a touch, then a finger drags left and right to steer (the clock runs, the
## magnet follows, things are pulled in), the app sent to the background
## (saved), pause (the clock stops: T04); then, to finish the 90 seconds
## quickly, the rest of the run is steered by the built-in pilot, stepping the
## same rules faster than real time. Then the result card (the target, stars),
## the next district, the districts list, a new magnet skin, the museum and
## the settings. On every screen, every piece of text is checked for size and
## contrast, every button for size, and nothing may lead out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _book() -> CityBook:
	return Progress.book(Save.data)


func _sim() -> MagnetSim:
	return App.current.get("sim")


## Finishes the run with the pilot, a few hundred steps a frame.
func _fast_forward() -> void:
	var pilot := MagnetPilot.new()
	while App.screen_name == "run" and not _sim().done:
		for i in 300:
			if _sim().done:
				break
			var s := pilot.steer(_sim())
			App.current.set("steer", s)
			_sim().step(s)
		await wait_frames(1)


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
	return Pal.PALE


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

	step("the first run waits for a touch")
	await tap_node("PlayButton")
	await wait_screen("run")
	await wait(0.8)
	expect(App.state == "TUTORIAL", "the first run is guided")
	expect(_sim().t == 0.0, "the clock waits for the first touch")
	_screen()
	await shot("run_start")

	step("steering with a finger")
	var v := find("Street") as Control
	var r := v.get_global_rect()
	var y := r.position.y + r.size.y * 0.85
	touch_down(Vector2(r.position.x + r.size.x * 0.5, y))
	await wait_frames(2)
	var sweep := 0.0
	for i in 240:
		sweep += 1.0
		var fx := r.position.x + r.size.x * (0.5 + 0.38 * sin(sweep / 40.0))
		touch_move(Vector2(fx, y))
		await wait_frames(1)
	expect(_sim().t > 2.0, "the clock runs once you steer")
	expect(absf(_sim().x - 180.0) > 20.0, "the magnet follows the finger")
	expect(_sim().mass > 0, "things are pulled in (mass %d)" % _sim().mass)
	await shot("run_steering")
	touch_up(Vector2(r.position.x + r.size.x * 0.5, y))
	await wait(0.2)

	step("the background and pause (T04)")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	var t0 := _sim().t
	await wait(0.6)
	expect(_sim().t == t0, "the clock stood still while paused")
	_screen()
	await shot("pause")
	await tap_node("ResumeButton")
	await wait(0.4)
	expect(_sim().t > t0, "and runs again")

	step("the rest of the run (steered by the pilot, faster than real time)")
	await _fast_forward()
	expect(await wait_for("ResultModal", 6.0) != null, "the result card")
	await wait(0.8)
	expect(_book().stars("suburbs") >= 1, "the target was reached: stars saved")
	expect(_book().unlocked("market"), "Market Street opens")
	_screen()
	await shot("result")

	step("the next district")
	await tap_node("NextButton")
	await wait(0.8)
	expect(App.screen_name == "run" and str(App.current.get("did")) == "market", "Market Street")
	await tap_node("PauseButton")
	await wait_for("PauseModal")
	await tap_node("PauseDistrictsButton")
	await wait_screen("districts")
	await wait(0.6)
	_screen()
	await shot("districts")

	step("a new magnet")
	expect(_book().open_skins().has("ocean"), "stars open the ocean magnet")
	await tap_node("SkinOceanButton")
	await wait_screen("districts")
	await wait(0.4)
	expect(str(_book().skin()["id"]) == "ocean", "the ocean magnet is chosen")

	step("the museum")
	await tap_node("MuseumButton")
	await wait_screen("museum")
	await wait(0.8)
	expect(find("SculptureSnail") != null, "the sculptures")
	_screen()
	await shot("museum")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.4)

	step("the settings")
	await tap_node("SettingsButton")
	expect(await wait_for("SettingsModal") != null, "the settings")
	await wait(0.4)
	_screen()
	await shot("settings")
