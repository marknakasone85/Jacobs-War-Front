extends Control
## PLAY TOGETHER, over the start screen: everybody on the same home Wi-Fi. One of you hosts; on the other computers the game shows up
## by itself and one press joins it. No code, nothing to type. Then the lobby: who's here, who is which soldier, and START.
##   setup()   signal closed        picks(v): the five soldiers and who has them (also on the page after a level)
##
## Tests: --wifi-host  --wifi-join=IP  --wifi-find (presses JOIN on the first game found)  --people=N (the host starts when so many are here)

signal closed

const G := preload("res://scripts/line/guns.gd")
const Levels := preload("res://scripts/line/levels.gd")
const Quick := preload("res://scripts/line/mission_quick.gd")
const Beasts := preload("res://scripts/line/beasts.gd")
const Version := preload("res://scripts/line/version.gd")
const GOLD := Color(1.0, 0.82, 0.38)
const INK := Color(0.93, 0.93, 0.9)
const GREEN := Color(0.6, 1.0, 0.55)
const ORANGE := Color(1.0, 0.75, 0.45)

var _box: VBoxContainer
var _status: Label
var _page := ""
var _list: VBoxContainer           # the games found
var _who: VBoxContainer            # the people here
var _what: Label                   # which level
var _about: Label                  # what your soldier is good at
var _cards: Array = []
var _t := 0.0
var _went := false
static var tested := false          # tests: the flags count once, not every time the start screen comes back
var _word := ""
var _against: HBoxContainer
var _prey: HBoxContainer
var _where: HBoxContainer
var _ask_t := 0.0                  # the first time: seconds until it really looks round
var _deaf: Label


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.02, 0.82)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 170)
	m.add_theme_constant_override("margin_top", 44)
	m.add_theme_constant_override("margin_bottom", 72)          # (a Mac's Dock pops up at the very bottom)
	add_child(m)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	m.add_child(_box)
	Net.roster_changed.connect(_changed)
	Net.hosts_changed.connect(_changed)
	Net.status.connect(_say)
	_show("lobby" if Net.is_online() else "find")
	if not Net.is_online() and not tested:
		tested = true
		if Settings.has_arg("wifi-host"):
			_host()
		elif Settings.has_arg("wifi-join"):
			_say(Net.join_game(Settings.arg("wifi-join")))


func _exit_tree() -> void:
	Net.scan_on = false


func _say(t: String) -> void:
	_word = t
	if _status and is_instance_valid(_status):
		_status.text = t


func _process(dt: float) -> void:
	# in, or out again: the right page by itself
	if Net.is_online() and _page != "lobby" and Net.players.has(Net.my_id()):
		_show("lobby")
	elif not Net.is_online() and _page == "lobby":
		_show("find")
	_t += dt
	if _ask_t > 0.0:
		_ask_t -= dt
		if _ask_t <= 0.0 and _page == "find":
			_look()
	if Settings.has_arg("wifi-find") and _page == "find" and not Net.is_connecting() and not _went:
		for b in _list.get_children():
			if b is Button:          # as a child would: the button, not what's behind it
				_went = true
				(b as Button).pressed.emit()
				break
	if _page == "lobby" and Net.is_host() and Settings.has_arg("people") and Net.players.size() >= int(Settings.arg("people")) and _t > 1.0 and not _went:
		_went = true
		_start()


# ---------------------------------------------------------------- building
func _show(page: String) -> void:
	_page = page
	_t = 0.0
	for c in _box.get_children():
		c.queue_free()
	_list = null
	_who = null
	_cards = []
	if page == "find":
		_find_page()
	else:
		_lobby_page()


func _text(v: Control, t: String, px: int, c: Color, wrap := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	v.add_child(l)
	return l


func _button(v: Control, t: String, does: Callable, size_: Vector2, px := 22, c := Color(0.16, 0.2, 0.24)) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = size_
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", px)
	for st in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = c.lightened(0.15) if st == "hover" else c
		box.border_color = GOLD if st in ["hover", "focus"] else c.lightened(0.3)
		box.set_border_width_all(2)
		box.set_corner_radius_all(6)
		box.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, box)
	b.pressed.connect(does)
	v.add_child(b)
	return b


func _name_row(v: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	_text(h, "Your name in the game:", 20, GOLD, false)
	var e := LineEdit.new()
	e.text = str(Profile.data.get("line_sign", ""))
	e.placeholder_text = "type your name"
	e.max_length = 18
	e.custom_minimum_size = Vector2(320, 42)
	e.add_theme_font_size_override("font_size", 20)
	e.text_changed.connect(func(t: String) -> void:
		Profile.data["line_sign"] = t.strip_edges()
		Profile.save())
	h.add_child(e)


func _find_page() -> void:
	_text(_box, "PLAY TOGETHER", 52, GOLD)
	if not Settings.line_wifi or Settings.has_arg("wifi-first"):          # the first time here: say what the computer is about to ask, and wait a moment so that it can be read
		Settings.line_wifi = true
		Settings.save()
		_ask_t = 3.5
		_text(_box, {"macOS": "Your Mac will now ask if the game may find devices on your local network. That's how it finds your friends: press ALLOW.",
			"Windows": "Windows may now ask if the game may use your network. That's how it finds your friends: press ALLOW ACCESS."}.get(OS.get_name(), "If this computer asks whether the game may use your network, say yes: that's how it finds your friends."), 24, GREEN)
	_text(_box, "Up to five of you, on the same home Wi-Fi. ONE computer hosts. On the others the game shows up here by itself: press JOIN.", 20, INK)
	_name_row(_box)
	_text(_box, "Games on your Wi-Fi", 24, GOLD)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_box.add_child(_list)
	_deaf = _text(_box, "This computer can't look for games. Is the game open twice?", 18, ORANGE)
	_deaf.visible = false
	if _ask_t <= 0.0:
		_look()
	_fill_list()
	_text(_box, "Or start one yourself", 24, GOLD)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	_box.add_child(h)
	_button(h, "HOST A GAME", _host, Vector2(420, 72), 30, Color(0.55, 0.40, 0.12)).name = "Host"
	_button(h, "Back", func() -> void:
		Net.leave(false)
		closed.emit()
		queue_free(), Vector2(160, 72)).name = "Back"
	_status = _text(_box, _word, 20, GREEN)
	var help := _text(_box, "Can't see your friend's game after ten seconds? Are both computers on the same Wi-Fi, with the same version of the game? A Mac asks once if the game may find devices on your network: press Allow (later: System Settings, Privacy & Security, Local Network). Or type the number that's on your friend's screen:", 15, Color(0.7, 0.72, 0.74))
	help.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_box.add_child(row)
	var ip := LineEdit.new()
	ip.placeholder_text = "like 192.168.1.20"
	ip.custom_minimum_size = Vector2(300, 40)
	row.add_child(ip)
	_button(row, "Join that one", func() -> void: _say(Net.join_game(ip.text)), Vector2(180, 40), 17)


func _look() -> void:
	_deaf.visible = not Net.start_listening()
	Net.scan_on = true


func _fill_list() -> void:
	if _list == null or not is_instance_valid(_list):
		return
	for c in _list.get_children():          # (the button that was just pressed is still busy: not free())
		_list.remove_child(c)
		c.queue_free()
	if Net.found_hosts.is_empty():
		_text(_list, "Looking...  (somebody has to press HOST A GAME)", 20, Color(0.75, 0.75, 0.72))
	for h in Net.games():
		var full: bool = int(h["max"]) > 0 and int(h["players"]) >= int(h["max"])
		var ip := str(h["ip"])
		var port := int(h["port"])
		var b := _button(_list, ("JOIN %s'S GAME!   %d here%s" % [str(h["host"]).to_upper(), int(h["players"]), ", playing now: jump in" if h["in_game"] else ""]) if not full else "%s's game is full" % h["host"],
			func() -> void:
				var why := Net.join_game(ip, port)
				if why != "":
					_say(why), Vector2(760, 68), 26, Color(0.18, 0.45, 0.2))
		b.disabled = full
		if h.get("warned", false) and not h.get("direct", false):
			_text(_list, Net.CANT_REACH, 17, ORANGE)
	for h in Net.games(false):
		_text(_list, "%s's game is another version. Put the newest version on both computers." % h["host"], 18, ORANGE)


func _host() -> void:
	var n := Levels.by_id(Settings.arg("line-level")) if Settings.has_arg("line-level") else int(Profile.data.get("line_level", 1))
	Net.lobby_cfg = Net._clean_cfg({"mode": "line", "level": n, "fight": Settings.arg("line-mode", str(Profile.data.get("line_mode", "story"))), "army": Settings.arg("army", str(Profile.data.get("line_army", "rifles"))), "hunt": int(Settings.arg("hunt", str(Profile.data.get("line_hunt", 1)))),
		"difficulty": Settings.arg("difficulty", str(Profile.data.get("line_difficulty", "easy"))), "test": Settings.has_arg("line-level")})
	var why := Net.host_game()
	if why != "":
		_say(why)
	else:
		_show("lobby")


func _choose(k: String, v: Variant) -> void:
	var c: Dictionary = Net.lobby_cfg.duplicate()
	c[k] = v
	Profile.data["line_mode" if k == "fight" else "line_" + k] = v
	Profile.save()
	Net.set_lobby(c)


func _lobby_page() -> void:
	Net.scan_on = false
	print("START lobby: %s" % ", ".join(Net.players.values().map(func(p): return "%s (%s)" % [p["name"], p.get("kit", "")])))
	var host := Net.is_host()
	_text(_box, "YOUR FIRE TEAM", 48, GOLD)
	if not host:
		_text(_box, "YOU'RE IN!  %s will press START." % Net.player_name(1), 26, GREEN)
	# START and LEAVE first, so that they're always on the screen
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	_box.add_child(h)
	if host:
		_button(h, "START THE MISSION", _start, Vector2(460, 74), 30, Color(0.62, 0.45, 0.12)).name = "Start"
	_sure(h, "Stop the game" if host else "Leave", "Sure? Press again" + (" (it stops for everybody)" if host else ""))
	_text(_box, "Who are you?  Every soldier can be there once. The computer plays the ones nobody takes.", 20, INK)
	picks(_box)
	_about = _text(_box, "", 18, Color(0.8, 0.85, 0.9))
	_what = _text(_box, "", 22, GOLD)
	if host:
		var md := HBoxContainer.new()
		md.add_theme_constant_override("separation", 5)
		_box.add_child(md)
		for q in [["story", "The story"], ["force", "Beat their army"], ["flags", "Capture the flag"], ["hunt", "Hunt a monster"]]:
			_cards.append(["fight", q[0], _pick(md, q[1], func() -> void: _choose("fight", q[0]), 172)])
		_against = HBoxContainer.new()             # who you're fighting in a battle
		_against.add_theme_constant_override("separation", 5)
		md.add_child(_against)
		_text(_against, " Against ", 20, INK, false)
		for a in Quick.ARMIES:
			_cards.append(["army", a, _pick(_against, Quick.ARMIES[a]["name"], func() -> void: _choose("army", a), 118)])
		_prey = HBoxContainer.new()                # which monster
		_prey.add_theme_constant_override("separation", 5)
		_box.add_child(_prey)
		for i in Beasts.ROWS.size():
			var hb := _pick(_prey, str(Beasts.ROWS[i]["name"]), func() -> void: _choose("hunt", i + 1), 138)
			hb.disabled = not Beasts.with_friends(i + 1, Net.lobby_cfg.get("test", false) == true)
			hb.visible = Beasts.ready(i + 1)
			hb.add_theme_font_size_override("font_size", 16)
			_cards.append(["hunt", i + 1, hb])
		var lv := HBoxContainer.new()
		_where = lv
		lv.add_theme_constant_override("separation", 5)
		_box.add_child(lv)
		for r in Levels.ROWS:
			var n := int(r["n"])
			var b := _pick(lv, str(n), func() -> void: _choose("level", n), 54)
			b.disabled = not Levels.with_friends(n)
			b.tooltip_text = str(r["name"]) + (" (with friends: coming)" if b.disabled and Levels.ready(n) else "")
			_cards.append(["level", n, b])
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 5)
		_box.add_child(dr)
		_text(dr, "How hard  ", 20, INK, false)
		for d in ["easy", "normal", "hard"]:
			_cards.append(["difficulty", d, _pick(dr, d.capitalize(), func() -> void: _choose("difficulty", d), 130)])
	_status = _text(_box, "", 20, GREEN)
	if host:
		var a: Array = Net.local_addresses()
		var help := _text(_box, "On the other computers: press PLAY TOGETHER, and this game shows up there by itself. If this computer asks about your local network or incoming connections, press Allow.%s" %
			("  If it doesn't show up, they can type:  %s" % "  or  ".join(a) if not a.is_empty() else ""), 16, Color(0.75, 0.8, 0.85))
		help.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_changed()


func _pick(r: Control, t: String, does: Callable, w: float) -> Button:
	var b := Button.new()
	b.text = t
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(w, 44)
	b.add_theme_font_size_override("font_size", 18)
	Version.gold(b)
	b.pressed.connect(func() -> void:
		does.call()
		_changed())
	r.add_child(b)
	return b


func _sure(h: Control, t: String, again: String) -> void:
	var b := _button(h, t, func() -> void: pass, Vector2(230, 74), 20)
	b.name = "Leave"
	b.pressed.connect(func() -> void:
		if b.text == again:
			Net.leave(false)
			_word = ""
			_show("find")
			return
		b.text = again
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(b):
			b.text = t)


func _changed() -> void:
	if _page == "find":
		_fill_list()
		return
	if _what and is_instance_valid(_what):
		_about.text = str(G.KIT.get(str(Net.players.get(Net.my_id(), {}).get("kit", "")), {}).get("desc", ""))
		var c: Dictionary = Net.lobby_cfg
		var r: Dictionary = Levels.row(int(c.get("level", 1)))
		var fight := str(c.get("fight", "story"))
		var how := str(c.get("difficulty", "easy")).capitalize()
		_what.text = "Level %d: %s.  %s   (%s)" % [int(r["n"]), r["name"], r["where"], how] if fight == "story" else "%s: %s, against %s.   (%s)" % ["Capture the flag" if fight == "flags" else "Beat their army", r["name"], Quick.ARMIES[str(c.get("army", "rifles"))]["name"], how]
		var go := _box.find_child("Start", true, false) as Button
		if go:
			go.text = {"story": "START THE MISSION", "hunt": "START THE HUNT"}.get(fight, "START THE BATTLE")
		if fight == "hunt":
			var br: Dictionary = Beasts.row(int(c.get("hunt", 1)))
			_what.text = "%s, %s.  %s   (%s)" % [br["name"], br["title"], br["where"], how]
		if is_instance_valid(_against):
			_against.visible = fight in ["force", "flags"]
			_prey.visible = fight == "hunt"
			_where.visible = fight != "hunt"
		for k in _cards:
			if is_instance_valid(k[2]):
				(k[2] as Button).set_pressed_no_signal(str(c.get(k[0], "")) == str(k[1]))


func _start() -> void:
	_say("Here we go...")
	Net.start_battle()


# ---------------------------------------------------------------- who is who
## Five cards: the soldier, what he's for, and whose he is. A press takes one that's free.
static func picks(v: Control, wide := 196.0) -> void:
	var p := Picks.new()
	p.wide = wide
	v.add_child(p)


class Picks extends HBoxContainer:
	var _b := {}
	var wide := 196.0

	func _ready() -> void:
		name = "Picks"
		alignment = BoxContainer.ALIGNMENT_BEGIN
		add_theme_constant_override("separation", 8)
		for k in Net.KITS:
			var b := Button.new()
			b.name = "Pick_" + k
			b.custom_minimum_size = Vector2(wide, 92)
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 17 if wide > 150.0 else 15)
			b.pressed.connect(func() -> void: Net.pick_kit(k))
			add_child(b)
			_b[k] = b
		Net.roster_changed.connect(_fill)
		_fill()

	func _fill() -> void:
		if not is_inside_tree() or not Net.is_online():
			return
		for k in _b:
			var b: Button = _b[k]
			var who := 0
			for id in Net.players:
				if str(Net.players[id].get("kit", "")) == k:
					who = int(id)
			var me := who == Net.my_id()
			b.text = "%s\n%s" % [G.KIT[k]["name"], ("YOU" if me else Net.player_name(who)) if who > 0 else "free"]
			b.disabled = who > 0 and not me
			b.tooltip_text = str(G.KIT[k]["desc"])
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				var box := StyleBoxFlat.new()
				box.bg_color = GOLD if me else (Color(0.18, 0.34, 0.5) if who > 0 else Color(0.1, 0.12, 0.14))
				if st == "hover" and not me:
					box.bg_color = box.bg_color.lightened(0.15)
				box.border_color = GOLD if st in ["hover", "focus"] else Color(1, 1, 1, 0.25)
				box.set_border_width_all(2)
				box.set_corner_radius_all(6)
				b.add_theme_stylebox_override(st, box)
			for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
				b.add_theme_color_override(cn, Color(0.08, 0.07, 0.05) if me else (Color(0.85, 0.93, 1.0) if who > 0 else INK))
