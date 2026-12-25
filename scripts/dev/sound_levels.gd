extends Node3D
## Plays every recorded sound once, at the distance it's usually heard, one every GAP seconds, to measure how loud each is.
## Silent for the room (movie mode writes the sound to a file):
##   godot --path . --resolution 320x180 --write-movie <x.avi> --fixed-fps 30 res://scenes/dev/sound_levels.tscn
## then tools/sound_levels.py <x.avi> prints the table. The order is printed as LEVEL lines.

const Bank := preload("res://scripts/line/bank.gd")
const GAP := 2.2
const AT := {"guns_near": 12.0, "guns_far": 60.0, "big": 40.0, "boom": 15.0, "break": 8.0, "hit": 5.0, "door": 5.0, "step": 4.0, "reload": 4.0, "weather": 40.0}

var bank: Node
var _list: Array = []
var _t := 1.0
var _i := 0


func _ready() -> void:
	bank = Bank.new()
	add_child(bank)
	var c := Camera3D.new()
	add_child(c)
	c.current = true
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
		get_tree().quit()
		return
	var l: Array = _list[_i]
	print("LEVEL %d %s %.0f %s" % [_i, l[0], l[1], "mine" if l[2] else "world"])
	if str(l[0]).begins_with("old:"):
		Sfx.play3d(str(l[0]).substr(4), Vector3(0, 0, -float(l[1])), 0.0)
	elif l[2]:
		bank.play_flat(l[0])
	else:
		bank._play_now(l[0], Vector3(0, 0, -float(l[1])), 0.0, 1.0)
	_i += 1
