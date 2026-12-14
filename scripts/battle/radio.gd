extends Node
## Your team's radio: short calls made automatically from what's really happening ("Enemy tank spotted near
## flag C!", "I'm hit!", "Flag B is ours!", "Missile! Popping flares!"). Only your own team talks to you.
## Each call shows in the radio feed (hud.gd draws `lines`) and is spoken: in real English with the computer's own
## voices (text-to-speech, `Settings.radio_english`, on by default), or else by the made-up-words radio voice
## (Sfx.radio). The same soldier always has the same voice (from their callsign); HQ always has the best one.

const GD := preload("res://scripts/data/game_data.gd")

const GAP := 3.4                  # at least this many seconds between two calls
const KEEP := 9.0                 # a line stays in the feed this long
const STALE := 9.0                # a waiting call older than this is dropped (unless it's urgent)
const TALK_MAX := 14.0            # the longest a spoken call may hold the radio (if the voice never says it's done)
## The computer's joke voices (and the old robot ones) are left out: the radio should sound like people.
const SILLY := ["albert", "bad news", "bahh", "bells", "boing", "bubbles", "cellos", "fred", "good news", "grandma",
	"grandpa", "jester", "junior", "kathy", "organ", "princess", "ralph", "superstar", "trinoids", "whisper", "wobble",
	"zarvox"]

var battle: Node
var lines: Array = []             # [speaker, text, team (-1 = HQ), time left]
var _queue: Array = []            # [priority, speaker, text, team, urgency]
var _gap := 0.0
var _cool := {}                   # key -> time it may be said again
var _poll := 0.0
var _hp := {}                     # uid -> last health share (to hear "I'm hit")
var _seen := {}                   # enemy uid -> true once someone called it out
var _move_t := 18.0
var _flags_behind_t := 0.0
var _ticket_said := {}
var _started := false
var _rng := RandomNumberGenerator.new()
static var _voices: Array = []    # English voice ids, best first (read once)
static var _voices_read := false
var _talking := false             # the computer's voice is reading a call now
var _talk_t := 0.0
var _spoke := false               # this battle used the computer's voice (stopped when the battle ends)
var _voice_of := {}               # callsign -> index in _voices (kept for the battle)


func setup(b: Node) -> void:
	battle = b
	_rng.randomize()


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Queue a call. priority: 3 urgent (missiles, flags), 2 normal, 1 chatter. key + again = don't repeat too often.
func say(speaker: String, text: String, team: int, priority := 2, key := "", again := 20.0, urgency := 0.5) -> void:
	if key != "":
		if now() < float(_cool.get(key, 0.0)):
			return
		_cool[key] = now() + again
	for q in _queue:
		if q[2] == text:
			return
	if priority <= 1 and (not _queue.is_empty() or _talking):
		return      # small talk only when the radio is quiet
	_queue.append([priority, speaker, text, team, urgency, now()])
	_queue.sort_custom(func(a, b): return a[0] > b[0])
	while _queue.size() > 3:
		_queue.pop_back()


func _process(dt: float) -> void:
	for l in lines:
		l[3] -= dt
	lines = lines.filter(func(l): return l[3] > 0.0)
	_gap -= dt
	if _talking:
		# the next call waits until the computer's voice has finished this one; the music stays down meanwhile
		_talk_t += dt
		if (_talk_t < 0.4 or DisplayServer.tts_is_speaking()) and _talk_t < TALK_MAX:
			Sfx.duck_music(0.4)
		else:
			_talking = false
			if Settings.has_arg("probe-radio"):
				print("RADIODONE t=%.1f talked=%.1f s" % [battle.clock, _talk_t])
			Sfx.play2d("ui_click", -18.0)     # the radio button let go
			_gap = maxf(_gap, 0.7)
	if _gap <= 0.0 and not _talking and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		if int(q[0]) >= 3 or now() - float(q[5]) < STALE:
			_speak(str(q[1]), str(q[2]), int(q[3]), float(q[4]))
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.5
		if battle.state == "playing" and battle.my_team() >= 0:
			_listen()


func _speak(speaker: String, text: String, team: int, urgency: float) -> void:
	if Settings.has_arg("probe-radio"):
		print("RADIO t=%.0f [%s] %s" % [battle.clock, speaker, text])
	lines.append([speaker, text, team, KEEP])
	if lines.size() > 5:
		lines.pop_front()
	var length := 1.6 + text.length() * 0.055
	if _english_ok():
		_say_english(speaker, text, urgency)
		length = 0.0                          # _process holds the next call until this one is spoken
	elif Sfx.has_method("radio"):
		var r = Sfx.radio(absi(hash(speaker)) % 12, text, urgency)
		if typeof(r) == TYPE_FLOAT and r > 0.0:
			length = r
	else:
		Sfx.play2d("ui_click", -12.0)
	_gap = maxf(GAP, length * 0.8)


# ---------------------------------------------------------------- real English (the computer's text-to-speech)
## True when calls are read out in English: the setting is on, the sound isn't muted (the --cine screenshot director
## mutes it), there's a screen (not --headless) and the computer has English voices (Macs and Windows PCs do; Linux
## needs speech-dispatcher). Otherwise the made-up-words radio voice talks.
func _english_ok() -> bool:
	if not Settings.radio_english or DisplayServer.get_name() == "headless" or AudioServer.is_bus_mute(0):
		return false
	if battle and battle.get("cine") != null:
		return false
	if not _voices_read:
		_voices_read = true
		_voices = pick_voices(DisplayServer.tts_get_voices())
		if Settings.has_arg("probe-radio"):
			print("RADIOVOICES n=%d %s" % [_voices.size(), ", ".join(_voices)])
	return not _voices.is_empty()


## The English voices worth using, best first: no joke voices; the downloadable "premium" and "enhanced" voices first,
## then American, then the rest; the robotic "Eloquence" voices only if there are fewer than three others.
static func pick_voices(all: Array) -> Array:
	var good := []
	var robotic := []
	for v in all:
		if typeof(v) != TYPE_DICTIONARY:
			continue
		var id := str(v.get("id", ""))
		var lang := str(v.get("language", "")).to_lower()
		var nm := str(v.get("name", "")).to_lower()
		if id == "" or not lang.begins_with("en"):
			continue
		var silly := false
		for w in SILLY:
			if nm == w or nm.begins_with(w + " ") or id.to_lower().ends_with("." + w):
				silly = true
				break
		if silly:
			continue
		var low := id.to_lower()
		var score := 0
		if "premium" in low:
			score += 20
		elif "enhanced" in low:
			score += 10
		elif "super-compact" in low:
			score -= 5                     # the smallest, roughest Mac voices go last
		if lang.replace("-", "_").begins_with("en_us"):
			score += 1
		var entry := [score, id]
		if "eloquence" in low:
			robotic.append(entry)
		else:
			good.append(entry)
	if good.size() < 3:
		good.append_array(robotic)
	good.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
	var out := []
	for e in good:
		out.append(e[1])
	return out


## Reads one call with the computer's voice: a radio click, then the words ("350 m" as "350 meters"; now and then
## the callsign first, like a real radio call), faster when it's urgent. HQ has the first voice, each soldier one of
## the others (from their callsign).
func _say_english(speaker: String, text: String, urgency: float) -> void:
	var voice: String = _voices[_voice_index(speaker)]
	var words := RegEx.create_from_string("(\\d+) m\\b").sub(text, "$1 meters", true)
	if speaker != "HQ" and _rng.randf() < 0.35:
		words = speaker + " here. " + words
	var rate := 1.05 + 0.25 * clampf(urgency, 0.0, 1.0)
	var pitch := 0.9 + 0.02 * float(absi(hash(speaker + "p")) % 10)
	var vol := int(clampf(Settings.master_volume * 100.0, 0.0, 100.0))
	if Settings.has_arg("tts-volume"):
		vol = clampi(int(Settings.arg("tts-volume")), 0, 100)     # tests: 0 = silent (it still "talks")
	if Settings.has_arg("probe-radio"):
		print("RADIOSAY t=%.1f voice=%s rate=%.2f pitch=%.2f \"%s\"" % [battle.clock, voice, rate, pitch, words])
	Sfx.play2d("ui_click", -14.0)             # the radio button pressed
	DisplayServer.tts_speak(words, voice, vol, pitch, rate, 0, false)
	Sfx.duck_music(0.6)
	_talking = true
	_talk_t = 0.0
	_spoke = true


## HQ has the first voice. A soldier keeps the voice they first got; a new callsign gets the voice fewest others
## have (starting from the one its name picks), so soldiers talking one after another sound different.
func _voice_index(speaker: String) -> int:
	var n := _voices.size()
	if speaker == "HQ" or n < 2:
		return 0
	if _voice_of.has(speaker):
		return int(_voice_of[speaker])
	var used := {}
	for k in _voice_of:
		used[_voice_of[k]] = int(used.get(_voice_of[k], 0)) + 1
	var start := absi(hash(speaker)) % (n - 1)
	var best := 1 + start
	for j in range(n - 1):
		var i := 1 + (start + j) % (n - 1)
		if int(used.get(i, 0)) < int(used.get(best, 0)):
			best = i
	_voice_of[speaker] = best
	return best


func _exit_tree() -> void:
	if _spoke:
		DisplayServer.tts_stop()


## Which way something is from where you look, the way soldiers call it: front, right, left or rear.
func _dir(p: Vector3) -> String:
	var cam: Camera3D = battle.cam_rig.cam
	var local := cam.global_transform.affine_inverse() * p
	if local.z > 0.0 and absf(local.x) < absf(local.z):
		return "rear"
	if absf(local.x) > absf(local.z) * 0.8:
		return "right" if local.x > 0.0 else "left"
	return "front"


# ---------------------------------------------------------------- what the team says
func _mine() -> int:
	return int(battle.my_team())


func _friends() -> Array:
	var out := []
	var me = battle.my_unit()
	for uid in battle.units:
		var u = battle.units[uid]
		if is_instance_valid(u) and u.alive and int(u.team) == _mine() and u != me and not (u.is_vehicle and u.empty):
			out.append(u)
	return out


func _near_friend(p: Vector3) -> Node:
	var best = null
	var bd := 1e9
	for f in _friends():
		var d: float = f.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = f
	return best


## Where something is, in words: "near flag C", or in Force on Force "ahead of you, 400 m".
func _where(p: Vector3) -> String:
	if not battle.force:
		return "near flag %s" % _flag_near(p)
	var me = battle.my_unit()
	var cam: Camera3D = battle.cam_rig.cam
	var from: Vector3 = me.global_position if me else cam.global_position
	var d := int(from.distance_to(p) / 50.0) * 50
	var local := cam.global_transform.affine_inverse() * p
	var side := "ahead of you"
	if local.z > 0.0 and absf(local.x) < absf(local.z):
		side = "behind you"
	elif absf(local.x) > absf(local.z) * 0.8:
		side = "to your right" if local.x > 0.0 else "to your left"
	return "%s, %d m" % [side, maxi(d, 50)]


func _flag_near(p: Vector3) -> String:
	var best := -1
	var bd := 1e9
	for i in range(battle.terrain.flags.size()):
		var d: float = p.distance_to(battle.terrain.flags[i])
		if d < bd:
			bd = d
			best = i
	return "ABCDE"[best] if best >= 0 else "A"


static func _what(u: Node) -> String:
	if u.get("is_monster") == true:
		return str(u.pname)
	if not u.is_vehicle:
		return "soldiers"
	match str(u.data.get("role", "")):
		"tank": return "tank"
		"ifv", "apc": return "armour"
		"jeep": return "jeep"
		"aa": return "anti-air"
		"attack_heli", "scout_heli": return "helicopter"
		"fighter", "attack_jet": return "jet"
	return "vehicle"


## The battle starts: HQ sends everyone off.
func start() -> void:
	if _started:
		return
	_started = true
	if battle.assault:
		say("HQ", "All units, take the town! Clear every building, and watch the windows and rooftops!", -1, 3, "start", 999.0, 0.8)
		return
	if battle.monster_stage >= 0:
		var names := []
		for m in battle.monsters:
			names.append(str(m.pname))
		say("HQ", "All units! %s %s coming! Hit the glowing weak spot!" % [" and ".join(names), "is" if names.size() == 1 else "are"], -1, 3, "start", 999.0, 0.8)
	elif battle.force:
		say("HQ", "All units, advance and destroy the enemy! Go, go, go!", -1, 3, "start", 999.0, 0.7)
	else:
		say("HQ", "All units, take the flags! Go, go, go!", -1, 3, "start", 999.0, 0.7)


## Called for every kill (host and Wi-Fi friends alike).
func on_kill(victim: Node, killer_name: String, killer_team: int, how: String) -> void:
	if victim == null or not is_instance_valid(victim):
		return
	var mine := _mine()
	var vt := int(victim.team)
	var me = battle.my_unit()
	if victim.get("is_monster") == true:
		say("HQ", _pick(["%s is down! Outstanding work!", "We got %s! It's down!", "%s is finished! Great job, everybody!"]) % str(victim.pname), -1, 4, "", 0.0, 0.9)
		return
	if how == "last_stand":
		var lw := _what(victim)
		if vt == mine and victim != me:
			say(str(victim.pname), _pick(["They're all around me! Last stand! Get clear!", "I'm going out fighting! Stay back!", "Last stand! Everybody get clear!"]), mine, 3, "laststand", 6.0, 1.0)
		elif vt != mine:
			var lf := _near_friend(victim.global_position)
			say(str(lf.pname) if lf else "HQ", _pick(["Whoa! That enemy %s just blew itself up!" % lw, "Enemy %s blew up its own ammo! Check your health!" % lw]), mine if lf else -1, 2, "laststand_e", 10.0, 0.8)
		return
	if vt == mine and victim != me:
		if not victim.is_vehicle:
			var f := _near_friend(victim.global_position)
			if f and _rng.randf() < 0.5:
				say(str(f.pname), _pick(["Man down! We lost %s!" % str(victim.pname), "%s is down!" % str(victim.pname)]), mine, 2, "down", 12.0, 0.8)
			else:
				say(str(victim.pname), _pick(["I'm down! I'm down!", "I'm hit! Going down!", "They got me!"]), mine, 2, "down", 12.0, 0.8)
		else:
			var f := _near_friend(victim.global_position)
			var who: String = str(f.pname) if f else "HQ"
			var w := _what(victim)
			if how == "ammo":
				say(who, "Our %s just blew up! Watch out for their guns!" % w, mine if f else -1, 2, "lost_" + w, 15.0, 0.8)
			else:
				var opts := ["We lost a %s!" % w, "Our %s is down!" % w, "%s down %s!" % [w.capitalize(), _where(victim.global_position)]]
				say(who, _pick(opts), mine if f else -1, 2, "lost_" + w, 15.0, 0.7)
	elif vt != mine and killer_team == mine and killer_name != "":
		var w := _what(victim)
		var line := ""
		if w == "jet" or w == "helicopter":
			line = _pick(["Splash one! Enemy %s down!" % w, "Got the %s! It's going down!" % w])
		elif w == "soldiers":
			line = _pick(["Target down!", "Got him!", "Enemy soldier down!"])
		else:
			line = _pick(["Enemy %s destroyed!" % w, "Direct hit! %s is burning!" % w.capitalize(), "Got that %s!" % w])
		if me and killer_name == str(me.pname):
			var f := _near_friend(me.global_position)
			if f and _rng.randf() < 0.5:
				say(str(f.pname), _pick(["Nice shot!", "Great shot, %s!" % killer_name, "Good kill!"]), mine, 1, "praise", 20.0, 0.4)
		else:
			say(killer_name, line, mine, 1, "kill_" + w, 14.0, 0.6)


func _pick(options: Array) -> String:
	return str(options[_rng.randi() % options.size()])


## A flag changed hands (host and friends alike).
func on_flag(i: int, old: int, now_owner: int) -> void:
	var mine := _mine()
	var letter := "ABCDE"[i]
	var fp: Vector3 = battle.terrain.flags[i]
	var f := _near_friend(fp)
	var who: String = str(f.pname) if f and f.global_position.distance_to(fp) < 120.0 else "HQ"
	var team := mine if who != "HQ" else -1
	if now_owner == mine:
		say(who, _pick(["Flag %s is ours!", "We took flag %s!", "Flag %s captured!"]) % letter, team, 3, "", 0.0, 0.6)
	elif old == mine:
		say("HQ", _pick(["We lost flag %s! Take it back!", "Flag %s is lost! Get back there!"]) % letter, -1, 3, "", 0.0, 0.8)
	elif now_owner >= 0 and now_owner != mine:
		say("HQ", "The enemy took flag %s!" % letter, -1, 2, "", 0.0, 0.6)


## Every half second: listen for things worth a call.
func _listen() -> void:
	var mine := _mine()
	var me = battle.my_unit()
	var my_p: Vector3 = me.global_position if me else battle.terrain.bases[mine]
	var friends := _friends()
	# taking fire: a teammate near you lost a lot of health quickly
	for f in friends:
		var share: float = f.hp / maxf(1.0, f.max_hp)
		var before := float(_hp.get(int(f.uid), share))
		_hp[int(f.uid)] = share
		if before - share > 0.18 and f.global_position.distance_to(my_p) < 700.0:
			var line := _pick(["Taking fire!", "I'm hit!", "I'm taking hits, help!", "Under fire %s!" % _where(f.global_position)])
			if f.is_vehicle and f.air:
				line = _pick(["I'm hit! Losing altitude!", "Taking ground fire!"])
			say(str(f.pname), line, mine, 2, "hit_" + str(f.uid), 15.0, 0.9)
			break
	# missiles chasing our aircraft
	for f in friends:
		if f.is_vehicle and f.air and float(f.missile_warn) > 0.0:
			say(str(f.pname), _pick(["Missile! Missile! Popping flares!", "Missile on my tail!"]), mine, 3, "missile_" + str(f.uid), 10.0, 1.0)
			break
	# newly spotted enemy armour and aircraft
	var spotted: Dictionary = battle.hud._spotted
	for uid in spotted:
		if _seen.has(uid):
			continue
		var e = battle.units.get(uid)
		if e == null or not is_instance_valid(e):
			_seen[uid] = true
			continue
		var w := _what(e)
		if w == "soldiers" or w == "jeep":
			# enemy soldiers and jeeps get a call once they're close to you: "Contact left! Infantry, 150 m!"
			if me and e.global_position.distance_to(my_p) < 260.0:
				_seen[uid] = true
				_contact(e, w, my_p)
			continue
		_seen[uid] = true
		var f := _near_friend(e.global_position)
		var who: String = str(f.pname) if f else "HQ"
		var line := "Enemy %s spotted %s!" % [w, _where(e.global_position)]
		if e.get("is_monster") == true:
			line = _pick(["Here it comes! %s, %s!", "I see %s %s! It's huge!"]) % [w, _where(e.global_position)]
		if w == "jet":
			line = _pick(["Enemy jets inbound!", "Enemy jet overhead! Anti-air, get on it!"])
		elif w == "helicopter":
			line = _pick(["Enemy helicopter %s!" % _where(e.global_position), "Enemy chopper! Shoot it down!"])
		say(who, line, mine if f else -1, 2, "spot_" + w, 22.0, 0.6)
	# someone heading for a flag (now and then)
	_move_t -= 0.5
	if _move_t <= 0.0 and not friends.is_empty():
		_move_t = _rng.randf_range(22.0, 38.0)
		var f = friends[_rng.randi() % friends.size()]
		if battle.monster_stage >= 0:
			say(str(f.pname), _pick(["Keep your distance from that thing!", "Aim for the glowing spot!", "Reloading! Keep it busy!", "Moving round its side!", "It's so big!", "Stay spread out!"]), mine, 1, "", 0.0, 0.4)
		elif battle.assault:
			say(str(f.pname), _pick(["Watch the windows!", "Eyes up, they're on the roofs!", "Moving to the next building!",
				"Covering fire!", "Keep moving, keep moving!", "Reloading, cover me!", "Clear the street!", "On me, let's go!"]), mine, 1, "", 0.0, 0.5)
		elif battle.force:
			say(str(f.pname), _pick(["Moving up!", "Pushing forward!", "Holding the line!", "Advancing, cover me!", "On my way to the front!",
				"Move out!", "Covering fire!", "Light 'em up!", "Keep moving, keep moving!", "Engaging!", "On me, let's go!",
				"Reloading, cover me!"]), mine, 1, "", 0.0, 0.5)
		elif f.bot and f.bot.goal_flag >= 0:
			var letter := "ABCDE"[int(f.bot.goal_flag)]
			var line := _pick(["Moving to flag %s!" % letter, "Pushing up to flag %s!" % letter, "On my way to %s!" % letter, "Heading for flag %s, cover me!" % letter])
			if int(battle.flag_owner[int(f.bot.goal_flag)]) == mine:
				line = _pick(["Holding flag %s." % letter, "Defending flag %s!" % letter])
			say(str(f.pname), line, mine, 1, "", 0.0, 0.4)
	# capturing a flag with teammates there
	for i in range(battle.terrain.flags.size()):
		if int(battle.flag_owner[i]) == mine:
			continue
		var fp: Vector3 = battle.terrain.flags[i]
		var p := float(battle.flag_prog[i]) * (1.0 if mine == 1 else -1.0)
		if p > 0.05 and p < 0.6:
			var f := _near_friend(fp)
			if f and f.global_position.distance_to(fp) < GD.FLAG_RADIUS + 5.0:
				say(str(f.pname), "Capturing flag %s, cover me!" % "ABCDE"[i], mine, 2, "cap_" + str(i), 45.0, 0.6)
	# HQ: how the battle is going
	var held := [0, 0]
	for o in battle.flag_owner:
		if int(o) >= 0:
			held[int(o)] += 1
	if held[1 - mine] > held[mine]:
		_flags_behind_t += 0.5
		if _flags_behind_t > 30.0:
			_flags_behind_t = 0.0
			say("HQ", "They hold more flags than us! Take one back!", -1, 2, "behind", 60.0, 0.7)
	else:
		_flags_behind_t = 0.0
	var start := float(GD.FORCE_TICKETS if battle.force else GD.TICKETS)
	if battle.monster_stage >= 0:
		start = float(GD.monster_stage(battle.monster_stage)["tickets"])
		for m in battle.monsters:
			if is_instance_valid(m) and m.alive and m.hp < m.max_hp * 0.25 and not _ticket_said.has("low%d" % int(m.uid)):
				_ticket_said["low%d" % int(m.uid)] = true
				say("HQ", "%s is almost finished! Keep hitting it!" % str(m.pname), -1, 3, "", 0.0, 0.8)
	for share in [0.33, 0.15]:
		var t: float = start * float(share)
		if float(battle.tickets[mine]) < t and not _ticket_said.has("m%s" % share):
			_ticket_said["m%s" % share] = true
			say("HQ", "We're running low on reinforcements! %s" % ("Stay alive out there!" if battle.force else "Hold those flags!"), -1, 3, "", 0.0, 0.8)
		if battle.monster_stage < 0 and float(battle.tickets[1 - mine]) < t and not _ticket_said.has("e%s" % share):
			_ticket_said["e%s" % share] = true
			say("HQ", "The enemy is almost beaten! Keep pushing!", -1, 3, "", 0.0, 0.7)


## An enemy soldier or jeep close to you, called out the way soldiers do: which way (from where you look) and how far.
func _contact(e: Node, w: String, my_p: Vector3) -> void:
	var mine := _mine()
	var dd := maxi(25, int(e.global_position.distance_to(my_p) / 25.0) * 25)
	var side := _dir(e.global_position)
	var what := "Enemy jeep" if w == "jeep" else "Infantry"
	var opts := ["Contact %s! %s, %d m!" % [side, what, dd], "%s, %s! Engage!" % [what, side],
		"Contact %s, %d m! Light 'em up!" % [side, dd]]
	if battle.assault and w == "soldiers":
		opts = ["Contact %s! Enemy in the windows, %d m!" % [side, dd], "Watch the windows! Contact %s!" % side,
			"Contact %s, %d m! They're in the buildings!" % [side, dd]]
	var f := _near_friend(e.global_position)
	say(str(f.pname) if f else "HQ", _pick(opts), mine if f else -1, 2, "contact", 16.0, 0.8)


## The monster did something worth a shout (host): roared, got angry, landed, is about to burst up...
func on_monster(m: Node, what: String) -> void:
	var mine := _mine()
	var f := _near_friend(m.global_position)
	var who: String = str(f.pname) if f else "HQ"
	var team := mine if f else -1
	match what:
		"roar":
			say(who, _pick(["Did you hear that?!", "It's roaring! Here it comes!", "Whoa! Cover your ears!"]), team, 2, "roar", 40.0, 0.8)
		"rage":
			say("HQ", "%s is angry now! It'll be faster: stay sharp and keep moving!" % str(m.pname), -1, 3, "", 0.0, 0.9)
		"land":
			say(who, "It's landing! Everybody shoot it now!", team, 3, "land", 30.0, 0.9)
		"burst":
			say(who, "The ground's shaking! It's coming up! Move, move!", team, 3, "burst", 20.0, 1.0)
		"dig":
			say(who, "It's digging back down! Watch the ground!", team, 2, "dig", 30.0, 0.7)


## City Assault: a building cleared, a building coming down (host and friends).
func on_town(what: String, p: Vector3) -> void:
	var mine := _mine()
	var f := _near_friend(p)
	var who: String = str(f.pname) if f and f.global_position.distance_to(p) < 400.0 else "HQ"
	var team := mine if who != "HQ" else -1
	match what:
		"clear":
			say(who, _pick(["Building clear! Moving to the next one!", "That building's clear!", "Clear! On to the next!"]), team, 3, "clear", 4.0, 0.7)
		"collapse":
			say(who, _pick(["That building's coming down!", "It's collapsing! Whoa!", "Building down!"]), team, 3, "collapse", 6.0, 0.9)
