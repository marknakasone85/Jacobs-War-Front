extends Node
## Hold the Line with friends over the home network: one level, one fire team of five, 1 to 5 people, brains for the rest.
## `game.wire` is this node; on your own it's null and nothing here runs.
##
## THE HOST'S computer runs everything: the mission, the brains, physics, who is hit and how badly. A FRIEND'S computer has the same
## place and the same mission script, but the mission doesn't run there: it shows what the host says. Only your own soldier moves,
## looks round and shoots at once on your own computer; the host hears about it 30 times a second.
##   host -> friends   snap    where everybody is, 20 times a second (only those who moved; a lost packet doesn't matter)
##                     shots   who fired and where it went
##                     tell    something happened (always arrives, in order): see TELLS
##   friend -> host    me      where I am and what I'm doing
##                     ask     I fired, I threw, I hold E, F, B... (always arrives, in order): see ASKS. The host checks every one
## Everything that comes in is checked for its size, its types, its numbers and whether this one may do that.
##
## How a mission tells the others something, without knowing about the network (mission_base.gd): shared(), act(), fire(), mover().
## What `did()` hands on is kept in `_history`, so that somebody who comes later gets the same gates open and walls down.
##
## A friend's shot is checked against where everybody stood on the friend's screen at that moment (`back_then`), so what you hit on
## your screen is hit. Where the others are is shown about a tenth of a second late (Clock): that's what makes it smooth.
##
## Later (matches, monsters): a person has a team like everybody else, and nothing here says there can only be five.

const G := preload("res://scripts/line/guns.gd")
const Arms := preload("res://scripts/line/arms.gd")
const Gear := preload("res://scripts/line/gear.gd")
const Car := preload("res://scripts/line/car.gd")
const Truck := preload("res://scripts/line/truck.gd")
const Heli := preload("res://scripts/line/heli.gd")
const Drone := preload("res://scripts/line/drone.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")

const SNAP := 0.05                 # seconds between two pictures of where everybody is
const NEWS := 0.1                  # and between two looks at what the mission says
const REPORT := 1.0 / 30.0         # a friend's own report
const CHUNK := 1100                # bytes: a packet that fits into one network frame
const WAIT := 60.0                 # the host waits so long for slow computers before the ride begins
const BACK := 0.6                  # a friend's shot looks back this far at most
const STEP := 50.0                 # positions in steps of 2 cm
const DOWN := 1
const ADS := 2
const RUN := 4
const AIR := 8
const LOAD := 16
const ASLEEP := 32
const HELP := 64                   # helping somebody up
const HELPED := 128                # somebody is helping them up
const HURT := 256
const SAFE := 512                  # in the Esc menu: nobody can hurt them
const LOW := 1024                  # wants to crouch
const WOKE := 2048                 # nothing was sent about this one for a moment, because nothing changed

const KINDS := ["rocket", "grenade", "shell40"]
const BASE := ["title", "hint", "aim", "aim_name", "progress", "progress_text", "counter", "tasks", "crates", "gates", "animal_state", "animal_name", "animal_kind", "charges",
	"animal_does", "animal_always", "_animal_flies", "auto_runs", "_check", "_phase", "_wave", "_hold"]
const MISSION_MAY := ["fire", "put_animal", "_ammo_box", "carrier", "thing_does", "captive"]
const V3 := TYPE_VECTOR3
const F := TYPE_FLOAT
const I := TYPE_INT
const S := TYPE_STRING
const B := TYPE_BOOL
## What may come from the host, and what's in it.
const TELLS := {"welcome": [TYPE_DICTIONARY], "ride": [], "born": [TYPE_ARRAY], "gone": [I], "who": [I, I, S, TYPE_ARRAY], "down": [I, F], "up": [I], "dead": [I, S, V3, B, I], "moved": [I, V3, F],
	"news": [TYPE_DICTIONARY], "did": [S, S, TYPE_ARRAY], "glass": [I, V3], "boom": [V3, F, F, I, I, B], "fly": [I, I, S, V3, V3, F], "landed": [I], "pack": [I, V3, V3], "pack_gone": [V3], "fire": [V3, F, F],
	"find": [I, S, V3], "found": [I], "got": [S], "refill": [B], "hurt": [V3, F], "armor": [B], "plate": [B], "hit": [B, B], "kill": [I, S, S], "truck": [I], "fell": [I], "drum": [], "helped": [I],
	"radio": [S, S, I, V3, F], "banner": [S, S, B], "tip": [S, S, F], "note": [S], "fade": [F], "shake": [V3, F], "sound": [S, V3, F, F], "sound2": [S, F, F], "movers": [TYPE_ARRAY], "finish": [],
	"sit": [I, I, V3], "mounted": [I], "slide": [V3, V3, F], "mark": [V3, F, F], "seen": [TYPE_ARRAY], "cast": [S, TYPE_DICTIONARY],
	"sfx": [S, V3, F, F], "push": [V3], "coin": [I, S, S], "beast_hit": [I]}
## What a friend may ask for.
const ASKS := {"hello": [TYPE_DICTIONARY], "shot": [I, V3, TYPE_PACKED_VECTOR3_ARRAY, F], "throw": [I, S, V3, V3], "stab": [I], "use": [S, V3], "help": [I], "take": [I], "plant": [V3, V3], "b": [], "f": [],
	"answer": [S], "order": [S, V3, V3, I], "jump": [], "fall": [F], "again": [], "restart": [], "skip": [],
	"choose": [], "off": [], "mark": [V3, F, F], "seen": [TYPE_ARRAY], "wave": [I]}

var game: Node
var host := false
var epoch := 0                     # which level of this evening: a message from the last one is thrown away
var step := 0                      # a friend: the step the host's mission is at
var loud := 0                      # above 0 while the mission talks: its messages and sounds are for everybody
var showing := false               # a friend: what's happening right now came from the host
var curtain := true                # the picture is dark: somebody's computer is still building the level
var live := false                  # the level stands (host), the host has let us in (friend)
var started := false               # the ride has begun
var alike := false                 # what's being built now, every computer builds by itself (_set_up, _ride)
var rode := false                  # the host has run the mission's _ride() (a test that starts in the middle hasn't)

var _friends := {}                 # the host: peer id -> Friend
var _known := {}                   # the host: uid -> what the others know about him
var _history: Array = []           # the host: what has changed in this place
var _sent := {}                    # the host: what the mission last said
var _past := {}                    # the host: uid -> [[when, where, how tall]...], for shots that come a moment later
var _last := {}                    # the host: uid or mover -> [packed, when sent]
var _shot_buf := PackedByteArray()
var _shot_of := [0, 0]
var _next_fly := 1
var _loud_was := 0
var _wait_until := 0.0
var _snap_t := 0.0
var _news_t := 0.0
var _shots_t := 0.0
var _past_t := 0.0
var _guns: Array = G.GUNS.keys()
var _step := STEP

var _clock := Clock.new()          # a friend: what time it is on the host's screen
var _tracks := {}                  # a friend: uid -> Track
var _hello_t := 0.0
var _me_t := 0.0
var _seq := 0                      # a friend: the host has put me somewhere so many times
var _throws := 0
var _heard := 0.0                  # when the last packet came
var _movers := {}                  # name -> node
var _names: Array = []             # the movers in the order of the host's list
var _mover_tracks := {}
var _wanted := {}                  # finds I've asked for
var _falling := {}                 # helicopters on their way down
var _casts := {}                   # name -> who plays in it (cast())
var _cast_said := {}               # the host: what each of them was last doing
var _press_n := 0

var _dark: ColorRect
var _words: Label
var _small: Label
var q := {"jerks": 0, "moves": 0, "snaps": 0, "lost": 0, "holds": 0, "bytes": 0, "refused": 0, "back": 0, "sent": 0, "got": 0, "shot_t": 0.0, "answers": 0, "answer": 0.0}          # how good the picture is (tests)
var _q_prev := {}
var _probe_t := 0.0


## One moment of somebody, and the moments before it.
class Track:
	var a: Array = []              # [t, pos, yaw, pitch, bits, crouch, slot, x, y]

	func add(s: Array) -> void:
		if not a.is_empty():
			var l: Array = a[-1]
			if float(s[0]) <= float(l[0]):
				return
			# he stood still and nothing came: he sets off now, not back then
			if float(s[0]) - float(l[0]) > (0.09 if int(s[4]) & 2048 else 0.3):
				var h: Array = l.duplicate()
				h[0] = float(s[0]) - 0.05
				a.append(h)
		a.append(s)
		while a.size() > 24:
			a.pop_front()

	## Where he was at `t`: [pos, yaw, pitch, bits, crouch, slot, x, y, velocity]
	func at(t: float) -> Array:
		var n := a.size()
		var i := n - 1
		while i > 0 and float(a[i][0]) > t:
			i -= 1
		var p: Array = a[i]
		if i == n - 1 or t <= float(p[0]):
			# past the newest: carry on the way he was going for a moment, then stop
			var v := Vector3.ZERO
			if i > 0:
				v = ((p[1] as Vector3) - (a[i - 1][1] as Vector3)) / maxf(0.01, float(p[0]) - float(a[i - 1][0]))
			var more := clampf(t - float(p[0]), 0.0, 0.1)
			if v.length() > 9.0 or t - float(p[0]) > 0.35:
				v = Vector3.ZERO
			return [(p[1] as Vector3) + v * more, p[2], p[3], p[4], p[5], p[6], p[7], p[8], v]
		var b: Array = a[i + 1]
		var w := maxf(0.001, float(b[0]) - float(p[0]))
		var k := clampf((t - float(p[0])) / w, 0.0, 1.0)
		var from: Vector3 = p[1]
		var to: Vector3 = b[1]
		if from.distance_to(to) > 6.0:          # put somewhere else: don't fly there
			k = 1.0 if k > 0.5 else 0.0
			return [from.lerp(to, k), b[2], b[3], b[4], b[5], b[6], b[7], b[8], Vector3.ZERO]
		return [from.lerp(to, k), lerp_angle(float(p[2]), float(b[2]), k), lerpf(float(p[3]), float(b[3]), k), (b if k > 0.5 else p)[4], lerpf(float(p[5]), float(b[5]), k), (b if k > 0.5 else p)[6],
			lerp_angle(float(p[7]), float(b[7]), k), lerpf(float(p[8]), float(b[8]), k), (to - from) / w]


## What time it is on another computer, as steady as a clock on the wall, a little late on purpose: so late that nearly every
## packet has arrived by then. On good Wi-Fi that's a tenth of a second, at the far end of the house a quarter.
class Clock:
	var off := 0.0                 # my clock minus theirs, from the quickest packets
	var ok := false
	var delay := 0.1
	var t := 0.0                   # the time that's shown
	var _low := [1.0e9, 1.0e9]     # the quickest of the last seconds
	var _high := [0.0, 0.0]        # the latest, compared with those
	var _turn := 0.0

	func heard(now: float, theirs: float) -> void:
		var o := now - theirs
		if not ok:
			ok = true
			off = o
			_low = [o, o]
			t = now - off - delay
		_low[0] = minf(_low[0], o)
		_high[0] = maxf(_high[0], o - minf(_low[0], _low[1]))
		if now > _turn:
			_turn = now + 2.5
			_low = [o, _low[0]]
			_high = [0.0, _high[0]]

	func run(now: float, dt: float) -> float:
		if not ok:
			return 0.0
		off = move_toward(off, minf(_low[0], _low[1]), dt * 0.4)
		delay = move_toward(delay, clampf(0.075 + maxf(_high[0], _high[1]), 0.1, 0.32), dt * 0.06)
		var want := now - off - delay
		if absf(want - t) > 0.6:
			t = want
		else:
			t += dt * clampf(1.0 + (want - t - dt) * 3.0, 0.75, 1.3)
		return t


## The host's notes about one friend.
class Friend:
	var uid := 0
	var ready := false
	var seq := 0
	var acked := 0
	var at := Vector3.INF          # where we have put their soldier
	var clock := Clock.new()
	var track := Track.new()
	var good := []                 # the last place that could be true: [when, where]
	var bad := 0
	var free_until := 0.0          # they've said that they jump somewhere
	var menu := false
	var hold := 0
	var hold_t := 0.0
	var help := 0                  # whom they're helping up now, says their last report
	var helping := 0
	var gear := {}
	var may := {}                  # gun -> how many shots they may fire now
	var may_t := 0.0
	var cool := {}                 # what they asked -> when they may again
	var heard := 0.0


static var evening := 0            # how many levels you've played together since the game was opened


func setup(g: Node) -> void:
	game = g
	evening += 1
	host = Net.is_host()
	epoch = int(Net.battle_cfg.get("epoch", 0))
	process_physics_priority = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.wire = self
	Net.player_left.connect(_left)
	var l := CanvasLayer.new()
	l.layer = 40
	add_child(l)
	_dark = ColorRect.new()
	_dark.color = Color(0.01, 0.015, 0.02)
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_child(_dark)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_dark.add_child(v)
	_words = _label(v, 34, Color(1.0, 0.82, 0.38))
	_small = _label(v, 20, Color(0.86, 0.86, 0.82))


static func _label(v: Control, px: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return l


func _ready() -> void:
	var z: Array = game.level_plan.get("size", [260, 232])
	_step = STEP if maxf(float(z[0]), float(z[1])) < 1200.0 else 20.0
	_wait_until = Net.now + float(Settings.arg("wire-wait", str(WAIT)))
	_heard = Net.now
	print("WIRE %s, level %d, %s" % ["host" if host else "friend", int(game.level_info["n"]), game.difficulty])


func _exit_tree() -> void:
	if Net.wire == self:
		Net.wire = null


# ================================================================ every step
func _process(_dt: float) -> void:
	_dark.visible = curtain
	if curtain:
		_say_who_is_missing()
	if Settings.has_arg("lockstep"):
		_keep_step()
	_press_next()


func _physics_process(dt: float) -> void:
	loud = 0
	mute = 0
	if host:
		_host_step(dt)
	else:
		_friend_step(dt)
	if Settings.has_arg("probe"):
		_probe(dt)


func _host_step(dt: float) -> void:
	if Settings.has_arg("probe"):
		for u in game.fighters:
			if is_instance_valid(u) and u.alive and "guns" in u and u != game.me:
				_look_at_it(u, [u.global_position])
	if not started:
		var missing := _missing()
		if missing.is_empty() or Net.now > _wait_until or Input.is_action_just_pressed("up") and not game.auto:
			_begin_ride()
	if game.hud.menu_up and game.me:
		game.safe_until[game.me.uid] = game.clock + 0.3
	for pid in _friends:
		_care(pid, _friends[pid], dt)
	for g in game.mounts:
		if is_instance_valid(g) and g.who != null and g.who != game.me:
			g.follow()
	_past_t -= dt
	if _past_t <= 0.0 and not _friends.is_empty():
		_past_t = 0.033
		_remember()
	_snap_t -= dt
	if _snap_t <= 0.0:
		_snap_t = maxf(0.0, _snap_t + SNAP)
		_scan()
		_send_snap()
	_news_t -= dt
	if _news_t <= 0.0:
		_news_t = maxf(0.0, _news_t + NEWS)
		_send_news()
		if not _casts.is_empty():
			_send_casts()
	_shots_t -= dt
	if _shots_t <= 0.0 and not _shot_buf.is_empty():
		_shots_t = 0.033
		var b := PackedByteArray([epoch])
		b.append_array(_shot_buf)
		_shot_buf.clear()
		for pid in _ready_ones():
			Net._line_shots.rpc_id(pid, b)
			q["bytes"] += b.size() + 40


func _friend_step(dt: float) -> void:
	if not live:
		_hello_t -= dt
		if _hello_t <= 0.0:
			_hello_t = 1.0
			ask("hello", [{"arms": Arms.mine(), "gear": Gear.mine()}])
		return
	_clock.run(Net.now, dt)
	_me_t -= dt
	if _me_t <= 0.0:
		_me_t = maxf(0.0, _me_t + REPORT)
		_report()
	if game.mission.step > 0:          # (on the way in every computer moves them by itself)
		for nm in _movers:
			if nm != "animal" and is_instance_valid(_movers[nm]):
				show_mover(nm, _movers[nm])
	if not _casts.is_empty():
		_play_casts(dt)
	for g in game.mounts:
		if is_instance_valid(g) and g.who != null and g.who != game.me:
			g.follow()
	if Net.now - _heard > 3.0 and int(Net.now * 2.0) % 12 == 0 and not game.mission.done:
		game.hud.tip("quiet%d" % int(Net.now / 20.0), "Waiting for %s's computer. If this takes long, go closer to the Wi-Fi box." % Net.player_name(1), 4.0)


# ================================================================ the host: who is here
func _ready_ones() -> Array:
	return _friends.keys().filter(func(p): return _friends[p].ready)


func _missing() -> Array:
	return Net.players.keys().filter(func(p): return int(p) != 1 and not (_friends.has(p) and _friends[p].ready))


func _say_who_is_missing() -> void:
	if host:
		var who := _missing().map(func(p): return Net.player_name(int(p)))
		_words.text = "Waiting for %s..." % " and ".join(who) if not who.is_empty() else "Here we go!"
		_small.text = "Their computer is still building the place. Space: start without them, they come in as soon as they can."
	else:
		_words.text = "Getting in..." if not live else "Waiting for the others..."
		_small.text = "%s's game" % Net.player_name(1)


func _begin_ride() -> void:
	started = true
	curtain = false
	tell("ride", [])
	print("WIRE everybody is here: off we go (%d friends)" % _ready_ones().size())
	if game.mission.step == 0:
		_ride_in()


## The way in runs on every computer by itself.
func _ride_in() -> void:
	alike = true
	rode = true
	game.mission._ride()
	alike = false


## A friend's computer has built the level: their soldier is the one they picked, and until now a brain moved him.
func _hello(pid: int, d: Dictionary) -> void:
	if _friends.has(pid):
		return
	var arms = d.get("arms", {})
	var gear = d.get("gear", {})
	var u := _seat(str(Net.players[pid].get("kit", "")))
	var f := Friend.new()
	f.uid = u.uid
	f.gear = Gear.checked(gear if gear is Dictionary else {})
	f.heard = Net.now
	f.at = u.global_position
	_friends[pid] = f
	if u.brain:
		u.brain.recall()
		u.brain._leave_cover()
	u.brain = null
	u.is_player = true
	u.peer = pid
	u.call_sign = Net.player_name(pid)
	_dress(u)
	Arms.put_on(u, Arms.checked(arms if arms is Dictionary else {}))
	Gear.put_on(u, f.gear)
	u.hp = u.max_hp if not u.downed else u.hp
	Net.patience(pid, false)
	_scan()
	_send_news()
	_welcome(pid, u)
	f.ready = true
	f.seq = 1                      # (they have to answer that once they're off the boats)
	tell_to(pid, "moved", [1, u.global_position, 99.0])
	Net.ticks.erase(pid)
	Net.players[pid]["kit"] = u.kit_id
	Net._send_roster()
	print("WIRE %s is here, as the %s (soldier %d)" % [u.call_sign, u.kit_id, u.uid])
	if started:
		_news_for_all("%s is here!" % u.call_sign)


## Guns and pockets as they were before anybody bought anything.
func _dress(u: Node) -> void:
	u.kit = G.KIT[u.kit_id]
	u.guns = []
	for id in u.kit["guns"]:
		u.guns.append(G.state(str(id)))
	u.slot = 0
	u.max_armor = float(u.kit.get("armor", 0.0))
	u.armor = u.max_armor
	u.grenades = int(u.kit.get("grenades", 0))
	u.satchels = int(u.kit.get("satchels", 0))


## The soldier somebody takes over: the one they picked, or any that a brain moves, or a new one at the checkpoint.
func _seat(kit: String) -> Node:
	var free_: Array = game.squad().filter(func(o): return o.peer == 0)
	for u in free_:
		if u.kit_id == kit:
			return u
	if not free_.is_empty():
		return free_[0]
	var u: Node = game.add_fighter(1, kit if kit in Net.KITS else "rifleman", "", game.mission.checkpoint() + Vector3(1.0, 0.2, 1.0), 0.0)
	u.role = u.kit_id
	return u


## Somebody has left: a brain takes over their soldier, in the middle of whatever they were doing.
func _left(pid: int) -> void:
	if not host or not _friends.has(pid):
		return
	var f: Friend = _friends[pid]
	_friends.erase(pid)
	var u: Node = game.by_uid(f.uid)
	print("WIRE somebody has left (soldier %d)" % f.uid)
	if u == null or not is_inside_tree():
		return
	var was: String = u.call_sign
	for g in game.mounts:
		if is_instance_valid(g) and g.who == u:
			g.who = null
	u.peer = 0
	u.is_player = false
	u.call_sign = str(G.call_signs(1, RandomNumberGenerator.new())[0])
	u.role = u.kit_id
	_dress(u)
	if u.has_meta("help"):
		u.set_meta("help", 0.0)
	game.add_brain(u, "squad")
	if not game.mission.done:
		_news_for_all("%s had to go. %s takes over." % [was, u.call_sign])


func _news_for_all(t: String) -> void:
	tell("note", [t])
	game.hud.note(t)
	Sfx.play2d("ui_click", -6.0)


## What somebody needs who comes in now: everybody who's there, everything that has changed, what there is to do.
func _welcome(pid: int, u: Node) -> void:
	var units := []
	for id in _known:
		var o: Node = _known[id]["u"]
		if is_instance_valid(o) and (o.alive or o in game.hulls):
			units.append(_born(o))
	var finds := []
	for o in game.finds.items:
		finds.append([o["id"], o["kind"], o["pos"]])
	var packs := []
	for k in game.shots._packs:
		if is_instance_valid(k["who"]):
			packs.append([k["who"].uid, k["pos"]])
	tell_to(pid, "welcome", [{"rode": rode, "you": u.uid, "clock": game.clock, "step": game.mission.step, "started": started, "ride": game.mission._ride_t, "done": game.mission.done, "units": units, "finds": finds, "packs": packs,
		"history": _history, "news": _sent, "movers": _all_names, "casts": _cast_said}], true)


func _born(u: Node) -> Array:
	return [u.uid, u.kit_id, u.team, u.call_sign, u.peer, u.global_position, u.rotation.y, (u.guns.map(func(s): return str(s["id"])) if "guns" in u else []), u.alive, u.downed, float(u.bleed), str(u.last_how),
		_carrier_of(u), u.seat if "seat" in u else Vector3.ZERO, str(u.get("sort")) if u.get("sort") != null else ""]


## Which of the mission's helicopters, boats or cars somebody rides on (-1: none).
func _carrier_of(u: Node) -> int:
	return game.mission.carriers.find(u.riding) if "riding" in u and u.riding != null else -1


## Every friend's soldier, every step: health, the menu, and what they hold E on.
func _care(_pid: int, f: Friend, dt: float) -> void:
	var u: Node = game.by_uid(f.uid)
	if u == null:
		return
	if f.menu and Net.now - f.heard < 60.0 or Net.now - f.heard > 1.5:          # in the menu, or their Wi-Fi hangs: nobody hurts them
		game.safe_until[u.uid] = maxf(float(game.safe_until.get(u.uid, -1.0)), game.clock + 0.3)
	if u.active() and u.hp < u.max_hp and game.clock - u.last_hit_t > float(game.level_data["heal"]) * (0.65 if int(f.gear.get("firstaid", 0)) > 0 else 1.0):
		u.hp = minf(u.max_hp, u.hp + 22.0 * dt)
	if f.helping != f.help:          # they've let go of E
		var was: Node = game.by_uid(f.helping)
		if was and was.has_meta("help"):
			was.set_meta("help", 0.0)
		f.helping = f.help
	if f.help > 0:
		var o: Node = game.by_uid(f.help)
		if o and o.downed and u.active() and o.global_position.distance_to(u.global_position) < 3.2:
			o.bleed = maxf(o.bleed, 5.0)
			o.set_meta("help", maxf(0.2, float(o.get_meta("help", 0.0))))
			o.set_meta("help_t", game.clock)
			u.helped_t = game.clock
	for g in f.may:
		f.may[g] = minf(_burst(g), float(f.may[g]) + dt * float(G.GUNS[g]["rpm"]) / 60.0 * 1.25)


static func _burst(gun: String) -> float:
	return maxf(3.0, float(G.GUNS[gun]["rpm"]) / 60.0 * 0.5)


# ---------------------------------------------------------------- the host: who counts, who follows whom, who starts again
## Whoever is nearest to where everybody should go: what the mission asks ("are you at the square yet?") is about them.
func lead(aim: Vector3) -> Node:
	var up: Array = game.people().filter(func(u): return u.active())
	if up.is_empty():
		return game.me
	if aim == Vector3.INF:
		return game.me if game.me.active() else up[0]
	var best: Node = up[0]
	for u in up:
		if u.global_position.distance_squared_to(aim) < best.global_position.distance_squared_to(aim):
			best = u
	return best


## The brains share themselves out among the people.
func boss_of(u: Node) -> Node:
	var who: Array = game.people()
	if who.size() < 2:
		return game.me
	var i := 0
	for o in game.fighters:
		if o == u:
			break
		if o.team == 1 and o.alive and not o.is_player:
			i += 1
	var b: Node = who[i % who.size()]
	return b if b.active() or not game.me.active() else game.me


## Does a friend look that way, with nothing between?
func friends_see(p: Vector3) -> bool:
	if not host:
		return false
	for f in _friends.values():
		var u: Node = game.by_uid(f.uid)
		if u == null or not u.active():
			continue
		var to: Vector3 = p - u.eye()
		if to.length() > 130.0 or to.length() > 3.0 and u.look().dot(to.normalized()) < 0.5:
			continue
		if game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(u.eye(), p, 1)).is_empty():
			return true
	return false


func _anybody_up() -> bool:
	return game.fighters.any(func(o): return o.team == 1 and o.active())


func on_down(_u: Node) -> void:
	if host and not _anybody_up():          # nobody left who could come
		for o in game.people():
			o.bleed = minf(o.bleed, 6.0)


## Every step: whoever has waited too long starts again near the others; when everybody is down, everybody does, at the checkpoint.
func fallen() -> void:
	var up := _anybody_up()
	for u in game.people():
		if u.downed and u.bleed <= 0.0:
			if up:
				game.mission.back_alone(u)
			else:
				_everybody_again()
				return


func _everybody_again() -> void:
	game.mission.give_up(true)
	print("WIRE everybody was down: from the checkpoint again")


## Space while you're down.
func come_back(u: Node) -> void:
	if not host:
		ask("again", [])
	elif u.downed:
		if _anybody_up():
			game.mission.back_alone(u)
		else:
			_everybody_again()


## The Esc menu: back to the last checkpoint, only you.
func restart() -> void:
	if not host:
		ask("restart", [])
	else:
		_restart(game.me)


func _restart(u: Node) -> void:
	if u.downed:
		u.get_up(1.0)
	u.hp = u.max_hp
	game.mission.refill(u)
	if u == game.me:
		game.off_mount()
		game.hud.fade()
	u.global_position = game.mission.quiet_spot(game.mission.checkpoint()) + Vector3(0, 0.25, 0)
	u.velocity = Vector3.ZERO
	game.safe_until[u.uid] = game.clock + 4.5


# ================================================================ the host: telling the others
func tell(what: String, args: Array, but := 0) -> void:
	if not host:
		return
	for pid in _ready_ones():
		if pid != but:
			tell_to(pid, what, args)


func tell_to(pid: int, what: String, args: Array, early := false) -> void:
	if not host or pid <= 1 or not _friends.has(pid) or not _friends[pid].ready and not early:
		return
	Net._line_tell.rpc_id(pid, epoch, what, args)
	if Settings.has_arg("probe"):
		q["bytes"] += var_to_bytes(args).size() + 60


## Something of the place has changed. It's kept, for whoever comes in later.
func did(part: String, what: String, args: Array, keep := true) -> void:
	if not host or not live or alike or mute > 0:          # (what's there from the start, every computer builds by itself)
		return
	if keep:
		_history.append([part, what, args])
	tell("did", [part, what, args])


func tip_for(id: int, key: String, text: String, secs: float) -> void:
	var u: Node = game.by_uid(id)
	if host and u and u.is_player:
		tell_to(u.peer, "tip", [key, text, secs])


## The mission says or plays something. true: it was only for one friend (who pressed the key), don't show it here.
func pass_on(what: String, args: Array) -> bool:
	if not host or loud <= 0 or mute > 0:
		return false
	var u = game.mission.user
	if what in ["note", "tip", "sound2"] and is_instance_valid(u):
		if u == game.me:
			return false
		tell_to(u.peer, what, args)
		return true
	tell(what, args)
	return false


## A bullet of anybody's here: 9 bytes.
func shot(who: Node, gun: String, end: Vector3, struck: int) -> void:
	if _friends.is_empty():
		return
	var now := [int(who.uid), Engine.get_physics_frames()]
	var b := PackedByteArray()
	b.resize(9)
	b.encode_u16(0, int(who.uid) & 0xFFFF)
	b[2] = (maxi(0, _guns.find(gun)) & 31) | (struck & 3) << 5 | (0 if now == _shot_of else 128)
	_put_pos(b, 3, end)
	_shot_of = now
	_shot_buf.append_array(b)


func _put_pos(b: PackedByteArray, i: int, p: Vector3) -> void:
	for k in 3:
		b.encode_s16(i + k * 2, clampi(roundi(p[k] * _step), -32767, 32767))


func _get_pos(b: PackedByteArray, i: int) -> Vector3:
	return Vector3(b.decode_s16(i), b.decode_s16(i + 2), b.decode_s16(i + 4)) / _step


## Something was thrown or launched (shots.gd). The host's is real; a friend's own is only shown there, and the host is asked.
func thrown(f: Dictionary) -> void:
	if host:
		f["id"] = _next_fly
		_next_fly += 1
		tell("fly", [f["id"], int(f["who"].uid), str(f["kind"]), f["from"], f["vel"], float(f["t"])])
		return
	_throws += 1
	f["id"] = -(int(game.me.uid) * 1000 + _throws % 1000)
	f["show"] = true
	ask("throw", [f["id"], str(f["kind"]), f["from"], f["vel"]])


func landed(f: Dictionary) -> void:
	if host and f.has("id"):
		tell("landed", [int(f["id"])])


## An explosion. A friend's computer only shows the host's.
func boom(p: Vector3, dmg: float, r: float, who: Node, team: int, big: bool) -> bool:
	if not host:
		return showing
	tell("boom", [p, dmg, r, int(who.uid) if who else 0, team, big])
	_history.append(["level", "blast", [p, r * 0.62, dmg]])
	_loud_was = loud
	loud = 0                       # its noise comes with it
	_hush = true
	return true


func boom_over() -> void:
	loud = _loud_was
	_hush = false


var _hush := false
var mute := 0                      # what runs now runs on every computer by itself: nothing is passed on (mission_base.all_do)

## The ground shakes for everybody (an explosion says so by itself).
func shook(p: Vector3, r: float) -> void:
	if host and not _hush and mute == 0:
		tell("shake", [p, float(r)])


func glass(body: Object, p: Vector3) -> void:
	if live and body.has_meta("house"):
		_history.append(["glass", str(body.get_meta("house")), [p]])
		tell("glass", [int(body.get_meta("house")), p])


func planted(pack: Dictionary, n: Vector3) -> void:
	tell("pack", [int(pack["who"].uid), (pack["pos"] as Vector3), n])


func moves(nm: String) -> bool:
	return _movers.has(nm)


var _named := -1
var _all_names: Array = []

func mover(nm: String, n: Node3D) -> void:
	_movers[nm] = n
	_named = -1
	if not host:
		_mover_tracks[nm] = Track.new()


func hurt(u: Node, from: Vector3, dmg: float) -> void:
	tell_to(u.peer, "hurt", [from, dmg])


func tell_news() -> void:
	if host:
		_send_news()


## The mission has just put a friend somewhere: tell them now, before anything else happens to them there.
func put(u: Node) -> void:
	if host and _friends.has(u.peer):
		_scan()
		_move_friend(u, _friends[u.peer])


func finish() -> void:
	tell("finish", [])


func note_for(id: int, text: String) -> void:
	var u: Node = game.by_uid(id)
	if host and u and u.is_player:
		tell_to(u.peer, "note", [text])


## Does another computer decide what happens to this one? (On the host: a friend's soldier. On a friend's: everybody but you.)
func not_mine(u: Node) -> bool:
	return u.peer > 1 if host else u != game.me


## A pigeon, a drone or a sensor has found enemies: red marks for everybody.
func marked(p: Vector3, r: float, secs: float) -> void:
	if host:
		tell("mark", [p, r, float(secs)])
	elif not showing:
		ask("mark", [p, r, float(secs)])


func sensed(who: Array) -> void:
	if host:
		tell("seen", [who.slice(0, 40)])
	else:
		ask("seen", [who.slice(0, 40)])


## Dots on this computer's map.
func _dots(who: Array) -> void:
	for id in who:
		var u: Node = game.by_uid(id) if id is int else null
		if u and u.team == 0 and u.alive:
			game.hud.map.seen[id] = {"who": u, "pos": u.global_position, "t": game.clock - 0.8, "car": false}


## A friend takes hold of a gun that's fixed to the ground.
func lend(m: Node, u: Node) -> void:
	if m.who == null:
		m.who = u
		tell_to(u.peer, "mounted", [int(m.id)])


# ---------------------------------------------------------------- a troop, an army, a creature: things with a life of their own
## `of` moves and animates some figures: on the host by itself, on a friend's computer only as the host says. It has
##   cast() -> [[node, what it's doing (the dictionary for its model)]...], always in the same order (a node may be null)
##   play(i, doing, dt)        a friend's computer: animate number i
## Call this once on every computer (in _set_up, or where it's made in something that runs everywhere).
func cast(nm: String, of: Object) -> void:
	_casts[nm] = of


func _send_casts() -> void:
	for nm in _casts:
		var of = _casts[nm]
		if not is_instance_valid(of):
			continue
		var list: Array = of.cast()
		var news := {}
		for i in list.size():
			var said: Array = _cast_said.get(nm, [])
			while said.size() <= i:
				said.append({})
			_cast_said[nm] = said
			var now := {}
			for k in list[i][1]:
				var v = list[i][1][k]
				now[k] = snappedf(v, 0.05) if v is float else (v.snappedf(0.05) if v is Vector3 else v)
			now["_there"] = is_instance_valid(list[i][0]) and list[i][0].visible
			var fresh := {}
			for k in now:
				if not said[i].has(k) or typeof(said[i][k]) != typeof(now[k]) or said[i][k] != now[k]:
					fresh[k] = now[k]
			for k in said[i]:
				if not now.has(k):
					fresh[k] = null
			if not fresh.is_empty() and plain(fresh):
				said[i] = now
				news[i] = fresh
		if not news.is_empty():
			tell("cast", [nm, news])


## What each of them does, on a friend's computer.
var _roles := {}

func _hear_cast(nm: String, news: Dictionary) -> void:
	if not _casts.has(nm):
		return
	var all: Dictionary = _roles.get(nm, {})
	for i in news:
		if not i is int or not news[i] is Dictionary or i < 0 or i > 200:
			continue
		if not all.has(i):
			all[i] = {}
		for k in news[i]:
			if news[i][k] == null:
				all[i].erase(k)
			else:
				all[i][k] = news[i][k]
	_roles[nm] = all


func _play_casts(dt: float) -> void:
	for nm in _casts:
		var of = _casts[nm]
		if not is_instance_valid(of):
			continue
		var list: Array = of.cast()
		var all: Dictionary = _roles.get(nm, {})
		for i in list.size():
			var n = list[i][0]
			if not is_instance_valid(n):
				continue
			var doing: Dictionary = all.get(i, {})
			n.visible = doing.get("_there", true) == true
			var key := "%s.%d" % [nm, i]
			if not _mover_tracks.has(key):
				_mover_tracks[key] = Track.new()
			var sp := show_mover(key, n)
			if of.has_method("play_one"):
				of.play_one(i, doing, dt)
			else:
				of.play(i, doing, dt, sp)


# ---------------------------------------------------------------- the host: what everybody needs to see
## Who has come, gone, fallen, got up, or changed hands since the last look.
func _scan() -> void:
	var here := {}
	for u in game.fighters + game.hulls:
		if is_instance_valid(u) and not u.is_queued_for_deletion() and not "by_itself" in u:          # (a monster is there on every computer: beast.gd)
			here[u.uid] = u
	for id in here:
		var u: Node = here[id]
		if not _known.has(id):
			_known[id] = {"u": u, "alive": u.alive, "downed": u.downed, "peer": u.peer, "sign": u.call_sign, "slots": _slots(u), "on": _carrier_of(u)}
			tell("born", [_born(u)])
			continue
		var k: Dictionary = _known[id]
		if k["alive"] and not u.alive:
			died(u)
		elif k["downed"] != u.downed:
			k["downed"] = u.downed
			tell("down" if u.downed else "up", [id, float(u.bleed)] if u.downed else [id])
		if k["peer"] != u.peer or k["sign"] != u.call_sign or k["slots"] != _slots(u):
			k["peer"] = u.peer
			k["sign"] = u.call_sign
			k["slots"] = _slots(u)
			tell("who", [id, int(u.peer), str(u.call_sign), k["slots"]])
		if k["on"] != _carrier_of(u):
			k["on"] = _carrier_of(u)
			tell("sit", [id, k["on"], u.seat])
	for id in _known.keys():
		if not here.has(id):
			var was: bool = _known[id]["alive"]
			_known.erase(id)
			_last.erase(id)
			_past.erase(id)
			if was:                # (the dead lie where they are, and every computer clears up by itself)
				tell("gone", [id])


## Somebody has just fallen (game.gd on_dead).
func died(u: Node) -> void:
	if not host or not _known.has(u.uid) or not _known[u.uid]["alive"]:
		return
	_known[u.uid]["alive"] = false
	tell("dead", [u.uid, str(u.last_how), u.last_push, bool(u.last_blown), int(u.last_shooter)])


static func _slots(u: Node) -> Array:
	return u.guns.map(func(s): return str(s["id"])) if "guns" in u else []


func _bits(u: Node) -> int:
	var b := 0
	if u.downed:
		b |= DOWN
	if u.has_method("take_hit") and "guns" in u:
		if u.ads > 0.5:
			b |= ADS
		if u.sprinting:
			b |= RUN
		if not u.on_ground() and u.riding == null:
			b |= AIR
		if float(u.gun()["reload"]) > 0.0:
			b |= LOAD
		if u.brain and u.team == 0 and not u.brain.awake:
			b |= ASLEEP
		if game.clock - u.helped_t < 0.3:
			b |= HELP
		if u.downed and (game.clock - float(u.get_meta("help_t", -9.0)) < 0.4 or float(u.get_meta("help", 0.0)) > 0.0):
			b |= HELPED
	if game.clock - u.last_hit_t < 0.12:
		b |= HURT
	return b


## One soldier: 16 bytes. Something with wheels or a rotor: 21.
func _record(u: Node) -> PackedByteArray:
	var foot := "guns" in u
	var b := PackedByteArray()
	b.resize(16 if foot else 21)
	b.encode_u16(0, int(u.uid) & 0xFFFF)
	b[2] = 0 if foot else 1
	b.encode_u16(3, _bits(u))
	_put_pos(b, 5, u.global_position)
	b.encode_u16(11, _turn16(float(u.ctl["yaw"]) if foot else u.rotation.y))
	if foot:
		b.encode_s8(13, roundi(float(u.ctl["pitch"]) / 1.6 * 127.0))
		b[14] = roundi(clampf(u.crouch, 0.0, 1.0) * 15.0) | (int(u.slot) & 7) << 4
		b[15] = clampi(ceili(float(u.bleed) * 5.0), 0, 255) if u.downed else clampi(ceili(u.hp / maxf(1.0, u.max_hp) * 255.0), 0, 255)
	else:
		b.encode_s8(13, clampi(roundi(u.rotation.x / 0.6 * 127.0), -127, 127))
		b.encode_u16(14, _turn16(u._yaw))
		b.encode_s8(16, clampi(roundi(u._pitch / 1.6 * 127.0), -127, 127))
		b[17] = clampi(int(u.get("cargo") if u.get("cargo") != null else 0), 0, 255)
		b[18] = clampi(ceili(u.hp / maxf(1.0, u.max_hp) * 255.0), 0, 255)
		b.encode_s8(19, clampi(roundi(u.speed * 8.0), -127, 127))
		b.encode_s8(20, clampi(roundi(u.rotation.z / 0.6 * 127.0), -127, 127))
	return b


static func _turn16(a: float) -> int:
	return posmod(roundi(a / TAU * 65536.0), 65536)


static func _turn_of(v: int) -> float:
	return wrapf(v / 65536.0 * TAU, -PI, PI)


func _send_snap() -> void:
	var to := _ready_ones()
	if to.is_empty():
		return
	var parts: Array = []
	var counts := []
	var cur := PackedByteArray()          # (a packed array inside a list can't be added to in place)
	var cn := 0
	for id in _known:
		var u: Node = _known[id]["u"]
		if not is_instance_valid(u) or not u.alive:
			continue
		var r := _record(u)
		var l: Array = _last.get(id, [PackedByteArray(), -9.0])
		if r == l[0] and Net.now - float(l[1]) < 0.5:
			continue
		_last[id] = [r.duplicate(), Net.now]
		if Net.now - float(l[1]) > SNAP * 1.6:
			r.encode_u16(3, r.decode_u16(3) | WOKE)
		if cur.size() + r.size() > CHUNK or cn >= 250:
			parts.append(cur)
			counts.append(cn)
			cur = PackedByteArray()
			cn = 0
		cur.append_array(r)
		cn += 1
	parts.append(cur)
	counts.append(cn)
	var mv := PackedByteArray()
	var mn := 0
	var i := 0
	var all := _movers.duplicate()          # what the mission moves, and everybody in a cast
	for nm in _casts:
		if is_instance_valid(_casts[nm]):
			var list: Array = _casts[nm].cast()
			for k in list.size():
				all["%s.%d" % [nm, k]] = list[k][0] if is_instance_valid(list[k][0]) else null
	if all.size() != _named:
		_named = all.size()
		_all_names = all.keys()
		tell("movers", [_all_names])
	for nm in all:
		var n = all[nm]
		i += 1
		if not is_instance_valid(n) or mn >= 45:
			continue
		var r := PackedByteArray()
		r.resize(19)
		r[0] = i - 1
		for k in 3:
			r.encode_float(1 + k * 4, n.global_position[k])
		r.encode_u16(13, _turn16(n.global_rotation.y))
		r.encode_u16(15, _turn16(n.global_rotation.x))
		r.encode_u16(17, _turn16(n.global_rotation.z))
		var l: Array = _last.get(nm, [PackedByteArray(), -9.0])
		if r == l[0] and Net.now - float(l[1]) < 0.5:
			continue
		_last[nm] = [r, Net.now]
		mv.append_array(r)
		mn += 1
	if mv.size() > 0 and cur.size() + mv.size() > CHUNK:
		parts.append(PackedByteArray())
		counts.append(0)
	for pid in to:
		var f: Friend = _friends[pid]
		var u: Node = game.by_uid(f.uid)
		for k in parts.size():
			var last: bool = k == parts.size() - 1
			var b := PackedByteArray()
			b.resize(20)
			b[0] = epoch
			b[1] = (1 if game.playing else 0) | (2 if last else 0)
			b.encode_float(2, Net.now)
			b.encode_float(6, game.clock)
			b.encode_u16(10, clampi(ceili(u.hp * 10.0), 0, 65535) if u else 0)
			b.encode_u16(12, clampi(ceili(u.armor * 10.0), 0, 65535) if u else 0)
			b.encode_u16(14, clampi(ceili(u.bleed * 100.0), 0, 65535) if u and u.downed else 0)
			b.encode_u16(16, clampi(ceili(u.max_armor * 10.0), 0, 65535) if u else 0)
			b[18] = counts[k]
			b[19] = mn if last else 0
			b.append_array(parts[k])
			if last:
				b.append_array(mv)
			Net._line_snap.rpc_id(pid, b)
			q["bytes"] += b.size() + 40


## What the mission says, only what has changed.
func _send_news() -> void:
	var m: Node = game.mission
	var d := {}
	_fresh(d, "step", m.step)
	for nm in BASE + m.shared():
		var v = _look_up(m, nm)
		match typeof(v):
			TYPE_FLOAT:
				v = snappedf(v, 0.02)
			TYPE_VECTOR3:
				if v != Vector3.INF:
					v = (v as Vector3).snappedf(0.1)
		_fresh(d, nm, v)
	_fresh(d, "strikes", m.strikes.map(func(s): return [s["pos"], float(s["r"]), float(s["all"])]))
	_fresh(d, "uses", game.uses.map(_plain_use))
	var sent := {}
	for t in game.orders.active:
		var a: Dictionary = game.orders.active[t]
		sent[t] = {"pos": a["pos"], "set": a["set"], "name": a["name"], "with": a["with"], "t": 0.0}
	_fresh(d, "orders", sent)
	_fresh(d, "offers", m.carriers.map(func(c): return str(c.offer) if is_instance_valid(c) else ""))
	var hands := {}
	for g in game.mounts:
		if is_instance_valid(g) and is_instance_valid(g.who):
			hands[g.id] = int(g.who.uid)
	_fresh(d, "hands", hands)
	if not d.is_empty():
		tell("news", [d])


## "troop.friends": what the mission calls troop has a variable called friends.
static func _look_up(m: Node, nm: String) -> Variant:
	if not "." in nm:
		return m.get(nm)
	var o = m.get(nm.get_slice(".", 0))
	return o.get(nm.get_slice(".", 1)) if is_instance_valid(o) else null


func _fresh(d: Dictionary, nm: String, v: Variant) -> void:
	if _sent.has(nm) and typeof(_sent[nm]) == typeof(v) and _sent[nm] == v:
		return
	_sent[nm] = v.duplicate(true) if v is Array or v is Dictionary else v
	d[nm] = v


static func _plain_use(u: Dictionary) -> Dictionary:
	var o := {}
	for k in ["id", "pos", "text", "mark", "job", "pack"]:
		if u.has(k):
			o[k] = u[k]
	o["r"] = float(u["r"])
	o["secs"] = float(u["secs"])
	return o


# ---------------------------------------------------------------- the host: where everybody was a moment ago
func _remember() -> void:
	for u in game.fighters:
		if u.team == 1 or not u.alive or not "guns" in u:
			continue
		if not _past.has(u.uid):
			_past[u.uid] = []
		var a: Array = _past[u.uid]
		a.append([Net.now, u.global_position, 0.8 if u.downed else lerpf(1.8, 1.2, u.crouch)])
		while a.size() > 26:
			a.pop_front()


## Who a friend's bullet met, with everybody where they stood on the friend's screen at the moment `t`.
func back_then(who: Node, from: Vector3, dir: Vector3, t: float) -> Dictionary:
	var best := {}
	var bd := 300.0
	for u in game.fighters:
		if u.team == who.team or not u.alive or not "guns" in u:
			continue
		var p: Vector3 = u.global_position
		var h := 0.8 if u.downed else lerpf(1.8, 1.2, u.crouch)
		var a: Array = _past.get(u.uid, [])
		for i in range(a.size() - 1, -1, -1):
			if float(a[i][0]) <= t:
				if i < a.size() - 1:
					p = (a[i][1] as Vector3).lerp(a[i + 1][1], clampf((t - float(a[i][0])) / maxf(0.001, float(a[i + 1][0]) - float(a[i][0])), 0.0, 1.0))
				h = float(a[i][2])
				break
			p = a[i][1]
		var c := p + Vector3(0, h * 0.5, 0)
		var along := (c - from).dot(dir)
		if along < -1.0 or along > bd + 1.0 or (from + dir * along).distance_to(c) > h * 0.5 + 0.3:
			continue
		var d := _meets(from, dir, p, h)
		if d >= 0.0 and d < bd:
			bd = d
			best = {"who": u, "d": d, "seen": from + dir * d, "at": from + dir * d + (u.global_position - p)}
	return best


## How far along the line a standing capsule is met, -1 = not at all. A hand's breadth is on the friend's side.
static func _meets(from: Vector3, dir: Vector3, feet: Vector3, h: float) -> float:
	const R := 0.39
	var to := from + dir * 300.0
	var best := 1.0e9
	var mid := feet + Vector3(0, h * 0.5, 0)
	var c := Geometry3D.segment_intersects_cylinder(from - mid, to - mid, maxf(0.05, h - R * 2.0), R)
	if not c.is_empty():
		best = (from - mid).distance_to(c[0])
	for y: float in [R, h - R]:
		var s := Geometry3D.segment_intersects_sphere(from, to, feet + Vector3(0, y, 0), R)
		if not s.is_empty():
			best = minf(best, from.distance_to(s[0]))
	return best if best < 1.0e8 else -1.0


# ================================================================ the host: what friends say
func got_me(pid: int, b: PackedByteArray) -> void:
	var f: Friend = _friends.get(pid)
	if not host or f == null or not f.ready or b.size() != 33 or b[0] != epoch:
		return
	var t := b.decode_float(2)
	var p := Vector3(b.decode_float(6), b.decode_float(10), b.decode_float(14))
	if not is_finite(t) or not p.is_finite():
		return
	f.heard = Net.now
	var bits := b.decode_u16(18)
	f.menu = bits & SAFE != 0
	f.hold = b.decode_u16(26)
	f.hold_t = b.decode_u16(28) / 100.0
	f.help = b.decode_u16(30)
	f.clock.heard(Net.now, t)
	f.acked = b[1]
	if f.acked != f.seq:            # we have put them somewhere else, and they don't know yet
		return
	if not f.good.is_empty() and Net.now > f.free_until:
		var gap := maxf(REPORT, t - float(f.good[0]))
		if p.distance_to(f.good[1]) > 2.0 + 15.0 * gap:          # nobody runs that fast
			f.bad += 1
			if f.bad > 12:
				f.bad = 0
				var u: Node = game.by_uid(f.uid)
				if u:
					q["back"] += 1
					_move_friend(u, f)
			return
	f.bad = 0
	f.good = [t, p]
	f.track.add([t, p, _turn_of(b.decode_u16(20)), b.decode_s8(22) / 127.0 * 1.6, bits, b[23] / 15.0, b[24], 0.0, 0.0])


## A friend's soldier on the host's computer.
func _steer_friend(u: Node, f: Friend, dt: float) -> void:
	f.clock.run(Net.now, dt)
	if u.riding and is_instance_valid(u.riding):          # he sits on something, and that's where he is
		if not f.track.a.is_empty():
			_pose(u, f.track.at(f.clock.t), dt)
		_sits(u)
		f.at = u.global_position
		if u.downed:
			u.bleed -= dt
		u._animate(dt)
		return
	if f.at != Vector3.INF and u.global_position.distance_to(f.at) > 0.06:          # the mission (or a checkpoint) has put him somewhere
		_move_friend(u, f)
	if not f.track.a.is_empty() and f.acked == f.seq:
		var s: Array = f.track.at(f.clock.t)
		_pose(u, s, dt)
		u.global_position = s[0]
	else:
		u.velocity = Vector3.ZERO
		u.speed = 0.0
	f.at = u.global_position
	if u.downed:
		u.bleed -= dt
		u.speed = 0.0
	if game.clock - float(u.get_meta("help_t", game.clock)) > 0.6 and not game.fighters.any(func(o): return o.brain and o.brain.helping == u):
		u.set_meta("help", 0.0)
	u._footsteps(dt, u.grounded)
	u._animate(dt)


func _move_friend(u: Node, f: Friend) -> void:
	if int(_sent.get("step", 0)) != game.mission.step:          # first that the boats have landed, then where
		_send_news()
	if _known.has(u.uid) and _known[u.uid]["on"] != _carrier_of(u):          # and first that he has got off
		_scan()
	for m in game.mounts:
		if is_instance_valid(m) and m.who == u:
			m.who = null
	f.seq = f.seq % 255 + 1
	f.at = u.global_position
	f.track.a.clear()
	f.good = []
	var turn := float(u.get_meta("turn", 99.0))
	u.remove_meta("turn")
	tell_to(u.peer, "moved", [f.seq, u.global_position, turn])


## On the skids, in the boat: with it, low, turned the way they look.
static func _sits(u: Node) -> void:
	u.global_position = u.riding.to_global(u.seat)
	u.velocity = Vector3.ZERO
	u.speed = 0.0
	u.sprinting = false
	u.crouch = 1.0
	u.rotation.y = float(u.ctl["yaw"])


## The same for everybody another computer moves: how they stand, look and hold their gun.
func _pose(u: Node, s: Array, dt: float) -> void:
	var bits := int(s[3])
	u.velocity = s[8]
	u.speed = Vector2(s[8].x, s[8].z).length()
	u.rotation.y = float(s[1])
	u.ctl["yaw"] = float(s[1])
	u.ctl["pitch"] = float(s[2])
	u.ctl["ads"] = bits & ADS != 0
	u.ctl["crouch"] = bits & LOW != 0
	u.sprinting = bits & RUN != 0
	u.grounded = bits & AIR == 0
	u.crouch = float(s[4]) if not u.downed else 1.0
	u.ads = move_toward(u.ads, 1.0 if bits & ADS else 0.0, dt / 0.18)
	u.fired_t = maxf(0.0, u.fired_t - dt)
	u.suppressed = maxf(0.0, u.suppressed - dt * 0.55)
	u.slot = clampi(int(s[5]), 0, u.guns.size() - 1)
	var h := 0.8 if u.downed else lerpf(u.TALL, u.LOW, u.crouch)
	if absf(u._cap.height - h) > 0.02:
		u._cap.height = h
		u._cs.position.y = h * 0.5
	var g: Dictionary = u.guns[u.slot]
	if bits & LOAD:
		if float(g["reload"]) <= 0.0:
			g["reload"] = float(g["g"]["reload"])
			game.bank.play("reload/shotgun" if str(g["id"]) == "shotgun" else "reload/rifle", u.global_position)
		else:
			g["reload"] = maxf(0.02, float(g["reload"]) - dt)
	else:
		g["reload"] = 0.0
	if bits & HELP:
		u.helped_t = game.clock
	if bits & HURT:
		u.last_hit_t = game.clock


## fighter.gd and car.gd ask every step: is somebody else moving this one? Then it's done here.
func steer(u: Node, dt: float) -> bool:
	if host:
		if u.peer <= 1:
			return false
		var f: Friend = _friends.get(u.peer)
		if f == null:
			return false
		_steer_friend(u, f, dt)
		return true
	if not u.copy:
		return false
	_steer_copy(u, dt)
	return true


func held(id: String) -> float:
	var t := 0.0
	for f in _friends.values():
		if f.hold == _short(id):
			t = maxf(t, f.hold_t)
	return t


static func _short(id: String) -> int:
	return (hash(id) & 0x7FFF) + 1


## Not so fast: true if they may do this now.
func _may(f: Friend, what: String, every: float) -> bool:
	if Net.now < float(f.cool.get(what, -1.0)):
		q["refused"] += 1
		return false
	f.cool[what] = Net.now + every
	return true


func got_ask(pid: int, e: int, what: String, args: Array) -> void:
	if not host or e != epoch or not live or not ASKS.has(what) or not fits(args, ASKS[what]):
		return
	if what == "hello":
		_hello(pid, args[0])
		return
	var f: Friend = _friends.get(pid)
	if f == null:
		return
	var u: Node = game.by_uid(f.uid)
	if u == null:
		return
	var m: Node = game.mission
	match what:
		"skip":
			if m.step == 0 and started:
				m.skip()
			elif m.has_method("skip_film"):
				m.skip_film()
			return
		"again":
			if _may(f, what, 0.5):
				come_back(u)
			return
		"restart":
			if _may(f, what, 2.0) and m.step > 0:
				_restart(u)
			return
		"jump":
			if _may(f, what, 0.8):
				f.free_until = Net.now + 1.5
			return
	if not u.active() or m.step == 0 or m.done:
		return
	match what:
		"shot":
			_their_shot(u, f, args[0], args[1], args[2], args[3])
		"throw":
			_their_throw(u, f, args[0], args[1], args[2], args[3])
		"stab":
			var v: Node = game.by_uid(args[0])
			if _may(f, what, float(G.KNIFE["every"]) * 0.8) and v and v.team != u.team and v.active() and "guns" in v and v.global_position.distance_to(u.global_position) < float(G.KNIFE["reach"]) + 1.2:
				var quiet: bool = game.quiet_on(v, u)
				if quiet and v.brain:
					v.brain.awake = true
				v.take_hit(9999.0 if quiet else float(G.KNIFE["dmg"]), u.global_position, u.uid, v.chest(), "knife")
		"use":
			for x in game.uses.duplicate():
				if str(x["id"]) == args[0] and (x["pos"] as Vector3).distance_to(args[1]) < 0.6 and (x["pos"] as Vector3).distance_to(u.global_position + Vector3(0, 0.8, 0)) < float(x["r"]) + 1.5:
					m.on_use(x, u)
					break
		"help":
			var v: Node = game.by_uid(args[0])
			if v and v.downed and v.alive and v.team == u.team and v.global_position.distance_to(u.global_position) < 3.4 and _may(f, what, 0.8):
				v.get_up()
				tell_to(pid, "helped", [v.uid])
				game.calls.on_revived(u, v)
		"take":
			for o in game.finds.items.duplicate():
				if int(o["id"]) == args[0] and Vector2(o["pos"].x - u.global_position.x, o["pos"].z - u.global_position.z).length() < 3.0:
					game.finds.gone(args[0])
					tell("found", [args[0]])
					if str(o["kind"]) in ["banana", "leaf"]:          # (those are everybody's)
						m.user = u
						loud += 1
						game.finds._take(str(o["kind"]))
						loud -= 1
						m.user = null
					else:
						tell_to(pid, "got", [str(o["kind"])])
					if str(o["kind"]) == "armor":
						u.armor = minf(u.max_armor, u.armor + 45.0)
		"plant":
			if _may(f, what, 0.6) and (args[0] as Vector3).distance_to(u.global_position) < 4.5 and game.shots.packs_of(u).size() < 8:
				game.shots.plant(u, args[0], (args[1] as Vector3).normalized() if (args[1] as Vector3).length() > 0.1 else Vector3.UP)
		"b":
			if _may(f, what, 0.3) and not m.blow_gate(u):
				game.shots.set_off(u)
		"f":
			if _may(f, what, 0.3):
				m.on_animal_key(u)
		"answer":
			if _may(f, what, 0.5) and args[0] in ["help", "attack", "hold", "medic"]:
				game.calls.answer(args[0], u)
		"order":
			if _may(f, what, 0.4):
				_their_order(u, args[0], args[1], args[2], args[3])
		"fall":
			u.take_hit(clampf(args[0], 0.0, 200.0), u.global_position, 0, u.chest(), "fall")
		"choose":
			if _may(f, what, 0.5) and u.riding and is_instance_valid(u.riding):
				u.riding.choose()
		"off":
			for g in game.mounts:
				if is_instance_valid(g) and g.who == u:
					g.who = null
		"wave":
			if m.has_method("wave_met"):
				m.wave_met(u, args[0])
		"mark":
			if _may(f, what, 0.8) and args[1] <= 60.0 and args[2] <= 20.0:
				game.mark_enemies(args[0], args[1], args[2])
		"seen":
			if _may(f, what, 1.0):
				_dots(args[0])
				tell("seen", [args[0]], pid)


## They have fired. The gun must be one they carry, not faster than it can, and from about where they stand.
func _their_shot(u: Node, f: Friend, slot: int, from: Vector3, dirs: PackedVector3Array, t: float) -> void:
	var mount: Node = null
	if slot < 0:                   # a gun that's fixed to the ground
		for m in game.mounts:
			if is_instance_valid(m) and m.id == -slot and m.who == u:
				mount = m
		if mount == null or from.distance_to(mount.eye()) > 2.5:
			q["refused"] += 1
			return
	elif slot >= u.guns.size() or dirs.is_empty() or from.distance_to(u.eye()) > (4.0 if u.riding == null else 14.0):
		q["refused"] += 1
		return
	var s: Dictionary = u.guns[slot] if mount == null else mount.state
	var g: Dictionary = s["g"]
	if g.has("projectile") or dirs.size() > int(g.get("pellets", 1)) or not _bullets_left(f, str(s["id"])):
		q["refused"] += 1
		return
	for i in dirs.size():
		if not dirs[i].is_finite() or dirs[i].length() < 0.5:
			return
		dirs[i] = dirs[i].normalized()
	if mount:
		game.shots.fire_for(u, s, from, dirs, clampf(t, Net.now - BACK, Net.now), mount.muzzle())
		return
	u.slot = slot
	# they're a step further than we know, perhaps just round a corner; more than that, and there must not be a wall between
	if from.distance_to(u.eye()) > 2.2 and u.riding == null and not game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(u.eye(), from, 1)).is_empty():
		from = u.eye()
	game.shots.fire_for(u, s, from, dirs, clampf(t, Net.now - BACK, Net.now))


func _bullets_left(f: Friend, gun: String) -> bool:
	if not f.may.has(gun):
		f.may[gun] = _burst(gun)
	if float(f.may[gun]) < 1.0:
		return false
	f.may[gun] = float(f.may[gun]) - 1.0
	return true


func _their_throw(u: Node, f: Friend, id: int, kind: String, from: Vector3, vel: Vector3) -> void:
	if not kind in KINDS or id >= 0 or from.distance_to(u.eye()) > (4.0 if u.riding == null else 14.0) or vel.length() > 90.0:
		return
	var g: Dictionary = G.GRENADE
	var secs := float(G.GRENADE["fuse"])
	if kind == "grenade":
		if not _may(f, "grenade", 0.45) or vel.length() > 32.0:
			return
		u.tossed_t = game.clock
	else:
		var gun: Dictionary = {}
		for s in u.guns:
			if str(s["g"].get("projectile", "")) == kind:
				gun = s
		if gun.is_empty() or not _may(f, kind, 60.0 / float(gun["g"]["rpm"]) * 0.8):
			return
		g = gun["g"]
		secs = 6.0 if kind == "rocket" else 7.0
		game.shots._bang(u, gun, from, u.muzzle())
	game.shots.fly_for(u, kind, from, vel, secs, id, false, g)
	tell("fly", [id, u.uid, kind, from, vel, secs], u.peer)
	if kind == "grenade":
		game.on_grenade(u)


## X on a friend's computer: the brains go there.
func _their_order(u: Node, what: String, p: Vector3, look: Vector3, post: int) -> void:
	var o: Node = game.orders
	if what == "back":
		o.recall("all", true)
		return
	if not what in ["alpha", "bravo", "all"] or p.distance_to(u.global_position) > 260.0:
		return
	var was: Dictionary = o.spot
	o.spot = {"pos": p, "look": look, "post": game.level.posts[post] if post >= 0 and post < game.level.posts.size() else {}, "name": game.calls.where(p)}
	o.send(what)
	o.spot = was


# ================================================================ a friend's computer: asking
func ask(what: String, args: Array) -> void:
	if not host:
		Net.send_ask(epoch, what, args)


## Your own bullets have left the gun (shots.gd).
func i_fired(from: Vector3, dirs: PackedVector3Array) -> void:
	ask("shot", [game.me.slot if game.mounted == null else -int(game.mounted.id), from, dirs, _clock.t])
	q["shot_t"] = Net.now


## You fell from too high.
func felt(u: Node, dmg: float, how: String) -> void:
	if u == game.me and how == "fall":
		ask("fall", [dmg])


## You're about to be somewhere else: out of the water, back at the checkpoint.
func jumped() -> void:
	ask("jump", [])


func take(o: Dictionary) -> void:
	var id := int(o["id"])
	if Net.now > float(_wanted.get(id, -1.0)):
		_wanted[id] = Net.now + 1.0
		ask("take", [id])


## Space on the way in: for everybody. true = it's been passed on.
func skip() -> bool:
	if host:
		return false
	ask("skip", [])
	return true


func _report() -> void:
	var me: Node = game.me
	if me == null:
		return
	var bits := _bits(me)
	if game.hud.menu_up:
		bits |= SAFE
	if me.ctl["crouch"]:
		bits |= LOW
	var b := PackedByteArray()
	b.resize(33)
	b[0] = epoch
	b[1] = _seq if game.mission.step > 0 else 0          # (on the way in it doesn't matter where you sit)
	b.encode_float(2, Net.now)
	for k in 3:
		b.encode_float(6 + k * 4, me.global_position[k])
	b.encode_u16(18, bits)
	b.encode_u16(20, _turn16(float(me.ctl["yaw"])))
	b.encode_s8(22, clampi(roundi(float(me.ctl["pitch"]) / 1.6 * 127.0), -127, 127))
	b[23] = roundi(clampf(me.crouch, 0.0, 1.0) * 15.0)
	b[24] = me.slot
	var hold: Dictionary = game.use_now
	var using: bool = game.use_t > 0.05 and not hold.is_empty()
	b.encode_u16(26, _short(str(hold["id"])) if using else 0)
	b.encode_u16(28, clampi(int(game.use_t * 100.0), 0, 65535) if using else 0)
	b.encode_u16(30, int(hold["who"].uid) if using and str(hold["id"]) == "help" and is_instance_valid(hold["who"]) else 0)
	Net.send_me(b)


# ================================================================ a friend's computer: hearing
func got_snap(b: PackedByteArray) -> void:
	if host or not live or b.size() < 20 or b.size() > 4096 or b[0] != epoch:
		return
	var t := b.decode_float(2)
	var c := b.decode_float(6)
	if not is_finite(t) or not is_finite(c):
		return
	_clock.heard(Net.now, t)
	_heard = Net.now
	q["snaps"] += 1
	q["bytes"] += b.size() + 40
	if absf(c - game.clock) > 0.7:
		game.clock = c
	else:
		game.clock += (c - game.clock) * 0.05
	if game.mission.step > 0 and not game.mission.done:
		game.playing = b[1] & 1 != 0
	var me: Node = game.me
	if me:
		me.hp = b.decode_u16(10) / 10.0
		me.armor = b.decode_u16(12) / 10.0
		me.max_armor = b.decode_u16(16) / 10.0
		if me.downed:
			me.bleed = b.decode_u16(14) / 100.0
	var i := 20
	for n in b[18]:
		if i + 16 > b.size():
			return
		var id := b.decode_u16(i)
		var foot := b[i + 2] == 0
		if b[i + 2] > 1 or not foot and i + 21 > b.size():
			return
		var u: Node = _known[id]["u"] if _known.has(id) and is_instance_valid(_known[id]["u"]) else null
		var bits := b.decode_u16(i + 3)
		if u and ("guns" in u) == foot:
			var p := _get_pos(b, i + 5)
			var yaw := _turn_of(b.decode_u16(i + 11))
			if foot:
				if u != me:
					(_tracks[id] as Track).add([t, p, yaw, b.decode_s8(i + 13) / 127.0 * 1.6, bits, (b[i + 14] & 15) / 15.0, b[i + 14] >> 4, 0.0, 0.0])
					if u.downed:
						u.bleed = b[i + 15] / 5.0
					else:
						u.hp = b[i + 15] / 255.0 * u.max_hp
					u.asleep = bits & ASLEEP != 0
				if u.downed:
					u.set_meta("help", 0.5 if bits & HELPED else 0.0)
			else:
				(_tracks[id] as Track).add([t, p, yaw, b.decode_s8(i + 13) / 127.0 * 0.6, bits, 0.0, b[i + 17], _turn_of(b.decode_u16(i + 14)), b.decode_s8(i + 16) / 127.0 * 1.6])
				u.hp = b[i + 18] / 255.0 * u.max_hp
				u.speed = b.decode_s8(i + 19) / 8.0
				u.set_meta("roll", b.decode_s8(i + 20) / 127.0 * 0.6)
		i += 16 if foot else 21
	for n in b[19]:
		if i + 19 > b.size():
			return
		var k := b[i]
		var p := Vector3(b.decode_float(i + 1), b.decode_float(i + 5), b.decode_float(i + 9))
		if k < _names.size() and p.is_finite() and _mover_tracks.has(_names[k]):
			(_mover_tracks[_names[k]] as Track).add([t, p, _turn_of(b.decode_u16(i + 13)), _turn_of(b.decode_u16(i + 15)), 0, 0.0, 0, _turn_of(b.decode_u16(i + 17)), 0.0])
		i += 19


func _steer_copy(u: Node, dt: float) -> void:
	var tr: Track = _tracks.get(u.uid)
	if tr == null or tr.a.is_empty():
		return
	var s: Array = tr.at(_clock.t)
	if Settings.has_arg("probe"):
		_look_at_it(u, s)
	u.global_position = s[0]
	if not "guns" in u:
		u.rotation.y = float(s[1])
		u.rotation.x = float(s[2])
		u.rotation.z = lerpf(u.rotation.z, float(u.get_meta("roll", 0.0)), minf(1.0, dt * 8.0))
		u._yaw = float(s[6])
		u._pitch = float(s[7])
		u.velocity = s[8]
		u.fired_t = maxf(0.0, u.fired_t - dt)
		if "cargo" in u:
			u.cargo = int(s[5])
		u._point()
		u._looks(dt)
		return
	_pose(u, s, dt)
	if u.riding and is_instance_valid(u.riding):
		_sits(u)
		u._animate(dt)
		return
	if u.downed:
		u.speed = 0.0
	u._footsteps(dt, u.grounded and u.active())
	u._animate(dt)


## Somebody gets on or off (a friend's computer).
func _sit(id: int, on: int, seat: Vector3) -> void:
	var u := _unit(id)
	if u == null or not "riding" in u:
		return
	var c = game.mission.carriers[on] if on >= 0 and on < game.mission.carriers.size() else null
	if u.riding and is_instance_valid(u.riding):
		u.riding.riders.erase(u)
	u.riding = c if is_instance_valid(c) else null
	if u.riding:
		u.seat = seat
		if not u in u.riding.riders:
			u.riding.riders.append(u)
	if u == game.me:
		game.off_mount()
		game.sight_on = false
		game._crouch_on = false
		u._fall = 0.0
		u.velocity = Vector3.ZERO
		if u.riding:
			game._ride_yaw = u.riding.rotation.y
			game.me.set_physics_process(true)


## Moves it to where the host's is; returns how fast it goes.
func show_mover(nm: String, n: Node3D) -> float:
	var tr: Track = _mover_tracks.get(nm)
	if tr == null or tr.a.is_empty() or not is_instance_valid(n):
		return 0.0
	var s: Array = tr.at(_clock.t)
	n.global_position = s[0]
	n.global_rotation = Vector3(float(s[2]), float(s[1]), float(s[6]))
	return Vector2(s[8].x, s[8].z).length()


func got_shots(b: PackedByteArray) -> void:
	if host or not live or b.size() < 10 or b.size() > 4096 or b[0] != epoch or (b.size() - 1) % 9 != 0:
		return
	q["bytes"] += b.size() + 40
	for i in range(1, b.size(), 9):
		var id := b.decode_u16(i)
		var gun := b[i + 2] & 31
		if game.me == null or id == game.me.uid or not _known.has(id) or gun >= _guns.size():
			continue
		var u: Node = _known[id]["u"]
		if is_instance_valid(u) and u.alive:
			game.shots.show_shot(u, _state(_guns[gun]), _get_pos(b, i + 3), b[i + 2] >> 5 & 3, b[i + 2] & 128 != 0)


var _states := {}
func _state(gun: String) -> Dictionary:
	if not _states.has(gun):
		_states[gun] = G.state(gun)
	return _states[gun]


func got_tell(e: int, what: String, args: Array) -> void:
	if host or e != epoch or not TELLS.has(what) or not fits(args, TELLS[what]):
		if not host and e == epoch:
			print("WIRE a message that isn't right was thrown away: %s" % what)
		return
	if not live and what != "welcome":
		return
	if Settings.has_arg("probe"):
		q["bytes"] += var_to_bytes(args).size() + 60
	_heard = Net.now
	showing = true
	_told(what, args)
	showing = false


func _unit(id: int) -> Node:
	var u = _known[id]["u"] if _known.has(id) else null
	return u if is_instance_valid(u) else null


func _told(what: String, a: Array) -> void:
	var m: Node = game.mission
	var me: Node = game.me
	match what:
		"welcome":
			_welcomed(a[0])
		"ride":
			started = true
			curtain = false
			if m.step == 0:
				var here: Vector3 = me.global_position if me else Vector3.ZERO
				if step == 0:
					_ride_in()
				else:              # (a test that starts in the middle)
					_catch_up(here)
		"born":
			_make(a[0])
		"gone":
			var u := _unit(a[0])
			_known.erase(a[0])
			_tracks.erase(a[0])
			if u:
				game.fighters.erase(u)
				game.hulls.erase(u)
				u.queue_free()
		"who":
			var u := _unit(a[0])
			if u:
				u.peer = a[1]
				u.is_player = a[1] > 0
				if u != me:
					u.call_sign = Net.clean_name(a[2]) if a[1] > 0 else str(a[2]).substr(0, 30)
					_give(u, a[3])
		"down":
			var u := _unit(a[0])
			if u and u.alive and not u.downed and "guns" in u:
				u._go_down()
				u.bleed = clampf(a[1], 0.0, 100.0)
		"up":
			var u := _unit(a[0])
			if u and u.downed:
				u.set_meta("help", 0.0)
				u.get_up()
		"dead":
			_dead(a[0], a[1], a[2], a[3], a[4])
		"moved":
			_seq = clampi(a[0], 0, 255)
			if me and m.step > 0:
				if game.mounted:
					game.off_mount()
				m._sliders.clear()
				me.set_physics_process(true)
				me.global_position = a[1]
				me.velocity = Vector3.ZERO
				me._fall = 0.0
				if absf(a[2]) < 10.0:
					game._yaw = a[2]
					game._pitch = 0.0
		"news":
			_news(a[0])
		"did":
			_do(a[0], a[1], a[2])
		"glass":
			_glass(a[0], a[1])
		"boom":
			game.shots.explode(a[0], clampf(a[1], 0.0, 2000.0), clampf(a[2], 0.1, 40.0), _unit(a[3]), a[4], a[5])
		"fly":
			var u := _unit(a[1])
			if u and a[2] in KINDS:
				if a[2] == "grenade":
					u.tossed_t = game.clock
					game.calls.on_grenade(u)
				elif u != me:
					for s in u.guns:
						if str(s["g"].get("projectile", "")) == a[2]:
							game.shots._bang(u, s, a[3], u.muzzle())
							break
				game.shots.fly_for(u, a[2], a[3], a[4], clampf(a[5], 0.1, 12.0), a[0], true, {})
		"landed":
			game.shots.landed(a[0])
		"pack":
			var u := _unit(a[0])
			if u:
				var k: Dictionary = game.shots.plant(u, (a[1] as Vector3), a[2])
				for x in game.uses:
					if x.get("pack", false) and (x["pos"] as Vector3).distance_to(a[1]) < 0.6:
						k["task"] = x["id"]
		"pack_gone":
			for k in game.shots._packs.duplicate():
				if (k["pos"] as Vector3).distance_to(a[0]) < 0.3:
					game.shots._packs.erase(k)
					(k["node"] as Node).queue_free()
					break
		"fire":
			if game.fx:
				game.fx.wreck_fire(a[0], clampf(a[1], 0.1, 6.0), clampf(a[2], 0.1, 3600.0))
		"find":
			if a[1] in game.finds.LOOK:
				game.finds.add(a[1], a[2], a[0])
		"found":
			game.finds.gone(a[0])
		"got":
			if a[0] in game.finds.LOOK and me:
				game.finds._take(a[0])
				game.bank.play_flat("reload/rifle_b", 0.0, 1.15)
		"refill":
			if me:
				m.refill(me, a[0])
				if a[0] and m.step > 0:
					game.bank.play_flat("reload/rifle_b", 2.0)
		"hurt":
			if me:
				me.last_hit_t = game.clock
				me.last_hit_from = a[0]
				game.hud.on_hurt(a[0], clampf(a[1], 0.0, 300.0))
				game._shake = minf(1.0, game._shake + clampf(a[1], 0.0, 100.0) * 0.012)
		"armor":
			if me:
				game.on_armor(me, 0, me.chest(), me.chest() + Vector3.FORWARD, a[0])
		"plate":
			game.on_plate(a[0])
		"beast_hit":
			if is_instance_valid(game.mission.get("beast")):
				game.mission.beast.felt(clampi(a[0], 0, 2))
		"coin":
			game.reward(me.uid if me else 0, clampi(a[0], 0, 200), a[1].substr(0, 20), a[2])
		"push":
			if me:
				me.velocity = (a[0] as Vector3).limit_length(25.0)
		"sfx":
			Sfx.play3d(a[0], a[1], clampf(a[2], -60.0, 12.0), clampf(a[3], 0.2, 3.0))
		"hit":
			game.stats["hits"] += 1
			game.hud.on_hit(a[0], a[1])
			if Net.now - float(q["shot_t"]) < 0.8:          # (longer: a rocket or a grenade, not that bullet)
				q["answers"] += 1
				q["answer"] += Net.now - float(q["shot_t"])
		"kill":
			if G.KIT.has(a[1]):
				game.on_kill(a[2])
				game.hud.feed_kill(a[1], a[2])
				game.calls.praise(a[2])
		"truck":
			game.stats["kills"] += clampi(a[0], 0, 30)
			game.hud.note("Truck stopped: %d soldiers are out" % clampi(a[0], 0, 30))
		"fell":
			game.stats["kills"] += clampi(a[0], 0, 30)
		"drum":
			game.stats["drums"] += 1
			game.hud.coin(10)
		"helped":
			game.stats["revives"] += 1
			game.hud.coin(25, "teammate back up")
		"radio":
			game.calls.hear(str(a[0]).substr(0, 30), str(a[1]).substr(0, 600), a[2], a[3], clampf(a[4], 0.0, 1.0))
		"banner":
			game.hud.banner(a[0], a[1], a[2])
		"tip":
			game.hud.tip(a[0], a[1], clampf(a[2], 1.0, 20.0))
		"note":
			game.hud.note(a[0])
		"fade":
			game.hud.fade(clampf(a[0], 0.0, 3.0))
		"shake":
			game.shake(a[0], clampf(a[1], 0.0, 60.0))
		"sound":
			game.bank.play(a[0], a[1], clampf(a[2], -60.0, 12.0), a[3])
		"sound2":
			game.bank.play_flat(a[0], clampf(a[1], -60.0, 12.0), a[2])
		"movers":
			_names = a[0].filter(func(s): return s is String)
		"sit":
			_sit(a[0], a[1], a[2])
		"mounted":
			for g in game.mounts:
				if is_instance_valid(g) and g.id == a[0] and me and me.active():
					g.who = null
					game.take_mount(g)
		"slide":
			if me:
				m._sliders.append({"who": me, "a": a[0], "b": a[1], "s": 0.0, "v": 3.0, "wait": clampf(a[2], 0.0, 12.0)})
				if a[2] > 0.0:
					me.set_physics_process(false)          # hang on until it's your turn
		"mark":
			game.mark_enemies(a[0], clampf(a[1], 0.0, 300.0), clampf(a[2], 0.0, 120.0))
		"seen":
			_dots(a[0])
		"cast":
			_hear_cast(a[0], a[1])
		"finish":
			if not m.done:
				m._finish()


## The host lets us in: build everybody and everything as it is there now.
func _welcomed(d: Dictionary) -> void:
	if live:
		return
	for k in ["units", "finds", "packs", "history", "movers"]:
		if not d.get(k) is Array:
			return
	if not d.get("news") is Dictionary or not d.get("you") is int or not d.get("clock") is float or not d.get("step") is int:
		return
	live = true
	Net.ticks.clear()
	game.clock = d["clock"]
	step = clampi(d["step"], 0, 99)
	for r in d["units"]:
		if r is Array and fits([r], TELLS["born"]):
			_make(r, true)
	var mine := _unit(d["you"])
	if mine == null:
		return
	mine.copy = false
	mine.call_sign = Net.player_name(Net.my_id())
	_dress(mine)
	game.take_over(mine)
	Arms.put_on(mine)
	Gear.put_on(mine)
	game.on_my_weapon()
	game.mission.lead = mine
	for o in d["finds"]:
		if o is Array and fits(o, TELLS["find"]) and o[1] in game.finds.LOOK:
			game.finds.add(o[1], o[2], o[0])
	started = d.get("started") == true
	curtain = not started
	var here: Vector3 = mine.global_position
	if started and d.get("rode") == true:
		_ride_in()
		if step == 0:
			game.mission._ride_t = float(d.get("ride", 0.0)) if d.get("ride") is float else 0.0
	for h in d["history"]:
		if h is Array and h.size() == 3 and h[0] is String and h[1] is String and h[2] is Array:
			if h[0] == "glass":
				if fits(h[2], [V3]):
					_glass(int(h[1]), h[2][0])
			elif not (h[0] == "finds" and h[1] == "drop"):          # (that crate landed long ago)
				_do(h[0], h[1], h[2], true)
	_names = (d["movers"] as Array).filter(func(s): return s is String)
	if d.get("casts") is Dictionary and plain(d["casts"]):
		for nm in d["casts"]:
			if nm is String and d["casts"][nm] is Array:
				var some := {}
				for i in d["casts"][nm].size():
					some[i] = d["casts"][nm][i]
				_hear_cast(nm, some)
	_news(d["news"])
	if started and step > 0:
		_catch_up(here)
	for r in d["units"]:
		if r is Array and r.size() == 15 and r[12] is int and r[13] is Vector3 and r[0] is int:
			if _known.has(r[0]) and r[12] >= 0:
				_sit(r[0], r[12], r[13])
	for k in d["packs"]:
		if k is Array and fits(k, [I, V3]) and _unit(k[0]):
			game.shots.plant(_unit(k[0]), k[1], Vector3.UP)
	game.hud.fade()
	Net.patience(1, false)
	print("WIRE in: I'm the %s (soldier %d), step %d, %d people and things, %d changes" % [mine.kit_id, mine.uid, step, _known.size(), d["history"].size()])
	if d.get("done") == true:
		game.mission.done = true
		game.playing = false
		game.hud.show_wait()


## The others are past the ride in: off the boats at once, to where our soldier stands.
func _catch_up(here: Vector3) -> void:
	game.mission.follow(step)
	game.me.set_physics_process(true)
	game.me.global_position = here
	game.me.velocity = Vector3.ZERO


func _make(r: Array, quiet := false) -> void:
	if not fits(r, [I, S, I, S, I, V3, F, TYPE_ARRAY, B, B, F, S, I, V3, S]) or not G.KIT.has(r[1]) or _known.has(r[0]) or _known.size() > 200:
		return
	var id: int = r[0]
	var kit: String = r[1]
	var u: Node = null
	if kit in ["e_truck", "e_car"]:
		u = (Truck if kit == "e_truck" else Car).new()
		u.copy = true
		game.add_child(u)
		u.setup(game, id, PackedVector3Array([r[5], (r[5] as Vector3) + Basis(Vector3.UP, r[6]) * Vector3.FORWARD * 5.0]))
		u.start()
		game.fighters.append(u)
		game.hulls.append(u)
	elif kit == "e_heli":
		if _falling.has(id):          # it was shot down, and the host says where it lies now
			var h = _falling[id]
			_falling.erase(id)
			if is_instance_valid(h):
				h.global_position = r[5]
				h.rotation.y = r[6]
				if h._mode == "fall":
					h._touch_down()
			return
		u = Heli.new()
		u.copy = true
		game.add_child(u)
		u.setup(game, id, PackedVector3Array([r[5], r[5] + Vector3.FORWARD]))
		u.fly_in(r[5], 48.0, 24.0, r[5])
		u.rotation.y = r[6]
		if r[8]:
			game.fighters.append(u)
		else:
			u.alive = false
			u._touch_down()
			return
	elif kit == "e_drone":
		u = Drone.new()
		u.copy = true
		u.sort = r[14] if r[14] in ["scout", "gun", "bomb"] else "scout"
		game.add_child(u)
		u.setup(game, id, PackedVector3Array([r[5], r[5]]))
		u.begin()
		game.fighters.append(u)
	else:
		game._next_uid = id
		u = game.add_fighter(clampi(r[2], 0, 1), kit, str(r[3]).substr(0, 30), r[5], r[6])
		u.copy = true
		u.role = kit
		u.peer = r[4]
		u.is_player = r[4] > 0
		_give(u, r[7])
	_known[id] = {"u": u}
	_tracks[id] = Track.new()
	(_tracks[id] as Track).add([-1.0e6, r[5], r[6], 0.0, 0, 0.0, 0, r[6], 0.0])
	if not r[8]:
		if not "guns" in u:
			_wreck(u, r[11], quiet)
	elif r[9]:
		u._go_down()
		u.bleed = r[10]
	if live and r[12] >= 0:
		_sit(id, r[12], r[13])


## Which guns he carries: what you see in his hands, and what it sounds like.
func _give(u: Node, ids: Array) -> void:
	if not "guns" in u or ids.is_empty() or ids.size() > 6 or not ids.all(func(i): return i is String and G.GUNS.has(i)):
		return
	u.guns = ids.map(func(i): return G.state(i))
	u.slot = 0


func _dead(id: int, how: String, push: Vector3, blown: bool, by: int) -> void:
	var u := _unit(id)
	if u == null or not u.alive:
		return
	u.last_shooter = by
	_known.erase(id)               # from here on he's only a body, and this computer's own business
	_tracks.erase(id)
	if u.kit_id == "e_heli":
		_falling[id] = u
		u._vel = push.limit_length(30.0)
	if "guns" in u:
		u._die(push.limit_length(30.0), how, blown)
		if how == "sloth" and is_instance_valid(game.mission.get("flash")):
			game.mission.flash._give_stars(u)
	else:
		_wreck(u, how, false)


func _wreck(u: Node, how: String, _quiet: bool) -> void:
	if how == "gorilla":
		u.tip(1.0, 0)
	else:
		u._blow_up(how if how != "" else "blast")


func _glass(house: int, p: Vector3) -> void:
	var g = game.level.get("_glass_bodies")
	if g is Dictionary and g.has(house):
		game.level.break_glass(g[house], p)


## Something the host's place did. Only functions of the place, the weather or the few named above; nothing of the engine's.
func _do(part: String, what: String, args: Array, late := false) -> void:
	var on: Object = null
	match part:
		"mission":
			on = game.mission if what in MISSION_MAY + game.mission.shows() else null
		"shots":
			on = game.shots if what in ["add_drum", "drum_gone"] else null
		"finds":
			on = game.finds if what == "drop" else null
		"beast":
			var b = game.mission.get("beast")
			on = b if is_instance_valid(b) and what in b.shows() else null
		"breakables":
			on = game.level.get("breakables") if what in ["go", "rattle"] else null
		"level", "weather", "mines":
			on = game.get(part) if not what.begins_with("_") and not ClassDB.class_has_method(&"Node3D", what) else null
	if on == null or not on.has_method(what) or not plain(args):
		print("WIRE this isn't allowed: %s.%s" % [part, what])
		return
	if args.size() > on.get_method_argument_count(what):
		return
	if late and part == "weather" and what == "change" and fits(args, [F, F]):          # it changed long ago
		args = [args[0], 0.1]
	on.callv(what, args)


func _news(d: Dictionary) -> void:
	if not plain(d):
		return
	var m: Node = game.mission
	if d.has("step") and d["step"] is int:
		step = clampi(d["step"], 0, 99)
		if started and m.step != step:
			m.follow(step)
	var names: Array = BASE + m.shared()
	for k in d:
		match k:
			"step":
				pass
			"strikes":
				if d[k] is Array:
					m.strikes = m.strikes.filter(func(s): return d[k].any(func(o): return o is Array and o.size() == 3 and o[0] == s["pos"]))
					for o in d[k]:
						if o is Array and fits(o, [V3, F, F]) and not m.strikes.any(func(s): return s["pos"] == o[0]):
							m.strikes.append({"pos": o[0], "r": o[1], "t": o[2], "all": o[2]})
			"uses":
				if d[k] is Array and d[k].all(func(x): return x is Dictionary and x.get("id") is String and x.get("pos") is Vector3 and x.get("r") is float and x.get("text") is String and x.get("secs") is float):
					game.uses = d[k]
			"orders":
				if d[k] is Dictionary:
					game.orders.active = d[k]
			"offers":
				if d[k] is Array:
					for i in mini(d[k].size(), m.carriers.size()):
						if is_instance_valid(m.carriers[i]):
							m.carriers[i].offer = str(d[k][i]).substr(0, 60)
			"hands":
				if d[k] is Dictionary:
					for g in game.mounts:
						if is_instance_valid(g) and g.who != game.me:
							var u := _unit(int(d[k].get(g.id, 0)))
							g.who = u if u != game.me else null
			_:
				if k in names and "." in k:
					var o = m.get(k.get_slice(".", 0))
					if is_instance_valid(o) and typeof(o.get(k.get_slice(".", 1))) == typeof(d[k]):
						o.set(k.get_slice(".", 1), d[k])
				elif k in names and (typeof(m.get(k)) == typeof(d[k]) or m.get(k) == null):
					if k == "_phase" and m.get(k) != d[k]:
						m._t = 0.0
					m.set(k, d[k])


# ================================================================ checking what comes in
## Are these the right number of things, of the right kinds, with numbers that are numbers?
static func fits(args: Array, types: Array) -> bool:
	if args.size() != types.size():
		return false
	for i in args.size():
		if typeof(args[i]) != int(types[i]):
			return false
		match typeof(args[i]):
			TYPE_FLOAT:
				if is_nan(args[i]) or absf(args[i]) > 1.0e7:
					return false
			TYPE_VECTOR3:
				if is_nan(args[i].x + args[i].y + args[i].z):
					return false
			TYPE_STRING:
				if args[i].length() > 700:
					return false
			TYPE_ARRAY, TYPE_DICTIONARY:
				if not plain(args[i]):
					return false
			TYPE_PACKED_VECTOR3_ARRAY:
				if args[i].size() > 16:
					return false
	return true


## Only plain things: numbers, words, places and lists of them. Not too deep, not too many.
static func plain(v: Variant, deep := 0) -> bool:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_VECTOR2, TYPE_COLOR:
			return true
		TYPE_FLOAT:
			return not is_nan(v)
		TYPE_VECTOR3:
			return not is_nan(v.x + v.y + v.z)
		TYPE_STRING, TYPE_STRING_NAME:
			return v.length() <= 700
		TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_INT32_ARRAY:
			return v.size() < 2000
		TYPE_ARRAY:
			return deep < 7 and v.size() < 5000 and v.all(func(x): return plain(x, deep + 1))
		TYPE_DICTIONARY:
			return deep < 7 and v.size() < 200 and v.keys().all(func(x): return plain(x, deep + 1)) and v.values().all(func(x): return plain(x, deep + 1))
	return false


# ================================================================ the menus
func menu_words(v: Control) -> void:
	var l := _label(v, 17, Color(0.86, 0.88, 0.84))
	l.text = "The game goes on for the others. Nobody can hurt you while this is open."


## Leaving takes two presses: the host's ends the game for everybody.
func menu_buttons(v: Control, hud: Node) -> void:
	if host:
		_sure(v, hud, "Everybody back to the lobby", "Sure? Press again: everybody goes back", func() -> void: Net.return_to_lobby())
		_sure(v, hud, "Stop the game", "Sure? Press again: it stops for everybody", func() -> void: Net.leave(true))
	else:
		_sure(v, hud, "Leave the game", "Sure? Press again to leave", func() -> void: Net.leave(true))


func _sure(v: Control, hud: Node, text: String, again: String, does: Callable) -> void:
	hud._button(v, text, func() -> void: pass)
	var b: Button = v.get_child(-1)
	b.pressed.connect(func() -> void:
		if b.text == again:
			does.call()
			return
		b.text = again
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(b):
			b.text = text)


## After the level: the host goes on, and everybody comes along. Nobody has to join again.
func end_buttons(v: Control, hud: Node) -> void:
	var Together: GDScript = load("res://scripts/line/together.gd")
	var n := int(game.level_info["n"])
	# beside the numbers: under them it would run off the screen
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 56)
	v.get_parent().add_child(both)
	v.reparent(both, false)
	v = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	both.add_child(v)
	var l := _label(v, 24, Color(1.0, 0.82, 0.38))
	l.text = "Who do you want to be next?"
	Together.picks(v, 124.0)
	if host:
		if not game.mission.get("quick") and n < game.Levels.ROWS.size() and game.Levels.with_friends(n + 1, Net.battle_cfg.get("test", false) == true):
			hud._button(v, "Everybody on to level %d: %s" % [n + 1, game.Levels.row(n + 1)["name"]], func() -> void: _on_to(n + 1))
		var prey: int = game.Beasts.picked()
		if prey > 0 and prey < game.Beasts.ROWS.size() and game.Beasts.with_friends(prey + 1, Net.battle_cfg.get("test", false) == true):
			hud._button(v, "Everybody on to the next monster: %s" % game.Beasts.ROWS[prey]["name"], func() -> void: _on_to(n, prey + 1))
		hud._button(v, "Everybody plays this one again", func() -> void: _on_to(n))
		hud._button(v, "Everybody back to the lobby", func() -> void: Net.return_to_lobby())
	else:
		var w := _label(v, 22, Color(0.55, 0.9, 0.55))
		w.text = "%s takes everybody on from here. Just wait!" % Net.player_name(1)
	hud._button(v, "Spend your coins in the team room", func() -> void: _shop(hud))
	_sure(v, hud, "Stop the game" if host else "Leave the game", "Sure? Press again" + (": it stops for everybody" if host else " to leave"), func() -> void: Net.leave(true))


func _on_to(n: int, prey := 0) -> void:
	if prey > 0:
		Profile.data["line_hunt"] = prey
	elif game.Beasts.picked() == 0:
		Profile.data["line_level"] = n
	Profile.save()
	var c: Dictionary = Net.lobby_cfg.duplicate()
	c["level"] = n
	if prey > 0:
		c["hunt"] = prey
	Net.play_next(c)


## The team room, over the results: you stay in the game.
func _shop(hud: Node) -> void:
	var room: Control = (load("res://scripts/line/team_room.gd") as GDScript).new()
	hud.add_child(room)
	room.setup()


# ================================================================ tests
## A friend's test player presses the keys now and then; the host decides whether anything happens.
func auto_press() -> void:
	if Settings.has_arg("wire-lazy"):
		return
	var m: Node = game.mission
	if str(m.animal_state) == "waiting":
		ask("f", [])
	if m.charges or not game.shots.packs_of(game.me).is_empty() and game.me.global_position.distance_to(game.shots.packs_of(game.me)[0]["pos"]) > 11.0:
		ask("b", [])
	if game.me.downed and game.me.bleed < 8.0:
		ask("again", [])
	_press_n += 1
	if _press_n % 25 == 12 and game.me.active():          # X and T, too
		game.orders.on = true
		game.orders.spot = game.orders._stand(game.me.global_position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)), 5.0)
		game.orders.choose(_press_n / 25 % 3)
	elif _press_n % 25 == 24 and game.me.active():
		game.calls.answer(["help", "hold", "attack"][_press_n / 25 % 3])


## --wire-next=S: the host's test player presses the first button after the level (on to the next one) S seconds later, as a child would.
## --wire-leave=S: a friend's leaves S seconds after getting in; the host's stops the game. --wire-lobby=S: everybody back to the lobby.
var _done_t := 0.0
var _in_t := 0.0

func _press_next() -> void:
	var dt := get_process_delta_time()
	if started and live:
		_in_t += dt
		if Settings.has_arg("wire-leave") and _in_t > float(Settings.arg("wire-leave")):
			_in_t = -1.0e9
			print("WIRE test: leaving")
			Net.leave(true)
		elif host and Settings.has_arg("wire-lobby") and _in_t > float(Settings.arg("wire-lobby")):
			_in_t = -1.0e9
			print("WIRE test: back to the lobby")
			Net.return_to_lobby()
		elif not host and Settings.has_arg("wire-flood") and _in_t > float(Settings.arg("wire-flood")):
			for i in 12:
				ask("jump", [])
				ask("use", ["nothing", Vector3(randf(), NAN, 0)])          # (and what isn't right, too)
		elif not host and Settings.has_arg("wire-hurt") and _in_t > float(Settings.arg("wire-hurt")):
			_in_t = -1.0e9
			print("WIRE test: hurt")
			for i in 3:
				ask("fall", [200.0])
	if is_instance_valid(game.hud._end) and _done_t >= 0.0:
		if _done_t == 0.0:
			print("WIRE the results: %s" % str(game.hud._end.find_children("*", "Button", true, false).map(func(b): return b.text.replace("\n", " "))))
		_done_t += dt
		if Settings.has_arg("wire-shot") and _done_t > 3.0 and not has_meta("shot"):
			set_meta("shot", true)
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png(Settings.arg("wire-shot"))
		if host and Settings.has_arg("wire-next") and _done_t > float(Settings.arg("wire-next")):
			_done_t = -1.0
			for b in game.hud._end.find_children("*", "Button", true, false):
				if (b as Button).text.begins_with("Everybody on to"):
					print("WIRE test: pressing \"%s\"" % b.text)
					(b as Button).pressed.emit()
					break


## --lockstep: two test copies that run faster than real time wait for each other, so that a second is as long for both.
func _keep_step() -> void:
	if not live or host and not started:
		return
	for p in (_ready_ones() if host else [1]):
		Net._line_tick.rpc_id(p, Net.now)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and _ahead():
		OS.delay_msec(1)
		multiplayer.poll()
	q["holds"] += 1 if Time.get_ticks_msec() - t0 > 3 else 0


func _ahead() -> bool:
	for p in (_ready_ones() if host else [1]):
		if (Net.now - float(Net.ticks[p][0]) - float(Net.ticks[p][1]) if Net.ticks.has(p) else 1.0) > maxf(0.04, float(Settings.arg("lockstep"))) and Net.is_online():
			return true
	return false


## How smooth the picture is: how often somebody who walks goes backwards for a frame.
func _look_at_it(u: Node, s: Array) -> void:
	var e = _q_prev.get(u.uid)
	var p: Vector3 = s[0]
	var d: Vector3 = p - (e[0] as Vector3) if e != null else Vector3.ZERO
	d.y = 0.0
	if e != null and d.length() > 0.02 and d.length() < 3.0:
		if (e[1] as Vector3).length() > 0.02:
			q["moves"] += 1
			if d.dot(e[1]) < 0.0:
				q["jerks"] += 1
	_q_prev[u.uid] = [p, d if d.length() < 3.0 else Vector3.ZERO]


## The place and what moves in it, in a few words: the same on every computer.
func _digest() -> String:
	var m: Node = game.mission
	var o := PackedStringArray()
	var b = game.level.get("breakables")
	o.append("broken=%d" % (b.list.filter(func(x): return x["gone"]).size() if b else 0))
	o.append("mines=%d/%d" % [game.mines.list.filter(func(x): return x["known"]).size(), game.mines.list.size()])
	o.append("riders=%d" % game.fighters.filter(func(u): return "riding" in u and u.riding != null).size())
	o.append("flying=%d" % game.fighters.filter(func(u): return u.kit_id in ["e_heli", "e_drone"] and u.alive and not u.has_meta("thing")).size())
	o.append("wrecks=%d" % game.hulls.filter(func(u): return is_instance_valid(u) and not u.alive).size())
	o.append("weather=%s%d" % [game.weather.kind, roundi(game.weather.strength * 10.0)])
	o.append("guns=%s" % str(game.mounts.filter(func(g): return is_instance_valid(g) and g.who != null).map(func(g): return g.id)))
	var where := []
	for nm in _movers:
		if is_instance_valid(_movers[nm]):
			where.append("%s(%d, %d, %d)" % [nm, roundi(_movers[nm].global_position.x), roundi(_movers[nm].global_position.y), roundi(_movers[nm].global_position.z)])
	for nm in _casts:
		if is_instance_valid(_casts[nm]):
			var list: Array = _casts[nm].cast()
			for i in list.size():
				var n = list[i][0]
				if is_instance_valid(n) and n.visible:
					where.append("%s.%d(%d, %d, %d)" % [nm, i, roundi(n.global_position.x), roundi(n.global_position.y), roundi(n.global_position.z)])
	o.append("movers=" + ";".join(where))
	return " ".join(o)


## One line every 2 seconds of the host's clock, the same on every computer when all is well (wire_check compares them).
func _probe(_dt: float) -> void:
	if game.clock < _probe_t:
		return
	_probe_t = floorf(game.clock / 2.0) * 2.0 + 2.0
	var line := multiplayer.multiplayer_peer as ENetMultiplayerPeer          # what really went over the wire
	if line and line.host:
		q["sent"] += line.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
		q["got"] += line.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	var m: Node = game.mission
	var me: Node = game.me
	var foes: Array = game.fighters.filter(func(u): return u.team == 0 and u.alive)
	var us: Array = game.fighters.filter(func(u): return u.team == 1 and u.alive)
	us.sort_custom(func(a, b): return a.uid < b.uid)
	print("WIRE %s t=%d step=%d done=%s title=%s | foes=%d uses=%s finds=%d drums=%d crates=%d tasks=%s animal=%s aim=%s | %s | me=%s hp=%d kills=%d downs=%d shots=%d hits=%d" % ["HOST" if host else "FRIEND", int(_probe_t) - 2, m.step, m.done, m.title, foes.size(),
		str(game.uses.map(func(u): return u["id"])), game.finds.items.size(), game.shots.drums.size(), m.crates.size(), str(m.tasks.map(func(t): return t[1])), m.animal_state, str(m.aim.snapped(Vector3.ONE * 5.0)) if m.aim != Vector3.INF else "-",
		" ".join(us.map(func(u): return "%d:%s%s:%s%s" % [u.uid, u.kit_id.left(3), "*" if u.is_player else "", str(Vector2(u.global_position.x, u.global_position.z).round()), "!" if u.downed else ""])),
		str(me.uid) if me else "-", int(me.hp) if me else 0, game.stats["kills"], game.stats["downs"], game.stats["shots"], game.stats["hits"]])
	print("WIRED %s t=%d %s" % ["HOST" if host else "FRIEND", int(_probe_t) - 2, _digest()])
	var bst = game.mission.get("beast")
	if is_instance_valid(bst):
		var own := []
		for n in bst.shares():
			var v = bst.get(n)
			if v is float or v is Vector2 or n in ["hears", "hears_id"]:          # (they change all the time, and the friend sees them a moment later)
				continue
			own.append("%s=%s" % [n, str(v.map(func(x): return x > 0.0 if x is float else x)) if v is Array else str(v)])
		print("WIREB %s t=%d mood=%s act=%s phase=%d hp=%d open=%d reds=%d film=%d at=(%d, %d, %d) %s" % ["HOST" if host else "FRIEND", int(_probe_t) - 2, bst.mood, bst.action, bst.phase, roundi(bst.hp / bst.max_hp * 100.0),
			1 if bst.open_t > 0.0 else 0, game.mission.dangers.size(), 1 if game.mission.filming() else 0, roundi(bst.global_position.x), roundi(bst.global_position.y), roundi(bst.global_position.z), " ".join(own)])
	print("WIREQ %s t=%d jerks=%d/%d snaps=%d delay=%.3f late=%.3f kb=%.1f refused=%d back=%d holds=%d calls=%d sent=%.1f got=%.1f answer=%.3f" % ["HOST" if host else "FRIEND", int(_probe_t) - 2, q["jerks"], q["moves"], q["snaps"], _clock.delay, Net.now - _heard, q["bytes"] / 1024.0, q["refused"], q["back"], q["holds"], game.calls.lines.size(),
		q["sent"] / 1024.0, q["got"] / 1024.0, q["answer"] / maxf(1.0, q["answers"])])
