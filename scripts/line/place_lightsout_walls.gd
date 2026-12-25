extends Node3D
## What gives way in level 12: the hall's west wall and the wall by the shore (somebody very big goes through them), and the great tank.
##   add(id, name, xf, wide, high, thick, sort)   a piece of wall of big plates. xf: its middle on the ground, -Z = the way it will fall;
##                     sort "panel" (the lab: insulated plates, white inside) or "concrete"
##   weak              [{id, ring, name, pos, look, from, wide, broken, stage}], as place_check.gd knows it from level 5
##   crack(id, 1 or 2), knock_down(id)            cracked but holding; down (the pieces fly, lie still after 4 seconds, and are one picture)
##   solids(s)         their shapes while they stand, for the walking map
##   add_tank(at, turned)      the great tank with its water, weed, bubbles, light, and who lives in it (only a shape and some spots of
##                     light until it comes out)      burst(): glass and water everywhere, and it's gone from the tank: the mission has it now

const Kit := preload("res://scripts/line/town_kit.gd")
const Night := preload("res://scripts/line/place_lightsout_look.gd")
const Lab := preload("res://scripts/line/place_lightsout_lab.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")
const HIGH := 7.0                       # the tank: glass from 0.35 to here
const FULL := 6.3                       # the water stands this high
const FOAM := Color(0.74, 0.60, 0.30, 16 / 255.0)
const BARE := Color(0.46, 0.47, 0.475, 5 / 255.0)
const RUBBLE := Color(0.50, 0.50, 0.50, 23 / 255.0)
const STEEL := Color(0.30, 0.33, 0.35, 7 / 255.0)

var place: Node3D                       # the level
var weak: Array = []
var resident: Node3D                    # who's in the tank
var _w := {}                            # id -> {xf, wide, high, thick, sort, list, node, body, bits}
var _rng := RandomNumberGenerator.new()
var _tank: Node3D
var _puddle: ShaderMaterial
var _seen := true


func setup(level: Node3D) -> void:
	place = level
	_rng.seed = 512
	_seen = DisplayServer.get_name() != "headless"


func _mesh_on(n: Node3D, nm: String, geo: Kit.Geo, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	if not geo.i.is_empty():
		mi.mesh = geo.mesh(mat)
	n.add_child(mi)
	place.stats["tris"] = int(place.stats.get("tris", 0)) + geo.tris()
	return mi


# ================================================================ walls
func add(id: String, nm: String, xf: Transform3D, wide: float, high: float, thick: float, sort: String) -> void:
	var n := Node3D.new()
	n.name = "Weak_%s" % id
	add_child(n)
	n.transform = xf
	var r := RandomNumberGenerator.new()
	r.seed = hash(id) & 0xffff
	var list := []                                                # [transform, size]
	var rows := roundi(high / 1.15)
	for j in rows:
		var cols := roundi(wide / 1.30)
		var shift := 0.5 if j % 2 == 1 and sort == "concrete" else 0.0
		for i in cols + (1 if shift > 0.0 else 0):
			var x0 := maxf(-wide * 0.5, (float(i) - shift) / cols * wide - wide * 0.5)
			var x1 := minf(wide * 0.5, (float(i) + 1.0 - shift) / cols * wide - wide * 0.5)
			list.append([Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (j + 0.5) * high / rows, 0.0)), Vector3(x1 - x0, high / rows, thick)])
	var rec := {"xf": xf, "wide": wide, "high": high, "thick": thick, "sort": sort, "list": list, "node": n, "bits": []}
	var body := StaticBody3D.new()
	body.name = "Whole"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "concrete" if sort == "concrete" else "metal")
	body.set_meta("weak", id)
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(wide + 0.1, high + 0.5, thick))
	cs.position.y = high * 0.5 - 0.25
	body.add_child(cs)
	n.add_child(body)
	rec["body"] = body
	_w[id] = rec
	var front := xf * Vector3(0, 0, thick * 0.5 + 1.5)
	front.y = place.ground_at(front.x, front.z)
	weak.append({"id": id, "ring": 0, "name": nm, "pos": front, "look": -xf.basis.z, "from": front, "wide": wide, "broken": false, "stage": 0})
	if _seen:
		_mesh_on(n, "Look", _drawn(rec, 0), Night.shell(3))
		for e: Array in list:
			var geo := Kit.Geo.new()
			_plate(geo, Transform3D(), e[1], sort, 0.0)
			rec["bits"].append(geo.mesh(Night.shell(3)))


func solids(s: Kit.Sol) -> void:
	for id: String in _w:
		var rec: Dictionary = _w[id]
		var xf: Transform3D = rec["xf"]
		s.cbox(xf * Vector3(0, float(rec["high"]) * 0.5 - 0.2, 0), Vector3(float(rec["wide"]) + 0.2, float(rec["high"]) + 0.6, float(rec["thick"]) + 0.1), atan2(xf.basis.z.x, xf.basis.z.z), "stone")
	if _tank:
		var c := _tank.position
		s.cbox(c + Vector3(0, HIGH * 0.5, 0), Vector3(Lab.TANK.size.x + 0.5, HIGH, Lab.TANK.size.y + 0.5), 0.0, "stone")


## One plate: white on the inside (+Z), painted on the outside, foam or broken stone round its edges.
static func _plate(m: Kit.Geo, xf: Transform3D, size: Vector3, sort: String, gap: float) -> void:
	var h := size * 0.5 - Vector3(gap, gap, 0.0)
	var out_ := Kit.C(Kit.METAL, 0.46, 0.55, 0.60) if sort == "panel" else BARE
	var in_ := Kit.C(Kit.PLAIN, 0.80, 0.83, 0.84) if sort == "panel" else BARE
	var edge := FOAM if sort == "panel" else RUBBLE
	var pt := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x * h.x, y * h.y, z * h.z)
	var keep := m.day
	if sort == "panel":
		m.day = Vector2(0.50, 0.45)
	m.face(pt.call(-1, 1, 1), pt.call(1, 1, 1), pt.call(1, -1, 1), pt.call(-1, -1, 1), in_, xf.basis.z)
	m.day = Vector2(1.0, 0.0)
	m.face(pt.call(-1, 1, -1), pt.call(1, 1, -1), pt.call(1, -1, -1), pt.call(-1, -1, -1), out_, -xf.basis.z)
	m.day = Vector2(0.95, 0.0)
	for s: float in [-1.0, 1.0]:
		m.face(pt.call(s, 1, 1), pt.call(s, 1, -1), pt.call(s, -1, -1), pt.call(s, -1, 1), edge, xf.basis.x * s)
		m.face(pt.call(-1, s, 1), pt.call(1, s, 1), pt.call(1, s, -1), pt.call(-1, s, -1), edge, xf.basis.y * s)
	m.day = keep


func _drawn(rec: Dictionary, stage: int) -> Kit.Geo:
	var m := Kit.Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = 77 + stage
	var wide := float(rec["wide"])
	var high := float(rec["high"])
	var th := float(rec["thick"])
	for e: Array in rec["list"]:
		var xf: Transform3D = e[0]
		if stage > 0:
			var mid := 1.0 - absf(xf.origin.x) / (wide * 0.5)
			var far := (0.05 if stage == 1 else 0.15) * (0.4 + mid)
			xf.origin += Vector3(r.randf_range(-0.4, 0.4) * far, -r.randf() * far * 0.3, -r.randf_range(0.2, 1.4) * far)
			xf.basis = Basis(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized(), far * 0.9)
		_plate(m, xf, e[1], rec["sort"], 0.008)
	m.day = Vector2(0.95, 0.0)
	if rec["sort"] == "panel":                                      # bolts along the seams
		for e: Array in rec["list"]:
			var c: Vector3 = (e[0] as Transform3D).origin
			var s: Vector3 = e[1]
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := c + Vector3(q.x * (s.x * 0.5 - 0.12), q.y * (s.y * 0.5 - 0.12), 0)
				m.tube(p - Vector3(0, 0, th * 0.5), p - Vector3(0, 0, th * 0.5 + 0.025), 0.035, 0.03, 6, STEEL, false, true)
	elif stage == 0:                                                # the mould's seams, and a cap of snow
		var pts := PackedVector3Array()
		for q in 7:
			pts.append(Vector3(lerpf(-wide * 0.5, wide * 0.5, q / 6.0), high - 0.02, 0))
		m.day = Vector2(1.0, 0.0)
		Night.heap(m, pts, th + 0.28, 0.26, r)
	if stage > 0:                                                   # dark zigzags from the middle
		for side: float in [-1.0, 1.0]:
			for q in 3 + stage * 2:
				var a := q * TAU / (3 + stage * 2) + 0.4
				var p := Vector2(0, high * 0.45)
				var w := 0.05 * stage
				for s in 4 + stage:
					var p2 := p + Vector2(cos(a), sin(a)).rotated(r.randf_range(-0.6, 0.6)) * r.randf_range(0.4, 0.75)
					if absf(p2.x) > wide * 0.47 or p2.y < 0.05 or p2.y > high - 0.05:
						break
					var o := (p2 - p).normalized().orthogonal() * w
					var z := side * (th * 0.5 + (0.03 if side > 0.0 else 0.20 * stage))
					m.face(Vector3(p.x - o.x, p.y - o.y, z), Vector3(p.x + o.x, p.y + o.y, z), Vector3(p2.x + o.x * 0.7, p2.y + o.y * 0.7, z), Vector3(p2.x - o.x * 0.7, p2.y - o.y * 0.7, z), Kit.C(Kit.PLAIN, 0.03, 0.035, 0.04), Vector3(0, 0, side))
					p = p2
					w *= 0.8
	return m


func _entry(id: String) -> Dictionary:
	for e: Dictionary in weak:
		if e["id"] == id:
			return e
	return {}


func crack(id: String, stage: int) -> void:
	var e := _entry(id)
	if e.is_empty() or e["broken"] or int(e["stage"]) == stage:
		return
	e["stage"] = clampi(stage, 0, 2)
	if not _seen:
		return
	var rec: Dictionary = _w[id]
	((rec["node"] as Node3D).get_node("Look") as MeshInstance3D).mesh = _drawn(rec, e["stage"]).mesh(Night.shell(3))


## Down it comes. True the first time: then the place opens the walking map there.
func knock_down(id: String) -> bool:
	var e := _entry(id)
	if e.is_empty() or e["broken"]:
		return false
	e["broken"] = true
	e["stage"] = 3
	var rec: Dictionary = _w[id]
	(rec["body"] as Node).queue_free()
	rec["body"] = null
	if not is_inside_tree():
		return true
	var xf: Transform3D = rec["xf"]
	if _seen:
		((rec["node"] as Node3D).get_node("Look") as MeshInstance3D).visible = false
		_mesh_on(rec["node"], "Edges", _edges(rec), Night.shell(3))
		for q in 3:
			place._splinters(xf * Vector3((q - 1) * 2.0, 2.2, 0), -xf.basis.z, Vector3(1.2, 1.8, 0.2), false)
	var chunks := []
	var stuff := PhysicsMaterial.new()
	stuff.friction = 0.9
	stuff.bounce = 0.05
	for k in (rec["list"] as Array).size():
		var p: Array = rec["list"][k]
		var size: Vector3 = p[1]
		var b := RigidBody3D.new()
		b.collision_layer = 0                                        # nobody trips over them
		b.collision_mask = 1
		b.physics_material_override = stuff
		b.mass = 40.0
		b.can_sleep = true
		var cs := CollisionShape3D.new()
		cs.shape = Kit.box_shape(size * 0.92)
		b.add_child(cs)
		if k < (rec["bits"] as Array).size():
			var mi := MeshInstance3D.new()
			mi.mesh = rec["bits"][k]
			b.add_child(mi)
		add_child(b)
		b.global_transform = xf * (p[0] as Transform3D)
		var high := (p[0] as Transform3D).origin.y
		var side := (p[0] as Transform3D).origin.x
		b.linear_velocity = xf.basis * Vector3(side * _rng.randf_range(0.7, 1.7), _rng.randf_range(0.4, 2.6), -_rng.randf_range(2.6, 5.4) - high * 0.45)
		b.angular_velocity = xf.basis * Vector3(-_rng.randf_range(0.4, 2.6), _rng.randf_range(-1.4, 1.4), _rng.randf_range(-1.2, 1.2))
		chunks.append([b, size])
	get_tree().create_timer(4.2).timeout.connect(_settle.bind(chunks, xf, rec["sort"]))
	return true


## What still sticks out of both sides and the top of the hole.
func _edges(rec: Dictionary) -> Kit.Geo:
	var m := Kit.Geo.new()
	var wide := float(rec["wide"])
	var high := float(rec["high"])
	var th := float(rec["thick"])
	for s: float in [-1.0, 1.0]:
		var y := 0.0
		while y < high - 0.3:
			var hh := _rng.randf_range(0.45, 0.9)
			var ww := _rng.randf_range(0.06, 0.34)
			_plate(m, Transform3D(Basis(Vector3(0, 0, 1), _rng.randf_range(-0.05, 0.05)), Vector3(s * (wide * 0.5 - ww * 0.5 + 0.03), y + hh * 0.5, 0)), Vector3(ww, hh, th * 0.95), rec["sort"], 0.0)
			y += hh
	m.day = Vector2(0.95, 0.0)
	if rec["sort"] == "concrete":                                    # bent iron
		for q in 9:
			var s := -1.0 if q % 2 else 1.0
			var a := Vector3(s * wide * 0.5, 0.4 + q * high / 10.0, 0)
			var b := a + Vector3(-s * _rng.randf_range(0.3, 0.7), _rng.randf_range(-0.2, 0.2), -_rng.randf_range(0.1, 0.5))
			m.tube(a, b, 0.018, 0.018, 5, Kit.C(Kit.METAL, 0.24, 0.15, 0.10), false, true)
	for q in 26:                                                     # crumbs
		var s := _rng.randf_range(0.06, 0.20)
		var p := Vector3(_rng.randf_range(-0.55, 0.55) * wide, s * 0.3, _rng.randf_range(0.6, -4.5))
		m.obox(Transform3D(Basis(Vector3(_rng.randf(), 1, _rng.randf()).normalized(), _rng.randf() * TAU), p), Vector3(s, s * 0.6, s * 0.8), FOAM if rec["sort"] == "panel" else RUBBLE, 1)
	return m


## They lie still: one picture without bodies. What lies high in the way sinks into the snow.
func _settle(chunks: Array, xf: Transform3D, sort: String) -> void:
	var geo := Kit.Geo.new()
	var inv := xf.affine_inverse()
	for c: Array in chunks:
		if not is_instance_valid(c[0]):
			continue
		var b: RigidBody3D = c[0]
		var p := inv * b.global_position
		var size: Vector3 = c[1]
		b.freeze = true
		if absf(p.x) < 2.9 and p.y + maxf(size.x, size.y) * 0.3 > 0.55 or p.y < -4.0:
			var tw := b.create_tween()
			tw.tween_property(b, "global_position:y", b.global_position.y - 1.7, 1.4).set_ease(Tween.EASE_IN)
			tw.tween_callback(b.queue_free)
		else:
			_plate(geo, inv * b.global_transform, size, sort, 0.0)
			b.queue_free()
	if _seen and not geo.i.is_empty():
		var mi := _mesh_on(self, "Fallen", geo, Night.shell(3))
		mi.global_transform = xf


# ================================================================ the great tank
func add_tank(at: Vector3) -> void:
	_tank = Node3D.new()
	_tank.name = "Tank"
	add_child(_tank)
	_tank.position = at
	var hx: float = Lab.TANK.size.x * 0.5
	var hz: float = Lab.TANK.size.y * 0.5
	var body := StaticBody3D.new()
	body.name = "Glass"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "glass")
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(hx * 2.0 + 0.3, HIGH + 0.4, hz * 2.0 + 0.3))
	cs.position.y = HIGH * 0.5 - 0.2
	body.add_child(cs)
	_tank.add_child(body)
	if not _seen:
		return
	var m := Kit.Geo.new()                                           # a kerb, posts in the corners and along the sides, a rim
	m.day = Vector2(0.45, 0.55)
	_kerb(m, hx, hz, false)
	for e: Array in _posts(hx, hz):
		m.box(float(e[0]) - 0.09, 0.35, float(e[1]) - 0.09, float(e[0]) + 0.09, HIGH, float(e[1]) + 0.09, STEEL, 3)
	for y: float in [2.6, 4.85]:
		_ring(m, hx, hz, y, 0.05, STEEL)
	_ring(m, hx, hz, HIGH, 0.13, Lab.BLUE)
	_mesh_on(_tank, "Frame", m, Night.room(3))
	m = Kit.Geo.new()                                                # what grows and lies in it
	m.day = Vector2(0.25, 0.50)
	m.box(-hx + 0.1, 0.0, -hz + 0.1, hx - 0.1, 0.42, hz - 0.1, Lab.SAND, 1)
	for q in 22:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a) * hx * _rng.randf_range(0.62, 0.90), 0.35, sin(a) * hz * _rng.randf_range(0.62, 0.90))
		var s := _rng.randf_range(0.3, 0.9)
		m.dome(p, Vector3(s, s * 0.7, s * 0.9), 9, 5, Kit.C(Kit.ROCK, 0.34, 0.36, 0.38), -0.3)
	for q in 40:                                                     # kelp, taller than a house
		var a := q * TAU / 40.0 + _rng.randf() * 0.1
		var foot := Vector3(cos(a) * hx * 0.90, 0.4, sin(a) * hz * 0.90)
		var hh := _rng.randf_range(2.2, 5.6)
		var last := foot
		var side := Vector3(-sin(a), 0, cos(a)) * 0.10
		var col := Kit.C(Kit.PLAIN, 0.16, 0.34 + 0.08 * (q % 3), 0.12)
		for s in 6:
			var t := (s + 1) / 6.0
			var p := foot + Vector3(sin(t * 5.0 + q) * 0.22, hh * t, cos(t * 4.0 + q * 2.0) * 0.22)
			var w := side * (1.0 - 0.8 * absf(t - 0.4))
			for z: float in [1.0, -1.0]:
				m.face(last - w, last + w, p + w, p - w, col, Vector3(cos(a), 0, sin(a)) * z)
			last = p
	_mesh_on(_tank, "Inside", m, Night.wet())
	var water := Node3D.new()
	water.name = "Water"
	_tank.add_child(water)
	m = Kit.Geo.new()
	m.box(-hx, 0.35, -hz, hx, FULL, hz, Color.WHITE, 1 | 2)
	var box := _mesh_on(water, "Box", m, Night.glass_box())
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m = Kit.Geo.new()
	m.quad(Vector3(-hx, FULL, -hz), Vector3(hx, FULL, -hz), Vector3(hx, FULL, hz), Vector3(-hx, FULL, hz), Vector3.UP, Color.WHITE)
	_mesh_on(water, "Top", m, Night.surface()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m = Kit.Geo.new()                                                # the glass over the water
	for s: float in [-1.0, 1.0]:
		m.face(Vector3(-hx, HIGH, s * hz), Vector3(hx, HIGH, s * hz), Vector3(hx, FULL, s * hz), Vector3(-hx, FULL, s * hz), Color.WHITE, Vector3(0, 0, s))
		m.face(Vector3(s * hx, HIGH, -hz), Vector3(s * hx, HIGH, hz), Vector3(s * hx, FULL, hz), Vector3(s * hx, FULL, -hz), Color.WHITE, Vector3(s, 0, 0))
	_mesh_on(water, "Dry", m, Kit.glass_material()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.add_child(_bubbles(hx, hz))
	var l := OmniLight3D.new()                                        # it shines, whatever happens to the generators
	l.name = "Shine"
	l.light_color = Night.AQUA
	l.light_energy = 1.5
	l.omni_range = 16.0
	l.omni_attenuation = 0.9
	l.light_specular = 0.3
	water.add_child(l)
	l.position = Vector3(0, HIGH + 0.9, 0)
	if Animals.kinds().has("wobble"):
		resident = Animals.build("wobble", 0)
		_tank.add_child(resident)
		resident.position = Vector3(0.6, 0.95, 0)
		resident.rotation.y = PI * 0.5                                # it looks west, where the sea is
	m = Kit.Geo.new()                                                # afterwards: a broken kerb, teeth of glass in the frame
	m.day = Vector2(0.45, 0.45)
	_kerb(m, hx, hz, true)
	for e: Array in _posts(hx, hz):
		if float(e[0]) < -hx + 0.1 and absf(float(e[1])) < hz - 0.1:
			continue
		m.box(float(e[0]) - 0.09, 0.35, float(e[1]) - 0.09, float(e[0]) + 0.09, HIGH if absf(float(e[0])) > hx - 0.1 and float(e[0]) > 0.0 else 2.2 + 1.8 * absf(sin(float(e[0]) * 3.0)), float(e[1]) + 0.09, STEEL, 1)
	var broken := _mesh_on(_tank, "Broken", m, Night.room(3))
	broken.visible = false
	m = Kit.Geo.new()
	for q in 90:
		var side := q % 4
		if side == 3 and q % 8 != 3:                                  # hardly any on its way out
			continue
		var t := _rng.randf_range(-0.98, 0.98)
		var along := Vector3(1, 0, 0) if side < 2 else Vector3(0, 0, 1)
		var c: Vector3 = [Vector3(t * hx, 0.35, hz), Vector3(t * hx, 0.35, -hz), Vector3(hx, 0.35, t * hz), Vector3(-hx, 0.35, t * hz)][side]
		var w := _rng.randf_range(0.15, 0.55)
		var tip := c + Vector3(0, _rng.randf_range(0.25, 1.7), 0) + along * _rng.randf_range(-0.3, 0.3)
		m.tri(c - along * w, c + along * w, tip, [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][side], Color.WHITE)
	var teeth := _mesh_on(broken, "Teeth", m, Kit.glass_material())
	teeth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _posts(hx: float, hz: float) -> Array:
	var out := []
	for x: float in [-1.0, -0.334, 0.334, 1.0]:
		for z: float in [-1.0, 1.0]:
			out.append([x * hx, z * hz])
	for x: float in [-1.0, 1.0]:
		out.append([x * hx, 0.0])
	return out


static func _ring(m: Kit.Geo, hx: float, hz: float, y: float, t: float, col: Color) -> void:
	m.box(-hx - t, y - t, -hz - t, hx + t, y + t, -hz + t, col)
	m.box(-hx - t, y - t, hz - t, hx + t, y + t, hz + t, col)
	m.box(-hx - t, y - t, -hz + t, -hx + t, y + t, hz - t, col)
	m.box(hx - t, y - t, -hz + t, hx + t, y + t, hz - t, col)


## The low wall the glass stands on. open: its west side is gone.
static func _kerb(m: Kit.Geo, hx: float, hz: float, open: bool) -> void:
	var c := Kit.C(Kit.PLAIN, 0.70, 0.74, 0.76)
	var t := 0.15
	m.box(-hx - t, 0.0, -hz - t, hx + t, 0.35, -hz + t, c, 1)
	m.box(-hx - t, 0.0, hz - t, hx + t, 0.35, hz + t, c, 1)
	m.box(hx - t, 0.0, -hz + t, hx + t, 0.35, hz - t, c, 1)
	if open:
		for z: float in [-1.0, 1.0]:
			m.box(-hx - t, 0.0, minf(z * hz, z * (hz - 0.9)), -hx + t, 0.33, maxf(z * hz, z * (hz - 0.9)), c, 1)
	else:
		m.box(-hx - t, 0.0, -hz + t, -hx + t, 0.35, hz - t, c, 1)


func _bubbles(hx: float, hz: float) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	q.material = Night.bubbles()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 90
	for k in 90:
		var a := (k % 6) * TAU / 6.0 + 0.5
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(cos(a) * hx * 0.80 + _rng.randf_range(-0.2, 0.2), 0.45, sin(a) * hz * 0.80 + _rng.randf_range(-0.2, 0.2))))
		mm.set_instance_custom_data(k, Color(_rng.randf(), _rng.randf_range(0.02, 0.075), _rng.randf_range(0.10, 0.19), _rng.randf_range(0.05, 0.18)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Bubbles"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-hx, 0, -hz), Vector3(hx * 2.0, HIGH, hz * 2.0))
	mi.visibility_range_end = 45.0
	return mi


## The glass goes, the water comes. Whoever lived in there is out: from now on the mission's own one is.
func burst() -> void:
	if _tank == null or _tank.has_meta("gone"):
		return
	_tank.set_meta("gone", true)
	(_tank.get_node("Glass") as StaticBody3D).queue_free()
	if resident:
		resident.queue_free()
		resident = null
	if not _seen:
		return
	(_tank.get_node("Frame") as Node3D).visible = false
	(_tank.get_node("Inside") as Node3D).visible = false
	(_tank.get_node("Broken") as Node3D).visible = true
	var shine := _tank.get_node("Water/Shine") as OmniLight3D
	shine.reparent(_tank)
	(_tank.get_node("Water") as Node).queue_free()
	var hx: float = Lab.TANK.size.x * 0.5
	var hz: float = Lab.TANK.size.y * 0.5
	for e: Array in [[Vector3(-hx, 3.0, 0), Vector3(-1, 0, 0)], [Vector3(hx, 3.0, 0), Vector3(1, 0, 0)], [Vector3(-2.5, 3.0, hz), Vector3(0, 0, 1)], [Vector3(2.5, 3.0, hz), Vector3(0, 0, 1)], [Vector3(-2.5, 3.0, -hz), Vector3(0, 0, -1)], [Vector3(2.5, 3.0, -hz), Vector3(0, 0, -1)]]:
		place._splinters(_tank.position + (e[0] as Vector3), e[1], Vector3(2.2, 2.6, 0.1), true)
		_tank.add_child(_splash(e[0], e[1]))
	_puddle = Night.puddle().duplicate() as ShaderMaterial
	var pm := PlaneMesh.new()
	pm.size = Vector2(24.6, 20.0)
	pm.material = _puddle
	var mi := MeshInstance3D.new()
	mi.name = "Puddle"
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tank.add_child(mi)
	mi.position = Vector3(0.18, 0.022, 0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _puddle.set_shader_parameter("wide", v), 0.30, 1.25, 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var tr := create_tween()
	tr.tween_method(func(v: float) -> void: _puddle.set_shader_parameter("run", v), 1.0, 0.0, 9.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_property(shine, "light_energy", 0.55, 6.0)


## The lab is dark: now you see its spots shine in the water.
func dusk() -> void:
	if resident:
		(load("res://scripts/battle/models_animal_wobble.gd") as GDScript).set_glow(resident, 2.0)


## A wave of drops over one side.
func _splash(p: Vector3, n: Vector3) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.75
	c.amount = 90
	c.lifetime = 1.6
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(3.4 if absf(n.x) < 0.5 else 0.2, 2.4, 0.2 if absf(n.x) < 0.5 else 3.4)
	c.direction = n + Vector3(0, 0.15, 0)
	c.spread = 24.0
	c.initial_velocity_min = 2.0
	c.initial_velocity_max = 6.5
	c.gravity = Vector3(0, -9.8, 0)
	c.scale_amount_min = 0.5
	c.scale_amount_max = 2.0
	var s := SphereMesh.new()
	s.radius = 0.055
	s.height = 0.17
	s.radial_segments = 6
	s.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.82, 0.88, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	mat.emission_enabled = true
	mat.emission = Color(0.10, 0.34, 0.38)
	s.material = mat
	c.mesh = s
	c.position = p
	c.emitting = true
	get_tree().create_timer(3.0).timeout.connect(c.queue_free)
	return c


# ================================================================ every frame
var _t := 0.0

func _process(dt: float) -> void:
	if resident == null or not resident.is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(_tank.global_position) > 34.0:
		return
	_t += dt
	resident.position = Vector3(0.6 + 0.35 * sin(_t * 0.23), 0.95 + 0.22 * sin(_t * 0.55), 0.25 * sin(_t * 0.31))
	resident.rotation = Vector3(0.05 * sin(_t * 0.4), PI * 0.5 + 0.22 * sin(_t * 0.17), 0.05 * sin(_t * 0.5 + 1.0))
	Animals.animate(resident, {"speed": 0.0, "shy": sin(_t * 0.21) > 0.2, "sniff": sin(_t * 0.21) < -0.5}, dt)
