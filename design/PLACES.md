# For whoever builds a place (levels 8 to 13)

The mission file of your level is your brief: every `_spot("...")`, `level.spots.get("...")`, `plan.get("...")`, every group
(`_houses`), guard list (`_guards`), wave (`_from`), truck road (`_truck`) and every `level.<function>` it calls must exist. What
follows says what the place looks like. `design/LEVELS.md` has the rules for all levels.

## Every place

**Read first, in this order:** `design/LEVELS.md`; your mission; the header of `scripts/line/place_base.gd`; the how-to at the top of
`scripts/line/site_ground.gd`; `site_props.gd`; `town_rooms.gd config()`; a finished place (`place_airfield*.gd`, `place_avalanche*.gd`,
`place_rooftops*.gd` with their plans in `design/`); `scripts/dev/place_check.gd`; `scripts/line/CONTRACT.md` (sizes, physics layers).

**Make:** `design/<id>.json`, `scripts/line/place_<id>.gd` (+ `place_<id>_*.gd`), `scripts/line/light_<id>.gd`, `scenes/line/<id>_nav.res`.

**What the owner loves:** buildings you can go into (at least 14, with rooms, stairs, windows, roofs), clear ways, a place that takes
your breath away. "The buildings played well and better than goat wars."

**Always there:** spots `drums` (red drums that explode: only through this list; no other red barrels), `crates` (ammo boxes),
`sandbags`; plan `mounts` ([x, y, compass degrees]: machine guns), groups, guards, waves, trucks, car, `map`, `spoken`, `steps`, `views`;
spot `goodbye`: a pretty, flat, open spot of about 12 x 12 m with a view, for the film with the animal.

**`fell(id)`**: things the mission blows up or lets fall: they topple, burst or burn and stay as wrecks. **`open_gate(id)`**: a way opens,
the walking map too. Until then no soldier and no bullet gets through.

**Rules:** no religious buildings or symbols, no real brands or monuments, no people of the place harmed or shown as enemies, no
caged or hurt animals, no bones or skulls, nothing scary. The FAMILY and REALISTIC versions share the place.

**Speed:** about 60 frames a second at Best on an M5 in the biggest fight: under ~2.2 million triangles and ~800 draw calls from
any view, builds in under 4 s on a quiet Mac, the look the same at all three qualities with fewer small things on Low.

**Checks, all of them, until nothing is left:**
1. `godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=<id> --bake`, then without `--bake`: ALL PASS.
2. `scripts/dev/wall_check.gd` (its header says how), `--line-level=N --part=1/3` ... : nobody gets through a wall, under the ground, into
   deep water for good, or into a place with no way out.
3. The test player: `... res://scenes/line.tscn -- --line-auto --line-level=N --profile=test_<id> --probe --no-fx --difficulty=easy
   --kit=rifleman --exit-after=900` (`--line-step=K` starts later) reaches MISSION DONE. If the mission itself has a bug, report the
   exact fix, don't change it.
4. Pictures from the plan's `views`, looked at one by one, until they're good.

**On this Mac:** children play another game on it. Windows only hidden: `open -g -j -n -W --stdout <f> --stderr <f> -a
/Applications/Godot.app --args --path <repo> --resolution 1280x720 ...`, and `RenderingServer.force_draw(false)` before saving a picture.
`nice -n 19`, one Godot at a time, look at `uptime` first (above 60: write or look at pictures instead), each command at most about
9 minutes; macOS has no `timeout`. Stop only processes you started, by id. Scratch files go in the session's scratch folder.

**Code:** only your own files. If something general is missing in `place_base.gd`, `site_*.gd`, `town_*.gd` or `place_check.gd`, add it so
that nothing changes for the other places, and say so. No git commands that change anything. Never touch `/Applications` or
other games' folders. No `class_name`; `var x := <Variant>` doesn't parse, give the type; freed objects: `if not is_instance_valid(x)`.

**Report:** every spot, the numbers of the checks, how far the test player got, build time, triangles, what isn't right yet, fixes the
mission needs, the full paths of the 6 best pictures.

### Learnt on 2026-12-25 (read this too)
- Work on several cores only through `scripts/crew.gd` (`Crew.start`, `Crew.all`), never `WorkerThreadPool.add_group_task`: its header says why.
- Every wave start and every truck stop needs 4 m of ground around it with a way to the middle: whoever appears behind the edge of the map stands
  there for ever. Parked vehicles (`ammo_trucks`) aren't on the walking map: leave 3 m free on both sides, no drum or wall right beside them.
- Where you start again and where a place is held there must be cover on every side, a few steps away. On bad-weather levels people see 30 m.
- Ground bodies are named by what they are: "sand", "snow", "gravel", "mud", "scrub" take boot prints; "stone", "concrete", "wood", "metal" don't.
  A sandy path drawn on "grass" gets none.
- The plan may say `"wet": 0..1` (puddles, wet stone; about 0.3 after rain) and `"wind": [x, y, 0..1]` (gusts in cloth, leaves, awnings);
  `Geo.hanging()` makes washing, flags and cloth that swing. Everything else of `Kit.CLOTH` outdoors only stirs by 2 cm, in one piece. `details.gd` puts posters, stains, leaves, tyre marks and chalk about by itself:
  leave it some plain walls. No arrows of any kind that don't show the real way: a child follows them.
- A vehicle people ride in must leave the view free. The rope: whoever waits hangs on (`set_physics_process(false)`).
- Test runs: sound off (`--audio-driver Dummy` for windows), at most 2 headless copies and 1 hidden window at a time, nice 15; look at `uptime` first.
  zsh adds 5 to `nice` for everything started with `&` (nice 15 becomes 20, which gets no time at all): put `unsetopt BG_NICE` first.
  A headless whole mission on each difficulty finds more than any picture. Report fixes for general files instead of making them.

## Level 8, The Big Dig (`bigdig`, 280 x 260 m, Chile's Atacama desert, 18:50, red evening sun)

An open pit like a giant's staircase: five terraces going down, 9 m each, walls striped in rust, violet, turquoise and gold, long
blue shadows, dust in the last sun. Mission: `mission_bigdig.gd`.
- **rails**: the way of a little mine train from the rim round a bend and over a trestle bridge to **station** on the top terrace
  (110 m or more, gentle curves; lay the track). **llama**: a yard with a stone hut near the station. **ramp**: where the haul road
  goes down.
- **Top terrace:** miners' village: canteen, bunk houses, wash house, workshop, water tower (group `top`).
- **The crusher** (group `crusher`): a tall building over two terraces with conveyor belts leading in and out; spots `crusher`: 3 motors
  inside, on different floors. `fell("crusher0".."2")`.
- **lift**: an open platform of about 30 x 26 m on the middle terrace, with a huge mine lift; seen from above and below; waves `above`,
  `below`, truck road `ramp`. `lift(down: bool)` moves the lift's cage.
- **bottom**: the pit's floor: **store**: the explosives store (a bunker, 1 spot at its door), and beside it **digger**: a giant bucket-wheel
  digger, 45 m long and 24 m high, that you can climb (2 spots at its feet). `fell("store0")`, `fell("digger0")`, `fell("digger1")`: a foot
  buckles; `topple()`: the whole thing goes down slowly and stays there.
- **The office**: rooms hung on the pit wall, 4 floors with outside stairs: **safe**, **safe_look**, and a terrace for a helicopter: **exit**.

## Level 9, Container Port (`port`, 280 x 220 m, Sydney, 13:15, clear and windy)

Blue water, gulls, ten thousand coloured boxes, a very big bridge in the distance (made up). Mission: `mission_port.gd`.
- **water**: the patrol boat's way in from the south edge (8 to 14 points) past tugs and buoys to **pier**; guards and group `water`.
- **The maze**: containers in stacks up to 5 high, in rows with alleys, dead ends, ways through open containers (some are offices,
  workshops, a kitchen: furnished), ladders and planks along the tops (group `maze`). **pouch**: a corner with grass and a tree.
- **crane0**, **crane1**: the cabins of two giant quay cranes, reached by stairs inside a leg (28 m up, with landings; railings high enough);
  **drop0**, **drop1**: what they let fall lands there. `fell("crane0"/"crane1")`: a container drops onto parked trucks and bursts.
- **quay**: an open place of 34 x 28 m between the ship and the boxes; waves `maze`, `ship`; truck road `gate`.
- **tanks**: 3 big fuel tanks behind sheds, 25 m apart (group `tanks`); `fell("tank0".."2")`.
- **The ship**: 110 m long, moored: **gangway**, cargo deck, 5-floor deckhouse with stairs, cabins, mess, engine control, bridge (group
  `ship`), the Admiral's cabin: **safe**, **safe_look**; **exit** on the quay. **hold0..2**: places on deck where things explode at the end.

## Level 10, Monsoon Bridge (`bridge`, 260 x 200 m, a river town in Thailand, 16:00, heavy rain)

Green rice terraces with water in them, wooden houses with lamps in the windows, mist on the hills, a brown river in flood. Mission:
`mission_bridge.gd`.
- **road**: the patrol car's way through the rice fields (10 points, 150 m) to the bridge; guards `road`.
- **village**: 12 or more wooden houses on stilts with porches, a market with tin roofs, a boat shed, a school; **stable**: an elephant's
  shelter (door 3.4 m wide and high). No temples.
- **The bridge**: wood on stone pillars, 62 m long, 7 m wide, 8 m over the water, trucks can drive on it. **west**, **east**: the two ends, open
  places of about 30 x 26 m. **piers**: 3 spots on the bridge beside its pillars. `fell("bridge")`: it breaks and falls piece by piece into the
  river, over about 3 s, with whatever stands on it.
- `builds` in the plan: 12 places round the west end: [x, y, degrees, "bags" / "gun" / "wire"]; `build_piece(kind, pos, yaw)` puts a real sandbag
  wall or barbed wire there (with a body, covers and posts; "gun" gets a small ring of bags).
- **safe_end**: a hill above the river on the west side with a view of the whole bridge.
- Waves `fields`, `west`, `ford`, `east`; truck roads `west`, `east`, `column` (from the east over the bridge), car.

## Level 11, The Iron Train (`train`, 320 x 180 m, Japan's snowy mountains, 07:45)

Two places in one plan. Mission: `mission_train.gd`.
- **The village** (west 180 m): **sledge**: a run down a snowy forest road (12 points, 160 m) to **village**; 14 or more wooden houses with deep snowy
  roofs, an inn with a steaming hot spring (**spring**), shops with cloth signs (no real words), paper lamps; **station**: a small railway
  station with waiting room and office (group `station`), **signal**: the lever upstairs in the signal box, **platform**: about 34 x 12 m, waves
  `village`, `forest`, `tunnel`; **board**. `train_in()`: an armoured train rolls in and stops (a tween of 6 s).
- **The train** (east strip, no way there on foot; fighters get there with the mission): 9 wagons and an engine on a straight track, 3.0 m
  wide and 2.7 m high inside, each different: guards' wagon, kitchen, sleeping berths, a flat wagon with guns, ammunition, radio,
  a lounge, the Admiral's own (**command**, **map**, **desk**), the engine (**engine**, **brake**). Doors in the ends, ladders to the roofs, a walkable
  roof with a rail on both sides; bridges between wagons. **last**: where you start; **wagons**: a point inside each, last one first;
  **locks**: {"lock0": point, "lock1": point}: two locked doors, `open_gate("lock0")`; the way over the roof is always open. **couplings**: 2;
  **pickup**: on the flat roof of the fourth wagon from the front. Guards `wagon0`.., `command`, `engine`.
- `on_train(p) -> bool`: still on it (or above it)? `roll(v)`: the world goes by at v metres a second: snow, sleepers, poles, trees, tunnels
  mouths, mountains further away slower; 0 = it slows down in 4 s and stands **on a high bridge** over a gorge. `fell("train")`: the bridge
  breaks and the wagons go down one after the other.

## Level 12, Lights Out (`lightsout`, 240 x 240 m, Svalbard, the long night)

Blue-black snow, green northern lights, searchlights, warm windows. Dark but never frightening. Mission: `mission_lightsout.gd`. Night
vision and thermal: `scripts/line/night.gd` (test the place with `--night=1` and `2`).
- **hatch**: a submarine's tower through the ice. **den**: a snow hollow. **fence**: a gap in it. Groups and guards `outside`.
- **The base** (group `base`): 12 or more buildings: barracks, garage, weather station, radio, greenhouse, mess, on stilts, joined by
  covered corridors; **generators**: 3; `lights_off(i)`: every lamp, window and searchlight of the i-th third goes out.
- **The lab** (**lab_door**, group and guards `lab`): 10 or more rooms on two floors round a hall with a huge glass water tank (**tank**; a hall of
  24 x 20 m, 9 m high): clean, bright equipment, big aquariums with fish and seals that are fine. No cages, no cruelty.
- **creature_way**: 8 to 12 points from the tank through two walls and over the ice to **ice**, a round hole in it (the way is 6 m wide and 5 m
  high everywhere); `creature_walls`: how many metres along the way each wall is; `fell("wall0"/"wall1")`: a hole of 6 x 5 m, opens the walking
  map too; `fell("tank")`: the glass bursts, water runs out. Guards `way`. Waves `base`, `hangar`.

## Level 13, The Fortress (`fortress`, 320 x 280 m, Scorn's volcano island, 04:30, night turning to dawn)

Black rock, red lava far below (never in reach), a fortress of dark concrete and steel in three rings up the mountain, the sea all
round, a pink sky growing. Mission: `mission_fortress.gd`: read all of it, the end above all.
- **beach** (south), boats of everybody who came to help. Spots `lotus`, `duchess`, `bruno`, `carmen`, `matilda`, `snowball`, `barnaby`: where those animals
  wait. **bananas**.
- **Ring 1:** `weak` with 2 places (ring 0) as in `place_gorilla.gd` (`crack`, `break_wall`). **ring2**: a wide terrace with plan `aa` (2 guns). **gate2**: a gate
  that is flattened (`open_gate("gate2")`), on a road an elephant can walk. **ring3**. **gate3**: a steel gate that slides open
  (`open_gate("gate3")`). Groups and guards `ring1`, `ring2`, `ring3`: 14 or more buildings altogether: bunkers, barracks, armoury, garage, power house.
- **The keep** (group, guards `keep`): 5 floors, a grand stair, **scorn**: his control room: a long desk, a wall of screens, a window over the sea.
- **pad**: the landing pad on the top terrace, 40 x 34 m, sandbags, mounts, crates; **stairs**, waves `stairs`, `west`, `east`; **pickup** in its middle.
- **horde_ways**: 5 roads or ramps up the mountain, each 120 m or more and 7 m wide, that end at the pad's edge from different sides (lists of
  points; hundreds of soldiers run there, and bombs fall on them). **cams**: 10 camera places with the best view of each road (0 to 4),
  and number 9 of the pad with the sea behind it.
