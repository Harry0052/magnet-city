class_name CityBook
extends RefCounted
## The player's progress (ScrapSave): for each district the best mass, best
## score and stars; every piece of scrap ever collected, by kind, which
## builds the museum's sculptures; the magnet skins (opened by stars) and the
## one in use. Districts open in order when the one before reaches its target.
## Recording a finished run is idempotent per run id, so a result can never be
## counted twice (T01). `s` is the "city" dictionary in the save, edited in place.

var db: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	repair()


func districts() -> Array:
	return db["districts"]


func district(did: String) -> Dictionary:
	for d in districts():
		if str(d["id"]) == did:
			return d
	return {}


func index_of(did: String) -> int:
	for i in districts().size():
		if str(districts()[i]["id"]) == did:
			return i
	return -1


func next_id(did: String) -> String:
	var i := index_of(did)
	return str(districts()[i + 1]["id"]) if i >= 0 and i + 1 < districts().size() else ""


func unlocked(did: String) -> bool:
	var i := index_of(did)
	return i == 0 or (i > 0 and best_mass(str(districts()[i - 1]["id"])) >= int(districts()[i - 1]["target"]))


func best(did: String) -> Dictionary:
	return s["best"].get(did, {})


func best_mass(did: String) -> int:
	return int(best(did).get("mass", 0))


func stars(did: String) -> int:
	return int(best(did).get("stars", 0))


func total_stars() -> int:
	var n := 0
	for d in districts():
		n += stars(str(d["id"]))
	return n


func new_sim(did: String) -> MagnetSim:
	return MagnetSim.new(db, district(did))


## Records a finished run. Returns {"stars", "new_best", "first_clear", "opened", "skins", "sculptures"}.
## The same run id recorded twice changes nothing the second time.
func record(did: String, sim: MagnetSim, run_id: int) -> Dictionary:
	var out := {"stars": sim.stars_for(sim.mass), "new_best": false, "first_clear": false, "opened": "", "skins": [], "sculptures": [], "repeat": false}
	if int(s["last_run"]) == run_id:
		out["repeat"] = true
		return out
	s["last_run"] = run_id
	var skins_before := open_skins()
	var sc_before := built()
	var was_open := next_id(did) != "" and unlocked(next_id(did))
	var b := best(did)
	var cleared_before := best_mass(did) >= int(district(did)["target"])
	if sim.mass > best_mass(did) or sim.score > int(b.get("score", 0)):
		out["new_best"] = sim.mass > best_mass(did)
		s["best"][did] = {"mass": maxi(sim.mass, best_mass(did)), "score": maxi(sim.score, int(b.get("score", 0))), "stars": maxi(sim.stars_for(sim.mass), stars(did))}
	out["first_clear"] = not cleared_before and sim.mass >= int(district(did)["target"])
	# every piece of scrap goes to the museum, cleared or not
	for id in sim.got:
		s["scrap"][id] = int(s["scrap"].get(id, 0)) + int(sim.got[id])
	s["runs"] = int(s["runs"]) + 1
	if next_id(did) != "" and not was_open and unlocked(next_id(did)):
		out["opened"] = next_id(did)
	for k in open_skins():
		if not skins_before.has(k):
			(out["skins"] as Array).append(k)
	for k in built():
		if not sc_before.has(k):
			(out["sculptures"] as Array).append(k)
	events.append({"type": "recorded", "district": did})
	return out


# ---- skins and sculptures ---------------------------------------------------------------------

func skins() -> Array:
	return db["skins"]


func open_skins() -> Array:
	return skins().filter(func(k: Dictionary) -> bool: return total_stars() >= int(k["stars"])).map(func(k: Dictionary) -> String: return str(k["id"]))


func skin() -> Dictionary:
	for k in skins():
		if str(k["id"]) == str(s["skin"]):
			return k
	return skins()[0]


func set_skin(kid: String) -> bool:
	if not open_skins().has(kid):
		return false
	s["skin"] = kid
	return true


func sculptures() -> Array:
	return db["sculptures"]


## 0..1 of the scrap a sculpture needs.
func progress(sid: String) -> float:
	for sc in sculptures():
		if str(sc["id"]) == sid:
			var have := 0.0
			var need := 0.0
			for id in sc["needs"]:
				need += float(sc["needs"][id])
				have += minf(float(s["scrap"].get(id, 0)), float(sc["needs"][id]))
			return have / need if need > 0.0 else 0.0
	return 0.0


func built() -> Array:
	return sculptures().filter(func(sc: Dictionary) -> bool: return progress(str(sc["id"])) >= 1.0).map(func(sc: Dictionary) -> String: return str(sc["id"]))


func scrap(id: String) -> int:
	return int(s["scrap"].get(id, 0))


# ---- repair ------------------------------------------------------------------------------------

func repair() -> void:
	for key in ["best", "scrap"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	var kinds := {}
	for it in db["items"]:
		kinds[str(it["id"])] = true
	for id in (s["scrap"] as Dictionary).keys():
		var v: Variant = s["scrap"][id]
		if not kinds.has(str(id)) or not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or float(v) < 0.0:
			s["scrap"].erase(id)
		else:
			s["scrap"][id] = int(v)
	for did in (s["best"] as Dictionary).keys():
		var b: Variant = s["best"][did]
		var d := district(str(did))
		if d.is_empty() or typeof(b) != TYPE_DICTIONARY:
			s["best"].erase(did)
			continue
		var m := _num(b.get("mass"))
		var sc := _num(b.get("score"))
		(b as Dictionary).clear()
		b["mass"] = m
		b["score"] = sc
		# stars are worked out again from the best mass
		b["stars"] = stars_for(d, m)
	for key in ["runs", "last_run"]:
		s[key] = _num(s.get(key))
	if typeof(s.get("skin")) != TYPE_STRING or not open_skins().has(str(s["skin"])):
		s["skin"] = str(skins()[0]["id"])


## Stars for a mass in a district: 0 below the target, then 1-3 by the tuning's multiples.
func stars_for(d: Dictionary, m: int) -> int:
	var n := 0
	for k in db["tuning"]["stars"]:
		if m > 0 and float(m) >= float(d["target"]) * float(k):
			n += 1
	return n


static func _num(v: Variant) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) and float(v) >= 0.0:
		return int(v)
	return 0
