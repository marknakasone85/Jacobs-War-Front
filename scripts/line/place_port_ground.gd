extends "res://scripts/line/site_ground.gd"
## The container port's ground: flat quays (site_ground.gd draws them from the plan's areas), and what floats: ground() knows the
## decks of the ship and the tugs, so people, waves and the map stand on them like on any street.

const DOOR := 2.4                          # how high the smooth part of a tug's side is over its deck

var ship: Dictionary = {}
var tugs: Array = []                       # [x0, y0, x1, y1, h]


func setup(p: Dictionary) -> void:
	super.setup(p)
	ship = p["ship"]
	for t: Array in p.get("tugs", []):
		var along: bool = t[2] == "x"
		tugs.append([float(t[0]), float(t[1]), float(t[0]) + (18.0 if along else 6.4), float(t[1]) + (6.4 if along else 18.0), 1.6])


## Half the ship's width at a spot along it (0 = there's no ship there): a square stern with soft corners, a round bow.
func beam(y: float) -> float:
	var y0 := float(ship["y"][0])
	var y1 := float(ship["y"][1])
	if y < y0 or y > y1:
		return 0.0
	var b := (float(ship["x"][1]) - float(ship["x"][0])) * 0.5
	if y < y0 + 4.0:
		return b - 1.6 * pow(1.0 - (y - y0) / 4.0, 2.0)
	var t := (y - (y1 - 26.0)) / 26.0
	return b if t <= 0.0 else b * sqrt(maxf(0.0, 1.0 - pow(t, 2.3)))


func middle() -> float:
	return (float(ship["x"][0]) + float(ship["x"][1])) * 0.5


## The ship's deck at a spot, or -99 when that's beside it. In front it's higher (the forecastle).
func deck(x: float, y: float) -> float:
	var u := absf(x - middle())
	if u >= beam(y):
		return -99.0
	return float(ship["fore"]) if y > 160.6 or y > 156.8 and u > 6.6 else float(ship["deck"])


func ground(x: float, y: float) -> float:
	if x < 92.0:
		var d := deck(x, y)
		if d > 0.0:
			return d
		for t: Array in tugs:
			if x >= t[0] and x <= t[2] and y >= t[1] and y <= t[3]:
				return t[4]
	return super.ground(x, y)
