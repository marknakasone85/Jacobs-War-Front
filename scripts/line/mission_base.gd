extends Node
## What every mission shares (design/LEVELS.md): it puts enemies down, sends waves and trucks, keeps the list of what to do
## and the checkpoints, drops supplies, and ends the level. Each level's own file extends this and fills in:
##   _set_up()            drums, boxes, where you start (before anybody is there)
##   _ride()              the way in; ends with _begin(1). Leave it out and you start at once
##   _step(n)             step n begins: title, hint, aim, tasks, enemies, radio
##   _run(dt, me)         every physics step
##   _used(u), _blast(p, r, who), _animal_key(), _b_key() -> bool, _auto() -> where the test player goes
## Nobody loses: if you go down and nobody reaches you, you start again from the last checkpoint.
##
## With friends over the Wi-Fi (wire.gd) the mission runs on the host's computer only. A friend's has the same script, with the same
## `_set_up()` and `_ride()`, and shows what the host says. What's in this file arrives by itself: the texts, the aim, the list of
## tasks, enemies, animals, boxes, uses, shells, checkpoints. A level's own things take a line each:
##   shared()                      the names of its own variables that the others need, too (doors open, guns gone...)
##   act("open_gate", ["back"])    something of the place moves or breaks: done here and on every computer, also for who comes later
##   fire(pos, size, secs)         a fire burns there, for everybody
##   mover("train", node)          a thing you move about yourself: the same node on the others' computers follows it
##   user                          who pressed E, F or B just now (in _used, _animal_key, _b_key); by() = that person, or you
##   all_do("_burnt", [2])         a function of the mission runs here and on every computer (how something looks: no soldiers, no steps);
##                                 its name must be in shows()
##   thing("heli0", node)          a node that every computer has made by itself (in _set_up); thing_does("heli0", "wreck", []) for all of them
##   game.wire.cast("troop", obj)  a whole troop with a life of its own (wire.gd)
##   _seen(n)                      on a friend's computer: step n has begun (only for how things look)

const Arms := preload("res://scripts/line/arms.gd")
const Gear := preload("res://scripts/line/gear.gd")
const G := preload("res://scripts/line/guns.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")
const Car := preload("res://scripts/line/car.gd")
const Truck := preload("res://scripts/line/truck.gd")
const HQ := "Home Plate"
const ALIVE := 30                 # never more of them at once than this: the rest wait their turn just out of town

var game: Node
var level: Node3D
var plan: Dictionary
var info: Dictionary = {}         # this level's row in levels.gd
var step := 0
var title := ""                   # what to do, for the panel
var hint := ""                    # how
var aim := Vector3.INF            # where the marker points
var aim_name := ""                # and what's there ("Headquarters")
var progress := -1.0              # 0..1 for a bar, -1 = none
var progress_text := ""
var counter := ""                 # "4 enemies left"
var tasks: Array = []             # a list to tick off, on the screen as long as there is one: [text, done, note]
var done := false
var strikes: Array = []           # shells on their way: {pos, r, t, all}
var crates: Array = []            # green ammo boxes
var gates: Array = []             # shut gates for the map: [[x0, y0], [x1, y1]] in the plan
var animal: Node3D                # the level's helper
var _sweep_t := 4.0
var _in_the_way: Array = []            # whoever you had walked past and has to come out now
var _hunt := Vector3.INF           # the last one who keeps you from taking a place
var _tries := 0                   # how often you had to start again in this mission
var new_medals := 0                # earned with this level just now
var coins: Array = []              # what this level paid: [text, coins]...
var auto_runs := false             # the test player runs for it and doesn't stop to shoot
var animal_name := ""
var animal_kind := ""
var farewell: Node3D = null        # the goodbye at the end (farewell.gd), while it runs
var animal_state := "none"        # none waiting going back clear
var user: Node = null             # who pressed the key that's being dealt with (with friends it isn't always you)
var lead: Node = null             # the one of you who counts now: you, or with friends whoever is nearest to where you're all going
var charges := false              # the animal's charges are where they should be, and it's clear: B

var _check := Vector3.ZERO
var _mine: Array = []             # enemies of this step
var _t := 0.0
var _phase := 0
var _wave := 0
var _hold := 0.0
var _lost := false                # the place was taken back once in this wave
var _flush_t := 0.0
var _flush_n := 0
var _rocket_t := 0.0
var _said := {}
var _last_n := -1
var _later: Array = []            # [seconds, place]: bangs still to come
var _coming: Array = []           # soldiers waiting for room: [kit, from, to]
var _nth := -1                   # while a wave is being sent: which of its groups this is
var _groups: Array = []           # the next groups of this wave: [seconds, how many, from, to, kits]
var _ghost := {}                  # where a bomb pack goes: a gold one blinks there
var _animal_path := PackedVector3Array()
var _animal_i := 0
var _animal_speed := 3.1
var animal_does := {}            # more for the animal's model: {"speed": 2.0, "alert": true}...
var animal_always := {}          # the same, but while it walks too (a sloth hangs from its wire all the way)
var _animal_flies := false
var _animal_safe := 26.0          # this far from what it delivered to, it's clear
var _auto_t := 0.0
var _end_t := 0.0
var _cars: Array = []             # what everybody rides in on
var _riders := {}
var _ride_t := 0.0
var _ride_secs := 20.0
var _ride_yaw := 0.0
var _landing := Callable()
var _sliders: Array = []          # who's on the wire: {who, a, b, s, v, wait}


func setup(g: Node) -> void:
	game = g
	level = g.level
	plan = g.level_plan
	info = g.level_info
	_set_up()
	lead = g.me
	if g.wire and not g.wire.host:          # a friend's computer: everything else comes from the host
		game.playing = false
		return
	if g.wire:
		g.wire.live = true                  # from here on, what changes is told
	_make_us()
	lead = g.me
	var from := int(Settings.arg("line-step", "0")) if game.wire == null or game.wire.evening == 1 else 0          # (a test's flag: not for the next level, too)
	if from > 0:
		_skip_to(from)
	else:
		step = 0
		game.playing = false
		if game.wire == null:          # (with friends: as soon as everybody is here, wire.gd)
			_ride()


# ---------------------------------------------------------------- with friends (see the top)
## The names of this level's own variables that the others need, too.
func shared() -> Array:
	return []


## A friend's computer: step n has begun.
func _seen(_n: int) -> void:
	pass


## Functions of this level that all_do() may run on the others' computers.
func shows() -> Array:
	return []


func all_do(what: String, args := [], keep := true) -> void:
	tell_all(what, args, keep)
	if game.wire:                    # everything in it happens on every computer by itself: nothing in it is told once more
		game.wire.mute += 1
	callv(what, args)
	if game.wire:
		game.wire.mute = maxi(0, game.wire.mute - 1)


## The same, only on the others' computers. keep = false: whoever comes in later doesn't need it (something you watch, not something that stays).
func tell_all(what: String, args := [], keep := false) -> void:
	if game.wire:
		game.wire.did("mission", what, args, keep)


## With friends the bomb packs of all of you count, and one press sets them all off.
func our_packs() -> Array:
	var out := []
	for u in game.people():
		out.append_array(game.shots.packs_of(u))
	return out


func set_off_all() -> void:
	for u in game.people():
		game.shots.set_off(u)


## Whoever of you is nearest to something.
func nearest_of_us(p: Vector3) -> Node:
	var best: Node = game.me
	for u in game.people():
		if u.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = u
	return best


## An enemy with a head on his shoulders (on a friend's computer they have no brain: that's on the host's).
static func is_man(u: Node) -> bool:
	return u.brain != null or u.copy and "guns" in u


## Things that every computer has made by itself, by name.
var things := {}

func thing(nm: String, n: Node) -> void:
	things[nm] = n
	n.set_meta("thing", nm)


const THINGS_DO := ["_blow_up", "wreck", "fell", "show", "hide"]

func thing_does(nm: String, what: String, args: Array) -> void:
	if game.wire:
		game.wire.did("mission", "thing_does", [nm, what, args])
	var n = things.get(nm)
	if is_instance_valid(n) and what in THINGS_DO and n.has_method(what):
		n.callv(what, args)


## Something of the place moves, opens or breaks, on every computer. What the place can't do is left out.
func act(what: String, args := []) -> Variant:
	if not level.has_method(what):
		return null
	if game.wire:
		game.wire.did("level", what, args)
	return level.callv(what, args)


## A fire that burns for so many seconds.
func fire(p: Vector3, size: float, secs: float) -> void:
	if game.wire:
		game.wire.did("mission", "fire", [p, size, secs])
	if game.fx:
		game.fx.wreck_fire(p, size, secs)


## A thing the mission moves about: a node with the same name on every computer follows the host's.
func mover(nm: String, n: Node3D) -> void:
	if game.wire:
		game.wire.mover(nm, n)


## Which way somebody looks (you, a friend).
func yaw_of(u: Node) -> float:
	return game._yaw if u == game.me else float(u.ctl["yaw"])


## Whoever pressed the key, or you.
func by() -> Node:
	return user if is_instance_valid(user) else game.me


## From here on, what the mission says and plays is for everybody.
func _loud(on: bool) -> void:
	if game.wire:
		game.wire.loud = maxi(0, game.wire.loud + (1 if on else -1))


## A friend's computer: the host's mission is at step n now.
func follow(n: int) -> void:
	if step == 0 and n > 0:          # the ride in is over
		_ride_t = 1.0e6
		camera(0.0)
	if step != n:
		_begin(n)


## A friend's computer, every step: only what moves by itself between two messages.
func _follow(dt: float) -> void:
	_t += dt
	for s in strikes.duplicate():
		s["t"] = float(s["t"]) - dt
		if float(s["t"]) <= 0.0:
			strikes.erase(s)
	_ghosts()
	_slide(dt)
	if is_instance_valid(animal) and game.wire.moves("animal"):
		var sp: float = game.wire.show_mover("animal", animal)
		_show_animal(sp, dt)


# ---------------------------------------------------------------- for each level to fill in
func _set_up() -> void:
	pass


func _ride() -> void:
	_begin.call_deferred(1)


func _step(_n: int) -> void:
	pass


func _run(_dt: float, _me: Vector3) -> void:
	pass


func _used(_u: Dictionary) -> void:
	pass


func _blast(_p: Vector3, _r: float, _who: Node) -> void:
	pass


func _animal_key() -> void:
	pass


func _b_key() -> bool:
	return false


## True while B isn't for now (packs on a bridge you're still standing on): the screen doesn't ask for it then.
func b_waits() -> bool:
	return false


## A friend's computer: B is the mission's business now (and not for a bomb pack of your own): the host is asked.
func b_talks() -> bool:
	return b_waits()


## True while the camera shows something: only the picture, the words and the radio, no buttons and no map.
func film() -> bool:
	return false


## What F would do right now, in the middle of the screen ("" = nothing), and what's left of it, beside the grenades.
func f_hint() -> String:
	return ""


func f_line() -> String:
	return ""


func _auto() -> Vector3:
	return aim


func _auto_press() -> void:
	pass


# ---------------------------------------------------------------- the ride in
## Everybody sits in something that moves along a path. `cars`: [{node, way: [points], seats: [offsets], bank (how much it
## leans)}]; you are in the first one. After `secs` (or a key) `land` is called: put everybody down and _begin(1).
func ride_in(cars: Array, secs: float, land: Callable) -> void:
	_cars = cars
	_ride_secs = secs
	_ride_t = 0.0
	_landing = land
	var all: Array = [game.me] + game.squad()
	var i := 0
	for u in all:
		var k := 0
		var n := i
		while k < cars.size() - 1 and n >= (cars[k]["seats"] as Array).size():
			n -= (cars[k]["seats"] as Array).size()
			k += 1
		u.set_physics_process(false)
		_riders[u] = [k, (cars[k]["seats"] as Array)[n % (cars[k]["seats"] as Array).size()]]
		i += 1


## True while the mission moves the camera.
func camera(dt: float) -> bool:
	if step != 0 or done or _cars.is_empty() or _riders.is_empty():
		return false
	_ride_t += dt
	var k := clampf(_ride_t / _ride_secs, 0.0, 1.0)
	var e := k if k < 0.7 else 0.7 + 0.3 * (1.0 - pow(1.0 - (k - 0.7) / 0.3, 2.0)) * (1.0 if k < 1.0 else 1.0)
	for c in _cars:
		var way: Array = c["way"]
		var len_ := 0.0
		for i in way.size() - 1:
			len_ += (way[i] as Vector3).distance_to(way[i + 1])
		var p := _along(way, e * len_)
		var q := _along(way, minf(len_, e * len_ + 2.0))
		var n: Node3D = c["node"]
		var shake := (1.0 - k * 0.6) * float(c.get("shake", 1.0))
		n.global_position = p + Vector3(sin(_ride_t * 1.7) * 0.06, sin(_ride_t * 2.3) * 0.07, 0) * shake
		var d := q - p
		d.y = 0.0
		if d.length() > 0.05:
			var yaw := atan2(-d.x, -d.z)
			var turn := angle_difference(n.rotation.y, yaw)
			n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1.0, dt * 2.0)) if _ride_t > 0.1 else yaw
			n.rotation.z = lerpf(n.rotation.z, clampf(turn * 0.8, -0.35, 0.35) * float(c.get("bank", 1.0)), minf(1.0, dt * 2.0))
		if c.has("each"):
			(c["each"] as Callable).call(dt, k)
	for u in _riders:
		var s: Array = _riders[u]
		var nd: Node3D = _cars[int(s[0])]["node"]
		u.global_position = nd.to_global(s[1])
		u.rotation.y = nd.rotation.y
		u.ctl["yaw"] = nd.rotation.y
		u.crouch = 1.0
		u._animate(dt)
	var mine: Array = _riders.get(game.me, _riders.values()[0])
	var car: Node3D = _cars[int(mine[0])]["node"]
	if _ride_t < 0.1:
		game._yaw = car.rotation.y
	else:                           # you turn with what you sit in, and look about from there
		game._yaw = wrapf(game._yaw + angle_difference(_ride_yaw, car.rotation.y), -PI, PI)
	_ride_yaw = car.rotation.y
	var cam: Camera3D = game.cam
	cam.global_position = car.to_global((mine[1] as Vector3) + Vector3(0, 0.95, 0))
	cam.rotation = Vector3(game._pitch, game._yaw, car.rotation.z * 0.6)
	cam.fov = Settings.fov
	if k >= 1.0:
		for u in _riders:
			u.set_physics_process(true)
			u.velocity = Vector3.ZERO
		_riders.clear()
		var land := _landing
		_landing = Callable()
		land.call()
		_begin(1)
	return true


static func _along(way: Array, s: float) -> Vector3:
	for i in way.size() - 1:
		var l := (way[i] as Vector3).distance_to(way[i + 1])
		if s <= l:
			return (way[i] as Vector3).lerp(way[i + 1], s / maxf(l, 0.001))
		s -= l
	return way[-1]


func skip() -> void:
	if game.wire and game.wire.skip():
		return
	if step == 0 and _ride_t > 1.0:
		_ride_t = _ride_secs


## Everybody gets off here, side by side, on ground you can stand on.
func put_us(p: Vector3, yaw := 0.0) -> void:
	game.off_mount()
	var i := 0
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var us: Array = [game.me] + game.squad()
	if game.wire:                    # on the way in every computer does this by itself: the same place for the same soldier
		us.sort_custom(func(a, b): return a.uid < b.uid)
	for u in us:
		var q := p + right * ((i % 3) - 1) * 1.4 + Vector3(sin(yaw), 0, cos(yaw)) * float(i / 3) * 1.5
		u.global_position = (level.near(q) if level.has_method("near") else q) + Vector3(0, 0.15, 0)
		u.velocity = Vector3.ZERO
		if u.is_player and u != game.me:
			u.set_meta("turn", yaw)          # (wire.gd tells them)
		i += 1
	game._yaw = yaw
	game._pitch = 0.0


# ---------------------------------------------------------------- riding and shooting
## A helicopter, boat or car to ride on (carrier.gd).
func carrier(kind: String, p: Vector3, yaw := 0.0) -> Node3D:
	if game.wire:
		game.wire.did("mission", "carrier", [kind, p, yaw])
	var c: Node3D = (load("res://scripts/line/carrier.gd") as GDScript).new()
	c.setup(game, kind, p, yaw)
	carriers.append(c)
	mover("ride%d" % carriers.size(), c)
	return c


var carriers: Array = []          # everything there is to ride on, in the order it came


## Everybody gets on: you first, the others wherever they are.
func board_all(c: Node3D) -> void:
	game.off_mount()
	c.board(game.me)
	game._ride_yaw = c.rotation.y
	for u in game.squad():
		if u.downed:
			u.get_up(0.6)
		c.board(u)
	game.hud.tip("carrier", "You ride and shoot: look round with the mouse, the squad shoots too. E gets you off when it says so.", 8.0)


## Everybody gets off here.
func get_off(c: Node3D, p: Vector3, yaw := INF) -> void:
	game.off_mount()
	var keep: float = game._yaw
	for u in c.riders.duplicate():
		c.let_off(u, p + Vector3(0, 0.2, 0))
	put_us(p, keep if yaw == INF else yaw)
	c.offer = ""


## Somewhere to get on it again: a marker, E, and off you go. `then` is called when everybody sits.
func offer_ride(c: Node3D, p: Vector3, text: String, mark: String, then: Callable) -> void:
	game.uses.append({"id": "board", "pos": p + Vector3(0, 0.8, 0), "r": 4.0, "text": "Hold E: " + text, "secs": 0.5, "mark": mark, "job": "hold E there", "carrier": c, "then": then})


## Somebody you've caught: hands tied, he walks behind you. (captive.gd)
func captive(who: String, p: Vector3, wait := 0.0) -> Node3D:
	if game.wire:
		game.wire.did("mission", "captive", [who, p, wait])
	var c: Node3D = (load("res://scripts/line/captive.gd") as GDScript).new()
	game.add_child(c)
	c.setup(game, who, p)
	c.wait_t = wait
	if "_" + who in self:            # (_marshal, _colonel...: the goodbye asks for them)
		set("_" + who, c)
	if game.wire:
		game.wire.cast("captive_" + who, c)
	return c


# ---------------------------------------------------------------- a wire to slide down
## E at the top, and down you go, hanging from it. Your squad comes after you, one by one.
func add_wire(a: Vector3, b: Vector3, text := "slide down the wire") -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.02
	c.bottom_radius = 0.02
	c.height = a.distance_to(b)
	c.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.12)
	mat.metallic = 0.6
	c.material = mat
	m.mesh = c
	game.add_child(m)
	m.global_position = (a + b) * 0.5
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	game.uses.append({"id": "wire", "pos": Vector3(a.x, a.y - 1.2, a.z), "r": 2.2, "text": "Hold E: " + text, "secs": 0.35, "a": a, "b": b})


func _slide(dt: float) -> void:
	for s in _sliders.duplicate():
		if s.get("away", false):          # a friend slides on their own computer; here we only know for how long
			s["wait"] = float(s["wait"]) - dt
			if float(s["wait"]) > 0.0:
				continue
			s["v"] = minf(13.0, float(s["v"]) + 9.0 * dt)
			s["s"] = float(s["s"]) + float(s["v"]) * dt
			if float(s["s"]) >= (s["a"] as Vector3).distance_to(s["b"]) or not is_instance_valid(s["who"]):
				_sliders.erase(s)
			continue
		s["wait"] = float(s["wait"]) - dt
		if float(s["wait"]) > 0.0:
			continue
		var u: Node = s["who"]
		if not is_instance_valid(u) or not u.alive:
			_sliders.erase(s)
			continue
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		if float(s["s"]) == 0.0:
			u.set_physics_process(false)
			if u == game.me:
				game.bank.play_flat("knife/swish", -4.0, 0.6)
		s["v"] = minf(13.0, float(s["v"]) + 9.0 * dt)
		s["s"] = float(s["s"]) + float(s["v"]) * dt
		var k := float(s["s"]) / a.distance_to(b)
		if k >= 1.0:
			_sliders.erase(s)
			u.set_physics_process(true)
			u.velocity = (b - a).normalized() * 3.0
			u._fall = 0.0
			var end: Vector3 = level.near(b) if level.has_method("near") else b - Vector3(0, 1.9, 0)
			if end.distance_to(b) < 5.0:
				u.global_position = end + Vector3(0, 0.1, 0)
			continue
		u.global_position = a.lerp(b, k) - Vector3(0, 2.05, 0)
		u.velocity = (b - a).normalized() * float(s["v"])


func _slide_down(u: Dictionary) -> void:
	var first: Node = by()
	if _sliders.any(func(s): return s["who"] == first):          # you're on it already (somebody keeps holding E)
		return
	if first == game.me:
		game.off_mount()
	else:
		send_down(first, u["a"], u["b"], 0.0)
	var wait := 0.0 if first == game.me else 1.1
	for w in [first] + game.squad():
		if _sliders.any(func(s): return s["who"] == w):
			continue
		if w == game.me and w == first or w.active() and w.brain and w.brain.order == Vector3.INF and w.global_position.distance_to(first.global_position) < 60.0:
			_sliders.append({"who": w, "a": u["a"], "b": u["b"], "s": 0.0, "v": 3.0, "wait": wait})
			wait += 1.1


## Down a rope or a wire from a to b, after `wait` seconds. A friend does it on their own computer.
func send_down(u: Node, a: Vector3, b: Vector3, wait: float, v := 3.0) -> void:
	if u.is_player and u != game.me:
		game.wire.put(u)
		game.wire.tell_to(u.peer, "slide", [a, b, wait])
	_sliders.append({"who": u, "a": a, "b": b, "s": 0.0, "v": v, "wait": wait, "away": u.is_player and u != game.me})


## Any of you on the wire now?
func anybody_slides() -> bool:
	return game.people().any(func(u): return sliding(u))


## On the wire now?
func sliding(u: Node) -> bool:
	return _sliders.any(func(s): return s["who"] == u and float(s["wait"]) <= 0.0)


# ---------------------------------------------------------------- places and people
## A named spot of the place; where there's none, the last checkpoint (so a missing one never breaks a mission).
func _spot(n: String) -> Vector3:
	var s = level.spots.get(n, null)
	return s if s is Vector3 else _check


## A point of the plan with an optional height above the sea.
func _pt(p: Array) -> Vector3:
	var v := at(float(p[0]), float(p[1]))
	if p.size() > 2:
		v.y = float(p[2]) + 0.05
	return v


## The plan's guards of one group, looking more or less away from you.
func _guards(group: String, kits: Array, n := 99) -> void:
	var list: Array = (plan.get("guards", {}) as Dictionary).get(group, [])
	for i in mini(n, list.size()):
		var p := _pt(list[i])
		var look: Vector3 = p - (game.me.global_position if game.me else _check)
		_put(str(kits[i % kits.size()]), "guard", p, look.rotated(Vector3.UP, randf_range(-1.2, 1.2)))


## Soldiers at the windows of every house of one group.
func _houses(group: String, each: int, face: Vector3, kits: Array, kind := "") -> void:
	for nm in (plan.get("groups", {}) as Dictionary).get(group, []):
		_posts(str(nm), each, face, kits, kind)


## The nearest place to `p` where somebody can stand.
func _by(p: Vector3, off := Vector3.ZERO) -> Vector3:
	return level.near(p + off) if level.has_method("near") else p + off


## Where a wave of the plan comes from.
func _from(n: String, fallback := Vector3.INF) -> Vector3:
	var w: Dictionary = (level.spots.get("waves", {}) as Dictionary).get(n, {})
	return w.get("from", fallback if fallback != Vector3.INF else _check + Vector3(60, 0, 0))


## A point of the plan (metres east and north) on the ground.
func at(x: float, y: float) -> Vector3:
	var s: Array = plan.get("size", [260, 232])
	var gx := x - float(s[0]) * 0.5
	var gz := float(s[1]) * 0.5 - y
	return Vector3(gx, level.ground_at(gx, gz), gz)


func spots(list: Array, kits: Array, mode := "guard", look := Vector3.ZERO) -> void:
	for i in list.size():
		_put(str(kits[i % kits.size()]), mode, at(float(list[i][0]), float(list[i][1])), look)


func checkpoint() -> Vector3:
	return _check


func _make_us() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var signs: Array = Profile.data.get("line_squad", [])
	if signs.size() != 4:
		signs = G.call_signs(4, rng)
		Profile.data["line_squad"] = signs
		if Profile.has_method("save"):
			Profile.save()
	var you := str(Profile.data.get("line_sign", ""))
	if you == "":
		you = "Player 1"
	var p := _check
	var m: Node = game.add_fighter(1, game.kit, you, p, 0.0)
	game.take_over(m)
	Arms.put_on(m)
	Gear.put_on(m)
	var kits := _four()
	for i in 4:
		var f: Node = game.add_fighter(1, kits[i], str(signs[i]), p + Vector3(-3.0 + i * 1.8, 0.2, 2.0), 0.0)
		f.role = kits[i]
		game.add_brain(f, "squad")


## The four others. With friends every soldier is there once, and your friends take over some of these.
func _four() -> Array:
	var all := ["sniper", "medic", "engineer", "heavy"]
	if game.wire and game.kit in all:
		all[all.find(game.kit)] = "rifleman"
	return all


func _who(role: String) -> String:
	for s in game.squad():
		if s.kit_id == role and s.active() and not s.is_player:
			return s.call_sign
	var any: Array = game.squad().filter(func(o): return o.active() and not o.is_player)
	return any[0].call_sign if not any.is_empty() else HQ


func say(role: String, text: String, key := "", at_pos := Vector3.INF, urge := 0.4) -> void:
	if game.wire and not game.wire.host:
		return
	if key != "":
		if _said.has(key):
			return
		_said[key] = true
	game.calls.say(HQ if role == "hq" else _who(role), text, 5, "", 0.0, at_pos, Callable(), urge)


static func _cap(r: float, l: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = l
	return c


static func _part(m: Mesh, mat: Material, p: Vector3, r: Vector3) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.position = p
	i.rotation = r
	return i


# ---------------------------------------------------------------- enemies
func _put(kit: String, mode: String, p: Vector3, look := Vector3.ZERO) -> Node:
	if mode != "post" and level.has_method("near"):
		p = level.near(p)
	var yaw := atan2(-look.x, -look.z) if look.length() > 0.1 else randf() * TAU
	var f: Node = game.add_fighter(0, kit, "", p, yaw)
	var b = game.add_brain(f, mode)
	b.post = p
	b.post_look = look
	_mine.append(f)
	return f


## `n` of a building's windows (or roof): the ones that look most towards `face`.
func _posts(place: String, n: int, face: Vector3, kits: Array, kind := "") -> void:
	n = _some(n)
	var list: Array = level.posts.filter(func(q): return str(q["place"]) == place and (kind == "" or str(q["kind"]) == kind) and not _said.has(q["pos"]))
	var ranked := list.map(func(q): return [_worth(q, face), q])
	ranked.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for i in mini(n, ranked.size()):
		var q: Dictionary = ranked[i][1]
		_said[q["pos"]] = true
		_put(str(kits[i % kits.size()]), "post", q["pos"], q["look"])
	if list.size() < n:
		var c := _centre(place)
		for i in n - list.size():
			_put(str(kits[i % kits.size()]), "guard", c + Vector3(randf_range(-2, 2), 0.1, randf_range(-2, 2)))


func _worth(q: Dictionary, face: Vector3) -> float:
	var to := (face - (q["pos"] as Vector3))
	to.y = 0
	return to.normalized().dot(q["look"]) + int(q["floor"]) * 0.25 + randf() * 0.15


func _centre(place: String) -> Vector3:
	for pl in level.places:
		if str(pl["name"]) == place:
			var b: AABB = pl["box"]
			var c := b.get_center()
			return Vector3(c.x, b.position.y, c.z)
	return _check


## Fewer of them on the easier settings.
func _some(n: int) -> int:
	return maxi(1, int(round(n * float(game.level_data["many"]))))


## `send` starts a wave. Its first group comes at once, every other one GAP seconds after the one before it (sooner when nobody's left):
## all of them in the same second was more than anybody could stand up to.
func _send_groups(send: Callable) -> void:
	_nth = 0
	send.call(_wave)
	_nth = -1


func _come(n: int, from: Vector3, to: Vector3, kits: Array, spread := 3.5) -> void:
	if _nth >= 0:
		_nth += 1
		if _nth > 1:
			_come_later((_nth - 1) * float({"easy": 16.0, "normal": 12.0, "hard": 9.0}[game.difficulty]), n, from, to, kits)
			return
	n = _some(n)
	for i in n:
		if game.foes().size() >= ALIVE:
			_coming.append([str(kits[i % kits.size()]), from, to])
			continue
		_one(str(kits[i % kits.size()]), from, to, spread)


## A spot near `from` with a way to it. Not behind the edge of the map or a wall: whoever stands there can't come, and the wave
## never ends (level 2's street ends, 2026-12-25). A short way is quick to ask for.
func _beside(from: Vector3, spread: float) -> Vector3:
	for i in 8:
		var r := spread * (1.0 - i * 0.11)
		var p := from + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		p.y = level.ground_at(p.x, p.z) + 0.05
		if absf(p.y - from.y) > 2.5:
			continue
		var way: PackedVector3Array = level.path(p, from)
		if way.is_empty():
			continue
		var l := 0.0
		for k in range(1, way.size()):
			l += way[k].distance_to(way[k - 1])
		if l < spread * 3.0 + 2.0:
			return p
	return Vector3(from.x, level.ground_at(from.x, from.z) + 0.05, from.z)


## The next group of the same wave, so many seconds from now; sooner when nobody's left. It counts in "enemies left" already.
func _come_later(secs: float, n: int, from: Vector3, to: Vector3, kits: Array) -> void:
	_groups.append([secs, n, from, to, kits])


func _next_groups(dt: float) -> void:
	if _groups.is_empty():
		return
	var alone := _mine.all(func(u): return not is_instance_valid(u) or not u.alive) and _coming.is_empty()
	for g in _groups:
		g[0] = float(g[0]) - dt
	if alone:
		_groups[0][0] = minf(_groups[0][0], 5.0)
	if float(_groups[0][0]) <= 0.0:
		var g: Array = _groups.pop_front()
		_come(g[1], g[2], g[3], g[4])


func _one(kit: String, from: Vector3, to: Vector3, spread := 3.5) -> void:
	var f := _put(kit, "wave", _beside(from, spread), to - from)
	f.brain.goal = to
	f.brain.alert(to)


## A truck full of soldiers comes down one of the plan's truck roads; they jump off the back and go for `to`.
func _truck(road: String, n: int, to: Vector3, kits := ["e_rifle", "e_storm", "e_rifle"]) -> Node:
	var way := PackedVector3Array()
	for p in plan["trucks"][road]:
		way.append(at(float(p[0]), float(p[1])))
	var c := Truck.new()
	game.add_child(c)
	c.setup(game, game.next_uid(), way)
	c.cargo = _some(n)
	c.goal = to
	c.kits = kits
	c.unloaded.connect(func(p: Vector3, kit: String) -> void: _one(kit, _reachable(p, c.goal, -c.global_basis.z), c.goal, 0.3))
	c.start()
	game.fighters.append(c)
	game.hulls.append(c)
	_mine.append(c)
	game.hud.tip("truck", "A truck full of soldiers! Stop it before they jump out: rockets, grenades (G), or lots of bullets.", 8.0)
	return c


## `p`, or the first place further along `ahead` from where somebody can walk to `to`: a truck held up by a wreck lets people
## off behind the edge of the map, and there they'd stand for ever.
func _reachable(p: Vector3, to: Vector3, ahead: Vector3) -> Vector3:
	if not level.has_method("near"):
		return p
	var goal: Vector3 = level.near(to)
	for d: float in [0.0, 5.0, 9.0, 13.0, 18.0, 24.0, 31.0, 40.0]:
		var q: Vector3 = level.near(p + ahead * d)
		var way: PackedVector3Array = level.path(q, goal)
		if not way.is_empty() and way[-1].distance_to(goal) < 2.5 and way[0].distance_to(q) < 1.5:
			return q
	return p


## An armoured car along `road` (plan points). One is enough: a second one would drive into the first one's wreck.
func _car(road: Array) -> void:
	if game.hulls.any(func(h): return is_instance_valid(h) and h.kit_id == "e_car"):
		return
	var way := PackedVector3Array()
	for p in road:
		way.append(at(float(p[0]), float(p[1])))
	var c := Car.new()
	game.add_child(c)
	c.setup(game, game.next_uid(), way)
	c.start()
	game.fighters.append(c)
	game.hulls.append(c)
	_mine.append(c)


## A fixed gun you can use. `look` in compass degrees, `arc` how far it turns either way.
func add_mount(kind: String, p: Vector3, look: float, arc := 1.5) -> Node:
	var m: Node = (load("res://scripts/line/mount.gd") as GDScript).new()
	m.setup(game, kind, p, -deg_to_rad(look), arc)
	return m


## A helicopter that circles `c` and attacks; it comes from `from`.
func add_heli(c: Vector3, from: Vector3, radius := 48.0, height := 24.0) -> Node:
	var h: Node = (load("res://scripts/line/heli.gd") as GDScript).new()
	game.add_child(h)
	h.setup(game, game.next_uid(), PackedVector3Array([from, c]))
	h.fly_in(c, radius, height, from)
	game.fighters.append(h)
	_mine.append(h)
	game.hud.tip("heli", "A helicopter! Rifles only scratch it. Use the anti-air gun, a rocket, or get indoors.", 9.0)
	return h


## Drones: "scout" (tells them where you are), "gun" (shoots), "bomb" (comes at you).
func add_drone(sort: String, from: Vector3) -> Node:
	var d: Node = (load("res://scripts/line/drone.gd") as GDScript).new()
	d.sort = sort
	game.add_child(d)
	d.setup(game, game.next_uid(), PackedVector3Array([from, from]))
	d.begin()
	game.fighters.append(d)
	_mine.append(d)
	return d


func _left() -> int:
	_mine = _mine.filter(func(u): return is_instance_valid(u) and u.alive and not u.is_queued_for_deletion())
	var n := _coming.size()
	for g in _groups:
		n += _some(g[1])
	for u in _mine:
		n += int(u.cargo) if u.kit_id == "e_truck" else 1
	return n


func on_dead(_u: Node) -> void:
	pass


func _nearest_foe(fallback: Vector3) -> Vector3:
	var from: Vector3 = lead.global_position if is_instance_valid(lead) else game.me.global_position
	var best := fallback
	var bd := 1e9
	for u in _mine:
		if is_instance_valid(u) and u.alive and not (u.kit_id == "e_truck" and u.cargo == 0):
			var d: float = u.global_position.distance_to(from)
			if d < bd:
				bd = d
				best = u.global_position + Vector3(0, 1.0, 0)
	return best


## The car can't sit there for ever because everybody has run out: the gunner digs up another rocket now and then.
func _more_rockets(dt: float) -> void:
	if not game.hulls.any(func(h): return is_instance_valid(h) and h.alive):
		return
	if not (game.squad() + game.people()).any(func(s): return s.kit_id == "heavy" and (game.wire or s != game.me)):          # nobody left who could stop it: somebody new comes, with a rocket
		_rocket_t += dt
		if _rocket_t > 24.0:
			_rocket_t = 0.0
			_replace_lost()
			say("hq", "You're sending rifles against armour. Somebody with a rocket is on the way to you.", "", Vector3.INF, 0.8)
		return
	for s in game.squad():
		if s.kit_id == "heavy" and not s.is_player and s.active() and int(s.guns[1]["ammo"]) + int(s.guns[1]["spare"]) == 0:
			_rocket_t += dt
			if _rocket_t > 13.0:
				_rocket_t = 0.0
				s.guns[1]["spare"] = 1
				game.calls.say(s.call_sign, ["Found another rocket!", "One more rocket! Cover me!", "Last one, I promise!"][randi() % 3], 3, "rocket", 10.0)


## The last few of a wave don't sit somewhere for ever: after a while they come at you.
func _flush(dt: float, n: int) -> void:
	_more_rockets(dt)
	if n == 0 or n > 3:
		_flush_t = 0.0
		_flush_n = 0
		return
	_flush_t += dt
	if _flush_t < 22.0:
		return
	_flush_t = 0.0
	_flush_n += 1
	for u in _mine.duplicate():
		if is_instance_valid(u) and u.alive and u.brain:
			if _flush_n == 2:          # still hiding: everybody knows where, and he stops hiding
				game.mark_enemies(u.global_position, 2.0, 40.0)
				u.brain.rush = true
			elif _flush_n >= 4 and not (game.near_camera(u.global_position, 60.0) and game.can_see(game.me, u)) and not (game.wire and game.wire.friends_see(u.chest())):
				_mine.erase(u)         # and if even that doesn't bring him out, he has run away
				print("LINE the last one ran away from %s (%s)" % [str(game.plan_of(u.global_position).snappedf(0.1)), level.place_name(u.global_position)])
				game.fighters.erase(u)
				u.brain._leave_cover()
				u.queue_free()
				game.calls.say(_who("sniper"), "The last one's running for the hills. Let him.", 3, "ranaway", 5.0)
				continue
			if _flush_n >= 6:          # he's in sight, but nobody can hit him and he can't get here: he has had enough
				print("LINE the last one gave up at %s (%s)" % [str(game.plan_of(u.global_position).snappedf(0.1)), level.place_name(u.global_position)])
				game.calls.say(_who("sniper"), "The last one's had enough. He's sitting down.", 3, "gaveup", 5.0)
				u._die(Vector3.ZERO, "gave up", false)
				continue
			u.brain.mode = "wave"
			u.brain.goal = lead.global_position
			u.brain._leave_cover()
			u.brain.alert(lead.global_position, true)


# ---------------------------------------------------------------- the steps
func _begin(n: int) -> void:
	if game.wire and not game.wire.host:          # a friend's computer: the host says what there is to do
		step = maxi(n, game.wire.step)
		_t = 0.0
		game.playing = true
		_seen(step)
		return
	_loud(true)
	step = n
	_hunt = Vector3.INF
	_t = 0.0
	_coming = []
	_groups = []
	_mine = []                       # whoever you slipped past is still there, but doesn't count any more
	_replace_lost()
	game.orders.recall("all")
	for u in [game.me] + game.squad():
		refill(u, false)
	_phase = 0
	_hold = 0.0
	_flush_t = 0.0
	progress = -1.0
	progress_text = ""
	counter = ""
	tasks = []
	aim_name = ""
	game.playing = true
	print("STEP %d t=%.0f" % [n, game.clock])
	_step(n)
	_last_n = -1
	game.hud.banner(title, hint)
	_loud(false)


## Tests start in the middle.
func _skip_to(n: int) -> void:
	for u in [game.me] + game.squad():
		u.set_physics_process(true)
	_skipped(n)
	_begin(maxi(n, 1))
	var i := 0
	for u in [game.me] + game.squad():
		u.global_position = _check + Vector3((i % 3) * 1.3 - 1.3, 0.2, (i / 3) * 1.4)
		i += 1


## What would have happened before step `n` (gates open...).
func _skipped(_n: int) -> void:
	pass


func _physics_process(dt: float) -> void:
	if step == 0 or done:
		if done:
			_end_t += dt
		return
	if game.wire and not game.wire.host:
		_follow(dt)
		return
	_loud(true)
	_every_step(dt)
	_loud(false)


func _every_step(dt: float) -> void:
	_t += dt
	_strike(dt)
	_walk_animal(dt)
	_slide(dt)
	_ghosts()
	_sweep(dt)
	_next_groups(dt)
	if not _coming.is_empty() and game.foes().size() < ALIVE:
		var w: Array = _coming.pop_front()
		_one(w[0], w[1], w[2])
	if game.wire:
		game.wire.fallen()
	elif game.me.downed and game.me.bleed <= 0.0:
		give_up()
	lead = game.me if game.wire == null else game.wire.lead(aim)
	_run(dt, lead.global_position)


## Whoever you left behind, far away and out of sight, goes home: they'd only stand there, and every one of them keeps a new one
## from coming (never more than ALIVE at once).
func _sweep(dt: float) -> void:
	_sweep_t -= dt
	if _sweep_t > 0.0:
		return
	_sweep_t = 4.0
	var me: Vector3 = game.me.global_position
	for u in game.foes():
		if u.brain == null or u in _mine or u.global_position.distance_to(me) < 55.0:
			continue
		if game.squad().any(func(f): return f.global_position.distance_to(u.global_position) < 40.0):
			continue
		if game.cam.is_position_in_frustum(u.chest()) and game.can_see(game.me, u) or game.wire and (game.wire.friends_see(u.chest()) or game.people().any(func(f): return f.global_position.distance_to(u.global_position) < 55.0)):
			continue
		game.fighters.erase(u)
		u.brain._leave_cover()
		u.queue_free()


## They only counted while they were in the way.
func _forget_found() -> void:
	for u in _in_the_way:
		_mine.erase(u)
	_in_the_way = []


## "4 enemies left" in the panel, for steps where that's what counts.
func _count_left() -> void:
	var n := _left()
	if n != _last_n:
		_last_n = n
		counter = "%d enem%s left" % [n, "y" if n == 1 else "ies"] if n > 0 else ""


## Hold a place against waves. `o`: at, r (yours within), clear (theirs within), waves (how many), wait, pause (seconds),
## name ("square"), won (what the banner says when it's yours), then (what comes next), check (checkpoint), fall (where to
## fall back to, said on the radio), drop (where crates land), lines (what's said after a wave). `send` is called with the
## wave's number, `finished` when the last one is beaten.
func hold_place(dt: float, me: Vector3, o: Dictionary, send: Callable, finished: Callable) -> void:
	var c: Vector3 = o["at"]
	var waves := int(o.get("waves", 3))
	var here: Array = game.foes().filter(func(u): return u.global_position.distance_to(c) < float(o.get("clear", 17.0)))
	var near := here.size()
	var ours: bool = game.fighters.any(func(u): return u.team == 1 and u.active() and u.global_position.distance_to(c) < float(o.get("r", 15.0)))
	var nm := str(o.get("name", "place"))
	match _phase:
		0:
			if near == 0 and me.distance_to(c) < float(o.get("r", 15.0)):
				_hold += dt
			_hunt = Vector3.INF
			if near > 0 and near <= 3 and me.distance_to(c) < float(o.get("r", 15.0)) + 6.0:
				# the last few, perhaps in a hut you've walked past long ago: they count now, you see where they are, and they come out
				for u in here:
					if not _mine.has(u):
						_mine.append(u)
						_in_the_way.append(u)
				here.sort_custom(func(a, b): return a.global_position.distance_squared_to(me) < b.global_position.distance_squared_to(me))
				_hunt = here[0].global_position
				aim = _hunt + Vector3(0, 1.0, 0)
				_flush(dt, near)
			else:
				_forget_found()
				aim = c + Vector3(0, 1.4, 0)
			progress = clampf(_hold / 5.0, 0.0, 1.0)
			progress_text = "Taking the %s" % nm if near == 0 else "%d enem%s still here" % [near, "y" if near == 1 else "ies"]
			if _hold >= 5.0:
				_phase = 1
				_t = 0.0
				_forget_found()
				if o.has("check"):
					_check = o["check"]
				title = "Hold the %s" % nm
				hint = str(o.get("then", "Get behind cover and stay close."))
				game.hud.banner(str(o.get("won", "The %s is yours!" % nm)), hint)
				if o.has("ready"):
					(o["ready"] as Callable).call()
		1:
			var wait := 14.0 if _lost else float(o.get("wait", 24.0))
			progress = clampf(_t / wait, 0.0, 1.0)
			progress_text = "They're coming"
			if _t > wait:
				_phase = 2
				_hold = 5.0
				_wave = maxi(1, _wave)
				if not _lost or _left() < 4:
					_send_groups(send)
				_lost = false
		2:
			var n := _left()
			counter = "Wave %d of %d: %d left" % [_wave, waves, n]
			if near > 0 and not ours:
				_hold = maxf(0.0, _hold - dt * 0.45)
			else:
				_hold = minf(5.0, _hold + dt)
			progress = _hold / 5.0
			progress_text = "The %s is ours" % nm if ours else "They're taking it!"
			aim = c if n > 3 else _nearest_foe(c)          # the last few: show where they are
			_flush(dt, n)
			if _hold <= 0.0:
				say("medic", "We've lost the %s! Fall back%s!" % [nm, " to " + str(o["fall"]) if o.has("fall") else ""], "", Vector3.INF, 0.9)
				_phase = 0
				_lost = true
				_ease_off()
				_replace_lost()                # Home Plate sends somebody for everyone who's out
				title = "Take the %s back" % nm
				hint = "Clear everybody out."
				game.hud.banner(title, hint)
				_hold = 0.0
				return
			if n <= (1 if _wave < waves else 0):
				if _wave < waves:
					_wave += 1
					_t = 0.0
					_phase = 3
					game.hud.banner("Wave %d is beaten!" % (_wave - 1), "Reload. A crate with ammo and armour is coming down by parachute.")
					supply(o.get("drop", c), "drop%d" % _wave)
					var lines: Array = o.get("lines", [])
					if _wave - 2 < lines.size():
						say("heavy", lines[_wave - 2], "q_w%d" % _wave)
				else:
					finished.call()
		3:
			var pause := float(o.get("pause", 18.0))
			progress = clampf(_t / pause, 0.0, 1.0)
			progress_text = "Next wave"
			counter = "Reload. Get your people up"
			if _t > pause:
				_phase = 2
				_send_groups(send)


func supply(p: Vector3, key := "drop") -> void:
	if level.has_method("near"):
		p = level.near(p)
	game.finds.drop(p)
	game.calls.say(HQ, "Supply drop on its way down to you. Ammo, grenades, plates.", 3, key, 30.0, p)


# ---------------------------------------------------------------- the animal
## Puts the level's animal somewhere, with bags for charges if it carries any.
func put_animal(kind: String, nm: String, p: Vector3, yaw := 0.0, bags := false) -> void:
	if animal:
		return
	if game.wire:
		game.wire.did("mission", "put_animal", [kind, nm, p, yaw, bags])
	animal = Animals.build(kind, 1)
	animal_name = nm
	animal_kind = kind
	game.add_child(animal)
	animal.global_position = p
	animal.rotation.y = yaw
	animal_state = "waiting"
	mover("animal", animal)
	if bags:
		for sx in [-1.0, 1.0]:
			var bag := BoxMesh.new()
			bag.size = Vector3(0.2, 0.34, 0.46)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.3, 0.25, 0.16)
			animal.add_child(_part(bag, mat, Vector3(sx * 0.33, 0.92, 0.0), Vector3.ZERO))


## Off it goes along `way`, and back again. It always gets out: `charges` is only true once it's clear.
func send_animal(way: PackedVector3Array, speed := 3.1, safe := 26.0) -> void:
	animal_state = "going"
	_animal_path = way
	_animal_i = 0
	_animal_speed = speed
	_animal_safe = safe


func _walk_animal(dt: float) -> void:
	if animal == null:
		return
	var speed := 0.0
	if animal_state == "going" or animal_state == "back":
		var to: Vector3 = _animal_path[_animal_i]
		var d := to - animal.global_position
		d.y = 0.0
		if d.length() < (0.6 if not _animal_flies else 1.5):
			_animal_i += 1 if animal_state == "going" else -1
			if _animal_i >= _animal_path.size():
				animal_state = "back"
				_animal_i = maxi(0, _animal_path.size() - 2)
				_animal_there()
			elif _animal_i < 1 or (animal_state == "back" and animal.global_position.distance_to(_animal_path[-1]) > _animal_safe):
				animal_state = "clear"
				charges = true
				_animal_clear()
		else:
			speed = _animal_speed
			animal.global_position += d.normalized() * speed * dt
			if _animal_flies:
				animal.global_position.y = lerpf(animal.global_position.y, to.y, minf(1.0, dt * 1.2))
			else:
				var y: float = level.ground_at(animal.global_position.x, animal.global_position.z)
				animal.global_position.y = lerpf(animal.global_position.y, y, minf(1.0, dt * 10.0))
			animal.rotation.y = lerp_angle(animal.rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 6.0))
	_show_animal(speed, dt)


func _show_animal(speed: float, dt: float) -> void:
	var st := {"speed": speed, "fly": _animal_flies and speed > 0.0}
	st.merge(animal_always, true)
	if animal_state != "going" and animal_state != "back":
		st.merge(animal_does, true)          # what the level has it do (sit, sniff, hang, spit...)
	Animals.animate(animal, st, dt)


func _animal_there() -> void:
	pass


func _animal_clear() -> void:
	pass


func on_animal_key(who: Node = null) -> void:
	if game.wire and not game.wire.host:
		game.wire.ask("f", [])
		return
	user = who
	_loud(true)
	_animal_key()
	_loud(false)
	user = null


## B: the level's own charges first. Your own packs go off from game.gd.
func blow_gate(who: Node = null) -> bool:
	if game.wire and not game.wire.host:
		if charges or b_talks():
			game.wire.ask("b", [])
		return charges or b_talks()
	user = who
	_loud(true)
	var did := _b_key()
	_loud(false)
	user = null
	return did


# ---------------------------------------------------------------- things to do
## Something to put a bomb pack on: marked on the screen and the map, a gold pack blinks there.
func bomb_job(id: String, p: Vector3, mark: String, text: String, job := "blow it up: hold E there", r := 3.6) -> void:
	game.uses.append({"id": id, "pos": p, "r": r, "text": "Hold E: " + text, "secs": 2.5, "mark": mark, "job": job, "pack": true})


func job_gone(id: String) -> void:
	game.uses = game.uses.filter(func(u): return u["id"] != id)


func has_job(id: String) -> bool:
	return game.uses.any(func(u): return u["id"] == id)


# Things to blow up, in groups: aerials, bulldozers, drones on their racks...
var _targets := {}                # group -> [{id, pos, up}]

## `what`: mark ("Bulldozer"), text (what E says), lift (how high the bomb pack goes), burn (a fire afterwards), bangs (how
## many smaller ones follow).
func add_targets(group: String, points: Array, what: Dictionary) -> void:
	var list := []
	for i in points.size():
		list.append({"id": "%s%d" % [group, i], "pos": points[i], "up": true, "what": what})
	_targets[group] = list


## Marks every one that still stands.
func ask_targets(group: String) -> void:
	for t in _targets.get(group, []):
		if t["up"]:
			var w: Dictionary = t["what"]
			bomb_job(t["id"], (t["pos"] as Vector3) + Vector3(0, float(w.get("lift", 0.4)), 0), str(w["mark"]), str(w["text"]), "blow it up: hold E there", float(w.get("r", 3.3)))


func targets_left(group: String) -> int:
	return (_targets.get(group, []) as Array).filter(func(t): return t["up"]).size()


func next_target(group: String, me: Vector3) -> Vector3:
	var best := Vector3.INF
	for t in _targets.get(group, []):
		if t["up"] and (best == Vector3.INF or me.distance_to(t["pos"]) < me.distance_to(best)):
			best = t["pos"]
	return best + Vector3(0, 1.0, 0) if best != Vector3.INF else best


## A blast of ours at `p`: which ones are gone? The level's place lets them fall over (`fell(id)`) if it can.
func hit_targets(p: Vector3, r: float, who: Node, only := "") -> Array:
	var out := []
	if who == null or int(who.team) != 1:
		return out
	for g in _targets:
		if only != "" and g != only:
			continue
		for t in _targets[g]:
			if t["up"] and p.distance_to((t["pos"] as Vector3) + Vector3(0, 1, 0)) < r * 0.75 + 1.8:
				drop_target(t, true)
				out.append(t)
	return out


func drop_target(t: Dictionary, loud: bool) -> void:
	t["up"] = false
	job_gone(t["id"])
	var w: Dictionary = t["what"]
	act("fell", [t["id"]])
	if bool(w.get("burn", true)):
		fire((t["pos"] as Vector3) + Vector3(0, 0.9, 0), 1.5, 3600.0)
	if loud:
		for i in int(w.get("bangs", 0)):
			_later.append([0.3 + i * randf_range(0.25, 0.5), (t["pos"] as Vector3) + Vector3(randf_range(-2.5, 2.5), 1.3, randf_range(-2.5, 2.5))])


## The test player: to the next gold bomb pack, away again, B (mission_base presses it).
func _auto_bombs(safe: Vector3, last: Vector3) -> Vector3:
	if not game.shots.packs_of(game.me).is_empty():
		return safe
	for u in game.uses:
		if u.get("pack", false):
			return u["pos"]
	return last


## A see-through gold bomb pack blinks where the real one goes, as long as the job is there to do.
func _ghosts() -> void:
	for id in _ghost.keys():
		if not has_job(id):
			_ghost[id].queue_free()
			_ghost.erase(id)
	for u in game.uses:
		if not u.get("pack", false):
			continue
		var id := str(u["id"])
		if not _ghost.has(id):
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.46, 0.2, 0.34)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.material = mat
			m.mesh = bm
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			game.add_child(m)
			m.global_position = u["pos"] + Vector3(0, 0.12, 0)
			_ghost[id] = m
		((_ghost[id].mesh as BoxMesh).material as StandardMaterial3D).albedo_color = Color(1.0, 0.82, 0.38, 0.45 + 0.35 * sin(game.clock * 5.0))


## A green box on the ground: hold E and your pockets are full again.
func _ammo_box(p: Vector3) -> void:
	if level.has_method("near"):
		p = level.near(p)
	if game.wire:
		game.wire.did("mission", "_ammo_box", [p])
	var n := Node3D.new()
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.17, 0.27, 0.13)
	green.roughness = 0.75
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.93, 0.8, 0.28)
	band.emission_enabled = true
	band.emission = Color(0.93, 0.8, 0.28)
	band.emission_energy_multiplier = 0.35
	var b := BoxMesh.new()
	b.size = Vector3(0.85, 0.36, 0.42)
	var s := BoxMesh.new()
	s.size = Vector3(0.87, 0.07, 0.44)
	n.add_child(_part(b, green, Vector3(0, 0.18, 0), Vector3.ZERO))
	n.add_child(_part(s, band, Vector3(0, 0.2, 0), Vector3.ZERO))
	game.add_child(n)
	n.global_position = p
	n.rotation.y = randf() * TAU
	crates.append(p)
	game.uses.append({"id": "ammo", "pos": p + Vector3(0, 0.5, 0), "r": 2.0, "text": "Hold E: ammo, grenades and armour", "secs": 0.8})


func refill(u: Node, full := true) -> void:
	if u.is_player and u != game.me:
		game.wire.tell_to(u.peer, "refill", [full])          # (their ammunition is on their own computer, their armour is here)
	for s in u.guns:
		var g: Dictionary = s["g"]
		var most := int(g["mag"]) * int(g["spare"])
		s["spare"] = most if full else mini(most, int(s["spare"]) + int(g["mag"]) * 2)
	if full:
		u.armor = u.max_armor
		u.grenades = maxi(u.grenades, int(u.kit.get("grenades", 0)))
		u.satchels = maxi(u.satchels, int(u.kit.get("satchels", 0)))


func on_use(u: Dictionary, who: Node = null) -> void:
	if game.wire and not game.wire.host:
		game.wire.ask("use", [str(u["id"]), u["pos"]])
		return
	user = who
	_loud(true)
	_on_use(u)
	_loud(false)
	user = null


func _on_use(u: Dictionary) -> void:
	if str(u["id"]) == "ammo":
		refill(by())
		game.bank.play_flat("reload/rifle_b", 2.0)
		game.hud.note("Pockets full, new armour plates")
		return
	if u.get("pack", false):
		game.uses.erase(u)
		var pack: Dictionary = game.shots.plant(by(), u["pos"], Vector3.UP)
		pack["task"] = u["id"]
		if not b_waits():
			game.hud.tip("packs", "Get well back, then press B.", 7.0)
		say("engineer", "Pack's on. Get back and light it up!", "o_%s" % u["id"], u["pos"], 0.7)
	if str(u["id"]) == "board":
		game.uses.erase(u)
		board_all(u["carrier"])
		(u["then"] as Callable).call()
		return
	if str(u["id"]) == "mount":
		if by() != game.me:
			game.wire.lend(u["mount"], by())
		else:
			game.take_mount(u["mount"])
		return
	if str(u["id"]) == "wire":
		_slide_down(u)
		return
	_used(u)


func on_blast(p: Vector3, r: float, who: Node) -> void:
	_loud(true)
	_blast(p, r, who)
	_loud(false)


## Their guns drop three shells near you (red circles first). `miss` = how far off they are.
func shell(me: Vector3, miss: float, from: Vector3) -> void:
	for i in 3:
		var q := me + Vector3(randf_range(-miss, miss), 0, randf_range(-miss, miss))
		q.y = level.ground_at(q.x, q.z)
		strikes.append({"pos": q, "r": 6.5, "t": 3.2 + i * 0.7, "all": 3.2 + i * 0.7})
	game.bank.play("big/howitzer", from, 0.0)
	game.calls.say(_who("sniper"), ["Shells in the air! Get inside!", "Incoming! Get indoors!", "Shells! Move, move!"][randi() % 3], 4, "shells", 24.0, Vector3.INF, Callable(), 1.0)
	game.hud.tip("shells", "Red circles are where shells will land. Get out of them, or get indoors.", 8.0)


func _strike(dt: float) -> void:
	for l in _later.duplicate():
		l[0] = float(l[0]) - dt
		if float(l[0]) <= 0.0:
			_later.erase(l)
			game.shots.explode(l[1], 150.0, 6.0, null, 1, true)
	for s in strikes.duplicate():
		s["t"] = float(s["t"]) - dt
		if float(s["t"]) <= 0.0:
			strikes.erase(s)
			game.shots.explode(s["pos"] + Vector3(0, 0.2, 0), 170.0, float(s["r"]), null, 0)


## Which animal gets a goodbye at the end ("" = none).
func goodbye() -> String:
	return animal_kind if is_instance_valid(animal) else ""


func _finish() -> void:
	if game.wire:
		game.wire.finish()
	done = true
	game.playing = false
	title = ""
	hint = ""
	counter = ""
	aim = Vector3.INF
	print("MISSION DONE t=%.0f %s" % [game.clock, str(game.stats)])
	Sfx.music_sting("victory")
	new_medals = Gear.award(int(info.get("n", 1)), game.stats, game.difficulty)
	var first := int(Profile.data.get("line_done", 0)) < int(info.get("n", 1))
	Profile.data["line_done"] = maxi(int(Profile.data.get("line_done", 0)), int(info.get("n", 1)))
	coins = Gear.reward(int(info.get("n", 1)), game.stats, game.difficulty, new_medals, first)
	if Profile.has_method("save"):
		Profile.save()
	if goodbye() != "" and (not game.auto or Settings.has_arg("farewell")):          # first: goodbye to whoever helped you
		farewell = (load("res://scripts/line/farewell.gd") as GDScript).new()
		game.add_child(farewell)
		farewell.play(game, goodbye(), animal_name)
		await farewell.finished
		farewell = null
	game.hud.show_end()
	if game.auto and Settings.has_arg("probe") and game.wire == null:          # a test: no need to go on
		await get_tree().create_timer(2.0).timeout
		Settings.quit_game()


# ---------------------------------------------------------------- checkpoints
func give_up(all := false) -> void:
	if game.wire and not all:          # with friends: only you start again, unless everybody is down (wire.gd)
		game.wire.come_back(game.me)
		return
	if not game.me.downed and not all:
		return
	game.off_mount()
	_ease_off()
	var home: Vector3 = _check if game.me.riding else quiet_spot(_check)
	var i := 0
	for u in [game.me] + game.squad():
		if u.riding:                       # shot down on the skids: you hang on, and it goes on
			if u.downed:
				u.get_up(1.0)
			u.hp = u.max_hp
			refill(u)
			continue
		if u.downed:
			u.get_up(1.0)
		u.hp = u.max_hp
		refill(u)
		var q := home if i == 0 else home + Vector3((i % 3) * 1.2 - 1.2, 0, (i / 3) * 1.3)
		if i > 0 and home != _check:            # beside a wall: not in it
			q = level.near(q) if level.has_method("near") else q
		u.global_position = q + Vector3(0, 0.25, 0)
		game.safe_until[u.uid] = game.clock + 4.5
		u.velocity = Vector3.ZERO
		if u.brain:
			u.brain.helping = null
			u.brain.recall()
			u.brain._leave_cover()
		i += 1
	_replace_lost()
	game.hud.fade()
	# nobody is waiting where you come back, and whoever was chasing you loses you for a moment
	for u in game.foes():
		if u.brain == null:
			continue
		if u.global_position.distance_to(home) < 26.0:
			game.fighters.erase(u)
			u.brain._leave_cover()
			u.queue_free()
			continue
		u.brain.sees = false
		u.brain.target = null
		u.brain.seen_t = -99.0
	if _phase == 2 and _hold > 0.0:          # holding a place: it's still yours for a moment
		_hold = 5.0
	if _tries > 1:
		game.hud.banner("Get behind cover!", "Nobody can hurt you for 4 seconds, unless you shoot.")


## With friends: one of you starts again, the others fight on. Behind cover, near whoever is still up.
func back_alone(u: Node) -> void:
	var up: Array = game.people().filter(func(o): return o != u and o.active())
	if up.is_empty():
		up = game.squad().filter(func(o): return o != u and o.active())
	var home := _check
	if not up.is_empty():
		up.sort_custom(func(a, b): return a.global_position.distance_squared_to(_check) < b.global_position.distance_squared_to(_check))
		home = quiet_spot(up[0].global_position, 0.0)
		if level.has_method("near"):
			home = level.near(home)
	if u.downed:
		u.get_up(1.0)
	u.hp = u.max_hp
	refill(u)
	if u == game.me:
		game.off_mount()
		game.hud.fade()
	u.global_position = home + Vector3(0, 0.25, 0)
	u.velocity = Vector3.ZERO
	game.safe_until[u.uid] = game.clock + 4.5


## Where you start again: near `p`, but behind something, where the fewest of theirs can see you.
func quiet_spot(p: Vector3, from := 26.0) -> Vector3:
	var them: Array = game.foes().filter(func(u): return u.active() and u.global_position.distance_to(p) > from and u.global_position.distance_to(p) < 110.0)
	var low := _watched(p, them) * 10.0
	var best := p
	if low <= 0.0:
		return p
	var near: Array = level.covers.filter(func(c): return absf(c["pos"].y - p.y) < 2.5 and c["pos"].distance_to(p) < 24.0)
	near.sort_custom(func(a, b): return a["pos"].distance_squared_to(p) < b["pos"].distance_squared_to(p))
	for c in near:
		var q: Vector3 = c["pos"]
		var w := _watched(q, them) * 10.0 + q.distance_to(p) * 0.3
		if w >= low:
			continue
		var way: PackedVector3Array = level.path(p, q)
		var l := 0.0
		for i in range(1, way.size()):
			l += way[i].distance_to(way[i - 1])
		if way.is_empty() or l > 45.0 or way[-1].distance_to(q) > 1.5:          # the other side of a wall
			continue
		low = w
		best = q
		if w < 10.0:
			break
	return best


## How many of them have a clear line to somebody crouching here.
func _watched(p: Vector3, them: Array) -> int:
	var n := 0
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for u in them:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(u.eye(), p + Vector3(0, 0.95, 0), 1)).is_empty():
			n += 1
	return n


## A squadmate who was lost is replaced at the next checkpoint: the same job, a new call sign.
## You've had to start again, or lost the place you were holding: after the first time it quietly gets a little easier.
func _ease_off() -> void:
	_tries += 1
	if _tries < 2 or float(game.level_data["hurt"]) < 0.26:
		return
	game.level_data = game.level_data.duplicate()
	game.level_data["hurt"] = float(game.level_data["hurt"]) * 0.88
	game.level_data["many"] = maxf(0.6, float(game.level_data["many"]) * 0.94)
	game.level_data["aim"] = float(game.level_data["aim"]) * 1.08


func _replace_lost() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in (["sniper", "medic", "engineer", "heavy"] if game.wire == null else _four()):
		if not game.squad().any(func(s): return s.kit_id == k):
			var f: Node = game.add_fighter(1, k, str(G.call_signs(1, rng)[0]), _check + Vector3(1.0, 0.2, 1.5), 0.0)
			f.role = k
			game.add_brain(f, "squad")
			if game.me.riding:
				game.me.riding.board(f)


# ---------------------------------------------------------------- the test player's plans
func auto_goal() -> Vector3:
	return _hunt if _phase == 0 and _hunt != Vector3.INF else _auto()


func _ground(p: Vector3) -> Vector3:
	return p - Vector3(0, 1.0, 0)


func auto_keys() -> void:
	_auto_t += 1.0 / 60.0
	if _auto_t < 1.0:
		return
	_auto_t = 0.0
	if int(game.me.guns[0]["spare"]) < 20:
		refill(game.me)
	if game.wire and not game.wire.host:          # a friend's test player presses the keys, and the host's mission answers
		game.wire.auto_press()
		return
	if Settings.has_arg("wire-idle"):
		if game.me.downed and game.me.bleed < 8.0:
			give_up()
		return
	_auto_press()
	if game.me.riding and game.me.riding.offer != "" and _t > 22.0:
		game.me.riding.choose()
	var packs: Array = game.shots.packs_of(game.me)
	if not packs.is_empty() and game.me.global_position.distance_to(packs[0]["pos"]) > 11.0 and not blow_gate():          # (the B key asks the mission first, too)
		game.shots.set_off(game.me)
	if game.me.downed and game.me.bleed < 8.0:
		give_up()
