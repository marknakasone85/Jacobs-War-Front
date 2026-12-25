extends Node3D
## Your own hands and gun, seen through your eyes: a child of the player's Camera3D (see CONTRACT.md).
##   setup("blue");  show_weapon("rifle");  every frame: update(dt, {speed, sprint, crouch, aim, air, look})
##   fire()  reload(secs, empty)  throw_grenade()  muzzle()  sight_zoom()  is_scope()
##   show_weapon("rifle", {"optic": "x3", "muzzle": "suppressor"})   with what's on it (places and parts as in arms.gd)
##   carry([["rifle", fit], "p45"])   the guns you'll need soon: made in the background, so that changing never waits
##   scope_kind()   "" (the sniper rifle's own), "x3", "x10": which picture the HUD draws while you look through it
## The guns come from view_guns.gd, the hands from view_hand.gd. Everything that moves is worked out here every
## frame from a few springs and short lists of keys: nothing is stored as an animation.
## The flash, smoke and empty cases are view_fx.gd's.
## It draws with its own field of view and its own depth (view_mats.gd), so it never pokes into walls.

const Hand := preload("res://scripts/line/view_hand.gd")
const Guns := preload("res://scripts/line/view_guns.gd")
const Mats := preload("res://scripts/line/view_mats.gd")
const VM := preload("res://scripts/line/view_mesh.gd")
const Fx := preload("res://scripts/line/view_fx.gd")
const Extras := preload("res://scripts/line/view_extras.gd")

const AIM_TIME := 0.18
const LOWER := 0.16
const RAISE := 0.34
## throw_grenade(): the hand lets go this long after the call; the gun is back up after THROW.
const RELEASE := 0.26
const THROW := 0.95
const STAB := 0.62
const OFFER := 1.75
const WAIT := 0.7                   # a gun that isn't ready yet: this long hands stay down, then it's made on the spot
const SELF := ["rifle", "smg", "mg", "pistol", "p45", "p57"]           # their bolt or slide goes back and forward by itself
const SIDE := ["pistol", "p45", "p57"]                                 # magazine in the grip, a slide to pull
const Banana := preload("res://scripts/line/banana.gd")

signal grenade_released

## How each gun is held and how it behaves. hip / run: [position, turn] of the gun in front of the eye (metres,
## radians: up/down, left/right, roll). kick: back (m), up, side, roll (radians) for a shot from the hip. bolt: seconds
## until the slide is all the way back, begins to come forward, is home (if it isn't the usual quick one).
const FEEL := {
	"rifle": {"zoom": 1.5, "hip": [Vector3(0.114, -0.150, -0.320), Vector3(0.015, 0.035, -0.02)], "run": [Vector3(0.115, -0.160, -0.350), Vector3(0.22, 0.85, 0.42)],
		"kick": [0.020, 0.022, 0.008, 0.02], "stiff": 300.0, "shell": "rifle", "tilt": [Vector3(-0.034, 0.078, -0.030), Vector3(0.26, 0.20, -0.60)], "weight": 1.0},
	"smg": {"zoom": 1.35, "hip": [Vector3(0.100, -0.140, -0.270), Vector3(0.015, 0.045, -0.02)], "run": [Vector3(0.110, -0.150, -0.350), Vector3(0.24, 0.85, 0.40)],
		"kick": [0.013, 0.013, 0.009, 0.02], "stiff": 340.0, "shell": "pistol", "tilt": [Vector3(-0.030, 0.074, -0.040), Vector3(0.28, 0.20, -0.58)], "weight": 0.8},
	"mg": {"zoom": 1.5, "hip": [Vector3(0.115, -0.175, -0.255), Vector3(0.015, 0.030, -0.03)], "run": [Vector3(0.110, -0.185, -0.340), Vector3(0.14, 0.75, 0.32)],
		"kick": [0.024, 0.014, 0.011, 0.016], "stiff": 250.0, "shell": "rifle", "tilt": [Vector3(-0.045, 0.012, 0.030), Vector3(0.10, 0.10, -0.24)], "weight": 1.5},
	"sniper": {"zoom": 6.0, "scope": true, "hip": [Vector3(0.110, -0.155, -0.250), Vector3(0.015, 0.035, -0.02)], "run": [Vector3(0.115, -0.175, -0.340), Vector3(0.18, 0.85, 0.40)],
		"kick": [0.052, 0.085, 0.012, 0.03], "stiff": 150.0, "shell": "rifle", "tilt": [Vector3(-0.034, 0.058, -0.045), Vector3(0.20, 0.16, -0.70)], "weight": 1.3},
	"pistol": {"zoom": 1.25, "hip": [Vector3(0.080, -0.125, -0.400), Vector3(0.010, 0.040, 0.0)], "run": [Vector3(0.085, -0.150, -0.350), Vector3(0.50, 0.32, 0.12)],
		"kick": [0.018, 0.085, 0.012, 0.02], "stiff": 330.0, "shell": "pistol", "tilt": [Vector3(-0.026, 0.066, 0.030), Vector3(0.46, 0.16, -0.46)], "weight": 0.55},
	"shotgun": {"zoom": 1.25, "hip": [Vector3(0.105, -0.150, -0.265), Vector3(0.015, 0.035, -0.02)], "run": [Vector3(0.112, -0.160, -0.345), Vector3(0.20, 0.85, 0.42)],
		"kick": [0.055, 0.095, 0.014, 0.03], "stiff": 170.0, "shell": "shotgun", "tilt": [Vector3(-0.050, 0.060, 0.010), Vector3(0.12, 0.16, -1.15)], "weight": 1.1},
	"launcher": {"zoom": 1.8, "hip": [Vector3(0.156, -0.118, -0.235), Vector3(0.0, 0.03, -0.02)], "run": [Vector3(0.130, -0.170, -0.240), Vector3(0.45, 0.35, 0.10)],
		"kick": [0.075, 0.050, 0.016, 0.02], "stiff": 110.0, "shell": "", "tilt": [Vector3(-0.030, -0.060, 0.060), Vector3(-0.10, 0.42, -0.05)], "weight": 1.7},
	"p45": {"zoom": 1.25, "hip": [Vector3(0.080, -0.126, -0.400), Vector3(0.010, 0.040, 0.0)], "run": [Vector3(0.085, -0.150, -0.350), Vector3(0.50, 0.32, 0.12)],
		"kick": [0.024, 0.125, 0.014, 0.025], "stiff": 260.0, "shell": "p45", "tilt": [Vector3(-0.026, 0.066, 0.030), Vector3(0.46, 0.16, -0.46)], "weight": 0.7, "bolt": [0.026, 0.032, 0.088]},
	"p57": {"zoom": 1.3, "hip": [Vector3(0.080, -0.128, -0.400), Vector3(0.010, 0.040, 0.0)], "run": [Vector3(0.085, -0.152, -0.350), Vector3(0.50, 0.32, 0.12)],
		"kick": [0.012, 0.052, 0.009, 0.014], "stiff": 380.0, "shell": "p57", "tilt": [Vector3(-0.030, 0.070, 0.026), Vector3(0.40, 0.30, -0.62)], "weight": 0.5, "bolt": [0.019, 0.023, 0.062]},
	"wheel": {"zoom": 1.35, "hip": [Vector3(0.082, -0.148, -0.395), Vector3(0.012, 0.040, 0.0)], "run": [Vector3(0.088, -0.168, -0.350), Vector3(0.46, 0.34, 0.14)],
		"kick": [0.060, 0.330, 0.030, 0.060], "stiff": 120.0, "shell": "", "tilt": [Vector3(-0.060, 0.070, 0.050), Vector3(0.30, -0.12, -0.20)], "weight": 1.1},
	"gl40": {"zoom": 1.25, "hip": [Vector3(0.108, -0.142, -0.315), Vector3(0.030, 0.035, -0.02)], "run": [Vector3(0.115, -0.160, -0.350), Vector3(0.22, 0.85, 0.42)],
		"kick": [0.046, 0.085, 0.012, 0.03], "stiff": 140.0, "shell": "", "tilt": [Vector3(-0.050, 0.092, -0.050), Vector3(0.20, 0.26, -0.72)], "weight": 1.25},
}

const SHOULDER_R := Vector3(0.185, -0.235, 0.110)
const SHOULDER_L := Vector3(-0.175, -0.245, 0.060)
const POLE_R := Vector3(0.62, -1.0, 0.15)
const POLE_L := Vector3(-0.55, -1.0, 0.10)

var look := "blue"
var id := ""
var name_ := ""                     # its whole name, with what's on it: "rifle+x3" (view_guns.gd key)
var gun := {}                       # what Guns.build() returned for the gun in hand
var guns := {}                      # name -> the same, kept once built
var poses := {}                     # name -> finger poses solved for that gun
var arm_r: Hand
var arm_l: Hand

var _all: Node3D                    # everything you see (hidden behind the scope; the game hides `self` as it likes)
var _muz: Node3D
var _aim := 0.0
var _run := 0.0
var _crouch := 0.0
var _move := 0.0
var _phase := 0.0
var _clock := 0.0
var _air := false
var _air_t := 0.0
var _up := 1.0                      # 0 = gun out of sight below, 1 = up
var _next := ""
var _wait := 0.0                    # how long the next gun has kept us waiting
var _carried := false               # carry() has said which guns you have
var _turned := 0                    # revolver: how many chambers the cylinder has turned
var _trig := 0.0                    # trigger finger: 0 beside the guard, 1 on the trigger
var _pull := 0.0
var _bolt := 9.0                    # seconds since the last shot
var _locked := 0.0                  # bolt held back on an empty magazine
# springs: value and speed
var _kick := Vector4.ZERO           # back, up, side, roll
var _kick_v := Vector4.ZERO
var _sway := Vector3.ZERO           # lag behind the mouse: x turn, y pitch, z roll
var _sway_v := Vector3.ZERO
var _dip := 0.0
var _dip_v := 0.0
var _act := ""                      # reload, throw, cycle (bolt or pump by hand)
var _act_t := 0.0
var _act_len := 1.0
var _act_empty := false
var _act_n := 0
var _wait_cycle := -1.0
var _loaded := true                 # launcher: is there a rocket in it?
var _grenade: Node3D
var _banana: MeshInstance3D
var calm := false                  # gun down (level 5: a gorilla is looking at you)
var _calm := 0.0
var _fed := 0.0                     # the machine gun's belt: how many rounds have gone in, and how many should have
var _feed_to := 0
var _belt_left := 99
var skip: Array[RID] = []           # bodies the laser shines through (your own)
var _blade: Node3D
var _watch: Node3D
var _day := 0.0                     # the time of day when the watch was put on (seconds)
var _tick := -1
var _breath := 0.0                  # out of breath: 0 .. 1 after running
var _fidget := 6.0                  # until the left hand shifts its grip next
var fx: Fx
var _rng := RandomNumberGenerator.new()


# ================================================================= the contract
func setup(look_: String) -> void:
	look = look_
	_rng.seed = 7
	if _all:
		_all.queue_free()
	_all = Node3D.new()
	_all.name = "All"
	add_child(_all)
	arm_r = Hand.new()
	arm_r.setup(false, look)
	_all.add_child(arm_r.sk)
	arm_l = Hand.new()
	arm_l.setup(true, look)
	_all.add_child(arm_l.sk)
	if _muz == null:
		_muz = Node3D.new()
		_muz.name = "Muzzle"
		add_child(_muz)
	_grenade = _build_grenade()
	_grenade.visible = false
	_all.add_child(_grenade)
	_blade = Extras.knife()
	_blade.visible = false
	_all.add_child(_blade)
	_watch = Extras.watch()
	_all.add_child(_watch)
	var now := Time.get_time_dict_from_system()
	_day = float(int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"]))
	if fx == null:
		fx = Fx.new()
		fx.name = "Fx"
		add_child(fx)
		fx.setup(self)
	guns.clear()
	gun = {}
	id = ""
	name_ = ""


func _exit_tree() -> void:
	Guns.finish()
	if fx:
		fx.close()


## Put guns together now rather than when they're first drawn (after the first one, the rest are made
## in the background anyway).
func warm(ids: Array) -> void:
	for w: String in ids:
		_gun(w)


## The guns you have with you, the most urgent first: ids, or [id, fit], or the soldier's own list (guns.gd state()).
func carry(list: Array) -> void:
	var want := []
	for x in list:
		if x is Dictionary:
			want.append([str(x["id"]), x.get("fit", {})])
		else:
			want.append(x)
	_carried = true
	Guns.prepare(want, true)


func show_weapon(w: String, fit := {}) -> void:
	w = Guns.key(w, fit)
	if (w == name_ and _next == "") or w == _next:
		return
	if id == "":
		_swap(w)
		_up = 0.0
		if not _carried:
			Guns.prepare(Guns.ORDER)    # nobody has said which ones you have: all of them, in the background
		return
	_next = w
	_wait = 0.0
	if not guns.has(w):
		Guns.prepare([w], true)
	_act = ""
	_wait_cycle = -1.0


func fire() -> void:
	if gun.is_empty():
		return
	var f: Dictionary = FEEL[id]
	var k: Array = f["kick"]
	var soft := lerpf(1.0, 0.55, _aim) * lerpf(1.0, 0.85, _crouch)
	var push := sqrt(float(f["stiff"])) * 2.7 * _tame()
	var side := _rng.randf_range(-1.0, 1.0)
	_kick_v += Vector4(float(k[0]) * lerpf(1.0, 0.75, _aim), float(k[1]) * soft * _rng.randf_range(0.8, 1.2), float(k[2]) * side * soft, float(k[3]) * -side * soft) * push
	_bolt = 0.0
	_pull = 1.0
	_trig = 1.0
	_feed_to += 1
	_aim_muzzle((gun["root"] as Node3D).transform)
	fx.shot((gun["root"] as Node3D).transform, _aim)
	_run = minf(_run, 0.3)
	if _act == "cycle":
		_act = ""
	if id in ["sniper", "shotgun", "wheel"]:
		_wait_cycle = {"sniper": 0.17, "shotgun": 0.14, "wheel": 0.15}[id]
	elif id == "launcher":
		_loaded = false
	elif str(f["shell"]) != "":
		_eject(1.0)


func reload(secs: float, empty: bool) -> void:
	if gun.is_empty():
		return
	_act = "reload"
	_act_t = 0.0
	_act_len = maxf(secs, 0.4)
	_act_empty = empty
	_act_n = 0
	_wait_cycle = -1.0
	if empty and id in SELF:
		_locked = 1.0


func throw_grenade() -> void:
	if gun.is_empty():
		return
	_act = "throw"
	_act_t = 0.0
	_act_len = THROW
	_act_n = 0
	_wait_cycle = -1.0


## The knife: up and across with the left hand (it lands 0.17 s after the call).
func stab() -> void:
	if gun.is_empty():
		return
	_act = "stab"
	_act_t = 0.0
	_act_len = STAB
	_act_n = 0
	_wait_cycle = -1.0


## A banana on your open hand, held out. It's taken 1.15 s after the call.
func offer() -> void:
	if gun.is_empty():
		return
	if _banana == null:
		_banana = Banana.build(0)
		Guns._vm(_banana)
		_all.add_child(_banana)
	_act = "offer"
	_act_t = 0.0
	_act_len = OFFER
	_act_n = 0
	_wait_cycle = -1.0


func _offer(m: Dictionary) -> void:
	var t := _act_t
	m["left"] = [[0.0, "low"], [0.35, "gift"], [1.15, "gift2"], [1.35, "gift2"], [1.70, "low"], [OFFER, "fore"]]
	m["u"] = t
	_banana.visible = t > 0.02 and t < 1.15


func muzzle() -> Node3D:
	return _muz


func sight_zoom() -> float:
	return float(gun.get("zoom", FEEL[id]["zoom"])) if id != "" else 1.0


func is_scope() -> bool:
	if id == "":
		return false
	return str(gun["scope"]) != "" if gun.has("scope") else bool(FEEL[id].get("scope", false))


## Which scope you look through: "x3", "x10", or "" for the sniper rifle's own.
func scope_kind() -> String:
	return str(gun.get("scope", ""))


## A brake or a front grip on it: it jumps less.
func _tame() -> float:
	var fit: Dictionary = gun["fit"]
	return (0.70 if str(fit.get("muzzle", "")) == "brake" else 1.0) * (0.78 if str(fit.get("under", "")) == "grip" else 1.0)


## True while a reload, a throw or a swap is still running.
func busy() -> bool:
	return _act != "" or _next != "" or _up < 1.0


# ================================================================= guns
func _gun(w: String) -> Dictionary:
	w = Guns.key(w)
	if guns.has(w):
		return guns[w]
	var g := Guns.build(w)
	guns[w] = g
	var root: Node3D = g["root"]
	root.visible = false
	_all.add_child(root)
	poses[w] = g["poses"]
	return g


func _swap(w: String) -> void:
	if not gun.is_empty():
		(gun["root"] as Node3D).visible = false
	gun = _gun(w)
	(gun["root"] as Node3D).visible = true
	id = gun["id"]
	name_ = gun["key"]
	_next = ""
	_turned = 0
	_locked = 0.0
	_kick = Vector4.ZERO
	_kick_v = Vector4.ZERO
	_bolt = 9.0
	_fed = 0.0
	_feed_to = 0
	_reset_parts()
	fx.swap(id, gun)


func _reset_parts() -> void:
	var parts: Dictionary = gun["parts"]
	for n: String in parts:
		var p: Node3D = parts[n]
		p.transform = Transform3D(Basis.IDENTITY, gun["pivots"][n])
		p.visible = not (gun.get("spare", []) as Array).has(n)
	if parts.has("Rocket"):
		(parts["Rocket"] as Node3D).visible = _loaded
	if parts.has("Shell"):
		(parts["Shell"] as Node3D).visible = false


# ================================================================= every frame
func update(dt: float, st: Dictionary) -> void:
	if _all == null or gun.is_empty():
		return
	dt = clampf(dt, 0.0, 0.05)
	_clock += dt
	# the belt: one place further with every shot, a little faster than the next one comes; a fresh one once the new box is on
	_fed = move_toward(_fed, float(_feed_to), dt * 15.0)
	_belt_left = 99 if _act == "reload" and _act_t > _act_len * 0.46 else int(st.get("ammo", 99))
	var speed := absf(float(st.get("speed", 0.0)))
	var busy_hands := _act == "reload" or _act == "throw" or _act == "stab" or _act == "offer" or _calm > 0.3
	_calm = move_toward(_calm, 1.0 if calm else 0.0, dt / 0.45)
	var want := clampf(float(st.get("aim", 0.0)), 0.0, 1.0)
	if _next != "" or _up < 0.6 or busy_hands:
		want = 0.0
	_aim = move_toward(_aim, want, dt / AIM_TIME)
	var running := bool(st.get("sprint", false)) and speed > 1.0 and not busy_hands and _bolt > 0.25
	_run = move_toward(_run, 1.0 if running else 0.0, dt / (0.26 if running else 0.18))
	var cr: float = float(st.get("crouch", 0.0)) if not st.get("crouch") is bool else (1.0 if st["crouch"] else 0.0)
	_crouch = move_toward(_crouch, clampf(cr, 0.0, 1.0), dt / 0.22)
	_move = move_toward(_move, clampf(speed / 4.2, 0.0, 1.35), dt * 5.0)
	_switch(dt)
	_springs(dt, st, speed)
	_bolt += dt
	_pull = move_toward(_pull, 0.0, dt * 9.0)
	# the finger waits beside the guard and goes to the trigger when you aim or shoot
	_trig = move_toward(_trig, 0.0 if _run > 0.4 or busy_hands or (_bolt > 3.0 and _aim < 0.2) else 1.0, dt * 6.0)
	_breath = move_toward(_breath, 1.0 if running else 0.0, dt * (0.22 if running else 0.13))
	_fidget -= dt
	if _fidget < -0.55 or _act != "" or _aim > 0.1 or _bolt < 1.0:
		_fidget = _rng.randf_range(5.0, 14.0)
	if int(_clock) != _tick:
		_tick = int(_clock)
		Mats.effect("watch").set_shader_parameter("clock", _day + _tick)
	if _wait_cycle >= 0.0:
		_wait_cycle -= dt
		if _wait_cycle < 0.0 and _act == "":
			_act = "cycle"
			_act_t = 0.0
			_act_len = {"sniper": 0.86, "wheel": 0.36}.get(id, 0.46)
			_act_n = 0
	if _act != "":
		_act_t += dt
	var a := smoothstep(0.0, 1.0, _aim)
	var body := _body(a)
	var m := _moves()                     # what a reload, throw or bolt pull adds
	if _calm > 0.0:                       # the gun goes down: there's somebody here you don't want to frighten
		var k := smoothstep(0.0, 1.0, _calm)
		m["gun"] = (m["gun"] as Transform3D) * _tr(Vector3(0.05, -0.30, 0.06) * k, Vector3(-0.75, 0.25, -0.2) * k)
	var g := body * (m["gun"] as Transform3D)
	(gun["root"] as Node3D).transform = g
	_parts(m)
	_hands(g, m)
	_aim_muzzle(g)
	fx.update(dt, g, _aim)
	if gun.has("laser") or fx._dot_on > 0.0:
		fx.laser(gun.has("laser") and (visible or (is_scope() and _aim > 0.9)) and _act == "" and _next == "" and _up > 0.9 and _run < 0.15 and _calm < 0.1, dt)
	_all.visible = not (is_scope() and _aim > 0.92)
	if _act != "" and _act_t >= _act_len:
		_act = ""
		_locked = 0.0
		_reset_parts()
	if _act != "throw":
		_grenade.visible = false
	if _act != "stab":
		_blade.visible = false
	if _act != "offer" and _banana:
		_banana.visible = false


func _switch(dt: float) -> void:
	if _next != "":
		_up -= dt / LOWER
		if _up <= 0.0:
			_up = 0.0
			_wait += dt
			if guns.has(_next) or Guns.ready(_next) or _wait > WAIT:
				_swap(_next)
	elif _up < 1.0:
		_up = minf(1.0, _up + dt / RAISE)


func _springs(dt: float, st: Dictionary, speed: float) -> void:
	# recoil
	var k: float = FEEL[id]["stiff"]
	var c := sqrt(k) * 1.35
	var n := maxi(1, int(ceilf(dt / 0.008)))
	var h := dt / n
	for i in n:
		_kick_v += (-_kick * k - _kick_v * c) * h
		_kick += _kick_v * h
	# the gun trails behind when you look round (look = mouse movement this frame)
	var lk: Vector2 = st.get("look", Vector2.ZERO)
	var w: float = FEEL[id]["weight"]
	var soft := lerpf(1.0, 0.22, _aim)
	var goal := Vector3(clampf(lk.x * 0.0016, -0.075, 0.075), clampf(lk.y * 0.0016, -0.06, 0.06), clampf(-lk.x * 0.0018, -0.09, 0.09)) * soft
	var sk := 95.0 / w
	for i in n:
		_sway_v += ((goal - _sway) * sk - _sway_v * (2.0 * sqrt(sk) * 0.78)) * h
		_sway += _sway_v * h
	# landing
	var air := bool(st.get("air", false))
	if air:
		_air_t += dt
	elif _air:
		_dip_v -= clampf(_air_t * 1.6, 0.12, 1.1) * (0.6 + 0.4 * w) * lerpf(1.0, 0.5, _aim)
		_air_t = 0.0
	_air = air
	for i in n:
		_dip_v += ((0.018 * minf(_air_t * 3.0, 1.0) - _dip) * 130.0 - _dip_v * 15.0) * h
		_dip += _dip_v * h
	if speed > 0.1 and not air:
		_phase = wrapf(_phase + speed * maxf(2.15 - 0.105 * speed, 1.2) * dt, 0.0, TAU)


static func _tr(p: Vector3, r: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(r, EULER_ORDER_YXZ), p)


## Where the gun is before any reload: hip, sights, running or on its way up or down, with bob, sway and recoil.
func _body(a: float) -> Transform3D:
	var f: Dictionary = FEEL[id]
	var hip: Array = f["hip"]
	var run: Array = f["run"]
	var s: Vector3 = gun["sight"]
	var hp: Vector3 = hip[0]
	var hr: Vector3 = hip[1]
	hp += Vector3(-0.012, 0.006, 0.018) * _crouch
	hr += Vector3(0.0, 0.0, 0.075) * _crouch
	var r := smoothstep(0.0, 1.0, _run)
	hp = hp.lerp(run[0], r)
	hr = hr.lerp(run[1], r)
	var ap := Vector3(-s.x, -s.y, -float(gun["eye"]) - s.z)
	# between hip and sights the gun swings a little below the straight line
	var arc := sin(PI * a)
	var p := hp.lerp(ap, a) + Vector3(0.0, -0.010 * arc, 0.006 * arc)
	var q := Basis.from_euler(hr, EULER_ORDER_YXZ).get_rotation_quaternion().slerp(Quaternion.IDENTITY, a) * Quaternion(Vector3.BACK, -0.05 * arc)
	# breathing and steps: nearly still in the sights
	var calm := lerpf(1.0, 0.07, a)
	var w: float = f["weight"]
	var br := (1.0 - 0.7 * minf(_move, 1.0)) * calm
	p += Vector3(sin(_clock * 0.83) * 0.0010, sin(_clock * 1.65) * 0.0021, 0.0) * br
	# out of breath the chest heaves; and nobody's hands are ever quite still
	p.y += sin(_clock * 3.9) * 0.0030 * _breath * calm
	p += Vector3(sin(_clock * 23.0) + sin(_clock * 37.1 + 1.0), sin(_clock * 29.3) + sin(_clock * 41.7 + 2.0), 0.0) * 0.00006 * (1.0 + 2.0 * _breath) * calm
	var shiver := (1.0 + 1.6 * _breath) * (1.0 - a)
	var turn := Vector3(sin(_clock * 1.65 + 0.7) * 0.0042, sin(_clock * 0.83 + 0.4) * 0.0034, sin(_clock * 0.7) * 0.004) * br * (1.0 - a)
	turn += Vector3(sin(_clock * 19.0) + sin(_clock * 31.0 + 0.6), sin(_clock * 25.0 + 1.1) + sin(_clock * 33.7), sin(_clock * 21.3)) * 0.00032 * shiver
	turn.x += sin(_clock * 3.9 + 0.5) * 0.0075 * _breath * (1.0 - a)
	var step := _move * lerpf(1.0, 0.62, _crouch) * calm
	var big := lerpf(1.0, 2.1, r)
	p += Vector3(sin(_phase) * 0.0062, -absf(cos(_phase)) * 0.0088 + 0.0044, cos(_phase * 2.0) * 0.0022) * step * big
	turn += Vector3(cos(_phase * 2.0 + 0.5) * 0.0060, sin(_phase) * 0.0100, sin(_phase + 0.5) * 0.0140) * step * big * (1.0 - a * 0.9)
	# the mouse, landing, recoil
	turn += Vector3(-_sway.y, -_sway.x, _sway.z)
	p += Vector3(_sway.x * -0.16, _sway.y * 0.13, 0.0)
	p.y += _dip * 0.30
	turn.x += _dip * 0.55 * (1.0 - a * 0.85)
	p.z += _kick.x
	p.y += _kick.y * 0.03
	turn += Vector3(_kick.y, _kick.z, _kick.w)
	# raising and lowering
	if _up < 1.0:
		var u := 1.0 - _up
		var e := u * u if _next == "" else sin(u * PI * 0.5)
		if _next == "":
			e -= 0.05 * sin(PI * minf(_up * 1.0, 1.0)) * _up
		p += Vector3(0.03, -0.34, 0.07) * e
		turn += Vector3(-0.85 * e, 0.25 * e, 0.35 * e)
	# turn about the shoulder rather than the grip, so the muzzle does the moving
	var piv := Vector3(0.0, 0.04, 0.10) * (1.0 - a)
	var b := Basis(q) * Basis.from_euler(turn, EULER_ORDER_YXZ)
	return Transform3D(b, p + Basis(q) * piv - b * piv)


## Keys [time 0..1, value, value...]: the values at u, eased between keys.
static func _key(keys: Array, u: float) -> Array:
	var n := keys.size()
	if u <= float(keys[0][0]):
		return keys[0]
	for i in range(1, n):
		var b: Array = keys[i]
		if u < float(b[0]):
			var a: Array = keys[i - 1]
			var t := smoothstep(0.0, 1.0, (u - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-5))
			var o := [u]
			for j in range(1, a.size()):
				if a[j] is float or a[j] is int:
					o.append(lerpf(a[j], b[j], t))
				elif a[j] is Vector3:
					o.append((a[j] as Vector3).lerp(b[j], t))
				else:
					o.append(a[j])
			return o
	return keys[n - 1]


## Everything an action adds this frame: gun (a transform in gun space), hand keys, magazine, handle, bolt...
func _moves() -> Dictionary:
	var m := {"gun": Transform3D.IDENTITY, "bolt": 0.0, "handle": 0.0}
	# the bolt runs back and forward by itself after a shot
	if id in SELF:
		var t := _bolt
		var bt: Array = FEEL[id].get("bolt", [0.022, 0.026, 0.072])
		m["bolt"] = smoothstep(0.0, bt[0], t) if t < float(bt[0]) else 1.0 - smoothstep(bt[1], bt[2], t)
		m["bolt"] = maxf(m["bolt"], _locked)
	if gun.has("hammer"):
		# down when it strikes; the slide pushes it back past where it catches. On the revolver your thumb does that.
		if id == "wheel":
			m["hammer"] = 1.0 if _wait_cycle >= 0.0 else 0.0
		else:
			m["hammer"] = 1.0 if _bolt < 0.010 else -float(m["bolt"])
		m["turn"] = float(_turned)
	if _act == "":
		return m
	var u := clampf(_act_t / _act_len, 0.0, 1.0)
	match _act:
		"reload":
			match id:
				"mg":
					_reload_mg(m, u)
				"shotgun":
					_reload_shells(m, u)
				"launcher":
					_reload_rocket(m, u)
				"wheel":
					_reload_wheel(m, u)
				"gl40":
					_reload_40(m, u)
				_:
					_reload_mag(m, u)
		"throw":
			_throw(m)
		"stab":
			_stab(m)
		"offer":
			_offer(m)
		"cycle":
			match id:
				"sniper":
					_work_bolt(m, u)
				"wheel":
					_work_hammer(m, u)
				_:
					_work_pump(m, u)
	return m


## Something that happens once when the action's clock passes u0 (n = its place in the order).
func _once(n: int, u: float, u0: float) -> bool:
	if _act_n == n and u >= u0:
		_act_n = n + 1
		return true
	return false


## Sniper rifle: the right hand lifts the bolt handle, draws it back (the case flies out), pushes it home.
func _work_bolt(m: Dictionary, u: float, first := 0) -> void:
	var v := _key([[0.0, 0.0, 0.0, 0.0], [0.20, 1.0, 0.0, 0.0], [0.31, 1.0, 1.0, 0.0], [0.47, 1.0, 1.0, 1.0], [0.52, 1.0, 1.0, 1.0], [0.68, 1.0, 1.0, 0.0], [0.78, 1.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]], u)
	m["right_knob"] = v[1]
	m["bolt_turn"] = float(v[2]) * 1.05
	m["bolt"] = v[3]
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.22, Vector3(-0.050, 0.012, -0.050), Vector3(0.02, 0.10, 0.10)], [0.46, Vector3(-0.054, 0.014, -0.036), Vector3(0.045, 0.10, 0.07)], [0.66, Vector3(-0.050, 0.010, -0.056), Vector3(0.0, 0.10, 0.10)], [0.80, Vector3(-0.040, 0.006, -0.040), Vector3(0.0, 0.07, 0.06)], [1.0, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = (m["gun"] as Transform3D) * _tr(gv[1], gv[2])
	if _once(first, u, 0.44):
		_eject(1.15)


## Shotgun: the fore-end goes back and comes forward again.
func _work_pump(m: Dictionary, u: float, first := 0, case := true) -> void:
	var v := _key([[0.0, 0.0], [0.38, 1.0], [0.48, 1.0], [0.82, 0.0], [1.0, 0.0]], u)
	m["pump"] = v[1]
	m["bolt"] = v[1]
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.36, Vector3(0.0, 0.004, 0.012), Vector3(0.055, 0.0, -0.05)], [0.80, Vector3(0.0, 0.0, -0.012), Vector3(-0.012, 0.0, -0.02)], [1.0, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = (m["gun"] as Transform3D) * _tr(gv[1], gv[2])
	if case and _once(first, u, 0.36):
		_eject(1.0)


## Revolver: the thumb comes up to the hammer, draws it back, and the cylinder turns to the next round.
func _work_hammer(m: Dictionary, u: float) -> void:
	var v := _key([[0.0, 0.0, 0.0], [0.34, 1.0, 0.0], [0.70, 1.0, 1.0], [0.78, 1.0, 1.0], [1.0, 0.0, 1.0]], u)
	m["cock"] = [v[1], v[2]]
	m["hammer"] = 1.0 - float(v[2])
	m["turn"] = float(_turned) + smoothstep(0.0, 1.0, float(v[2]))
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.40, Vector3(0.0, -0.004, 0.004), Vector3(0.05, 0.02, 0.05)], [0.72, Vector3(0.0, -0.006, 0.006), Vector3(0.075, 0.02, 0.06)], [1.0, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = (m["gun"] as Transform3D) * _tr(gv[1], gv[2])
	if _once(0, u, 0.985):
		_turned = (_turned + 1) % 5
		m["turn"] = float(_turned)


## Magazine guns: tilt the gun, pull the magazine, fetch a new one from the pouch, push it home, and if the gun
## was empty pull the charging handle (pistol: rack the slide; sniper rifle: work the bolt).
func _reload_mag(m: Dictionary, u: float) -> void:
	var e := _act_empty
	var k := 1.0 if e else 1.30                     # without that last step everything takes a little longer
	if id == "sniper":
		k = 0.86 if e else 1.30
	var ti: Array = FEEL[id]["tilt"]
	var tp: Vector3 = ti[0]
	var tr: Vector3 = ti[1]
	var gk := [[0.0, Vector3.ZERO, Vector3.ZERO], [0.12 * k, tp, tr], [0.22 * k, tp + Vector3(0, 0.004, 0), tr + Vector3(0.02, 0, 0)], [0.27 * k, tp + Vector3(0, -0.008, 0), tr + Vector3(-0.03, 0, 0.02)],
		[0.50 * k, tp, tr], [0.585 * k, tp + Vector3(0, 0.014, 0), tr + Vector3(0.05, 0, 0.03)], [0.64 * k, tp, tr]]
	if e and id != "sniper":
		gk.append_array([[0.70, Vector3(-0.004, 0.012, 0.0), Vector3(0.10, -0.10, -0.20)], [0.78, Vector3(-0.006, 0.010, 0.012), Vector3(0.12, -0.08, -0.22)], [0.835, Vector3(-0.004, 0.010, -0.010), Vector3(0.06, -0.10, -0.20)], [1.0, Vector3.ZERO, Vector3.ZERO]])
	else:
		gk.append([0.68 if e else 0.98, Vector3.ZERO, Vector3.ZERO])
	var gv := _key(gk, u)
	m["gun"] = _tr(gv[1], gv[2])
	var out: Vector3 = gun.get("mag_out", Vector3(0.0, -0.11, -0.012))
	var away := Vector3(-0.10, -0.36, 0.16)
	var mk: Array
	if id in SIDE:
		# the empty magazine drops out by itself
		mk = [[0.0, Vector3.ZERO, Vector3.ZERO], [0.13 * k, Vector3.ZERO, Vector3.ZERO], [0.20 * k, out, Vector3.ZERO], [0.30 * k, out * 4.5, Vector3(0.6, 0, 0.3)], [0.301 * k, away, Vector3(-0.5, 0.2, 0.3)]]
	else:
		mk = [[0.0, Vector3.ZERO, Vector3.ZERO], [0.215 * k, Vector3.ZERO, Vector3.ZERO], [0.28 * k, out, Vector3(-0.10, 0, 0)], [0.37 * k, away, Vector3(-0.5, 0.2, 0.3)]]
	# the new one comes up into sight, is lined up under the well, and goes home with a push
	mk.append_array([[0.39 * k, away, Vector3(-0.5, 0.2, 0.3)], [0.475 * k, out * 1.45 + Vector3(-0.030, -0.010, 0.030), Vector3(-0.34, 0.10, 0.16)], [0.535 * k, out * 1.04, Vector3(-0.05, 0, 0)], [0.585 * k, Vector3(0, 0.002, 0), Vector3.ZERO], [0.61 * k, Vector3.ZERO, Vector3.ZERO]])
	var mv := _key(mk, u)
	m["mag"] = _tr(mv[1], mv[2])
	var hk := [[0.0, "fore"], [0.03, "fore"], [0.17 * k, "mag"], [0.63 * k, "mag"]]
	if id in SIDE:
		hk = [[0.0, "fore"], [0.08 * k, "fore"], [0.34 * k, "mag"], [0.63 * k, "mag"]]
	if e and id == "sniper":
		hk.append([0.70, "fore"])
		if u > 0.66:
			_work_bolt(m, (u - 0.66) / 0.34, 0)
	elif e and id == "p45":
		# no need to pull anything: the right thumb pushes the catch down and the slide runs home
		hk.append([0.90, "fore"])
		m["stop"] = _key([[0.62, 0.0], [0.71, 1.0], [0.77, 1.0], [0.88, 0.0]], u)[1]
		if u > 0.745:
			_locked = 0.0
		m["bolt"] = maxf(_locked, 1.0 - smoothstep(0.745, 0.768, u) if u > 0.62 else 1.0)
	elif e:
		var grab := "slide" if id in SIDE else "handle"
		hk.append_array([[0.725, grab], [0.80, grab], [0.83, grab + "_off"], [0.96, "fore"]])
		var hv := _key([[0.725, 0.0], [0.785, 1.0], [0.80, 1.0], [0.825, 0.0]], u)
		m["handle"] = hv[1]
		if u > 0.775:
			_locked = 0.0
		m["bolt"] = maxf(_locked, hv[1])
	else:
		hk.append([0.95, "fore"])
	m["left"] = hk
	m["u"] = u


## Machine gun: lift the cover, change the box and its belt, close the cover, and pull the handle if it was empty.
func _reload_mg(m: Dictionary, u: float) -> void:
	var e := _act_empty
	var k := 1.0 if e else 1.13
	var ti: Array = FEEL[id]["tilt"]
	var tp: Vector3 = ti[0]
	var tr: Vector3 = ti[1]
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.08 * k, tp, tr], [0.14 * k, tp + Vector3(0, -0.006, 0), tr + Vector3(-0.03, 0, 0)], [0.21 * k, tp, tr], [0.31 * k, tp + Vector3(0, 0.006, 0), tr + Vector3(0.03, 0.0, -0.06)], [0.36 * k, tp + Vector3(0, -0.008, 0), tr],
		[0.56 * k, tp, tr], [0.605 * k, tp + Vector3(0, 0.012, 0), tr + Vector3(0.04, 0, 0)], [0.70 * k, tp, tr], [0.775 * k, tp + Vector3(0, -0.014, 0), tr + Vector3(-0.05, 0, 0)], [0.81 * k, tp * 0.7, tr * 0.7], [0.92 if e else 0.98, tp * 0.35 if e else Vector3.ZERO, tr * 0.35 if e else Vector3.ZERO], [1.0, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = _tr(gv[1], gv[2])
	m["cover"] = _key([[0.0, 0.0], [0.13 * k, 0.0], [0.20 * k, 1.0], [0.70 * k, 1.0], [0.77 * k, 0.0]], u)[1]
	var out := Vector3(-0.035, -0.10, 0.0)
	var away := Vector3(-0.16, -0.34, 0.12)
	var mv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.30 * k, Vector3.ZERO, Vector3.ZERO], [0.36 * k, out, Vector3(0, 0, 0.15)], [0.43 * k, away, Vector3(-0.3, 0.2, 0.4)], [0.48 * k, away, Vector3(-0.3, 0.2, 0.4)], [0.56 * k, out, Vector3(0, 0, 0.12)], [0.605 * k, Vector3(0, 0.002, 0), Vector3.ZERO], [0.62 * k, Vector3.ZERO, Vector3.ZERO]], u)
	m["mag"] = _tr(mv[1], mv[2])
	var hk := [[0.0, "fore"], [0.02, "fore"], [0.12 * k, "cover"], [0.20 * k, "cover"], [0.28 * k, "mag"], [0.63 * k, "mag"], [0.70 * k, "cover"], [0.78 * k, "cover"]]
	if e:
		hk.append_array([[0.85, "handle"], [0.91, "handle"], [0.93, "handle_off"], [0.995, "fore"]])
		var hv := _key([[0.85, 0.0], [0.895, 1.0], [0.91, 1.0], [0.93, 0.0]], u)
		m["handle"] = hv[1]
		if u > 0.89:
			_locked = 0.0
		m["bolt"] = maxf(_locked, hv[1])
	else:
		hk.append([0.97, "fore"])
	m["left"] = hk
	m["u"] = u


## Shotgun: roll it over and thumb the shells in one by one; pump it if the chamber was empty.
func _reload_shells(m: Dictionary, u: float) -> void:
	var t := u * _act_len
	var tail := 0.50 if _act_empty else 0.0
	var lead := minf(0.28, _act_len * 0.12)
	var back := minf(0.34, _act_len * 0.14)
	var body := _act_len - lead - back - tail
	var n := clampi(int(roundf(body / 0.46)), 1, 8)
	var each := body / n
	var ti: Array = FEEL[id]["tilt"]
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [lead, ti[0], ti[1]], [lead + body, ti[0], ti[1]], [lead + body + back, Vector3.ZERO, Vector3.ZERO]], t)
	var push := 0.0
	var away := Vector3(-0.09, -0.32, 0.16)
	if t < lead + body:
		var i := int(maxf(t - lead, 0.0) / each)
		var v := maxf(t - lead, 0.0) / each - i
		var sv := _key([[0.0, away, Vector3(-0.4, 0.3, 0.2)], [0.10, away, Vector3(-0.4, 0.3, 0.2)], [0.50, Vector3(0.0, -0.026, 0.020), Vector3(-0.10, 0, 0)], [0.62, Vector3(0.0, 0.004, 0.004), Vector3.ZERO], [0.80, Vector3(0.0, 0.014, -0.050), Vector3.ZERO], [1.0, away * 0.9, Vector3(-0.2, 0.2, 0.1)]], v)
		m["shell"] = _tr(sv[1], sv[2])
		m["shell_on"] = v < 0.80
		push = smoothstep(0.55, 0.78, v) * (1.0 - smoothstep(0.80, 0.98, v))
		m["left"] = [[0.0, "fore"], [lead + each * 0.10, "shell"], [lead + body, "shell"], [lead + body + back, "fore"]]
	else:
		m["shell"] = _tr(away * 0.9, Vector3(-0.2, 0.2, 0.1))
		m["left"] = [[0.0, "shell"], [lead + body, "shell"], [lead + body + back, "fore"], [999.0, "fore"]]
	m["u"] = t
	m["gun"] = _tr((gv[1] as Vector3) + Vector3(0, 0.006, -0.004) * push, (gv[2] as Vector3) + Vector3(0.03, 0, 0) * push)
	if _act_empty and t > _act_len - tail:
		_work_pump(m, (t - _act_len + tail) / tail, 0, false)


## Rocket launcher: swing the front end over, slide a new rocket in from the front.
func _reload_rocket(m: Dictionary, u: float) -> void:
	var ti: Array = FEEL[id]["tilt"]
	var tp: Vector3 = ti[0]
	var tr: Vector3 = ti[1]
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.20, tp, tr], [0.62, tp, tr], [0.70, tp + Vector3(0, 0, 0.022), tr + Vector3(0.03, 0, 0)], [0.77, tp, tr], [0.98, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = _tr(gv[1], gv[2])
	var away := Vector3(-0.10, -0.34, 0.05)
	var rv := _key([[0.0, away, Vector3(0.5, 0.2, 0)], [0.27, away, Vector3(0.5, 0.2, 0)], [0.50, Vector3(-0.004, -0.010, -0.215), Vector3(0.03, 0.02, 0)], [0.56, Vector3(0, 0, -0.195), Vector3.ZERO], [0.70, Vector3.ZERO, Vector3.ZERO]], u)
	m["rocket"] = _tr(rv[1], rv[2])
	if u > 0.22:
		_loaded = true
	m["left"] = [[0.0, "fore"], [0.03, "fore"], [0.24, "rocket"], [0.73, "rocket"], [0.95, "fore"]]
	m["u"] = u


## Revolver: the cylinder swings out to the left, the palm knocks the empty cases out of it, five new rounds go in together
## from a loader, and the cylinder goes home.
func _reload_wheel(m: Dictionary, u: float) -> void:
	var ti: Array = FEEL[id]["tilt"]
	var tp: Vector3 = ti[0]
	var tr: Vector3 = ti[1]
	# muzzle up to throw the cases out, muzzle down to put new ones in, a snap when it shuts
	var up := Vector3(-0.034, 0.030, 0.085)
	var ur := Vector3(1.02, -0.30, -0.34)
	var dn := Vector3(-0.050, 0.076, 0.050)
	var dr := Vector3(-0.50, -0.24, -0.46)
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.09, tp, tr], [0.17, tp + Vector3(0, 0.006, 0), tr + Vector3(0.05, 0, -0.06)], [0.255, up, ur], [0.285, up + Vector3(0, 0.012, 0.006), ur + Vector3(0.03, 0, 0)], [0.315, up + Vector3(0, -0.010, 0), ur], [0.37, up, ur],
		[0.47, dn, dr], [0.60, dn, dr], [0.635, dn + Vector3(0, -0.010, -0.006), dr + Vector3(-0.04, 0, 0)], [0.70, dn, dr], [0.80, tp, tr], [0.845, tp + Vector3(0.012, 0.006, 0), tr + Vector3(0.0, -0.04, 0.16)], [0.985, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = _tr(gv[1], gv[2])
	m["swing"] = _key([[0.0, 0.0], [0.10, 0.0], [0.175, 1.0], [0.775, 1.0], [0.845, 0.0]], u)[1]
	m["rod"] = _key([[0.0, 0.0], [0.262, 0.0], [0.300, 1.0], [0.335, 1.0], [0.365, 0.0]], u)[1]
	m["hammer"] = _key([[0.0, 0.0], [0.04, 1.0], [0.88, 1.0], [0.94, 0.0]], u)[1]
	m["turn"] = 0.0 if u > 0.4 else float(_turned)
	# the right thumb gets out of the way while you load, and cocks the hammer at the end
	m["cock"] = [_key([[0.0, 0.0], [0.37, 0.0], [0.45, 1.0], [0.70, 1.0], [0.77, 0.0], [0.84, 0.0], [0.89, 1.0], [0.95, 1.0], [1.0, 0.0]], u)[1], 1.0 - float(m["hammer"])]
	# what's in the chambers: empty cases until they fall, then nothing, then the new rounds
	m["cases"] = 1 if u < 0.298 else (0 if u < 0.665 else 2)
	if _once(0, u, 0.298):
		_turned = 0
		fx.drop("magnum", _chambers(m))
	var away := Vector3(-0.10, -0.26, 0.18)
	var lv := _key([[0.0, away, Vector3(-0.6, 0.3, 0.0)], [0.44, away, Vector3(-0.6, 0.3, 0.0)], [0.565, Vector3(-0.004, 0.004, 0.066), Vector3(-0.08, 0.05, 0.25)], [0.60, Vector3(0, 0, 0.046), Vector3(0, 0, 0.0)], [0.645, Vector3.ZERO, Vector3.ZERO], [0.665, Vector3.ZERO, Vector3(0, 0, -0.5)], [0.70, Vector3(-0.012, 0.0, 0.040), Vector3(0.0, 0.1, -0.5)], [0.765, away * 1.1, Vector3(-0.4, 0.3, 0.0)]], u)
	m["loader"] = _tr(lv[1], lv[2])
	m["loader_on"] = u > 0.43 and u < 0.765
	m["left"] = [[0.0, "fore"], [0.02, "fore"], [0.095, "drum"], [0.185, "drum"], [0.250, "rod_off"], [0.262, "rod"], [0.340, "rod"], [0.360, "rod_off"], [0.42, "low"], [0.50, "loader"], [0.700, "loader"], [0.752, "drum"], [0.845, "drum"], [0.965, "fore"]]
	m["u"] = u


## The launcher under the rifle: the tube slides forward, the fat case falls out, a new shell goes in, the tube snaps shut.
func _reload_40(m: Dictionary, u: float) -> void:
	var ti: Array = FEEL[id]["tilt"]
	var tp: Vector3 = ti[0]
	var tr: Vector3 = ti[1]
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.10, tp, tr], [0.20, tp + Vector3(0, 0, -0.012), tr + Vector3(-0.03, 0, 0)], [0.25, tp + Vector3(0, 0.004, 0.0), tr], [0.55, tp, tr], [0.655, tp + Vector3(0, 0.004, -0.010), tr + Vector3(0.02, 0, 0)], [0.72, tp, tr],
		[0.815, tp + Vector3(0, 0.0, 0.020), tr + Vector3(0.05, 0, 0.05)], [0.86, tp, tr], [0.99, Vector3.ZERO, Vector3.ZERO]], u)
	m["gun"] = _tr(gv[1], gv[2])
	m["tube"] = _key([[0.0, 0.0], [0.115, 0.0], [0.20, 1.0], [0.745, 1.0], [0.812, 0.0]], u)[1]
	if _once(0, u, 0.205):
		fx.drop("shell40", [Transform3D(Basis.IDENTITY, (gun["seat"] as Vector3) + Vector3(0, 0, -0.030))])
	# the new one: up from below, in line behind the tube, pushed in; then it rides along with the tube
	var open := Vector3(0, 0, -float(gun["tube_travel"]))
	var away := Vector3(-0.09, -0.30, 0.20)
	var rv := _key([[0.0, away, Vector3(-0.3, -0.9, 0)], [0.34, away, Vector3(-0.3, -0.9, 0)], [0.425, Vector3(-0.075, -0.105, 0.075), Vector3(-0.05, -0.95, 0.1)], [0.51, Vector3(-0.018, -0.040, 0.012), Vector3(-0.16, 0.14, 0.2)], [0.57, Vector3(0, -0.002, -0.004), Vector3.ZERO], [0.665, open, Vector3.ZERO]], u)
	m["round40"] = _tr(rv[1], rv[2])
	if u >= 0.665:
		m["round40"] = Transform3D(Basis.IDENTITY, open * float(m["tube"]))
	m["round40_on"] = u > 0.33 and u < 0.86
	m["left"] = [[0.0, "fore"], [0.215, "fore"], [0.27, "fore_off"], [0.345, "round40"], [0.670, "round40"], [0.70, "fore_off"], [0.745, "fore"], [1.0, "fore"]]
	m["u"] = u


func _throw(m: Dictionary) -> void:
	var t := _act_t
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(0.055, -0.085, 0.03), Vector3(-0.30, -0.10, -0.35)], [0.45, Vector3(0.060, -0.095, 0.03), Vector3(-0.34, -0.10, -0.38)], [0.93, Vector3.ZERO, Vector3.ZERO]], t)
	m["gun"] = _tr(gv[1], gv[2])
	m["left"] = [[0.0, "fore"], [0.10, "gren_back"], [0.17, "gren_back2"], [RELEASE, "gren_go"], [0.38, "gren_end"], [0.55, "low"], [0.62, "low"], [0.93, "fore"]]
	m["u"] = t
	if t >= RELEASE and _act_n == 0:
		_act_n = 1
		_grenade.visible = false
		grenade_released.emit()
	elif _act_n == 0:
		_grenade.visible = t > 0.03


func _stab(m: Dictionary) -> void:
	var t := _act_t
	# the gun drops out of the way; the shoulder follows the blade, and there's a jolt when it lands (0.17 s)
	var gv := _key([[0.0, Vector3.ZERO, Vector3.ZERO], [0.07, Vector3(0.060, -0.050, 0.055), Vector3(-0.16, -0.22, -0.34)], [0.165, Vector3(0.082, -0.088, 0.020), Vector3(-0.30, -0.12, -0.50)], [0.195, Vector3(0.078, -0.080, 0.036), Vector3(-0.25, -0.15, -0.46)], [0.34, Vector3(0.075, -0.080, 0.05), Vector3(-0.26, -0.20, -0.44)], [0.60, Vector3.ZERO, Vector3.ZERO]], t)
	m["gun"] = _tr(gv[1], gv[2])
	# drawn back, then faster and faster, stopped dead, a twist, out again the way it went in
	m["left"] = [[0.0, "fore"], [0.065, "knife_back"], [0.105, "knife_go"], [0.165, "knife_in"], [0.190, "knife_hit"], [0.245, "knife_twist"], [0.36, "knife_out"], [0.47, "low"], [0.60, "fore"]]
	m["u"] = t
	m["straight"] = t > 0.066 and t < 0.166
	_blade.visible = Settings.blood and t > 0.02 and t < 0.46          # Blood off: no blade, a tap on the shoulder


# ================================================================= hands
## A place the left hand can be: [its transform in front of the eye, finger pose].
func _place(n: String, g: Transform3D, m: Dictionary) -> Array:
	var ps: Dictionary = gun["poses"]
	match n:
		"mag":
			var rel: Transform3D = m.get("mag", Transform3D.IDENTITY)
			var pv: Vector3 = gun["pivots"]["Mag"]
			return [g * Transform3D(Basis.IDENTITY, pv) * rel * Transform3D(Basis.IDENTITY, -pv) * (gun["mag_hand"] as Transform3D), ps["mag"]]
		"handle", "handle_off":
			var h: Transform3D = gun.get("handle_hand", gun["hand_l"])
			var o := Vector3(0, 0, float(m["handle"]) * float(gun.get("handle_travel", 0.05)))
			if n == "handle_off":
				o = Vector3(-0.035, 0.006, float(gun.get("handle_travel", 0.05)) + 0.02)
			return [g * Transform3D(Basis.IDENTITY, o) * h, ps["hook"]]
		"slide", "slide_off":
			var o := Vector3(0, 0, float(m["handle"]) * float(gun["bolt_travel"]))
			if n == "slide_off":
				o = Vector3(-0.010, 0.022, float(gun["bolt_travel"]) + 0.02)
			return [g * Transform3D(Basis.IDENTITY, o) * (gun["slide_hand"] as Transform3D), ps["slide"]]
		"cover":
			var cv: Vector3 = gun["pivots"]["Cover"]
			return [g * Transform3D(Basis(Vector3.RIGHT, -1.15 * float(m.get("cover", 0.0))), cv) * Transform3D(Basis.IDENTITY, -cv) * (gun["cover_hand"] as Transform3D), ps["cover"]]
		"shell":
			var sv: Vector3 = gun["pivots"]["Shell"]
			return [g * Transform3D(Basis.IDENTITY, sv) * (m["shell"] as Transform3D) * Transform3D(Basis.IDENTITY, -sv) * (gun["shell_hand"] as Transform3D), ps["shell"]]
		"rocket":
			var rv: Vector3 = gun["pivots"]["Rocket"]
			return [g * Transform3D(Basis.IDENTITY, rv) * (m["rocket"] as Transform3D) * Transform3D(Basis.IDENTITY, -rv) * (gun["rocket_hand"] as Transform3D), ps["rocket"]]
		"drum":
			return [g * (gun["more_hands"]["drum"][0] as Transform3D), ps["drum"]]
		"rod", "rod_off":
			var o := Vector3(0, 0, 0.026 * float(m.get("rod", 0.0))) if n == "rod" else Vector3(-0.020, -0.012, -0.060)
			return [g * Transform3D(Basis.IDENTITY, o) * (gun["more_hands"]["rod"][0] as Transform3D), ps["rod"]]
		"loader":
			var lt := _open_axis(1.0)
			return [g * Transform3D(Basis.IDENTITY, lt.origin) * (m["loader"] as Transform3D) * (gun["more_hands"]["loader"][0] as Transform3D), ps["loader"]]
		"round40":
			return [g * Transform3D(Basis.IDENTITY, gun["seat"]) * (m["round40"] as Transform3D) * (gun["more_hands"]["round40"][0] as Transform3D), ps["round40"]]
		"fore_off":
			return [Transform3D(Basis.IDENTITY, g.basis * Vector3(-0.045, -0.030, 0.0)) * _fore(g, m), ps["open"]]
		"low":
			return [_hand_at(Vector3(-0.16, -0.36, -0.22), Vector3(0.2, 0.3, -1), Vector3(-0.6, 0.8, 0)), ps["open"]]
		"knife_back":
			return [_hand_at(Vector3(-0.205, -0.200, -0.250), Vector3(0.17, -0.20, -0.95), Vector3(-0.96, 0.22, -0.10)), ps["knife"]]
		"knife_go":
			return [_hand_at(Vector3(-0.170, -0.172, -0.330), Vector3(0.17, -0.24, -0.94), Vector3(-0.96, 0.22, -0.10)), ps["knife"]]
		"knife_in":
			return [_hand_at(Vector3(-0.078, -0.112, -0.560), Vector3(0.12, -0.36, -0.92), Vector3(-0.95, 0.28, -0.12)), ps["knife"]]
		"knife_hit":
			return [_hand_at(Vector3(-0.082, -0.116, -0.546), Vector3(0.13, -0.32, -0.93), Vector3(-0.93, 0.34, -0.12)), ps["knife"]]
		"knife_twist":
			return [_hand_at(Vector3(-0.076, -0.118, -0.552), Vector3(0.13, -0.34, -0.92), Vector3(-0.76, 0.62, -0.18)), ps["knife"]]
		"knife_out":
			return [_hand_at(Vector3(-0.180, -0.190, -0.320), Vector3(0.20, -0.18, -0.95), Vector3(-0.90, 0.40, -0.10)), ps["knife"]]
		"gift":
			return [_hand_at(Vector3(-0.075, -0.150, -0.40), Vector3(0.30, 0.10, -0.95), Vector3(-0.15, -0.98, -0.10)), ps["ball"]]
		"gift2":
			return [_hand_at(Vector3(-0.045, -0.115, -0.52), Vector3(0.22, 0.06, -0.97), Vector3(-0.12, -0.98, -0.10)), ps["ball"]]
		"gren_back":
			return [_hand_at(Vector3(-0.115, -0.135, -0.37), Vector3(0.45, 0.75, -0.55), Vector3(-0.75, 0.35, 0.65)), ps["ball"]]
		"gren_back2":
			return [_hand_at(Vector3(-0.150, -0.060, -0.27), Vector3(0.25, 0.95, -0.15), Vector3(-0.55, 0.05, 0.85)), ps["ball"]]
		"gren_go":
			return [_hand_at(Vector3(-0.075, 0.000, -0.47), Vector3(0.10, 0.45, -0.95), Vector3(-0.35, 0.90, 0.35)), ps["ball"]]
		"gren_end":
			return [_hand_at(Vector3(0.010, -0.120, -0.54), Vector3(0.35, -0.30, -0.90), Vector3(-0.45, 0.85, -0.20)), ps["open"]]
	return [_fore(g, m), ps["l"]]


func _fore(g: Transform3D, m: Dictionary) -> Transform3D:
	var z := float(m.get("pump", 0.0)) * float(gun.get("pump_travel", 0.0)) - float(m.get("tube", 0.0)) * float(gun.get("tube_travel", 0.0))
	return g * Transform3D(Basis.IDENTITY, Vector3(0, 0, z)) * (gun["hand_l"] as Transform3D)


static func _hand_at(p: Vector3, dir: Vector3, back: Vector3) -> Transform3D:
	var z := -dir.normalized()
	var y := (back - z * back.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p)


func _hands(g: Transform3D, m: Dictionary) -> void:
	var ps: Dictionary = gun["poses"]
	# right hand: always on the grip, unless the bolt has to be worked
	var tr: Transform3D = g * (gun["hand_r"] as Transform3D)
	var fr := Hand.mix(ps["r_off"], ps["r_on"], smoothstep(0.0, 1.0, _trig))
	if _pull > 0.0:
		fr = fr.duplicate()
		fr[0] += 0.05 * _pull
		fr[1] += 0.16 * _pull
	if m.has("cock"):                     # the thumb on the hammer: up, and back with it
		var ck: Array = m["cock"]
		if float(ck[0]) > 0.0:
			fr = _thumb_only(fr, Hand.mix(ps["r_cock"], ps["r_back"], ck[1]), ck[0])
	if float(m.get("stop", 0.0)) > 0.0:
		fr = _thumb_only(fr, ps["r_stop"], m["stop"])
	var kw := float(m.get("right_knob", 0.0))
	if kw > 0.0:
		# the hand goes where the knob goes, but turns only a little with it
		var knob: Vector3 = gun["knob"]
		var kh: Transform3D = gun["knob_hand"]
		var kb := Basis(Vector3.BACK, 0.25 * float(m.get("bolt_turn", 0.0)))
		var kt := g * Transform3D(kb * kh.basis, _bolt_at(m) * knob + kb * (kh.origin - knob))
		tr = _blend(tr, kt, kw)
		fr = Hand.mix(Hand.mix(fr, ps["open"], smoothstep(0.0, 0.4, kw)), ps["knob"], smoothstep(0.6, 1.0, kw))
	arm_r.set_fingers(fr)
	var sh: Array = gun.get("arms", [SHOULDER_R, SHOULDER_L])
	arm_r.place(tr, sh[0], POLE_R)
	# left hand: walk its list of places
	var tl: Transform3D
	var fl: PackedFloat32Array
	if m.has("left"):
		var hk: Array = m["left"]
		var u: float = m["u"]
		var i := 0
		while i < hk.size() - 1 and u >= float(hk[i + 1][0]):
			i += 1
		var a := _place(hk[i][1], g, m)
		tl = a[0]
		fl = a[1]
		if i < hk.size() - 1:
			var b := _place(hk[i + 1][1], g, m)
			var t := (u - float(hk[i][0])) / maxf(float(hk[i + 1][0]) - float(hk[i][0]), 1e-5)
			t = clampf(t, 0.0, 1.0)
			var s := t if bool(m.get("straight", false)) else smoothstep(0.0, 1.0, t)
			tl = _blend(tl, b[0], s)
			if a[1] != b[1]:
				# let go first, close again on arrival
				var opn: PackedFloat32Array = ps["open"]
				fl = Hand.mix(Hand.mix(a[1], opn, smoothstep(0.0, 0.35, t)), b[1], smoothstep(0.6, 1.0, t))
	else:
		tl = _fore(g, m)
		fl = ps["l"]
		if _fidget < 0.0:
			# now and then the fingers let go a little, one after the other, and close again
			fl = fl.duplicate()
			var opn: PackedFloat32Array = ps["open"]
			for q in 20:
				var w := clampf((-_fidget - 0.045 * float(q / 4)) / 0.36, 0.0, 1.0)
				fl[q] = lerpf(fl[q], opn[q], 0.34 * sin(PI * w))
	arm_l.set_fingers(fl)
	arm_l.place(tl, sh[1], POLE_L)
	if _blade.visible:
		_blade.transform = tl * Guns.KNIFE
	_watch.transform = arm_l.wrist
	if _banana and _banana.visible:
		_banana.transform = tl * Transform3D(Basis(Vector3.BACK, 1.45), Vector3(0.0, -0.042, -0.078))
	if _grenade.visible:
		_grenade.transform = tl * Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.0, -0.0400, -0.0720))


## The same hand with its thumb somewhere else.
static func _thumb_only(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> PackedFloat32Array:
	var o := a.duplicate()
	var s := smoothstep(0.0, 1.0, t)
	for i in range(16, 21):
		o[i] = lerpf(a[i], b[i], s)
	return o


static func _blend(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	var q := a.basis.orthonormalized().get_rotation_quaternion().slerp(b.basis.orthonormalized().get_rotation_quaternion(), t)
	return Transform3D(Basis(q), a.origin.lerp(b.origin, t))


# ================================================================= moving parts
## The bolt's transform about its own pivot, in gun space (applied to things given in gun space).
func _bolt_at(m: Dictionary) -> Transform3D:
	var pv: Vector3 = gun["pivots"]["Bolt"]
	var tb := Transform3D(Basis(Vector3.BACK, float(m.get("bolt_turn", 0.0))), pv + Vector3(0, 0, float(m["bolt"]) * float(gun.get("bolt_travel", 0.05))))
	return tb * Transform3D(Basis.IDENTITY, -pv)


## Revolver: where the back of the cylinder is and how it's turned, swung out by k (0 shut .. 1 open).
func _open_axis(k: float) -> Transform3D:
	var h: Vector3 = gun["hinge"]
	var a: Vector3 = gun["axis"]
	var b := Basis(Vector3.BACK, float(gun["swing"]) * k)
	return Transform3D(b, h + b * (a - h))


## The five chambers in gun space, as far out as the star has pushed what's in them.
func _chambers(m: Dictionary) -> Array:
	var t := _open_axis(float(m["swing"])) * Transform3D(Basis(Vector3.BACK, -float(m["turn"]) * TAU / 5.0), Vector3(0, 0, 0.026))
	var o := []
	for i in 5:
		var c := Vector2.from_angle(PI * 0.5 + TAU * i / 5.0) * 0.0148
		o.append(t * Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, -0.020)))
	return o


func _parts(m: Dictionary) -> void:
	var parts: Dictionary = gun["parts"]
	var pv: Dictionary = gun["pivots"]
	for n: String in parts:
		var p: Node3D = parts[n]
		var o: Vector3 = pv[n]
		match n:
			"Bolt":
				p.transform = _bolt_at(m) * Transform3D(Basis.IDENTITY, o)
			"Handle":
				p.position = o + Vector3(0, 0, float(m["handle"]) * float(gun.get("handle_travel", 0.05)))
			"Trigger":
				p.rotation.x = -0.22 * _pull
			"Mag", "Belt":
				var mo: Vector3 = pv["Mag"]
				p.transform = Transform3D(Basis.IDENTITY, mo) * (m.get("mag", Transform3D.IDENTITY) as Transform3D) * Transform3D(Basis.IDENTITY, o - mo)
				if n == "Belt":
					var phase := fposmod(_fed, 1.0)
					Guns.lay_belt(p, phase, _belt_left + (1 if phase > 0.001 else 0), 0.0016 * clampf(1.0 - _bolt * 5.0, 0.0, 1.0))
			"Hammer":
				var hm: Array = gun["hammer"]
				var hk := float(m.get("hammer", 0.0))
				p.rotation.x = -float(hm[0]) * hk if hk > 0.0 else -float(hm[1]) * hk
			"Crane":
				p.rotation.z = float(gun["swing"]) * float(m.get("swing", 0.0))
			"Cyl":
				p.transform = _open_axis(float(m.get("swing", 0.0))) * Transform3D(Basis(Vector3.BACK, -float(m.get("turn", 0.0)) * TAU / 5.0), Vector3.ZERO)
			"Rounds", "Empties", "Rod":
				var out := float(m.get("rod", 0.0)) * 0.026
				var what := int(m.get("cases", 2))
				p.transform = _open_axis(float(m.get("swing", 0.0))) * Transform3D(Basis(Vector3.BACK, -float(m.get("turn", 0.0)) * TAU / 5.0), Vector3(0, 0, out))
				p.visible = (n == "Rounds" and what == 2) or (n == "Empties" and what == 1) or (n == "Rod" and float(m.get("swing", 0.0)) > 0.0)
			"Loader":
				p.visible = bool(m.get("loader_on", false))
				if p.visible:
					var lt := _open_axis(1.0)
					p.transform = Transform3D(Basis.IDENTITY, lt.origin) * (m["loader"] as Transform3D) * Transform3D(lt.basis, Vector3(0, 0, 0.0014))
			"Tube":
				p.position = o + Vector3(0, 0, -float(m.get("tube", 0.0)) * float(gun["tube_travel"]))
			"Round40":
				p.visible = bool(m.get("round40_on", false))
				if p.visible:
					p.transform = Transform3D(Basis.IDENTITY, gun["seat"]) * (m["round40"] as Transform3D)
			"Cover":
				p.rotation.x = -1.15 * float(m.get("cover", 0.0))
			"Pump":
				p.position = o + Vector3(0, 0, float(m.get("pump", 0.0)) * float(gun["pump_travel"]))
			"Shell":
				p.visible = bool(m.get("shell_on", false))
				p.transform = Transform3D(Basis.IDENTITY, o) * (m.get("shell", Transform3D.IDENTITY) as Transform3D)
			"Rocket":
				p.visible = _loaded
				p.transform = Transform3D(Basis.IDENTITY, o) * (m.get("rocket", Transform3D.IDENTITY) as Transform3D)


## Keep the muzzle node where you SEE the tip of the barrel. The gun is drawn with its own field of view, so a flash
## put at the tip's own position by the game's camera would show up beside it.
func _aim_muzzle(g: Transform3D) -> void:
	var p := g * (gun["muzzle"] as Vector3)
	var s := 1.0
	var cam := get_parent() as Camera3D
	if cam:
		s = tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(Mats.FOV) * 0.5)
	_muz.transform = Transform3D(g.basis, Vector3(p.x * s, p.y * s, p.z))


# ================================================================= empty cases
func _eject(force: float) -> void:
	fx.eject(str(FEEL[id]["shell"]), (gun["root"] as Node3D).transform, force)


func _build_grenade() -> Node3D:
	var b := VM.VB.new()
	b.mat(Color(0.20, 0.225, 0.14), 0.62, 0.1, 0.9, 0.8)
	b.lathe(Vector3(0, -0.034, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.014, 0.0005), Vector2(0.0225, 0.006), Vector2(0.0268, 0.017), Vector2(0.0275, 0.032), Vector2(0.0250, 0.046), Vector2(0.0185, 0.0560), Vector2(0.0115, 0.0600), Vector2(0.0110, 0.0640), Vector2(0, 0.0640)], 24, 0.0008)
	b.mat(Color(0.75, 0.62, 0.12), 0.6, 0.0, 0.3, 0.2)
	b.lathe(Vector3(0, 0.0140, 0), Vector3.UP, [Vector2(0.0254, 0), Vector2(0.0252, 0.0026), Vector2(0.0236, 0.0034)], 24, 0.0002)
	b.steel(1.5)
	b.cyl(Vector3(0, 0.028, 0), Vector3(0, 0.044, 0), 0.0078, 14)
	b.box(Vector3(0, 0.044, -0.004), Vector3(0.012, 0.008, 0.020), 0.0012)
	var path := PackedVector3Array([Vector3(0, 0.0475, -0.006), Vector3(0, 0.0485, -0.016), Vector3(0, 0.042, -0.025), Vector3(0, 0.026, -0.0290), Vector3(0, 0.004, -0.0300), Vector3(0, -0.012, -0.0290)])
	b.sweep(path, VM.Outline.rect(0.0018, 0.0095, 0.0005), Vector3.RIGHT, 0.0004)
	var ring := PackedVector3Array()
	for i in 15:
		var a := TAU * i / 14.0
		ring.append(Vector3(0.0165 + 0.0105 * cos(a + PI), 0.040 + 0.0105 * sin(a + PI), 0.004))
	b.sweep(ring, VM.Outline.oval(0.0020, 0.0020, 8), Vector3.BACK)
	var mi := MeshInstance3D.new()
	mi.name = "Grenade"
	mi.mesh = b.commit("grenade")
	mi.material_override = Mats.gun()
	Guns._vm(mi)
	return mi
