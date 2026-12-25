# Hold the Line: how levels 2 to 13 are built

For whoever builds a level (a person or a helper). The story, the places and the animals are in `HOLD_THE_LINE_STORY.md`,
the owner's rules in `HOLD_THE_LINE_PLAN.md`, how the code fits together in `scripts/line/CONTRACT.md`. Level 1 (Harbour
at Dawn) is the example: the owner played it and said "level 1 was great".

## What the owner likes, so every level has it

1. **Buildings you can go into.** "The buildings played well and better than goat wars." Houses, halls, sheds, caves,
   containers: rooms, doors, windows, stairs, roofs. At least 15 places to go into wherever the setting allows it.
2. **Clear orders.** `mission.tasks` is always a list to tick off, `hud.banner()` says what's done and what's next, and
   everything you can do something with has a named marker (`game.uses` with `mark` and `job`). Never a moment where
   somebody asks "what now?".
3. **A squad you direct** (X), a knife (V) and guards you can sneak up on, a map (M) that shows all of it.
4. **Lots of enemies, in waves and in trucks,** armoured ones among them. Head shots count most.
5. **Things to blow up,** and wrecks that keep burning.
6. **Ammo, grenades and armour to find,** and supply drops.
7. **Riding and shooting** wherever it fits: a small helicopter, a river patrol boat, a four-man car (`carrier.gd`; places
   need room for it: a landing spot of about 12 x 12 m, a river 14 m wide, a road 5 m wide).
8. **Each level adds one new thing** and has its own weather, light, colours and animal.

## The rules

- Original only: no other game's places, names or looks; no real brands; no religious buildings or symbols; no real
  leader, army or war. The enemy is always Scorn's masked army. The people who live there help you and are never hurt.
- Animals always get out alive; the trigger stays locked until they're clear.
- **Every level is made in two versions, FAMILY and REALISTIC** (`Settings.blood` off / on, `scripts/line/version.gd`). FAMILY:
  no blood, nobody lies about (they sit down and vanish in a puff of dust), no blade, softer words, nothing scary (the thing
  in level 12's lab is a big, shy, funny animal there). Never in either: torture, suicide attacks, hurt animals.
- Works on a Mac trackpad: nothing that has to be held except E and running.
- Smooth: about 60 frames a second in the biggest fight on this Mac at Best. One material for everything solid
  (`town_kit.gd`), meshes joined per house and per square, far things fade out.
- About 15 to 20 minutes for a person. Three to seven steps, a checkpoint at each.

## The levels

| # | id | Size (m) | Going in | The middle | The end | New in this level |
|---|---|---|---|---|---|---|
| 1 | harbour | 260 x 232 | boats to the beach | hold the square | the fort: guns, radar, safe | (the basics) |
| 2 | rooftops | 220 x 200 | a rooftop, by helicopter | street by street down a steep hill, over roofs and planks; hold a tram stop | the customs hall on the river: safe | **roof routes**, sliding down a wire; a **pigeon** marks everybody for a while |
| 3 | avalanche | 260 x 260 | a cable car | chalets, then the station's tunnels | the radar dish; run from the avalanche in a cable car | **snowfall and fog**, ice underfoot; a **Saint Bernard** finds and helps up the wounded |
| 4 | airfield | 300 x 240 | a truck through the fence | hangars, barracks, the tower | helicopters on the ground, one in the air | **helicopters** to shoot down with a fixed gun; a **giant rat** shows mines |
| 5 | gorilla | 300 x 240 | a river boat in the morning mist | the troop: make friends with a banana, then camps and trucks together | the fortress: three walls the gorillas break, the keep, the Marshal | **a troop that fights beside you**: bananas, F sends them at what you look at, walls that break |
| 6 | canyon | 300 x 220 | on foot down a gorge | rooms cut into the cliffs on three floors | the drone hangar | **drones**, a **sandstorm**; a **camel** carries the big charge |
| 7 | jungle | 260 x 240 | a river boat | stilt village, camp, tunnels under it | bulldozers and the fuel store | **traps and tunnels**, sound more than sight; a **sloth** as spy |
| 8 | bigdig | 280 x 260 | a mine train | terraces down a giant pit, crusher, workshops | explosives store, the great digger | **height**: always shooting up or down; a **llama** distracts guards |
| 9 | port | 280 x 220 | a boat to the pier | a maze of containers, cranes to climb | the ship's bridge: safe; fuel tanks | **climbing cranes**, containers that fall; a **kangaroo**, fast charges |
| 10 | bridge | 260 x 200 | a truck in the rain | hold both ends of a bridge, wave after wave | blow it up at the last moment | **holding for long**, the blueprint: you place sandbags and guns; an **elephant** clears wrecks |
| 11 | train | 320 x 160 | skis or a snow sledge | village and station; then the train itself, wagon by wagon | stop it on the bridge | **fighting inside a moving train**; a **snow monkey** steals the keys |
| 12 | lightsout | 240 x 240 | a submarine's hatch in the ice | cut the generators, then the lab in the dark | the lab; something gets loose | **night vision and thermal** (N); a **polar bear** |
| 13 | fortress | 320 x 280 | everybody lands | three gates, each with somebody you helped; Scorn taken alive, in zip ties | hold the landing pad: overrun by hundreds, saved by air support, out by helicopter with Scorn | everything, and hundreds of enemies at once |

## Level 5, Gorilla Country (the owner's own idea)

The troop: **Tumbo** the silverback (his name means "belly"), **Mama Safi** and **Knuckles** (grown-ups), **Pepper** and **Moto**
(young, wild), and **Biscuit**, a baby who rides on Mama Safi's back and steals hats. Nothing can hurt them: bullets go into
the leaves, and Scorn's soldiers run when they come. They never use a gun and nobody is bitten.

1. **Up the river.** The patrol boat in the mist, you shoot from it (`carrier.gd` boat): two lookout towers on stilts, a
   pontoon with drums. Land at a broken jetty. Far away somebody drums on their chest.
2. **The troop.** A path of flattened leaves, nests, half-eaten fruit, then a clearing. Six gorillas; Tumbo stands up, beats
   his chest and runs at you, and stops two metres away. The screen: **"Don't shoot. Put your gun down and stand still."** (Your
   gun goes down by itself.) Then **E: give him a banana**: it's in your hand, he looks at it, sniffs, takes it, peels it
   (properly) and eats it. The others come. Everybody in the squad holds one out. Biscuit takes the medic's hat.
   **"You have a troop."** (Shooting near them before that: they go back into the leaves; come back slowly.)
3. **Practice.** A snare camp with a truck and ten soldiers on the way. **F: Tumbo's troop goes wild on what you look at**
   (a soldier, a truck, a wall, a tower). They thunder in on their knuckles, throw soldiers into the bushes (FAMILY: a puff of
   dust and leaves), turn the truck over, shake a sniper out of his tree house, throw barrels. After that they come back and
   need a banana or 20 seconds of rest. Bunches of bananas hang on trees all over the map (`finds.gd`), 6 in your pack.
4. **The fortress.** Old stone and thick palisades round a hill, three rings. Every wall has a weak place with a gold mark:
   look at it, F, and Tumbo charges: three hits, cracks, dust, and the wall comes down (`town` blasts; a hole you walk
   through). Two ways through each ring, so you choose. Machine guns on the wall: the troop throws logs at them.
5. **The courtyard.** Hold it for three waves, with six gorillas. Trucks come through the gate and get turned over.
6. **The keep.** Up the stairs, the safe, and the Marshal, hiding in a cupboard, because Tumbo is sitting in his chair,
   wearing his hat. Down to the boats; the troop stands on the broken wall and drums.

**New code:** `troop.gd` (the gorillas: follow you, charge, throw, break, rest, eat), `scripts/battle/models_animal_gorilla.gd`,
walls that break in `place_gorilla.gd`, bananas in `finds.gd` and in your hand (`view_extras.gd`).

## Level 7, Sloth Border: Flash and the giant sloth slap (the owner's idea)

2026-12-25: "the sloths can be somewhat cartoonish, so you can bribe them with like the leaves, and in addition to putting
charges, they can also get into places, but they can take people out with a kind of giant sloth slap. So they slap soldiers
till they're like unconscious... It's pretty funny." `sloth.gd` (what he does), kind "flash" (the model).

- **Leaves** are to Flash what bananas are to the gorillas: 5 in your pack, more on the trees. One leaf, one job.
- **F on a soldier:** Flash is suddenly behind him (nobody ever sees a sloth move), tiptoes the last two metres, lifts one arm
  in ridiculous slow motion while the hand grows enormous, and SLAP: the soldier spins away, stars round his head. FAMILY: he
  sits there dizzy and vanishes in a puff. REALISTIC: out cold on the ground.
- **F on a bulldozer or the fuel:** he carries the charge there and pats it; B sets it off once he's clear.
- **F with nothing in sight:** he goes up to the canopy and marks everybody (as before).

## Goodbye to the animals (the owner's idea)

2026-12-25: "where there is animal allies, there could be like a cool cutscene when the level is complete of the soldiers or fire
team saying goodbye to the animal, and you get some nice scenes of the animal with the fire team." `farewell.gd`: four
pictures, about twenty seconds, before the wall map; every animal has its own row in `WHO` (lines, medal, what it does). A
place can name the spot (`spots.goodbye`), otherwise it finds an open one near where the mission ended.

## How the code is split

| File | What it does | Who changes it |
|---|---|---|
| `levels.gd` | The list: id, name, plan, place, mission, light, what the start screen says | whoever adds a level, one row |
| `place_base.gd` | Turns a plan into nodes: houses, props, bodies, glass, the walking map, posts, covers, blasts | the main session |
| `level.gd` (harbour), `place_<id>.gd` | The ground, the edges and the special things of one place | the level's builder |
| `mission_base.gd` | Everything missions share: putting enemies down, waves, trucks, uses, tasks, checkpoints, supply drops, the ride, the end | the main session |
| `mission_<id>.gd` | The steps of one level | the level's builder |
| `light_<id>.gd` | Sun, sky, fog, weather of one place | the level's builder |
| `design/<id>.json` | The plan: ground heights, streets, buildings, props, truck roads, steps | the level's builder |
| `scenes/line/<id>_nav.res` | The walking map (baked by the level's check) | made by the check |

A level is finished when: its check passes (every room and roof can be walked to, 50 walkers don't get stuck), the test
player finishes it on Easy, Normal and Hard without script errors, its pictures have been looked at, and the start screen
offers it.


**Before the owner tests a level** (2026-12-25: "Make sure you do that again. Maybe a final security check once the repo's live, and
anything else with appearance, sound, making sure the maps don't trap players in buildings or walking through walls or
anything like that"):

1. `place_check` (walkers, doors, roads, posts) and `scripts/dev/wall_check.gd`: somebody who runs, jumps and leans against
   every wall of every room, like a child would. Nobody ends up inside or behind a wall, below the ground, or in a place
   with no way out.
2. Whole missions on Easy, Normal and Hard, no script errors; both versions (FAMILY and REALISTIC).
3. Pictures of every step looked at; frames a second in the biggest fight.
4. Sound: levels measured (`tools/sound_levels.py`), every line heard by the test to be spoken, nothing drowned out.
5. The keys (`line_hands.gd`) and the exported app itself, not only the editor.

**Before it goes live** (only when the owner says so): a security check of the whole repo and its history (names, addresses,
keys, saves, file paths inside pictures and the apps), of what the game sends over Wi-Fi, and of the downloads themselves.
