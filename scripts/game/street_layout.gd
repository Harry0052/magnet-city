class_name StreetLayout
extends RefCounted
## Builds a district's street from its seed (SpawnBudget): rows of metal
## things every `row_gap` units, each item drawn from the district's mix for
## how far along the street the row is, kept apart so nothing overlaps, plus
## the district's landmark near the end. Heavier things (tier 3 and up) stand
## by the kerbs, so steering is how you reach them. The same seed always gives the same
## street (T06), so a retry is the same run.


## Returns an Array of {"i": index, "id": item id, "x": float, "y": float}, sorted by y.
static func build(db: Dictionary, district: Dictionary) -> Array:
	var tun: Dictionary = db["tuning"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(district["seed"])
	var length := float(tun["duration"]) * float(tun["speed"]) + 500.0
	var street_w := float(tun["street_w"])
	var gap := float(tun["row_gap"])
	var items: Dictionary = {}
	for it in db["items"]:
		items[str(it["id"])] = it
	var out: Array = []
	var land := str(district.get("landmark", ""))
	var land_y := float(district.get("landmark_at", 0.0)) * length
	var y := 260.0
	while y < length - 160.0:
		var p := y / length
		# keep a clear stretch around the landmark
		if land != "" and absf(y - land_y) < 110.0:
			y += gap
			continue
		var pool: Array = []
		var total := 0.0
		for row in district["mix"]:
			if p >= float(row[2]) and p <= float(row[3]):
				pool.append(row)
				total += float(row[1])
		var n := rng.randi_range(1, 3)
		var placed: Array = []
		for k in n:
			var r := rng.randf() * total
			var pick: Array = pool[0]
			for row in pool:
				r -= float(row[1])
				if r <= 0.0:
					pick = row
					break
			var it: Dictionary = items[str(pick[0])]
			var size := float(it["size"])
			var x := 0.0
			var ok := false
			var kerb := int(it["tier"]) >= 3
			for attempt in 8:
				if kerb:
					# bikes, carts, signs and cars stand by the kerbs, not in the middle of the road
					var left := rng.randf() < 0.5
					x = rng.randf_range(20.0 + size, street_w * 0.34) if left else rng.randf_range(street_w * 0.66, street_w - 20.0 - size)
				else:
					x = rng.randf_range(24.0 + size, street_w - 24.0 - size)
				ok = true
				for q in placed:
					if absf(float(q[0]) - x) < float(q[1]) + size + 22.0:
						ok = false
				if ok:
					break
			if not ok:
				continue
			placed.append([x, size])
			out.append({"id": str(it["id"]), "x": x, "y": y + rng.randf_range(-14.0, 14.0)})
		y += gap
	if land != "":
		# the landmark stands on one side of the street (which side comes from the seed)
		out.append({"id": land, "x": street_w * (0.2 if rng.randf() < 0.5 else 0.8), "y": land_y})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for i in out.size():
		out[i]["i"] = i
	return out
