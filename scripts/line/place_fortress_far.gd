extends Node3D
## What lives round the Fortress: the streams of lava high on the mountain and the glow and smoke of its crater, rocks in the sea, the
## fleet of everybody who came to help (more and more boats as it gets light), searchlights, steam, birds at dawn. Looks only; nothing
## of it without a screen.
##   prepare(ground)            the shapes, on a worker thread          setup(place, plan, quality)
##   day(k)                     0 = night, 1 = the sun is up            life(dt)     every frame

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/line/place_fortress_look.gd")
const Boats := preload("res://scripts/line/place_fortress_boats.gd")
const Ground := preload("res://scripts/line/place_fortress_ground.gd")

const STREAMS := [[-52.0, 3.0, 1.0], [-74.0, 4.2, 1.25], [-93.0, 3.2, 1.0], [-112.0, 3.8, 1.1], [-33.0, 2.6, 0.9], [-128.0, 2.6, 0.8]]      # where at the crater's rim they start (degrees, 0 = east), how wide, how far they get
const FAR_ROCKS := [[-60, -70, 16, 24], [-96, -40, 9, 13], [60, -150, 12, 18], [292, -46, 11, 17], [372, -30, 20, 34], [396, 18, 9, 12], [430, 96, 14, 26], [262, -190, 24, 40], [-130, 60, 14, 20], [470, -90, 26, 44], [150, -300, 18, 26]]      # [x, y, radius, height]

var lava := Kit.Geo.new()
var stacks := Kit.Geo.new()
var fleet_geo: Array = []            # [Geo, Transform3D, home, sway, comes late]
var _boats: Array = []               # [node, home, number of its own, from where it comes]
var _beams: Array = []               # [node, middle, how far it swings, how fast, how low]
var _t := 0.0
var _k := 0.0
var _rng := RandomNumberGenerator.new()


# ================================================================ shapes (a worker thread does this)
func prepare(ground: Ground) -> void:
	_rng.seed = 414
	var vol: Array = ground.plan["island"]["volcano"]
	for e: Array in STREAMS:
		_stream(ground, Vector2(float(vol[0]), float(vol[1])), float(vol[2]), deg_to_rad(float(e[0])), float(e[1]), float(e[2]))
	for e: Array in FAR_ROCKS:
		_stack(ground, float(e[0]), float(e[1]), float(e[2]), float(e[3]))
	for e: Array in ground.plan.get("fleet", []):                    # [kind, x, y, degrees] and "late" for those who come with the light
		var m := Kit.Geo.new()
		Boats.draw(m, str(e[0]), Transform3D(), _rng)
		var home := Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[3]))), ground.W(float(e[1]), float(e[2]), 0.0))
		fleet_geo.append([m, home, e.size() > 4])


## How high the land's triangles are out there (they're wider than the true shape).
static func _on_mesh(g: Ground, x: float, y: float) -> float:
	var xs := g._xs
	var ys := g._ys
	var i := clampi(xs.bsearch(x) - 1, 0, xs.size() - 2)
	var j := clampi(ys.bsearch(y) - 1, 0, ys.size() - 2)
	var n := xs.size()
	var u := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
	var v := clampf((y - ys[j]) / (ys[j + 1] - ys[j]), 0.0, 1.0)
	var k := j * n + i
	if u + v <= 1.0:
		return g._hs[k] + u * (g._hs[k + 1] - g._hs[k]) + v * (g._hs[k + n] - g._hs[k])
	return g._hs[k + n + 1] + (1.0 - u) * (g._hs[k + n] - g._hs[k + n + 1]) + (1.0 - v) * (g._hs[k + 1] - g._hs[k + n + 1])


## One stream: over the rim and down the steepest way, getting thinner. It ends far above anywhere people go.
func _stream(g: Ground, c: Vector2, big: float, a: float, wide: float, how_far: float) -> void:
	var out := Vector2(cos(a), sin(a))
	var p := c + out * 26.0
	var dir := out
	var s := 0.0
	var last := []
	var most := (big - 34.0) * 0.52 * how_far
	var seed_ := a * 7.0
	while s < most:
		var e := 9.0
		var down := Vector2(_on_mesh(g, p.x - e, p.y) - _on_mesh(g, p.x + e, p.y), _on_mesh(g, p.x, p.y - e) - _on_mesh(g, p.x, p.y + e))
		var want := out * 0.55 + (down.normalized() * 0.9 if down.length() > 0.2 and s > 14.0 else Vector2.ZERO) + out.orthogonal() * (0.55 * sin(s * 0.055 + seed_) + 0.30 * sin(s * 0.13 + seed_ * 2.0))
		dir = dir.lerp(want.normalized(), 0.35).normalized()
		var side := dir.orthogonal()
		var t := s / most
		var w := wide * (1.15 - 0.80 * t) * (0.82 + 0.28 * sin(s * 0.21 + seed_))
		if t > 0.90:
			w *= (1.0 - t) / 0.10
		var q0 := p + side * w
		var q1 := p - side * w
		var now := [g.W(q0.x, q0.y, _on_mesh(g, q0.x, q0.y) + 0.9), g.W(q1.x, q1.y, _on_mesh(g, q1.x, q1.y) + 0.9), s]
		if last.size() > 0:
			var k := lava.v.size()
			lava.quad(last[0], now[0], now[1], last[1], Vector3.UP, Color.WHITE)
			lava.t[k] = Vector2(float(last[2]), 1.0)
			lava.t[k + 1] = Vector2(s, 1.0)
			lava.t[k + 2] = Vector2(s, -1.0)
			lava.t[k + 3] = Vector2(float(last[2]), -1.0)
		last = now
		p += dir * 4.0
		s += 4.0


## A tower of rock standing in the sea.
func _stack(g: Ground, x: float, y: float, r: float, h: float) -> void:
	var o := g.W(x, y, -3.0)
	var sides := 14
	var rings := 9
	var base := stacks.v.size()
	var sd := x * 0.13 + y * 0.07
	for k in rings + 1:
		var t := float(k) / rings
		for q in sides + 1:
			var a := float(q % sides) / sides * TAU
			var lump := 1.0 + 0.24 * sin(a * 2.0 + sd) + 0.13 * sin(a * 5.0 + sd * 3.0 + t * 2.0) + 0.09 * sin(a * 7.0 - sd + t * 9.0)
			var w := r * lump * lerpf(1.25, 0.42, pow(t, 0.75)) * (1.0 if k < rings else 0.02)
			var d := Vector3(cos(a), 0, sin(a))
			stacks.v.append(o + d * w + Vector3(0, (h + 3.0) * minf(t * 1.06, 1.0) * (1.0 + 0.10 * sin(a + sd)), 0))
			stacks.n.append((d + Vector3(0, 0.35 + (2.0 if k >= rings - 1 else 0.0), 0) + Vector3(sin(a * 5.0 + sd), 0, cos(a * 3.0 + sd)) * 0.35).normalized())
			stacks.c.append(Color(0.40, 0.40, 0.42, 44 / 255.0))
			stacks.t.append(Vector2(1.0, 0.0))
	for k in rings:
		for q in sides:
			var a := base + k * (sides + 1) + q
			var b := a + sides + 1
			stacks.i.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))


# ================================================================ nodes
func _mesh(nm: String, geo: Kit.Geo, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = geo.mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func setup(place: Node3D, plan: Dictionary, quality: int) -> void:
	var g: Ground = place.get("_g")
	_rng.seed = 77
	_mesh("Lava", lava, Look.lava()).extra_cull_margin = 40.0
	_mesh("Stacks", stacks, Look.solid())
	var vol: Array = plan["island"]["volcano"]
	var top := g.raw(float(vol[0]) + 34.0, float(vol[1]))
	var crater := g.W(float(vol[0]), float(vol[1]), top)
	for e: Array in [[260.0, 170.0, Color(1.0, 0.24, 0.05), 0.42, 8.0], [104.0, 60.0, Color(1.0, 0.52, 0.16), 0.85, 4.0]]:       # the glow over the crater
		var card := MeshInstance3D.new()
		card.name = "Glow"
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		card.mesh = q
		var m := Look.glow(e[2])
		m.set_shader_parameter("power", float(e[3]))
		card.material_override = m
		card.scale = Vector3(float(e[0]) * 0.5, float(e[1]) * 0.5, 1.0)
		card.position = crater + Vector3(0, float(e[4]), 0)
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.extra_cull_margin = 300.0
		add_child(card)
	_smoke(crater, [16, 24, 30][quality])
	_fleet()
	for e: Array in plan.get("searchlights", []):                      # [x, y, height, compass degrees, swing, how fast, how low]
		_searchlight(g, e)
	_steam(g, plan.get("steam", []), quality)
	_birds(g, [16, 26, 36][quality])
	day(0.0)


func _smoke(at: Vector3, n: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	mm.mesh = q
	mm.instance_count = n
	for k in n:
		mm.set_instance_transform(k, Transform3D(Basis(), at))
		mm.set_instance_custom_data(k, Color((k + _rng.randf() * 0.6) / n, _rng.randf_range(0.75, 1.25), _rng.randf(), _rng.randf_range(0.55, 1.0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Smoke"
	mi.multimesh = mm
	mi.material_override = Look.smoke()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(at - Vector3(120, 40, 120), Vector3(700, 420, 420))
	add_child(mi)


func _fleet() -> void:
	for e: Array in fleet_geo:
		var mi := _mesh("Boat", e[0], Look.solid())
		var home: Transform3D = e[1]
		mi.transform = home
		mi.visibility_range_end = 620.0
		(e[0] as Kit.Geo).wipe()
		_boats.append([mi, home, _rng.randf() * TAU, home.basis.z * (330.0 + _rng.randf() * 140.0) if e[2] else Vector3.ZERO])
	fleet_geo.clear()


func _searchlight(g: Ground, e: Array) -> void:
	var n := Node3D.new()
	n.name = "Searchlight"
	n.position = g.W(float(e[0]), float(e[1]), float(e[2]))
	add_child(n)
	var m := Kit.Geo.new()
	var ln := 170.0
	var sides := 18
	for q in sides:                                                    # a cone along -z, UV.y from the lamp outwards
		var a0 := q * TAU / sides
		var a1 := (q + 1) * TAU / sides
		for s in 5:
			var t0 := pow(s / 5.0, 1.6)
			var t1 := pow((s + 1) / 5.0, 1.6)
			var r0 := lerpf(0.34, 9.5, t0)
			var r1 := lerpf(0.34, 9.5, t1)
			var k := m.v.size()
			var d0 := Vector3(cos(a0), sin(a0), 0)
			var d1 := Vector3(cos(a1), sin(a1), 0)
			m.quad(d0 * r0 + Vector3(0, 0, -t0 * ln), d1 * r0 + Vector3(0, 0, -t0 * ln), d1 * r1 + Vector3(0, 0, -t1 * ln), d0 * r1 + Vector3(0, 0, -t1 * ln), (d0 + d1).normalized(), Color.WHITE)
			m.n[k] = d0
			m.n[k + 1] = d1
			m.n[k + 2] = d1
			m.n[k + 3] = d0
			m.t[k] = Vector2(0, t0)
			m.t[k + 1] = Vector2(0, t0)
			m.t[k + 2] = Vector2(0, t1)
			m.t[k + 3] = Vector2(0, t1)
	var mi := MeshInstance3D.new()
	mi.name = "Beam"
	mi.mesh = m.mesh(Look.beam())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var lamp := Kit.Geo.new()
	lamp.tube(Vector3(0, 0, 0.5), Vector3(0, 0, -0.25), 0.36, 0.44, 18, Look.PLATE_DARK, true, false)
	lamp.tube(Vector3(0, 0, -0.20), Vector3(0, 0, -0.22), 0.40, 0.40, 18, Color(0.86, 0.94, 1.0, 13 / 255.0), false, true)
	lamp.box(-0.5, -0.75, -0.12, -0.42, 0.1, 0.12, Look.PLATE_DARK, 0)
	lamp.box(0.42, -0.75, -0.12, 0.5, 0.1, 0.12, Look.PLATE_DARK, 0)
	lamp.box(-0.5, -0.85, -0.2, 0.5, -0.75, 0.2, Look.PLATE_DARK, 0)
	var li := MeshInstance3D.new()
	li.name = "Lamp"
	li.mesh = lamp.mesh(Look.solid())
	n.add_child(li)
	_beams.append([n, -deg_to_rad(float(e[3])), deg_to_rad(float(e[4])), float(e[5]), -deg_to_rad(float(e[6])), _rng.randf() * TAU, mi])


func _steam(g: Ground, list: Array, quality: int) -> void:
	var by := {}
	for e: Array in list:                                              # [x, y, height above the ground or absolute if over 0, size, lamp light]
		var key := Vector2i(floori(float(e[0]) / 60.0), floori(float(e[1]) / 60.0))
		if not by.has(key):
			by[key] = []
		(by[key] as Array).append(e)
	var each: int = [4, 6, 8][quality]
	for key: Vector2i in by:
		var l: Array = by[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		mm.mesh = q
		mm.instance_count = l.size() * each
		var box := AABB()
		for i in l.size():
			var e: Array = l[i]
			var p := g.W(float(e[0]), float(e[1]), float(e[2]))
			box = AABB(p, Vector3.ZERO) if i == 0 else box.expand(p)
			for k in each:
				mm.set_instance_transform(i * each + k, Transform3D(Basis(), p + Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))))
				mm.set_instance_custom_data(i * each + k, Color((k + _rng.randf() * 0.5) / each, float(e[3]) * _rng.randf_range(0.8, 1.2), _rng.randf_range(0.10, 0.15), float(e[4])))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Steam"
		mi.multimesh = mm
		mi.material_override = Look.steam()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = box.grow(18.0)
		mi.visibility_range_end = [110.0, 160.0, 210.0][quality]
		add_child(mi)


## Terns: they sleep on the cliffs until there's light, then they're everywhere.
func _birds(g: Ground, n: int) -> void:
	var m := Kit.Geo.new()
	var pale := Color(0.62, 0.60, 0.60)
	m.dome(Vector3.ZERO, Vector3(0.09, 0.08, 0.28), 7, 4, pale, -PI * 0.5)
	for s: float in [-1.0, 1.0]:
		m.tri(Vector3(s * 0.05, 0.02, -0.12), Vector3(s * 0.62, 0.02, -0.02), Vector3(s * 0.05, 0.02, 0.12), Vector3.UP, pale)
		m.tri(Vector3(s * 0.62, 0.02, -0.06), Vector3(s * 0.98, 0.02, 0.14), Vector3(s * 0.55, 0.02, 0.05), Vector3.UP, Color(0.20, 0.20, 0.23))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m.mesh(null)
	mm.instance_count = n
	var homes := [[70.0, 40.0, 26.0], [252.0, 60.0, 30.0], [300.0, 90.0, 34.0], [40.0, 86.0, 30.0], [160.0, -20.0, 22.0], [330.0, 170.0, 46.0]]
	for k in n:
		var e: Array = homes[k % homes.size()]
		mm.set_instance_transform(k, Transform3D(Basis(), g.W(float(e[0]) + _rng.randf_range(-16, 16), float(e[1]) + _rng.randf_range(-16, 16), float(e[2]) + _rng.randf_range(-8, 14))))
		mm.set_instance_custom_data(k, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Birds"
	mi.multimesh = mm
	mi.material_override = Look.birds()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-180, 0, -150), Vector3(400, 110, 400))
	add_child(mi)


# ================================================================ what moves
func day(k: float) -> void:
	_k = k
	Look.day(k)
	for b: Array in _beams:
		(b[6] as Node3D).visible = k < 0.70
	var birds := get_node_or_null("Birds") as Node3D
	if birds:
		birds.visible = k > 0.42


func life(dt: float) -> void:
	_t += dt
	var come := 1.0 - smoothstep(0.46, 0.94, _k)
	for b: Array in _boats:
		var n: Node3D = b[0]
		var home: Transform3D = b[1]
		var o := float(b[2])
		var off: Vector3 = b[3]
		if off != Vector3.ZERO:
			n.visible = come < 0.995
		n.transform = Transform3D(home.basis * Basis(Vector3(0, 0, 1), sin(_t * 0.9 + o) * 0.035) * Basis(Vector3.RIGHT, sin(_t * 0.7 + o * 2.0) * 0.022), home.origin + off * come + Vector3(0, sin(_t * 0.8 + o) * 0.10, 0))
	for b: Array in _beams:
		if _k < 0.70:
			(b[0] as Node3D).rotation = Vector3(float(b[4]) + sin(_t * float(b[3]) * 0.7 + float(b[5])) * 0.05, float(b[1]) + sin(_t * float(b[3]) + float(b[5])) * float(b[2]), 0.0)
