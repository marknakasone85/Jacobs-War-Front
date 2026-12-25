# Hold the Line: how the pieces fit (step 1, the harbour town)

New code lives in `scripts/line/`. It may `preload` old scripts (models, effects, look, props, sfx, radio) but the old
battle code never depends on it. No `class_name`. GDScript trap: `var x := <Variant>` doesn't parse, give the type.

**Space:** metres. The plan (`design/harbour_town.json`) has x = east, y = north. In Godot: `X = x - 130`,
`Z = -(y - 116)`, so **north is -Z**, and Y is up with the sea at 0. Models face -Z.

**Physics layers (bits):** 1 world (ground, walls, floors, stairs, furniture, sandbags), 4 fighters, 64 glass and other
things that bullets break but bodies pass or stop at (see below), 128 triggers. Static bodies carry
`set_meta("surface", s)` with s one of `stone concrete wood gravel sand grass metal water glass`.

**A fighter's size:** capsule radius 0.35, height 1.8 standing, 1.2 crouching. Eyes at 1.62 and 1.05. Walk 4.2 m/s, run
6.2, crouch 2.0. Doors at least 1.2 wide and 2.2 high; rooms at least 2.6 high; stairs no steeper than 40 degrees and at
least 1.2 wide, with a smooth ramp as the collision shape; a hole in the floor above with at least 2.0 m of headroom.

## `level.gd` (extends Node3D): the town (helper A)

    func build(plan: Dictionary, quality: int) -> void     # everything, in one call, under 4 s; no signals needed
    var places: Array      # {name, kind: "building"|"street"|"square"|"fort"|"beach"|"quay"|"pier", box: AABB, floors, roof}
    var posts: Array       # {pos: feet, look: unit vector outwards, place: String, floor: int, kind: "window"|"roof"|"door"}
    var covers: Array      # {pos: feet, normal: unit vector towards the danger it protects from, high: bool, place: String}
    var spots: Dictionary  # name -> Vector3 or Array: landing, boats, fountain, square, stables, back_gate, main_gate,
                           # fort, safe, radar, guns[], drums[], sandbags[], machine_guns[], route[], waves[], steps[]
    func ground_at(x: float, z: float) -> float            # the outdoor ground (street, yard, quay), not roofs
    func place_name(p: Vector3) -> String                  # "Bakery", "Baker Street", "the square", "" if nowhere
    func floor_of(p: Vector3) -> int                       # 0 ground floor, 1 first floor up..., floors = roof, -1 outside
    func path(from: Vector3, to: Vector3) -> PackedVector3Array   # walkable, through doors and up stairs; empty if none
    func blast(p: Vector3, radius: float, power: float) -> int    # breaks glass and wall pieces near; how many broke
    func break_glass(body: Object, p: Vector3) -> void     # a bullet hit a layer-64 body
    func open_gate(which: String) -> void                  # "back_gate" / "main_gate" blown open (path() uses it after)

## `viewmodel.gd` (extends Node3D, a child of the player's Camera3D): your hands and gun (helper B)

    func setup(look: String) -> void                       # "blue" (us) sleeves and gloves
    func show_weapon(id: String) -> void                   # rifle smg mg sniper pistol shotgun launcher; raises it
    func update(dt: float, st: Dictionary) -> void         # st: speed, sprint, crouch, aim (0 hip .. 1 sights), air, look (Vector2)
    func fire() -> void                                    # kick, bolt, a shell flying out
    func reload(secs: float, empty: bool) -> void
    func throw_grenade() -> void
    func muzzle() -> Node3D                                # at the tip of the barrel, -Z = out
    func sight_zoom() -> float                             # how much the sights magnify (rifle 1.5, sniper 6...)
    func is_scope() -> bool                                # true = the HUD draws a round scope and the gun is hidden at aim 1

Helper B also teaches `models_soldier.gd`'s `animate` new poses, without changing how the old ones look:
`st.crouch` 0..1 (knees bent, 0.6 lower, feet on the ground), `st.downed` true (wounded, sitting or lying, one hand on the
wound), and a grey-and-black masked enemy: `build_soldier(cls, team, camo)` with `camo = "scorn"`.

## The rest (the main session)

`game.gd` (scene root, `scenes/line.tscn`), `fighter.gd` (one script for you, your squad and enemies), `brain.gd`,
`guns.gd`, `mission.gd`, `hud.gd`, `calls.gd` (radio), `bank.gd` (recorded sounds).

## With friends over the Wi-Fi: `wire.gd` (`game.wire`, null on your own), `together.gd`, `autoload/net.gd`

One to five people, a fire team of five, brains for the seats nobody takes. The host's computer runs the mission, the brains,
physics and all damage. A friend's computer builds the same place with the same mission script, but that mission doesn't run
there: it shows what the host says. Your own soldier moves, looks and shoots at once on your own computer; the host checks it.

* **`game.me` is the person on this computer, `u.is_player` any person, `game.people()` all of them.** Before Wi-Fi these were the
  same. New code asks itself which one it means. `u.peer`: 0 a brain, 1 the host, more = a friend. `u.copy`: a friend's computer
  only shows this one.
* **A mission needs no network code.** The panel (title, hint, aim, tasks, counter, progress), enemies, trucks and cars, the
  animal, shots, explosions, drums, finds, boxes, uses (E), shells, checkpoints, banners, tips, notes, radio and
  `game.bank.play` inside the mission's functions reach the others by themselves. What's left (top of `mission_base.gd`):
  `shared()` names variables of its own the others need, `act("open_gate", ["back_gate"])` instead of `level.open_gate(...)`,
  `fire(p, size, secs)` instead of `game.fx.wreck_fire(...)`, `mover("train", node)` for a thing it moves about,
  `by()` = whoever pressed E, F or B, and `lead` (the `me` of `_run`) = whoever is nearest to `aim`.
* `_set_up()` and `_ride()` run on every computer: they may only build and place things, nothing by chance that matters.
* Words that differ between REALISTIC and FAMILY: `game.both(real, family)` where a mission says them (every computer shows its own).
* **What a level needs for friends** (all of it does nothing on your own):
  * `act("fell", ["tower"])` instead of `level.fell("tower")`: the place changes on every computer, also for whoever comes in later.
  * `all_do("_burnt", [3])` for a function of the mission that changes how something looks, its name in `shows()`. A third argument
    `false` = only to watch (a film, a cloud of dust): not repeated for whoever comes in later. `tell_all()` = only the others.
  * `shared()`: variables the others need for `f_hint()`, `f_line()`, `film()` or `camera()` (also `"troop.bananas"`). `_phase` is
    always shared, and `_t` starts again with every phase.
  * `fire()`, `captive()`, `carrier()`, `offer_ride()`, `put_us()`, `send_down()` (rope or wire), `thing("heli0", node)` for a machine that
    `_set_up` makes: they look after the others by themselves. In `_set_up()` and `_ride()` nothing by chance: they run everywhere.
  * In `_animal_key()` and `_used()`: `by()` is who pressed, `game.eyes_of(by())` where he looks. `our_packs()`, `set_off_all()`,
    `nearest_of_us(p)`, `game.held("safe")`, `game.note_for(uid, text)`, `game.sound(key, p)` (heard everywhere, outside the mission's talk).
  * Animals or a creature with a life of its own: `game.wire.cast(name, object)`; the object has `cast()` (each node and what its
    model does) and `play(i, doing, dt, speed)` for the others' computers, and stops its own brain there (`game.wire and not game.wire.host`).
  * Then the level goes into `TOGETHER` in `levels.gd`, when `scripts/dev/wire_check.sh level7` has passed.
* **What a monster hunt needs for friends.** The monster lives on the host's computer; the others have the same one, built by the same
  `_place()`, that is told what to look like (`beast.gd _state / play_one`). Films, red circles, the bar, thrown things, houses, damage
  and coins go to everybody by themselves. Five rules for `beast_<id>.gd` and `hunt_<id>.gd`:
  1. Every step: `_live(dt)` in the beast and `_each(dt)` in the hunt (never `_physics_process`): only the host runs them. What you see or
     hear for a while (a flame, a mound of sand, a snore) goes in `_seen(dt)` / `_each_seen(dt)`: every computer runs those.
  2. What you see once goes in a function of its own, called with `everywhere("_burst_look", [p])` (beast) or `all_do("_bell", [2, "ring"])`
     (hunt; `false` as a third argument if somebody who comes in later needn't have it). Its name goes in `more_shows()`.
  3. Variables that the looks or the screen need: their names in `shares()` (beast) or `more_shared()` (hunt). Only numbers, words, yes / no.
  4. Never `game.me`: `near_you()`, `is_you(shooter)`, `lead`, `by()`, `our_packs()`, `game.held(id)`, `game.reward(uid, coins, word)`; throw people with
     `game.push(u, v)`. Sounds: `game.big_sound(...)` instead of `Sfx.play3d`, `game.sound(...)` instead of `game.bank.play`, `bang_look(p, size)`
     instead of `game.fx.explosion`.
  5. `_place()` runs on every computer: nothing by chance in it that you can stand on, bump into or shoot at. A new kind of thing that's
     thrown: `node.set_meta("look", ["bolt"])` before `lob()`, and `look_node()` makes one from that.
  Then its number goes into `TOGETHER` in `beasts.gd`, when `scripts/dev/wire_check.sh hunt5 latehunt5` has passed.
* A new message: a row in `TELLS` or `ASKS` (wire.gd) with its types, and `NET_VERSION` (game_data.gd) goes up.
* Tests: `scripts/dev/wire_check.sh` (all) or `scripts/dev/wire_check.sh late rough`. By hand: `--wifi-host --people=2`,
  `--wifi-find`, `--wifi-join=127.0.0.1`, always with `--port=` and `--disc-port=` of your own, `--bad-wifi=90,5,14,2.5`,
  `--lockstep` with `--fixed-fps 60` (the copies wait for each other), `--wire-idle` (the host's test player stands still).

## Testing on this Mac

It's shared with other work. **One Godot at a time per helper, always `nice -n 10`, headless, with `--exit-after`**, short
runs. No windows except a hidden one for a picture, and never more than one:

    open -g -j -n -W --stdout <f> --stderr <f> -a /Applications/Godot.app --args --path <repo> --resolution 1280x720 <scene> -- <flags>

Don't measure speed now (videos are being made). Never `pkill` by name: other sessions run Godot too. Don't commit; don't
touch files that aren't yours; don't touch `/Applications/Jacobs War Front.app`.
