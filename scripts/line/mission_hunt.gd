extends "res://scripts/line/mission_base.gd"
## MONSTER HUNT: a map you know, your fire team, and one very big thing (design/MONSTER_HUNT.md; numbers: beasts.gd; the thing itself:
## beast.gd). This is what all eight share; each one's story extends it (hunt_<id>.gd).
##   steps: 1 the way in, 2 3 4 its three phases, 5 the end. Everybody down = the phase you're in again.
##   play_film(shots, then)  a few seconds of film: [{secs, from, to, at, at_to, fov, name, run}]          Space skips it
##   dangers                 what's about to happen on the ground: {kind, pos, r, dir, half, wide, hole, t (until it lands), stay}
##   inside(d, p), inside_all(d), way_out(d, p)         dodge(u) -> where one of your team should run to (brain.gd asks), or INF
##   burn(p, secs)           a fire on the ground for a while
## `quick`: no campaign level: no medals, nothing unlocked, only coins and "beaten" beside its name.

const Beasts := preload("res://scripts/line/beasts.gd")
const Beast := preload("res://scripts/line/beast.gd")
const GOLD := Color(1.0, 0.82, 0.38)
const RED := Color(1.0, 0.3, 0.22)
const INK := Color(0.94, 0.95, 0.92)
const FAR := 4.4                   # up and down: a danger on the ground doesn't reach into the second floor

var tricks := 0                   # how often its trick has worked (row "counts": what the last screen calls that)
var quick := true
var won := false
var row := {}
var beast: Beast
var dangers: Array = []
var fires: Array = []              # {pos, t}
var line := ""                     # one short sentence under its name: what to do NOW
var line_hot := false
var _line_t := 0.0
var _film: Array = []
var _film_t := 0.0
var _film_i := -1
var _film_all := 0.0
var _film_then := Callable()
var _film_keep := false            # you stay where you are, nobody is moved
var _dodge := {}                   # who saw which danger since when
var _burn_t := 0.0
var _rocket2 := 0.0
var _shown := 1.0                  # the bar slides down after the health
var _tag := ""                     # on the screen, beside the weak spot
var _clear := true
var _clear_t := 0.0
var _start_t := 0.0
var _say_t := 0.0


# ---------------------------------------------------------------- with friends (wire.gd)
## The host runs the hunt. The others have the same place and the same monster (beast.gd), and are told the rest. What a hunt_<id>.gd
## has to keep to:
##   _place()             runs on every computer: nothing by chance in it that you could bump into or shoot at
##   _each(dt)            the host's own every step (not _physics_process); _each_seen(dt) is what every computer does by itself
##   all_do("_bell", [2, "ring"])      something changes that everybody sees: its name in more_shows()
##   more_shared()        names of variables that the screen needs
##   never game.me for the hunt: `me` in _hunting(), near_you(p), by(), game.held(id), our_packs()
var film_on := false
var film_n := 0                    # which picture of the film
var film_text := ""
var film_name := false
var film_secs := 1.0
var film_fov := 55.0
var me_seen := false               # your own soldier stands in the picture
var _was_on := false
var _was_n := -1
var _lens: Node3D                  # where the host's camera is during a film
var _red_n := 0
var _met := {}                     # wave -> what it does, for friends who say that it got them
var reds: Array:                   # what's red on the ground, for the others
	get: return _reds_out()
	set(v): _reds_in(v)


func _only_seen() -> bool:
	return game.wire != null and not game.wire.host


func shared() -> Array:
	return ["reds", "_tag", "tricks", "film_on", "film_n", "film_text", "film_name", "film_secs", "film_fov", "me_seen", "_start_t"] + more_shared()


func more_shared() -> Array:
	return []


func shows() -> Array:
	return ["now"] + more_shows()


func more_shows() -> Array:
	return []


func near_you(p: Vector3) -> Node:
	return nearest_of_us(p) if game.wire else game.me


func _each(_dt: float) -> void:
	pass


func _each_seen(_dt: float) -> void:
	pass


func _reds_out() -> Array:
	var out := []
	for d in dangers:
		if not d.has("id"):
			_red_n += 1
			d["id"] = _red_n
		var o := {"id": d["id"], "kind": str(d["kind"]), "what": str(d.get("what", "")), "pos": (d["pos"] as Vector3).snappedf(0.1)}
		for k in ["hole", "half", "wide", "to", "speed", "stay", "all"]:
			if d.has(k):
				o[k] = snappedf(float(d[k]), 0.01)
		if d.has("dir"):
			o["dir"] = (d["dir"] as Vector3).snappedf(0.01)
		var t: float = game.clock - (float(d["r"]) - 2.0) / float(d["speed"]) if str(d["kind"]) == "wave" else game.clock + float(d["t"])
		if absf(float(d.get("when", -99.0)) - t) > 0.07:
			d["when"] = snappedf(t, 0.01)
		o["when"] = d["when"]
		if str(d["kind"]) != "wave":
			o["r"] = snappedf(float(d["r"]), 0.05)
		out.append(o)
	return out


func _reds_in(v: Array) -> void:
	var was := {}
	for d in dangers:
		was[d.get("id", 0)] = d
	dangers = []
	for o in v.slice(0, 40):
		if not o is Dictionary or not o.get("pos") is Vector3 or not o.get("when") is float or not o.get("id") is int or not o.get("kind") in ["circle", "ring", "fan", "lane", "wave"]:
			continue
		var d: Dictionary = was.get(o["id"], {"hit": {}, "r": 2.0, "t": 0.0, "stay": 0.0, "all": 1.0, "half": 0.4, "wide": 3.0, "hole": 0.0, "dir": Vector3.FORWARD, "speed": 10.0, "to": 20.0})
		d.merge(o, true)
		dangers.append(d)
	_tick_reds()


func _tick_reds() -> void:
	for d in dangers.duplicate():
		if str(d["kind"]) == "wave":
			d["r"] = 2.0 + maxf(0.0, game.clock - float(d["when"])) * float(d["speed"])
			if float(d["r"]) > float(d["to"]):
				dangers.erase(d)
		else:
			d["t"] = float(d["when"]) - game.clock


## A friend's computer, every step.
func _follow(dt: float) -> void:
	super(dt)
	_tick_reds()
	_line_t = maxf(0.0, _line_t - dt)
	for d in dangers.duplicate():
		if str(d["kind"]) == "wave":
			_ripple(d, dt)
	if film_n != _was_n:
		_was_n = film_n
		_film_t = 0.0
	if film_on != _was_on:
		_was_on = film_on
		game.off_mount()
		game.sight_on = false
		if not film_on:
			game.cam.fov = Settings.fov
	if game.me and game.me.model and game.me.model.visible != (film_on and me_seen):
		game.me.model.visible = film_on and me_seen
	_each_seen(dt)


## A friend says that a wave has got him: his own computer knows best when he jumped.
func wave_met(u: Node, id: int) -> void:
	var m: Dictionary = _met.get(id, {})
	if m.is_empty() or (m["hit"] as Dictionary).has(u.uid) or game.clock - float(m["t"]) > 4.0 or not is_instance_valid(m["who"]) or not u.active():
		return
	m["hit"][u.uid] = true
	m["who"].hurt(u, float(m["dmg"]), m["pos"], float(m["push"]), "wave")


func _set_up() -> void:
	row = Beasts.row(Beasts.picked())
	title = ""
	_lens = Node3D.new()
	game.add_child(_lens)
	_place()
	mover("film", _lens)
	if Settings.has_arg("auto-skill"):          # the test player shoots like a beginner: --auto-skill=5 is five times as far off
		(func() -> void: game._auto_brain._skill = float(Settings.arg("auto-skill"))).call_deferred()


## The map: where you start, what lies about, where it is.
func _place() -> void:
	pass


## The script of this one's body: beast_<id>.gd.
func _own_beast() -> Beast:
	var p := "res://scripts/line/beast_%s.gd" % str(row["id"])
	var b: Beast = (load(p) as GDScript).new()
	game.add_child(b)
	b.setup(game, row)
	game.fighters.append(b)
	b.phase_over.connect(_phase_over)
	b.beaten.connect(_beaten)
	b.kit = {"name": str(row["name"])}
	if game.wire:
		game.wire.cast("beast", b)
	return b


func _phase_over(_n: int) -> void:
	pass


func _beaten() -> void:
	pass


# ---------------------------------------------------------------- dangers
func inside(d: Dictionary, p: Vector3, more := 0.0) -> bool:
	var c: Vector3 = d["pos"]
	if absf(p.y - c.y) > float(d.get("high", FAR)):
		return false
	var o := Vector2(p.x - c.x, p.z - c.z)
	var r := float(d["r"]) + more
	match str(d["kind"]):
		"circle":
			return o.length() < r
		"ring":
			return o.length() < r and o.length() > float(d["hole"]) - more
		"fan":
			var f: Vector3 = d["dir"]
			if o.length() > r:
				return false
			return o.length() < 2.0 + more or absf(Vector2(f.x, f.z).angle_to(o)) < float(d["half"]) + more / maxf(2.0, o.length())
		"wave":
			return absf(o.length() - float(d["r"])) < 0.9 + more
		"lane":
			var f2: Vector3 = d["dir"]
			var a := o.dot(Vector2(f2.x, f2.z))
			return a > -more and a < r and absf(o.dot(Vector2(-f2.z, f2.x))) < float(d["wide"]) * 0.5 + more
	return false


func inside_all(d: Dictionary) -> Array:
	return ([game.me] + game.squad()).filter(func(u): return u.alive and not u.downed and u.riding == null and inside(d, u.global_position, 0.2 if u.peer <= 1 else -0.3))          # (a friend's place comes a moment late: he may already be out)


## The danger somebody at `p` is in now, {} = none.
func danger_at(p: Vector3, more := 0.6) -> Dictionary:
	for d in dangers:
		if str(d["kind"]) != "wave" and inside(d, p, more):          # (a wave: you jump over it, you don't run from it)
			return d
	return {}


## The shortest way out of it, to somewhere you can stand and that isn't red either.
func way_out(d: Dictionary, p: Vector3) -> Vector3:
	var c: Vector3 = d["pos"]
	var best := Vector3.INF
	var bk := 1e9
	for r: float in [3.0, 5.5, 8.5, 12.0, 16.0]:
		for k in 10:
			var a := TAU * k / 10.0 + r
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			if inside(d, Vector3(q.x, c.y, q.z), 1.0):
				continue
			var s: Vector3 = level.near(q)
			if Vector2(s.x - q.x, s.z - q.z).length() > 1.5 or absf(s.y - p.y) > 3.0 or not danger_at(s, 0.8).is_empty():
				continue
			var cost := r + (6.0 if is_instance_valid(beast) and s.distance_to(beast.global_position) < 6.0 else 0.0)
			if cost < bk:
				bk = cost
				best = s
		if best != Vector3.INF:
			break
	return best


## One of your team in something red: after a moment (they're people) this is where they run.
func dodge(u: Node) -> Vector3:
	var d := danger_at(u.global_position)
	if d.is_empty():
		_dodge.erase(u.uid)
		return Vector3.INF
	var q: Array = _dodge.get(u.uid, [])
	if q.is_empty() or not is_same(q[0], d):
		q = [d, game.clock + randf_range(0.25, 0.8), Vector3.INF]
		_dodge[u.uid] = q
	if game.clock < float(q[1]):
		return Vector3.INF
	if (q[2] as Vector3) == Vector3.INF or inside(d, q[2], 0.4):
		q[2] = way_out(d, u.global_position)
	return q[2]


func burn(p: Vector3, secs: float) -> void:
	if fires.any(func(f): return (f["pos"] as Vector3).distance_to(p) < 2.6):
		return
	if fires.size() > 6:
		return
	fires.append({"pos": p, "t": secs})
	if game.fx:
		game.fx.wreck_fire(p, 0.75, secs)
	if game.wire:
		game.wire.tell("fire", [p, 0.75, float(secs)])


## Rings that run outwards through the ground: whoever has both feet on it when one goes by gets it. Your team jumps too, mostly.
func _ripple(d: Dictionary, dt: float) -> void:
	var c: Vector3 = d["pos"]
	if not _only_seen():
		d["r"] = float(d["r"]) + float(d["speed"]) * dt
		if game.wire and d.has("id") and not _met.has(d["id"]):
			_met[d["id"]] = {"t": game.clock + float(d["stay"]), "dmg": d["dmg"], "push": d["push"], "pos": c, "who": d["who"], "hit": d["hit"]}
	var r := float(d["r"])
	if game.fx and randf() < dt * 40.0 and game.near_camera(c, 80.0):
		var a := randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * r
		q.y = level.ground_at(q.x, q.z) + 0.2
		game.fx._puff(q, Vector3(cos(a) * 2.0, 1.6, sin(a) * 2.0), Color(0.75, 0.72, 0.68, 0.5), 0.5, 1.8, 0.9, 0.3, 2.0, 0.0, 2.0)
	for u in [game.me] + game.squad():
		if not u.active() or u.riding or (d["hit"] as Dictionary).has(u.uid) or absf(u.global_position.y - c.y) > FAR or game.wire and game.wire.not_mine(u):          # (a friend's own computer sees whether he jumps)
			continue
		var o: float = Vector2(u.global_position.x - c.x, u.global_position.z - c.z).length() - r
		if o > 0.0 and o < float(d["speed"]) * 0.28 and (u != game.me or game.auto) and not (d["hit"] as Dictionary).has(-u.uid):
			d["hit"][-u.uid] = true            # (asked once)
			if randf() < (0.8 if u == game.me else 0.7) and u.is_on_floor():
				u.crouch = 0.0
				u.ctl["crouch"] = false
				u.ctl["jump"] = true          # (its brain takes the key away again at its next thought)
		if absf(o) < 0.7:
			d["hit"][u.uid] = true
			if u.is_on_floor() or u.global_position.y - level.ground_at(u.global_position.x, u.global_position.z) < 0.12:
				if _only_seen():
					game.wire.ask("wave", [int(d["id"])])
				elif is_instance_valid(d["who"]):
					d["who"].hurt(u, float(d["dmg"]), c, float(d["push"]), "wave")
			elif u == game.me:
				game.hud.note("Jumped it!")
	if r >= float(d["to"]) and not _only_seen():
		dangers.erase(d)


func _dangers(dt: float) -> void:
	for d in dangers.duplicate():
		if str(d["kind"]) == "wave":
			_ripple(d, dt)
			continue
		d["t"] = float(d["t"]) - dt
		if float(d["t"]) + float(d.get("stay", 0.0)) < -1.5:          # whoever made it forgot it
			dangers.erase(d)
	for f in fires.duplicate():
		f["t"] = float(f["t"]) - dt
		if float(f["t"]) <= 0.0:
			fires.erase(f)
	_burn_t -= dt
	if _burn_t <= 0.0:
		_burn_t = 0.4
		for u in [game.me] + game.squad():
			if u.active() and fires.any(func(f): return (f["pos"] as Vector3).distance_to(u.global_position) < 1.7):
				u.take_hit(16.0, u.global_position, 0, u.chest(), "fire")


# ---------------------------------------------------------------- the film
func play_film(shots: Array, then: Callable) -> void:
	_film = shots
	_film_i = -1
	_film_t = 0.0
	_film_all = 0.0
	_film_then = then
	film_on = true
	me_seen = false
	game.playing = false
	game.off_mount()
	game.sight_on = false
	for u in [game.me] + game.squad():
		u.ctl["move"] = Vector2.ZERO
		u.ctl["fire"] = false
		u.ctl["ads"] = false
	_next_shot()


func filming() -> bool:
	return film_on if _only_seen() else not _film.is_empty()


func film() -> bool:
	return filming() or super.film()


## For a film: all five of you in a row at `p` along `side`, looking at `look`, guns down.
func _stand_round(p: Vector3, side: Vector3, look: Vector3) -> void:
	var i := 0
	for u in [game.me] + game.squad():
		if u.downed:
			u.get_up(1.0)
		u.global_position = _by(p + side * (i - 2) * 2.1 + (p - look).normalized() * Vector3(1, 0, 1) * 0.7 * (i % 2)) + Vector3(0, 0.1, 0)
		u.velocity = Vector3.ZERO
		u.suppressed = 0.0
		u.slot = 0
		for k in ["crouch", "ads", "fire", "sprint"]:
			u.ctl[k] = false
		u.ctl["move"] = Vector2.ZERO
		u.ctl["slot"] = 0
		var d: Vector3 = look - u.global_position
		u.ctl["yaw"] = atan2(-d.x, -d.z)
		u.ctl["pitch"] = clampf(atan2(d.y - 1.6, Vector2(d.x, d.z).length()), -0.3, 0.45)
		u.rotation.y = u.ctl["yaw"]
		if u.is_player and u != game.me:
			u.set_meta("turn", u.ctl["yaw"])
		i += 1
	if game.me.model:
		game.me.model.visible = true
	me_seen = true


func _next_shot() -> void:
	_film_i += 1
	_film_t = 0.0
	if _film_i >= _film.size():
		_cut()
		return
	var s: Dictionary = _film[_film_i]
	film_n += 1
	film_text = str(s.get("text", ""))
	film_name = s.has("name")
	film_secs = float(s["secs"])
	if s.has("run"):
		_loud(true)
		(s["run"] as Callable).call()
		_loud(false)


func _cut() -> void:
	_loud(true)
	_cut_it()
	_loud(false)


func _cut_it() -> void:
	for i in range(_film_i + 1, _film.size()):          # skipped: whatever they'd have done still happens
		if _film[i].has("run"):
			(_film[i]["run"] as Callable).call()
	_film = []
	film_on = false
	game.playing = true
	game.cam.fov = Settings.fov
	var then := _film_then
	_film_then = Callable()
	if then.is_valid():
		then.call()


func skip_film() -> void:
	if _only_seen():
		if filming():
			game.wire.skip()
		return
	if filming() and _film_all > 0.7:
		_cut()


func camera(dt: float) -> bool:
	if not filming():
		return super.camera(dt)
	_film_t += dt
	_film_all += dt
	if _only_seen():
		game.cam.global_transform = _lens.global_transform
		game.cam.fov = clampf(film_fov, 10.0, 110.0)
		return true
	var s: Dictionary = _film[_film_i]
	var k := clampf(_film_t / float(s["secs"]), 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var p: Vector3 = (s["from"] as Vector3).lerp(s.get("to", s["from"]), e)
	var at_ = s["at"]
	var at_p: Vector3 = (at_ as Callable).call() if at_ is Callable else at_
	if s.has("at_to"):
		at_p = at_p.lerp(s["at_to"], e)
	var shake: float = game._shake * game._shake * 0.14
	var cam: Camera3D = game.cam
	cam.global_position = p + Vector3(sin(game.clock * 31.0), cos(game.clock * 27.0), 0) * shake
	if at_p.distance_to(p) > 0.1:
		cam.look_at(at_p)
	cam.fov = float(s.get("fov", 55.0))
	_lens.global_transform = cam.global_transform
	film_fov = snappedf(cam.fov, 0.5)
	if s.has("each"):
		(s["each"] as Callable).call(dt, k)
	if k >= 1.0:
		_next_shot()
	return true


func _unhandled_input(e: InputEvent) -> void:
	if filming() and not e.is_echo() and (e.is_action_pressed("up") or e.is_action_pressed("use")):
		skip_film()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- every step
func _physics_process(dt: float) -> void:
	if _only_seen():
		super._physics_process(dt)
		return
	_host_step(dt)
	if step > 0 and not done:
		_loud(true)
		_each(dt)
		_loud(false)
		_each_seen(dt)


func _host_step(dt: float) -> void:
	if Settings.has_arg("hunt-stop") and step >= int(Settings.arg("hunt-stop")):          # tests: one phase only
		print("HUNT stopped at step %d t=%.0f %s %s attacks %s felled %s" % [step, game.clock - _start_t, str(game.stats), str(beast.damage), str(beast.seen_acts), str(beast.felled)])
		done = true
		set_physics_process(false)
		Settings.quit_game()
		return
	if not done and step > 0:
		_loud(true)
		_dangers(dt)
		_loud(false)
		_line_t = maxf(0.0, _line_t - dt)
	if Settings.has_arg("probe") and is_instance_valid(beast):
		_say_t -= dt
		if _say_t <= 0.0:
			_say_t = 5.0
			var q: Vector2 = game.plan_of(beast.global_position)
			print("BEAST t=%.0f step=%d %s %s%s hp=%.0f/%.0f phase %d at (%.0f, %.0f) %.0f m away, reds %d, open %.1f | %s felled %s" % [game.clock, step, beast.mood, beast.action, beast.state_line(), beast.hp, beast.max_hp, beast.phase, q.x, q.y,
				beast.global_position.distance_to(game.me.global_position), dangers.size(), beast.open_t, str(beast.damage), str(beast.felled)])
	if filming():
		return
	super._physics_process(dt)


func _run(dt: float, me: Vector3) -> void:
	if is_instance_valid(beast) and beast.active():
		game._heat = maxf(game._heat, 0.55)          # the music knows
		_more_big(dt)
	_hunting(dt, me)


func _hunting(_dt: float, _me: Vector3) -> void:
	pass


## Your gunner finds another rocket now and then, and crates come down by parachute when you're running low.
var _crate_t := 25.0

func _more_big(dt: float) -> void:
	for s in game.squad():
		if s.kit_id == "heavy" and s.active() and s.guns.size() > 1 and int(s.guns[1]["ammo"]) + int(s.guns[1]["spare"]) == 0:
			_rocket2 += dt
			if _rocket2 > 20.0:
				_rocket2 = 0.0
				s.guns[1]["spare"] = 1
				game.calls.say(s.call_sign, ["Found another rocket!", "One more rocket! Tell me when he's open!"][randi() % 2], 2, "rocket", 25.0)
	_crate_t -= dt
	var g: Dictionary = game.me.guns[0]
	if _crate_t <= 0.0 and (int(g["ammo"]) + int(g["spare"]) < int(g["g"]["mag"]) * 3 or game.people().size() > 1):          # (what a friend has left, only his own computer knows)
		_crate_t = 50.0
		supply(_by(game.people().pick_random().global_position, Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))))


## Your team shouts something that's only true right now: it comes before small talk, and never too late.
func shout(role: String, text: String, at_p := Vector3.INF, still := Callable(), urge := 1.0) -> void:
	game.calls._queue = game.calls._queue.filter(func(q): return int(q["pri"]) == 5)
	game.calls.say(_who(role), text, 4, "", 0.0, at_p, still, urge)


## One sentence under its name for a while.
func now(text: String, secs: float, hot := false) -> void:
	if game.wire and (text != line or _line_t < secs - 0.7):
		tell_all("now", [text, float(secs), hot])
	line = text
	_line_t = secs
	line_hot = hot


## The same, only on one person's screen.
func now_for(u: Node, text: String, secs: float, hot := false) -> void:
	if u == game.me:
		line = text
		_line_t = secs
		line_hot = hot
	elif game.wire and u.is_player:
		game.wire.tell_to(u.peer, "did", ["mission", "now", [text, float(secs), hot]])


# ---------------------------------------------------------------- starting again
func give_up(all := false) -> void:
	if game.wire and not all:            # with friends: only you start again, unless everybody is down
		super.give_up(false)
		return
	if not game.me.downed and not all:
		return
	dangers.clear()
	fires.clear()
	super.give_up(all)
	if is_instance_valid(beast) and step >= 2:
		beast.again()
		now("Get behind something. It's leaving you alone for a moment.", 5.0)
	_back_again()


func _back_again() -> void:
	pass


func goodbye() -> String:
	return ""


# ---------------------------------------------------------------- the end
func _finish() -> void:
	if done:
		return
	if game.wire:
		game.wire.tell_news()
		game.wire.finish()
		if _only_seen() and game.me and game.me.model:
			game.me.model.visible = false
	done = true
	won = true
	game.playing = false
	title = ""
	hint = ""
	counter = ""
	tasks = []
	progress = -1.0
	aim = Vector3.INF
	print("HUNT %s WON t=%.0f %s %s attacks %s felled %s" % [row["id"], game.clock - _start_t, str(game.stats), str(beast.damage) if is_instance_valid(beast) else "", str(beast.seen_acts) if is_instance_valid(beast) else "", str(beast.felled) if is_instance_valid(beast) else ""])
	print("MISSION DONE t=%.0f %s" % [game.clock, str(game.stats)])
	Sfx.music_sting("victory")
	info["end"] = str(row["end"])
	info["story"] = str(row["story"])
	coins = _pay_day()
	if Profile.has_method("save"):
		Profile.save()
	game.hud.show_end()
	if game.auto and Settings.has_arg("probe"):
		await get_tree().create_timer(2.0).timeout
		Settings.quit_game()


## What the last screen says about it.
func numbers(acc: float) -> Array:
	var t := int(game.clock - _start_t)
	var out := [["Time", "%d:%02d" % [t / 60, t % 60]], ["How hard", str(game.difficulty).capitalize()], ["Hits where it counts", str(game.stats["heads"])], ["Shots that hit", "%d%%" % int(acc)], ["Bangs", str(game.stats["drums"])],
		["People you picked up", str(game.stats["revives"])], ["Times you went down", str(game.stats["downs"])]]
	if row.has("counts"):
		out[4] = [str(row["counts"]), str(tricks)]
	return out


func _pay_day() -> Array:
	var all: Dictionary = Profile.data.get("line_hunts", {})
	var id := str(row["id"])
	var first := not all.has(id)
	var order := ["", "easy", "normal", "hard"]
	if order.find(game.difficulty) > order.find(str(all.get(id, ""))):
		all[id] = game.difficulty
	Profile.data["line_hunts"] = all
	var out: Array = [["%s beaten%s" % [row["name"], " for the first time" if first else ""], 350 if first else 160]]
	for q in [["Hits where it counts", mini(int(game.stats["heads"]), 150), 1], [str(row.get("counts", "Bangs")), tricks if row.has("counts") else int(game.stats["drums"]), 25], ["People you picked up", int(game.stats["revives"]), 25]]:
		if int(q[1]) > 0:
			out.append([str(q[0]), int(q[1]) * int(q[2])])
	var sum := 0
	for q in out:
		sum += int(q[1])
	var more := int(round(sum * (float(Gear.TIMES.get(game.difficulty, 1.0)) - 1.0)))
	if more > 0:
		out.append(["Because it was %s" % game.difficulty.capitalize(), more])
	Profile.data["line_cash"] = Gear.cash() + sum + more
	return out


# ---------------------------------------------------------------- the screen: hud.gd calls paint_film() during a film, paint_over() over the rest
func paint_over(hud: Node, sz: Vector2) -> void:
	_paint_dangers(hud, sz)
	if is_instance_valid(beast) and step >= 2 and step <= 4:
		_paint_bar(hud, sz)
		_paint_weak(hud, sz)


func paint_film(hud: Node, sz: Vector2) -> void:
	if not filming():
		return
	var draw: Control = hud.draw
	var bar := sz.y * 0.085
	draw.draw_rect(Rect2(0, 0, sz.x, bar), Color(0, 0, 0, 0.95))
	draw.draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color(0, 0, 0, 0.95))
	if film_name:
		var a := smoothstep(0.1, 0.6, _film_t) * (1.0 - smoothstep(film_secs - 0.4, film_secs, _film_t))
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.68), str(row["name"]).to_upper(), 66, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER)
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.68 + 40), str(row["title"]), 26, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)
	elif film_text != "":
		var a2 := smoothstep(0.1, 0.5, _film_t)
		hud._txt(Vector2(sz.x * 0.5, sz.y - bar * 0.36), film_text, 24, Color(INK, a2), HORIZONTAL_ALIGNMENT_CENTER)          # (the radio is over it)
	hud._txt(Vector2(sz.x - 24, sz.y - bar * 0.4), "Space: skip", 16, Color(INK, 0.7), HORIZONTAL_ALIGNMENT_RIGHT)


## Its name and what it has left, in three pieces, under the compass.
func _paint_bar(hud: Node, sz: Vector2) -> void:
	var draw: Control = hud.draw
	_shown = move_toward(_shown, beast.hp / beast.max_hp, 0.006)
	var w := minf(560.0, sz.x * 0.36)
	var x := sz.x * 0.5 - w * 0.5
	var y := 88.0
	hud._txt(Vector2(sz.x * 0.5, y - 9.0), str(row["name"]).to_upper(), 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	draw.draw_rect(Rect2(x - 3, y - 2, w + 6, 16), Color(0, 0, 0, 0.62))
	var open: bool = beast.open_t > 0.0 or beast.mood == "stun"
	var gap := 5.0
	var one := (w - gap * 2.0) / 3.0
	for i in 3:
		var bx := x + (one + gap) * i
		var full := clampf(beast.hp / beast.max_hp * 3.0 - i, 0.0, 1.0)
		var slow := clampf(_shown * 3.0 - i, 0.0, 1.0)
		draw.draw_rect(Rect2(bx, y, one, 12), Color(0.16, 0.12, 0.11, 0.85))
		draw.draw_rect(Rect2(bx, y, one * slow, 12), Color(1, 1, 1, 0.75))
		draw.draw_rect(Rect2(bx, y, one * full, 12), Color(1.0, 0.62 + 0.2 * sin(game.clock * 10.0), 0.2) if open else Color(0.86, 0.24, 0.16))
	if _line_t > 0.0 and line != "":
		var a := minf(1.0, _line_t * 2.0)
		var c := Color(1.0, 0.72 + 0.2 * sin(game.clock * 9.0), 0.28, a) if line_hot else Color(INK, a)
		var lw: float = hud._wide(line, 21) + 36.0
		draw.draw_rect(Rect2(sz.x * 0.5 - lw * 0.5, y + 16, lw, 29), Color(0.02, 0.02, 0.02, 0.66 * a))          # (tips begin right under it)
		hud._txt(Vector2(sz.x * 0.5, y + 38), line, 21, c, HORIZONTAL_ALIGNMENT_CENTER)


## Where to shoot, as long as it's open: a ring that closes in on it.
func _paint_weak(hud: Node, sz: Vector2) -> void:
	if beast.downed or not (beast.open_t > 0.0 or beast.mood == "stun" or beast.aim_spot != Vector3.INF) or not game.me.active():
		return
	var draw: Control = hud.draw
	var p: Vector3 = beast.chest()
	var s: Array = hud._spot(sz, p)
	var q: Vector2 = s[0]
	var d: float = game.me.global_position.distance_to(p)
	var r := clampf(620.0 / maxf(4.0, d), 16.0, 70.0) * (1.0 + 0.16 * sin(game.clock * 8.0))
	var what := _tag if _tag != "" else "SHOOT HERE"
	if game.clock > _clear_t:
		_clear_t = game.clock + 0.2
		_clear = _in_the_open(p)
	if not _clear:                     # its own body is in the way
		what += ": GO ROUND"
	if s[1]:
		draw.draw_arc(q, r + 2.0, 0, TAU, 40, Color(0, 0, 0, 0.5), 5.0, true)
		draw.draw_arc(q, r + 2.0, 0, TAU, 40, GOLD, 2.6, true)
		for k in 4:
			var v := Vector2.from_angle(TAU * k / 4.0 + PI * 0.25)
			draw.draw_line(q + v * (r + 14.0), q + v * (r + 4.0), GOLD, 3.0)
		hud._txt(q + Vector2(0, r + 30.0), what, 17, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		hud._diamond(s, GOLD, what, 0.95)


## Would a bullet from here get there, or is its own back in the way?
func _in_the_open(p: Vector3) -> bool:
	var from: Vector3 = game.cam.global_position
	var h: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, p, 4 | 1024, [game.me.get_rid()] as Array[RID]))
	return h.is_empty() or h["collider"] != beast or beast.counts(beast.part_at(h["position"]))


func _paint_dangers(hud: Node, sz: Vector2) -> void:
	var draw: Control = hud.draw
	var cam: Camera3D = game.cam
	var mine := false
	var jump := false
	for d in dangers:
		var pts := _outline(d)
		var lands := float(d["t"]) <= 0.0
		var a := 0.95 if lands else 0.55 + 0.45 * sin(game.clock * 15.0)
		var run := PackedVector2Array()
		for q: Vector3 in pts:
			if cam.is_position_behind(q):
				if run.size() > 1:
					draw.draw_polyline(run, Color(RED, a), 4.5, true)
				run = PackedVector2Array()
				continue
			run.append(cam.unproject_position(q))
		if run.size() > 1:
			draw.draw_polyline(run, Color(RED, a), 4.5, true)
		if not lands and str(d["kind"]) == "circle":          # how long still: a second ring closes in
			var k := clampf(float(d["t"]) / maxf(0.1, float(d["all"])), 0.0, 1.0)
			var in_ := PackedVector2Array()
			for q: Vector3 in _outline({"kind": "circle", "pos": d["pos"], "r": maxf(0.3, float(d["r"]) * k)}):
				if not cam.is_position_behind(q):
					in_.append(cam.unproject_position(q))
			if in_.size() > 1:
				draw.draw_polyline(in_, Color(RED, 0.5), 2.5, true)
		if str(d["kind"]) == "wave":
			var gap: float = Vector2(game.me.global_position.x - d["pos"].x, game.me.global_position.z - d["pos"].z).length() - float(d["r"])
			jump = jump or gap > -0.5 and gap < float(d["speed"]) * 0.75
		else:
			mine = mine or inside(d, game.me.global_position, 0.4)
	if jump and game.me.active():
		hud.map.shrink()
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.43), "JUMP!", 60, Color(GOLD, 0.75 + 0.25 * sin(game.clock * 18.0)), HORIZONTAL_ALIGNMENT_CENTER)
	elif mine and game.me.active():
		hud.map.shrink()
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.43), "DODGE!", 54, Color(RED, 0.72 + 0.28 * sin(game.clock * 16.0)), HORIZONTAL_ALIGNMENT_CENTER)


## The edge of a danger, lying on the ground.
func _outline(d: Dictionary) -> Array:
	var c: Vector3 = d["pos"]
	var r := float(d["r"])
	var pts: Array = []
	match str(d["kind"]):
		"fan":
			var f: Vector3 = d["dir"]
			var a0 := atan2(f.x, f.z)
			var half := float(d["half"])
			pts.append(c)
			for k in 5:
				pts.append(c + Vector3(sin(a0 - half), 0, cos(a0 - half)) * r * (k + 1) / 5.0)
			for i in 21:
				var a := lerpf(a0 - half, a0 + half, i / 20.0)
				pts.append(c + Vector3(sin(a), 0, cos(a)) * r)
			for k in 5:
				pts.append(c + Vector3(sin(a0 + half), 0, cos(a0 + half)) * r * (4 - k) / 5.0)
		"lane":
			var f2: Vector3 = d["dir"]
			var s := Vector3(-f2.z, 0, f2.x) * float(d["wide"]) * 0.5
			for i in 9:
				pts.append(c + s + f2 * r * i / 8.0)
			for i in 9:
				pts.append(c - s + f2 * r * (8 - i) / 8.0)
			pts.append(c + s)
		_:
			for i in 41:
				pts.append(c + Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0)) * r)
	for i in pts.size():
		var y: float = level.ground_at(pts[i].x, pts[i].z)
		pts[i].y = clampf(y, c.y - 3.0, c.y + 3.0) + 0.12
	return pts


# ---------------------------------------------------------------- the test player
## Out of what's red; otherwise somewhere it can see the thing from, not too near.
func _auto() -> Vector3:
	auto_runs = false
	var me: Vector3 = game.me.global_position
	var d := danger_at(me, 0.8)
	if not d.is_empty():
		var q := way_out(d, me)
		if q != Vector3.INF:
			auto_runs = true
			return q
	if is_instance_valid(beast) and beast.active() and step >= 2:
		return _auto_fight(me)
	return _by(aim) if aim != Vector3.INF else me


func _auto_fight(me: Vector3) -> Vector3:
	var p := beast.global_position
	var away := me - p
	away.y = 0.0
	if away.length() < 11.0:
		return _by(p + away.normalized() * 18.0)
	if away.length() > 30.0 or not game.can_see(game.me, beast):
		return _by(p + away.normalized() * 15.0)
	return me
