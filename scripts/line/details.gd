extends Node3D
## The small things that make a place look lived in: posters, painted signs, stains, puddles of leaves, tyre marks, chalk drawings on
## the ground. They find their own places: on walls outside where there's room, along the truck roads, at the foot of walls.
## The pictures are drawn here, once, by the game itself; decals carry them (they fade out at a distance, so they cost little).
## Every level: setup(game). Nothing here is solid. Our own drawings only. No arrows: a child would follow them.

const FAR := 34.0
const PAPER := Color(0.87, 0.82, 0.70)
const INK := Color(0.12, 0.11, 0.12)
const RED := Color(0.70, 0.13, 0.10)
const BLUE := Color(0.13, 0.30, 0.52)
## Which pictures belong where (level id); everything else gets "any".
const SETS := {
	"harbour": ["order", "regent", "fish", "boats", "festival"], "rooftops": ["order", "regent", "festival", "tram", "football"], "avalanche": ["order", "regent", "ski", "dogs"],
	"airfield": ["order", "marshal", "football"], "canyon": ["order", "falconer", "tea", "football"], "jungle": ["order", "colonel", "football", "boats"],
	"bigdig": ["order", "colonel", "football"], "port": ["order", "admiral", "fish", "boats"], "bridge": ["order", "admiral", "tea", "football", "boats"], "train": ["order", "admiral", "ski", "tea"],
	"lightsout": ["order"], "gorilla": ["order", "marshal"], "fortress": ["order"]}

var game: Node
var _tex := {}                        # name -> ImageTexture
var _rng := RandomNumberGenerator.new()
var count := 0


func setup(g: Node) -> void:
	game = g
	if DisplayServer.get_name() == "headless":
		return
	_rng.seed = 90 + int(g.level_info["n"])
	var id := str(g.level_info["id"])
	var names: Array = SETS.get(id, ["order"])
	var more := ["stain", "leaves", "tyre", "chalk", "drip", "splash"]
	await _draw_all(names + more)
	if not is_instance_valid(game):
		return
	_walls(names, {0: 26, 1: 48, 2: 70}[Settings.quality])
	_ground(id, {0: 24, 1: 50, 2: 80}[Settings.quality])
	print("LINE details: %d" % count)


# ---------------------------------------------------------------- finding places
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _somewhere() -> Vector3:
	var lv: Node = game.level
	if _rng.randf() < 0.5 and not lv.covers.is_empty():
		return lv.covers[_rng.randi() % lv.covers.size()]["pos"]
	var m = lv.get("_map")
	return NavigationServer3D.map_get_random_point(m, 1, true) if m is RID and m.is_valid() else lv.covers[_rng.randi() % maxi(1, lv.covers.size())]["pos"]


## Flat stretches of wall you walk past: outside, at eye level, with room all round.
func _walls(names: Array, want: int) -> void:
	var used: Array = []
	var left := want
	for tries in want * 14:
		if left <= 0:
			break
		var p := _somewhere() + Vector3(0, 1.65, 0)
		if not _ray(p, p + Vector3(0, 14, 0)).is_empty():          # indoors
			continue
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
		var h := _ray(p, p + d * 7.0)
		if h.is_empty() or absf((h["normal"] as Vector3).y) > 0.05 or not (h["collider"] is StaticBody3D):
			continue
		var n: Vector3 = h["normal"]
		var at: Vector3 = h["position"]
		if used.any(func(q): return q.distance_to(at) < 5.5):
			continue
		var side := n.cross(Vector3.UP).normalized()
		if not _flat(at, n, side):
			continue
		used.append(at)
		left -= 1
		var pick := str(names[_rng.randi() % names.size()])
		if _rng.randf() < 0.24:
			pick = "drip"
		var size: Vector2 = {"drip": Vector2(_rng.randf_range(0.7, 1.5), _rng.randf_range(1.2, 2.2))}.get(pick, Vector2(0.62, 0.88))
		var up := Vector3.UP.rotated(n, _rng.randf_range(-0.05, 0.05) if pick != "drip" else 0.0)
		_put(pick, at, n, up, size, 0.35)
		if pick != "drip" and _rng.randf() < 0.55:          # posters like company
			var second := str(names[_rng.randi() % names.size()])
			if second != pick and _flat(at + side * 0.68, n, side):
				_put(second, at + side * 0.68, n, Vector3.UP.rotated(n, _rng.randf_range(-0.07, 0.07)), Vector2(0.62, 0.88), 0.3)


## Solid wall for a metre to either side: a window has shutters, and they aren't solid.
func _flat(at: Vector3, n: Vector3, side: Vector3) -> bool:
	for x in [-1.05, -0.65, -0.3, 0.3, 0.65, 1.05]:
		for y in [-0.7, 0.0, 0.7]:
			var q: Vector3 = at + side * float(x) + Vector3(0, float(y), 0)
			var k := _ray(q + n * 0.6, q - n * 0.3)
			if k.is_empty() or (k["position"] as Vector3).distance_to(q) > 0.05:
				return false
	return true


func _ground(id: String, want: int) -> void:
	var dry := not id in ["avalanche", "train", "lightsout", "gorilla", "jungle"]
	# tyre marks on every road a truck uses
	for road in game.level_plan.get("trucks", {}):
		var way: Array = game.level_plan["trucks"][road]
		for i in way.size() - 1:
			var a: Vector3 = game.mission.at(float(way[i][0]), float(way[i][1]))
			var b: Vector3 = game.mission.at(float(way[i + 1][0]), float(way[i + 1][1]))
			var l := a.distance_to(b)
			var k := 4.0
			while k < l:
				var p := a.lerp(b, k / l)
				p.y = game.level.ground_at(p.x, p.z)
				_put("tyre", p, Vector3.UP, (b - a).normalized().rotated(Vector3.UP, _rng.randf_range(-0.05, 0.05)), Vector2(2.3, 6.4), 0.5)
				k += _rng.randf_range(7.0, 13.0)
	for i in want:
		var p := _somewhere()
		var h := _ray(p + Vector3(0, 0.8, 0), p - Vector3(0, 0.6, 0))
		if h.is_empty() or (h["normal"] as Vector3).y < 0.96:
			continue
		var out := _ray(p + Vector3(0, 1.0, 0), p + Vector3(0, 14, 0)).is_empty()
		var pick := "stain"
		var size := _rng.randf_range(0.6, 1.8)
		if out:
			pick = ["leaves", "stain", "leaves", "splash", "chalk"][_rng.randi() % 5]
			if not dry and pick in ["chalk", "splash"] or id in ["avalanche", "train", "lightsout"]:
				continue
			if pick == "chalk":
				size = 1.7
		_put(pick, h["position"], Vector3.UP, Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU), Vector2(size, size), 0.3)


func _put(what: String, p: Vector3, n: Vector3, up: Vector3, size: Vector2, deep: float) -> void:
	if not _tex.has(what):
		return
	var d := Decal.new()
	d.texture_albedo = _tex[what]
	d.size = Vector3(size.x, deep, size.y)
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = FAR
	d.distance_fade_length = 9.0
	d.normal_fade = 0.5
	d.albedo_mix = {"tyre": 0.55, "stain": 0.6, "drip": 0.5, "splash": 0.6, "chalk": 0.8}.get(what, 0.94)
	add_child(d)
	# a decal looks down its own -Y; its picture's top points to -Z
	var y := n.normalized()
	var z := -(up - y * up.dot(y)).normalized()
	d.global_transform = Transform3D(Basis(y.cross(z).normalized(), y, z), p)
	count += 1


# ---------------------------------------------------------------- drawing the pictures
func _draw_all(names: Array) -> void:
	var vps := []
	for n in names:
		if _tex.has(n):
			continue
		var vp := SubViewport.new()
		vp.size = Vector2i(256, 352) if not n in ["tyre", "stain", "leaves", "chalk", "splash", "drip"] else (Vector2i(128, 360) if n == "tyre" else Vector2i(256, 256))
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.disable_3d = true
		var c := Control.new()
		c.size = vp.size
		var nm: String = n
		c.draw.connect(func() -> void: _paint(c, nm))
		vp.add_child(c)
		add_child(vp)
		vps.append([n, vp])
	for i in 3:
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	for q in vps:
		var im: Image = (q[1] as SubViewport).get_texture().get_image()
		im.generate_mipmaps()
		_tex[q[0]] = ImageTexture.create_from_image(im)
		(q[1] as Node).queue_free()


func _words(c: Control, t: String, y: float, px: int, col: Color) -> void:
	c.draw_string(ThemeDB.fallback_font, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, px, col)


## An old sheet of paper: a torn corner, a crease, yellow at the edges.
func _sheet(c: Control, col: Color) -> void:
	var s := c.size
	var pts := PackedVector2Array([Vector2(3, 4), Vector2(s.x - 4, 2), Vector2(s.x - 3, s.y - 34), Vector2(s.x - 30, s.y - 8), Vector2(5, s.y - 3)])
	c.draw_colored_polygon(pts, col)
	c.draw_line(Vector2(3, s.y * 0.5), Vector2(s.x - 4, s.y * 0.49), col.darkened(0.12), 2.0)
	c.draw_line(Vector2(s.x * 0.5, 3), Vector2(s.x * 0.505, s.y - 5), col.darkened(0.08), 1.5)
	var r := RandomNumberGenerator.new()
	r.seed = int(col.r * 999.0)
	for i in 26:
		c.draw_circle(Vector2(r.randf_range(8, s.x - 12), r.randf_range(8, s.y - 40)), r.randf_range(1.0, 5.0), Color(col.darkened(0.18), 0.25))


## Scorn's sign: a circle with a line through it.
func _sign(c: Control, p: Vector2, r: float, col: Color) -> void:
	c.draw_arc(p, r, 0, TAU, 40, col, r * 0.20, true)
	c.draw_line(p + Vector2(0, -r * 1.35), p + Vector2(0, r * 1.35), col, r * 0.20, true)


func _face(c: Control, p: Vector2, r: float, who: String) -> void:
	c.draw_circle(p, r, Color(0.80, 0.68, 0.58))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.5, r * 2.1), p + Vector2(-r * 0.6, r * 0.8), p + Vector2(r * 0.6, r * 0.8), p + Vector2(r * 1.5, r * 2.1)]), INK.lightened(0.15))
	var hat: Color = {"regent": BLUE.darkened(0.3), "marshal": RED, "falconer": Color(0.42, 0.30, 0.18), "colonel": Color(0.80, 0.70, 0.45), "admiral": Color(0.93, 0.92, 0.88)}[who]
	if who == "colonel":
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.8, -r * 0.5), p + Vector2(r * 1.8, -r * 0.5), p + Vector2(r * 1.4, -r * 0.8), p + Vector2(-r * 1.4, -r * 0.8)]), hat)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, -r * 0.45), p + Vector2(r, -r * 0.45), p + Vector2(r * 0.85, -r * 1.25), p + Vector2(-r * 0.85, -r * 1.25)]), hat)
	for s in [-1.0, 1.0]:
		c.draw_circle(p + Vector2(s * r * 0.36, -r * 0.05), r * 0.12, INK)
		c.draw_line(p + Vector2(s * r * 0.15, -r * 0.24), p + Vector2(s * r * 0.58, -r * 0.34), INK, r * 0.09)
	c.draw_line(p + Vector2(-r * 0.28, r * 0.52), p + Vector2(r * 0.28, r * 0.52), INK, r * 0.08)
	# and what somebody has added in the night
	var pen := Color(0.85, 0.10, 0.12)
	for s in [-1.0, 1.0]:
		c.draw_arc(p + Vector2(s * r * 0.36, r * 0.26), r * 0.36, PI * (0.05 if s > 0.0 else 0.25), PI * (0.75 if s > 0.0 else 0.95), 12, pen, r * 0.13)
		c.draw_arc(p + Vector2(s * r * 0.38, -r * 0.05), r * 0.28, 0, TAU, 20, pen, r * 0.06)
	c.draw_line(p + Vector2(-r * 0.12, -r * 0.05), p + Vector2(r * 0.12, -r * 0.05), pen, r * 0.06)


func _paint(c: Control, n: String) -> void:
	var s := c.size
	var r := RandomNumberGenerator.new()
	r.seed = hash(n)
	match n:
		"order":
			_sheet(c, Color(0.62, 0.63, 0.64))
			_sign(c, Vector2(s.x * 0.5, 128), 58, INK)
			_words(c, "ORDER", 262, 62, INK)
			_words(c, "is good for you", 296, 26, INK)
		"regent", "marshal", "falconer", "colonel", "admiral":
			_sheet(c, Color(0.80, 0.77, 0.70))
			_face(c, Vector2(s.x * 0.5, 122), 52, n)
			_words(c, "THE " + n.to_upper(), 268, 34, INK)
			_words(c, "SEES YOU", 304, 32, RED)
		"fish":
			_sheet(c, Color(0.80, 0.87, 0.88))
			var pts := PackedVector2Array()
			for i in 25:
				var a := TAU * i / 24.0
				pts.append(Vector2(s.x * 0.46, 130) + Vector2(cos(a) * 74, sin(a) * 34))
			c.draw_colored_polygon(pts, BLUE)
			c.draw_colored_polygon(PackedVector2Array([Vector2(180, 130), Vector2(226, 94), Vector2(226, 166)]), BLUE)
			c.draw_circle(Vector2(74, 122), 6, Color.WHITE)
			_words(c, "FRESH FISH", 226, 40, BLUE.darkened(0.3))
			_words(c, "every morning at 7", 262, 24, INK)
			_words(c, "(cats: 7:30)", 292, 22, INK)
		"boats":
			_sheet(c, Color(0.90, 0.84, 0.66))
			c.draw_colored_polygon(PackedVector2Array([Vector2(60, 150), Vector2(196, 150), Vector2(174, 186), Vector2(84, 186)]), RED)
			c.draw_colored_polygon(PackedVector2Array([Vector2(124, 52), Vector2(124, 142), Vector2(62, 142)]), Color(0.97, 0.96, 0.92))
			c.draw_colored_polygon(PackedVector2Array([Vector2(132, 66), Vector2(132, 142), Vector2(186, 142)]), Color(0.97, 0.96, 0.92))
			c.draw_line(Vector2(128, 46), Vector2(128, 150), INK, 4)
			for i in 6:
				c.draw_arc(Vector2(44 + i * 34, 196), 17, 0, PI, 10, BLUE, 4)
			_words(c, "BOAT TRIPS", 254, 38, INK)
			_words(c, "sharks not included", 288, 22, INK)
		"festival":
			_sheet(c, Color(0.93, 0.62, 0.30))
			c.draw_circle(Vector2(s.x * 0.5, 112), 54, Color(0.99, 0.88, 0.42))
			for i in 14:
				var a := TAU * i / 14.0
				c.draw_line(Vector2(s.x * 0.5, 112) + Vector2(cos(a), sin(a)) * 62, Vector2(s.x * 0.5, 112) + Vector2(cos(a), sin(a)) * 84, Color(0.99, 0.88, 0.42), 7)
			_words(c, "SUMMER", 226, 44, Color(0.30, 0.08, 0.10))
			_words(c, "FESTIVAL", 268, 44, Color(0.30, 0.08, 0.10))
			_words(c, "music, food, a goat", 302, 22, INK)
		"tram":
			_sheet(c, Color(0.94, 0.90, 0.76))
			c.draw_rect(Rect2(48, 84, 160, 84), Color(0.93, 0.72, 0.14))
			c.draw_rect(Rect2(48, 144, 160, 8), INK)
			for i in 4:
				c.draw_rect(Rect2(60 + i * 37, 98, 27, 30), BLUE.lightened(0.5))
			for x in [80, 176]:
				c.draw_circle(Vector2(x, 172), 13, INK)
			c.draw_line(Vector2(128, 84), Vector2(150, 46), INK, 4)
			_words(c, "LINE 28", 244, 44, INK)
			_words(c, "hold on to your hat", 280, 23, INK)
		"football":
			_sheet(c, Color(0.76, 0.86, 0.68))
			c.draw_circle(Vector2(s.x * 0.5, 118), 58, Color(0.97, 0.97, 0.95))
			c.draw_arc(Vector2(s.x * 0.5, 118), 58, 0, TAU, 40, INK, 4)
			for i in 6:
				var a := TAU * i / 5.0
				var p := Vector2(s.x * 0.5, 118) + (Vector2(cos(a), sin(a)) * 42 if i < 5 else Vector2.ZERO)
				var pent := PackedVector2Array()
				for k in 5:
					pent.append(p + Vector2(sin(TAU * k / 5.0), -cos(TAU * k / 5.0)) * 13)
				c.draw_colored_polygon(pent, INK)
			_words(c, "BIG MATCH", 234, 42, INK)
			_words(c, "us against them", 268, 24, INK)
			_words(c, "bring your own ball", 298, 22, INK)
		"ski":
			_sheet(c, Color(0.80, 0.89, 0.96))
			c.draw_colored_polygon(PackedVector2Array([Vector2(24, 188), Vector2(104, 62), Vector2(150, 126), Vector2(176, 92), Vector2(234, 188)]), BLUE)
			c.draw_colored_polygon(PackedVector2Array([Vector2(83, 95), Vector2(104, 62), Vector2(127, 95), Vector2(112, 88), Vector2(102, 100), Vector2(94, 88)]), Color.WHITE)
			_words(c, "SKI SCHOOL", 242, 38, BLUE.darkened(0.3))
			_words(c, "falling over is free", 276, 23, INK)
		"dogs":
			_sheet(c, Color(0.93, 0.87, 0.78))
			for q in [[Vector2(128, 140), 34.0], [Vector2(88, 96), 15.0], [Vector2(114, 78), 16.0], [Vector2(144, 78), 16.0], [Vector2(170, 96), 15.0]]:
				c.draw_circle(q[0], q[1], Color(0.48, 0.26, 0.14))
			_words(c, "LOST?", 224, 50, RED)
			_words(c, "Stay where you are.", 258, 23, INK)
			_words(c, "The dogs will find you.", 288, 22, INK)
		"tea":
			_sheet(c, Color(0.91, 0.80, 0.60))
			c.draw_colored_polygon(PackedVector2Array([Vector2(76, 104), Vector2(180, 104), Vector2(166, 168), Vector2(90, 168)]), RED)
			c.draw_arc(Vector2(182, 130), 19, -PI * 0.5, PI * 0.5, 12, RED, 7)
			for i in 3:
				c.draw_arc(Vector2(102 + i * 26, 78), 11, PI * 0.5, PI * 1.4, 8, INK, 3)
			_words(c, "TEA HOUSE", 236, 40, INK)
			_words(c, "stairs up, then left,", 270, 22, INK)
			_words(c, "then follow the smell", 298, 22, INK)
		"stain":
			for i in 26:
				var a := r.randf() * TAU
				var d := r.randf_range(0.0, 70.0)
				for k in 4:
					c.draw_circle(Vector2(128, 128) + Vector2(cos(a), sin(a)) * d, r.randf_range(10.0, 34.0) * (1.0 - k * 0.2), Color(0.06, 0.05, 0.04, 0.045))
		"splash":
			for i in 90:
				var a := r.randf() * TAU
				var d := pow(r.randf(), 0.6) * 110.0
				c.draw_circle(Vector2(128, 128) + Vector2(cos(a), sin(a)) * d, r.randf_range(2.0, 13.0) * (1.0 - d / 130.0), Color(0.86, 0.85, 0.80, 0.75))
		"drip":
			for i in 34:                      # rain has run down here for years
				var x := 128 + r.randfn(0.0, 44.0)
				var l := r.randf_range(60, 236)
				var w := r.randf_range(3, 15)
				for k in 5:
					c.draw_line(Vector2(x, 6), Vector2(x + r.randf_range(-4, 4), 6 + l * (0.5 + 0.12 * k)), Color(0.10, 0.085, 0.07, 0.075), w * (1.0 - k * 0.14))
		"leaves":
			for i in 190:
				var a := r.randf() * TAU
				var d := pow(r.randf(), 0.62) * 116.0
				var p := Vector2(128, 128) + Vector2(cos(a), sin(a)) * d
				var v := Vector2(cos(a * 5.0), sin(a * 7.0)).normalized() * r.randf_range(6.0, 11.0)
				var w := v.orthogonal() * 0.42
				var col: Color = [Color(0.52, 0.34, 0.12), Color(0.66, 0.46, 0.15), Color(0.36, 0.37, 0.14), Color(0.42, 0.22, 0.10)][r.randi() % 4]
				c.draw_colored_polygon(PackedVector2Array([p - v, p + w, p + v, p - w]), col.darkened(r.randf() * 0.25))
		"tyre":
			for x in [22.0, 106.0]:
				for i in 60:
					var y := 6.0 + i * 5.9
					var a := 0.62 * smoothstep(0.0, 60.0, y) * smoothstep(358.0, 290.0, y) * r.randf_range(0.55, 1.0)
					for k in [-1.0, 1.0]:
						c.draw_line(Vector2(x, y), Vector2(x + k * 12.0, y + 4.0), Color(0.05, 0.045, 0.04, a), 3.2)
		"chalk":
			var col := Color(0.95, 0.94, 0.90, 0.85)
			var kind := r.randi() % 2
			for q in [[1, 226], [1, 184], [2, 142], [1, 100], [2, 58], [1, 16]]:          # hopscotch
				for k in int(q[0]):
					c.draw_rect(Rect2(128 - 21 * int(q[0]) + 42 * k, q[1] - 6, 40, 40), col, false, 3.5)
			for i in 6:
				c.draw_string(ThemeDB.fallback_font, Vector2(118, 252 - i * 42), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
			c.draw_circle(Vector2(42, 60), 19, Color(0.98, 0.85, 0.35, 0.8))          # and the sun
			for i in 9:
				var a := TAU * i / 9.0
				c.draw_line(Vector2(42, 60) + Vector2(cos(a), sin(a)) * 24, Vector2(42, 60) + Vector2(cos(a), sin(a)) * 35, Color(0.98, 0.85, 0.35, 0.8), 3)
