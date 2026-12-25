extends Node3D
## What grows at Sloth Border (level 7): the Amazon. Two halves:
##   the big ones   kapoks with roots like walls, tall trees (some in yellow flower), cecropias (what sloths eat), palms:
##                  place_jungle_props.gd says where they stand (they have solid trunks), plant() draws them. Near you each
##                  tree is itself; further off it is a light twin of 40 to 130 triangles, which also throws its shadow
##   the soft ones  ferns, elephant ears, heliconias in flower, bromeliads, bushes, herbs, grass: scattered on a worker thread
##                  where the ground's mask says it's green. You walk through them. Nothing of it is made without a screen
## Everything is a MultiMesh per square; the soft ones shrink into the ground with distance.

const Kit := preload("res://scripts/line/town_kit.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")

## The kapoks: height, trunk radius, crown radius, and their roots [direction (radians), how far out, how high].
const KAPOKS := [
	{"h": 46.0, "r": 1.35, "crown": 13.5, "fins": [[0.15, 5.2, 6.4], [1.40, 4.0, 4.6], [2.60, 5.6, 7.2], [3.85, 4.2, 5.0], [5.10, 4.8, 6.0]]},
	{"h": 41.0, "r": 1.15, "crown": 12.0, "fins": [[0.40, 4.2, 4.8], [1.50, 3.6, 5.6], [2.45, 4.6, 4.2], [3.60, 4.0, 5.8], [4.60, 3.4, 4.0], [5.60, 4.5, 5.2]]},
	{"h": 50.0, "r": 1.50, "crown": 14.5, "fins": [[0.0, 6.0, 8.2], [1.70, 5.2, 6.6], [3.20, 6.2, 7.6], [4.80, 5.0, 6.2]]},
]
const TRUNK := {"tall": 0.36, "tall2": 0.30, "gold": 0.32, "thin": 0.12, "thin2": 0.10, "cecropia": 0.15, "acai": 0.20, "low_palm": 0.24}
const SHADED := ["kapok0", "kapok1", "kapok2", "tall", "tall2", "gold", "cecropia", "acai", "thin", "thin2", "low_palm"]
const NEAR := 56.0                             # squares for the trees near you, and for their light twins
const WIDE := 96.0
const SQUARE := 48.0                           # and for the soft ones
const CELL := 1.35

## soft kind -> [how far it's seen at Best, share of the plants in the forest, size from, size to]
const SOFT := {
	"fern": [50.0, 0.27, 0.55, 1.25], "arum": [52.0, 0.14, 0.60, 1.25], "heliconia": [70.0, 0.045, 0.80, 1.20], "bigleaf": [60.0, 0.06, 0.50, 1.05],
	"bromeliad": [44.0, 0.05, 0.60, 1.15], "shrub": [70.0, 0.07, 0.50, 0.95], "sapling": [72.0, 0.05, 0.75, 1.30], "herb": [32.0, 0.31, 0.6, 1.25],
}
const FLOWER_FAR := 46.0

static var _made := {}
static var _shaders := {}

var ground                                  # place_jungle_ground.gd
var quality := 1
var _task := -1
var _bits: Array = []                       # [kind, PackedFloat32Array (12 numbers a plant)]
var _keep: Array = []                       # [x, y, r] nothing soft here


# ================================================================ the big ones
static func mesh(kind: String) -> Mesh:
	if _made.has(kind):
		return _made[kind]
	var r := RandomNumberGenerator.new()
	r.seed = hash("amazon " + kind) & 0x7fffffff
	var m: Mesh
	var pale := Color(0.62, 0.60, 0.53)
	match kind:
		"kapok0", "kapok1", "kapok2": m = _kapok(r, KAPOKS[int(kind.right(1))])
		"tall": m = Trees._broadleaf(r, {"h": 29.0, "r": 0.36, "fork": 16.5, "crown": Vector3(0.4, 23.5, 0), "cr": Vector3(6.6, 3.9, 6.6), "limbs": 7, "cards": 150, "size": [3.0, 4.4], "leaf": "tropical",
			"tint": _tint("tall"), "bark": 4, "bark_a": pale, "bark_b": Color(0.36, 0.33, 0.26), "moss": 0.6})
		"tall2": m = Trees._broadleaf(r, {"h": 23.0, "r": 0.30, "fork": 11.5, "crown": Vector3(-0.5, 18.0, 0.4), "cr": Vector3(5.6, 4.2, 5.2), "limbs": 6, "cards": 132, "size": [2.6, 3.9], "leaf": "tropical",
			"tint": _tint("tall2"), "bark": 4, "bark_a": Color(0.46, 0.40, 0.31), "bark_b": Color(0.25, 0.21, 0.15), "moss": 0.8})
		"gold": m = Trees._broadleaf(r, {"h": 27.0, "r": 0.32, "fork": 15.0, "crown": Vector3(0.2, 21.5, -0.3), "cr": Vector3(5.6, 3.4, 5.6), "limbs": 7, "cards": 150, "size": [2.3, 3.4], "leaf": "bush",
			"tint": _tint("gold"), "bark": 4, "bark_a": Color(0.46, 0.42, 0.35), "bark_b": Color(0.26, 0.23, 0.18), "moss": 0.4})
		"thin": m = Trees._broadleaf(r, {"h": 10.5, "r": 0.12, "fork": 4.6, "crown": Vector3(0.2, 7.8, 0), "cr": Vector3(2.7, 2.3, 2.7), "limbs": 4, "cards": 56, "size": [1.7, 2.6], "leaf": "tropical",
			"tint": _tint("thin"), "bark": 4, "bark_a": Color(0.48, 0.44, 0.35), "bark_b": Color(0.27, 0.24, 0.18), "moss": 0.6})
		"thin2": m = Trees._broadleaf(r, {"h": 7.0, "r": 0.10, "fork": 2.7, "crown": Vector3(0, 5.0, 0.2), "cr": Vector3(2.1, 2.0, 2.1), "limbs": 4, "cards": 48, "size": [1.4, 2.1], "leaf": "tropical",
			"tint": _tint("thin2"), "bark": 4, "bark_a": Color(0.42, 0.38, 0.30), "bark_b": Color(0.25, 0.22, 0.17), "moss": 0.5})
		"cecropia": m = _cecropia(r)
		"acai": m = _acai(r)
		"low_palm": m = Trees._palm(r, {"h": 1.5, "lean": 0.10, "fronds": 14, "flen": 4.4, "fw": 0.85, "r": 0.20, "leaf": "palm", "tint": _tint("low_palm"), "dead": 1, "nuts": false})
		"fern": m = Trees._fern(r, 10, 1.35, "fern", Color(0.98, 1.24, 0.72))
		"bigleaf": m = Trees._banana(r, 1.9, 6)
		"arum": m = _arum(r)
		"heliconia": m = _heliconia(r)
		"bromeliad": m = _bromeliad(r)
		"shrub": m = Trees._dome(r, 1.7, Vector3(1.35, 1.0, 1.35), 32, [1.1, 1.7], "tropical", Color(0.98, 1.22, 0.68), 0.0)
		"sapling": m = _sapling(r)
		"herb": m = _herb(r)
		"flowers": m = _flowers(r)
	for k in m.get_surface_count():                                 # against the low sun they glow green, they don't shine white
		var mat := m.surface_get_material(k) as ShaderMaterial
		if mat and mat.shader == Trees.LEAF_SHADER:
			mat = mat.duplicate()
			mat.set_shader_parameter("leaf_specular", 0.12)
			mat.set_shader_parameter("leaf_roughness", 0.85)
			if TRUNK.has(kind) or kind.begins_with("kapok"):        # (the light twins take over long before)
				mat.set_shader_parameter("lod_near", 50.0)
				mat.set_shader_parameter("lod_far", 400.0)
			(m as ArrayMesh).surface_set_material(k, mat)
	_made[kind] = m
	return m


static func _tint(kind: String) -> Color:
	return {"kapok": Color(1.02, 1.20, 0.70), "tall": Color(0.92, 1.18, 0.66), "tall2": Color(1.18, 1.34, 0.62), "gold": Color(3.3, 1.72, 0.45), "thin": Color(1.08, 1.32, 0.68), "thin2": Color(0.90, 1.20, 0.62),
		"cecropia": Color(0.98, 1.16, 0.80), "acai": Color(0.74, 1.06, 0.62), "low_palm": Color(0.76, 1.14, 0.62)}.get(kind.rstrip("0123456789") if kind.begins_with("kapok") else kind, Color(1, 1.1, 0.8))


## A kapok: pale and smooth, roots like curved walls, then nothing but trunk, and an umbrella of leaves over all the others.
static func _kapok(rng: RandomNumberGenerator, d: Dictionary) -> ArrayMesh:
	var H: float = d["h"]
	var R: float = d["r"]
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	var top := H * 0.76
	var pts := [Vector3(0, -0.8, 0), Vector3(0, 0, 0), Vector3(0, 1.4, 0)]
	var radii := [R * 1.25, R * 1.12, R]
	for k in range(1, 9):
		var t := k / 8.0
		pts.append(Trees._wobble(rng, Vector3(0, lerpf(1.4, top, t), 0), 0.16 * t))
		radii.append(lerpf(R, R * 0.52, t))
	Trees.tube(bark, pts, radii, 14, H, 4.0, 0.0, 0.6)
	for f: Array in d["fins"]:
		_fin(bark, f[0], f[1], f[2], R, 0.17)
		var a := float(f[0]) + rng.randf_range(0.35, 0.6)              # thinner roots running along the ground between them
		var ln := rng.randf_range(3.0, 5.4)
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		Trees.tube(bark, [o * R * 0.8 + Vector3(0, 0.45, 0), o * (R + ln * 0.3) + s * 0.25 + Vector3(0, 0.17, 0), o * (R + ln * 0.65) - s * 0.3 + Vector3(0, 0.07, 0), o * (R + ln) + s * 0.1 - Vector3(0, 0.12, 0)], [0.26, 0.18, 0.12, 0.05], 6, H, 1.0)
	var cr: float = d["crown"]
	var cc := Vector3(0, H * 0.89, 0)
	var clouds := []
	for k in 9:
		var a := k * TAU / 9.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var start := Vector3(0, top - rng.randf_range(0.0, H * 0.10), 0)
		var tip := cc + out * cr * rng.randf_range(0.56, 0.84) + Vector3(0, rng.randf_range(-1.6, 1.0), 0)
		var m := start.lerp(tip, 0.45) + Vector3(0, rng.randf_range(0.8, 2.0), 0)
		Trees.tube(bark, [start, m, tip], [R * 0.36, R * 0.22, 0.08], 6, H, 1.0, top)
		clouds.append([tip + Vector3(0, 0.6, 0), Vector3(4.1, 1.7, 4.1)])
		for q in 2:
			var tw := tip + Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.2, 1.6), rng.randf_range(-2.6, 2.6))
			Trees.tube(bark, [m.lerp(tip, 0.55), tw], [0.10, 0.03], 4, H, 1.0, top)
	for k in 5:
		var a := k * TAU / 5.0 + 0.5
		clouds.append([cc + Vector3(cos(a) * cr * 0.30, 2.0, sin(a) * cr * 0.30), Vector3(3.9, 1.7, 3.9)])
	for c: Array in clouds:
		for k in 22:
			var pos := Trees._shell(rng, c[0], c[1], pow(rng.randf_range(0.3, 1.0), 0.6), -0.45)
			var rel: Vector3 = pos - (c[0] as Vector3)
			var fr: Array = Trees._random_frame(rng, rel + Vector3(0, 2.2, 0), 0.75)
			var s := rng.randf_range(1.35, 2.1)
			Trees.card(leaves, pos, fr[0] * s, fr[1] * s, (c[0] as Vector3) - Vector3(0, 2.0, 0), H, clampf(0.55 + rel.y * 0.22, 0.25, 1.0), rng.randf(), Rect2(0, 0, 1, 1), 0.75, 0.8)
	for k in 9:                                                    # lianas, thick and thin
		var a := rng.randf() * TAU
		var p0 := Vector3(cos(a), 0, sin(a)) * rng.randf_range(R + 0.7, cr * 0.60) + Vector3(0, H * rng.randf_range(0.70, 0.84), 0)
		var low := rng.randf_range(0.0, 7.5)
		var p1 := Vector3(p0.x * rng.randf_range(0.5, 1.05), low, p0.z * rng.randf_range(0.5, 1.05))
		var way := []
		var rr := []
		var th := rng.randf_range(0.022, 0.065)
		for q in 9:
			var t := q / 8.0
			way.append(p0.lerp(p1, t) + Vector3(sin(t * 5.0 + k) * 0.35, 0, cos(t * 4.0 + k * 2.0) * 0.35) * sin(t * PI))
			rr.append(th)
		Trees.tube(bark, way, rr, 5, H, 1.0)
		if k < 4:                                                  # and some with leaves climbing them
			for q in 8:
				var c: Vector3 = (way[1] as Vector3).lerp(way[8], q / 8.0)
				var fr: Array = Trees._random_frame(rng, Vector3(c.x, 0.4, c.z), 0.8)
				Trees.card(leaves, c, fr[0] * 0.75, fr[1] * 0.75, Vector3(0, c.y, 0), H, 0.6, rng.randf(), Rect2(0, 0, 1, 1), 0.6, 0.7)
	for k in 26:                                                   # climbers with big leaves up the first ten metres of the trunk
		var a := rng.randf() * TAU
		var y := pow(rng.randf(), 0.8) * 13.0 + 1.6
		var c := Vector3(cos(a), 0, sin(a)) * lerpf(R * 1.02, R * 0.84, y / 15.0) * 1.08 + Vector3(0, y, 0)
		var fr: Array = Trees._random_frame(rng, Vector3(c.x, 0.7, c.z), 0.5)
		var s := rng.randf_range(0.32, 0.72)
		Trees.card(leaves, c, fr[0] * s, fr[1] * s, Vector3(0, y - 0.6, 0), H, 0.75, rng.randf(), Rect2(0, 0, 1, 1), 0.7, 0.4)
	var lm: ShaderMaterial = Trees.leaf_material("tropical", _tint("kapok"), 0.0, 0.85, 0.3)
	return Trees._finish(bark, leaves, Trees.bark_material(4, Color(0.66, 0.64, 0.56), Color(0.42, 0.40, 0.33), 0.45, 0.0), lm)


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
		rows.append([p + side * sin(t * PI * 1.5) * 0.12, side, fin_y(hgt, t), thick * lerpf(1.0, 0.62, t), t])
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


## Where a cecropia's arms end: [foot, tip] (the lowest one is a sloth's favourite seat).
const ARMS := [[Vector3(0, 4.4, 0), Vector3(1.5, 5.6, 0.5)], [Vector3(0, 6.0, 0), Vector3(-1.4, 7.6, 0.9)], [Vector3(0, 7.2, 0), Vector3(0.5, 8.9, -1.5)], [Vector3(0, 7.8, 0), Vector3(-0.8, 9.6, -1.0)], [Vector3(0, 9.0, 0), Vector3(0.2, 11.0, 0.3)]]

## A cecropia: a pale ringed pole with a few arms like a candlestick, an umbrella of big fingered leaves at the end of each.
static func _cecropia(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	var H := 11.4
	Trees.tube(bark, [Vector3(0, -0.4, 0), Vector3.ZERO, Vector3(0.05, 4.0, 0), Vector3(-0.04, 9.2, 0.03)], [0.20, 0.17, 0.14, 0.08], 8, H, 2.0)
	for e: Array in ARMS:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var m := a.lerp(b, 0.6) - Vector3(0, a.distance_to(b) * 0.16, 0)
		Trees.tube(bark, [a, m, b], [0.075, 0.06, 0.045], 6, H, 1.0)
		var n := 9
		for k in n:
			var an := k * TAU / n + rng.randf_range(-0.15, 0.15)
			var out := Vector3(cos(an), 0, sin(an))
			var side := Vector3(-out.z, 0, out.x)
			var ln := rng.randf_range(0.34, 0.60)
			var hub := b + out * ln + Vector3(0, rng.randf_range(0.0, 0.30), 0)
			Trees.strip(leaves, [b, hub], [side * 0.02, side * 0.02], [0.0, 0.0], b - Vector3(0, 1, 0), H, 0.7, 0.5, 0.6, 0.0, 0.47, 0.53)
			for f in 6:                                             # the fingers of one leaf
				var fa := an + (f - 2.5) * 0.42
				var fo := Vector3(cos(fa), -0.18 - absf(f - 2.5) * 0.05, sin(fa)).normalized()
				var fs := Vector3(-sin(fa), 0, cos(fa))
				var fl := rng.randf_range(0.62, 0.82) * (1.0 - absf(f - 2.5) * 0.10)
				Trees.strip(leaves, [hub, hub + fo * fl * 0.5, hub + fo * fl - Vector3(0, 0.12, 0)], [fs * 0.04, fs * 0.16, fs * 0.05], [0.0, -0.02, -0.02], b - Vector3(0, 1.2, 0), H, 0.85, rng.randf(), 0.7)
	return Trees._finish(bark, leaves, Trees.bark_material(3, Color(0.66, 0.64, 0.57), Color(0.42, 0.40, 0.34), 0.0, 0.0), Trees.leaf_material("bigleaf", _tint("cecropia"), 0.0, 0.8, 0.25))


## Açaí palms: three or four slim stems from one foot, each with a head of drooping feathers and a bunch of dark berries.
static func _acai(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	for s in 4:
		var a0 := s * TAU / 4.0 + 0.4
		var H: float = [12.4, 9.6, 7.2, 10.8][s]
		var o := Vector3(cos(a0), 0, sin(a0))
		var foot := o * 0.22
		var pts := [foot - Vector3(0, 0.3, 0)]
		var radii := [0.12]
		for k in 7:
			var t := k / 6.0
			pts.append(foot + o * H * 0.11 * pow(t, 1.6) + Vector3(0, H * t, 0))
			radii.append(lerpf(0.10, 0.065, t))
		Trees.tube(bark, pts, radii, 6, 12.0, 1.0, 0.0, 0.7)
		var top: Vector3 = pts[-1]
		Trees.tube(bark, [top, top + Vector3(0, 0.7, 0)], [0.085, 0.05], 6, 12.0, 1.0)
		for k in 3:
			var b := k * 2.1 + s
			var p := top + Vector3(cos(b), 0, sin(b)) * 0.12
			Trees.tube(bark, [p, p + Vector3(cos(b) * 0.30, -0.42, sin(b) * 0.30)], [0.05, 0.015], 4, 12.0, 1.0)
		for k in 9:
			var az := k * 2.39996 + rng.randf_range(-0.2, 0.2)
			var elev := lerpf(1.0, -0.05, k / 9.0)
			var out := Vector3(cos(az), 0, sin(az))
			var dir := (out * cos(elev) + Vector3(0, sin(elev), 0)).normalized()
			var path := [top + Vector3(0, 0.62, 0)]
			var sides := []
			var lift := []
			var ln := rng.randf_range(2.2, 2.9)
			for q in 5:
				var t := q / 4.0
				if q > 0:
					path.append(path[-1] + dir * ln / 4.0)
					dir = (dir + Vector3(0, -0.30 * (0.4 + t), 0)).normalized()
				var side := dir.cross(Vector3.UP).normalized()
				var wid := 0.52 * pow(sin(PI * (0.06 + 0.94 * t)), 0.6)
				sides.append(side * wid)
				lift.append(-wid * 0.7)
			Trees.strip(leaves, path, sides, lift, top, 12.0, 0.8, rng.randf(), 0.65)
	return Trees._finish(bark, leaves, Trees.bark_material(3, Color(0.50, 0.46, 0.39), Color(0.28, 0.25, 0.20), 0.0, 0.0), Trees.leaf_material("palm", _tint("acai"), 0.0, 0.7, 0.3))


# ================================================================ the soft ones' shapes
## Elephant ears: big hanging leaves on long stalks.
static func _arum(rng: RandomNumberGenerator) -> ArrayMesh:
	var leaves = Trees._leaf_mb()
	for k in 7:
		var a := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var up := rng.randf_range(0.70, 1.45)
		var far := rng.randf_range(0.30, 0.70)
		var top := out * far + Vector3(0, up, 0)
		var side := Vector3(-out.z, 0, out.x)
		Trees.strip(leaves, [Vector3.ZERO, out * far * 0.3 + Vector3(0, up * 0.55, 0), top], [side * 0.022, side * 0.018, side * 0.014], [0.0, 0.0, 0.0], Vector3(0, 0.2, 0), 1.6, 0.5, 0.35, 0.5, 0.0, 0.46, 0.54)
		var ln := rng.randf_range(0.60, 0.95)
		var path := [top - out * ln * 0.12 + Vector3(0, 0.03, 0)]
		var sides := [side * ln * 0.10]
		var lift := [0.0]
		var dir := (out + Vector3(0, -0.25, 0)).normalized()
		for q in range(1, 5):
			path.append(path[-1] + dir * ln / 4.0)
			dir = (dir + Vector3(0, -0.34, 0)).normalized()
			sides.append(side * ln * [0.0, 0.44, 0.41, 0.25, 0.02][q])
			lift.append(-ln * 0.06)
		Trees.strip(leaves, path, sides, lift, Vector3(0, up - 0.5, 0), 1.6, 0.85, rng.randf(), 0.75)
	return Trees._finish(null, leaves, null, Trees.leaf_material("bigleaf", Color(0.78, 1.12, 0.62), 0.0, 0.8, 0.35))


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
		Trees.card(leaves, o * far + up * 0.86, rt, up, Vector3(0, -0.5, 0), 0.8, 0.75, rng.randf(), Rect2(0, 0, 1, 1), 0.6, 0.6)
	return Trees._finish(null, leaves, null, Trees.leaf_material("bush", Color(0.94, 1.30, 0.66), 0.0, 0.6, 0.3))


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
	return Trees._finish(bark, leaves, Trees.bark_material(4, Color(0.42, 0.38, 0.30), Color(0.25, 0.22, 0.17), 0.3, 0.0), Trees.leaf_material("tropical", Color(1.12, 1.36, 0.70), 0.0, 0.8, 0.35))


## Petals and coloured leaves: strips whose colours sit in the vertices, one surface.
class Petals:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	## Along `path`, `wide` = half widths, the colour goes from c0 to c1.
	func strip(path: Array, side: Vector3, wide: Array, c0: Color, c1: Color) -> void:
		var b := v.size()
		for k in path.size():
			var d := ((path[mini(k + 1, path.size() - 1)] as Vector3) - (path[maxi(k - 1, 0)] as Vector3)).normalized()
			var nn := side.cross(d).normalized()
			if nn.y < 0.0:
				nn = -nn
			for s: float in [-1.0, 1.0]:
				v.append((path[k] as Vector3) + side * s * float(wide[k]))
				n.append((nn + side * s * 0.35).normalized())
				c.append(c0.lerp(c1, float(k) / maxf(path.size() - 1, 1)))
		for k in path.size() - 1:
			var q := b + k * 2
			i.append_array(PackedInt32Array([q, q + 2, q + 1, q + 1, q + 2, q + 3]))

	func onto(m: ArrayMesh, mat: Material) -> void:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, mat)


static func _petal_material() -> ShaderMaterial:
	if not _made.has("petal mat"):
		var sh := Shader.new()
		sh.code = PETAL
		var m := ShaderMaterial.new()
		m.shader = sh
		_made["petal mat"] = m
	return _made["petal mat"]


## A bromeliad: a rosette of straps, green outside, blazing red or pink in the middle.
static func _bromeliad(rng: RandomNumberGenerator) -> ArrayMesh:
	var p := Petals.new()
	for ring in 3:
		var n: int = [9, 8, 6][ring]
		for k in n:
			var a := (k + ring * 0.5) * TAU / n + rng.randf_range(-0.12, 0.12)
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x)
			var up: float = [0.35, 0.75, 1.5][ring]
			var ln: float = [0.62, 0.46, 0.26][ring] * rng.randf_range(0.88, 1.1)
			var d := (out + Vector3(0, up, 0)).normalized()
			var path := [out * 0.03 + Vector3(0, 0.02, 0)]
			for q in 3:
				path.append(path[-1] + d * ln / 3.0)
				d = (d + Vector3(0, -0.30 if ring < 2 else -0.12, 0)).normalized()
			var g := Color(0.16, 0.40, 0.08) if ring == 0 else (Color(0.62, 0.10, 0.08) if ring == 1 else Color(0.92, 0.14, 0.12))
			var g1 := Color(0.30, 0.56, 0.12) if ring == 0 else (Color(0.36, 0.46, 0.10) if ring == 1 else Color(0.98, 0.42, 0.16))
			p.strip(path, side, [0.035, 0.05, 0.042, 0.004], g, g1)
	var m := ArrayMesh.new()
	p.onto(m, _petal_material())
	return m


## A heliconia: paddles of leaves as tall as you, and red and yellow lobster claws between them.
static func _heliconia(rng: RandomNumberGenerator) -> ArrayMesh:
	var leaves = Trees._leaf_mb()
	for k in 8:
		var a := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var up := rng.randf_range(1.0, 1.7)
		var foot := out * rng.randf_range(0.04, 0.28)
		var top := foot + out * 0.16 + Vector3(0, up, 0)
		Trees.strip(leaves, [foot, foot.lerp(top, 0.5), top], [side * 0.03, side * 0.026, side * 0.02], [0.0, 0.0, 0.0], Vector3(0, 0.2, 0), 2.4, 0.55, 0.4, 0.5, 0.0, 0.46, 0.54)
		var ln := rng.randf_range(0.8, 1.15)
		var d := (out * 0.55 + Vector3.UP).normalized()
		var path := [top]
		var sides := [side * 0.03]
		var lift := [0.0]
		for q in range(1, 5):
			path.append(path[-1] + d * ln / 4.0)
			d = (d + Vector3(0, -0.22, 0) + out * 0.06).normalized()
			sides.append(side * [0.0, 0.15, 0.17, 0.12, 0.01][q])
			lift.append(-0.03)
		Trees.strip(leaves, path, sides, lift, Vector3(0, 0.8, 0), 2.4, 0.85, rng.randf(), 0.7)
	var m := Trees._finish(null, leaves, null, Trees.leaf_material("bigleaf", Color(0.86, 1.26, 0.60), 0.0, 0.85, 0.3))
	var p := Petals.new()
	for k in 3:
		var a := k * 2.1 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * 0.10
		var h: float = [1.45, 1.10, 0.85][k]
		p.strip([foot, foot + Vector3(0, h * 0.5, 0), foot + Vector3(0, h, 0) + out * 0.05], Vector3(-out.z, 0, out.x), [0.016, 0.014, 0.012], Color(0.24, 0.42, 0.10), Color(0.80, 0.20, 0.10))
		for q in 7:                                                # the claws, left and right
			var s := 1.0 if q % 2 == 0 else -1.0
			var o := foot + Vector3(0, h - 0.02 + q * 0.055, 0) + out * 0.05
			var d := (Vector3(-out.z, 0, out.x) * s + Vector3(0, 0.62, 0)).normalized()
			var ln := 0.24 * (1.0 - q * 0.09)
			p.strip([o, o + d * ln * 0.45 + Vector3(0, 0.02, 0), o + d * ln], Vector3(0, 0.75, 0) + out * 0.65, [0.030, 0.034, 0.003], Color(0.90, 0.10, 0.06), Color(1.0, 0.76, 0.10))
	p.onto(m, _petal_material())
	return m


## A handful of flowers in the grass: yellow, white, pink and red.
static func _flowers(rng: RandomNumberGenerator) -> ArrayMesh:
	var p := Petals.new()
	var cols := [Color(1.0, 0.78, 0.10), Color(0.96, 0.94, 0.88), Color(0.95, 0.36, 0.58), Color(0.92, 0.20, 0.12), Color(1.0, 0.58, 0.12)]
	for k in 9:
		var a := k * 2.39996
		var o := Vector3(cos(a), 0, sin(a)) * sqrt(k / 9.0) * 0.55
		var h := rng.randf_range(0.18, 0.42)
		var top := o + Vector3(rng.randf_range(-0.06, 0.06), h, rng.randf_range(-0.06, 0.06))
		p.strip([o, top], Vector3(0.008, 0, 0.004), [1.0, 0.8], Color(0.20, 0.44, 0.10), Color(0.30, 0.52, 0.14))
		p.strip([o, o + Vector3(cos(a + 1.0) * 0.10, h * 0.45, sin(a + 1.0) * 0.10)], Vector3(-sin(a + 1.0), 0, cos(a + 1.0)) * 0.03, [0.6, 1.0], Color(0.18, 0.42, 0.09), Color(0.32, 0.56, 0.14))
		var c: Color = cols[(k * 7 + 2) % 5]
		var r := rng.randf_range(0.045, 0.075)
		for q in 5:
			var b := q * TAU / 5.0 + k
			var d := Vector3(cos(b), 0.35, sin(b)).normalized()
			p.strip([top, top + d * r * 0.6, top + d * r], Vector3(-sin(b), 0, cos(b)), [0.004, r * 0.42, r * 0.22], c * 0.85, c)
	var m := ArrayMesh.new()
	p.onto(m, _petal_material())
	return m


# ================================================================ the light twins, which also throw the shadows
static func lite(kind: String) -> Mesh:
	var key := "lite " + kind
	if _made.has(key):
		return _made[key]
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) & 0x7fffffff
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var quad := func(p: Array, nn: Array, col: Color, leafy: bool) -> void:
		var b := v.size()
		var tx := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in 4:
			v.append(p[k])
			n.append(nn[k])
			c.append(col)
			uv.append(tx[k] if leafy else Vector2(-1, -1))
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var trunk := func(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides: int = 6) -> void:
		for k in sides:
			var d0 := Vector3(cos(k * TAU / sides), 0, sin(k * TAU / sides))
			var d1 := Vector3(cos((k + 1) * TAU / sides), 0, sin((k + 1) * TAU / sides))
			quad.call([b + d0 * r1, b + d1 * r1, a + d1 * r0, a + d0 * r0], [d0, d1, d1, d0], col, false)
	var cloud := func(o: Vector3, rad: Vector3, many: int, size: float, down: float) -> void:
		for k in many:
			var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 1), r.randf_range(-1, 1)).normalized() * r.randf_range(0.35, 0.95)
			var fr: Array = Trees._random_frame(r, Vector3(d.x, 1.2, d.z), 0.7)
			var p := o + d * rad
			var a: Vector3 = fr[0] * size
			var b: Vector3 = fr[1] * size
			var root := o - Vector3(0, down, 0)
			var ps := [p - a + b, p + a + b, p + a - b, p - a - b]
			quad.call(ps, ps.map(func(q: Vector3) -> Vector3: return (q - root).normalized()), Color(clampf(0.55 + d.y * 0.4, 0.25, 1.0), r.randf(), 0, 1), true)
	var frond := func(o: Vector3, dir: Vector3, ln: float, wide: float, droop: float) -> void:
		var side := dir.cross(Vector3.UP).normalized()
		var m := o + dir * ln * 0.5
		var e := m + (dir + Vector3(0, -droop, 0)).normalized() * ln * 0.5
		var up := Vector3.UP
		for q: Array in [[o, m, 0.3, 1.0, 1.0, 0.45], [m, e, 1.0, 0.35, 0.45, 0.0]]:
			var b := v.size()
			quad.call([(q[1] as Vector3) - side * wide * q[3], (q[1] as Vector3) + side * wide * q[3], (q[0] as Vector3) + side * wide * q[2], (q[0] as Vector3) - side * wide * q[2]], [up, up, up, up], Color(0.8, 0.5, 0, 1), true)
			for k in 4:
				uv[b + k] = [Vector2(0, q[5]), Vector2(1, q[5]), Vector2(1, q[4]), Vector2(0, q[4])][k]
	var pale := Color(0.60, 0.58, 0.51)
	var brown := Color(0.40, 0.36, 0.28)
	var leaf := "tropical"
	match kind:
		"kapok0", "kapok1", "kapok2":
			var g: Dictionary = KAPOKS[int(kind.right(1))]
			var h: float = g["h"]
			var R: float = g["r"]
			trunk.call(Vector3(0, -0.5, 0), Vector3(0, h * 0.88, 0), R * 1.05, R * 0.42, pale, 7)
			for f: Array in g["fins"]:
				var side := Vector3(-sin(float(f[0])), 0, cos(float(f[0])))
				quad.call([Vector3(0, f[2], 0), fin_p(f[0], f[1], R, 0.4) + Vector3(0, fin_y(f[2], 0.4), 0), fin_p(f[0], f[1], R, 1.0), Vector3.ZERO], [side, side, side, side], pale, false)
			for k in 9:
				var a := k * TAU / 9.0
				cloud.call(Vector3(cos(a), 0, sin(a)) * float(g["crown"]) * 0.70 + Vector3(0, h * 0.90, 0), Vector3(3.6, 1.5, 3.6), 5, 2.6, 2.0)
			cloud.call(Vector3(0, h * 0.94, 0), Vector3(5.4, 1.5, 5.4), 10, 2.8, 2.6)
		"tall", "gold", "tall2":
			var h: float = {"tall": 23.5, "gold": 21.5, "tall2": 18.0}[kind]
			var rad: Vector3 = {"tall": Vector3(6.0, 3.3, 6.0), "gold": Vector3(5.1, 2.9, 5.1), "tall2": Vector3(5.1, 3.6, 4.8)}[kind]
			trunk.call(Vector3(0, -0.4, 0), Vector3(0.3, h, 0), 0.36, 0.13, pale if kind == "tall" else brown)
			cloud.call(Vector3(0.3, h, 0), rad, 36, 2.3 if kind != "gold" else 1.9, 1.6)
			if kind == "gold":
				leaf = "bush"
		"thin", "thin2":
			var h: float = 7.8 if kind == "thin" else 5.0
			trunk.call(Vector3(0, -0.3, 0), Vector3(0.1, h, 0), 0.12, 0.05, brown, 4)
			cloud.call(Vector3(0.1, h, 0), Vector3(2.4, 2.0, 2.4) if kind == "thin" else Vector3(1.9, 1.7, 1.9), 17, 1.4 if kind == "thin" else 1.15, 1.2)
		"cecropia":
			trunk.call(Vector3(0, -0.3, 0), Vector3(0, 9.2, 0), 0.16, 0.08, pale, 5)
			for e: Array in ARMS:
				trunk.call(e[0], e[1], 0.07, 0.05, pale, 3)
				for k in 5:
					var a := k * TAU / 5.0 + 0.3
					frond.call((e[1] as Vector3), Vector3(cos(a), 0.10, sin(a)).normalized(), 1.35, 0.52, 0.35)
			leaf = "bigleaf"
		"acai":
			for s in 4:
				var a0 := s * TAU / 4.0 + 0.4
				var H: float = [12.4, 9.6, 7.2, 10.8][s]
				var o := Vector3(cos(a0), 0, sin(a0))
				var top := o * (0.22 + H * 0.11) + Vector3(0, H, 0)
				trunk.call(o * 0.22 - Vector3(0, 0.3, 0), top, 0.10, 0.07, brown, 4)
				for k in 6:
					var a := k * TAU / 6.0 + s
					frond.call(top + Vector3(0, 0.6, 0), Vector3(cos(a), 0.55 - (k % 2) * 0.35, sin(a)).normalized(), 2.6, 0.60, 0.75)
			leaf = "palm"
		_:
			for k in 11:
				var a := k * 2.39996
				frond.call(Vector3(0, 1.5, 0), Vector3(cos(a), 0.9 - k * 0.09, sin(a)).normalized(), 4.2, 0.80, 0.8)
			leaf = "palm"
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not _shaders.has("lite"):
		var sh := Shader.new()
		sh.code = LITE
		_shaders["lite"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = _shaders["lite"]
	mat.set_shader_parameter("leaf_tex", Trees.leaf_texture(leaf))
	mat.set_shader_parameter("tint", _tint(kind))
	m.surface_set_material(0, mat)
	_made[key] = m
	return m


## A tree's own material, with one line more: beyond `cut` metres it isn't there (its light twin is).
static func _near_material(src: Material, cut: float) -> Material:
	var s := src as ShaderMaterial
	if s == null or not (s.shader == Trees.LEAF_SHADER or s.shader == Trees.BARK_SHADER):
		return src
	var leafy := s.shader == Trees.LEAF_SHADER
	var key := "near leaf" if leafy else "near bark"
	if not _shaders.has(key):
		var sh := Shader.new()
		var line := "	v_wpos = wpos + off;"
		sh.code = (s.shader as Shader).code.replace("varying vec3 v_inst;", "uniform float cut = 60.0;\nvarying vec3 v_inst;").replace(line, line + "\n	if (distance(CAMERA_POSITION_WORLD, inst) > cut) { VERTEX = vec3(0.0); }")
		_shaders[key] = sh
	var m := s.duplicate() as ShaderMaterial
	m.shader = _shaders[key]
	m.set_shader_parameter("cut", cut)
	return m


## Draw the big ones: list = {kind: [Transform3D, ...]}. Returns [triangles of the trees as they are close by, groups].
func plant(list: Dictionary, q: int) -> Array:
	var tris := 0
	var cut: float = [32.0, 36.0, 40.0][q]              # (measured 2026-12-25: the plants are the dearest thing in this level)
	var shade := {}                                                # what throws the shadows: four plain shapes instead of eleven
	for kind: String in list:
		if not kind in SHADED:                                    # small ones set down one by one
			tris += _groups(kind, list[kind], _soft_mesh(kind, 70.0), SQUARE, 70.0 + SQUARE * 0.7, 0)
			continue
		var m: Mesh = mesh(kind).duplicate()
		for k in m.get_surface_count():
			m.surface_set_material(k, _near_material(m.surface_get_material(k), cut))
		tris += _groups(kind, list[kind], m, NEAR, cut + NEAR * 0.75, 0)
		var far := lite(kind)
		(far.surface_get_material(0) as ShaderMaterial).set_shader_parameter("cut", cut)
		var low: bool = kind in ["thin", "thin2", "low_palm"]
		_groups("Lite_" + kind, list[kind], far, WIDE, [90.0, 112.0, 128.0][q] + WIDE * 0.7 if low else 0.0, 0)
		var as_: Array = {"kapok1": ["kapok0", 0.89], "kapok2": ["kapok0", 1.09], "tall2": ["tall", 0.79], "gold": ["tall", 0.90], "thin2": ["thin", 0.68], "cecropia": ["thin", 1.0], "low_palm": ["", 1.0]}.get(kind, [kind, 1.0])
		if as_[0] == "" or as_[0] == "thin" and q == 0:
			continue
		if not shade.has(as_[0]):
			shade[as_[0]] = []
		for xf: Transform3D in list[kind]:
			if absf(xf.origin.x) < ground.half.x + 34.0 and absf(xf.origin.z) < ground.half.y + 34.0:
				shade[as_[0]].append(Transform3D(xf.basis.scaled(Vector3.ONE * float(as_[1])), xf.origin))
	for kind: String in shade:
		var m: Mesh = lite(kind).duplicate()
		var mat := (m.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
		mat.set_shader_parameter("cut", -1.0)
		m.surface_set_material(0, mat)
		_groups("Shade_" + kind, shade[kind], m, WIDE, 0.0, 2)      # (squares of 48 m were tried: 4 % fewer triangles, 100 draws more)
	return [tris, get_child_count()]


## shade: 0 = throws no shadow, 2 = only its shadow is there
func _groups(kind: String, list: Array, m: Mesh, sq: float, far: float, shade: int) -> int:
	var by := {}
	for xf: Transform3D in list:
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
		mi.name = "%s_%d_%d" % [kind, key.x, key.y]
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far > 0.0:
			mi.visibility_range_end = far
			mi.visibility_range_end_margin = 4.0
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
	var some: float = [0.50, 0.72, 0.86][quality]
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
				_bits.append([kind, by[kind]])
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
	var h: float = ground.nature(x, y)
	if h < 0.16 or ground.deck(x, y) > -90.0:
		return
	var c: Color = ground.at_mask(x, y)
	var g: float = ground.green(x, y)
	var kind := ""
	var patch: float = ground.noise.get_noise_2d(x * 1.7 + 200.0, y * 1.7)
	var cut := false                                                 # flattened: only what's low
	for e: Array in ground.plan.get("cut", []):
		cut = cut or Vector2(x - float(e[0]), y - float(e[1])).length() < float(e[2]) + 1.0
	if cut:
		if pick > 0.24:
			return
		kind = "grass" if pick < 0.17 else "flowers"
		s = 0.22 + 0.20 * s
	elif c.a > 0.42 and c.r < 0.42 and c.g < 0.5 and c.b < 0.25:     # open ground: grass, herbs, flowers
		kind = "grass" if pick < 0.60 + patch * 0.4 else ("flowers" if pick < 0.88 else ("herb" if pick < 0.95 else ("fern" if pick < 0.985 else "heliconia")))
		if kind == "fern" or kind == "heliconia":                   # nothing tall in the middle of a clearing
			for e: Array in ground.plan["clear"]:
				if Vector2(x - float(e[1]), y - float(e[2])).length() < float(e[3]) * 0.72:
					kind = "flowers"
		if c.r > 0.12 or c.b > 0.12:                                # in the camp's yard only what's low
			kind = "grass" if kind == "grass" else "herb"
			s *= 0.6
			if dice / some > 0.45:
				return
		s = (0.40 + 0.42 * s) if kind == "grass" else 0.7 + 0.6 * s
	else:
		if g < 0.06 or dice / some > g * 1.15 + 0.04:
			return
		var t := pick
		for k: String in SOFT:
			var share: float = SOFT[k][1]
			if k == "fern":
				share *= 1.0 + patch * 1.6
			elif k == "arum" or k == "heliconia":
				share *= 1.0 - patch * 1.8
			if t < share:
				kind = k
				break
			t -= share
		if kind == "":
			return
		s = lerpf(SOFT[kind][2], SOFT[kind][3], s) * (0.55 + 0.45 * smoothstep(0.1, 0.8, g))
		if not kind in ["herb", "bromeliad"]:                       # nothing big hangs over a path or a road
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
	b.append_array(PackedFloat32Array([bs.x.x, bs.y.x, bs.z.x, ground.wx(x), bs.x.y, bs.y.y, bs.z.y, h - 0.03, bs.x.z, bs.y.z, bs.z.z, ground.wz(y)]))
	by[kind] = b


## The leaves' shader, with one line more: plants shrink into the ground between fade_start and fade_end.
static func _soft_material(src: Material, far: float) -> Material:
	if not src is ShaderMaterial:
		return src
	var m := (src as ShaderMaterial).duplicate() as ShaderMaterial
	for e: Array in [[Trees.LEAF_SHADER, "soft leaf", "	vec3 wpos = (MODEL_MATRIX"], [Trees.BARK_SHADER, "soft bark", "	vec3 wpos = (MODEL_MATRIX"]]:
		if m.shader == e[0]:
			if not _shaders.has(e[1]):
				var sh := Shader.new()
				sh.code = (e[0] as Shader).code.replace(e[2], "	VERTEX *= 1.0 - smoothstep(fade_start, fade_end, distance(CAMERA_POSITION_WORLD, inst));\n" + str(e[2])).replace("varying vec3 v_inst;", "uniform float fade_start = 30.0;\nuniform float fade_end = 50.0;\nvarying vec3 v_inst;")
				_shaders[e[1]] = sh
			m.shader = _shaders[e[1]]
			m.set_shader_parameter("fade_start", far * 0.62)
			m.set_shader_parameter("fade_end", far)
			return m
	if m.shader == Trees.GRASS_SHADER:
		if not _shaders.has("soft grass"):
			var sh := Shader.new()
			sh.code = Trees.GRASS_SHADER.code.replace("SPECULAR = 0.3;", "SPECULAR = 0.04;")
			_shaders["soft grass"] = sh
		m.shader = _shaders["soft grass"]
	m.set_shader_parameter("fade_start", far * 0.62)
	m.set_shader_parameter("fade_end", far)
	return m


static func _soft_mesh(kind: String, far: float) -> Mesh:
	var m: Mesh = (Trees.grass_mesh("jungle") if kind == "grass" else mesh(kind)).duplicate()
	for k in m.get_surface_count():
		m.surface_set_material(k, _soft_material(m.surface_get_material(k), far))
		if kind == "grass":
			for g: Array in [["grass_lush", Color(0.34, 0.52, 0.13)], ["grass_dry", Color(0.55, 0.60, 0.22)], ["grass_dark", Color(0.20, 0.40, 0.09)], ["dryness", 0.26], ["brightness", 1.15]]:
				(m.surface_get_material(k) as ShaderMaterial).set_shader_parameter(g[0], g[1])
	return m


func _draw_soft() -> void:
	var made := {}
	for e: Array in _bits:
		var kind: String = e[0]
		var far: float = (SOFT[kind][0] if SOFT.has(kind) else (FLOWER_FAR if kind == "flowers" else 60.0)) * [0.60, 0.74, 0.84][quality]
		if not made.has(kind):
			made[kind] = _soft_mesh(kind, far)
		var b: PackedFloat32Array = e[1]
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


const LITE := """
// A tree further off: one surface, a plain trunk (UV.x below 0) and big leaf cards, coloured like the real one.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 60.0;
varying vec3 v_inst;
void vertex() {
	v_inst = MODEL_MATRIX[3].xyz;
	bool shadow_pass = PROJECTION_MATRIX[3][3] > 0.5;
	if (!shadow_pass && distance(CAMERA_POSITION_WORLD, v_inst) <= cut) { VERTEX = vec3(0.0); }
}
void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.9;
	if (UV.x < -0.5) {
		ALBEDO = pow(COLOR.rgb, vec3(2.2)) * 0.8;
		ALPHA = 1.0;
	} else {
		vec4 t = texture(leaf_tex, UV);
		float h = fract(sin(dot(v_inst.xz, vec2(12.9898, 78.233))) * 43758.5453);
		vec3 col = t.rgb * tint;
		col = mix(col, col * vec3(1.0, 0.83, 0.45), clamp(h * 0.48, 0.0, 1.0));
		col *= 0.82 + 0.36 * COLOR.g;
		float ao = mix(0.40, 1.0, COLOR.r);
		ALBEDO = col * mix(0.75, 1.0, ao);
		BACKLIGHT = col * 0.6 * ao;
		AO = ao;
		AO_LIGHT_AFFECT = 0.3;
		ALPHA = t.a;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
"""

const PETAL := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float fade_start = 30.0;
uniform float fade_end = 50.0;
void vertex() {
	VERTEX *= 1.0 - smoothstep(fade_start, fade_end, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
	VERTEX.xz += vec2(sin(TIME * 1.7 + MODEL_MATRIX[3].x), cos(TIME * 1.4 + MODEL_MATRIX[3].z)) * 0.012 * VERTEX.y;
}
void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = col * 0.72;
	BACKLIGHT = col * 0.35;
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
"""
