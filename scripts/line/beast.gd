extends CharacterBody3D
## The monster of a hunt (beasts.gd has its row, design/MONSTER_HUNT.md the ideas): one body and one brain for all of them. What only
## one of them does is in beast_<id>.gd, which extends this. It has the fields and functions of a fighter, so guns, brains, the
## radio and the screen treat it like anybody else; `downed` = nobody shoots at it now (asleep, in the film, gone).
##
##   mood        "sleep" "film" (the hunt moves it) "fight" "stun" "own" (beast_<id>.gd has it do something) "gone"
##   chest()     where to aim now: the weak spot when it's open
##   ask(k, v)   the model's extra poses (lie, stun, droop ...): it gets there by itself
##   stun(secs), open_up(secs)      its weak spots count in full
##   phase, phase_over(n), beaten   health goes down phase by phase; a phase only ends once its trick has worked (`tricked`)
##
## Its shapes follow the model's Hit_ nodes on layers 4 (bullets, rockets) and 1024 (grenades bounce off). Nobody bumps into them the
## physics' way: _shove() moves people out of its legs with move_and_collide, so a wall always wins and nobody ends up inside one.

signal phase_over(n: int)
signal beaten
signal hit_landed(kind: String)
signal marched                    # it has got where march() sent it

const Monsters := preload("res://scripts/battle/models_monster.gd")
const Beasts := preload("res://scripts/line/beasts.gd")
const Ways := preload("res://scripts/line/beast_ways.gd")
const LAYER := 4 | 1024
const TALL := 1.45                # how high up a person its legs can push

# what a fighter has
## With friends (wire.gd): it lives on the host's computer. The others have one too, built by the same _place(), that only looks like it:
## _state() tells what it does, play_one() shows that. What a beast_<id>.gd has to keep to (CONTRACT.md has it with examples):
##   shares()             names of its variables that its looks need ("rise", "sea"): they're the same on every computer
##   _seen(dt)            everything you see or hear that goes on for a while (a flame, a rumble): runs on every computer, every step
##   everywhere("_burst", [p])   everything you see once (sparks, a splash): runs on every computer; its name must be in shows()
##   game.big_sound / game.sound / game.shake / dust() / lob() / wave() / hurt() / smash() look after the others by themselves
##   never game.me: near_you() is whoever of you is nearest, is_you(uid) says if a person did it
var by_itself := true
var game: Node
var uid := 0
var team := 0
var kit_id := "beast"
var kit := {"name": "Monster"}
var call_sign := ""
var role := ""
var is_player := false
# (what every fighter has since there is Wi-Fi: fighter.gd says what each is)
var peer := 0
var copy := false
var grounded := true
var asleep := false
var last_push := Vector3.ZERO
var last_blown := false
var brain = null
var hp := 1000.0
var max_hp := 1000.0
var alive := true
var downed := true
var bleed := 0.0
var ctl := {"yaw": 0.0, "pitch": 0.0, "fire": false}
var crouch := 0.0
var speed := 0.0
var sprinting := false
var model: Node3D
var place := ""
var last_hit_t := -99.0
var last_hit_from := Vector3.ZERO
var last_shooter := 0
var suppressed := 0.0
var fired_t := 0.0
var grenades := 0
var died_t := 0.0
var riding: Node3D = null
var armor := 0.0

# what it is and does
var row := {}
var hard := {}
var ways: Ways
var mood := "sleep"
var phase := 1
var tricked := false              # its trick has worked in this phase
var phase_t := 0.0                # how long you've been at it in this phase
var target: Node = null
var action := ""
var act := {}                     # the attack's row
var act_t := 0.0
var act_wind := 1.0
var act_time := 0.0
var act_len := 2.0
var act_point := Vector3.ZERO
var keep := Rect2()               # it stays in here (plan metres), if set
var goal := Vector3.INF           # "own", "film": where it walks
var arrived := false
var no_way := false               # there was none to where it wanted to go
var open_t := 0.0                 # so long its weak spots are open
var stun_t := 0.0
var calm_t := 0.0                 # so long it leaves you alone (after a fresh start)
var yaw := 0.0
var fast := false
var look_at_me := true
var glow := -1.0                  # how bright its weak spot is, whatever it does (>= 0; the film)
var aim_spot := Vector3.INF       # beast_<id>.gd: shoot at this instead

var _hits: Array = []             # {node, cs, r, h, weak, part, off (not there now), first (metres it's preferred by where shapes overlap)}
var _cds := {}
var _wait := 1.5
var _path := PackedVector3Array()
var _pi := 0
var _path_t := -9.0
var _path_to := Vector3.INF
var _pick_t := 0.0
var _blind_t := 0.0               # it can't see anybody
var _look_t := 0.0
var _danger := {}
var _tick := 0.0
var _landed := false
var _pose := {}                   # what the model does now, and what it should
var _want := {"lid": 0.0}
var _rate := {}
var _anim := {}
var _ember := 0.4
var _hurt_t := 9.0
var _mouth: Node3D
var _cam: Node3D
var _tilt := 0.0
var _spin := 0.0
var _last_yaw := 0.0
var _lobs: Array = []             # what it threw, still in the air
var _kicked := {}
var _last_say := {}
var _stuck_t := 0.0
var _stuck_p := Vector3.ZERO
var _rope: Array = []             # the tail behind it: joints on the ground
var _links: Array = []            # and how long each piece is
var _houses: Array = []
var _team_hits := 0.0             # for the test's line: what everybody did
var damage := {"me": 0.0, "team": 0.0, "bang": 0.0, "trick": 0.0}
var seen_acts := {}
var felled := {}
var shove_r := 30.0               # nobody further away than this can be touched by it


func setup(g: Node, r: Dictionary) -> void:
	game = g
	row = r
	uid = g.next_uid()
	hard = Beasts.HARD[g.difficulty]
	kit = {"name": str(r["name"])}
	call_sign = str(r["name"])
	max_hp = float(r["hp"]) * float(hard["hp"]) * (1.0 + 0.4 * (Net.players.size() - 1) if g.wire else 1.0)          # (more of you: it lasts longer)
	copy = only_seen()
	hp = max_hp
	collision_layer = LAYER
	collision_mask = 0
	name = "Beast"
	_make_model()
	for n in model.find_children("Hit_*", "", true, false):
		_add_hit(n as Node3D, str(n.name).substr(4), n.get_meta("weak", false) == true)
	_mouth = model.find_child("Mouth", true, false) as Node3D
	_cam = model.find_child("CamTarget", true, false) as Node3D
	ways = Ways.new()
	_make_ways()
	for p in g.level.places:
		if str(p["kind"]) == "building":
			var b: AABB = p["box"]
			_houses.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	game.calls._called[uid] = INF          # the hunt says who's here, not "one tango, by the bakery"


func _make_ways() -> void:
	ways.make(game, float(row["wide"]))


func _make_model() -> void:
	model = Monsters.build(str(row["model"]))
	model.name = "Model"
	model.scale = Vector3.ONE * float(row["scale"])
	add_child(model)
	_layers(model)


func _layers(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 4
	for c in n.get_children():
		_layers(c)


func _add_hit(n: Node3D, part: String, weak: bool) -> Dictionary:
	var k := float(row["scale"])
	var r := float(n.get_meta("r", 1.0)) * k
	var h := float(n.get_meta("h", 0.0)) * k
	var cs := CollisionShape3D.new()
	if h > r * 2.0:
		var c := CapsuleShape3D.new()
		c.radius = r
		c.height = h
		cs.shape = c
	else:
		var s := SphereShape3D.new()
		s.radius = r
		cs.shape = s
		h = 0.0
	add_child(cs)
	var e := {"node": n, "cs": cs, "r": r, "h": maxf(0.0, h - r * 2.0) * 0.5, "weak": weak, "part": part, "last": Vector3.ZERO, "v": 0.0, "off": false, "first": 0.0}
	_hits.append(e)
	return e


## It stands here now, looking along `turn`.
func put(p: Vector3, turn: float) -> void:
	global_position = p
	yaw = turn
	rotation.y = turn
	goal = Vector3.INF
	_path = PackedVector3Array()
	_lay_rope()
	_pose_now(0.0)


# ---------------------------------------------------------------- what others ask
func active() -> bool:
	return alive and not downed


func eye() -> Vector3:
	return _mouth.global_position if _mouth else global_position + Vector3(0, 5, 0)


func chest() -> Vector3:
	if aim_spot != Vector3.INF:
		return aim_spot
	if mood == "stun":
		return throat()
	if open_t > 0.0:
		return weak_point()
	return _cam.global_position if _cam else global_position + Vector3(0, 3, 0)


## Where to shoot when it's stunned.
func throat() -> Vector3:
	return eye()


## The middle of one of its parts ("Head").
func _hit_at(part: String) -> Vector3:
	for h in _hits:
		if h["part"] == part:
			return (h["node"] as Node3D).global_position
	return eye()


## The weak spot nearest to you.
func weak_point() -> Vector3:
	var best := eye()
	var bd := 1e9
	var me: Vector3 = game.me.global_position
	for h in _hits:
		if h["weak"]:
			var p: Vector3 = (h["node"] as Node3D).global_position
			if p.distance_to(me) < bd:
				bd = p.distance_to(me)
				best = p
	return best


## The nearest place where somebody can stand and walk away from (what a hunt has put up later isn't on the walking map: beast_crane.gd
## found that out).
func room_by(p: Vector3) -> Vector3:
	var home: Vector3 = game.level.near(game.mission.checkpoint())
	for r: float in [0.0, 1.0, 2.0, 3.0, 4.5, 6.0, 8.0, 11.0, 15.0]:
		for k in (1 if r == 0.0 else 10):
			var a := TAU * k / 10.0
			var g: Vector3 = game.mission._by(p + Vector3(cos(a), 0, sin(a)) * r)
			if not in_the_way(g, 0.36) and not (game.level.path(g, home) as PackedVector3Array).is_empty():
				return g
	return home


func in_the_way(p: Vector3, wide: float, tall := 1.5) -> bool:
	var c := CapsuleShape3D.new()
	c.radius = wide
	c.height = tall
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.collision_mask = 1 | 256
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.33 + tall * 0.5, 0))
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


var _jam := {}
var _jam_t := 0.0

## Monsters throw people about: whoever is really inside something for a second is put beside it. Every computer does it for its own people.
func free_people(dt: float) -> void:
	_jam_t -= dt
	if _jam_t > 0.0:
		return
	_jam_t = 0.4
	for u in game.people() + game.squad():
		if game.wire and game.wire.not_mine(u):          # (a friend's own computer looks after him)
			continue
		if not u.active() or u.riding != null or not in_the_way(u.global_position, 0.20, 1.5 - 0.7 * clampf(u.crouch, 0.0, 1.0)):          # (crouching under a beam isn't stuck)
			_jam.erase(u.uid)
			continue
		_jam[u.uid] = int(_jam.get(u.uid, 0)) + 1
		if int(_jam[u.uid]) >= 3:
			_jam.erase(u.uid)
			var out := room_by(u.global_position)
			print("BEAST freed %s from %s to %s" % [u.kit_id, str(game.plan_of(u.global_position).snappedf(0.1)), str(game.plan_of(out).snappedf(0.1))])
			u.global_position = out + Vector3(0, 0.1, 0)
			u.velocity = Vector3.ZERO


## The person nearest to `p` (alone: always you).
func somebody(p := Vector3.INF) -> Node:
	var best: Node = game.me
	var bd := 1e9
	var from := p if p != Vector3.INF else global_position
	for u in game.people():
		var d: float = u.global_position.distance_to(from) + (0.0 if u.active() else 60.0)
		if d < bd:
			bd = d
			best = u
	return best


func look() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func gun() -> Dictionary:
	return {}


func muzzle() -> Node3D:
	return _mouth


## Somebody on the ground could hit it now with something big: your gunner uses his rockets.
func wants_rocket() -> bool:
	return active() and (mood == "stun" or open_t > 1.0)


func ask(k: String, v: float, secs := 0.6) -> void:
	_want[k] = v
	_rate[k] = 1.0 / maxf(0.02, secs)


func open_up(secs: float) -> void:
	open_t = maxf(open_t, secs)


func only_seen() -> bool:
	return game.wire != null and not game.wire.host


func near_you() -> Node:
	return game.mission.nearest_of_us(global_position) if game.wire else game.me


func is_you(id: int) -> bool:
	return game.me != null and id == game.me.uid or game.wire != null and game.is_person(id)


## Runs a function that's only looks on every computer.
func everywhere(what: String, args := []) -> void:
	if only_seen():
		return
	if game.wire:
		game.wire.did("beast", what, args, false)
		game.wire.mute += 1
	callv(what, args)
	if game.wire:
		game.wire.mute = maxi(0, game.wire.mute - 1)


func shows() -> Array:
	return ["_dust", "_bang_look", "_lob_seen"] + more_shows()


## Yours, in beast_<id>.gd.
func more_shows() -> Array:
	return []


func shares() -> Array:
	return []


func _seen(_dt: float) -> void:
	pass


## An explosion that's only looks (fx.explosion), for everybody.
func bang_look(p: Vector3, size: float, kind := "he", ground := "ground") -> void:
	if game.fx or game.wire:
		everywhere("_bang_look", [p, size, kind, ground])


func _bang_look(p: Vector3, size: float, kind: String, ground: String) -> void:
	if game.fx:
		game.fx.explosion(p, Vector3.UP, size, kind, ground)


## The red that belongs to what it's doing now.
func red() -> Dictionary:
	if not only_seen():
		return _danger
	for d in game.mission.dangers:
		if str(d.get("what", "")) == action:
			return d
	return {}


# ---------------------------------------------------------------- what the others' computers are told
var _marks := {}

## A moment on the clock that doesn't tremble.
func _mark(k: String, t: float) -> float:
	if absf(float(_marks.get(k, -99.0)) - t) > 0.07:
		_marks[k] = snappedf(t, 0.01)
	return _marks[k]


func cast() -> Array:
	return [[self, _state() if not only_seen() else {}]]


func _state() -> Dictionary:
	var want := {}
	for k in _want:
		want[k] = [snappedf(float(_want[k]), 0.01), snappedf(float(_rate.get(k, 1.6)), 0.05)]
	var off := 0
	for i in _hits.size():
		off |= (1 << i) if _hits[i]["off"] else 0
	var own := {}
	for n in shares():
		var v = get(n)
		own[n] = snappedf(v, 0.02) if v is float else (v.duplicate(true) if v is Array or v is Dictionary else v)
	var c: float = game.clock
	var o := {"mood": mood, "phase": phase, "action": action, "want": want, "off": off, "own": own, "hp": snappedf(hp, 10.0), "max": max_hp, "down": downed, "look": look_at_me, "glow": glow, "speed": speed,
		"to": int(target.uid) if is_instance_valid(target) else 0, "hop": hopping(), "tricked": tricked,
		"open": _mark("open", c + open_t) if open_t > 0.0 else 0.0, "stun": _mark("stun", c + stun_t) if mood == "stun" else 0.0, "hurt": _mark("hurt", c - _hurt_t) if _hurt_t < 3.0 else 0.0,
		"spot": aim_spot, "rumble": snappedf(_rumble_db, 0.5) if _rumble_t > 0.0 else -99.0}
	if action != "":
		o.merge({"began": _mark("act", c - act_t), "wind": act_wind, "time": act_time, "len": act_len, "point": act_point.snappedf(0.25)})
	return o


var _was_at := Vector3.INF
var _hop_seen := false

## A friend's computer: looks like the host's.
func play_one(_i: int, d: Dictionary, dt: float) -> void:
	if not d.has("mood") or not d["want"] is Dictionary or not d["own"] is Dictionary:
		return
	var c: float = game.clock
	yaw = rotation.y
	if _was_at == Vector3.INF or global_position.distance_to(_was_at) > 6.0:
		_lay_rope()
	_was_at = global_position
	mood = str(d["mood"])
	phase = clampi(int(d["phase"]), 1, 3)
	if str(d["action"]) != action:
		action = str(d["action"])
		act = (row["attacks"] as Dictionary).get(action, {})
	if action != "" and d.has("began"):
		act_t = c - float(d["began"])
		act_wind = float(d["wind"])
		act_time = float(d["time"])
		act_len = float(d["len"])
		act_point = d["point"]
	for k in d["want"]:
		if d["want"][k] is Array and d["want"][k].size() == 2:
			_want[k] = float(d["want"][k][0])
			_rate[k] = float(d["want"][k][1])
	for i in _hits.size():
		var no: bool = int(d["off"]) >> i & 1 == 1
		if _hits[i]["off"] != no:
			_hits[i]["off"] = no
			(_hits[i]["cs"] as CollisionShape3D).set_deferred("disabled", no)
	hp = float(d["hp"])
	max_hp = maxf(1.0, float(d["max"]))
	downed = d["down"] == true
	tricked = d["tricked"] == true
	look_at_me = d["look"] == true
	glow = float(d["glow"])
	speed = float(d["speed"])
	velocity = look() * speed
	target = game.by_uid(int(d["to"]))
	_hop_seen = d["hop"] == true
	open_t = maxf(0.0, float(d["open"]) - c)
	stun_t = maxf(0.0, float(d["stun"]) - c)
	_hurt_t = c - float(d["hurt"]) if float(d["hurt"]) > 0.0 else 9.0
	aim_spot = d["spot"] if d["spot"] is Vector3 else Vector3.INF
	for n in shares():
		if d["own"].has(n) and typeof(d["own"][n]) == typeof(get(n)):
			set(n, d["own"][n])
	_drag_rope()
	_pose_now(dt)
	_shove(dt)
	_fly(dt)
	if float(d["rumble"]) > -90.0:
		Sfx.loop3d("beast_rumble", "burrow_rumble", global_position + Vector3(0, 1, 0), float(d["rumble"]))
	if mood in ["fight", "stun"]:
		free_people(dt)
	_seen(dt)


## What your shot did, on your own screen: 0 its hide, 1 a weak spot that's shut, 2 where it counts.
func felt(what: int) -> void:
	game.stats["hits"] += 1
	if what > 0:
		game.stats["heads"] += 1 if what == 2 else 0
		game.hud.on_hit(what == 2, false)
	else:
		game.hud.on_plate()


func _feels(id: int, what: int) -> void:
	if game.me != null and id == game.me.uid:
		felt(what)
	elif game.wire and game.wire.host and game.is_person(id):
		game.wire.tell_to(game.by_uid(id).peer, "beast_hit", [what])


func _aloud(on: bool) -> void:
	if game.wire:
		game.wire.loud = maxi(0, game.wire.loud + (1 if on else -1))


func voice(what: String, db := 0.0, pitch := 1.0) -> void:
	game.big_sound(what, eye(), db, pitch)


# ---------------------------------------------------------------- getting hurt
static func _off(h: Dictionary, p: Vector3) -> float:
	var n: Node3D = h["node"]
	var t := n.global_transform
	var ax := t.basis.y.normalized() * float(h["h"])
	return Geometry3D.get_closest_point_to_segment(p, t.origin - ax, t.origin + ax).distance_to(p) - float(h["r"])


func part_at(p: Vector3) -> Dictionary:
	var best: Dictionary = _hits[0]
	var bd := 1e9
	for h in _hits:
		if h["off"]:
			continue
		var d := _off(h, p) - (0.25 if h["weak"] else 0.0) - float(h["first"])
		if d < bd:
			bd = d
			best = h
	return best


## Does a hit on this part count in full now?
func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun") or mood == "stun" and str(h["part"]) in ["Head", "Mouth", "Neck"]


func take_hit(dmg: float, from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	if not alive or dmg <= 0.0 or only_seen():
		return
	_aloud(true)                          # (what comes of it is for everybody)
	_take(dmg, from, shooter, at, how)
	_aloud(false)


func _take(dmg: float, from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	last_hit_t = game.clock
	last_hit_from = from
	last_shooter = shooter
	if mood == "sleep":
		woken(shooter)
		return
	if downed:
		return
	var h := part_at(at)
	if _own_hit(h, dmg, shooter, at, how):
		return
	var weak: bool = h["weak"]
	var full := counts(h)
	var k := float(row["skin"])
	if weak:
		k = float(row["weak"] if full else row["hard"])
	elif full:
		k = float(row["throat"])
	if how == "blast":
		k = float(row["bang"]) * (1.6 if full else 1.0)
	elif how == "knife":
		k = 0.4
	var mine: bool = is_you(shooter)
	if not mine:
		k *= float(hard["team"])
	_lose(dmg * k, "bang" if how == "blast" else ("me" if mine else "team"))
	if mine:
		_feels(shooter, 2 if full else (1 if weak else 0))
	if how == "bullet" and not full and randf() < 0.4 and game.near_camera(at, 60.0):
		game.sound("hit/stone", at, -2.0, 0.8)
	if full:
		_hurt_t = minf(_hurt_t, 0.12) if randf() < 0.3 else _hurt_t


## An explosion beside it: it counts from its hide, not from its middle (shots.gd explode).
func blast_hit(p: Vector3, dmg: float, r: float, shooter: int) -> void:
	if only_seen():
		return
	var bd := 1e9
	var best: Dictionary = _hits[0]
	for h in _hits:
		if h["off"]:
			continue
		var d := maxf(0.0, _off(h, p)) - (0.6 if h["weak"] else 0.0)
		if d < bd:
			bd = d
			best = h
	if bd >= r:
		return
	_hurt_t = 0.0
	take_hit(dmg * (1.0 - pow(maxf(0.0, bd) / r, 1.5)), p, shooter, (best["node"] as Node3D).global_position, "blast")


func _lose(d: float, who: String) -> void:
	if mood == "gone" or calm_t > 0.0 and who != "trick":
		return
	if who != "trick":
		d *= 1.0 + clampf((phase_t - float(hard["patience"])) / 45.0, 0.0, 2.0)
	damage[who] = float(damage[who]) + d
	var third := max_hp / 3.0
	var least := max_hp - third * phase
	if not tricked:
		least += third * 0.10            # the last bit of a phase waits for the trick
	hp = maxf(least, hp - d) if hp > least else hp
	if tricked and hp <= max_hp - third * phase + 0.5 and mood != "own" and action != "roar":
		_phase_done()


func _phase_done() -> void:
	hp = max_hp - max_hp / 3.0 * phase
	tricked = false
	phase_t = 0.0
	_stop_act()
	open_t = 0.0
	stun_t = 0.0
	ask("stun", 0.0)
	print("BEAST phase %d over t=%.0f %s" % [phase, game.clock, str(damage)])
	mood = "own"
	if phase >= 3:
		hp = 0.0
		downed = true
		beaten.emit()
	else:
		phase_over.emit(phase)


## The trick worked: `d` is what it costs him (a share of a phase), and he's stunned.
func trick(share: float, secs: float) -> void:
	tricked = true
	stun(secs)
	_lose(max_hp / 3.0 * share, "trick")


func stun(secs: float) -> void:
	if mood in ["gone", "film"]:
		return
	_stop_act()
	mood = "stun"
	stun_t = secs
	open_t = maxf(open_t, secs)
	goal = Vector3.INF
	_path = PackedVector3Array()
	_hurt_t = 0.0
	ask("stun", 1.0, 0.55)
	ask("lid", 0.62)
	voice("monster_hurt", 5.0, 0.85)


## Everybody was down: this phase again, a bit of what you did still counts, and it leaves you alone for a moment.
func again(calm := 6.0) -> void:
	_stop_act()
	var top := max_hp - max_hp / 3.0 * (phase - 1)
	hp = lerpf(top, hp, {"easy": 0.7, "normal": 0.5, "hard": 0.25}[game.difficulty]) if hp < top else top
	tricked = false
	calm_t = calm
	open_t = 0.0
	stun_t = 0.0
	ask("stun", 0.0)
	mood = "fight"
	downed = false
	target = null
	_wait = calm


# ---------------------------------------------------------------- for beast_<id>.gd to fill in
func woken(_by: int) -> void:
	pass


## A bullet hit something of its own (a fuel tank in its jaws): true = that's dealt with.
func _own_hit(_h: Dictionary, _dmg: float, _shooter: int, _at: Vector3, _how: String) -> bool:
	return false


## Mood "own": it does what only it can. Here: it marches off somewhere, whatever happens, and `marched` says when it's there.
var _marching := false


func march(p: Vector3) -> void:
	_stop_act()
	mood = "own"
	_marching = true
	fast = true
	goal = ways.near(p)
	_path = PackedVector3Array()


func _own(_dt: float) -> void:
	if _marching and action == "" and goal == Vector3.INF and arrived:
		_marching = false
		marched.emit()


## In a fight, before it chooses an attack: true = it's busy with something of its own.
func _busy(_dt: float) -> bool:
	return false


func _may(_id: String, _a: Dictionary) -> bool:
	return true


## An attack goes on (time > 0): every step while it lasts.
func _going_on(_dt: float) -> void:
	pass


## The moment an attack lands. true = done here, nothing more to do.
func _lands() -> bool:
	return false


func _act_over(_id: String) -> void:
	pass


func _step_down() -> void:
	pass


## It has come round again.
func _stun_over() -> void:
	_begin_roar()


## Something the model reports: "beat" (a fist on its chest), "roar", "land" ...
func _event(_e: String) -> void:
	pass


# ---------------------------------------------------------------- every step
func _physics_process(dt: float) -> void:
	if only_seen():                      # (play_one() does it)
		return
	_aloud(true)
	_live(dt)
	_aloud(false)


func _live(dt: float) -> void:
	open_t = maxf(0.0, open_t - dt)
	calm_t = maxf(0.0, calm_t - dt)
	_hurt_t += dt
	suppressed = 0.0
	for k in _cds:
		_cds[k] = float(_cds[k]) - dt
	if game.playing and mood in ["fight", "stun"]:
		phase_t += dt
	if not _hop.is_empty():
		_hopping(dt)
	elif game.playing or mood in ["film", "sleep", "own"]:
		match mood:
			"stun":
				stun_t -= dt
				if bool(row.get("faces", false)):          # the trick worked, so what you want to shoot is on your side
					var me: Vector3 = near_you().global_position - global_position
					if Vector2(me.x, me.z).length() > 5.0:          # (you're under it: it doesn't turn its head onto you)
						_turn_to(atan2(-me.x, -me.z), dt, 1.5)
				if stun_t <= 0.0:
					ask("stun", 0.0, 0.9)
					ask("lid", 0.1)
					mood = "fight"
					_wait = 1.4
					_stun_over()
			"fight":
				_fight(dt)
			"own":
				_own(dt)
		if action != "":
			_acting(dt)
	if _hop.is_empty():
		_walk(dt)
	_pose_now(dt)
	_shove(dt)
	_fly(dt)
	_tread(dt)
	if _rumble_t > 0.0:
		_rumble_t -= dt
		Sfx.loop3d("beast_rumble", "burrow_rumble", global_position + Vector3(0, 1, 0), _rumble_db)
	if mood in ["fight", "stun"]:
		free_people(dt)
	_seen(dt)


func _fight(dt: float) -> void:
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	if action != "" or _busy(dt):
		return
	if target == null:
		goal = Vector3.INF
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var sees := _sees(target)
	_blind_t = 0.0 if sees else _blind_t + dt
	_wait -= dt
	if _wait <= 0.0 and calm_t <= 0.0:
		var id := _pick_attack(d, to, sees)
		if id != "":
			begin(id)
			return
	# somewhere better: in sight, and not too far
	var stand := float(row["stand"])
	if not sees and _blind_t > 1.2:
		_look_for(target)
		fast = true
	elif d > stand * 1.5:
		_toward(target.global_position, stand * 0.9)
		fast = d > stand * 2.2
	else:
		goal = Vector3.INF
	if goal == Vector3.INF:            # nowhere better to go: at least it faces you (and throws something at the house you're in)
		_turn_to(atan2(-to.x, -to.z), dt, 0.8)


## Whoever it goes for now: you more often than anybody else, but not all the time.
func _choose() -> void:
	_pick_t = randf_range(6.0, 10.0)
	var best: Node = null
	var bk := 1e9
	for u in game.fighters:
		if u.team != 1 or not u.active():
			continue
		var k: float = u.global_position.distance_to(global_position) * randf_range(0.7, 1.3)
		if u.is_player:
			k *= 0.55 if target != u else 1.15
		if not _sees(u):
			k += 18.0
		if k < bk:
			bk = k
			best = u
	target = best


func _sees(u: Node) -> bool:
	return is_instance_valid(u) and game.can_see(self, u)


func _pick_attack(d: float, to: Vector3, sees: bool) -> String:
	var off := absf(angle_difference(yaw, atan2(-to.x, -to.z)))
	var list := []
	var sum := 0.0
	for id: String in row["attacks"]:
		var a: Dictionary = row["attacks"][id]
		var near := float(a["near"])
		if _blind_t > 3.0 and str(a["kind"]) == "lob":          # you're in a house: it throws something at the house, from wherever it is
			near = minf(near, 7.0)
		if float(_cds.get(id, 0.0)) > 0.0 or phase < int(a.get("from", 1)) or d < near or d > float(a["far"]) or not _may(id, a):
			continue
		if bool(a.get("back", false)):
			if off < 1.9:
				continue
		elif off > float(a.get("face", 1.0)):
			continue
		if not sees and not a.has("walls"):
			continue
		var w := float(a.get("w", 1.0)) * (0.35 if id == str(_cds.get("last", "")) else 1.0)
		list.append([id, w])
		sum += w
	var x := randf() * sum
	for q in list:
		x -= float(q[1])
		if x <= 0.0:
			return q[0]
	return ""


## An attack begins: you see it coming, and where it lands is red on the ground.
func begin(id: String, at := Vector3.INF) -> void:
	var a: Dictionary = row["attacks"][id]
	action = id
	act = a
	act_t = 0.0
	act_wind = float(a["wind"]) * float(hard["wind"]) * (0.88 if phase == 3 else 1.0)
	act_time = float(a.get("time", 0.0))
	act_len = act_wind + act_time + float(a["rest"]) * float(hard["rest"])
	_landed = false
	_tick = 0.0
	goal = Vector3.INF
	_path = PackedVector3Array()
	_cds[id] = act_len + float(a["cd"]) * float(hard["rest"])
	_cds["last"] = id
	seen_acts[id] = int(seen_acts.get(id, 0)) + 1
	act_point = at if at != Vector3.INF else (target.global_position if is_instance_valid(target) else global_position + look() * 10.0)
	_danger = {}
	match str(a["kind"]):
		"circle", "ring":
			_danger = {"kind": a["kind"], "pos": _ahead(float(a.get("ahead", 0.0))), "r": float(a["r"]), "hole": float(a.get("hole", 0.0))}
		"fan":
			_danger = {"kind": "fan", "pos": _ahead(float(a.get("ahead", 0.0))), "r": float(a["r"]), "half": float(a["half"]), "dir": -look() if bool(a.get("back", false)) else look(), "from": 0.0}
		"lane":
			_danger = {"kind": "lane", "pos": _ahead(float(a.get("ahead", 0.0))), "r": float(a["r"]), "wide": float(a["wide"]), "dir": look()}
	if not _danger.is_empty():
		_danger.merge({"t": act_wind, "all": act_wind, "stay": act_time, "what": id})
		game.mission.dangers.append(_danger)
	_shout(id, a)


func _ahead(m: float) -> Vector3:
	var p := global_position + look() * m
	p.y = game.level.ground_at(p.x, p.z)
	return p


## Your team shouts what's coming (not every single time).
func _shout(id: String, a: Dictionary) -> void:
	if not a.has("say") or game.clock - float(_last_say.get(id, -99.0)) < 9.0:
		return
	_last_say[id] = game.clock
	var me: Vector3 = game.me.global_position
	var s: Node = null
	for u in game.squad():
		if u.active() and not u.is_player and (s == null or u.global_position.distance_to(me) < s.global_position.distance_to(me)):
			s = u
	if s:
		var list: Array = a["say"]
		var me_: String = action
		game.calls.say(s.call_sign, str(list[randi() % list.size()]), 4, "", 0.0, Vector3.INF, func() -> bool: return action == me_ and act_t < act_wind + 0.4, 1.0)


func _begin_roar() -> void:
	action = "roar"
	act = {"kind": "", "wind": 1.0, "rest": 1.4}
	act_t = 0.0
	act_wind = 1.0
	act_time = 0.0
	act_len = 3.1
	_landed = false
	_danger = {}


func roar() -> void:
	_stop_act()
	_begin_roar()


func _stop_act() -> void:
	if not _danger.is_empty():
		game.mission.dangers.erase(_danger)
	_danger = {}
	action = ""


func _acting(dt: float) -> void:
	act_t += dt
	var k := str(act["kind"])
	if act_t < act_wind:
		# it still turns towards you, but not at the very end: then you can get away
		if is_instance_valid(target) and act_t < act_wind * 0.62 and k != "":
			var to: Vector3 = target.global_position - global_position
			if not bool(act.get("back", false)):
				_turn_to(atan2(-to.x, -to.z), dt, 1.0)
				act_point = target.global_position
			if not _danger.is_empty():
				_danger["pos"] = _ahead(float(act.get("ahead", 0.0)))
				if _danger.has("dir"):
					_danger["dir"] = -look() if bool(act.get("back", false)) else look()
	elif not _landed:
		_landed = true
		_hit()
		hit_landed.emit(action)
	if act_time > 0.0 and act_t >= act_wind and act_t < act_wind + act_time:
		_going_on(dt)
	if act_t >= act_len:
		var was := action
		_stop_act()
		_wait = randf_range(0.5, 1.3) * float(hard["rest"])
		_act_over(was)


func _hit() -> void:
	if action == "roar":
		voice(str(row["roar"]), 6.0)
		game.shake(global_position, 9.0)
		game.level.blast(eye(), 13.0, 40.0)          # windows
		return
	if act_time <= 0.0 and not _danger.is_empty():
		game.mission.dangers.erase(_danger)
	if _lands():
		return
	if _danger.is_empty() or act_time > 0.0:
		return
	var p: Vector3 = _danger["pos"]
	if act.has("walls"):
		var w: Array = act["walls"]
		var c := p + (_danger.get("dir", Vector3.ZERO) as Vector3) * float(_danger["r"]) * 0.55
		smash(c, float(w[0]), float(w[1]))
	for u in game.mission.inside_all(_danger):
		hurt(u, float(act["dmg"]), p, float(act.get("push", 0.0)))


## Walls, stalls, towers ... go down round `p`.
func smash(p: Vector3, r: float, power: float) -> void:
	p.y = game.level.ground_at(p.x, p.z) + 1.5
	game._blaster = null
	game.level.blast(p, r, power)
	var b = game.level.get("breakables")
	if b != null:
		for q in b.near_to(p, r * 0.6):
			b.smash(q["id"], null, look())


## It got somebody: `p` = where the blow landed. Behind a wall most of it goes by.
func hurt(u: Node, dmg: float, p: Vector3, push: float, what := "") -> void:
	var up: bool = not u.downed
	dmg *= float(hard.get("blow", 1.0))
	var share := 1.0
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), u.chest(), 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		share = 0.2
	u.take_hit(dmg * share, p, uid, u.chest(), "beast")
	if up and u.downed:                     # (for the tests: what puts people on the floor)
		what = what if what != "" else action
		felled[what] = int(felled.get(what, 0)) + 1
	if push > 0.0 and share > 0.5 and u.riding == null and is_instance_valid(u) and u.alive:
		var away: Vector3 = u.global_position - p
		away.y = 0.0
		game.push(u, away.normalized() * push + Vector3(0, minf(5.5, push * 0.55), 0))


# ---- a leap: from where it is to `to`, `high` metres over the straight line. Where it comes down is red as long as it's in the air.
var _hop := {}


func leap(to: Vector3, secs: float, high: float, a := {}, then := Callable(), d := {}) -> void:          # d: it was red there already
	_stop_act()
	goal = Vector3.INF
	_path = PackedVector3Array()
	if a.has("r") and d.is_empty():
		d = {"kind": "circle", "pos": to, "r": float(a["r"]), "t": secs, "all": secs, "stay": 0.0, "what": "leap"}
		game.mission.dangers.append(d)
	_hop = {"from": global_position, "to": to, "t": 0.0, "secs": secs, "high": high, "a": a, "d": d, "then": then}


func hopping() -> bool:
	return not _hop.is_empty() or _hop_seen


func _hopping(dt: float) -> void:
	_hop["t"] = float(_hop["t"]) + dt / float(_hop["secs"])
	var k := minf(1.0, float(_hop["t"]))
	var a: Vector3 = _hop["from"]
	var b: Vector3 = _hop["to"]
	var d := b - a
	if Vector2(d.x, d.z).length() > 1.0:
		yaw = rotate_toward(yaw, atan2(-d.x, -d.z), dt * 4.0)
	rotation = Vector3(0, yaw, 0)
	_tilt = 0.0
	global_position = a.lerp(b, k) + Vector3(0, 4.0 * k * (1.0 - k) * float(_hop["high"]), 0)
	velocity = d / float(_hop["secs"])
	if k < 1.0:
		return
	var h := _hop
	_hop = {}
	velocity = Vector3.ZERO
	game.mission.dangers.erase(h["d"])
	_landed_on(b, h["a"])
	if (h["then"] as Callable).is_valid():
		(h["then"] as Callable).call()


## Down it comes.
func _landed_on(p: Vector3, a: Dictionary) -> void:
	game.big_sound("monster_slam", p, 2.0)
	game.shake(p, 9.0)
	if game.fx and game.near_camera(p, 90.0):
		dust(p, float(a.get("r", 4.0)), 16)
	if a.has("walls"):
		smash(p, float(a["walls"][0]), float(a["walls"][1]))
	if a.has("dmg"):
		for u in game.mission.inside_all({"kind": "circle", "pos": p, "r": float(a["r"])}):
			hurt(u, float(a["dmg"]), p, float(a.get("push", 0.0)), "leap")


# ---- under its feet: tables, stalls, planters, low walls (breakables.gd)
var _tread_t := 0.0


func _tread(dt: float) -> void:
	_tread_t -= dt
	if _tread_t > 0.0 or mood in ["gone", "sleep"] or not _hop.is_empty() or not treads():
		return
	_tread_t = 0.12
	var b = game.level.get("breakables")
	if b == null:
		return
	for h in _hits:                      # whatever is low down on it and moves
		var t: Transform3D = (h["node"] as Node3D).global_transform
		var low := t.origin.y - absf(t.basis.y.normalized().y) * float(h["h"]) - float(h["r"])
		var g: float = game.level.ground_at(t.origin.x, t.origin.z)
		if low < g + 1.3 and float(h["v"]) > 0.5:
			var end := t.origin - t.basis.y.normalized() * float(h["h"]) * signf(t.basis.y.y)
			b.trample(Vector3(end.x, g + 0.6, end.z), float(h["r"]) * 0.9, null)


## How fast it dares to walk here (1 = as always).
func pace() -> float:
	return 1.0


func treads() -> bool:
	return true


## A stone the size of a car, for throwing.
## A friend's computer: something flies there, too.
func _lob_seen(look_: Array, from: Vector3, to: Vector3, secs: float) -> void:
	if not only_seen() or _lobs.size() > 12:
		return
	var n := look_node(look_)
	if n:
		game.add_child(n)
		n.global_position = from
		_lobs.append({"node": n, "from": from, "to": to, "t": 0.0, "secs": clampf(secs, 0.1, 9.0), "a": {}, "d": {}})


## Makes a thrown thing from its "look". Yours, for your own kinds.
func look_node(l: Array) -> Node3D:
	if l.size() == 3 and str(l[0]) == "rock" and l[1] is float and l[2] is Color:
		return rock_node(clampf(l[1], 0.1, 4.0), l[2])
	return null


static func rock_node(r: float, c: Color) -> Node3D:
	var look_ := ["rock", r, c]
	var b := Monsters.SB.new()
	b.use("rock")
	b.paint(1.0, 0.9)
	r /= 0.46                               # (made as big as the giant is made, so the grain of the stone is the same)
	Monsters.rock(b, Vector3.ZERO, Vector3(r * 2.0, r * 1.8, r * 1.9), Basis(Vector3(0.3, 1, 0.2).normalized(), randf() * TAU), randi() % 900, 3, 0.5, 0.15, 0.0, 0.0, c)
	var m := MeshInstance3D.new()
	m.mesh = b.commit("stone")
	Monsters.dress_mesh(m, "golem", false)
	m.scale = Vector3.ONE * 0.46
	var n := Node3D.new()
	n.add_child(m)
	n.set_meta("look", look_)
	return n


## Its highest point.
static func top_of(n: Node3D) -> Vector3:
	var m := n.get_child(0) as MeshInstance3D
	var best := n.global_position
	for v: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var w := m.global_transform * v
		if w.y > best.y:
			best = w
	return best


# ---- a wave in the ground: it runs outwards from `p`. Jump over it!
func wave(p: Vector3, r: float, secs: float, dmg: float, push: float, what := "wave") -> void:
	p.y = game.level.ground_at(p.x, p.z)
	game.mission.dangers.append({"kind": "wave", "pos": p, "r": 2.0, "to": r, "speed": (r - 2.0) / secs, "t": 0.0, "stay": secs, "dmg": dmg, "push": push, "who": self, "what": what, "hit": {}})


# ---- things it throws or spits: they fly in an arc to a red circle
## `node` says how it was made (its "look": rock_node() writes it down, your own ones do the same), so that the others can make one, too.
func lob(node: Node3D, from: Vector3, to: Vector3, secs: float, a: Dictionary) -> void:
	if game.wire:
		game.wire.did("beast", "_lob_seen", [node.get_meta("look", ["rock", 0.8, Color(0.5, 0.5, 0.5)]), from, to, secs], false)
	game.add_child(node)
	node.global_position = from
	var d := {"kind": "circle", "pos": to, "r": float(a["r"]), "t": secs, "all": secs, "stay": 0.0, "what": "lob"}
	game.mission.dangers.append(d)
	_lobs.append({"node": node, "from": from, "to": to, "t": 0.0, "secs": secs, "a": a, "d": d})


func _fly(dt: float) -> void:
	for l in _lobs.duplicate():
		l["t"] = float(l["t"]) + dt
		var k := float(l["t"]) / float(l["secs"])
		var n: Node3D = l["node"]
		if k >= 1.0:
			_lobs.erase(l)
			game.mission.dangers.erase(l["d"])
			n.queue_free()
			if not only_seen():
				_lob_lands(l["to"], l["a"])
			continue
		var from: Vector3 = l["from"]
		var to: Vector3 = l["to"]
		n.global_position = from.lerp(to, k) + Vector3(0, 4.0 * k * (1.0 - k) * (2.0 + from.distance_to(to) * 0.12), 0)


func _lob_lands(p: Vector3, a: Dictionary) -> void:
	for u in game.mission.inside_all({"kind": "circle", "pos": p, "r": float(a["r"])}):
		var d: float = Vector2(u.global_position.x - p.x, u.global_position.z - p.z).length() / float(a["r"])
		hurt(u, float(a["dmg"]) * (1.0 - 0.6 * d * d), p, float(a.get("push", 0.0)), "thrown")
	if a.has("walls"):
		var w: Array = a["walls"]
		smash(p, float(w[0]), float(w[1]))


# ---------------------------------------------------------------- walking
func _turn_to(want: float, dt: float, k: float) -> bool:
	yaw = rotate_toward(yaw, want, float(row["turn"]) * k * dt)
	return absf(angle_difference(yaw, want)) < 0.05


## A place to stand about `d` m from `p`, on the side where it is now.
func _toward(p: Vector3, d: float) -> void:
	if game.clock - _path_t < 1.6 and goal != Vector3.INF:
		return
	var from := global_position - p
	from.y = 0.0
	var q := p + from.normalized() * minf(d, from.length())
	if keep.has_area():
		q = _kept(q)
	goal = ways.near(q)
	if goal.distance_to(global_position) < 3.0:
		goal = Vector3.INF


## Hiding? It looks for a place where its head can see you: near you if there is one, as near as it gets otherwise.
func _look_for(u: Node) -> void:
	if goal != Vector3.INF or game.clock < _look_t:
		return
	_look_t = game.clock + 2.5
	var p: Vector3 = u.global_position
	var head := eye().y - global_position.y
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var bk := 1e9
	for i in 18:
		var a := TAU * i / 18.0 + randf() * 0.3
		var q := p + Vector3(cos(a), 0, sin(a)) * randf_range(9.0, float(row["stand"]) * 2.0)
		if keep.has_area():
			q = _kept(q)
		q = ways.near(q, 6.0)
		if q == Vector3.INF:
			continue
		var clear := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, head, 0), u.chest(), 1)).is_empty()
		var k := q.distance_to(global_position) * 0.5 + q.distance_to(p) * 0.4 + (0.0 if clear else 60.0)
		if k < bk:
			bk = k
			best = q
	if best != Vector3.INF and best.distance_to(global_position) > 2.0:
		goal = best


func _kept(p: Vector3) -> Vector3:
	var a: Vector2 = game.plan_of(p)
	a = a.clamp(keep.position, keep.end)
	return game.mission.at(a.x, a.y)


func _walk(dt: float) -> void:
	var want := 0.0
	arrived = false
	if goal != Vector3.INF and mood != "stun" and (action == "" or mood == "film"):
		var asked := true
		if goal.distance_to(_path_to) > 1.5 or _path.is_empty():
			asked = game.clock - _path_t > 0.4          # (a moment between two questions)
			if asked:
				_path_t = game.clock
				_path = ways.path(global_position, goal)
				_path_to = goal
				_pi = 1
				no_way = _path.size() < 2 and Vector2(global_position.x - goal.x, global_position.z - goal.z).length() > 3.0
				if no_way:
					print("BEAST no way from %s to %s" % [str(game.plan_of(global_position)), str(game.plan_of(goal))])
		if not asked:
			pass
		elif _path.size() < 2 or _pi >= _path.size():
			arrived = true
			goal = Vector3.INF
			_path = PackedVector3Array()
		else:
			var to := _path[_pi] - global_position
			to.y = 0.0
			if to.length() < (1.6 if _pi < _path.size() - 1 else 0.7):
				_pi += 1
			else:
				var y := atan2(-to.x, -to.z)
				_turn_to(y, dt, 1.25)
				var off := absf(angle_difference(yaw, y))
				want = (float(row["run"]) if fast else float(row["walk"])) * clampf(1.4 - off * 1.6, 0.0, 1.0) * pace()
		if goal != Vector3.INF:
			_watch_stuck(dt)
	else:
		_stuck_t = 0.0
	speed = move_toward(speed, want, dt * 5.0)
	if speed > 0.01:
		global_position += look() * speed * dt
	velocity = look() * speed
	rotation.y = yaw
	_on_ground(dt)
	_drag_rope()


## It can't get on? A new way; and if that doesn't help either it's put on the nearest free square, a step away.
func _watch_stuck(dt: float) -> void:
	_stuck_t += dt
	if global_position.distance_to(_stuck_p) > 1.0:
		_stuck_p = global_position
		_stuck_t = 0.0
	elif _stuck_t > 4.0:
		_stuck_t = 0.0
		_path = PackedVector3Array()
		var p := ways.near(global_position)
		if p != Vector3.INF and p.distance_to(global_position) > 0.5:
			global_position = global_position.move_toward(p, 2.0)
		game.stuck_count += 1
		print("BEAST stuck at %s going to %s" % [str(game.plan_of(global_position)), str(game.plan_of(goal))])


## The ground growls for a while (a sound that goes on: ask as often as you like).
func rumble(secs: float, db := 2.0) -> void:
	_rumble_t = secs
	_rumble_db = db


var _rumble_t := 0.0
var _rumble_db := 0.0


## Its feet follow the ground, and it leans up and down a slope.
func _on_ground(dt: float) -> void:
	var f := look()
	var p := global_position
	var a: float = game.level.ground_at(p.x + f.x * 2.2, p.z + f.z * 2.2)
	var b: float = game.level.ground_at(p.x - f.x * 2.2, p.z - f.z * 2.2)
	var y: float = maxf((a + b) * 0.5, game.level.ground_at(p.x, p.z) - 0.4)
	var k := minf(1.0, dt * 5.0) if dt > 0.0 else 1.0
	global_position.y = lerpf(p.y, y, k)
	_tilt = lerpf(_tilt, clampf(atan2(a - b, 4.4), -0.35, 0.35), k * 0.6)
	rotation.x = _tilt


# ---- the tail: dragged along behind, so it comes round a corner the way the body went
func _lay_rope() -> void:
	_rope = []
	if _links.is_empty():
		return
	var p := global_position - look() * float(_links[0])
	_rope.append(p)
	for i in range(1, _links.size()):
		p -= look() * float(_links[i])
		_rope.append(p)


func _drag_rope() -> void:
	if _rope.is_empty():
		return
	_rope[0] = global_position - look() * float(_links[0])
	var before := yaw
	for i in range(1, _rope.size()):
		var a: Vector3 = _rope[i - 1]
		var q: Vector3 = _rope[i]
		for h: Rect2 in _houses:                      # not through a house, if it can go round
			var g := h.grow(0.7)
			if g.has_point(Vector2(q.x, q.z)):
				var l := q.x - g.position.x
				var r := g.end.x - q.x
				var t := q.z - g.position.y
				var b := g.end.y - q.z
				var m := minf(minf(l, r), minf(t, b))
				if m == l: q.x -= l
				elif m == r: q.x += r
				elif m == t: q.z -= t
				else: q.z += b
		var d := a - q
		var ang := atan2(-d.x, -d.z)                  # the way this piece looks, like yaw
		ang = before + clampf(angle_difference(before, ang), -0.62, 0.62)
		_rope[i] = a + Vector3(sin(ang), 0, cos(ang)) * float(_links[i])
		before = ang


func _trail() -> Array:
	var out := []
	var before := yaw
	for i in range(1, _rope.size()):
		var d: Vector3 = _rope[i - 1] - _rope[i]
		var ang := atan2(-d.x, -d.z)
		out.append(angle_difference(before, ang))
		before = ang
	return out


# ---------------------------------------------------------------- the model
func _pose_now(dt: float) -> void:
	for k in _want:
		_pose[k] = move_toward(float(_pose.get(k, _want[k])), float(_want[k]), dt * float(_rate.get(k, 1.6)))
	var ember := 0.45 if mood in ["sleep", "film"] else (2.3 if open_t > 0.0 else 0.55)
	_ember = lerpf(_ember, ember if glow < 0.0 else glow, minf(1.0, dt * (3.0 if glow < 0.0 else 0.8)))
	_anim = _pose.duplicate()
	_anim["ember"] = _ember * (1.0 + (0.22 * sin(game.clock * 9.0) if open_t > 0.0 else 0.0))
	_anim["speed"] = speed / float(row["scale"])
	if dt > 0.0:
		_spin = lerpf(_spin, clampf(angle_difference(_last_yaw, yaw) / dt, -1.0, 1.0), minf(1.0, dt * 6.0))
	_last_yaw = yaw
	_anim["turn"] = _spin
	_anim["action"] = action
	_anim["t"] = act_t
	_anim["wind"] = act_wind
	_anim["time"] = act_time
	_anim["length"] = act_len
	_anim["rage"] = 1.0 if phase == 3 and mood == "fight" else 0.0
	_anim["hurt"] = _hurt_t
	_anim["trail"] = _trail()
	if look_at_me and mood != "stun" and is_instance_valid(target):
		_anim["look"] = act_point if action != "" and act_time > 0.0 else target.chest()
	_own_pose(_anim)
	if game.wire:                        # (its steps and its roar come from its own picture, on every computer)
		game.wire.mute += 1
	for e in Monsters.animate(model, _anim, dt):
		if e == "step":
			_foot()
		else:
			_event(e)
	if game.wire:
		game.wire.mute = maxi(0, game.wire.mute - 1)
	for h in _hits:
		var n: Node3D = h["node"]
		var t := n.global_transform
		if dt > 0.0:
			h["v"] = lerpf(float(h["v"]), t.origin.distance_to(h["last"]) / dt, 0.4)
		h["last"] = t.origin
		(h["cs"] as CollisionShape3D).global_transform = t.orthonormalized()


func _own_pose(_st: Dictionary) -> void:
	pass


## What it's up to, for the test's line.
func state_line() -> String:
	return ""


func _foot() -> void:
	if not only_seen():
		_step_down()
	var p := global_position
	Sfx.play3d("monster_step", p, 1.0)
	game.shake(p, 2.6)
	if game.fx and game.near_camera(p, 70.0):
		_dust(p + look().rotated(Vector3.UP, PI * 0.5) * randf_range(-2.0, 2.0), 2.2, 8)
	if not only_seen():
		game.level.blast(p + Vector3(0, 1.0, 0), 4.0, 30.0)


## A bit of dust, the size of a big foot. (effects.gd shockwave is made for monsters twice as big, seen from far away.)
func dust(p: Vector3, r: float, n: int, c := Color(0.72, 0.65, 0.55, 0.42)) -> void:
	everywhere("_dust", [p, r, n, c])


func _dust(p: Vector3, r: float, n: int, c := Color(0.72, 0.65, 0.55, 0.42)) -> void:
	if game.fx == null:
		return
	for i in n:
		var a := TAU * (i + randf()) / n
		var d := Vector3(cos(a), 0, sin(a))
		game.fx._puff(p + d * r * 0.4 + Vector3(0, 0.3, 0), d * r * randf_range(0.9, 1.6) + Vector3(0, 0.5, 0), c, 0.6, r * 0.9, randf_range(1.0, 1.8), 0.25, 2.2, 0.0, 2.0)


# ---------------------------------------------------------------- people in its way
func _shove(dt: float) -> void:
	if mood == "gone":
		return
	for u in game.fighters:
		if u == self or not u.alive or u.riding != null or not (u is CharacterBody3D) or only_seen() and u != game.me:
			continue
		var p: Vector3 = u.global_position
		if p.distance_squared_to(global_position) > shove_r * shove_r:
			continue
		var a := p + Vector3(0, 0.35, 0)
		var b := p + Vector3(0, TALL if u.active() else 0.5, 0)
		var out := Vector3.ZERO
		var hard_hit := 0.0
		for h in _hits:
			var t := (h["node"] as Node3D).global_transform
			var ax := t.basis.y.normalized() * float(h["h"])
			var r := float(h["r"]) + 0.35
			if t.origin.distance_squared_to(p) > pow(float(h["h"]) + r + 2.0, 2.0) or h["off"]:
				continue
			var c := Geometry3D.get_closest_points_between_segments(a, b, t.origin - ax, t.origin + ax)
			var d := (c[0] as Vector3) - (c[1] as Vector3)
			var deep := r - d.length()
			if deep <= 0.0:
				continue
			d.y = 0.0
			if d.length() < 0.05:
				d = p - global_position
				d.y = 0.0
			out += d.normalized() * deep
			hard_hit = maxf(hard_hit, float(h["v"]))
		if out == Vector3.ZERO:
			continue
		if game.wire == null or not game.wire.not_mine(u):          # (a friend's own computer moves him out of its way)
			var into: KinematicCollision3D = u.move_and_collide(out.limit_length(maxf(0.12, 9.0 * dt)))
			if into:                       # the edge of a stone, a slope, a wall: along it
				u.move_and_collide(into.get_remainder().slide(into.get_normal()))
		if only_seen():
			continue
		if hard_hit > 3.0 and float(row.get("kick", 45.0)) > 0.0 and u.team == 1 and mood in ["fight", "own"] and game.clock > float(_kicked.get(u.uid, -9.0)):      # a leg on the move: that hurts a bit
			_kicked[u.uid] = game.clock + 1.6
			hurt(u, float(row.get("kick", 45.0)), global_position, 0.0, "kick")
			game.push(u, (u.velocity as Vector3) + out.normalized() * 6.0 + Vector3(0, 2.0, 0))


func on_ground() -> bool:
	return true
