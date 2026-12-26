# Jacob's War Front - project guide

A 3D vehicle battle game for Jacob and his friends (started 2026-12-12). Red against Blue, 16 seats a team:
people pick their team, a soldier class and almost any military vehicle; bots fill every empty seat. Five
flags (A-E) on a free-roam 2 km map; holding more drains the other team's tickets. Campaign = a tournament
against six factions. Home-network (Wi-Fi/LAN) multiplayer. Original game in the genre: never copy another
game's names, maps, HUD, vehicles' real brand names or national insignia.

**Godot 4.7.2** (Forward+, Jolt physics, GDScript). `godot` is installed with Homebrew. Everything (models,
textures, sounds) is made in code: no downloads, no asset packs. Its own folder; the zombie games and
Cryptid Forest live next to it and are never changed from here (Cryptid Forest's `autoload/net.gd` was the
model for the Wi-Fi code).

## What the owner asked for (2026-12-12)
- "A war game where you put a tank on a plane (pick a tank or a plane) and fight other people with it", "rich
  with vehicles, almost every other military vehicle, selectable and playable with different weapon systems",
  "free roaming maps, upgrades, different characters": full body armour but slower vs weaker armour but faster.
- 3D. Two teams, red and blue; you choose your team when you spawn, **but you can't join a team that has more
  people than the other** (`battle.gd can_join`). Bots play for both teams; multiplayer on the home network.
- "Tournament-style war game": the campaign is won by beating all the factions (`GD.FACTIONS`).
- **Realistic graphics and effects**: "mud and water with tire tracks and smoke and realistic ballistics of
  missiles and bullets hitting things".
- Technical choices (the owner picked them): Godot app (computers only: Mac, Windows, Linux; no phones),
  models built in code, **16 vs 16**. At first kept on this Mac only; on 2026-12-13 the owner asked for a
  **public GitHub repo** (https://github.com/marknakasone85/Hold-the-Line). Still no Artifact.
- "Use subagents to look into different aspects and help build and verify. Can use lower models."
- v0.2 (2026-12-12, after the owner read the summary, "fix them first"): a play-together mode (Wi-Fi lobby
  battle types: Red vs Blue / Together vs the bots / Campaign together; `battle.together` puts all people
  on Blue), ammo refills at your base and held flags (`battle._resupply`, jets over their base, helicopters
  landed; bots drive back when their main gun is empty), coins kept when leaving early (`_bank_coins`, also
  on window close and when the host leaves), and spawn protection until you leave the base or fire.
- **On-screen help for kids** (the owner: "explained clearly on the screen... actions as things are
  happening... controls on the bottom... it's for kids and they might get confused"): `hud.gd` draws a
  controls bar per unit type (`_controls_for`), tips as things happen (`tip(key, text, secs, again)`,
  queued one at a time: goal, vehicle intros, weapon tips, no penetration, ricochet, low health, flooding,
  take off, empty vehicle nearby), flag capture progress, PROTECTED / RESUPPLYING / OUT OF AMMO lines,
  "Destroyed by" on the deploy screen and a HOW TO WIN box. H hides it (`Settings.show_help`). Any new
  feature should explain itself on screen the same way.
- v0.3 (2026-12-12, the owner while playing: "I think I got stuck in some sand... we need more on-screen
  controls... at the top something about the general objectives, maybe a map on the screen"; then "they
  shouldn't be getting stuck, and if they do there should be something that pops up to tell them how to get
  out of it. Otherwise they'll just hate the game"):
  - Ground vehicles pull with `power` / speed (game_data `power`, watts), capped by grip, so tanks crawl up
    20-degree dunes at ~10 km/h; rolling resistance is constant (more in sand, snow and mud); Godot's own
    linear damping is off for vehicles (it added ~48 kN of drag). A stuck helper: throttle held without
    moving for 1.2 s = triple pull + a lift (`vehicle.stuck_t`).
  - U = get unstuck (`battle.unstick`, 5 s cooldown, not jets): back on open ground nearby, upright. The HUD
    pops up "STUCK? Press U" after 2.5 s of trying to move without moving, or when tipped over
    (`hud._update_stuck`, worked out from your own keys so Wi-Fi friends get it too).
  - Sandbags and tank traps are on physics layer 5 "cover" (`terrain._cover_only`): soldiers, bullets and
    line of sight hit them, vehicles and their wheels don't.
  - HUD: YOUR MISSION panel (top left, `_draw_mission`), flag markers in the world with distance and GO HERE
    on `battle.objective_flag` (+ an arrow at the screen edge when it's behind you), a HOW TO DRIVE / FLY /
    MOVE box per unit (bottom right, `_draw_controls_box`, replaces the old bottom strip), a bigger
    labelled map with a dotted line to the objective. Tips wrap between the map and the box.
- v0.4 (2026-12-12, the owner while playing: "a way when you have a weapon system like a tank... zoom in on an
  optical viewfinder to the enemies and shoot them", "enemies need to be clearly marked... identify friend
  foe... otherwise you're just shooting at stuff", and "on the Mac mouse pad you have to use two fingers...
  make the other zoom button Q"):
  - Gunner's sight (`cam.gd sight_on`, `hud._draw_sight`): Q or right click switch it ON/OFF (a press, never a
    hold: trackpads can't hold a two-finger click and click to fire), Z steps x3/x6/x10 (`SIGHT_MAG`), your
    own model is hidden while looking through it, the camera sits by the gun. A round lens (dark outside),
    reticle, magnification, rangefinder (`cam.aim_dist`), READY / RELOADING, and the target's identity.
    Weapons moved off Q (1 2 3 and the mouse wheel).
  - IFF: `cam.aim_unit` (what's under the crosshair) drives the crosshair colour and a FRIEND / ENEMY label;
    `hud._update_spotted` (4 times a second: enemies within 400 m of a teammate, or in your line of sight)
    drives enemy diamonds over units and enemies on the map; teammates get a down-arrow and a name.
    YOUR MISSION starts with "You are BLUE. Shoot RED!". No friendly fire (unchanged).
  - Tests must not take over the screen while the owner plays: windowed test copies grabbed keyboard focus
    (the stray PAUSED menus) and the mouse. Screenshots no longer capture the mouse; while the owner is
    playing, test headless only (`--probe-iff` prints spotting and the crosshair target).
- v0.5 (2026-12-12, the owner: "ambient music or communication between the players... like they're moving
  forward, they're shooting, radio calls, I'm down, I'm hit... generated automatically"):
  - `scripts/battle/radio.gd` (`battle.radio`): your own team's radio calls from real events: kills
    (`on_kill`, host and friends), flags (`on_flag`), teammates near you losing health fast, missiles on our
    aircraft, newly spotted enemy armour/aircraft (from `hud._spotted`), bots heading for flags, capturing,
    HQ lines (start, behind on flags, tickets low). One call every 3.4 s at most, small talk only when the
    radio is quiet, a cooldown per kind. The RADIO box above the map (`hud._draw_radio`); `Sfx.radio(voice,
    text, urgency)` plays a synthesised radio voice (same callsign = same voice). `--probe-radio` prints calls.
  - Killcam (the owner: "when the player dies... show whoever killed them in a slow motion of it
    happening, the last shot that took them down"): every hit stores `last_shot` = [from, to, weapon,
    clock] on the unit (`hit_unit`, and `blast` with `battle.blast_from` set by ballistics); `unit_killed`
    stores `killer`/`how`; `_killcam_data` goes to `hud.on_my_death(kc)` (Wi-Fi: `_rpc_you_died(...)`,
    checked). `cam.gd start_killcam`: KC_REPLAY s riding beside a glowing round with a smoke trail from
    `from` to `to` (an explosion on arrival), then KC_KILLER s from where you were, zoomed on the killer
    (FOV from distance) with a frame round them; `hud._draw_killcam` shows REPLAY / DESTROYED BY... Space
    or a click skips. Offline only, `Engine.time_scale` = 0.3 during the replay (restored on deploy, leave
    and exit). `--die-test` (the nearest enemy vehicle "kills" every player 6 s in) + `--probe-killcam`.
  - Music: `Sfx.music_play("menu"/"battle")`, `Sfx.music_intensity()` 4 times a second from `battle.heat`
    (shots and explosions within 450 m, damage to you; decays), `Settings.music_volume` (Settings page and
    the Esc menu).

## Version 1.0, "Hold the Line" (branch `hold-the-line`, started 2026-12-25)
**Two versions, FAMILY and REALISTIC** (the owner, 2026-12-25: "2 versions. It gives us different audiences. That can be like
a pop-up that's selected at the beginning. And also like during gameplay when you hit escape"): `scripts/line/version.gd`.
Asked every time the game is opened, changed any time on the start screen or in the Esc menu. It's `Settings.blood` inside:
on = REALISTIC, off = FAMILY: no blood, whoever is out sits down and vanishes in a puff of dust (`game.vanish`), V is a tap
without a blade, softer words, colours and start pictures (`backdrop.gd ROUGH`). New text about wounds or blades, and anything
scary, needs a FAMILY twin. Tests: `scripts/dev/line_gentle.gd`, `scripts/dev/version_show.gd` (the pop-up, with real keys).
A run with `--profile=` never saves the settings, so tests can't change what the owner picked.

The owner wants this game redone as an **infantry** game (Goat War Front is the vehicle one). Plan and the owner's
decisions: `HOLD_THE_LINE_PLAN.md`; story, 13 levels, mission 1, radio: `HOLD_THE_LINE_STORY.md`; sounds: `SOUND_LIST.md`,
`sounds/CREDITS.md`. Released as 1.0.0 on 2026-12-26 (the owner: "we can rename that and basically redo the whole repo, publish when done tests"); the repo
is called Hold-the-Line since then. `config/name` in project.godot stays "Jacob's War Front": everybody's save folder hangs on it. **Step 1 is done and the owner played it on
2026-12-25: "feels amazing... just what i wanted", "level 1 was great"**: Harbour at Dawn, single player. Not yet: Wi-Fi
play, the blueprint, drones, base weapons you fire, night vision, the team room / store, levels 2-12.
- Code: `scripts/line/` (nothing in `scripts/battle/` depends on it). `CONTRACT.md` there has the sizes, physics layers
  and what each file offers. `game.gd` (root of `scenes/line.tscn`, your controls and camera, answers for brains),
  `fighter.gd` (one soldier: you, squad, enemy), `brain.gd` (AI), `guns.gd` (**all balance numbers**, kits, difficulty),
  `shots.gd` (bullets, grenades, drums, blood), `car.gd`, `mission.gd` (the steps), `calls.gd` (radio), `hud.gd`, `bank.gd`
  (recorded sounds), `start.gd` (`scenes/line_start.tscn`, now the main scene).
- The town: `level.gd` + `town_*.gd` build it from `design/harbour_town.json`. Walking map `scenes/line/harbour_nav.res`:
  after changing the town's shape raise `NAV_VERSION` and run `scenes/dev/harbour_check.tscn -- --bake`. The check walks
  soldiers through every house. Invisible edges are layer bit 256 (fighters collide, bullets don't).
- Hands and guns: `viewmodel.gd` + `view_*.gd`, check with `scenes/dev/viewmodel_show.tscn -- --check`. Enemy look
  `camo = "scorn"`: our own design. No gas masks with glowing eyes, no long coats (too close to an existing game).
- No religious buildings or symbols: the clock tower has a fish weather vane.
- Tests (headless runs 10-20 times real speed): `godot --headless --fixed-fps 60 --path . res://scenes/line.tscn --
  --line-auto --profile=test --probe --no-fx --exit-after=900` plays the whole mission and prints STEP / MISSION DONE
  lines. `--line-step=N`, `--difficulty=`, `--kit=`, `--stub` (plain stand-in town), `--line-look=x,y`,
  `--line-shots=<dir> --shot-every=S` (needs a window: `open -g -j -n -W ... Godot.app`), `--start-shot=<png>`.
- `scripts/dev/line_hands.gd` presses the real keys and checks what a person would notice (29 checks; the auto player skips
  the controls, menus and E): `godot --headless --fixed-fps 60 --path . -s res://scripts/dev/line_hands.gd -- --line-hands
  --profile=test --kit=engineer --difficulty=easy --no-fx`. Run it and a few whole missions after every change.
- Sound levels are measured, not guessed: `scenes/dev/sound_levels.tscn` in movie mode + `tools/sound_levels.py`; the
  numbers are in `bank.gd` (LOUD, MINE). Aim: explosions, then your gun, then others' guns, then steps.
- The armoured car (`car.gd`, wave 3): body layer 512 ("hull"), brains steer round `game.hulls`. It must never stop where it
  plugs the road, and must see the square, or the wave can't end.
- Asked for while playing (2026-12-25; the list with the owner's words is in the plan): `map.gd` (M; small always, big on
  a press; being shot, firing or a shell makes it small; `seen` = enemies somebody has a line of sight to, the place a
  heartbeat sensor or a drone would add to), `keys.gd` (H, and the same table as a page in the pause menu: **a new button
  goes in `ROWS`, or nobody finds it**), `orders.gd` (X: Alpha = heavy + sniper, Bravo = engineer + medic, sent to
  windows, cover or a point on the big map; `brain.send/recall`), `truck.gd` + `truck_model.gd` (troop trucks on the
  plan's `trucks` roads: one side of those streets stays free of props), the knife (`game.stab`, `G.KNIFE`,
  `viewmodel.stab`), `backdrop.gd` + `art/start_N.jpg` (start screen, pictures by `scripts/dev/line_poster.gd`).
  G = grenade, F = the animal. Wrecks burn until the mission ends (`car.gd _blow_up`).
- `mission.tasks` (a list to tick off, [text, done, note]) and `hud.banner(done, next)`: **every level tells you what's done
  and what's next this way.** Things to do get `mark` and `job` in `game.uses`, which names them on the screen and the map.
- `finds.gd`: ammo, grenades and plates to walk over (`add`), a crate by parachute (`drop`). Armour: `KIT.armor`, `G.SOAK`,
  `plates.gd` (the armoured soldier's steel); a head shot by a person is 9999 (`fighter.take_hit`).
- Your squad holds its fire on enemies who haven't noticed you until somebody of yours has fired (`game.our_shot`, 8 s).
- Never more than `mission.ALIVE` (30) enemies at once; the rest of a wave waits in `_coming` and counts as "left".
- Pictures of all the screens: `scripts/dev/line_looks.gd`. A `Control` whose own corner is off the screen isn't drawn by
  Godot 4.7.2 (the big map's town was missing): use a `Node2D` for things drawn far from their origin.
- `--line-orders` makes the test player send the fire team about.
- **Closing: only `Settings.quit_game()`, never `quit()`** (tests too: `root.get_node("Settings").quit_game()`). Godot 4.7.2 never closes when
  low-priority worker jobs are still queued (shaders being compiled count): proof in `scripts/dev/quit_check.gd` (`--raw` stays open).
- The end of the story: `finale.gd` (everybody on the landing pad), then `wall_map.play_all()` with `hud._credits()`. Test: `scripts/dev/finale_show.gd`.
- Keys: 1 pistol, 2 main gun, 3 special (`game.gun_at`), drawn by `gun_icons.gd`; a new gun needs an outline there.
- Freed objects: write `if not is_instance_valid(x)`, not `x != null and not is_instance_valid(x)` (a freed object counts as
  null in that comparison, so the check is skipped).
- Results 2026-12-25 (the test player, who never dodges or hides well): Easy ~9-10 min with 0-3 downs, Normal 10-18 min
  with 7-21, Hard 14-21 min with 24-55; every kit finishes. Full screen (2880x1800, M5, the biggest fight): ~60 frames
  a second on Best, ~90 on High, ~120 on Low (`game.gd render_scale`, which also steps down by itself).
- **Team room** (`team_room.gd`, from the start screen): medals (`gear.gd`, up to 4 a level, the best counts, `Profile.line_best`) buy the
  heartbeat sensor, Pixel the drone guy (O; both in `pixel.gd`), plates, pockets, first aid, boots (`Profile.line_gear`,
  `Gear.put_on`). Every animal you've finished a level with lives there (`PETS`). Test: `scripts/dev/team_show.gd`.
- **Goodbyes** (`farewell.gd`, the owner's idea): after every level with an animal, about 20 s, Space skips. Test pictures:
  `scripts/dev/farewell_show.gd`. **Gorillas** `troop.gd`, **Flash the sloth** `sloth.gd` (the giant sloth slap), both the owner's ideas.
- Soldiers are `soldier_model.gd` + `soldier_*.gd` now (faces, cloth, gear, three levels of detail; `levels.gd` `cloth` per place).
- Fuel drums that blow up have a yellow explosion triangle on every side (`shots.boom_sign()`, the owner's idea); a drum
  that's only decoration must not have one, and must not be red.
- `scripts/dev/wall_check.gd`: runs, jumps and leans against everything like a child would, and finds walls that let you
  through and places with no way out (`--line-level=N --part=1/3`; `--selftest` proves it still finds planted faults).
- **Work on several cores: only through `scripts/crew.gd`** (its header says why: a Godot race that closed the game at start-up).
- Waves come in groups (`_come_later(secs, n, from, to, kits)`; it counts in "enemies left", and comes sooner when nobody's left):
  twenty at once on level 3's plateau cost the test player 260 downs on Hard, the same soldiers in groups 5. The last ones near a
  place you're taking are marked and come out (`hold_place`, `_hunt`), whichever step they belong to.
- On the radio enemies are "tango", "hostile", "enemy", now and then "soldier" (`calls.gd _name`, the owner, 2026-12-25), with "Tango down!".
- A show for people who are watching runs from its own copy of the game (`git ls-files | tar` + `.godot`), never from the files being edited.
- **Coins and the armoury** (the owner, 2026-12-25: points for kills, head shots and levels, "buy suppressors, add-ons, different optics",
  a few pistols, a 40 mm launcher, ammo stays limited, "we shouldn't need to add too much more"): `gear.gd reward` pays (4 an enemy, 8
  with a head shot, 25 a teammate, 10 a drum, 300 / 120 a level, 150 a new medal, x1.25 Normal, x1.6 Hard), `hud.coin()` shows it,
  `arms.gd` has the parts and pistols (`PARTS`, `SIDES`; real calibres, **never real makers' names**), the team room's WEAPONS page sells
  them, `arms.put_on` changes your guns at the start of a level. Key 3 = third weapon (launcher, or the pistol). Tests: `scripts/dev/
  arms_check.gd`, `team_show.gd`.
- **Every button is on the middle left of the screen** from the start (the owner: "so they don't have to think about it or go in the menu");
  H hides it. `keys.gd ROWS`; `here()` leaves out what the level doesn't have. The radio is a wrapped subtitle under the picture.
- **Quokkas** (level 9, the owner's idea, `quokkas.gd`): during the waves they bring you one grenade each, else they play. All marsupials hop.
- `scripts/dev/all_steps.gd --line-level=N` starts every step of a level and lists places, guards, waves and trucks the plan doesn't have.
- **Several people edit at once: work in a copy** (`git ls-files -c -o --exclude-standard | tar`), check it there, bring it over in one go.
  Four test runs were spoiled in the five minutes hud.gd didn't compile.
- `scripts/dev/goodbye_check.gd --line-level=N`: the goodbye ends by itself. The test player skips goodbyes (unless `--farewell`), so
  nothing else notices when one hangs: level 1's did, because its own `camera()` never asked for it (now `game._camera` does).
- After changing `mission_base.gd`, `--check-only` every `mission_*.gd`: a new variable there may already exist in one of them.
- `--family`: the FAMILY version for a test or a show, whatever was picked. `--farewell`: the test player watches the goodbye too.
- **Looks that cost next to nothing** (2026-12-25; measured, all four together about 1 ms of a 23 ms frame): puddles and wet stone
  (`town_kit.gd` `wetness`/`raining`, set by `weather.gd _soak`; plan `"wet": 0..1`; real reflections cost 3-4 ms, so only in heavy
  rain on Best), wind in gusts (`breeze`, plan `"wind": [x, y, 0..1]`; washing hangs with `Geo.hanging`), `details.gd` (posters,
  stains, leaves, tyre marks, chalk; it finds its own places; **no painted arrows, a child would follow them**), `prints.gd` (boot
  prints: they stay in snow, wet ones on stone). What anything costs: `scripts/dev/gfx_bench.gd --what=ssr,puddles,details,prints,...`
  (it takes turns, so other programs don't spoil it). Pictures: `wet_show.gd`, `details_show.gd`, `wind_show.gd`, `prints_show.gd`.
- Starting again (`mission_base.give_up`): `quiet_spot()` puts you behind cover where the fewest enemies can see you, and nobody can
  hurt you for 4.5 s unless you shoot (`game.safe_until`). The test player takes cover when hurt (`--auto-bold`: it never does).
- **The shop** (1.0.1; the owner after 1.0: "i can't buy anything in the team room, but i have like 2k coins"): only a small dark number could be clicked, and nothing said why
  something didn't work. Now the whole row can be clicked, the button says BUY, and `_say()` tells what happened or how many coins are missing. Test with real mouse
  clicks: `scripts/dev/shop_clicks.gd` (`team_show.gd` calls the buttons directly, so it can't notice a click that doesn't arrive). **Whatever a person clicks needs a
  test that clicks.**
- Tips have their own setting (`line_help`), because `show_help` may be off from the vehicle game.
- **Monster Hunt** (2026-12-25, eight hunts, the owner's idea): table `beasts.gd`, body and brain `beast.gd` + `beast_<id>.gd`, story `mission_hunt.gd` +
  `hunt_<id>.gd`; how it's built and what each one's trick is: `design/MONSTER_HUNT.md`. Tests: `hunt_check.gd` (real keys), `hunt_storm.gd` (interrupts every
  attack: whatever an attack begins must end in `_stop_act()`), whole hunts with `--line-mode=hunt --hunt=N --line-auto --auto-skill=4`.
- **A hole in a wall is only a way if somebody fits through** (`place_base._fits_through`; test `scripts/dev/holes_check.gd`): the fire team walked against a
  cupboard behind one for ten minutes. A test run that takes far longer than usual is a bug report: look at where he stood.
- **Merging a helper's copy**: three ways, against the state he really started from; a newer base takes back what changed since (it cost the front page once).
- **Putting a person down somewhere** (a claw, a dragon, a ring that opens): the walking map doesn't know what came later (piled cars). Use `room_by()`.
- **Together over the Wi-Fi**: `wire.gd`, `together.gd`, `design/PLAY_TOGETHER.md`, and in `CONTRACT.md` the five rules a hunt keeps to so that friends see it.
  `game.me` is only the person at this computer: what decides something asks for `game.people()`, `by()`, `near_you()`. A level or hunt is offered in the
  lobby when it's in `TOGETHER`, after `scripts/dev/wire_check.sh levelN lateN` (or `huntN latehuntN`) has passed. Every test group needs ports 400 apart.

## Layout
- `scripts/data/game_data.gd` (`GD`): every number: soldier classes, weapons (speed, drop, drag, damage,
  penetration in mm, blast), vehicles (size, armour per face, wheels, turret, speeds, weapons per slot),
  upgrades, rewards, factions, maps. Start here for balance.
- `scripts/battle/`: `battle.gd` (the match: teams, bots, flags, tickets, damage, kills, Wi-Fi), `vehicle.gd`
  (ground / heli / jet physics, turret aiming, damage, wrecks), `soldier.gd`, `ballistics.gd` (every round in
  flight), `arms.gd` (magazines, reloads, muzzles), `bot.gd` (AI), `cam.gd` (camera + aim point), `hud.gd`
  (HUD, deploy screen, pause, end), `terrain.gd` (map generator), and the art made by code: `models*.gd`
  (vehicles, soldiers), `look.gd` (sky, terrain and water materials), `props*.gd` (trees, rocks, buildings,
  flags), `effects*.gd` (explosions, smoke, tracks, sprays), `fx_stub.gd` (no-op stand-in).
- `autoload/`: `Settings` (controls, options, test flags), `Profile` (name, coins, garage, campaign),
  `Sfx` (all sounds, synthesised), `Net` (host / join / discovery / lobby).
- `scripts/menu/menu.gd`: main menu (campaign ladder, quick battle, Wi-Fi lobby, garage, settings).
- No `class_name` anywhere: scripts reach each other with `preload` (exported builds and fresh checkouts can
  miss class names). Two top-level functions with the same name in one script = a parse error; keep helper
  files' names distinct.

## Conventions
- Everything faces **-Z**, +Y up, +X right. Metres, kilograms, seconds. Vehicle origins are on the ground
  under their middle. Physics layers: 1 world (ground, rocks, buildings), 2 vehicles, 3 soldiers (bit 4),
  4 trees (bit 8).
- A unit (vehicle or soldier) has: `uid, team, kind, cls, data, air, is_vehicle, hp, max_hp, alive, remote,
  owner_peer (0 = bot), pname, bot, ctl, weapons, slot, upg, model`, and `take_damage()`, `wreck()`,
  `pack()/unpack()` (Wi-Fi), `aim_point()`, `gun_point()`, `spread_mul()`, `armor_mul()`, `nudge()`.
- Controls (`ctl`) are the same for people and bots: `move` (Vector2: x right, y forward), `up`, `aim`
  (world point), `fire`, `slot`, `sprint`, `jump`, `flares`. Bots only fill in `ctl`, so they use the same
  physics and guns.
- Model node names the code relies on: `Turret` (yaw), `Turret/Gun` (pitch, + = up), `Muzzle1*`/`Muzzle2*`/
  `Muzzle3*` (one per weapon slot, -Z = firing direction), `Wheel0..N` (same order as the data's `wheels`),
  `Rotor`, `TailRotor`, `Afterburner`, `CamTarget`, `Exhaust*`, `EngineFire`.
- Armour: `armor` = [front, side, rear, top] mm (`turret_armor` too). A round goes through when
  `pen >= armour / cos(angle)`; armour-piercing rounds and bullets bounce off below ~70 degrees; big rounds
  through a tank have a 7% chance to set off its ammunition (turret flies off). Splash damage is cut by side
  armour. No friendly fire.
- Ballistics are real: rounds keep their muzzle speed, fall with gravity, slow with drag; turrets lift their
  guns for the range (`vehicle.gd ballistic_dir`), so the HUD shows two marks: where you aim, and where the
  barrel points right now (green when they meet).

- v0.6 (2026-12-12, the owner after playing: "it's a very hard game, the kills come fast. Can we have a mode
  that is just force on force, with bases and a straight fight without capture? That makes more sense for
  the campaign"):
  - Force on Force (`battle.force`; cfg "fight": "force" / "flags", checked in `Net._clean_cfg`; the
    campaign always): no flags (placeholder nodes, `_draw_flag` skips), `GD.FORCE_TICKETS` (100) each, only
    losses cost tickets, 20-minute limit. Bots head for `battle.front_goal()` (the nearest enemy on the ground
    within 1.5 km, or the enemy base). HUD: mission "DESTROY THE ENEMY", one THE FIGHT / ENEMY BASE marker
    with an edge arrow (`_draw_front_marker`), no flag letters, a map line to the front. Radio says where
    things are from your view ("ahead of you, 400 m", `radio._where`); ticket warnings at 33% / 15% of the
    start. Quick Battle and the Wi-Fi lobby have a FORCE ON FORCE / CAPTURE THE FLAGS row (default Force).
  - Easier: every unit's health x1.5 (soldiers x1.3); people take `battle.people_damage` of the damage
    (`GD.PEOPLE_DAMAGE` easy 0.5 / normal 0.7 / hard 0.95, campaign `CAMPAIGN_PEOPLE_DAMAGE` 0.5..0.8 by
    faction); bots wait 0.5 + (1 - skill) x 1.4 s before firing at a new target (`bot._react`) and spread
    their shots more (`spread_mul`, x up to 1.9 for weak bots). `--fight=force` for tests.

- v0.7 (2026-12-13, the owner: "how to use guided missiles and things? I don't understand some of the weapon
  systems"; then "yes, add both"): `GD.WEAPON_HOW` / `GD.WEAPON_GOOD` (every weapon id: how to use it, what
  it's good against) and `GD.WEAPON_KINDS` (the four ways weapons aim, armour, missile warnings). The panel at
  the bottom (`hud.PANEL_H`) shows HOW IT WORKS + Good against for the selected weapon; WEAPONS GUIDE page in
  the main menu (`menu._page_weapons`) and in the Esc menu (`hud._build_guide`, `guide_text()`). A new weapon
  needs lines in both tables.
- v0.8 (2026-12-13, the owner: "a fun mode where you're assaulting like King Kong with your force... another
  campaign where your force of 16's assaulting different monsters... obviously we don't want to violate
  copyright... no monsters in the water, this is mainly combined arms land warfare"; then "Monster campaign
  first, animals run away, crumbling buildings yes" — the last two are for the City Assault mode, still to come):
  - Monster Hunt (`battle.monster_stage`, cfg mode "monster" + "stage", `--monster=N` for tests): everybody on
    Blue (bots fill it to 16), no Red bots, the stage's monsters (`GD.MONSTER_STAGES`, data in `GD.MONSTERS`)
    come out of Red's base. Win when every monster is down (4 s later, to watch it fall); lose when the stage's
    lives (Blue tickets) or 25 minutes run out. A stage's prize the first time it's beaten; `Profile.monster_stage()`
    / `beat_monster()`. Main menu MONSTER HUNT page (`menu._page_monsters`), Wi-Fi lobby MONSTER HUNT TOGETHER.
  - Original monsters only (names and looks are ours: never film monsters): Thunderback (ape), Scorchjaw (fire
    lizard), The Burrower (sand worm), Duskwing (moth: flies, lands to rest), Old Granite (rock giant: bullets
    do nothing); the final stage is Scorchjaw + Duskwing. All on land (the moth flies).
  - `scripts/battle/monster.gd`: a unit with `is_monster` (+ `is_vehicle`, team 0): brain, attacks with a
    wind-up (`act_wind`: the model shows it, `danger_zone()` → the HUD's red ground circle + DODGE!, bots get
    out of the way), area hits (`_area`, vehicles are shoved with impulses), fire breath, thrown boulders /
    spit (ballistics kinds "boulder" / "spit"), the moth's dust clouds, the worm under the sand (can't be hurt).
    Its body is capsules on physics layer 6 (bit 32, "monster") that follow the model's `Hit_` nodes: rounds and
    the camera's aim hit it, vehicles and soldiers pass through. Weak-spot shapes (`Hit_` meta weak) take
    `weak_mul` (x3; `hud.weak_hit()` shows WEAK SPOT x3!), bullets only `bullet_mul`. Rage at half health.
    Wi-Fi: kind code 200 + `GD.MONSTER_ORDER`, `pack()/unpack()` (39 bytes): position, health, action and its
    timing, the attack point; friends play the same animation, effects and sounds.
  - Models: `scripts/battle/models_monster.gd` (API + shared kit: `build(id)`, `animate(model, st, dt)` → events
    "step", "hit", "release", also "land", "roar", "beat") and one file per monster,
    `models_monster_<id>.gd` (`build_tree`, `bind`, `pose`; the ape is the template). Showcase
    `scenes/dev/monsters_showcase.tscn` (`-- --check` headless: names, metas, events, and rays proving the weak
    spot is hit first from the side HOW TO BEAT IT names). The models are built smaller and drawn
    `GD.MONSTERS[id].scale` (1.3-1.4) times bigger: monster.gd scales the model, the hitbox radii, attack
    offsets, and divides the walk speed it sends. `height` in the data is the drawn height. monster.gd falls
    back to simple shapes for a monster without a model file. In battle they're often half hidden by hills and
    smoke at 150-300 m: that's the terrain, not a bug (check with `--probe-model`).
  - Balance (bots alone, 16 on Blue): every stage is won in 4-7 minutes; lives lost 38-52 of 80 on stages 1-4,
    42 of 90 on Old Granite, 93 of 130 on the final. People take less damage than bots. Effects: `fx.monster_fire`, `shockwave`, `sand_trail`, `shake_ring`,
    `glow_dust`. Sounds: roar_<id>, monster_step/slam/whoosh/hurt/death, rock_throw/smash, wing_beat, spit,
    dust_cloud, shake_warning, monster_emerge, loops fire_breath / burrow_rumble via `Sfx.loop3d(key, ...)`.
  - HUD: the monsters' health bars replace the top bar (`_draw_monster_top`), YOUR MISSION says who to beat, its
    weak spot and a hint for what it's doing now, markers over the monsters, red circles where an attack will
    land, HOW TO BEAT IT on the deploy screen and the Monster Hunt page. Radio: `radio.on_monster()`.
  - Version 0.8.0: Wi-Fi friends need the same version (the snapshot has the new kind).
- v0.9 (2026-12-13, the owner: "an assaulting elimination mode where your force of vehicles tries to go into a
  city and destroy every enemy in every building... even the camels and animals and donkeys"; their choices:
  "animals run away, crumbling buildings yes"):
  - City Assault (cfg fight "assault" on a town map, `GD.TOWNS`: Dune Town (desert), Valley Town (temperate);
    `battle.assault`; Quick Battle and the Wi-Fi lobby fight row; `--fight=assault --map=dunetown` for tests).
    Everybody on Blue (`ASSAULT_LIVES` 120). Red has no bots: `_spawn_garrison()` puts soldiers at the
    buildings' posts (windows, roofs; meta post/look/bld/floor) and six vehicles in the plaza and crossings
    (meta post). They're in `battle.garrison` (their brains run there), hold their posts (`bot.gd`: no
    strafing; range x2) and never come back: Red's tickets = how many are left. `town_hold` (building id ->
    defenders left) drives "BUILDING CLEAR!" (`_building_cleared`, reward clear_building). Blue bots go to
    where a defender in the nearest held building is looking out (`front_goal`), and shell it when they
    see nobody (`assault_aim`, `bot._fire_at_point`). Blue loses on lives or 25 minutes.
  - Towns: `scripts/battle/town.gd` plans the street grid (6x6 lines, 70 m apart), the plaza, plots
    (footprints `FOOT`), vehicle spots and animal spots; `terrain.gd` (town maps: `town` non-empty) flattens it,
    paints the streets as roads, keeps trees/rocks/grass out, uses low dunes and wide gentle road cuts (tanks
    got stuck in steep road trenches through the dunes), and `Town.place()` puts the buildings up
    (`terrain.town_buildings`).
  - Crumbling buildings: `scripts/battle/city_buildings.gd` (by a helper; showcase `scenes/dev/city_showcase.tscn`
    `-- --check`): panels with ids, `damage()` -> {broken, collapse_from}, `break_panels`, `collapse`, `update`
    (debris + collapse events "dust"/"rumble"), `posts`, `get_state/set_state`. Explosions near a building
    (`battle.blast` -> `_blast_buildings`: radius blast_r/2, damage (dmg + blast_dmg) x 1.4; never bullets)
    break panels; a floor that loses about half its walls comes down with everything above it and kills the
    defenders posted there (`_collapse_kill`, weapon b_collapse). Wi-Fi: events "bhit" / "bfall" / "hold",
    `_rpc_cleared`, and `_rpc_town` (the whole state) for friends who join late.
  - Animals: `scripts/battle/animals.gd` (wander, graze, flee from shots via `add_heat`, explosions via
    `shake_at`, and moving vehicles; no physics layer, never hurt; every computer runs its own), models
    `scripts/battle/models_animal.gd` (camel, donkey, goat, chicken, cow; showcase `animals_showcase.tscn`).
  - HUD: `_draw_assault_top` (buildings held, enemies left, lives, time), red markers over held buildings
    with how many are inside (NEXT on the nearest, an edge arrow), CLEAR, map squares red/green, YOUR
    MISSION and HOW TO WIN text, a tip the first time you knock a wall out. Radio `on_town()`.
  - `--probe` prints a TOWN line (held buildings, defenders left, collapses, broken panels); `--probe-ground=x,z`
    prints the ground heights around a point.

- v0.10 (2026-12-13, the owner: "a suicide mode so that the vehicle or the player with the vest can run into another
  vehicle just to take others with it... a final mode of attack... in certain situations, doing that sacrifice could
  work"). **No suicide vest** (a kids' game; the vest is the image of attacks on civilians, next to our desert town):
  the owner agreed to these four "last-ditch moves" instead ("Yes, build those"):
  - Ramming (`vehicle._ram`, every non-remote vehicle has contact monitoring; enemy, alive vehicles only): each
    vehicle takes damage from its own speed change, closing speed x the other's share of the two masses x 1.2;
    above `GD.RAM_SAFE` (2.5 m/s), ((dv - 2.5) / `RAM_FULL` 13)^2 of its health; the other's driver gets the credit
    (wid/how "ram"). `battle.rammed()`: sparks (boom event), messages to both drivers, a tip. Friendly vehicles and
    wrecks: no ram damage (aircraft still crash).
  - Last stand (`vehicle.can_last_stand()`: ground, someone inside, health <= `LAST_STAND_HP` 40%): ctl `boom` (B,
    joypad d-pad down) held `LAST_STAND_HOLD` 2 s -> `battle.last_stand()`: `blast(..., heavy=true)` with
    `GD.last_stand_blast(mass)` (MBT 16 m / 1810), then the vehicle dies (how "last_stand", turret off). HUD: LAST
    STAND READY line, a filling ring while B is held (`hud._boom_hold`, from your own keys), a controls-box row.
  - Satchel charge (`GD.WEAPONS.satchel`, engineers' 4th slot, `weapon4` = 4): a press throws it (ballistics kind
    "satchel", 15 m/s, aim clamped to 20 m); it sticks where it lands (`battle.satchel_landed`: parented to a
    vehicle or monster); a press with one out, or B, sets it off (`satchel_detonate`: 1500 straight through any
    armour to what it's stuck on, blast 9 m / 700 heavy, the thrower too if closer than 9 m). One out at a time,
    two a life, refilled like ammo; it goes when the thrower dies. HUD marker YOUR CHARGE + SAFE / TOO CLOSE.
  - Exploding wrecks: `unit_killed` -> `_wreck_blast` 0.6 s later (`GD.wreck_blast(mass, big)`, hurts the dead
    vehicle's enemies, its driver gets the credit); falling aircraft when they hit the ground (`wreck_crashed`,
    never the town's buildings). `blast()` now takes `heavy` (armour stops less) and `buildings`.
  - Wi-Fi: `_rpc_ctl` has a 9th argument `boom`; events "boom" [pos, size, kind] (BOOM_SATCHEL / LAST_STAND / RAM /
    WRECK, drawn by `_boom_fx`), "satchel" [id, owner, team, pos, normal, on_uid], "satchel_gone" [id].
  - Bots: a badly damaged heavy vehicle rams a much lighter enemy close by; nearly destroyed and surrounded, now
    and then a last stand (rare by design); engineers throw a satchel at a ground vehicle within 18 m, back off,
    then set it off. Weapons guide: LAST-DITCH MOVES in `GD.WEAPON_KINDS`. Version 0.10.0.
  - Tests: `--ditch-test=ram|stand|satchel` (with `--autodeploy`, `--no-bots` for clean numbers; in "stand" a
    Wi-Fi friend's vehicle is put at 30% and the friend holds B), `--probe` prints RAM / LASTSTAND / SATCHEL /
    WRECKBLAST lines. `--no-bots` = only the units a test places. A friend's `--autodeploy` waits 3 s (the host
    must register it first) and must pick the team with fewer people.
  - v0.10.1 (the owner, playing: the jet "just seems to be like hung there"): a person's jet that dove nose-first into
    the ground slowly survived the bump (people take less damage) and then stood frozen on its nose for good (its
    controller sets the velocity every frame; the ground stops it; body_entered fires once). Now a jet that moves
    less than a quarter of its speed for 0.5 s has crashed (`vehicle._jet`, `_jet_blocked`). `--ditch-test=dive
    --vehicle=attack_jet` reproduces it.
  - v0.10.2 (the owner: "clicking the bottom to deploy of the menu in full screen is not so easy... you have to really
    adjust the window"; "make sure that it can interact with all the important buttons in the menu"): the deploy
    screen hung from the middle at a fixed offset and grew with its text, so DEPLOY sat at or past the bottom edge
    (off screen in Monster Hunt). Now `hud._fit_deploy()`: never taller than the window, the choices scroll, DEPLOY
    stays at the bottom of the panel, kept `DEPLOY_BOTTOM` (72) clear of the edge (a Mac's full screen pops the Dock
    up when the mouse reaches the bottom). Menu: FIGHT / HUNT at the top of Campaign and Monster Hunt, START and LEAVE
    at the top of the Wi-Fi lobby (the people list grew it), map buttons wrap, no sideways scrolling. Tests:
    `--probe-deploy=WxH` (window size; DEPLOYUI lines with the button's rect) and `--probe-menu` (every page, and
    with `--host` every lobby type: MENUPAGE lines list buttons you'd have to scroll to). Keep both at need_scroll=0
    / button_on_screen=true when changing a page.
  - Builds: `BUILD_DIR=builds/next tools/build_all.sh` builds elsewhere. Never rebuild `builds/Jacobs War Front.app`
    while the owner is playing it: Godot reopens the .pck by path for every resource it loads.
- README screenshots (2026-12-14, the owner: "make sure the GitHub has some badass and hardcore screenshots"):
  `screenshots/` holds the README's banner and gallery (JPGs, 1920 wide; `.gdignore` keeps Godot out). They were
  filmed with `scripts/dev/cine.gd`, a screenshot director (dev only: export presets exclude `scripts/dev/`):
  `--cine=<folder>` hides the HUD, mutes the sound, and jumps the camera to the action as battle.gd reports it
  (`signal cine_event`: "fire" big guns and missiles, "blast", "kill", "collapse"; emitted only while `battle.cine`
  is set), then saves JPGs. Options: `--cine-mode=armor|air|monster|town|all`, `--cine-stage=S` (lines up 7 ground
  vehicles a team 300 m apart on open ground: a tank battle in frame), `--cine-sun=elev,az` (a low warm evening
  sun), `--cine-count`, `--cine-gap`, `--cine-start`, `--cine-quit`. Needs a window: `godot --path . --resolution
  1920x1080 -- --solo --map=dunes --fight=force --profile=cinetest --render-scale=1 --cine=<dir> --cine-stage=5
  --cine-sun=12,200 --cine-quit`. Explosions far from the camera draw fewer particles, so it sets `fx.full_detail`.
  The banner: `godot --path . --resolution 1920x720 -s res://scripts/dev/banner.gd -- --in=<shot> --out=<jpg>`.
  Pick shots from contact sheets (`ffmpeg ... -vf scale=480:270,tile=4x4`); most frames are duds.
- No phones for part 1 (2026-12-14, the owner: "I wouldn't go full mobile yet. Let's just keep this first version
  like this"). Part 2 is Goat War Front (its own GitHub repo, built from this code); it plans phones later.
- v0.11 (2026-12-14, the owner: Goat War Front "has actual voices and radio chatter... good for the gameplay", "get
  that into this one, everything except the goat noises"): `radio.gd` reads every call in real English with the
  computer's own voices (Godot's text-to-speech: `DisplayServer.tts_*`, project setting
  `audio/general/text_to_speech`; Macs and Windows have voices, Linux needs speech-dispatcher). `Settings.radio_english`
  (on by default; a checkbox on the Settings page) and English voices available, else the old `Sfx.radio` voice; also
  the old voice when the sound is muted (`--cine`) or headless. `pick_voices()`: English only, no joke voices
  (`SILLY`), premium/enhanced first, the Mac's super-compact ones and the robotic Eloquence ones last; HQ has the
  first, a new callsign gets the least-used voice (`_voice_index`). A radio click before and after; the next call
  waits until the voice has finished (`_talking`, `DisplayServer.tts_is_speaking()`, at most `TALK_MAX`), waiting
  calls older than `STALE` are dropped, and the music ducks while it talks (`Sfx.duck_music`). "350 m" is read as
  "350 meters"; now and then "Viper here." first. New calls: enemy soldiers and jeeps within 260 m of you,
  "Contact left! Infantry, 150 m!" (`_contact`, `_dir`: front / left / right / rear from your view; in City Assault
  "Enemy in the windows"); more soldier chatter in Force on Force and City Assault. The voice is the computer's, so it
  plays outside Godot's buses: no radio crackle on it. NET_VERSION unchanged (the radio is local).
  Tests: `--probe-radio` prints RADIOVOICES / RADIOSAY / RADIODONE; `--tts-volume=0` talks silently. TTS needs a
  window: run a hidden one that doesn't take the screen with `open -g -j -n -W --stdout <f> --stderr <f> -a
  /Applications/Godot.app --args --path . --resolution 640x360 -- --solo ... --probe-radio --tts-volume=0
  --exit-after=70`.

## The art made by code (built by helpers on 2026-12-12; each has a showcase scene in scenes/dev/)
- **Models** (`models.gd` API + `models_mats.gd` shaders/materials/mesh builder, `models_ground.gd`,
  `models_air.gd`, `models_soldier.gd`): `build_vehicle(id, team, camo)`, `build_soldier(cls, team, camo)`,
  `animate_vehicle(model, st, dt)`, `animate_soldier(model, st, dt)`, `set_wrecked(model)`. Each id is built
  once and kept as a PackedScene (copies share meshes). One paint shader: camo from position (six schemes:
  woodland, desert, jungle, winter, grey, black), team colour stripes, mud low down, dust, worn edges.
  Soldiers are one skinned mesh (`Skeleton` with bones Hips, Leg/Knee/Foot L/R, Spine, Aim, Recoil, Arm/
  Elbow L/R...); `Muzzle1/2` are root children that animate_soldier moves to the barrel. Ground vehicles'
  hull + wheels are one skinned `Body`; `Wheel0..N` are plain nodes copied onto bones. `TrackL/TrackR`
  scroll. About 4-22k triangles a vehicle, 5-7k a soldier. Test: `scenes/dev/models_showcase.tscn -- --perf`.
- **Effects** (`effects.gd` + `effects_gen.gd`, `shaders/fx_*`): six particle pools fed with
  `emit_particle()` (smoke 8192, trail smoke 8192, fire 2048, sparks 3072, bits 4096, debris 1024), 12 flash
  lights, 1500 track/tyre decals (laid within 220 m, fade after 150 s), 64 scorches, 192 impact marks, 16
  wrecks. Extras beyond fx_stub: `explosion(..., surface)` and `track_mark(..., surface)` colour the dust and
  marks; `biome` and `wind` properties; `stats()`. Decals skip render layers 2 and 3, so vehicle and soldier
  models are put on those layers (`vehicle.gd set_render_layer`). Test: `scenes/dev/fx_test.tscn -- --case=stress`.
- **Sound** (`autoload/sfx.gd` + `scripts/audio/`): all synthesised on worker threads at start (~0.3 s), 48
  3D voices with stealing, speed-of-sound delay past 60 m, far versions of big bangs, reverb + limiter.
  Warning tones (lock_tone, locking, missile_warning) are loops kept alive by repeated calls; `stop2d()`.
  Fast guns are merged automatically (call per round). Quit through `Settings.quit_game()` (stops sounds
  first, or Godot reports leaks). Test: `godot --headless --path . res://scenes/dev/sfx_test.tscn`
  (`-- --music-out=<folder>` writes the music layers and radio examples as .wav; the test takes ~60 s).
  Music (`scripts/audio/music.gd`, v0.5): original pieces in D minor on a "Music" bus with a hall reverb;
  menu 80 BPM 48 s loop; battle 100 BPM 38.4 s in four sample-locked layers (bed, pulse, drums, brass) in one
  AudioStreamSynchronized, mixed by `music_intensity()`; stings victory/defeat/capture duck the music (the old
  2D jingles are in another key: use the stings). Built on low-priority workers after the effects (menu ready
  ~1 s, all ~1.8 s, ~9 MB). Radio voice (`scripts/audio/radio_voice.gd`): a formant synthesiser driven by
  the text (syllables, letters spoken by name, ? rises, ! louder), 12 voices, radio band + squelch; calls
  never overlap (queue of 3), rendered on a worker ~50 ms each; `radio_stop()` when leaving a battle;
  signals radio_started / radio_finished / radio_dropped. The radio ducks the music 5 dB.
- **World look** (`look.gd`, `props*.gd`, `shaders/terrain_*`, `water_*`, `sky_*`): sky, sun, terrain and
  water materials per biome, trees, bushes, rocks, grass, buildings, flags, base props.
- **Performance:** trees, rocks and bushes are MultiMeshes per 256 m square (`terrain.gd CHUNK_M`) with a
  fade-out range: one map-wide MultiMesh is drawn whole in every shadow cascade (14 M triangles a frame).
  The 3D view renders at a lower scale with FSR on Retina screens and lower qualities
  (`battle.gd _apply_render_scale`, `--render-scale=` to test). `--probe-perf` prints frame time, draw
  calls and triangles. Measure with no other Godot copies running.

## Wi-Fi
- Host-authoritative: the host runs physics, bots and damage. Friends send `ctl` 30 times a second
  (`_rpc_ctl`) and get binary snapshots 20 times a second (`_rpc_snap`: chunks of up to 20 units so a packet
  fits one network frame; `vehicle.gd/soldier.gd pack()/unpack()` must stay byte-for-byte in step), names and
  scores once a second (`_rpc_roster`), and shots / kills / flags as events. A friend's copies are frozen
  bodies moved by interpolation (100 ms behind).
- The host only sends to friends whose battle has loaded (`players[pid].ready`, set by `_rpc_hello`).
- Everything a friend sends is checked (types, finite numbers, clamps, known ids, the team rule, air limits);
  everything the host sends is checked by friends (sizes, finite numbers, known kinds). Keep it that way for
  any new message.
- Ports: game 24680 (ENet), discovery 24681 (UDP broadcast, "here's a game" once a second). Tests use
  `--port=24690`. Up to 16 people.

## Testing
- Flags after `--`: `--solo` (quick battle now), `--map=valley|dunes|swamp|steppe|pass|atoll`,
  `--campaign=N`, `--autodeploy --team=0|1 --vehicle=mbt|... --class=assault|...`, `--difficulty=`,
  `--host --autostart=S`, `--join=IP`, `--port=N`, `--name=X`, `--profile=X` (separate save: use it for
  every test so the real profile isn't touched), `--probe` (a status line every 4 s), `--probe-detail=1|mbt|...`
  (every unit), `--exit-after=S`, `--end-after=S`, `--screenshot=path.png --shot-delay=S --quit-after-shot`,
  `--page=campaign|quick|wifi|garage|settings` (menu screenshots), `--rich`, `--quality=0..2`,
  `--no-fx` / `--no-models` (stand-ins, to test the game while art files are being changed), `--together`
  (with `--host`), `--ammo-test` (empties your weapons at base, prints the refill), `--leave-test` (earns
  50 coins and leaves: check the profile kept them), `--place=river|dune|x,z` (with `--drive-test`: test
  getting stuck), `--monster=N` (a Monster Hunt stage now; `--host --hunt` for a Wi-Fi one), `--probe-hud`
  (the monster HUD's lines every 4 s), `--probe-model` (where each monster's meshes and hitboxes are),
  `--shots=<dir> --shot-every=S --shot-count=N` (a series of screenshots with the HUD) with `--near-monster
  --park-dist=M --park-yaw=deg --park-pitch=rad` (parks you facing the monster with a clear view first),
  `--ditch-test=ram|stand|satchel|dive` and `--no-bots` (v0.10), `--probe-deploy=WxH`, `--probe-menu` (v0.10.2), `--drive-debug` (driving forces every second), `--probe-perf`
  (frame time, draw calls, triangles), `--render-scale=0.3..1`, `--drive-test` (drives your unit by script:
  forward, right, left, reverse, and prints speed, heading, pitch and roll every second).
- Fast headless battles: `godot --headless --fixed-fps 60 --path . -- --solo --profile=test --probe --exit-after=240`
  (4 game minutes in ~45 s). A 2-player Wi-Fi test on one Mac: a `--host --port=24690` copy in the background
  and a `--join=127.0.0.1 --port=24690` copy.
- Screenshots need a window (not `--headless`); each art helper has its own showcase scene in `scenes/dev/`.
- `tools/build_all.sh` builds every download into `builds/` (or `BUILD_DIR=...`): `WarFront-mac.zip` (via `tools/build_mac.sh`,
  universal, ad-hoc signed), `WarFront-windows.zip` (`JacobsWarFront.exe`, x86_64) and `WarFront-linux.zip`
  (`JacobsWarFront.x86_64`); the PC programs have the game packed inside (export presets "macOS", "Windows",
  "Linux"). The 4.7.2 macOS, Windows and Linux export templates are installed (from Godot's official .tpz,
  checked against its SHA512-SUMS.txt). This Mac can't run the PC programs, but it can load the game packed in
  them: `godot --headless --fixed-fps 60 --main-pack builds/windows/.../JacobsWarFront.exe -- --solo
  --profile=test --probe --exit-after=120`.
- Releases: the owner installs from GitHub Releases on the family's Macs (M3, M5) and PCs. A release carries all
  three zips. `GD.GAME_VERSION` is the app's version (bump it and the export presets' versions for every release);
  Wi-Fi checks `GD.NET_VERSION`, which changes only when the network messages change (then every computer must
  update). v0.10.1 (jet fix) kept NET_VERSION 0.10.0, so it plays with 0.10.0. INSTALL.md has the install steps per system.

## Backups
- Public GitHub repo: https://github.com/marknakasone85/Hold-the-Line (`origin`, branch `main`; made
  public 2026-12-13 at the owner's request). Commit after each finished, tested change and push to `origin`,
  so the Mac and GitHub match. Commits use the GitHub noreply address set in this repo's git config; end
  commit messages with the Co-Authored-By line from the system reminder.
- It is public: never commit private details (home Wi-Fi addresses, network names, the home location,
  emails, keys, profile saves). Examples in code use 192.168.1.20 / 127.0.0.1, never a real address.
  `builds/` (the exported app) is not committed.
- License: MIT (`LICENSE`, Mark A. Nakasone), like the family's other games.
