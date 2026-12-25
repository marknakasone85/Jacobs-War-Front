extends RefCounted
## The gorilla troop of Hold the Line, level 5: six western gorillas out of one workshop. Friends, never monsters.
##   var m := Animals.build("gorilla", 0)      0 tumbo (the silverback), 1 mama_safi, 2 knuckles, 3 pepper, 4 moto, 5 biscuit
##   Animals.animate(m, st, dt)                every frame. All st keys may be left out, everything blends:
## speed (m/s) and turn (rad/s)   walks on its knuckles; from about 3 m/s (tumbo) a heavy gallop, both arms reaching together
## up 0..1      stands on two legs (walks on them too)      beat true    drums on its chest with flat hands, upright
## sit true     sits, elbows on its knees, looks about, scratches
## reach 0..1   holds its open right hand out in front (sitting or standing) to take a banana
## eat true     sits, peels what's in its right hand and eats it (EAT: when)          push true   both hands against a wall or a truck
## charge true  with speed: head low, hooting                hoot true    lips forward, chest up       hat true   carries its head level
## ride true    biscuit, lying on Mama Safi's back: put him under her node "Rider" at zero
## slam, swing, throw   numbers that go up by one: each time ONE slam / sweep / throw (TIMES says when it lands or lets go)
## Nodes right under the model, moved every frame (not scaled, so a hat stays the size it is):
##   Hold (right palm), Hold2 (left palm): +Y towards the thumb (what's in the fist sticks out that way), +Z out of the palm
##   Carry: between and above both hands, X from hand to hand, +Y away from the palms      Hat: on top of the head
##   Rider (only mama_safi): on her back, +Y out of it, -Z the way she looks
## Everything is made and moved in Tumbo's size; the Skeleton node is scaled for the others (SIZE).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const WHO := ["tumbo", "mama_safi", "knuckles", "pepper", "moto", "biscuit"]
const SIZE := {"tumbo": 1.0, "mama_safi": 0.80, "knuckles": 0.91, "pepper": 0.62, "moto": 0.60, "biscuit": 0.285}
## Seconds after the number went up. `hit`: both fists land (SLAM_AT, in the model's own space, times its SIZE). `go`: the
## hand flings what's in front of it (towards its left) / the thing leaves both hands. `grab`: the hands close on it, on the
## ground in front (THROW_AT); from grab to go it hangs on the node "Carry".
const TIMES := {
	"slam": {"long": 0.70, "hit": 0.35},
	"swing": {"long": 0.60, "go": 0.30},
	"throw": {"long": 0.90, "grab": 0.24, "go": 0.62},
}
const SLAM_AT := Vector3(0, 0, -1.12)
const SWING_AT := Vector3(0, 1.0, -1.40)
const THROW_AT := Vector3(0, 0.12, -1.08)
const PUSH_AT := Vector3(0, 1.10, -1.58)      ## the wall it leans on when it pushes
## Eating, seconds from when `eat` began: three pulls at the peel, then a bite every `again` s from `bite` on.
const EAT := {"peel": [0.45, 1.05, 1.65], "bite": 2.75, "again": 2.3}
const BEATS := 9.5                           ## slaps on its chest a second, both hands together

enum {ROOT, HIPS, CHEST, BELLY, NECK, HEAD, JAW, LIPT, LIPB, BROW, EYEL, EYER, LIDL, LIDR, SHL, SHR, ARML, ARMR, FOREL, FORER,
	TWL, TWR, HANDL, HANDR, KNUL, KNUR, TOEL, TOER, TIPL, TIPR, THL, THR, LEGL, LEGR, SHINL, SHINR, FOOTL, FOOTR, BALLL, BALLR}

## mu arms and shoulders, wi width, th depth of the body, be belly, dy how much shorter its arms and legs make it, hd head,
## cr crest, br brow, mz muzzle, ey eyes, hl hair, silver, tuft: the white behind of the little ones, fine:
## how big the triangles are, ju 0..1: a child's face (small nose and mouth, low in a big round head)
const LOOKS := {
	"tumbo": {"ju": 0.0, "mu": 1.0, "wi": 1.0, "th": 1.0, "be": 1.0, "dy": 0.0, "hd": 1.0, "cr": 1.0, "br": 1.0, "mz": 1.0, "ey": 1.0, "hl": 1.0,
		"silver": 1.0, "tuft": 0.0, "fur": Color(0.140, 0.128, 0.127), "crown": Color(0.255, 0.172, 0.135), "skin": Color(0.215, 0.198, 0.200),
		"iris": Color(0.300, 0.155, 0.070), "seed": 3, "locks": 930, "fine": 1.0},
	"mama_safi": {"ju": 0.12, "mu": 0.80, "wi": 0.88, "th": 0.93, "be": 1.02, "dy": -0.02, "hd": 1.0, "cr": 0.12, "br": 0.78, "mz": 0.88, "ey": 1.06, "hl": 0.95,
		"silver": 0.0, "tuft": 0.0, "fur": Color(0.205, 0.172, 0.155), "crown": Color(0.330, 0.215, 0.160), "skin": Color(0.235, 0.210, 0.205),
		"iris": Color(0.320, 0.170, 0.080), "seed": 11, "locks": 860, "fine": 1.04},
	"knuckles": {"ju": 0.0, "mu": 0.94, "wi": 0.98, "th": 0.94, "be": 0.86, "dy": 0.0, "hd": 0.98, "cr": 0.55, "br": 0.95, "mz": 0.96, "ey": 1.02, "hl": 1.0,
		"silver": 0.34, "tuft": 0.0, "fur": Color(0.158, 0.144, 0.140), "crown": Color(0.285, 0.185, 0.140), "skin": Color(0.215, 0.198, 0.200),
		"iris": Color(0.290, 0.150, 0.070), "seed": 23, "locks": 820, "fine": 1.0},
	"pepper": {"ju": 0.45, "mu": 0.72, "wi": 0.78, "th": 0.82, "be": 0.86, "dy": -0.02, "hd": 1.10, "cr": 0.05, "br": 0.60, "mz": 0.80, "ey": 1.16, "hl": 1.25,
		"silver": 0.0, "tuft": 0.7, "fur": Color(0.215, 0.180, 0.160), "crown": Color(0.360, 0.235, 0.175), "skin": Color(0.245, 0.215, 0.210),
		"iris": Color(0.330, 0.175, 0.080), "seed": 31, "locks": 840, "fine": 1.12},
	"moto": {"ju": 0.45, "mu": 0.72, "wi": 0.80, "th": 0.82, "be": 0.90, "dy": -0.03, "hd": 1.12, "cr": 0.10, "br": 0.60, "mz": 0.80, "ey": 1.18, "hl": 1.35,
		"silver": 0.0, "tuft": 0.6, "fur": Color(0.225, 0.175, 0.150), "crown": Color(0.430, 0.240, 0.150), "skin": Color(0.235, 0.208, 0.205),
		"iris": Color(0.350, 0.190, 0.080), "seed": 47, "locks": 840, "fine": 1.12},
	"biscuit": {"ju": 1.0, "mu": 0.78, "wi": 0.86, "th": 0.88, "be": 1.0, "dy": -0.24, "hd": 1.42, "cr": 0.0, "br": 0.20, "mz": 0.62, "ey": 1.62, "hl": 1.6,
		"silver": 0.0, "tuft": 1.0, "fur": Color(0.250, 0.200, 0.175), "crown": Color(0.380, 0.260, 0.195), "skin": Color(0.300, 0.250, 0.240),
		"iris": Color(0.300, 0.160, 0.080), "seed": 5, "locks": 560, "fine": 1.7},
}
const GAIT := {"h": 0.95, "smax": 0.92, "lift": 0.13, "heel": 0.55, "fold": 0.75, "trot": 2.3, "gal": 3.7, "duty": [0.66, 0.50, 0.34]}
const FAR := 35.0                            # from here on the simple skin

# how the fingers are bent: knuckle, middle joint, last joint, thumb
const OPEN := [-0.46, -0.24, -0.18, 0.55]
const FLAT := [-0.40, -0.10, -0.06, 0.25]
const LOOSE := [-0.80, -0.80, -0.55, 0.15]
const GRIP := [-1.30, -1.25, -0.85, -0.35]
const FIST := [-1.80, -1.62, -1.00, -0.55]

static var STILL := PackedFloat32Array([0, 0, 0, 0])
static var _made := {}
static var _hq := {}
static var _rest_hand := Basis(Vector3(0, -0.946, -0.324), Vector3(0, -0.324, 0.946), Vector3(-1, 0, 0)).inverse()


## The bones, a little quicker than the workshop's: a bone that only turns isn't moved, a finger that's still isn't touched.
class Bones extends Kit.Pose:
	var ro := PackedVector3Array()
	var par := PackedInt32Array()
	var moved := PackedByteArray()
	var bent := PackedFloat32Array()

	func _init(r: Kit.Rig, s: Skeleton3D) -> void:
		super(r, s)
		par = r.parent.duplicate()
		moved.resize(par.size())
		bent.resize(par.size())
		for i in par.size():
			ro.append(r.at[i] - (r.at[par[i]] if par[i] >= 0 else Vector3.ZERO))

	func _put(i: int, g: Quaternion, off: Vector3) -> void:
		var b := par[i]
		q[i] = g
		if b < 0:
			p[i] = ro[i] + off
			sk.set_bone_pose_position(i, p[i])
			sk.set_bone_pose_rotation(i, g)
			return
		var pq := q[b]
		if off == Vector3.ZERO and moved[i] == 0:
			p[i] = p[b] + pq * ro[i]
		else:
			var o := ro[i] + off
			p[i] = p[b] + pq * o
			sk.set_bone_pose_position(i, o)
			moved[i] = 0 if off == Vector3.ZERO else 1
		sk.set_bone_pose_rotation(i, pq.inverse() * g)

	var lq: Array[Quaternion] = []
	var lo := PackedVector3Array()

	## A bone whose place in the world nobody asks for: turned and moved inside its parent, only when that changes.
	func local(i: int, r: Quaternion, off := Vector3.ZERO) -> void:
		if lq.is_empty():
			lq.resize(par.size())
			lq.fill(Quaternion.IDENTITY)
			lo.resize(par.size())
		if absf(lq[i].x - r.x) + absf(lq[i].y - r.y) + absf(lq[i].z - r.z) > 0.0012:
			lq[i] = r
			sk.set_bone_pose_rotation(i, r)
		if lo[i].distance_squared_to(off) > 1e-7:
			lo[i] = off
			sk.set_bone_pose_position(i, ro[i] + off)

	## A small bone nobody else hangs on: only its own turn, and only when it changes.
	func bend(i: int, x: float) -> void:
		if absf(bent[i] - x) > 0.0015:
			bent[i] = x
			sk.set_bone_pose_rotation(i, Quaternion(Vector3.RIGHT, x))


static func build(who := "tumbo") -> Node3D:
	if not _made.has(who):
		_made[who] = _make(who)
	var d: Dictionary = _made[who]
	var m := Kit.spawn("gorilla", d["rig"], d["mesh"], d["mat"], {"who": who, "k": SIZE[who], "legs": d["legs"], "d": d,
		"up": 0.0, "sit": 0.0, "beat": 0.0, "reach": 0.0, "eat": 0.0, "charge": 0.0, "push": 0.0, "hoot": 0.0, "ride": 0.0, "hat": 0.0,
		"eat_t": 0.0, "slam": [-1, -1.0], "swing": [-1, -1.0], "throw": [-1, -1.0], "jump": 1.0, "was": [], "from": [],
		"lag": Vector3.ZERO, "act": 0, "act_t": 3.0 + randf() * 4.0, "act_w": 0.0, "lid": {"tumbo": 0.26, "knuckles": 0.24, "mama_safi": 0.18, "biscuit": 0.02}.get(who, 0.08), "low": LOOKS[who]["dy"], "bph": 0.0, "pph": 0.0})
	var a: Dictionary = m.get_meta("an")
	var sk := m.get_node("Skeleton") as Skeleton3D
	sk.scale = Vector3.ONE * float(SIZE[who])
	a["pose"] = Bones.new(d["rig"], sk)
	var near := sk.get_node("Mesh") as MeshInstance3D
	near.visibility_range_end = FAR
	near.visibility_range_end_margin = 2.0
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = d["far"]
	far.material_override = d["mat"]
	sk.add_child(far)
	far.skeleton = NodePath("..")
	far.skin = near.skin
	far.extra_cull_margin = 0.6
	far.visibility_range_begin = FAR
	far.visibility_range_begin_margin = 2.0
	var spots := []
	for n: String in ["Hold", "Hold2", "Carry", "Hat"] + (["Rider"] if who == "mama_safi" else []):
		var s := Node3D.new()
		s.name = n
		m.add_child(s)
		spots.append(s)
	a["spots"] = spots
	m.set_meta("who", who)
	m.set_meta("size", SIZE[who])
	m.set_meta("times", TIMES)
	animate(m, a, {}, 0.0)
	return m


## All six at once, for a loading screen: each takes about half a second the first time, longer on a busy computer.
static func make_all() -> void:
	for w: String in WHO:
		if not _made.has(w):
			_made[w] = _make(w)


# ================================================================= the body
const HAND := Vector3(0.418, 0.031, -0.690)  # where the knuckles stand
const FOOT := Vector3(0.290, 0.036, 0.330)


static func _bones(L: Dictionary) -> Kit.Rig:
	var wi: float = L["wi"]
	var dy: float = L["dy"]
	var hd: float = L["hd"]
	var t := Vector3(0, dy, 0)
	var arm := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * wi, y + dy * clampf((y - 0.25) / 0.93, 0.0, 1.0), z)
	var leg := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * lerpf(wi, 1.0, 0.4), y + dy * clampf((y - 0.13) / 0.71, 0.0, 1.0), z)
	var head := func(x: float, y: float, z: float) -> Vector3: return Vector3(0, 1.45, -0.74) + (Vector3(x, y, z) - Vector3(0, 1.45, -0.74)) * hd + t
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 1.02, 0.12) + t, 0.30)
	r.bone("Hips", "Root", Vector3(0, 0.90, 0.46) + t, 0.26)
	r.bone("Chest", "Root", Vector3(0, 1.18, -0.22) + t, 0.28)
	r.bone("Belly", "Root", Vector3(0, 0.84, 0.04) + t, 0.30)
	r.bone("Neck", "Chest", Vector3(0, 1.36, -0.50) + t, 0.22)
	r.bone("Head", "Neck", Vector3(0, 1.45, -0.74) + t, 0.13 * hd)
	r.bone("Jaw", "Head", head.call(0.0, 1.315, -0.835), 0.03)
	r.bone("LipT", "Head", head.call(0.0, 1.318, -1.02), 0.055)
	r.bone("LipB", "Jaw", head.call(0.0, 1.268, -1.01), 0.05)
	r.bone("Brow", "Head", head.call(0.0, 1.497, -1.00), 0.05)
	for s: String in ["Eye", "Lid"]:
		r.pair(s + "%s", "Head", head.call(0.055, 1.455, -1.01))
	r.pair("Sh%s", "Chest", arm.call(0.16, 1.26, -0.36), 0.18)
	r.pair("LegF%s", "Sh%s", arm.call(0.345, 1.18, -0.42), 0.16)
	r.pair("ShinF%s", "LegF%s", arm.call(0.465, 0.70, -0.360), 0.12)
	r.pair("TwF%s", "ShinF%s", arm.call(0.4425, 0.4725, -0.4725), 0.14)
	r.pair("FootF%s", "TwF%s", arm.call(0.420, 0.245, -0.585), 0.060)
	r.pair("KnuF%s", "FootF%s", Vector3(0.420 * wi, 0.108, -0.632), 0.02)
	r.pair("ToeF%s", "KnuF%s", Vector3(0.420 * wi, HAND.y, HAND.z), 0.02)
	r.pair("TipF%s", "ToeF%s", Vector3(0.420 * wi, HAND.y - 0.0458, HAND.z - 0.0340), 0.02)
	r.pair("Thumb%s", "FootF%s", Vector3(0.420 * wi - 0.062, 0.196, -0.576), 0.02)
	r.pair("LegH%s", "Hips", leg.call(0.195, 0.84, 0.44), 0.20)
	r.pair("ShinH%s", "LegH%s", leg.call(0.330, 0.50, 0.215), 0.12)
	r.pair("FootH%s", "ShinH%s", leg.call(0.290, 0.130, 0.500), 0.06)
	r.pair("ToeH%s", "FootH%s", leg.call(FOOT.x, FOOT.y, FOOT.z), 0.05)
	r.neighbours()
	return r


static func _make(who: String) -> Dictionary:
	var L: Dictionary = LOOKS[who]
	var r := _bones(L)
	if r.id("ToeHR") != BALLR or r.id("ShL") != SHL:
		push_error("Gorilla: the bones' numbers are wrong")
	var wi: float = L["wi"]
	var th: float = L["th"]
	var mu: float = L["mu"]
	var be: float = L["be"]
	var dy: float = L["dy"]
	var hd: float = L["hd"]
	var br: float = L["br"]
	var mz: float = L["mz"]
	var cr: float = L["cr"]
	var hl: float = L["hl"]
	var hp := Vector3(0, 1.45, -0.74)
	var T := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * wi, y + dy, z)
	var A := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * wi, y + dy * clampf((y - 0.25) / 0.93, 0.0, 1.0), z)
	var G := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * lerpf(wi, 1.0, 0.4), y + dy * clampf((y - 0.13) / 0.71, 0.0, 1.0), z)
	var ju: float = L["ju"]
	var nr := 1.0 - 0.24 * ju                       # nose and lips
	# the head: round the bone, and the muzzle comes out less in the young ones
	var H := func(x: float, y: float, z: float) -> Vector3:
		if z < -0.96:
			z = -0.96 + (z + 0.96) * mz
		if y < 1.42:
			x *= 1.0 - 0.22 * ju * Kit.ss(1.42, 1.34, y)
			y = 1.42 + (y - 1.42) * (1.0 - 0.20 * ju)
		return hp + (Vector3(x, y, z) - hp) * hd + Vector3(0, dy, 0)
	var s := Kit.Sculpt.new(r)
	# ---- the trunk: a barrel of a chest, a hump of shoulders, a big soft belly
	s.egg("Chest", T.call(0, 1.13, -0.27), Vector3(0.40 * wi, 0.345 * th, 0.39), 0.1)
	s.egg("Root", T.call(0, 0.97, 0.12), Vector3(0.405 * wi, 0.345 * th, 0.45), 0.2)
	s.egg("Belly", T.call(0, 0.795, 0.03), Vector3(0.415 * wi * be, 0.325 * be, 0.43), 0.16)
	s.egg("Hips", T.call(0, 0.91, 0.46), Vector3(0.325 * wi, 0.29 * th, 0.30), 0.18)
	s.egg("Chest", T.call(0, 1.29, -0.33), Vector3(0.33 * wi, 0.175 * th, 0.29), 0.16)
	s.egg2("Chest", T.call(0.150, 0.925, -0.475), Vector3(0.170 * wi, 0.115 * th, 0.155), 0.07)
	s.tube(["Chest", "Neck"], [T.call(0, 1.24, -0.36), T.call(0, 1.37, -0.56), T.call(0, 1.46, -0.72)],
		[0.30 * lerpf(mu, 1.0, 0.3), 0.235 * lerpf(mu, 1.0, 0.45), 0.175 * lerpf(1.0, hd, 0.7)], 0.14, Vector3(1.0, 0.95, 1.0))
	s.egg2("Sh%s", A.call(0.270, 1.225, -0.395), Vector3(0.185, 0.200, 0.205) * lerpf(mu, 1.0, 0.2), 0.12)
	# ---- arms like tree trunks. Pieces of their own: they go right up over the head, and skin that hangs between an arm and
	# the ribs would open like a bat's wing
	s.part = 2
	s.egg2("LegF%s", A.call(0.345, 1.180, -0.42), Vector3(0.188, 0.228, 0.205) * mu, 0.12)
	s.tube2(["LegF%s", "LegF%s", "ShinF%s", "TwF%s"], [A.call(0.345, 1.16, -0.42), A.call(0.425, 0.93, -0.385), A.call(0.465, 0.70, -0.360), A.call(0.4425, 0.4725, -0.4725),
		A.call(0.420, 0.255, -0.580)], [0.170 * mu, 0.160 * mu, 0.122 * mu, 0.126 * mu, 0.074 * lerpf(mu, 1.0, 0.4)], 0.09)
	s.egg2("ShinF%s", A.call(0.462, 0.585, -0.405), Vector3(0.135, 0.165, 0.135) * mu, 0.07)
	# ---- the hand, from the wrist to the knuckles
	var hx := 0.420 * wi
	s.egg2("FootF%s", Vector3(hx, 0.165, -0.607), Vector3(0.093, 0.100, 0.050), 0.035, Vector3(0.33, 0, 0))
	s.egg2("FootF%s", Vector3(hx, 0.118, -0.626), Vector3(0.100, 0.036, 0.037), 0.03)
	s.egg2("FootF%s", Vector3(hx - 0.054, 0.182, -0.580), Vector3(0.044, 0.062, 0.043), 0.03, Vector3(0.33, 0, 0))
	# ---- short legs, pieces of their own too
	s.part = 3
	s.egg2("LegH%s", G.call(0.190, 0.80, 0.45), Vector3(0.186, 0.258, 0.240) * lerpf(mu, 1.0, 0.35), 0.12)
	s.tube2(["LegH%s", "ShinH%s", "ShinH%s"], [G.call(0.195, 0.80, 0.42), G.call(0.330, 0.50, 0.220), G.call(0.318, 0.335, 0.355), G.call(0.290, 0.135, 0.490)],
		[0.205 * lerpf(mu, 1.0, 0.35), 0.135 * lerpf(mu, 1.0, 0.4), 0.110 * lerpf(mu, 1.0, 0.4), 0.074 * lerpf(mu, 1.0, 0.5)], 0.09)
	var fx: float = (G.call(0.290, 0.0, 0.0) as Vector3).x
	s.egg2("FootH%s", Vector3(fx, 0.062, 0.520), Vector3(0.063, 0.060, 0.078), 0.05)
	s.tube2("FootH%s", [Vector3(fx, 0.068, 0.500), Vector3(fx, 0.052, 0.350)], [0.058, 0.050], 0.05, Vector3(1.15, 0.85, 1.0))
	s.egg2("ToeH%s", Vector3(fx, 0.044, 0.330), Vector3(0.086, 0.040, 0.085), 0.04)
	s.part = 0
	# ---- the head: a dome with a crest on it, wide cheeks, a bar of a brow, a flat nose, a long lip
	s.egg("Head", H.call(0, 1.480, -0.845), Vector3(0.150, 0.152, 0.170) * hd, 0.06)
	if cr > 0.02:
		s.tube("Head", [H.call(0, 1.555 + 0.022 * cr, -0.915), H.call(0, 1.570 + 0.066 * cr, -0.800), H.call(0, 1.535 + 0.060 * cr, -0.640)],
			[0.076 * hd, 0.104 * hd, 0.130 * hd], 0.08, Vector3(0.95, 1.0, 1.0))
		s.egg2("Head", H.call(0.078, 1.530, -0.835), Vector3(0.072, 0.080, 0.125) * hd * lerpf(0.75, 1.0, cr), 0.06)
	s.egg2("Head", H.call(0.094, 1.385, -0.840), Vector3(0.082, 0.125, 0.105) * hd * Vector3(lerpf(0.9, 1.0, br), 1, 1), 0.06)
	s.egg("Head", H.call(0, 1.420, -0.945), Vector3(0.118, 0.120, 0.072) * hd, 0.04)
	s.tube("Brow", [H.call(-0.110, 1.476, -0.966), H.call(-0.052, 1.505, -1.002), H.call(0, 1.501, -1.002), H.call(0.052, 1.505, -1.002), H.call(0.110, 1.476, -0.966)],
		[0.023 * hd * br, 0.0315 * hd * br, 0.0275 * hd * br, 0.0315 * hd * br, 0.023 * hd * br], 0.020)
	s.carve2("Head", H.call(0.056, 1.452 - 0.006 * ju, -1.032 - 0.010 * ju), Vector3(0.036, 0.024, 0.030) * hd * (1.0 - 0.15 * ju), 0.022 + 0.02 * ju)
	s.egg2("Head", H.call(0.082, 1.405, -0.972), Vector3(0.036, 0.030, 0.026) * hd, 0.03)
	s.tube("Head", [H.call(0, 1.482, -0.990), H.call(0, 1.405, -1.028)], [0.019 * hd, 0.027 * hd], 0.03)
	s.egg("Head", H.call(0, 1.333, -0.972), Vector3(0.102, 0.064, 0.076) * hd * nr, 0.035)
	# the nose, wide and flat, with big soft wings: a gorilla is known by it
	s.egg2("Head", H.call(0.0405, 1.3655, -1.033), Vector3(0.0410, 0.0300, 0.0310) * hd * nr, 0.010, Vector3(0, 0, -0.25))
	s.egg("Head", H.call(0, 1.382, -1.049), Vector3(0.030, 0.026, 0.021) * hd * nr, 0.016)
	s.carve2("Head", H.call(0.0310, 1.3565, -1.066), Vector3(0.0175, 0.0125, 0.018) * hd * nr, 0.008, Vector3(0, 0, 0.30))
	s.tube("LipT", [H.call(-0.092, 1.313, -0.972), H.call(-0.050, 1.304, -1.026), H.call(0, 1.301, -1.041), H.call(0.050, 1.304, -1.026), H.call(0.092, 1.313, -0.972)],
		[0.018 * hd * nr, 0.0245 * hd * nr, 0.026 * hd * nr, 0.0245 * hd * nr, 0.018 * hd * nr], 0.026)
	s.part = 1
	s.tube("Jaw", [H.call(0, 1.268, -0.850), H.call(0, 1.250, -0.990)], [0.082 * hd * nr, 0.058 * hd * nr], 0.02, Vector3(1.05, 0.72, 1.0))
	s.egg("Jaw", H.call(0, 1.226, -0.992), Vector3(0.056, 0.036, 0.046) * hd * nr, 0.03)
	s.tube("LipB", [H.call(-0.080, 1.284, -0.950), H.call(-0.045, 1.271, -1.016), H.call(0, 1.266, -1.030), H.call(0.045, 1.271, -1.016), H.call(0.080, 1.284, -0.950)],
		[0.0235 * hd * nr, 0.0225 * hd * nr, 0.0230 * hd * nr, 0.0225 * hd * nr, 0.0235 * hd * nr], 0.026)
	s.part = 0
	# ---- colours
	var nz := FastNoiseLite.new()
	nz.seed = L["seed"]
	nz.frequency = 1.0
	var FURC: Color = L["fur"]
	var CROWN: Color = L["crown"]
	var SKIN: Color = L["skin"]
	var silver: float = L["silver"]
	var tuft: float = L["tuft"]
	var inv := func(p: Vector3) -> Vector3:          # back to where the head's shapes were written down
		var q: Vector3 = hp + (p - Vector3(0, dy, 0) - hp) / hd
		if q.z < -0.96:
			q.z = -0.96 + (q.z + 0.96) / mz
		if q.y < 1.42:
			q.y = 1.42 + (q.y - 1.42) / (1.0 - 0.20 * ju)
			q.x /= 1.0 - 0.22 * ju * Kit.ss(1.42, 1.34, q.y)
		return q
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 4.0, p.y * 4.0, p.z * 4.0)
		var w2 := nz.get_noise_3d(p.x * 13.0 + 5.0, p.y * 13.0, p.z * 13.0)
		var c := FURC.lightened(clampf(0.05 + 0.10 * w2, 0.0, 0.2))
		var y := p.y - dy
		var q: Vector3 = inv.call(p)
		if s.making == 1 or (p.z < -0.60 - 0.1 * (hd - 1.0) and q.y > 1.12 and absf(p.x) < 0.27 * hd):
			# the crown is reddish, the cheeks are dark
			var top := Kit.ss(1.475, 1.660, q.y + 0.030 * w + 0.022 * w2) * Kit.ss(-0.52, -0.74, p.z)
			c = c.lerp(CROWN.darkened(0.12 - 0.25 * w2), top * 0.85)
			var e := Vector2(q.x / (0.112 + 0.012 * Kit.ss(1.46, 1.40, q.y)), (q.y - 1.366) / 0.158).length() + 0.05 * w2
			var f := (1.0 - Kit.ss(0.90, 1.06, e)) * Kit.ss(-0.900, -0.935, q.z)
			if s.making == 1:
				if n.y > 0.45 and q.z > -1.000 and absf(q.x) < 0.060:
					return Color(0.17, 0.070, 0.070, 0.0)      # inside the mouth
				f = maxf(Kit.ss(-0.915, -0.955, q.z), 0.0)
			elif n.y < -0.55 and q.y < 1.300 and q.y > 1.245 and q.z > -1.025 and q.z < -0.89 and absf(q.x) < 0.070:
				return Color(0.14, 0.060, 0.060, 0.0)
			var sk := SKIN
			# worn lighter where the skin stands out, darker in the folds: under the eyes, beside the nose, along the lips
			sk = sk.lightened(0.05 * Kit.ss(0.2, 0.9, n.y) + 0.05 * Kit.ss(-0.99, -1.06, q.z) + 0.02 * w2)
			var ax := absf(q.x)
			var bag := Vector2((ax - 0.054) / 0.040, (q.y - 1.424) / 0.012).length()
			sk = sk.darkened(0.30 * (1.0 - Kit.ss(0.3, 1.9, bag)))
			sk = sk.darkened(lerpf(0.50, 0.22, ju) * (1.0 - Kit.ss(0.012, 0.042, Vector2(ax - 0.055, (q.y - 1.455) * 1.3).length())))
			# round the wings of the nose, and from there down to the corners of the mouth
			var fold := absf(Vector2((ax - 0.040) / 1.30, q.y - 1.366).length() - 0.0360)
			sk = sk.darkened(0.36 * (1.0 - Kit.ss(0.002, 0.022, fold)) * Kit.ss(0.030, 0.060, ax))
			fold = absf(ax - 0.088 - (1.350 - q.y) * 0.35)
			sk = sk.darkened(0.22 * (1.0 - Kit.ss(0.004, 0.026, fold)) * Kit.ss(1.300, 1.320, q.y) * Kit.ss(1.375, 1.350, q.y))
			sk = sk.darkened(0.60 * (1.0 - Kit.ss(0.009, 0.0190, Vector2(ax - 0.0310, (q.y - 1.3565) * 1.25).length())) * Kit.ss(-1.02, -1.04, q.z))
			if s.making == 1:
				sk = sk.darkened(0.60 * Kit.ss(0.25, 0.80, n.y))
			else:
				sk = sk.darkened(0.55 * Kit.ss(-0.15, -0.75, n.y) * Kit.ss(1.312, 1.296, q.y))
			c = c.lerp(sk, f)
			# thin grey hairs on the chin
			var fur := lerpf(1.0, 0.10, f)
			if s.making == 1:
				fur = maxf(fur, 0.5 * Kit.ss(1.232, 1.205, q.y))
			return Color(c.r, c.g, c.b, fur)
		# silver from behind the shoulders to the thighs
		if silver > 0.0 and y > 0.45:
			var back := Kit.ss(-0.30, 0.02, p.z + 0.12 * w) * Kit.ss(-0.35, 0.30, n.y + 0.5 * Kit.ss(0.35, 0.75, p.z) + 0.25 * w)
			back *= Kit.ss(0.58, 0.86, y + 0.10 * w) * (1.0 - Kit.ss(0.40, 0.46, absf(p.x)) * Kit.ss(0.1, -0.1, p.z))
			if s.making == 3:
				back *= Kit.ss(0.34, 0.60, p.z + 0.12 * w) * Kit.ss(0.66, 0.90, y + 0.10 * w)
			c = c.lerp(Color(0.545, 0.545, 0.560).darkened(0.10 - 0.22 * w2 - 0.10 * w), back * silver * 0.90)
		if tuft > 0.0:
			var d := (p - Vector3(0, 0.90 + dy, 0.76)).length()
			c = c.lerp(Color(0.80, 0.76, 0.70), (1.0 - Kit.ss(0.07, 0.17, d + 0.04 * w2)) * tuft)
		c = c.lerp(CROWN, 0.22 * Kit.ss(0.1, 0.5, w) * (1.0 - silver * 0.7))
		# a bare chest
		if p.z < -0.22 and p.z > -0.74 and n.y < 0.1 and y > 0.74:
			var e := Vector2(p.x / (0.27 * wi), (p.z + 0.475) / 0.215).length() + 0.10 * w
			var f := (1.0 - Kit.ss(0.80, 1.08, e)) * Kit.ss(0.0, -0.35, n.y)
			c = c.lerp(SKIN.lightened(0.05 + 0.05 * w2).darkened(0.30 * (1.0 - Kit.ss(0.004, 0.030, absf(p.x)))), f)
			return Color(c.r, c.g, c.b, 1.0 - f * 0.97)
		# hands from the wrist, feet up to the ankle
		var bare := 0.0
		if p.z < -0.45:
			bare = 1.0 - Kit.ss(0.225, 0.275, p.y + 0.03 * w)
		elif p.z > 0.05:
			bare = 1.0 - Kit.ss(0.085, 0.125, p.y + 0.02 * w)
		if bare > 0.0:
			c = c.lerp(SKIN.lightened(0.05 * w2 + (0.10 if n.z > 0.5 and p.z < -0.4 else 0.0)), bare)
		return Color(c.r, c.g, c.b, 1.0 - bare * 0.97)
	s.flow = func(p: Vector3) -> Vector3:
		var y := p.y - dy
		if p.z < -0.66 and y > 1.12 and absf(p.x) < 0.30:
			return Vector3(p.x * 2.6, 0.25 - (1.55 - y) * 1.9, 0.9)
		if p.z < -0.05 and y < 0.72 and absf(p.x) > 0.24 * wi:
			return Vector3(signf(p.x) * 0.15, -1.0, 0.30)             # the long hair of the forearms hangs down
		if absf(p.x) > 0.30 * wi and p.z < -0.15:
			return Vector3(signf(p.x) * 0.25, -1.0, 0.25)
		if y < 0.66:
			return Vector3(p.x * 0.4, -1.0, 0.35)
		return Vector3(p.x * 1.1, -0.55, 1.0)
	s.ao = 0.085
	s.ao_dark = 0.52
	# ---- the skin, coarse on the body, fine on the face, the hands and the feet
	var g := Kit.Geo.new(r)
	var fi: float = L["fine"]
	var headbox := Kit.box(H.call(-0.235, 1.150, -1.120), H.call(0.235, 1.790, -0.690))
	var facebox := Kit.box(H.call(-0.140, 1.262, -1.125), H.call(0.140, 1.545, -0.925))
	var cover: Array = [Kit.box(headbox.position + Vector3(0.05, 0.10, -1.0), headbox.end + Vector3(-0.05, 1.0, -0.085))]
	var parts: Array = []
	for sx: float in [-1.0, 1.0]:
		parts.append(Kit.box(Vector3(sx * hx - 0.135, 0.030, -0.715), Vector3(sx * hx + 0.135, 0.335, -0.500)))
		cover.append(Kit.box(Vector3(sx * hx - 0.30, -0.3, -0.95), Vector3(sx * hx + 0.30, 0.265, -0.30)))
		parts.append(Kit.box(Vector3(sx * fx - 0.120, -0.010, 0.215), Vector3(sx * fx + 0.120, 0.200, 0.620)))
		cover.append(Kit.box(Vector3(sx * fx - 0.30, -0.3, 0.0), Vector3(sx * fx + 0.30, 0.130, 0.90)))
	var allbox := Kit.box(Vector3(-0.72, -0.03, -1.02), Vector3(0.72, 1.86, 0.92))
	s.mesh(g, allbox, 0.086 * fi, cover.slice(0, 1))
	s.mesh(g, allbox, 0.082 * fi, cover, 2)
	s.mesh(g, allbox, 0.082 * fi, cover, 3)
	s.mesh(g, headbox, 0.038 * hd * lerpf(1.0, fi, 0.75), [Kit.box(facebox.position + Vector3(0.030, 0.034, -0.5), facebox.end - Vector3(0.030, 0.034, 0.034))])
	s.mesh(g, facebox, 0.0168 * hd * lerpf(1.0, fi, 0.35))
	s.mesh(g, Kit.box(H.call(-0.115, 1.165, -1.095), H.call(0.115, 1.330, -0.775)), 0.0220 * hd * lerpf(1.0, fi, 0.35), [], 1)
	for i in 4:
		s.mesh(g, parts[i], 0.0460 * lerpf(1.0, fi, 0.5), [], 2 + i % 2)
	# bare skin shines a little
	var k: float = SIZE[who]
	for i in g.P.size():
		g.U[i] *= k                              # the hairs' relief is worked out in real metres
		g.U2[i].x *= k
		var bare := 1.0 - g.C[i].a
		if bare > 0.3:
			g.U2[i] = Vector2(g.U2[i].x, lerpf(0.06, 0.38, bare) if g.C[i].r < g.C[i].g * 1.9 else 0.03)
	s.locks(g, int(230 / fi), func(p: Vector3, n: Vector3) -> float:
		var q: Vector3 = inv.call(p)
		if p.z > -0.56 or q.y < 1.14 or absf(p.x) > 0.25 * hd or (Vector2(q.x / 0.135, (q.y - 1.366) / 0.178).length() < 1.12 and q.z < -0.88):
			return 0.0
		return (0.046 if q.y > 1.50 else 0.062) * lerpf(hl, 1.0, 0.3), 77, 0.16)
	s.locks(g, L["locks"], func(p: Vector3, n: Vector3) -> float:
		var y := p.y - dy
		var q: Vector3 = inv.call(p)
		if p.z < -0.62 and q.y > 1.12 and absf(p.x) < 0.27 * hd:
			return 0.0
		if p.z < -0.22 and n.y < -0.05 and absf(p.x) < 0.30 * wi and y > 0.70 and y < 1.05:
			return 0.0
		if p.y < (0.29 if p.z < -0.3 else 0.13):
			return 0.0
		if p.z < -0.15 and y < 0.80:
			return 0.100 * hl if n.z > -0.2 else 0.078 * hl
		if silver > 0.3 and p.z > -0.15 and y > 0.62:
			return 0.075 * hl if n.y > 0.35 else (0.0 if n.y > -0.45 else 0.090 * hl)      # pale hairs on dark ones look like stitches
		return 0.100 * hl, int(L["seed"]), 0.12)
	_extras(g, s, L, H, hx, fx, SKIN, false)
	# ---- the same from far away: a quarter of the triangles
	var f := Kit.Geo.new(r)
	s.ao = 0.14
	s.mesh(f, allbox, 0.094, [], 2)
	s.mesh(f, allbox, 0.100, [], 3)
	s.mesh(f, allbox, 0.150, [Kit.box(headbox.position + Vector3(0.08, 0.16, -1.0), headbox.end + Vector3(-0.08, 1.0, -0.14))])
	s.mesh(f, headbox, 0.060 * hd)
	s.mesh(f, Kit.box(H.call(-0.115, 1.165, -1.095), H.call(0.115, 1.330, -0.775)), 0.054 * hd, [], 1)
	_extras(f, s, L, H, hx, fx, SKIN, true)
	for i in f.P.size():
		f.U[i] *= k
		f.U2[i].x *= k
	# ---- things the moving needs to know
	var pec := s.hit(Vector3(0.155 * wi, 0.40 + dy, -0.485), Vector3.UP)
	var ride := s.hit(Vector3(0, 2.6, 0.14), Vector3.DOWN)
	var up := s.normal(ride)
	var hat := s.hit(H.call(0, 2.4, -0.845 + 0.055 * cr), Vector3.DOWN, 4.0)
	var d := {"rig": r, "mesh": g.commit(), "far": f.commit(), "legs": Kit.legs(r, [["LegFL", "ShinFL", "FootFL"], ["LegFR", "ShinFR", "FootFR"],
			["LegHL", "ShinHL", "FootHL", "ToeHL"], ["LegHR", "ShinHR", "FootHR", "ToeHR"]]),
		"mat": Kit.material({"strand": 82.0 / k, "hair": 0.62, "clump": 0.9, "rim_light": 0.22}),
		"pec": pec - r.at[CHEST], "pec_n": s.normal(pec, 0.02), "ride": ride - r.at[ROOT], "ride_up": up, "hat": hat - r.at[HEAD],
		"mouth": (H.call(0, 1.288, -1.050) as Vector3) - r.at[HEAD], "tw": (r.at[HANDR] - r.at[FORER]).normalized()}
	s.free()
	return d


## Everything hard that sits on the skin: eyes, nostrils, teeth, ears, fingers, toes, nails. few: for the far one.
static func _extras(g: Kit.Geo, s: Kit.Sculpt, L: Dictionary, H: Callable, hx: float, fx: float, SKIN: Color, few: bool) -> void:
	var r := g.rig
	var hd: float = L["hd"]
	var ey: float = L["ey"]
	var er := 0.0235 * hd * ey
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var dir := Vector3(sx * 0.16, -0.02, -1.0).normalized()
		var from: Vector3 = H.call(sx * (0.0555 + 0.006 * (ey - 1.0)), 1.4535 - 0.004 * (ey - 1.0), -1.6)
		var c := s.hit(from, Vector3(0, 0, 1)) + Vector3(0, 0, er * (0.62 - 0.22 * clampf((ey - 1.0) / 0.75, 0.0, 1.0)))
		if few:
			g.on("Head", 0.8).egg(c - Vector3(0, 0, er * 0.75), Vector3(1.25, 1.0, 1.0) * er, Color(0.05, 0.03, 0.025), 5, 4)
		else:
			r.at[r.id("Eye" + side)] = c
			r.at[r.id("Lid" + side)] = c
			_eye(g, side, c, er, dir, L["iris"], SKIN.darkened(0.30), minf(0.56, 0.46 + 0.14 * (ey - 1.0)))
			# nostrils
			g.on("Head", 0.05).egg(H.call(sx * 0.0310, 1.3560, -1.0505), Vector3(0.0150, 0.0102, 0.0085) * hd, Color(0.028, 0.020, 0.020), 8, 5, Vector3(0, sx * -0.3, sx * 0.35))
		# ears: small, bare, close to the head
		var e: Vector3 = H.call(sx * 0.168, 1.440, -0.832)
		e = s.hit(e + Vector3(sx * 0.4, 0, 0), Vector3(-sx, 0, 0)) + Vector3(sx * 0.003 * hd, 0, 0)
		g.on("Head", 0.25).egg(e, Vector3(0.012, 0.031, 0.022) * hd * (1.0 + 0.2 * (ey - 1.0)), SKIN.lightened(0.04), 6 if few else 10, 4 if few else 7, Vector3(0, sx * 0.55, sx * -0.12))
		if not few:
			g.on("Head", 0.2).egg(e + Vector3(sx * 0.009, 0.0, -0.006) * hd, Vector3(0.007, 0.019, 0.012) * hd * (1.0 + 0.2 * (ey - 1.0)), SKIN.darkened(0.40), 8, 5, Vector3(0, sx * 0.55, sx * -0.12))
	if few:
		for sx: float in [-1.0, 1.0]:
			var side := "L" if sx < 0.0 else "R"
			g.on("FootF" + side, 0.3).egg(Vector3(sx * hx, 0.175, -0.605), Vector3(0.098, 0.130, 0.062), SKIN, 6, 4)
			g.on("KnuF" + side, 0.3).egg(Vector3(sx * hx, 0.068, -0.655), Vector3(0.095, 0.066, 0.058), SKIN, 6, 4)
			g.on("ToeH" + side, 0.3).egg(Vector3(sx * fx, 0.040, 0.270), Vector3(0.090, 0.036, 0.110), SKIN, 6, 4)
			g.on("FootH" + side, 0.3).egg(Vector3(sx * fx, 0.070, 0.440), Vector3(0.075, 0.065, 0.170), SKIN, 6, 4)
		return
	# teeth: a row of small square ones, a tongue
	for i in 4:
		var x := (i - 1.5) * 0.0190
		var z := -1.030 + absf(x) * absf(x) * 9.0
		g.on("LipT", 0.55).egg(H.call(x, 1.2905, z + 0.014), Vector3(0.0095, 0.0090, 0.0050) * hd, Color(0.90, 0.86, 0.74), 5, 4)
		g.on("LipB", 0.55).egg(H.call(x * 0.86, 1.2745, z + 0.026), Vector3(0.0082, 0.0085, 0.0048) * hd, Color(0.88, 0.84, 0.72), 5, 4)
	g.on("Jaw", 0.45).egg(H.call(0, 1.276, -0.945), Vector3(0.042, 0.017, 0.072) * hd, Color(0.62, 0.32, 0.34), 10, 6)
	g.on("Head", 0.02).egg(H.call(0, 1.296, -0.940), Vector3(0.062, 0.016, 0.070) * hd, Color(0.10, 0.040, 0.040), 8, 5)
	# fingers: three links each, all bent together; the joints are round, so a fist has knuckles
	var nail := SKIN.lightened(0.10)
	var sg := 6 if float(L["fine"]) < 1.3 else 5
	var flat := Vector3(0, -0.803, -0.596)
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		for i in 4:
			var f := i - 1.5
			var x := sx * (hx + f * 0.0465)
			var short: float = [0.94, 1.0, 1.0, 0.86][i]
			var ra: float = [0.0262, 0.0275, 0.0275, 0.0250][i]
			var k0 := Vector3(x, 0.108, -0.632)
			var k1 := Vector3(x, HAND.y, HAND.z)
			var k2 := k1 + flat * 0.0570
			_link(g, "KnuF" + side, k0, k1, ra * 1.04, ra * 1.03, SKIN.lightened(0.02), sg, true)
			_link(g, "ToeF" + side, k1, k2, ra * 1.04, ra * 0.93, SKIN, sg)
			_link(g, "TipF" + side, k2, k2 + flat * 0.041 * short, ra * 0.93, ra * 0.76, SKIN, sg)
			g.on("TipF" + side, 0.55).egg(k2 + flat * 0.047 * short + Vector3(0, 0.596, -0.803) * ra * 0.60, Vector3(0.0135, 0.0165, 0.0060), nail, 5, 3, Vector3(0.64, 0, 0))
		var t0 := r.at[r.id("Thumb" + side)]
		var t1 := t0 + Vector3(sx * -0.030, -0.058, 0.026)
		var t2 := t1 + Vector3(sx * -0.004, -0.047, 0.010)
		_link(g, "Thumb" + side, t0 + (t0 - t1) * 0.15, t1, 0.0315, 0.0245, SKIN, sg, true)
		_link(g, "Thumb" + side, t1, t2, 0.0245, 0.0190, SKIN, sg)
		g.on("Thumb" + side, 0.55).egg(t2 + Vector3(sx * -0.008, -0.004, -0.013), Vector3(0.0105, 0.0140, 0.0060), nail, 5, 3)
		# toes, the big one standing off like a thumb
		for i in 4:
			var x := sx * (fx - 0.020 + i * 0.0325)
			var z: float = [0.258, 0.252, 0.262, 0.278][i]
			var ra: float = [0.0195, 0.0190, 0.0180, 0.0168][i]
			_link(g, "ToeH" + side, Vector3(x, 0.034, z + 0.030), Vector3(x + sx * 0.004 * i, 0.0215, z - 0.045), ra * 1.05, ra * 0.92, SKIN, sg, true)
			g.on("ToeH" + side, 0.55).egg(Vector3(x + sx * 0.004 * i, 0.0325, z - 0.056), Vector3(0.0105, 0.0050, 0.0110), nail, 5, 3)
		_link(g, "ToeH" + side, Vector3(sx * (fx - 0.062), 0.036, 0.345), Vector3(sx * (fx - 0.100), 0.026, 0.262), 0.0270, 0.0235, SKIN, sg, true)
		g.on("ToeH" + side, 0.55).egg(Vector3(sx * (fx - 0.105), 0.0415, 0.250), Vector3(0.0125, 0.0055, 0.0135), nail, 5, 3)


## One link of a finger: a sausage with round ends.
static func _link(g: Kit.Geo, bone: String, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, segs := 6, root := false) -> void:
	g.on(bone, 0.40)
	var d := (b - a).normalized()
	var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var w := d.cross(u)
	var base := g.P.size()
	var rows := [[a, ra, -PI * 0.5], [a, ra, -0.75], [a, ra, 0.0], [b, rb, 0.0], [b, rb, 0.75], [b, rb, PI * 0.5]]
	if root:                                     # this end is inside the hand
		rows.remove_at(1)
	if segs < 6:
		rows = rows.filter(func(q: Array) -> bool: return absf(q[2]) != 0.75)
	for q: Array in rows:
		var an: float = q[2]
		for j in segs + 1:
			var t := TAU * j / segs
			var n := (u * cos(t) + w * sin(t)) * cos(an) + d * sin(an)
			g.v((q[0] as Vector3) + n * float(q[1]), n, col)
	for i in rows.size() - 1:
		for j in segs:
			var k := base + i * (segs + 1) + j
			if float((rows[i] as Array)[2]) > -1.5:
				g.tri(k, k + segs + 1, k + 1)
			if float((rows[i + 1] as Array)[2]) < 1.5:
				g.tri(k + 1, k + segs + 1, k + segs + 2)


## An eye that can look about: the ball turns on its own bone, the spot of light stays, the upper lid blinks.
static func _eye(g: Kit.Geo, side: String, c: Vector3, r: float, dir: Vector3, iris: Color, skin: Color, pupil: float, glint := Vector2(0.26, 0.36), segs := 12) -> void:
	var sd := dir.cross(Vector3.UP).normalized()
	var up := sd.cross(dir)
	g.on("Eye" + side, 0.85)
	var white := Color(0.33, 0.25, 0.20)
	var rings := [0.0, pupil * 0.86, pupil * 0.92, pupil + 0.22, pupil + 0.36, pupil + 0.44, 1.35, 1.9]
	var cols := [Color(0.012, 0.010, 0.010), Color(0.012, 0.010, 0.010), iris.lightened(0.22), iris, iris.darkened(0.55), white, white.darkened(0.45), white.darkened(0.6)]
	var base := g.P.size()
	for i in rings.size():
		var a: float = rings[i]
		for j in segs + 1:
			var u := TAU * j / segs
			var d := dir * cos(a) + (sd * cos(u) + up * sin(u)) * sin(a)
			g.v(c + d * r, d, cols[i])
	for i in rings.size() - 1:
		for j in segs:
			var a := base + i * (segs + 1) + j
			g.tri(a, a + segs + 1, a + 1)
			g.tri(a + 1, a + segs + 1, a + segs + 2)
	var gl := (dir + up * glint.y + sd * glint.x).normalized()
	g.on("Head", 0.9).egg(c + gl * r * 1.0, Vector3(0.185, 0.185, 0.055) * r, Color(1, 1, 1), 7, 4, Basis.looking_at(gl, Vector3.UP).get_euler())
	g.on("Lid" + side, 0.25)
	g._cap(c, r * 1.14, (up * cos(0.50) - dir * sin(0.50)).normalized(), sd, Color(skin.r, skin.g, skin.b, 0.0))
	g.on("Head", 0.25)
	g._cap(c, r * 1.11, (-up * cos(0.60) - dir * sin(0.60)).normalized(), sd, Color(skin.r, skin.g, skin.b, 0.0))


# ================================================================= moving
## The turn that points a hand's fingers along f with the palm facing p. Right hand; the left one is mirrored.
static func _hand(f: Vector3, p: Vector3) -> Array:
	var f0 := Vector3(0, -0.946, -0.324)
	var p0 := Vector3(0, -0.324, 0.946)
	var b0 := Basis(f0, p0, f0.cross(p0)).inverse()
	var o := []
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(f.x * sx, f.y, f.z).normalized()
		var b := Vector3(p.x * sx, p.y, p.z)
		b = (b - a * a.dot(b)).normalized()
		o.append((Basis(a, b, a.cross(b)) * b0).get_rotation_quaternion())
	return o


static func _hands() -> void:
	_hq = {
		"hang": _hand(Vector3(-0.10, -1.0, -0.12), Vector3(-0.55, 0.0, 1.0)),
		"knee": _hand(Vector3(-0.45, -0.80, -0.45), Vector3(-0.35, -0.35, 0.8)),
		"give": _hand(Vector3(-0.10, 0.02, -1.0), Vector3(-0.42, 0.91, 0.0)),
		"grip": _hand(Vector3(-1.0, 0.10, -0.35), Vector3(-0.35, 0.10, 1.0)),
		"bite": _hand(Vector3(-0.95, 0.35, -0.10), Vector3(-0.10, 0.45, 1.0)),
		"peel": _hand(Vector3(-1.0, 0.22, -0.20), Vector3(-0.15, -0.55, 0.80)),
		"wall": _hand(Vector3(-0.12, 1.0, -0.10), Vector3(0.0, 0.10, -1.0)),
		"high": _hand(Vector3(-0.30, 0.55, 0.85), Vector3(-0.30, 0.85, -0.55)),
		"hammer": _hand(Vector3(-0.55, -0.25, -0.80), Vector3(-0.85, -0.10, 0.60)),
		"lift": _hand(Vector3(-0.55, 0.40, 0.45), Vector3(-0.20, 1.0, -0.25)),
		"take": _hand(Vector3(-0.20, -0.75, -0.55), Vector3(-1.0, 0.25, 0.20)),
		"sweep0": _hand(Vector3(0.55, -0.20, -0.50), Vector3(-0.30, -0.10, -1.0)),
		"sweep1": _hand(Vector3(-0.10, 0.00, -1.0), Vector3(-1.0, 0.0, 0.0)),
		"sweep2": _hand(Vector3(-0.90, 0.25, -0.20), Vector3(-0.20, 0.0, 1.0)),
		"cling": _hand(Vector3(0.25, -0.55, -0.80), Vector3(-0.25, -0.80, 0.55)),
		"belly": _hand(Vector3(-0.80, -0.45, -0.25), Vector3(-0.25, -0.10, 1.0)),
		"scalp": _hand(Vector3(-0.75, 0.55, 0.35), Vector3(-0.60, -0.75, 0.10)),
	}


## A number of st that goes up: seconds since it did, or -1 when that's over.
static func _count(a: Dictionary, st: Dictionary, key: String, dt: float) -> float:
	var n := int(st.get(key, 0))
	var c: Array = a[key]
	if int(c[0]) < 0:
		c[0] = n
	elif n > int(c[0]):
		c[0] = n
		c[1] = 0.0
		a["jump"] = 0.0
		a["from"] = a["was"]
	else:
		c[0] = n
		if float(c[1]) >= 0.0:
			c[1] = float(c[1]) + dt
			if float(c[1]) >= float(TIMES[key]["long"]):
				c[1] = -1.0
	return c[1]


static func _soft(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


static func _ease(a: Dictionary, key: String, to: float, dt: float, rate: float) -> float:
	var v: float = a[key]
	if v == to:
		return v * v * (3.0 - 2.0 * v)
	v = lerpf(v, to, 1.0 - exp(-dt * rate))
	if absf(v - to) < 0.001:
		v = to
	a[key] = v
	return v * v * (3.0 - 2.0 * v)


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	if _hq.is_empty():
		_hands()
	var t := Kit.life(m, a, st, dt, 0.75)
	var ps: Bones = a["pose"]
	var at := ps.rig.at
	var d: Dictionary = a["d"]
	var k: float = a["k"]
	var sd: float = a["sd"]
	# ---- what it wants
	var sp: float = a["sp"]
	if sp < 0.002 and float(a["mw"]) < 0.002 and a.has("fz"):
		a["fz"] = STILL                          # nobody walks: no steps to work out
		a["fy"] = STILL
		a["fp"] = STILL
		a["g"] = Kit.ease_to(a["g"], 0.0, dt, 3.5)
	else:
		a["sp"] = sp / k
		Kit.gait(a, GAIT, dt)
		a["sp"] = sp
	var mw: float = a["mw"]
	var t_slam := _count(a, st, "slam", dt)
	var t_swing := _count(a, st, "swing", dt)
	var t_throw := _count(a, st, "throw", dt)
	var beating := bool(st.get("beat", false))
	var eating := bool(st.get("eat", false))
	var riding := bool(st.get("ride", false))
	var upw := clampf(float(st.get("up", 0.0)), 0.0, 1.0)
	var bt := _ease(a, "beat", 1.0 if beating else 0.0, dt, 7.0)
	var U := _ease(a, "up", 1.0 if beating else upw, dt, 5.5)
	var ea := _ease(a, "eat", 1.0 if eating else 0.0, dt, 5.0)
	var sit_to := (bool(st.get("sit", false)) or eating) and mw < 0.25 and upw < 0.5 and not beating and not riding
	var S := _ease(a, "sit", 1.0 if sit_to else 0.0, dt, 4.5)
	var rc := _ease(a, "reach", clampf(float(st.get("reach", 0.0)), 0.0, 1.0), dt, 5.0) * (1.0 - ea)
	var ch := _ease(a, "charge", 1.0 if bool(st.get("charge", false)) else 0.0, dt, 5.0)
	var pu := _ease(a, "push", 1.0 if bool(st.get("push", false)) else 0.0, dt, 6.0)
	var ho := _ease(a, "hoot", 1.0 if bool(st.get("hoot", false)) else 0.0, dt, 6.0)
	var ri := _ease(a, "ride", 1.0 if riding else 0.0, dt, 7.0)
	var hat := _ease(a, "hat", 1.0 if bool(st.get("hat", false)) else 0.0, dt, 5.0)
	a["eat_t"] = float(a["eat_t"]) + dt if eating else 0.0
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var trot := clampf(gg, 0.0, 1.0) * (1.0 - gal) * mw
	var walk := mw * (1.0 - trot) * (1.0 - gal)
	var step := walk + trot * 0.7
	var bend: float = a["bend"]
	var br := sin(t * (1.6 + 2.6 * mw + 1.5 * bt) + sd)
	var idle := (1.0 - mw) * (1.0 - bt) * (1.0 - ri)
	var fz: PackedFloat32Array = a["fz"]
	var fy: PackedFloat32Array = a["fy"]
	var fp: PackedFloat32Array = a["fp"]
	var sinc := sin(c)
	# ---- the trunk: where the hips are, how it's tipped, how the chest twists. On all fours first
	var h0 := at[HIPS]
	var pel := h0 + Vector3(0.028 * sinc * step + 0.012 * sin(t * 0.7 + sd) * idle, -0.022 * mw - 0.018 * walk * cos(2.0 * c) + 0.024 * trot * cos(2.0 * c - 2.2)
		+ (0.075 + 0.03 * ch) * gal * cos(c + 1.0) + 0.004 * br, 0.05 * gal * sin(c + 0.4))
	var pit := (0.17 + 0.05 * ch) * gal * -cos(c - 0.7) - 0.03 * trot - 0.10 * ch * mw + 0.004 * br
	var yaw := 0.045 * sinc * step - bend * 0.15
	var rol := 0.045 * sinc * step - bend * 0.12 * mw
	var hpit := -0.13 * gal * sin(c)
	var cpit := 0.13 * gal * sin(c + 0.3) - 0.05 * ch + 0.008 * br
	var cyaw := -0.095 * sinc * step + bend * 0.35
	var crol := -0.05 * sinc * step
	# upright
	var sway := sinc * mw
	pel = pel.lerp(Vector3(0.045 * sway, h0.y - 0.215 + 0.012 * absf(sinc) * mw + 0.004 * br, 0.335), U)
	pit = lerpf(pit, 0.67 + 0.09 * bt, U)
	yaw = lerpf(yaw, 0.10 * sway, U)
	rol = lerpf(rol, -0.07 * sway, U)
	hpit = lerpf(hpit, 0.02, U)
	cpit = lerpf(cpit, 0.07 + 0.10 * bt + 0.012 * br, U)
	cyaw = lerpf(cyaw, -0.16 * sway, U)
	crol = lerpf(crol, 0.05 * sway, U)
	# sitting on its behind, belly out
	pel = pel.lerp(Vector3(0.0, 0.315, 0.300), S)
	pit = lerpf(pit, 0.74, S)
	hpit = lerpf(hpit, 0.16, S)
	cpit = lerpf(cpit, -0.20 + 0.016 * br, S)
	yaw = lerpf(yaw, 0.0, S)
	rol = lerpf(rol, 0.0, S)
	cyaw = lerpf(cyaw, 0.10 * float(a["ly"]), S)
	crol = lerpf(crol, 0.0, S)
	# leaning on something that has to give way
	var pph: float = a["pph"]
	if pu > 0.0:
		pph = fposmod(pph + dt * 0.9, 1.0)
		a["pph"] = pph
		var heave := sin(pph * TAU * 2.0)
		pel = pel.lerp(Vector3(0.03 * sin(pph * TAU), h0.y - 0.07 + 0.012 * heave, 0.30 - 0.030 * heave), pu)
		pit = lerpf(pit, 0.10 + 0.02 * heave, pu)
		cpit = lerpf(cpit, 0.02, pu)
		cyaw = lerpf(cyaw, 0.06 * sin(pph * TAU), pu)
		crol = lerpf(crol, 0.0, pu)
	# biscuit flat on his mother's back
	if ri > 0.0:
		pel = pel.lerp(Vector3(0.0, 0.480 + 0.010 * br, 0.42), ri)
		pit = lerpf(pit, -0.44 + 0.05 * sin(t * 1.3 + sd), ri)
		cpit = lerpf(cpit, 0.18, ri)
		cyaw = lerpf(cyaw, 0.12 * float(a["ly"]), ri)
		rol = lerpf(rol, 0.05 * sin(t * 2.1 + sd), ri)
	pit += 0.07 * rc * (1.0 - S) * (1.0 - U) + 0.05 * ho * (1.0 - S)
	cpit += 0.10 * ho
	pit -= 0.10 * rc * S
	cyaw += 0.10 * rc * S
	pel.x -= 0.045 * rc * (1.0 - S) * (1.0 - U)
	# ---- one slam, one sweep, one throw: they take the body over and give it back
	var es := 0.0
	var sf := 0.0
	var sr := 0.0
	if t_slam >= 0.0:
		es = Kit.ss(0.0, 0.17, t_slam) * (1.0 - Kit.ss(0.47, 0.70, t_slam))
		sr = Kit.ss(0.0, 0.19, t_slam)
		sf = clampf((t_slam - 0.20) / 0.15, 0.0, 1.0)
		sf = pow(sf, 1.6)
		var give := sin(PI * Kit.ss(0.35, 0.50, t_slam))
		pel = pel.lerp(Vector3(0, lerpf(h0.y - 0.09, h0.y - 0.10, sf) - 0.05 * give, lerpf(0.36, 0.22, sf)), es)
		pit = lerpf(pit, lerpf(0.86, -0.10, sf), es)
		hpit = lerpf(hpit, lerpf(-0.05, 0.10, sf), es)
		cpit = lerpf(cpit, lerpf(0.22, -0.26, sf), es)
		yaw = lerpf(yaw, 0.0, es)
		rol = lerpf(rol, 0.0, es)
		cyaw = lerpf(cyaw, 0.0, es)
		crol = lerpf(crol, 0.0, es)
	var ew := 0.0
	var wf := 0.0
	if t_swing >= 0.0:
		ew = Kit.ss(0.0, 0.10, t_swing) * (1.0 - Kit.ss(0.42, 0.60, t_swing))
		wf = Kit.ss(0.10, 0.40, t_swing)
		pel = pel.lerp(Vector3(lerpf(0.05, -0.05, wf), h0.y - 0.06, 0.38), ew)
		pit = lerpf(pit, 0.30, ew)
		yaw = lerpf(yaw, lerpf(-0.24, 0.30, wf), ew)
		cyaw = lerpf(cyaw, lerpf(-0.45, 0.50, wf), ew)
		crol = lerpf(crol, lerpf(0.10, -0.10, wf), ew)
		cpit = lerpf(cpit, 0.05, ew)
	var et := 0.0
	var tl := 0.0
	var tg := 0.0
	if t_throw >= 0.0:
		et = Kit.ss(0.0, 0.12, t_throw) * (1.0 - Kit.ss(0.72, 0.90, t_throw))
		tl = Kit.ss(0.24, 0.46, t_throw)                       # from the ground to over its head
		tg = clampf((t_throw - 0.50) / 0.17, 0.0, 1.0)         # and away
		tg = tg * tg * (3.0 - 2.0 * tg)
		pel = pel.lerp(Vector3(0, h0.y + lerpf(-0.20, -0.10, tl), lerpf(lerpf(0.26, 0.36, tl), 0.26, tg)), et)
		pit = lerpf(pit, lerpf(lerpf(-0.12, 0.88, tl), 0.42, tg), et)
		cpit = lerpf(cpit, lerpf(lerpf(-0.20, 0.24, tl), -0.22, tg), et)
		hpit = lerpf(hpit, 0.0, et)
		yaw = lerpf(yaw, 0.0, et)
		rol = lerpf(rol, 0.0, et)
		cyaw = lerpf(cyaw, 0.0, et)
		crol = lerpf(crol, 0.0, et)
	# ---- a move that begins in the middle of another one starts from where the body was
	var ju: float = a["jump"]
	var was: Array = a["from"]
	var jw := 0.0
	if ju < 1.0:
		jw = 1.0 - _soft(ju)
		a["jump"] = minf(1.0, ju + dt / 0.20)
		if was.is_empty():
			jw = 0.0
		else:
			pel = pel.lerp(was[0], jw)
			var e: Vector3 = was[1]
			pit = lerpf(pit, e.x, jw)
			yaw = lerpf(yaw, e.y, jw)
			rol = lerpf(rol, e.z, jw)
			e = was[2]
			cpit = lerpf(cpit, e.x, jw)
			cyaw = lerpf(cyaw, e.y, jw)
			crol = lerpf(crol, e.z, jw)
	var now := [pel, Vector3(pit, yaw, rol), Vector3(cpit, cyaw, crol), null, null, null, null]
	# ---- bones of the trunk
	var rq := Quaternion.from_euler(Vector3(pit, yaw, rol))
	var r0 := at[ROOT]
	ps._put(ROOT, rq, pel - rq * (h0 - r0) - r0)
	ps.turn(HIPS, hpit, 0.10 * sinc * step * (1.0 - U) * (1.0 - S) - bend * 0.25 * mw, 0.0)
	ps.turn(CHEST, cpit, cyaw, crol)
	# the belly comes a moment later than the rest of it
	var lag: Vector3 = a["lag"]
	if lag == Vector3.ZERO:
		lag = pel
	lag = lag.lerp(pel, 1.0 - exp(-dt * 11.0))
	a["lag"] = lag
	var beat_ph: float = a["bph"]
	if bt > 0.0:
		beat_ph = fposmod(beat_ph + dt * BEATS * 0.25, 1.0)
		a["bph"] = beat_ph
	ps.turn(BELLY, 0.0, 0.0, 0.05 * sin(c - 0.8) * step, rq.inverse() * ((lag - pel) * 0.55).limit_length(0.05) + Vector3(0, -0.012 - 0.008 * br, 0) * (0.4 + S)
		+ Vector3(0, 0, 0.006 * bt * sin(beat_ph * TAU * 4.0)))
	# ---- the head: steady, whatever the body does
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	var still := (1.0 - 0.8 * maxf(maxf(maxf(ch, es), maxf(ew, et)), bt)) * (1.0 - 0.75 * rc) * (1.0 - 0.8 * ea)
	ly *= still
	lp *= still
	var eat_t: float = a["eat_t"]
	var bite := 0.0
	var chew := 0.0
	if ea > 0.0:
		var bs := eat_t - float(EAT["bite"])
		var ag: float = EAT["again"]
		if bs > -0.6:
			var u := bs if bs < 0.0 else wrapf(bs, -0.6, ag - 0.6)
			bite = Kit.ss(-0.55, -0.12, u) * (1.0 - Kit.ss(0.10, 0.50, u)) * ea
			chew = (Kit.ss(0.12, 0.3, u) * (1.0 - Kit.ss(ag - 0.95, ag - 0.75, u))) * ea if bs > 0.0 else 0.0
	var hy := ly + bend * 0.5
	var hx := lp + 0.03 * sin(2.0 * c + 0.7) * step - 0.05 * mw - 0.07 * gal - 0.12 * ch - 0.10 * S + 0.13 * ho + 0.07 * bt - 0.05 * pu
	hx += -0.16 * rc + ea * (-0.20 + 0.10 * bite) + es * lerpf(0.10, -0.34, sf) + et * lerpf(lerpf(-0.40, 0.18, tl), -0.16, tg)
	hx = lerpf(hx, lp - 0.10, ri)
	hy += ew * lerpf(0.12, -0.10, wf)
	var hz := (0.09 * sin(t * 0.43 + sd) * idle + 0.10 * rc * sin(t * 0.9 + sd)) * (1.0 - hat) + 0.03 * sinc * step
	var body := pit + cpit
	ps.turn(NECK, -0.42 * body + 0.30 * hx - 0.16 * gal * (1.0 + ch) - 0.10 * ch, -0.35 * (yaw + cyaw) + 0.45 * hy, -0.4 * (rol + crol))
	ps.world(HEAD, Quaternion.from_euler(Vector3(hx, hy, hz)))
	# ---- the face
	var hoo := maxf(ho * (0.75 + 0.25 * sin(t * 15.0)), maxf(0.75 * ch, bt * (0.45 + 0.25 * sin(t * 12.0))))
	hoo = maxf(hoo, 0.7 * maxf(es * (1.0 - 0.6 * sf), maxf(ew, et * tl)))
	var grind := chew * sin(t * 9.5)
	var jaw := 0.27 * hoo + 0.20 * ch + 0.34 * bite * (1.0 - Kit.ss(0.85, 1.0, bite)) + chew * (0.035 + 0.045 * sin(t * 9.5 + 1.0)) + 0.03 * Kit.ss(0.7, 1.0, sin(t * 0.37 + sd)) * idle
	jaw += 0.16 * bite
	ps.local(JAW, Quaternion.from_euler(Vector3(-jaw, 0.05 * grind, 0.0)))
	var lipz := -0.085 * hoo * (1.0 - 0.55 * ch) - 0.012 * bite
	ps.local(LIPT, Quaternion(Vector3.RIGHT, 0.22 * hoo), Vector3(0.003 * grind, 0.004 * hoo + 0.003 * grind, lipz))
	ps.local(LIPB, Quaternion(Vector3.RIGHT, -0.12 * hoo), Vector3(0.004 * grind, 0.0, lipz * 1.05))
	if hoo > 0.01 or bool(a.get("pout", false)):
		a["pout"] = hoo > 0.01
		var nar := Vector3(1.0 - 0.48 * hoo * (1.0 - 0.7 * ch), 1.0 + 0.10 * hoo, 1.0)
		ps.scale(LIPT, nar)
		ps.scale(LIPB, nar)
	ps.local(BROW, Quaternion.IDENTITY, Vector3(0, 0.009 * maxf(rc, ri * 0.7) + 0.006 * ho + 0.004 * chew * sin(t * 9.5) - 0.006 * maxf(ch, maxf(pu, es)) + 0.004 * sin(t * 0.6 + sd) * idle, 0))
	# the eyes go first, the head follows; when it takes a banana they go from you to the banana and back
	var ex := clampf((float(a["gy"]) * still - ly) * 0.55, -0.34, 0.34)
	var eyp := clampf((float(a["gp"]) - lp) * 0.6, -0.15, 0.15)
	var peek := smoothstep(0.1, 0.5, sin(t * 1.9 + sd))
	eyp = lerpf(eyp, -0.26 * peek, rc) - 0.22 * ea * (1.0 - bite) * smoothstep(-0.3, 0.2, sin(t * 0.8 + sd))
	ex = lerpf(ex, 0.12 * peek, rc)
	var eq := Quaternion.from_euler(Vector3(eyp, ex, 0))
	var lid := -1.10 * float(a["blink"]) - float(a["lid"]) * (1.0 - 0.6 * maxf(rc, bt)) - 0.08 * S * (1.0 - rc) - 0.10 * chew + 0.10 * maxf(rc, bt) + eyp * 0.5
	for i in 2:
		ps.local(EYEL + i, eq)
		ps.bend(LIDL + i, lid)
	# ---- legs
	var legs: Array = a["legs"]
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		var o := 2 + i
		var p := Vector3(0, fy[o], fz[o])
		var tip := fp[o]
		var out := 0.0
		if U > 0.0:
			p += Vector3(sg * 0.035, 0, 0.02) * U
			out += sg * 0.30 * U
		if S > 0.0:
			p = p.lerp(Vector3(sg * 0.105, 0.012, -0.600), S)
			tip = lerpf(tip, 0.10, S)
			out += sg * 0.42 * S
		if pu > 0.0 and mw < 0.5:
			# little steps on the spot, legs stretched out behind
			var u := fposmod(pph + 0.5 * i, 1.0)
			var lift := sin(PI * clampf((u - 0.75) / 0.25, 0.0, 1.0))
			var z := lerpf(0.10, 0.27, u / 0.75) if u < 0.75 else lerpf(0.27, 0.10, _soft((u - 0.75) / 0.25))
			var pw := pu * (1.0 - mw * 2.0)
			p = p.lerp(Vector3(sg * 0.02, 0.05 * lift, z), pw)
			tip = lerpf(tip, -0.35 * Kit.ss(0.15, 0.75, u) * (1.0 - Kit.ss(0.75, 1.0, u)), pw)
		if ri > 0.0:
			p = p.lerp(Vector3(sg * 0.13, -0.02, -0.10), ri)
			tip = lerpf(tip, 0.0, ri)
			out += sg * 0.9 * ri
		if jw > 0.0:
			p = p.lerp(was[5][i], jw)
		if now[5] == null:
			now[5] = [p, p]
		now[5][i] = p
		Kit.plant(ps, legs[o], p, tip, 0.0 if p.y < 0.006 else 0.7, out)
	# ---- shoulders and arms
	_arms(ps, a, d, t, dt, {"mw": mw, "U": U, "S": S, "rc": rc, "ea": ea, "bt": bt, "pu": pu, "ri": ri, "es": es, "sf": sf, "sr": sr, "ew": ew, "wf": wf,
		"et": et, "tl": tl, "tg": tg, "ch": ch, "gal": gal, "step": step, "sinc": sinc, "bite": bite, "eat_t": eat_t, "beat_ph": beat_ph, "jw": jw, "was": was, "now": now, "idle": idle})
	a["was"] = now
	_spots(a, ps, d, k)


static func _mix(a: Array, b: Array, w: float) -> Array:
	return [lerpf(a[0], b[0], w), lerpf(a[1], b[1], w), lerpf(a[2], b[2], w), lerpf(a[3], b[3], w)]


static func _arms(ps: Bones, a: Dictionary, d: Dictionary, t: float, dt: float, w: Dictionary) -> void:
	var at := ps.rig.at
	var U: float = w["U"]
	var S: float = w["S"]
	var rc: float = w["rc"]
	var ea: float = w["ea"]
	var bt: float = w["bt"]
	var pu: float = w["pu"]
	var ri: float = w["ri"]
	var es: float = w["es"]
	var ew: float = w["ew"]
	var et: float = w["et"]
	var jw: float = w["jw"]
	var gal: float = w["gal"]
	var step: float = w["step"]
	var fz: PackedFloat32Array = a["fz"]
	var fy: PackedFloat32Array = a["fy"]
	var fp: PackedFloat32Array = a["fp"]
	var legs: Array = a["legs"]
	var now: Array = w["now"]
	var sinc: float = w["sinc"]
	now[3] = [null, null]
	now[4] = [null, null]
	now[6] = [null, null]
	# a sitting gorilla finds something to do: a scratch on the belly, a scratch on the head
	var act := 0
	var aw := 0.0
	if S > 0.5 and rc < 0.1 and ea < 0.1:
		a["act_t"] = float(a["act_t"]) - dt
		if float(a["act_t"]) < 0.0:
			a["act"] = 0 if int(a["act"]) != 0 else 1 + randi() % 2
			a["act_t"] = randf_range(2.2, 3.4) if int(a["act"]) != 0 else randf_range(3.0, 7.0)
	else:
		a["act"] = 0
	if int(a["act"]) != 0:
		a["act_k"] = a["act"]
	aw = _ease(a, "act_w", 1.0 if int(a["act"]) != 0 else 0.0, dt, 5.0)
	act = int(a.get("act_k", 0))
	var mouth: Vector3 = ps.p[HEAD] + ps.q[HEAD] * (d["mouth"] as Vector3)
	var bite: float = w["bite"]
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		# the shoulder blade: up on the side that carries the weight, forward with the arm, up when the arm goes up
		var ph := -1.0 if i == 0 else 1.0
		var weight := (0.035 * ph * sinc * step + 0.02 * gal) * (1.0 - U) * (1.0 - S)
		var lift := maxf(maxf(es * (1.0 - float(w["sf"])) * float(w["sr"]), et * float(w["tl"]) * (1.0 - float(w["tg"]))), 0.0)
		var hunch := 0.02 * S + 0.03 * pu + (0.05 * rc + 0.03 * ea if i == 1 else 0.0) + 0.03 * bt
		var fwd := -fz[i] * 0.10 * (1.0 - U) * (1.0 - S) + 0.10 * pu + (0.09 * rc if i == 1 else 0.0) + 0.05 * ea + 0.08 * es * float(w["sf"]) + (0.10 * ew if i == 1 else 0.0)
		ps.turn(SHL + i, 0.0, sg * fwd * 1.4, sg * (0.42 * lift + 0.6 * hunch), Vector3(-sg * 0.045 * lift, weight + 0.030 * lift + 0.2 * hunch, -0.55 * fwd))
		var sh := ps.p[SHL + i] + ps.q[SHL + i] * ps.ro[ARML + i]
		# ---- on its knuckles: they stay where they are while the weight goes over them
		var up01 := clampf(fy[i] / 0.09, 0.0, 1.0)
		var th := lerpf(-fz[i] * 0.52, fp[i] * 0.85, up01)
		var f0 := lerpf(-th * 0.75, -0.55, up01)
		var f1 := lerpf(-2.24 - th - f0, -1.55, up01)
		var fin := [f0, f1, lerpf(-0.85, -0.70, up01), 0.0]
		var q := Quaternion(Vector3.RIGHT, th)
		var p := at[TOEL + i] + Vector3(0, fy[i], fz[i]) - q * (ps.ro[KNUL + i] + Quaternion(Vector3.RIGHT, f0) * ps.ro[TOEL + i])
		var pole := Vector3(sg * 0.22, 0.0, 1.0)
		# ---- upright: they hang, and swing a little
		if U > 0.0:
			var sw := 0.16 * ph * sinc * float(w["mw"]) * 1.4
			p = p.lerp(sh + Vector3(sg * 0.155, -0.905, -0.10 + sw), U)
			q = q.slerp(_hq["hang"][i], U)
			pole = pole.lerp(Vector3(sg * 0.75, 0.0, 1.0), U)
			fin = _mix(fin, LOOSE, U)
		# ---- sitting: elbows on the knees, hands in between
		if S > 0.0:
			var knee := ps.p[SHINL + i]
			p = p.lerp(knee + Vector3(sg * -0.165, -0.085 + 0.008 * sin(t * 1.1 + i * 2.0), -0.345), S)
			q = q.slerp(_hq["knee"][i], S)
			pole = pole.lerp(Vector3(sg * 0.9, -0.55, 0.25), S)
			fin = _mix(fin, LOOSE, S)
			if aw > 0.0 and act == 1 and i == 1:
				var rub := sin(t * 11.0) * 0.035
				var b := ps.p[BELLY] + ps.q[BELLY] * Vector3(0.21, -0.16 + rub, -0.36)
				p = p.lerp(b + Vector3(0.10, 0.02, -0.13), aw)
				q = q.slerp(_hq["belly"][i], aw)
				fin = _mix(fin, [-0.75, -0.95 + 5.0 * rub, -0.6, 0.1], aw)
				pole = pole.lerp(Vector3(sg, -0.35, 0.3), aw)
			elif aw > 0.0 and act == 2 and i == 0:
				var rub := sin(t * 10.0) * 0.022
				var b := ps.p[HEAD] + ps.q[HEAD] * Vector3(-0.150, 0.205 + rub, -0.03)
				p = p.lerp(b + Vector3(-0.125, -0.045, -0.055), aw)
				q = q.slerp(_hq["scalp"][i], aw)
				fin = _mix(fin, [-0.70, -0.85 + 6.0 * rub, -0.6, 0.1], aw)
				pole = pole.lerp(Vector3(sg, -0.8, 0.0), aw)
		# ---- drumming: flat hands, one after the other
		if bt > 0.0:
			var gap := 0.21 * absf(sin((float(w["beat_ph"]) * 2.0 + 0.5 * i) * PI))
			var pn: Vector3 = d["pec_n"]
			var pp: Vector3 = d["pec"]
			pn = ps.q[CHEST] * Vector3(pn.x * sg, pn.y, pn.z)
			pp = ps.p[CHEST] + ps.q[CHEST] * Vector3(pp.x * sg, pp.y, pp.z)
			var f := (ps.q[CHEST] * Vector3(-sg * 0.86, 0.12, -0.50))
			f = (f - pn * f.dot(pn)).normalized()
			p = p.lerp(pp + pn * (gap + 0.052) - f * 0.115 + Vector3(sg * gap * 0.35, 0, 0), bt)
			q = q.slerp(_aimed(f, -pn), bt)
			pole = pole.lerp(Vector3(sg, -0.42, -0.10), bt)
			fin = _mix(fin, FLAT, bt)
		# ---- an open hand, please
		if rc > 0.0 and i == 1:
			p = p.lerp(Vector3(0.215, 1.065 + float(a["low"]) * 1.2 + 0.010 * sin(t * 1.7), minf(sh.z - 0.80, -0.96)), rc)
			q = q.slerp(_hq["give"][1], rc)
			pole = pole.lerp(Vector3(0.45, -1.0, 0.10), rc)
			fin = _mix(fin, OPEN, rc)
		# ---- a banana: the right hand holds, the left one pulls the peel down
		if ea > 0.0:
			# a banana is the same size for everybody: the little ones hold it lower down
			var half := minf(0.165 / float(a["k"]), 0.40)
			var rest := Vector3(0.05, mouth.y - 0.195 - half, mouth.z - 0.13)
			if i == 1:
				var hold := rest.lerp(mouth + Vector3(0.0, -half, -0.030 - 0.27 * half), bite)
				p = p.lerp(hold + Vector3(0.115, 0.0, 0.0), ea)
				q = q.slerp((_hq["grip"][1] as Quaternion).slerp(_hq["bite"][1], bite), ea)
				pole = pole.lerp(Vector3(0.85, -0.75, 0.2), ea)
				fin = _mix(fin, GRIP, ea)
			else:
				var pull := 0.0
				var near := 0.0
				var et0: float = w["eat_t"]
				for pt: float in EAT["peel"]:
					pull = maxf(pull, Kit.ss(pt - 0.10, pt + 0.18, et0) * (1.0 - Kit.ss(pt + 0.20, pt + 0.40, et0)))
				near = Kit.ss(0.0, 0.30, et0) * (1.0 - Kit.ss(2.05, 2.45, et0)) * ea
				var tip := rest + Vector3(-0.205, 0.135 - 0.150 * pull, 0.015) + Vector3(-0.070, 0.0, -0.030) * pull
				p = p.lerp(tip, near)
				q = q.slerp(_hq["peel"][0], near)
				pole = pole.lerp(Vector3(-0.9, -0.6, 0.2), near)
				fin = _mix(fin, [-1.05, -0.95, -0.55, -0.45], near)
		# ---- against a wall
		if pu > 0.0:
			p = p.lerp(PUSH_AT + Vector3(sg * 0.27, -0.06, 0.055), pu)
			q = q.slerp(_hq["wall"][i], pu)
			pole = pole.lerp(Vector3(sg * 0.8, -0.75, 0.15), pu)
			fin = _mix(fin, [0.10, -0.12, -0.10, 0.6], pu)
		# ---- holding on to mama
		if ri > 0.0:
			p = p.lerp(Vector3(sg * 0.43, 0.100, -0.70), ri)
			q = q.slerp(_hq["cling"][i], ri)
			pole = pole.lerp(Vector3(sg, 0.35, 0.8), ri)
			fin = _mix(fin, GRIP, ri)
		# ---- both fists, over its head and down
		if es > 0.0:
			var sf: float = w["sf"]
			var over := ps.p[HEAD] + Vector3(sg * 0.165, 0.42, 0.13)
			var hit := SLAM_AT + Vector3(sg * 0.145, 0.135, 0.075)
			var pt := over.lerp(hit, sf) + Vector3(0, 0.16, -0.36) * sin(PI * sf)
			p = p.lerp(pt, es)
			q = q.slerp((_hq["high"][i] as Quaternion).slerp(_hq["hammer"][i], sf), es)
			pole = pole.lerp(Vector3(sg * 1.0, 0.10, -0.55).lerp(Vector3(sg * 0.9, 0.15, 0.5), sf), es)
			fin = _mix(fin, FIST, es)
		# ---- one arm sweeps something off its feet
		if ew > 0.0:
			if i == 1:
				var wf: float = w["wf"]
				# round the shoulder in a wide circle, the arm nearly straight
				var an := lerpf(-1.90, 1.00, wf)
				var pt := sh + Vector3(-sin(an), 0.0, -cos(an)) * lerpf(0.86, 0.93, sin(PI * wf)) + Vector3(0, lerpf(-0.10, -0.02, wf) - 0.34 * sin(PI * wf), 0)
				p = p.lerp(pt, ew)
				var sq: Quaternion = (_hq["sweep0"][1] as Quaternion).slerp(_hq["sweep1"][1], clampf(wf * 2.0, 0.0, 1.0)) if wf < 0.5 else (_hq["sweep1"][1] as Quaternion).slerp(_hq["sweep2"][1], wf * 2.0 - 1.0)
				q = q.slerp(sq, ew)
				pole = pole.lerp(Vector3(0.7, -0.5, 0.6), ew)
				fin = _mix(fin, [-0.62, -0.42, -0.30, 0.45], ew)
			else:
				# the other one holds it up
				var gq := Quaternion.IDENTITY
				var gp := at[TOEL] + Vector3(-0.02, 0, 0.02) - (ps.ro[KNUL] + ps.ro[TOEL])
				p = p.lerp(gp, ew)
				q = q.slerp(gq, ew)
				fin = _mix(fin, [0.0, -2.24, -0.85, 0.0], ew)
		# ---- picks it up with both hands, over its head, and away
		if et > 0.0:
			var tl: float = w["tl"]
			var tg: float = w["tg"]
			var low := THROW_AT + Vector3(sg * 0.30, 0.10, 0.10)
			var high := ps.p[HEAD] + Vector3(sg * 0.245, 0.43, 0.10)
			var gone := ps.p[HEAD] + Vector3(sg * 0.22, 0.02, -0.72)
			var pt := low.lerp(high, tl) + Vector3(0, 0.0, -0.30) * sin(PI * tl)
			pt = pt.lerp(gone, tg) + Vector3(0, 0.14, -0.10) * sin(PI * tg)
			p = p.lerp(pt, et)
			var tq: Quaternion = (_hq["take"][i] as Quaternion).slerp(_hq["lift"][i], tl).slerp(_hq["wall"][i], tg)
			q = q.slerp(tq, et)
			pole = pole.lerp(Vector3(sg * 0.9, -0.35, 0.35).lerp(Vector3(sg * 1.0, -0.2, -0.3), tl), et)
			fin = _mix(fin, _mix([-0.70, -0.62, -0.40, 0.3], FLAT, tg), et)
		if jw > 0.0:
			var was: Array = w["was"]
			p = p.lerp(was[3][i], jw)
			q = q.slerp(was[4][i], jw)
			fin = _mix(fin, was[6][i], jw)
		now[3][i] = p
		now[4][i] = q
		now[6][i] = fin
		# ---- bones: upper arm and forearm so that the wrist is there, half of the hand's twist in the forearm
		var l: PackedInt32Array = legs[i]
		ps.leg(l[0], l[1], l[2], p, 0.0, pole)
		var fq := ps.q[FOREL + i]
		var ax: Vector3 = d["tw"]
		ax.x *= sg
		var rel := fq.inverse() * q
		var tw := 2.0 * atan2(rel.x * ax.x + rel.y * ax.y + rel.z * ax.z, rel.w)
		tw = wrapf(tw, -PI, PI)
		ps.spin(TWL + i, Quaternion(ax, tw * 0.5))
		ps.world(HANDL + i, q)
		ps.bend(KNUL + i, fin[0])
		ps.bend(TOEL + i, fin[1])
		ps.bend(TIPL + i, fin[2])
		var tb: float = fin[3]
		if absf(ps.bent[THL + i] - tb) > 0.0015:
			ps.bent[THL + i] = tb
			ps.sk.set_bone_pose_rotation(THL + i, Quaternion.from_euler(Vector3(-0.55 * tb if tb > 0.0 else 0.5 * tb, sg * (0.9 * tb if tb < 0.0 else 0.0), sg * (-0.75 * tb if tb > 0.0 else 0.0))))


## Fingers along f, palm facing p, both at a right angle already: the hand's turn.
static func _aimed(f: Vector3, p: Vector3) -> Quaternion:
	return (Basis(f, p, f.cross(p)) * _rest_hand).get_rotation_quaternion()


## The places where the game hangs things.
static func _spots(a: Dictionary, ps: Bones, d: Dictionary, k: float) -> void:
	var spots: Array = a["spots"]
	var mid := Vector3.ZERO
	var palm := Vector3.ZERO
	for i in 2:
		var h := HANDR - i
		var q := ps.q[h]
		var out := q * Vector3(0, -0.324, 0.946)
		var c := ps.p[h] + q * Vector3(0, -0.128, -0.045) + out * 0.068
		var y := q * Vector3(-1.0 if i == 0 else 1.0, 0, 0)
		(spots[i] as Node3D).transform = Transform3D(Basis(y.cross(out), y, out), c * k)
		mid += c
		palm += out
	var x := ((spots[0] as Node3D).position - (spots[1] as Node3D).position)
	x = x.normalized() if x.length_squared() > 1e-6 else Vector3.RIGHT
	var u := (palm - x * palm.dot(x))
	u = u.normalized() if u.length_squared() > 1e-4 else Vector3.UP
	(spots[2] as Node3D).transform = Transform3D(Basis(x, u, x.cross(u)), (mid * 0.5 + u * 0.06) * k)
	var hq := ps.q[HEAD]
	(spots[3] as Node3D).transform = Transform3D(Basis(hq), (ps.p[HEAD] + hq * (d["hat"] as Vector3)) * k)
	if spots.size() > 4:
		var rq := ps.q[ROOT]
		var up := rq * (d["ride_up"] as Vector3)
		var fw := (Vector3(0, 0, -1) - up * -up.z).normalized()
		(spots[4] as Node3D).transform = Transform3D(Basis(fw.cross(up), up, -fw), (ps.p[ROOT] + rq * (d["ride"] as Vector3)) * k)
