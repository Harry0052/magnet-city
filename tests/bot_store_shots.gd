extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
## Runs are steered by the built-in pilot to reach each moment.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _book() -> CityBook:
	return Progress.book(Save.data)


func _sim() -> MagnetSim:
	return App.current.get("sim")


## Opens every district before this one by recording a pilot's run there.
func _open_up_to(did: String) -> void:
	var b := _book()
	for d in b.districts():
		if str(d["id"]) == did:
			break
		if b.best_mass(str(d["id"])) < int(d["target"]):
			var sim := b.new_sim(str(d["id"]))
			sim.run_with(MagnetPilot.new().steer)
			b.record(str(d["id"]), sim, int(b.s["runs"]) + 100)
	Save.data["tutorial_complete"] = true
	Save.flush()


## Starts a district and lets the pilot steer until `until` returns true.
func _run_until(did: String, until: Callable) -> void:
	App.go("run", {"district": did}, true)
	await wait_screen("run")
	await wait(0.3)
	App.current.call("touch", 180.0)
	var pilot := MagnetPilot.new()
	while not _sim().done and not bool(until.call(_sim())):
		var s := pilot.steer(_sim())
		App.current.set("steer", s)
		_sim().step(s)
	App.current.call("_handle_events")
	# a few real frames so trails, float texts and banners show
	for i in 8:
		var s := pilot.steer(_sim())
		App.current.set("steer", s)
		await wait_frames(1)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_magnet_city", SIZE)
	Save.data["tutorial_complete"] = true
	await _run_until("suburbs", func(s: MagnetSim) -> bool: return s.t > 14.0 and s.pulling >= 2)
	await shot_hires("02_steer_to_pull_in_metal", SIZE)
	_open_up_to("downtown")
	await _run_until("downtown", func(s: MagnetSim) -> bool: return s.t > 58.0 and s.pulling >= 3)
	await shot_hires("03_grow_bigger_pull_bigger", SIZE)
	await _run_until("downtown", func(s: MagnetSim) -> bool:
		for it in s.items:
			if str(it["id"]) == "bell" and int(it["state"]) == MagnetSim.PULLED:
				return Vector2(float(it["px"]), float(it["py"])).distance_to(Vector2(s.x, s.y)) < 80.0
		return false)
	await shot_hires("04_yank_the_town_bell", SIZE)
	await _run_until("downtown", func(s: MagnetSim) -> bool: return false)
	expect(await wait_for("ResultModal", 6.0) != null, "the result")
	await wait(1.0)
	await shot_hires("05_three_stars", SIZE)
	_open_up_to("harbor")
	App.go("districts", {})
	await wait_screen("districts")
	await wait(1.0)
	await shot_hires("06_four_districts", SIZE)
	# more scrap for the museum
	var b := _book()
	for id in ["screw", "nail", "can", "cap", "wrench", "spoon", "padlock", "bike", "scooter", "sign", "lamp"]:
		b.s["scrap"][id] = int(b.s["scrap"].get(id, 0)) + 30
	Save.flush()
	App.go("museum", {})
	await wait_screen("museum")
	await wait(1.0)
	await shot_hires("07_scrap_sculptures", SIZE)
	await _run_until("harbor", func(s: MagnetSim) -> bool:
		for it in s.items:
			if str(it["id"]) == "anchor" and int(it["state"]) == MagnetSim.PULLED:
				return true
		return false)
	await shot_hires("08_the_harbor_anchor", SIZE)
