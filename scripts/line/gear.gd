extends RefCounted
## Medals and what they buy in the team room (the owner: "maybe can sell a heart beat sensor or something in the upgrade store,
## garage, team room, whatever to improve detection or also use drone intel guy as time goes on").
## Every level gives up to four medals, the best you've done counts: done, hardly ever down, good shooting, on Hard.
##   earned(stats, difficulty) -> [[text, got]...]     award(level, stats, difficulty)     free()     tier(id)     buy(id)

const ITEMS := [
	{"id": "sensor", "name": "Heartbeat sensor", "cost": [2, 3], "text": ["A little screen on your wrist. It beeps and puts a dot on your map for everybody within 20 metres, behind walls too.", "Reaches 34 metres."]},
	{"id": "drone", "name": "Pixel, the drone guy", "cost": [3, 3], "text": ["Press O. Pixel's drone circles where you look and marks everybody there for a while.", "It stays up longer, and he's ready again sooner."]},
	{"id": "plates", "name": "Better plates", "cost": [2, 3], "text": ["Your armour takes a third more.", "And another third."]},
	{"id": "pockets", "name": "Bigger pockets", "cost": [1, 2], "text": ["Two more magazines and a grenade.", "Two more again, and a bomb pack for everybody."]},
	{"id": "firstaid", "name": "First aid course", "cost": [2], "text": ["You get people back on their feet in half the time, and catch your breath sooner."]},
	{"id": "boots", "name": "Good boots", "cost": [2], "text": ["You walk and run a tenth faster."]},
]


static func earned(stats: Dictionary, difficulty: String) -> Array:
	var acc := float(stats["hits"]) / maxf(1.0, float(stats["shots"]))
	return [["You finished it", true], ["Down three times at most", int(stats["downs"]) <= 3], ["Good shooting (15 to the helmet, or one shot in three hits)", int(stats["heads"]) >= 15 or acc >= 0.33], ["On Hard", difficulty == "hard"]]


static func count(list: Array) -> int:
	return list.filter(func(r): return bool(r[1])).size()


static func award(level: int, stats: Dictionary, difficulty: String) -> int:
	var n := count(earned(stats, difficulty))
	var best: Dictionary = Profile.data["line_best"]
	var before := int(best.get(str(level), 0))
	if n > before:
		best[str(level)] = n
	return maxi(0, n - before)


static func total() -> int:
	var n := 0
	for k in Profile.data["line_best"]:
		n += clampi(int(Profile.data["line_best"][k]), 0, 4)
	return n


static func tier(id: String) -> int:
	for it in ITEMS:
		if it["id"] == id:
			return clampi(int((Profile.data["line_gear"] as Dictionary).get(id, 0)), 0, (it["cost"] as Array).size())
	return 0


static func spent() -> int:
	var n := 0
	for it in ITEMS:
		for i in tier(it["id"]):
			n += int(it["cost"][i])
	return n


static func free_() -> int:
	return total() - spent()


## What the next step of it costs (-1: you have it all).
static func price(id: String) -> int:
	for it in ITEMS:
		if it["id"] == id:
			var t := tier(id)
			return int(it["cost"][t]) if t < (it["cost"] as Array).size() else -1
	return -1


static func buy(id: String) -> bool:
	var p := price(id)
	if p < 0 or p > free_():
		return false
	Profile.data["line_gear"][id] = tier(id) + 1
	Profile.save()
	return true


## Everything you own goes onto your soldier when a level starts.
static func put_on(me: Node) -> void:
	me.max_armor *= 1.0 + 0.34 * tier("plates")
	me.armor = me.max_armor
	var p := tier("pockets")
	if p > 0 or tier("boots") > 0:
		me.kit = me.kit.duplicate(true)
	if p > 0:
		me.kit["grenades"] = int(me.kit.get("grenades", 0)) + 1
		me.grenades = int(me.kit["grenades"])
		if p > 1:
			me.kit["satchels"] = int(me.kit.get("satchels", 0)) + 1
			me.satchels = int(me.kit["satchels"])
		for s in me.guns:
			if int(s["g"]["mag"]) < 900:
				s["g"] = (s["g"] as Dictionary).duplicate(true)
				s["g"]["spare"] = int(s["g"]["spare"]) + 2 * p
				s["spare"] = int(s["g"]["mag"]) * int(s["g"]["spare"])
	if tier("boots") > 0:
		me.kit["speed"] = float(me.kit["speed"]) * 1.1
