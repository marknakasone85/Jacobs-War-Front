extends SceneTree
## Is everything still there when the game is opened the next time? And when the vehicle game (0.11) has saved in between?
##   godot --headless --path . -s res://scripts/dev/save_check.gd -- --profile=test_save
var bad := 0


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	bad += 0 if good else 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var p: Node = root.get_node("Profile")
	if not str(p.path).contains("test_"):
		print("only with --profile=test_...")
		root.get_node("Settings").quit_game(2)
		return
	for f in [p.path, p.line_path()]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	p.load_profile()
	var Gear: GDScript = load("res://scripts/line/gear.gd")
	var Arms: GDScript = load("res://scripts/line/arms.gd")
	ok("a new player starts with nothing", Gear.cash() == 0, str(Gear.cash()))
	p.data["line_cash"] = 1500
	ok("buys a suppressor and a revolver", Arms.buy("rifle", "suppressor") and Arms.buy_side("wheel"), str(Gear.cash()))
	p.data["line_done"] = 7
	p.data["line_level"] = 8
	p.data["line_kit"] = "medic"
	p.data["line_sign"] = "Rocket 7"
	p.data["line_best"] = {"1": 3}
	p.data["line_gear"] = {"boots": 1}
	p.data["line_mode"] = "flags"
	p.data["line_army"] = "iron"
	p.data["coins"] = 640
	p.save()
	var before: Dictionary = p.data.duplicate(true)
	p.data = {}
	p.load_profile()
	for k in before:
		if str(k).begins_with("line_") or k == "coins":
			ok("next time: " + k, str(p.data.get(k)) == str(before[k]) or JSON.stringify(p.data.get(k)) == JSON.stringify(JSON.parse_string(JSON.stringify(before[k]))), str(p.data.get(k)))
	ok("the parts work", Arms.owns("rifle", "suppressor") and Arms.owns_side("wheel"))
	# 0.11 opens the same file, knows nothing about the campaign, and saves
	var old := {}
	for k in p.data:
		if not str(k).begins_with("line_"):
			old[k] = p.data[k]
	old["coins"] = 700
	var f := FileAccess.open(p.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	p.data = {}
	p.load_profile()
	ok("after the vehicle game: the campaign is still there", int(p.data["line_done"]) == 7 and Gear.cash() == int(before["line_cash"]) and Arms.owns_side("wheel"), "level %s, %d coins" % [p.data["line_done"], Gear.cash()])
	ok("and the vehicle game's coins are the new ones", int(p.data["coins"]) == 700)
	# a broken file
	f = FileAccess.open(p.line_path(), FileAccess.WRITE)
	f.store_string("{\"line_cash\": \"lots\", \"line_done\": [1], \"line_arms\": 5, \"evil\": 1")
	f.close()
	p.data = {}
	p.load_profile()
	ok("a broken file doesn't stop the game", Gear.cash() >= 0 and not p.data.has("evil"))
	print("SAVE %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
