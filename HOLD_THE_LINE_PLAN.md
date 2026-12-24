# Jacob's War Front: Hold the Line (the plan for version 1.0)

Planned 2026-12-24. **Status: a plan only. Nothing here is built yet**, and work starts when the owner says so.
The game people can download today is 0.11.0, and it stays on the Releases page.

## The idea

Goat War Front (part 2) is the vehicle game: pushing across the map in tanks, helicopters and jets. This game
becomes the **infantry** game: soldiers take ground on foot and hold it, fight through towns, and are backed up by
the big weapons of a base they set up themselves.

It has to be **fun to play** first. Everything else comes after that.

## Decided by the owner

- Infantry first: holding positions and urban combat, not crossing the whole battlefield.
- From the base: artillery, multiple rocket launchers, drones you launch and control, and other weapons fixed in place.
- Base weapons are powerful but can't win alone. You win by taking out the enemy's base, with soldiers advancing.
- Enemy helicopters attack, and you shoot them down from the base. Radar, and DODGE! warnings.
- A few vehicles stay, with limited driving and big guns. Staying in them isn't the best way to play: you get out and
  take objectives on foot.
- First person, through the soldier's eyes. Every weapon can be aimed and zoomed.
- A story campaign across the world to win a big battle for humanity, against an evil enemy.
- Cutscenes, many of them soldiers being delivered by vehicle, especially at the start of a mission.
- Monster Hunt stays, as defending your base from monsters.
- A battle starts with a blueprint of the base, where you place troops and weapon systems.

## Suggested, still open to change

- **Name:** keep "Jacob's War Front", add the subtitle "Hold the Line".
- **Villain:** a made-up dictator (goats have their own game; no real country, leader or war). Jacob names him. His
  secret lab woke the monsters, which ties Monster Defense into the story. Aliens: a twist near the end, or a sequel.
- **Campaign:** about 8 longer missions, in places Goat War Front's 13 levels don't use. The last is his fortress.
- **The big vehicle battles** leave this game, because Goat War Front still has them.
- The numbers and rules in the sections below.

## How a battle goes

1. **Blueprint:** set up your base.
2. **Ride in:** a short cutscene (truck, boat or helicopter) that a key press skips.
3. **Take key positions** (a building, a crossroads, a bridge) on foot, dig in, and hold them against counterattacks.
4. **Knock out the enemy's radar,** so their artillery can't aim well.
5. **Blow up their base guns** with satchel charges, then **take their headquarters** to win.

Base weapons make every step easier. Only soldiers on foot can take a position or the headquarters.

## The blueprint

- Your base from above, white lines on blue paper. Drag pieces onto it: artillery, rocket launchers, anti-air guns,
  machine guns, radar, a drone pad, sandbags, squads of soldiers.
- **Supply points** limit what you can have: more artillery means fewer soldiers at the gate.
- Big guns go on marked spots. Soldiers and sandbags go almost anywhere, but never where they block the way out.
- Squads get a simple order: guard here, or attack with me.
- **QUICK SETUP** places a good base for you.
- The enemy's blueprint starts blank. Scout drones and soldiers fill it in as they find things.
- Wi-Fi: each player gets a share of the points and places their own pieces.
- Story: new pieces unlock as missions are won. Monster Defense: repair and rebuild between waves.

## Base weapons, drones and radar

- **Artillery, mortars, rocket launchers:** pick a target on the map and fire. Long reloads and limited shells, and a
  red DODGE! circle on the ground before shells land. They need a spotter: a soldier up front or a drone.
- **Anti-air guns:** for helicopters and drones.
- **Scout drone:** marks enemies for the whole team. **Attack drone:** drops grenades or dives into a target. Drones
  can be shot down or jammed.
- **Radar:** warns of helicopters, drones and incoming shells. Without it, your own artillery aims badly.
- Base weapons can be destroyed, and Engineers repair them.

## Vehicles

- One tank and one troop carrier a team, with a wait before a lost one comes back.
- Rubble and barricades keep them out of the tightest streets, and rocket soldiers go after them.
- At an objective the screen says "GET OUT: take it on foot!"

## Modes

- Story campaign, alone or together on Wi-Fi
- Base vs Base, Red against Blue
- Monster Defense
- City Assault

## What the code has now (checked 2026-12-24, v0.11.0)

- **Carries over:** four soldier classes (Heavy Trooper, Rifleman, Scout Sniper, Engineer), satchel charges, towns
  and crumbling buildings, defenders who hold windows and roofs, sandbags as cover, the monsters and their red DODGE!
  circles, the radio voices, killcam, music, coins, and Wi-Fi play.
- **Camera:** on foot it's behind the shoulder, and zooming only moves it closer. First person is new work, with
  hands and weapons modelled for close up.
- **Soldiers** can walk, sprint and jump. There's no crouch, lean or taking cover yet.
- **Buildings** have doors, windows and floors, but no stairs or ladders, so there's no way up from inside.
- **Bots** can hold a post in a window. They don't seek cover, flank, or clear a building room by room.
- **New from scratch:** the blueprint, base weapons, drones, radar, headquarters, story and cutscenes.
- New Wi-Fi messages mean a new `NET_VERSION`: every computer has to update to 1.0.

## Build order (each step can be played before the next one starts)

1. **One town where the soldier feels great:** first person, aiming, crouch and cover, stairs and fighting indoors,
   smarter bots. Jacob plays it, and we fix what isn't fun before going on.
2. **Bases:** artillery, rockets, capturing positions, taking the headquarters. First with a ready-made base, then
   with the blueprint.
3. **Radar, drones,** and helicopters to shoot down.
4. **Monster Defense.**
5. **The story:** missions and cutscenes, made with the game's own models.

## Rules to keep

- It's for kids: every new thing explains itself on the screen, and every important button is easy to reach.
- It works on a Mac trackpad: Q switches the zoomed aim on and off, with nothing to hold down.
- Original only: no other game's names, maps or look. No real countries at war, no real leaders, no suicide vests.
- Computers only (Mac, Windows, Linux). No phones for this game.

## To decide when we start

- The villain's name and look (ask Jacob).
- The subtitle.
- How long setting up the blueprint may take in a Wi-Fi battle.
