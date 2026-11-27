extends TestCase
## The rules: the blueprint tests (T01 a pickup is awarded once, T02 pulling
## doesn't create physics bodies, T03 heavy things can't move before their
## tier, T04 the clock freezes on pause, T05 every target is reachable, T06 the
## same seed replays the same) plus tiers and radius, combos and sorting, the
## result book (stars, districts, skins, sculptures), save repair and stress.

func _db() -> Dictionary:
	return GameData.db()


func _district(did: String) -> Dictionary:
	for d in _db()["districts"]:
		if str(d["id"]) == did:
			return d
	return {}


func _play(did: String, skill: float = 1.0) -> MagnetSim:
	var sim := MagnetSim.new(_db(), _district(did))
	sim.run_with(MagnetPilot.new(skill).steer)
	return sim


## A tiny hand-made street: these items, in a row in front of the magnet.
func _street(ids: Array, xs: Array = []) -> MagnetSim:
	var sim := MagnetSim.new(_db(), _district("suburbs"))
	sim.items.clear()
	for i in ids.size():
		var x := float(xs[i]) if i < xs.size() else 180.0
		sim.items.append({"i": i, "id": str(ids[i]), "x": x, "y": 120.0 + i * 70.0, "state": MagnetSim.IDLE, "px": x, "py": 120.0 + i * 70.0, "strain": 0.0})
	return sim


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_a_pickup_is_awarded_once() -> void:
	for d in _db()["districts"]:
		var sim := _play(str(d["id"]))
		var total := 0
		var mass := 0
		for id in sim.got:
			total += int(sim.got[id])
			mass += int(sim.got[id]) * int(sim.kinds[str(id)]["mass"])
		var got_items := sim.items.filter(func(it: Dictionary) -> bool: return int(it["state"]) == MagnetSim.GOT).size()
		eq(total, got_items, "%s: every collected thing is counted exactly once" % d["id"])
		eq(sim.mass, mass, "%s: the mass is exactly the sum of what was collected" % d["id"])
		eq(sim.pulling, sim.items.filter(func(it: Dictionary) -> bool: return int(it["state"]) == MagnetSim.PULLED).size(), "%s: the in-flight count matches what's actually flying" % d["id"])
	# collecting the same item twice in one step gives nothing the second time
	var s := _street(["can"])
	s.mass = 100
	var it: Dictionary = s.items[0]
	s._collect(it)
	s._collect(it)
	eq(s.mass, 104, "a can collected twice still counts once")
	eq(int(s.got["can"]), 1, "and once in the tally")
	# the result book: the same run recorded twice is counted once
	var book := CityBook.new(_db(), {})
	var run := _play("suburbs")
	book.record("suburbs", run, 1)
	var scrap := JSON.stringify(book.s["scrap"])
	var again := book.record("suburbs", run, 1)
	ok(bool(again["repeat"]), "a second record of the same run is spotted")
	eq(JSON.stringify(book.s["scrap"]), scrap, "and adds no scrap")
	eq(int(book.s["runs"]), 1, "one run counted")


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_pulling_creates_no_physics_bodies() -> void:
	var src := ""
	for f in ["res://scripts/game/magnet_sim.gd", "res://scripts/game/street_layout.gd", "res://scripts/ui/run_screen.gd", "res://scripts/ui/city_art.gd"]:
		src += FileAccess.get_file_as_string(f)
	for w in ["RigidBody", "CharacterBody", "StaticBody", "Area2D", "PhysicsServer", "CollisionShape", ".new()\n\t\t\tadd_child"]:
		no(src.contains(w), "no %s anywhere in the run" % w)
	var sim := MagnetSim.new(_db(), _district("downtown"))
	var count := sim.item_count()
	var most := 0
	var pilot := MagnetPilot.new()
	while not sim.done:
		sim.step(pilot.steer(sim))
		most = maxi(most, sim.pulling)
	eq(sim.item_count(), count, "the list of things never grows (no spawning while pulling)")
	le(float(most), float(int(sim.tun["pull_cap"])), "at most %d things are in flight at once (%d at most)" % [int(sim.tun["pull_cap"]), most])
	gt(float(most), 3.0, "several things do fly in at once")


func test_t02_the_run_screen_keeps_a_fixed_node_count() -> void:
	Save.path_override = temp_path("nodes")
	App.reset_for_tests()
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add(main)
	for i in 120:
		if App.state == "HOME" and not App.transitioning:
			break
		await frames(1)
	App.go("run", {"district": "suburbs"})
	for i in 120:
		if App.screen_name == "run" and not App.transitioning:
			break
		await frames(1)
	var scr: Node = App.current
	await frames(2)
	var before := scr.find_children("*", "", true, false).size()
	scr.call("touch", 100.0)
	var sim: MagnetSim = scr.get("sim")
	var pilot := MagnetPilot.new()
	for i in 1500:
		sim.step(pilot.steer(sim))
	await frames(3)
	gt(float(sim.mass), 50.0, "25 seconds of pulling collected plenty (%d)" % sim.mass)
	eq(scr.find_children("*", "", true, false).size(), before, "and the screen still has exactly as many nodes (%d)" % before)
	main.queue_free()
	await frames(2)
	App.reset_for_tests()
	Save.path_override = ""


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_heavy_things_cannot_move_before_their_tier() -> void:
	var sim := _street(["bike", "screw"], [180.0, 180.0])
	sim.mass = 10
	eq(sim.tier(), 1, "a small magnet: tier 1")
	var bike: Dictionary = sim.items[0]
	var x0 := float(bike["px"])
	var y0 := float(bike["py"])
	var told := false
	var most_strain := 0.0
	for i in 90:
		sim.step(180.0)
		most_strain = maxf(most_strain, float(bike["strain"]))
		for e in sim.events:
			if str(e["type"]) == "too_heavy" and str(e["id"]) == "bike":
				told = true
	eq([float(bike["px"]), float(bike["py"])], [x0, y0], "the bike didn't move an inch")
	eq(int(bike["state"]), MagnetSim.IDLE, "and wasn't pulled")
	ok(told, "the player is told it's too heavy")
	eq(most_strain, 1.0, "it strains in place (drawn wobbling) while in reach")
	# once the magnet is tier 3 it comes
	var big := _street(["bike"], [180.0])
	big.mass = 130
	eq(big.tier(), 3, "tier 3 at 130")
	for i in 120:
		big.step(180.0)
	eq(int(big.items[0]["state"]), MagnetSim.GOT, "a tier-3 magnet pulls the bike in")
	# tiers and radius grow with mass
	var t := _street([])
	var last_r := 0.0
	for m in [0, 25, 120, 400, 2000]:
		t.mass = m
		ge(t.radius(), last_r, "the pull never shrinks as mass grows (%d)" % m)
		last_r = t.radius()
	t.mass = 24
	eq(t.tier(), 1, "24: tier 1")
	t.mass = 25
	eq(t.tier(), 2, "25: tier 2")
	t.mass = 400
	eq(t.tier(), 4, "400: tier 4")
	eq(t.next_tier_mass(), 0, "no tier after 4")


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_the_clock_freezes_on_pause() -> void:
	Save.path_override = temp_path("pause")
	App.reset_for_tests()
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add(main)
	for i in 120:
		if App.state == "HOME" and not App.transitioning:
			break
		await frames(1)
	App.go("run", {"district": "suburbs"})
	for i in 120:
		if App.screen_name == "run" and not App.transitioning:
			break
		await frames(1)
	var scr: Node = App.current
	var sim: MagnetSim = scr.get("sim")
	await frames(10)
	eq(sim.t, 0.0, "the clock waits for the first touch")
	scr.call("touch", 120.0)
	await frames(20)
	gt(sim.t, 0.1, "the clock runs once you steer")
	App.pause()
	var t0 := sim.t
	var y0 := sim.y
	await frames(30)
	eq(sim.t, t0, "paused: the clock stands still")
	eq(sim.y, y0, "and so does the magnet")
	App.resume()
	await frames(10)
	gt(sim.t, t0, "it runs again after resume")
	# the rules only move when step() is called: no hidden timers
	var src := FileAccess.get_file_as_string("res://scripts/game/magnet_sim.gd")
	for w in ["Time.", "OS.get_ticks", "create_timer"]:
		no(src.contains(w), "the run's rules don't read %s" % w)
	main.queue_free()
	await frames(2)
	App.reset_for_tests()
	Save.path_override = ""


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_every_target_is_reachable() -> void:
	for d in _db()["districts"]:
		var did := str(d["id"])
		var far := _play(did, 1.0)
		var near := _play(did, 0.35)
		ge(float(far.mass), float(int(d["target"])), "%s: a pilot looking far ahead reaches %d (got %d)" % [did, int(d["target"]), far.mass])
		ge(float(near.mass), float(int(d["target"])), "%s: a pilot looking only a little ahead reaches it too (got %d)" % [did, near.mass])
		ge(float(far.stars_for(far.mass)), 3.0, "%s: three stars are possible" % did)
		var lazy := MagnetSim.new(_db(), d)
		lazy.run_with(func(_s: MagnetSim) -> float: return 180.0)
		lt(float(lazy.mass), float(int(d["target"])), "%s: rolling straight without steering doesn't (got %d): steering matters" % [did, lazy.mass])
		if d.has("landmark"):
			eq(int(far.got.get(str(d["landmark"]), 0)), 1, "%s: the landmark can be pulled in" % did)
	ok(FileAccess.file_exists("res://tools/district_report.gd"), "the content report shows the numbers")


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_the_same_seed_replays_the_same() -> void:
	for d in _db()["districts"]:
		var a := StreetLayout.build(_db(), d)
		var b := StreetLayout.build(_db(), d)
		eq(JSON.stringify(a), JSON.stringify(b), "%s: the same street every time" % d["id"])
	var other := StreetLayout.build(_db(), _district("market"))
	ne(JSON.stringify(StreetLayout.build(_db(), _district("suburbs"))), JSON.stringify(other), "different districts are different streets")
	# the same steering, step by step, gives the same run
	var rng := RandomNumberGenerator.new()
	rng.seed = 2606
	var steering: Array = []
	for i in 5400:
		steering.append(rng.randf_range(0.0, 360.0) if i % 30 == 0 else -1.0)
	var runs: Array = []
	for k in 2:
		var sim := MagnetSim.new(_db(), _district("market"))
		var cur := 180.0
		for i in 5400:
			if float(steering[i]) >= 0.0:
				cur = float(steering[i])
			sim.step(cur)
		runs.append([sim.mass, sim.score, sim.x, sim.y, sim.sorts, sim.best_combo, JSON.stringify(sim.got)])
	eq(runs[0], runs[1], "the same steering on the same street gives exactly the same run")
	# a retry starts the very same street
	var src := FileAccess.get_file_as_string("res://scripts/ui/run_screen.gd")
	ok(src.contains('App.go("run", {"district": did}, true)'), "retry reloads the same district (same seed)")


# ---- scoring and progress --------------------------------------------------------------------------------------

func test_combos_and_sorting() -> void:
	var sim := _street(["screw", "nail", "paperclip", "screw", "nail", "cap"], [180, 180, 180, 180, 180, 180])
	sim.mass = 0
	for i in 400:
		sim.step(180.0)
	eq(sim.mass, 8, "all six collected")
	eq(sim.sorts, 1, "five steel things in a row: one sorted set")
	ge(float(sim.score), float(8 * 10 + int(sim.tun["sort_bonus"])), "the sorting bonus is in the score")
	ge(float(sim.best_combo), 2.0, "quick pickups make a combo")
	eq(sim.stars_for(sim.target() - 1), 0, "below the target: no stars")
	eq(sim.stars_for(sim.target()), 1, "at the target: one star")
	eq(sim.stars_for(int(ceil(sim.target() * 1.6))), 3, "at 1.6 x: three")


func test_the_book_districts_skins_and_sculptures() -> void:
	var book := CityBook.new(_db(), {})
	ok(book.unlocked("suburbs"), "the first district is open")
	no(book.unlocked("market"), "the second waits")
	var weak := MagnetSim.new(_db(), _district("suburbs"))
	weak.run_with(func(_s: MagnetSim) -> float: return 180.0)
	var r1 := book.record("suburbs", weak, 1)
	eq(int(r1["stars"]), 0, "a missed target: no stars")
	no(book.unlocked("market"), "still closed")
	gt(float(book.scrap("screw")), 0.0, "but the scrap still goes to the museum")
	var good := _play("suburbs")
	var r2 := book.record("suburbs", good, 2)
	ok(bool(r2["first_clear"]), "the first clear")
	eq(str(r2["opened"]), "market", "opens Market Street")
	ok(bool(r2["new_best"]), "a new best")
	eq(book.stars("suburbs"), 3, "three stars")
	# a worse run never lowers the best
	book.record("suburbs", weak, 3)
	eq(book.best_mass("suburbs"), good.mass, "the best stays")
	eq(book.stars("suburbs"), 3, "and the stars")
	# skins open with stars
	ok(book.open_skins().has("ocean"), "3 stars open the second magnet")
	no(book.set_skin("galaxy"), "galaxy is locked")
	ok(book.set_skin("ocean"), "ocean can be chosen")
	# sculptures fill from scrap
	gt(book.progress("snail"), 0.0, "the screw snail is under way")
	for d in ["market", "downtown", "harbor"]:
		book.record(d, _play(d), 10 + book.index_of(d))
	ok(book.built().has("tower"), "the bell tower is finished after Downtown")
	ok(book.built().has("whale"), "the anchor whale after the Harbor")
	eq(book.total_stars(), 12, "all twelve stars")
	eq(book.open_skins().size(), 5, "all five magnets")


func test_save_repair() -> void:
	var bad := {
		"best": {"suburbs": {"mass": 500, "score": -3, "stars": 99}, "nowhere": {"mass": 3}, "market": "x"},
		"scrap": {"screw": 12, "unobtainium": 4, "can": -2, "nail": "x", "bike": 2.0},
		"skin": "galaxy", "runs": "q", "last_run": -1,
	}
	var b := CityBook.new(_db(), bad)
	eq(b.s["best"].keys(), ["suburbs"], "unknown districts and junk are dropped")
	eq(b.best_mass("suburbs"), 500, "a good best mass is kept")
	eq(int(b.best("suburbs")["score"]), 0, "a negative score is cleared")
	eq(b.stars("suburbs"), b.stars_for(b.district("suburbs"), 500), "stars are worked out again from the mass")
	eq(b.scrap("screw"), 12, "good scrap is kept")
	eq(b.scrap("bike"), 2, "as whole numbers")
	no(b.s["scrap"].has("unobtainium"), "unknown kinds are dropped")
	no(b.s["scrap"].has("can"), "negative counts are dropped")
	no(b.s["scrap"].has("nail"), "junk is dropped")
	eq(b.s["skin"], "classic", "a locked skin falls back")
	eq(int(b.s["runs"]), 0, "a broken run count is reset")
	var fresh := CityBook.new(_db(), {"best": [], "scrap": 3})
	eq(fresh.total_stars(), 0, "a broken save is a fresh start")


func test_random_steering_stress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2690
	for d in _db()["districts"]:
		var sim := MagnetSim.new(_db(), d)
		var cur := 180.0
		while not sim.done:
			if rng.randf() < 0.05:
				cur = rng.randf_range(-200.0, 600.0)
			sim.step(cur)
			if sim.x < 0.0 or sim.x > float(sim.tun["street_w"]) or not is_finite(sim.x):
				fail("%s: the magnet left the street" % d["id"])
				break
		ok(sim.done and absf(sim.t - sim.duration()) < 0.05, "%s: a wild run lasts exactly 90 seconds" % d["id"])
		ge(float(sim.mass), 0.0, "%s: mass %d" % [d["id"], sim.mass])
