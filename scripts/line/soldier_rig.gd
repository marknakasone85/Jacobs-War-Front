extends RefCounted
## The skeleton of the soldiers (soldier_model.gd): the bones the old soldiers had, with the same names in the same
## places, and a few more that keep shapes round: a hand, fingers and toes, and between every pair of big bones one that
## turns half as far (Hip, Bend, Cap, Crook).
## The skin is not made on the rest pose (arms hanging) but on a "bind" pose with the arms half raised and bent, near how
## people hold a gun: sleeves and shoulders are stretched the least that way.

enum {BODY, HIPS, LEG_L, KNEE_L, FOOT_L, LEG_R, KNEE_R, FOOT_R, SPINE, NECK, AIM, RECOIL, ARM_L, ELBOW_L, ARM_R, ELBOW_R,
	HAND_L, HAND_R, TOE_L, TOE_R, HIP_L, HIP_R, BEND_L, BEND_R, CAP_L, CAP_R, CROOK_L, CROOK_R, GRIP_L, GRIP_R, HOLD, SLING, COUNT}

const UPPER := 0.30
const FORE := 0.262
const THIGH := 0.43
const SHIN := 0.41
const SHOULDER := Vector3(0.195, 0.0, 0.0)
## The chest is turned a little to the right when aiming: the left shoulder forward, the right one back.
const TURN := 0.24
const KNUCKLE := Vector3(0.0, -0.088, 0.0)
## Which way the upper arm points in the bind pose (right side), and how far the elbow is bent.
const BIND_ARM := Vector3(0.30, -0.76, -0.44)
const BIND_POLE := Vector3(0.55, -1.0, 0.75)
const BIND_ELBOW := 1.15

const NAMES := ["Body", "Hips", "LegL", "KneeL", "FootL", "LegR", "KneeR", "FootR", "Spine", "Neck", "Aim", "Recoil", "ArmL", "ElbowL",
	"ArmR", "ElbowR", "HandL", "HandR", "ToeL", "ToeR", "HipL", "HipR", "BendL", "BendR", "CapL", "CapR", "CrookL", "CrookR", "GripL",
	"GripR", "Hold", "Sling"]
const PARENT := [-1, 0, 1, 2, 3, 1, 5, 6, 1, 8, 8, 10, 11, 12, 11, 14, 13, 15, 4, 7, 1, 1, 2, 5, 11, 11, 12, 14, 16, 17, 11, 8]


static func shoulder(side: float) -> Vector3:
	return Vector3(SHOULDER.x * side * cos(TURN), 0.0, SHOULDER.x * side * sin(TURN))


static func rest_at(i: int) -> Vector3:
	match i:
		HIPS: return Vector3(0, 0.95, 0)
		LEG_L, HIP_L: return Vector3(-0.1, -0.03, 0)
		LEG_R, HIP_R: return Vector3(0.1, -0.03, 0)
		KNEE_L, KNEE_R, BEND_L, BEND_R: return Vector3(0, -THIGH, 0)
		FOOT_L, FOOT_R: return Vector3(0, -SHIN, 0)
		SPINE: return Vector3(0, 0.08, 0)
		NECK: return Vector3(0, 0.5, 0)
		AIM: return Vector3(0, 0.4, 0)
		ARM_L, CAP_L: return shoulder(-1.0)
		ARM_R, CAP_R: return shoulder(1.0)
		ELBOW_L, ELBOW_R, CROOK_L, CROOK_R: return Vector3(0, -UPPER, 0)
		HAND_L, HAND_R: return Vector3(0, -FORE, 0)
		TOE_L, TOE_R: return Vector3(0, -0.055, -0.128)
		GRIP_L, GRIP_R: return KNUCKLE
	return Vector3.ZERO


## A basis whose -Y runs along dir (a bone hanging from its joint), its X the axis the next joint bends round.
static func hang(dir: Vector3, pole: Vector3) -> Basis:
	var y := -dir.normalized()
	var x := y.cross(pole)
	if x.length_squared() < 1e-4:
		x = y.cross(Vector3.BACK if absf(y.z) < 0.8 else Vector3.UP)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Two bones from s to h, the joint between them pushed towards pole: [first basis, bend of the second round its X].
static func reach(s: Vector3, h: Vector3, pole: Vector3, a: float, b: float) -> Array:
	var u := h - s
	var d := clampf(u.length(), absf(a - b) + 0.02, (a + b) * 0.9985)
	u = u.normalized()
	var k := (a * a - b * b + d * d) / (2.0 * d)
	var w := (pole - u * pole.dot(u)).normalized()
	var e := u * k + w * sqrt(maxf(a * a - k * k, 0.0))
	var bend := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	var y := -e.normalized()
	var x := w.cross(u).normalized()
	return [Basis(x, y, x.cross(y)), bend]


## Where every bone is while the skin is made (skeleton space).
static func bind_pose() -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	for i in COUNT:
		var t := Transform3D(Basis.IDENTITY, rest_at(i))
		var s := -1.0 if i in [ARM_L, CAP_L] else 1.0
		if i in [ARM_L, ARM_R, CAP_L, CAP_R]:
			t.origin = Vector3(SHOULDER.x * s, 0, 0)
		if i in [ARM_L, ARM_R]:
			var bb := hang(BIND_ARM, BIND_POLE)
			if s < 0.0:                       # the mirror image
				bb = Basis(bb.x * Vector3(1, -1, -1), bb.y * Vector3(-1, 1, 1), bb.z * Vector3(-1, 1, 1))
			t.basis = bb
		elif i in [ELBOW_L, ELBOW_R]:
			t.basis = Basis(Vector3.RIGHT, BIND_ELBOW)
		g.append(t if PARENT[i] < 0 else g[PARENT[i]] * t)
	return g


static func swaps() -> PackedInt32Array:
	var o := PackedInt32Array()
	for i in COUNT:
		var nm: String = NAMES[i]
		if nm.ends_with("L"):
			o.append(NAMES.find(nm.trim_suffix("L") + "R"))
		elif nm.ends_with("R"):
			o.append(NAMES.find(nm.trim_suffix("R") + "L"))
		else:
			o.append(i)
	return o
