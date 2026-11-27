extends Screen
## A 90-second run in one district. Drag left and right anywhere on the street
## to steer; the magnet rolls on by itself. The clock starts on the first
## touch and stops whenever the game is paused (T04). The run is simulated in
## fixed 1/60 s steps, so the same steering on the same street is the same run.
## At the end, the result card says whether the target mass was reached and
## why, with the stars, and offers a retry of the very same street.

const MAX_STEPS := 4
## How much larger things are drawn than the size they count with.
const ITEM_VIS := 1.7
const MAGNET_VIS := 1.5

var book: CityBook
var did: String = ""
var district: Dictionary
var sim: MagnetSim
var steer: float = 180.0
var started: bool = false
var ended: bool = false
var run_id: int = 0
var _acc: float = 0.0
var _t: float = 0.0
var _view: View
var _meter: Meter
var _time: Label
var _score: Label
var _tier: Label
var _hint: Label
var _hint_until: float = 0.0
var _floats: Array = []          # {"text", "x", "y", "t0", "col"}
var _told: Dictionary = {}
var _pulse: float = 0.0
var _banner: String = ""
var _banner_until: float = 0.0
var _leaving: bool = false
var _coach: Coach


class View extends Control:
	var screen: Variant
	var _down: bool = false

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		clip_contents = true

	func scale_k() -> float:
		return size.x / float(screen.sim.tun["street_w"])

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_down = (event as InputEventMouseButton).pressed
			if _down:
				screen.touch((event as InputEventMouseButton).position.x / scale_k())
			accept_event()
		elif event is InputEventMouseMotion and _down:
			screen.touch((event as InputEventMouseMotion).position.x / scale_k())
			accept_event()

	func _draw() -> void:
		screen.draw_view(self)


## The mass meter: mass against the target, with the tier steps and the star marks.
class Meter extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		custom_minimum_size = Vector2(0, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		screen.draw_meter(self)


func _enter() -> void:
	book = Progress.book(Save.data)
	did = str(screen_args.get("district", ""))
	if book.district(did).is_empty() or not book.unlocked(did):
		did = str(book.districts()[0]["id"])
	district = book.district(did)
	sim = book.new_sim(did)
	steer = float(sim.tun["street_w"]) * 0.5
	run_id = int(book.s["runs"]) + 1
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	var safe := UI.safe_area(10.0, 640.0)
	add_child(safe)
	var col := UI.vbox(6)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var pause := UI.icon_button("pause", 56.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mid)
	var name_l := UI.label(str(district["name"]), 16, Pal.INK_SOFT, true)
	UI.fit(name_l)
	mid.add_child(name_l)
	_time = UI.label("1:30", 30, Pal.INK, true)
	_time.name = "TimeLabel"
	mid.add_child(_time)
	var right := UI.vbox(0)
	right.custom_minimum_size.x = 90
	top.add_child(right)
	right.add_child(UI.label("Score", 16, Pal.INK_SOFT, true))
	_score = UI.label("0", 22, Pal.INK, true)
	_score.name = "ScoreLabel"
	right.add_child(_score)
	_meter = Meter.new(self)
	_meter.name = "MassMeter"
	col.add_child(_meter)
	_tier = UI.label("", 17, Pal.INK, true)
	_tier.name = "TierLabel"
	col.add_child(_tier)
	_view = View.new(self)
	_view.name = "Street"
	col.add_child(_view)
	_hint = UI.label("Drag left and right to steer", 18, Pal.INK, true)
	_hint.name = "HintLabel"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.y = 48
	col.add_child(_hint)
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK
	add_child(_coach)
	_refresh_hud()


# ---- input and the clock ----------------------------------------------------------------------------------

func touch(world_x: float) -> void:
	if ended or _leaving:
		return
	steer = world_x
	if not started:
		started = true
		_hint.text = "Pull in anything metal!"
		_hint_until = _t + 3.0
		Audio.play("start", -4.0)


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 2.0)
	if started and not ended:
		_acc += minf(delta, 0.1)
		var n := 0
		while _acc >= MagnetSim.DT and n < MAX_STEPS and not sim.done:
			sim.step(steer)
			_acc -= MagnetSim.DT
			n += 1
		_handle_events()
		if sim.done:
			_end()
	if _hint_until > 0.0 and _t > _hint_until:
		_hint_until = 0.0
		_hint.text = "Reach %d mass before the time runs out" % sim.target() if not sim.goal_hit else "Goal reached! Keep going for more stars"
	_refresh_hud()
	_update_coach()
	_view.queue_redraw()
	_meter.queue_redraw()


func _handle_events() -> void:
	var got_any := false
	for e in sim.events:
		match str(e["type"]):
			"got":
				got_any = true
				var txt := "+%d" % int(e["mass"])
				var colr := Pal.INK
				if bool(e["sorted"]):
					txt = "Sorted %s! +%d" % [str(e["material"]), int(sim.tun["sort_bonus"])]
					colr = Pal.YELLOW_DEEP
					Audio.play("sorted", -4.0)
				_floats.append({"text": txt, "x": float(e["x"]), "y": float(e["y"]), "t0": _t, "col": colr})
				if int(e["mass"]) >= 50:
					_pulse = 1.0
					App.haptic(30)
					Audio.play("clang", -2.0)
			"too_heavy":
				var kind: Dictionary = sim.kinds[str(e["id"])]
				var k := str(e["id"])
				if not _told.has(k):
					_told[k] = true
					var need := int((sim.tun["tiers"] as Array)[int(e["tier"]) - 1])
					_say("Too heavy! %s needs tier %d (mass %d)." % [str(kind["name"]), int(e["tier"]), need])
					Audio.play("strain", -10.0)
			"tier":
				_banner = "Tier %d!" % int(e["tier"])
				_banner_until = _t + 1.6
				_pulse = 1.0
				_say(_tier_line(int(e["tier"])))
				Audio.play("tier")
				App.haptic(40)
			"goal":
				_banner = "Goal reached!"
				_banner_until = _t + 2.0
				_say("Goal reached! Keep going for more stars")
				Audio.play("goal")
	if got_any:
		Audio.play("pick", -12.0)
	sim.events.clear()


func _tier_line(t: int) -> String:
	match t:
		2:
			return "Tier 2: cans, spoons, padlocks and wrenches now!"
		3:
			return "Tier 3: bikes, carts, scooters and hydrants now!"
		4:
			return "Tier 4: road signs, lamp posts, mailboxes, cars - anything!"
	return ""


func _say(text: String) -> void:
	_hint.text = text
	_hint_until = _t + 3.0


func _refresh_hud() -> void:
	var left := sim.time_left()
	var secs := int(ceil(left - 0.0001))
	_time.text = "%d:%02d" % [secs / 60, secs % 60]
	_time.add_theme_color_override("font_color", Pal.CORAL_DEEP if left < 10.0 and started else Pal.INK)
	_score.text = str(sim.score)
	var nt := sim.next_tier_mass()
	_tier.text = "Tier %d   ·   mass %d of %d%s" % [sim.tier(), sim.mass, sim.target(), ("   ·   tier %d at %d" % [sim.tier() + 1, nt]) if nt > 0 else ""]


func _update_coach() -> void:
	if App.state != "TUTORIAL" or started or ended or _view.size.y < 10.0:
		_coach.hide_hint()
		return
	var r := _view.get_global_rect()
	var at := Vector2(r.get_center().x - 60.0, r.end.y - 60.0)
	_coach.gap = 80.0
	_coach.path_to = at + Vector2(120.0, 0)
	_coach.show_hint("Drag left and right to steer", at, "path", "above")


# ---- the end ------------------------------------------------------------------------------------------------

func _end() -> void:
	if ended:
		return
	ended = true
	var res := book.record(did, sim, run_id)
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
	Save.flush()
	App.set_state("RESULTS")
	var reached := sim.mass >= sim.target()
	Audio.play("win" if reached else "timeup")
	await get_tree().create_timer(0.2 if App.reduced_motion() else 0.8).timeout
	if not is_inside_tree():
		return
	var m := KitModal.new("Goal reached!" if reached else "Time's up", false, 370.0)
	m.name = "ResultModal"
	var stars := StarRow.new(int(res["stars"]))
	stars.name = "Stars"
	m.add(stars)
	var why := "Mass %d - the target was %d." % [sim.mass, sim.target()]
	if not reached:
		why = "Mass %d, short of the %d target by %d. Same street next time: steer for the heavy things by the kerbs." % [sim.mass, sim.target(), sim.target() - sim.mass]
	var l := UI.body(why, 18, Pal.INK)
	l.name = "ResultLine"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add(l)
	var extra := "Score %d   ·   best combo %d   ·   sorted sets %d" % [sim.score, sim.best_combo, sim.sorts]
	var ex := UI.body(extra, 16, Pal.INK_SOFT)
	ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add(ex)
	if bool(res["new_best"]):
		m.add(UI.label("New best mass!", 18, Pal.BLUE, true))
	if str(res["opened"]) != "":
		m.add(UI.label("New district: %s!" % str(book.district(str(res["opened"]))["name"]), 18, Pal.CORAL_DEEP, true))
	for k in res["skins"]:
		for sk in book.skins():
			if str(sk["id"]) == str(k):
				m.add(UI.label("New magnet: %s!" % str(sk["name"]), 18, Pal.BLUE, true))
	for k in res["sculptures"]:
		for sc in book.sculptures():
			if str(sc["id"]) == str(k):
				m.add(UI.label("Sculpture finished: %s!" % str(sc["name"]), 18, Pal.BLUE, true))
	var next := book.next_id(did)
	if reached and next != "" and book.unlocked(next):
		m.add_button("Next district", "primary", "next", Callable(), "play")
	m.add_button("Retry", "primary" if not reached else "secondary", "retry", Callable(), "undo")
	m.add_button("Districts", "ghost", "districts", Callable(), "grid")
	App.push_modal(m)
	var choice: String = await m.closed
	if not is_inside_tree():
		return
	_leaving = true
	match choice:
		"next":
			App.go("run", {"district": next}, true)
		"retry":
			App.go("run", {"district": did}, true)
		_:
			App.go("districts", {})


class StarRow extends Control:
	var n: int

	func _init(p: int) -> void:
		n = p
		custom_minimum_size = Vector2(200, 64)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 3:
			var c := Vector2(size.x * 0.5 + (i - 1) * 56.0, size.y * 0.5)
			if i < n:
				Draw.star(self, c, 24.0, Pal.YELLOW_DEEP)
				Draw.star(self, c, 19.0, Pal.YELLOW)
			else:
				Draw.star(self, c, 24.0, Color(0.12, 0.2, 0.27, 0.18))


func restart_run() -> void:
	if _leaving:
		return
	if started and not ended and sim.t > 3.0:
		var yes: bool = await App.confirm("Restart?", "This run's mass won't count. It's the same street again.", "Restart", "Keep going")
		if not yes or not is_inside_tree():
			return
	_leaving = true
	App.go("run", {"district": did}, true)


func leave_to_districts() -> void:
	if _leaving:
		return
	_leaving = true
	App.go("districts", {})


func on_back() -> bool:
	if not ended:
		App.pause()
	return true


# ---- drawing ------------------------------------------------------------------------------------------------

func draw_view(ci: Control) -> void:
	var k: float = ci.call("scale_k")
	var view := Rect2(Vector2.ZERO, ci.size)
	# the magnet sits about three quarters down the view
	var mag_screen_y := ci.size.y * 0.76
	var cam_y := sim.y - (ci.size.y - mag_screen_y) / k
	CityArt.street(ci, view, k, cam_y, float(sim.tun["street_w"]), district, _t)
	var to_screen := func(wx: float, wy: float) -> Vector2: return Vector2(wx * k, ci.size.y - (wy - cam_y) * k)
	var mc: Vector2 = to_screen.call(sim.x, sim.y)
	var calm := App.reduced_motion()
	# the pull: a soft dashed ring
	var r := sim.radius() * k
	for i in 24:
		var a0 := TAU * i / 24.0 + (0.0 if calm else _t * 0.4)
		Draw.arc(ci, mc, r, a0, a0 + TAU / 48.0, Draw.alpha(Pal.BLUE, 0.45), 2.5)
	var top_y := cam_y + ci.size.y / k + 60.0
	for i in range(maxi(0, sim._next - 2), sim.items.size()):
		var it: Dictionary = sim.items[i]
		if float(it["py"]) > top_y:
			break
		var st := int(it["state"])
		if st == MagnetSim.GOT:
			continue
		var kind: Dictionary = sim.kinds[str(it["id"])]
		var p: Vector2 = to_screen.call(float(it["px"]), float(it["py"]))
		if st == MagnetSim.PULLED:
			# a magnetic trail back to where it was
			var o: Vector2 = to_screen.call(float(it["x"]), float(it["y"]))
			Draw.dashed_line(ci, p, p.lerp(o, 0.35), Draw.alpha(Pal.BLUE, 0.5), 2.0, 5.0, 4.0)
			Draw.dashed_line(ci, p, mc, Draw.alpha(Pal.YELLOW_DEEP, 0.35), 2.0, 4.0, 6.0)
		var strain := float(it["strain"])
		var jig := Vector2.ZERO if calm else Vector2(sin(_t * 40.0 + i) * 2.0 * strain, 0)
		# drawn a little larger than they count, so small things read on a phone; in flight they shrink into the magnet
		var vis := k * ITEM_VIS
		if st == MagnetSim.PULLED:
			vis *= clampf(p.distance_to(mc) / (sim.size() * k * 1.6), 0.35, 1.0)
		CityArt.item(ci, kind, p + jig, vis)
		if strain > 0.0 and not sim.can_pull(it):
			CityArt.tier_badge(ci, p + Vector2(float(kind["size"]) * vis * 0.8, -float(kind["size"]) * vis * 0.8), int(kind["tier"]), 11.0)
	CityArt.magnet(ci, mc, sim.size() * k * MAGNET_VIS, book.skin(), _t, 0.0 if calm else _pulse)
	# floating points
	var keep: Array = []
	for f in _floats:
		var age := _t - float(f["t0"])
		if age > 0.9:
			continue
		keep.append(f)
		var fp: Vector2 = to_screen.call(float(f["x"]), float(f["y"])) + Vector2(0, -age * 50.0)
		if UI.font_display != null:
			Draw.text(ci, UI.font_display, fp, str(f["text"]), 18, Draw.alpha(f["col"], 1.0 - age / 0.9), 4, Draw.alpha(Pal.WHITE, 1.0 - age / 0.9))
	_floats = keep
	# the banner
	if _banner_until > _t and UI.font_display != null:
		var a := clampf((_banner_until - _t) * 2.0, 0.0, 1.0)
		var bc := Vector2(ci.size.x * 0.5, ci.size.y * 0.3)
		Draw.rounded_rect(ci, Rect2(bc - Vector2(120, 28), Vector2(240, 56)), Draw.alpha(Pal.WHITE, 0.9 * a), 28.0)
		Draw.text(ci, UI.font_display, bc, _banner, 28, Draw.alpha(Pal.BLUE_DEEP, a))
	if not started and UI.font_display != null:
		Draw.rounded_rect(ci, Rect2(Vector2(ci.size.x * 0.5 - 130, ci.size.y * 0.32), Vector2(260, 64)), Draw.alpha(Pal.WHITE, 0.92), 18.0)
		Draw.text(ci, UI.font_display, Vector2(ci.size.x * 0.5, ci.size.y * 0.32 + 22), "Touch to start", 24, Pal.BLUE_DEEP)
		Draw.text(ci, UI.font_display, Vector2(ci.size.x * 0.5, ci.size.y * 0.32 + 46), "the clock waits for you", 16, Pal.INK_SOFT)


func draw_meter(ci: Control) -> void:
	var top := float(sim.target()) * float((sim.tun["stars"] as Array)[2]) * 1.08
	var r := Rect2(Vector2(0, 8), Vector2(ci.size.x, ci.size.y - 12))
	Draw.rounded_rect(ci, r, Pal.WHITE, r.size.y * 0.5)
	var f := clampf(float(sim.mass) / top, 0.0, 1.0)
	if f > 0.0:
		Draw.rounded_rect(ci, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * f), r.size.y)), Pal.TIER.get(sim.tier(), Pal.BLUE), r.size.y * 0.5)
	# star marks: the target and the two above it
	var ks: Array = sim.tun["stars"]
	for i in ks.size():
		var x := r.position.x + r.size.x * float(sim.target()) * float(ks[i]) / top
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Pal.INK, 2.0)
		Draw.star(ci, Vector2(x, r.position.y - 1.0), 7.0, Pal.YELLOW_DEEP if sim.mass >= int(float(sim.target()) * float(ks[i])) else Pal.INK_SOFT)
