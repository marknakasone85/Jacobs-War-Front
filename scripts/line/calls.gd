extends Node
## The radio. Every call says something true and useful: who's talking, what they see, where, how far. Nothing is said that
## isn't so any more when the voice gets round to it (each call carries a check). The computer's own voices speak, with
## recorded radio noise under them; the words are on the screen too, and the compass flashes towards what's meant.

const Radio := preload("res://scripts/battle/radio.gd")
const DIRS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
const KEEP := 7.0
const HQ := "Home Plate"
const NUMBERS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
## Shops are said the way people say them.
const SPOKEN := {"Doctor": "doctor's", "Grocer": "grocer's", "Barber": "barber's", "Carpenter": "carpenter's", "Fisher's House": "fisherman's house",
	"Bakery": "bakery", "School": "school", "Cinema": "cinema", "Hotel Aegean": "hotel", "Library": "library", "Pharmacy": "pharmacy", "Bank": "bank",
	"Café": "café", "Garage": "garage", "Workshop": "workshop", "Warehouse": "warehouse", "Stables": "stables", "Barracks": "barracks",
	"Headquarters": "headquarters", "Fish Market": "fish market", "Clock Tower": "clock tower", "Water Tower": "water tower", "Taverna": "taverna"}

var game: Node
var lines: Array = []             # shown on screen: [speaker, text, seconds left, team colour]
var mark := {}                    # {pos, t, text}: the marker and the compass flash
var _queue: Array = []            # {pri, who, text, urge, until, check, mark}
var _cool := {}
var _voices: Array = []
var _voice_of := {}
var _talking := false
var _talk_t := 0.0
var _talk_len := 0.0
var _gap := 0.0
var _noise: AudioStreamPlayer
var _poll := 0.0
var _called := {}                 # enemy uid -> when they were last called out
var _quiet_t := 25.0
var _spoke := false
var mine := false                 # Wi-Fi: what's said now is only for you, not for your friends ("You're taking fire from...")


func setup(g: Node) -> void:
	game = g
	if Settings.radio_english and DisplayServer.get_name() != "headless":
		_voices = Radio.pick_voices(DisplayServer.tts_get_voices())
	_noise = AudioStreamPlayer.new()
	var a: Array = game.bank._sets.get("loop/radio_noise", [])
	if not a.is_empty():
		_noise.stream = a[0]
	_noise.volume_db = -34.0
	_noise.bus = &"UI" if AudioServer.get_bus_index(&"UI") >= 0 else &"Master"
	add_child(_noise)


## "Bakery" -> "bakery"; a plan can say how its own places sound ("spoken").
func _spoken(n: String) -> String:
	var own: Dictionary = game.level_plan.get("spoken", {})
	return str(own.get(n, SPOKEN.get(n, n)))


func _exit_tree() -> void:
	if _spoke:
		DisplayServer.tts_stop()


## Wi-Fi, a friend's computer: the host's radio said this just now.
func hear(who: String, text: String, pri: int, at: Vector3, urge: float) -> void:
	say(who, text, maxi(2, pri), "", 0.0, at, Callable(), urge)


## Something only you should hear.
func to_me(who: String, text: String, pri := 2, key := "", again := 12.0, at := Vector3.INF, check := Callable(), urge := 0.5) -> bool:
	mine = true
	var did := say(who, text, pri, key, again, at, check, urge)
	mine = false
	return did


## pri: 5 story, 4 danger to you, 3 important, 2 useful, 1 small talk. `check` = still true? `at` = the place it's about.
func say(who: String, text: String, pri := 2, key := "", again := 12.0, at := Vector3.INF, check := Callable(), urge := 0.5) -> bool:
	if key != "":
		if game.clock < float(_cool.get(key, -1.0)):
			return false
		_cool[key] = game.clock + again
	if pri <= 1 and (not _queue.is_empty() or _talking):
		return false
	_queue.append({"pri": pri, "who": who, "text": text, "urge": urge, "until": game.clock + (30.0 if pri >= 5 else (7.0 if pri >= 3 else 4.5)),
		"check": check, "at": at, "mine": mine})
	_queue.sort_custom(func(a, b): return int(a["pri"]) > int(b["pri"]))
	while _queue.size() > 5:
		_queue.pop_back()
	# danger to you doesn't wait for somebody's small talk
	if pri == 4 and _talking and _talk_t > 0.5 and int(get_meta("pri", 5)) <= 2:
		DisplayServer.tts_stop()
		_talking = false
	return true


func _process(dt: float) -> void:
	for l in lines:
		l[2] = float(l[2]) - dt
	lines = lines.filter(func(l): return float(l[2]) > 0.0)
	if not mark.is_empty():
		mark["t"] = float(mark["t"]) - dt
		if float(mark["t"]) <= 0.0:
			mark = {}
	_gap -= dt
	if _talking:
		_talk_t += dt
		var on := DisplayServer.tts_is_speaking() if _spoke else _talk_t < _talk_len
		if (on or _talk_t < 0.4) and _talk_t < 14.0:
			Sfx.duck_music(0.4)
		else:
			_talking = false
			_noise.stop()
			_gap = 0.35
	if not _talking and _gap <= 0.0 and not _queue.is_empty():
		var q: Dictionary = _queue.pop_front()
		var ok: bool = game.clock < float(q["until"])
		if ok and (q["check"] as Callable).is_valid():
			ok = bool((q["check"] as Callable).call())
		if ok:
			_speak(q)
	_poll -= dt
	if _poll <= 0.0 and game.playing and (game.wire == null or game.wire.host):
		_poll = 0.4
		_listen()


func _speak(q: Dictionary) -> void:
	var who := str(q["who"])
	var text := str(q["text"])
	if game.wire and game.wire.host and not q["mine"]:
		game.wire.tell("radio", [who, text, int(q["pri"]), q["at"], float(q["urge"])])
	text = _own_words(game.hud.words(text), q["at"])
	set_meta("pri", int(q["pri"]))
	if Settings.has_arg("probe") or Settings.has_arg("probe-radio"):
		print("RADIO t=%.0f [%s] %s" % [game.clock, who, text])
	lines.append([who, text, KEEP + text.length() * 0.04, who == HQ])
	if lines.size() > 4:
		lines.pop_front()
	var at: Vector3 = q["at"]
	if at != Vector3.INF:
		mark = {"pos": at, "t": 6.0, "text": ""}
	_talking = true
	_talk_t = 0.0
	_talk_len = 0.7 + text.length() * 0.055
	if _noise.stream:
		_noise.play()
	Sfx.play2d("ui_click", -16.0)
	if Settings.radio_english and _voices.is_empty() and DisplayServer.get_name() != "headless":
		_voices = Radio.pick_voices(DisplayServer.tts_get_voices())     # switched on in the pause menu
	if _voices.is_empty() or not Settings.radio_english:
		_spoke = false
		return
	_spoke = true
	var vol := int(clampf(Settings.master_volume * 100.0, 0.0, 100.0))
	if Settings.has_arg("tts-volume"):
		vol = clampi(int(Settings.arg("tts-volume")), 0, 100)
	var h := absi(hash(who + "p")) % 10
	DisplayServer.tts_speak(text, str(_voices[_voice(who)]), vol, 0.88 + 0.025 * h, 1.05 + 0.3 * float(q["urge"]), 0, false)


func _voice(who: String) -> int:
	if who == HQ or _voices.size() < 2:
		return 0
	if not _voice_of.has(who):
		_voice_of[who] = 1 + _voice_of.size() % (_voices.size() - 1)
	return int(_voice_of[who])


# ---------------------------------------------------------------- words for places
## Which way it is and how far are different for everybody: with friends the host sends {dir} and {far}, and every computer fills in
## its own.
func _own_words(text: String, at: Vector3) -> String:
	if not "{" in text or at == Vector3.INF:
		return text.replace("{dir}", "over there").replace("{far}", "close")
	var was := mine
	mine = true
	for w in [["{dir}", dir_word(at)], ["{far}", far_word(at)]]:
		var i := text.find(w[0])
		while i >= 0:
			var first: bool = i == 0 or text.substr(maxi(0, i - 2), 2) in ["! ", ". ", "? "]
			text = text.substr(0, i) + (_cap(w[1]) if first else str(w[1])) + text.substr(i + 5)
			i = text.find(w[0])
	mine = was
	return text


func dir_word(p: Vector3) -> String:
	if game.wire and game.wire.host and not mine:
		return "{dir}"
	var from: Vector3 = game.me.global_position if game.me else Vector3.ZERO
	var d := p - from
	return DIRS[posmod(int(round(atan2(d.x, -d.z) / (TAU / 8.0))), 8)]


## "the Bakery, first floor", "the roof of the Bakery", "Baker Street"
func where(p: Vector3) -> String:
	var n: String = game.level.place_name(p)
	if n == "":
		return _beside(p)
	var f: int = game.level.floor_of(p)
	var shown := n
	n = _spoken(n)
	var the := "" if n.ends_with("Street") or n.ends_with("Lane") or n.ends_with("Road") or n.begins_with("the ") else "the "
	if f < 0:
		return the + n
	var floors := 1
	for pl in game.level.places:
		if str(pl["name"]) == shown:
			floors = int(pl.get("floors", 1))
	if f >= floors:
		return "the roof of the " + n
	if floors == 1 or f == 0:
		return the + n
	return "%s%s, %s" % [the, n, "top floor" if f == floors - 1 else "upstairs"]


## In a yard or on a path: "by the Bakery".
func _beside(p: Vector3) -> String:
	var best := ""
	var bd := 13.0
	for pl in game.level.places:
		if str(pl["kind"]) != "building":
			continue
		var b: AABB = pl["box"]
		var q := p.clamp(b.position, b.end)
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < bd:
			bd = d
			best = str(pl["name"])
	return "by the " + _spoken(best) if best != "" else ""


func far_word(p: Vector3) -> String:
	if game.wire and game.wire.host and not mine:
		return "{far}"
	var d: float = game.me.global_position.distance_to(p) if game.me else 0.0
	return "%d meters" % (maxi(1, int(round(d / 5.0))) * 5 if d < 30.0 else int(round(d / 10.0)) * 10)


## Somebody of yours who can see it, or anybody near.
func _voice_for(p: Vector3, not_me: Node = null) -> Node:
	var best: Node = null
	var bk := 1e9
	for s in game.squad():
		if not s.active() or s == not_me or s.is_player:          # (the radio doesn't speak for your friends)
			continue
		var k: float = s.global_position.distance_to(p)
		if k < bk:
			bk = k
			best = s
	return best


static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


static func _pick(a: Array) -> String:
	return str(a[randi() % a.size()])


# ---------------------------------------------------------------- what they notice
func _listen() -> void:
	# somebody of yours sees an enemy nobody has called yet
	for s in game.squad():
		if not s.active() or s.brain == null or not s.brain.sees or s.brain.target == null:
			continue
		var e: Node = s.brain.target
		if not is_instance_valid(e) or not e.active() or game.clock - float(_called.get(e.uid, -99.0)) < 45.0:
			continue
		_contact(s, e)
		return
	_quiet_t -= 0.4
	if _quiet_t <= 0.0:
		_quiet_t = randf_range(28.0, 50.0)
		if game._heat < 0.12:
			var s := _voice_for(game.me.global_position)
			if s:
				say(s.call_sign, _pick(["Too quiet.", "Anybody else smell bread?", "Check your corners.", "Eyes on the windows.", "I don't like this street.",
					"Watch the roofs.", "Stay close. Stay low.", "My boots are full of sand."]), 1, "small", 25.0)


func _up(id: int) -> bool:
	var u: Node = game.by_uid(id)
	return u != null and u.active()


func _is_down(id: int) -> bool:
	var u: Node = game.by_uid(id)
	return u != null and u.downed


## What they call Scorn's people on the radio (the owner's idea): a tango, a hostile, an enemy, now and then plainly a soldier. Never
## the same word twice running. Tests know the word from NAMES.
const NAMES := [["tango", "tangos"], ["hostile", "hostiles"], ["tango", "tangos"], ["enemy", "enemies"], ["hostile", "hostiles"], ["soldier", "soldiers"]]
var _name_i := -1


func _name(n := 1) -> String:
	var i := randi() % NAMES.size()
	while NAMES[i][0] == (NAMES[_name_i][0] if _name_i >= 0 else ""):
		i = randi() % NAMES.size()
	_name_i = i
	return NAMES[i][0 if n == 1 else 1]


func _contact(s: Node, e: Node) -> void:
	var id: int = e.uid
	var group := 0
	for o in game.foes():
		if o.active() and o.global_position.distance_to(e.global_position) < 11.0:
			group += 1
			_called[o.uid] = game.clock
	var p: Vector3 = e.global_position
	var w := where(p)
	var kind: String = e.kit_id
	var who := "one " + _name() if group <= 1 else "%s %s" % [NUMBERS[group] if group < 11 else "a lot of", _name(group)]
	var text := ""
	var pri := 2
	match kind:
		"e_mg":
			text = _pick(["Machine gun, %s! Keep your heads down!", "Machine gun! %s! Stay off the street!"]) % (w if w != "" else dir_word(p))
			pri = 3
		"e_car":
			text = "Armoured car, %s! Rockets, grenades, anything that goes bang!" % (w if w != "" else dir_word(p))
			pri = 4
		"e_armor":
			var what := [_name(), w if w != "" else dir_word(p)]
			text = game.both("Armoured %s, %s! Shoot him in the head!" % what, "Armoured %s, %s! Hit the helmet!" % what)
			pri = 3
		"e_drone":
			text = _pick(["Drone! %s! Shoot it or hide!", "They've got eyes up. Drone, %s!"]) % _cap(dir_word(p))
			pri = 3
		"e_heli":
			text = _pick(["Helicopter, %s, coming in low!", "Bird in the air, %s! Get to that gun!"]) % dir_word(p)
			pri = 4
		"e_truck":
			text = _pick(["Truck, %s! Hostiles in the back! Hit it before they get out!", "Troop truck! %s! Stop that truck!"]) % (w if w != "" else dir_word(p))
			pri = 4
		"e_sniper":
			text = "Sniper, %s! Don't stop moving!" % (w if w != "" else dir_word(p))
			pri = 3
		"e_rocket":
			text = "Rocket launcher, %s! Spread out!" % (w if w != "" else dir_word(p))
			pri = 3
		_:
			if w == "":
				text = _pick(["Contact %s! %s, %s!" % [dir_word(p), _cap(who), far_word(p)], "%s, %s, %s!" % [_cap(who), dir_word(p), far_word(p)], "Eyes on %s! %s, %s!" % [who, _cap(dir_word(p)), far_word(p)]])
			else:
				text = _pick(["Contact %s! %s, %s, %s!" % [dir_word(p), _cap(who), w, far_word(p)], "%s, %s! %s, %s!" % [_cap(who), w, _cap(dir_word(p)), far_word(p)],
					"I see %s, %s. %s." % [who, w, _cap(far_word(p))], "Eyes on %s, %s! %s!" % [who, w, _cap(far_word(p))]])
	say(s.call_sign, text, pri, "contact", 5.0, p, func(): return _up(id), 0.7)


func on_shot_at(e: Node) -> void:
	if e == null or not is_instance_valid(e):
		return
	var id: int = e.uid
	var p: Vector3 = e.global_position
	var w := where(p)
	var s := _voice_for(game.me.global_position)
	if s == null or w == "":
		return
	w = w.replace("by the ", "beside the ") if w.begins_with("by ") else w
	var up: bool = p.y > game.me.global_position.y + 2.5
	var t := _pick(["You're taking fire from %s!", "Shooter, %s! Get down!", "They're shooting at you from %s!", _cap(_name()) + ", %s! He's got you in his sights!"]) % w
	if up and randf() < 0.5:
		t = "Look up! Shooter, %s!" % w
	to_me(s.call_sign, t, 4, "shotat", 13.0, p, func(): return _up(id) and (game.clock - game.me.last_hit_t < 9.0 or game.me.suppressed > 0.1), 0.9)
	_called[e.uid] = game.clock


func on_flank(u: Node, p: Vector3) -> void:
	var id: int = u.uid
	var s := _voice_for(p)
	if s and s.global_position.distance_to(u.global_position) < 55.0 and game.can_see(s, u):
		var w := where(p)
		say(s.call_sign, "They're going round us, %s side!%s" % [dir_word(p), (" Watch %s!" % w) if w != "" else ""], 3, "flank", 18.0, p,
			func(): return _up(id), 0.8)


func on_hurt(u: Node, from: Vector3, _s: Node) -> void:
	var id: int = u.uid
	if u.team != 1 or u.is_player or u.hp <= 0.0 or u.hp > u.max_hp * 0.55:
		return
	var w := where(from)
	say(u.call_sign, _pick(["Close one! I'm all right!", "Taking fire%s!" % ((" from " + w) if w != "" else ""), "Still standing!"]), 2, "hurt", 11.0,
		u.global_position, func(): return _up(id), 0.9)


func on_down(u: Node) -> void:
	var id: int = u.uid
	var w := where(u.global_position)
	if u == game.me:
		var m := _medic()
		if m:
			to_me(m.call_sign, _pick(["I'm coming! Sit tight!", "On my way! Don't get up yet!", "Hold on, I'm coming to you!"]), 4, "medown", 3.0, Vector3.INF, Callable(), 0.9)
		return
	if game.wire and not game.wire.host:
		return
	var there := (" " + _cap(w) + "!") if w != "" else ""
	say(u.call_sign, game.both(_pick(["I'm hit! I'm bleeding!%s", "Medic!%s", "I'm down! I need help!%s"]) % there, _pick(["I'm down! Somebody help me up!%s", "Medic!%s", "I'm down! I need a hand!%s"]) % there), 4, "", 0.0, u.global_position,
		func(): return _is_down(id), 1.0)


func _medic() -> Node:
	for s in game.squad():
		if s.kit_id == "medic" and s.active() and not s.is_player:
			return s
	return _voice_for(game.me.global_position)


func on_revived(by: Node, u: Node) -> void:
	if by.is_player and u.is_player:          # two children in one room say it themselves
		return
	if by.is_player:
		say(u.call_sign, _pick(["Thanks. I owe you one.", "I'm up. Let's go.", "Took you long enough."]), 2, "", 0.0)
	else:
		say(by.call_sign, _pick(["Up you get. You owe me one.", "Drink some water. You're fine.", "There. Good as new, nearly."]), 2, "", 0.0)


func on_dead(u: Node, s: Node, how: String) -> void:
	if u.team == 1:
		var f := _voice_for(u.global_position, u)
		if f:
			say(f.call_sign, game.both(_pick(["We lost %s. Keep moving.", "%s's gone. Do it for them."]) % u.call_sign, _pick(["%s is out for this round. We'll pick them up later.", "%s is sitting this one out. Keep moving."]) % u.call_sign), 4, "", 0.0)
		return
	if u.kit_id in ["e_car", "e_truck", "e_heli"]:
		var f3 := _voice_for(game.me.global_position)
		if f3:
			say(f3.call_sign, _pick(["The %s is finished!", "Scratch one %s!", "That %s isn't going anywhere!"]) % str({"e_truck": "truck", "e_heli": "helicopter"}.get(u.kit_id, "armoured car")), 3, "wreck", 3.0, u.global_position)
		return
	if how == "sloth":
		var f5 := _voice_for(game.me.global_position)
		if f5:
			say(f5.call_sign, _pick(["He never saw it coming. Nobody ever does.", "I felt that from here.", "Slowest slap in the world. Hardest, too.", "Good night!", "Do it again! Do it again!"]), 3, "slap", 5.0)
		return
	if how == "gorilla":
		var f4 := _voice_for(game.me.global_position)
		if f4:
			say(f4.call_sign, _pick(["That one can fly!", "I almost feel sorry for them. Almost.", "Remind me never to steal his banana.", "Did you see that throw?", "They're running! They're all running!"]), 2, "ape", 7.0)
		return
	if s and s.is_player:
		if s == game.me:
			praise(how)
	elif s and s.team == 1 and randf() < 0.22:
		say(s.call_sign, _pick(["Tango down!", "Got one!", "Hostile down.", "That's one.", "Scratch one tango!"]), 1, "kill", 14.0)


func praise(how: String) -> void:
	var f2 := _voice_for(game.me.global_position)
	if f2 and randf() < 0.3:
		to_me(f2.call_sign, _pick(["Bullseye!", "Nice one!", "Great shot."] if how == "head" else ["Tango down!", "Got him!", "One less.", "Hostile down. Nice."]), 1, "praise", 16.0)


func on_awake(_u: Node) -> void:
	pass


func on_reload(u: Node) -> void:
	if u.team == 1 and not u.is_player and u.brain and u.brain.sees:
		say(u.call_sign, "Reloading! Cover me!", 1, "reload", 24.0)


func on_grenade(u: Node) -> void:
	if u.team == 0:
		if u.global_position.distance_to(game.me.global_position) < 30.0:
			var s := _voice_for(game.me.global_position)
			if s:
				to_me(s.call_sign, _pick(["Grenade! Move!", "Grenade! Get out of there!"]), 4, "grenade", 4.0, Vector3.INF, Callable(), 1.0)
	elif not u.is_player and not u.copy:
		say(u.call_sign, "Throwing a grenade!", 2, "frag", 9.0)


func on_drum(p: Vector3) -> void:
	var s := _voice_for(p)
	if s:
		say(s.call_sign, _pick(["Whoa! There goes the fuel!", "Remind me not to stand next to those.", "Ha! Did you see that?"]), 1, "drum", 20.0)


func on_wall(p: Vector3) -> void:
	if game.wire and not game.wire.host:
		return
	var s := _voice_for(p)
	var w := where(p)
	if s and w != "":
		say(s.call_sign, "New door, %s!" % w, 2, "wall", 20.0, p)


func on_boom() -> void:
	pass


## Your quick calls (T), or a friend's (`by`). The squad does it, or says why not.
func answer(what: String, by: Node = null) -> void:
	if game.wire and not game.wire.host:
		game.wire.ask("answer", [what])
		return
	if by == null:
		by = game.me
	var s := _voice_for(by.global_position)
	match what:
		"help":
			game.orders.recall("all")
			if s:
				say(s.call_sign, _pick(["On my way, %s!", "Coming to you, %s!"]) % by.call_sign, 3, "", 0.0)
		"hold":
			game.orders.recall("all")
			for u in game.squad():
				if u.brain:
					u.brain.holding = by.global_position
			if s:
				say(s.call_sign, "Holding %s." % (where(by.global_position) if where(by.global_position) != "" else "here"), 3, "", 0.0)
		"attack":
			game.orders.recall("all")
			if s:
				say(s.call_sign, _pick(["Moving up!", "Right behind you!", "Let's go!"]), 3, "", 0.0)
		"medic":
			var m := _medic()
			if m:
				say(m.call_sign, "Everybody's on their feet. Where are you?" if not game.fighters.any(func(o): return o.team == 1 and o.downed) else "I'm coming!", 3, "", 0.0)
