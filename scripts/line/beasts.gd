extends RefCounted
## Monster Hunt: one row per monster (design/MONSTER_HUNT.md). Everything about balance is here; the body and the brain are in
## beast.gd, what's special about one in beast_<id>.gd, the story of its hunt in hunt_<id>.gd.
##   Profile.data["line_mode"] = "hunt", Profile.data["line_hunt"] = 1..8          tests: --line-mode=hunt --hunt=1
##   Profile.data["line_hunts"][id] = the hardest you've beaten it on ("easy", "normal", "hard")
##
## hp: what three phases take together on Normal. skin / hard / weak / throat: the share of a bullet that counts on its hide, on a
## weak spot that's shut, on one that's open, and in its throat when it's stunned. bang: the share of an explosion that counts.
## attacks: near / far (m) and face (radians off its nose) say when it uses one; wind = how long you see it coming; time = how long
## it goes on; rest = how long it needs afterwards; cd = not again for so long; dmg (a second, for time > 0; before the difficulty's
## share), push (m/s). kind = the shape on the ground: circle (r, ahead), fan (r, half), ring (r, hole), lane (r, wide), lob (n, r).
## walls = [reach, power] of what it does to houses. from = not before this phase. say = what your team shouts.
## toy = the little one on the shelf in the team room (trophies.gd).

const ROWS := [
	{"n": 1, "id": "lizard", "name": "Scorchjaw", "title": "the fire lizard", "level": "harbour", "where": "The harbour. Something is asleep in the square, and it snores smoke.",
		"trick": "He eats fuel tanks. Shoot the tank when it's in his mouth.", "clock": "Harbour at Dawn, some weeks later. 06:20.",
		"end": "SCORCHJAW HAS GONE HOME", "story": "No fire left, only hiccups.\nThe fishermen say the water in the bay is lovely and warm now.",
		"model": "lizard", "scale": 0.5, "wide": 2.5, "hp": 17500.0, "walk": 3.4, "run": 5.4, "turn": 0.95, "stand": 13.0,
		"skin": 0.05, "hard": 0.30, "weak": 1.0, "throat": 1.7, "bang": 0.55, "roar": "roar_lizard",
		"weak_name": "the spikes on his back", "stun": 8.0,
		"toy": {"scale": 0.0155, "turn": 235.0, "st": {"lie": 1.0, "curl": 1.0, "lid": 1.0, "ember": 0.6}},
		"attacks": {
			"breath": {"kind": "fan", "near": 5.0, "far": 25.0, "face": 0.55, "wind": 1.7, "time": 2.4, "rest": 1.0, "cd": 7.0, "dmg": 130.0, "r": 28.0, "half": 0.40, "w": 3.0,
				"say": ["Fire! Behind a wall! NOW!", "He's breathing in! Get behind something!", "Fire! Get out from in front of him!"]},
			"tail": {"kind": "fan", "near": 0.0, "far": 14.0, "back": true, "wind": 1.1, "rest": 0.9, "cd": 5.0, "dmg": 170.0, "push": 9.0, "r": 15.5, "half": 1.15, "w": 2.6, "walls": [4.0, 420.0],
				"say": ["Tail! TAIL!", "Mind the tail!", "Behind him! Tail! Get back!"]},
			"stomp": {"kind": "circle", "near": 0.0, "far": 9.0, "face": 1.3, "wind": 1.25, "rest": 0.9, "cd": 6.0, "dmg": 190.0, "push": 6.0, "r": 7.5, "ahead": 4.0, "w": 2.0, "walls": [5.0, 420.0],
				"say": ["Foot! Get out from under him!", "He's going to stamp! Move!", "Big foot! BIG FOOT!"]},
			"fireball": {"kind": "lob", "near": 20.0, "far": 95.0, "face": 0.6, "wind": 1.2, "rest": 1.1, "cd": 6.5, "dmg": 170.0, "push": 4.0, "r": 5.0, "n": [1, 2, 3], "w": 2.0, "walls": [4.0, 330.0],
				"say": ["He's spitting fire! Keep moving!", "Incoming! Get out of the red!", "Fireball! Move, move!"]}}},
	{"n": 2, "id": "ape", "name": "Thunderback", "title": "the giant ape", "level": "rooftops", "where": "The roofs of the old city. He has a tram."},
	{"n": 3, "id": "golem", "name": "Old Granite", "title": "the rock giant", "level": "avalanche", "where": "Avalanche Station. Mind which rock you hide behind."},
	{"n": 4, "id": "worm", "name": "The Burrower", "title": "the sand worm", "level": "canyon", "where": "Canyon Road. Walk softly."},
	{"n": 5, "id": "snake", "name": "Riverlong", "title": "the giant anaconda", "level": "jungle", "where": "The village on the river. That's not a log."},
	{"n": 6, "id": "moth", "name": "Duskwing", "title": "the giant moth", "level": "lightsout", "where": "The dark laboratory. It comes to the light."},
	{"n": 7, "id": "crane", "name": "The Stacker", "title": "the crane that won't stop working", "level": "port", "where": "The container port. Please stand clear."},
	{"n": 8, "id": "dragon", "name": "The Ember Queen", "title": "the dragon of the volcano", "level": "fortress", "where": "The fortress, and what lives above it."},
]
## How much it can take, how fast it is again, how much each of your team's shots counts next to yours. patience: after so many seconds
## in one phase every hit counts for more and more (up to three times), so nobody is stuck in it for ever.
const HARD := {"easy": {"hp": 0.75, "rest": 1.35, "team": 0.30, "wind": 1.25, "hold": 7.5, "patience": 80.0}, "normal": {"hp": 1.0, "rest": 1.0, "team": 0.26, "wind": 1.0, "hold": 6.0, "patience": 115.0}, "hard": {"hp": 1.45, "rest": 0.72, "team": 0.24, "wind": 0.85, "hold": 4.6, "patience": 170.0}}


static func row(n: int) -> Dictionary:
	return ROWS[clampi(n, 1, ROWS.size()) - 1]


## Can it be played? (Its row is complete and its story is there.)
static func ready(n: int) -> bool:
	return n >= 1 and n <= ROWS.size() and (ROWS[n - 1] as Dictionary).has("attacks") and ResourceLoader.exists(story(n))


static func story(n: int) -> String:
	return "res://scripts/line/hunt_%s.gd" % str(row(n)["id"])


## The hunt to play now, 0 = none: another mode, or it isn't made yet.
static func picked() -> int:
	if Settings.arg("line-mode", str(Profile.data.get("line_mode", "story"))) != "hunt":
		return 0
	var n := int(Settings.arg("hunt", str(Profile.data.get("line_hunt", 1))))
	return n if ready(n) else 1


## The hardest it was beaten on: "" easy normal hard.
static func best(id: String) -> String:
	return str((Profile.data.get("line_hunts", {}) as Dictionary).get(id, ""))
