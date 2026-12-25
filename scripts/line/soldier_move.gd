extends RefCounted
## How the soldiers move (soldier_model.gd). Every step is worked out from where the feet are: a foot that stands stays
## where it is on the ground and rolls over its toes, the other one swings past; the hips ride on them, turn and dip,
## the chest turns the other way, and the gun stays on target. The arms hang on the chest and are bent so that both hands
## lie on the gun; that is only worked out again when the gun moves in front of the chest.
## Falling, sitting wounded and lying are key poses (POSES, CLIPS) that the living pose melts into.
## The state is a small object, not a Dictionary: it's read a few dozen times a frame for everybody.

const R := preload("res://scripts/line/soldier_rig.gd")
const Guns := preload("res://scripts/line/soldier_guns.gd")
const Body := preload("res://scripts/line/soldier_body.gd")

const X := Vector3.RIGHT
const HIP := Vector3(0.1, -0.03, 0.0)
const A2 := R.THIGH * R.THIGH
const B2 := R.SHIN * R.SHIN
const LONG := (R.THIGH + R.SHIN) * 0.9985
const BALL := 0.130                 # from the ankle forward to the ball of the foot, and how high the ankle is over it
const ANKLE := 0.080
const GONE := Vector3(0.0001, 0.0001, 0.0001)

## Bones a key pose sets, in this order.
const KEYED := [R.HIPS, R.LEG_L, R.KNEE_L, R.FOOT_L, R.LEG_R, R.KNEE_R, R.FOOT_R, R.SPINE, R.NECK, R.AIM, R.ARM_L, R.ELBOW_L, R.HAND_L, R.ARM_R, R.ELBOW_R, R.HAND_R,
	R.HIP_L, R.HIP_R, R.BEND_L, R.BEND_R, R.CAP_L, R.CAP_R, R.CROOK_L, R.CROOK_R, R.TOE_L, R.TOE_R]


## How thick a body is round its bones: [bone, place on it, radius].
const THICK := [[R.HIPS, Vector3(0, -0.02, 0.0), 0.112], [R.SPINE, Vector3(0, 0.24, 0.0), 0.128], [R.NECK, Vector3(0, 0.13, 0.0), 0.122], [R.ARM_L, Vector3.ZERO, 0.066], [R.ARM_R, Vector3.ZERO, 0.066], [R.ELBOW_L, Vector3.ZERO, 0.055], [R.ELBOW_R, Vector3.ZERO, 0.055],
	[R.HAND_L, Vector3.ZERO, 0.032], [R.HAND_R, Vector3.ZERO, 0.032], [R.HAND_L, Vector3(0, -0.10, 0), 0.022], [R.HAND_R, Vector3(0, -0.10, 0), 0.022], [R.LEG_L, Vector3.ZERO, 0.092], [R.LEG_R, Vector3.ZERO, 0.092], [R.KNEE_L, Vector3.ZERO, 0.072], [R.KNEE_R, Vector3.ZERO, 0.072],
	[R.FOOT_L, Vector3.ZERO, 0.048], [R.FOOT_R, Vector3.ZERO, 0.048], [R.TOE_L, Vector3(0, 0, -0.05), 0.030], [R.TOE_R, Vector3(0, 0, -0.05), 0.030], [R.FOOT_L, Vector3(0, -0.045, 0.045), 0.030], [R.FOOT_R, Vector3(0, -0.045, 0.045), 0.030]]


class Rig extends RefCounted:
	var root: Node3D
	var sk: Skeleton3D
	var mesh: MeshInstance3D
	var gun: MeshInstance3D
	var slung: MeshInstance3D
	var strap: MeshInstance3D           # made when the gun first goes on his back
	var mz1: Node3D
	var mz2: Node3D
	var size := 1.0
	var cls := ""
	var team := 1
	var seed_ := 0
	var pack := 0.0                     # how far the pack on the back sticks out
	var weapon := ""
	var muzzle := Vector3.ZERO
	var muzzle2 := Vector3.ZERO
	var on_gun: Array = []              # left and right hand on this gun (hand bone transforms in gun space)
	var aim_at := Transform3D.IDENTITY  # the gun in front of the chest: aiming, and carried while sprinting
	var port_at := Transform3D.IDENTITY
	var low_at := Transform3D.IDENTITY  # lowered, ready to come up
	var held := Transform3D.IDENTITY    # where it is now
	var free_l := false                 # a hand is off the gun
	var free_r := false
	var open_l := 0.0                   # how open the hands are
	var open_r := 0.0
	# free hands: how much of each there is now
	var fr := 0.0                       # the gun on his back
	var kn := 0.0                       # down on one knee
	var pw := 0.0                       # stroking an animal
	var wv := 0.0                       # waving
	var sl := 0.0                       # saluting
	var lk := 0.0                       # looking at something
	var look_dir := Vector3.FORWARD
	var gaze := Vector2.ZERO
	var pet_p := Vector3.INF            # what the posture was worked out for
	var pet_kn := false
	var pet_up := false
	var goal := Vector4.ZERO            # lean, drop, step, turn that bring his hand there
	var bent := Vector4.ZERO            # and what there is of it now
	var back_to := Transform3D.IDENTITY # the gun on his back, in front-of-the-chest space
	# clocks and soft values
	var t := 0.0
	var ph := 0.0
	var mov := 0.0
	var spd := 0.0
	var dir := Vector2(0, 1)
	var pel := 0.0
	var sp := 0.0
	var air := 0.0
	var cr := 0.0
	var aim := 1.0
	var pit := 0.0
	var kick := 0.0
	var fire_t := 0.0
	var kicked := true
	var flinch := 0.0
	var was_hurt := 0.0
	var side := 1.0
	var help := 0.0
	var turn := 0.0
	var tied := false                   # caught: hands in front in a zip tie
	var flew := 0.0                     # seconds in the air, waving
	var yaw0 := 1e9
	var still := false                  # lying still: nothing to do any more
	var calm := false                   # nothing but his breath moves: every other step is enough
	var owed := 0.0
	# key poses
	var clip := ""
	var clip_t := 0.0
	var clip_w := 0.0
	var gun_from := Transform3D.IDENTITY
	var gun_free := 0.0
	var lift := -1.0                    # how much higher he has to lie than the key pose says


static var _bind_arm: Array[Quaternion] = []
static var _poses := {}


# ================================================================= setting up
static func bind(root: Node3D, sk: Skeleton3D, gun: MeshInstance3D, slung: MeshInstance3D, cls: String, team: int, seed_: int, pack: float, size: float) -> Rig:
	var a := Rig.new()
	a.root = root
	a.sk = sk
	a.gun = gun
	a.slung = slung
	a.cls = cls
	a.team = team
	a.seed_ = seed_
	a.pack = pack
	a.size = size
	a.mz1 = root.get_node("Muzzle1")
	a.mz2 = root.get_node("Muzzle2")
	a.t = randf() * 20.0
	a.ph = randf()
	if _bind_arm.is_empty():
		var g := R.bind_pose()
		var inv := g[R.AIM].affine_inverse()
		_bind_arm = [(inv * g[R.ARM_L]).basis.get_rotation_quaternion().inverse(), (inv * g[R.ARM_R]).basis.get_rotation_quaternion().inverse()]
	root.set_meta("rig", a)
	return a


## Another gun in the hands.
static func arm_with(a: Rig, id: String) -> void:
	a.weapon = id
	var nf := Guns.info(id)
	a.muzzle = nf["muzzle"]
	a.muzzle2 = Vector3(0, 0.0, -0.40) if id == "gl40" else a.muzzle
	a.on_gun = [Body.bone_for(Guns.left_hand(Guns.ALIAS.get(id, id)), true), Body.bone_for(Guns.right_hand(), false)]
	var at: Vector3 = nf["at"]
	a.aim_at = Transform3D(Basis.IDENTITY, at)
	a.low_at = Transform3D(Basis.from_euler(Vector3(0.05, 0.05, 0.10)), at + Vector3(0.030, -0.075, 0.030)) if id != "pistol" and id != "at_rocket" else a.aim_at
	if id == "pistol":
		a.port_at = Transform3D(Basis.from_euler(Vector3(0.25, 0.45, 0.2)), Vector3(0.10, -0.14, -0.30))
	elif id == "at_rocket":
		a.port_at = Transform3D(Basis.from_euler(Vector3(0.12, 0.10, 0.0)), at + Vector3(0.0, -0.02, 0.02))
	else:
		# across the chest, muzzle up to the left
		a.port_at = Transform3D(Basis.from_euler(Vector3(0.42, 0.98, 0.30)), Vector3(0.150, -0.205, -0.265))
	a.free_l = false
	a.free_r = false
	_hold(a, a.port_at if a.sp >= 1.0 else a.aim_at)


# ================================================================= arms
## Bend an arm so that its hand bone gets to `to` (chest space). left: which arm.
static func _reach(a: Rig, left: bool, to: Transform3D, pole: Vector3) -> void:
	var sk := a.sk
	var s := R.shoulder(-1.0 if left else 1.0)
	var u := to.origin - s
	var d := clampf(u.length(), 0.10, (R.UPPER + R.FORE) * 0.9985)
	u = u.normalized()
	var k := (R.UPPER * R.UPPER - R.FORE * R.FORE + d * d) / (2.0 * d)
	var w := (pole - u * pole.dot(u)).normalized()
	var e := u * k + w * sqrt(maxf(R.UPPER * R.UPPER - k * k, 0.0))
	var bend := PI - acos(clampf((R.UPPER * R.UPPER + R.FORE * R.FORE - d * d) / (2.0 * R.UPPER * R.FORE), -1.0, 1.0))
	var y := -e.normalized()
	var x := w.cross(u).normalized()
	var q := Quaternion(Basis(x, y, x.cross(y)))
	var qe := Quaternion(X, bend)
	var qh := (q * qe).inverse() * Quaternion(to.basis.orthonormalized())
	var i := 0 if left else 1
	var c := q * _bind_arm[i]
	if c.w < 0.0:
		c = -c
	sk.set_bone_pose_rotation(R.ARM_L if left else R.ARM_R, q)
	sk.set_bone_pose_rotation(R.ELBOW_L if left else R.ELBOW_R, qe)
	sk.set_bone_pose_rotation(R.HAND_L if left else R.HAND_R, qh)
	sk.set_bone_pose_rotation(R.CAP_L if left else R.CAP_R, Quaternion(c.x, c.y, c.z, c.w + 1.0).normalized())
	sk.set_bone_pose_rotation(R.CROOK_L if left else R.CROOK_R, Quaternion(X, (bend - R.BIND_ELBOW) * 0.5))


const POLE_R := Vector3(0.62, -1.0, 0.35)
const POLE_L := Vector3(-0.30, -1.0, 0.10)

## Put the gun at `to` in front of the chest, both hands on it (or only one: the other is elsewhere).
static func _hold(a: Rig, to: Transform3D, left := true, right := true) -> void:
	if a.on_gun.is_empty():                  # he has none
		return
	a.held = to
	a.sk.set_bone_pose_position(R.HOLD, to.origin)
	a.sk.set_bone_pose_rotation(R.HOLD, Quaternion(to.basis))
	if left:
		_reach(a, true, to * (a.on_gun[0] as Transform3D), POLE_L)
	if right:
		_reach(a, false, to * (a.on_gun[1] as Transform3D), POLE_R)


## How open the hands are: 0 closed round a gun .. 1 flat.
static func _grip(a: Rig, left: float, right: float) -> void:
	left = clampf(left, 0.0, 1.0)
	right = clampf(right, 0.0, 1.0)
	if left != a.open_l:
		a.open_l = left
		a.mesh.set_blend_shape_value(0, left)
	if right != a.open_r:
		a.open_r = right
		a.mesh.set_blend_shape_value(1, right)


# ================================================================= the moment to moment
## st (everything may be missing): speed (m/s), move (x right, y forward), aim_pitch (up +), aim (0 gun lowered .. 1 at
## the shoulder), sprint, crouch 0..1, air, firing, reload 0..1, throw 0..1, hurt 0..1, help, downed, dead, gentle,
## weapon, seed.
## Friendly things: slung (the gun on his back, both hands free), kneel (on one knee, sitting on his heel), pet 0..1 with
## pet_at (a point in his own space, right in front of him: his right hand strokes it), wave, salute, look_at (a point in
## his own space: head and eyes go there). pet, wave, salute and kneel put the gun on his back by themselves.
static func animate(a: Rig, st: Dictionary, dt: float) -> void:
	var dead: bool = st.get("dead", false)
	var down: bool = not dead and bool(st.get("downed", false))
	if dead or down or a.clip_w > 0.0:
		if _keyed(a, st, dt, dead, down):
			return
	if a.calm and a.owed == 0.0 and dt < 0.06:
		if absf(float(st.get("speed", 0.0))) < 0.15 and not bool(st.get("firing", false)) and absf(float(st.get("aim_pitch", 0.0)) - a.pit) < 0.004 and absf(float(st.get("crouch", 0.0)) - a.cr) < 0.001 \
				and float(st.get("reload", 0.0)) == 0.0 and float(st.get("throw", 0.0)) == 0.0 and not bool(st.get("air", false)) and not bool(st.get("flying", false)) and st.get("weapon", a.weapon) == a.weapon:
			a.owed = dt
			return
	dt += a.owed
	a.owed = 0.0
	var tied: bool = st.get("captive", false)
	if tied != a.tied:
		a.tied = tied
		if tied:
			(a.root.get_meta("tie") as Callable).call(a)
		else:
			(a.root.get_meta("take") as Callable).call(a, a.weapon)
	var w: String = st.get("weapon", a.weapon)
	if w != a.weapon and not tied and Guns.known(w):
		(a.root.get_meta("take") as Callable).call(a, w)
	if bool(st.get("flying", false)):
		_tumble(a, dt)
		return
	if a.flew > 0.0:
		_land(a)
	var sk := a.sk
	a.t += dt
	var t := a.t
	var speed := absf(float(st.get("speed", 0.0)))
	var mv: Vector2 = st.get("move", Vector2(0, 1))
	if speed < 0.15 or mv.length_squared() < 0.0004:
		speed = 0.0
	else:
		mv = mv.normalized()
		a.dir = (a.dir.lerp(mv, minf(1.0, dt * 10.0)) + mv * 0.001).normalized() if a.mov > 0.2 else mv
	var going := bool(st.get("sprint", false)) and speed > 1.5
	a.mov = move_toward(a.mov, 1.0 if speed > 0.0 else 0.0, dt * 4.5)
	a.spd = speed if speed > 0.0 else maxf(a.spd - dt * 9.0, 0.6)
	var sp0 := a.sp
	a.sp = move_toward(a.sp, 1.0 if going else 0.0, dt * 4.5)
	a.air = move_toward(a.air, 1.0 if bool(st.get("air", false)) else 0.0, dt * 6.0)
	a.cr = move_toward(a.cr, clampf(float(st.get("crouch", 0.0)), 0.0, 1.0), dt * 6.0)
	var firing: bool = st.get("firing", false)
	var aim0 := a.aim
	var bare := tied or a.weapon == ""
	a.aim = move_toward(a.aim, 1.0 if firing else clampf(float(st.get("aim", 1.0)), 0.0, 1.0), dt * (9.0 if firing else 3.5))
	a.pit = lerpf(a.pit, clampf(float(st.get("aim_pitch", 0.0)), -1.3, 1.3), minf(1.0, dt * 22.0))
	var mov := a.mov * a.mov * (3.0 - 2.0 * a.mov)
	var sp := a.sp * a.sp * (3.0 - 2.0 * a.sp)
	var cr := a.cr * a.cr * (3.0 - 2.0 * a.cr)
	var air := a.air
	var pitch := a.pit
	var v := a.spd
	# turning on the spot: small steps, or the feet would slide round
	var dy := 0.0
	if speed == 0.0 and a.root.is_inside_tree():
		var fw := a.root.global_basis.z
		var yaw := atan2(fw.x, fw.z)
		dy = absf(angle_difference(a.yaw0, yaw)) / maxf(dt, 0.001) if a.yaw0 < 1e8 else 0.0
		a.yaw0 = yaw
	else:
		a.yaw0 = 1e9
	a.turn = lerpf(a.turn, 1.0 if dy > 0.7 and speed == 0.0 else 0.0, minf(1.0, dt * 7.0))
	# --------------------------------------------- the gait
	var duty := clampf(0.62 - 0.124 * (v - 1.5), 0.285, 0.62) if v < 4.2 else lerpf(0.285, 0.24, minf((v - 4.2) * 0.5, 1.0))
	var rate := (0.70 + 0.172 * v) * (1.0 + 0.32 * cr)
	if v < 1.0:
		rate *= 0.6 + 0.4 * v
	a.ph = fposmod(a.ph + dt * (rate if mov > 0.02 else 1.5 * a.turn), 1.0)
	var ph := a.ph
	var far := v * duty / rate
	var run := clampf((v - 1.8) / 2.4, 0.0, 1.0)
	var th := atan2(a.dir.x, a.dir.y)
	var pel_to := (th if absf(th) < 1.80 else th - PI * signf(th)) * -0.62 * mov
	a.pel += clampf(pel_to - a.pel, -dt * 7.0, dt * 7.0)
	var pel := a.pel
	var wave := sin(TAU * ph)
	var wave2 := cos(2.0 * TAU * (ph - duty * 0.5))         # lowest while a foot stands under him
	var breathe := sin(t * 1.55)
	var shift := sin(t * 0.31 + a.seed_) * 0.6 + sin(t * 0.173 + 2.0) * 0.4       # weight from one leg to the other
	var rest := (1.0 - mov) * (1.0 - air)
	if a.flinch > 0.0:
		a.flinch = maxf(0.0, a.flinch - dt * 2.6)
	var hurt := float(st.get("hurt", 0.0))
	if hurt > a.was_hurt + 0.25:
		a.flinch = 1.0
		a.side = 1.0 if randf() < 0.5 else -1.0
	a.was_hurt = hurt
	var fl := sin(PI * sqrt(a.flinch)) if a.flinch > 0.0 else 0.0
	# --------------------------------------------- free hands (all zero in a fight)
	var quiet: bool = not tied and (a.fr > 0.0 or a.lk > 0.0 or a.kn > 0.0 or st.get("slung", false) or st.has("look_at") or st.get("kneel", false) or st.get("wave", false) or st.get("salute", false) or float(st.get("pet", 0.0)) > 0.0)
	var fr := 0.0
	var kn := 0.0
	var pw := 0.0
	var sl := 0.0
	var lk := 0.0
	if quiet:
		_quiet(a, st, dt, firing or speed > 4.6, speed > 0.0)
		fr = _soft(a.fr)
		kn = _soft(a.kn)
		pw = _soft(a.pw)
		sl = _soft(a.sl) * (1.0 - kn)
		lk = _soft(a.lk)
	var bend := a.bent * pw                                  # lean, drop, step, turn
	# --------------------------------------------- the hips
	var hy := lerpf(0.932, 0.905 - 0.012 * run, mov) - 0.02 * sp
	hy += wave2 * -(0.010 + 0.022 * run) * mov
	hy = lerpf(hy, lerpf(0.494, 0.555 + wave2 * -0.012, mov), cr)
	hy += 0.0025 * breathe * rest - 0.045 * fl - 0.05 * air
	var hx := (shift * 0.022 * (1.0 - cr) - fl * 0.035 * a.side) * (1.0 - air)
	var hz := lerpf(0.012, 0.03 * a.dir.y, mov) + 0.035 * cr
	# the hip of the swinging leg goes forward, and drops a little
	var c1 := cos(TAU * (ph - duty * 0.5))                  # 1 when the left foot is under him
	var hyaw := pel - 0.13 * mov * sin(TAU * (ph + 0.25 - duty * 0.5)) * (0.6 + 0.6 * run) * a.dir.y - 0.10 * rest * (1.0 - cr) - 0.16 * cr * (1.0 - mov)
	var hroll := 0.045 * c1 * mov * (1.0 - 0.4 * run) - shift * 0.028 * rest * (1.0 - cr)
	hx -= c1 * 0.016 * mov
	var lean := lerpf(0.05, 0.10 + 0.15 * run, mov) * (a.dir.y if mov > 0.3 else 1.0) + 0.11 * sp
	if quiet:
		# at ease: upright, more on one leg than on the other; then down to the animal
		lean *= 1.0 - 0.6 * fr * rest
		hy += 0.008 * fr * rest - bend.y
		hx += shift * 0.016 * fr * rest * (1.0 - sl)
		hyaw = lerpf(hyaw, bend.w * 0.5, fr * rest) if rest > 0.0 else hyaw
		hroll -= shift * 0.03 * fr * rest * (1.0 - sl)
		hz -= bend.z * 0.80
		if kn > 0.0:
			# sitting on his heel; reaching, he comes up over the knee, which stays where it is
			var kz := 0.105 - bend.z
			var ky := 0.095 + sqrt(maxf(A2 - (kz + 0.198) * (kz + 0.198), 0.0))
			hy = lerpf(hy, ky + 0.003 * breathe, kn) + 0.05 * sin(PI * kn)
			hz = lerpf(hz, kz, kn)
			hx = lerpf(hx, 0.004, kn)
			hyaw = lerpf(hyaw, bend.w * 0.25 - 0.06, kn)
			hroll = lerpf(hroll, 0.0, kn)
	var hq := Quaternion.from_euler(Vector3(-lean * 0.45 - 0.10 * cr - bend.x * lerpf(0.55, 0.30, kn), hyaw, hroll))
	# --------------------------------------------- the feet: [where the ankle is, how far the heel is up, the toes]
	var sn := sin(pel)
	var cs := cos(pel)
	var wide := lerpf(0.125, 0.078 - 0.018 * run, mov)
	var dx := a.dir.x
	var dz := -a.dir.y
	var hi := lerpf(0.055, 0.215, run) + 0.09 * sp
	var hp := Vector3(hx, hy, hz)
	var F: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var heel := [0.0, 0.0]
	var fyaw := [0.0, 0.0]
	var back := a.dir.y < -0.35
	for i in 2:
		var sd := -1.0 if i == 0 else 1.0
		var q := fposmod(ph + 0.5 * i, 1.0)
		var p := Vector3.ZERO
		var up := 0.0
		if mov > 0.0:
			var along: float
			var lift := 0.0
			var u0 := 0.95 * (0.65 + 0.35 * run)
			if q < duty:
				var s := q / duty
				along = far * (0.42 - s)
				if back:                                         # going backwards: toes first, then down on the heel
					up = u0 * 0.7 * (1.0 - smoothstep(0.0, 0.45, s))
				else:
					up = u0 * smoothstep(0.52, 1.0, s) - 0.20 * (1.0 - smoothstep(0.0, 0.16, s)) * (1.0 - cr)
			else:
				var s := (q - duty) / (1.0 - duty)
				var e := s * s * (3.0 - 2.0 * s)
				along = lerpf(far * -0.58, far * 0.42, e)
				lift = hi * sin(PI * pow(s, 0.74)) * (1.0 - 0.45 * cr) * (1.0 - 0.35 * s)
				if back:
					up = u0 * 0.7 * smoothstep(0.1, 0.9, s)
				else:
					up = lerpf(u0, -0.20 * (1.0 - cr), smoothstep(0.15, 0.95, s)) + 0.45 * run * sin(PI * s) * (1.0 - s)
			var out := sd * wide
			var fy := pel - sd * 0.10
			fyaw[i] = fy
			# the foot turns about its ball, which stays where it is on the ground
			var y := ANKLE + lift
			var bk := 0.0
			if up > 0.0:
				y = ANKLE * cos(up) + BALL * sin(up) + lift
				bk = BALL - (BALL * cos(up) - ANKLE * sin(up))
			else:
				y -= up * 0.035
			p = Vector3(cs * out + dx * along - sin(fy) * bk, y, -sn * out + dz * along - cos(fy) * bk)
		if mov < 1.0:
			# standing: left foot a step ahead, the right one turned out; or down on the right knee
			var lift := maxf(0.0, sin(TAU * (ph + 0.5 * i))) * a.turn
			var o: Vector3
			var u := 0.0
			if i == 0:
				o = Vector3(lerpf(-0.118, -0.125, cr), ANKLE, lerpf(-0.125, -0.315, cr))
			else:
				o = Vector3(lerpf(0.135, 0.120, cr), lerpf(ANKLE, 0.152, cr), lerpf(0.130, 0.262, cr))
				u = 1.15 * cr
			var yy := lerpf(0.10, 0.06, cr) if i == 0 else lerpf(-0.50, -0.05, cr)
			if quiet:
				var e: Vector3
				var ey: float
				if i == 0:
					e = Vector3(-0.112, ANKLE, -0.050).lerp(Vector3(-0.055, ANKLE, 0.0), sl)
					e.z -= bend.z * 1.15
					ey = lerpf(0.18, 0.24, sl)
					if bend.y < 0.0:                                         # on his toes
						var h := 0.45 * bend.y / -0.055
						e.y = ANKLE * cos(h) + BALL * sin(h)
						e.z -= BALL - (BALL * cos(h) - ANKLE * sin(h))
						u = lerpf(u, h, fr)
				else:
					var h := _heel(a.bent.y, a.bent.z) * pw                  # the heel comes up behind him
					e = Vector3(0.118, ANKLE, 0.040).lerp(Vector3(0.055, ANKLE, 0.0), sl)
					e.y = ANKLE * cos(h) + BALL * sin(h)
					e.z -= BALL - (BALL * cos(h) - ANKLE * sin(h)) - maxf(bend.y, 0.0) * 0.12
					u = lerpf(u, h, fr)
					ey = lerpf(-0.26, -0.24, sl)
				o = o.lerp(e, fr)
				yy = lerpf(yy, ey, fr)
				if kn > 0.0:
					o = o.lerp(Vector3(-0.135, ANKLE, -0.365) if i == 0 else Vector3(0.115, 0.146, 0.205), kn)
					u = lerpf(u, 0.0 if i == 0 else 0.74, kn)
					yy = lerpf(yy, 0.10 if i == 0 else -0.06, kn)
					o.y += 0.06 * sin(PI * kn) * float(i == 0)
			o.y += lift * 0.045
			p = o.lerp(p, mov)
			up = lerpf(u, up, mov)
			fyaw[i] = lerpf(yy, fyaw[i], mov)
			if mov > 0.0:
				p.y += 0.03 * sin(PI * mov) * float(i == int(ph * 2.0))
		if air > 0.0:
			p = p.lerp(Vector3(sd * 0.11, 0.30 if i == 0 else 0.20, -0.20 if i == 0 else 0.16), air)
			up = lerpf(up, 0.55, air)
		F[i] = p
		heel[i] = up
	# no leg is longer than it is: the hips give way
	for i in 2:
		var jx := hx + (-0.1 if i == 0 else 0.1)
		var ddx := F[i].x - jx
		var ddz := F[i].z - hz
		var flat := ddx * ddx + ddz * ddz
		if F[i].y < 0.20 and flat < 0.60:
			hp.y = minf(hp.y, F[i].y + 0.03 + sqrt(0.836 * 0.836 - flat))
	sk.set_bone_pose_position(R.HIPS, hp)
	sk.set_bone_pose_rotation(R.HIPS, hq)
	_leg(sk, 0, hp, hq, F[0], fyaw[0], heel[0])
	_leg(sk, 1, hp, hq, F[1], fyaw[1], heel[1])
	# --------------------------------------------- chest, head, gun
	var throwing := clampf(float(st.get("throw", 0.0)), 0.0, 1.0)
	var filling := clampf(float(st.get("reload", 0.0)), 0.0, 1.0)
	var hl: float = st.get("help", 0.0)
	a.help = move_toward(a.help, clampf(hl, 0.0, 1.0), dt * 3.5)
	var hlp := a.help * a.help * (3.0 - 2.0 * a.help)
	var ready := (1.0 - a.aim) * (1.0 - sp)
	var twist := 0.14 * mov * sin(TAU * (ph + 0.25 - duty * 0.5)) * (0.5 + 0.8 * run + 0.6 * sp)
	var cyaw := (-R.TURN * (1.0 - sp) * (1.0 - 0.5 * ready) * (1.0 - fr) if not bare else 0.0) + twist
	if throwing > 0.0:
		cyaw += -0.55 * sin(PI * clampf(throwing / 0.55, 0.0, 1.0)) + 0.50 * sin(PI * clampf((throwing - 0.40) / 0.6, 0.0, 1.0))
	var clean := lean + (0.60 + 0.14 * mov) * cr + 0.02 * breathe * rest + 0.18 * fl + 0.55 * hlp - pitch * 0.28 * (1.0 - sp) - 0.03 * wave2 * mov * run
	if quiet:
		var ly := clampf(atan2(-a.look_dir.x, -a.look_dir.z), -1.0, 1.0) * 0.22 * lk * rest
		cyaw += lerpf(ly * fr, bend.w, pw)
		clean = lerpf(clean, lerpf(0.02 * breathe, 0.16 + 0.02 * breathe, kn), maxf(fr * rest, kn)) + bend.x
		if sl > 0.0:
			clean = lerpf(clean, -0.03, sl * rest)
			cyaw = lerpf(cyaw, 0.0, sl * rest)
	var chest := Quaternion.from_euler(Vector3(-clean, cyaw, -hroll * 0.6 + fl * 0.10 * a.side + 0.02 * shift * rest))
	sk.set_bone_pose_rotation(R.SPINE, hq.inverse() * chest)
	# firing: the shoulder takes it
	if firing:
		a.fire_t += dt
		a.kick = 1.0
	else:
		a.kick = move_toward(a.kick, 0.0, dt * 9.0)
	var kk := a.kick * absf(sin(a.fire_t * 38.0)) if a.kick > 0.0 else 0.0
	# the arms and the gun together
	var flat_aim := Quaternion.from_euler(Vector3(pitch - 0.46 * ready - 0.10 * fl + 0.004 * breathe * rest + 0.012 * wave2 * mov * run, 0.10 * ready + 0.010 * wave * mov * run, 0.0))
	var on_chest := chest * Quaternion(Vector3.UP, R.TURN)
	var off := maxf(maxf(maxf(sp, hlp), sin(PI * throwing)), fr) if not bare else 1.0
	if tied:
		clean += 0.07
	var qa := flat_aim if off <= 0.0 else flat_aim.slerp(on_chest, off)
	if sp > 0.0:
		qa = qa * Quaternion(Vector3.UP, 0.10 * sp * sin(TAU * (ph + 0.25 - duty * 0.5)))
	sk.set_bone_pose_rotation(R.AIM, chest.inverse() * qa)
	sk.set_bone_pose_position(R.AIM, Vector3(0.0, 0.40 + 0.0035 * breathe * rest + 0.006 * wave2 * mov, 0.0))
	if kk > 0.0 or a.kicked:
		a.kicked = kk > 0.0
		sk.set_bone_pose_position(R.RECOIL, Vector3(0.0, 0.0, 0.026 * kk))
		sk.set_bone_pose_rotation(R.RECOIL, Quaternion(X, 0.030 * kk))
	# the head: looks where he aims; the cheek goes down on the stock
	var cheek := a.aim * (1.0 - sp) * (1.0 - hlp) if not bare else 0.0
	if a.weapon == "pistol" or a.weapon == "at_rocket":
		cheek *= 0.3
	var look := Vector3(pitch * 0.92 - 0.13 * cheek - 0.12 * fl - 0.55 * hlp - 0.28 * sin(PI * filling) * float(filling > 0.0), 0.0, -0.17 * cheek)
	look.y = (0.10 * sin(t * 0.43 + a.seed_ * 1.7) + 0.07 * sin(t * 0.97)) * rest * (1.0 - a.aim) - 0.04 * cheek
	if tied:
		look.x -= 0.16
	var head := Quaternion.from_euler(look)
	if quiet and lk > 0.0:
		head = head.slerp(_look(a, chest, sl), lk * (1.0 - 0.75 * sl))
	sk.set_bone_pose_rotation(R.NECK, chest.inverse() * head)
	var top := hp + hq * Vector3(0, 0.08, 0) + chest * sk.get_bone_pose_position(R.AIM)
	if tied:
		_bare(a, breathe)
	elif fr > 0.0 or bare:
		_loose(a, 1.0 if bare else a.fr, kn, pw, sl, wave, mov, run, sp, breathe, ready, hp, hq, Transform3D(Basis(qa), top), hp + hq * Vector3(0, 0.08, 0) + chest * Vector3(0, 0.5, 0), head)
	else:
		_hands(a, sp, ready, sp0 != a.sp or aim0 != a.aim, filling, throwing, hlp, t)
	# the muzzles, where the barrel ends now
	if kk > 0.0:
		top += qa * Vector3(0.0, 0.0, 0.026 * kk)
		qa = qa * Quaternion(X, 0.030 * kk)
	_mark(a, Transform3D(Basis(qa), top))
	a.calm = mov == 0.0 and a.sp == 0.0 and air == 0.0 and a.kick == 0.0 and a.flinch == 0.0 and a.help == 0.0 and filling == 0.0 and throwing == 0.0 and a.turn < 0.02 and a.aim == aim0 and not firing and not quiet


## One leg: hip and knee bent so that the ankle gets to f, the knee over the toes.
static func _leg(sk: Skeleton3D, i: int, hp: Vector3, hq: Quaternion, f: Vector3, yaw: float, up: float) -> void:
	var inv := hq.inverse()
	var d := inv * (f - hp) - Vector3(-HIP.x if i == 0 else HIP.x, HIP.y, 0.0)
	var l := clampf(d.length(), 0.12, LONG)
	var y := -d.normalized()
	var back := inv * Vector3(sin(yaw * 0.7), 0.0, cos(yaw * 0.7))
	var x := y.cross(back).normalized()
	var ha := acos(clampf((A2 + l * l - B2) / (2.0 * R.THIGH * l), -1.0, 1.0))
	var ka := PI - acos(clampf((A2 + B2 - l * l) / (2.0 * R.THIGH * R.SHIN), -1.0, 1.0))
	var q := Quaternion(Basis(x, y, x.cross(y))) * Quaternion(X, ha)
	if q.w < 0.0:
		q = -q
	var k := Quaternion(X, -ka)
	var ft := (hq * q * k).inverse() * Quaternion.from_euler(Vector3(-up, yaw, 0.0))
	if i == 0:
		sk.set_bone_pose_rotation(R.LEG_L, q)
		sk.set_bone_pose_rotation(R.KNEE_L, k)
		sk.set_bone_pose_rotation(R.FOOT_L, ft)
		sk.set_bone_pose_rotation(R.TOE_L, Quaternion(X, clampf(up, 0.0, 1.0)))
		sk.set_bone_pose_rotation(R.HIP_L, Quaternion(q.x, q.y, q.z, q.w + 1.0).normalized())
		sk.set_bone_pose_rotation(R.BEND_L, Quaternion(X, -ka * 0.5))
	else:
		sk.set_bone_pose_rotation(R.LEG_R, q)
		sk.set_bone_pose_rotation(R.KNEE_R, k)
		sk.set_bone_pose_rotation(R.FOOT_R, ft)
		sk.set_bone_pose_rotation(R.TOE_R, Quaternion(X, clampf(up, 0.0, 1.0)))
		sk.set_bone_pose_rotation(R.HIP_R, Quaternion(q.x, q.y, q.z, q.w + 1.0).normalized())
		sk.set_bone_pose_rotation(R.BEND_R, Quaternion(X, -ka * 0.5))


## Move from place to place along a list of [time, Vector3], softly.
static func _path(p: Array, t: float) -> Vector3:
	for i in range(1, p.size()):
		if t <= float(p[i][0]):
			var s := clampf((t - float(p[i - 1][0])) / (float(p[i][0]) - float(p[i - 1][0])), 0.0, 1.0)
			return (p[i - 1][1] as Vector3).lerp(p[i][1], s * s * (3.0 - 2.0 * s))
	return p[p.size() - 1][1]


## What the hands do. Nothing to work out while the gun stays where it is.
static func _hands(a: Rig, sp: float, ready: float, moving: bool, filling: float, throwing: float, hlp: float, t: float) -> void:
	if filling > 0.0 and throwing <= 0.0 and hlp <= 0.0:
		# a new magazine: the gun tips over, the left hand goes to the pouch, up to the gun, and back
		var k := smoothstep(0.0, 0.16, filling) * smoothstep(1.0, 0.86, filling)
		var to := a.aim_at.interpolate_with(a.low_at, ready).interpolate_with(a.port_at, sp)
		to = to.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.24, 0.16, -0.42)), a.aim_at.origin + Vector3(-0.01, -0.095, 0.060)), k)
		_hold(a, to, false, true)
		var on := to * (a.on_gun[0] as Transform3D)
		var mag := to * Transform3D((a.on_gun[0] as Transform3D).basis, Vector3(-0.075, -0.165, -0.075))
		if a.weapon == "lmg":
			mag.origin = to * Vector3(-0.100, -0.030, -0.040)
		elif a.weapon == "at_rocket":
			mag.origin = to * Vector3(-0.075, 0.060, -0.460)
		var belt := Vector3(-0.170, -0.360, -0.150)
		var h := on
		h.origin = _path([[0.0, on.origin], [0.10, on.origin], [0.30, belt], [0.40, belt], [0.58, mag.origin + Vector3(0, -0.05, 0)], [0.66, mag.origin], [0.74, mag.origin], [0.92, on.origin], [1.0, on.origin]], filling)
		h.basis = Basis(Quaternion(on.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(Vector3(0.5, 0.0, -0.3)) * on.basis.orthonormalized()), smoothstep(0.10, 0.30, filling) * smoothstep(0.58, 0.44, filling)))
		_reach(a, true, h, POLE_L)
		_grip(a, 0.5 * smoothstep(0.08, 0.2, filling) * smoothstep(0.42, 0.34, filling) + 0.35 * smoothstep(0.72, 0.76, filling) * smoothstep(0.92, 0.84, filling), 0.0)
		a.free_l = true
		return
	if throwing > 0.0:
		# the left hand keeps the gun, the right arm swings back and throws
		var k := smoothstep(0.0, 0.18, throwing) * smoothstep(1.0, 0.84, throwing)
		var to := a.aim_at.interpolate_with(a.port_at, sp).interpolate_with(Transform3D(Basis.from_euler(Vector3(0.10, 0.85, 0.35)), Vector3(0.02, -0.26, -0.245)), k)
		_hold(a, to, true, false)
		var on := to * (a.on_gun[1] as Transform3D)
		var h := on
		h.origin = _path([[0.0, on.origin], [0.14, Vector3(0.20, -0.22, -0.20)], [0.40, Vector3(0.40, 0.17, 0.16)], [0.48, Vector3(0.36, 0.27, 0.02)], [0.58, Vector3(0.17, 0.22, -0.44)], [0.70, Vector3(0.02, -0.12, -0.42)], [0.92, on.origin], [1.0, on.origin]], throwing)
		var up := smoothstep(0.16, 0.38, throwing) * smoothstep(0.70, 0.56, throwing)
		var qb := Quaternion(on.basis.orthonormalized())
		h.basis = Basis(qb.slerp(Quaternion(R.hang(Vector3(0.0, 0.9, -0.25 - 0.8 * smoothstep(0.45, 0.6, throwing)), Vector3(0.2, 0, 1))), up))
		_reach(a, false, h, Vector3(0.9, -0.55 + 0.5 * up, 0.5))
		_grip(a, 0.0, 0.9 * smoothstep(0.50, 0.56, throwing) * smoothstep(0.92, 0.76, throwing))
		a.free_r = true
		return
	if hlp > 0.0:
		# bent over somebody, both hands on him; the gun hangs on its strap
		var to := a.aim_at.interpolate_with(Transform3D(Basis.from_euler(Vector3(-0.95, 0.75, 0.2)), Vector3(0.07, -0.30, -0.185)), hlp)
		_hold(a, to, hlp < 0.3, hlp < 0.3)
		if hlp >= 0.3:
			var k := (hlp - 0.3) / 0.7
			var push := sin(t * 5.2) * 0.022
			for left: bool in [true, false]:
				var on := to * (a.on_gun[0 if left else 1] as Transform3D)
				var s := -1.0 if left else 1.0
				var h := Transform3D(R.hang(Vector3(-0.25 * s, -0.75, -0.65), Vector3(0.2 * s, 0.6, -0.8)), Vector3(0.105 * s, -0.33 + push * s, -0.40 + push * 0.6))
				h = on.interpolate_with(h, k)
				_reach(a, left, h, Vector3(0.75 * s, -0.7, 0.35))
			_grip(a, 0.55 * k, 0.85 * k)
		a.free_l = true
		a.free_r = true
		return
	if a.free_l or a.free_r:
		a.free_l = false
		a.free_r = false
		_grip(a, 0.0, 0.0)
		moving = true
	if moving:
		var to := a.aim_at if ready <= 0.0 else a.aim_at.interpolate_with(a.low_at, ready)
		_hold(a, to if sp <= 0.0 else (a.port_at if sp >= 1.0 else to.interpolate_with(a.port_at, sp)))


# ================================================================= free hands
static func _soft(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## How much of each friendly thing there is now, and the posture that brings his hand to the animal.
static func _quiet(a: Rig, st: Dictionary, dt: float, busy: bool, walking: bool) -> void:
	var pet := clampf(float(st.get("pet", 0.0)), 0.0, 1.0) if st.has("pet_at") and not walking else 0.0
	var wave_: bool = st.get("wave", false)
	var salute: bool = st.get("salute", false)
	var kneel := bool(st.get("kneel", false)) and not walking
	var at := Vector3.ZERO
	if pet > 0.0:
		at = (st["pet_at"] as Vector3) / a.size
		if not at.is_finite():
			pet = 0.0
		elif at.distance_squared_to(a.pet_p) > 0.0004 or kneel != a.pet_kn:
			a.pet_p = at
			a.pet_kn = kneel
			a.goal = posture(at, kneel)
			a.pet_up = kneel and a.goal.x < -5.0             # too high for somebody on his knee: he stands up for it
			if a.pet_up:
				a.goal = posture(at, false)
			if a.pw <= 0.0:
				a.bent = a.goal
		if a.pet_up:
			kneel = false
	a.bent = a.bent.lerp(a.goal, minf(1.0, dt * 5.0))
	var free: bool = (bool(st.get("slung", false)) or pet > 0.0 or wave_ or salute or kneel or a.pw > 0.0 or a.wv > 0.0 or a.sl > 0.0 or a.kn > 0.0) and not busy
	if free and a.fr <= 0.0 and a.weapon != "":
		(a.root.get_meta("strap") as Callable).call(a)
		var b: Transform3D = (a.root.get_meta("back") as Callable).call(a.weapon, a.pack, a.slung.visible)
		b.origin.y -= 0.40
		a.back_to = Transform3D(Basis(Vector3.UP, -R.TURN), Vector3.ZERO) * b
	a.fr = move_toward(a.fr, 1.0 if free else 0.0, dt / 1.10)
	var ok := a.fr > 0.66 or a.weapon == ""                  # his right hand is off the gun
	a.kn = move_toward(a.kn, 1.0 if kneel else 0.0, dt / 0.75)
	a.pw = move_toward(a.pw, pet if ok and a.wv <= 0.0 and a.sl <= 0.0 else 0.0, dt / 0.65)
	a.sl = move_toward(a.sl, 1.0 if salute and ok and a.pw <= 0.0 and a.wv <= 0.0 else 0.0, dt / 0.42)
	a.wv = move_toward(a.wv, 1.0 if wave_ and not salute and ok and a.pw <= 0.0 and a.sl <= 0.0 else 0.0, dt / 0.50)
	if a.strap:
		a.strap.visible = a.fr > 0.62
	# what he looks at, as a direction from his eyes
	var see := st.has("look_at") or pet > 0.0
	if see:
		var p: Vector3 = (st["look_at"] as Vector3) / a.size if st.has("look_at") else at
		var from := a.sk.get_bone_pose_position(R.HIPS) + Vector3(0, 0.70, -0.05 - 0.4 * a.bent.x * a.pw)
		from.y -= 0.30 * a.bent.x * a.pw
		var d := (p - from).normalized()
		if d.is_finite() and d != Vector3.ZERO:
			if a.lk <= 0.0:
				a.look_dir = d
			elif a.look_dir.dot(d) > -0.95:
				a.look_dir = a.look_dir.slerp(d, minf(1.0, dt * 6.0)).normalized()
			else:
				a.look_dir = d
	a.lk = move_toward(a.lk, 1.0 if see else 0.0, dt / 0.55)
	if a.lk <= 0.0:
		_gaze(a, Vector2.ZERO)


## Head and eyes towards look_dir: the head does most of it, as far as a neck goes, the eyes the rest.
static func _look(a: Rig, chest: Quaternion, stiff: float) -> Quaternion:
	var d := chest.inverse() * a.look_dir
	var yaw := atan2(-d.x, -d.z)
	var pit := asin(clampf(d.y, -1.0, 1.0))
	var y := clampf(yaw * 0.80, -1.12, 1.12)
	var p := clampf(pit * 0.86, -0.72, 0.98)
	_gaze(a, Vector2(clampf(sin(clampf(yaw - y, -1.2, 1.2)) * 2.13, -0.85, 0.85), clampf(sin(clampf(pit - p, -1.2, 1.2)) * 2.13, -0.55, 0.45)) * _soft(a.lk) * (1.0 - stiff * 0.5))
	return chest * Quaternion.from_euler(Vector3(p, y, -y * 0.10))


static func _gaze(a: Rig, g: Vector2) -> void:
	if g.distance_squared_to(a.gaze) > 0.0004 or g == Vector2.ZERO and a.gaze != Vector2.ZERO:
		a.gaze = g
		a.mesh.set_instance_shader_parameter("gaze", g)


## How a hand lies: fingers along f, the palm facing d (the soldier's own space).
static func _palm(f: Vector3, d: Vector3, left: bool) -> Basis:
	f = f.normalized()
	d = (d - f * d.dot(f)).normalized()
	var x := d if left else -d
	return Basis(x, -f, x.cross(-f))


## The middle of the open palm and the tip of the middle finger, from the wrist (hand bone).
const PALM := Vector3(-0.0215, -0.078, 0.0)
const TIP := Vector3(-0.012, -0.178, -0.008)


## The stroking hand on a point: [how it lies, which way it strokes, where the wrist is].
static func _stroke(p: Vector3, high: float) -> Array:
	var ahead := Vector3(p.x * 0.7, 0.0, minf(p.z, -0.05)).normalized()
	var h := smoothstep(-0.48, 0.36, p.y - high)              # low: the palm comes down on a back; high: it lies against a neck
	var d := (Vector3.DOWN * (1.0 - h) + ahead * (0.42 + 0.80 * h)).normalized()
	var f := ahead * (1.0 - 0.75 * h) + Vector3.UP * (0.22 + 0.78 * h) + Vector3.UP.cross(ahead) * 0.40
	var b := _palm(f - d * f.dot(d), d, false)
	return [b, -b.y, p - b * PALM]


## The back foot when he bends: how far its heel comes up.
static func _heel(drop: float, step: float) -> float:
	return clampf(step * 2.4 + drop * 1.5, 0.0, 1.0) if drop >= 0.0 else 0.62


## Lean, drop (below zero: on his toes), step and turn that bring the right shoulder within easy reach of p.
## x = -9: he can't get there.
static func posture(p: Vector3, kneel: bool) -> Vector4:
	var best := Vector4(-9, 0, 0, 0)
	var least := 1e9
	for m in 3:
		if best.x > -5.0:                       # no need to twist further
			break
		var turn := clampf(atan2(-p.x, -minf(p.z, -0.1)), -0.9, 0.9) * 0.55 + 0.22 + m * 0.24
		for i in 11:
			var lean := lerpf(-0.05, 1.50, i / 10.0)
			var hq := Quaternion.from_euler(Vector3(-0.02 - lean * (0.30 if kneel else 0.55), turn * (0.25 if kneel else 0.5), 0))
			var up := hq * Vector3(0, 0.08, 0) + Quaternion.from_euler(Vector3(-(0.16 if kneel else 0.0) - lean, turn, 0)) * Vector3(R.SHOULDER.x, 0.40, 0)
			for j in range(0 if kneel else -1, 1 if kneel else 9):
				var drop := j * 0.070 if j >= 0 else -0.055
				for k in 12:
					var step := k * 0.045
					var hip := Vector3(0, 0.940 - drop, 0.012 - step * 0.80)
					if kneel:
						var kz := 0.105 - step
						hip = Vector3(0.004, 0.095 + sqrt(maxf(A2 - (kz + 0.198) * (kz + 0.198), 0.0)), kz)
					var s := hip + up
					var near := s.distance_squared_to(p)
					if near > 0.42 or near < 0.01:
						continue
					var w: Array = _stroke(p, s.y)
					var far := ((w[2] as Vector3) + (w[1] as Vector3) * 0.03).distance_to(s)
					if far > 0.545 or far < 0.16:
						continue
					if drop > 0.2:
						# his back knee must stay off the ground
						var h := _heel(drop, step)
						var az := 0.040 + drop * 0.12 - (BALL - (BALL * cos(h) - ANKLE * sin(h))) - hip.z
						var ay := ANKLE * cos(h) + BALL * sin(h) - (hip.y - 0.03)
						var l := sqrt(az * az + ay * ay)
						if l > LONG or (hip.y - 0.03) + ay * 0.5 - az / l * sqrt(maxf(0.1764 - l * l * 0.25, 0.0)) < 0.085:
							continue
					var cost := lean * lean * 0.9 + drop * drop * (5.0 if drop > 0.0 else 40.0) + step * step * 3.0 + m * 0.05 + maxf(far - 0.49, 0.0) * 6.0 + maxf(0.30 - far, 0.0) * 3.0
					if cost < least:
						least = cost
						best = Vector4(lean, drop, step, turn)
	if best.x < -5.0 and not kneel:            # out of reach: as near as he gets
		best = Vector4(0.3 if p.y > 1.2 else 1.2, -0.055 if p.y > 1.2 else 0.42, 0.36, 0.5)
	return best


## Both hands free. fr: how far the gun is on its way to his back (it goes round his right side; the right hand takes it there).
static func _loose(a: Rig, fr: float, kn: float, pw: float, sl: float, wave: float, mov: float, run: float, sp: float, breathe: float, ready: float, hp: Vector3, hq: Quaternion, chest: Transform3D, neck: Vector3, head: Quaternion) -> void:
	var inv := chest.affine_inverse()
	var on := Quaternion(Vector3.UP, -R.TURN)                # chest space to the arms' own
	var gun := Transform3D.IDENTITY
	if a.weapon != "":
		var front := a.aim_at.interpolate_with(a.low_at, ready).interpolate_with(a.port_at, sp)
		var side := Transform3D(Basis.from_euler(Vector3(-1.10, 0.10, -0.15)), Vector3(0.335, -0.215, -0.060))
		if fr < 0.60:
			gun = front.interpolate_with(side, _soft(minf(fr / 0.48, 1.0)))
		else:
			var k := _soft((fr - 0.60) / 0.40)
			gun = side.interpolate_with(a.back_to, k)
			gun.origin += on * Vector3(0.10, 0.0, 0.10) * sin(PI * k)
		a.held = gun
		a.sk.set_bone_pose_position(R.HOLD, gun.origin)
		a.sk.set_bone_pose_rotation(R.HOLD, gun.basis.get_rotation_quaternion())
	var open_r := 0.45
	var open_l := 0.42
	for left: bool in [true, false]:
		var s := -1.0 if left else 1.0
		# hanging, swinging as he walks
		var k := wave * s * mov * (0.12 + 0.12 * run + 0.06 * sp)
		var up := run * mov * 0.17
		var p := Vector3((0.238 - 0.05 * up) * s, -0.538 + up + absf(k) * 0.25 + 0.003 * breathe, -0.055 - up * 0.9 + k)
		var b := R.hang(Vector3(-0.05 * s, -1.0 + up * 3.0, -0.16 - up * 3.5 + k * 1.5), Vector3(0.15 * s, 0.1, 1.0))
		var pole := on * Vector3(0.45 * s, -0.2, 1.0)
		var h := Transform3D(Basis(on) * b, on * p)
		if left:
			if kn > 0.0 or pw > 0.0:
				# the forearm over the front knee; or, bent low, the hand on it
				var ql := a.sk.get_bone_pose_rotation(R.LEG_L)
				var knee := hp + hq * (Vector3(-HIP.x, HIP.y, 0.0) + ql * Vector3(0, -R.THIGH, 0))
				if kn > 0.0:
					var w := knee + Vector3(0.105, 0.088, -0.070)
					var e := Transform3D(_palm(Vector3(0.70, -0.42, -0.50), Vector3(0.1, -1, 0.1), true), w)
					h = h.interpolate_with(inv * e, kn)
					pole = pole.lerp(inv.basis * Vector3(-0.75, 0.05, 0.75), kn)
					open_l = lerpf(open_l, 0.60, kn)
				var br := smoothstep(0.45, 0.80, a.bent.x) * pw * (1.0 - kn)
				if br > 0.0:
					var e := Transform3D(_palm(Vector3(0.35, -0.75, -0.45), Vector3(0.0, -0.5, 0.8), true), knee + Vector3(-0.005, 0.125, -0.075))
					h = h.interpolate_with(inv * e, br)
					pole = pole.lerp(inv.basis * Vector3(-0.8, 0.25, 0.4), br)
					open_l = lerpf(open_l, 0.85, br)
			if fr < 1.0 and a.weapon != "":
				var g := smoothstep(0.02, 0.42, fr)
				h = (gun * (a.on_gun[0] as Transform3D)).interpolate_with(h, g)
				pole = POLE_L.lerp(pole, g)
				open_l *= g
		else:
			if kn > 0.0:
				# on his own thigh
				var e := Transform3D(_palm(Vector3(-0.35, -0.45, -0.80), Vector3(-0.15, -1, 0.1), false), hp + Vector3(0.165, 0.030, -0.130))
				h = h.interpolate_with(inv * e, kn)
				pole = pole.lerp(inv.basis * Vector3(0.9, -0.1, 0.6), kn)
				open_r = lerpf(open_r, 0.75, kn)
			if pw > 0.0:
				var q: Array = _stroke(a.pet_p, (chest * R.shoulder(1.0)).y)
				# (at arm's length the strokes get shorter)
				var amp := 0.060 * smoothstep(0.562, 0.525, (q[2] as Vector3).distance_to(chest * R.shoulder(1.0)))
				var e := Transform3D(q[0], (q[2] as Vector3) + (q[1] as Vector3) * amp * sin(a.t * 2.3))
				h = h.interpolate_with(inv * e, pw)
				h.origin.y += 0.05 * sin(PI * pw)
				pole = pole.lerp(on * Vector3(0.75, -0.75, 0.25), pw)
				open_r = lerpf(open_r, 0.92, pw)
			if a.wv > 0.0:
				var w := _soft(a.wv)
				var c := sin(a.t * 5.4)
				var e := Transform3D(_palm(Vector3(0.10 + 0.40 * c, 1.0, -0.10), Vector3(0.05, 0.0, -1.0), false), Vector3(0.385 + 0.050 * c, 0.235, -0.150))
				h = _over(h, Basis(on) * _palm(Vector3(0.15, 0.1, -1.0), Vector3(-1.0, -0.2, 0.0), false), Transform3D(Basis(on), Vector3.ZERO) * e, w)
				h.origin += on * Vector3(0.05, 0, -0.10) * sin(PI * w)
				pole = pole.lerp(on * Vector3(0.75, -0.80, 0.15), w)
				open_r = lerpf(open_r, 1.0, w)
			if sl > 0.0:
				# the tips of the fingers at the edge of the helmet
				var f := Vector3(-0.86, 0.47, -0.16).normalized()
				var bs := _palm(f, Vector3(-0.22, -0.70, -0.62), false)
				var e := Transform3D(Basis(head) * bs, neck + head * (EDGE - bs * TIP))
				h = _over(h, Basis(on) * _palm(Vector3(0.15, 0.1, -1.0), Vector3(-1.0, -0.2, 0.0), false), inv * e, sl)
				h.origin += on * Vector3(0.06, 0, -0.14) * sin(PI * sl)
				pole = pole.lerp(on * Vector3(1.0, -0.06, -0.10), sl)
				open_r = lerpf(open_r, 1.0, sl)
			if fr < 1.0 and a.weapon != "":
				var g := smoothstep(0.48, 0.80, fr)
				h = (gun * (a.on_gun[1] as Transform3D)).interpolate_with(h, g)
				h.origin += on * Vector3(0.14, 0.0, -0.02) * sin(PI * g)
				pole = POLE_R.lerp(pole, g)
				open_r *= g
		_reach(a, left, h, pole)
	_grip(a, open_l, open_r)
	a.free_l = true                          # (when the gun comes back, the hands go on it afresh)
	a.free_r = true


## From one hand to another far round: past a hand held out in front, so it never has to choose which way to turn.
static func _over(from: Transform3D, by: Basis, to: Transform3D, w: float) -> Transform3D:
	var m := Quaternion(by.orthonormalized())
	var q := Quaternion(from.basis.orthonormalized()).slerp(m, _soft(w * 2.0)) if w < 0.5 else m.slerp(Quaternion(to.basis.orthonormalized()), _soft(w * 2.0 - 1.0))
	return Transform3D(Basis(q), from.origin.lerp(to.origin, w))


## Where the fingertips go in a salute, from the joint of the neck: the helmet's edge over the right eye.
const EDGE := Vector3(0.090, 0.166, -0.080)


## Caught: both wrists together in front of the belt.
static func _bare(a: Rig, breathe: float) -> void:
	var on := Quaternion(Vector3.UP, -R.TURN)                # chest space to the arms' own
	for left: bool in [true, false]:
		var s := -1.0 if left else 1.0
		var p := Vector3(0.036 * s, -0.435 + 0.004 * breathe, -0.215)
		var b := R.hang(Vector3(-0.12 * s, -0.66, -0.72), Vector3(0.0, -0.7, 0.65))
		_reach(a, left, Transform3D(Basis(on) * b, on * p), on * Vector3(0.75 * s, -0.55, 0.65))
	_grip(a, 0.35, 0.45)
	var n := Vector3(0, -0.60, -0.80)
	a.sk.set_bone_pose_position(R.HOLD, on * Vector3(0, -0.443 + 0.004 * breathe, -0.226))
	a.sk.set_bone_pose_rotation(R.HOLD, on * Quaternion(Basis(Vector3.RIGHT, (-n).cross(Vector3.RIGHT).normalized(), -n).orthonormalized()))


## Thrown through the air by somebody much stronger: over and over, slowly, arms and legs going round like a beetle's.
static func _tumble(a: Rig, dt: float) -> void:
	var sk := a.sk
	a.flew += dt
	a.t += dt
	var t := a.flew
	a.gun.visible = false
	a.slung.visible = false
	var w := minf(1.0, t / 0.25)
	var turn := Quaternion.from_euler(Vector3(-1.15 * w - t * 1.5, t * 0.9, 0.35 * sin(t * 1.3) * w))
	var mid := Vector3(0, 1.0, 0)
	sk.set_bone_pose_rotation(R.BODY, turn)
	sk.set_bone_pose_position(R.BODY, mid - turn * mid)
	var hq := Quaternion.from_euler(Vector3(0.08 * sin(t * 5.0), 0.0, 0.10 * sin(t * 4.1)))
	var hp := Vector3(0, 0.93, 0)
	sk.set_bone_pose_position(R.HIPS, hp)
	sk.set_bone_pose_rotation(R.HIPS, hq)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var c := t * 9.0 + PI * i
		_leg(sk, i, hp, hq, Vector3(s * (0.24 + 0.05 * sin(c * 0.7)), 0.30 + 0.12 * sin(c + 1.2), -0.16 + 0.34 * sin(c)), -s * 0.3, 0.4)
	sk.set_bone_pose_rotation(R.SPINE, Quaternion.from_euler(Vector3(0.12 * sin(t * 4.0), 0.15 * sin(t * 5.3), 0.12 * sin(t * 3.7))))
	sk.set_bone_pose_rotation(R.AIM, Quaternion(Vector3.UP, R.TURN))
	sk.set_bone_pose_position(R.AIM, Vector3(0, 0.40, 0))
	sk.set_bone_pose_rotation(R.NECK, Quaternion.from_euler(Vector3(0.18 * sin(t * 6.0), 0.35 * sin(t * 4.4), 0.12)))
	for left: bool in [true, false]:
		var s := -1.0 if left else 1.0
		var c := t * 10.5 + (0.0 if left else 2.2)
		var p := Vector3(s * (0.42 + 0.08 * sin(c * 0.6)), 0.12 + 0.26 * sin(c), -0.14 + 0.24 * cos(c) * s)
		var on := Quaternion(Vector3.UP, -R.TURN)
		_reach(a, left, Transform3D(Basis(on) * R.hang(Vector3(s * 0.6, 0.7 * sin(c + 0.6), -0.4), Vector3(0, -0.3, 1)), on * p), on * Vector3(s * 0.5, -0.8, 0.6))
	_grip(a, 0.8, 1.15)
	a.held = Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.3))


## Back on the ground (or lying on it): straight again.
static func _land(a: Rig) -> void:
	a.flew = 0.0
	a.sk.set_bone_pose_rotation(R.BODY, Quaternion.IDENTITY)
	a.sk.set_bone_pose_position(R.BODY, Vector3.ZERO)
	_grip(a, 0.0, 0.0)
	(a.root.get_meta("take") as Callable).call(a, a.weapon)


static func _mark(a: Rig, chest: Transform3D) -> void:
	var g := chest * a.held
	g.origin *= a.size
	a.mz1.transform = Transform3D(g.basis, g * (a.muzzle * a.size))
	a.mz2.transform = Transform3D(g.basis, g * (a.muzzle2 * a.size))


# ================================================================= key poses
## A whole pose: hp, hr: the hips (metres, radians); s, n: chest and head (relative to the ground, radians); l, r: the ankles
## [place, heel up, turn of the foot, where the knee points]; al, ar: the hands [place, which way the hand points, where
## the elbow points, how open]. All in the soldier's own space, on the ground at y = 0.
const POSES := {
	# sitting wounded: one leg out, leaning on the right hand, the left hand on his side
	"sit": {"hp": Vector3(0.0, 0.125, 0.10), "hr": Vector3(0.34, 0.12, 0.05), "s": Vector3(0.30, 0.02, 0.07), "n": Vector3(-0.18, 0.12, 0.10),
		"l": [Vector3(-0.15, 0.085, -0.645), -0.35, 0.22, Vector3(-0.1, 1, -0.3)], "r": [Vector3(0.15, 0.080, -0.335), 0.0, -0.15, Vector3(0.12, 1, -0.4)],
		"al": [Vector3(0.115, 0.335, -0.100), Vector3(0.80, -0.25, 0.10), Vector3(-0.9, -0.2, -0.5), 0.25], "ar": [Vector3(0.315, 0.085, 0.340), Vector3(0.35, -0.55, 0.75), Vector3(0.6, 0.1, 0.8), 0.9]},
	# the gentle one: dizzy, a hand on the helmet, the other one waving
	"dizzy": {"hp": Vector3(0.0, 0.125, 0.06), "hr": Vector3(0.10, 0.0, 0.0), "s": Vector3(0.02, 0.0, 0.05), "n": Vector3(0.02, 0.0, 0.12),
		"l": [Vector3(-0.19, 0.082, -0.44), 0.0, 0.35, Vector3(-0.5, 1, -0.3)], "r": [Vector3(0.19, 0.082, -0.47), 0.0, -0.35, Vector3(0.5, 1, -0.3)],
		"al": [Vector3(-0.215, 0.880, 0.010), Vector3(0.62, 0.62, -0.02), Vector3(-1.0, -0.2, -0.1), 0.6], "ar": [Vector3(0.36, 0.930, -0.130), Vector3(0.10, 1.0, -0.12), Vector3(0.9, -0.5, 0.2), 1.15]},
	# out of the game, gently: he has sat down, arms on his knees
	"out": {"hp": Vector3(0.0, 0.125, 0.06), "hr": Vector3(0.06, 0.0, 0.0), "s": Vector3(-0.30, 0.0, 0.0), "n": Vector3(-0.55, 0.06, 0.05),
		"l": [Vector3(-0.17, 0.082, -0.44), 0.0, 0.30, Vector3(-0.35, 1, -0.3)], "r": [Vector3(0.17, 0.082, -0.46), 0.0, -0.30, Vector3(0.35, 1, -0.3)],
		"al": [Vector3(-0.160, 0.420, -0.400), Vector3(0.1, -0.85, -0.45), Vector3(-0.8, 0.1, 0.4), 0.5], "ar": [Vector3(0.160, 0.425, -0.410), Vector3(-0.1, -0.85, -0.45), Vector3(0.8, 0.1, 0.4), 0.9]},
	# on the way down
	"buckle": {"hp": Vector3(0.0, 0.62, 0.05), "hr": Vector3(-0.12, 0.05, 0.05), "s": Vector3(-0.42, -0.05, 0.10), "n": Vector3(-0.55, 0.1, 0.10),
		"l": [Vector3(-0.13, 0.080, -0.10), 0.0, 0.15, Vector3(-0.1, 0.3, -1)], "r": [Vector3(0.14, 0.135, 0.17), 0.7, -0.2, Vector3(0.1, 0.3, -1)],
		"al": [Vector3(-0.27, 0.60, -0.20), Vector3(0.0, -1.0, -0.3), Vector3(-0.8, 0.0, 0.6), 0.4], "ar": [Vector3(0.28, 0.58, -0.16), Vector3(0.0, -1.0, -0.2), Vector3(0.8, 0.0, 0.6), 0.8]},
	"kneel": {"hp": Vector3(0.0, 0.50, 0.06), "hr": Vector3(-0.05, 0.0, 0.0), "s": Vector3(-0.35, 0.0, 0.05), "n": Vector3(-0.60, 0.1, 0.05),
		"l": [Vector3(-0.13, 0.130, 0.29), 1.25, 0.05, Vector3(-0.1, -0.3, -1)], "r": [Vector3(0.13, 0.130, 0.29), 1.25, -0.05, Vector3(0.1, -0.3, -1)],
		"al": [Vector3(-0.26, 0.52, -0.16), Vector3(0.0, -1.0, -0.2), Vector3(-0.8, 0.0, 0.6), 0.4], "ar": [Vector3(0.27, 0.50, -0.16), Vector3(0.0, -1.0, -0.2), Vector3(0.8, 0.0, 0.6), 0.8]},
	"seat": {"hp": Vector3(0.0, 0.14, 0.26), "hr": Vector3(0.30, 0.05, 0.05), "s": Vector3(0.15, 0.0, 0.05), "n": Vector3(-0.30, 0.1, 0.05),
		"l": [Vector3(-0.14, 0.080, -0.30), 0.0, 0.2, Vector3(-0.2, 1, -0.5)], "r": [Vector3(0.14, 0.080, -0.16), 0.0, -0.2, Vector3(0.2, 1, -0.5)],
		"al": [Vector3(-0.33, 0.26, 0.20), Vector3(-0.2, -0.9, 0.3), Vector3(-0.8, 0.2, 0.6), 0.6], "ar": [Vector3(0.33, 0.26, 0.22), Vector3(0.2, -0.9, 0.3), Vector3(0.8, 0.2, 0.6), 0.9]},
	# lying: on the back with a knee up; on the front; on either side; sitting, slumped forward
	"back": {"hp": Vector3(0.0, 0.120, 0.22), "hr": Vector3(1.50, 0.05, 0.0), "s": Vector3(1.43, 0.05, 0.05), "n": Vector3(1.30, 0.45, 0.10),
		"l": [Vector3(-0.19, 0.085, -0.585), -0.45, 0.55, Vector3(-0.3, 1, -0.1)], "r": [Vector3(0.17, 0.080, -0.17), 0.0, -0.35, Vector3(0.35, 1, -0.4)],
		"al": [Vector3(-0.60, 0.060, 0.52), Vector3(-0.85, -0.10, -0.40), Vector3(-0.3, 0.2, 1), 0.7], "ar": [Vector3(0.24, 0.265, 0.40), Vector3(-0.75, 0.05, -0.35), Vector3(1.0, 0.0, 0.3), 0.8], "face_up": 1.0},
	"front": {"hp": Vector3(0.0, 0.130, -0.02), "hr": Vector3(-1.50, 0.0, 0.0), "s": Vector3(-1.44, 0.03, 0.0), "n": Vector3(-1.38, 0.0, -0.95),
		"l": [Vector3(-0.13, 0.115, 0.80), 1.45, 0.15, Vector3(-0.2, -1, 0.0)], "r": [Vector3(0.20, 0.110, 0.70), 1.45, -0.45, Vector3(0.7, -0.7, -0.2)],
		"al": [Vector3(-0.38, 0.045, -0.86), Vector3(0.30, -0.05, -0.90), Vector3(-1.0, 0.1, -0.1), 0.5], "ar": [Vector3(0.42, 0.045, -0.36), Vector3(-0.25, -0.05, -0.85), Vector3(1.0, 0.3, 0.3), 0.9]},
	"right": {"hp": Vector3(0.04, 0.165, 0.10), "hr": Vector3(-0.20, 0.0, -1.44), "s": Vector3(-0.28, 0.0, -1.36), "n": Vector3(-0.40, 0.0, -1.50),
		"l": [Vector3(-0.56, 0.085, -0.30), 0.2, 0.0, Vector3(0.0, -0.05, -1)], "r": [Vector3(-0.72, 0.070, 0.06), 0.4, 0.0, Vector3(-0.2, 0.0, -1)],
		"al": [Vector3(0.40, 0.055, -0.36), Vector3(0.35, -0.15, -0.75), Vector3(-0.4, 0.8, -0.6), 0.5], "ar": [Vector3(0.80, 0.050, -0.42), Vector3(0.65, -0.02, -0.60), Vector3(0.6, 0.0, 0.8), 0.9], "over": -1.0},
	"left": {"hp": Vector3(-0.04, 0.165, 0.10), "hr": Vector3(-0.10, 0.0, 1.44), "s": Vector3(-0.22, 0.0, 1.36), "n": Vector3(-0.50, 0.0, 1.48),
		"r": [Vector3(0.44, 0.085, -0.36), 0.2, 0.0, Vector3(0.0, -0.05, -1)], "l": [Vector3(0.70, 0.070, 0.10), 0.6, 0.0, Vector3(0.1, 0.0, -1)],
		"ar": [Vector3(-0.30, 0.055, -0.40), Vector3(-0.25, -0.15, -0.75), Vector3(0.4, 0.8, -0.6), 0.9], "al": [Vector3(-0.86, 0.050, -0.34), Vector3(-0.75, -0.02, -0.50), Vector3(-0.6, 0.0, 0.8), 0.5], "over": 1.0},
	"slump": {"hp": Vector3(0.0, 0.125, 0.16), "hr": Vector3(-0.05, 0.10, 0.03), "s": Vector3(-0.62, 0.06, 0.10), "n": Vector3(-1.05, 0.10, 0.12),
		"l": [Vector3(-0.21, 0.085, -0.60), -0.35, 0.35, Vector3(-0.4, 1, -0.1)], "r": [Vector3(0.22, 0.085, -0.52), -0.25, -0.40, Vector3(0.4, 1, -0.2)],
		"al": [Vector3(-0.24, 0.075, -0.18), Vector3(-0.1, -0.45, -0.70), Vector3(-0.8, 0.4, 0.4), 0.6], "ar": [Vector3(0.25, 0.075, -0.14), Vector3(0.1, -0.45, -0.70), Vector3(0.8, 0.4, 0.4), 0.9]},
}
## [seconds, pose] in order; the last pose stays. gun: where it comes to rest [place, which way it points].
const CLIPS := {
	"sit": {"keys": [[0.0, "buckle"], [0.42, "seat"], [0.80, "sit"]], "gun": [Vector3(0.46, 0.026, -0.22), 0.5]},
	"dizzy": {"keys": [[0.0, "buckle"], [0.45, "seat"], [0.95, "dizzy"]], "gun": [Vector3(0.46, 0.026, -0.10), 0.4]},
	"out": {"keys": [[0.0, "buckle"], [0.38, "seat"], [0.78, "out"]], "gun": [Vector3(0.44, 0.026, -0.16), 0.3]},
	"back": {"keys": [[0.0, "buckle"], [0.38, "seat"], [0.78, "back"]], "gun": [Vector3(0.52, 0.026, 0.16), 0.8]},
	"front": {"keys": [[0.0, "buckle"], [0.36, "kneel"], [0.86, "front"]], "gun": [Vector3(0.40, 0.026, -0.62), -0.5]},
	"right": {"keys": [[0.0, "buckle"], [0.34, "kneel"], [0.80, "right"]], "gun": [Vector3(0.30, 0.026, -0.70), 1.2]},
	"left": {"keys": [[0.0, "buckle"], [0.34, "kneel"], [0.80, "left"]], "gun": [Vector3(0.36, 0.026, -0.36), -0.2]},
	"slump": {"keys": [[0.0, "buckle"], [0.42, "seat"], [0.98, "slump"]], "gun": [Vector3(0.50, 0.026, -0.10), 0.5]},
}
const FALLS := ["back", "front", "right", "left", "slump"]


## A key pose as bone turns, made once: [Quaternion for every bone in KEYED, place of the hips].
static func pose(id: String, pack := 0.0) -> Array:
	var key := id if pack < 0.12 or id != "back" else id + "+"
	if _poses.has(key):
		return _poses[key]
	var d: Dictionary = POSES[id]
	var o := {}
	var hp: Vector3 = d["hp"]
	var hq := Quaternion.from_euler(d["hr"])
	var hr: Vector3 = d["hr"]
	if absf(hr.z) > 1.0:                     # lying on a side: bend forward first, then roll over
		hq = Quaternion(Vector3.BACK, hr.z) * Quaternion.from_euler(Vector3(hr.x, hr.y, 0))
	var turn := func(e: Vector3) -> Quaternion:
		return Quaternion(Vector3.BACK, e.z) * Quaternion.from_euler(Vector3(e.x, e.y, 0)) if absf(e.z) > 1.0 else Quaternion.from_euler(e)
	var chest: Quaternion = turn.call(d["s"])
	var nd: Vector3 = d["n"]
	var head: Quaternion = turn.call(nd)
	if id == "front":
		head = chest * Quaternion.from_euler(Vector3(0.12, nd.z, 0.0))
	if key.ends_with("+"):                   # a pack under him: the chest lies higher
		chest = Quaternion.from_euler((d["s"] as Vector3) - Vector3(0.30, 0, 0))
		hq = Quaternion.from_euler(hr - Vector3(0.18, 0, 0))
	o[R.HIPS] = hq
	o[R.SPINE] = hq.inverse() * chest
	o[R.NECK] = chest.inverse() * head
	o[R.AIM] = Quaternion(Vector3.UP, R.TURN)
	var open_ := [0.0, 0.0]
	var qa := chest * Quaternion(Vector3.UP, R.TURN)
	var pa := hp + hq * Vector3(0, 0.08, 0) + chest * Vector3(0, 0.40, 0)
	for left: bool in [true, false]:
		var g: Array = d["l" if left else "r"]
		var inv := hq.inverse()
		var v := inv * ((g[0] as Vector3) - hp) - Vector3(-HIP.x if left else HIP.x, HIP.y, 0.0)
		var l := clampf(v.length(), 0.12, LONG)
		var y := -v.normalized()
		var fwd := inv * (g[3] as Vector3)
		var x := y.cross(-fwd).normalized()
		var ha := acos(clampf((A2 + l * l - B2) / (2.0 * R.THIGH * l), -1.0, 1.0))
		var ka := PI - acos(clampf((A2 + B2 - l * l) / (2.0 * R.THIGH * R.SHIN), -1.0, 1.0))
		var q := Quaternion(Basis(x, y, x.cross(y))) * Quaternion(X, ha)
		if q.w < 0.0:
			q = -q
		var k := Quaternion(X, -ka)
		var ft: Quaternion
		if d.has("over") or id == "front":
			ft = Quaternion(X, -float(g[1]) * 0.5)              # lying: the foot just hangs on
		else:
			ft = (hq * q * k).inverse() * Quaternion.from_euler(Vector3(-float(g[1]), g[2], 0.0))
		o[R.LEG_L if left else R.LEG_R] = q
		o[R.KNEE_L if left else R.KNEE_R] = k
		o[R.FOOT_L if left else R.FOOT_R] = ft
		o[R.TOE_L if left else R.TOE_R] = Quaternion(X, clampf(float(g[1]) * float(not d.has("over") and id != "front"), 0.0, 1.0))
		o[R.HIP_L if left else R.HIP_R] = Quaternion(q.x, q.y, q.z, q.w + 1.0).normalized()
		o[R.BEND_L if left else R.BEND_R] = Quaternion(X, -ka * 0.5)
		# the arm, seen from the chest
		var h: Array = d["al" if left else "ar"]
		var ia := qa.inverse()
		var s := R.shoulder(-1.0 if left else 1.0)
		var to := ia * ((h[0] as Vector3) - pa)
		var r := R.reach(s, to, ia * (h[2] as Vector3), R.UPPER, R.FORE)
		var qu := Quaternion(r[0] as Basis)
		var qe := Quaternion(X, float(r[1]))
		# the hand points along h[1], turned as the forearm is
		var fore := qu * qe
		var want := (fore.inverse() * (ia * (h[1] as Vector3))).normalized()
		var qh := Quaternion(Vector3.DOWN, want) if want.dot(Vector3.DOWN) > -0.98 else Quaternion.IDENTITY
		o[R.ARM_L if left else R.ARM_R] = qu
		o[R.ELBOW_L if left else R.ELBOW_R] = qe
		o[R.HAND_L if left else R.HAND_R] = qh
		var c := qu * _bind_arm[0 if left else 1]
		if c.w < 0.0:
			c = -c
		o[R.CAP_L if left else R.CAP_R] = Quaternion(c.x, c.y, c.z, c.w + 1.0).normalized()
		o[R.CROOK_L if left else R.CROOK_R] = Quaternion(X, (float(r[1]) - R.BIND_ELBOW) * 0.5)
		open_[0 if left else 1] = float(h[3]) * 0.8
	var list: Array[Quaternion] = []
	for b: int in KEYED:
		list.append((o[b] as Quaternion).normalized())
	_poses[key] = [list, hp, open_]
	return _poses[key]


## Falling, sitting and lying. Returns true when nothing of the living pose shows (it needn't be worked out).
static func _keyed(a: Rig, st: Dictionary, dt: float, dead: bool, down: bool) -> bool:
	var want := ""
	if dead or down:
		if bool(st.get("gentle", false)):
			want = "out" if dead else "dizzy"
		else:
			want = FALLS[absi(int(st.get("seed", a.seed_ * 7 + 3))) % FALLS.size()] if dead else "sit"
	if want != "" and a.flew > 0.0:
		_land(a)
	if want != "" and want != a.clip:
		if a.clip == "" or a.clip_w < 0.5:
			a.clip_t = 0.0
			a.gun_from = _gun_now(a)
			a.gun_free = 0.0
		else:
			a.clip_t = 0.42                  # already sitting: only the last part
		a.clip = want
		a.still = false
		a.calm = false
		a.owed = 0.0
		if a.strap:
			a.strap.visible = false
		_gaze(a, Vector2.ZERO)
		a.lift = -1.0
	if want == "" and a.clip == "":
		return false
	if a.still:
		return true
	a.clip_w = move_toward(a.clip_w, 1.0 if want != "" else 0.0, dt / (0.13 if want != "" else 0.55))
	if a.clip_w <= 0.0:                      # on his feet again
		a.clip = ""
		a.still = false
		_grip(a, 0.0, 0.0)
		_hold(a, a.aim_at)
		a.sk.set_bone_pose_position(R.RECOIL, Vector3.ZERO)
		return false
	if want == "" or a.clip_w < 1.0:
		# the living pose first; what follows is laid over it
		var w := a.clip_w
		a.clip_w = 0.0
		var clip := a.clip
		var calm := {"weapon": a.weapon, "crouch": st.get("crouch", 0.0), "speed": st.get("speed", 0.0) if want == "" else 0.0, "move": st.get("move", Vector2(0, 1)), "aim": 0.3}
		a.clip = ""
		if a.free_l or a.free_r or w > 0.0:
			_grip(a, 0.0, 0.0)
			_hold(a, a.aim_at)
		animate(a, calm, dt)
		a.clip = clip
		a.clip_w = w
	a.clip_t += dt if want != "" else 0.0
	a.t += dt if a.clip_w >= 1.0 else 0.0
	var c: Dictionary = CLIPS[a.clip]
	var keys: Array = c["keys"]
	var t := a.clip_t
	var i := 1
	while i < keys.size() - 1 and t > float(keys[i][0]):
		i += 1
	var s := clampf((t - float(keys[i - 1][0])) / (float(keys[i][0]) - float(keys[i - 1][0])), 0.0, 1.0)
	s = s * s * (3.0 - 2.0 * s) if i == keys.size() - 1 else s * (1.6 - 0.6 * s)
	var p0 := pose(keys[i - 1][1], a.pack)
	var p1 := pose(keys[i][1], a.pack)
	var q0: Array[Quaternion] = p0[0]
	var q1: Array[Quaternion] = p1[0]
	var sk := a.sk
	var w := a.clip_w * a.clip_w * (3.0 - 2.0 * a.clip_w)
	var hp := (p0[1] as Vector3).lerp(p1[1], s)
	var hq := Quaternion.IDENTITY
	for j in KEYED.size():
		var b: int = KEYED[j]
		var q := q0[j].slerp(q1[j], s)
		if w < 1.0:
			q = sk.get_bone_pose_rotation(b).slerp(q, w)
		if j == 0:
			hq = q
		sk.set_bone_pose_rotation(b, q)
	if w < 1.0:
		hp = sk.get_bone_pose_position(R.HIPS).lerp(hp, w)
	_grip(a, lerpf(p0[2][0], p1[2][0], s) * w, lerpf(p0[2][1], p1[2][1], s) * w)
	var done := i == keys.size() - 1 and s >= 1.0 and w >= 1.0
	sk.set_bone_pose_position(R.HIPS, hp)
	sk.set_bone_pose_position(R.AIM, Vector3(0, 0.40, 0))
	sk.set_bone_pose_position(R.RECOIL, Vector3.ZERO)
	sk.set_bone_pose_rotation(R.RECOIL, Quaternion.IDENTITY)
	if not done or a.lift < 0.0:             # nothing sinks into the ground on the way down
		var up := 0.0
		for q: Array in THICK:
			up = maxf(up, float(q[2]) - (sk.get_bone_global_pose(q[0]) * (q[1] as Vector3)).y)
		a.lift = up * w if want != "" or w < 1.0 else 0.0
		if done:
			a.lift = up
	hp.y += maxf(a.lift, 0.0)
	sk.set_bone_pose_position(R.HIPS, hp)
	if done and want != "":
		if a.clip == "sit":
			# he breathes hard
			var br := sin(a.t * 3.0)
			sk.set_bone_pose_rotation(R.SPINE, q1[7] * Quaternion.from_euler(Vector3(0.022 * br, 0.03 * sin(a.t * 0.8), 0.0)))
			sk.set_bone_pose_rotation(R.NECK, q1[8] * Quaternion.from_euler(Vector3(-0.03 * br, 0.22 * sin(a.t * 0.55), 0.05 * sin(a.t * 0.8))))
		elif a.clip == "dizzy":
			# the head goes round a little; the hand waves
			sk.set_bone_pose_rotation(R.NECK, q1[8] * Quaternion.from_euler(Vector3(0.10 * sin(a.t * 1.9), 0.15 * sin(a.t * 0.9), 0.10 * cos(a.t * 1.9))))
			sk.set_bone_pose_rotation(R.ELBOW_R, q1[14] * Quaternion(Vector3.BACK, 0.42 * sin(a.t * 6.5)))
			sk.set_bone_pose_rotation(R.HAND_R, q1[15] * Quaternion(Vector3.BACK, 0.25 * sin(a.t * 6.5 - 0.6)))
	# the gun slips out of his hands and lies beside him
	a.gun_free = minf(1.0, a.gun_free + dt / 0.45) if want != "" else maxf(0.0, a.gun_free - dt / 0.35)
	var g: Array = c["gun"]
	var rest := Transform3D(Basis(Vector3.UP, g[1]) * Basis(Vector3.BACK, PI * 0.5), g[0])
	var f := a.gun_free
	var fall := rest
	if f < 1.0:
		var from := a.gun_from if want != "" else _on_chest(a, hp, hq) * a.aim_at
		fall = from.interpolate_with(rest, f)
		fall.origin.y = lerpf(from.origin.y, rest.origin.y, f * f)
	var h := _on_chest(a, hp, hq).affine_inverse() * fall
	sk.set_bone_pose_position(R.HOLD, h.origin)
	sk.set_bone_pose_rotation(R.HOLD, h.basis.get_rotation_quaternion())
	a.held = h
	if done:
		_mark(a, _on_chest(a, hp, hq))
		if dead:
			a.still = true
	return want != "" and a.clip_w >= 1.0 or want == ""


## The chest bone (with the arms and the gun on it) in the soldier's space.
static func _on_chest(a: Rig, hp: Vector3, hq: Quaternion) -> Transform3D:
	var sk := a.sk
	var q := hq * sk.get_bone_pose_rotation(R.SPINE)
	var p := hp + hq * Vector3(0, 0.08, 0) + q * sk.get_bone_pose_position(R.AIM)
	q = q * sk.get_bone_pose_rotation(R.AIM)
	return Transform3D(Basis(q), p)


static func _gun_now(a: Rig) -> Transform3D:
	return _on_chest(a, a.sk.get_bone_pose_position(R.HIPS), a.sk.get_bone_pose_rotation(R.HIPS)) * a.held
