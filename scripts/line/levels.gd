extends RefCounted
## Every level of Hold the Line, in order. A row is all the game needs to load one (design/LEVELS.md). A level whose place
## isn't built yet (its script is missing) shows as "coming" on the start screen.

const ROWS := [
	{"n": 1, "id": "harbour", "name": "Harbour at Dawn", "where": "A Greek island, held by the Regent's army. Bring us the fort.", "clock": "A Greek island. 05:52.",
		"plan": "res://design/harbour_town.json", "place": "res://scripts/line/level.gd", "mission": "res://scripts/line/mission_harbour.gd", "biome": "island",
		"end": "THE HARBOUR IS OURS", "story": "The sun is up. The fishermen bring your boats in.\nOn the wall map, somebody draws the first line."},
	{"n": 2, "id": "rooftops", "name": "Rooftops", "where": "A steep old city on a river. Go down over the roofs and take the customs hall.", "clock": "Lisbon. 12:10.",
		"end": "THE CITY IS OURS", "story": "The trams run again before you've put your boots back on.\nThe file has the same black circle on it. That makes two."},
	{"n": 3, "id": "avalanche", "name": "Avalanche Station", "where": "A radar station high in the Alps. Bring your gloves.", "clock": "The Swiss Alps. 08:20.",
		"end": "THE MOUNTAIN IS QUIET", "story": "The dish is under forty metres of snow.\nThe dog got a medal. He ate it."},
	{"n": 4, "id": "airfield", "name": "Savanna Airfield", "where": "The Marshal's helicopters, on the ground for once. Keep it that way.", "clock": "Kenya. 15:40.",
		"end": "NOTHING FLIES TONIGHT", "story": "The zebras have the runway back.\nThe Marshal got away in the last helicopter. His map shows a fortress in the rainforest."},
	{"n": 5, "id": "gorilla", "name": "Gorilla Country", "where": "The Marshal's fortress, deep in the rainforest. Pack a banana.", "clock": "The Congo. 07:10.",
		"end": "THE FOREST HAS ITS WALLS BACK", "story": "The Marshal asked to be locked up. Anywhere, as long as it's far from the gorillas.\nTumbo kept his hat."},
	{"n": 6, "id": "canyon", "name": "Canyon Road", "where": "A drone base cut into the cliffs. There's a storm coming, and that's good news.", "clock": "Jordan. 11:05.",
		"end": "THE SKY IS EMPTY", "story": "The sand covers the tracks, yours too.\nEvery drone was built in the same factory. Nobody knows where."},
	{"n": 7, "id": "jungle", "name": "Sloth Border", "where": "The Colonel's hidden camp, and the forest he's flattening.", "clock": "The Amazon. 06:30.",
		"end": "THE FOREST STAYS", "story": "The sloths haven't noticed anything. That's how you know it went well."},
	{"n": 8, "id": "bigdig", "name": "The Big Dig", "where": "Down into a pit you could lose a city in.", "clock": "The Atacama. 18:50.",
		"end": "THE DIGGING STOPS", "story": "He wasn't digging for copper.\nThe crates are marked for an island that isn't on any map."},
	{"n": 9, "id": "port", "name": "Container Port", "where": "Ten thousand steel boxes. The Admiral is in one of them.", "clock": "Sydney. 13:15.",
		"end": "THE SHIP STAYS HERE", "story": "The ship's papers name the island's owner: M. Scorn."},
	{"n": 10, "id": "bridge", "name": "Monsoon Bridge", "where": "They need this bridge. So hold it, and then don't leave it standing.", "clock": "Thailand. 16:00.",
		"end": "NOBODY CROSSES TODAY", "story": "The river takes the bridge, and the people take you in.\nThe rice is very good."},
	{"n": 11, "id": "train", "name": "The Iron Train", "where": "An armoured train in the snow. Get on it before the bridge.", "clock": "The mountains of Japan. 07:45.",
		"end": "END OF THE LINE", "story": "The last wagon had a map table in it.\nAll the lines meet in one place."},
	{"n": 12, "id": "lightsout", "name": "Lights Out", "where": "The lab where he makes the monsters. It's dark there for four months a year.", "clock": "Svalbard. It's always night.",
		"end": "THE LAB IS DARK", "story": "Something big swam away under the ice.\nThe polar bear pretends it was never scared."},
	{"n": 13, "id": "fortress", "name": "The Fortress", "where": "Everybody you helped is coming to help you.", "clock": "Scorn's island. 04:30.",
		"end": "HE HAS A LOT OF QUESTIONS TO ANSWER", "story": "The sun comes up over an island that's on every map now.\nThank you, all call signs. Go home."},
]


static func row(n: int) -> Dictionary:
	var r: Dictionary = (ROWS[clampi(n, 1, ROWS.size()) - 1] as Dictionary).duplicate()
	var id := str(r["id"])
	for k in [["plan", "res://design/%s.json"], ["place", "res://scripts/line/place_%s.gd"], ["mission", "res://scripts/line/mission_%s.gd"]]:
		if not r.has(k[0]):
			r[k[0]] = str(k[1]) % id
	if not r.has("cloth"):                      # what our squad wears there
		r["cloth"] = {"rooftops": "woodland", "avalanche": "winter", "gorilla": "jungle", "jungle": "jungle", "bridge": "jungle", "train": "winter", "lightsout": "winter"}.get(id, "desert")
	if not r.has("biome"):
		r["biome"] = {"avalanche": "snow", "train": "snow", "lightsout": "snow", "canyon": "desert", "airfield": "savanna", "bigdig": "desert"}.get(id, "island")
	return r


const BUILT := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]                # finished and tested: these can be picked. Tests can start any other with --line-level.


const TOGETHER := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]                # and these with friends over the Wi-Fi: every one that wire_check.sh has seen to its end (stages 2 and 3)


## Can it be played with friends?
static func with_friends(n: int, testing := false) -> bool:
	return ready(n, testing) and (testing or n in TOGETHER)


## Can it be played?
static func ready(n: int, testing := false) -> bool:
	var r := row(n)
	return (testing or n in BUILT) and FileAccess.file_exists(r["plan"]) and ResourceLoader.exists(r["place"]) and ResourceLoader.exists(r["mission"])


static func by_id(id: String) -> int:
	for r in ROWS:
		if str(r["id"]) == id or str(r["n"]) == id:
			return int(r["n"])
	return 1
