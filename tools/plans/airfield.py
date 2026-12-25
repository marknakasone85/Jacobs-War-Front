# The map of "airfield": writes design/airfield.json. Run it from the project folder: python3 tools/plans/airfield.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
#!/usr/bin/env python3
"""Writes design/airfield.json (scratch tool: keeps the file tidy, puts the mines where nobody has to walk)."""
import json, random, math
OUT = "design/airfield.json"
P = {}
P["id"] = "airfield"
P["name"] = "Savanna Airfield"
P["about"] = "Level 4, an old bush airfield in the savanna. Metres; x = east, y = north, (0,0) = the bottom left corner; the airfield lies level at height 10, the dry river bed at 8.2. How a plan works: scripts/line/site_ground.gd (areas), town_rooms.gd config() (houses), site_props.gd (things), place_base.gd (spots). Only here: \"make\" and the keys of place_airfield_house.gd, _hangar, _tower, _lookout, _hut; flats, river, tracks, worn, slabs, pads, stains (place_airfield_ground.gd); fence, bund, kerbs, pipes, aa, mine_signs, wild (place_airfield_props.gd); herds (place_airfield_wild.gd). Camp in the west, river bed, mines, the fence with a hole at y = 101 and gates at y = 169 (west) and y = 111 (east)."
P["size"] = [300, 240]
P["water"] = 7.8
P["rim"] = 90
P["lamps_lit"] = False
P["heights"] = [7.0, 33.0]
P["map"] = [4, 6, 296, 234]
P["land"] = {"rough": [1.0, 34], "cell": 4, "reach": 2300, "surface": "grass", "shore_surface": "sand", "steep_surface": "rock", "valleys": []}
P["river"] = [[-140, 38], [0, 46], [40, 52], [70, 57], [101, 54], [130, 50], [169, 54], [200, 58], [240, 64], [380, 78]]
P["river_bed"] = 8.2
P["land"]["valleys"] = []
P["flats"] = [[8, 84, 36, 48], [84, 206, 9, 15], [84, 24.5, 9, 11], [266, 24.5, 10, 11], [266, 209, 10, 12]]
A = P["areas"] = []
def area(r, surf, name="", kind="", **k):
    a = {"rect": r, "h": k.pop("h", 10), "surface": surf}
    if name: a["name"] = name
    if kind: a["kind"] = kind
    a.update(k); A.append(a)
area([88, 108, 124, 72], "gravel", "the apron", "yard")
area([104, 162, 108, 18], "concrete", "the apron")
area([112, 180, 96, 20], "gravel", "the apron")
area([88, 36, 184, 18], "concrete", "the runway", "yard")
area([160, 54, 16, 54], "concrete", "the taxiway", "yard")
area([88, 68, 72, 38], "gravel", "the barracks yard", "yard")
area([190, 72, 44, 34], "gravel", "the terminal yard", "yard")
area([212, 152, 40, 56], "gravel", "the fuel depot", "yard")
area([252, 152, 26, 64], "gravel", "the workshop yard", "yard")
area([234, 134, 16, 14], "gravel", "the generator yard", "yard")
area([240, 107, 38, 8], "gravel", "East Road")
area([262, 115, 14, 11], "gravel", "the east gate", "yard")
area([84, 173, 12, 11], "gravel", "the west gate", "yard")
area([257, 195, 6, 7], "concrete", "the bunker", h=[8.4, 10], climbs="s", wall="concrete")
area([257, 202, 6, 2], "concrete", "the bunker", h=8.4, wall="concrete")
area([266, 204, 2, 4], "concrete", "the bunker", h=8.4, wall="concrete")
area([268, 204, 6, 4], "concrete", "the bunker", h=[8.4, 10], climbs="e", wall="concrete")
area([12, 85, 14, 13], "grass", "the rangers' camp")
PADS = P["pads"] = [[96, 150], [124, 150], [152, 150], [96, 122], [124, 122], [152, 122]]
for p in PADS:
    area([p[0] - 6, p[1] - 6, 12, 12], "concrete")
P["streets"] = [
    {"name": "West Road", "w": 6, "h": 10, "surface": "gravel", "pts": [[-90, 169], [46, 169]]},
    {"name": "West Road", "w": 6, "h": 10, "surface": "gravel", "pts": [[62, 169], [104, 169]]},
    {"name": "East Road", "w": 6, "h": 10, "surface": "gravel", "pts": [[278, 111], [390, 111]]}]
P["decks"] = [[46, 166.4, 16, 5.2, 10]]
P["zones"] = [["the rangers' camp", 4, 80, 42, 56], ["the river bed", 46, 6, 13, 228], ["the minefield", 59, 60, 23, 84], ["the long grass", 4, 6, 78, 230], ["the north lane", 82, 198, 196, 24], ["the south fence", 82, 24, 196, 12], ["the grass by the runway", 82, 36, 196, 72], ["the airfield", 82, 24, 196, 198], ["the plain", 4, 6, 292, 230]]
P["slabs"] = [[88, 36, 184, 18], [160, 54, 16, 108], [104, 162, 108, 18.2], [182, 134, 14, 18], [198, 89, 28, 5], [256, 165, 16, 7.2], [220, 165, 13, 5]]
P["tracks"] = [
    [5.4, [-60, 169], [47, 169]], [5.4, [61, 169], [106, 169]],
    [3.4, [22, 168], [25, 150], [31, 132], [32, 118], [31, 105], [37, 95]],
    [1.3, [35, 104], [44, 103], [50, 102.6]], [1.3, [58, 102], [70, 101.4], [84, 101], [92, 106]],
    [5.4, [360, 111], [240, 111], [208, 142.5], [193, 157]],
    [4.4, [242, 112], [250, 134], [263, 150], [264, 164]], [4.4, [262, 150], [238, 152], [212, 160]],
    [3.6, [92, 171], [97, 200], [112, 209], [160, 211], [210, 208], [214, 196], [211, 176]],
    [3.0, [126, 69], [142, 58], [162, 57]], [3.4, [178, 100], [192, 96], [200, 98]],
    [2.8, [86.5, 160], [86.5, 60], [89, 31], [140, 30], [268, 30], [274, 60], [274, 104]],
    [3.0, [97, 200], [92, 206], [90, 210]], [3.0, [210, 208], [250, 213], [266, 212]]]
P["worn"] = [[25, 108, 8], [31, 104, 6], [13.2, 111.2, 5.5], [20.2, 121.7, 5.5], [32.2, 124.2, 5.5], [19, 97, 8], [40, 114, 4], [38, 91, 5], [88.2, 215.2, 5], [88.2, 27.8, 5], [272.2, 27.8, 5], [272.2, 217.2, 5], [128, 61, 8], [214, 63, 7], [84, 101, 3], [62, 169, 5]]
P["stains"] = [[128, 176, 4], [122, 170, 2.5], [160, 175, 4.5], [166, 171, 2], [190, 174, 4], [225, 173, 3], [241, 185, 3], [264, 168, 3], [96, 150, 2.4], [124, 122, 2.6], [152, 149, 2.2], [214, 62, 2], [128, 61, 3]]
P["fence"] = {"rect": [82, 24, 196, 198], "gates": [["W", 166, 172], ["E", 108, 114]], "hole": ["W", 101]}
P["styles"] = {
    "tin": {"make": "shed", "corr": True, "tin": True, "feel": "metal", "wall": [0.50, 0.49, 0.42, "metal"], "trim": [0.17, 0.25, 0.20, "paint"], "gable": [0.46, 0.45, 0.39, "metal"], "inside": [[0.62, 0.58, 0.47, "wood"], [0.52, 0.55, 0.47, "wood"]], "roof_col": [0.44, 0.40, 0.34, "metal"],
        "shutters": False, "pots": False, "beams": False, "fh": 3.0, "daylight": 0.26, "room": 999, "floor0": "BARE", "back_floor": 0, "lit": 0.7, "blank": 0.0, "hall": 0},
    "plaster": {"like": "tin", "corr": False, "feel": "concrete", "wall": [0.80, 0.71, 0.54], "band": [0.44, 0.25, 0.16], "gable": [0.76, 0.67, 0.50], "inside": [[0.76, 0.72, 0.60], [0.62, 0.66, 0.60]], "roof_col": [0.47, 0.24, 0.16, "metal"], "floor0": [0.46, 0.38, 0.31, "floortile"]},
    "hangar": {"like": "tin", "make": "hangar", "fh": 4.0, "wall": [0.49, 0.48, 0.42, "metal"], "roof_col": [0.46, 0.42, 0.36, "metal"], "leaf": [0.27, 0.35, 0.31, "metal"], "roles": [["hangar"]]},
    "lookout": {"like": "tin", "make": "lookout", "fh": 5.2, "roles": [["lookout"]], "front": "W", "stairs": ["E", "n"]},
    "hut": {"make": "hut", "fh": 3.0, "wall": [0.70, 0.52, 0.36], "band": [0.40, 0.19, 0.11], "trim": [0.30, 0.22, 0.15, "wood"], "roles": [["hut"]], "shutters": False, "pots": False, "back_floor": 0}}
B = P["buildings"] = []
def house(n, x, y, w, d, fl, roof, **k): B.append([n, x, y, w, d, fl, roof, k])
house("Hangar 1", 116, 180, 24, 18, 2, 0, style="hangar", leaves=[[0.1, 4.9], [19.1, 23.9]],
    load=[["toolbench", 6.3, 16.85, 2], ["toolboard", 0.31, 1.0, 1], ["toolbench", 13.8, 16.85, 2], ["parts", 16.35, 17.1, 2], ["locker", 2.4, 17.2, 2], ["parts", 20.0, 17.1, 2],
          ["engine", 5.4, 3.2, 0], ["engine", 5.6, 6.2, 0], ["gantry", 3.6, 10.2, 0], ["toolbox", 8.4, 5.0, 1], ["trolley", 9.3, 7.4, 0], ["drums", 18.6, 2.6, 0], ["pallet", 16.6, 4.8, 0], ["pallet", 18.1, 5.0, 0], ["pallet", 17.2, 7.6, 0], ["pallet", 18.7, 7.5, 0],
          ["crates", 15.2, 11.6, 0], ["sawbench", 18.0, 11.2, 0], ["trolley", 10.8, 12.4, 1], ["drums", 20.4, 12.4, 0], ["toolbox", 22.9, 5.6, 3]],
    loft=[["rack", 3.6], ["crates", 7.2], ["chest", 11.4], ["parts", 13.7], ["rack", 17.2], ["barrels", 20.6]])
house("Hangar 2", 148, 180, 24, 18, 2, 0, style="hangar", leaves=[[0.1, 4.9], [4.7, 9.4]], leaf=[0.33, 0.34, 0.27, "metal"],
    load=[["toolbench", 6.0, 16.85, 2], ["parts", 8.5, 17.1, 2], ["toolboard", 23.4, 1.0, 3], ["toolbench", 13.8, 16.85, 2], ["parts", 16.35, 17.1, 2], ["switchboard", 2.2, 17.35, 2], ["rack", 20.0, 17.15, 2],
          ["tail", 3.2, 6.0, 0], ["blades", 14.2, 3.0, 0], ["engine", 15.0, 6.2, 0], ["trolley", 17.9, 6.4, 0], ["toolbox", 13.4, 6.2, 1], ["gantry", 14.4, 11.0, 0], ["pallet", 4.0, 2.6, 0], ["pallet", 5.6, 2.6, 0], ["crates", 7.6, 9.4, 1],
          ["drums", 5.0, 10.4, 0], ["tyres", 8.6, 12.4, 0], ["trolley", 9.4, 4.6, 1], ["toolbox", 22.6, 2.2, 3], ["pallet", 20.8, 6.6, 0]],
    loft=[["crates", 3.6], ["rack", 6.9], ["files", 11.5], ["desk", 13.7], ["locker", 17.3], ["crates", 20.4]])
house("Hangar 3", 180, 180, 24, 18, 2, 0, style="hangar", leaves=[[14.7, 19.4], [19.1, 23.9]], roof_col=[0.43, 0.33, 0.25, "metal"],
    load=[["parts", 6.0, 17.1, 2], ["parts", 7.7, 17.1, 2], ["toolbench", 13.8, 16.85, 2], ["parts", 16.35, 17.1, 2], ["locker", 2.4, 17.2, 2], ["barrels", 20.0, 16.95, 2],
          ["pallet", 3.4, 3.0, 0], ["pallet", 4.9, 3.0, 0], ["pallet", 3.4, 5.6, 0], ["pallet", 4.9, 5.7, 0], ["pallet", 8.2, 4.0, 0], ["pallet", 8.2, 5.5, 0], ["pallet", 16.0, 3.4, 0], ["pallet", 17.5, 3.4, 0], ["pallet", 19.0, 3.5, 0], ["pallet", 16.4, 7.0, 0], ["pallet", 17.9, 7.1, 0],
          ["pallet", 5.4, 9.6, 0], ["pallet", 6.9, 9.6, 0], ["crates", 5.2, 12.4, 0], ["crates", 15.6, 10.6, 0], ["ammo", 18.4, 10.8, 0], ["ammo", 18.4, 12.6, 0], ["drums", 14.4, 13.0, 0], ["drums", 21.0, 7.4, 0], ["trolley", 9.8, 12.2, 0]],
    loft=[["crates", 3.6], ["crates", 7.0], ["barrels", 11.3], ["ammo", 14.0], ["rack", 17.2], ["crates", 20.4]])
house("Control Tower", 184, 138, 10, 10, 6, 0, style="plaster", make="tower", fh=3.3, run=4.2, wall=[0.80, 0.75, 0.62], band=[0.38, 0.40, 0.38], trim=[0.15, 0.22, 0.22, "paint"], open_hall=True, stone_stairs=True, floor_surface="concrete", floor0="TILE_GREY", floor1=[0.42, 0.40, 0.36, "floortile"], tall=1.0, lit=1.0, blank=0.0, safe=True, face="S",
    roles=[["entry"], ["tower_store"], ["tower_bunk"], ["radio_room"], ["tower_map"], ["cab"]], open=[[0, "E", 1, "door"]])
house("Barracks 1", 96, 92, 26, 8, 1, 0, style="tin", roles=[["barrack"]], veranda=[["S", 2.2]], sign="BARRACKS 1", sign_col=[0.13, 0.15, 0.12], open=[[0, "S", 0, "window"], [0, "S", 1, "door"], [0, "S", 2, "window"], [0, "S", 6, "door"], [0, "N", 0, "window"], [0, "N", 4, "door"], [0, "W", 0, "door"], [0, "E", 1, "door"]])
house("Barracks 2", 96, 76, 26, 8, 1, 0, style="tin", roles=[["barrack"]], veranda=[["N", 2.2]], face="N", sign="BARRACKS 2", sign_col=[0.13, 0.15, 0.12], roof_col=[0.42, 0.32, 0.24, "metal"], open=[[0, "N", 0, "window"], [0, "N", 1, "door"], [0, "N", 2, "window"], [0, "N", 6, "door"], [0, "S", 0, "window"], [0, "S", 3, "door"], [0, "W", 1, "door"], [0, "E", 0, "door"]])
house("Mess", 130, 76, 16, 12, 1, 0, style="plaster", room=130, fh=3.2, roles=[["galley", "messroom"]], veranda=[["N", 2.4]], face="N", sign="MESS", lit=1.0, big_lamp=True, open=[[0, "N", 0, "door"], [0, "N", 3, "wide"], [0, "E", 1, "door"], [0, "W", 2, "door"], [0, "S", 4, "door"]])
house("Wash House", 130, 94, 8, 6, 1, 0, style="tin", roles=[["wash"]], wall=[0.42, 0.50, 0.50, "metal"], floor0="TILE_BLUE", open=[[0, "S", 0, "door"], [0, "N", 0, ""], [0, "E", 0, "door"]])
house("Terminal", 200, 78, 24, 11, 1, 0, style="plaster", room=170, fh=3.6, tall=1.12, roles=[["waiting", "dusty_cafe"]], veranda=[["N", 2.8], ["S", 2.0]], face="N", sign="AIRFIELD", flowers=True, sign_at=0.32, sign_col=[0.16, 0.24, 0.26], lit=1.0, big_lamp=True, trim=[0.16, 0.34, 0.36, "paint"], open=[[0, "N", 0, "window"], [0, "N", 2, "wide"], [0, "N", 5, "wide"], [0, "S", 1, "door"], [0, "S", 0, "window"], [0, "S", 5, "door"], [0, "E", 1, "door"], [0, "W", 1, "door"]])
house("Pump House", 222, 158, 9, 7, 1, 0, style="tin", roles=[["pumps"]], sign="PUMPS", sign_col=[0.44, 0.10, 0.06], open=[[0, "S", 0, "window"], [0, "S", 1, "wide"], [0, "S", 2, "window"], [0, "N", 0, "window"], [0, "N", 1, "door"], [0, "N", 2, "window"], [0, "E", 1, "door"]])
house("Workshop", 256, 172, 16, 12, 1, 0, style="tin", fh=4.2, pitch=0.36, roles=[["works"]], sign="WORKSHOP", sign_col=[0.12, 0.20, 0.24], open=[[0, "S", 1, "gate"], [0, "S", 3, "gate"], [0, "S", 0, "window"], [0, "S", 2, "window"], [0, "N", 0, "window"], [0, "N", 2, "wide"], [0, "W", 1, "door"], [0, "E", 2, "door"]])
house("Ammo Bunker", 254, 204, 12, 8, 1, 1, make="shed", z0=8.4, fh=2.9, wall=[0.53, 0.50, 0.43, "concrete"], trim=[0.30, 0.10, 0.07, "paint"], feel="concrete", inside=[[0.52, 0.50, 0.45, "concrete"]], floor0="BARE", terrace=[0.48, 0.38, 0.26, "dirt"], shutters=False, pots=False, beams=False, lit=1.0, big_lamp=True, room=999, daylight=0.2, back_floor=-1, doors=False, roof_way=1, roles=[["bunker"]], roof_things=["sandbagnest", "crates", "sandbagnest"], sign="AMMUNITION", sign_col=[0.46, 0.10, 0.06], mound=["W"],
    open=[[0, "S", 1, "wide"], [0, "E", 0, "door"], [0, "S", 0, "slit"], [0, "S", 3, "slit"], [0, "N", 0, "slit"], [0, "N", 3, "slit"]])
house("Generator Shed", 238, 138, 7, 6, 1, 0, style="tin", roles=[["generator"]], open=[[0, "S", 0, "door"], [0, "S", 1, "window"], [0, "N", 1, "door"], [0, "N", 0, "window"], [0, "W", 1, "door"]])
house("West Guard House", 86, 175, 6, 5, 1, 0, style="plaster", roles=[["guard"]], open=[[0, "S", 0, "door"], [0, "E", 1, "door"], [0, "N", 0, "window"], [0, "N", 1, "window"], [0, "W", 0, "window"], [0, "W", 1, "window"]])
house("East Guard House", 268, 117, 6, 5, 1, 0, style="plaster", roles=[["guard"]], open=[[0, "S", 0, "door"], [0, "W", 1, "door"], [0, "N", 0, "window"], [0, "N", 1, "window"], [0, "E", 0, "window"], [0, "E", 1, "window"]])
house("Northwest Watchtower", 86, 213, 4.4, 4.4, 2, 0, style="lookout", stairs=["E", "n"], front="W")
house("Southwest Watchtower", 86, 25.6, 4.4, 4.4, 2, 0, style="lookout", stairs=["E", "s"], front="W")
house("Northeast Watchtower", 270.6, 215.6, 4.4, 4.4, 2, 0, style="lookout", stairs=["W", "n"], front="E")
house("Southeast Watchtower", 270, 25.6, 4.4, 4.4, 2, 0, style="lookout", stairs=["W", "s"], front="E")
house("Ranger Post", 13, 88, 12, 7, 1, 0, style="tin", corr=False, wall=[0.46, 0.35, 0.24, "wood"], gable=[0.44, 0.33, 0.23, "wood"], feel="wood", trim=[0.16, 0.30, 0.20, "paint"], roof_col=[0.22, 0.32, 0.24, "metal"], room=50, roles=[["rangers", "rangers_bunk"]], veranda=[["N", 2.4]], face="N", sign="RANGERS", flowers=True, sign_col=[0.14, 0.28, 0.18], floor0=[0.40, 0.31, 0.22, "boards"], open=[[0, "N", 0, "window"], [0, "N", 1, "door"], [0, "N", 2, "window"], [0, "S", 2, "door"], [0, "S", 0, "window"], [0, "E", 0, "door"]])
house("Tracker's Hut", 10, 108, 6.4, 6.4, 1, 0, style="hut", load=[["cot", 0.75, 2.2, 1], ["chest", 4.2, 4.5, 0], ["luggage", 4.2, 1.35, 0]])
house("Cook's Hut", 17, 118.5, 6.4, 6.4, 1, 0, style="hut", wall=[0.62, 0.42, 0.28], band=[0.80, 0.70, 0.54], load=[["jars", 0.8, 2.4, 1], ["worktable", 4.78, 2.15, 3], ["luggage", 1.3, 4.45, 0]])
house("Vet's Hut", 29, 121, 6.4, 6.4, 1, 0, style="hut", wall=[0.76, 0.62, 0.44], load=[["cot", 4.85, 2.2, 3], ["cabinet", 4.2, 4.5, 0], ["hay", 0.75, 2.2, 1]])
P["bund"] = [[218, 171.5, 229, 171.5], [232.5, 171.5, 248, 171.5], [218, 200.5, 237, 200.5], [240.5, 200.5, 248, 200.5], [218, 171.5, 218, 183.5], [218, 187.2, 218, 200.5], [248, 171.5, 248, 183], [248, 186.6, 248, 200.5]]
P["kerbs"] = [[257, 195, 257.22, 204], [262.78, 195, 263, 204], [266, 204, 274, 204.22], [266, 207.78, 274, 208]]
P["tanks"] = [[225, 179], [241, 179], [233, 193]]
P["pipes"] = [
    {"pts": [[225, 175.2, 0.7], [225, 172.6, 0.7], [225, 172.6, 2.7], [225, 165.4, 2.7], [225, 165.4, 1.6]], "r": 0.10},
    {"pts": [[241, 175.2, 0.7], [241, 172.6, 0.7], [241, 172.6, 2.9], [227, 172.6, 2.9], [227, 165.4, 2.9]], "r": 0.10},
    {"pts": [[233, 189.2, 0.7], [233, 187.4, 0.7], [233, 187.4, 3.1], [229.4, 187.4, 3.1], [229.4, 165.4, 3.1]], "r": 0.10, "red": True},
    {"pts": [[222, 161.5, 2.6], [213.2, 161.5, 2.6], [213.2, 161.5, 0.0]], "r": 0.08}]
P["aa"] = [[207, 167, 180], [138, 110.5, 180]]
P["sandbags"] = [[174, 155.8, 0], [168.4, 158.0, -45], [166.4, 163.8, 90], [181.2, 163.4, 90], [179.9, 157.6, 45],
    [109, 163.5, 90], [146, 164.4, 0], [100, 172.6, 0], [200, 171.6, 0], [160, 136, 0], [138, 136, 90], [110, 134, 90],
    [93.4, 108.6, 0], [126, 95, 90], [150, 78, 90], [186, 100, 90], [205, 104.4, 0], [226, 104.4, 0], [214, 186, 90], [240, 168.2, 0], [253, 190, 90],
    [88.6, 163.2, 0], [270.6, 105.2, 0], [264, 103.6, 90], [120, 55.8, 0], [200, 55.8, 0], [180, 40.4, 90], [150, 48, 90], [244, 118.6, 90], [246, 162, 90]]
P["drums"] = [[113, 170.6], [145.6, 178.6], [177.6, 179.2], [214, 174.6], [236.6, 169.4], [251, 177.6], [247.4, 153.6], [126.4, 103.6], [92.4, 72], [207, 109.2], [156, 60]]
P["machine_guns"] = [
    {"at": {"in": "Southwest Watchtower", "floor": 1, "u": 1.35, "v": 2.2}, "look": [-1, 0.45], "in": "Southwest Watchtower", "floor": 1},
    {"at": {"in": "Control Tower", "floor": 5, "u": 5.6, "v": 0.85}, "look": [-0.4, -1], "in": "Control Tower", "floor": 5},
    {"at": {"in": "Hangar 2", "floor": 1, "u": 12.0, "v": 15.75}, "look": [0, -1], "in": "Hangar 2", "floor": 1}]
P["trucks"] = {"west": [[46, 169], [154, 169]], "east": [[284, 111], [240, 111], [193, 157]]}
P["car"] = [[270, 45], [168, 45], [168, 116]]
P["waves"] = {"west": {"from": [94, 168.6], "to": [158, 168]}, "east": {"from": [262, 111], "to": [198, 152]}, "barracks": {"from": [114, 105], "to": [160, 148]}, "runway": {"from": [168, 49], "to": [170, 128]}}
P["route"] = [[31, 104], [43, 103], [54, 102.4], [66, 101.6], [78, 101.2], [84.6, 101], [91.5, 106], [106, 108], [110, 128], [110, 160], [128, 172], [128, 189]]
P["spots"] = {
    "camp": [31, 104], "hole": [84.6, 101], "hangars": [[128, 189], [160, 189], [192, 189]],
    "tower_top": {"in": "Control Tower", "floor": 5, "u": 6.6, "v": 2.4}, "depot": [233, 184.6], "workshop": {"in": "Workshop", "floor": 0, "u": 8.0, "v": 5.0},
    "gate_west": [86, 169], "gate_east": [274, 111], "exit": [289, 113.4], "hold": [174, 162.4], "square": [174, 162.4],
    "crates": [[35.4, 100.4], [93.4, 110.6], [108.4, 175.4], [144, 187], [176, 187], [196.4, 150.4], [215.4, 169.6], [263.4, 189.4]]}
P["groups"] = {"post": ["Northwest Watchtower", "Southwest Watchtower", "West Guard House"], "hangars": ["Hangar 1", "Hangar 2", "Hangar 3"], "barracks": ["Barracks 1", "Barracks 2", "Mess"], "tower": ["Control Tower"], "depot": ["Pump House", "Workshop"]}
P["guards"] = {
    "west": [[90.6, 172.2], [91, 164.8], [88.6, 184.4], [87, 152], [86.6, 128], [88, 110.6], [86.4, 86], [87.4, 54]],
    "hangars": [[124, 184], [133, 183.6], [128, 196.6, 14], [137, 196.6, 14], [160, 185], [169, 186], [160, 196.6, 14], [151, 196.6, 14], [186.6, 189], [191, 184], [192, 196.6, 14], [201, 196.6, 14]],
    "barracks": [[91, 88], [108, 88], [121, 103], [127, 90.4], [140, 92], [152, 86], [147, 100], [106, 71.6]],
    "depot": [[215.6, 180], [230.8, 168.6], [251, 184.8], [233, 184.6], [254, 168], [243.6, 158]],
    "tower": [[190, 145.4, 10], [190.4, 145.6, 16.6], [191, 142.4, 19.9], [189.6, 145.8, 23.2], [191.4, 141, 26.5]],
    "runway": [[112, 50], [134, 45], [190, 49], [216, 51], [242, 44], [168, 66]]}
# mines: 22 between camp and fence, 8 along the runway; nowhere near the footpath to the hole
random.seed(11)
M = []
def lane(x): return 104 + (101 - 104) * (x - 31) / 53.0
while len(M) < 22:
    x = random.uniform(61.5, 79.5); y = random.uniform(68, 138)
    if abs(y - lane(x)) < 3.2 or abs(y - 101.4) < 3.2: continue
    if any(math.hypot(x - a, y - b) < 4.4 for a, b in M): continue
    M.append([round(x, 1), round(y, 1)])
while len(M) < 30:
    x = random.uniform(98, 262); y = random.choice([56.6, 57.6, 58.4, 33.0, 32.2])
    if 156 < x < 180 or abs(x - 120) < 4 or abs(x - 200) < 4 or 120 < x < 137: continue
    if any(math.hypot(x - a, y - b) < 9 for a, b in M[22:]): continue
    M.append([round(x, 1), y])
P["mines"] = M
P["mine_signs"] = [[60.4, 74, 270], [60.2, 88, 262], [60.0, 97.4, 280], [60.4, 114, 270], [60.8, 130, 275], [80.8, 78, 90], [80.8, 120, 90]]
P["edges"] = [[[5, 7], [295, 7], [295, 233], [5, 233], [5, 7]]]
T = P["things"] = []
def t(*e):
    e = list(e)
    if e[0] in ("acacia", "acacia_tall", "dead", "rock", "rocks", "mound"):          # not exactly on the lines of the ground's mesh
        for k in (1, 2):
            if abs(e[k] - round(e[k])) < 0.05: e[k] = round(e[k] + 0.3, 1)
    T.append(e)
# the rangers' camp
for e in [("campfire", 25, 108), ("water_tank", 40, 115.5), ("old_truck", 38.2, 91.5, 160), ("acacia", 42.6, 96.6), ("acacia_tall", 8.6, 100.4), ("acacia", 24, 130), ("acacia", 42, 129), ("bench", 21.4, 99.2), ("crates", 27.6, 93.4), ("sacks", 24.6, 115.6), ("barrels", 12.4, 103.4), ("wood", 27.6, 117.4), ("table", 34.6, 109.6), ("rock", 45.4, 107.4), ("mound", 45.6, 90.4), ("crates_big", 36.2, 100.0, 80), ("drumstack", 33, 87)]: t(*e)
# between river and fence: something to run to, not much
for e in [("mound", 63.4, 106.6), ("rock", 68.8, 96.4), ("mound", 74.4, 108.4), ("acacia", 71, 122), ("rocks", 66.4, 82.6), ("dead", 76.6, 90), ("mound", 77, 72), ("rock", 64, 134), ("acacia_tall", 68, 146), ("rocks", 72, 156)]: t(*e)
# the west gate
for e in [("barrier", 96.6, 166.0, 0), ("barrier", 101.8, 171.8, 0), ("drumstack", 97, 178), ("tyres", 93.6, 160.6), ("crates_big", 95, 186, 20), ("mast", 98, 163)]: t(*e)
# the apron and the pads
for e in [("container_open", 110, 146, 90), ("container_open", 138, 149, 0), ("container", 110.4, 122, 0), ("crates_big", 138, 121.6, 0), ("fuelcart", 105, 133.6, 60), ("fuelcart", 133.2, 160.4, 100), ("fuelcart", 143, 131.6, 20), ("barrier", 117.6, 136, 0), ("barrier", 131.6, 135.4, 0), ("barrier", 146, 136.4, 0), ("barrier", 163.6, 144, 90), ("barrier", 163.4, 128, 90), ("drumstack", 110.6, 113.6), ("crates_big", 107.4, 158.6, 90), ("steps", 118.6, 161.4, 40), ("barrier", 88.6, 137, 90), ("crates", 90.6, 142.4), ("mast", 110, 166.2), ("mast", 178.6, 134), ("mast", 144, 176.8), ("tyres", 141.2, 164.8)]: t(*e)
# round the place to hold
for e in [("crates_big", 170.4, 168.6, 10), ("crates_big", 178.2, 168.6, -12), ("barrier", 163.4, 169.6, 60), ("barrier", 185.0, 160.4, 90), ("barrier", 160.6, 158.2, 90), ("drumstack", 185.2, 155.0), ("container_open", 188.6, 164.2, 90)]: t(*e)
# alleys and the north lane
for e in [("crates", 144.4, 192.4), ("drumstack", 142.4, 197.2), ("tyres", 176.4, 193.4), ("crates_big", 178.2, 202.4, 0), ("container_open", 126, 204.6, 90), ("container", 152, 206.4, 90), ("container_open", 170, 204.2, 90), ("container", 196, 205.6, 90), ("crates_big", 138, 206.4, 30), ("drumstack", 161.6, 203.6), ("wood", 186.4, 204.6), ("tyres", 208.6, 203.6), ("acacia", 104, 214), ("acacia_tall", 146, 217), ("acacia", 188, 216.6), ("mound", 118, 217), ("rock", 205, 217), ("crates_big", 110.6, 196, 90), ("dead", 232, 217)]: t(*e)
# barracks and mess
for e in [("crates_big", 90.4, 102.4, 90), ("bench", 104, 89.0), ("bench", 114, 86.8), ("table", 126.4, 84), ("barrels", 124.4, 72.6), ("crates", 149.4, 90.4), ("sacks", 147.8, 74.6), ("drumstack", 154.6, 72), ("container_open", 153, 96.4, 0), ("wood", 124.6, 79), ("barrier", 142.6, 103.8, 0), ("barrier", 116.4, 104.6, 0), ("tyres", 91, 80), ("acacia", 88.8, 66), ("mast", 126, 88.8), ("crates_big", 141.2, 97.4, 0), ("trough", 126.6, 99.6), ("truck", 104, 64.4)]: t(*e)
# the terminal
for e in [("table", 215, 93.2), ("table", 219.4, 92.6), ("table", 223.4, 93.4), ("bench", 203, 91.0), ("bench", 209.6, 91.2), ("car", 192.6, 78), ("truck", 192.8, 84.4), ("car", 230, 82.6), ("planter", 199.0, 95.2), ("planter", 226.6, 95.4), ("crates_big", 214, 104.6, 0), ("barrier", 194, 104.2, 0), ("container_open", 230.6, 98.6, 0), ("container", 190.4, 92.6, 0), ("acacia", 236.6, 76), ("acacia_tall", 187, 76), ("drumstack", 196, 74.4), ("plane", 214, 63, 118), ("windsock", 187, 62), ("hulk", 128, 61, 96), ("steps", 223, 67.6, 200)]: t(*e)
# along the runway
for e in [("barrier", 144, 40.6, 90), ("barrier", 160, 57.4, 90), ("barrier", 178.4, 62, 90), ("crates_big", 158.2, 88, 90), ("barrier", 178.2, 86, 90), ("drumstack", 156.2, 66.4), ("container", 234, 62, 70), ("crates_big", 226, 38.4, 0), ("barrier", 206, 42, 90), ("barrier", 246, 51, 20), ("tyres", 256, 57), ("mound", 108, 30.6), ("mound", 236, 30), ("rock", 190, 30.8), ("acacia", 146, 27.6), ("acacia_tall", 252.3, 68.4), ("mound", 262, 76), ("rocks", 246, 88), ("acacia", 258, 92), ("rock", 110, 58), ("rock", 184, 70), ("mound", 240, 72)]: t(*e)
# the depot, the workshop, the bunker, the east gate
for e in [("drumstack", 220.4, 169.4), ("fuelcart", 235, 162.4, 80), ("fuelcart", 216, 191, 10), ("container_open", 224, 204.6, 90), ("container", 238, 205.2, 90), ("crates_big", 251.8, 196.6, 90), ("drumstack", 229, 187.6), ("drumstack", 246, 189.4), ("barrier", 214.8, 164.4, 90), ("crates_big", 218.6, 155.4, 0), ("mast", 216, 200.8), ("container_open", 254.6, 160, 0), ("truck", 266, 158.6), ("tyres", 253.6, 180.4), ("tyres", 274, 168), ("drumstack", 274, 176.4), ("crates_big", 266.4, 192.6, 0), ("crates_big", 249.6, 206.4, 90), ("barrier", 255.6, 191, 0), ("car", 270, 189), ("container", 275, 184, 0), ("mast", 266, 164.4),
          ("barrier", 262, 107.4, 0), ("barrier", 256.6, 114.6, 0), ("crates_big", 262.6, 121, 90), ("drumstack", 251.6, 104.8), ("mast", 264.4, 127), ("crates_big", 248.6, 143, 90), ("drumstack", 235.2, 141), ("container_open", 222, 142, 40), ("container", 228.6, 134.6, 40), ("barrier", 231.6, 126.4, 45), ("barrier", 213.4, 148, 45), ("crates_big", 222, 116.4, 0), ("acacia", 256.3, 134.4), ("acacia_tall", 218, 128), ("mound", 268, 140), ("rock", 262, 138), ("mound", 230, 128), ("acacia", 284, 128), ("rocks", 288, 98), ("mound", 286, 140), ("acacia_tall", 286, 82), ("crates", 283.4, 118.4), ("barrier", 283.6, 105.4, 90)]: t(*e)
P["wild"] = 330
P["herds"] = [{"kind": "zebra", "n": 13, "pasture": [120, -190, 170, 90]}, {"kind": "giraffe", "n": 5, "pasture": [40, -170, 220, 90]}, {"kind": "giraffe", "n": 4, "pasture": [120, 300, 160, 90]}, {"kind": "zebra", "n": 9, "pasture": [360, 150, 90, 130]}, {"kind": "giraffe", "n": 3, "pasture": [-190, 40, 90, 120]}]
P["spoken"] = {
    "Hangar 1": "hangar one", "Hangar 2": "hangar two", "Hangar 3": "hangar three", "Control Tower": "control tower", "Barracks 1": "first barracks", "Barracks 2": "second barracks", "Mess": "mess hall", "Wash House": "wash house",
    "Terminal": "old terminal", "Pump House": "pump house", "Workshop": "workshop", "Ammo Bunker": "ammo bunker", "Generator Shed": "generator shed", "West Guard House": "guard house at the west gate", "East Guard House": "guard house at the east gate",
    "Northwest Watchtower": "northwest watchtower", "Southwest Watchtower": "southwest watchtower", "Northeast Watchtower": "northeast watchtower", "Southeast Watchtower": "southeast watchtower",
    "Ranger Post": "ranger post", "Tracker's Hut": "tracker's hut", "Cook's Hut": "cook's hut", "Vet's Hut": "vet's hut"}
P["views"] = {
    "camp": [31, 101, 1.65, 20, 118, 11.5, 76], "camp_east": [33, 106, 1.65, 82, 101, 11, 70], "river": [54.6, 90, 1.65, 54, 130, 9.4, 76], "minefield": [60, 101, 1.65, 90, 103, 11.4, 70], "hole": [78.6, 100.4, 1.65, 88, 102, 11.0, 74],
    "gate_west": [72, 168, 1.65, 100, 170, 12, 72], "bridge": [40, 165, 1.65, 62, 170, 9.6, 72], "barracks": [92, 87.6, 1.65, 118, 90, 11.4, 76], "barrack_in": [98, 96, 1.6, 118, 96, 11.2, 82], "mess_in": [131.4, 85.4, 1.6, 143, 79, 11.0, 84],
    "apron": [106, 138, 1.65, 150, 186, 14, 74], "hangars": [142, 160, 1.65, 164, 184, 14, 80], "hangar1": [128, 182.4, 1.65, 126, 196, 13, 86], "hangar2": [166, 182.6, 1.65, 154, 195, 13, 86], "hangar3": [186, 183, 1.65, 198, 195, 13, 86], "gallery": [119.6, 196.4, 5.65, 136, 184, 11, 84],
    "hold": [174, 165.6, 1.65, 186, 146, 14, 80], "tower": [172, 128, 1.65, 189, 143, 20, 78], "tower_in": [191.6, 146.8, 1.6, 186, 140, 11.5, 86], "radio_room": [192.8, 139.2, 11.5, 186, 147, 20.6, 86], "cab": [192.6, 146.6, 18.2, 180, 132, 25.6, 84], "cab_west": [183.0, 142, 18.2, 120, 168, 11, 78],
    "depot": [214.6, 168, 1.65, 236, 188, 13, 78], "tanks": [233, 184, 1.65, 226, 178, 13, 84], "workshop": [262, 160, 1.65, 263, 180, 12.4, 74], "workshop_in": [258, 174, 1.6, 270, 182, 11.4, 84], "bunker": [260, 192, 1.65, 260, 206, 10, 74], "bunker_in": [263.6, 205.6, 0.05, 256, 211, 9.4, 86],
    "terminal": [196, 104, 1.65, 214, 88, 11.8, 74], "waiting": [201.4, 80, 1.6, 211, 87, 11.2, 84], "cafe": [222.4, 80, 1.6, 213, 87, 11.2, 84], "runway": [106, 45, 1.65, 200, 46, 10, 66], "hulk": [118.6, 60.0, 1.55, 134, 61.6, 11, 78], "plane": [203, 66, 1.65, 216, 62, 11.4, 72], "taxiway": [168, 58, 1.65, 172, 120, 13, 70],
    "lookout": [88.6, 28.2, 6.85, 60, 100, 9, 76], "gate_east": [262, 110, 1.65, 290, 112, 11, 72], "north_lane": [112, 208, 1.65, 180, 206, 12, 72], "south": [180, 30, 1.65, 190, -120, 13, 40], "mountain": [120, 140, 1.65, 300, 270, 30, 60],
    "giraffes": [150, 8.5, 1.65, 150, -130, 12, 26], "bunker_west": [243, 200, 1.65, 256, 208, 11, 74], "aa": [207, 175, 1.65, 206, 160, 11, 76], "old_truck": [30.5, 98.6, 1.65, 39.5, 92, 11.2, 72], "watchtower": [98, 204, 1.65, 88, 216, 13.6, 72], "map_room": [192.6, 139.4, 14.8, 186.4, 146.6, 24.0, 86], "bunk_room": [192.6, 139.4, 8.2, 186.4, 146.6, 17.4, 86], "walkway": [195.0, 137.2, 18.2, 150, 118, 14, 78],
    "post_in": [14, 89, 1.6, 20, 94, 11.0, 86], "hut_in": [32.2, 122.0, 1.6, 33.6, 126, 10.8, 90], "yard": [252, 170, 1.65, 240, 190, 12, 76], "alley": [144, 178, 1.65, 144, 200, 12.4, 76],
    "over": [60, 30, 74, 170, 130, 10, 62, "abs"], "above": [180, 40, 190, 180, 120, 10, 60, "abs"], "from_east": [300, 60, 60, 180, 150, 10, 62, "abs"]}

def dump(v): return json.dumps(v, ensure_ascii=False)
lines = []
for k, v in P.items():
    if k in ("buildings", "areas", "streets", "machine_guns", "herds", "pipes", "tracks"):
        lines.append('  %s: [\n%s\n  ]' % (dump(k), ",\n".join("    " + dump(e) for e in v)))
    elif k in ("styles", "guards", "groups", "waves", "views", "spots", "land"):
        lines.append('  %s: {\n%s\n  }' % (dump(k), ",\n".join("    %s: %s" % (dump(a), dump(b)) for a, b in v.items())))
    elif k == "things":
        rows = [v[i:i + 8] for i in range(0, len(v), 8)]
        lines.append('  "things": [\n%s\n  ]' % ",\n".join("    " + ", ".join(dump(e) for e in r) for r in rows))
    else:
        lines.append("  %s: %s" % (dump(k), dump(v)))
open(OUT, "w").write("{\n" + ",\n".join(lines) + "\n}\n")
json.load(open(OUT)); print("ok", len(M), "mines", len(B), "buildings", len(T), "things")
