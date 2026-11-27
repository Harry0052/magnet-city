extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the first district, guided: TUTORIAL) -> the clock waits for a
## touch -> steering (the pilot, stepping the real rules) to the end -> the
## result card (target reached, stars, saved at once) -> the next district ->
## pause (the clock stops) -> restart asks first mid-run -> the app closed and
## reopened (the best and the scrap are kept) -> the districts -> a new magnet
## -> the museum -> settings -> reset progress.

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


func _sim() -> MagnetSim:
	return App.current.get("sim")


func _finish() -> void:
	var pilot := MagnetPilot.new()
	while not _sim().done:
		var s := pilot.steer(_sim())
		App.current.set("steer", s)
		_sim().step(s)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("run"), "the first district straight away")
	eq(str(App.current.get("did")), "suburbs", "Toy Suburbs")
	eq(App.state, "TUTORIAL", "the first run is guided")
	for i in 30:
		await tree.process_frame
	eq(_sim().t, 0.0, "the clock waits for the first touch")
	App.current.call("touch", 90.0)
	for i in 30:
		await tree.process_frame
	gt(_sim().t, 0.1, "then it runs")
	lt(_sim().x, 180.0, "and the magnet heads where the finger is")

	# ---- the end of the run
	_finish()
	ok(await _modal("ResultModal"), "the result card")
	eq(App.state, "RESULTS", "RESULTS")
	var bk := Progress.book(Save.data)
	ge(float(bk.best_mass("suburbs")), 340.0, "the target was reached")
	eq(bk.stars("suburbs"), 3, "three stars")
	ok(bk.unlocked("market"), "Market Street opens")
	eq(int(_disk()["city"]["best"]["suburbs"]["stars"]), 3, "saved at once")
	gt(float(int(_disk()["city"]["scrap"].get("screw", 0))), 0.0, "and the scrap with it")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	ok(await _press("NextButton"), "Next district")
	ok(await _wait(func() -> bool: return App.screen_name == "run" and not App.transitioning and str(App.current.get("did")) == "market"), "Market Street")
	eq(App.state, "PLAYING", "playing")

	# ---- pause and restart
	App.current.call("touch", 200.0)
	for i in 240:
		_sim().step(200.0)
	await tree.process_frame
	gt(_sim().t, 3.0, "a few seconds in")
	App.pause()
	eq(App.state, "PAUSED", "paused")
	var t0 := _sim().t
	for i in 20:
		await tree.process_frame
	eq(_sim().t, t0, "the clock is frozen")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")
	App.current.call("restart_run")
	ok(await _modal("ConfirmModal"), "restart asks first mid-run")
	ok(await _press("NoButton"), "keep going")
	await _wait(func() -> bool: return App.modal_count() == 0)
	gt(_sim().t, 3.0, "the run carries on")

	# ---- closed and reopened
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	var b2 := Progress.book(Save.data)
	eq(b2.stars("suburbs"), 3, "the stars are kept")
	gt(float(b2.scrap("screw")), 0.0, "and the scrap")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("districts"), "the districts")
	ok(await _press("SkinOceanButton"), "the ocean magnet (opened by stars)")
	ok(await _wait(func() -> bool: return str(Progress.book(Save.data).skin()["id"]) == "ocean"), "chosen")
	ok(await _on("districts"), "the districts again")
	ok(await _press("MuseumButton"), "the museum")
	ok(await _on("museum"), "the museum")
	eq(tree.root.find_children("Sculpture*", "", true, false).filter(func(n: Node) -> bool: return n.name != "Sculptures" and n.name != "SculptureCount").size(), 7, "seven sculptures")

	# ---- settings
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _modal("SettingsModal"), "the settings")

	# ---- reset progress
	Save.reset_progress()
	var b3 := Progress.book(Save.data)
	eq(b3.total_stars(), 0, "no stars after a reset")
	eq((b3.s["scrap"] as Dictionary).size(), 0, "no scrap")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
