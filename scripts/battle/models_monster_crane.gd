extends RefCounted
## The Stacker, a harbour crane that has gone for a walk (models_monster.gd loads this file; see its header for the API). In metres: 18 m
## to the tip of its boom, four legs with a wide steel foot each, a yellow deck between them, a cab like an old radio for a face (four lamps,
## a loudspeaker, a lower lip that flaps when it talks, two striped eyebrows), its cargo on its back.
##   Root > Deck > Neck > Head > (BrowL, BrowR, Jaw);  Deck > Mast > Boom;  Deck > (HatchL, HatchR, Core);
##   Deck > Hip0..3 > Knee0..3 > Foot0..3            legs: 0 front left, 1 front right, 2 back left, 3 back right
## On every foot, on the side that looks to the middle, is a post with a big red button on it. Between the hatches in its belly is its core
## (the only "glow" part: M._post's glow, st.ember).
## Nodes of their own that ride on it: Lamp0..3, Button0..3, Load0, Load1 (what it carries), BoomTip (where the cable begins).
## More in st:
##   lamps [4]   how bright each is              off [4]    a leg that's switched off: stiff, dragged along, and that corner hangs down
##   press [4]   how far each button is in       ready      0..1 the buttons flash
##   core        0..1 the hatches open and the core comes down        fold    0..1 it folds up like a deckchair
##   talk        0..1 it's talking               brow       -1 angry ... 0 ... 1 surprised       droop  0..1 its head hangs
##   boom [yaw, pitch]   where the boom points   load       how many boxes it still has
##   squat       0..1 it goes down on its knees
## Actions: roar (a horn: up it goes, head high), steam (it squats and lets off steam), drop, swing, claw (the beast moves boom and cable).

const M := preload("res://scripts/battle/models_monster.gd")
const K := preload("res://scripts/battle/models_mats.gd")

const SIDES := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
const BONES := [
	["Root", -1, Vector3.ZERO],
	["Deck", 0, Vector3(0, 11.0, 0)],
	["Neck", 1, Vector3(0, 0.5, -3.5)],
	["Head", 2, Vector3(0, 0.5, -1.5)],
	["BrowL", 3, Vector3(-1.0, 1.28, -2.1)],
	["BrowR", 3, Vector3(1.0, 1.28, -2.1)],
	["Jaw", 3, Vector3(0, -0.62, -0.9)],
	["Mast", 1, Vector3(0, 1.0, -0.6)],
	["Boom", 7, Vector3(0, 1.9, 0)],
	["HatchL", 1, Vector3(-1.74, -0.86, 0.1)],
	["HatchR", 1, Vector3(1.74, -0.86, 0.1)],
	["Core", 1, Vector3(0, 0.10, 0.2)],
	["Hip0", 1, Vector3(-2.9, 0, -3.1)],
	["Knee0", 12, Vector3(-2.5, -2.4, -2.4)],
	["Foot0", 13, Vector3(0.6, -7.35, 0.6)],
	["Hip1", 1, Vector3(2.9, 0, -3.1)],
	["Knee1", 15, Vector3(2.5, -2.4, -2.4)],
	["Foot1", 16, Vector3(-0.6, -7.35, 0.6)],
	["Hip2", 1, Vector3(-2.9, 0, 3.1)],
	["Knee2", 18, Vector3(-2.5, -2.4, 2.4)],
	["Foot2", 19, Vector3(0.6, -7.35, -0.6)],
	["Hip3", 1, Vector3(2.9, 0, 3.1)],
	["Knee3", 21, Vector3(2.5, -2.4, 2.4)],
	["Foot3", 22, Vector3(-0.6, -7.35, -0.6)],
]
const YELLOW := Color(0.97, 0.66, 0.05)
const CREAM := Color(0.92, 0.89, 0.78)
const COAL := Color(0.13, 0.14, 0.155)
const STEEL := Color(0.47, 0.49, 0.50)
const WARM := Color(1.0, 0.80, 0.42)
const CORE := Color(1.0, 0.36, 0.05)
const LAMPS := [[-0.66, 0.42, 0.50], [0.66, 0.42, 0.50], [-1.42, 0.74, 0.31], [1.42, 0.74, 0.31]]          # x, y, how big
const BOOM := 10.5                  # how long the boom is


# ================================================================= pieces
## A beam from p to q, w wide (across, along `side`) and h thick, with its edges taken off.
static func _beam(b: M.SB, p: Vector3, q: Vector3, w: float, h: float, side: Vector3, cut := 0.08) -> void:
	var y := (q - p).normalized()
	var z := side.cross(y).normalized()
	var x := y.cross(z).normalized()
	b.push(Transform3D(Basis(x, y, z), (p + q) * 0.5))
	b.bbox(Vector3.ZERO, Vector3(w, p.distance_to(q), h), cut)
	b.pop()


static func _steel(b: M.SB, c: Color, rough := 0.42, wear := 0.5) -> void:
	b.use("steel")
	b.raw(c, rough)
	b.m1 = 0.0
	b.m2 = wear


static func _stripes(b: M.SB, wear := 0.5) -> void:
	_steel(b, YELLOW, 0.45, wear)
	b.m1 = 1.0


## A pushed-out bolt head.
static func _bolt(b: M.SB, p: Vector3, d: Vector3, r := 0.07) -> void:
	b.cyl(p, p + d * r * 0.8, r, 6, true, r * 0.85, true)


## A piston: the thick half in the dark, the thin one bright.
static func _piston(b: M.SB, p: Vector3, q: Vector3, r: float) -> void:
	_steel(b, COAL, 0.4, 0.2)
	b.cyl(p, p.lerp(q, 0.58), r, 12)
	_steel(b, Color(0.72, 0.74, 0.76), 0.18, 0.0)
	b.cyl(p.lerp(q, 0.5), q, r * 0.58, 10)


## What looks like a round thing made with a lathe: a joint, a wheel.
static func _drum(b: M.SB, p: Vector3, q: Vector3, r: float, segs := 18) -> void:
	var L := p.distance_to(q)
	var c := minf(0.1, r * 0.2)
	b.lathe_on(p, q - p, PackedVector2Array([Vector2(0, 0), Vector2(r - c, 0), Vector2(r, c), Vector2(r, L - c), Vector2(r - c, L), Vector2(0, L)]), segs, true, 30.0)


static func _glow_node(root: Node3D, nm: String, bone: int, rest: Vector3, xf: Transform3D, col: Color, prof: PackedVector2Array) -> void:
	var b := M.SB.new()
	b.use("glow")
	b.raw(col, 0.25)
	b.lathe(prof, 20, true, 60.0)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit(nm.to_lower())
	M.dress_mesh(mi, "crane", false)
	M.attach(root, mi, bone, rest, xf)


## A shipping container without a name, 6.1 m long (along x), its foot at p: ribbed sides, doors at one end.
static func box_at(b: M.SB, p: Vector3, c: Color) -> void:
	_steel(b, c, 0.5, 0.7)
	b.bbox(p + Vector3(0, 1.3, 0), Vector3(5.96, 2.44, 2.30), 0.04)
	_steel(b, c.darkened(0.18), 0.5, 0.7)
	for y: float in [0.09, 2.51]:
		b.box(p + Vector3(0, y, 0), Vector3(6.1, 0.18, 2.44))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(p + Vector3(sx * 2.96, 1.3, sz * 1.13), Vector3(0.18, 2.6, 0.18))
	_steel(b, c.lightened(0.05), 0.5, 0.7)
	for sz: float in [-1.0, 1.0]:
		for i in 17:
			b.box(p + Vector3(-2.72 + i * 0.34, 1.3, sz * 1.155), Vector3(0.17, 2.2, 0.06))
	_steel(b, STEEL, 0.35, 0.3)
	for z: float in [-0.75, -0.3, 0.3, 0.75]:
		b.box(p + Vector3(3.02, 1.3, z), Vector3(0.05, 2.3, 0.05))


# ================================================================= the model
static func build_tree() -> Node3D:
	var root := Node3D.new()
	root.name = "crane"
	var bones := M.bones(BONES)
	var g := M.gpos(bones)
	var bi := M.bidx(bones)
	var b := M.SB.new()
	b.skinned = true
	b.dirt = 0.0
	# ---- the deck: a frame of thick beams, two engine houses on it, a walkway round it
	b.rigid(bi["Deck"])
	var D: Vector3 = g["Deck"]
	_steel(b, YELLOW, 0.42, 0.6)
	for sx: float in [-1.0, 1.0]:
		b.bbox(D + Vector3(sx * 2.35, 0.1, 0.1), Vector3(1.1, 1.7, 8.2), 0.14)
	for z: float in [-3.4, 3.6]:
		b.bbox(D + Vector3(0, 0.1, z), Vector3(5.7, 1.62, 1.15), 0.14)
	_steel(b, COAL, 0.6, 0.3)
	b.bbox(D + Vector3(0, 0.35, 0.1), Vector3(3.9, 0.7, 6.2), 0.05)
	_steel(b, Color(0.20, 0.21, 0.22), 0.7, 0.3)
	b.box(D + Vector3(0, 0.98, 0.1), Vector3(5.5, 0.10, 8.0))
	_stripes(b)
	for sx: float in [-1.0, 1.0]:
		b.box(D + Vector3(sx * 2.93, -0.46, 0.1), Vector3(0.05, 0.46, 7.7))
	b.box(D + Vector3(0, -0.46, 4.2), Vector3(5.2, 0.46, 0.05))
	_steel(b, COAL, 0.35, 0.2)
	for sx: float in [-1.0, 1.0]:
		for i in 8:
			_bolt(b, D + Vector3(sx * 2.90, 0.62, -3.3 + i * 0.98), Vector3(sx, 0, 0), 0.075)
	for sx: float in [-1.0, 1.0]:                                      # engine houses, with slots to breathe through
		_steel(b, YELLOW.darkened(0.12), 0.45, 0.6)
		b.bbox(D + Vector3(sx * 2.0, 1.62, -0.4), Vector3(1.35, 1.25, 2.7), 0.12)
		_steel(b, COAL, 0.5, 0.2)
		for i in 5:
			b.box(D + Vector3(sx * 2.69, 1.35 + i * 0.17, -0.4), Vector3(0.05, 0.07, 1.9))
		_steel(b, STEEL, 0.3, 0.3)                                      # exhausts
		b.cyl(D + Vector3(sx * 2.0, 2.2, 0.55), D + Vector3(sx * 2.0, 4.3, 0.55), 0.19, 12)
		b.cyl(D + Vector3(sx * 2.0, 2.6, 0.55), D + Vector3(sx * 2.0, 3.5, 0.55), 0.29, 12)
		b.push(Transform3D(Basis(Vector3.RIGHT, -0.7), D + Vector3(sx * 2.0, 4.3, 0.55)))
		b.cyl(Vector3(0, -0.05, 0), Vector3(0, 0.45, 0), 0.2, 12)
		b.pop()
	_steel(b, YELLOW, 0.4, 0.2)                                        # a railing
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			b.cyl(D + Vector3(sx * 2.72, 1.0, -3.6 + i * 1.5), D + Vector3(sx * 2.72, 1.85, -3.6 + i * 1.5), 0.035, 6)
		b.cyl(D + Vector3(sx * 2.72, 1.85, -3.6), D + Vector3(sx * 2.72, 1.85, 3.9), 0.04, 6)
		b.cyl(D + Vector3(sx * 2.72, 1.45, -3.6), D + Vector3(sx * 2.72, 1.45, 3.9), 0.03, 6)
	_steel(b, COAL, 0.5, 0.2)                                          # the rack for its cargo
	for x: float in [-2.2, 2.2]:
		b.box(D + Vector3(x, 1.1, 2.65), Vector3(0.24, 0.22, 2.7))
		b.box(D + Vector3(x, 2.4, 4.02), Vector3(0.2, 2.8, 0.16))
	_steel(b, STEEL, 0.35, 0.3)                                        # pipes and cables under it
	for x: float in [-2.75, -2.55, 2.6]:
		b.cyl(D + Vector3(x, -0.72, -3.1), D + Vector3(x, -0.72, 3.3), 0.09, 8)
	# ---- the hatches in its belly and the core behind them
	for side: String in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		b.rigid(bi["Hatch" + side])
		var H: Vector3 = g["Hatch" + side]
		_stripes(b, 0.3)
		b.bbox(H + Vector3(-sx * 0.86, 0.0, 0), Vector3(1.70, 0.12, 5.7), 0.03)
		_steel(b, COAL, 0.4, 0.2)
		b.cyl(H + Vector3(0, 0.05, -2.8), H + Vector3(0, 0.05, 2.8), 0.12, 8)
	b.rigid(bi["Core"])
	var C: Vector3 = g["Core"]
	_steel(b, Color(0.72, 0.74, 0.76), 0.2, 0.0)
	b.cyl(C + Vector3(0, 0.3, 0), C + Vector3(0, 3.6, 0), 0.24, 12)
	_steel(b, COAL, 0.4, 0.1)
	_drum(b, C + Vector3(0, 0.62, 0), C + Vector3(0, 0.98, 0), 0.62)
	for i in 4:                                                         # a cage of four ribs round it
		var a := TAU * i / 4.0 + PI * 0.25
		var o := Vector3(cos(a), 0, sin(a))
		M.tube(b, PackedVector3Array([C + o * 0.45 + Vector3(0, 0.8, 0), C + o * 0.98, C + o * 0.80 + Vector3(0, -0.72, 0), C + o * 0.1 + Vector3(0, -1.06, 0)]),
			PackedVector3Array([Vector3(0.08, 0.08, 0.08), Vector3(0.08, 0.08, 0.08), Vector3(0.08, 0.08, 0.08), Vector3(0.08, 0.08, 0.08)]), o.rotated(Vector3.UP, PI * 0.5), 8, 3)
	b.use("glow")
	b.rigid(bi["Core"])
	b.raw(CORE, 0.3)
	b.m1 = 0.0
	b.m2 = 0.0
	b.sphere(C, 0.80, 20, 12)
	b.raw(Color(1.0, 0.62, 0.14), 0.3)
	for i in 6:
		var a := TAU * i / 6.0
		b.sphere(C + Vector3(cos(a) * 0.62, 0.1 * (i % 2), sin(a) * 0.62), 0.25, 10, 6)
	# ---- mast and boom
	b.rigid(bi["Mast"])
	var T: Vector3 = g["Mast"]
	_steel(b, COAL, 0.4, 0.3)
	_drum(b, T, T + Vector3(0, 0.42, 0), 1.05, 22)
	_steel(b, YELLOW, 0.42, 0.5)
	for sx: float in [-1.0, 1.0]:
		_beam(b, T + Vector3(sx * 0.72, 0.35, 0.5), T + Vector3(sx * 0.62, 2.25, 0), 0.24, 0.62, Vector3.RIGHT)
		_beam(b, T + Vector3(sx * 0.72, 0.35, -0.6), T + Vector3(sx * 0.62, 1.95, -0.05), 0.2, 0.34, Vector3.RIGHT)
	b.rigid(bi["Boom"])
	var B: Vector3 = g["Boom"]
	_steel(b, COAL, 0.4, 0.3)
	b.cyl(B + Vector3(-0.85, 0, 0), B + Vector3(0.85, 0, 0), 0.24, 14)
	_steel(b, YELLOW, 0.42, 0.5)
	b.bbox(B + Vector3(0, 0.1, -0.5), Vector3(0.95, 0.95, 1.9), 0.1)
	var at_ := func(k: float, sx: float, sy: float) -> Vector3:         # the four long bars get closer together towards the tip
		var w := lerpf(0.46, 0.20, k)
		return B + Vector3(sx * w, 0.1 + sy * w, lerpf(-1.3, -BOOM + 0.5, k))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			b.cyl(at_.call(0.0, sx, sy), at_.call(1.0, sx, sy), 0.075, 8)
	_steel(b, YELLOW.darkened(0.15), 0.42, 0.5)
	var bays := 8
	for i in bays:
		var k0 := float(i) / bays
		var k1 := float(i + 1) / bays
		var s := 1.0 if i % 2 == 0 else -1.0
		for q: float in [-1.0, 1.0]:
			b.cyl(at_.call(k0, q, s), at_.call(k1, q, -s), 0.04, 6)
			b.cyl(at_.call(k0, s, q), at_.call(k1, -s, q), 0.04, 6)
	_stripes(b, 0.2)
	b.bbox(B + Vector3(0, 0.1, -BOOM + 0.25), Vector3(0.62, 0.62, 0.8), 0.08)
	_steel(b, COAL, 0.35, 0.2)                                         # the wheel the cable runs over
	_drum(b, B + Vector3(-0.12, -0.12, -BOOM), B + Vector3(0.12, -0.12, -BOOM), 0.36)
	b.bbox(B + Vector3(0, 0.1, 1.1), Vector3(1.15, 1.0, 1.3), 0.12)     # a weight behind, and a piston that lifts it
	# ---- neck and head
	b.rigid(bi["Neck"])
	var N: Vector3 = g["Neck"]
	_steel(b, COAL, 0.45, 0.2)
	_drum(b, N + Vector3(-0.95, 0, 0), N + Vector3(0.95, 0, 0), 0.55)
	for sx: float in [-1.0, 1.0]:
		_beam(b, N + Vector3(sx * 0.55, 0, 0), N + Vector3(sx * 0.55, 0.45, -1.4), 0.3, 0.42, Vector3.RIGHT)
		_piston(b, N + Vector3(sx * 0.2, -0.35, 0.1), N + Vector3(sx * 0.2, 0.0, -1.3), 0.14)
	b.rigid(bi["Head"])
	var H: Vector3 = g["Head"]
	_steel(b, YELLOW, 0.40, 0.5)
	b.bbox(H + Vector3(0, 0.25, -0.75), Vector3(3.95, 2.35, 2.3), 0.34)
	_steel(b, YELLOW.darkened(0.12), 0.42, 0.4)
	b.bbox(H + Vector3(0, 1.45, -0.55), Vector3(3.0, 0.24, 1.7), 0.1)
	_steel(b, CREAM, 0.35, 0.35)                                       # the face: a plate like the front of an old radio
	b.bbox(H + Vector3(0, 0.30, -1.93), Vector3(3.55, 1.95, 0.22), 0.09)
	_steel(b, COAL, 0.5, 0.1)
	b.bbox(H + Vector3(0, -0.36, -2.03), Vector3(1.9, 0.52, 0.12), 0.05)
	_steel(b, CREAM.darkened(0.1), 0.35, 0.1)                          # the loudspeaker it talks through
	for i in 8:
		b.box(H + Vector3(-0.77 + i * 0.22, -0.36, -2.10), Vector3(0.07, 0.46, 0.06))
	for l: Array in LAMPS:
		var p := H + Vector3(l[0], l[1], -2.0)
		var r: float = l[2]
		_steel(b, COAL, 0.3, 0.1)
		b.lathe_on(p, Vector3(0, 0, -1), PackedVector2Array([Vector2(0, 0), Vector2(r * 1.24, 0), Vector2(r * 1.24, 0.24), Vector2(r * 1.02, 0.30), Vector2(r * 1.0, 0.10), Vector2(0, 0.10)]), 22, true, 30.0)
	for sx: float in [-1.0, 1.0]:                                      # a horn on each side, for ears
		_steel(b, STEEL, 0.3, 0.2)
		b.lathe_on(H + Vector3(sx * 1.95, 0.75, -0.75), Vector3(sx, 0.25, -0.15), PackedVector2Array([Vector2(0, 0), Vector2(0.17, 0), Vector2(0.18, 0.35), Vector2(0.30, 0.62), Vector2(0.62, 0.92), Vector2(0.56, 0.94), Vector2(0.24, 0.62), Vector2(0, 0.5)]), 18, true, 40.0)
	_steel(b, COAL, 0.4, 0.1)
	b.cyl(H + Vector3(0, 1.5, -0.6), H + Vector3(0, 1.72, -0.6), 0.36, 14)
	b.raw(Color(1.0, 0.50, 0.04), 0.2, 0.0, 0.35)                      # an orange lamp on its head
	b.m2 = 0.0
	b.sphere(H + Vector3(0, 1.80, -0.6), 0.30, 14, 8, Vector3(1, 1.15, 1))
	for side: String in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		b.rigid(bi["Brow" + side])
		var W: Vector3 = g["Brow" + side]
		_stripes(b, 0.2)
		b.bbox(W + Vector3(sx * 0.02, 0, -0.18), Vector3(1.75, 0.27, 0.62), 0.07)
		_steel(b, COAL, 0.4, 0.1)
		b.cyl(W + Vector3(-sx * 0.2, 0, 0.2), W + Vector3(-sx * 0.2, 0, -0.3), 0.12, 10)
	b.rigid(bi["Jaw"])
	var J: Vector3 = g["Jaw"]
	_steel(b, YELLOW, 0.42, 0.5)
	b.bbox(J + Vector3(0, -0.28, -0.72), Vector3(2.7, 0.42, 1.2), 0.13)
	_stripes(b, 0.3)
	b.bbox(J + Vector3(0, -0.28, -1.36), Vector3(2.5, 0.30, 0.10), 0.04)
	_steel(b, COAL, 0.4, 0.1)
	for sx: float in [-1.0, 1.0]:
		b.box(J + Vector3(sx * 1.25, -0.12, -0.3), Vector3(0.16, 0.24, 0.9))
	# ---- legs
	for i in 4:
		var s: Vector2 = SIDES[i]
		var hip: Vector3 = g["Hip%d" % i]
		var knee: Vector3 = g["Knee%d" % i]
		var foot: Vector3 = g["Foot%d" % i]
		var out := Vector3(s.x, 0, s.y).normalized()
		var across := Vector3(-out.z, 0, out.x)
		b.rigid(bi["Deck"])
		_steel(b, COAL, 0.4, 0.3)
		_drum(b, hip - across * 0.72 + Vector3(0, 0.05, 0), hip + across * 0.72 + Vector3(0, 0.05, 0), 0.82, 20)
		b.rigid(bi["Hip%d" % i])
		_steel(b, YELLOW, 0.42, 0.7)
		_beam(b, hip, knee, 0.95, 1.05, across, 0.14)
		_steel(b, COAL, 0.4, 0.3)
		for q: float in [-1.0, 1.0]:
			_drum(b, hip + across * q * 0.50, hip + across * q * 0.86, 0.66, 18)
		var along := (knee - hip).normalized()
		var over := across.cross(along).normalized()
		if over.y < 0.0:
			over = -over
		_piston(b, hip + along * 0.5 + over * 0.78, knee - along * 0.35 + over * 0.70, 0.17)
		b.rigid(bi["Knee%d" % i])
		_steel(b, COAL, 0.4, 0.3)
		_drum(b, knee - across * 0.78, knee + across * 0.78, 0.74, 20)
		_steel(b, YELLOW, 0.4, 0.4)
		for q: float in [-1.0, 1.0]:
			_drum(b, knee + across * q * 0.74, knee + across * q * 0.90, 0.44, 16)
		var shin := (foot - knee).normalized()
		_steel(b, YELLOW, 0.42, 0.7)
		_beam(b, knee + shin * 0.4, knee + shin * 3.7, 0.86, 0.92, across, 0.13)
		_steel(b, COAL, 0.42, 0.5)
		_beam(b, knee + shin * 3.4, foot + Vector3(0, 0.1, 0), 0.62, 0.66, across, 0.1)
		_stripes(b, 0.7)
		_beam(b, knee + shin * 3.5, knee + shin * 4.15, 0.98, 1.02, across, 0.10)
		for q: float in [-1.0, 1.0]:
			_piston(b, knee + shin * 1.5 + across * q * 0.62, foot - shin * 0.4 + across * q * 0.46, 0.13)
		# the foot: a wide steel plate, stripes round its edge, four claws, and holes the steam comes out of
		b.rigid(bi["Foot%d" % i])
		_steel(b, COAL, 0.45, 0.6)
		b.sphere(foot, 0.52, 14, 8)
		b.lathe_on(Vector3(foot.x, 0.05, foot.z), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(1.25, 0), Vector2(1.32, 0.12), Vector2(1.32, 0.42), Vector2(1.05, 0.62), Vector2(0.55, 1.05), Vector2(0, 1.10)]), 24, true, 30.0)
		_stripes(b, 0.8)
		b.lathe_on(Vector3(foot.x, 0.17, foot.z), Vector3.UP, PackedVector2Array([Vector2(1.34, 0), Vector2(1.35, 0.24)]), 24, true, 30.0)
		_steel(b, STEEL, 0.35, 0.7)
		for k in 4:
			var d := out.rotated(Vector3.UP, PI * 0.5 * k + PI * 0.25)
			_beam(b, Vector3(foot.x, 0.42, foot.z) + d * 1.0, Vector3(foot.x, 0.16, foot.z) + d * 1.85, 0.42, 0.26, d.rotated(Vector3.UP, PI * 0.5), 0.06)
		# and the post with the button
		var P := Vector3(foot.x, 0, foot.z) - out * 1.55
		_steel(b, COAL, 0.4, 0.3)
		_beam(b, P + Vector3(0, 0.05, 0) + out * 0.35, P + Vector3(0, 0.75, 0) + out * 0.1, 0.55, 0.45, across, 0.06)
		b.push(Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), P + Vector3(0, 1.32, 0)))
		_stripes(b, 0.2)
		b.bbox(Vector3(0, 0, 0), Vector3(1.18, 1.18, 0.42), 0.06)
		_steel(b, CREAM, 0.35, 0.2)
		for sz: float in [-1.0, 1.0]:
			b.bbox(Vector3(0, 0, sz * 0.215), Vector3(0.94, 0.94, 0.05), 0.02)
		b.pop()
	# the skin of it all
	var sk := M.skin_mesh(root, "crane", b, bones)
	sk.name = "Skeleton"
	# ---- what rides on it
	for i in 4:
		var l: Array = LAMPS[i]
		var r: float = l[2]
		_glow_node(root, "Lamp%d" % i, bi["Head"], H, Transform3D(K.MB.basis_y(Vector3(0, 0, -1)), H + Vector3(l[0], l[1], -2.08)), WARM,
			PackedVector2Array([Vector2(0, 0), Vector2(r, 0), Vector2(r * 0.94, 0.06), Vector2(r * 0.70, 0.13), Vector2(r * 0.35, 0.17), Vector2(0, 0.18)]))
		var s: Vector2 = SIDES[i]
		var out := Vector3(s.x, 0, s.y).normalized()
		var F: Vector3 = g["Foot%d" % i]
		_glow_node(root, "Button%d" % i, bi["Foot%d" % i], F, Transform3D(K.MB.basis_y(-out), Vector3(F.x, 1.32, F.z) - out * 1.79), Color(1.0, 0.03, 0.02),
			PackedVector2Array([Vector2(0, 0), Vector2(0.24, 0), Vector2(0.24, 0.14), Vector2(0.38, 0.14), Vector2(0.40, 0.22), Vector2(0.33, 0.31), Vector2(0.16, 0.36), Vector2(0, 0.37)]))
		M.hit(root, "Lamp%d" % i, bi["Head"], H, H + Vector3(l[0], l[1], -2.0), H + Vector3(l[0], l[1], -2.0), r + 0.26, true)
	for i in 2:
		var lb := M.SB.new()
		box_at(lb, Vector3.ZERO, [Color(0.05, 0.42, 0.62), Color(0.16, 0.50, 0.26)][i])
		var mi := MeshInstance3D.new()
		mi.name = "Load%d" % i
		mi.mesh = lb.commit("load%d" % i)
		M.dress_mesh(mi, "crane", false)
		M.attach(root, mi, bi["Deck"], D, Transform3D(Basis(), D + Vector3(0, 1.22 + 2.62 * i, 2.65)))
	M.mark(root, "CamTarget", bi["Deck"], D, D + Vector3(0, 0.3, -1.5))
	M.mark(root, "Mouth", bi["Head"], H, H + Vector3(0, -0.36, -2.2))
	M.mark(root, "BoomTip", bi["Boom"], B, B + Vector3(0, -0.45, -BOOM))
	M.mark(root, "Pipe0", bi["Deck"], D, D + Vector3(-2.0, 4.8, 0.85))
	M.mark(root, "Pipe1", bi["Deck"], D, D + Vector3(2.0, 4.8, 0.85))
	M.hit(root, "Core", bi["Core"], C, C, C, 1.02, true)
	M.hit(root, "Deck", bi["Deck"], D, D + Vector3(0, 0.6, -1.6), D + Vector3(0, 0.6, 2.4), 2.1)
	M.hit(root, "Head", bi["Head"], H, H + Vector3(-0.75, 0.2, -0.55), H + Vector3(0.75, 0.2, -0.55), 1.36)
	for i in 4:
		var hip: Vector3 = g["Hip%d" % i]
		var knee: Vector3 = g["Knee%d" % i]
		var foot: Vector3 = g["Foot%d" % i]
		var s: Vector2 = SIDES[i]
		var out := Vector3(s.x, 0, s.y).normalized()
		M.hit(root, "Upper%d" % i, bi["Hip%d" % i], hip, hip, knee, 0.62)
		M.hit(root, "Shin%d" % i, bi["Knee%d" % i], knee, knee, foot + Vector3(0, 0.3, 0), 0.52)
		M.hit(root, "Foot%d" % i, bi["Foot%d" % i], foot, Vector3(foot.x, 0.55, foot.z), Vector3(foot.x, 0.55, foot.z), 1.25)
		M.hit(root, "Post%d" % i, bi["Foot%d" % i], foot, Vector3(foot.x, 0.55, foot.z) - out * 1.5, Vector3(foot.x, 1.45, foot.z) - out * 1.5, 0.50)
	return root


# ---------------------------------------------------------------- its claw (a node of its own: it hangs from a cable and goes where it likes)
## Hub, and four fingers that open and close: claw.get_node("Finger0..3").rotation is theirs (spread() does it).
static func make_claw() -> Node3D:
	var n := Node3D.new()
	n.name = "Claw"
	var b := M.SB.new()
	_steel(b, COAL, 0.4, 0.3)
	b.lathe(PackedVector2Array([Vector2(0, -0.35), Vector2(0.45, -0.35), Vector2(0.62, -0.05), Vector2(0.55, 0.25), Vector2(0.22, 0.45), Vector2(0.16, 0.75), Vector2(0, 0.78)]), 18, true, 30.0)
	_stripes(b, 0.3)
	b.lathe(PackedVector2Array([Vector2(0.66, -0.16), Vector2(0.70, -0.12), Vector2(0.70, 0.12), Vector2(0.62, 0.16)]), 20, true, 30.0)
	_steel(b, STEEL, 0.3, 0.2)
	b.lathe_on(Vector3(-0.07, 0.95, 0), Vector3.RIGHT, PackedVector2Array([Vector2(0.12, 0), Vector2(0.22, 0), Vector2(0.22, 0.14), Vector2(0.12, 0.14)]), 14)
	var m := MeshInstance3D.new()
	m.mesh = b.commit("claw")
	M.dress_mesh(m, "crane", false)
	n.add_child(m)
	b = M.SB.new()
	_steel(b, YELLOW, 0.4, 0.5)
	var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.75, 0.05, 0), Vector3(1.32, -0.55, 0), Vector3(1.38, -1.35, 0), Vector3(0.95, -2.0, 0)])
	M.tube(b, pts, PackedVector3Array([Vector3(0.20, 0.16, 0.16), Vector3(0.20, 0.17, 0.17), Vector3(0.18, 0.16, 0.16), Vector3(0.15, 0.13, 0.13), Vector3(0.08, 0.06, 0.06)]), Vector3.BACK, 10, 3, 4.0)
	_steel(b, COAL, 0.35, 0.4)
	M.cone(b, Vector3(1.02, -1.92, 0), Vector3(0.45, -2.45, 0), 0.17, 8, 0.02)
	b.cyl(Vector3(0.75, 0.05, -0.24), Vector3(0.75, 0.05, 0.24), 0.17, 10)
	var f := b.commit("finger")
	for i in 4:
		var turn := Node3D.new()
		turn.name = "Turn%d" % i
		turn.rotation.y = TAU * i / 4.0 + PI * 0.25
		n.add_child(turn)
		var g := MeshInstance3D.new()
		g.name = "Finger"
		g.mesh = f
		g.position = Vector3(0.45, -0.1, 0)
		M.dress_mesh(g, "crane", false)
		turn.add_child(g)
	spread(n, 0.5)
	return n


## 0 = shut, 1 = wide open.
static func spread(claw: Node3D, k: float) -> void:
	for i in 4:
		(claw.get_node("Turn%d/Finger" % i) as Node3D).rotation.z = lerpf(-0.42, 0.62, k)


# ================================================================= animation
static func bind(a: Dictionary) -> void:
	a["open_acts"] = []
	a["body"] = [["Root", "root", "rootr"], ["Deck", "deck", "deckr"], ["Neck", "", "neck"], ["Head", "", "head"], ["Mast", "", "mast"], ["Boom", "", "boom"], ["BrowL", "browl", "browlr"], ["BrowR", "browr", "browrr"],
		["HatchL", "", "hatchl"], ["HatchR", "", "hatchr"], ["Core", "core", "corer"]]
	a["limbs"] = []
	for i in 4:
		var s: Vector2 = SIDES[i]
		a["limbs"].append(M.limb(a, "Hip%d" % i, "Knee%d" % i, "Foot%d" % i, "f%d" % i, "k%d" % i, "t%d" % i, Vector3(s.x, 0.35, s.y), true))
	var spots := {}
	for e: Array in a["att"]:
		var nm := str((e[0] as Node).name)
		if nm.begins_with("Button") or nm.begins_with("Lamp") or nm.begins_with("Load"):
			spots[nm] = [e, e[2]]
	a["spots"] = spots
	a["lphase"] = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	a["lph"] = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	a["mast_y"] = 0.0
	a["mast_p"] = 0.25


static func _neutral(i: int) -> Vector3:
	var s: Vector2 = SIDES[i]
	return Vector3(s.x * 4.8, 1.25, s.y * 4.9)


static func _stand() -> Dictionary:
	var P := {"root": Vector3.ZERO, "rootr": Vector3.ZERO, "deck": Vector3(0, 11.0, 0), "deckr": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "mast": Vector3.ZERO, "boom": Vector3(0.25, 0, 0),
		"browl": Vector3(-1.0, 1.28, -2.1), "browr": Vector3(1.0, 1.28, -2.1), "browlr": Vector3.ZERO, "browrr": Vector3.ZERO, "hatchl": Vector3.ZERO, "hatchr": Vector3.ZERO, "core": Vector3(0, 0.10, 0.2), "corer": Vector3.ZERO, "jaw": 0.0}
	for i in 4:
		var s: Vector2 = SIDES[i]
		P["f%d" % i] = _neutral(i)
		P["k%d" % i] = Vector3(s.x, 0.35, s.y)
		P["t%d" % i] = 0.0
	return P


static func _arr(st: Dictionary, k: String, fallback: float) -> Array:
	return st.get(k, [fallback, fallback, fallback, fallback])


static func pose(a: Dictionary, c: Dictionary, dt: float, ev: Array) -> void:
	var st: Dictionary = c["st"]
	var clock: float = c["clock"]
	var off := _arr(st, "off", 0.0)
	var P := _stand()
	# ---- walking: like a horse at a walk, one leg after the other; a leg that's off is dragged along
	var spd := absf(float(c["speed"]))
	a["mv"] = move_toward(a["mv"], clampf(maxf(spd, absf(float(c["turn"])) * 3.0) / 1.2, 0.0, 1.0), dt * 2.2)
	var mv: float = a["mv"]
	var f := clampf(spd / 5.2, 0.34, 1.05)
	var S := spd / f
	var duty := 0.70
	var lp := M.walk(a, c, dt, f * (0.55 + 0.45 * mv), [0.0, 0.5, 0.75, 0.25], ev)
	var sink := 0.0
	var tilt := Vector2.ZERO
	for i in 4:
		var s: Vector2 = SIDES[i]
		var dead: float = off[i]
		var n := _neutral(i)
		var live := M.gait(n, lp[i], duty, S, 1.9 * mv)
		var drag := n + Vector3(s.x * 0.9, -0.05, s.y * 0.5 + 0.9 * mv + 0.12 * sin(TAU * lp[0]) * mv)
		P["f%d" % i] = live.lerp(drag, dead)
		P["t%d" % i] = lerpf(-0.12 * sin(PI * clampf((lp[i] - duty) / (1.0 - duty), 0.0, 1.0)) * mv, 0.10 * s.y, dead)
		sink += dead
		tilt += s * dead
	var ph: float = a["ph"]
	var limp := minf(1.0, sink) * mv
	var deck := Vector3(0.22 * sin(TAU * ph) * mv, 11.0 - 0.18 * mv + 0.13 * sin(TAU * 2.0 * ph) * mv + 0.05 * sin(clock * 1.7) - 0.85 * sink - 0.35 * limp * absf(sin(TAU * ph)), 0.0)
	var deckr := Vector3(-0.055 * tilt.y + 0.015 * sin(TAU * 2.0 * ph) * mv, 0.0, -0.055 * tilt.x + 0.022 * sin(TAU * ph) * mv)
	# (its corner over a dead leg hangs: x turns the back down, z the left)
	var neck := Vector3(0.03 * sin(clock * 0.9), 0.0, 0.0) - deckr * 0.7
	var head := Vector3(0.02 * sin(clock * 1.3), 0.05 * sin(clock * 0.5) * (1.0 - mv), 0.03 * sin(clock * 0.7))
	var brow := float(st.get("brow", -0.35))
	var jaw := 0.05
	# ---- what it does
	var act: String = c["act"]
	var t: float = c["t"]
	var w: float = c["wind"]
	var L: float = c["len"]
	var aw: float = c["aw"]
	var squat := float(st.get("squat", 0.0))
	match act:
		"roar":
			var up := smoothstep(0.0, w * 0.8, t) * (1.0 - smoothstep(L - 0.7, L, t))
			var blow := smoothstep(w * 0.9, w * 1.1, t) * (1.0 - smoothstep(L - 0.8, L - 0.2, t))
			deck += Vector3(0, 0.55, 0.5) * up
			neck.x += 0.42 * up
			head.x += 0.16 * up + 0.03 * sin(t * 41.0) * blow
			jaw += 0.55 * blow
			brow = lerpf(brow, -0.9, up)
		"steam":
			var down := smoothstep(0.0, w * 0.85, t) * (1.0 - smoothstep(L - 0.6, L, t))
			squat = maxf(squat, down)
			deck += Vector3(sin(t * 37.0), 0, sin(t * 31.0)) * 0.05 * down
			head.x -= 0.25 * down
		"drop", "swing", "claw":
			var lean := aw * 0.5
			deck.y -= 0.3 * lean
			head.x -= 0.12 * lean
	deck.y -= 2.6 * squat
	# ---- its belly
	var core := float(st.get("core", 0.0))
	var open := smoothstep(0.0, 0.55, core)
	P["hatchl"] = Vector3(0, 0, -1.75 * open)
	P["hatchr"] = Vector3(0, 0, 1.75 * open)
	var hang := smoothstep(0.35, 1.0, core)
	P["core"] = Vector3(0.10 * sin(clock * 2.1) * hang, 0.10 - 2.95 * hang, 0.2 + 0.08 * sin(clock * 1.7) * hang)
	P["corer"] = Vector3(0, clock * 0.8, 0)
	# ---- its head hangs; it looks at you; it talks
	var droop := float(st.get("droop", 0.0))
	neck.x -= 0.55 * droop
	head.x -= 0.42 * droop
	neck.y += float(c["ly"]) * 0.45 * (1.0 - droop)
	head.y += float(c["ly"]) * 0.55 * (1.0 - droop)
	head.x += float(c["lp"]) * 0.9 * (1.0 - droop)
	var blind := float(st.get("blind", 0.0))
	if blind > 0.0:                                                   # it can't see: it feels about with its nose
		neck.y += 0.55 * sin(clock * 1.9) * blind
		head.y += 0.35 * sin(clock * 3.1 + 1.0) * blind
		head.z += 0.22 * sin(clock * 2.3) * blind
		brow = lerpf(brow, 1.0, blind)
	var talk := float(st.get("talk", 0.0))
	if talk > 0.0:
		jaw += talk * (0.16 + 0.22 * absf(sin(clock * 11.0)) * (0.5 + 0.5 * sin(clock * 3.7)))
		head.x += 0.03 * sin(clock * 11.0) * talk
	var fl: float = c["flinch"]
	head += Vector3(-0.12, 0.10, 0.12) * fl
	deck += Vector3(0.06, -0.06, 0.08) * fl
	# ---- boom
	var bm: Array = st.get("boom", [0.0, 0.25])
	P["mast"] = Vector3(0, float(bm[0]), 0)
	P["boom"] = Vector3(float(bm[1]) - deckr.x, 0, 0)
	# ---- like a deckchair
	var fold := float(st.get("fold", 0.0))
	if fold > 0.0:
		var e := smoothstep(0.0, 1.0, fold)
		deck = deck.lerp(Vector3(0, 2.15, 0), e)
		deckr = deckr.lerp(Vector3.ZERO, e)
		for i in 4:
			var s: Vector2 = SIDES[i]
			P["f%d" % i] = (P["f%d" % i] as Vector3).lerp(Vector3(s.x * 4.4, 1.25, s.y * 6.6), e)
			P["k%d" % i] = (P["k%d" % i] as Vector3).lerp(Vector3(s.x * 0.45, 1.0, s.y * 0.1), e)
		P["boom"] = (P["boom"] as Vector3).lerp(Vector3(-0.10, 0, 0), smoothstep(0.35, 1.0, fold))
		P["mast"] = (P["mast"] as Vector3).lerp(Vector3.ZERO, e)
		neck = neck.lerp(Vector3(-0.28, 0, 0), e)
		head = head.lerp(Vector3(-0.10, 0, 0.05), e)
	# ---- eyebrows: down in the middle = angry; up = surprised; half over the lamps = tired
	var tired := float(st.get("tired", 0.0))
	var up_ := maxf(0.0, brow) * 0.30 - maxf(0.0, -brow) * 0.10 - 0.52 * tired
	for q: Array in [["browl", -1.0], ["browr", 1.0]]:
		P[q[0]] = (P[q[0]] as Vector3) + Vector3(0, up_, 0)
		P[str(q[0]) + "r"] = Vector3(0, 0, float(q[1]) * (-0.34 * brow if brow < 0.0 else -0.20 * brow) * (1.0 - tired))
	P["deck"] = deck
	P["deckr"] = deckr
	P["neck"] = neck
	P["head"] = head
	P["jaw"] = jaw
	a["flare"] = 0.0
	a["heat"] = 0.0
	M.body(a, P, a["body"])
	M.jaw(a, "Jaw", jaw)
	M.limbs(a, P)
	# ---- lamps, buttons, cargo
	var lamps := _arr(st, "lamps", 1.0)
	var press := _arr(st, "press", 0.0)
	var ready := float(st.get("ready", 0.0))
	var load_ := int(st.get("load", 2))
	var spots: Dictionary = a["spots"]
	for i in 4:
		var lamp: Array = spots["Lamp%d" % i]
		(lamp[0][0] as GeometryInstance3D).set_instance_shader_parameter("glow", float(lamps[i]) * (1.0 + 0.35 * sin(clock * 23.0) * (1.0 - float(lamps[i]))) * (0.85 + 0.15 * sin(clock * 3.0 + i)))
		var bt: Array = spots["Button%d" % i]
		var pr: float = press[i]
		(bt[0][0] as GeometryInstance3D).set_instance_shader_parameter("glow", (0.16 + ready * (0.75 + 0.65 * sin(clock * 9.0))) * (1.0 - pr))
		bt[0][2] = (bt[1] as Transform3D) * Transform3D(Basis(), Vector3(0, -0.17 * pr, 0))
	for i in 2:
		(spots["Load%d" % i][0][0] as Node3D).visible = load_ > i
