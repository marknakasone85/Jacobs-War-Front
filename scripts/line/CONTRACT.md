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

## Testing on this Mac

It's shared with other work. **One Godot at a time per helper, always `nice -n 10`, headless, with `--exit-after`**, short
runs. No windows except a hidden one for a picture, and never more than one:

    open -g -j -n -W --stdout <f> --stderr <f> -a /Applications/Godot.app --args --path <repo> --resolution 1280x720 <scene> -- <flags>

Don't measure speed now (videos are being made). Never `pkill` by name: other sessions run Godot too. Don't commit; don't
touch files that aren't yours; don't touch `/Applications/Jacobs War Front.app`.
