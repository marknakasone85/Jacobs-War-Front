extends Node3D
## Plays every recorded sound once, at the distance it's usually heard, one every GAP seconds, to measure how loud each is.
## Silent for the room (movie mode writes the sound to a file):
##   godot --path . --resolution 320x180 --write-movie <x.avi> --fixed-fps 30 res://scenes/dev/sound_levels.tscn
##   -- --used      only these: the animals, the knife, fire and drones exactly as the game plays them (how far, how much louder)
##   -- --arms      only the guns of the armoury (gun_sounds.gd), next to two of the others
## then tools/sound_levels.py <x.avi> prints the table. The order is printed as LEVEL lines.

const Bank := preload("res://scripts/line/bank.gd")
const GAP := 2.2
const AT := {"guns_near": 12.0, "guns_far": 60.0, "big": 40.0, "boom": 15.0, "break": 8.0, "hit": 5.0, "door": 5.0, "step": 4.0, "reload": 4.0, "weather": 40.0}

const USED := [["ape/drum", 12.0, 8.0], ["ape/hoot", 10.0, 6.0], ["ape/grunt", 6.0, -4.0], ["ape/munch", 4.0, 5.0], ["ape/slam", 12.0, 6.0], ["ape/slam", 10.0, -5.0],
	["sloth/up", 10.0, 6.0], ["sloth/slap", 10.0, 14.0], ["sloth/stars", 10.0, 2.0], ["knife/swish", 0.0, -6.0], ["knife/swish", 0.0, 2.0], ["knife/swish", 12.0, 4.0], ["loop:fire/crackle", 10.0, 4.0],
	["loop:loop/drone", 8.0, 0.0], ["reload/shotgun", 4.0, 0.0], ["step/snow", 4.0, 0.0], ["guns/rifle_near", 0.0, 0.0], ["guns/ak_near", 12.0, 0.0], ["boom/bang", 15.0, 0.0]]

const ARMS := [["guns/pistol_near", 0.0], ["guns/rifle_near", 0.0], ["guns/p45_near", 0.0], ["guns/p45_near", 0.0], ["guns/p57_near", 0.0], ["guns/p57_near", 0.0], ["guns/wheel_near", 0.0], ["guns/wheel_near", 0.0], ["guns/gl40_near", 0.0], ["guns/gl40_near", 0.0],
	["guns/quiet_near", 0.0], ["guns/quiet_near", 0.0], ["guns/quiet_near", 0.0], ["reload/pistol", 0.0], ["reload/rifle", 0.0], ["reload/wheel", 0.0], ["reload/gl40", 0.0],
	["guns/pistol_near", 12.0], ["guns/rifle_near", 12.0], ["guns/p45_near", 12.0], ["guns/p57_near", 12.0], ["guns/wheel_near", 12.0], ["guns/gl40_near", 12.0], ["guns/quiet_near", 12.0], ["reload/pistol", 4.0], ["reload/wheel", 4.0], ["reload/gl40", 4.0],
	["guns/pistol_far", 60.0], ["guns/rifle_far", 60.0], ["guns/p45_far", 60.0], ["guns/p57_far", 60.0], ["guns/wheel_far", 60.0], ["guns/gl40_far", 60.0], ["guns/quiet_far", 60.0]]

var bank: Node
var _at_db := 0.0
var _list: Array = []
var _t := 1.0
var _i := 0


func _ready() -> void:
	bank = Bank.new()
	add_child(bank)
	var c := Camera3D.new()
	add_child(c)
	c.current = true
	if OS.get_cmdline_user_args().has("--arms"):
		bank._sets.merge((load("res://scripts/line/gun_sounds.gd") as GDScript).all(), true)
		for q in ARMS:
			_list.append([q[0], q[1], q[1] < 0.5, 0.0])
		return
	if OS.get_cmdline_user_args().has("--used"):
		bank._sets.merge((load("res://scripts/line/ape_sounds.gd") as GDScript).all(), true)
		bank._sets.merge((load("res://scripts/line/sloth_sounds.gd") as GDScript).all(), true)
		for q in USED:
			_list.append([q[0], q[1], q[1] < 0.5, q[2]])
		return
	for k in bank._sets:
		var g := str(k).get_slice("/", 0)
		if g == "loop":
			continue
		if g == "guns":
			_list.append([k, float(AT["guns_far"] if str(k).ends_with("far") else AT["guns_near"]), false])
			if str(k).ends_with("near"):
				_list.append([k, 0.0, true])
		else:
			_list.append([k, float(AT.get(g, 10.0)), false])
			if g == "step" or g == "reload":
				_list.append([k, 0.0, true])
	for k in ["footstep", "crack", "ui_click", "rifle", "explosion"]:
		_list.append(["old:" + k, 10.0, false])


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = GAP
	if _i >= _list.size():
		Settings.quit_game()
		return
	var l: Array = _list[_i]
	print("LEVEL %d %s %.0f %s" % [_i, l[0], l[1], "mine" if l[2] else "world"])
	_at_db = float(l[3]) if l.size() > 3 else 0.0
	for c in get_children():
		if c.has_meta("loop"):
			c.queue_free()
	if str(l[0]).begins_with("old:"):
		Sfx.play3d(str(l[0]).substr(4), Vector3(0, 0, -float(l[1])), 0.0)
	elif str(l[0]).begins_with("loop:"):
		var n := Node3D.new()
		n.set_meta("loop", true)
		add_child(n)
		n.position = Vector3(0, 0, -float(l[1]))
		bank.loop_on(str(l[0]).substr(5), n, _at_db)
	elif l[2]:
		bank.play_flat(l[0], _at_db)
	else:
		bank._play_now(l[0], Vector3(0, 0, -float(l[1])), _at_db, 1.0)
	_i += 1
