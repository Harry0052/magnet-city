extends SceneTree
## Content report (T05): plays every district for the full 90 seconds by the
## game's own rules with a simple steering pilot, at two skill levels, and
## checks:
##  - a pilot that looks far ahead reaches the target (and how many stars);
##  - a pilot that only looks a little way ahead also reaches it;
##  - rolling straight up the middle without steering doesn't (steering matters);
##  - the magnet reaches every tier the district needs, and the landmark can be pulled;
##  - nothing is ever collected twice and the item list never grows (T01, T02);
##  - the same street and steering replay identically (T06).
##   godot --headless --path . --script res://tools/district_report.gd
## Writes docs/district_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var db := GameData.db()
	var ok := true
	_say("Magnet City content report: %d districts, %d kinds of metal thing, %.0f-second runs." % [(db["districts"] as Array).size(), (db["items"] as Array).size(), float(db["tuning"]["duration"])])
	_say("")
	for d in db["districts"]:
		var problems: PackedStringArray = []
		var careful := _play(db, d, 1.0)
		var casual := _play(db, d, 0.35)
		var lazy := MagnetSim.new(db, d)
		lazy.run_with(func(_s: MagnetSim) -> float: return float(db["tuning"]["street_w"]) * 0.5)
		var target := int(d["target"])
		var avail := 0
		var tiers := {}
		var probe := MagnetSim.new(db, d)
		for it in probe.items:
			avail += int(probe.kinds[str(it["id"])]["mass"])
			tiers[int(probe.kinds[str(it["id"])]["tier"])] = true
		if careful.mass < target:
			problems.append("the far-looking pilot only reaches %d of %d" % [careful.mass, target])
		if casual.mass < target:
			problems.append("the near-looking pilot only reaches %d of %d" % [casual.mass, target])
		var max_tier := 1
		for k in tiers:
			max_tier = maxi(max_tier, int(k))
		if lazy.mass >= target:
			problems.append("rolling straight up the middle without steering already reaches the target (%d)" % lazy.mass)
		if careful.tier() < max_tier:
			problems.append("the magnet never reaches tier %d, which this street needs" % max_tier)
		var land := str(d.get("landmark", ""))
		if land != "" and int(careful.got.get(land, 0)) != 1:
			problems.append("the landmark (%s) wasn't pulled in" % land)
		# T01/T02: collected once each; the list never grows
		var collected := 0
		for id in careful.got:
			collected += int(careful.got[id])
		var got_state := careful.items.filter(func(it: Dictionary) -> bool: return int(it["state"]) == MagnetSim.GOT).size()
		if collected != got_state or careful.item_count() != probe.item_count():
			problems.append("pickups were counted more than once or items were added")
		# T06: the same run again
		var again := _play(db, d, 1.0)
		if again.mass != careful.mass or again.score != careful.score or again.x != careful.x:
			problems.append("the same street and steering didn't replay identically")
		if not problems.is_empty():
			ok = false
		_say("  %-13s target %4d  on the street %5d  far-looking pilot %4d (%d stars, tier %d)  near-looking pilot %4d (%d stars)  no steering %4d  %d items  %s%s" % [str(d["name"]), target, avail, careful.mass, careful.stars_for(careful.mass), careful.tier(),
			casual.mass, casual.stars_for(casual.mass), lazy.mass, probe.item_count(), "OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
	_say("")
	_say("RESULT: %s" % ("every district's target is reachable by two steering pilots but not without steering, every tier and landmark can be pulled, and runs replay identically" if ok else "content needs work"))
	var file := FileAccess.open("res://docs/district_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_out) + "\n")
	file.close()
	quit(0 if ok else 1)


func _play(db: Dictionary, d: Dictionary, skill: float) -> MagnetSim:
	var sim := MagnetSim.new(db, d)
	var pilot := MagnetPilot.new(skill)
	sim.run_with(pilot.steer)
	return sim


func _say(line: String) -> void:
	_out.append(line)
	print(line)
