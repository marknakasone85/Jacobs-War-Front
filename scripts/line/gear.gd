extends RefCounted
## Coins, medals and what your coins buy in the team room (the owner: "maybe can sell a heart beat sensor or something in the upgrade store,
## garage, team room, whatever to improve detection or also use drone intel guy as time goes on").
## Every level gives up to four medals, the best you've done counts: done, hardly ever down, good shooting, on Hard.
## Every level also pays coins: for finishing it, for every new medal, for what you did in it. Coins buy these things and the parts for
## your guns (arms.gd).
##   earned(stats, difficulty) -> [[text, got]...]     award(level, stats, difficulty)     cash()  pay(n)     tier(id)     buy(id)
##   reward(level, stats, difficulty, new_medals) -> [[text, coins]...]       pays it out, too

const ITEMS := [
	{"id": "sensor", "name": "Heartbeat sensor", "cost": [300, 450], "text": ["A little screen on your wrist. It beeps and puts a dot on your map for everybody within 20 metres, behind walls too.", "Reaches 34 metres."]},
	{"id": "drone", "name": "Pixel, the drone guy", "cost": [450, 450], "text": ["Press O. Pixel's drone circles where you look and marks everybody there for a while.", "It stays up longer, and he's ready again sooner."]},
	{"id": "plates", "name": "Better plates", "cost": [300, 450], "text": ["Your armour takes a third more.", "And another third."]},
	{"id": "pockets", "name": "Bigger pockets", "cost": [150, 300], "text": ["Two more magazines and a grenade.", "Two more again, and a bomb pack for everybody."]},
	{"id": "firstaid", "name": "First aid course", "cost": [300], "text": ["You get people back on their feet in half the time, and catch your breath sooner."]},
	{"id": "boots", "name": "Good boots", "cost": [300], "text": ["You walk and run a tenth faster."]},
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


## What's in your pocket. Whoever played before there were coins gets some for what they'd done.
static func cash() -> int:
	if not Profile.data.has("line_cash"):
		Profile.data["line_cash"] = total() * 150 + int(Profile.data.get("line_done", 0)) * 300
	return maxi(0, int(Profile.data["line_cash"]))


static func pay(n: int) -> bool:
	if n > cash():
		return false
	Profile.data["line_cash"] = cash() - n
	return true


## (the old name, from when medals were the money)
static func free_() -> int:
	return cash()


const TIMES := {"easy": 1.0, "normal": 1.25, "hard": 1.6}


## The same for a quick battle: no medals, a bit less for winning, something for trying.
static func reward_quick(stats: Dictionary, difficulty: String, won: bool) -> Array:
	return _pay_out([["You won" if won else "You gave them a fight", 150 if won else 40]], stats, difficulty)


static func reward(level: int, stats: Dictionary, difficulty: String, new_medals: int, first: bool) -> Array:
	var out: Array = [["Level finished" + (" for the first time" if first else ""), 300 if first else 120]]
	if new_medals > 0:
		out.append(["%d new medal%s" % [new_medals, "" if new_medals == 1 else "s"], 150 * new_medals])
	return _pay_out(out, stats, difficulty)


static func _pay_out(out: Array, stats: Dictionary, difficulty: String) -> Array:
	for q in [["Enemies you stopped", mini(int(stats["kills"]), 80), 4], ["Bullseyes", mini(int(stats["heads"]), 60), 4], ["People you picked up", int(stats["revives"]), 25], ["Drums blown up", mini(int(stats["drums"]), 12), 10]]:
		if int(q[1]) > 0:
			out.append([str(q[0]), int(q[1]) * int(q[2])])
	var sum := 0
	for q in out:
		sum += int(q[1])
	var more := int(round(sum * (float(TIMES.get(difficulty, 1.0)) - 1.0)))
	if more > 0:
		out.append(["Because it was %s" % difficulty.capitalize(), more])
	Profile.data["line_cash"] = cash() + sum + more
	return out


## What the next step of it costs (-1: you have it all).
static func price(id: String) -> int:
	for it in ITEMS:
		if it["id"] == id:
			var t := tier(id)
			return int(it["cost"][t]) if t < (it["cost"] as Array).size() else -1
	return -1


static func buy(id: String) -> bool:
	var p := price(id)
	if p < 0 or not pay(p):
		return false
	Profile.data["line_gear"][id] = tier(id) + 1
	Profile.save()
	return true


## What you own, for the host of a Wi-Fi game: {id: how much of it}.
static func mine() -> Dictionary:
	var out := {}
	for it in ITEMS:
		out[it["id"]] = tier(it["id"])
	return out


## The same from somebody else's computer.
static func checked(l: Dictionary) -> Dictionary:
	var out := {}
	for it in ITEMS:
		var n = l.get(it["id"], 0)
		out[it["id"]] = clampi(int(n), 0, (it["cost"] as Array).size()) if n is int or n is float else 0
	return out


## Everything you own goes onto your soldier when a level starts. (`l`: a friend's soldier, and what the friend owns.)
static func put_on(me: Node, l := {}) -> void:
	var boots: int = tier("boots") if l.is_empty() else int(l["boots"])
	me.max_armor *= 1.0 + 0.34 * (tier("plates") if l.is_empty() else int(l["plates"]))
	me.armor = me.max_armor
	var p: int = tier("pockets") if l.is_empty() else int(l["pockets"])
	if p > 0 or boots > 0:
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
	if boots > 0:
		me.kit["speed"] = float(me.kit["speed"]) * 1.1
