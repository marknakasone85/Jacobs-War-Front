extends RefCounted
## The first-person guns, made in code (viewmodel.gd holds and moves them). Our own designs, no real brands.
## Seven of them here, the pistols you can buy in view_guns_side.gd, everything you can put on a gun in view_guns_parts.gd.
## Gun space: x right, y up, -Z forward; the origin is the top of the pistol grip, on the middle line. Outlines are
## (f, y) with f = metres forward. Every gun is a few parts, so things can move: Body, Bolt (bolt carrier, slide or
## bolt handle), Mag, Handle (charging handle), Trigger, Cover, Pump, Rocket...
##   build(id, fit) -> {"root": Node3D, "parts": {name: Node3D}, "tris": int, and what its function below returns}
## fit = what's on it, as in arms.gd: {"muzzle": "suppressor", "optic": "x3", "under": "grip", "laser": "laser", "mag": "longmag"}.
## A gun with its parts is one name, its key: "rifle+x3+suppressor" (key()); meshes and finger poses are kept by that name.
##   prepare([...])   makes guns in the background: ids, keys, or [id, fit]        ready(id, fit)   is it made?
##   display(id, fit) the gun by itself for a shop window: ordinary materials, about its middle, its real size

const VM := preload("res://scripts/line/view_mesh.gd")
const Mats := preload("res://scripts/line/view_mats.gd")
const Hand := preload("res://scripts/line/view_hand.gd")
const VB = VM.VB
const O = VM.Outline

## The knife in the left hand: across the palm from its heel to the root of the first finger, so that it points on from
## the forearm rather than across it (the knife's own space: point to -Z, edge down).
const KNIFE := Transform3D(Vector3(0.5817, 0.0, 0.8134), Vector3(0.0, 1.0, 0.0), Vector3(-0.8134, 0.0, 0.5817), Vector3(0.0, -0.0350, -0.0700))

const ORDER := ["rifle", "smg", "mg", "sniper", "pistol", "shotgun", "launcher"]
const SIDES := ["p45", "p57", "wheel"]
const ALL := ["rifle", "smg", "mg", "sniper", "pistol", "shotgun", "launcher", "p45", "p57", "wheel", "gl40"]
## Which part goes on which gun (the same as "for" in arms.gd: viewmodel_show.gd --check compares them). "gl40" is the rifle
## with the launcher in your hand, so it takes whatever else is on the rifle.
const FITS := {"suppressor": ["rifle", "smg", "sniper", "pistol", "p45", "p57"], "brake": ["rifle", "mg", "sniper", "wheel"], "holo": ["rifle", "smg", "mg", "shotgun"],
	"x3": ["rifle", "mg"], "x10": ["sniper"], "dot": ["pistol", "p45", "p57", "wheel"], "grip": ["rifle", "smg"], "gl40": ["rifle"],
	"laser": ["rifle", "smg", "shotgun", "pistol", "p45", "p57"], "longmag": ["rifle", "smg", "pistol"]}
const PLACES := ["optic", "muzzle", "under", "laser", "mag"]
const PLACE_OF := {"suppressor": "muzzle", "brake": "muzzle", "holo": "optic", "x3": "optic", "x10": "optic", "dot": "optic", "grip": "under", "gl40": "under", "laser": "laser", "longmag": "mag"}
const ZOOM := {"holo": 1.35, "x3": 3.2, "x10": 10.0}
const KEEP := 24                        # this many guns with parts are kept (a shop shows many)

static var _meshes := {}                # key -> all about that gun
static var _used := []                  # the keys with parts, the last one used at the end
static var _poses := {}                 # finger poses, by what the hands hold: most parts change nothing about them
static var _task := -1                  # the background worker, its list, and what it has finished
static var _queue := []
static var _now := ""
static var _busy := false
static var _done := {}
static var _lock := Mutex.new()
static var _stop := false
static var _more := {}
static var plain := false               # tests: no baked shade (it takes half of the time)


class Kit extends RefCounted:
	var vb := {}
	var pivot := {}
	var fit := {}

	## The part on one place of the gun, or "".
	func on(place: String) -> String:
		return str(fit.get(place, ""))

	## The builder for a part; pivot = where it turns or slides from (only matters the first time).
	func part(n: String, at := Vector3.ZERO) -> VB:
		if not vb.has(n):
			vb[n] = VB.new()
			pivot[n] = at
		return vb[n]


static func v2(f: float, y: float) -> Vector2:
	return Vector2(f, y)


## A point given as metres right, up, forward.
static func at(x: float, y: float, f: float) -> Vector3:
	return Vector3(x, y, -f)


## A hand's place: the middle of its palm on point, fingers along dir, the back of the hand towards back.
static func hold(point: Vector3, dir: Vector3, back: Vector3, mirrored := false, palm := Vector3(0.0, -0.0170, -0.058)) -> Transform3D:
	var z := -dir.normalized()
	var y := (back - z * back.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z)
	if mirrored:
		palm.x = -palm.x
	return Transform3D(b, point - b * palm)


## The right hand on a raked pistol grip: the web of the thumb behind it, the palm on its right. f: the middle of the
## grip at the height of the palm.
static func _on_grip(f: float, y := -0.040) -> Transform3D:
	return hold(at(0.0130, y, f - 0.0050), Vector3(-0.08, -0.20, -1.0), Vector3(1.0, 0.0, 0.04), false, Vector3(0.0, -0.0130, -0.058))


## Where the thumb's joints and tip go: round the back of a grip and forwards along its far side. f: the middle of the
## grip at height y, w and d: half its width and depth; s: -1 right hand (thumb on the left), 1 left hand.
static func _wrap(f: float, y: float, w := 0.0155, d := 0.0215, s := -1.0) -> Array:
	return [at(s * 0.0100, y, f - d - 0.0125), at(s * (w + 0.0115), y - 0.0010, f - d + 0.0120), at(s * (w + 0.0110), y - 0.0040, f - d + 0.0370)]


## The left thumb lying forwards and up along the side of a fore-end. t: the hand, w: half the fore-end's width, rise:
## how steeply it climbs.
static func _lie(t: Transform3D, w: float, rise: float) -> Array:
	var p := t * (Hand.T_POS * Vector3(-1, 1, 1))
	var o := []
	var x := [w + 0.0135, w + 0.0125, w + 0.0115]
	var up := [0.025, 0.022, 0.008]
	for i in 3:
		var dx: float = -float(x[i]) - p.x
		var dy: float = float(up[i]) * rise
		var l: float = Hand.T_LEN[i]
		p += Vector3(dx, dy, -sqrt(maxf(l * l - dx * dx - dy * dy, 0.0001)))
		o.append(p)
	return o


## The name of a gun with what's on it. Parts that don't belong on it are left out.
static func key(id: String, fit := {}) -> String:
	var bits := id.split("+")
	id = bits[0] if ALL.has(bits[0]) else "rifle"
	var on := {}
	for i in range(1, bits.size()):
		on[PLACE_OF.get(bits[i], "")] = bits[i]
	on.merge(fit, true)
	var o := id
	for place: String in PLACES:
		var p := str(on.get(place, ""))
		if FITS.has(p) and PLACE_OF[p] == place and (id if id != "gl40" else "rifle") in (FITS[p] as Array) and not (id == "gl40" and place == "under"):
			o += "+" + p
	return o


## What's on the gun with this name: {place: part}.
static func fit_of(k: String) -> Dictionary:
	var o := {}
	var bits := k.split("+")
	for i in range(1, bits.size()):
		o[PLACE_OF[bits[i]]] = bits[i]
	return o


static func _key_of(x: Variant) -> String:
	if x is Array:
		return key(str(x[0]), x[1] if (x as Array).size() > 1 else {})
	return key(str(x))


## The files with more guns and parts are loaded by the main thread, before the worker needs them.
static func _files() -> void:
	if _more.is_empty():
		_more = {"side": load("res://scripts/line/view_guns_side.gd"), "parts": load("res://scripts/line/view_guns_parts.gd")}


## Make guns in the background, one after the other, so that nothing stops when one is first taken out. (One worker:
## seven at once only wait for each other.) first: before everything else on the list.
static func prepare(list: Array, first := false) -> void:
	_files()
	_lock.lock()
	var n := 0
	for x in list:
		var k := _key_of(x)
		if _meshes.has(k) or _done.has(k) or _now == k:
			continue
		if _queue.has(k):
			if not first:
				continue
			_queue.erase(k)
		if first:
			_queue.insert(n, k)
			n += 1
		else:
			_queue.append(k)
	var go := not _queue.is_empty() and not _busy
	if go:
		_busy = true
	_lock.unlock()
	if go:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
		Hand.rests()
		_stop = false
		_task = WorkerThreadPool.add_task(_work, false, "guns")


static func _work() -> void:
	while true:
		_lock.lock()
		if _stop or _queue.is_empty():
			_busy = false
			_now = ""
			_lock.unlock()
			return
		var k: String = _queue.pop_front()
		_now = k
		_lock.unlock()
		var spec := _make(k)
		_lock.lock()
		_done[k] = spec
		_now = ""
		_lock.unlock()


## Stop the background work (before the game closes).
static func finish() -> void:
	if _task >= 0:
		_stop = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_queue.clear()


## The same without waiting: it makes the gun it's at and no more, until somebody asks again.
static func pause() -> void:
	_stop = true


static func ready(id: String, fit := {}) -> bool:
	var k := key(id, fit)
	_lock.lock()
	var yes := _meshes.has(k) or _done.has(k)
	_lock.unlock()
	return yes


## A gun from the background worker: what it has made, is making, or makes next now (two threads never build at once).
## Empty if the worker isn't running.
static func _collect(k: String) -> Dictionary:
	_lock.lock()
	var there := _done.has(k) or _now == k
	if not there and _busy:
		_queue.erase(k)
		_queue.push_front(k)
		there = true
	_lock.unlock()
	while there:
		_lock.lock()
		var spec: Dictionary = _done.get(k, {})
		_done.erase(k)
		there = _busy                   # (it has been told to stop: make it here)
		_lock.unlock()
		if not spec.is_empty():
			return spec
		OS.delay_msec(2)
	return {}


## Everything about a gun except its meshes: shapes, baked shade, and how the fingers close on it.
static func _make(name_: String) -> Dictionary:
	var k := Kit.new()
	var id := name_.get_slice("+", 0)
	k.fit = fit_of(name_)
	if id == "gl40":
		k.fit["under"] = "gl40"
	var spec: Dictionary
	match id:
		"rifle", "gl40":
			spec = _rifle(k)
		"smg":
			spec = _smg(k)
		"mg":
			spec = _mg(k)
		"sniper":
			spec = _sniper(k)
		"pistol":
			spec = _pistol(k)
		"shotgun":
			spec = _shotgun(k)
		"launcher":
			spec = _launcher(k)
		_:
			spec = (_more["side"] as GDScript).call("make", k, id)
	if not k.fit.is_empty():
		(_more["parts"] as GDScript).call("put_on", k, id, spec)
	if spec.has("lie"):
		spec["thumb_l"] = _lie(spec["hand_l"], spec["lie"][0], spec["lie"][1])
	if not plain:
		_shade(k)
	for n: String in k.vb:
		var b: VB = k.vb[n]
		var pv: Vector3 = k.pivot[n]
		for i in b.v.size():
			b.v[i] -= pv
	spec["kit"] = k
	spec["fit"] = k.fit
	spec["poses"] = _solved(spec)
	return spec


## The finger poses for these hands and shapes: worked out once.
static func _solved(spec: Dictionary) -> Dictionary:
	var what := []
	for n: String in ["hand_r", "shape_r", "guard", "thumb_r", "trigger", "beside", "hand_l", "shape_l", "over_right", "thumb_l", "mag_hand", "mag_shape", "slide_hand", "slide_shape", "cover_hand", "cover_shape",
			"shell_hand", "shell_shape", "rocket_hand", "rocket_shape", "knob_hand", "knob", "more_hands", "thumbs"]:
		what.append(spec.get(n))
	var h := hash(var_to_str(what))
	if not _poses.has(h):
		_poses[h] = solve(spec)
	return _poses[h]


static func _commit(name_: String, spec: Dictionary) -> void:
	var k: Kit = spec["kit"]
	var ms := {}
	var tris := 0
	for n: String in k.vb:
		var b: VB = k.vb[n]
		ms[n] = b.commit(name_ + "_" + n)
		tris += b.tris
	spec.erase("kit")
	spec["meshes"] = ms
	spec["pivots"] = k.pivot
	spec["tris"] = tris
	_meshes[name_] = spec


static func _spec_of(k: String) -> Dictionary:
	if not _meshes.has(k):
		_files()
		var spec := _collect(k)
		_commit(k, spec if not spec.is_empty() else _make(k))
	if k.contains("+"):
		_used.erase(k)
		_used.append(k)
		if _used.size() > KEEP:
			_meshes.erase(_used.pop_front())
	return _meshes[k]


static func build(id: String, fit := {}) -> Dictionary:
	var k := key(id, fit)
	var sp := _spec_of(k)
	var root := Node3D.new()
	root.name = k.replace("+", "_")
	var parts := _nodes(sp, root, Mats.gun())
	for g: Array in sp.get("glass", []):
		_pane_on(sp, root, parts, g, _pane(g))
	var out := sp.duplicate()
	out["root"] = root
	out["parts"] = parts
	out["id"] = k.get_slice("+", 0)
	out["key"] = k
	return out


## Where the belt runs (right, up): out of the box, up the left side, and into the gun under its cover.
const BELT: Array[Vector2] = [Vector2(-0.0405, -0.0130), Vector2(-0.0430, 0.000), Vector2(-0.0455, 0.0120), Vector2(-0.0470, 0.0240), Vector2(-0.0470, 0.0360), Vector2(-0.0450, 0.0480), Vector2(-0.0410, 0.0595), Vector2(-0.0340, 0.0690), Vector2(-0.0240, 0.0745), Vector2(-0.0120, 0.0770), Vector2(0.0, 0.0775)]


## Puts the rounds of a belt in their places: `phase` 0..1 is how far they are on their way to the next one, `left` how many there still are
## (the last ones leave an empty box behind), `sway` how much it's being shaken.
static func lay_belt(node: Node3D, phase: float, left := 99, sway := 0.0) -> void:
	var n := node.get_child_count()
	var home: Vector2 = BELT[4]
	var turn := (BELT[5] - BELT[3]).angle()
	for i in n:
		var c := node.get_child(i) as Node3D
		c.visible = n - 1 - i < left
		if not c.visible:
			continue
		var p := clampf(i + phase, 0.0, BELT.size() - 1.001)
		var k := int(p)
		var q := BELT[k].lerp(BELT[k + 1], p - k)
		var t := (BELT[mini(k + 2, BELT.size() - 1)] - BELT[k]).lerp(BELT[k + 1] - BELT[maxi(k - 1, 0)], 1.0 - (p - k))
		q.x -= sway * sin(p * 1.9 + phase * TAU) * sin(PI * clampf(p / 9.0, 0.0, 1.0))
		c.position = Vector3(q.x - home.x, q.y - home.y, 0)
		c.rotation.z = t.angle() - turn


static func _links(mi: MeshInstance3D, mat: Material) -> void:
	var one := mi.mesh
	mi.mesh = ArrayMesh.new()
	for i in BELT.size() - 1:
		var c := MeshInstance3D.new()
		c.mesh = one
		c.material_override = mat
		_vm(c)
		mi.add_child(c)
	lay_belt(mi, 0.0)


static func _nodes(sp: Dictionary, root: Node3D, mat: Material) -> Dictionary:
	var parts := {}
	for n: String in sp["meshes"]:
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = sp["meshes"][n]
		mi.material_override = mat
		_vm(mi)
		mi.position = sp["pivots"][n]
		mi.visible = not (sp.get("spare", []) as Array).has(n)
		root.add_child(mi)
		parts[n] = mi
		if n == "Belt":
			_links(mi, mat)
	return parts


## Glass belongs to the whole gun, or to the part that carries it (its seventh number): a slide, a cover.
static func _pane_on(sp: Dictionary, root: Node3D, parts: Dictionary, g: Array, pane: Node3D) -> void:
	if g.size() > 6 and parts.has(g[6]):
		pane.position -= sp["pivots"][g[6]] as Vector3
		(parts[g[6]] as Node3D).add_child(pane)
	else:
		root.add_child(pane)


## A gun by itself, for a shop: ordinary depth and light, standing about its own middle, its real size, muzzle to -Z. It's there
## at once if it has been made before, or else as soon as the background worker has it (at_once: wait for it here).
static func display(id: String, fit := {}, at_once := false) -> Node3D:
	_files()
	return (_more["parts"] as GDScript).call("stand", key(id, fit), at_once)


static func _vm(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2                       # layer 2: tyre marks and scorches don't paint on it
	mi.extra_cull_margin = 4.0
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## A pane of sight glass [centre, width, height, reticle style (-1 none), colour, round]: glass, and the mark in it.
static func _pane(g: Array) -> Node3D:
	var n := Node3D.new()
	n.name = "Glass"
	n.position = g[0]
	var w: float = g[1]
	var h: float = g[2]
	var seg := 28 if g[5] else 4
	for layer in 2:
		if layer == 1 and int(g[3]) < 0:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		for i in seg:
			var a := TAU * (i + 0.5) / seg
			var b := TAU * (i + 1.5) / seg
			var k := 1.0 if g[5] else sqrt(2.0)
			for p: Vector2 in [Vector2.ZERO, Vector2(cos(b), sin(b)) * k, Vector2(cos(a), sin(a)) * k]:
				st.set_uv(p * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(p.x * w * 0.5, p.y * h * 0.5, 0.0))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = Mats.glass() if layer == 0 else Mats.reticle(g[3], g[4])
		_vm(mi)
		n.add_child(mi)
	return n


# ================================================================= baked shade
## Corners and gaps get darker: the gun is dropped into a 6 mm grid, and every corner looks how much of the grid
## in front of it is filled.
static func _shade(k: Kit) -> void:
	const G := 0.006
	var full := {}
	for n: String in k.vb:
		var b: VB = k.vb[n]
		for i in range(0, b.v.size(), 3):
			var p := b.v[i]
			var u := b.v[i + 1] - p
			var w := b.v[i + 2] - p
			var m := int(ceilf(maxf(u.length(), maxf(w.length(), (u - w).length())) / (G * 0.8)))
			if m <= 1:
				full[Vector3i(((p + (u + w) / 3.0) / G).floor())] = true
				continue
			m = mini(m, 70)
			for s in m + 1:
				for t in m + 1 - s:
					full[Vector3i(((p + u * (float(s) / m) + w * (float(t) / m)) / G).floor())] = true
	var seen := {}
	for n: String in k.vb:
		var b: VB = k.vb[n]
		for i in b.v.size():
			var nr := b.n[i]
			var p := b.v[i]
			var key := Vector4i(int(floorf(p.x * 250.0)), int(floorf(p.y * 250.0)), int(floorf(p.z * 250.0)), int(roundf(nr.x * 2.0)) * 25 + int(roundf(nr.y * 2.0)) * 5 + int(roundf(nr.z * 2.0)))
			var ao: float
			if seen.has(key):
				ao = seen[key]
			else:
				var t1 := nr.cross(Vector3.UP if absf(nr.y) < 0.8 else Vector3.RIGHT).normalized()
				var t2 := nr.cross(t1)
				var hit := 0.0
				for q in 9:
					var dir := nr
					if q > 0:
						var a := TAU * q / 8.0
						dir = (nr * 0.75 + (t1 * cos(a) + t2 * sin(a))).normalized()
					for r: float in [0.0115, 0.02, 0.033]:
						if full.has(Vector3i(((p + dir * r) / G).floor())):
							hit += (1.6 if q == 0 else 1.0) * (1.0 if r < 0.012 else (0.75 if r < 0.021 else 0.45))
							break
				ao = clampf(1.12 - hit / 9.0 * 1.15, 0.25, 1.0)
				seen[key] = ao
			b.c[i].a *= ao


## Close the fingers round this gun: solved once, by bending every joint until it touches.
static func solve(g: Dictionary) -> Dictionary:
	var o := {}
	var rest := Hand.rest_pose()
	var r := Hand.grip(g["hand_r"], false, g["shape_r"], rest, [1, 2, 3])
	var all: Array = (g["shape_r"] as Array) + (g.get("guard", []) as Array)
	r = Hand.thumb(g["hand_r"], false, r, g["thumb_r"])
	o["r_on"] = Hand.reach(g["hand_r"], false, r, 0, g["trigger"], g["shape_r"])
	o["r_off"] = Hand.reach(g["hand_r"], false, r, 0, g["beside"], all)
	var sl: Array = g["shape_l"]
	if g.has("over_right"):
		sl = sl + Hand.finger_shapes(g["hand_r"], false, r)
	var l := Hand.grip(g["hand_l"], true, sl, rest, [0, 1, 2, 3])
	o["l"] = Hand.thumb(g["hand_l"], true, l, g["thumb_l"])
	if g.has("mag_hand"):
		var m := Hand.grip(g["mag_hand"], true, g["mag_shape"], rest, [0, 1, 2, 3])
		o["mag"] = Hand.grip(g["mag_hand"], true, g["mag_shape"], m, [4])
	for n: String in ["slide", "cover", "shell", "rocket"]:
		if g.has(n + "_hand"):
			var q := Hand.grip(g[n + "_hand"], true, g[n + "_shape"], rest, [0, 1, 2, 3])
			o[n] = Hand.grip(g[n + "_hand"], true, g[n + "_shape"], q, [4])
	# other places for the left hand: name -> [transform, shapes, which fingers close (the others stay open)]
	var more: Dictionary = g.get("more_hands", {})
	for n: String in more:
		var q := Hand.grip(more[n][0], true, more[n][1], rest, [0, 1, 2, 3])
		o[n] = Hand.grip(more[n][0], true, more[n][1], q, [4])
	# other places for the right thumb: name -> its three points
	var th: Dictionary = g.get("thumbs", {})
	for n: String in th:
		o[n] = Hand.thumb(g["hand_r"], false, o["r_on"], th[n])
	if g.has("knob_hand"):
		o["knob"] = Hand.grip(g["knob_hand"], false, [Hand.shape(g["knob"], Vector3(0.0098, 0.0098, 0.0098), 0.0096)], rest, [0, 1, 2, 3, 4])
	var open := rest.duplicate()
	for f in 4:
		open[f * 4] = 0.18
		open[f * 4 + 1] = 0.30
		open[f * 4 + 2] = 0.18
	o["open"] = open
	var fist := rest.duplicate()
	for f in 4:
		fist[f * 4] = 0.85
		fist[f * 4 + 1] = 1.15
		fist[f * 4 + 2] = 0.65
	fist[16] = 0.35
	fist[18] = 0.55
	fist[19] = 0.55
	o["fist"] = fist
	# hooked fingers for charging handles
	var hook := rest.duplicate()
	for f in 4:
		hook[f * 4] = 0.55
		hook[f * 4 + 1] = 1.25
		hook[f * 4 + 2] = 0.75
	hook[16] = 0.1
	hook[18] = 0.3
	hook[19] = 0.3
	o["hook"] = hook
	# round a grenade
	o["knife"] = Hand.grip(Transform3D.IDENTITY, true, [Hand.shape(KNIFE.origin, Vector3(0.0125, 0.0145, 0.064), 0.011, KNIFE.basis)], rest, [0, 1, 2, 3, 4])
	o["ball"] = Hand.grip(Transform3D.IDENTITY, true, [Hand.shape(Vector3(0.0, -0.0400, -0.0720), Vector3(0.027, 0.027, 0.034), 0.024)], rest, [0, 1, 2, 3, 4])
	return o


# ================================================================= shared pieces
## A raked pistol grip with a moulded palm swell. top / bottom: middle of the grip (f, y); d: depth front to back.
## Returns its skin [outlines, frames], for things that lie on it (_skin_at).
static func _grip(b: VB, top: Vector2, bot: Vector2, w: float, d: float, checks := true) -> Array:
	var outs := []
	var fr: Array[Transform3D] = []
	var ax := (bot - top).normalized()
	var n := 9
	for i in n:
		var t := float(i) / (n - 1)
		var c := top.lerp(bot, t)
		var swell := sin(t * PI) * 0.0022
		var fing := 0.0011 * sin(t * PI * 3.2 + 0.4)
		var ww := w + swell * 1.2 + 0.003 * smoothstep(0.75, 1.0, t)
		var dd := d + swell + fing + 0.005 * smoothstep(0.7, 1.0, t) - 0.004 * smoothstep(0.3, 0.0, t)
		outs.append(O.oval(ww, dd, 20, 2.9))
		# the section's Y runs forwards, square to the grip
		var yy := Vector3(0, ax.x, ax.y).normalized()
		fr.append(Transform3D(Basis(Vector3.RIGHT, yy, Vector3.RIGHT.cross(yy)), at(0, c.y, c.x)))
	b.loft(outs, fr, 0.001, 0.003)
	if checks:
		var mid := top.lerp(bot, 0.52)
		var dir3 := at(0, ax.y, ax.x)
		for s: float in [-1.0, 1.0]:
			b.knurl(at(s * (w * 0.5 + 0.0009), mid.y, mid.x), Vector3(s, 0, 0), dir3, (bot - top).length() * 0.56, d * 0.42, 0.0032, 0.0006)
	return [outs, fr]


## A place on the skin of a grip (or anything lofted): t from its top 0 to its bottom 1, a round it (0 right, 90 in front,
## 180 left, 270 behind). Returns [point, normal].
static func _skin_at(skin: Array, t: float, a: float) -> Array:
	var outs: Array = skin[0]
	var fr: Array[Transform3D] = skin[1]
	var x := clampf(t, 0.0, 1.0) * (fr.size() - 1)
	var i := mini(int(x), fr.size() - 2)
	var o: O = outs[i]
	var q: O = outs[i + 1]
	var m := o.p.size()
	var y := fposmod(a / 360.0, 1.0) * m
	var j := int(y) % m
	var k := (j + 1) % m
	var u := y - floorf(y)
	var p0 := o.p[j].lerp(o.p[k], u)
	var p1 := q.p[j].lerp(q.p[k], u)
	var n := o.n[j].lerp(o.n[k], u)
	return [(fr[i] * Vector3(p0.x, p0.y, 0)).lerp(fr[i + 1] * Vector3(p1.x, p1.y, 0), x - i), (fr[i].basis * Vector3(n.x, n.y, 0)).normalized()]


## Rough polymer: small bumps thrown about on a grip's skin, between two heights and two angles.
static func _pebbles(b: VB, skin: Array, t0: float, t1: float, a0: float, a1: float, n: int, rng: RandomNumberGenerator) -> void:
	var keep := b.wear
	b.wear = 0.25
	for i in n:
		var s := _skin_at(skin, lerpf(t0, t1, clampf(fposmod(i * 0.61803, 1.0) + rng.randf_range(-0.015, 0.015), 0.0, 1.0)), lerpf(a0, a1, (i + 0.5) / n))
		var p: Vector3 = s[0]
		var nr: Vector3 = s[1]
		var u := nr.cross(Vector3.RIGHT if absf(nr.x) < 0.7 else Vector3.UP).normalized()
		var w := nr.cross(u)
		var r := rng.randf_range(0.0008, 0.0014)
		var top := p + nr * rng.randf_range(0.0004, 0.0007)
		var turn := rng.randf() * TAU
		for k in 4:
			var c := (u * cos(turn + TAU * k / 4.0) + w * sin(turn + TAU * k / 4.0)) * r - nr * 0.0001
			var d := (u * cos(turn + TAU * (k + 1) / 4.0) + w * sin(turn + TAU * (k + 1) / 4.0)) * r - nr * 0.0001
			var fn := ((c + d).normalized() + nr * 1.3).normalized()
			b.tri(p + c, p + d, top, fn, fn, fn, 1.0)
	b.wear = keep


## Bars across the front (a = 90) or the back (270) of a grip, bent round it: da degrees to both sides, h high.
static func _bars(b: VB, skin: Array, t0: float, t1: float, a: float, n: int, da := 20.0, h := 0.0007) -> void:
	const ACROSS := 6
	var st := (t1 - t0) / n
	for i in n:
		var t := t0 + (i + 0.5) * st
		var rows := []
		for k in ACROSS + 1:
			var g := a - da + 2.0 * da * k / ACROSS
			var e := h * (0.0 if k == 0 or k == ACROSS else 1.0)          # it runs out flat at both ends
			var row := []
			for q: Array in [[-0.36, -0.0001], [-0.16, e], [0.16, e], [0.36, -0.0001]]:
				var s := _skin_at(skin, t + float(q[0]) * st, g)
				row.append((s[0] as Vector3) + (s[1] as Vector3) * float(q[1]))
			row.append(_skin_at(skin, t, g)[1])
			rows.append(row)
		var down := ((_skin_at(skin, t1, a)[0] as Vector3) - (_skin_at(skin, t0, a)[0] as Vector3)).normalized()
		for k in ACROSS:
			var p: Array = rows[k]
			var q: Array = rows[k + 1]
			var n0: Vector3 = p[4]
			var n1: Vector3 = q[4]
			b.quad(p[0], q[0], q[1], p[1], (n0 - down).normalized(), (n1 - down).normalized(), (n1 - down).normalized(), (n0 - down).normalized(), 0.5)
			b.quad(p[1], q[1], q[2], p[2], n0, n1, n1, n0, 0.7)
			b.quad(p[2], q[2], q[3], p[3], (n0 + down).normalized(), (n1 + down).normalized(), (n1 + down).normalized(), (n0 + down).normalized(), 0.5)


## A trigger guard: a flat strip bent through the points (f, y), rounded between them.
static func _guard(b: VB, pts: Array, w := 0.0105, th := 0.0032) -> void:
	var path := PackedVector3Array()
	var last := pts.size() - 1
	for i in last:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var a := (q - (pts[maxi(i - 1, 0)] as Vector2)) * 0.5
		var c := ((pts[mini(i + 2, last)] as Vector2) - p) * 0.5
		var l := (q - p).length()
		a = a.limit_length(l)                    # a short step after a long one mustn't swing out
		c = c.limit_length(l)
		for k in 3:
			var u := k / 3.0
			var v := p * (2.0 * u * u * u - 3.0 * u * u + 1.0) + a * (u * u * u - 2.0 * u * u + u) + q * (3.0 * u * u - 2.0 * u * u * u) + c * (u * u * u - u * u)
			path.append(at(0, v.y, v.x))
	path.append(at(0, (pts[last] as Vector2).y, (pts[last] as Vector2).x))
	b.sweep(path, O.rect(th, w, 0.0008), Vector3.RIGHT, 0.0006)


## A pale etched number: what a serial number or a scale looks like on dark metal.
static func _etch(b: VB, text: String, c: Vector3, nr: Vector3, dir: Vector3, h: float, k := Color(0.46, 0.45, 0.43)) -> void:
	var keep := [b.col, b.rough, b.metal, b.grain, b.wear]
	b.mat(k, 0.6, 0.0, 0.0, 0.0)
	b.digits(text, c, nr, dir, h)
	b.mat(keep[0], keep[1], keep[2], keep[3], keep[4])


static func _dice(n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = n
	return r


## A flat woven strap through points, seen from out: olive webbing, a little frayed in colour.
static func _strap(b: VB, pts: Array, out: Vector3, w := 0.017) -> void:
	b.mat(Color(0.33, 0.30, 0.215), 0.92, 0.0, 1.0, 0.25)
	b.sweep(PackedVector3Array(pts), O.rect(w, 0.0022, 0.0008), out, 0.0006)


## A curved trigger blade.
static func _trigger(k: Kit, f: float, y0: float, y1: float) -> void:
	var b := k.part("Trigger", at(0, y0, f - 0.002))
	b.steel(1.1)
	var path := PackedVector3Array()
	for i in 7:
		var t := i / 6.0
		path.append(at(0, lerpf(y0 + 0.003, y1, t), f - 0.0045 * sin(t * PI * 0.8) + 0.0035 * t))
	b.sweep(path, O.rect(0.0032, 0.0072, 0.0009), Vector3.RIGHT, 0.0006)


## A loaded round lying along -Z with its base at p.
static func _round(b: VB, p: Vector3, r: float, l: float, dir := Vector3.FORWARD, bullet := true) -> void:
	b.brass()
	b.lathe(p, dir, [Vector2(r * 0.46, 0), Vector2(r, 0), Vector2(r, 0.0012), Vector2(r * 0.86, 0.0018), Vector2(r * 0.95, 0.003), Vector2(r * 0.93, l * 0.6), Vector2(r * 0.6, l * 0.69), Vector2(r * 0.6, l * 0.78)], 10, 0.0002)
	b.black(0.6)
	b.lathe(p + dir * 0.0006, -dir, [Vector2(r * 0.48, 0), Vector2(0, 0)], 10, 0.0)
	b.mat(Color(0.80, 0.62, 0.44), 0.26, 0.95, 0.0, 0.0)
	b.lathe(p + dir * 0.0006, -dir, [Vector2(r * 0.40, 0), Vector2(r * 0.38, 0.0005), Vector2(0, 0.0004)], 10, 0.0)
	if bullet:
		b.copper()
		b.lathe(p, dir, [Vector2(r * 0.57, l * 0.77), Vector2(r * 0.55, l * 0.85), Vector2(r * 0.33, l * 0.96), Vector2(0, l)], 10, 0.0)


## Barrel with a bore you can look into. rings: [f, radius] steps from back to front.
static func _barrel(b: VB, y: float, steps: Array, bore: float, segs := 20) -> void:
	var f0: float = steps[0][0]
	var f1: float = steps[steps.size() - 1][0]
	var prof := []
	for s: Array in steps:
		prof.append(Vector2(s[1], float(s[0]) - f0))
	var rr: float = steps[steps.size() - 1][1]
	prof.append(Vector2(bore + (rr - bore) * 0.25, f1 - f0))
	prof.append(Vector2(bore, f1 - f0 - 0.0015))
	b.lathe(at(0, y, f0), Vector3.FORWARD, prof, segs, 0.0007)
	var keep := [b.col, b.rough, b.metal, b.grain, b.wear]
	b.black()
	b.lathe(at(0, y, f1 - 0.03), Vector3.FORWARD, [Vector2(bore * 0.9, 0.0), Vector2(bore, 0.0286)], 14, 0.0)
	b.lathe(at(0, y, f1 - 0.03), Vector3.FORWARD, [Vector2(bore, 0.0), Vector2(0, 0.0005)], 14, 0.0)
	b.mat(keep[0], keep[1], keep[2], keep[3], keep[4])


## A curved box magazine hanging from (f, y); returns nothing. lean: how far the bottom swings forwards.
static func _magazine(b: VB, f: float, y: float, w: float, d: float, h: float, lean: float, rot := 0.0) -> void:
	var fr: Array[Transform3D] = []
	var outs := []
	var n := 10
	for i in n:
		var t := float(i) / (n - 1)
		var ang := rot + lean * t
		var p := at(0, y - h * t, f + h * (sin(rot) * t + lean * t * t * 0.5))
		var down := Vector3(0, -cos(ang), -sin(ang))
		var fw := Vector3(0, sin(ang), -cos(ang))
		fr.append(Transform3D(Basis(fw.cross(down), fw, down), p))
		outs.append(O.rect(w, d, 0.0032, 2))
	b.loft(outs, fr, 0.0012, 0.001)
	# ribs pressed into the sides
	for s: float in [-1.0, 1.0]:
		for q in 3:
			var path := PackedVector3Array()
			for i in range(2, n - 1):
				path.append(fr[i] * Vector3(s * w * 0.5, (q - 1) * d * 0.27, 0))
			b.sweep(path, O.rect(0.0022, 0.0026, 0.0009), Vector3(s, 0, 0), 0.0008)
	# floor plate
	var last := fr[n - 1]
	b.loft([O.rect(w + 0.005, d + 0.006, 0.003, 2)], [last, last * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0095))], 0.0015, 0.0022)


## The hood of a sight: four walls with rounded corners round a window, open at both ends. c: the middle of the window.
static func _hood(b: VB, c: Vector3, w: float, h: float, len_: float, wall: float, r := 0.006) -> void:
	var outer := O.rect(w + wall * 2.0, h + wall * 2.0, r, 4)
	var inner := O.rect(w, h, maxf(r - 0.0018, 0.001), 4)
	var z0 := c.z + len_ * 0.5
	var z1 := c.z - len_ * 0.5
	var a0 := Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, z0))
	var a1 := Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, z1))
	b.loft([outer], [a0, a1], 0.0008, 0.0008, false, false)
	var m := outer.p.size()
	for j in m:
		var i := (j + 1) % m
		for e in 2:
			var tr := a0 if e == 0 else a1
			var nz := Vector3.BACK if e == 0 else Vector3.FORWARD
			var bv := 0.0008
			var o0 := tr * Vector3(outer.p[j].x, outer.p[j].y, -bv if e == 0 else bv)
			var o1 := tr * Vector3(outer.p[i].x, outer.p[i].y, -bv if e == 0 else bv)
			var q0 := outer.p[j] - outer.n[j] * bv
			var q1 := outer.p[i] - outer.n[i] * bv
			var m0 := tr * Vector3(q0.x, q0.y, 0)
			var m1 := tr * Vector3(q1.x, q1.y, 0)
			var i0 := tr * Vector3(inner.p[j].x, inner.p[j].y, 0)
			var i1 := tr * Vector3(inner.p[i].x, inner.p[i].y, 0)
			b.quad(o0, o1, m1, m0, Vector3(outer.n[j].x, outer.n[j].y, 0), Vector3(outer.n[i].x, outer.n[i].y, 0), nz, nz, 1.0)
			b.flat(m0, m1, i1, i0, nz, 0.25)
		# inside, matt black
		var keep := b.shade
		b.shade = 0.55
		b.quad(a0 * Vector3(inner.p[j].x, inner.p[j].y, 0), a0 * Vector3(inner.p[i].x, inner.p[i].y, 0), a1 * Vector3(inner.p[i].x, inner.p[i].y, 0), a1 * Vector3(inner.p[j].x, inner.p[j].y, 0),
			-Vector3(inner.n[j].x, inner.n[j].y, 0), -Vector3(inner.n[i].x, inner.n[i].y, 0), -Vector3(inner.n[i].x, inner.n[i].y, 0), -Vector3(inner.n[j].x, inner.n[j].y, 0))
		b.shade = keep


## A reflex sight on a rail: a hood round a pane of glass. c: middle of the glass. Returns the pane's entry.
static func _reflex(b: VB, c: Vector3, w: float, h: float, len_: float, rail_y: float, style: int, wall := 0.0026, glow := Color(1.0, 0.12, 0.05)) -> Array:
	b.alloy(0.85)
	b.wear = 0.45                       # (its corners are wide: worn all over they'd look painted)
	_hood(b, c, w, h, len_, wall)
	# foot, clamp and its screw
	var foot := c.y - h * 0.5 - wall
	b.box(Vector3(c.x, (foot + rail_y) * 0.5, c.z), Vector3(w * 0.62, foot - rail_y + 0.004, len_ * 1.05), 0.0015)
	b.steel()
	b.box(Vector3(c.x, rail_y - 0.0022, c.z), Vector3(0.0262, 0.0062, len_ * 0.9), 0.0014)
	b.lathe(Vector3(c.x + 0.0125, rail_y - 0.002, c.z), Vector3.RIGHT, [Vector2(0.0052, 0), Vector2(0.0052, 0.006), Vector2(0.004, 0.0072), Vector2(0, 0.0072)], 16, 0.0006)
	b.black()
	b.box(Vector3(c.x + 0.0197, rail_y - 0.002, c.z), Vector3(0.0004, 0.0012, 0.0074), 0.0)
	if len_ > 0.03:
		_sight_details(b, c, w, h, len_, rail_y, wall)
	return [Vector3(c.x, c.y, c.z - len_ * 0.18), w, h, style, glow, false]


## What you look at while you aim: the back of the sight's foot with its screws, buttons on its side, the lamp inside.
static func _sight_details(b: VB, c: Vector3, w: float, h: float, len_: float, rail_y: float, wall: float) -> void:
	var foot := c.y - h * 0.5 - wall
	var back := c.z + len_ * 0.525
	var my := (foot + rail_y) * 0.5
	b.steel(1.35)
	for s: float in [-1.0, 1.0]:
		b.screw(Vector3(c.x + s * w * 0.21, my + 0.0022, back), Vector3.BACK, 0.0024, 0.0009)
		for q: float in [-1.0, 1.0]:
			b.screw(Vector3(c.x + s * (w * 0.5 + wall), c.y + q * h * 0.36, c.z + len_ * 0.36), Vector3(s, 0, 0), 0.0015, 0.0005)
	b.alloy(0.85)
	b.groove([Vector3(c.x - w * 0.29, my - 0.0036, back), Vector3(c.x + w * 0.29, my - 0.0036, back)], Vector3.BACK, 0.0009)
	_etch(b, "2071", Vector3(c.x, my + 0.0022, back), Vector3.BACK, Vector3.RIGHT, 0.0024)
	var side := c.x - w * 0.5 - wall
	b.groove([Vector3(side, c.y - h * 0.30, c.z - len_ * 0.44), Vector3(side, c.y - h * 0.30, c.z + len_ * 0.44)], Vector3.LEFT, 0.0008)
	b.rubber(1.4)
	for q: float in [-1.0, 1.0]:
		b.lathe(Vector3(side + 0.0004, c.y + 0.0015, c.z + q * 0.0070), Vector3.LEFT, [Vector2(0.0046, 0), Vector2(0.0044, 0.0014), Vector2(0.0030, 0.0021), Vector2(0, 0.0022)], 14, 0.0003)
	b.mat(Color(0.62, 0.61, 0.58), 0.6, 0.0, 0.0, 0.0)
	for q: float in [-1.0, 1.0]:
		var at_ := Vector3(side - 0.0020, c.y + 0.0015, c.z + q * 0.0070)
		b.box(at_, Vector3(0.0003, 0.0006, 0.0030), 0.0)
		if q < 0.0:
			b.box(at_, Vector3(0.0003, 0.0030, 0.0006), 0.0)
	# the lamp that throws the dot on the glass
	b.alloy(0.6)
	b.box(Vector3(c.x, c.y - h * 0.5 + 0.0011, c.z + len_ * 0.34), Vector3(0.0085, 0.0022, 0.0100), 0.0006)


## A slim collapsing butt on a tube whose middle is at height y; top: the cheek line.
static func _stock(b: VB, f0: float, f1: float, top: float, y: float, tan_ := false) -> void:
	if tan_:
		b.tan_poly()
	else:
		b.poly()
	b.side([v2(f0, top - 0.003), v2(f0 - 0.012, top + 0.002), v2(f1 + 0.02, top + 0.003), v2(f1, top), v2(f1, y - 0.082), v2(f1 + 0.018, y - 0.084), v2(f1 + 0.036, y - 0.058), v2(f0 - 0.030, y - 0.020), v2(f0, y - 0.017)], 0.0290, 0.0045, 0.005, 2)
	for s: float in [-1.0, 1.0]:
		b.slot(at(s * 0.0145, y - 0.030, f1 + 0.040), Vector3(s, 0, 0), Vector3(0, 0.45, -1), 0.040, 0.011, 0.002)
		b.slot(at(s * 0.0145, y + 0.004, (f0 + f1) * 0.5), Vector3(s, 0, 0), Vector3.FORWARD, 0.070, 0.0035, 0.001)
	b.rubber()
	b.side([v2(f1 + 0.001, top + 0.001), v2(f1 - 0.013, top - 0.002), v2(f1 - 0.013, y - 0.080), v2(f1 + 0.001, y - 0.083)], 0.0310, 0.004, 0.004, 2)


## The left hand hooked over a charging handle at p.
static func _hook(p: Vector3) -> Transform3D:
	return hold(p, Vector3(0.62, 0.10, -0.78), Vector3(-0.62, 0.78, 0.05), true, Vector3(-0.016, -0.030, -0.112))


# ================================================================= the assault rifle
static func _rifle(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.060
	# lower receiver, with the magazine well
	b.alloy()
	b.side([v2(-0.016, 0.004), v2(-0.022, 0.030), v2(-0.022, 0.041), v2(0.184, 0.041), v2(0.184, 0.016), v2(0.178, 0.004), v2(0.050, 0.000), v2(0.012, 0.000)], 0.0325, 0.0016, 0.004)
	b.side([v2(0.106, 0.030), v2(0.184, 0.030), v2(0.181, -0.024), v2(0.176, -0.030), v2(0.112, -0.034), v2(0.107, -0.029)], 0.0375, 0.0022, 0.004, 2)
	b.side([v2(0.1095, -0.020), v2(0.1805, -0.016), v2(0.180, -0.0245), v2(0.176, -0.0310), v2(0.112, -0.0355), v2(0.1075, -0.029)], 0.0410, 0.0022, 0.003)
	# upper receiver
	b.along(O.make([v2(-0.0185, 0.040), v2(0.0185, 0.040), v2(0.0195, 0.047), v2(0.0195, 0.070), v2(0.0125, 0.083), v2(-0.0125, 0.083), v2(-0.0195, 0.070), v2(-0.0195, 0.047)], 0.003, 2), -0.030, 0.196, 0.0022, 0.001)
	b.rail(-0.024, 0.432, 0.0915, 0.0212, 0.0088)
	# pins, selector, magazine catch, bolt catch
	b.steel(1.15)
	for s: float in [-1.0, 1.0]:
		b.screw(at(s * 0.0163, 0.014, 0.060), Vector3(s, 0, 0), 0.0036, 0.0011, false)
		b.screw(at(s * 0.0163, 0.026, 0.086), Vector3(s, 0, 0), 0.0030, 0.0011)
		b.screw(at(s * 0.0163, 0.030, -0.010), Vector3(s, 0, 0), 0.0036, 0.0011, false)
		b.screw(at(s * 0.0188, 0.020, 0.176), Vector3(s, 0, 0), 0.0040, 0.0011, false)
	b.lathe(at(-0.0160, 0.022, 0.030), Vector3.LEFT, [Vector2(0.0066, 0), Vector2(0.0066, 0.0024), Vector2(0, 0.0024)], 16, 0.0006)
	b.at(at(-0.0192, 0.022, 0.030), Basis(Vector3.RIGHT, 0.0))
	b.box(Vector3(-0.0008, 0.0015, 0.0105), Vector3(0.0036, 0.0056, 0.0240), 0.0014)
	b.pop()
	b.mat(Color(0.75, 0.73, 0.68), 0.6, 0.0, 0.0, 0.0)
	b.box(at(-0.0164, 0.0325, 0.030), Vector3(0.0004, 0.0024, 0.0012), 0.0)
	b.mat(Color(0.7, 0.10, 0.06), 0.6, 0.0, 0.0, 0.0)
	b.box(at(-0.0164, 0.022, 0.0415), Vector3(0.0004, 0.0016, 0.0024), 0.0)
	b.steel(1.1)
	b.box(at(-0.0178, 0.020, 0.098), Vector3(0.0036, 0.0210, 0.0100), 0.0014)
	b.lathe(at(0.0160, 0.014, 0.099), Vector3.RIGHT, [Vector2(0.0056, 0), Vector2(0.0056, 0.0034), Vector2(0.0046, 0.0042), Vector2(0, 0.0036)], 14, 0.0005)
	# trigger guard and grip
	b.alloy(0.95)
	_guard(b, [v2(0.040, 0.001), v2(0.043, -0.012), v2(0.049, -0.0215), v2(0.060, -0.0245), v2(0.088, -0.0255), v2(0.100, -0.0240), v2(0.107, -0.0190), v2(0.110, -0.010)])
	b.poly()
	_grip(b, v2(0.020, 0.004), v2(-0.012, -0.096), 0.0300, 0.0440)
	b.rubber()
	b.along(O.oval(0.029, 0.010, 12, 2.6, 0, -0.0005), 0.0, 0.001, 0.0, 0.0)
	# ejection port on the right, with its brass deflector; the bolt shows inside
	b.alloy()
	b.port(at(0.0196, 0.0590, 0.112), Vector3.RIGHT, Vector3.FORWARD, 0.066, 0.0200, 0.0014)
	b.side([v2(0.060, 0.052), v2(0.074, 0.050), v2(0.076, 0.068), v2(0.070, 0.070)], 0.0070, 0.0022, 0.002, 1, 0.0215)
	var bolt := k.part("Bolt", at(0.0, 0.059, 0.112))
	bolt.bare(0.85)
	bolt.cyl(at(0.0095, 0.0590, 0.082), at(0.0095, 0.0590, 0.144), 0.0112, 14, 0.0008)
	bolt.steel(0.7)
	bolt.box(at(0.0195, 0.0590, 0.125), Vector3(0.0022, 0.0050, 0.0120), 0.0007)
	bolt.box(at(0.0195, 0.0615, 0.098), Vector3(0.0016, 0.0022, 0.0200), 0.0004)
	# handguard: eight-sided, with cooling slots
	b.alloy(1.02)
	var hg := O.make([v2(-0.0110, 0.0310), v2(0.0110, 0.0310), v2(0.0220, 0.0430), v2(0.0220, 0.0690), v2(0.0130, 0.0830), v2(-0.0130, 0.0830), v2(-0.0220, 0.0690), v2(-0.0220, 0.0430)], 0.0025, 2)
	b.along(hg, 0.192, 0.440, 0.0016, 0.0022)
	for i in 6:
		var f := 0.225 + i * 0.0365
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0220, 0.0560, f), Vector3(s, 0, 0), Vector3.FORWARD, 0.028, 0.0082, 0.0018)
			b.slot(at(s * 0.0165, 0.0370, f), Vector3(s * 0.737, -0.676, 0), Vector3.FORWARD, 0.028, 0.0066, 0.0016)
			b.slot(at(s * 0.0175, 0.0760, f), Vector3(s * 0.841, 0.541, 0), Vector3.FORWARD, 0.028, 0.0060, 0.0014)
	b.steel(1.2)
	for s: float in [-1.0, 1.0]:
		for f: float in [0.2005, 0.2075]:
			b.screw(at(s * 0.0220, 0.0560, f), Vector3(s, 0, 0), 0.0026, 0.0010)
	# barrel, gas block, muzzle brake
	b.steel(0.85)
	_barrel(b, BORE, [[0.436, 0.0085], [0.452, 0.0085], [0.4521, 0.0115], [0.470, 0.0115], [0.4701, 0.0080], [0.508, 0.0080]] + ([[0.5081, 0.0112], [0.566, 0.0112]] if k.on("muzzle") == "" else []), 0.0036)
	b.box(at(0, 0.0735, 0.461), Vector3(0.012, 0.016, 0.017), 0.002)
	for i in 3 if k.on("muzzle") == "" else 0:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0112, BORE, 0.522 + i * 0.0145), Vector3(s, 0, 0), Vector3.UP, 0.0120, 0.0052, 0.0009)
		b.slot(at(0, BORE + 0.0112, 0.522 + i * 0.0145), Vector3.UP, Vector3.RIGHT, 0.0120, 0.0052, 0.0009)
	# stock: a buffer tube and a skeleton butt
	b.steel(0.9)
	b.cyl(at(0, 0.058, -0.028), at(0, 0.058, -0.052), 0.0165, 18, 0.001)
	b.cyl(at(0, 0.058, -0.050), at(0, 0.058, -0.150), 0.0140, 18, 0.001)
	_stock(b, -0.072, -0.222, 0.0700, 0.058)
	# charging handle on the left, in its slot
	b.alloy()
	b.slot(at(-0.0196, 0.0660, 0.142), Vector3.LEFT, Vector3.FORWARD, 0.092, 0.0068, 0.0012)
	var h := k.part("Handle", at(-0.020, 0.066, 0.178))
	h.steel(1.25)
	h.box(at(-0.0215, 0.0660, 0.178), Vector3(0.0060, 0.0062, 0.0130), 0.0012)
	h.lathe(at(-0.0235, 0.0660, 0.178), Vector3(-1, 0.12, 0.25), [Vector2(0.0036, 0), Vector2(0.0036, 0.006), Vector2(0.0056, 0.0085), Vector2(0.0060, 0.0170), Vector2(0.0046, 0.0190), Vector2(0, 0.0190)], 14, 0.0008)
	_trigger(k, 0.0705, 0.001, -0.0185)
	# magazine: dark, with the rounds showing on top when it's out
	var m := k.part("Mag", at(0, -0.020, 0.144))
	m.tan_poly(0.62)
	var long := k.on("mag") != ""
	_magazine(m, 0.144, 0.004, 0.0235, 0.0600, 0.168 * (1.32 if long else 1.0), 0.40 * (1.32 if long else 1.0), 0.09)
	_round(m, at(0.0035, 0.0085, 0.118), 0.0048, 0.055)
	_round(m, at(-0.0040, 0.0025, 0.118), 0.0048, 0.055)
	# sight
	var glass := []
	if k.on("optic") == "":
		glass.append(_reflex(b, at(0, 0.1265, 0.086), 0.0310, 0.0265, 0.046, 0.0915, 0))
		b.steel(1.1)
		b.lathe(at(0.0180, 0.1300, 0.086), Vector3.RIGHT, [Vector2(0.0062, 0), Vector2(0.0062, 0.0050), Vector2(0.0052, 0.0060), Vector2(0, 0.0060)], 18, 0.0006)
		b.lathe(at(0, 0.1423, 0.086), Vector3.UP, [Vector2(0.0062, 0), Vector2(0.0062, 0.0046), Vector2(0.0052, 0.0056), Vector2(0, 0.0056)], 18, 0.0006)
	# folded iron sight in front, sling loop
	b.steel()
	b.box(at(0, 0.0945, 0.420), Vector3(0.018, 0.006, 0.026), 0.0015)
	b.box(at(0, 0.0985, 0.413), Vector3(0.010, 0.004, 0.020), 0.0012)
	# the story on its surface: numbers, lines cut by the mill, rubbed places, scratches from a thousand magazines
	const L := Vector3(-1, 0, 0)
	var dice := _dice(11)
	b.alloy()
	_etch(b, "407 1638", at(-0.01875, 0.0160, 0.146), L, Vector3.BACK, 0.0046)
	b.groove([at(-0.01625, 0.0362, 0.010), at(-0.01625, 0.0362, 0.098)], L)
	b.groove([at(-0.0195, 0.0505, -0.022), at(-0.0195, 0.0505, 0.186)], L)
	b.groove([at(0.0195, 0.0480, -0.022), at(0.0195, 0.0480, 0.070)], Vector3.RIGHT)
	b.groove([at(-0.0195, 0.0505, 0.0700), at(-0.0195, 0.0560, 0.0760), at(-0.0195, 0.0690, 0.0760)], L)
	b.rub(at(-0.0205, -0.0255, 0.146), L, Vector3.BACK, 0.060, 0.012, 0.95)
	b.rub(at(-0.01875, 0.0020, 0.124), L, Vector3.UP, 0.040, 0.020, 0.72)
	b.rub(at(-0.01625, 0.0200, 0.018), L, Vector3.BACK, 0.030, 0.024, 0.70)
	b.rub(at(-0.0195, 0.0580, 0.150), L, Vector3.BACK, 0.070, 0.010, 0.80)
	b.rub(at(0.0195, 0.0500, 0.066), Vector3.RIGHT, Vector3.BACK, 0.040, 0.012, 0.80)
	b.scuffs(at(-0.01875, -0.006, 0.148), L, Vector3(0, 1, 0.5), 0.034, 0.050, 9, dice)
	b.scuffs(at(-0.0205, -0.0255, 0.146), L, Vector3(0, 0.3, 1), 0.050, 0.008, 6, dice)
	b.scuffs(at(-0.01625, 0.0180, 0.040), L, Vector3(0, 0.4, 1), 0.026, 0.020, 5, dice, 0.0004)
	b.scuffs(at(0.01875, -0.004, 0.146), Vector3.RIGHT, Vector3(0, 1, -0.5), 0.034, 0.050, 8, dice)
	b.scuffs(at(-0.0195, 0.0600, 0.030), L, Vector3(0, 0.2, 1), 0.060, 0.012, 5, dice, 0.0004)
	# a ring worn by the selector's lever
	for i in 7:
		var a0 := -0.9 + i * 0.26
		b.scratch(at(-0.01625, 0.022 + sin(a0) * 0.0165, 0.030 + cos(a0) * 0.0165), at(-0.01625, 0.022 + sin(a0 + 0.36) * 0.0165, 0.030 + cos(a0 + 0.36) * 0.0165), L, 0.0006, 0.8)
	b.steel(1.3)
	b.slotted(at(-0.0188, 0.0205, 0.176), L, 0.0040, 0.0011, 0.5)
	if k.on("optic") == "":
		b.slotted(at(0.0197, 0.0895, 0.086), Vector3.RIGHT, 0.0036, 0.0056, 1.1)
	# the sling: a loop on the receiver's end plate and its strap along the butt
	b.steel(1.25)
	b.along(O.make([v2(-0.0200, 0.0400), v2(0.0170, 0.0400), v2(0.0170, 0.0760), v2(-0.0140, 0.0760), v2(-0.0200, 0.0700)], 0.004, 2), -0.0345, -0.0300, 0.0006, 0.0)
	b.loop(at(-0.0195, 0.0540, -0.0325), L, Vector3.UP, 0.021, 0.0095)
	_strap(b, [at(-0.0275, 0.0540, -0.0300), at(-0.0290, 0.0535, -0.0420), at(-0.0245, 0.0520, -0.0620), at(-0.0185, 0.0480, -0.0880), at(-0.0172, 0.0390, -0.1300), at(-0.0170, 0.0240, -0.2050)], Vector3(-1, 0.0, 0.0))
	b.mat(Color(0.07, 0.07, 0.07), 0.55, 0.0, 0.6, 0.6)
	b.box(at(-0.0205, 0.0475, -0.0960), Vector3(0.0052, 0.0260, 0.0085), 0.0012)
	# the butt: grip ribs, a socket, its latch
	b.poly(1.1)
	b.ribs(at(-0.0145, 0.0150, -0.1960), L, Vector3.UP, 0.040, 0.030, 9)
	b.ribs(at(0.0145, 0.0150, -0.1960), Vector3.RIGHT, Vector3.UP, 0.040, 0.030, 9)
	b.groove([at(-0.0145, 0.0625, -0.0800), at(-0.0145, 0.0625, -0.2150)], L)
	b.steel(1.1)
	for s: float in [-1.0, 1.0]:
		b.lathe(at(s * 0.0144, 0.0440, -0.0800), Vector3(s, 0, 0), [Vector2(0.0064, 0), Vector2(0.0064, 0.0010), Vector2(0.0046, 0.0010), Vector2(0.0040, 0.0002)], 16, 0.0003)
	# hand-guard: marks from resting on walls
	b.alloy(1.02)
	b.rub(at(-0.0170, 0.0365, 0.400), Vector3(-0.737, -0.676, 0), Vector3.BACK, 0.050, 0.012, 0.9)
	b.rub(at(-0.0175, 0.0760, 0.330), Vector3(-0.841, 0.541, 0), Vector3.BACK, 0.090, 0.011, 0.72)
	b.scuffs(at(-0.0220, 0.0650, 0.330), L, Vector3(0, 0.12, 1), 0.110, 0.005, 6, dice)
	b.scuffs(at(-0.0175, 0.0760, 0.330), Vector3(-0.841, 0.541, 0), Vector3(0, 0.05, 1), 0.120, 0.007, 7, dice)
	# rounds show through holes in the magazine
	for q in 3:
		for s: float in [-1.0, 1.0]:
			var hp := at(s * 0.01178, -0.060 - q * 0.030, 0.1495 + q * 0.0105)
			m.slot(hp, Vector3(s, 0, 0), Vector3(0, 0.3, -1), 0.0100, 0.0044, 0.0007)
			m.brass()
			m.box(hp + Vector3(s * 0.0002, 0, 0), Vector3(0.0004, 0.0024, 0.0066), 0.0001)
			m.tan_poly(0.62)
	_etch(m, "40" if long else "30", at(-0.01178, -0.140, 0.180), L, Vector3(0, 0.33, 0.94), 0.0060, Color(0.20, 0.16, 0.11))
	return {
		"glass": glass, "muzzle": at(0, BORE, 0.567), "sight": at(0, 0.1265, 0.063), "front": at(0, 0.1265, 0.109), "eye": 0.175,
		"eject": at(0.024, 0.060, 0.108), "bolt_travel": 0.056, "handle_travel": 0.070,
		"hand_r": _on_grip(0.006),
		"shape_r": [Hand.shape(at(0, -0.046, 0.006), Vector3(0.0155, 0.060, 0.0225), 0.012, Basis(Vector3.RIGHT, -0.31))],
		"trigger": at(0.001, -0.0095, 0.071), "beside": at(0.0185, 0.004, 0.092), "guard": [Hand.shape(at(0, 0.02, 0.07), Vector3(0.0163, 0.021, 0.12), 0.002)],
		"thumb_r": _wrap(0.0145, -0.0135),
		"hand_l": hold(at(-0.010, 0.0275, 0.300), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true),
		"shape_l": [Hand.shape(at(0, 0.057, 0.32), Vector3(0.0225, 0.0265, 0.125), 0.008)],
		"lie": [0.0220, 1.0],
		"handle_hand": _hook(at(-0.034, 0.066, 0.180)),
		"mag_hand": hold(at(-0.004, -0.120, 0.150), Vector3(0.62, 0.0, -0.78), Vector3(-0.8, -0.25, -0.55), true),
		"mag_shape": [Hand.shape(at(0, -0.095, 0.160), Vector3(0.0125, 0.085, 0.031), 0.004, Basis(Vector3.RIGHT, 0.28))],
	}


# ================================================================= the submachine gun
static func _smg(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.055
	# receiver: a pressed-steel tube on a polymer frame
	b.alloy()
	b.along(O.make([v2(-0.0160, 0.032), v2(0.0160, 0.032), v2(0.0185, 0.040), v2(0.0185, 0.062), v2(0.0110, 0.076), v2(-0.0110, 0.076), v2(-0.0185, 0.062), v2(-0.0185, 0.040)], 0.005, 3), -0.034, 0.262, 0.0022, 0.002)
	b.rail(-0.028, 0.142, 0.0830, 0.0212, 0.0078)
	b.poly()
	b.side([v2(-0.030, 0.012), v2(-0.034, 0.034), v2(0.158, 0.034), v2(0.158, 0.012), v2(0.150, 0.002), v2(0.050, -0.001), v2(0.010, 0.000), v2(-0.020, 0.004)], 0.0335, 0.0022, 0.004, 2)
	b.side([v2(0.108, 0.020), v2(0.156, 0.020), v2(0.153, -0.034), v2(0.149, -0.039), v2(0.116, -0.041), v2(0.111, -0.036)], 0.0310, 0.0026, 0.004, 2)
	_guard(b, [v2(0.038, 0.001), v2(0.042, -0.012), v2(0.048, -0.0215), v2(0.058, -0.0245), v2(0.086, -0.0255), v2(0.099, -0.0240), v2(0.107, -0.0190), v2(0.112, -0.010)])
	_grip(b, v2(0.018, 0.004), v2(-0.014, -0.092), 0.0295, 0.0430)
	# pins, selector, magazine catch
	b.steel(1.2)
	for s: float in [-1.0, 1.0]:
		b.screw(at(s * 0.0168, 0.022, 0.070), Vector3(s, 0, 0), 0.0034, 0.0011)
		b.screw(at(s * 0.0168, 0.022, 0.146), Vector3(s, 0, 0), 0.0038, 0.0011, false)
		b.screw(at(s * 0.0168, 0.024, -0.018), Vector3(s, 0, 0), 0.0038, 0.0011, false)
	b.lathe(at(-0.0166, 0.016, 0.026), Vector3.LEFT, [Vector2(0.0068, 0), Vector2(0.0068, 0.0024), Vector2(0, 0.0024)], 16, 0.0006)
	b.box(at(-0.0200, 0.0135, 0.034), Vector3(0.0034, 0.0052, 0.0200), 0.0014)
	b.mat(Color(0.7, 0.10, 0.06), 0.6, 0.0, 0.0, 0.0)
	b.box(at(-0.0171, 0.0085, 0.042), Vector3(0.0004, 0.0020, 0.0022), 0.0)
	b.mat(Color(0.75, 0.73, 0.68), 0.6, 0.0, 0.0, 0.0)
	b.box(at(-0.0171, 0.0265, 0.028), Vector3(0.0004, 0.0024, 0.0012), 0.0)
	b.steel()
	b.side([v2(0.100, -0.012), v2(0.108, -0.014), v2(0.107, -0.034), v2(0.099, -0.036)], 0.010, 0.001, 0.002)
	# ejection port and bolt
	b.alloy()
	b.port(at(0.0186, 0.0530, 0.098), Vector3.RIGHT, Vector3.FORWARD, 0.048, 0.0180, 0.0014)
	var bolt := k.part("Bolt", at(0, 0.053, 0.098))
	bolt.bare(0.9)
	bolt.cyl(at(0.0088, 0.0530, 0.076), at(0.0088, 0.0530, 0.120), 0.0110, 14, 0.0008)
	bolt.steel(0.7)
	bolt.box(at(0.0188, 0.0535, 0.108), Vector3(0.0018, 0.0046, 0.0120), 0.0006)
	# ribbed handguard
	b.tan_poly(0.82)
	b.along(O.make([v2(-0.0130, 0.0135), v2(0.0130, 0.0135), v2(0.0225, 0.0240), v2(0.0225, 0.0500), v2(0.0200, 0.0560), v2(-0.0200, 0.0560), v2(-0.0225, 0.0500), v2(-0.0225, 0.0240)], 0.004, 3), 0.160, 0.268, 0.003, 0.004)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0225, 0.0370, 0.180 + i * 0.0175), Vector3(s, 0, 0), Vector3.UP, 0.0200, 0.0050, 0.0014, 0.05)
	if k.on("under") == "":
		b.side([v2(0.262, 0.018), v2(0.276, 0.020), v2(0.278, -0.004), v2(0.270, -0.010), v2(0.262, 0.002)], 0.020, 0.003, 0.003, 2)
	# barrel in a drilled jacket
	b.steel(0.95)
	_barrel(b, BORE, [[0.258, 0.0165], [0.330, 0.0165], [0.3301, 0.0145]], 0.0098)
	for i in 3:
		for q in 6:
			var a := TAU * q / 6.0 + 0.52 * (i % 2)
			var nr := Vector3(cos(a), sin(a), 0)
			b.slot(at(0, BORE, 0.277 + i * 0.0185) + nr * 0.0165, nr, Vector3.FORWARD, 0.0118, 0.0088, 0.0010)
	b.steel(0.8)
	_barrel(b, BORE, [[0.300, 0.0078], [0.342, 0.0078]] + ([[0.3421, 0.0098], [0.366, 0.0098]] if k.on("muzzle") == "" else []), 0.0046)
	# retracting stock: two rods and a butt plate
	b.steel(1.1)
	for s: float in [-1.0, 1.0]:
		b.cyl(at(s * 0.0150, 0.0480, 0.010), at(s * 0.0150, 0.0480, -0.190), 0.0036, 10, 0.0005)
	b.alloy(0.9)
	b.box(at(0, 0.0480, -0.040), Vector3(0.0390, 0.0190, 0.0140), 0.0022, 2)
	b.poly()
	b.side([v2(-0.182, 0.060), v2(-0.196, 0.062), v2(-0.200, -0.030), v2(-0.188, -0.032), v2(-0.184, 0.020)], 0.036, 0.004, 0.004, 2)
	# charging handle on the left of the tube
	b.alloy()
	b.slot(at(-0.0186, 0.0560, 0.208), Vector3.LEFT, Vector3.FORWARD, 0.084, 0.0062, 0.0012)
	var h := k.part("Handle", at(-0.020, 0.056, 0.238))
	h.steel(1.3)
	h.box(at(-0.0200, 0.0560, 0.238), Vector3(0.0050, 0.0056, 0.0110), 0.0010)
	h.lathe(at(-0.0215, 0.0560, 0.238), Vector3(-1, 0.25, 0.1), [Vector2(0.0034, 0), Vector2(0.0034, 0.004), Vector2(0.0054, 0.006), Vector2(0.0054, 0.0150), Vector2(0.0042, 0.0170), Vector2(0, 0.0170)], 14, 0.0008)
	_trigger(k, 0.0690, 0.001, -0.0185)
	var m := k.part("Mag", at(0, -0.020, 0.132))
	m.steel(0.95)
	var long := k.on("mag") != ""
	_magazine(m, 0.132, 0.004, 0.0215, 0.0350, 0.178 * (1.32 if long else 1.0), 0.16 * (1.32 if long else 1.0), 0.05)
	_round(m, at(0.0030, 0.0080, 0.118), 0.0050, 0.030)
	_round(m, at(-0.0036, 0.0015, 0.118), 0.0050, 0.030)
	# small open sight
	var glass := []
	if k.on("optic") == "":
		glass.append(_reflex(b, at(0, 0.1085, 0.066), 0.0250, 0.0205, 0.013, 0.0830, 1, 0.0019))
		b.alloy(0.85)
		b.box(at(0, 0.0905, 0.056), Vector3(0.0250, 0.0090, 0.0420), 0.0018)
	const L := Vector3(-1, 0, 0)
	var dice := _dice(12)
	b.alloy()
	b.groove([at(-0.0185, 0.0450, -0.026), at(-0.0185, 0.0450, 0.160)], L)
	b.groove([at(-0.0185, 0.0420, 0.1640), at(-0.0185, 0.0610, 0.1640)], L)
	b.groove([at(0.0185, 0.0420, 0.0600), at(0.0185, 0.0610, 0.0600)], Vector3.RIGHT)
	_etch(b, "2280 419", at(-0.0185, 0.0525, 0.055), L, Vector3.BACK, 0.0048)
	b.rub(at(-0.0185, 0.0510, 0.205), L, Vector3.BACK, 0.090, 0.012, 0.85)
	b.rub(at(-0.0185, 0.0550, -0.010), L, Vector3.BACK, 0.040, 0.020, 0.75)
	b.rub(at(-0.0148, 0.0690, 0.090), Vector3(-0.882, 0.471, 0), Vector3.BACK, 0.150, 0.012, 0.72)
	b.scuffs(at(-0.0185, 0.0530, 0.120), L, Vector3(0, 0.2, 1), 0.090, 0.014, 9, dice)
	b.scuffs(at(-0.0148, 0.0690, 0.060), Vector3(-0.882, 0.471, 0), Vector3(0, 0.1, 1), 0.120, 0.009, 7, dice)
	# the end cap: what you see when you aim
	b.steel(1.25)
	b.slotted(at(0, 0.0640, -0.0340), Vector3.BACK, 0.0040, 0.0012, 0.9)
	b.alloy(0.95)
	b.groove([at(-0.0140, 0.0560, -0.0340), at(0.0140, 0.0560, -0.0340)], Vector3.BACK, 0.0010)
	b.ribs(at(0, 0.0430, -0.0340), Vector3.BACK, Vector3.UP, 0.016, 0.022, 5)
	b.rub(at(0, 0.0500, -0.0470), Vector3.BACK, Vector3.RIGHT, 0.034, 0.016, 0.7)
	b.steel(1.3)
	for s: float in [-1.0, 1.0]:
		b.screw(at(s * 0.0150, 0.0575, -0.0400), Vector3.UP, 0.0028, 0.0010)
		for i in 3:
			b.box(at(s * 0.0150, 0.0514, -0.080 - i * 0.030), Vector3(0.0040, 0.0008, 0.0060), 0.0003)
	b.loop(at(-0.0195, 0.0480, -0.0400), L, Vector3.UP, 0.018, 0.0090)
	# frame: a moulded panel, marks round the magazine well
	b.poly()
	b.groove([at(-0.01675, 0.0290, 0.150), at(-0.01675, 0.0290, -0.024)], L)
	b.ribs(at(-0.0155, -0.0150, 0.1330), L, Vector3.UP, 0.036, 0.030, 8)
	b.scuffs(at(-0.0156, -0.034, 0.133), L, Vector3(0, 0.3, 1), 0.030, 0.006, 5, dice, 0.0005)
	b.scuffs(at(-0.01675, 0.0180, 0.100), L, Vector3(0, 0.3, 1), 0.050, 0.014, 5, dice, 0.0004)
	for q in 4:
		for s: float in [-1.0, 1.0]:
			var hp := at(s * 0.01078, -0.070 - q * 0.024, 0.1370 + q * 0.0040)
			m.slot(hp, Vector3(s, 0, 0), Vector3(0, 0.1, -1), 0.0075, 0.0042, 0.0007)
			m.brass()
			m.box(hp + Vector3(s * 0.0002, 0, 0), Vector3(0.0004, 0.0022, 0.0046), 0.0001)
			m.steel(0.95)
	_etch(m, "43" if long else "32", at(-0.01078, -0.166, 0.152), L, Vector3(0, 0.12, 0.99), 0.0056)
	return {
		"glass": glass, "muzzle": at(0, BORE, 0.367), "sight": at(0, 0.1085, 0.0595), "front": at(0, 0.1085, 0.0725), "eye": 0.185,
		"eject": at(0.023, 0.054, 0.096), "bolt_travel": 0.044, "handle_travel": 0.058,
		"hand_r": _on_grip(0.004),
		"shape_r": [Hand.shape(at(0, -0.044, 0.004), Vector3(0.0152, 0.060, 0.0220), 0.012, Basis(Vector3.RIGHT, -0.31))],
		"trigger": at(0.001, -0.0095, 0.0695), "beside": at(0.0190, 0.004, 0.090), "guard": [Hand.shape(at(0, 0.02, 0.06), Vector3(0.0170, 0.021, 0.12), 0.002)],
		"thumb_r": _wrap(0.0125, -0.0135),
		"hand_l": hold(at(-0.010, 0.0110, 0.214), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true),
		"shape_l": [Hand.shape(at(0, 0.037, 0.215), Vector3(0.0230, 0.0240, 0.056), 0.008)],
		"lie": [0.0225, 0.95],
		"handle_hand": _hook(at(-0.031, 0.057, 0.240)),
		"mag_hand": hold(at(-0.004, -0.120, 0.140), Vector3(0.62, 0.0, -0.78), Vector3(-0.8, -0.25, -0.55), true),
		"mag_shape": [Hand.shape(at(0, -0.095, 0.142), Vector3(0.0112, 0.085, 0.0180), 0.004, Basis(Vector3.RIGHT, 0.13))],
	}


# ================================================================= the machine gun
static func _mg(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.066
	# a pressed-steel receiver, riveted
	b.steel(1.0)
	b.side([v2(-0.040, 0.012), v2(-0.046, 0.070), v2(-0.036, 0.080), v2(0.018, 0.080), v2(0.022, 0.074), v2(0.214, 0.074), v2(0.214, 0.018), v2(0.200, 0.006), v2(0.010, 0.000), v2(-0.030, 0.002)], 0.0460, 0.0026, 0.004, 2)
	for s: float in [-1.0, 1.0]:
		b.side([v2(-0.026, 0.046), v2(0.090, 0.046), v2(0.098, 0.052), v2(0.098, 0.062), v2(-0.026, 0.062)], 0.0030, 0.0010, 0.003, 1, s * 0.0236)
		for f: float in [-0.030, 0.006, 0.040, 0.074, 0.120, 0.160, 0.200]:
			b.screw(at(s * 0.0230, 0.0265, f), Vector3(s, 0, 0), 0.0028, 0.0012, false)
	b.bare(0.5)
	b.box(at(0, 0.0752, 0.118), Vector3(0.0400, 0.0030, 0.1600), 0.0006)
	b.alloy()
	b.port(at(0.0231, 0.0450, 0.150), Vector3.RIGHT, Vector3.FORWARD, 0.060, 0.0200, 0.0014)
	var bolt := k.part("Bolt", at(0, 0.045, 0.150))
	bolt.bare(0.75)
	bolt.box(at(0.0150, 0.0450, 0.150), Vector3(0.0140, 0.0150, 0.0480), 0.0012)
	b.poly()
	_guard(b, [v2(0.038, 0.001), v2(0.042, -0.012), v2(0.048, -0.0225), v2(0.058, -0.0255), v2(0.086, -0.0265), v2(0.099, -0.0250), v2(0.108, -0.0190), v2(0.112, 0.004)], 0.0125, 0.0036)
	_grip(b, v2(0.018, 0.004), v2(-0.014, -0.096), 0.0315, 0.0450)
	b.steel(1.2)
	b.lathe(at(-0.0230, 0.0130, 0.030), Vector3.LEFT, [Vector2(0.0062, 0), Vector2(0.0062, 0.0050), Vector2(0.0050, 0.0062), Vector2(0, 0.0062)], 16, 0.0006)
	# the top cover: opens on a hinge at the front
	var c := k.part("Cover", at(0, 0.081, 0.206))
	c.steel(1.05)
	c.along(O.make([v2(-0.0240, 0.0775), v2(0.0240, 0.0775), v2(0.0240, 0.0860), v2(0.0170, 0.0960), v2(-0.0170, 0.0960), v2(-0.0240, 0.0860)], 0.003, 2), 0.020, 0.212, 0.003, 0.003)
	for x: float in [-0.0100, 0.0, 0.0100]:
		c.along(O.make([v2(x - 0.0024, 0.0955), v2(x + 0.0024, 0.0955), v2(x + 0.0014, 0.0982), v2(x - 0.0014, 0.0982)], 0.0008), 0.040, 0.186, 0.001, 0.001)
	c.steel(1.3)
	c.cyl(at(-0.0250, 0.0815, 0.206), at(0.0250, 0.0815, 0.206), 0.0050, 12)
	c.box(at(0, 0.0860, 0.0185), Vector3(0.0220, 0.0100, 0.0060), 0.0014)
	c.bare(0.55)
	c.box(at(0, 0.0772, 0.115), Vector3(0.0200, 0.0024, 0.1200), 0.0008)
	# ammunition box under the gun, and the belt going up into the left side
	var m := k.part("Mag", at(0, 0.010, 0.150))
	m.olive()
	m.box(at(-0.0140, -0.0480, 0.150), Vector3(0.0860, 0.0900, 0.0860), 0.0060, 3)
	m.olive(0.9)
	m.box(at(-0.0140, -0.0050, 0.150), Vector3(0.0900, 0.0120, 0.0900), 0.0035, 2)
	for q in 3:
		m.box(at(-0.0575, -0.0560, 0.127 + q * 0.023), Vector3(0.0030, 0.0560, 0.0080), 0.0012)
	m.steel(1.2)
	m.box(at(-0.0585, -0.0120, 0.150), Vector3(0.0040, 0.0260, 0.0160), 0.0012)
	m.mat(Color(0.75, 0.66, 0.25), 0.7, 0.0, 0.2, 0.3)
	m.box(at(-0.0572, -0.0300, 0.150), Vector3(0.0006, 0.0030, 0.0500), 0.0)
	# the belt: ONE round in its link, built where the belt hangs free. lay_belt() puts ten of them along BELT and moves them up one place
	# with every shot (a kid who played it for two hours, 2026-12-25: "the belt-fed machine gun isn't feeding from the belt")
	var q: Vector2 = BELT[4]
	var t: Vector2 = (BELT[5] - BELT[3]).normalized()
	var belt := k.part("Belt", at(q.x, q.y, 0.150))
	_round(belt, at(q.x, q.y, 0.118), 0.0056, 0.068)
	belt.steel(0.9)
	for ff: float in [0.131, 0.146]:
		belt.at(at(q.x, q.y, ff), Basis(Vector3(t.x, t.y, 0), Vector3(-t.y, t.x, 0), Vector3.BACK))
		belt.along(O.oval(0.0134, 0.0128, 12, 2.4), -0.0045, 0.0045, 0.0004, 0.0004)
		belt.pop()
	# handguard and heat shield
	b.poly()
	b.along(O.make([v2(-0.0150, 0.0160), v2(0.0150, 0.0160), v2(0.0260, 0.0300), v2(0.0260, 0.0560), v2(0.0180, 0.0620), v2(-0.0180, 0.0620), v2(-0.0260, 0.0560), v2(-0.0260, 0.0300)], 0.004, 3), 0.218, 0.408, 0.003, 0.004)
	for i in 7:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0260, 0.0430, 0.238 + i * 0.0245), Vector3(s, 0, 0), Vector3.UP, 0.0210, 0.0080, 0.0016)
	b.steel(1.0)
	b.along(O.make([v2(-0.0200, 0.0600), v2(0.0200, 0.0600), v2(0.0185, 0.0760), v2(0.0090, 0.0880), v2(-0.0090, 0.0880), v2(-0.0185, 0.0760)], 0.004, 3), 0.214, 0.410, 0.002, 0.002)
	for i in 6:
		b.slot(at(0, 0.0880, 0.240 + i * 0.030), Vector3.UP, Vector3.FORWARD, 0.0210, 0.0070, 0.0014)
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0140, 0.0820, 0.240 + i * 0.030), Vector3(s * 0.78, 0.62, 0), Vector3.FORWARD, 0.0210, 0.0070, 0.0014)
	# barrel, gas tube, front sight, flash hider
	b.steel(0.8)
	_barrel(b, BORE, [[0.400, 0.0110], [0.470, 0.0110], [0.4701, 0.0140], [0.500, 0.0140], [0.5001, 0.0098], [0.580, 0.0098]] + ([[0.5801, 0.0130], [0.600, 0.0140], [0.648, 0.0140]] if k.on("muzzle") == "" else []), 0.0044)
	for i in 5 if k.on("muzzle") == "" else 0:
		var a := TAU * i / 5.0 + 0.3
		var nr := Vector3(cos(a), sin(a), 0)
		b.slot(at(0, BORE, 0.624) + nr * 0.0140, nr, Vector3.FORWARD, 0.0380, 0.0052, 0.0010)
	b.cyl(at(0, 0.0360, 0.400), at(0, 0.0360, 0.492), 0.0085, 14)
	b.box(at(0, 0.0520, 0.486), Vector3(0.0180, 0.0460, 0.0200), 0.0024)
	b.side([v2(0.474, 0.078), v2(0.498, 0.078), v2(0.492, 0.104), v2(0.480, 0.104)], 0.0120, 0.0014, 0.002)
	for s: float in [-1.0, 1.0]:
		b.side([v2(0.480, 0.098), v2(0.493, 0.098), v2(0.491, 0.121), v2(0.482, 0.121)], 0.0022, 0.0007, 0.002, 1, s * 0.0085)
	b.box(at(0, 0.1075, 0.486), Vector3(0.0022, 0.0170, 0.0030), 0.0003)
	b.mat(Color(0.95, 0.93, 0.85), 0.5, 0.0, 0.0, 0.0)
	b.box(at(0, 0.1140, 0.4842), Vector3(0.0016, 0.0032, 0.0008), 0.0)
	# folded bipod
	b.steel(1.05)
	for s: float in [-1.0, 1.0]:
		b.cyl(at(s * 0.0130, 0.0240, 0.455), at(s * 0.0290, 0.0060, 0.232), 0.0052, 10)
		b.cyl(at(s * 0.0290, 0.0060, 0.232), at(s * 0.0300, 0.0050, 0.218), 0.0085, 10)
	b.box(at(0, 0.0230, 0.458), Vector3(0.0380, 0.0150, 0.0200), 0.0024)
	# rear sight: a peep ring between two wings, high enough to see over the cover
	b.steel(1.0)
	if k.on("optic") == "":
		b.side([v2(-0.030, 0.078), v2(0.016, 0.078), v2(0.006, 0.100), v2(-0.020, 0.100)], 0.0220, 0.0018, 0.003, 2)
		for s: float in [-1.0, 1.0]:
			b.side([v2(-0.018, 0.098), v2(0.004, 0.098), v2(-0.002, 0.123), v2(-0.012, 0.123)], 0.0024, 0.0008, 0.003, 2, s * 0.0110)
		var ring := PackedVector3Array()
		for i in 21:
			var a := TAU * i / 20.0
			ring.append(at(0.0052 * cos(a), 0.1140 + 0.0052 * sin(a), -0.007))
		b.sweep(ring, O.oval(0.0024, 0.0040, 8, 2.6), Vector3.BACK)
		b.box(at(0, 0.1035, -0.007), Vector3(0.0040, 0.0100, 0.0036), 0.0008)
		b.lathe(at(0.0122, 0.1060, -0.007), Vector3.RIGHT, [Vector2(0.0050, 0), Vector2(0.0050, 0.0046), Vector2(0, 0.0052)], 16, 0.0006)
	# butt
	b.poly()
	b.side([v2(-0.040, 0.072), v2(-0.060, 0.078), v2(-0.220, 0.074), v2(-0.232, 0.066), v2(-0.232, -0.036), v2(-0.212, -0.038), v2(-0.176, 0.000), v2(-0.060, 0.022), v2(-0.040, 0.020)], 0.0360, 0.006, 0.006, 3)
	# charging handle on the left
	b.steel()
	b.slot(at(-0.0252, 0.0360, 0.130), Vector3.LEFT, Vector3.FORWARD, 0.100, 0.0062, 0.0012)
	var h := k.part("Handle", at(-0.026, 0.036, 0.172))
	h.steel(1.3)
	h.box(at(-0.0270, 0.0360, 0.172), Vector3(0.0070, 0.0060, 0.0130), 0.0012)
	h.lathe(at(-0.0290, 0.0360, 0.172), Vector3(-1, -0.1, 0.1), [Vector2(0.0040, 0), Vector2(0.0040, 0.008), Vector2(0.0064, 0.0105), Vector2(0.0066, 0.0220), Vector2(0.0050, 0.0245), Vector2(0, 0.0245)], 14, 0.0008)
	_trigger(k, 0.0690, 0.001, -0.0190)
	const L := Vector3(-1, 0, 0)
	var dice := _dice(13)
	b.steel(1.0)
	_etch(b, "306 6692", at(-0.0230, 0.0365, 0.030), L, Vector3.BACK, 0.0052)
	b.groove([at(-0.0230, 0.0680, -0.030), at(-0.0230, 0.0680, 0.090)], L)
	b.groove([at(-0.0230, 0.0110, 0.012), at(-0.0230, 0.0110, 0.196)], L)
	b.rub(at(-0.0230, 0.0150, 0.120), L, Vector3.BACK, 0.120, 0.014, 0.85)
	b.rub(at(-0.0230, 0.0400, -0.034), L, Vector3.UP, 0.050, 0.014, 0.85)
	b.scuffs(at(-0.0230, 0.0200, 0.090), L, Vector3(0, 0.25, 1), 0.110, 0.022, 10, dice)
	b.scuffs(at(-0.0230, 0.0560, 0.120), L, Vector3(0, 1, 0.6), 0.024, 0.040, 8, dice)       # where the belt drags
	b.scuffs(at(0.0230, 0.0200, 0.090), Vector3.RIGHT, Vector3(0, 0.25, 1), 0.110, 0.022, 9, dice)
	# back plate and sight: what you see when you aim
	b.steel(1.3)
	for s: float in [-1.0, 1.0]:
		b.slotted(at(s * 0.0165, 0.0800, -0.0270), Vector3.UP, 0.0034, 0.0010, 0.4 + s)
		if k.on("optic") == "":
			b.screw(at(s * 0.0122, 0.1060, -0.007), Vector3(s, 0, 0), 0.0030, 0.0008)
	b.steel(1.0)
	if k.on("optic") == "":
		var sn := Vector3(0, 0.413, 0.911)               # the slope behind the sight
		b.groove([at(-0.0085, 0.0845, -0.02720), at(0.0085, 0.0845, -0.02720)], sn, 0.0009)
		_etch(b, "2 4 6 8", at(0, 0.0905, -0.02445), sn, Vector3.RIGHT, 0.0021)
	b.steel(1.15)
	b.loop(at(-0.0230, 0.0560, -0.0330), L, Vector3.UP, 0.022, 0.0110, 0.0034)
	b.loop(at(-0.0150, 0.0260, 0.4300), Vector3(-0.8, -0.6, 0), Vector3.BACK, 0.020, 0.0100)
	_strap(b, [at(-0.0320, 0.0560, -0.0310), at(-0.0335, 0.0555, -0.0440), at(-0.0270, 0.0530, -0.0680), at(-0.0215, 0.0480, -0.1000), at(-0.0205, 0.0330, -0.2200)], L, 0.019)
	# the cover's latch, its rivets, worn ribs
	c.steel(1.3)
	for s: float in [-1.0, 1.0]:
		c.ribs(at(s * 0.0240, 0.0820, 0.034), Vector3(s, 0, 0), Vector3.FORWARD, 0.018, 0.0060, 5)
		for f: float in [0.060, 0.110, 0.160, 0.196]:
			c.screw(at(s * 0.0205, 0.0912, f), Vector3(s * 0.819, 0.573, 0), 0.0022, 0.0009, false)
	c.steel(1.05)
	c.groove([at(-0.0155, 0.0960, 0.0320), at(0.0155, 0.0960, 0.0320)], Vector3.UP, 0.0009)
	c.groove([at(-0.0155, 0.0960, 0.1960), at(0.0155, 0.0960, 0.1960)], Vector3.UP, 0.0009)
	c.rub(at(-0.0205, 0.0910, 0.120), Vector3(-0.819, 0.573, 0), Vector3.BACK, 0.150, 0.010, 0.78)
	c.rub(at(0, 0.0960, 0.026), Vector3.UP, Vector3.RIGHT, 0.030, 0.010, 0.9)
	c.scuffs(at(-0.0205, 0.0910, 0.120), Vector3(-0.819, 0.573, 0), Vector3(0, 0.1, 1), 0.130, 0.008, 9, dice)
	c.scuffs(at(0.0050, 0.0960, 0.100), Vector3.UP, Vector3(0.2, 0, 1), 0.120, 0.004, 5, dice)
	# butt, ammunition box
	b.poly(1.1)
	b.ribs(at(-0.0180, 0.0260, -0.1960), L, Vector3.UP, 0.050, 0.034, 9)
	b.groove([at(-0.0180, 0.0660, -0.0600), at(-0.0180, 0.0660, -0.2200)], L)
	_etch(m, "100", at(-0.0590, -0.0640, 0.150), L, Vector3.BACK, 0.0150, Color(0.70, 0.63, 0.30))
	m.olive()
	m.scuffs(at(-0.0572, -0.050, 0.150), L, Vector3(0, 0.6, 1), 0.060, 0.050, 9, dice, 0.0007)
	m.scuffs(at(-0.0140, 0.0010, 0.150), Vector3.UP, Vector3(1, 0, 0.6), 0.060, 0.060, 7, dice, 0.0007)
	m.steel(1.3)
	m.screw(at(-0.0605, -0.0050, 0.150), L, 0.0024, 0.0010, false)
	return {
		"muzzle": at(0, BORE, 0.649), "sight": at(0, 0.1140, -0.007), "front": at(0, 0.1140, 0.486), "eye": 0.150,
		"eject": at(0.027, 0.040, 0.150), "bolt_travel": 0.050, "handle_travel": 0.074,
		"hand_r": _on_grip(0.004),
		"shape_r": [Hand.shape(at(0, -0.046, 0.004), Vector3(0.0165, 0.062, 0.0230), 0.012, Basis(Vector3.RIGHT, -0.31))],
		"trigger": at(0.001, -0.0095, 0.0695), "beside": at(0.0250, 0.006, 0.090), "guard": [Hand.shape(at(0, 0.03, 0.06), Vector3(0.0232, 0.030, 0.12), 0.002)],
		"thumb_r": _wrap(0.0120, -0.0135, 0.0165, 0.0225),
		"hand_l": hold(at(-0.014, 0.0135, 0.310), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true),
		"shape_l": [Hand.shape(at(0, 0.041, 0.31), Vector3(0.0315, 0.0260, 0.100), 0.010)],
		"lie": [0.0260, 1.0],
		"handle_hand": _hook(at(-0.042, 0.036, 0.174)),
		"mag_hand": hold(at(-0.0590, -0.0480, 0.150), Vector3(0.10, -0.35, -0.94), Vector3(-1.0, 0.0, -0.1), true),
		"mag_shape": [Hand.shape(at(-0.0140, -0.0480, 0.150), Vector3(0.0435, 0.0455, 0.0435), 0.006)],
		"cover_hand": hold(at(-0.004, 0.0985, 0.055), Vector3(0.80, -0.05, -0.60), Vector3(0.0, 1.0, 0.0), true),
		"cover_shape": [Hand.shape(at(0, 0.0800, 0.10), Vector3(0.0245, 0.0180, 0.100), 0.006)],
	}


# ================================================================= the sniper rifle
static func _sniper(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.062
	# chassis
	b.tan_poly()
	b.side([v2(-0.060, 0.040), v2(-0.034, 0.046), v2(0.410, 0.046), v2(0.424, 0.040), v2(0.424, 0.026), v2(0.410, 0.018), v2(0.190, 0.014), v2(0.178, -0.004), v2(0.096, -0.006), v2(0.050, 0.000), v2(0.010, 0.000), v2(-0.030, 0.006), v2(-0.060, 0.018)], 0.0400, 0.0050, 0.005, 2)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0200, 0.0325, 0.222 + i * 0.038), Vector3(s, 0, 0), Vector3.FORWARD, 0.0290, 0.0072, 0.0016, 0.03)
	_guard(b, [v2(0.036, 0.001), v2(0.040, -0.012), v2(0.046, -0.0225), v2(0.056, -0.0255), v2(0.080, -0.0260), v2(0.092, -0.0240), v2(0.099, -0.0170), v2(0.101, -0.002)], 0.0125, 0.0036)
	b.poly()
	_grip(b, v2(0.016, 0.004), v2(-0.012, -0.096), 0.0315, 0.0450)
	# butt with a raised cheek piece
	b.tan_poly()
	b.side([v2(-0.040, 0.044), v2(-0.060, 0.050), v2(-0.232, 0.050), v2(-0.236, -0.034), v2(-0.214, -0.038), v2(-0.176, 0.000), v2(-0.060, 0.012), v2(-0.040, 0.010)], 0.0340, 0.005, 0.006, 3)
	b.poly()
	b.side([v2(-0.076, 0.046), v2(-0.082, 0.078), v2(-0.094, 0.084), v2(-0.190, 0.084), v2(-0.200, 0.078), v2(-0.200, 0.046)], 0.0300, 0.007, 0.006, 3)
	b.steel(1.2)
	for f: float in [-0.106, -0.170]:
		for s: float in [-1.0, 1.0]:
			b.screw(at(s * 0.0170, 0.0360, f), Vector3(s, 0, 0), 0.0050, 0.0020)
	b.rubber()
	b.side([v2(-0.231, 0.052), v2(-0.247, 0.050), v2(-0.249, -0.034), v2(-0.234, -0.037)], 0.0360, 0.005, 0.004, 2)
	# action
	b.steel(1.0)
	b.along(O.make([v2(-0.0150, 0.0440), v2(0.0150, 0.0440), v2(0.0185, 0.0540), v2(0.0185, 0.0680), v2(0.0110, 0.0800), v2(-0.0110, 0.0800), v2(-0.0185, 0.0680), v2(-0.0185, 0.0540)], 0.006, 3), -0.018, 0.196, 0.0022, 0.0022)
	b.rail(-0.012, 0.190, 0.0870, 0.0212, 0.0080)
	b.port(at(0.0186, 0.0620, 0.110), Vector3.RIGHT, Vector3.FORWARD, 0.078, 0.0170, 0.0014)
	b.bare(0.6)
	b.cyl(at(0, BORE, -0.018), at(0, BORE, -0.040), 0.0130, 16, 0.0016, 0.0105)
	b.lathe(at(-0.0200, 0.0300, 0.066), Vector3.LEFT, [Vector2(0.0050, 0), Vector2(0.0050, 0.0020), Vector2(0, 0.0020)], 14, 0.0005)
	# bolt: turned up, drawn back
	var bolt := k.part("Bolt", at(0, BORE, 0.030))
	bolt.bare(0.95)
	bolt.cyl(at(0.0, BORE, -0.010), at(0.0, BORE, 0.150), 0.0105, 16, 0.0008)
	bolt.cyl(at(0.0100, BORE, 0.074), at(0.0100, BORE, 0.144), 0.0094, 12, 0.0008)
	bolt.cyl(at(0.0060, BORE - 0.004, 0.028), at(0.0470, BORE - 0.0300, 0.016), 0.0042, 12)
	bolt.steel(0.9)
	bolt.ball(at(0.0530, BORE - 0.0340, 0.0145), 0.0098, 16, 10)
	# barrel with flutes and a brake
	b.steel(0.9)
	_barrel(b, BORE, [[0.190, 0.0150], [0.236, 0.0145], [0.270, 0.0108], [0.640, 0.0095]] + ([[0.6401, 0.0135], [0.708, 0.0135]] if k.on("muzzle") == "" else []), 0.0045)
	for q in 6:
		var a := TAU * (q + 0.5) / 6.0
		var nr := Vector3(cos(a), sin(a), 0)
		b.slot(at(0, BORE, 0.460) + nr * 0.0101, nr, Vector3.FORWARD, 0.300, 0.0044, 0.0010, 0.02)
	for i in 3 if k.on("muzzle") == "" else 0:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0135, BORE, 0.656 + i * 0.0175), Vector3(s, 0, 0), Vector3.UP, 0.0170, 0.0070, 0.0012)
	# scope: tube, bells, turrets, rings
	const SY := 0.1270
	if k.on("optic") == "":
		b.mat(Color(0.10, 0.10, 0.102), 0.5, 0.35, 0.3, 0.9)
		b.lathe(at(0, SY, -0.062), Vector3.FORWARD, [Vector2(0.0175, 0.004), Vector2(0.0180, 0.0), Vector2(0.0208, 0.0), Vector2(0.0215, 0.014), Vector2(0.0215, 0.046), Vector2(0.0170, 0.062), Vector2(0.0152, 0.070), Vector2(0.0152, 0.206), Vector2(0.0190, 0.226), Vector2(0.0282, 0.262),
			Vector2(0.0282, 0.316), Vector2(0.0258, 0.316), Vector2(0.0250, 0.300)], 28, 0.0009)
		for q in 18:
			var a := TAU * q / 18.0
			b.at(at(0, SY, -0.032), Basis(Vector3.BACK, a))
			b.box(Vector3(0.0214, 0, 0), Vector3(0.0022, 0.0030, 0.0200), 0.0006)
			b.pop()
		b.lathe(at(0, SY + 0.012, 0.074), Vector3.UP, [Vector2(0.0120, 0), Vector2(0.0120, 0.0075), Vector2(0.0105, 0.0080), Vector2(0.0105, 0.0200), Vector2(0.0092, 0.0215), Vector2(0, 0.0215)], 22, 0.0007)
		b.lathe(at(0.012, SY, 0.074), Vector3.RIGHT, [Vector2(0.0120, 0), Vector2(0.0120, 0.0075), Vector2(0.0105, 0.0080), Vector2(0.0105, 0.0180), Vector2(0.0092, 0.0195), Vector2(0, 0.0195)], 22, 0.0007)
		b.lathe(at(-0.012, SY, 0.074), Vector3.LEFT, [Vector2(0.0130, 0), Vector2(0.0130, 0.0120), Vector2(0.0115, 0.0135), Vector2(0, 0.0135)], 22, 0.0007)
		b.box(at(0, SY, 0.074), Vector3(0.0320, 0.0320, 0.0320), 0.0060, 3)
		b.steel(1.0)
		for f: float in [0.030, 0.122]:
			b.lathe(at(0, SY, f), Vector3.FORWARD, [Vector2(0.0150, 0), Vector2(0.0190, 0), Vector2(0.0190, 0.0190), Vector2(0.0150, 0.0190)], 24, 0.0008)
			b.box(at(0, 0.0990, f + 0.0095), Vector3(0.0260, 0.0260, 0.0190), 0.0020)
			for s: float in [-1.0, 1.0]:
				b.box(at(s * 0.0190, SY, f + 0.0095), Vector3(0.0080, 0.0110, 0.0190), 0.0014)
				b.screw(at(s * 0.0190, SY + 0.0055, f + 0.0095), Vector3.UP, 0.0026, 0.0012)
			b.lathe(at(0.0130, 0.0880, f + 0.0095), Vector3.RIGHT, [Vector2(0.0050, 0), Vector2(0.0050, 0.0070), Vector2(0, 0.0070)], 6, 0.0006)
		b.black(0.25)
		b.cyl(at(0, SY, -0.0580), at(0, SY, -0.0578), 0.0178, 24, 0.0)
		b.mat(Color(0.05, 0.03, 0.09), 0.06, 0.6, 0.0, 0.0)
		b.lathe(at(0, SY, 0.2370), Vector3.FORWARD, [Vector2(0.0252, 0), Vector2(0.018, 0.0024), Vector2(0.009, 0.0036), Vector2(0, 0.0040)], 24, 0.0)
	# folded bipod, sling loop
	b.steel(1.05)
	b.box(at(0, 0.0130, 0.396), Vector3(0.0300, 0.0140, 0.0300), 0.0024)
	for s: float in [-1.0, 1.0]:
		b.cyl(at(s * 0.0130, 0.0080, 0.392), at(s * 0.0190, -0.0020, 0.215), 0.0050, 10)
		b.cyl(at(s * 0.0190, -0.0020, 0.215), at(s * 0.0192, -0.0024, 0.200), 0.0080, 10)
	_trigger(k, 0.0660, 0.001, -0.0185)
	var m := k.part("Mag", at(0, 0.000, 0.138))
	m.steel(0.9)
	_magazine(m, 0.138, 0.010, 0.0270, 0.0740, 0.0620, 0.05, 0.03)
	_round(m, at(0.0030, 0.0160, 0.106), 0.0060, 0.070)
	const L := Vector3(-1, 0, 0)
	var dice := _dice(14)
	b.steel(1.0)
	_etch(b, "551 0937", at(-0.0185, 0.0610, 0.060), L, Vector3.BACK, 0.0048)
	b.groove([at(-0.0185, 0.0555, -0.010), at(-0.0185, 0.0555, 0.188)], L)
	b.rub(at(-0.0185, 0.0610, 0.130), L, Vector3.BACK, 0.070, 0.012, 0.75)
	b.scuffs(at(-0.0185, 0.0620, 0.120), L, Vector3(0, 0.2, 1), 0.090, 0.010, 8, dice)
	b.scuffs(at(0.0185, 0.0500, 0.110), Vector3.RIGHT, Vector3(0, 0.2, 1), 0.080, 0.006, 6, dice)
	b.tan_poly()
	b.groove([at(-0.0200, 0.0410, 0.200), at(-0.0200, 0.0410, 0.400)], L)
	b.groove([at(-0.0200, 0.0400, 0.010), at(-0.0200, 0.0400, 0.170)], L)
	b.groove([at(-0.0200, 0.0080, 0.110), at(-0.0200, 0.0080, 0.166)], L)
	b.scuffs(at(-0.0200, 0.0260, 0.290), L, Vector3(0, 0.12, 1), 0.200, 0.010, 10, dice, 0.0006)
	b.scuffs(at(-0.0200, 0.0220, 0.080), L, Vector3(0, 0.4, 1), 0.080, 0.018, 7, dice, 0.0006)
	b.rub(at(-0.0200, 0.0280, 0.395), L, Vector3.BACK, 0.040, 0.020, 0.8)
	b.steel(1.25)
	for f: float in [0.016, 0.092, 0.186]:
		b.screw(at(-0.0200, 0.0330, f), L, 0.0040, 0.0012)
	b.loop(at(-0.0170, 0.0220, -0.0600), L, Vector3.BACK, 0.022, 0.0100)
	_strap(b, [at(-0.0252, 0.0230, -0.0580), at(-0.0262, 0.0225, -0.0720), at(-0.0215, 0.0200, -0.0960), at(-0.0192, 0.0140, -0.1300), at(-0.0188, 0.0000, -0.2150)], L)
	b.tan_poly(0.9)
	b.ribs(at(-0.0170, 0.0060, -0.2050), L, Vector3.UP, 0.044, 0.030, 9)
	if k.on("optic") == "":
		# scope: numbers on the turrets and the power ring, marks to line them up with
		b.mat(Color(0.66, 0.65, 0.62), 0.6, 0.0, 0.0, 0.0)
		for q in 10:
			var a := TAU * q / 10.0
			var r3 := Vector3(sin(a), 0, cos(a))
			b.digits(str(q), at(0, SY + 0.0245, 0.074) + r3 * 0.01052, r3, Vector3(cos(a), 0, -sin(a)), 0.0036)
			b.box(at(0, SY + 0.0208, 0.074) + r3.rotated(Vector3.UP, 0.314) * 0.0105, Vector3(0.0005, 0.0020, 0.0005), 0.0)
		for q in 5:
			var a := 0.95 + q * 0.42
			var r3 := Vector3(cos(a), sin(a), 0)
			b.digits(["4", "6", "8", "10", "12"][4 - q], at(0, SY, -0.0560) + r3 * 0.02125, r3, Vector3(sin(a), -cos(a), 0), 0.0040)
		b.box(at(0, SY + 0.0170, 0.0020), Vector3(0.0008, 0.0008, 0.0060), 0.0)
		b.mat(Color(0.10, 0.10, 0.102), 0.45, 0.35, 0.3, 0.9)
		for q in 24:
			var a := TAU * q / 24.0
			b.at(at(0, SY + 0.0305, 0.074), Basis(Vector3.UP, a))
			b.box(Vector3(0.0104, 0, 0), Vector3(0.0012, 0.0034, 0.0011), 0.0003)
			b.pop()
		b.scuffs(at(-0.0140, SY + 0.0060, 0.060), Vector3(-0.92, 0.39, 0), Vector3(0, 0, 1), 0.050, 0.003, 4, dice)
		b.scuffs(at(-0.0250, SY + 0.0130, 0.240), Vector3(-0.88, 0.47, 0), Vector3(0, 0.1, 1), 0.050, 0.006, 6, dice)
		# the eyepiece: deep blue glass with a violet shine
		b.mat(Color(0.035, 0.045, 0.085), 0.05, 0.55, 0.0, 0.0)
		b.lathe(at(0, SY, -0.0574), Vector3.BACK, [Vector2(0.0178, 0.0), Vector2(0.0130, 0.0016), Vector2(0.0070, 0.0025), Vector2(0, 0.0028)], 28, 0.0)
	# the bolt's shroud: a red ring shows that it's cocked
	b.mat(Color(0.62, 0.08, 0.05), 0.5, 0.0, 0.0, 0.0)
	b.lathe(at(0, BORE, -0.0360), Vector3.BACK, [Vector2(0.01135, 0), Vector2(0.01125, 0.0012)], 16, 0.0)
	b.bare(0.7)
	b.lathe(at(0, BORE, -0.0400), Vector3.BACK, [Vector2(0.0046, 0), Vector2(0.0044, 0.0030), Vector2(0.0030, 0.0040), Vector2(0, 0.0040)], 14, 0.0004)
	bolt.bare(0.95)
	for q in 5:
		bolt.lathe(at(0.0530, BORE - 0.0340, 0.0145) + Vector3(0.80, -0.60, 0.0) * (-0.004 + q * 0.0024), Vector3(0.80, -0.60, 0.0), [Vector2(0.0100 - 0.0004 * absf(q - 1.6), 0), Vector2(0.0100 - 0.0004 * absf(q - 1.6), 0.0009)], 14, 0.0)
	return {
		"muzzle": at(0, BORE, 0.709), "sight": at(0, SY, -0.0580), "front": at(0, SY, 0.2400), "eye": 0.075,
		"eject": at(0.024, 0.066, 0.110), "bolt_travel": 0.082,
		"hand_r": _on_grip(0.004),
		"shape_r": [Hand.shape(at(0, -0.046, 0.002), Vector3(0.0165, 0.062, 0.0230), 0.012, Basis(Vector3.RIGHT, -0.28))],
		"trigger": at(0.001, -0.0095, 0.0665), "beside": at(0.0220, 0.004, 0.086), "guard": [Hand.shape(at(0, 0.02, 0.06), Vector3(0.0202, 0.022, 0.12), 0.002)],
		"thumb_r": _wrap(0.0110, -0.0135, 0.0165, 0.0225),
		"hand_l": hold(at(-0.010, 0.0140, 0.290), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true),
		"shape_l": [Hand.shape(at(0, 0.031, 0.29), Vector3(0.0205, 0.0165, 0.110), 0.006)],
		"lie": [0.0200, 0.66],
		"mag_hand": hold(at(-0.010, -0.050, 0.140), Vector3(0.70, 0.10, -0.72), Vector3(-0.55, -0.80, -0.25), true),
		"mag_shape": [Hand.shape(at(0, -0.026, 0.142), Vector3(0.0140, 0.0420, 0.0380), 0.004)],
		"knob": at(0.0530, BORE - 0.0340, 0.0145), "mag_out": Vector3(0, -0.085, 0.0),
		"knob_hand": hold(at(0.0530, BORE - 0.0340, 0.0145), Vector3(-0.80, 0.02, -0.60), Vector3(0.10, 0.95, 0.30), false, Vector3(-0.0140, -0.0260, -0.1060)),
	}


# ================================================================= the pistol
static func _pistol(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.0345
	const SY := 0.0560
	b.poly()
	# frame with a tail over the web of the hand, dust cover with a rail
	b.side([v2(-0.036, 0.0120), v2(-0.030, 0.0215), v2(0.134, 0.0215), v2(0.136, 0.0160), v2(0.132, 0.0070), v2(0.078, 0.0060), v2(0.070, 0.0030), v2(0.030, 0.0020), v2(0.000, 0.0000), v2(-0.024, 0.0040)], 0.0250, 0.0024, 0.004, 2)
	for i in 3:
		b.slot(at(0, 0.0066, 0.092 + i * 0.013), Vector3.DOWN, Vector3.RIGHT, 0.0200, 0.0046, 0.0010, 0.02)
	_guard(b, [v2(0.024, 0.003), v2(0.026, -0.010), v2(0.032, -0.0205), v2(0.042, -0.0240), v2(0.0650, -0.0240), v2(0.0735, -0.0232), v2(0.0765, -0.0190), v2(0.0765, -0.0080), v2(0.0775, 0.008)], 0.0112, 0.0036)
	b.ribs(at(0, -0.0125, 0.0783), Vector3.FORWARD, Vector3.UP, 0.0120, 0.0096, 5, 0.0005)
	var skin := _grip(b, v2(0.0020, 0.006), v2(-0.0290, -0.0900), 0.0300, 0.0460, false)
	var pebble := _dice(9)
	_pebbles(b, skin, 0.24, 0.86, -48.0, 48.0, 300, pebble)
	_pebbles(b, skin, 0.24, 0.86, 132.0, 228.0, 300, pebble)
	_pebbles(b, skin, 0.30, 0.86, 72.0, 108.0, 90, pebble)
	b.steel(1.3)
	for q: Vector2 in [v2(0.008, 0.0135), v2(0.052, 0.0135)]:
		for s: float in [-1.0, 1.0]:
			b.screw(at(s * 0.0125, q.y, q.x), Vector3(s, 0, 0), 0.0021, 0.0007, false)
	b.box(at(-0.0136, 0.0175, 0.030), Vector3(0.0026, 0.0050, 0.0260), 0.0010)
	b.box(at(-0.0134, 0.0165, 0.066), Vector3(0.0022, 0.0040, 0.0120), 0.0009)
	b.lathe(at(-0.0145, -0.0100, 0.0245), Vector3.LEFT, [Vector2(0.0044, 0), Vector2(0.0044, 0.0022), Vector2(0, 0.0022)], 14, 0.0005)
	# barrel and its chamber block
	b.bare(0.85)
	_barrel(b, BORE, [[0.060, 0.0072], [0.1560 if k.on("muzzle") == "" else 0.1640, 0.0072]], 0.0046, 18)
	b.box(at(0, 0.0390, 0.0790), Vector3(0.0165, 0.0150, 0.0300), 0.0010)
	# slide, with the sights on it
	var t := k.part("Bolt", at(0, BORE, 0.060))
	t.steel(1.0)
	t.along(O.make([v2(-0.0128, 0.0220), v2(0.0128, 0.0220), v2(0.0132, 0.0300), v2(0.0132, 0.0452), v2(0.0106, 0.0485), v2(-0.0106, 0.0485), v2(-0.0132, 0.0452), v2(-0.0132, 0.0300)], 0.0016, 3), -0.034, 0.1530, 0.0022, 0.0030)
	for i in 7:
		for s: float in [-1.0, 1.0]:
			t.slot(at(s * 0.01322, 0.0345, -0.0270 + i * 0.0052), Vector3(s, 0, 0), Vector3(0, 1, -0.12), 0.0190, 0.0025, 0.0008, 0.015, 2)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			t.slot(at(s * 0.01322, 0.0345, 0.1180 + i * 0.0052), Vector3(s, 0, 0), Vector3(0, 1, -0.12), 0.0190, 0.0025, 0.0008, 0.015, 2)
	t.port(at(0.01325, 0.0400, 0.0790), Vector3.RIGHT, Vector3.FORWARD, 0.0320, 0.0090, 0.0010)
	t.port(at(0.0035, 0.0486, 0.0790), Vector3.UP, Vector3.FORWARD, 0.0320, 0.0100, 0.0010)
	t.black()
	t.cyl(at(0, BORE, 0.1526), at(0, BORE, 0.1532), 0.0085, 18, 0.0)
	t.lathe(at(0, 0.0270, 0.1526), Vector3.FORWARD, [Vector2(0.0040, 0), Vector2(0.0040, 0.0008), Vector2(0, 0.0008)], 12, 0.0002)
	t.steel(0.8)
	var irons := k.on("optic") == ""
	if irons:
		for s: float in [-1.0, 1.0]:
			t.side([v2(-0.0270, 0.0475), v2(-0.0130, 0.0475), v2(-0.0160, 0.0560), v2(-0.0265, 0.0560)], 0.0070, 0.0006, 0.0012, 1, s * 0.0058)
		t.side([v2(-0.0270, 0.0475), v2(-0.0130, 0.0475), v2(-0.0150, 0.0520), v2(-0.0265, 0.0520)], 0.0060, 0.0003, 0.0010)
	t.side([v2(0.1330, 0.0475), v2(0.1450, 0.0475), v2(0.1440, 0.0510), v2(0.1360, 0.0560), v2(0.1335, 0.0560)], 0.0036, 0.0004, 0.0010)
	t.mat(Color(0.93, 0.92, 0.86), 0.45, 0.0, 0.0, 0.0)
	for s: float in ([-1.0, 1.0] if irons else []):
		t.lathe(at(s * 0.0056, 0.0528, -0.0268), Vector3.BACK, [Vector2(0.0011, 0), Vector2(0.0011, 0.0004), Vector2(0, 0.0004)], 12, 0.0001)
	t.mat(Color(1.0, 0.30, 0.10), 0.4, 0.0, 0.0, 0.0)
	t.lathe(at(0, 0.0533, 0.1334), Vector3.BACK, [Vector2(0.0013, 0), Vector2(0.0013, 0.0004), Vector2(0, 0.0004)], 12, 0.0001)
	_trigger(k, 0.0480, 0.003, -0.0165)
	var tr := k.part("Trigger")                            # the little blade in its middle that has to go in first
	tr.steel(1.7)
	var blade := PackedVector3Array()
	for i in 6:
		var u := 0.18 + i * 0.13
		blade.append(at(0, lerpf(0.006, -0.0165, u), 0.0480 - 0.0045 * sin(u * PI * 0.8) + 0.0035 * u + 0.0019))
	tr.sweep(blade, O.rect(0.0022, 0.0024, 0.0005), Vector3.RIGHT, 0.0004)
	var m := k.part("Mag", at(-0.0, -0.040, -0.014))
	m.steel(1.0)
	_magazine(m, 0.000, 0.004, 0.0205, 0.0330, 0.0950 if k.on("mag") == "" else 0.1290, 0.0, -0.312)
	_round(m, at(0, 0.0080, -0.012), 0.0050, 0.030)
	const L := Vector3(-1, 0, 0)
	var dice := _dice(15)
	t.steel(1.0)
	_etch(t, "7703 25", at(-0.0132, 0.0385, 0.052), L, Vector3.BACK, 0.0040)
	t.groove([at(-0.0132, 0.0268, -0.030), at(-0.0132, 0.0268, 0.150)], L, 0.0007)
	t.groove([at(0.0132, 0.0268, -0.030), at(0.0132, 0.0268, 0.150)], Vector3.RIGHT, 0.0007)
	t.rub(at(-0.0132, 0.0365, 0.1430), L, Vector3.UP, 0.018, 0.020, 0.95)         # the holster rubs it here
	t.rub(at(0.0132, 0.0365, 0.1430), Vector3.RIGHT, Vector3.UP, 0.018, 0.020, 0.95)
	t.rub(at(-0.0119, 0.04685, 0.070), Vector3(-0.785, 0.619, 0), Vector3.BACK, 0.150, 0.004, 0.75)
	t.rub(at(-0.0132, 0.0350, -0.012), L, Vector3.BACK, 0.036, 0.020, 0.7)
	t.scuffs(at(-0.0132, 0.0360, 0.090), L, Vector3(0, 0.12, 1), 0.080, 0.012, 9, dice, 0.0004)
	t.scuffs(at(0.0132, 0.0330, 0.090), Vector3.RIGHT, Vector3(0, 0.12, 1), 0.080, 0.008, 7, dice, 0.0004)
	t.scuffs(at(0.0010, 0.0485, 0.030), Vector3.UP, Vector3(0.15, 0, 1), 0.060, 0.010, 5, dice, 0.0004)
	# the back of the slide: what you look at while you aim
	t.steel(0.9)
	t.groove([at(-0.0085, 0.0440, -0.0340), at(-0.0085, 0.0270, -0.0340), at(0.0085, 0.0270, -0.0340), at(0.0085, 0.0440, -0.0340), at(-0.0085, 0.0440, -0.0340)], Vector3.BACK, 0.0008)
	t.steel(1.35)
	t.lathe(at(0, 0.0345, -0.0338), Vector3.BACK, [Vector2(0.0034, 0), Vector2(0.0034, 0.0007), Vector2(0.0022, 0.0007), Vector2(0.0020, 0.0001)], 14, 0.0002)
	t.steel(1.5)
	t.box(at(0.01345, 0.0382, 0.0560), Vector3(0.0009, 0.0030, 0.0150), 0.0004)       # extractor
	b.poly()
	b.groove([at(-0.0125, 0.0100, 0.078), at(-0.0125, 0.0100, 0.128)], L)
	b.scuffs(at(-0.0125, 0.0150, 0.100), L, Vector3(0, 0.2, 1), 0.050, 0.006, 5, dice, 0.0004)
	b.steel(1.35)
	b.ribs(at(-0.0149, 0.0175, 0.0360), L, Vector3.FORWARD, 0.012, 0.0044, 5, 0.0005)
	b.poly(1.05)
	_bars(b, skin, 0.24, 0.80, 270.0, 13)
	return {
		"muzzle": at(0, BORE, 0.1565), "sight": at(0, 0.0545, -0.0265), "front": at(0, 0.0545, 0.1335), "eye": 0.285,
		"eject": at(0.012, 0.046, 0.079), "bolt_travel": 0.034,
		"mag_out": Vector3(0, -0.114, 0.037),
		"hand_r": _on_grip(-0.0120, -0.0340),
		"shape_r": [Hand.shape(at(0, -0.042, -0.012), Vector3(0.0155, 0.058, 0.0235), 0.012, Basis(Vector3.RIGHT, -0.31))],
		"trigger": at(0.001, -0.0080, 0.0485), "beside": at(0.0150, 0.0080, 0.072), "guard": [Hand.shape(at(0, 0.018, 0.05), Vector3(0.0132, 0.016, 0.10), 0.002)],
		"thumb_r": _wrap(-0.0030, -0.0080, 0.0155, 0.0225),
		"hand_l": hold(at(-0.0250, -0.0460, 0.0160), Vector3(0.46, -0.30, -0.83), Vector3(-0.88, 0.0, -0.10), true),
		"shape_l": [Hand.shape(at(0, -0.042, -0.012), Vector3(0.0155, 0.058, 0.0235), 0.012, Basis(Vector3.RIGHT, -0.31))], "over_right": true, "arms": [Vector3(0.165, -0.200, 0.215), Vector3(-0.165, -0.210, 0.200)], "thumb_l": [at(-0.0310, -0.0100, 0.0230), at(-0.0290, -0.0040, 0.0540), at(-0.0265, 0.0030, 0.0780)],
		"mag_hand": hold(at(-0.010, -0.085, -0.020), Vector3(0.62, 0.35, -0.70), Vector3(-0.45, -0.80, -0.15), true),
		"mag_shape": [Hand.shape(at(0, -0.045, -0.016), Vector3(0.0108, 0.0560, 0.0170), 0.004, Basis(Vector3.RIGHT, -0.31))],
		"slide_hand": hold(at(-0.002, 0.0510, -0.006), Vector3(0.86, 0.05, -0.30), Vector3(0.0, 1.0, 0.0), true, Vector3(-0.006, -0.0230, -0.088)),
		"slide_shape": [Hand.shape(at(0, 0.0350, 0.00), Vector3(0.0134, 0.0136, 0.050), 0.004)],
	}


# ================================================================= the pump shotgun
static func _shotgun(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.0640
	const TUBE := 0.0370
	b.alloy(1.05)
	b.side([v2(-0.030, 0.012), v2(-0.036, 0.050), v2(-0.022, 0.072), v2(0.000, 0.0820), v2(0.192, 0.0820), v2(0.196, 0.0780), v2(0.196, 0.0200), v2(0.186, 0.0100), v2(0.110, 0.0060), v2(0.050, 0.0000), v2(0.000, 0.0000)], 0.0350, 0.0045, 0.006, 3)
	b.port(at(0.0176, 0.0600, 0.122), Vector3.RIGHT, Vector3.FORWARD, 0.070, 0.0220, 0.0016)
	var bolt := k.part("Bolt", at(0, 0.060, 0.122))
	bolt.bare(0.8)
	bolt.box(at(0.0090, 0.0600, 0.122), Vector3(0.0160, 0.0190, 0.0660), 0.0014)
	# loading port underneath
	b.port(at(0, 0.0072, 0.138), Vector3.DOWN, Vector3.FORWARD, 0.070, 0.0230, 0.0016)
	b.steel(1.2)
	for s: float in [-1.0, 1.0]:
		b.screw(at(s * 0.0176, 0.0180, 0.030), Vector3(s, 0, 0), 0.0034, 0.0011, false)
		b.screw(at(s * 0.0176, 0.0200, 0.096), Vector3(s, 0, 0), 0.0034, 0.0011, false)
	b.lathe(at(0.0100, 0.0060, 0.034), Vector3(0.3, -1, 0), [Vector2(0.0040, 0), Vector2(0.0040, 0.0040), Vector2(0, 0.0040)], 12, 0.0005)
	b.poly()
	_guard(b, [v2(0.036, 0.002), v2(0.041, -0.012), v2(0.047, -0.0225), v2(0.058, -0.0255), v2(0.084, -0.0260), v2(0.097, -0.0235), v2(0.105, -0.0150), v2(0.108, 0.004)], 0.0130, 0.0038)
	_grip(b, v2(0.016, 0.006), v2(-0.016, -0.092), 0.0315, 0.0450)
	_stock(b, -0.030, -0.215, 0.0640, 0.046)
	# four spare shells on the left
	b.poly(0.9)
	b.side([v2(0.062, 0.0220), v2(0.062, 0.0740), v2(0.182, 0.0740), v2(0.182, 0.0220)], 0.0040, 0.0010, 0.004, 2, -0.0193)
	for i in 4:
		var f := 0.0790 + i * 0.0285
		b.mat(Color(0.56, 0.065, 0.05), 0.5, 0.0, 0.4, 0.3)
		b.lathe(at(-0.0312, 0.0140, f), Vector3.UP, [Vector2(0.0088, 0), Vector2(0.0100, 0.0012), Vector2(0.0100, 0.0480)], 16, 0.0006)
		b.brass()
		b.lathe(at(-0.0312, 0.0620, f), Vector3.UP, [Vector2(0.0102, 0), Vector2(0.0102, 0.0140), Vector2(0.0110, 0.0142), Vector2(0.0110, 0.0156), Vector2(0.0040, 0.0156), Vector2(0.0036, 0.0150), Vector2(0, 0.0150)], 16, 0.0004)
		b.poly(1.1)
		b.lathe(at(-0.0312, 0.0360, f), Vector3.UP, [Vector2(0.0104, 0), Vector2(0.0118, 0), Vector2(0.0118, 0.0150), Vector2(0.0104, 0.0150)], 16, 0.0005)
	# barrel over the magazine tube
	b.steel(0.9)
	_barrel(b, BORE, [[0.190, 0.0150], [0.215, 0.0125], [0.560, 0.0118], [0.5601, 0.0128], [0.566, 0.0128]], 0.0092, 24)
	b.cyl(at(0, TUBE, 0.190), at(0, TUBE, 0.500), 0.0125, 22)
	b.steel(1.1)
	b.lathe(at(0, TUBE, 0.500), Vector3.FORWARD, [Vector2(0.0142, 0), Vector2(0.0142, 0.0200), Vector2(0.0110, 0.0250), Vector2(0, 0.0250)], 20, 0.0008)
	for q in 12:
		var a := TAU * q / 12.0
		b.at(at(0, TUBE, 0.5100), Basis(Vector3.BACK, a))
		b.box(Vector3(0.0142, 0, 0), Vector3(0.0016, 0.0026, 0.0150), 0.0005)
		b.pop()
	b.side([v2(0.476, 0.026), v2(0.494, 0.026), v2(0.494, 0.076), v2(0.476, 0.076)], 0.0220, 0.0040, 0.003, 2)
	# fore-end
	var p := k.part("Pump", at(0, TUBE, 0.330))
	p.poly(1.15)
	p.along(O.make([v2(-0.0140, 0.0125), v2(0.0140, 0.0125), v2(0.0235, 0.0260), v2(0.0235, 0.0480), v2(0.0180, 0.0560), v2(-0.0180, 0.0560), v2(-0.0235, 0.0480), v2(-0.0235, 0.0260)], 0.005, 3), 0.262, 0.402, 0.004, 0.005)
	for i in 9:
		for s: float in [-1.0, 1.0]:
			p.slot(at(s * 0.0235, 0.0370, 0.276 + i * 0.0140), Vector3(s, 0, 0), Vector3.UP, 0.0240, 0.0052, 0.0016, 0.03)
			p.slot(at(s * 0.0190, 0.0195, 0.276 + i * 0.0140), Vector3(s * 0.82, -0.57, 0), Vector3(0.57, s * 0.82, 0), 0.0130, 0.0052, 0.0014, 0.03)
	p.steel(1.1)
	for s: float in [-1.0, 1.0]:
		p.box(at(s * 0.0140, 0.0440, 0.230), Vector3(0.0030, 0.0090, 0.0700), 0.0008)
	# ghost ring at the back, a bright bead in front
	b.rail(0.010, 0.112, 0.0890, 0.0212, 0.0078)
	if k.on("optic") == "":
		b.steel(1.0)
		b.box(at(0, 0.0930, 0.024), Vector3(0.0220, 0.0090, 0.0240), 0.0018)
		var ring := PackedVector3Array()
		for i in 25:
			var a := TAU * i / 24.0
			ring.append(at(0.0076 * cos(a), 0.1080 + 0.0076 * sin(a), 0.022))
		b.sweep(ring, O.oval(0.0022, 0.0050, 8, 2.6), Vector3.BACK)
		for s: float in [-1.0, 1.0]:
			b.side([v2(0.012, 0.095), v2(0.034, 0.095), v2(0.027, 0.1170), v2(0.017, 0.1170)], 0.0022, 0.0007, 0.002, 1, s * 0.0118)
	b.side([v2(0.530, 0.0740), v2(0.560, 0.0740), v2(0.556, 0.0930), v2(0.548, 0.1085), v2(0.542, 0.1085), v2(0.538, 0.0900)], 0.0034, 0.0006, 0.002)
	b.box(at(0, 0.0760, 0.545), Vector3(0.0130, 0.0060, 0.0320), 0.0016)
	b.mat(Color(1.0, 0.36, 0.06), 0.4, 0.0, 0.0, 0.0)
	b.lathe(at(0, 0.1062, 0.5415), Vector3.BACK, [Vector2(0.0016, 0), Vector2(0.0016, 0.0010), Vector2(0, 0.0010)], 12, 0.0002)
	_trigger(k, 0.0690, 0.002, -0.0185)
	# the shell the left hand carries while loading
	var sh := k.part("Shell", at(0, 0.002, 0.140))
	sh.brass()
	sh.lathe(at(0, 0.002, 0.110), Vector3.FORWARD, [Vector2(0, 0), Vector2(0.0110, 0), Vector2(0.0110, 0.0014), Vector2(0.0102, 0.0018), Vector2(0.0102, 0.0160)], 16, 0.0004)
	sh.mat(Color(0.56, 0.065, 0.05), 0.5, 0.0, 0.4, 0.3)
	sh.lathe(at(0, 0.002, 0.126), Vector3.FORWARD, [Vector2(0.0102, 0), Vector2(0.0102, 0.0440), Vector2(0.0084, 0.0460), Vector2(0, 0.0460)], 16, 0.0006)
	const L := Vector3(-1, 0, 0)
	var dice := _dice(16)
	b.alloy(1.05)
	_etch(b, "118 4506", at(-0.0175, 0.0400, 0.022), L, Vector3.BACK, 0.0048)
	b.groove([at(-0.0175, 0.0145, 0.010), at(-0.0175, 0.0145, 0.180)], L)
	b.groove([at(-0.0175, 0.0745, 0.006), at(-0.0175, 0.0745, 0.186)], L)
	b.rub(at(-0.0175, 0.0560, -0.012), L, Vector3.UP, 0.044, 0.022, 0.85)
	b.rub(at(-0.0175, 0.0140, 0.085), L, Vector3.BACK, 0.110, 0.010, 0.85)
	b.scuffs(at(-0.0175, 0.0480, 0.022), L, Vector3(0, 0.4, 1), 0.046, 0.034, 9, dice)
	b.scuffs(at(0.0175, 0.0300, 0.090), Vector3.RIGHT, Vector3(0, 0.3, 1), 0.110, 0.024, 9, dice)
	# the slope at the back, which you look over when you aim: cut so that it doesn't shine, a safety, a screw
	var bn := Vector3(0, 0.910, 0.414)
	b.ribs(at(0, 0.0769, -0.0112), bn, Vector3(0, 0.414, -0.910), 0.0185, 0.0190, 7, 0.0005)
	b.rub(at(0, 0.0600, -0.0295), Vector3(0, 0.537, 0.844), Vector3.RIGHT, 0.026, 0.016, 0.85)
	b.scuffs(at(0, 0.0605, -0.0292), Vector3(0, 0.537, 0.844), Vector3(1, 0.2, 0), 0.022, 0.014, 5, dice, 0.0004)
	b.steel(1.3)
	b.box(at(0, 0.0832, 0.0010), Vector3(0.0090, 0.0030, 0.0110), 0.0010)
	b.mat(Color(0.70, 0.10, 0.06), 0.55, 0.0, 0.0, 0.0)
	b.lathe(at(0, 0.0820, -0.0072), Vector3.UP, [Vector2(0.0014, 0), Vector2(0.0014, 0.0003), Vector2(0, 0.0003)], 10, 0.0)
	b.steel(1.3)
	b.slotted(at(0, 0.0505, -0.0357), Vector3(0, 0.16, 0.987), 0.0042, 0.0012, 0.4)
	b.loop(at(-0.0145, 0.0300, -0.0480), L, Vector3.BACK, 0.020, 0.0095)
	_strap(b, [at(-0.0222, 0.0310, -0.0460), at(-0.0232, 0.0305, -0.0600), at(-0.0190, 0.0280, -0.0840), at(-0.0170, 0.0200, -0.1200), at(-0.0168, 0.0060, -0.2000)], L)
	b.poly(1.1)
	b.ribs(at(-0.0145, 0.0020, -0.1880), L, Vector3.UP, 0.038, 0.030, 8)
	# the heads of the spare shells: a primer and the bore's number
	for i in 4:
		var f := 0.0790 + i * 0.0285
		b.mat(Color(0.80, 0.62, 0.44), 0.26, 0.95, 0.0, 0.0)
		b.lathe(at(-0.0312, 0.0771, f), Vector3.UP, [Vector2(0.0034, 0), Vector2(0.0033, 0.0006), Vector2(0.0012, 0.0005), Vector2(0, 0.0003)], 12, 0.0)
		b.mat(Color(0.30, 0.20, 0.08), 0.5, 0.5, 0.0, 0.0)
		b.digits("12", at(-0.0312, 0.0776, f - 0.0070), Vector3.UP, Vector3.RIGHT, 0.0030)
		# the red hull is ribbed
		b.mat(Color(0.42, 0.045, 0.038), 0.55, 0.0, 0.3, 0.0)
		for q in 9:
			var a := TAU * (q + 0.5) / 9.0
			var nr := Vector3(cos(a), 0, sin(a))
			b.flat(at(-0.0312, 0.0165, f) + nr * 0.01012 + nr.cross(Vector3.UP) * 0.0005, at(-0.0312, 0.0165, f) + nr * 0.01012 - nr.cross(Vector3.UP) * 0.0005, at(-0.0312, 0.0350, f) + nr * 0.01012 - nr.cross(Vector3.UP) * 0.0005, at(-0.0312, 0.0350, f) + nr * 0.01012 + nr.cross(Vector3.UP) * 0.0005, nr)
	b.steel(0.9)
	b.rub(at(-0.0106, 0.0704, 0.420), Vector3(-0.85, 0.52, 0), Vector3.BACK, 0.200, 0.006, 0.8)
	b.scuffs(at(-0.0106, 0.0702, 0.420), Vector3(-0.86, 0.51, 0), Vector3(0, 0.02, 1), 0.190, 0.003, 7, dice, 0.0004)
	return {
		"muzzle": at(0, BORE, 0.567), "sight": at(0, 0.1080, 0.022), "front": at(0, 0.1080, 0.5415), "eye": 0.170,
		"eject": at(0.022, 0.062, 0.120), "bolt_travel": 0.052, "pump_travel": 0.082,
		"hand_r": _on_grip(0.002, -0.038),
		"shape_r": [Hand.shape(at(0, -0.044, 0.002), Vector3(0.0165, 0.060, 0.0230), 0.012, Basis(Vector3.RIGHT, -0.31))],
		"trigger": at(0.001, -0.0095, 0.0695), "beside": at(0.0195, 0.006, 0.090), "guard": [Hand.shape(at(0, 0.03, 0.06), Vector3(0.0178, 0.030, 0.12), 0.002)],
		"thumb_r": _wrap(0.0100, -0.0125, 0.0165, 0.0225),
		"hand_l": hold(at(-0.010, 0.0100, 0.330), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true),
		"shape_l": [Hand.shape(at(0, 0.0345, 0.33), Vector3(0.0240, 0.0225, 0.072), 0.009)],
		"lie": [0.0235, 0.82],
		"shell_hand": hold(at(-0.002, -0.0100, 0.140), Vector3(0.45, 0.25, -0.86), Vector3(-0.35, -0.92, -0.30), true, Vector3(0.012, -0.0300, -0.108)),
		"shell_shape": [Hand.shape(at(0, 0.002, 0.140), Vector3(0.0104, 0.0104, 0.030), 0.009)],
	}


# ================================================================= the rocket launcher
static func _launcher(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const TY := 0.0920
	const R := 0.0430
	const SX := -0.0800
	const SY := 0.1330
	# the tube, open at both ends, with a flared back and a padded middle
	b.olive(1.3)
	b.lathe(at(0, TY, -0.420), Vector3.FORWARD, [Vector2(0.0360, 0.030), Vector2(0.0560, 0.0), Vector2(0.0600, 0.0), Vector2(0.0605, 0.010), Vector2(R, 0.085), Vector2(R, 0.150), Vector2(R, 0.760), Vector2(R + 0.0045, 0.764), Vector2(R + 0.0045, 0.790), Vector2(R - 0.0045, 0.790), Vector2(R - 0.0050, 0.600)], 36, 0.0012)
	b.black()
	b.lathe(at(0, TY, 0.180), Vector3.FORWARD, [Vector2(R - 0.0050, 0.0), Vector2(0, 0.001)], 24, 0.0)
	b.steel(1.0)
	for f: float in [-0.262, -0.010, 0.110, 0.232]:
		b.lathe(at(0, TY, f), Vector3.FORWARD, [Vector2(R, 0), Vector2(R + 0.0032, 0), Vector2(R + 0.0032, 0.0150), Vector2(R, 0.0150)], 36, 0.0008)
		b.box(at(0, TY - R - 0.004, f + 0.0075), Vector3(0.0180, 0.0100, 0.0130), 0.0016)
	# heat cover: ribbed, dark tan
	b.tan_poly(0.8)
	var prof := [Vector2(R, 0.0)]
	for i in 9:
		prof.append_array([Vector2(R + 0.0065, 0.001 + i * 0.0118), Vector2(R + 0.0065, 0.0085 + i * 0.0118), Vector2(R + 0.0030, 0.0096 + i * 0.0118), Vector2(R + 0.0030, 0.0112 + i * 0.0118)])
	prof.append(Vector2(R, 0.1080))
	b.lathe(at(0, TY, 0.124), Vector3.FORWARD, prof, 32, 0.0009)
	# markings: a yellow band and an arrow pointing the way out
	b.mat(Color(0.78, 0.62, 0.10), 0.6, 0.0, 0.4, 0.6)
	b.lathe(at(0, TY, 0.300), Vector3.FORWARD, [Vector2(R + 0.0004, 0), Vector2(R + 0.0004, 0.0120)], 36, 0.0)
	for a: float in [2.6, 3.0, 3.4]:
		var nr := Vector3(cos(a), sin(a), 0)
		var u := Vector3(-sin(a), cos(a), 0)
		var c := at(0, TY, 0.270) + nr * (R + 0.0005)
		b.tri(c + Vector3(0, 0, -0.012), c + u * 0.0060 + Vector3(0, 0, 0.004), c - u * 0.0060 + Vector3(0, 0, 0.004), nr, nr, nr)
	# grips
	b.poly()
	b.side([v2(-0.024, 0.004), v2(-0.026, 0.044), v2(0.104, 0.044), v2(0.110, 0.030), v2(0.100, 0.006), v2(0.050, 0.000)], 0.0310, 0.0030, 0.005, 2)
	_grip(b, v2(0.014, 0.006), v2(-0.012, -0.092), 0.0315, 0.0450)
	_guard(b, [v2(0.034, 0.003), v2(0.038, -0.012), v2(0.044, -0.0235), v2(0.056, -0.0265), v2(0.078, -0.0265), v2(0.090, -0.0220), v2(0.095, -0.0100), v2(0.096, 0.008)], 0.0125, 0.0036)
	b.side([v2(0.170, 0.030), v2(0.168, 0.046), v2(0.226, 0.046), v2(0.226, 0.030), v2(0.216, 0.022), v2(0.180, 0.022)], 0.0270, 0.0030, 0.004, 2)
	_grip(b, v2(0.198, 0.026), v2(0.194, -0.074), 0.0310, 0.0370)
	b.steel(1.2)
	b.lathe(at(-0.0160, 0.0220, 0.020), Vector3.LEFT, [Vector2(0.0066, 0), Vector2(0.0066, 0.0030), Vector2(0, 0.0030)], 16, 0.0006)
	b.box(at(-0.0185, 0.0260, 0.026), Vector3(0.0040, 0.0060, 0.0180), 0.0014)
	# shoulder rest
	b.rubber(1.2)
	b.side([v2(-0.200, 0.022), v2(-0.206, 0.052), v2(-0.100, 0.052), v2(-0.104, 0.030), v2(-0.140, 0.016), v2(-0.180, 0.012)], 0.0560, 0.008, 0.008, 3)
	# sight on an arm to the left
	b.steel(1.0)
	b.box(at(-0.0520, 0.1080, 0.064), Vector3(0.0360, 0.0140, 0.0300), 0.0022)
	b.box(at(SX + 0.006, 0.1120, 0.064), Vector3(0.0260, 0.0120, 0.0500), 0.0024)
	var pane := _reflex(b, at(SX, SY, 0.068), 0.0340, 0.0280, 0.050, 0.1150, 2, 0.0028)
	_trigger(k, 0.0640, 0.002, -0.0185)
	# the rocket in the front of the tube
	var r := k.part("Rocket", at(0, TY, 0.370))
	r.olive(1.35)
	r.lathe(at(0, TY, 0.200), Vector3.FORWARD, [Vector2(0, 0), Vector2(0.0180, 0.0), Vector2(0.0190, 0.110), Vector2(0.0340, 0.150), Vector2(0.0365, 0.170), Vector2(0.0365, 0.236), Vector2(0.0345, 0.262), Vector2(0.0270, 0.300), Vector2(0.0165, 0.330), Vector2(0.0085, 0.345)], 30, 0.0010)
	r.mat(Color(0.78, 0.62, 0.10), 0.55, 0.0, 0.3, 0.6)
	r.lathe(at(0, TY, 0.408), Vector3.FORWARD, [Vector2(0.0368, 0), Vector2(0.0368, 0.0100)], 30, 0.0)
	r.steel(1.3)
	r.lathe(at(0, TY, 0.543), Vector3.FORWARD, [Vector2(0.0092, 0), Vector2(0.0092, 0.0100), Vector2(0.0060, 0.0180), Vector2(0, 0.0185)], 16, 0.0008)
	# numbers, a plate with rivets, paint scratched down to the primer, a carrying strap
	const L := Vector3(-1, 0, 0)
	var dice := _dice(17)
	var ink := Color(0.80, 0.68, 0.22)
	var n1 := Vector3(-0.82, 0.572, 0)
	_etch(b, "0417", at(0, TY, -0.150) + n1 * (R + 0.0005), n1, Vector3.BACK, 0.0130, ink)
	_etch(b, "84-2", at(0, TY, 0.060) + n1 * (R + 0.0004), n1, Vector3.BACK, 0.0095, ink)
	b.mat(ink, 0.6, 0.0, 0.4, 0.6)
	b.lathe(at(0, TY, -0.082), Vector3.FORWARD, [Vector2(R + 0.0004, 0), Vector2(R + 0.0004, 0.0050)], 36, 0.0)
	b.olive(1.3)
	for q in 5:
		var a := 1.75 + q * 0.30
		var nr := Vector3(cos(a), sin(a), 0)
		b.scuffs(at(0, TY, 0.050 - q * 0.030) + nr * (R + 0.0003), nr, Vector3(0, 0, 1), 0.042, 0.010, 3, dice, 0.0006)
	var pn := Vector3(-0.985, 0.17, 0)
	var pc := at(0, TY, -0.040) + pn * (R + 0.0002)
	b.at(pc, Basis(pn, Vector3(0.17, 0.985, 0), Vector3(0, 0, -1)))
	b.mat(Color(0.50, 0.50, 0.49), 0.42, 0.8, 0.3, 0.6)
	b.box(Vector3(0.0002, 0, 0), Vector3(0.0016, 0.0200, 0.0420), 0.0005)
	b.mat(Color(0.10, 0.10, 0.10), 0.7, 0.0, 0.0, 0.0)
	b.digits("7 3150 88", Vector3(0.0011, 0.0050, 0), Vector3.RIGHT, Vector3.FORWARD, 0.0036)
	for q in 3:
		b.box(Vector3(0.0011, -0.0010 - q * 0.0030, 0.0020 * q), Vector3(0.0003, 0.0009, 0.0300 - 0.0050 * q), 0.0)
	b.steel(1.5)
	for y: float in [-0.0078, 0.0078]:
		for z: float in [-0.0190, 0.0190]:
			b.screw(Vector3(0.0009, y, z), Vector3.RIGHT, 0.0014, 0.0006, false)
	b.pop()
	b.steel(1.2)
	for f: float in [-0.0025, 0.2395]:
		b.loop(at(-(R + 0.0030) * 0.985, TY + (R + 0.0030) * 0.17, f), pn, Vector3.UP, 0.026, 0.0120, 0.0034)
	b.slotted(at(SX + 0.006, 0.1180, 0.046), Vector3.UP, 0.0034, 0.0010, 0.7)
	b.screw(at(SX + 0.006, 0.1180, 0.082), Vector3.UP, 0.0030, 0.0010)
	b.poly()
	_etch(b, "1  0", at(-0.0155, 0.0350, 0.022), L, Vector3.BACK, 0.0042, Color(0.7, 0.68, 0.62))
	b.groove([at(-0.0155, 0.0105, 0.004), at(-0.0155, 0.0105, 0.096)], L)
	b.scuffs(at(-0.0155, 0.0240, 0.070), L, Vector3(0, 0.3, 1), 0.050, 0.020, 6, dice, 0.0005)
	return {
		"glass": [pane], "muzzle": at(0, TY, 0.372), "sight": at(SX, SY, 0.043), "front": at(SX, SY, 0.093), "eye": 0.170,
		"eject": Vector3.ZERO,
		"hand_r": _on_grip(0.003, -0.038),
		"shape_r": [Hand.shape(at(0, -0.044, 0.002), Vector3(0.0165, 0.060, 0.0230), 0.012, Basis(Vector3.RIGHT, -0.26))],
		"trigger": at(0.001, -0.0095, 0.0645), "beside": at(0.0180, 0.010, 0.086), "guard": [Hand.shape(at(0, 0.02, 0.05), Vector3(0.0158, 0.024, 0.08), 0.002)],
		"thumb_r": _wrap(0.0090, -0.0125, 0.0165, 0.0225),
		"hand_l": hold(at(-0.0170, -0.018, 0.186), Vector3(0.30, 0.06, -1), Vector3(-1.0, 0.0, -0.20), true),
		"shape_l": [Hand.shape(at(0, -0.024, 0.196), Vector3(0.0162, 0.060, 0.0195), 0.012, Basis(Vector3.RIGHT, -0.04))],
		"thumb_l": _wrap(0.197, 0.0010, 0.0158, 0.0185, 1.0),
		"rocket_hand": hold(at(-0.0360, TY - 0.004, 0.404), Vector3(0.10, -0.62, -0.78), Vector3(-1.0, 0.15, -0.15), true),
		"rocket_shape": [Hand.shape(at(0, TY, 0.405), Vector3(0.0365, 0.0365, 0.060), 0.035)],
	}
