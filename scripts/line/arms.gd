extends RefCounted
## The armoury in the team room (the owner, 2026-12-25: points between levels, "upgrade weapons, buy suppressors, add-ons, maybe some
## with different optics", a few kinds of pistols, a 40 mm launcher for the rifleman). Real calibres, our own names: no real makers.
## A part is bought once per gun and fitted or taken off as often as you like; one part per place on the gun.
##   owns(gun, part)  buy(gun, part)  fit(gun, part)  fitted(gun) -> {place: part}     side() / set_side(id) / owns_side(id) / buy_side(id)
##   put_on(me)       changes the guns of your soldier when a level starts

const G := preload("res://scripts/line/guns.gd")

## place: muzzle, optic, under, laser, mag. mul: multiplies numbers of guns.gd; set: replaces them.
const PARTS := {
	"suppressor": {"name": "Suppressor", "place": "muzzle", "for": ["rifle", "smg", "sniper", "pistol", "p45", "p57"], "cost": 400,
		"text": "Enemies only hear you from close by, and don't see the flash. A touch less punch.", "mul": {"loud": 0.28, "dmg": 0.94}, "set": {"quiet": true}},
	"brake": {"name": "Muzzle brake", "place": "muzzle", "for": ["rifle", "mg", "sniper", "wheel"], "cost": 250,
		"text": "The gun jumps a third less. A bit louder.", "mul": {"loud": 1.12, "kick": 0.66}},
	"holo": {"name": "Open red dot", "place": "optic", "for": ["rifle", "smg", "mg", "shotgun"], "cost": 250,
		"text": "A big clear window with a ring and a dot. Quick for things close by.", "mul": {"aim": 0.9}, "set": {"zoom": 1.35}},
	"x3": {"name": "3x sight", "place": "optic", "for": ["rifle", "mg"], "cost": 500,
		"text": "Three times closer. For long streets and far windows.", "mul": {"aim": 0.7}, "set": {"zoom": 3.2}},
	"x10": {"name": "10x scope", "place": "optic", "for": ["sniper"], "cost": 600,
		"text": "Ten times closer. You could read his newspaper.", "set": {"zoom": 10.0}},
	"dot": {"name": "Little red dot", "place": "optic", "for": ["pistol", "p45", "p57", "wheel"], "cost": 250,
		"text": "A tiny window on top. Put the dot on it and press.", "mul": {"aim": 0.6}},
	"grip": {"name": "Front grip", "place": "under", "for": ["rifle", "smg"], "cost": 300,
		"text": "Something to hold on to: long bursts stay together.", "mul": {"kick": 0.72, "hip": 0.85}},
	"gl40": {"name": "40 mm launcher", "place": "under", "for": ["rifle"], "cost": 900,
		"text": "Under the barrel. Press 3: it lobs a grenade a long way. Three of them, and green boxes have more."},
	"laser": {"name": "Laser", "place": "laser", "for": ["rifle", "smg", "shotgun", "pistol", "p45", "p57"], "cost": 300,
		"text": "A green dot where the gun points. You hit much better without aiming.", "mul": {"hip": 0.5}},
	"longmag": {"name": "Long magazine", "place": "mag", "for": ["rifle", "smg", "pistol"], "cost": 350,
		"text": "A third more in the gun before you reload. You don't carry more bullets altogether.", "mul": {"mag": 1.34}},
}
const PLACES := ["optic", "muzzle", "under", "laser", "mag"]
const PLACE_NAMES := {"optic": "On top", "muzzle": "At the front", "under": "Underneath", "laser": "At the side", "mag": "Magazine"}
## The pistols: [id, cost]. The first one everybody has.
const SIDES := {"pistol": 0, "p45": 500, "p57": 900, "wheel": 1000}


static func _d() -> Dictionary:
	if not Profile.data.get("line_arms", null) is Dictionary:
		Profile.data["line_arms"] = {"parts": {}, "fit": {}, "sides": ["pistol"], "side": "pistol"}
	return Profile.data["line_arms"]


static func parts_for(gun: String) -> Array:
	return PARTS.keys().filter(func(p): return gun in PARTS[p]["for"])


static func owns(gun: String, part: String) -> bool:
	return part in (_d()["parts"] as Dictionary).get(gun, [])


static func fitted(gun: String) -> Dictionary:
	var out := {}
	var f = (_d()["fit"] as Dictionary).get(gun, {})
	if f is Dictionary:
		for place in f:
			var p := str(f[place])
			if PARTS.has(p) and PARTS[p]["place"] == place and gun in PARTS[p]["for"] and owns(gun, p):
				out[place] = p
	return out


static func buy(gun: String, part: String) -> bool:
	if not PARTS.has(part) or not gun in PARTS[part]["for"] or owns(gun, part) or not Gear().pay(int(PARTS[part]["cost"])):
		return false
	var all: Dictionary = _d()["parts"]
	if not all.has(gun):
		all[gun] = []
	(all[gun] as Array).append(part)
	fit(gun, part)
	return true


## On, or off again if it's already on.
static func fit(gun: String, part: String) -> void:
	if not owns(gun, part):
		return
	var all: Dictionary = _d()["fit"]
	if not all.get(gun, null) is Dictionary:
		all[gun] = {}
	var place := str(PARTS[part]["place"])
	if str(all[gun].get(place, "")) == part:
		all[gun].erase(place)
	else:
		all[gun][place] = part
	Profile.save()


static func owns_side(id: String) -> bool:
	return id == "pistol" or id in (_d()["sides"] as Array)


static func side() -> String:
	var s := str(_d().get("side", "pistol"))
	return s if SIDES.has(s) and owns_side(s) else "pistol"


static func set_side(id: String) -> void:
	if owns_side(id):
		_d()["side"] = id
		Profile.save()


static func buy_side(id: String) -> bool:
	if not SIDES.has(id) or owns_side(id) or not Gear().pay(int(SIDES[id])):
		return false
	(_d()["sides"] as Array).append(id)
	set_side(id)
	return true


static func Gear() -> GDScript:
	return load("res://scripts/line/gear.gd")


## One gun with everything that's on it: a copy of its row in guns.gd.
static func with_parts(gun: String, on: Dictionary) -> Dictionary:
	var g: Dictionary = (G.GUNS[gun] as Dictionary).duplicate(true)
	for place in on:
		var p: Dictionary = PARTS[on[place]]
		var mul: Dictionary = p.get("mul", {})
		for k in mul:
			if k == "kick":
				g["kick"] = [float(g["kick"][0]) * float(mul[k]), float(g["kick"][1]) * float(mul[k])]
			elif k == "mag":
				var all := int(g["mag"]) * (int(g["spare"]) + 1)
				g["mag"] = int(round(int(g["mag"]) * float(mul[k])))
				g["spare"] = maxi(1, int(round(float(all) / int(g["mag"]))) - 1)
			else:
				g[k] = float(g[k]) * float(mul[k])
		for k in p.get("set", {}):
			g[k] = p["set"][k]
	return g


## What you carry, for the host of a Wi-Fi game: {side, fit: {gun: {place: part}}}.
static func mine() -> Dictionary:
	var f := {}
	for id in G.GUNS:
		if not fitted(id).is_empty():
			f[id] = fitted(id)
	return {"side": side(), "fit": f}


## The same from somebody else's computer: only parts and pistols there are.
static func checked(l: Dictionary) -> Dictionary:
	var f := {}
	var got = l.get("fit", {})
	if got is Dictionary and got.size() < 32:
		for id in got:
			if not G.GUNS.has(id) or not got[id] is Dictionary or got[id].size() > PLACES.size():
				continue
			f[id] = {}
			for place in got[id]:
				var p := str(got[id][place])
				if PARTS.has(p) and PARTS[p]["place"] == place and id in PARTS[p]["for"]:
					f[id][place] = p
	var s := str(l.get("side", "pistol"))
	return {"side": s if SIDES.has(s) else "pistol", "fit": f}


## Your soldier gets the pistol you chose, everything that's fitted, and the launcher as a third gun. (`l`: a friend's soldier.)
static func put_on(me: Node, l := {}) -> void:
	var out: Array = []
	for s in me.guns:
		var id := str(s["id"])
		if id == "pistol":
			id = side() if l.is_empty() else str(l["side"])
		var on: Dictionary = fitted(id) if l.is_empty() else (l["fit"] as Dictionary).get(id, {})
		var n: Dictionary = G.state(id)
		n["g"] = with_parts(id, on)
		n["fit"] = on
		n["ammo"] = int(n["g"]["mag"])
		n["spare"] = int(n["g"]["mag"]) * int(n["g"]["spare"])
		out.append(n)
	for s in out.duplicate():
		if s["fit"].get("under", "") == "gl40":
			var n: Dictionary = G.state("gl40")
			n["fit"] = s["fit"]
			out.append(n)
	me.guns = out
