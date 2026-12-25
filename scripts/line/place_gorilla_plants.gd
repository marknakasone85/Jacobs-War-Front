extends Node3D
## What grows in Gorilla Country (level 5). Two halves:
##   the big ones   giants with buttress roots, tall and thin trees, palms, wild bananas: place_gorilla_props.gd says where they
##                  stand (they have solid trunks and roots), mesh() makes their looks, plant() draws them
##   the soft ones  ferns, big leaves, bushes, herbs, grass: grow() scatters them on a worker thread where the ground's mask
##                  says it's green. You walk through them. Nothing of it is made without a screen.
## Everything is a MultiMesh per square, so far squares cost nothing; the soft ones shrink into the ground with distance.

const Kit := preload("res://scripts/line/town_kit.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")

## The giants: height, trunk radius, crown radius, and their roots [direction (radians), how far out, how high].
## The last one has only small roots: a tree house leans on it.
const GIANTS := [
	{"h": 35.0, "r": 1.05, "crown": 9.6, "fins": [[0.15, 4.2, 4.8], [1.35, 3.1, 3.4], [2.55, 4.7, 5.6], [3.85, 3.3, 3.9], [5.10, 3.9, 4.6]]},
	{"h": 31.0, "r": 0.90, "crown": 8.8, "fins": [[0.40, 3.4, 3.6], [1.50, 2.9, 4.2], [2.40, 3.8, 3.2], [3.60, 3.2, 4.4], [4.60, 2.8, 3.0], [5.60, 3.7, 4.0]]},
	{"h": 38.0, "r": 1.20, "crown": 10.6, "fins": [[0.0, 5.0, 6.4], [1.70, 4.4, 5.2], [3.20, 5.2, 6.0], [4.80, 4.2, 5.0]]},
	{"h": 33.0, "r": 0.85, "crown": 9.0, "fins": []},
]
const TRUNK := {"tall": 0.36, "tall2": 0.30, "thin": 0.12, "thin2": 0.10, "palm": 0.26, "raffia": 0.24, "banana": 0.16}
const SQUARE := 54.0
const CELL := 1.45

## soft kind -> [how far it's seen at Best, share of the plants, size from, size to]
const SOFT := {
	"fern": [52.0, 0.34, 0.55, 1.20], "bigleaf": [60.0, 0.09, 0.50, 1.05], "arum": [52.0, 0.12, 0.60, 1.15], "shrub": [76.0, 0.08, 0.50, 0.95],
	"sapling": [76.0, 0.05, 0.75, 1.25], "herb": [32.0, 0.32, 0.6, 1.2],
}

static var _made := {}
static var _soft_shader: Shader
static var _grass_shader: Shader

var ground                                  # place_gorilla_ground.gd
var quality := 1
var _task := -1
var _bits: Array = []                       # [kind, middle, PackedFloat32Array (12 numbers a plant)]
var _keep: Array = []                       # [x, y, r] nothing soft here


# ================================================================ the big ones
static func mesh(kind: String) -> Mesh:
	if _made.has(kind):
		return _made[kind]
	var r := RandomNumberGenerator.new()
	r.seed = hash("gorilla " + kind) & 0x7fffffff
	var m: Mesh
	match kind:
		"giant0", "giant1", "giant2", "giant3": m = _giant(r, GIANTS[int(kind.right(1))])
		"tall": m = Trees._broadleaf(r, {"h": 23.0, "r": 0.36, "fork": 12.5, "crown": Vector3(0.4, 18.5, 0), "cr": Vector3(5.8, 3.3, 5.8), "limbs": 7, "cards": 124, "size": [2.7, 3.9], "leaf": "tropical",
			"tint": Color(0.92, 1.0, 0.80), "bark": 4, "bark_a": Color(0.44, 0.39, 0.31), "bark_b": Color(0.25, 0.22, 0.17), "moss": 0.55})
		"tall2": m = Trees._broadleaf(r, {"h": 18.0, "r": 0.30, "fork": 9.0, "crown": Vector3(-0.5, 14.2, 0.4), "cr": Vector3(5.0, 3.6, 4.6), "limbs": 6, "cards": 108, "size": [2.4, 3.5], "leaf": "tropical",
			"tint": Color(1.06, 1.12, 0.74), "bark": 4, "bark_a": Color(0.50, 0.46, 0.38), "bark_b": Color(0.28, 0.25, 0.20), "moss": 0.7})
		"thin": m = Trees._broadleaf(r, {"h": 9.5, "r": 0.12, "fork": 4.2, "crown": Vector3(0.2, 7.0, 0), "cr": Vector3(2.5, 2.1, 2.5), "limbs": 4, "cards": 52, "size": [1.6, 2.4], "leaf": "tropical",
			"tint": Color(1.05, 1.12, 0.80), "bark": 4, "bark_a": Color(0.42, 0.38, 0.30), "bark_b": Color(0.25, 0.22, 0.17), "moss": 0.5})
		"thin2": m = Trees._broadleaf(r, {"h": 6.6, "r": 0.10, "fork": 2.6, "crown": Vector3(0, 4.7, 0.2), "cr": Vector3(2.0, 1.9, 2.0), "limbs": 4, "cards": 46, "size": [1.4, 2.0], "leaf": "tropical",
			"tint": Color(0.88, 1.05, 0.70), "bark": 4, "bark_a": Color(0.42, 0.38, 0.30), "bark_b": Color(0.25, 0.22, 0.17), "moss": 0.4})
		"palm": m = Trees._palm(r, {"h": 12.0, "lean": 0.14, "fronds": 15, "flen": 4.8, "fw": 0.9, "r": 0.24, "leaf": "palm", "tint": Color(0.82, 0.98, 0.74), "dead": 2, "nuts": false})
		"raffia": m = Trees._palm(r, {"h": 2.3, "lean": 0.10, "fronds": 15, "flen": 5.2, "fw": 0.95, "r": 0.22, "leaf": "palm", "tint": Color(0.80, 1.02, 0.70), "dead": 2, "nuts": false})
		"banana": m = Trees._banana(r, 4.6, 9)
		"fern": m = Trees._fern(r, 10, 1.35, "fern", Color(0.95, 1.06, 0.82))
		"bigleaf": m = Trees._banana(r, 1.9, 6)
		"arum": m = _arum(r)
		"shrub": m = Trees._dome(r, 1.7, Vector3(1.35, 1.0, 1.35), 32, [1.1, 1.7], "tropical", Color(0.92, 1.05, 0.78), 0.0)
		"sapling": m = _sapling(r)
		"herb": m = _herb(r)
		"nest": m = _nest(r)
	for k in m.get_surface_count():                                 # against the low sun they glow green, they don't shine white
		var mat := m.surface_get_material(k) as ShaderMaterial
		if mat and mat.shader == Trees.LEAF_SHADER:
			mat.set_shader_parameter("leaf_specular", 0.10)
			mat.set_shader_parameter("leaf_roughness", 0.90)
	_made[kind] = m
	return m


## A giant: a straight trunk, roots like curved walls, a few huge limbs, leaves in clouds high up, lianas hanging down.
static func _giant(rng: RandomNumberGenerator, d: Dictionary) -> ArrayMesh:
	var H: float = d["h"]
	var R: float = d["r"]
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	var top := H * 0.70
	var pts := [Vector3(0, -0.8, 0), Vector3(0, 0, 0), Vector3(0, 1.2, 0)]
	var radii := [R * 1.25, R * 1.12, R]
	for k in range(1, 8):
		var t := k / 7.0
		pts.append(Trees._wobble(rng, Vector3(0, lerpf(1.2, top, t), 0), 0.18 * t))
		radii.append(lerpf(R, R * 0.46, t))
	Trees.tube(bark, pts, radii, 13, H, 4.0, 0.0, 0.55)
	var fins: Array = d["fins"]
	if fins.is_empty():
		for k in 5:
			_fin(bark, k * TAU / 5.0 + 0.3, 1.5, 1.3, R, 0.13)
	for f: Array in fins:
		_fin(bark, f[0], f[1], f[2], R, 0.17)
		var a := float(f[0]) + rng.randf_range(0.35, 0.6)              # thinner roots running along the ground between them
		var ln := rng.randf_range(2.6, 4.4)
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		Trees.tube(bark, [o * R * 0.8 + Vector3(0, 0.45, 0), o * (R + ln * 0.3) + s * 0.2 + Vector3(0, 0.16, 0), o * (R + ln * 0.65) - s * 0.25 + Vector3(0, 0.07, 0), o * (R + ln) + s * 0.1 - Vector3(0, 0.12, 0)], [0.24, 0.17, 0.12, 0.05], 6, H, 1.0)
	var cr: float = d["crown"]
	var cc := Vector3(0, H * 0.86, 0)
	var clouds := []
	for k in 8:
		var a := k * TAU / 8.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		var start := Vector3(0, top - rng.randf_range(0.0, H * 0.14), 0)
		var tip := cc + out * cr * rng.randf_range(0.52, 0.80) + Vector3(0, rng.randf_range(-1.8, 1.6), 0)
		var m := start.lerp(tip, 0.45) + Vector3(0, rng.randf_range(0.6, 1.8), 0)
		Trees.tube(bark, [start, m, tip], [R * 0.36, R * 0.22, 0.07], 6, H, 1.0, top)
		clouds.append([tip + Vector3(0, 0.6, 0), Vector3(3.4, 1.7, 3.4)])
		for q in 2:
			var tw := tip + Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.2, 1.6), rng.randf_range(-2.6, 2.6))
			Trees.tube(bark, [m.lerp(tip, 0.55), tw], [0.10, 0.03], 4, H, 1.0, top)
	for k in 4:
		var a := k * TAU / 4.0 + 0.5
		clouds.append([cc + Vector3(cos(a) * cr * 0.26, 2.2, sin(a) * cr * 0.26), Vector3(3.3, 1.8, 3.3)])
	for c: Array in clouds:
		for k in 21:
			var pos := Trees._shell(rng, c[0], c[1], pow(rng.randf_range(0.3, 1.0), 0.6), -0.45)
			var rel: Vector3 = pos - (c[0] as Vector3)
			var fr: Array = Trees._random_frame(rng, rel + Vector3(0, 2.2, 0), 0.75)
			var s := rng.randf_range(1.25, 1.85)
			Trees.card(leaves, pos, fr[0] * s, fr[1] * s, (c[0] as Vector3) - Vector3(0, 2.0, 0), H, clampf(0.55 + rel.y * 0.22, 0.25, 1.0), rng.randf(), Rect2(0, 0, 1, 1), 0.75, 0.8)
	for k in 7:                                                    # lianas
		var a := rng.randf() * TAU
		var p0 := Vector3(cos(a), 0, sin(a)) * rng.randf_range(R + 0.6, cr * 0.62) + Vector3(0, H * rng.randf_range(0.66, 0.80), 0)
		var low := rng.randf_range(0.2, 6.5)
		var p1 := Vector3(p0.x * rng.randf_range(0.55, 1.05), low, p0.z * rng.randf_range(0.55, 1.05))
		var way := []
		var rr := []
		var th := rng.randf_range(0.022, 0.055)
		for q in 9:
			var t := q / 8.0
			way.append(p0.lerp(p1, t) + Vector3(sin(t * 5.0 + k) * 0.30, 0, cos(t * 4.0 + k * 2.0) * 0.30) * sin(t * PI))
			rr.append(th)
		Trees.tube(bark, way, rr, 5, H, 1.0)
		if k < 3:                                                  # and one with leaves climbing it
			for q in 7:
				var c: Vector3 = (way[1] as Vector3).lerp(way[8], q / 7.0)
				var fr: Array = Trees._random_frame(rng, Vector3(c.x, 0.4, c.z), 0.8)
				Trees.card(leaves, c, fr[0] * 0.70, fr[1] * 0.70, Vector3(0, c.y, 0), H, 0.6, rng.randf(), Rect2(0, 0, 1, 1), 0.6, 0.7)
	for k in 12:                                                   # what sits on the trunk
		var a := rng.randf() * TAU
		var y := rng.randf_range(2.6, top * 0.9)
		var c := Vector3(cos(a), 0, sin(a)) * lerpf(R, R * 0.5, y / top) * 1.12 + Vector3(0, y, 0)
		var fr: Array = Trees._random_frame(rng, Vector3(c.x, 0.7, c.z), 0.5)
		var s := rng.randf_range(0.35, 0.75)
		Trees.card(leaves, c, fr[0] * s, fr[1] * s, Vector3(0, y - 0.6, 0), H, 0.7, rng.randf(), Rect2(0, 0, 1, 1), 0.7, 0.4)
	Trees.impostor(leaves, cc + Vector3(0, 0.6, 0), cr * 2.5, cr * 1.05, H)
	var lm: ShaderMaterial = Trees.leaf_material("tropical", Color(0.94, 1.0, 0.80), 0.0, 0.75, 0.3)
	return Trees._finish(bark, leaves, Trees.bark_material(4, Color(0.50, 0.45, 0.36), Color(0.29, 0.26, 0.20), 0.6, 0.0), lm)


## The line of a root's top edge: t 0 at the trunk .. 1 at its end.
static func fin_y(hgt: float, t: float) -> float:
	return hgt * pow(1.0 - t, 1.7) - 0.16 * t


static func fin_p(a: float, reach: float, r: float, t: float) -> Vector3:
	var b := a + 0.22 * t * t                                      # they bend a little
	return Vector3(cos(b), 0, sin(b)) * lerpf(r * 0.55, reach, t)


static func _fin(bark, a: float, reach: float, hgt: float, r: float, thick: float) -> void:
	var n := 7
	var rows := []
	for j in n + 1:
		var t := float(j) / n
		var p := fin_p(a, reach, r, t)
		var q := fin_p(a, reach, r, minf(t + 0.06, 1.0)) - fin_p(a, reach, r, maxf(t - 0.06, 0.0))
		var side := q.cross(Vector3.UP).normalized()
		var y := fin_y(hgt, t)
		var th := thick * lerpf(1.0, 0.62, t)
		var bow := side * sin(t * PI * 1.5) * 0.12
		rows.append([p + bow, side, y, th, t])
	for j in n:
		var e: Array = rows[j]
		var f: Array = rows[j + 1]
		for s: float in [-1.0, 1.0]:                                # both faces, wider at the foot
			var ids := []
			for g: Array in [e, f]:
				for up in 3:
					var k: float = [0.0, 0.45, 1.0][up]
					var w: float = float(g[3]) * [2.0, 1.05, 0.72][up]
					var y := lerpf(-0.5, float(g[2]), k)
					var p: Vector3 = (g[0] as Vector3) + (g[1] as Vector3) * s * w + Vector3(0, y, 0)
					ids.append(bark.add(p, ((g[1] as Vector3) * s + Vector3(0, 0.25, 0)).normalized(), Vector2(float(g[4]) * 1.6, y * 0.8), Vector2.ZERO, Color(lerpf(0.42, 0.95, k), 0.5, 0, 1), Vector3.UP))
			for up in 2:
				bark.tri(ids[up], ids[up + 1], ids[3 + up])
				bark.tri(ids[up + 1], ids[4 + up], ids[3 + up])
		var top := []
		for g: Array in [e, f]:
			for s: float in [-1.0, 1.0]:
				var p: Vector3 = (g[0] as Vector3) + (g[1] as Vector3) * s * float(g[3]) * 0.72 + Vector3(0, g[2], 0)
				top.append(bark.add(p, Vector3(0, 1, 0), Vector2(float(g[4]) * 1.6 + s * 0.06, float(g[2]) * 0.8), Vector2.ZERO, Color(0.95, 0.5, 0, 1), Vector3.UP))
		bark.tri(top[0], top[1], top[2])
		bark.tri(top[1], top[3], top[2])


## Elephant ears: big hanging leaves on long stalks.
static func _arum(rng: RandomNumberGenerator) -> ArrayMesh:
	var leaves = Trees._leaf_mb()
	for k in 6:
		var a := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var up := rng.randf_range(0.75, 1.35)
		var far := rng.randf_range(0.30, 0.62)
		var top := out * far + Vector3(0, up, 0)
		var side := Vector3(-out.z, 0, out.x)
		Trees.strip(leaves, [Vector3.ZERO, out * far * 0.3 + Vector3(0, up * 0.55, 0), top], [side * 0.022, side * 0.018, side * 0.014], [0.0, 0.0, 0.0], Vector3(0, 0.2, 0), 1.6, 0.5, 0.35, 0.5, 0.0, 0.46, 0.54)
		var ln := rng.randf_range(0.55, 0.85)
		var path := [top - out * ln * 0.12 + Vector3(0, 0.03, 0)]
		var sides := [side * ln * 0.10]
		var lift := [0.0]
		var dir := (out + Vector3(0, -0.25, 0)).normalized()
		for q in range(1, 5):
			path.append(path[-1] + dir * ln / 4.0)
			dir = (dir + Vector3(0, -0.34, 0)).normalized()
			sides.append(side * ln * [0.0, 0.42, 0.40, 0.25, 0.02][q])
			lift.append(-ln * 0.06)
		Trees.strip(leaves, path, sides, lift, Vector3(0, up - 0.5, 0), 1.6, 0.85, rng.randf(), 0.75)
	return Trees._finish(null, leaves, null, Trees.leaf_material("bigleaf", Color(0.74, 0.98, 0.66), 0.0, 0.7, 0.35))


## Low herbs: small sprays of leaves standing on the ground, leaning out.
static func _herb(rng: RandomNumberGenerator) -> ArrayMesh:
	var leaves = Trees._leaf_mb()
	for k in 11:
		var a := k * 2.39996
		var o := Vector3(cos(a), 0, sin(a))
		var far := sqrt(k / 11.0) * 0.62
		var s := rng.randf_range(0.20, 0.34)
		var up := (Vector3.UP + o * rng.randf_range(0.25, 0.9)).normalized() * s
		var rt := Vector3(-o.z, 0, o.x).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * s * 1.15
		Trees.card(leaves, o * far + up * 0.86, rt, up, Vector3(0, -0.5, 0), 0.8, 0.7, rng.randf(), Rect2(0, 0, 1, 1), 0.6, 0.6)
	return Trees._finish(null, leaves, null, Trees.leaf_material("bush", Color(0.90, 1.08, 0.74), 0.0, 0.5, 0.3))


## A gorilla's nest: fronds and leafy twigs bent round in a ring, pressed flat in the middle.
static func _nest(rng: RandomNumberGenerator) -> ArrayMesh:
	var leaves = Trees._leaf_mb()
	for k in 40:
		var a := k * TAU / 40.0 * 3.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(0.78, 1.16)
		var y := 0.06 + 0.26 * (1.0 - absf(r - 0.96) / 0.22) * rng.randf_range(0.6, 1.1)
		var path := []
		var sides := []
		var lift := []
		for q in 5:
			var b := a + q * 0.24
			var out := Vector3(cos(b), 0, sin(b))
			path.append(out * (r + rng.randf_range(-0.03, 0.03)) + Vector3(0, maxf(y - absf(q - 2.0) * 0.035, 0.03), 0))
			sides.append((out * 0.8 + Vector3(0, 0.45, 0)).normalized() * 0.17 * sin(PI * (0.12 + 0.80 * q / 4.0)))
			lift.append(0.03)
		Trees.strip(leaves, path, sides, lift, Vector3(0, -0.6, 0), 40.0, 0.8, rng.randf(), 0.7, 0.55 if k % 5 == 0 else 0.0)
	for k in 26:                                                   # sprays sticking out of it
		var a := k * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var fr: Array = Trees._random_frame(rng, out * 0.5 + Vector3.UP, 0.4)
		var s := rng.randf_range(0.22, 0.38)
		Trees.card(leaves, out * rng.randf_range(0.80, 1.22) + Vector3(0, rng.randf_range(0.10, 0.27), 0), fr[0] * s, fr[1] * s, Vector3(0, -0.6, 0), 40.0, 0.75, rng.randf(), Rect2(0, 0, 1, 1), 0.7, 0.4)
	return Trees._finish(null, leaves, null, Trees.leaf_material("fern", Color(0.98, 1.0, 0.72), 0.0, 0.45, 0.35))


## A young tree: a thin stem and a few sprays of leaves.
static func _sapling(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	var H := 3.4
	Trees.tube(bark, [Vector3(0, -0.2, 0), Vector3(0.05, H * 0.5, 0.03), Vector3(-0.04, H, 0)], [0.035, 0.026, 0.010], 5, H, 1.0)
	for k in 17:
		var t := lerpf(0.30, 1.0, k / 16.0)
		var a := k * 2.39996
		var c := Vector3(cos(a), 0.15, sin(a)) * lerpf(0.75, 0.2, t) + Vector3(0, H * t, 0)
		var fr: Array = Trees._random_frame(rng, Vector3(cos(a), 1.3, sin(a)), 0.4)
		var s := rng.randf_range(0.42, 0.68)
		Trees.card(leaves, c, fr[0] * s, fr[1] * s, Vector3(0, c.y - 0.5, 0), H, 0.85, rng.randf(), Rect2(0, 0, 1, 1), 0.6, 1.0)
	return Trees._finish(bark, leaves, Trees.bark_material(4, Color(0.42, 0.38, 0.30), Color(0.25, 0.22, 0.17), 0.3, 0.0), Trees.leaf_material("tropical", Color(1.05, 1.12, 0.80), 0.0, 0.7, 0.35))


static var _bunch: Mesh

## A ripe bunch: four rows of small wild bananas curving up round their stalk, the flower hanging under them.
static func bunch() -> Mesh:
	if _bunch:
		return _bunch
	var r := RandomNumberGenerator.new()
	r.seed = 6
	var m := Kit.Geo.new()
	m.tube(Vector3(0, 0.32, 0), Vector3(0, -0.34, 0), 0.035, 0.022, 6, Kit.C(Kit.PLAIN, 0.42, 0.46, 0.18), false, true)
	for row in 5:
		var n := 9 - row
		var y := 0.22 - row * 0.115
		for k in n:
			var a := (k + row * 0.5) * TAU / n + r.randf_range(-0.1, 0.1)
			var out := Vector3(cos(a), 0, sin(a))
			var c := Color(0.90, 0.68, 0.08).lerp(Color(0.62, 0.62, 0.12), clampf(row * 0.13 + r.randf_range(-0.1, 0.2), 0.0, 1.0))
			var last := out * 0.03 + Vector3(0, y, 0)
			for q in 4:
				var t := (q + 1) / 4.0
				var p := out * (0.03 + 0.135 * sin(t * 1.9)) + Vector3(0, y - 0.045 * sin(t * PI) + 0.10 * t * t, 0)
				m.tube(last, p, [0.012, 0.024, 0.026, 0.021][q], [0.024, 0.026, 0.021, 0.007][q], 6, Kit.CK(Kit.PLAIN, c if q < 3 else c.lerp(Color(0.25, 0.18, 0.06), 0.4)), false, q == 3)
				last = p
	m.tube(Vector3(0, -0.34, 0), Vector3(0, -0.56, 0), 0.012, 0.010, 5, Kit.C(Kit.PLAIN, 0.42, 0.46, 0.18))
	m.dome(Vector3(0, -0.62, 0), Vector3(0.05, 0.10, 0.05), 8, 6, Kit.C(Kit.PLAIN, 0.38, 0.10, 0.20), -PI * 0.5)
	_bunch = m.mesh(Kit.material())
	return _bunch


static var _shade_mat: ShaderMaterial

## What throws a tree's shadow: a few big leaf cards and a plain trunk, one surface. (The trees themselves throw none: their
## many small cards would be drawn again for each of the sun's four shadow maps.)
static func shade_mesh(kind: String) -> Mesh:
	var key := "shade_" + kind
	if _made.has(key):
		return _made[key]
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) & 0x7fffffff
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, leafy: bool) -> void:
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		var p := [a, b, c, d]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[k] if leafy else Vector2(-1, -1))
			st.set_normal(Vector3.UP)
			st.add_vertex(p[k])
	var trunk := func(h: float, r0: float, r1: float) -> void:
		for k in 6:
			var a := Vector3(cos(k * TAU / 6.0), 0, sin(k * TAU / 6.0))
			var b := Vector3(cos((k + 1) * TAU / 6.0), 0, sin((k + 1) * TAU / 6.0))
			quad.call(a * r1 + Vector3(0, h, 0), b * r1 + Vector3(0, h, 0), b * r0, a * r0, false)
	var cloud := func(c: Vector3, rad: Vector3, n: int, size: float) -> void:
		for k in n:
			var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1), r.randf_range(-1, 1)).normalized() * r.randf_range(0.3, 0.9)
			var fr: Array = Trees._random_frame(r, Vector3(d.x, 1.4, d.z), 0.6)
			var o := c + d * rad
			var u: Vector3 = fr[0] * size
			var v: Vector3 = fr[1] * size
			quad.call(o - u + v, o + u + v, o + u - v, o - u - v, true)
	match kind:
		"giant0", "giant1", "giant2", "giant3":
			var g: Dictionary = GIANTS[int(kind.right(1))]
			var h: float = g["h"]
			trunk.call(h * 0.84, g["r"], float(g["r"]) * 0.45)
			for f: Array in g["fins"]:
				quad.call(Vector3(0, f[2], 0), fin_p(f[0], f[1], g["r"], 0.4) + Vector3(0, fin_y(f[2], 0.4), 0), fin_p(f[0], f[1], g["r"], 1.0), Vector3.ZERO, false)
			for k in 8:
				var a := k * TAU / 8.0
				cloud.call(Vector3(cos(a), 0, sin(a)) * float(g["crown"]) * 0.68 + Vector3(0, h * 0.87, 0), Vector3(3.0, 1.4, 3.0), 4, 2.3)
			cloud.call(Vector3(0, h * 0.92, 0), Vector3(4.2, 1.4, 4.2), 7, 2.5)
		"tall":
			trunk.call(17.0, 0.36, 0.14)
			cloud.call(Vector3(0.4, 18.5, 0), Vector3(5.0, 2.6, 5.0), 24, 2.1)
		"thin":
			trunk.call(6.0, 0.12, 0.05)
			cloud.call(Vector3(0.2, 7.0, 0), Vector3(2.0, 1.6, 2.0), 11, 1.35)
		_:                                                           # palms: a star of drooping fronds
			var h := 11.8 if kind == "palm" else 2.3
			if kind == "palm":
				trunk.call(h, 0.24, 0.20)
			for k in 11:
				var a := k * TAU / 11.0
				var o := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-o.z, 0, o.x) * 0.55
				var m := Vector3(0, h, 0) + o * 2.2 + Vector3(0, 1.0 if kind != "palm" else 0.5, 0)
				quad.call(Vector3(0, h, 0) - side * 0.4, Vector3(0, h, 0) + side * 0.4, m + side, m - side, false)
				quad.call(m - side, m + side, m + o * 2.2 + side * 0.3 - Vector3(0, 1.1, 0), m + o * 2.2 - side * 0.3 - Vector3(0, 1.1, 0), false)
	if _shade_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode cull_disabled, unshaded;\nuniform sampler2D leaf_tex : filter_linear_mipmap;\nvoid fragment() {\n\tALBEDO = vec3(0.0);\n\tALPHA = UV.x < 0.0 ? 1.0 : texture(leaf_tex, UV).a;\n\tALPHA_SCISSOR_THRESHOLD = 0.5;\n}\n"
		_shade_mat = ShaderMaterial.new()
		_shade_mat.shader = sh
		_shade_mat.set_shader_parameter("leaf_tex", Trees.leaf_texture("tropical"))
	st.index()
	st.set_material(_shade_mat)
	_made[key] = st.commit()
	return _made[key]


## Draw the big ones: list = {kind: [Transform3D, ...]}. Returns [triangles, groups].
func plant(list: Dictionary, q: int) -> Array:
	var tris := 0
	var shade := {}
	for kind: String in list:
		var low: bool = kind.begins_with("thin") or kind in ["raffia", "banana", "bigleaf", "nest"]
		tris += _groups(kind, list[kind], mesh(kind), 60.0 if low else 80.0, [80.0, 105.0, 125.0][q] if low else 0.0, false)
		if kind in ["bigleaf", "nest"] or q == 0 and low:
			continue
		var as_: Array = {"tall2": ["tall", 0.77], "thin2": ["thin", 0.68], "banana": ["raffia", 0.8]}.get(kind, [kind, 1.0])
		if not shade.has(as_[0]):
			shade[as_[0]] = []
		for xf: Transform3D in list[kind]:
			shade[as_[0]].append(Transform3D(xf.basis.scaled(Vector3.ONE * float(as_[1])), xf.origin))
	for kind: String in shade:
		_groups(kind, shade[kind], shade_mesh(kind), 105.0, 110.0 if kind in ["thin", "raffia"] else 0.0, true)
	return [tris, get_child_count()]


func _groups(kind: String, list: Array, m: Mesh, sq: float, far: float, shade: bool) -> int:
	var by := {}
	for xf: Transform3D in list:
		if shade and (absf(xf.origin.x) > ground.half.x + 40.0 or absf(xf.origin.z) > ground.half.y + 40.0):
			continue
		var key := Vector2i(floori(xf.origin.x / sq), floori(xf.origin.z / sq))
		if not by.has(key):
			by[key] = []
		by[key].append(xf)
	for key: Vector2i in by:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = by[key].size()
		for k in by[key].size():
			mm.set_instance_transform(k, by[key][k])
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s%s_%d_%d" % ["Shade_" if shade else "", kind, key.x, key.y]
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far > 0.0:
			mi.visibility_range_end = far
			mi.visibility_range_end_margin = 6.0
		add_child(mi)
	return Trees.triangles(m) * list.size()


# ================================================================ the soft ones
func setup(g, keep: Array, q: int, now: bool) -> void:
	ground = g
	quality = q
	_keep = keep
	if now:
		_grow()
		_draw_soft()
	else:
		_task = WorkerThreadPool.add_task(_grow, false, "ferns")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Is everything there yet? (for pictures)
func grown() -> bool:
	return _task < 0


func _process(_dt: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_draw_soft()
	set_process(false)


func _grow() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var keep := {}                                                # houses and roots by squares of 6 m
	for e: Array in _keep:
		for i in range(floori((float(e[0]) - float(e[2])) / 6.0), floori((float(e[0]) + float(e[2])) / 6.0) + 1):
			for j in range(floori((float(e[1]) - float(e[2])) / 6.0), floori((float(e[1]) + float(e[2])) / 6.0) + 1):
				var c := Vector2i(i, j)
				if not keep.has(c):
					keep[c] = []
				keep[c].append(e)
	var some: float = [0.55, 0.85, 1.0][quality]
	var y0 := -40.0
	while y0 < ground.half.y * 2.0 + 40.0:
		var x0 := -40.0
		while x0 < ground.half.x * 2.0 + 40.0:
			var by := {}
			var y := y0
			while y < y0 + SQUARE - 0.01:
				var x := x0
				while x < x0 + SQUARE - 0.01:
					_one(by, x + r.randf() * CELL, y + r.randf() * CELL, r, keep, some)
					x += CELL
				y += CELL
			for kind: String in by:
				_bits.append([kind, Vector2(x0, y0), by[kind]])
			x0 += SQUARE
		y0 += SQUARE


func _one(by: Dictionary, x: float, y: float, r: RandomNumberGenerator, keep: Dictionary, some: float) -> void:
	var dice := r.randf()
	var pick := r.randf()
	var s := r.randf()
	var turn := r.randf() * TAU
	var lean := Vector2(r.randf() - 0.5, r.randf() - 0.5) * 0.22
	if dice > some:
		return
	var c: Color = ground.at_mask(x, y)
	var g: float = ground.green(x, y)
	var kind := ""
	var patch: float = ground.noise.get_noise_2d(x * 1.7 + 200.0, y * 1.7)
	if c.a > 0.45 and c.r < 0.4 and c.g < 0.4 and c.b < 0.2:        # open ground: grass and herbs
		var quiet := 0.0                                            # the gorillas' clearing is pressed flat
		for e: Array in ground.plan["clear"]:
			if Vector2(x - float(e[1]), y - float(e[2])).length() < float(e[3]) - 1.5:
				quiet = 1.0
		if ground.nature(x, y) < 0.2 or quiet > 0.0 and dice / some > 0.30:
			return
		kind = "grass" if pick < 0.80 + patch * 0.6 else ("herb" if pick < 0.985 else "fern")
		s = (0.42 + 0.42 * s) * (1.0 - 0.35 * quiet)
	else:
		if g < 0.06 or dice / some > g * 1.15 + 0.04:
			return
		var t := pick
		for k: String in SOFT:
			var share: float = SOFT[k][1]
			if k == "fern":
				share *= 1.0 + patch * 1.6
			elif k == "bigleaf" or k == "arum":
				share *= 1.0 - patch * 1.8
			if t < share:
				kind = k
				break
			t -= share
		if kind == "":
			return
		s = lerpf(SOFT[kind][2], SOFT[kind][3], s) * (0.55 + 0.45 * smoothstep(0.1, 0.8, g))
		if kind != "herb":                                          # nothing big hangs over a path or a road
			var w := 1.25 * s
			for e: Vector2 in [Vector2(w, 0), Vector2(-w, 0), Vector2(0, w), Vector2(0, -w)]:
				var c2: Color = ground.at_mask(x + e.x, y + e.y)
				if maxf(c2.r, c2.g) > 0.42:
					if kind != "fern":
						return
					s = minf(s, 0.55)
	for e: Array in keep.get(Vector2i(floori(x / 6.0), floori(y / 6.0)), []):
		if Vector2(x - float(e[0]), y - float(e[1])).length_squared() < float(e[2]) * float(e[2]):
			return
	if not by.has(kind):
		by[kind] = PackedFloat32Array()
	var bs := Basis(Vector3(1, 0, 0), lean.x) * Basis(Vector3(0, 0, 1), lean.y) * Basis(Vector3.UP, turn)
	bs = bs.scaled(Vector3(s, s, s))
	var b: PackedFloat32Array = by[kind]
	b.append_array(PackedFloat32Array([bs.x.x, bs.y.x, bs.z.x, ground.wx(x), bs.x.y, bs.y.y, bs.z.y, ground.nature(x, y) - 0.03, bs.x.z, bs.y.z, bs.z.z, ground.wz(y)]))
	by[kind] = b


## The leaves' shader, with one line more: plants shrink into the ground between fade_start and fade_end.
static func _soft_material(src: Material, far: float) -> Material:
	if not src is ShaderMaterial:
		return src
	if _soft_shader == null:
		_soft_shader = Shader.new()
		_soft_shader.code = Trees.LEAF_SHADER.code.replace("	vec3 wpos = (MODEL_MATRIX", "	VERTEX *= 1.0 - smoothstep(fade_start, fade_end, dist);\n	vec3 wpos = (MODEL_MATRIX").replace("varying vec3 v_inst;", "uniform float fade_start = 30.0;\nuniform float fade_end = 50.0;\nvarying vec3 v_inst;")
	var m := (src as ShaderMaterial).duplicate() as ShaderMaterial
	if m.shader == Trees.LEAF_SHADER:
		m.shader = _soft_shader
	elif m.shader == Trees.GRASS_SHADER:
		if _grass_shader == null:
			_grass_shader = Shader.new()
			_grass_shader.code = Trees.GRASS_SHADER.code.replace("SPECULAR = 0.3;", "SPECULAR = 0.04;")
		m.shader = _grass_shader
	m.set_shader_parameter("fade_start", far * 0.62)
	m.set_shader_parameter("fade_end", far)
	return m


func _draw_soft() -> void:
	var made := {}
	for e: Array in _bits:
		var kind: String = e[0]
		var far: float = (SOFT[kind][0] if SOFT.has(kind) else 62.0) * [0.62, 0.82, 1.0][quality]
		if not made.has(kind):
			var m: Mesh = (Trees.grass_mesh("jungle") if kind == "grass" else mesh(kind)).duplicate()
			for k in m.get_surface_count():
				m.surface_set_material(k, _soft_material(m.surface_get_material(k), far))
				if kind == "grass":
					for g: Array in [["grass_lush", Color(0.36, 0.45, 0.15)], ["grass_dry", Color(0.55, 0.53, 0.24)], ["grass_dark", Color(0.24, 0.35, 0.11)], ["dryness", 0.34], ["brightness", 1.1]]:
						(m.surface_get_material(k) as ShaderMaterial).set_shader_parameter(g[0], g[1])
			made[kind] = m
		var b: PackedFloat32Array = e[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = made[kind]
		mm.instance_count = b.size() / 12
		mm.buffer = b
		var mi := MultiMeshInstance3D.new()
		mi.name = "Soft_%s" % kind
		mi.multimesh = mm
		mi.visibility_range_end = far + SQUARE * 0.72
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_bits.clear()
