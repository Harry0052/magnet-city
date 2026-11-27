class_name MagnetSim
extends RefCounted
## One 90-second run (MagnetMotor + AttractionRadius + PickupMass +
## TierThreshold + DistrictGoals). Pure and fixed-step: step() advances 1/60 s
## with the steering target for that step, so the same street and the same
## steering always give the same run (T06).
##
## The magnet rolls up the street at a steady speed and slides left/right
## toward where the player steers. Anything within its pull radius whose tier
## is at most the magnet's tier slides in and is collected once (T01); heavier
## things strain where they stand and never move (T03). Items are plain data,
## drawn by one canvas - no physics bodies (T02) - and at most `pull_cap` are
## in flight at once. Mass raises the tier and the radius. The clock only runs
## when step() is called, so pausing the screen freezes it (T04).

const DT := 1.0 / 60.0
const IDLE := 0
const PULLED := 1
const GOT := 2

var db: Dictionary
var tun: Dictionary
var district: Dictionary
var kinds: Dictionary = {}           # id -> item
var items: Array = []                # {"i","id","x","y","state","px","py","strain"}
var t: float = 0.0
var x: float
var y: float = 0.0
var mass: int = 0
var score: int = 0
var combo: int = 0
var best_combo: int = 0
var last_pick: float = -99.0
var sort_mat: String = ""
var sort_run: int = 0
var sorts: int = 0
var got: Dictionary = {}             # item id -> count this run
var goal_hit: bool = false
var done: bool = false
var pulling: int = 0
var events: Array[Dictionary] = []
var _next: int = 0                   # first item not yet behind the magnet
var _told: Dictionary = {}           # item index -> told it's too heavy


func _init(p_db: Dictionary, p_district: Dictionary) -> void:
	db = p_db
	tun = db["tuning"]
	district = p_district
	for it in db["items"]:
		kinds[str(it["id"])] = it
	for e in StreetLayout.build(db, district):
		var d: Dictionary = e
		d["state"] = IDLE
		d["px"] = float(d["x"])
		d["py"] = float(d["y"])
		d["strain"] = 0.0
		items.append(d)
	x = float(tun["street_w"]) * 0.5


func duration() -> float:
	return float(tun["duration"])


func time_left() -> float:
	return maxf(0.0, duration() - t)


func target() -> int:
	return int(district["target"])


## The magnet's tier (1..4) from its mass.
func tier() -> int:
	var ts: Array = tun["tiers"]
	var k := 1
	for i in ts.size():
		if mass >= int(ts[i]):
			k = i + 1
	return k


## Mass needed for the next tier (0 at the top tier).
func next_tier_mass() -> int:
	var ts: Array = tun["tiers"]
	var k := tier()
	return int(ts[k]) if k < ts.size() else 0


func radius() -> float:
	return minf(float(tun["radius_max"]), float(tun["radius_base"]) + float(tun["radius_k"]) * sqrt(float(mass)))


## The magnet's drawn size (world units).
func size() -> float:
	return minf(float(tun["size_max"]), float(tun["size_base"]) + float(tun["size_k"]) * sqrt(float(mass)))


func can_pull(it: Dictionary) -> bool:
	return int(kinds[str(it["id"])]["tier"]) <= tier()


## Stars for a mass: 0 below the target, then 1-3 by the tuning's multiples.
func stars_for(m: int) -> int:
	var s := 0
	for k in tun["stars"]:
		if float(m) >= float(target()) * float(k):
			s += 1
	return s


## Advances one fixed step, steering toward world x `steer`.
func step(steer: float) -> void:
	if done:
		return
	t += DT
	var speed := float(tun["speed"])
	y += speed * DT
	var w := float(tun["street_w"])
	var s := size()
	var goal := clampf(steer, s * 0.5, w - s * 0.5)
	var lat := float(tun["lateral_speed"]) * DT
	x += clampf(goal - x, -lat, lat)
	var r := radius()
	var cap := int(tun["pull_cap"])
	# items far behind are passed
	while _next < items.size() and float(items[_next]["y"]) < y - 160.0:
		_next += 1
	for i in range(_next, items.size()):
		var it: Dictionary = items[i]
		if float(it["y"]) > y + r + 80.0:
			break
		var st := int(it["state"])
		if st == GOT:
			continue
		var kind: Dictionary = kinds[str(it["id"])]
		var dx := x - float(it["px"])
		var dy := y - float(it["py"])
		var d := sqrt(dx * dx + dy * dy)
		if st == IDLE:
			it["strain"] = maxf(0.0, float(it["strain"]) - DT * 2.0)
			if d > r + float(kind["size"]) * 0.5:
				continue
			if not can_pull(it):
				# too heavy: it strains toward the magnet but stays put (T03)
				it["strain"] = 1.0
				if not _told.has(i):
					_told[i] = true
					events.append({"type": "too_heavy", "id": str(it["id"]), "tier": int(kind["tier"])})
				continue
			if pulling >= cap:
				continue
			it["state"] = PULLED
			pulling += 1
			events.append({"type": "pull", "id": str(it["id"])})
			st = PULLED
		if st == PULLED:
			var heavy := 1.0 + float(kind["mass"]) / 120.0
			var v := (float(tun["pull_speed"]) + 900.0 * clampf(1.0 - d / maxf(r, 1.0), 0.0, 1.0)) / heavy + speed
			var stepd := v * DT
			if d <= stepd or d < s * 0.45:
				_collect(it)
			else:
				it["px"] = float(it["px"]) + dx / d * stepd
				it["py"] = float(it["py"]) + dy / d * stepd
	if not goal_hit and mass >= target():
		goal_hit = true
		events.append({"type": "goal"})
	if t >= duration() - 0.0001:
		done = true
		events.append({"type": "end"})


## Collects an item: once only (T01).
func _collect(it: Dictionary) -> void:
	if int(it["state"]) == GOT:
		return
	if int(it["state"]) == PULLED:
		pulling -= 1
	it["state"] = GOT
	var kind: Dictionary = kinds[str(it["id"])]
	var before := tier()
	var m := int(kind["mass"])
	mass += m
	var id := str(it["id"])
	got[id] = int(got.get(id, 0)) + 1
	# combos: pickups close together in time
	if t - last_pick <= float(tun["combo_secs"]):
		combo += 1
	else:
		combo = 1
	last_pick = t
	best_combo = maxi(best_combo, combo)
	var pts := m * 10 + mini(combo, 20) * 2
	# sorting: a run of the same material in a row
	var mat := str(kind["material"])
	if mat == sort_mat:
		sort_run += 1
	else:
		sort_mat = mat
		sort_run = 1
	var sorted := false
	if sort_run >= int(tun["sort_run"]):
		sort_run = 0
		sorts += 1
		pts += int(tun["sort_bonus"])
		sorted = true
	score += pts
	events.append({"type": "got", "id": id, "mass": m, "points": pts, "x": float(it["px"]), "y": float(it["py"]), "sorted": sorted, "material": mat, "combo": combo})
	if tier() > before:
		events.append({"type": "tier", "tier": tier()})


## Plays the whole run with a steering function (used by tests, the report and bots).
func run_with(steer: Callable) -> void:
	while not done:
		step(float(steer.call(self)))


## How many items are alive in memory (for T02: never more than the street's own list).
func item_count() -> int:
	return items.size()
