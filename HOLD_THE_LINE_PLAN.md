# Jacob's War Front: Hold the Line (the plan for version 1.0)

Planned 2026-12-24. **Status 2026-12-25: step 1 (the first town, single player) is built on the branch
`hold-the-line`. The owner played it: "the game feels amazing and is different than goat front just what i wanted",
"level 1 was great".** Steps 2 to 5 aren't started; only level 1 exists.
The game people can download today is 0.11.0, and it stays on the Releases page.

## The idea

Goat War Front (part 2) is the vehicle game: pushing across the map in tanks, helicopters and jets. This game
becomes the **infantry** game: soldiers take ground on foot and hold it, fight through towns, and are backed up by
the big weapons of a base they set up themselves.

It has to be **fun to play** first. Everything else comes after that.

## It must not feel like Goat War Front

The owner, 2026-12-24: "goat front is good but this should not be the same feel as it. i like the plan we made".
Both games grew from the same code, so check every step against this table (the owner's rule, our way of doing it):

| | Goat War Front | Hold the Line |
|---|---|---|
| **You are** | In a vehicle, or seen from behind | A soldier, seen through your own eyes |
| **Space** | Wide open country, long distances | Streets, rooms, stairs, trenches; most fights within 100 m |
| **Rhythm** | Keep pushing, sector after sector | Set up, sneak or strike, dig in, hold on, strike back |
| **Your route** | One line of sectors to their HQ | Radar, guns and headquarters in the order you choose |
| **Before the fight** | Pick a vehicle and go | Plan your base on the blueprint |
| **Tone** | Funny: goats, bleats, green glow | A serious adventure with heroes; tense, still fine for kids |
| **Screen** | Big panels, markers and vehicle gauges | Clean: a compass, your squad, your ammo; help pops up when needed |
| **Look and sound** | Bright and cartoon-evil | Moody weather and light, night, close gunfire echoing between walls, its own music and menu |

Not in this game: goats, statues, evolution bars, hostage pens, or Goat War's menus, missions and level places (only the
Amazon is in both: the owner asked for it, with a completely different mission).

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
- The campaign has **13 levels** in very different places (12 at first; the owner added the gorillas on 2026-12-25).
- Maybe one level at night, with green night vision (light amplifying) and thermal, and a switch between the two.
- Lots of enemy infantry to hit, and lots of things to blow up.
- **Real radio communication, with real voices and sounds:** teammates say where the enemy is coming from and who is
  shooting. It has to be authentic, not "just kind of random sounds".
- **The villain is a mastermind behind several dictators** (South America, Europe, Middle East, Africa, East Asia), so
  it makes sense that the fight is everywhere. The intel slowly points to him. Beating a base ends in a big intel
  capture.
- **Squad:** random call signs with numbers ("Smokey-211", "Death Stalker 55"). Players can always choose their own
  call sign; otherwise they're Player 1, 2, 3, 4.
- **Two versions, FAMILY and REALISTIC** (2026-12-25: "2 versions. It gives us different audiences. That can be like a pop-up
  that's selected at the beginning. And also like during gameplay when you hit escape"). REALISTIC keeps the blood and the
  knife; FAMILY has neither. Built: a question when the game opens, and two buttons in the Esc menu.
- A level on a jungle border in the Amazon where you also help the sloths. **An animal for each place** (sloth,
  kangaroo, camel, polar bear...) that gets intel and delivers bombs as a saboteur.
- **Animals always get out alive:** they drop the bomb and leave, and the trigger stays locked until they're clear.
- The "Blood" switch became the two versions and a line about it on the download page, because the game is public
  and other parents may want it off.

### Asked for while playing level 1 (2026-12-25)

Built the same day:

- **M: a big map, M again: small, always on the screen.** You, your squad, where to go and the way there, ammo, and only
  the enemies somebody of yours can see.
- **H: every button and what it does, on the screen;** the same list in the pause menu (Esc).
- **G throws grenades** (F sends the animal).
- **X: directing a four-man fire team** in two pairs, Alpha (gunner + sniper) and Bravo (engineer + medic): point at a
  window, a wall or a spot on the big map, and they take places there.
- **The radar and the guns in the fort are marked,** with a gold bomb pack blinking where the real one goes.
- **V: a knife.** Quiet from behind; two stabs in a fight. The squad waits for your first shot, so sneaking works.
- **More enemies, and trucks that bring them.** Hit the truck before they jump out.
- **Destroyed vehicles stay and keep burning.**
- **A real background for the start screen:** pictures of the game itself.
- **Armour, and a head shot always does the most damage.** You wear plates that take most of a hit until they're used up.
  A new enemy, the armoured soldier, shrugs off body shots: aim for the head.
- **Objectives that stay clear:** a list to tick off, a big message when something is done and what's next, named markers.
  ("The objectives didn't seem to stay on the screen inside the fort. I blew up the guns, it's not clear.") Every level
  uses these.
- **Ammo, grenades and armour to find all over the map,** some dropped by enemies, and supply crates by parachute.

**What works best, in the owner's words:** "the buildings played well and better than goat wars". So every level that can
have houses, halls or rooms to fight through gets them, and all of them can be walked into.

**Riding and shooting** (the owner, seeing the helicopter over the city: "with these little bird helicopters flying around
with infantry, shooting is also a tactic. You can go around cities, shoot people, land on objectives, get back in, fly,
shoot more. Same thing with river patrol boats and gunboats. Also patrol on a 4-man vehicle. Those are all cool touches
and unique feels to levels."): you and the squad sit on it and shoot in every direction, somebody else drives, E gets you
off and on again (`carrier.gd`). Helicopter in Rooftops, river patrol boat in the jungle, four-man car in the canyon and
out of the airfield, all of them in the finale.

**Soldiers less blocky** (the owner): new soldier models with rounder shapes, faces, folds and gear.

**All 12 levels can be built now** (the owner, 2026-12-25: "you can go ahead with all 12 levels"), and the guns, hands,
shells and muzzle flash get finer detail.

**Built on 2026-12-25: the team room,** with everything below. Medals instead of money: up to four a level.

- **A team room / store / garage between missions,** where what you earn buys better ways to find the enemy:
  - **Heartbeat sensor:** a small screen on your arm; it beeps and puts a dot on the map for anybody within about 20 m,
    also behind walls. It can't say who they are, and it runs on a battery.
  - **The drone guy:** a sixth man who isn't in the fight. Call him, and his scout drone circles for a while and marks
    enemies on the map and over the radio. Later in the campaign he gets better drones. They can be shot down.
  - Both only add to what the map already does (`map.gd` `seen`), so they fit without changing it.

## Suggested, still open to change

- **Name:** keep "Jacob's War Front", add the subtitle "Hold the Line".
- **Villain:** Magnus Scorn and his network, the Black Meridian. The five dictators are made up and rule made-up
  countries. His secret lab makes the monsters, which ties Monster Defense into the story. Aliens: maybe a sequel.
- **The story, the 12 levels, the animals, mission 1 and the radio calls:** `HOLD_THE_LINE_STORY.md`.
- **The big vehicle battles** leave this game, because Goat War Front still has them.
- The numbers and rules in the sections below.

## How a battle goes

1. **Blueprint:** set up your base.
2. **Ride in:** a short cutscene (truck, boat or helicopter) that a key press skips.
3. **Take key positions** (a building, a crossroads, a bridge) on foot, dig in, and hold them against counterattacks.
4. **Knock out the enemy's radar,** so their artillery can't aim well.
5. **Blow up their base guns** with satchel charges, then **take their headquarters** to win.

Base weapons make every step easier. Only soldiers on foot can take a position or the headquarters.

## The 13 levels

They're in `HOLD_THE_LINE_STORY.md`, with the mission, the weather, the big explosion and the animal for each. Each level
adds one new thing, so kids learn a step at a time.

## Night vision and thermal (level 12, and the start of level 13)

One key (N is free) steps through: your own eyes, green night vision, thermal. Each is better at something:

| | Good for | Not good for |
|---|---|---|
| **Green night vision** | The ground, walls, doors and signs; seeing where to go. Friends carry a blinking light that only shows here | Explosions and searchlights flare it white for a moment; smoke blocks it |
| **Thermal** | People and engines glow white, even through smoke and bushes | The ground and doors are hard to make out; it can't see through window glass; it shows heat, not whose side someone is on |

- FRIEND / ENEMY labels work in both, so nobody has to guess.
- Blow up the generators and the base's lights go out: enemies see badly and use torches, and you see fine.
- The screen says when to switch: "Smoke! Press N for thermal."

## Enemies

- Many more soldiers than now, arriving in waves. Aim for 100 or more in a mission and about 40 on the map at once
  (to be tested: every computer has to stay smooth, the slower PCs too).
- Easy to tell apart by shape: riflemen, machine gunners, snipers, rocket soldiers, shield carriers (get round the
  side), drone pilots, and officers who call in reinforcements until you stop them.
- They bleed when they're hit, and big explosions blow people apart. Wounded teammates bleed and call for help, and
  losing one is noticed on the radio: war costs something here.
- Civilians are never targets and never hurt. They hide indoors or help you.
- An idea: Scorn's robot soldiers join his masked troops in the later levels.

## The radio and the sounds

**Every call tells you something true and useful:** who's talking, what they see, where, and how far.

- "Viper: contact north! Four soldiers by the bakery, 80 meters!"
- "Sniper, water tower! Stay off the main street!"
- "Rook is hit, by the fountain! It's coming from the second floor!"
- "They're going around us on the left!"
- "Shells incoming! Get inside!"

How it works (suggested):

- Calls come only from what's really happening, checked again just before the voice speaks, so nobody reports an enemy
  who's already gone.
- Every building and street has a name, so a call can say "the bakery" instead of "ahead of you".
- **You see it too:** the compass flashes in that direction and a marker shows for a few seconds. The words are on
  screen as well.
- **Being shot at:** a teammate names the shooter and the place ("Machine gun, hotel, top floor!").
- **Different people:** headquarters, your squad leader, the spotter, the drone pilot and the artillery crew each have
  their own voice and way of talking. HQ sums up the battle now and then.
- **You can answer:** one key opens quick calls such as "Help me here!", "Attack with me!" and "Artillery on my mark!".
  The squad answers and does it.
- The computer's own voices speak, as in 0.11.0, now with radio static and clicks around them. The old made-up-words
  voice isn't used in this game. A computer without English voices shows the words and plays the clicks.

**Real sounds:** 0.11.0 makes every sound in code. Real recordings of gunfire, footsteps, explosions and radio static
would sound more authentic. Only public-domain ones, listed in a credits file, the way Goat War Front did its goats.
The owner approved the list (`SOUND_LIST.md`) on 2026-12-24;
the cut sounds are in `sounds/`. Godot skips that folder until `sounds/.gdignore` is deleted, so 0.11 builds don't change.

## Things to blow up

- Fuel drums, fuel tanks, gas bottles, ammo stores, fuel trucks, parked vehicles, generators, radio towers, bridges,
  bunkers, and walls you blast a new door through. Town buildings already crumble.
- **Chain reactions:** one drum sets off the next, so a good shot clears a whole yard.
- The same look for everything explosive (red with a flame mark), so kids learn what to shoot.
- They hurt your own side too if you stand close, so there's a TOO CLOSE warning.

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
- **Radio:** real English voices since 0.11.0, with calls like "Enemy tank spotted ahead of you, 900 meters!". But
  "Taking fire!" doesn't say from where or from whom, places have no names, and the voice has no radio static on it.
  Goat War Front added compass directions and HQ reports, which is a good start to build on.
- **Enemy numbers:** a battle is 16 against 16. A City Assault town has one to three defenders in each building.
- **Explosives:** the bases have fuel tanks, but they're only scenery. Vehicles and town buildings can be destroyed.
- **Night:** every map is in daylight, and there's no night vision or thermal.
- **New from scratch:** the blueprint, base weapons, drones, radar, headquarters, story and cutscenes.
- New Wi-Fi messages mean a new `NET_VERSION`: every computer has to update to 1.0.

## Build order (each step can be played before the next one starts)

1. **One town where the soldier feels great:** first person, aiming, crouch and cover, stairs and fighting indoors,
   smarter bots, more enemies, drums and ammo stores that blow up, and the new radio. Jacob plays it, and we fix what isn't fun
   before going on.
2. **Bases:** artillery, rockets, capturing positions, taking the headquarters. First with a ready-made base, then
   with the blueprint.
3. **Radar, drones,** helicopters to shoot down, and night vision and thermal.
4. **Monster Defense.**
5. **The story:** levels 1 to 3 with their cutscenes first, made with the game's own models. Then the other nine, a
   few at a time.

## Rules to keep

- It's for kids: every new thing explains itself on the screen, and every important button is easy to reach.
- It works on a Mac trackpad: Q switches the zoomed aim on and off, with nothing to hold down.
- Original only: no other game's names, maps or look. No real countries at war, no real leaders, no suicide vests.
- Computers only (Mac, Windows, Linux). No phones for this game.

## To decide when we start

- The subtitle.
- How long setting up the blueprint may take in a Wi-Fi battle.

## Asked for on 2026-12-25, in the afternoon (all built that day)
- "Kawakas that bring you like 1 grenade each": quokkas in level 9; "all the marsupials like kind of jump and hop around".
- "All the buttons on the middle left of the screen, and we can hide those with H".
- "Tango, hostile, enemy" on the radio.
- "Accumulate points or currency... upgrade weapons, buy suppressors, add-ons, different optics", "points for kills, head shots, beating
  levels": coins and the armoury. Pistols: a 9 mm, a .45, a big .50, a .500 revolver (our own names). A 40 mm launcher for the rifleman.
- "Guard towers and parts of buildings could be destroyed if they get hit with something that explodes. Otherwise just bullet holes. The
  animals can smash them as well": `breakables.gd`.
- "I agree with the limited ammo." "We shouldn't need to add too much more": no more features before the levels are finished.

## Asked for on 2026-12-25, in the evening
Built:
- "A little icon of the weapon systems you're carrying: 1 is pistol, 2 is primary, 3 is your special", "with the numbers too, because otherwise
  the player may not recall what they're carrying", also in the choice of soldier: `gun_icons.gd`, `hud._paint_guns`, `start._paint_carries`.
- Pistols that look like the real thing without anybody's name: a square polymer 9 mm, an old-school steel .45, a very big revolver, and a
  5.7 mm whose small fast bullets go through armour (`pierce`) instead of the .50 ("kind of useless").
- "Don't forget about the ending. A pretty nice scene with all the animals, people, and like the team, capturing the evil guy": `finale.gd`,
  and then the whole campaign on the wall with everybody's names (`wall_map.play_all`).

After the campaign, in this order:
1. **The campaign together over the home Wi-Fi** ("like Goat Wars, this definitely should work over Wi-Fi, so you can play with your friends
   across the campaign"). Friends take the seats of the fire team, bots the others. Goat War Front's notes (its CLAUDE.md on GitHub, versions
   2.0 to 2.1.4) hold what went wrong before: finding a game without broadcasts, a join code, bad Wi-Fi, nobody thrown out between levels,
   the host's Mac asking for local network access.
2. **Monster Hunt with the fire team** ("taking an existing map slightly, with buildings you can go in, and your fire team's fighting different
   monsters... I think we usually have like 8 of them"). Eight, all our own: the vehicle game's Thunderback (ape), Scorchjaw (fire lizard), the
   Burrower (worm), Duskwing (moth) and Old Granite (rock giant) are there already; new: a dragon, a giant anaconda, and one more.
3. **Quick campaign** ("the same maps, but doing campaigns against like a force", "a quick campaign from like Goat Wars"): pick a map and an army.
4. **Capture the flag** ("different areas of the map against bots").

## The first kid plays it: 2026-12-25, 19:23 to 21:11
108 minutes in one go, no crash, on Easy with the heavy gunner: levels 1, 2, 5, 7, 8 and 9 finished (he picked them himself), the shop used from the
first coins on. His one complaint: "the belt-fed machine gun isn't feeding from the belt". It does now (`view_guns.lay_belt`). The owner:
"Everything looks good. Overall, I think it's got really promising game." Found on the way: G did nothing while you were reloading (now it's remembered).

**The night after:** everything on the list above is built. Monster Hunt: all eight (`design/MONSTER_HUNT.md`), each won by the test player on Easy, Normal
and Hard. Together over the home Wi-Fi: all 13 levels, joining late, Quick Battle, Capture the Flag, the ending, and the hunts. Only tested with
several copies on one Mac so far: two real computers, a Mac with a PC, and the M3 Mac's speed are for the family to try. Nobody has listened to the
monsters' sounds yet.
