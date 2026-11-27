class_name MagnetPilot
extends RefCounted
## A simple steering policy, standing in for a player: it heads for the
## best-looking thing ahead that the magnet can pull (heavier and closer is
## better), and drifts back to the middle when nothing is in reach. The
## content report uses it to check every district's target is reachable
## (T05); tests and bots use it to play whole runs. `skill` (0..1) makes it
## look less far ahead and steer later, like a more casual player.

var skill: float = 1.0


func _init(p_skill: float = 1.0) -> void:
	skill = p_skill


func steer(sim: MagnetSim) -> float:
	var best := -1.0
	var aim := float(sim.tun["street_w"]) * 0.5
	var look := 240.0 + 160.0 * skill
	var r := sim.radius()
	for i in range(maxi(0, sim._next), sim.items.size()):
		var it: Dictionary = sim.items[i]
		var dy := float(it["y"]) - sim.y
		if dy > look:
			break
		if dy < -r * 0.5 or int(it["state"]) != MagnetSim.IDLE or not sim.can_pull(it):
			continue
		var m := float(sim.kinds[str(it["id"])]["mass"])
		var dx := absf(float(it["x"]) - sim.x)
		# can the magnet get across in time?
		var time_to := maxf(0.05, (dy + r) / float(sim.tun["speed"]))
		if dx - r > float(sim.tun["lateral_speed"]) * time_to * (0.5 + 0.5 * skill):
			continue
		var value := m / (1.0 + dx / 140.0 + maxf(0.0, dy) / 260.0)
		if value > best:
			best = value
			aim = float(it["x"])
	return aim
