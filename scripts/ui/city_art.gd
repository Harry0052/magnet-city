class_name CityArt
extends RefCounted
## The toy city, drawn in code: the street seen from above (road, kerbs,
## sidewalks, crossings, toy-block buildings at the edges), every metal thing
## as a small glossy icon with a soft shadow, the horseshoe magnet in its skin,
## and the scrap sculptures. Item drawings are in their own units (an item of
## `size` s fits in a circle of radius s); callers place and scale them.

const MAT := {"steel": Color("AEBCC7"), "tin": Color("E3E7EA"), "brass": Color("E4B860")}


## The street between world y0 and y1, drawn into `view` (world x 0..street_w maps to 0..view width).
static func street(ci: CanvasItem, view: Rect2, scale: float, cam_y: float, street_w: float, district: Dictionary, t: float) -> void:
	var ground := Color(str(district.get("ground", "9CCB8E")))
	ci.draw_rect(view, ground)
	var walk := 62.0
	var wx := func(x: float) -> float: return view.position.x + x * scale
	# sidewalks and the road
	ci.draw_rect(Rect2(wx.call(14.0), view.position.y, (street_w - 28.0) * scale, view.size.y), Pal.SIDEWALK)
	ci.draw_rect(Rect2(wx.call(walk), view.position.y, (street_w - walk * 2.0) * scale, view.size.y), Pal.ROAD)
	for side in [walk, street_w - walk]:
		ci.draw_rect(Rect2(wx.call(side) - 3.0 * scale, view.position.y, 6.0 * scale, view.size.y), Pal.KERB)
	# world y runs up the screen: screen y = bottom - (world y - cam_y) * scale
	var bottom := view.end.y
	var y0 := cam_y - 40.0
	var y1 := cam_y + view.size.y / scale + 40.0
	var sy := func(y: float) -> float: return bottom - (y - cam_y) * scale
	# sidewalk slabs
	var slab := 48.0
	var k := floorf(y0 / slab) * slab
	while k < y1:
		var yy: float = sy.call(k)
		ci.draw_line(Vector2(wx.call(14.0), yy), Vector2(wx.call(walk - 3.0), yy), Color(0, 0, 0, 0.07), 1.0)
		ci.draw_line(Vector2(wx.call(street_w - walk + 3.0), yy), Vector2(wx.call(street_w - 14.0), yy), Color(0, 0, 0, 0.07), 1.0)
		k += slab
	# the centre line
	var dash := 60.0
	k = floorf(y0 / dash) * dash
	while k < y1:
		ci.draw_line(Vector2(wx.call(street_w * 0.5), sy.call(k)), Vector2(wx.call(street_w * 0.5), sy.call(k + dash * 0.5)), Pal.ROAD_LINE, 4.0 * scale)
		k += dash
	# zebra crossings every 900 units
	var cross := 900.0
	k = floorf(y0 / cross) * cross
	while k < y1:
		if k > 0.0:
			for i in 7:
				var x := walk + 12.0 + i * (street_w - walk * 2.0 - 24.0) / 7.0
				ci.draw_rect(Rect2(wx.call(x), sy.call(k + 30.0), 18.0 * scale, 30.0 * scale), Draw.alpha(Pal.ROAD_LINE, 0.85))
		k += cross
	# toy-block buildings at the very edges
	var blocks: Array = district.get("blocks", ["F6C7A5"])
	var bl := 110.0
	k = floorf(y0 / bl) * bl
	while k < y1:
		var n := int(absf(k / bl))
		for side in 2:
			var col := Color(str(blocks[(n + side) % blocks.size()]))
			var x := 0.0 if side == 0 else street_w - 14.0
			var r := Rect2(wx.call(x), sy.call(k + bl - 6.0), 14.0 * scale, (bl - 10.0) * scale)
			ci.draw_rect(r, col)
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0 * scale)), col.lightened(0.25))
		k += bl


## A metal thing (kind = its item dict), centred at c, `s` pixels per item unit.
static func item(ci: CanvasItem, kind: Dictionary, c: Vector2, s: float, rot: float = 0.0, shadow: bool = true) -> void:
	var id := str(kind["id"])
	var r := float(kind["size"]) * s
	var mat: Color = MAT.get(str(kind["material"]), Pal.STEEL)
	if shadow:
		Draw.ellipse(ci, c + Vector2(r * 0.18, r * 0.3), Vector2(r * 0.95, r * 0.55), Pal.SHADOW, 18)
	ci.draw_set_transform(c, rot, Vector2(s, s))
	var z := float(kind["size"])
	var dark := mat.darkened(0.35)
	var lw := maxf(1.5, z * 0.12)
	match id:
		"paperclip":
			Draw.rounded_outline(ci, Rect2(-z * 0.35, -z * 0.85, z * 0.7, z * 1.7), mat.darkened(0.15), z * 0.35, lw * 1.2)
			ci.draw_line(Vector2(-z * 0.1, -z * 0.5), Vector2(-z * 0.1, z * 0.5), mat.darkened(0.15), lw * 1.2, true)
		"screw":
			ci.draw_rect(Rect2(-z * 0.18, -z * 0.2, z * 0.36, z * 1.05), mat.darkened(0.1))
			for i in 4:
				ci.draw_line(Vector2(-z * 0.22, -z * 0.05 + i * z * 0.22), Vector2(z * 0.22, z * 0.05 + i * z * 0.22), dark, lw * 0.6, true)
			Draw.regular_polygon(ci, Vector2(0, -z * 0.45), z * 0.5, 6, mat)
			ci.draw_line(Vector2(-z * 0.3, -z * 0.45), Vector2(z * 0.3, -z * 0.45), dark, lw, true)
		"cap":
			Draw.regular_polygon(ci, Vector2.ZERO, z * 0.95, 14, mat.darkened(0.12))
			ci.draw_circle(Vector2.ZERO, z * 0.72, Pal.CORAL)
			ci.draw_circle(Vector2(-z * 0.2, -z * 0.2), z * 0.2, Color(1, 1, 1, 0.35))
		"nail":
			ci.draw_line(Vector2(0, -z * 0.8), Vector2(0, z * 0.9), mat.darkened(0.15), lw * 1.4, true)
			Draw.ellipse(ci, Vector2(0, -z * 0.8), Vector2(z * 0.4, z * 0.16), mat, 12)
		"can":
			Draw.rounded_rect(ci, Rect2(-z * 0.55, -z * 0.8, z * 1.1, z * 1.6), Color("D9534A"), z * 0.25)
			ci.draw_rect(Rect2(-z * 0.55, -z * 0.15, z * 1.1, z * 0.35), Color("FFFFFF"))
			Draw.ellipse(ci, Vector2(0, -z * 0.8), Vector2(z * 0.55, z * 0.2), mat, 16)
			ci.draw_line(Vector2(-z * 0.4, -z * 0.55), Vector2(-z * 0.4, z * 0.55), Color(1, 1, 1, 0.35), lw, true)
		"spoon":
			Draw.ellipse(ci, Vector2(0, -z * 0.45), Vector2(z * 0.42, z * 0.55), mat, 16)
			Draw.ellipse(ci, Vector2(-z * 0.1, -z * 0.55), Vector2(z * 0.15, z * 0.25), Color(1, 1, 1, 0.45), 10)
			Draw.capsule(ci, Vector2(0, 0), Vector2(0, z * 0.95), lw * 1.3, mat.darkened(0.08))
		"padlock":
			Draw.arc(ci, Vector2(0, -z * 0.2), z * 0.42, PI, TAU, mat.darkened(0.15), lw * 1.6)
			Draw.rounded_rect(ci, Rect2(-z * 0.7, -z * 0.25, z * 1.4, z * 1.05), mat, z * 0.2)
			ci.draw_circle(Vector2(0, z * 0.18), z * 0.15, dark)
			ci.draw_rect(Rect2(-z * 0.05, z * 0.2, z * 0.1, z * 0.3), dark)
		"wrench":
			Draw.capsule(ci, Vector2(0, -z * 0.45), Vector2(0, z * 0.85), lw * 2.0, mat)
			ci.draw_circle(Vector2(0, -z * 0.6), z * 0.42, mat)
			ci.draw_rect(Rect2(-z * 0.14, -z * 1.05, z * 0.28, z * 0.5), Pal.ROAD)
			ci.draw_circle(Vector2(0, z * 0.85), z * 0.22, mat.darkened(0.12))
		"bike":
			for wx in [-0.55, 0.55]:
				Draw.ring(ci, Vector2(wx * z, z * 0.15), z * 0.36, Color("33414D"), lw * 1.2)
			var f := Color("3F7FB0")
			ci.draw_line(Vector2(-z * 0.55, z * 0.15), Vector2(-z * 0.05, -z * 0.25), f, lw * 1.4, true)
			ci.draw_line(Vector2(-z * 0.05, -z * 0.25), Vector2(z * 0.4, -z * 0.25), f, lw * 1.4, true)
			ci.draw_line(Vector2(z * 0.4, -z * 0.25), Vector2(z * 0.55, z * 0.15), f, lw * 1.4, true)
			ci.draw_line(Vector2(-z * 0.05, -z * 0.25), Vector2(z * 0.05, z * 0.15), f, lw * 1.4, true)
			ci.draw_line(Vector2(z * 0.35, -z * 0.45), Vector2(z * 0.55, -z * 0.5), mat.darkened(0.2), lw * 1.2, true)
			Draw.ellipse(ci, Vector2(-z * 0.12, -z * 0.36), Vector2(z * 0.16, z * 0.07), Color("33414D"), 10)
		"hydrant":
			Draw.rounded_rect(ci, Rect2(-z * 0.45, -z * 0.55, z * 0.9, z * 1.4), Pal.CORAL, z * 0.2)
			Draw.ellipse(ci, Vector2(0, -z * 0.6), Vector2(z * 0.5, z * 0.35), Pal.CORAL.lightened(0.15), 14)
			for sx in [-1.0, 1.0]:
				ci.draw_circle(Vector2(sx * z * 0.55, 0), z * 0.2, mat)
			ci.draw_rect(Rect2(-z * 0.6, z * 0.75, z * 1.2, z * 0.2), mat.darkened(0.1))
		"cart":
			Draw.rounded_rect(ci, Rect2(-z * 0.7, -z * 0.6, z * 1.4, z * 1.0), mat.lightened(0.1), z * 0.1)
			for i in 4:
				var gx := -z * 0.7 + (i + 1) * z * 0.28
				ci.draw_line(Vector2(gx, -z * 0.6), Vector2(gx, z * 0.4), dark, lw * 0.6, true)
			for i in 2:
				var gy := -z * 0.6 + (i + 1) * z * 0.33
				ci.draw_line(Vector2(-z * 0.7, gy), Vector2(z * 0.7, gy), dark, lw * 0.6, true)
			ci.draw_line(Vector2(z * 0.7, -z * 0.6), Vector2(z * 0.95, -z * 0.85), Pal.CORAL, lw * 1.3, true)
			for wx in [-0.5, 0.5]:
				ci.draw_circle(Vector2(wx * z, z * 0.6), z * 0.14, Color("33414D"))
		"scooter":
			Draw.rounded_rect(ci, Rect2(-z * 0.7, z * 0.1, z * 1.4, z * 0.22), Color("4FB79A"), z * 0.1)
			ci.draw_line(Vector2(z * 0.55, z * 0.2), Vector2(z * 0.4, -z * 0.75), mat.darkened(0.2), lw * 1.3, true)
			ci.draw_line(Vector2(z * 0.15, -z * 0.78), Vector2(z * 0.65, -z * 0.72), Color("33414D"), lw * 1.4, true)
			for wx in [-0.62, 0.62]:
				ci.draw_circle(Vector2(wx * z, z * 0.42), z * 0.18, Color("33414D"))
		"sign":
			ci.draw_rect(Rect2(-z * 0.06, -z * 0.1, z * 0.12, z * 1.0), mat.darkened(0.15))
			var d := PackedVector2Array([Vector2(0, -z * 0.95), Vector2(z * 0.55, -z * 0.4), Vector2(0, z * 0.15), Vector2(-z * 0.55, -z * 0.4)])
			ci.draw_colored_polygon(d, Pal.YELLOW)
			d.append(d[0])
			ci.draw_polyline(d, Color("33414D"), lw, true)
			ci.draw_line(Vector2(-z * 0.18, -z * 0.28), Vector2(z * 0.18, -z * 0.52), Color("33414D"), lw * 1.1, true)
		"mailbox":
			ci.draw_rect(Rect2(-z * 0.08, z * 0.2, z * 0.16, z * 0.75), mat.darkened(0.2))
			Draw.rounded_rect(ci, Rect2(-z * 0.62, -z * 0.7, z * 1.24, z * 0.95), Color("3F7FB0"), z * 0.4)
			ci.draw_rect(Rect2(-z * 0.35, -z * 0.25, z * 0.7, z * 0.08), Color("27465C"))
			ci.draw_rect(Rect2(z * 0.62, -z * 0.6, z * 0.12, z * 0.4), Pal.CORAL)
		"lamp":
			ci.draw_rect(Rect2(-z * 0.07, -z * 0.7, z * 0.14, z * 1.6), mat.darkened(0.25))
			ci.draw_line(Vector2(0, -z * 0.7), Vector2(z * 0.4, -z * 0.85), mat.darkened(0.25), lw, true)
			Draw.ellipse(ci, Vector2(z * 0.45, -z * 0.8), Vector2(z * 0.25, z * 0.15), Pal.YELLOW, 12)
			Draw.ellipse(ci, Vector2(0, z * 0.9), Vector2(z * 0.25, z * 0.1), mat.darkened(0.3), 12)
		"car":
			Draw.rounded_rect(ci, Rect2(-z * 0.5, -z * 0.92, z * 1.0, z * 1.84), Pal.CORAL, z * 0.28)
			Draw.rounded_rect(ci, Rect2(-z * 0.38, -z * 0.5, z * 0.76, z * 0.38), Color("BFE3F2"), z * 0.08)
			Draw.rounded_rect(ci, Rect2(-z * 0.38, z * 0.25, z * 0.76, z * 0.3), Color("BFE3F2"), z * 0.08)
			for wy in [-0.6, 0.6]:
				for wx in [-0.55, 0.55]:
					ci.draw_rect(Rect2(wx * z - z * 0.08, wy * z - z * 0.16, z * 0.16, z * 0.32), Color("33414D"))
			ci.draw_line(Vector2(-z * 0.3, -z * 0.85), Vector2(z * 0.3, -z * 0.85), Color(1, 1, 1, 0.5), lw, true)
		"bell":
			var pts := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				pts.append(Vector2(cos(a) * z * 0.55, -z * 0.15 + sin(a) * z * 0.7))
			pts.append(Vector2(z * 0.9, z * 0.55))
			pts.append(Vector2(-z * 0.9, z * 0.55))
			ci.draw_colored_polygon(pts, mat)
			ci.draw_rect(Rect2(-z * 0.95, z * 0.5, z * 1.9, z * 0.14), mat.darkened(0.2))
			ci.draw_circle(Vector2(0, z * 0.72), z * 0.16, mat.darkened(0.35))
			Draw.ring(ci, Vector2(0, -z * 0.92), z * 0.14, mat.darkened(0.25), lw)
			ci.draw_line(Vector2(-z * 0.25, -z * 0.5), Vector2(-z * 0.35, z * 0.3), Color(1, 1, 1, 0.4), lw * 1.2, true)
		"anchor":
			var a := Color("6B7C8A")
			Draw.ring(ci, Vector2(0, -z * 0.8), z * 0.16, a, lw * 1.2)
			ci.draw_line(Vector2(0, -z * 0.64), Vector2(0, z * 0.75), a, lw * 2.0, true)
			ci.draw_line(Vector2(-z * 0.4, -z * 0.4), Vector2(z * 0.4, -z * 0.4), a, lw * 1.6, true)
			Draw.arc(ci, Vector2(0, z * 0.15), z * 0.65, 0.15, PI - 0.15, a, lw * 2.0)
			for sx in [-1.0, 1.0]:
				Draw.triangle(ci, Vector2(sx * z * 0.72, z * 0.25), Vector2(sx * z * 0.55, z * 0.05), Vector2(sx * z * 0.9, z * 0.02), a)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A small round badge with the tier a too-heavy thing needs (number + ring: not colour alone).
static func tier_badge(ci: CanvasItem, c: Vector2, tier: int, r: float) -> void:
	ci.draw_circle(c, r + 2.0, Pal.WHITE)
	ci.draw_circle(c, r, Pal.TIER.get(tier, Pal.CORAL).darkened(0.35))
	if UI.font_display != null:
		Draw.text(ci, UI.font_display, c, str(tier), int(r * 1.3), Pal.WHITE)


## The horseshoe magnet, its open end pointing up the street; `s` = its size in pixels.
static func magnet(ci: CanvasItem, c: Vector2, s: float, skin: Dictionary, t: float, pulse: float = 0.0) -> void:
	var body := Color(str(skin.get("body", "E9715B")))
	var tip := Color(str(skin.get("tip", "DDE6EC")))
	Draw.ellipse(ci, c + Vector2(s * 0.12, s * 0.2), Vector2(s * 0.55, s * 0.3), Pal.SHADOW, 20)
	var w := s * 0.3
	var r := s * 0.38
	Draw.arc(ci, c + Vector2(0, s * 0.02), r, 0.0, PI, body.darkened(0.25), w + 4.0)
	Draw.arc(ci, c, r, 0.0, PI, body, w)
	for sx in [-1.0, 1.0]:
		var arm := Rect2(c + Vector2(sx * r - w * 0.5, -s * 0.38), Vector2(w, s * 0.38))
		ci.draw_rect(arm, body)
		ci.draw_rect(Rect2(arm.position + Vector2(0, -s * 0.14), Vector2(w, s * 0.16)), tip)
		ci.draw_rect(Rect2(arm.position + Vector2(w * 0.15, -s * 0.12), Vector2(w * 0.2, s * 0.12)), Color(1, 1, 1, 0.5))
	Draw.arc(ci, c + Vector2(-s * 0.05, 0), r - w * 0.2, PI * 0.55, PI * 0.9, Color(1, 1, 1, 0.35), w * 0.25)
	if str(skin.get("id", "")) == "galaxy":
		for i in 3:
			Draw.star(ci, c + Vector2((i - 1) * s * 0.22, s * 0.3), s * 0.05, Color(1, 1, 0.85, 0.8))
	if pulse > 0.0:
		Draw.ring(ci, c + Vector2(0, -s * 0.3), s * (0.4 + pulse * 0.4), Draw.alpha(Pal.YELLOW, 0.6 * (1.0 - pulse)), 3.0)


## A scrap sculpture: its items arranged into a figure. `done` 0..1 shows how far it's built.
static func sculpture(ci: CanvasItem, sid: String, kinds: Dictionary, c: Vector2, s: float, done: float) -> void:
	var parts: Array = SCULPTURES.get(sid, [])
	# a plinth
	Draw.rounded_rect(ci, Rect2(c + Vector2(-60, 46) * s, Vector2(120, 16) * s), Color("8FA9BC"), 4.0 * s)
	Draw.rounded_rect(ci, Rect2(c + Vector2(-66, 58) * s, Vector2(132, 10) * s), Color("6F8DA3"), 4.0 * s)
	var n := int(ceil(parts.size() * clampf(done, 0.0, 1.0)))
	for i in parts.size():
		var p: Array = parts[i]
		var at: Vector2 = c + Vector2(float(p[1]), float(p[2])) * s
		if i < n:
			item(ci, kinds[str(p[0])], at, s * float(p[4]), float(p[3]), false)
		else:
			ci.draw_circle(at, float(kinds[str(p[0])]["size"]) * s * float(p[4]) * 0.6, Color(0.12, 0.2, 0.27, 0.12))
	if done >= 1.0:
		# eyes: it's alive (well, almost)
		var e: Array = EYES.get(sid, [0.0, 0.0])
		for sx in [-1.0, 1.0]:
			var ep := c + Vector2(float(e[0]) + sx * 6.0, float(e[1])) * s
			ci.draw_circle(ep, 4.5 * s, Pal.WHITE)
			ci.draw_circle(ep + Vector2(0.8, 0.8) * s, 2.4 * s, Pal.INK)


## [item, x, y, rotation, scale] for each piece of each sculpture (sculpture units: about 130 x 110).
const SCULPTURES := {
	"snail": [["screw", -30, 30, 1.57, 1.4], ["screw", -10, 32, 1.57, 1.4], ["screw", 10, 32, 1.57, 1.4], ["nail", 32, 22, -0.4, 1.6], ["nail", 40, 10, 0.2, 1.4],
		["screw", -16, 0, 0.0, 1.6], ["screw", -2, -14, 0.8, 1.6], ["screw", 12, -2, 1.6, 1.6], ["screw", 0, 10, 2.4, 1.6], ["screw", -22, -16, -0.6, 1.4]],
	"cat": [["can", -14, 18, 0.0, 1.5], ["can", 14, 18, 0.0, 1.5], ["can", 0, -8, 0.0, 1.6], ["cap", -12, -34, 0.0, 1.3], ["cap", 12, -34, 0.0, 1.3],
		["cap", -26, 36, 0.0, 1.1], ["cap", 26, 36, 0.0, 1.1], ["can", 36, 6, 1.2, 1.1]],
	"robot": [["padlock", 0, -30, 0.0, 1.7], ["wrench", -10, 6, 0.0, 1.4], ["wrench", 10, 6, 0.0, 1.4], ["spoon", -32, -2, 0.6, 1.4], ["spoon", 32, -2, -0.6, 1.4],
		["wrench", -10, 34, 0.0, 1.1], ["wrench", 10, 34, 0.0, 1.1], ["padlock", 0, 8, 0.0, 1.1]],
	"bird": [["bike", 0, 10, 0.0, 1.5], ["scooter", -34, -8, 0.4, 1.0], ["scooter", 34, -8, -0.4, 1.0], ["bike", 0, -26, 0.0, 0.8]],
	"giraffe": [["sign", 0, 16, 0.0, 1.5], ["lamp", 10, -18, 0.2, 1.3], ["lamp", -16, 28, 0.0, 0.9], ["sign", 22, -40, 0.4, 0.8]],
	"tower": [["car", -34, 22, 0.0, 0.8], ["car", 34, 22, 0.0, 0.8], ["car", 0, 26, 1.57, 0.8], ["bell", 0, -14, 0.0, 0.85]],
	"whale": [["anchor", 30, -6, 0.6, 0.8], ["cart", -30, 14, 0.0, 1.0], ["cart", -4, 18, 0.0, 1.0], ["mailbox", -30, -14, 0.0, 0.9], ["cart", 20, 26, 0.0, 0.8], ["mailbox", -4, -16, 0.0, 0.9]],
}
const EYES := {"snail": [44, -4], "cat": [0, -20], "robot": [0, -30], "bird": [0, -26], "giraffe": [22, -44], "tower": [0, -16], "whale": [-26, -2]}
