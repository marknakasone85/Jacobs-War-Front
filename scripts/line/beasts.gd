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
## toy = the little one on the shelf in the team room (trophies.gd); up: some of it is under the ground here (m).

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
	{"n": 2, "id": "ape", "name": "Thunderback", "title": "the giant ape", "level": "rooftops", "where": "The roofs of the old city. Somebody up there is drumming, and a tram is missing.",
		"counts": "Bells you rang", "trick": "He hates bells. Shoot one, or hold E beside it.", "clock": "The old city. 17:45.",
		"end": "THUNDERBACK IS ASLEEP", "story": "He snores so loudly that the trams stop out of politeness.\nThe helmet is his now. Nobody has asked for it back.",
		"model": "ape", "scale": 0.42, "wide": 2.1, "hp": 15500.0, "walk": 4.0, "run": 6.4, "turn": 2.2, "stand": 9.0,
		"skin": 0.06, "hard": 0.30, "weak": 1.0, "throat": 1.0, "bang": 0.55, "roar": "roar_ape",
		"weak_name": "the scar on his chest", "stun": 7.0, "faces": true,
		"toy": {"scale": 0.021, "turn": 200.0, "st": {"sit": 1.0, "sleepy": 1.0, "lid": 1.0, "ember": 0.5}},
		"attacks": {
			"throw": {"kind": "lob", "near": 9.0, "far": 85.0, "wind": 1.5, "rest": 0.9, "cd": 4.5, "dmg": 125.0, "push": 5.0, "r": 4.4, "n": [1, 2, 3], "walls": [3.5, 300.0],
				"say": ["He's throwing a chimney! Move!", "Incoming! That's half a roof!", "Heads up! Get out of the red!"]},
			"leap": {"kind": "circle", "near": 0.0, "far": 46.0, "wind": 0.6, "rest": 0.8, "cd": 8.0, "dmg": 150.0, "push": 8.0, "r": 5.8, "walls": [4.5, 380.0],
				"say": ["He's jumping! He's coming down on you!", "Look up! LOOK UP!", "He's in the air! Get out from under him!"]},
			"pound": {"kind": "circle", "near": 0.0, "far": 11.0, "ahead": 3.6, "wind": 1.25, "rest": 1.1, "cd": 5.0, "dmg": 155.0, "push": 7.0, "r": 5.5, "walls": [4.0, 380.0],
				"say": ["Both fists! JUMP!", "Here comes the ground! Jump!", "Jump over it! JUMP!"]},
			"swat": {"kind": "fan", "near": 0.0, "far": 11.0, "wind": 0.95, "rest": 0.7, "cd": 2.5, "dmg": 105.0, "push": 10.0, "r": 9.5, "half": 0.95,
				"say": ["Watch his hand!", "Duck! Get back!"]}}},
	{"n": 3, "id": "golem", "name": "Old Granite", "title": "the rock giant", "level": "avalanche", "where": "Avalanche Station. There's one rock too many. Mind which one you hide behind.",
		"counts": "Baths in the ice", "trick": "He's heavy, and the ice isn't. Get him onto a pond, then blow it up.", "clock": "The Swiss Alps. 15:10.",
		"end": "OLD GRANITE IS JUST ROCKS", "story": "The station has the best rock garden in the Alps now.\nA marmot has moved in on the top floor.",
		"model": "golem", "scale": 0.46, "wide": 2.6, "hp": 20500.0, "walk": 3.0, "run": 4.4, "turn": 0.9, "stand": 5.5,
		"skin": 0.01, "hard": 0.35, "weak": 1.0, "throat": 1.0, "bang": 0.45, "roar": "roar_golem",
		"weak_name": "the crystal in his chest", "stun": 8.0, "faces": true,
		"toy": {"scale": 0.0165, "turn": 205.0, "st": {"ember": 0.7}},
		"attacks": {
			"slam": {"kind": "circle", "near": 0.0, "far": 12.0, "face": 0.8, "ahead": 5.0, "wind": 1.75, "rest": 1.0, "cd": 4.5, "dmg": 150.0, "push": 8.0, "r": 6.0, "w": 2.0, "walls": [6.0, 520.0],
				"say": ["Fists! Get back!", "He's going to flatten something! Not me!", "Get out from under those fists!"]},
			"quake": {"kind": "circle", "near": 0.0, "far": 30.0, "wind": 1.9, "rest": 1.2, "cd": 10.0, "dmg": 130.0, "push": 6.0, "r": 5.0, "reach": 27.0, "w": 2.2,
				"say": ["His foot's going up! Get ready to JUMP!", "Quake! JUMP when it gets to you!", "Foot! JUMP! JUMP!"]},
			"throw": {"kind": "lob", "near": 13.0, "far": 90.0, "face": 0.7, "wind": 1.7, "rest": 0.9, "cd": 5.0, "dmg": 180.0, "push": 6.0, "r": 5.0, "n": [1, 1, 2], "w": 2.0, "walls": [4.5, 420.0],
				"say": ["Rock! ROCK!", "Boulder in the air! Move!", "He's throwing bits of mountain!"]},
			"roll": {"kind": "lane", "near": 9.0, "far": 36.0, "face": 0.3, "from": 2, "wind": 1.7, "rest": 0.9, "cd": 8.0, "dmg": 150.0, "push": 9.0, "r": 38.0, "wide": 4.6, "w": 2.0,
				"say": ["He's bowling! Out of the lane!", "It's rolling this way! Sideways! SIDEWAYS!", "Get out of the lane!"]}}},
	{"n": 4, "id": "worm", "name": "The Burrower", "title": "the sand worm", "level": "canyon", "where": "Canyon Road. Three trucks drove in and none came out. Walk softly.",
		"counts": "Packs it swallowed", "trick": "It hunts by ear. Leave it a bomb pack: it swallows it, then press B.", "clock": "Jordan. 16:20.",
		"end": "THE BURROWER HAS GONE HOME", "story": "Every now and then the desert burps.\nThe camels have stopped being surprised.",
		"model": "worm", "scale": 0.44, "wide": 1.9, "hp": 20500.0, "walk": 5.0, "run": 6.6, "turn": 2.4, "stand": 9.0,
		"skin": 0.05, "hard": 0.30, "weak": 1.0, "throat": 1.0, "bang": 0.5, "roar": "roar_worm",
		"weak_name": "its glowing mouth", "stun": 8.0, "faces": true,
		"toy": {"scale": 0.0095, "up": 0.285, "turn": 200.0, "st": {"rise": 1.0, "sulk": 1.0, "ember": 0.5}},
		"attacks": {
			"burst": {"kind": "none", "near": 999.0, "far": 0.0, "wind": 2.0, "rest": 0.0, "cd": 0.0, "dmg": 170.0, "r": 5.4,
				"say": ["It's right under you! MOVE!", "The ground! Get off it!", "It's coming up! Run!"]},
			"slam": {"kind": "lane", "near": 0.0, "far": 17.0, "face": 0.5, "wind": 1.35, "rest": 1.5, "cd": 3.5, "dmg": 175.0, "push": 8.0, "r": 17.0, "wide": 5.0, "w": 2.2,
				"say": ["It's falling this way! Sideways!", "Timber! Get out of the lane!", "It's coming down! Left or right, just go!"]},
			"spit": {"kind": "lob", "near": 9.0, "far": 60.0, "face": 0.8, "wind": 1.3, "rest": 0.9, "cd": 4.0, "dmg": 140.0, "push": 5.0, "r": 4.2, "n": [2, 3, 4], "w": 1.8, "walls": [3.5, 260.0],
				"say": ["It's spitting rocks! Move!", "Incoming! It's got terrible manners!", "Rocks! Get out of the red!"]}}},
	{"n": 5, "id": "snake", "name": "Riverlong", "title": "the giant anaconda", "level": "jungle", "where": "The village on the river. There's a very good trunk over the creek. Don't sit on it.",
		"plan": {"cut": [[58, 90, 13], [44, 93, 12], [33, 97, 10], [69, 98, 8], [52, 76, 7], [82, 128, 9], [81, 118, 8], [82, 149, 8], [93, 157, 8], [80, 108, 7], [103, 73, 13], [104, 49, 8], [111, 63, 7]]},
		"counts": "Trees he bit", "trick": "He strikes in a straight line. Stand in front of a thick tree and jump aside.", "clock": "The Amazon. 06:50.",
		"end": "RIVERLONG HAS FLOATED AWAY", "story": "He woke up three countries further on, with a headache.\nThe parrots stayed on for the whole trip.",
		"model": "snake", "scale": 0.42, "wide": 1.15, "hp": 21000.0, "walk": 5.5, "run": 9.5, "turn": 2.6, "stand": 13.0, "kick": 0.0,
		"skin": 0.05, "hard": 0.30, "weak": 1.0, "throat": 1.0, "bang": 0.5, "roar": "roar_worm",
		"weak_name": "his soft throat", "stun": 7.0,
		"toy": {"scale": 0.0185, "turn": 200.0, "st": {"heap": true, "lid": 0.35, "tongue": 1.0}},
		"attacks": {
			"strike": {"kind": "lane", "near": 0.0, "far": 24.0, "wind": 1.55, "rest": 1.5, "cd": 0.5, "dmg": 150.0, "push": 9.0, "r": 23.0, "wide": 3.6,
				"say": ["He's going to strike! Sideways!", "Out of the lane! NOW!", "Straight at you! Jump aside!"]},
			"sweep": {"kind": "fan", "near": 0.0, "far": 9.0, "wind": 1.0, "rest": 0.9, "cd": 4.0, "dmg": 100.0, "push": 9.0, "r": 8.5, "half": 1.05,
				"say": ["Watch his head!", "Too close! Back!"]},
			"coil": {"kind": "none", "near": 0.0, "far": 15.0, "wind": 3.1, "rest": 1.0, "cd": 14.0, "dmg": 150.0, "push": 4.0, "r": 6.0,
				"say": ["He's going round you! Get out of there!", "It's a ring! Climb over him!", "Out! OUT! Before he pulls it tight!"]},
			"splash": {"kind": "circle", "near": 0.0, "far": 30.0, "ahead": 4.0, "wind": 1.6, "rest": 1.1, "cd": 7.0, "dmg": 130.0, "push": 5.0, "r": 4.5,
				"say": ["He's going to belly-flop! JUMP!", "Wave! Jump over it!"]}}},
	{"n": 6, "id": "moth", "name": "Duskwing", "title": "the giant moth", "level": "lightsout", "where": "The long night in the north. The lamps are going out, and somebody eats woolly jumpers.",
		"counts": "Times it hit the wires", "trick": "It comes to the light. Switch a big lamp on, and it flies into the wires over it.", "clock": "The long night. No time at all.",
		"end": "DUSKWING IS LOOKING FOR THE MOON", "story": "On clear nights you can see it go across, very small.\nIt has eleven jumpers to keep it warm.",
		"model": "moth", "scale": 0.43, "wide": 2.0, "hp": 17500.0, "walk": 2.0, "run": 3.0, "turn": 2.2, "stand": 9.0, "kick": 0.0, "sweeps": 3.4,
		"skin": 0.06, "hard": 0.30, "weak": 1.0, "throat": 1.0, "bang": 0.55, "roar": "roar_moth",
		"weak_name": "its glowing head", "stun": 8.0, "faces": true,
		"toy": {"scale": 0.0100, "turn": 205.0, "st": {"action": "gust", "t": 0.55, "wind": 1.2, "length": 99.0}},
		"attacks": {
			"dive": {"kind": "lane", "near": 0.0, "far": 60.0, "wind": 1.35, "rest": 3.0, "cd": 0.5, "dmg": 160.0, "push": 9.0, "r": 50.0, "wide": 6.4,
				"say": ["It's diving! Out of the lane!", "Down! It's coming in low! Sideways!", "Incoming, from above! Move!"]},
			"gust": {"kind": "fan", "near": 0.0, "far": 18.0, "wind": 1.2, "rest": 1.0, "cd": 7.0, "dmg": 60.0, "r": 17.0, "half": 0.62,
				"say": ["It's going to blow us away!", "Hold on to something!", "Wind! Get out of the way!"]},
			"dust": {"kind": "circle", "near": 0.0, "far": 14.0, "wind": 1.2, "rest": 1.4, "cd": 9.0, "dmg": 0.0, "r": 7.5,
				"say": ["Glitter! Don't stand in it!", "It's snowing glitter! Get out of it!"]}}},
	{"n": 7, "id": "crane", "name": "The Stacker", "title": "the crane that won't stop working", "level": "port", "where": "The container port. Please stand clear.",
		"counts": "Red buttons pressed", "trick": "Every machine has a red button. This one has four, one on each leg. Shoot out its lamps first.", "clock": "The container port. 13:15.",
		"end": "THE STACKER IS SWITCHED OFF", "story": "It's folded up behind the lunch garden now.\nOnce a day it still says sorry for any inconvenience.",
		"model": "crane", "scale": 1.0, "wide": 4.0, "hp": 17000.0, "walk": 3.1, "run": 5.0, "turn": 0.85, "stand": 15.0,
		"skin": 0.04, "hard": 0.10, "weak": 1.0, "throat": 1.0, "bang": 0.4, "roar": "roar_crane",
		"weak_name": "its four lamps, and the core in its belly", "stun": 8.0, "lamp": 420.0, "claw_speed": 4.3,          # lamp: what one takes; claw_speed: m/s (you run 6.2)
		"toy": {"scale": 0.029, "turn": 205.0, "st": {"brow": 0.4, "lamps": [0.6, 0.6, 0.5, 0.5]}},
		"attacks": {
			"drop": {"kind": "lob", "near": 7.0, "far": 90.0, "face": 0.9, "wind": 1.1, "rest": 1.4, "cd": 4.5, "dmg": 150.0, "push": 6.0, "r": 3.4, "n": [1, 2, 3], "w": 2.4, "walls": [4.0, 330.0],
				"say": ["Box! Look up! LOOK UP!", "It's dropping a container on somebody! Out of the shadow!", "Special delivery! Get out from under it!"]},
			"claw": {"kind": "chase", "near": 5.0, "far": 38.0, "face": 1.2, "wind": 0.9, "time": 3.4, "rest": 0.6, "cd": 11.0, "dmg": 60.0, "r": 2.3, "w": 2.0,
				"say": ["The claw! Run! Don't stop!", "It's after somebody with that claw! Keep running!", "Claw! It's like the machine at the fair!"]},
			"steam": {"kind": "circle", "near": 0.0, "far": 11.0, "face": 4.0, "wind": 1.35, "time": 1.5, "rest": 0.6, "cd": 5.0, "dmg": 85.0, "r": 9.0, "w": 6.0,
				"say": ["Steam! Get out from under it!", "It's going to boil us! Out!", "Hot! Hot! Get away from its feet!"]},
			"swing": {"kind": "fan", "near": 6.0, "far": 19.0, "face": 0.7, "from": 2, "wind": 1.5, "rest": 1.0, "cd": 7.0, "dmg": 140.0, "push": 10.0, "r": 17.0, "half": 0.95, "w": 2.2, "walls": [5.0, 420.0],
				"say": ["It's swinging a box! Get back!", "Wrecking ball! Out of the way!", "Duck! No, don't duck! RUN!"]}}},
	{"n": 8, "id": "dragon", "name": "The Ember Queen", "title": "the dragon of the volcano", "level": "fortress", "where": "The fortress, and what lives above it.",
		"counts": "Cold showers", "trick": "Put her fire out: shoot the water tank when she has landed beside it. And find out why she's so angry.", "clock": "Scorn's volcano island. 06:05, sunrise.",
		"end": "THE EMBER QUEEN IS HOME", "story": "The boats can land again. She waves at them. Sort of.\nSome nights you can hear a second, very small roar.",
		"model": "dragon", "scale": 1.0, "wide": 2.6, "hp": 34000.0, "walk": 3.2, "run": 5.2, "turn": 1.5, "stand": 13.0,
		"skin": 0.05, "hard": 0.22, "weak": 1.0, "throat": 1.0, "bang": 0.5, "roar": "roar_dragon",
		"weak_name": "the cracks in her chest, when her fire is out", "stun": 8.0, "faces": true, "puff": 900.0,          # puff: how much she takes in the air before she has to land
		"toy": {"scale": 0.043, "turn": 202.0, "st": {"trail": [0.5, 0.6, 0.6, 0.55, 0.5, 0.4], "lid": 0.25, "ember": 1.6}},
		"attacks": {
			"strafe": {"kind": "none", "near": 999.0, "far": 0.0, "wind": 2.1, "rest": 0.5, "cd": 6.0, "dmg": 140.0, "r": 40.0, "wide": 5.0, "w": 2.4,
				"say": ["She's coming in! Fire along the ground! Sideways!", "Line of fire! Get out of the lane!", "She's lining up! Left or right, GO!"]},
			"grab": {"kind": "none", "near": 999.0, "far": 0.0, "wind": 2.2, "rest": 1.0, "cd": 12.0, "dmg": 45.0, "r": 2.6, "w": 1.7,
				"say": ["She's diving! Run! Don't stop!", "Look up! She wants to take somebody along!", "Dive! DIVE! I mean SHE's diving! You run!"]},
			"spit": {"kind": "none", "near": 999.0, "far": 0.0, "wind": 1.0, "rest": 0.6, "cd": 5.0, "dmg": 145.0, "push": 4.0, "r": 4.2, "n": [2, 3, 4], "w": 1.8, "walls": [3.5, 260.0],
				"say": ["Fireballs! Keep moving!", "She's spitting! Out of the red!", "Incoming! Hot ones!"]},
			"land": {"kind": "none", "near": 999.0, "far": 0.0, "wind": 2.3, "rest": 0.6, "cd": 0.0, "dmg": 110.0, "push": 8.0, "r": 5.2},
			"breath": {"kind": "fan", "near": 5.0, "far": 24.0, "face": 0.6, "wind": 1.8, "time": 2.2, "rest": 1.2, "cd": 5.0, "dmg": 118.0, "r": 25.0, "half": 0.36, "w": 2.6,
				"say": ["Fire! Behind something! NOW!", "She's breathing in! Get out from in front of her!", "Fire! Behind a wall!"]},
			"tail": {"kind": "fan", "near": 0.0, "far": 14.0, "back": true, "wind": 1.1, "rest": 0.9, "cd": 4.0, "dmg": 140.0, "push": 9.0, "r": 14.0, "half": 1.05, "w": 2.6, "walls": [3.5, 300.0],
				"say": ["Tail! TAIL!", "Behind her! Tail! Get back!"]},
			"wings": {"kind": "fan", "near": 0.0, "far": 14.0, "face": 1.0, "wind": 1.35, "rest": 1.0, "cd": 6.0, "dmg": 80.0, "push": 14.0, "r": 13.0, "half": 1.15, "w": 2.2, "walls": [3.0, 200.0],
				"say": ["Wings! Hold on to your hat!", "She's going to blow us off the island! Get back!"]}}},
]
## How much it can take, how fast it is again, how much each of your team's shots counts next to yours. patience: after so many seconds
## in one phase every hit counts for more and more (up to three times), so nobody is stuck in it for ever.
## blow: the share of a blow that counts (on Hard whoever is well survives one, not two).
const HARD := {"easy": {"hp": 0.75, "rest": 1.35, "team": 0.30, "wind": 1.25, "hold": 7.5, "patience": 80.0}, "normal": {"hp": 1.0, "rest": 1.0, "team": 0.26, "wind": 1.0, "hold": 6.0, "patience": 115.0}, "hard": {"hp": 1.45, "rest": 0.72, "team": 0.24, "wind": 0.85, "hold": 4.6, "patience": 150.0, "blow": 0.75}}


static func row(n: int) -> Dictionary:
	return ROWS[clampi(n, 1, ROWS.size()) - 1]


## Can it be played? (Its row is complete and its story is there.)
static func ready(n: int) -> bool:
	return n >= 1 and n <= ROWS.size() and (ROWS[n - 1] as Dictionary).has("attacks") and ResourceLoader.exists(story(n))


## The ones friends can hunt together (every one that wire_check.sh has seen to its end), and what a number from the lobby becomes.
const TOGETHER := [1, 2, 3, 4, 5, 6, 7, 8]

static func with_friends(n: int, testing := false) -> bool:
	return ready(n) and (testing or n in TOGETHER)


static func together(n: Variant, testing := false) -> int:
	var k := int(n) if typeof(n) in [TYPE_INT, TYPE_FLOAT] else 1
	return k if with_friends(k, testing) else 1


static func story(n: int) -> String:
	return "res://scripts/line/hunt_%s.gd" % str(row(n)["id"])


## The hunt to play now, 0 = none: another mode, or it isn't made yet.
static func picked() -> int:
	if is_instance_valid(Net.wire):          # with friends the host has picked it
		return int(Net.battle_cfg.get("hunt", 1)) if str(Net.battle_cfg.get("fight", "story")) == "hunt" else 0
	if Settings.arg("line-mode", str(Profile.data.get("line_mode", "story"))) != "hunt":
		return 0
	var n := int(Settings.arg("hunt", str(Profile.data.get("line_hunt", 1))))
	return n if ready(n) else 1


## The hardest it was beaten on: "" easy normal hard.
static func best(id: String) -> String:
	return str((Profile.data.get("line_hunts", {}) as Dictionary).get(id, ""))
