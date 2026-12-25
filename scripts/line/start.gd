extends Control
## The start screen: who you are, how hard, and go.

const Arms := preload("res://scripts/line/arms.gd")
const Icons := preload("res://scripts/line/gun_icons.gd")
const Quick := preload("res://scripts/line/mission_quick.gd")
const Beasts := preload("res://scripts/line/beasts.gd")
const G := preload("res://scripts/line/guns.gd")
const Hud := preload("res://scripts/line/hud.gd")
const Levels := preload("res://scripts/line/levels.gd")
const Backdrop := preload("res://scripts/line/backdrop.gd")
const Version := preload("res://scripts/line/version.gd")
const GOLD := Color(1.0, 0.82, 0.38)

var _kits := {}
var _levels := {}
var _quality: Array = []
var _desc: Label
var _carries: Control
var _modes := {}
var _armies := {}
var _against: VBoxContainer
var _go: Button
const MODES := [["story", "THE STORY"], ["force", "QUICK BATTLE"], ["flags", "CAPTURE THE FLAG"], ["hunt", "MONSTER HUNT"]]
var _places: Array = []
var _about: Label
var _back: Control
var _page: Control
var _buttons: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if Sfx.has_method("music_play"):
		Sfx.music_play("menu")
	if Settings.has_arg("line-auto") or Settings.has_arg("line-step") or Settings.has_arg("line-go"):
		get_tree().change_scene_to_file.call_deferred("res://scenes/line.tscn")
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back = Backdrop.new()
	add_child(_back)
	if Version.asked or Settings.has_arg("start-shot") and not Settings.has_arg("ask-version"):
		_build()
		if Engine.has_meta("line_team_room"):          # from the end of a level: "spend your coins"
			Engine.remove_meta("line_team_room")
			_team_room.call_deferred()
	else:
		Version.popup(self, _build)
	if Settings.has_arg("start-shot"):
		if Settings.has_arg("start-mode"):
			Profile.data["line_mode"] = Settings.arg("start-mode")
			_refresh()
		await get_tree().create_timer(1.5).timeout
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(Settings.arg("start-shot"))
		Settings.quit_game()


## REALISTIC or FAMILY was just picked: the pictures and the words follow.
func version_changed() -> void:
	_back.pictures()
	if _buttons:
		_refresh()


func _build() -> void:
	var m := MarginContainer.new()
	_page = m
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 90)
	m.add_theme_constant_override("margin_top", 46)
	m.add_theme_constant_override("margin_bottom", 60)
	add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 70)
	m.add_child(row)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	row.add_child(v)
	_label(v, "JACOB'S WAR FRONT", 24, Color(0.9, 0.9, 0.88))
	_label(v, "HOLD THE LINE", 66, GOLD)
	var how := HBoxContainer.new()             # the story, or a battle on one of its maps
	how.add_theme_constant_override("separation", 5)
	v.add_child(how)
	for q in MODES:
		var id := str(q[0])
		_modes[id] = _choice(how, q[1], func() -> void:
			Profile.data["line_mode"] = id
			_refresh())
		_modes[id].custom_minimum_size.x = 176.0
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 5)
	v.add_child(pick)
	for r in Levels.ROWS:
		var n := int(r["n"])
		var b := _choice(pick, str(n), func() -> void:
			Profile.data["line_hunt" if str(Profile.data.get("line_mode", "story")) == "hunt" else "line_level"] = n
			_refresh())
		b.custom_minimum_size = Vector2(56, 44)
		b.disabled = not Levels.ready(n)
		b.tooltip_text = str(r["name"]) + (" (coming)" if b.disabled else "")
		_places.append(b)
	_about = _label(v, "", 20, Color(0.9, 0.9, 0.88))
	var go := Button.new()
	_go = go
	go.text = "START THE MISSION"
	go.custom_minimum_size = Vector2(420, 64)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.add_theme_font_size_override("font_size", 30)
	for st in [["normal", GOLD], ["hover", Color(1.0, 0.9, 0.55)], ["pressed", Color(0.85, 0.66, 0.25)], ["focus", GOLD]]:
		var box := StyleBoxFlat.new()
		box.bg_color = st[1]
		box.set_corner_radius_all(6)
		go.add_theme_stylebox_override(st[0], box)
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		go.add_theme_color_override(cn, Color(0.08, 0.07, 0.05))
	go.pressed.connect(func() -> void:
		Profile.save()
		go.disabled = true
		_loading()
		for i in 3:                          # so it's on the screen before the work starts
			await get_tree().process_frame
		get_tree().change_scene_to_file("res://scenes/line.tscn"))
	v.add_child(go)
	go.grab_focus.call_deferred()
	var named := HBoxContainer.new()
	named.add_theme_constant_override("separation", 14)
	v.add_child(named)
	var nl := _label(named, "Your call sign", 18, GOLD)
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_box := LineEdit.new()
	name_box.text = str(Profile.data.get("line_sign", ""))
	name_box.placeholder_text = "Player 1"
	name_box.max_length = 18
	name_box.custom_minimum_size = Vector2(300, 42)
	name_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	name_box.add_theme_font_size_override("font_size", 20)
	name_box.text_changed.connect(func(t: String) -> void:
		Profile.data["line_sign"] = t.strip_edges()
		Profile.save())
	named.add_child(name_box)
	_label(v, "You are the", 18, GOLD)
	var kr := HBoxContainer.new()
	v.add_child(kr)
	for k in ["rifleman", "heavy", "sniper", "engineer", "medic"]:
		_kits[k] = _choice(kr, G.KIT[k]["name"], func() -> void:
			Profile.data["line_kit"] = k
			_refresh())
	_desc = _label(v, "", 18, Color(0.9, 0.9, 0.88))
	_carries = Control.new()                 # what this one carries, with the keys, as in the game (hud.gd _paint_guns)
	_carries.custom_minimum_size = Vector2(560, 62)
	_carries.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carries.draw.connect(_paint_carries)
	v.add_child(_carries)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 24)
	v.add_child(two)
	var hard := VBoxContainer.new()
	two.add_child(hard)
	_label(hard, "How hard", 18, GOLD)
	var lr := HBoxContainer.new()
	hard.add_child(lr)
	_against = VBoxContainer.new()             # who you're fighting in a quick battle
	two.add_child(_against)
	_label(_against, "Against", 18, GOLD)
	var ar := HBoxContainer.new()
	_against.add_child(ar)
	for a in Quick.ARMIES:
		_armies[a] = _choice(ar, Quick.ARMIES[a]["name"], func() -> void:
			Profile.data["line_army"] = a
			_refresh())
		_armies[a].custom_minimum_size.x = 122.0
		_armies[a].add_theme_font_size_override("font_size", 16)
	for l in ["easy", "normal", "hard"]:
		_levels[l] = _choice(lr, l.capitalize(), func() -> void:
			Profile.data["line_difficulty"] = l
			_refresh())
		_levels[l].custom_minimum_size.x = 104.0
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	v.add_child(foot)
	_choice(foot, "TEAM ROOM  ★", _team_room).toggle_mode = false
	_choice(foot, "The vehicle battles (0.11)", func() -> void: get_tree().change_scene_to_file("res://scenes/menu.tscn")).toggle_mode = false
	_choice(foot, "Quit", func() -> void: Settings.quit_game()).toggle_mode = false
	var card := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.015, 0.02, 0.03, 0.66)
	skin.set_corner_radius_all(8)
	skin.set_content_margin_all(20)
	card.add_theme_stylebox_override("panel", skin)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(card)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(430, 0)
	side.add_theme_constant_override("separation", 8)
	card.add_child(side)
	_label(side, "Settings", 24, GOLD)
	Hud.settings_rows(side)
	var qr := HBoxContainer.new()
	side.add_child(qr)
	_label(qr, "Graphics", 18, Color(0.9, 0.9, 0.88)).autowrap_mode = TextServer.AUTOWRAP_OFF
	for q in 3:
		_quality.append(_choice(qr, ["Low", "High", "Best"][q], func() -> void:
			Settings.quality = q
			Settings.save()
			_refresh()))
		(_quality[q] as Button).custom_minimum_size = Vector2(100, 40)
	_buttons = _label(side, "", 17, Color(0.88, 0.88, 0.85))
	_refresh()


## The team room, over the start screen.
func _team_room() -> void:
	var room: Control = (load("res://scripts/line/team_room.gd") as GDScript).new()
	add_child(room)
	room.setup()
	_page.visible = false
	room.closed.connect(func() -> void: _page.visible = true)


## Making a town and everybody in it takes some seconds: say what's going on.
func _loading() -> void:
	var lv: Dictionary = Levels.row(int(Profile.data.get("line_level", 1)))
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.02, 0.86)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	back.add_child(v)
	_label(v, str(lv["name"]).to_upper(), 64, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(v, str(lv["clock"]), 26, Color(0.92, 0.92, 0.9)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(v, "Your squad is packing. A few seconds...", 20, Color(0.75, 0.75, 0.72)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _label(v: Control, t: String, size_px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if size_px < 30 else TextServer.AUTOWRAP_OFF
	v.add_child(l)
	return l


func _choice(r: Control, t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(130, 46)
	b.add_theme_font_size_override("font_size", 18)
	Version.gold(b)
	b.pressed.connect(cb)
	r.add_child(b)
	return b


const PISTOLS := ["pistol", "p45", "p57", "wheel"]


func _paint_carries() -> void:
	var k := str(Profile.data.get("line_kit", "rifleman"))
	var kit: Dictionary = G.KIT.get(k, G.KIT["rifleman"])
	var on := {}                               # key -> [gun, what's on it]
	for id in kit["guns"]:
		var g: String = Arms.side() if id == "pistol" else str(id)
		on[1 if g in PISTOLS else (2 if not on.has(2) else 3)] = [g, Arms.fitted(g)]
	if on.has(2) and str(on[2][1].get("under", "")) == "gl40" and not on.has(3):
		on[3] = ["gl40", {}]
	var f := ThemeDB.fallback_font
	var x := 0.0
	for key in [1, 2, 3]:
		if not on.has(key):
			continue
		var b := Rect2(x, 0, 128, 58)
		_carries.draw_rect(b, Color(0.02, 0.03, 0.03, 0.55))
		_carries.draw_rect(b, Color(GOLD, 0.9) if key == 2 else Color(1, 1, 1, 0.22), false, 2.0 if key == 2 else 1.0)
		_carries.draw_string(f, Vector2(x + 7, 19), str(key), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
		Icons.paint(_carries, on[key][0], Vector2(x + 24, 8), 96.0, Color(0.93, 0.93, 0.9), on[key][1])
		_carries.draw_string(f, Vector2(x + 7, 52), str(G.GUNS[on[key][0]]["name"]).get_slice(",", 0), HORIZONTAL_ALIGNMENT_LEFT, 116, 12, Color(0.8, 0.8, 0.78))
		x += 136.0
	for q in [["G", int(kit.get("grenades", 0)), "grenades"], ["B", int(kit.get("satchels", 0)), "bomb packs"]]:
		if int(q[1]) <= 0:
			continue
		_carries.draw_rect(Rect2(x, 0, 84, 58), Color(0.02, 0.03, 0.03, 0.55))
		_carries.draw_rect(Rect2(x, 0, 84, 58), Color(1, 1, 1, 0.22), false, 1.0)
		_carries.draw_string(f, Vector2(x + 7, 19), str(q[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
		if q[0] == "G":
			Icons.grenade(_carries, Vector2(x + 28, 6), 28.0, Color(0.93, 0.93, 0.9))
		else:
			Icons.pack(_carries, Vector2(x + 28, 8), 26.0, Color(0.93, 0.93, 0.9))
		_carries.draw_string(f, Vector2(x + 60, 30), "x%d" % int(q[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.93, 0.93, 0.9))
		_carries.draw_string(f, Vector2(x + 7, 52), str(q[2]), HORIZONTAL_ALIGNMENT_LEFT, 74, 12, Color(0.8, 0.8, 0.78))
		x += 92.0


func _refresh() -> void:
	var k := str(Profile.data.get("line_kit", "rifleman"))
	if not _kits.has(k):
		k = "rifleman"
	for i in _kits:
		(_kits[i] as Button).button_pressed = i == k
	var d := str(Profile.data.get("line_difficulty", "easy"))
	for i in _levels:
		(_levels[i] as Button).button_pressed = i == d
	var at := int(Profile.data.get("line_level", 1))
	if not Levels.ready(at):
		at = 1
		Profile.data["line_level"] = 1
	var hunting := str(Profile.data.get("line_mode", "story")) == "hunt"          # then the numbers are the monsters
	var prey := clampi(int(Profile.data.get("line_hunt", 1)), 1, Beasts.ROWS.size())
	if not Beasts.ready(prey):
		prey = 1
	Profile.data["line_hunt"] = prey
	for i in _places.size():
		var pb := _places[i] as Button
		pb.visible = not hunting or i < Beasts.ROWS.size()
		pb.disabled = not (Beasts.ready(i + 1) if hunting else Levels.ready(i + 1))
		pb.tooltip_text = (str(Beasts.ROWS[i]["name"]) if hunting and i < Beasts.ROWS.size() else str(Levels.row(i + 1)["name"])) + (" (coming)" if pb.disabled else "")
		pb.button_pressed = i == (prey if hunting else at) - 1
	var lv: Dictionary = Levels.row(at)
	var mode := str(Profile.data.get("line_mode", "story"))
	if not _modes.has(mode):
		mode = "story"
	for i in _modes:
		(_modes[i] as Button).button_pressed = i == mode
	var foe := str(Profile.data.get("line_army", "rifles"))
	if not _armies.has(foe):
		foe = "rifles"
	for i in _armies:
		(_armies[i] as Button).button_pressed = i == foe
	_against.visible = mode in ["force", "flags"]
	_go.text = {"story": "START THE MISSION", "hunt": "START THE HUNT"}.get(mode, "START THE BATTLE")
	if mode == "story":
		_about.text = "Level %d: %s.  %s" % [at, lv["name"], lv["where"]]
	elif mode == "hunt":
		var bt: Dictionary = Beasts.ROWS[prey - 1]
		var best := str(Beasts.best(str(bt["id"])))
		_about.text = "%s, %s.  %s%s" % [bt["name"], bt["title"], bt["where"], "  Beaten: %s." % best if best != "" else ""]
	else:
		_about.text = "%s.  %s  %s" % [lv["name"], "Stand on a flag to take it. Hold more of them than they do." if mode == "flags" else "Beat the whole army.", Quick.ARMIES[foe]["about"]]
	for q in _quality.size():
		(_quality[q] as Button).button_pressed = q == Settings.quality
	_desc.text = str(G.KIT[k]["desc"])
	_carries.queue_redraw()
	_buttons.text = "W A S D  walk      Shift  run\nC  crouch      Space  jump\nMouse  look      Click  fire\nQ or right click  sights on and off\n1  pistol      2  main gun      3  special      R  reload\nG  grenade      V  %s\nE (hold)  help, plant, open\nB  bomb pack down, again: boom\nF  send the animal\nT  talk to your squad      X  send your fire team\nM  big map, small map      Esc  pause\nH  every button, while you play\nU  stuck? back to the checkpoint" % ("knife" if Settings.blood else "quiet tag")
	Profile.save()
