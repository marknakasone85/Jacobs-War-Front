extends RefCounted
## What every house is: its colours, doors, rooms, and the furniture in them.
## Furniture is a few boxes each; the bigger pieces stop bullets and people, and make cover.
## HOUSES has the harbour's houses by name. Any other place says it in its plan: see config().

const Kit := preload("res://scripts/line/town_kit.gd")

const WHITE := Color(0.87, 0.85, 0.80, 0.0)                    # alpha 0 = Kit.PLASTER
const CREAM := Color(0.84, 0.76, 0.62, 0.0)
const OCHRE := Color(0.79, 0.66, 0.46, 0.0)
const ROSE := Color(0.77, 0.61, 0.55, 0.0)
const SKY := Color(0.60, 0.70, 0.75, 0.0)
const BLUE_P := Color(0.09, 0.27, 0.50, 6 / 255.0)             # Kit.PAINT
const TEAL_P := Color(0.12, 0.36, 0.38, 6 / 255.0)
const OCHRE_P := Color(0.62, 0.40, 0.13, 6 / 255.0)
const GREEN_P := Color(0.16, 0.31, 0.20, 6 / 255.0)
const RED_P := Color(0.48, 0.13, 0.09, 6 / 255.0)
const GREY_P := Color(0.34, 0.37, 0.38, 6 / 255.0)
const B_BLUE := Color(0.22, 0.38, 0.55, 0.0)
const B_GREY := Color(0.48, 0.46, 0.43, 0.0)
const B_OCHRE := Color(0.66, 0.44, 0.22, 0.0)
const STONE := Color(0.62, 0.57, 0.49, 1 / 255.0)              # Kit.MASONRY
const BLOCK := Color(0.63, 0.58, 0.50, 21 / 255.0)             # Kit.ASHLAR
const INSIDE := [Color(0.80, 0.77, 0.70, 0.0), Color(0.76, 0.69, 0.55, 0.0), Color(0.62, 0.69, 0.68, 0.0), Color(0.78, 0.66, 0.55, 0.0), Color(0.70, 0.72, 0.62, 0.0)]
const OAK := Color(0.41, 0.33, 0.25, 2 / 255.0)
const PINE := Color(0.53, 0.45, 0.34, 2 / 255.0)
const DARKOAK := Color(0.24, 0.19, 0.15, 2 / 255.0)
const LYING := Color(0.44, 0.36, 0.27, 22 / 255.0)
const TILE_RED := Color(0.47, 0.35, 0.28, 14 / 255.0)
const TILE_GREY := Color(0.44, 0.43, 0.40, 14 / 255.0)
const TILE_BLUE := Color(0.36, 0.43, 0.46, 14 / 255.0)
const BARE := Color(0.50, 0.47, 0.42, 5 / 255.0)               # Kit.CONCRETE
const STRAW := Color(0.58, 0.45, 0.22, 12 / 255.0)
const IRON := Color(0.20, 0.20, 0.20, 7 / 255.0)
const LINEN := Color(0.74, 0.71, 0.64, 16 / 255.0)

const HOUSES := {
	"Boat Shed": {"wall": SKY, "trim": BLUE_P, "fh": 4.2, "room": 999.0, "roles": [["boatshed"]], "floor0": BARE, "sign": "BOAT SHED", "shutters": false, "pots": false,
		"open": [[0, "S", 1, "gate"], [0, "S", 3, "gate"], [0, "S", 5, "gate"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Fish Market": {"big_lamp": true, "wall": WHITE, "trim": BLUE_P, "band": B_BLUE, "room": 999.0, "roles": [["fishmarket"]], "floor0": TILE_BLUE, "sign": "FISH MARKET", "awning": Color(0.10, 0.28, 0.48), "lit": 1.0, "beams": false,
		"open": [[0, "S", 0, "shop"], [0, "S", 1, "wide"], [0, "S", 2, "shop"], [0, "S", 3, "wide"], [0, "S", 4, "shop"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Ice House": {"wall": SKY, "trim": GREY_P, "room": 999.0, "roles": [["icehouse"]], "floor0": BARE, "sign": "ICE", "sealed": true, "lit": 1.0, "beams": false, "open": [[0, "S", 1, "wide"], [0, "W", 0, "door"], [0, "E", 0, "door"]]},
	"Net Loft": {"wall": CREAM, "trim": TEAL_P, "hall": -1, "roles": [["nets", "store"], ["nets", "bed"]], "sign": "NETS & ROPES", "sign_at": 0.3, "floor0": BARE, "open": [[0, "S", 3, "door"], [0, "S", 1, "wide"], [0, "W", 0, "door"]]},
	"Taverna": {"big_lamp": true, "wall": WHITE, "trim": BLUE_P, "band": B_BLUE, "hall": 0, "room0": 60.0, "roles": [["taverna", "kitchen"], ["living", "bed", "bed"]], "sign": "TAVERNA", "awning": Color(0.45, 0.10, 0.08), "lit": 0.9, "balcony": 2,
		"open": [[0, "S", 0, "door"], [0, "S", 1, "wide"], [0, "S", 2, "shop"], [0, "S", 3, "wide"], [0, "E", 0, "door"]]},
	"Hotel Aegean": {"big_lamp": true, "wall": ROSE, "trim": GREEN_P, "band": B_GREY, "hall": 2, "room": 34.0, "room0": 70.0, "roles": [["lobby", "bar", "dining", "office"], ["hotel"], ["hotel"], ["hotel"]], "sign": "HOTEL AEGEAN", "lit": 0.55, "balcony": 4, "blank": 0.0, "floor0": TILE_GREY,
		"open": [[0, "S", 2, "wide"], [0, "S", 0, "door"], [0, "E", 0, "door"], [0, "W", 0, "door"], [3, "S", 0, "window"], [3, "W", 0, "window"]]},
	"Harbour Office": {"wall": CREAM, "trim": BLUE_P, "hall": 0, "roles": [["office", "store"], ["radio", "office"]], "sign": "HARBOUR OFFICE", "open": [[0, "S", 0, "door"], [0, "E", 0, "door"]]},
	"Warehouse": {"wall": CREAM, "trim": RED_P, "fh": 4.2, "room": 999.0, "roles": [["warehouse"]], "floor0": BARE, "sign": "WAREHOUSE 2", "shutters": false, "pots": false,
		"open": [[0, "S", 1, "gate"], [0, "S", 5, "gate"], [0, "S", 8, "gate"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Customs House": {"wall": OCHRE, "trim": GREEN_P, "hall": 2, "roles": [["counter", "office", "store"], ["office", "office", "bunk"]], "sign": "CUSTOMS", "open": [[0, "S", 2, "wide"], [0, "W", 0, "door"], [0, "S", 4, "door"]]},
	"Fisher's House": {"wall": WHITE, "trim": BLUE_P, "hall": 0, "roles": [["living", "kitchen"], ["bed", "bed"]], "open": [[0, "S", 0, "door"], [0, "E", 0, "door"]]},
	"Blue House": {"wall": SKY, "trim": BLUE_P, "hall": -1, "roles": [["kitchen", "living"], ["bed", "living"]], "open": [[0, "S", 2, "door"], [0, "W", 0, "door"]]},
	"Bakery": {"big_lamp": true, "wall": WHITE, "trim": OCHRE_P, "band": B_OCHRE, "hall": 0, "room0": 72.0, "roles": [["bakery", "bakehouse"], ["living", "bed", "kitchen"]], "sign": "BAKERY", "sign_col": Color(0.42, 0.22, 0.08), "awning": Color(0.60, 0.36, 0.10), "lit": 1.0,
		"open": [[0, "S", 0, "door"], [0, "S", 1, "shop"], [0, "S", 2, "wide"], [0, "S", 3, "shop"], [0, "E", 0, "door"]]},
	"Grocer": {"wall": CREAM, "trim": GREEN_P, "hall": -1, "room0": 60.0, "roles": [["grocer", "store"], ["living", "bed"]], "sign": "GROCER", "sign_at": 0.38, "awning": Color(0.12, 0.34, 0.17), "open": [[0, "S", 0, "shop"], [0, "S", 1, "wide"], [0, "S", 2, "shop"], [0, "S", 3, "door"], [0, "W", 0, "door"]]},
	"Barber": {"wall": WHITE, "trim": RED_P, "hall": 0, "roles": [["barber", "store"], ["living", "bed"]], "sign": "BARBER", "sign_at": 0.66, "open": [[0, "S", 0, "door"], [0, "S", 1, "door"], [0, "S", 2, "shop"], [0, "E", 0, "door"]]},
	"School": {"wall": OCHRE, "trim": BLUE_P, "band": B_GREY, "hall": 2, "room": 60.0, "roles": [["class", "office", "class", "books"], ["class", "class", "class", "books"]], "sign": "SCHOOL", "blank": 0.0, "open": [[0, "S", 2, "wide"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Cinema": {"wall": ROSE, "trim": RED_P, "hall": 0, "room": 60.0, "room0": 999.0, "roles": [["cinema"], ["office", "store", "living", "store"]], "sign": "CINEMA", "sign_col": Color(0.45, 0.08, 0.06), "blank": 0.5, "lit": 0.7, "pots": false,
		"open": [[0, "S", 0, "door"], [0, "S", 2, "wide"], [0, "S", 4, "wide"], [0, "E", 0, "door"], [0, "E", 1, ""], [0, "E", 2, ""], [0, "E", 3, ""]]},
	"Post Office": {"wall": CREAM, "trim": OCHRE_P, "hall": 0, "room0": 60.0, "roles": [["counter", "parcels"], ["office", "living"]], "sign": "POST OFFICE", "sign_at": 0.62, "open": [[0, "S", 0, "door"], [0, "S", 1, "wide"], [0, "E", 0, "door"]]},
	"Workshop": {"wall": STONE, "trim": TEAL_P, "stone": true, "room": 999.0, "roles": [["workshop"]], "floor0": BARE, "sign": "WORKSHOP", "shutters": false, "open": [[0, "S", 1, "gate"], [0, "S", 3, "wide"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Garage": {"wall": WHITE, "trim": RED_P, "band": B_GREY, "room": 999.0, "roles": [["garage"]], "floor0": BARE, "sign": "GARAGE", "shutters": false, "beams": false, "open": [[0, "S", 1, "gate"], [0, "S", 2, "gate"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Yellow House": {"wall": OCHRE, "trim": GREEN_P, "hall": -1, "roles": [["living", "kitchen"], ["bed", "bed"]], "balcony": 1, "open": [[0, "S", 3, "door"], [0, "S", 1, "door"], [0, "W", 0, "door"]]},
	"Olive Press": {"wall": STONE, "trim": GREEN_P, "stone": true, "room": 999.0, "roles": [["press"]], "floor0": BARE, "sign": "OLIVE PRESS", "open": [[0, "S", 1, "gate"], [0, "E", 0, "door"]]},
	"Pottery": {"roof_way": 0, "wall": WHITE, "trim": TEAL_P, "band": B_OCHRE, "room": 999.0, "roles": [["pottery"]], "floor0": BARE, "sign": "POTTERY", "lit": 1.0, "open": [[0, "S", 1, "wide"], [0, "E", 0, "door"]]},
	"Doctor": {"wall": WHITE, "trim": GREY_P, "band": B_GREY, "hall": 0, "roles": [["clinic", "clinic"], ["living", "bed"]], "sign": "DOCTOR", "sign_at": 0.4, "floor0": TILE_GREY, "lit": 0.8, "open": [[0, "S", 0, "door"], [0, "S", 2, "door"], [0, "E", 0, "door"]]},
	"Red House": {"wall": ROSE, "wall2": Color(0.68, 0.46, 0.40, 0.0), "trim": GREEN_P, "hall": -1, "roles": [["living", "kitchen"], ["bed", "books"], ["living", "bed"]], "balcony": 1, "open": [[0, "S", 3, "door"], [0, "W", 0, "door"], [1, "E", 3, "window"]]},
	"Clock Tower": {"belfry": true, "wall": BLOCK, "trim": BLUE_P, "hall": 0, "open_hall": true, "roles": [["store"], ["bunk"], ["store"], ["clockwork"], ["clockwork"]], "shutters": false, "pots": false, "stone": true, "stone_stairs": true, "blank": 0.0, "inside": [Color(0.55, 0.49, 0.40, 1 / 255.0)],
		"open": [[0, "E", 0, "door"], [0, "S", 1, "door"]]},
	"Town Hall": {"big_lamp": true, "back_door": false, "wall": WHITE, "wall2": CREAM, "trim": BLUE_P, "band": B_GREY, "hall": 3, "face": "W", "sign": "TOWN HALL", "room": 70.0, "roles": [["counter", "dining", "office"], ["council", "office", "books"], ["office", "radio", "books"]], "floor0": TILE_GREY, "blank": 0.0, "lit": 0.7,
		"open": [[0, "W", 1, "wide"], [0, "W", 3, "wide"], [0, "S", 1, "door"], [1, "W", 5, "door"], [1, "N", 3, "window"]]},
	"Pharmacy": {"wall": WHITE, "trim": GREEN_P, "band": Color(0.30, 0.44, 0.34, 0.0), "hall": -1, "room0": 60.0, "roles": [["pharmacy", "store"], ["living", "bed"]], "sign": "PHARMACY", "sign_at": 0.38, "sign_col": Color(0.08, 0.30, 0.16), "awning": Color(0.10, 0.36, 0.20), "open": [[0, "S", 0, "shop"], [0, "S", 1, "wide"], [0, "S", 3, "door"], [0, "W", 0, "door"]]},
	"Library": {"wall": CREAM, "trim": BLUE_P, "hall": 0, "room": 80.0, "roles": [["books", "books"], ["books", "office"]], "sign": "LIBRARY", "blank": 0.0, "open": [[0, "S", 0, "door"], [0, "S", 2, "wide"], [0, "E", 0, "door"]]},
	"Green House": {"wall": Color(0.62, 0.68, 0.52, 0.0), "trim": GREEN_P, "hall": 0, "roles": [["living", "kitchen"], ["bed", "bed"]], "balcony": 2, "open": [[0, "S", 0, "door"], [0, "S", 2, "door"], [0, "E", 0, "door"]]},
	"Stables": {"wall": STONE, "trim": OCHRE_P, "stone": true, "room": 999.0, "roles": [["stables"]], "floor0": Color(0.45, 0.36, 0.24, 10 / 255.0), "shutters": false, "pots": false, "open": [[0, "S", 1, "gate"], [0, "S", 3, "gate"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Carpenter": {"wall": WHITE, "trim": OCHRE_P, "hall": -1, "room0": 70.0, "roles": [["workshop", "store"], ["living", "bed"]], "sign": "CARPENTER", "sign_at": 0.4, "floor0": BARE, "open": [[0, "S", 1, "gate"], [0, "S", 3, "door"], [0, "W", 0, "door"]]},
	"Tall House": {"wall": WHITE, "wall2": SKY, "trim": BLUE_P, "hall": 0, "roles": [["living", "kitchen"], ["bed", "bed"], ["living", "books"]], "balcony": 2, "open": [[0, "S", 0, "door"], [0, "E", 0, "door"]]},
	"Bank": {"wall": BLOCK, "wall2": CREAM, "trim": GREY_P, "hall": -1, "room0": 60.0, "roles": [["bank", "vault"], ["office", "office"]], "sign": "BANK", "sign_at": 0.38, "shutters": false, "pots": false, "floor0": TILE_GREY, "open": [[0, "S", 1, "wide"], [0, "S", 3, "door"], [0, "W", 0, "door"]]},
	"Café": {"big_lamp": true, "wall": WHITE, "trim": TEAL_P, "band": Color(0.24, 0.42, 0.44, 0.0), "room": 999.0, "roles": [["cafe"]], "sign": "CAFE", "sign_col": Color(0.10, 0.28, 0.30), "awning": Color(0.10, 0.34, 0.36), "lit": 1.0, "open": [[0, "S", 0, "shop"], [0, "S", 1, "wide"], [0, "S", 2, "wide"], [0, "S", 3, "shop"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Police Station": {"big_lamp": true, "wall": SKY, "trim": BLUE_P, "band": B_BLUE, "hall": 2, "roles": [["counter", "cells", "office"], ["office", "radio", "bunk"]], "sign": "POLICE", "sign_col": Color(0.06, 0.14, 0.34), "pots": false, "open": [[0, "S", 2, "wide"], [0, "S", 4, "door"], [0, "E", 0, "door"], [0, "W", 0, "door"]]},
	"Music Shop": {"wall": ROSE, "trim": TEAL_P, "hall": 0, "roles": [["music", "store"], ["living", "bed"]], "sign": "MUSIC", "sign_at": 0.66, "open": [[0, "S", 0, "door"], [0, "S", 1, "door"], [0, "S", 2, "shop"], [0, "E", 0, "door"]]},
	"Corner House": {"wall": WHITE, "trim": BLUE_P, "hall": -1, "roles": [["living", "kitchen"], ["bed", "books"]], "balcony": 0, "open": [[0, "S", 3, "door"], [0, "W", 0, "door"]]},
	"Water Tower": {"wall": BLOCK, "trim": GREY_P, "hall": 0, "open_hall": true, "roles": [["pump"], ["store"], ["tank"]], "shutters": false, "pots": false, "stone": true, "stone_stairs": true, "blank": 0.0, "inside": [Color(0.55, 0.49, 0.40, 1 / 255.0)], "open": [[0, "S", 1, "door"], [0, "E", 0, "door"]]},
	"Top House": {"wall": CREAM, "trim": RED_P, "hall": 0, "roles": [["living", "kitchen"], ["bed", "bed"]], "balcony": 1, "open": [[0, "S", 0, "door"], [0, "S", 2, "door"], [0, "E", 0, "door"]]},
	"Headquarters": {"big_lamp": true, "safe": true, "wall": BLOCK, "trim": GREY_P, "hall": 3, "room": 58.0, "roles": [["bunk", "radio", "office", "ammo"], ["safe", "map", "office", "radio"], ["office", "bunk", "map", "ammo"]], "floor0": TILE_GREY, "shutters": false, "pots": false, "blank": 0.0, "lit": 0.95, "sign": "HEADQUARTERS", "sign_col": Color(0.10, 0.10, 0.10),
		"open": [[0, "S", 3, "wide"], [0, "N", 3, "door"], [0, "W", 0, "door"], [0, "E", 0, "door"]]},
	"Ammo Store": {"wall": BLOCK, "trim": RED_P, "sealed": true, "room": 999.0, "roles": [["ammo"]], "floor0": BARE, "sign": "DANGER", "sign_col": Color(0.55, 0.08, 0.05), "lit": 1.0, "pots": false, "open": [[0, "S", 1, "wide"], [0, "N", 1, "door"]]},
	"Barracks": {"wall": BLOCK, "trim": GREY_P, "hall": 0, "room": 80.0, "roles": [["bunk", "dining"], ["bunk", "bunk"]], "shutters": false, "pots": false, "floor0": BARE, "sign": "BARRACKS", "sign_col": Color(0.10, 0.10, 0.10), "open": [[0, "S", 0, "door"], [0, "S", 3, "wide"], [0, "N", 2, "door"], [0, "E", 1, "door"]]},
}


## How the house in a plan row looks. The row is [name, x, y, width, depth, floors, roof (1 = you can walk on it)] and, if
## you like, an eighth field: the name of a style, or {"style": name, ...} with anything this one house has of its own.
## Styles: the plan's "styles" table {name: {...}} (a style can build on another one: "like": name); without an eighth field
## a house of the harbour's table (by its name), or a plain one. Colours are [r, g, b, kind] with a kind of town_kit.gd
## ("tile", "azulejo" ...), or the name of a colour here ("WHITE", "BLUE_P").
##   how big     "fh": height of a floor (3.1); "run": metres the stairs take (4.2; 5.6 for floors of 4.2); "z0": the ground
##               floor's height (default: the ground in front of the south side); "hall": the bay the stairs are in, -1 = the last
##   doors       "face": "S" or "N", the street side; "front_floor", "back_floor": on which floors the street door and the back
##               door are (a house on a slope: 0 and 1, or 2 and 0; back_floor -1 = none); "shop": true = shop windows there
##               "open": [[floor, side, bay, kind], ...] anything else: door wide gate window shop balcony slit, "" = blank wall
##   outside     "wall", "wall2" (upper floors), "front" (the "fronts", default S and N), "trim" (wood), "band" (a strip at the
##               foot), "surround" (stone frames, a moulding under the roof), "grand": true (corner stones, bands), "tall": 1.4
##               (higher windows), "balconies": [floors], "shutters", "pots", "vine", "awning", "sign", "sign_at" (0..1), "sign_col"
##   roof        "terrace": its floor; "roof_things": [crates tank lowwall laundry pergola chimneys chimney skylight garden chairs
##               loft sandbagnest]; "roof_clear": [[u, v, w, d]] nothing there; "roof_gaps": [[side, at, width]] in the parapet
##   inside      "roles": [[rooms of the ground floor], [first floor], ...] (names in SETS below); "room", "room0": the biggest a
##               room gets (m2; 999 = one big room); "open_floors": [0, 1] = the stairs stand in the room; "well": [u, v, w, d, k] =
##               an open middle up to floor k (role "customs" below, "gallery" round it); "floor0", "floor1", "inside": colours;
##               "beams"; "lit": how many lamps are on (0..1), "big_lamp"; "daylight": 0.44 = how bright it is away from the
##               windows; "safe": true = the mission's safe is here (give a room the role "safe")
static func config(row: Array, plan: Dictionary) -> Dictionary:
	if row.size() < 8:
		return HOUSES.get(row[0], {"wall": WHITE, "trim": BLUE_P, "roles": [["living"]]})
	var own: Dictionary = row[7] if row[7] is Dictionary else {"style": row[7]}
	var out := {"wall": WHITE, "trim": BLUE_P, "roles": [["living"]]}
	_style_onto(out, str(own.get("style", "")), plan.get("styles", {}), 0)
	for k: String in own:
		out[k] = own[k]
	for k: String in out:
		out[k] = _colour(k, out[k])
	return out


static func _style_onto(out: Dictionary, nm: String, styles: Dictionary, deep: int) -> void:
	if not styles.has(nm):
		if nm != "":
			push_warning("no style called '%s' in the plan" % nm)
		return
	var st: Dictionary = styles[nm]
	if st.has("like") and deep < 6:
		_style_onto(out, str(st["like"]), styles, deep + 1)
	for k: String in st:
		if k != "like":
			out[k] = st[k]


const COLOURS := ["wall", "wall2", "front", "trim", "band", "awning", "sign_col", "roof_col", "floor0", "floor1", "terrace", "surround"]
static var _named := {}

static func _colour(key: String, v: Variant) -> Variant:
	if key == "inside" and v is Array:
		return (v as Array).map(func(e: Variant) -> Variant: return colour(e))
	return colour(v) if key in COLOURS else v


## [r, g, b], [r, g, b, "kind"] or a name -> a colour (JSON has no colours).
static func colour(v: Variant) -> Variant:
	if v is String:
		if _named.is_empty():
			_named = (load("res://scripts/line/town_rooms.gd") as GDScript).get_script_constant_map()
		return _named.get(v, WHITE)
	if v is Array and (v as Array).size() >= 3:
		return Color(v[0], v[1], v[2], (Kit.KINDS[v[3]] if v.size() > 3 else 0) / 255.0)
	return v


# ================================================================ furnishing
## role -> what goes in, in this order: [piece, how many]
const SETS := {
	"living": [["sofa", 1], ["table", 1], ["shelf", 1], ["cabinet", 1], ["chest", 1]],
	"kitchen": [["stove", 1], ["table", 1], ["cabinet", 1], ["shelf", 1]],
	"bed": [["bed", 1], ["wardrobe", 1], ["chest", 1], ["cabinet", 1]],
	"hotel": [["bed", 1], ["bed", 1], ["wardrobe", 1], ["cabinet", 1]],
	"office": [["desk", 1], ["files", 2], ["shelf", 1], ["desk", 1]],
	"store": [["crates", 2], ["rack", 2], ["barrels", 1], ["sacks", 1]],
	"nets": [["netrack", 2], ["barrels", 1], ["crates", 1], ["chest", 1]],
	"taverna": [["bar", 1], ["table", 5], ["barrels", 1]],
	"dining": [["table", 4], ["cabinet", 1]],
	"lobby": [["bar", 1], ["sofa", 2], ["shelf", 1], ["table", 1]],
	"bar": [["bar", 1], ["table", 2], ["shelf", 1]],
	"counter": [["counter", 1], ["files", 2], ["bench", 1], ["desk", 1]],
	"radio": [["radio", 1], ["desk", 1], ["files", 1], ["crates", 1]],
	"bakery": [["breadshelf", 2], ["counter", 1], ["table", 1]],
	"bakehouse": [["oven", 1], ["sacks", 2], ["worktable", 1], ["breadshelf", 1]],
	"grocer": [["counter", 1], ["rack", 2], ["fruit", 2], ["barrels", 1]],
	"barber": [["barberchair", 2], ["cabinet", 1], ["bench", 1]],
	"books": [["bookcase", 4], ["table", 1], ["desk", 1], ["bookcase", 2]],
	"parcels": [["rack", 3], ["sacks", 2], ["worktable", 1]],
	"clinic": [["examcouch", 1], ["cabinet", 2], ["desk", 1], ["bench", 1]],
	"pharmacy": [["counter", 1], ["bookcase", 2], ["bench", 1]],
	"council": [["longtable", 1], ["bookcase", 2], ["cabinet", 1]],
	"map": [["longtable", 1], ["files", 2], ["radio", 1]],
	"safe": [["safe", 1], ["desk", 1], ["files", 2], ["bookcase", 1], ["sofa", 1]],
	"bank": [["counter", 1], ["bench", 2], ["desk", 1]],
	"vault": [["safe", 1], ["files", 2], ["safe", 1], ["crates", 1]],
	"cells": [["cot", 2], ["bench", 1], ["files", 1]],
	"music": [["piano", 1], ["counter", 1], ["guitars", 2]],
	"bunk": [["bunk", 4], ["locker", 2], ["table", 1]],
	"ammo": [["ammo", 6], ["shells", 3], ["crates", 1]],
	"cafe": [["bar", 1], ["table", 5], ["shelf", 1]],
	"clockwork": [["crates", 1]],
	"pump": [["pump", 1], ["rack", 1]],
	"tank": [],
	"workshop": [["worktable", 2], ["rack", 2], ["sawbench", 1], ["crates", 2], ["barrels", 1], ["planks", 1]],
	"icehouse": [["icestack", 4], ["rack", 1], ["crates", 1]],
	"fishmarket": [["crates", 1], ["barrels", 2], ["rack", 1]],
	"boatshed": [["rack", 2], ["barrels", 2], ["worktable", 1], ["planks", 1]],
	"warehouse": [["rack", 2], ["barrels", 2]],
	"garage": [["worktable", 1], ["rack", 2], ["barrels", 1], ["tyres", 1]],
	"press": [["barrels", 2], ["jars", 2], ["sacks", 2], ["rack", 1]],
	"pottery": [["kiln", 1], ["jars", 2], ["rack", 2], ["worktable", 1]],
	"stables": [["hay", 2], ["barrels", 1], ["chest", 1]],
	"class": [["blackboard", 1]],
	"cinema": [],
	"customs": [["files", 3], ["bench", 2], ["crates", 4], ["barrels", 2], ["sacks", 2], ["rack", 2]],
	"gallery": [["files", 3], ["desk", 3], ["bench", 3], ["bookcase", 3], ["crates", 2]],
	"stage": [["crates", 1]],
	"hats": [["counter", 1], ["shelf", 4], ["bench", 1], ["table", 1]],
	"toys": [["counter", 1], ["shelf", 5], ["table", 1], ["chest", 2], ["crates", 1]],
	"sails": [["netrack", 2], ["worktable", 1], ["sacks", 1], ["barrels", 1]],
	"clocks": [["worktable", 1], ["shelf", 2], ["counter", 1], ["files", 1]],
	"school": [["blackboard", 1]],
}

## piece -> [width, depth, where]
const SIZE := {
	"sofa": [1.9, 0.85, "wall"], "table": [1.3, 1.3, "mid"], "shelf": [1.2, 0.36, "wall"], "cabinet": [1.1, 0.5, "wall"], "chest": [1.0, 0.55, "wall"],
	"stove": [2.2, 0.65, "wall"], "bed": [1.5, 2.05, "wall"], "wardrobe": [1.2, 0.6, "wall"], "desk": [1.5, 1.35, "wall"], "files": [0.95, 0.5, "wall"],
	"crates": [1.5, 1.05, "wall"], "rack": [2.0, 0.55, "wall"], "barrels": [1.4, 0.75, "wall"], "sacks": [1.3, 0.8, "wall"], "netrack": [2.4, 0.8, "wall"],
	"bar": [3.0, 0.65, "mid"], "counter": [2.6, 0.65, "mid"], "bench": [1.6, 0.42, "wall"], "radio": [1.8, 1.3, "wall"], "breadshelf": [1.8, 0.5, "wall"],
	"oven": [2.3, 1.7, "wall"], "worktable": [2.1, 0.85, "wall"], "fruit": [1.8, 0.9, "mid"], "barberchair": [0.8, 0.9, "mid"], "bookcase": [1.9, 0.36, "wall"],
	"examcouch": [2.0, 0.8, "wall"], "longtable": [3.0, 1.9, "mid"], "safe": [1.0, 0.85, "wall"], "cot": [2.0, 0.8, "wall"], "piano": [1.5, 1.2, "wall"],
	"guitars": [1.4, 0.35, "wall"], "bunk": [2.0, 0.95, "wall"], "locker": [1.2, 0.5, "wall"], "ammo": [1.3, 0.9, "wall"], "shells": [1.5, 0.6, "wall"],
	"pump": [1.6, 1.2, "wall"], "sawbench": [2.0, 1.1, "mid"], "planks": [2.8, 0.7, "wall"], "icestack": [1.6, 1.1, "wall"], "tyres": [1.5, 0.8, "wall"],
	"jars": [1.6, 0.7, "wall"], "kiln": [1.8, 1.7, "wall"], "hay": [2.0, 1.0, "wall"], "blackboard": [2.6, 0.12, "wall"],
}


static func furnish(h, k: int, r: Dictionary) -> void:
	var by_floor: Array = h.cfg["roles"]
	var list: Array = by_floor[mini(k, by_floor.size() - 1)]
	var role := ""
	if r["hall"]:
		if not h.open_floor(k):
			_hall_things(h, k, r)
			return
		role = list[0]
	else:
		var first := 1 if h.hall >= 0 and not h.open_floor(k) else 0
		var q := maxi(0, int(r["i"]) - first)
		role = list[q % list.size()]
		if h.open_floor(k) and h.hall >= 0:
			role = list[0]
	r["role"] = role
	match role:
		"boatshed": _boatshed(h, k, r)
		"warehouse": _warehouse(h, k, r)
		"garage": _garage(h, k, r)
		"fishmarket": _fishmarket(h, k, r)
		"stables": _stables(h, k, r)
		"press": _press(h, k, r)
		"class", "school": _class(h, k, r)
		"customs": _customs(h, k, r)
		"gallery": _gallery(h, k, r)
		"stage": _stage(h, k, r)
		"cinema": _cinema(h, k, r)
		"clockwork": _clockwork(h, k, r)
		"tank": _tank(h, k, r)
	for e: Array in SETS.get(role, []):
		var s: Array = SIZE[e[0]]
		for q in int(e[1]):
			if h.place(r, s[0], s[1], s[2]):
				_draw(h, e[0], r)
	_walls_things(h, k, r)


## Pictures and a rug: nothing to bump into.
static func _walls_things(h, k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var v0 := float(r["v0"])
	var u1 := float(r["u1"])
	var v1 := float(r["v1"])
	if r.get("role", "") in ["living", "bed", "hotel", "office", "safe", "council"]:
		var cu := (u0 + u1) * 0.5
		var cv := (v0 + v1) * 0.5
		var cols := [Color(0.36, 0.11, 0.09), Color(0.12, 0.20, 0.32), Color(0.40, 0.30, 0.15)]
		var c: Color = cols[h.rng.randi() % 3]
		h._ibox(cu - 1.1, cv - 0.75, k * h.fh, cu + 1.1, cv + 0.75, k * h.fh + 0.012, Kit.CK(Kit.PLAIN, c), 1)
		h._ibox(cu - 0.95, cv - 0.6, k * h.fh, cu + 0.95, cv + 0.6, k * h.fh + 0.016, Kit.CK(Kit.PLAIN, c * 1.5), 1)


static func _hall_things(h, k: int, r: Dictionary) -> void:
	# coats and a notice board on the wall beside the stairs: flat, so nobody gets caught on them
	var side := float(r["u1"]) if h.stairs_west else float(r["u0"])
	var s := -1.0 if h.stairs_west else 1.0
	for q in 2:
		var v: float = h.VS + 1.0 + q * 1.9
		if h.rng.randf() < 0.6:
			var a := side
			var b := side + s * 0.03
			h._ibox(minf(a, b), v, k * h.fh + 1.35, maxf(a, b), v + 0.55, k * h.fh + 1.95, Kit.CK(Kit.PLAIN, [Color(0.52, 0.46, 0.36), Color(0.34, 0.44, 0.50), Color(0.62, 0.56, 0.44)][h.rng.randi() % 3]))


# ---------------------------------------------------------------- pieces
static func _draw(h, nm: String, r: Dictionary) -> void:
	var g: RandomNumberGenerator = h.rng
	match nm:
		"sofa":
			var c := Kit.CK(Kit.PLAIN, [Color(0.30, 0.12, 0.10), Color(0.16, 0.24, 0.30), Color(0.42, 0.34, 0.22)][g.randi() % 3])
			h.ib(0, 0, 0.08, 1.9, 0.22, 0.85, c)
			h.ib(0, 0, 0.08, 1.9, 0.82, 0.40, c)
			h.ib(0, 0, 0.08, 0.2, 0.84, 0.62, c)
			h.ib(1.7, 0, 0.08, 1.9, 0.84, 0.62, c)
			h.ib(0.25, 0.24, 0.40, 0.9, 0.78, 0.50, Kit.CK(Kit.PLAIN, Color(c.r * 1.25, c.g * 1.25, c.b * 1.25)))
			h.ib(1.0, 0.24, 0.40, 1.65, 0.78, 0.50, Kit.CK(Kit.PLAIN, Color(c.r * 1.25, c.g * 1.25, c.b * 1.25)))
			h.isol(0, 0, 1.9, 0.84, 0.85, "wood", true)
		"table":
			_table(h, 0.65, 0.65, g.randf() < 0.45)
		"shelf":
			_shelves(h, 1.2, 0.36, 1.9, OAK, true)
		"bookcase":
			_shelves(h, 1.9, 0.36, 2.25, DARKOAK, true)
		"breadshelf":
			_shelves(h, 1.8, 0.5, 1.9, PINE, false)
			for s in 4:
				for q in 5:
					if g.randf() < 0.8:
						h.inn.dome(_at(h, 0.2 + q * 0.35, 0.28, 0.13 + s * 0.45), Vector3(0.14, 0.11, 0.14), 8, 3, Kit.C(Kit.PLAIN, 0.56, 0.38, 0.20))
		"cabinet":
			h.ib(0, 0, 0, 1.1, 0.48, 0.92, OAK)
			h.ib(-0.02, 0, 0.92, 1.12, 0.5, 0.96, DARKOAK)
			h.ib(0.53, 0.48, 0.08, 0.57, 0.49, 0.85, DARKOAK)
			h.ic(0.3, 0.25, 0.96, 1.22, 0.07, 0.05, 8, Kit.C(Kit.PLAIN, 0.20, 0.34, 0.42))
			h.ib(0.6, 0.12, 0.96, 0.95, 0.30, 1.12, LINEN)
			h.isol(0, 0, 1.1, 0.5, 0.96, "wood", true)
		"chest":
			h.ib(0, 0, 0, 1.0, 0.55, 0.5, OAK)
			h.ib(0, 0, 0.5, 1.0, 0.55, 0.58, DARKOAK)
			h.isol(0, 0, 1.0, 0.55, 0.58)
		"stove":
			h.ib(0, 0, 0, 2.2, 0.62, 0.88, Kit.C(Kit.PLAIN, 0.62, 0.60, 0.54))
			h.ib(0, 0, 0.88, 2.2, 0.65, 0.93, Kit.C(Kit.PLAIN, 0.30, 0.29, 0.28))
			h.ib(1.4, 0.05, 0.0, 2.1, 0.66, 0.96, Kit.C(Kit.METAL, 0.12, 0.12, 0.12))
			h.ib(0.1, 0, 1.5, 1.3, 0.32, 2.05, OAK)
			h.ic(1.6, 0.3, 0.96, 1.16, 0.12, 0.13, 10, Kit.C(Kit.METAL, 0.50, 0.26, 0.12))
			h.ic(0.6, 0.35, 0.93, 1.05, 0.14, 0.16, 10, Kit.C(Kit.PLAIN, 0.70, 0.68, 0.62))
			h.isol(0, 0, 2.2, 0.65, 0.93, "stone", true)
		"bed":
			h.ib(0, 0, 0, 1.5, 0.06, 1.0, DARKOAK)
			h.ib(0, 0.06, 0.18, 1.5, 2.0, 0.34, OAK)
			h.ib(0.04, 0.06, 0.34, 1.46, 1.98, 0.54, LINEN)
			h.ib(0.0, 0.6, 0.36, 1.5, 2.02, 0.58, Kit.CK(Kit.PLAIN, [Color(0.20, 0.30, 0.42), Color(0.46, 0.18, 0.14), Color(0.42, 0.42, 0.30)][g.randi() % 3]))
			h.ib(0.12, 0.12, 0.54, 0.68, 0.48, 0.66, Kit.C(Kit.PLAIN, 0.80, 0.78, 0.72))
			h.ib(0.82, 0.12, 0.54, 1.38, 0.48, 0.66, Kit.C(Kit.PLAIN, 0.80, 0.78, 0.72))
			h.isol(0, 0, 1.5, 2.02, 0.58)
		"cot":
			h.ib(0, 0, 0.34, 2.0, 0.78, 0.44, Kit.C(Kit.PLAIN, 0.32, 0.34, 0.28))
			h.ib(0.05, 0.1, 0.44, 0.5, 0.68, 0.54, LINEN)
			for q in 4:
				h.ib(0.02 + (q % 2) * 1.92, 0.02 + (q / 2) * 0.7, 0, 0.06 + (q % 2) * 1.92, 0.06 + (q / 2) * 0.7, 0.34, IRON)
			h.isol(0, 0, 2.0, 0.78, 0.48, "metal")
		"wardrobe":
			h.ib(0, 0, 0, 1.2, 0.58, 2.0, OAK)
			h.ib(-0.03, 0, 2.0, 1.23, 0.61, 2.07, DARKOAK)
			h.ib(0.585, 0.58, 0.1, 0.615, 0.59, 1.95, DARKOAK)
			h.isol(0, 0, 1.2, 0.6, 2.05, "wood", true)
		"locker":
			for q in 3:
				h.ib(q * 0.4 + 0.01, 0, 0, q * 0.4 + 0.39, 0.48, 1.85, Kit.C(Kit.METAL, 0.26, 0.31, 0.29))
				h.ib(q * 0.4 + 0.1, 0.48, 1.45, q * 0.4 + 0.3, 0.485, 1.65, IRON)
			h.isol(0, 0, 1.2, 0.5, 1.85, "metal", true)
		"desk":
			h.ib(0, 0.55, 0.72, 1.5, 1.3, 0.77, OAK)
			h.ib(0.02, 0.58, 0, 0.42, 1.26, 0.72, OAK)
			h.ib(1.42, 0.58, 0, 1.48, 1.26, 0.72, OAK)
			h.ib(0.45, 1.22, 0.25, 1.45, 1.25, 0.72, OAK)
			h.ib(0.2, 0.7, 0.77, 0.55, 1.0, 0.83, LINEN)
			h.ib(0.8, 0.75, 0.77, 1.1, 1.0, 0.95, Kit.C(Kit.METAL, 0.10, 0.10, 0.10))
			_chair(h, 0.75, 0.25, 0)
			h.isol(0, 0.55, 1.5, 1.3, 0.77, "wood", true)
		"files":
			h.ib(0, 0, 0, 0.94, 0.48, 1.32, Kit.C(Kit.METAL, 0.30, 0.33, 0.28))
			for q in 4:
				h.ib(0.02, 0.48, 0.06 + q * 0.32, 0.46, 0.49, 0.34 + q * 0.32, Kit.C(Kit.METAL, 0.36, 0.39, 0.34))
				h.ib(0.48, 0.48, 0.06 + q * 0.32, 0.92, 0.49, 0.34 + q * 0.32, Kit.C(Kit.METAL, 0.36, 0.39, 0.34))
			h.isol(0, 0, 0.95, 0.5, 1.32, "metal", true)
		"crates":
			_crate(h, 0.0, 0.0, 0.0, 0.95, PINE)
			_crate(h, 0.98, 0.1, 0.0, 0.5, OAK)
			if g.randf() < 0.45:
				_crate(h, 0.1, 0.05, 0.95, 0.7, OAK)
				h.isol(0.1, 0.05, 0.8, 0.75, 1.65)
			h.isol(0, 0, 0.95, 0.95, 0.95, "wood", true)
			h.isol(0.98, 0.1, 1.48, 0.6, 0.5)
		"rack":
			for q in 2:
				for s in 2:
					h.ib(q * 1.94, s * 0.49, 0, q * 1.94 + 0.06, s * 0.49 + 0.06, 2.0, OAK, 3)
			for s in 4:
				h.ib(0, 0, 0.12 + s * 0.58, 2.0, 0.55, 0.16 + s * 0.58, LYING, 0)
				if s < 3:
					var a := 0.08
					while a < 1.7:
						var wd := g.randf_range(0.18, 0.42)
						if g.randf() < 0.8:
							var cc: Color = [Color(0.45, 0.36, 0.22), Color(0.30, 0.33, 0.28), Color(0.40, 0.18, 0.12), Color(0.20, 0.28, 0.36), Color(0.62, 0.56, 0.44)][g.randi() % 5]
							h.ib(a, 0.08, 0.16 + s * 0.58, a + wd, 0.46, 0.16 + s * 0.58 + g.randf_range(0.15, 0.42), Kit.CK(Kit.PLAIN, cc))
						a += wd + 0.05
			h.isol(0, 0, 2.0, 0.55, 1.95, "wood", true)
		"barrels":
			for q in 2:
				_barrel(h, 0.35 + q * 0.7, 0.36, 0.0)
			if g.randf() < 0.4:
				_barrel(h, 0.7, 0.34, 0.92)
			h.isol(0.04, 0.06, 1.36, 0.68, 0.92, "wood", true)
		"sacks":
			for q in 3:
				h.ib(q * 0.42, 0.02, 0, q * 0.42 + 0.4, 0.72, 0.28, Kit.C(Kit.BURLAP, 0.60, 0.52, 0.38))
				h.ib(q * 0.42 + 0.02, 0.06, 0.28, q * 0.42 + 0.39, 0.68, 0.55, Kit.C(Kit.BURLAP, 0.64, 0.57, 0.43))
			h.ib(0.2, 0.05, 0.55, 0.62, 0.7, 0.80, Kit.C(Kit.BURLAP, 0.62, 0.55, 0.41))
			h.ib(0.64, 0.05, 0.55, 1.05, 0.7, 0.80, Kit.C(Kit.BURLAP, 0.58, 0.50, 0.36))
			h.isol(0, 0, 1.26, 0.74, 0.80, "sand", true)
		"netrack":
			h.ib(0, 0.3, 1.9, 2.4, 0.38, 1.98, OAK, 0)
			for q in 2:
				h.ib(q * 2.32, 0.3, 0, q * 2.32 + 0.08, 0.38, 1.9, OAK, 3)
			for q in 6:
				h.ib(0.12 + q * 0.37, 0.2 + (q % 2) * 0.08, 0.35 + (q % 3) * 0.2, 0.44 + q * 0.37, 0.46, 1.88, Kit.CK(Kit.BURLAP, [Color(0.18, 0.34, 0.36), Color(0.44, 0.24, 0.13), Color(0.22, 0.26, 0.22)][q % 3]), 0)
			h.ib(0.2, 0.05, 0, 1.4, 0.75, 0.32, Kit.C(Kit.BURLAP, 0.20, 0.36, 0.38))
			for q in 3:
				h.ic(1.65 + q * 0.24, 0.55, 0.0, 0.2, 0.11, 0.11, 8, Kit.C(Kit.PLAIN, 0.62, 0.28, 0.08))
			h.isol(0, 0.1, 2.4, 0.5, 1.95, "wood", true)
		"bar", "counter":
			var ln := 3.0 if nm == "bar" else 2.6
			h.ib(0, 0, 0, ln, 0.6, 1.02, OAK)
			h.ib(-0.04, -0.03, 1.02, ln + 0.04, 0.65, 1.08, Kit.C(Kit.PLAIN, 0.30, 0.20, 0.13), 0)
			for q in 5:
				h.ib(0.08 + q * (ln - 0.1) / 5.0, 0.6, 0.12, 0.06 + (q + 0.86) * (ln - 0.1) / 5.0, 0.615, 0.9, DARKOAK)
			for q in (6 if nm == "bar" else 2):
				h.ic(0.3 + q * 0.42, 0.2, 1.08, 1.36, 0.035, 0.025, 6, Kit.CK(Kit.PLAIN, [Color(0.10, 0.24, 0.12), Color(0.30, 0.16, 0.06), Color(0.45, 0.45, 0.38)][q % 3]))
			h.ib(ln - 0.6, 0.12, 1.08, ln - 0.15, 0.45, 1.34, Kit.C(Kit.METAL, 0.18, 0.18, 0.17))
			h.isol(0, 0, ln, 0.62, 1.08, "wood", true)
		"bench":
			h.ib(0, 0.02, 0.42, 1.6, 0.4, 0.48, LYING, 0)
			h.ib(0.08, 0.06, 0, 0.16, 0.38, 0.42, OAK)
			h.ib(1.44, 0.06, 0, 1.52, 0.38, 0.42, OAK)
			h.isol(0, 0, 1.6, 0.42, 0.48)
		"radio":
			h.ib(0, 0, 0.72, 1.8, 0.75, 0.77, OAK)
			for q in 2:
				h.ib(0.05 + q * 1.66, 0.05, 0, 0.09 + q * 1.66, 0.7, 0.72, OAK)
			h.ib(0.1, 0.1, 0.77, 0.85, 0.5, 1.25, Kit.C(Kit.METAL, 0.22, 0.25, 0.20))
			h.ib(0.92, 0.1, 0.77, 1.5, 0.45, 1.12, Kit.C(Kit.METAL, 0.17, 0.18, 0.17))
			for q in 6:
				h.ib(0.17 + (q % 3) * 0.22, 0.5, 0.86 + (q / 3) * 0.18, 0.23 + (q % 3) * 0.22, 0.51, 0.92 + (q / 3) * 0.18, Kit.C(Kit.GLOW, 1.0, 0.45, 0.12) if q % 2 == 0 else Kit.C(Kit.GLOW, 0.15, 0.55, 0.25))
			_chair(h, 0.6, 1.05, 2)
			h.isol(0, 0, 1.8, 0.75, 0.77, "wood", true)
		"oven":
			h.ib(0, 0, 0, 2.3, 1.55, 1.0, Kit.C(Kit.MASONRY, 0.52, 0.42, 0.33))
			h.inn.dome(_at(h, 1.15, 0.8, 1.0), Vector3(1.05, 0.85, 0.75) if h.it_rot % 2 == 0 else Vector3(0.75, 0.85, 1.05), 14, 6, Kit.C(Kit.PLASTER, 0.66, 0.58, 0.48))
			h.ib(0.75, 1.40, 1.02, 1.55, 1.66, 1.62, Kit.C(Kit.RUBBLE, 0.40, 0.20, 0.13))
			h.ib(0.88, 1.655, 1.08, 1.42, 1.67, 1.48, Kit.C(Kit.GLOW, 1.0, 0.36, 0.08))
			h.ib(0.95, 0.2, 1.7, 1.35, 0.6, 2.78, Kit.C(Kit.PLASTER, 0.62, 0.55, 0.46))
			h.isol(0, 0, 2.3, 1.62, 1.0, "stone", true)
			h.isol(0.15, 0.1, 2.15, 1.5, 1.8, "stone")
			h.lamps_real.append([_at(h, 1.15, 2.3, 1.3), 0.8, 5.0, Color(1.0, 0.62, 0.36)])
		"worktable":
			h.ib(0, 0, 0.82, 2.1, 0.82, 0.90, LYING, 0)
			for q in 4:
				h.ib(0.04 + (q % 2) * 1.92, 0.04 + (q / 2) * 0.66, 0, 0.14 + (q % 2) * 1.92, 0.14 + (q / 2) * 0.66, 0.82, OAK, 3)
			h.ib(0.05, 0.05, 0.25, 2.05, 0.75, 0.29, LYING, 0)
			h.ib(0.3, 0.3, 0.90, 0.75, 0.55, 1.05, Kit.C(Kit.METAL, 0.32, 0.12, 0.09))
			h.ib(1.1, 0.2, 0.90, 1.8, 0.5, 0.94, PINE)
			h.isol(0, 0, 2.1, 0.85, 0.90, "wood", true)
		"fruit":
			h.ib(0, 0, 0, 1.8, 0.9, 0.62, OAK)
			for q in 3:
				var fc: Color = [Color(0.62, 0.28, 0.05), Color(0.45, 0.10, 0.06), Color(0.28, 0.40, 0.10)][q]
				h.ib(0.03 + q * 0.6, 0.03, 0.62, 0.57 + q * 0.6, 0.87, 0.76, PINE)
				for s in 8:
					h.ic(0.12 + q * 0.6 + (s % 3) * 0.16, 0.16 + (s / 3) * 0.24, 0.74, 0.86, 0.09, 0.05, 6, Kit.CK(Kit.PLAIN, fc))
			h.isol(0, 0, 1.8, 0.9, 0.84, "wood", true)
		"barberchair":
			h.ic(0.4, 0.45, 0, 0.4, 0.22, 0.08, 10, IRON)
			h.ib(0.12, 0.18, 0.4, 0.68, 0.78, 0.55, Kit.C(Kit.PLAIN, 0.42, 0.10, 0.07))
			h.ib(0.12, 0.1, 0.55, 0.68, 0.22, 1.15, Kit.C(Kit.PLAIN, 0.42, 0.10, 0.07))
			h.isol(0.1, 0.1, 0.7, 0.8, 1.0, "metal")
		"examcouch":
			h.ib(0, 0.02, 0.55, 2.0, 0.76, 0.68, Kit.C(Kit.PLAIN, 0.24, 0.36, 0.34))
			h.ib(0.05, 0.08, 0, 1.95, 0.70, 0.55, Kit.C(Kit.PLAIN, 0.70, 0.68, 0.62))
			h.isol(0, 0, 2.0, 0.78, 0.68)
		"longtable":
			h.ib(0.0, 0.45, 0.72, 3.0, 1.45, 0.78, OAK, 0)
			for q in 4:
				h.ib(0.15 + (q % 2) * 2.6, 0.55 + (q / 2) * 0.7, 0, 0.25 + (q % 2) * 2.6, 0.65 + (q / 2) * 0.7, 0.72, OAK, 3)
			h.ib(0.6, 0.6, 0.78, 2.4, 1.3, 0.785, Kit.C(Kit.PLAIN, 0.55, 0.50, 0.36))
			for q in 3:
				_chair(h, 0.6 + q * 0.9, 0.22, 0)
				_chair(h, 0.6 + q * 0.9, 1.68, 2)
			h.isol(0, 0.45, 3.0, 1.45, 0.78, "wood", true)
		"safe":
			h.ib(0, 0, 0, 0.95, 0.8, 1.35, Kit.C(Kit.METAL, 0.11, 0.14, 0.14))
			h.ib(0.07, 0.8, 0.08, 0.88, 0.84, 1.27, Kit.C(Kit.METAL, 0.17, 0.21, 0.21))
			var c0 := _at(h, 0.6, 0.84, 0.75)
			var c1 := _at(h, 0.6, 0.90, 0.75)
			h.inn.tube(c0, c1, 0.13, 0.13, 14, Kit.C(Kit.METAL, 0.62, 0.52, 0.26), false, true)
			h.ib(0.22, 0.84, 0.66, 0.30, 0.90, 0.86, Kit.C(Kit.METAL, 0.62, 0.52, 0.26))
			h.isol(0, 0, 0.95, 0.85, 1.35, "metal", true)
			if h.cfg.get("safe", false) and not h.cfg_safe_set:
				h.cfg_safe_set = true
				h.safe_at = _at(h, 0.48, 1.45, 0.0)
				h.safe_look = (_at(h, 0.48, 0.4, 0.0) - h.safe_at).normalized()
		"piano":
			h.ib(0, 0, 0, 1.5, 0.55, 1.2, DARKOAK)
			h.ib(0, 0.55, 0.62, 1.5, 0.8, 0.72, DARKOAK, 0)
			h.ib(0.08, 0.58, 0.72, 1.42, 0.76, 0.735, Kit.C(Kit.PLAIN, 0.80, 0.78, 0.70))
			h.ib(0.5, 0.88, 0.4, 1.0, 1.18, 0.48, OAK)
			h.isol(0, 0, 1.5, 0.75, 1.2, "wood", true)
		"guitars":
			h.ib(0, 0, 1.75, 1.4, 0.05, 1.82, OAK, 0)
			for q in 3:
				h.ib(0.12 + q * 0.45, 0.05, 0.85, 0.40 + q * 0.45, 0.13, 1.25, Kit.CK(Kit.PLAIN, [Color(0.55, 0.30, 0.10), Color(0.35, 0.10, 0.06), Color(0.60, 0.45, 0.22)][q]), 0)
				h.ib(0.24 + q * 0.45, 0.06, 1.25, 0.28 + q * 0.45, 0.10, 1.78, DARKOAK, 0)
			h.ib(0, 0, 0, 1.4, 0.34, 0.45, OAK)
			h.isol(0, 0, 1.4, 0.35, 0.45)
		"bunk":
			for q in 2:
				h.ib(0, 0, 0.35 + q * 1.0, 2.0, 0.92, 0.40 + q * 1.0, IRON, 0)
				h.ib(0.03, 0.03, 0.40 + q * 1.0, 1.97, 0.89, 0.54 + q * 1.0, Kit.C(Kit.PLAIN, 0.34, 0.36, 0.28))
				h.ib(0.06, 0.15, 0.54 + q * 1.0, 0.46, 0.77, 0.63 + q * 1.0, LINEN)
			for q in 4:
				h.ib((q % 2) * 1.95, (q / 2) * 0.87, 0, (q % 2) * 1.95 + 0.05, (q / 2) * 0.87 + 0.05, 1.8, IRON, 3)
			h.isol(0, 0, 2.0, 0.92, 1.6, "metal", true)
		"ammo":
			for q in 4:
				var hh := 0.0 if q < 2 else 0.42
				h.ib(0.02 + (q % 2) * 0.65, 0.04, hh, 0.62 + (q % 2) * 0.65, 0.84, hh + 0.40, Kit.C(Kit.WOOD, 0.27, 0.30, 0.17))
				h.ib(0.10 + (q % 2) * 0.65, 0.84, hh + 0.12, 0.54 + (q % 2) * 0.65, 0.85, hh + 0.28, Kit.C(Kit.PLAIN, 0.60, 0.52, 0.18))
			if g.randf() < 0.5:
				h.ib(0.2, 0.06, 0.84, 1.0, 0.82, 1.22, Kit.C(Kit.WOOD, 0.25, 0.28, 0.16))
			h.isol(0, 0, 1.3, 0.88, 0.84, "wood", true)
		"shells":
			for q in 6:
				h.ic(0.16 + q * 0.235, 0.3, 0, 0.72, 0.085, 0.085, 8, Kit.C(Kit.METAL, 0.52, 0.40, 0.16))
				h.ic(0.16 + q * 0.235, 0.3, 0.72, 1.02, 0.085, 0.01, 8, Kit.C(Kit.METAL, 0.30, 0.10, 0.07))
			h.ib(0, 0.16, 0.3, 1.5, 0.2, 0.36, OAK, 0)
			h.isol(0, 0.1, 1.5, 0.5, 0.95, "metal")
		"pump":
			h.ib(0, 0, 0, 1.6, 1.1, 0.22, BARE)
			h.inn.tube(_at(h, 0.2, 0.55, 0.62), _at(h, 1.1, 0.55, 0.62), 0.32, 0.32, 14, Kit.C(Kit.METAL, 0.14, 0.28, 0.22), true, true)
			h.ic(1.35, 0.55, 0.22, 2.78, 0.09, 0.09, 10, Kit.C(Kit.METAL, 0.30, 0.30, 0.28))
			h.isol(0, 0, 1.6, 1.1, 1.0, "metal", true)
		"sawbench":
			h.ib(0, 0.1, 0.74, 2.0, 1.0, 0.80, LYING, 0)
			for q in 4:
				h.ib(0.08 + (q % 2) * 1.74, 0.16 + (q / 2) * 0.68, 0, 0.18 + (q % 2) * 1.74, 0.26 + (q / 2) * 0.68, 0.74, OAK, 3)
			h.ib(0.75, 0.53, 0.80, 1.25, 0.545, 1.02, Kit.C(Kit.METAL, 0.45, 0.45, 0.44))
			h.isol(0, 0.1, 2.0, 1.0, 0.80, "wood", true)
		"planks":
			for q in 5:
				h.ib(0.0 + (q % 2) * 0.1, 0.04, q * 0.1, 2.7 + (q % 3) * 0.05, 0.62, q * 0.1 + 0.09, Kit.C(Kit.BOARDS, 0.52 - q * 0.02, 0.40, 0.25))
			h.isol(0, 0, 2.8, 0.66, 0.5)
		"icestack":
			for q in 7:
				var hh := (q / 3) * 0.42
				h.ib(0.03 + (q % 3) * 0.52, 0.05, hh, 0.52 + (q % 3) * 0.52, 0.95, hh + 0.40, Kit.C(Kit.PLAIN, 0.58, 0.72, 0.78))
			h.isol(0, 0, 1.58, 1.0, 0.84, "glass", true)
		"tyres":
			for q in 4:
				h.ic(0.38 + (q / 3) * 0.72, 0.4, (q % 3) * 0.24, (q % 3) * 0.24 + 0.23, 0.36, 0.36, 14, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.06))
				h.ic(0.38 + (q / 3) * 0.72, 0.4, (q % 3) * 0.24 + 0.225, (q % 3) * 0.24 + 0.235, 0.19, 0.19, 12, Kit.C(Kit.PLAIN, 0.02, 0.02, 0.02))
			h.isol(0.04, 0.05, 0.74, 0.76, 0.72, "sand")
		"jars":
			for q in 3:
				var a := 0.3 + q * 0.52
				var c := Kit.CK(Kit.PLASTER, [Color(0.55, 0.30, 0.18), Color(0.60, 0.38, 0.24), Color(0.48, 0.25, 0.15)][q])
				h.ic(a, 0.35, 0.0, 0.45, 0.13, 0.27, 12, c)
				h.ic(a, 0.35, 0.45, 0.80, 0.27, 0.11, 12, c)
				h.ic(a, 0.35, 0.80, 0.90, 0.10, 0.14, 12, c)
			h.isol(0.05, 0.1, 1.55, 0.62, 0.88, "stone", true)
		"kiln":
			h.ib(0.1, 0.1, 0, 1.7, 1.5, 1.1, Kit.C(Kit.RUBBLE, 0.50, 0.24, 0.16))
			h.inn.dome(_at(h, 0.9, 0.8, 1.1), Vector3(0.78, 0.8, 0.68), 12, 5, Kit.C(Kit.RUBBLE, 0.50, 0.26, 0.17))
			h.ib(0.55, 1.5, 0.3, 1.25, 1.53, 0.9, Kit.C(Kit.GLOW, 1.0, 0.33, 0.07))
			h.ib(0.7, 0.2, 1.7, 1.1, 0.55, 2.78, Kit.C(Kit.RUBBLE, 0.45, 0.24, 0.17))
			h.isol(0.1, 0.1, 1.7, 1.55, 1.8, "stone", true)
			h.lamps_real.append([_at(h, 0.9, 2.1, 0.9), 0.7, 4.5, Color(1.0, 0.60, 0.34)])
		"hay":
			for q in 5:
				var hh := (q / 2) * 0.46
				h.ib(0.02 + (q % 2) * 1.0 + (0.5 if q == 4 else 0.0), 0.06, hh, 0.98 + (q % 2) * 1.0 + (0.5 if q == 4 else 0.0), 0.92, hh + 0.45, STRAW)
			h.isol(0, 0, 2.0, 0.95, 0.92, "sand", true)
		"blackboard":
			h.ib(0, 0, 0.95, 2.6, 0.05, 2.15, OAK, 0)
			h.ib(0.06, 0.05, 1.01, 2.54, 0.06, 2.09, Kit.C(Kit.PLAIN, 0.07, 0.11, 0.09), 0)
			h.ib(0.3, 0.06, 1.6, 1.5, 0.062, 1.63, Kit.C(Kit.PLAIN, 0.70, 0.70, 0.66), 0)
			h.ib(0.3, 0.06, 1.42, 1.1, 0.062, 1.45, Kit.C(Kit.PLAIN, 0.70, 0.70, 0.66), 0)


static func _at(h, a: float, b: float, hh: float) -> Vector3:
	var p: Vector2 = h._uv(a, b)
	return h.P(p.x, p.y, h.it_h + hh)


static func _chair(h, a: float, b: float, back: int) -> void:
	h.ib(a - 0.21, b - 0.21, 0.42, a + 0.21, b + 0.21, 0.47, PINE, 0)
	for q in 4:
		h.ib(a - 0.2 + (q % 2) * 0.36, b - 0.2 + (q / 2) * 0.36, 0, a - 0.16 + (q % 2) * 0.36, b - 0.16 + (q / 2) * 0.36, 0.42, OAK, 3)
	if back == 0:
		h.ib(a - 0.21, b - 0.21, 0.47, a + 0.21, b - 0.17, 0.95, OAK)
	else:
		h.ib(a - 0.21, b + 0.17, 0.47, a + 0.21, b + 0.21, 0.95, OAK)


static func _table(h, a: float, b: float, cloth: bool) -> void:
	h.ib(a - 0.4, b - 0.38, 0.71, a + 0.4, b + 0.38, 0.76, OAK, 0)
	h.ib(a - 0.05, b - 0.05, 0, a + 0.05, b + 0.05, 0.71, DARKOAK, 3)
	h.ib(a - 0.25, b - 0.25, 0, a + 0.25, b + 0.25, 0.05, DARKOAK)
	if cloth:
		h.ib(a - 0.42, b - 0.40, 0.60, a + 0.42, b + 0.40, 0.77, Kit.C(Kit.STRIPES, 0.12, 0.26, 0.46))
	_chair(h, a, b - 0.44, 0)
	_chair(h, a, b + 0.44, 2)
	h.ic(a + 0.12, b, 0.77, 0.93, 0.05, 0.035, 7, Kit.C(Kit.PLAIN, 0.22, 0.36, 0.42))
	h.ic(a - 0.18, b + 0.1, 0.77, 0.80, 0.10, 0.12, 9, Kit.C(Kit.PLAIN, 0.72, 0.70, 0.64))
	h.isol(a - 0.42, b - 0.62, a + 0.42, b + 0.62, 0.77, "wood", true)


static func _shelves(h, ln: float, dp: float, ht: float, wood: Color, goods: bool) -> void:
	h.ib(0, 0, 0, 0.04, dp, ht, wood)
	h.ib(ln - 0.04, 0, 0, ln, dp, ht, wood)
	h.ib(0.04, 0, 0.05, ln - 0.04, 0.03, ht, wood)
	var n := int(ht / 0.45)
	for s in n + 1:
		var hh := 0.06 + s * (ht - 0.1) / n
		h.ib(0.04, 0.03, hh, ln - 0.04, dp, hh + 0.03, wood, 0)
		if goods and s < n:
			h.ib(0.06, 0.05, hh + 0.03, ln - 0.06 - 0.3 * float((s * 7 + int(ln * 10.0)) % 3), dp - 0.05, hh + (ht - 0.1) / n * 0.84, Kit.C(Kit.GOODS, 0.5, 0.5, 0.5), 1)
	h.isol(0, 0, ln, dp, ht, "wood", ln > 1.5)


static func _crate(h, a: float, b: float, hh: float, s: float, c: Color) -> void:
	h.ib(a, b, hh, a + s, b + s, hh + s, c, 0)
	for q in 2:
		h.ib(a - 0.015, b - 0.015, hh + q * (s - 0.09), a + s + 0.015, b + s + 0.015, hh + q * (s - 0.09) + 0.09, DARKOAK, 0)


static func _barrel(h, a: float, b: float, hh: float) -> void:
	h.ic(a, b, hh, hh + 0.45, 0.26, 0.32, 12, OAK)
	h.ic(a, b, hh + 0.45, hh + 0.90, 0.32, 0.26, 12, OAK)
	for q in 2:
		h.ic(a, b, hh + 0.16 + q * 0.5, hh + 0.21 + q * 0.5, 0.315, 0.32, 12, IRON)


# ---------------------------------------------------------------- the big single rooms
static func _boatshed(h, k: int, r: Dictionary) -> void:
	for q in 3:
		var u := 1.7 + q * 7.4
		if h.place_at(k, u, 5.2, 2.2, 6.0, 0):
			_boat_on_blocks(h, q)


static func _boat_on_blocks(h, q: int) -> void:
	var c: Color = [Color(0.10, 0.30, 0.46), Color(0.62, 0.58, 0.50), Color(0.44, 0.12, 0.08)][q % 3]
	var o := _at(h, 1.1, 3.0, 0.55)
	hull(h.inn, Transform3D(Basis(), o), 5.6, 1.9, 0.85, Kit.CK(Kit.PAINT, c), Kit.C(Kit.BOARDS, 0.46, 0.34, 0.22), Kit.CK(Kit.PAINT, Color(0.70, 0.67, 0.60)))
	for s in 3:
		h.ib(0.35, 0.9 + s * 1.9, 0, 1.85, 1.1 + s * 1.9, 0.62, OAK)
	h.isol(0.15, 0.3, 2.05, 5.7, 1.4, "wood", true)


## A small open wooden boat pointing to -Z, its keel at the origin's height.
static func hull(m: Kit.Geo, xf: Transform3D, ln: float, wd: float, ht: float, outside: Color, inside: Color, rim: Color) -> void:
	var st := []
	var n := 9
	for q in n + 1:
		var t := float(q) / n                              # 0 = stern, 1 = bow
		var ww := wd * 0.5 * (1.0 - pow(maxf(0.0, (t - 0.35) / 0.65), 2.2)) * (0.86 + 0.14 * minf(t / 0.3, 1.0))
		var top := ht * (0.86 + 0.34 * pow(absf(t - 0.42) / 0.58, 2.0))
		var keel := ht * 0.32 * pow(maxf(0.0, (t - 0.55) / 0.45), 2.0)
		st.append([ln * (0.5 - t), ww, top, keel])
	for q in n:
		var a: Array = st[q]
		var b: Array = st[q + 1]
		for s: float in [-1.0, 1.0]:
			var p := [Vector3(0, a[3], a[0]), Vector3(s * float(a[1]) * 0.72, float(a[3]) + (float(a[2]) - float(a[3])) * 0.34, a[0]), Vector3(s * float(a[1]), a[2], a[0])]
			var w := [Vector3(0, b[3], b[0]), Vector3(s * float(b[1]) * 0.72, float(b[3]) + (float(b[2]) - float(b[3])) * 0.34, b[0]), Vector3(s * float(b[1]), b[2], b[0])]
			for e in 2:
				var side := Vector3(s, -0.6 if e == 0 else 0.0, 0)
				m.face(xf * (p[e] as Vector3), xf * (w[e] as Vector3), xf * (w[e + 1] as Vector3), xf * (p[e + 1] as Vector3), outside, xf.basis * side)
				m.face(xf * (p[e] as Vector3), xf * (w[e] as Vector3), xf * (w[e + 1] as Vector3), xf * (p[e + 1] as Vector3), inside, xf.basis * -side)
			var r0 := (p[2] as Vector3)
			var r1 := (w[2] as Vector3)
			var ino := Vector3(-s * 0.09, 0.0, 0)
			m.face(xf * r0, xf * r1, xf * (r1 + ino), xf * (r0 + ino), rim, xf.basis * Vector3.UP)
			m.face(xf * (r0 + Vector3(s * 0.02, 0, 0)), xf * (r1 + Vector3(s * 0.02, 0, 0)), xf * (r1 + Vector3(s * 0.02, -0.1, 0)), xf * (r0 + Vector3(s * 0.02, -0.1, 0)), rim, xf.basis * Vector3(s, 0, 0))
	var a0: Array = st[0]                                   # the flat stern
	m.face(xf * Vector3(-a0[1], a0[2], a0[0]), xf * Vector3(a0[1], a0[2], a0[0]), xf * Vector3(float(a0[1]) * 0.72, float(a0[2]) * 0.34, a0[0]), xf * Vector3(-float(a0[1]) * 0.72, float(a0[2]) * 0.34, a0[0]), outside, xf.basis * Vector3(0, 0, 1))
	m.face(xf * Vector3(-a0[1], a0[2], a0[0]), xf * Vector3(a0[1], a0[2], a0[0]), xf * Vector3(float(a0[1]) * 0.72, float(a0[2]) * 0.34, a0[0]), xf * Vector3(-float(a0[1]) * 0.72, float(a0[2]) * 0.34, a0[0]), inside, xf.basis * Vector3(0, 0, -1))
	for q in 3:
		var t := 0.18 + q * 0.27
		var ww := wd * 0.40 * (1.0 - pow(maxf(0.0, (t - 0.35) / 0.65), 2.2))
		m.obox(xf * Transform3D(Basis(), Vector3(0, ht * 0.62, ln * (0.5 - t))), Vector3(ww * 2.0, 0.05, 0.28), inside, 0)


static func _warehouse(h, k: int, r: Dictionary) -> void:
	var g: RandomNumberGenerator = h.rng
	for i in 9:
		for j in 3:
			var u := 2.3 + i * 3.2
			var v := 4.2 + j * 3.2
			if (i + j) % 3 == 2 and g.randf() < 0.6:
				continue
			if h.place_at(k, u, v, 1.5, 1.5, 0, 0.95):
				var n := 1 + g.randi() % 2
				if j == 2:
					n = 2
				for q in n:
					_crate(h, 0.05 + 0.04 * q, 0.05, q * 1.3, 1.3, PINE if (i + q) % 2 == 0 else OAK)
				h.isol(0.03, 0.03, 1.38, 1.38, 1.3 * n, "wood", true)
	if h.place(r, 1.1, 2.3, "mid"):                          # a hand cart
		cart(h.inn, Transform3D(Basis(), _at(h, 0.55, 1.15, 0.0)), 0)
		h.isol(0.1, 0.2, 1.0, 1.9, 0.75, "wood", true)


static func _garage(h, k: int, r: Dictionary) -> void:
	if h.place_at(k, 4.0, 5.0, 2.0, 4.4, 0):
		car(h.inn, Transform3D(Basis(), _at(h, 1.0, 2.2, 0.0)), Color(0.16, 0.36, 0.38), true)
		h.isol(0.1, 0.1, 1.9, 4.3, 0.95, "metal", true)
		h.isol(0.25, 1.2, 1.75, 3.2, 1.45, "metal")
	if h.place_at(k, 8.2, 5.6, 2.0, 4.4, 0):
		car(h.inn, Transform3D(Basis(), _at(h, 1.0, 2.2, 0.0)), Color(0.50, 0.44, 0.32), false)
		h.isol(0.1, 0.1, 1.9, 4.3, 0.95, "metal", true)


## A small old van or pick-up, nose to -Z.
static func car(m: Kit.Geo, xf: Transform3D, c: Color, cab_long: bool) -> void:
	var paint := Kit.CK(Kit.METAL, c)
	var dark := Kit.C(Kit.PLAIN, 0.05, 0.05, 0.05)
	var glass := Kit.C(Kit.PLAIN, 0.10, 0.13, 0.15)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.62, 0)), Vector3(1.66, 0.56, 4.1), paint, 0)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.30, 0)), Vector3(1.4, 0.2, 3.7), dark, 0)
	var zl := 2.3 if cab_long else 1.25
	var zc := 0.75 if cab_long else -0.35
	m.obox(xf * Transform3D(Basis(), Vector3(0, 1.18, zc)), Vector3(1.52, 0.56, zl), paint, 1)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 1.20, zc)), Vector3(1.55, 0.36, zl - 0.35), glass, 3 | 16 | 32)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 1.20, zc)), Vector3(1.3, 0.36, zl + 0.03), glass, 3 | 4 | 8)
	if not cab_long:                                         # the open bed
		for s: float in [-1.0, 1.0]:
			m.obox(xf * Transform3D(Basis(), Vector3(s * 0.79, 1.02, 1.15)), Vector3(0.07, 0.28, 1.75), paint, 1)
		m.obox(xf * Transform3D(Basis(), Vector3(0, 1.02, 2.0)), Vector3(1.6, 0.28, 0.07), paint, 1)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.25, 1.25]:
			m.tube(xf * Vector3(s * 0.62, 0.33, z), xf * Vector3(s * 0.86, 0.33, z), 0.33, 0.33, 14, dark, true, true)
			m.tube(xf * Vector3(s * 0.85, 0.33, z), xf * Vector3(s * 0.875, 0.33, z), 0.17, 0.15, 10, Kit.C(Kit.METAL, 0.55, 0.54, 0.50), false, true)
		m.obox(xf * Transform3D(Basis(), Vector3(s * 0.58, 0.72, -2.06)), Vector3(0.24, 0.2, 0.06), Kit.C(Kit.PLAIN, 0.78, 0.76, 0.66), 0)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.42, -2.1)), Vector3(1.6, 0.14, 0.10), Kit.C(Kit.METAL, 0.55, 0.54, 0.52), 0)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.42, 2.1)), Vector3(1.6, 0.14, 0.10), Kit.C(Kit.METAL, 0.55, 0.54, 0.52), 0)


## A two-wheeled cart, shafts towards -Z. load: 0 empty, 1 sacks, 2 barrels
static func cart(m: Kit.Geo, xf: Transform3D, load: int) -> void:
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.62, 0.2)), Vector3(1.0, 0.07, 1.5), LYING, 0)
	for s: float in [-1.0, 1.0]:
		m.obox(xf * Transform3D(Basis(), Vector3(s * 0.49, 0.80, 0.2)), Vector3(0.05, 0.30, 1.5), PINE, 0)
		m.obox(xf * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(s * 0.40, 0.52, -1.0)), Vector3(0.06, 0.06, 1.5), OAK, 0)
		m.tube(xf * Vector3(s * 0.55, 0.45, 0.3), xf * Vector3(s * 0.61, 0.45, 0.3), 0.45, 0.45, 16, DARKOAK, true, true)
		m.tube(xf * Vector3(s * 0.60, 0.45, 0.3), xf * Vector3(s * 0.66, 0.45, 0.3), 0.09, 0.07, 8, IRON, true, true)
	if load == 1:
		for q in 4:
			m.obox(xf * Transform3D(Basis(Vector3.UP, 0.1 * (q % 3 - 1)), Vector3(-0.22 + (q % 2) * 0.44, 0.78, -0.2 + (q / 2) * 0.7)), Vector3(0.42, 0.26, 0.66), Kit.C(Kit.BURLAP, 0.60, 0.52, 0.38))
	elif load == 2:
		for q in 3:
			var c := xf * Vector3(-0.22 + (q % 2) * 0.44, 0.655, -0.2 + (q / 2) * 0.6)
			m.tube(c, c + xf.basis.y * 0.5, 0.20, 0.20, 10, OAK, false, true)


static func _fishmarket(h, k: int, r: Dictionary) -> void:
	for j in 2:
		for i in 3:
			if h.place_at(k, 2.2 + i * 4.6, 4.3 + j * 3.6, 2.8, 1.0, 0, 0.95):
				h.ib(0, 0, 0, 2.8, 1.0, 0.74, Kit.C(Kit.FLOORTILE, 0.56, 0.62, 0.62))
				h.ib(0.05, 0.05, 0.74, 2.75, 0.95, 0.88, Kit.C(Kit.PLAIN, 0.66, 0.75, 0.78))
				h.ib(-0.03, -0.03, 0.74, 2.83, 0.04, 0.96, Kit.C(Kit.METAL, 0.50, 0.52, 0.52))
				h.ib(-0.03, 0.96, 0.74, 2.83, 1.03, 0.90, Kit.C(Kit.METAL, 0.50, 0.52, 0.52))
				for q in 9:
					var a := 0.2 + q * 0.28
					h.ib(a, 0.2 + (q % 3) * 0.05, 0.88, a + 0.11, 0.62 + (q % 2) * 0.1, 0.94, Kit.CK(Kit.PLAIN, [Color(0.42, 0.48, 0.52), Color(0.58, 0.30, 0.24), Color(0.52, 0.54, 0.50)][q % 3]))
				h.isol(-0.03, -0.03, 2.83, 1.03, 0.90, "stone", true)


static func _stables(h, k: int, r: Dictionary) -> void:
	for i in 4:                                              # low walls between the stalls, at the back
		var u := 3.3 + i * 3.3
		if h.place_at(k, u, h.d - h.T - 3.0, 0.16, 3.0, 0):
			h.ib(0, 0, 0, 0.14, 3.0, 1.25, Kit.C(Kit.BOARDS, 0.36, 0.26, 0.16))
			h.ib(-0.03, 0, 0, 0.17, 0.14, 1.6, OAK)
			h.isol(0, 0, 0.14, 3.0, 1.25, "wood", true)
			h.ib(0.6, 2.4, 0.0, 2.6, 2.95, 0.55, OAK)
			h.ib(0.66, 2.46, 0.45, 2.54, 2.89, 0.60, STRAW)
			h.isol(0.6, 2.4, 2.6, 3.0, 0.58)


static func _press(h, k: int, r: Dictionary) -> void:
	if h.place_at(k, 5.6, 6.2, 3.2, 3.2, 0):
		var c := _at(h, 1.6, 1.6, 0.0)
		h.inn.tube(c, c + Vector3(0, 0.75, 0), 1.45, 1.40, 24, Kit.C(Kit.MASONRY, 0.56, 0.50, 0.40), false, false)
		h.inn.tube(c + Vector3(0, 0.55, 0), c + Vector3(0, 0.60, 0), 1.25, 1.25, 24, Kit.C(Kit.CONCRETE, 0.36, 0.33, 0.26), false, true)
		h.inn.tube(c + Vector3(0, 0.55, 0), c + Vector3(0, 2.6, 0), 0.12, 0.10, 10, DARKOAK)
		h.inn.tube(c + Vector3(0.30, 1.15, 0), c + Vector3(0.68, 1.15, 0), 0.62, 0.62, 20, Kit.C(Kit.CONCRETE, 0.52, 0.48, 0.41), true, true)
		h.inn.tube(c + Vector3(-1.9, 1.15, 0), c + Vector3(1.0, 1.15, 0), 0.06, 0.06, 8, OAK, true, true)
		h.isol(0.35, 0.35, 2.85, 2.85, 0.85, "stone", true)
		h.isol(1.8, 0.95, 2.35, 2.25, 1.75, "stone")


static func _class(h, k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var v0 := float(r["v0"])
	var v := v0 + 1.6
	while v < float(r["v1"]) - 1.4:
		var u := u0 + 1.15
		while u + 1.1 < float(r["u1"]) - 1.0:
			if h.place_at(k, u, v, 1.1, 0.95, 0, 0.0):
				h.ib(0, 0.5, 0.66, 1.1, 0.95, 0.70, PINE, 0)
				h.ib(0.05, 0.55, 0, 0.09, 0.9, 0.66, IRON, 3)
				h.ib(1.01, 0.55, 0, 1.05, 0.9, 0.66, IRON, 3)
				h.ib(0.05, 0.05, 0.38, 1.05, 0.33, 0.42, PINE, 0)
				h.ib(0.05, 0.05, 0.42, 1.05, 0.09, 0.78, PINE, 0)
				h.isol(0, 0.05, 1.1, 0.95, 0.70)
			u += 2.15
		v += 1.95


static func _cinema(h, k: int, r: Dictionary) -> void:
	var g: RandomNumberGenerator = h.rng
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	for row in 6:
		var v := 5.0 + row * 1.52
		for side in 2:
			var a := u0 + 1.2 + side * 6.3
			var ln := 5.0
			if a + ln > u1 - 0.9:
				ln = u1 - 0.9 - a
			if h.place_at(k, a, v, ln, 0.62, 0):
				var n := int(ln / 0.55)
				for q in n:
					var c := Kit.C(Kit.PLAIN, 0.40, 0.06, 0.05)
					h.ib(q * 0.55 + 0.04, 0.08, 0.38, q * 0.55 + 0.51, 0.52, 0.46, c)
					h.ib(q * 0.55 + 0.04, 0.0, 0.40, q * 0.55 + 0.51, 0.09, 0.92, c)
					h.ib(q * 0.55 - 0.015, 0.05, 0.0, q * 0.55 + 0.025, 0.5, 0.60, DARKOAK)
				h.isol(0, 0, n * 0.55, 0.52, 0.90, "wood", true)
	# the screen on the back wall, still lit
	var m: Kit.Geo = h.inn
	var a := h.P(u0 + 2.0, h.d - h.T - 0.06, 2.55) as Vector3
	var b := h.P(u1 - 2.0, h.d - h.T - 0.06, 2.55) as Vector3
	var dn := Vector3(0, -1.75, 0)
	m.quad(a, b, b + dn, a + dn, Vector3(0, 0, 1), Kit.C(Kit.GLOW, 0.52, 0.56, 0.60))
	for q in 2:
		var u: float = u0 + 1.4 if q == 0 else u1 - 2.0
		h._ibox(u, h.d - h.T - 0.16, 0.3, u + 0.6, h.d - h.T, 2.75, Kit.C(Kit.PLAIN, 0.36, 0.04, 0.04))
	h.lamps_real.append([h.P((u0 + u1) * 0.5, h.d - 2.6, 1.7), 0.9, 9.0, Color(0.72, 0.82, 1.0)])


static func _clockwork(h, k: int, r: Dictionary) -> void:
	var c := h.P(h.w * 0.68, h.d * 0.5, k * h.fh) as Vector3
	if h.floors - 1 == k:
		if h.place_at(k, h.w * 0.68 - 0.8, h.d * 0.5 - 0.8, 1.6, 1.6, 0):
			var brass := Kit.C(Kit.METAL, 0.60, 0.46, 0.20)
			h.ib(0.1, 0.1, 0, 1.5, 1.5, 0.35, OAK)
			h.inn.tube(c + Vector3(-0.25, 1.0, 0), c + Vector3(-0.17, 1.0, 0), 0.60, 0.60, 22, brass, true, true)
			h.inn.tube(c + Vector3(0.05, 0.75, 0.3), c + Vector3(0.12, 0.75, 0.3), 0.36, 0.36, 18, brass, true, true)
			h.inn.tube(c + Vector3(0.25, 1.25, -0.2), c + Vector3(0.32, 1.25, -0.2), 0.42, 0.42, 18, brass, true, true)
			h.inn.tube(c + Vector3(-0.6, 1.0, 0), c + Vector3(0.7, 1.0, 0), 0.05, 0.05, 8, IRON, true, true)
			h.isol(0.1, 0.1, 1.5, 1.5, 1.45, "metal", true)


static func _tank(h, k: int, r: Dictionary) -> void:
	if h.place_at(k, h.w - h.T - 2.6, 2.6, 2.4, 2.4, 0):
		var c := _at(h, 1.2, 1.2, 0.0)
		h.inn.tube(c, c + Vector3(0, 0.25, 0), 1.18, 1.18, 20, BARE, false, true)
		h.inn.tube(c + Vector3(0, 0.25, 0), c + Vector3(0, 2.35, 0), 1.1, 1.1, 20, Kit.C(Kit.METAL, 0.30, 0.42, 0.44), false, true)
		for q in 4:
			h.inn.tube(c + Vector3(0, 0.5 + q * 0.5, 0), c + Vector3(0, 0.56 + q * 0.5, 0), 1.13, 1.13, 20, IRON, false, false)
		h.isol(0.2, 0.2, 2.2, 2.2, 2.35, "metal", true)


## A puppet theatre: a striped booth at the far (south) end, benches in rows in front of it.
static func _stage(h, k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	var c := (u0 + u1) * 0.5
	if h.place_at(k, c - 1.7, 1.15, 3.4, 1.2, 0):
		var red := Kit.C(Kit.STRIPES, 0.52, 0.07, 0.06)
		h.ib(0, 0, 0, 3.4, 1.2, 1.25, red)
		h.ib(0, 0, 1.25, 0.55, 1.2, 2.5, red)
		h.ib(2.85, 0, 1.25, 3.4, 1.2, 2.5, red)
		h.ib(0.55, 0, 2.15, 2.85, 1.2, 2.5, red)
		h.ib(0.55, 0.05, 1.25, 2.85, 0.1, 2.15, Kit.C(Kit.GLOW, 0.24, 0.34, 0.46))
		h.ib(0.45, 1.05, 1.22, 2.95, 1.32, 1.30, OAK, 0)
		for q in 3:                                          # the actors, waiting
			var a := 0.95 + q * 0.75
			h.ib(a - 0.09, 0.95, 1.30, a + 0.09, 1.07, 1.60, Kit.CK(Kit.PLAIN, [Color(0.10, 0.30, 0.44), Color(0.60, 0.42, 0.08), Color(0.42, 0.10, 0.24)][q]))
			h.inn.dome(_at(h, a, 1.01, 1.68), Vector3(0.09, 0.10, 0.09), 8, 5, Kit.C(Kit.PLAIN, 0.66, 0.48, 0.36), -PI * 0.5)
		h.isol(0, 0, 3.4, 1.2, 2.5, "wood", true)
	for row in 4:
		for side in 2:
			if h.place_at(k, c - 4.0 + side * 4.6, 4.1 + row * 1.35, 3.4, 0.5, 0):
				h.ib(0, 0.05, 0.42, 3.4, 0.42, 0.48, LYING, 0)
				h.ib(0, 0.0, 0.62, 3.4, 0.05, 0.90, LYING, 0)
				for q in 3:
					h.ib(0.1 + q * 1.55, 0.02, 0, 0.2 + q * 1.55, 0.40, 0.90 if q % 2 else 0.42, OAK)
				h.isol(0, 0, 3.4, 0.45, 0.88, "wood", true)
	h.lamps_real.append([h.P(c, 3.4, k * h.fh + 2.2), 0.7, 7.0, Color(1.0, 0.70, 0.40)])


## The customs hall: a long room two floors high, columns along the gallery, a wide staircase up to it.
static func _customs(h, k: int, _r: Dictionary) -> void:
	var well: Rect2 = h._well(k + 1)
	var up: float = h.fh
	var white := Kit.C(Kit.PLASTER, 0.78, 0.75, 0.68)
	var stone := Kit.C(Kit.CONCRETE, 0.62, 0.58, 0.51)
	# the staircase climbs north and ends at the gallery's edge
	var sw := 2.6
	var su: float = well.get_center().x - sw * 0.5
	var ln := up / 0.66
	var v0: float = well.end.y - ln
	if h.place_at(k, su - 0.35, v0 - 0.1, sw + 0.7, ln + 0.1, 0):
		var n := roundi(up / 0.18)
		for q in n:
			var a := v0 + ln * q / n
			h._ibox(su, a, k * h.fh, su + sw, a + ln / n, k * h.fh + up * (q + 0.5) / n, stone, 1)
			h._ibox(su + 0.35, a - 0.012, k * h.fh + up * maxf(0.0, q - 0.5) / n + 0.02, su + sw - 0.35, a + ln / n - 0.02, k * h.fh + up * (q + 0.5) / n + 0.012, Kit.C(Kit.PLAIN, 0.34, 0.07, 0.06), 1)
		var pts := PackedVector3Array()
		for u: float in [su, su + sw]:
			pts.append(h.P(u, v0, k * h.fh))
			pts.append(h.P(u, well.end.y, (k + 1) * h.fh))
			pts.append(h.P(u, well.end.y, k * h.fh - 0.05))
			pts.append(h.P(u, v0, k * h.fh - 0.05))
		h.sol.hull(pts, "stone")
		for u: float in [su - 0.12, su + sw + 0.12]:
			var hp := PackedVector3Array()
			for uu: float in [u - 0.12, u + 0.12]:
				hp.append(h.P(uu, v0, k * h.fh))
				hp.append(h.P(uu, v0, k * h.fh + 0.95))
				hp.append(h.P(uu, well.end.y, k * h.fh))
				hp.append(h.P(uu, well.end.y, k * h.fh + up + 0.95))
			h.sol.hull(hp, "stone")
			h.inn.face(hp[0], hp[1], hp[3], hp[2], white, Vector3(-1, 0, 0))
			h.inn.face(hp[4], hp[5], hp[7], hp[6], white, Vector3(1, 0, 0))
			h.inn.face(hp[1], hp[5], hp[7], hp[3], stone, Vector3.UP)
			h.inn.face(hp[0], hp[4], hp[5], hp[1], white, Vector3(0, 0, 1))
			h.inn.face(hp[2], hp[6], hp[7], hp[3], white, Vector3(0, 0, -1))
	# columns that carry the gallery and the floor above
	var n_ := maxi(3, roundi(well.size.x / 5.4))
	for side in 2:
		var v: float = well.position.y - 0.32 if side == 0 else well.end.y + 0.32
		for q in n_ + 1:
			var u := lerpf(well.position.x, well.end.x, float(q) / n_)
			if absf(u - well.get_center().x) < sw * 0.5 + 0.5:
				continue
			if h.place_at(k, u - 0.27, v - 0.27, 0.54, 0.54, 0):
				var c: Vector3 = h.P(u, v, k * h.fh)
				h.inn.box(c.x - 0.33, c.y, c.z - 0.33, c.x + 0.33, c.y + 0.5, c.z + 0.33, stone, 1)
				h.inn.tube(c + Vector3(0, 0.5, 0), c + Vector3(0, up * 2.0 - 0.6, 0), 0.23, 0.20, 14, white, false, false)
				h.inn.box(c.x - 0.33, c.y + up * 2.0 - 0.6, c.z - 0.33, c.x + 0.33, c.y + up * 2.0 - h.SLAB, c.z + 0.33, stone)
				h.sol.box(c.x - 0.24, c.y, c.z - 0.24, c.x + 0.24, c.y + up * 2.0 - 0.3, c.z + 0.24, "stone")
				h.cover_boxes.append([c, Vector3(0.75, 1.9, 0.75), 0.0, h.nm])
	# counters with brass rails, the scales, goods waiting for a stamp
	for q in 4:
		var u: float = well.position.x + 1.6 + q * (well.size.x - 3.2 - 4.0) / 3.0
		if h.place_at(k, u, well.position.y + 1.7, 4.0, 0.7, 0, 0.9):
			h.ib(0, 0, 0, 4.0, 0.66, 1.02, OAK)
			h.ib(-0.05, -0.04, 1.02, 4.05, 0.72, 1.09, DARKOAK, 0)
			for e in 9:
				h.ic(0.1 + e * 0.475, 0.06, 1.09, 1.62, 0.012, 0.012, 5, Kit.C(Kit.METAL, 0.62, 0.48, 0.20))
			h.ib(0.05, 0.05, 1.60, 3.95, 0.075, 1.63, Kit.C(Kit.METAL, 0.62, 0.48, 0.20), 0)
			h.ib(0.5, 0.25, 1.09, 0.9, 0.55, 1.13, LINEN)
			h.ib(2.4, 0.2, 1.09, 2.75, 0.5, 1.36, Kit.C(Kit.METAL, 0.16, 0.16, 0.15))
			h.isol(0, 0, 4.0, 0.7, 1.09, "wood", true)
	for e: Array in [[well.position.x + 3.0, well.end.y - 3.2], [well.end.x - 5.0, well.end.y - 3.4], [well.position.x + 7.4, well.end.y - 4.4], [well.end.x - 9.4, well.end.y - 4.2]]:
		if h.place_at(k, e[0], e[1], 2.5, 1.35, 0, 0.9):
			_crate(h, 0.03, 0.03, 0.0, 1.2, PINE)
			_crate(h, 1.27, 0.08, 0.0, 1.15, OAK)
			_crate(h, 0.5, 0.1, 1.2, 0.95, OAK)
			h.isol(0, 0, 2.45, 1.28, 1.2, "wood", true)
			h.isol(0.5, 0.1, 1.45, 1.05, 2.15)


## The gallery round the hall's open middle: an iron railing with a broad wooden rest (people can shoot over it).
static func _gallery(h, k: int, _r: Dictionary) -> void:
	var well: Rect2 = h._well(k)
	var hh: float = k * h.fh
	var gap := [well.get_center().x - 1.3, well.get_center().x + 1.3]
	var iron := Kit.C(Kit.METAL, 0.10, 0.12, 0.11)
	var t := 0.12
	for e: Array in [[well.position.x - t, well.position.y - t, well.end.x + t, well.position.y], [well.position.x - t, well.end.y, gap[0], well.end.y + t], [gap[1], well.end.y, well.end.x + t, well.end.y + t],
			[well.position.x - t, well.position.y, well.position.x, well.end.y], [well.end.x, well.position.y, well.end.x + t, well.end.y]]:
		var along_u: bool = float(e[2]) - float(e[0]) > float(e[3]) - float(e[1])
		h._ibox(float(e[0]) - 0.03, float(e[1]) - 0.03, hh + 0.90, float(e[2]) + 0.03, float(e[3]) + 0.03, hh + 0.98, DARKOAK, 0)
		h._ibox(e[0], e[1], hh, e[2], e[3], hh + 0.10, Kit.C(Kit.CONCRETE, 0.62, 0.58, 0.51), 1)
		var ln: float = float(e[2]) - float(e[0]) if along_u else float(e[3]) - float(e[1])
		var n := roundi(ln / 0.24)
		for q in n:
			var a := (q + 0.5) * ln / n
			var u: float = float(e[0]) + a if along_u else (float(e[0]) + float(e[2])) * 0.5
			var v: float = (float(e[1]) + float(e[3])) * 0.5 if along_u else float(e[1]) + a
			h._ibox(u - 0.012, v - 0.012, hh + 0.10, u + 0.012, v + 0.012, hh + 0.90, iron, 3)
		var c := Vector2((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5)
		var sz := Vector2(float(e[2]) - float(e[0]), float(e[3]) - float(e[1]))
		h.sol.box(h.o.x + float(e[0]), h.z0 + hh, h.o.z - float(e[3]), h.o.x + float(e[2]), h.z0 + hh + 0.96, h.o.z - float(e[1]), "metal")
		h.cover_boxes.append([h.P(c.x, c.y, hh), Vector3(sz.x, 0.96, sz.y), 0.0, h.nm])
	h.keep[k].append(Rect2(gap[0] - 0.4, well.end.y, gap[1] - gap[0] + 0.8, 3.0))
	h.keep[k].append(well.grow(1.3))
	h.items[k].append([well.grow(0.2), 0, false])


# ================================================================ up on the roof
static func rooftop(h) -> void:
	var k: int = h.floors
	var g: RandomNumberGenerator = h.rng
	h.it_h = k * h.fh
	var r := {"floor": k, "u0": 1.75, "v0": 1.75, "u1": h.w - 1.75, "v1": h.d - 1.75, "i": 0, "hall": false}
	for gp: Array in h.gaps:
		match gp[0]:
			"N": h.keep[k].append(Rect2(float(gp[1]) - 1.2, h.d - 3.2, 2.4, 3.2))
			"S": h.keep[k].append(Rect2(float(gp[1]) - 1.2, 0.0, 2.4, 3.2))
			"W": h.keep[k].append(Rect2(0.0, float(gp[1]) - 1.2, 3.2, 2.4))
			_: h.keep[k].append(Rect2(h.w - 3.2, float(gp[1]) - 1.2, 3.2, 2.4))
	for e: Array in h.cfg.get("roof_clear", []):            # [u, v, width, depth]: nothing stands there
		h.keep[k].append(Rect2(e[0], e[1], e[2], e[3]))
	h.inn.day = Vector2(1, 0)
	if h.cfg.get("belfry", false):
		_belfry(h)
		return
	var stuff := []
	var keep_inn: Kit.Geo = h.inn
	if h.cfg.has("roof_things"):
		stuff = h.cfg["roof_things"]
	elif h.own:                                              # an old city: every roof is somebody's garden
		stuff = [["chimneys", "laundry", "garden", "skylight", "crates", "laundry"], ["skylight", "chimneys", "lowwall", "laundry", "chairs", "garden"], ["loft", "chimneys", "garden", "laundry", "lowwall"],
			["garden", "chairs", "chimneys", "skylight", "tank", "laundry"]][g.randi() % 4]
	elif h.fort:
		stuff = ["crates", "sandbagnest", "crates"]
	elif h.w * h.d < 100.0:
		stuff = ["crates", "tank"]
	else:
		stuff = ["tank", "lowwall", "crates", "laundry", "lowwall", "pergola" if g.randf() < 0.5 else "crates", "chimney"]
	for s: String in stuff:
		match s:
			"crates":
				if h.place(r, 1.5, 1.05, "mid"):
					_crate_roof(h)
			"tank":
				if h.place(r, 1.5, 1.5, "mid"):
					var c := _at(h, 0.75, 0.75, 0.0)
					for q in 4:
						h.det.box(c.x - 0.55 + (q % 2) * 1.0, c.y, c.z - 0.55 + (q / 2) * 1.0, c.x - 0.45 + (q % 2) * 1.0, c.y + 0.5, c.z - 0.45 + (q / 2) * 1.0, IRON, 3)
					h.det.tube(c + Vector3(0, 0.5, 0), c + Vector3(0, 1.7, 0), 0.66, 0.66, 16, Kit.C(Kit.METAL, 0.62, 0.60, 0.55), true, true)
					h.det.tube(c + Vector3(0, 1.7, 0), c + Vector3(0, 1.85, 0), 0.66, 0.15, 16, Kit.C(Kit.METAL, 0.55, 0.53, 0.49), false, true)
					h.isol(0.12, 0.12, 1.38, 1.38, 1.75, "metal", true)
			"lowwall":                                       # a whitewashed bench wall: good to kneel behind
				if h.place(r, 2.2, 0.4, "mid"):
					var a := _at(h, 0, 0, 0)
					var b := _at(h, 2.2, 0.4, 0.95)
					h.shell.box(minf(a.x, b.x), a.y, minf(a.z, b.z), maxf(a.x, b.x), b.y, maxf(a.z, b.z), h.cfg["wall"] if not h.fort else BLOCK, 1)
					for q in 3:
						h._flowers(_at(h, 0.35 + q * 0.7, 0.2, 0.95), 0.13, 0.22)
					h.isol(0, 0, 2.2, 0.4, 0.95, "concrete", true)
			"laundry":
				if h.place(r, 3.4, 0.5, "mid"):
					laundry(h.det, _at(h, 0.1, 0.25, 0), _at(h, 3.3, 0.25, 0), 1.9, g)
			"pergola":
				if h.place(r, 2.8, 2.6, "mid"):
					for q in 4:
						h.det.box(_at(h, 0.05 + (q % 2) * 2.6, 0.05 + (q / 2) * 2.4, 0).x - 0.05, h.z0 + h.it_h, _at(h, 0.05 + (q % 2) * 2.6, 0.05 + (q / 2) * 2.4, 0).z - 0.05,
							_at(h, 0.05 + (q % 2) * 2.6, 0.05 + (q / 2) * 2.4, 0).x + 0.05, h.z0 + h.it_h + 2.3, _at(h, 0.05 + (q % 2) * 2.6, 0.05 + (q / 2) * 2.4, 0).z + 0.05, OAK, 3)
						h.isol(0.0 + (q % 2) * 2.6, 0.0 + (q / 2) * 2.4, 0.1 + (q % 2) * 2.6, 0.1 + (q / 2) * 2.4, 2.3)
					for q in 9:
						var a := _at(h, 0.05 + q * 0.33, -0.15, 2.3)
						var b := _at(h, 0.11 + q * 0.33, 2.75, 2.38)
						h.det.box(minf(a.x, b.x), a.y, minf(a.z, b.z), maxf(a.x, b.x), b.y, maxf(a.z, b.z), PINE)
			"chimney":
				if h.place(r, 0.7, 0.7, "mid"):
					var a := _at(h, 0.1, 0.1, 0)
					var b := _at(h, 0.6, 0.6, 1.5)
					h.shell.box(minf(a.x, b.x), a.y, minf(a.z, b.z), maxf(a.x, b.x), b.y, maxf(a.z, b.z), h.cfg["wall"], 1)
					h.shell.box(minf(a.x, b.x) - 0.06, b.y, minf(a.z, b.z) - 0.06, maxf(a.x, b.x) + 0.06, b.y + 0.08, maxf(a.z, b.z) + 0.06, WHITE, 0)
					h.isol(0.1, 0.1, 0.6, 0.6, 1.55, "concrete")
			"chimneys":                                      # a stack with clay pots: stops anything
				if h.place(r, 1.7, 0.6, "mid"):
					var a := _at(h, 0.0, 0.0, 0)
					var b := _at(h, 1.7, 0.6, 1.75)
					h.shell.box(minf(a.x, b.x), a.y, minf(a.z, b.z), maxf(a.x, b.x), b.y, maxf(a.z, b.z), WHITE, 1)
					h.shell.box(minf(a.x, b.x) - 0.06, b.y, minf(a.z, b.z) - 0.06, maxf(a.x, b.x) + 0.06, b.y + 0.09, maxf(a.z, b.z) + 0.06, Kit.C(Kit.RUBBLE, 0.50, 0.27, 0.18), 0)
					for q in 3:
						var c := _at(h, 0.32 + q * 0.53, 0.3, 1.84)
						h.det.tube(c, c + Vector3(0, 0.42, 0), 0.13, 0.10, 9, Kit.C(Kit.PLAIN, 0.52, 0.26, 0.16), false, false)
						h.det.tube(c + Vector3(0, 0.46, 0), c + Vector3(0, 0.60, 0), 0.19, 0.03, 9, Kit.C(Kit.PLAIN, 0.52, 0.26, 0.16), true, false)
					h.isol(0, 0, 1.7, 0.6, 1.84, "stone", true)
			"skylight":
				if h.place(r, 1.9, 1.2, "mid"):
					var a := _at(h, 0.0, 0.0, 0)
					var b := _at(h, 1.9, 1.2, 0)
					var lo := Vector3(minf(a.x, b.x), a.y, minf(a.z, b.z))
					var hi := Vector3(maxf(a.x, b.x), a.y + 0.62, maxf(a.z, b.z))
					h.shell.box(lo.x, lo.y, lo.z, hi.x, hi.y, hi.z, WHITE, 1 | 2)
					var ridge := (hi.z - lo.z) * 0.28
					var pane := Kit.C(Kit.METAL, 0.20, 0.27, 0.31)
					h.det.face(Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y + ridge, (lo.z + hi.z) * 0.5), Vector3(lo.x, hi.y + ridge, (lo.z + hi.z) * 0.5), pane, Vector3(0, 1, -1))
					h.det.face(Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y + ridge, (lo.z + hi.z) * 0.5), Vector3(lo.x, hi.y + ridge, (lo.z + hi.z) * 0.5), pane, Vector3(0, 1, 1))
					for x: float in [lo.x, hi.x]:
						h.det.tri(Vector3(x, hi.y, lo.z), Vector3(x, hi.y, hi.z), Vector3(x, hi.y + ridge, (lo.z + hi.z) * 0.5), Vector3(signf(x - lo.x - 0.1), 0, 0), WHITE)
					for q in 5:
						var x := lerpf(lo.x, hi.x, q / 4.0)
						for sd: float in [-1.0, 1.0]:
							h.det.tube(Vector3(x, hi.y + 0.01, (lo.z + hi.z) * 0.5 + sd * (hi.z - lo.z) * 0.5), Vector3(x, hi.y + ridge + 0.01, (lo.z + hi.z) * 0.5), 0.022, 0.022, 4, WHITE, false, false)
					h.isol(0, 0, 1.9, 1.2, 0.92, "metal", true)
			"garden":                                        # boxes of earth with vegetables, and a lemon tree in a tub
				if h.place(r, 2.6, 0.9, "mid"):
					h.inn = h.det
					h.ib(0, 0, 0, 1.75, 0.9, 0.62, OAK)
					h.ib(0.06, 0.06, 0.6, 1.69, 0.84, 0.64, Kit.C(Kit.DIRT, 0.27, 0.20, 0.14))
					h.ic(2.18, 0.45, 0.0, 0.62, 0.27, 0.36, 12, Kit.C(Kit.PLAIN, 0.50, 0.25, 0.15))
					h.ic(2.18, 0.45, 0.6, 1.35, 0.045, 0.03, 6, DARKOAK)
					for q in 70:
						var at := _at(h, h.vis.randf_range(0.12, 1.63), h.vis.randf_range(0.12, 0.78), 0.66 + h.vis.randf() * 0.22)
						h.leaf(h.det, h.vis, at, h.vis.randf_range(0.06, 0.12), Color(0.18, 0.30, 0.08) if q % 5 else Color(0.62, 0.10, 0.06))
					for q in 90:
						var d := Vector3(h.vis.randf() - 0.5, h.vis.randf() - 0.5, h.vis.randf() - 0.5).normalized()
						h.leaf(h.det, h.vis, _at(h, 2.18, 0.45, 1.75) + d * h.vis.randf_range(0.25, 0.52), h.vis.randf_range(0.08, 0.14), Color(0.10, 0.22, 0.07) if q % 8 else Color(0.80, 0.62, 0.08))
					h.inn = keep_inn
					h.isol(0, 0, 1.75, 0.9, 0.66, "wood", false)
					h.isol(1.82, 0.1, 2.54, 0.8, 0.9, "stone")
			"chairs":
				if h.place(r, 1.3, 1.3, "mid"):
					h.inn = h.det
					_table(h, 0.65, 0.65, true)
					h.inn = keep_inn
			"loft":                                          # a pigeon loft: slats, a little pitched roof, a landing board
				if h.place(r, 1.7, 1.2, "mid"):
					h.inn = h.det
					h.ib(0.05, 0.05, 0.25, 1.65, 1.15, 1.55, Kit.C(Kit.PAINT, 0.62, 0.66, 0.62))
					for q in 4:
						h.ib(0.08 + (q % 2) * 1.44, 0.08 + (q / 2) * 0.94, 0, 0.18 + (q % 2) * 1.44, 0.18 + (q / 2) * 0.94, 0.25, OAK)
					h.ib(-0.08, -0.08, 1.55, 1.78, 1.28, 1.63, Kit.C(Kit.TILE, 0.55, 0.32, 0.23), 0)
					h.ib(0.2, -0.05, 1.63, 1.5, 1.25, 1.75, Kit.C(Kit.TILE, 0.55, 0.32, 0.23), 1)
					for q in 5:
						h.ib(0.22 + q * 0.27, 1.15, 0.95, 0.36 + q * 0.27, 1.16, 1.18, Kit.C(Kit.PLAIN, 0.03, 0.03, 0.03))
					h.ib(0.1, 1.15, 0.86, 1.6, 1.36, 0.90, OAK, 0)
					h.inn = keep_inn
					h.isol(0, 0, 1.7, 1.2, 1.7, "wood", true)
			"sandbagnest":
				if h.place(r, 2.4, 0.6, "mid"):
					var a := _at(h, 1.2, 0.3, 0)
					sandbags(h.det, Transform3D(Basis(Vector3.UP, 0.0 if h.it_rot % 2 == 0 else PI * 0.5), a), 2.4, g)
					h.isol(0, 0, 2.4, 0.6, 1.05, "sand", true)


static func _crate_roof(h) -> void:
	var keep: Kit.Geo = h.inn
	h.inn = h.det                                           # out of doors: seen from further away
	_crate(h, 0.0, 0.0, 0.0, 0.95, PINE)
	_crate(h, 0.98, 0.1, 0.0, 0.5, OAK)
	h.inn = keep
	h.isol(0, 0, 0.95, 0.95, 0.95, "wood", true)
	h.isol(0.98, 0.1, 1.48, 0.6, 0.5)


static func _belfry(h) -> void:
	var y0: float = h.z0 + h.floors * h.fh
	var x0: float = h.o.x
	var z1: float = h.o.z
	var c := Vector3(x0 + h.w * 0.5, y0, z1 - h.d * 0.5)
	var white := Kit.C(Kit.PLASTER, 0.88, 0.86, 0.81)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := c + Vector3(sx * (h.w * 0.5 - 0.45), 0, sz * (h.d * 0.5 - 0.45))
			h.shell.box(p.x - 0.44, y0, p.z - 0.44, p.x + 0.44, y0 + 3.6, p.z + 0.44, white, 1)
			h.sol.box(p.x - 0.44, y0, p.z - 0.44, p.x + 0.44, y0 + 3.6, p.z + 0.44, "stone")
	h.shell.box(x0 - 0.1, y0 + 3.6, z1 - h.d - 0.1, x0 + h.w + 0.1, y0 + 4.3, z1 + 0.1, white, 0)
	h.sol.box(x0 - 0.1, y0 + 3.6, z1 - h.d - 0.1, x0 + h.w + 0.1, y0 + 4.3, z1 + 0.1, "stone")
	h.shell.box(x0 - 0.22, y0 + 4.3, z1 - h.d - 0.22, x0 + h.w + 0.22, y0 + 4.42, z1 + 0.22, white, 0)
	# a plain tiled cap and a fish for a weather vane: it's the town clock, not a church
	h.shell.tube(c + Vector3(0, 4.42, 0), c + Vector3(0, 6.3, 0), 3.9, 0.22, 24, Kit.C(Kit.PAINT, 0.55, 0.24, 0.15), false, true)
	h.shell.tube(c + Vector3(0, 6.3, 0), c + Vector3(0, 7.5, 0), 0.05, 0.04, 8, IRON)
	h.shell.box(c.x - 0.42, c.y + 7.42, c.z - 0.02, c.x + 0.3, c.y + 7.68, c.z + 0.02, IRON, 0)
	h.shell.box(c.x + 0.3, c.y + 7.5, c.z - 0.02, c.x + 0.42, c.y + 7.6, c.z + 0.02, IRON, 0)
	h.shell.box(c.x + 0.42, c.y + 7.36, c.z - 0.02, c.x + 0.56, c.y + 7.74, c.z + 0.02, IRON, 0)
	# the bell
	h.shell.dome(c + Vector3(0, 2.75, 0), Vector3(0.42, 0.42, 0.42), 14, 5, Kit.C(Kit.METAL, 0.50, 0.37, 0.16))
	h.shell.tube(c + Vector3(0, 2.25, 0), c + Vector3(0, 2.75, 0), 0.56, 0.42, 14, Kit.C(Kit.METAL, 0.50, 0.37, 0.16), true, false)
	h.shell.tube(c + Vector3(0, 3.1, 0), c + Vector3(0, 3.6, 0), 0.05, 0.05, 6, IRON)
	# clock faces under the roof, on all four sides
	var hc: float = y0 - 1.1
	for q in 4:
		var bs := Basis(Vector3.UP, q * PI * 0.5)
		var out := bs * Vector3(0, 0, 1)
		var half: float = (h.d if q % 2 == 0 else h.w) * 0.5
		var o := Vector3(c.x, hc, c.z) + out * half
		h.shell.tube(o, o + out * 0.08, 1.12, 1.12, 28, Kit.C(Kit.PLAIN, 0.16, 0.20, 0.26), false, true)
		h.shell.tube(o + out * 0.08, o + out * 0.10, 0.98, 0.98, 28, Kit.C(Kit.PLAIN, 0.84, 0.81, 0.72), false, true)
		for t in 12:
			var a := t * TAU / 12.0
			h.shell.obox(Transform3D(bs * Basis(Vector3(0, 0, 1), a), o + out * 0.105 + bs * (Basis(Vector3(0, 0, 1), a) * Vector3(0, 0.84, 0))), Vector3(0.05, 0.16, 0.02), IRON)
		for e: Array in [[0.55, 2.8, 0.07], [0.78, 0.6, 0.045]]:       # ten to six in the morning
			var bb := bs * Basis(Vector3(0, 0, 1), e[1])
			h.shell.obox(Transform3D(bb, o + out * 0.12 + bb * Vector3(0, float(e[0]) * 0.45, 0)), Vector3(e[2], e[0], 0.02), IRON)


## Washing on a line from a to b, `up` metres above them.
static func laundry(m: Kit.Geo, a: Vector3, b: Vector3, up: float, g: RandomNumberGenerator, poles: bool = true) -> void:
	var pole := Kit.C(Kit.WOOD, 0.34, 0.25, 0.16)
	if poles:
		m.box(a.x - 0.03, a.y, a.z - 0.03, a.x + 0.03, a.y + up, a.z + 0.03, pole, 1)
		m.box(b.x - 0.03, b.y, b.z - 0.03, b.x + 0.03, b.y + up, b.z + 0.03, pole, 1)
	var p := a + Vector3(0, up - 0.05, 0)
	var q := b + Vector3(0, up - 0.05, 0)
	m.tube(p, q, 0.012, 0.012, 4, IRON, false, false)
	var dir := (q - p).normalized()
	var ln := p.distance_to(q)
	var n := Vector3.UP.cross(dir).normalized()
	var s := 0.35
	while s < ln - 0.7:
		var w := g.randf_range(0.45, 0.85)
		var hh := g.randf_range(0.5, 1.05)
		var c: Color = [Color(0.80, 0.78, 0.73), Color(0.42, 0.52, 0.62), Color(0.56, 0.36, 0.33), Color(0.72, 0.65, 0.48), Color(0.80, 0.78, 0.74)][g.randi() % 5]
		var t0 := p.lerp(q, s / ln)
		var t1 := p.lerp(q, minf((s + w) / ln, 1.0))
		var dn := Vector3(0, -hh, 0)
		m.face(t0, t1, t1 + dn, t0 + dn, Kit.CK(Kit.CLOTH, c), n)
		m.face(t0, t1, t1 + dn, t0 + dn, Kit.CK(Kit.CLOTH, c), -n)
		s += w + g.randf_range(0.08, 0.4)


## A curved-looking wall of sandbags along x, `ln` long, 1.05 high, 0.6 deep.
static func sandbags(m: Kit.Geo, xf: Transform3D, ln: float, g: RandomNumberGenerator) -> void:
	var bw := 0.56
	for row in 5:
		var n := int(ln / bw)
		var off := (ln - n * bw) * 0.5 + (bw * 0.5 if row % 2 == 1 else 0.0)
		for q in (n if row % 2 == 0 else n - 1):
			for dd in (2 if row < 3 else 1):
				var z := (-0.15 + dd * 0.30) if row < 3 else 0.0
				var c := Color(0.56, 0.51, 0.41) * g.randf_range(0.84, 1.10)
				var bs := Basis(Vector3.UP, g.randf_range(-0.07, 0.07)) * Basis(Vector3(0, 0, 1), g.randf_range(-0.04, 0.04))
				bag(m, xf * Transform3D(bs, Vector3(-ln * 0.5 + off + (q + 0.5) * bw, 0.105 + row * 0.205, z)), Vector3(bw * 1.03, 0.235, 0.36), Kit.CK(Kit.BURLAP, c))


## One plump bag: a box with its edges rounded off.
## (each end is drawn in, like a tied sack)
static func bag(m: Kit.Geo, xf: Transform3D, s: Vector3, c: Color) -> void:
	var base := m.v.size()
	var h := s * 0.5
	var ring := [[-1.0, 0.55, 0.62], [-0.80, 0.94, 0.96], [0.80, 0.94, 0.96], [1.0, 0.55, 0.62]]
	for e: Array in ring:
		for q in 8:
			var a := (q + 0.5) * TAU / 8.0
			var y := clampf(sin(a) * 1.25, -1.0, 1.0) * h.y * float(e[1])
			var z := clampf(cos(a) * 1.25, -1.0, 1.0) * h.z * float(e[2])
			m.v.append(xf * Vector3(float(e[0]) * h.x, y, z))
			m.n.append((xf.basis * Vector3(float(e[0]) * absf(float(e[0])) * 0.8, sin(a), cos(a))).normalized())
			m.c.append(c)
			m.t.append(m.day)
	for e in 3:
		for q in 8:
			var i0 := base + e * 8 + q
			var i1 := base + e * 8 + (q + 1) % 8
			m.i.append_array(PackedInt32Array([i0, i1 + 8, i0 + 8, i0, i1, i1 + 8]))
	for e in 2:
		var b0 := base + e * 24
		for q in range(1, 7):
			m.i.append_array(PackedInt32Array([b0, b0 + q + 1, b0 + q] if e == 0 else [b0, b0 + q, b0 + q + 1]))
