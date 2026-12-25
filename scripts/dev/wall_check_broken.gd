extends "res://scripts/dev/wall_check.gd"
## wall_check.gd in a place where everything has been blown up first: every tower, stall, fence and crate (breakables.gd), and a wall bay or
## two of every house. Is there still a way out of everywhere, and none off the map? The same options; use --part=1/N (only part 1 breaks
## things):
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/wall_check_broken.gd -- --line-hands --profile=test --no-fx --line-level=5 --part=1/3


func _swim(runners: Array, home: Vector3) -> void:
	var lv: Node = g.level
	lv.breakables.quiet = true
	var n := 0
	for b in lv.breakables.list:
		if not b["gone"]:
			lv.breakables.smash(b["id"])
			n += 1
			await physics_frame
	var holes := 0
	for h in lv._houses:
		var k := 0
		for pd: Dictionary in h.panels:
			k += 1
			if pd["side"] == "" or int(pd["floor"]) > 0 or k % 5 != 0 or pd["broken"] or lv._earth_behind(h, pd):
				continue
			lv._break_wall(h, pd, h.fp(pd["f"], (float(pd["a0"]) + float(pd["a1"])) * 0.5, float(pd["h0"]) + 1.0, -0.6))
			holes += 1
			await physics_frame
	for i in 900:                                 # till it all lies still and the walking map has taken it in
		await physics_frame
	print("BROKEN first: %d things, %d holes in walls" % [n, holes])
	await super._swim(runners, home)
