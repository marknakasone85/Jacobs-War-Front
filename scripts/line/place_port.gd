extends "res://scripts/line/place_base.gd"
## Level 9, "Container Port": a harbour as blue as Sydney's at a quarter past one, a canyon of coloured steel boxes, two giant
## cranes, and the Admiral's ship; built from design/port.json. What's general is in place_base.gd; its own:
##   place_port_ground.gd   the quays, and the decks of what floats     place_port_boxes.gd   shipping containers, their companies
##   place_port_house.gd    sheds, offices, houses made of containers, the ship's deckhouse, and what stands in them
##   place_port_props.gd    stacks, planks, steel stairs, tugs, bollards, trucks, painted ground, the lunch garden
##   place_port_crane.gd    the cranes (stairs in a leg, the cabin)     place_port_ship.gd    hull, decks, railings, funnel, gangway
##   place_port_look.gd     letters, drawings, materials                place_port_far.gd     bridge, city, headlands, gulls (looks only)
##   light_port.gd          sun and sky
##
## THINGS THE MISSION CHANGES
##   fell("crane0" / "crane1")            what hangs from that crane falls on the trucks under it and bursts (1.3 s; rubber ducks)
##   fell("tank0" .. "tank2")             a fuel tank is torn open and black. wreck("tank", i): the same
## SPOTS of its own: crane0, crane1 (at the levers), drop0, drop1 (between the trucks), tanks (where you stand to plant a bomb).
## The plan's "quokkas" lie 1.25 m in front of its "nests": move both together. A point of "water" needs its height (0) too: without
## it it lies on the sea bed, and the boat never arrives.
## Stairs steeper than 0.74 (metres up for each metre along) are lost to the walking map here, and so are rings of narrow stairs.
## After changing its shape in code raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=port --bake

const OwnGround := preload("res://scripts/line/place_port_ground.gd")
const OwnProps := preload("res://scripts/line/place_port_props.gd")
const OwnHouse := preload("res://scripts/line/place_port_house.gd")
const Paint := preload("res://scripts/line/place_port_look.gd")
const Boxes := preload("res://scripts/line/place_port_boxes.gd")
const Crane := preload("res://scripts/line/place_port_crane.gd")
const Far := preload("res://scripts/line/place_port_far.gd")
const Netting := preload("res://scripts/line/place_airfield.gd")

const Q := 3.0
const TANK_R := 6.5
const TANK_H := 9.5
const HANGS := 13.0                        # how high the load hangs over the quay
const LIES := 1.3                          # and where it hits the trucks
const FALL := 1.3                          # seconds
const HALF := 4.1                          # the two halves lie this far from the middle

var _spills: Array = []                    # what bursts out, while it flies: {mm, from, v, spin, floor, t}


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


func _own_plan() -> void:
	Paint.start()
	Paint.boxes()
	var lines := _house_lines()
	for k in _houses.size():
		var own := OwnHouse.new()
		own.setup(_g, lines[k][0], k, false)
		_houses[k] = own


# ================================================================ nodes
func _own_nodes() -> void:
	var out := _out as OwnProps
	var yard := get_node("Outside") as Node3D
	for key: Vector2i in out.cans:
		_add_mesh(yard, "Boxes_%d_%d" % [key.x, key.y], out.cans[key], Paint.boxes())
	for key: Vector2i in out.names:
		_add_mesh(yard, "Names_%d_%d" % [key.x, key.y], out.names[key], Paint.boxes(), 0.0, false)
	var net := MeshInstance3D.new()
	net.name = "Netting"
	net.mesh = out.wire.mesh(Netting._net_material())
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(net)
	var panes := MeshInstance3D.new()
	panes.name = "CabinGlass"
	panes.mesh = out.glass.mesh(Kit.glass_material())
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(panes)
	Kit.bodies(out.fence, yard, BARRIER, {})
	props["loads"] = []
	for i in (plan["cranes"] as Array).size():
		props["loads"].append(_load(i))
	props["tanks"] = []
	for i in (plan["tanks"] as Array).size():
		props["tanks"].append(_tank(i))
	if DisplayServer.get_name() != "headless":
		var far := Far.new()
		far.name = "Far"
		add_child(far)
		far.setup(_g, plan, quality)


func _mesh_on(n: Node3D, nm: String, geo: Kit.Geo, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = geo.mesh(mat)
	n.add_child(mi)
	stats["tris"] = int(stats.get("tris", 0)) + geo.tris()
	return mi


## One of the trucks under crane i, as the props would draw it: [where, its solid boxes].
func _trucks_under(i: int) -> Array:
	var c: Array = plan["cranes"][i]
	var out := []
	for e: Array in plan["parked"]:
		if e[0] == "flatbed" and absf(float(e[2]) - float(c[1])) < 9.0:
			out.append(Transform3D(Basis(Vector3.UP, -deg_to_rad(float(e[3]))), _g.W(e[1], e[2], Q)))
	return out


## What hangs from crane i, the trucks that stand under it, and how both look afterwards.
func _load(i: int) -> Node3D:
	var c: Array = plan["cranes"][i]
	var n := Node3D.new()
	n.name = "Load%d" % i
	add_child(n)
	n.position = _g.W(float(c[0]) + Crane.LOAD_X, c[1], Q)
	var north := Basis(Vector3.UP, PI * 0.5)
	var col := Kit.CK(Kit.PLAIN, Crane.COLOURS[i])
	var m := Kit.Geo.new()                                             # cables and the frame that grips the box
	for x: float in [-1.0, 1.0]:
		for z: float in [-2.4, 2.4]:
			m.tube(Vector3(x, 31.4, z), Vector3(x, 0.45, z), 0.028, 0.028, 4, OwnProps.DARK, false, false)
	m.box(-0.5, 0.0, -5.9, 0.5, 0.42, 5.9, col)
	for z: float in [-5.95, 5.95]:
		m.box(-1.22, 0.0, z - 0.16, 1.22, 0.30, z + 0.16, col)
	_mesh_on(n, "Grip", m, Kit.material()).position.y = HANGS + Boxes.H
	m = Kit.Geo.new()
	Boxes.box(m, m, Transform3D(north, Vector3.ZERO), 12.2, Boxes.FRAGILE, 0.2)
	_mesh_on(n, "Box", m, Paint.boxes()).position.y = HANGS
	for s: float in [1.0, -1.0]:                                        # its two halves
		m = Kit.Geo.new()
		var none := Kit.Sol.new()
		Boxes.tube(m, m, none, Transform3D(north, Vector3.ZERO), 6.1, Boxes.FRAGILE, 0.6, 2 if s < 0.0 else 1)
		var h := _mesh_on(n, "HalfN" if s < 0.0 else "HalfS", m, Paint.boxes())
		h.transform = _half(s)
		h.visible = false
		var b := StaticBody3D.new()
		b.name = "Body"
		b.collision_layer = 0
		b.collision_mask = 0
		b.set_meta("surface", "metal")
		var o := b.create_shape_owner(b)
		b.shape_owner_set_transform(o, Transform3D(Basis(), Vector3(0, 1.3, 0)))
		b.shape_owner_add_shape(o, Kit.box_shape(Vector3(2.44, 2.6, 6.1)))
		h.add_child(b)
	var k := 0
	for xf: Transform3D in _trucks_under(i):
		m = Kit.Geo.new()
		var solid := Kit.Sol.new()
		for e: Array in OwnProps.vehicle(m, "flatbed", Transform3D()):
			solid.cbox(e[0], e[1], 0.0, "metal")
		var t := Node3D.new()
		t.name = "Truck%d" % k
		n.add_child(t)
		t.global_transform = xf
		_mesh_on(t, "Mesh", m, Kit.material())
		Kit.bodies(solid, t, 1, {})
		k += 1
	return n


## Where a half ends up: on a truck, its torn end on the ground. s = -1: the north one.
static func _half(s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.10 * s) * Basis(Vector3.RIGHT, -0.26 * s), Vector3(0.2 * s, 1.0, HALF * s))


# ================================================================ the fuel tanks
func _tank(i: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Tank%d" % i
	add_child(n)
	n.position = _g.W(plan["tanks"][i][0], plan["tanks"][i][1], Q)
	var white := Kit.C(Kit.PLAIN, 0.90, 0.89, 0.85)
	var col: Color = [Kit.C(Kit.PLAIN, 0.88, 0.20, 0.10), Kit.C(Kit.PLAIN, 0.06, 0.42, 0.62), Kit.C(Kit.PLAIN, 0.96, 0.66, 0.06)][i % 3]
	var m := Kit.Geo.new()
	m.tube(Vector3.ZERO, Vector3(0, TANK_H, 0), TANK_R, TANK_R, 40, white, false, false)
	m.tube(Vector3(0, 0, 0), Vector3(0, 1.0, 0), TANK_R + 0.03, TANK_R + 0.03, 40, col, false, false)
	m.tube(Vector3(0, TANK_H - 1.1, 0), Vector3(0, TANK_H - 0.4, 0), TANK_R + 0.03, TANK_R + 0.03, 40, col, false, false)
	m.tube(Vector3(0, TANK_H, 0), Vector3(0, TANK_H + 0.9, 0), TANK_R + 0.12, 0.6, 40, Kit.C(Kit.PLAIN, 0.80, 0.80, 0.77), true, true)
	for k in 20:                                                      # a railing round the top
		var a := k * TAU / 20.0
		var b := (k + 1) * TAU / 20.0
		var p := Vector3(cos(a), 0, sin(a)) * (TANK_R - 0.15) + Vector3(0, TANK_H, 0)
		var q := Vector3(cos(b), 0, sin(b)) * (TANK_R - 0.15) + Vector3(0, TANK_H, 0)
		m.tube(p, p + Vector3(0, 1.0, 0), 0.03, 0.03, 5, col)
		m.tube(p + Vector3(0, 1.0, 0), q + Vector3(0, 1.0, 0), 0.03, 0.03, 5, col, false, false)
	for k in 22:                                                      # steps that wind round it (nobody can climb them: they start 3 m up)
		var a := -0.6 - k * 0.085
		var d := Vector3(cos(a), 0, sin(a))
		m.obox(Transform3D(Basis(Vector3.UP, -a), d * (TANK_R + 0.45) + Vector3(0, 3.0 + k * 0.29, 0)), Vector3(0.85, 0.05, 0.62), OwnProps.STEEL, 0)
		m.tube(d * (TANK_R + 0.85) + Vector3(0, 3.0 + k * 0.29, 0), d * (TANK_R + 0.85) + Vector3(0, 4.0 + k * 0.29, 0), 0.02, 0.02, 4, col)
	for e: Array in [[PI * 1.5, 0.0], [PI * 1.0, 1.0], [PI * 0.5, 0.0]]:   # a drawing on every side, bent round it
		var pic: String = [["wave", "sun"], ["fish", "gull"], ["sun", "wave"]][i % 3][int(e[1])]
		_wrap(m, Paint._pics[pic], float(e[0]) + 0.42, 4.7, 4.4, col)
		_wrap(m, (Paint._glyph[str(i + 1)] as Array)[0], float(e[0]) - 0.42, 4.7 - 1.9, 3.8, col, true)
	_mesh_on(n, "Mesh", m, Kit.material())
	m = Kit.Geo.new()                                                  # torn open and burnt
	var soot := Kit.C(Kit.METAL, 0.10, 0.09, 0.085)
	var rust := Kit.C(Kit.METAL, 0.30, 0.17, 0.10)
	var seg := 30
	for k in seg:
		var a := k * TAU / seg
		var b := (k + 1) * TAU / seg
		var ha := 4.7 + 1.9 * sin(a * 2.0 + i) + 0.9 * sin(a * 7.0 + i * 2.0) + 0.6 * sin(a * 13.0)
		var hb := 4.7 + 1.9 * sin(b * 2.0 + i) + 0.9 * sin(b * 7.0 + i * 2.0) + 0.6 * sin(b * 13.0)
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var la := 0.4 + 0.10 * ha * (1.0 if k % 3 else 1.6)
		var lb := 0.4 + 0.10 * hb * (1.0 if (k + 1) % 3 else 1.6)
		for s: float in [1.0, -1.0]:
			m.face(da * TANK_R, db * TANK_R, db * TANK_R + Vector3(0, 2.6, 0), da * TANK_R + Vector3(0, 2.6, 0), rust if s > 0.0 else soot, (da + db) * s)
			m.face(da * TANK_R + Vector3(0, 2.6, 0), db * TANK_R + Vector3(0, 2.6, 0), db * (TANK_R + lb) + Vector3(0, hb, 0), da * (TANK_R + la) + Vector3(0, ha, 0), soot if s > 0.0 or k % 4 else rust, (da + db) * s)
	m.tube(Vector3(0, 0.3, 0), Vector3(0, 0.5, 0), TANK_R - 0.1, TANK_R - 0.1, 24, Kit.C(Kit.PLAIN, 0.03, 0.03, 0.03), false, true)
	for s: float in [1.0, -1.0]:                                        # its lid, half in it
		m.tube(Vector3(0.9, 3.1, -0.6), Vector3(0.9 + 0.16 * s, 3.1 + 0.22 * s, -0.6 + 0.07 * s), 5.3, 5.1, 26, soot if s > 0.0 else rust, false, true)
	var w := _mesh_on(n, "Wreck", m, Kit.material())
	w.visible = false
	Kit.bodies(_tank_solid(), n, 1, {})
	return n


## Something flat bent round the tank: `a` = where its middle is.
func _wrap(m: Kit.Geo, tris: PackedVector2Array, a: float, h: float, size: float, col: Color, letter := false) -> void:
	var r := TANK_R + 0.05
	for k in range(0, tris.size(), 3):
		var v := []
		for q in 3:
			var p := tris[k + q] * size
			var b := a - p.x / r
			v.append(Vector3(cos(b) * r, h + p.y, sin(b) * r))
		m.tri(v[0], v[1], v[2], ((v[0] + v[1] + v[2]) * Vector3(1, 0, 1)).normalized(), col)


static func _tank_solid() -> Kit.Sol:
	var s := Kit.Sol.new()
	for k in 4:                                                        # (four turned boxes make a round thing with 16 corners)
		var a := TANK_R * 1.962
		var b := TANK_R * 0.39
		s.cbox(Vector3(0, TANK_H * 0.5, 0), Vector3(a, TANK_H, b), k * PI * 0.25, "metal")
		s.cbox(Vector3(0, TANK_H * 0.5, 0), Vector3(TANK_R * 1.663, TANK_H, TANK_R * 1.111), k * PI * 0.25 + PI / 8.0, "metal")
	return s


# ================================================================ what the mission changes
func fell(id: String) -> void:
	if id.begins_with("tank"):
		wreck("tank", int(id.trim_prefix("tank")))
		return
	var i := int(id.trim_prefix("crane"))
	if not id.begins_with("crane") or i >= (props["loads"] as Array).size():
		return
	var n: Node3D = props["loads"][i]
	var b := n.get_node_or_null("Box") as MeshInstance3D
	if b == null or b.has_meta("gone"):
		return
	b.set_meta("gone", true)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		_burst(i)
		return
	var tw := create_tween()
	tw.tween_property(b, "position:y", LIES, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(b, "rotation:z", 0.05, FALL)
	tw.tween_callback(_burst.bind(i))
	var gr := n.get_node("Grip") as Node3D                              # what let go of it bounces on its cables
	var tg := create_tween()
	tg.tween_property(gr, "position:y", gr.position.y + 0.9, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tg.tween_property(gr, "position:y", gr.position.y - 0.4, 0.5).set_trans(Tween.TRANS_SINE)
	tg.tween_property(gr, "position:y", gr.position.y, 0.5).set_trans(Tween.TRANS_SINE)


func _burst(i: int) -> void:
	var n: Node3D = props["loads"][i]
	(n.get_node("Box") as Node3D).visible = false
	for nm: String in ["HalfN", "HalfS"]:
		var h := n.get_node(nm) as Node3D
		h.visible = true
		(h.get_node("Body") as StaticBody3D).collision_layer = 1
	for k in 2:
		var t := n.get_node_or_null("Truck%d/Mesh" % k) as Node3D
		if t:                                                            # trucks don't get up from that
			t.scale = Vector3(1.05, 0.66, 1.0)
			t.rotation.z = 0.04 if k == 0 else -0.05
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var gm := get_parent()
	if gm and gm.get("fx") != null:
		gm.fx.wreck_fire(n.global_position + Vector3(1.6, 1.4, -HALF), 1.1, 3600.0)
	_spill(n.global_position + Vector3(0, 1.6, 0), i)


## Everything in the box flies out: rubber ducks from the first one, beach balls from the second. (It did say fragile.)
func _spill(from: Vector3, i: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.mesh = _duck() if i == 0 else _ball()
	mm.instance_count = [50, 90, 130][quality]
	var mi := MultiMeshInstance3D.new()
	mi.name = "Spill%d" % i
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 20, 32))
	add_child(mi)
	mi.global_position = from
	var e := {"mm": mm, "p": [], "v": [], "r": [], "t": 0.0, "low": Q + (0.0 if i == 0 else 0.22) - from.y}
	for k in mm.instance_count:
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(1.0, 7.5)
		e["p"].append(Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.0, 1.2), _rng.randf_range(-3.0, 3.0)))
		e["v"].append(Vector3(cos(a) * out, _rng.randf_range(3.0, 10.5), sin(a) * out))
		e["r"].append(Vector3(_rng.randf_range(-7, 7), _rng.randf() * TAU, _rng.randf_range(-7, 7)))
	_spills.append(e)


func _process(dt: float) -> void:
	super._process(dt)
	for e: Dictionary in _spills.duplicate():
		e["t"] = float(e["t"]) + dt
		var t: float = e["t"]
		var low: float = e["low"]
		var moving := false
		var mm: MultiMesh = e["mm"]
		for k in mm.instance_count:
			var v: Vector3 = e["v"][k]
			var p: Vector3 = e["p"][k]
			var r: Vector3 = e["r"][k]
			if v != Vector3.ZERO:
				moving = true
				v.y -= 14.0 * dt
				p += v * dt
				if p.y < low:
					p.y = low
					v = Vector3(v.x * 0.5, -v.y * 0.42, v.z * 0.5) if v.y < -1.6 else Vector3.ZERO
				e["v"][k] = v
				e["p"][k] = p
			var up := maxf(0.0, 1.0 - t / 2.2) if v != Vector3.ZERO else 0.0
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, r.y) * Basis(Vector3.RIGHT, r.x * up) * Basis(Vector3.BACK, r.z * up), p))
		if not moving or t > 6.0:
			_spills.erase(e)


static func _duck() -> ArrayMesh:
	var m := Kit.Geo.new()
	var y := Kit.C(Kit.PLAIN, 0.99, 0.80, 0.08)
	m.dome(Vector3(0, 0.13, 0), Vector3(0.15, 0.13, 0.19), 9, 6, y, -PI * 0.5)
	m.dome(Vector3(0, 0.31, -0.09), Vector3(0.095, 0.095, 0.095), 9, 6, y, -PI * 0.5)
	m.dome(Vector3(0, 0.29, -0.20), Vector3(0.045, 0.02, 0.05), 7, 4, Kit.C(Kit.PLAIN, 0.95, 0.40, 0.05), -PI * 0.5)
	m.dome(Vector3(0, 0.19, 0.17), Vector3(0.06, 0.07, 0.06), 6, 4, y, -PI * 0.5)
	for x: float in [-0.055, 0.055]:
		m.dome(Vector3(x, 0.34, -0.155), Vector3(0.018, 0.022, 0.018), 5, 4, OwnProps.DARK, -PI * 0.5)
	return m.mesh(Kit.material())


static func _ball() -> ArrayMesh:
	var m := Kit.Geo.new()
	var cols := [Color(0.90, 0.12, 0.10), Color(0.84, 0.83, 0.79), Color(0.08, 0.42, 0.75), Color(0.84, 0.83, 0.79), Color(0.88, 0.60, 0.06), Color(0.84, 0.83, 0.79)]
	var r := 0.22
	for s in 12:
		for k in 6:
			var a := [s * TAU / 12.0, (s + 1) * TAU / 12.0]
			var b := [-PI * 0.5 + k * PI / 6.0, -PI * 0.5 + (k + 1) * PI / 6.0]
			var at_ := func(i: int, j: int) -> Vector3: return Vector3(cos(b[j]) * cos(a[i]), sin(b[j]), cos(b[j]) * sin(a[i])) * r
			m.face(at_.call(0, 1), at_.call(1, 1), at_.call(1, 0), at_.call(0, 0), Kit.CK(Kit.PLAIN, cols[s / 2]), Vector3(cos((a[0] + a[1]) * 0.5) * cos(b[0] + 0.2), sin((b[0] + b[1]) * 0.5), sin((a[0] + a[1]) * 0.5) * cos(b[0] + 0.2)))
	return m.mesh(Kit.material())


func wreck(what: String, i: int = 0) -> void:
	if what == "tank" and i >= 0 and i < (props["tanks"] as Array).size():
		var t: Node3D = props["tanks"][i]
		(t.get_node("Mesh") as Node3D).visible = false
		(t.get_node("Wreck") as Node3D).visible = true


# ================================================================ the walking map
func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	src.add_faces((_out as OwnProps).fence.nav_faces(), Transform3D.IDENTITY)
	for e: Array in plan["tanks"]:
		src.add_faces(_tank_solid().nav_faces(), Transform3D(Basis(), _g.W(e[0], e[1], Q)))
	for i in (plan["cranes"] as Array).size():
		var s := Kit.Sol.new()
		for xf: Transform3D in _trucks_under(i):
			for e: Array in OwnProps.vehicle(Kit.Geo.new(), "flatbed", Transform3D()):
				s.cbox(xf * (e[0] as Vector3), e[1], atan2(xf.basis.z.x, xf.basis.z.z), "metal")
		var c: Array = plan["cranes"][i]
		for q: float in [-HALF, HALF]:                                  # and where the halves will lie: nobody plans a way through there
			s.cbox(_g.W(float(c[0]) + Crane.LOAD_X, float(c[1]) - q, Q + 1.8), Vector3(2.7, 3.4, 6.2), 0.0, "metal")
		src.add_faces(s.nav_faces(), Transform3D.IDENTITY)


## Places to look round: the corners of the stacks, besides those of the houses.
func _find_posts(nm: NavigationMesh) -> void:
	super._find_posts(nm)
	var home := []
	for p: Vector3 in _home_spots():
		var q := _stand(p, 1.5)
		home.append(q[1] if q else -1)
	for e: Array in (_out as OwnProps).corners:
		var h := float(e[4]) if e.size() > 4 else Q
		var corner := _g.W(e[0], e[1], h)
		var su := float(e[2])
		var sv := float(e[3])
		for q in 2:
			var out := Vector3(su, 0, 0) if q == 0 else Vector3(0, 0, -sv)
			var along := Vector3(0, 0, -sv) if q == 0 else Vector3(su, 0, 0)
			_try_cover(corner + out * 0.52 - along * 0.55, (along - out * 0.55).normalized(), true, _g.place_at(e[0], e[1]), corner + along * 0.9 - out * 0.2, home)


## Never exactly on an edge between two pieces of ground: a ray slips through there.
func _true_height(p: Vector3) -> Vector3:
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))


# ================================================================ names and spots
func place_name(p: Vector3) -> String:
	if p.y > Q + 4.0:
		for i in (plan["cranes"] as Array).size():
			var v := to_plan(p) - Vector2(plan["cranes"][i][0], plan["cranes"][i][1])
			if v.x > -1.0 and v.x < 11.5 and v.y > -12.5 and v.y < -2.5:
				return "crane %d" % (i + 1)
	return super.place_name(p)


## The balconies and the wings of the bridge belong to the deckhouse.
func _house_at(p: Vector3, grow: float = 0.0) -> House:
	var h := super._house_at(p, grow)
	if h == null and p.y > 9.5 and p.x < _g.wx(92.0):
		h = super._house_at(p, grow + 3.7)
		if h and h.nm != "Deckhouse":
			return null
	return h


func _own_spots() -> void:
	for i in (plan["cranes"] as Array).size():
		var c: Array = plan["cranes"][i]
		spots["crane%d" % i] = place_of(Crane.lever(c))
		spots["drop%d" % i] = _g.W(float(c[0]) + Crane.LOAD_X, c[1], Q)
	spots["tanks"] = (plan["tanks"] as Array).map(func(e: Array) -> Vector3: return _g.W(e[0], float(e[1]) + TANK_R + 1.0, Q))


func _fill_grounds() -> void:
	super._fill_grounds()
	for z: Array in plan["zones"]:
		if not str(z[0]) in ["the harbour", "the ship"]:
			_place(z[0], "street" if str(z[0]).begins_with("Alley") else "yard", z[1], z[2], float(z[1]) + float(z[3]), float(z[2]) + float(z[4]), Q, Q + 14.0)
	var s: Dictionary = plan["ship"]
	_place("the ship", "yard", s["x"][0], s["y"][0], s["x"][1], s["y"][1], 6.5, 30.0)
	for i in (plan["cranes"] as Array).size():
		var c: Array = plan["cranes"][i]
		_place("crane %d" % (i + 1), "tower", float(c[0]) + 1.0, float(c[1]) - 11.6, float(c[0]) + 10.6, float(c[1]) - 3.4, Q, Q + 31.0)


# ================================================================ the map (M)
const MAP_BOX := [Color(0.62, 0.26, 0.18), Color(0.20, 0.36, 0.52), Color(0.24, 0.44, 0.30), Color(0.66, 0.48, 0.18)]

func map_shapes() -> Array:
	var box := func(x: float, y: float, w: float, d: float) -> Array: return [[x, y], [x + w, y], [x + w, y + d], [x, y + d]]
	var r := map_rect().grow(60.0)
	var out := [{"kind": "poly", "pts": box.call(r.position.x, r.position.y, r.size.x, r.size.y), "color": Color(0.09, 0.22, 0.32)}]
	var houses_ := []
	for e: Dictionary in super.map_shapes().slice(1):
		if e["kind"] == "house":
			houses_.append(e)
		else:
			out.append(e)
	var g := _g as OwnGround
	var hull := []
	for s: float in [-1.0, 1.0]:
		var ln := []
		var y := float(plan["ship"]["y"][0])
		while y <= float(plan["ship"]["y"][1]):
			ln.append([g.middle() + s * g.beam(y), y])
			y += 2.0
		if s > 0.0:
			ln.reverse()
		hull.append_array(ln)
	out.append({"kind": "poly", "pts": hull, "color": Color(0.24, 0.34, 0.46)})
	for e: Array in plan["ship"]["bays"]:
		out.append({"kind": "poly", "pts": box.call(g.middle() - 7.5, float(e[0]), 15.0, 12.2), "color": MAP_BOX[int(e[0]) % 4].darkened(0.1)})
	var gw: Array = plan["ship"]["gangway"]
	out.append({"kind": "line", "pts": [[89.0, gw[0]], [96.6, gw[0]]], "w": 1.8, "color": Color(0.90, 0.70, 0.20), "steps": true})
	for t: Array in g.tugs:
		out.append({"kind": "poly", "pts": box.call(t[0], t[1], float(t[2]) - float(t[0]), float(t[3]) - float(t[1])), "color": Color(0.42, 0.20, 0.16)})
	var n := 0
	for e: Array in plan["stacks"]:
		var along: bool = e[2] == "x"
		out.append({"kind": "poly", "pts": box.call(e[0], e[1], e[3] if along else 2.44, 2.44 if along else e[3]), "color": (MAP_BOX[n % 4] as Color).darkened(0.30 - 0.07 * int(e[4]))})
		n += 1
	for e: Array in plan["open_boxes"]:
		var along: bool = e[2] == "x"
		var c := OwnProps._mid(e)
		var h := float(e[3]) * 0.5
		out.append({"kind": "line", "pts": [[c.x - h, c.y], [c.x + h, c.y]] if along else [[c.x, c.y - h], [c.x, c.y + h]], "w": 1.9, "color": Color(0.80, 0.76, 0.62), "steps": float(e[4]) > 1.0})
	for e: Array in plan["planks"]:
		out.append({"kind": "line", "pts": [[e[0], e[1]], [e[3], e[4]]], "w": e[6], "color": MAP_LIKE["wood"].lightened(0.25), "steps": false})
	for e: Array in plan["tanks"]:
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": TANK_R, "color": Color(0.74, 0.74, 0.70)})
	for e: Array in plan["cranes"]:
		out.append({"kind": "line", "pts": [[40.0, e[1]], [138.0, e[1]]], "w": 1.6, "color": Color(0.86, 0.40, 0.16), "steps": false})
		out.append({"kind": "poly", "pts": box.call(float(e[0]) + 1.0, float(e[1]) - 11.6, 9.4, 8.0), "color": Color(0.90, 0.46, 0.18)})
	return out + houses_


func map_names() -> Array:
	var out := super.map_names()
	for b: Array in plan["blocks_at"]:
		out.append({"at": [float(b[1]) + 12.3, float(b[2]) + 10.4], "text": b[0], "size": "big", "turn": false, "room": 20.0})
	for i in (plan["cranes"] as Array).size():
		out.append({"at": [float(plan["cranes"][i][0]) + 5.0, float(plan["cranes"][i][1]) - 7.6], "text": "crane %d" % (i + 1), "size": "house", "turn": false, "room": 12.0})
	out.append({"at": [79.0, 118.0], "text": "the ship", "size": "big", "turn": true, "room": 40.0})
	return out
