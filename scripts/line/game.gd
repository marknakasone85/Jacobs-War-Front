extends Node3D
## Hold the Line: the scene root. Builds the town, puts the soldiers in, runs your controls and camera, and answers the
## questions brains ask (who can I see, where's cover, may I shoot now). mission.gd decides what happens.
##
## Test flags (after --): --line-auto (a brain plays your soldier), --line-step=N (start at mission step N), --probe (a status
## line every 5 s), --exit-after=S, --difficulty=, --kit=, --stub (a plain stand-in town), --line-shots=<dir> --shot-every=S.

const Gear := preload("res://scripts/line/gear.gd")
const Soldiers := preload("res://scripts/line/soldier_model.gd")
const G := preload("res://scripts/line/guns.gd")
const Fighter := preload("res://scripts/line/fighter.gd")
const Brain := preload("res://scripts/line/brain.gd")
const Shots := preload("res://scripts/line/shots.gd")
const Bank := preload("res://scripts/line/bank.gd")
const Levels := preload("res://scripts/line/levels.gd")
const Hud := preload("res://scripts/line/hud.gd")
const Calls := preload("res://scripts/line/calls.gd")
const Orders := preload("res://scripts/line/orders.gd")
const Finds := preload("res://scripts/line/finds.gd")
const Beasts := preload("res://scripts/line/beasts.gd")
const Wire := preload("res://scripts/line/wire.gd")
const STUB := "res://scripts/line/level_stub.gd"
const VIEW := "res://scripts/line/viewmodel.gd"

var wire: Node = null               # playing together over the home network (wire.gd); null = on your own
var level: Node3D
var shots: Node3D
var bank: Node
var fx: Node3D
var mission: Node
var hud: CanvasLayer
var calls: Node
var finds: Node3D                   # ammo, grenades and armour lying about
var orders: Node                    # X: send your fire team somewhere
var cam: Camera3D
var view: Node3D                    # your hands and gun
var fighters: Array = []
var me: Node = null
var clock := 0.0
var level_data: Dictionary = {}
var level_plan: Dictionary = {}     # the place as drawn (the map shows it)
var level_info: Dictionary = {}     # its row in levels.gd
var difficulty := "normal"
var kit := "rifleman"
var auto := false                   # a brain plays your soldier (tests)
var playing := false                # false while the ride-in, the end or the start screen is on
var stuck_count := 0
var stats := {"kills": 0, "heads": 0, "downs": 0, "shots": 0, "hits": 0, "revives": 0, "drums": 0}
var sight_on := false
var uses: Array = []                # things you can hold E on: {id, pos, r, text, secs, who_can}
var use_now: Dictionary = {}
var use_t := 0.0
var knife_at: Node = null           # an enemy your knife can reach now

var _next_uid := 1
var _yaw := 0.0
var _pitch := 0.0
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO
var _shake := 0.0
var _look_d := Vector2.ZERO
var _crouch_on := false
var _no_jump := false
var _unstick_t := 0.0
var _wall_t := -9.0
var _scale := 1.0
var _scale_down := 0.0
var _slow_t := 0.0
var _want_slot := 0
var _carried := ""
var _grenade_t := -1.0             # you pressed G while your hands were busy: until when it still counts
const PISTOLS := ["pistol", "p45", "p57", "wheel"]
var _knife_t := 0.0                 # until the next stab
var _stab_t := -1.0                 # until this one lands
var _air := false
var _tokens: Array = []             # [shooter, until]
var _flankers := {}
var _throw_t := 0.0
var _covers := {}                   # cell -> [cover]
var _taken := {}                    # cover pos -> true
var _ray := PhysicsRayQueryParameters3D.new()
var _probe_t := 0.0
var _heat := 0.0
var _music_t := 0.0
var _place_t := 0.0
var _place_i := 0
var _shot_t := 0.0
var _shot_n := 0
var _down_cam := 0.0
var _ride_yaw := 0.0
var _auto_brain = null
var _seen_shots := 0
var _paths_left := 2
var _blaster: Node = null           # whose explosion is breaking walls now
var see_far := 120.0                # how far anybody can see in this weather (weather.gd)
var mounts: Array = []              # guns fixed to the ground (mount.gd)
var details: Node3D                 # posters, stains, leaves, tyre marks
var prints: Node3D                  # boot prints
var pixel: Node3D                   # the heartbeat sensor and the drone guy (team room)
var mounted: Node = null            # the one you're using
var weather: Node3D
var mines: Node3D
var ice: Array = []                 # slippery patches: [x, y, r] on the plan
var night: CanvasLayer
var marked := {}                    # enemy uid -> until when everybody knows where they are
var hulls: Array = []               # cars and wrecks: brains walk round them
var blocks: Array = []              # parked things the walking map doesn't know: [node, half its width, half its length]


## Sharp screens have four times the pixels: draw fewer and sharpen them (FSR). If the game still runs slowly, step down.
func render_scale() -> void:
	var vp := get_viewport()
	var sharp := DisplayServer.screen_get_scale() >= 1.5 or DisplayServer.window_get_size().y >= 1500
	var k: float = [0.5, 0.58, 0.67][clampi(Settings.quality, 0, 2)] if sharp else [0.62, 0.70, 0.80 if _metalfx() else 1.0][clampi(Settings.quality, 0, 2)]
	# however sharp the screen is, not more pixels than this are drawn (measured 2026-12-25 on an M5, 3420 x 1930: at 3 million level 1
	# needs 25 ms a frame, at 1.9 million 18). It used to start at 3 and step down after a slow quarter of a minute.
	var at_most: float = [1.15e6, 1.6e6, 2.15e6][clampi(Settings.quality, 0, 2)]
	var px := DisplayServer.window_get_size()
	k = minf(k, sqrt(at_most / maxf(1.0, float(px.x) * float(px.y))))
	_extras(sharp)
	if Settings.has_arg("render-scale"):
		k = clampf(float(Settings.arg("render-scale")), 0.3, 1.0)
	_scale = maxf(0.4, k - _scale_down)
	vp.scaling_3d_mode = (Viewport.SCALING_3D_MODE_METALFX_SPATIAL if _metalfx() else Viewport.SCALING_3D_MODE_FSR) if _scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	if Settings.has_arg("upscale"):            # for measuring: fsr2, fx (MetalFX spatial), fxt (temporal)
		_scale = float(Settings.arg("render-scale", "0.67"))
		vp.scaling_3d_mode = {"fsr": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2, "fx": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "fxt": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL}.get(Settings.arg("upscale"), Viewport.SCALING_3D_MODE_BILINEAR)
		if Settings.arg("upscale") in ["fsr2", "fxt"]:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = _scale
	vp.fsr_sharpness = 0.3


## What costs a lot and is hardly seen on a sharp screen: four samples a pixel (3 to 5 ms; two: half of that), and the light that
## bounces off things, worked out more finely than anybody notices (2.5 ms). scripts/dev/fps_hunt.gd measures all of them.
func _extras(sharp: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X if Settings.quality >= 2 and not sharp else Viewport.MSAA_2X
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW if sharp or Settings.quality < 2 else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 3, 50.0, 300.0)


## Apple's own way of making a small picture big (measured on 2026-12-25 in the heaviest scene of level 3: 27 frames a second drawn
## in full, 44 with FSR at 0.67, 47 with this, and it looks nearly like the full one). Other computers keep FSR.
static func _metalfx() -> bool:
	var rd := RenderingServer.get_rendering_device()
	return rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL)


func _watch_speed(dt: float) -> void:
	if not playing or get_tree().paused or DisplayServer.get_name() == "headless" or Settings.has_arg("upscale"):
		return
	_slow_t = _slow_t + dt if Engine.get_frames_per_second() < 50.0 else maxf(0.0, _slow_t - dt * 2.0)
	if _slow_t > 2.0 and _scale > 0.42 and clock > 5.0:
		_slow_t = 0.0
		_scale_down += 0.07
		render_scale()
		print("LINE slow: drawing at %.2f" % _scale)


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0          # menus are drawn in full
	get_viewport().msaa_3d = Viewport.MSAA_4X


func _ready() -> void:
	render_scale()
	get_window().size_changed.connect(render_scale)
	difficulty = Settings.arg("difficulty", str(Profile.data.get("line_difficulty", "easy")))
	if not G.LEVELS.has(difficulty):
		difficulty = "easy"
	if Net.in_line():                  # with friends: the host has picked the level and how hard it is, and everybody their soldier
		wire = Wire.new()
		wire.name = "Wire"
		wire.setup(self)
		difficulty = str(Net.battle_cfg["difficulty"])
	level_data = G.LEVELS[difficulty]
	kit = Settings.arg("kit", str(Profile.data.get("line_kit", "rifleman"))) if wire == null else str(Net.players.get(Net.my_id(), {}).get("kit", "rifleman"))
	if not G.KIT.has(kit) or kit.begins_with("e_"):
		kit = "rifleman"
	auto = Settings.has_arg("line-auto")
	bank = Bank.new()
	bank.name = "Bank"
	add_child(bank)
	var t0 := Time.get_ticks_msec()
	var n := Levels.by_id(Settings.arg("line-level")) if Settings.has_arg("line-level") else int(Profile.data.get("line_level", 1))
	if not Levels.ready(n, Settings.has_arg("line-level")):
		n = 1
	if wire:
		n = int(Net.battle_cfg["level"])
	var hunt := Beasts.picked()          # a monster hunt brings its own map
	if hunt > 0:
		n = Levels.by_id(str(Beasts.row(hunt)["level"]))
	level_info = Levels.row(n)
	if hunt > 0:
		level_info["mission"] = Beasts.story(hunt)
	if (str(Net.battle_cfg.get("fight", "story")) if wire else Settings.arg("line-mode", str(Profile.data.get("line_mode", "story")))) in ["force", "flags"]:          # a quick battle on this map
		level_info["mission"] = "res://scripts/line/mission_quick.gd"
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(level_info["plan"]))
	if hunt > 0:
		plan.merge(Beasts.row(hunt).get("plan", {}), true)          # what a hunt wants different on its map ("cut": trees that went down)
	level_plan = plan
	var path := STUB if Settings.has_arg("stub") else str(level_info["place"])
	level = (load(path) as GDScript).new()
	level.name = "Level"
	add_child(level)
	if level.has_method("light"):
		level.light(Settings.quality)
	level.build(plan, Settings.quality)
	_find_too_deep()
	if DisplayServer.get_name() != "headless":          # everybody who'll be here is made now, on all cores, not in the middle of a fight
		var t1 := Time.get_ticks_msec()
		var cloth := str(level_info.get("cloth", "desert"))
		var us := []
		for k in ["rifleman", "heavy", "sniper", "engineer", "medic"]:
			us.append([str(G.KIT[k]["body"]), 1, "medic:" + cloth if k == "medic" else cloth, 0])
		Soldiers.prepare(Soldiers.scorns() + us)
		print("LINE soldiers made in %d ms" % (Time.get_ticks_msec() - t1))
	if level.has_signal("wall_broke"):
		level.connect("wall_broke", func(p: Vector3, _n: Vector3) -> void: on_wall_broken(p, _blaster if is_instance_valid(_blaster) else null))
	print("LINE town built in %d ms: %d places, %d posts, %d covers" % [Time.get_ticks_msec() - t0, level.places.size(), level.posts.size(), level.covers.size()])
	for c in level.covers:
		var k := _cell(c["pos"])
		if not _covers.has(k):
			_covers[k] = []
		_covers[k].append(c)
	if not Settings.has_arg("no-fx") and DisplayServer.get_name() != "headless":
		fx = (load("res://scripts/battle/effects.gd") as GDScript).new()
		add_child(fx)
		fx.biome = str(level_info["biome"])
	shots = Shots.new()
	shots.name = "Shots"
	add_child(shots)
	shots.setup(self)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 4000.0
	cam.fov = Settings.fov
	add_child(cam)
	cam.current = true
	if ResourceLoader.exists(VIEW):
		var vs := load(VIEW) as GDScript
		if vs and vs.can_instantiate():
			view = vs.new()
			cam.add_child(view)
			var cloth := str(level_info.get("cloth", "desert"))
			view.setup("blue" if cloth == "desert" else cloth)
			if view.has_signal("grenade_released"):
				view.connect("grenade_released", _on_released)
	weather = (load("res://scripts/line/weather.gd") as GDScript).new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(self)
	mines = (load("res://scripts/line/mines.gd") as GDScript).new()
	mines.name = "Mines"
	add_child(mines)
	mines.setup(self)
	pixel = (load("res://scripts/line/pixel.gd") as GDScript).new()
	pixel.name = "Pixel"
	add_child(pixel)
	pixel.setup(self)
	night = (load("res://scripts/line/night.gd") as GDScript).new()
	night.name = "Night"
	add_child(night)
	night.setup(self)
	calls = Calls.new()
	calls.name = "Calls"
	add_child(calls)
	calls.setup(self)
	orders = Orders.new()
	orders.name = "Orders"
	add_child(orders)
	orders.setup(self)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	hud.fade(1.6)                       # the first frames, before the ground and your hands are where they belong
	mission = (load(str(level_info["mission"])) as GDScript).new()
	mission.name = "Mission"
	add_child(mission)
	finds = Finds.new()
	finds.name = "Finds"
	add_child(finds)
	finds.setup(self)
	mission.setup(self)
	details = (load("res://scripts/line/details.gd") as GDScript).new()
	details.name = "Details"
	add_child(details)
	details.setup(self)
	prints = (load("res://scripts/line/prints.gd") as GDScript).new()
	prints.name = "Prints"
	add_child(prints)
	prints.setup(self)
	if Sfx.has_method("music_play"):
		Sfx.music_play("battle")
	if wire:
		add_child(wire)


# ---------------------------------------------------------------- people
func add_fighter(team: int, kit_name: String, sign_name: String, at: Vector3, yaw := 0.0) -> Node:
	var f := Fighter.new()
	f.setup(self, _next_uid, team, kit_name, sign_name)
	_next_uid += 1
	add_child(f)
	f.global_position = at + Vector3(0, 0.05, 0)
	f.ctl["yaw"] = yaw
	f.rotation.y = yaw
	fighters.append(f)
	return f


func next_uid() -> int:
	_next_uid += 1
	return _next_uid - 1


func add_brain(f: Node, mode: String) -> Object:
	var b := Brain.new()
	b.setup(self, f, mode)
	f.brain = b
	return b


func take_over(f: Node) -> void:
	me = f
	f.is_player = true
	if wire:
		f.peer = Net.my_id()
	f.collision_mask |= 512           # cars and wrecks are solid for you
	_yaw = float(f.ctl["yaw"])
	if f.model:
		f.model.visible = false
	if auto:
		_auto_brain = add_brain(f, "auto")
		f.brain = null
	on_my_weapon()
	if DisplayServer.get_name() != "headless" and not auto:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func enemies_of(u: Node) -> Array:
	var p: Vector3 = u.global_position
	var out := fighters.filter(func(o): return o.team != u.team and o.alive and not o.downed)
	out.sort_custom(func(a, b): return p.distance_squared_to(a.global_position) < p.distance_squared_to(b.global_position))
	return out


func squad() -> Array:
	return fighters.filter(func(o): return o.team == 1 and o != me and o.alive)


## Everybody who is a person: you, and with Wi-Fi your friends.
func people() -> Array:
	if wire == null:
		return [me] if me else []
	return fighters.filter(func(o): return o.is_player and o.team == 1)


func is_person(id: int) -> bool:
	if me and id == me.uid:
		return true
	var u := by_uid(id) if wire else null
	return u != null and u.is_player


## Who a squadmate stays with: you. With friends every person gets a share of them.
func boss_of(u: Node) -> Node:
	return me if wire == null else wire.boss_of(u)


## Would somebody see it if a soldier appeared or vanished here?
func in_sight(p: Vector3) -> bool:
	_ray.from = cam.global_position
	_ray.to = p
	_ray.collision_mask = 1
	_ray.exclude = []
	if get_world_3d().direct_space_state.intersect_ray(_ray).is_empty() and cam.is_position_in_frustum(p):
		return true
	return wire != null and wire.friends_see(p)


## Words that are different in the REALISTIC and the FAMILY version. With friends the host sends both, and every computer shows its own.
func both(real: String, family: String) -> String:
	if wire and wire.host:
		return real + "\u0001" + family
	return real if Settings.blood else family


## A tip for whoever did it, on whichever computer that is.
func tip_for(id: int, key: String, text: String, secs: float) -> void:
	if me and id == me.uid:
		hud.tip(key, text, secs)
	elif wire:
		wire.tip_for(id, key, text, secs)


## Where somebody's eyes are and which way they look: [place, direction]. (null = you)
func eyes_of(u: Node) -> Array:
	return [cam.global_position, -cam.global_basis.z] if u == null or u == me else [u.eye(), u.look()]


## A line at the side of the screen for whoever it's about, on whichever computer that is.
func note_for(id: int, text: String) -> void:
	if me and id == me.uid:
		hud.note(text)
	elif wire:
		wire.note_for(id, text)


## A sound that's no shot, no explosion and no step: everybody near should hear it, on every computer.
func sound(key: String, p: Vector3, db := 0.0, pitch := 1.0) -> void:
	bank.play(key, p, db, pitch)
	if wire and wire.loud == 0 and wire.mute == 0:          # (while the mission talks, bank.gd passes it on)
		wire.tell("sound", [key, p, float(db), float(pitch)])


## A big noise (sfx.gd's own sounds): everybody hears it.
func big_sound(key: String, p: Vector3, db := 0.0, pitch := 1.0) -> void:
	Sfx.play3d(key, p, db, pitch)
	if wire and wire.mute == 0:
		wire.tell("sfx", [key, p, float(db), float(pitch)])


## Something throws somebody (from here on he goes this fast). A friend's computer moves its own soldier.
func push(u: Node, v: Vector3) -> void:
	if wire and wire.not_mine(u):
		if wire.host:
			wire.tell_to(u.peer, "push", [v])
		return
	u.velocity = v


## Coins for whoever did it, on whichever computer that is. `stat` = what else it counts as ("drums").
func reward(id: int, coins: int, word: String, stat := "") -> void:
	if me and id == me.uid:
		if stats.has(stat):
			stats[stat] += 1
		hud.coin(coins, word)
	elif wire and wire.host and is_person(id):
		wire.tell_to(by_uid(id).peer, "coin", [coins, word, stat])


## How long somebody has been holding E on this (the safe, a bomb...).
func held(id: String) -> float:
	var t := use_t if str(use_now.get("id", "")) == id or auto else 0.0
	return t if wire == null else maxf(t, wire.held(id))


func foes(alive_only := true) -> Array:
	return fighters.filter(func(o): return o.team == 0 and (o.alive or not alive_only))


## Nothing of the world between these two points?
func clear_line(a: Vector3, b: Vector3) -> bool:
	_ray.from = a
	_ray.to = b
	_ray.collision_mask = 1
	_ray.exclude = [] as Array[RID]
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


func can_see(a: Node, b: Node) -> bool:
	_ray.from = a.eye()
	_ray.collision_mask = 1
	_ray.exclude = []
	var space := get_world_3d().direct_space_state
	_ray.to = b.chest()
	if space.intersect_ray(_ray).is_empty():
		return true
	_ray.to = b.eye()
	return space.intersect_ray(_ray).is_empty()


## Somebody (a pigeon, a drone, a sensor) sees every enemy within `r` of `p`, through walls too: they show on the map and as
## red marks in the picture for `secs`.
func mark_enemies(p: Vector3, r: float, secs: float) -> int:
	if wire:
		wire.marked(p, r, secs)
	var n := 0
	for u in foes():
		if u.active() and u.global_position.distance_to(p) < r:
			marked[u.uid] = clock + secs
			n += 1
	return n


func is_marked(u: Node) -> bool:
	return clock < float(marked.get(u.uid, -1.0))


## How well feet hold here: 1 = as always, less on ice.
func grip(p: Vector3) -> float:
	if ice.is_empty():
		return 1.0
	var q := plan_of(p)
	for i in ice:
		if Vector2(q.x - float(i[0]), q.y - float(i[1])).length() < float(i[2]) and absf(p.y - level.ground_at(p.x, p.z)) < 0.6:
			return 0.12
	return 1.0


## A place in the world -> metres east and north on the plan.
func plan_of(p: Vector3) -> Vector2:
	var z: Array = level_plan.get("size", [260, 232])
	return Vector2(p.x + float(z[0]) * 0.5, float(z[1]) * 0.5 - p.z)


func ground_under(p: Vector3) -> Dictionary:
	_ray.from = p + Vector3(0, 0.5, 0)
	_ray.to = p - Vector3(0, 3.0, 0)
	_ray.collision_mask = 1
	_ray.exclude = []
	var h := get_world_3d().direct_space_state.intersect_ray(_ray)
	if h.is_empty():
		return {}
	h["surface"] = str((h["collider"] as Object).get_meta("surface", "stone"))
	return h


var calm := false                  # guns down: nobody of ours shoots (level 5: a gorilla is looking at you)
var our_shot := -99.0               # when one of us last fired: until then the squad waits for you (brain.gd)


## Something loud: Scorn's soldiers within `r` turn towards it. Walls dull it.
func noise(p: Vector3, r: float, who: Node) -> void:
	_heat = minf(1.0, _heat + r / 1800.0)
	if who != null and int(who.team) == 0 or wire != null and not wire.host:
		return
	if r > 25.0:                      # a shot or a bang, not a footstep
		if who != null and who.is_player:
			safe_until.erase(who.uid)       # whoever shoots can be shot at
		our_shot = clock
	for u in fighters:
		if u.team != 0 or not u.active() or u.brain == null:
			continue
		var d: float = u.global_position.distance_to(p)
		if d < r * (1.0 if r > 50.0 else 0.8):
			var off := clampf(d * 0.12, 0.0, 9.0)
			u.brain.alert(p + Vector3(randf_range(-off, off), 0, randf_range(-off, off)))


func near_camera(p: Vector3, d: float) -> bool:
	return cam.global_position.distance_squared_to(p) < d * d


func far_from_people(p: Vector3) -> bool:
	return me == null or me.global_position.distance_to(p) > 35.0


func my_muzzle() -> Node3D:
	return view.muzzle() if view else null


var safe_until := {}                # uid -> until when nobody can hurt them: a few seconds after starting again


func is_protected(u: Node) -> bool:
	return u.team == 1 and (not playing or clock < float(safe_until.get(u.uid, -1.0)))


## Deeper than this nobody can stand: under water over their heads, or off the map. Worked out once the place is built.
var too_deep := -6.0
var water_at := -999.0               # the level of the sea, river or lake, if this place has one


func _find_too_deep() -> void:
	if level._has_water():
		water_at = float(level_plan.get("water", 0.0))
		too_deep = water_at - 1.7
		return
	var low := 1e9
	for p in level.posts + level.covers:
		low = minf(low, (p["pos"] as Vector3).y)
	too_deep = low - 8.0


## The nearest dry place you can walk on from: not a moored boat, not a bit of quay behind the edge of the map.
func _ashore(p: Vector3, w: float) -> Vector3:
	var home: Vector3 = level.near(mission.checkpoint())
	var tried := []
	for r: float in [0.0, 4.0, 8.0, 13.0, 19.0, 26.0, 34.0, 44.0, 56.0]:
		for k in (1 if r == 0.0 else 12):
			var a := TAU * k / 12.0 + r
			var q: Vector3 = level.near(p + Vector3(cos(a) * r, 0, sin(a) * r))
			if q.y < w - 1.0 or tried.any(func(o): return q.distance_to(o) < 1.5):
				continue
			tried.append(q)
			var way: PackedVector3Array = level.path(q, home)
			if not way.is_empty() and way[-1].distance_to(home) < 2.0:
				return q
	return Vector3.INF


func out_of_world(u: Node) -> void:
	if wire and wire.not_mine(u):          # (that's for his own computer)
		return
	if u == me:
		off_mount()
		if wire:
			wire.jumped()
	# into the water: they climb out where they fell in
	if level._has_water() and level.has_method("near"):
		var w := float(level_plan.get("water", 0.0))
		var out := _ashore(Vector3(u.global_position.x, w + 1.5, u.global_position.z), w)
		if out != Vector3.INF:
			u.global_position = out + Vector3(0, 0.2, 0)
			u.velocity = Vector3.ZERO
			u._fall = 0.0
			if u.brain:
				u.brain._path_t = -9.0
			if u == me:
				hud.note("Splash! Back on dry land")
				bank.play_flat("step/mud", 6.0, 0.8)
			return
	if u.is_player or u.team == 1:
		u.global_position = mission.checkpoint() + Vector3(0, 0.2, 0)
		u.velocity = Vector3.ZERO
	else:
		u.take_hit(9999.0, u.global_position, 0, u.chest(), "fall")


# ---------------------------------------------------------------- answers for the brains
## Not everybody at once: only a few of them may shoot at a person at the same time.
func may_shoot(u: Node, target: Node) -> bool:
	if target == null or not target.is_player or u.team == 1:
		return true
	_tokens = _tokens.filter(func(t): return float(t[1]) > clock and is_instance_valid(t[0]))
	for t in _tokens:
		if t[0] == u:
			t[1] = clock + 1.4
			return true
	if (_tokens.size() if wire == null else _tokens.filter(func(t): return t[2] == target).size()) >= int(level_data["at_once"]):          # (so many at every person)
		return false
	_tokens.append([u, clock + 1.4, target])
	return true


func done_shooting(u: Node) -> void:
	for t in _tokens:
		if t[0] == u:
			t[1] = minf(float(t[1]), clock + 0.25)


func may_throw(_u: Node) -> bool:
	if clock < _throw_t:
		return false
	_throw_t = clock + {"easy": 22.0, "normal": 13.0, "hard": 8.0}[difficulty]
	return true


func take_flank(u: Node) -> bool:
	for k in _flankers.keys():
		if clock > float(_flankers[k]) or not is_instance_valid(k) or not k.active():
			_flankers.erase(k)
	if _flankers.size() >= 3 or _flankers.has(u) or randf() > (0.3 if u.kit_id == "e_storm" else 0.12):
		return false
	_flankers[u] = clock + 16.0
	return true


func give_flank(u: Node) -> void:
	_flankers.erase(u)


func flank_point(u: Node, about: Vector3, side: float) -> Vector3:
	var from: Vector3 = u.global_position - about
	from.y = 0.0
	if from.length() < 1.0:
		return Vector3.INF
	for tries in 2:
		var a := deg_to_rad(randf_range(65.0, 125.0)) * (side if tries < 1 else -side)
		var p := about + from.normalized().rotated(Vector3.UP, a) * randf_range(9.0, 16.0)
		p.y = level.ground_at(p.x, p.z)
		if level.has_method("near"):
			p = level.near(p)
		var got = find_path(u.global_position, p)
		if got == null:
			return Vector3.INF
		var path: PackedVector3Array = got
		if path.size() > 1 and path[-1].distance_to(p) < 3.0:
			calls.on_flank(u, p)
			return path[-1]
	return Vector3.INF


## A path costs a few milliseconds, so only two are looked for in one step. null = ask again in a moment.
func find_path(from: Vector3, to: Vector3) -> Variant:
	if _paths_left <= 0:
		return null
	_paths_left -= 1
	return level.path(from, to)


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))


## The best place near `u` where a wall stands between it and `threat`. With `towards`, one that gets it closer.
func pick_cover(u: Node, threat: Vector3, reach: float, towards := Vector3.INF) -> Dictionary:
	var from: Vector3 = u.global_position
	var c := _cell(from)
	var n := ceili(reach / 8.0)
	var list := []
	for x in range(c.x - n, c.x + n + 1):
		for z in range(c.y - n, c.y + n + 1):
			for k in _covers.get(Vector2i(x, z), []):
				var p: Vector3 = k["pos"]
				var d := p.distance_to(from)
				if d > reach or absf(p.y - from.y) > 3.4 or _taken.has(p) or (u.team == 1 and me != null and u != me and p.distance_squared_to(me.global_position) < 5.0):
					continue
				var to := threat - p
				to.y = 0.0
				var far := to.length()
				if far < 5.0 or (to / far).dot(k["normal"]) < 0.4:
					continue
				var score := d + (3.0 if bool(k["high"]) else 0.0) + randf() * 2.0
				if towards != Vector3.INF:
					var gain := from.distance_to(towards) - p.distance_to(towards)
					if gain < 3.0:
						continue
					score -= gain * 0.8
				list.append([score, k])
	list.sort_custom(func(a, b): return a[0] < b[0])
	if wire and u.team == 1:          # nor somebody else's place
		list = list.filter(func(l): return not people().any(func(o): return o != me and o.global_position.distance_squared_to(l[1]["pos"]) < 5.0))
	var space := get_world_3d().direct_space_state
	for i in mini(4, list.size()):
		var k: Dictionary = list[i][1]
		_ray.from = (k["pos"] as Vector3) + Vector3(0, 0.6, 0)
		_ray.to = threat + Vector3(0, 1.3, 0)
		_ray.collision_mask = 1
		_ray.exclude = []
		if not space.intersect_ray(_ray).is_empty():
			_taken[k["pos"]] = true
			return k
	return {}


func free_cover(k: Dictionary) -> void:
	_taken.erase(k["pos"])


## Who should this squadmate pick up? You first; the medic if they can, otherwise the nearest.
func who_to_help(u: Node) -> Node:
	var best: Node = null
	for o in fighters:
		if o.team != 1 or not o.downed or not o.alive or o == u:
			continue
		var helper: Node = null
		var hk := 1e9
		for s in fighters:
			if s.team != 1 or s == o or s.is_player and not (auto and s == me) or not s.active():
				continue
			var k: float = s.global_position.distance_to(o.global_position) * (0.45 if s.kit_id == "medic" else 1.0)
			if k < hk:
				hk = k
				helper = s
		if helper == u and (best == null or o.is_player):
			best = o
	return best


func help_up(u: Node, hurt: Node, dt: float) -> void:
	u.helped_t = clock
	var need := G.REVIVE * (0.5 if u.kit_id == "medic" else 1.0) * (0.5 if u == me and Gear.tier("firstaid") > 0 else 1.0)
	hurt.set_meta("help", float(hurt.get_meta("help", 0.0)) + dt)
	hurt.bleed = maxf(hurt.bleed, 5.0)
	if float(hurt.get_meta("help", 0.0)) >= need:
		hurt.set_meta("help", 0.0)
		hurt.get_up()
		calls.on_revived(u, hurt)
		if u == me:
			stats["revives"] += 1
			hud.coin(25, "teammate back up")


## Somebody who can't get anywhere is put back on the nearest walkable ground (when you're not looking, if possible).
func _touching(u: Node) -> String:
	var out := "move %s, touches" % str((u.ctl["move"] as Vector2).snappedf(0.1))
	for k in u.get_slide_collision_count():
		var c: KinematicCollision3D = u.get_slide_collision(k)
		if c.get_normal().y < 0.7 and is_instance_valid(c.get_collider()):
			out += " %s %s n=%s" % [str((c.get_collider() as Node).name), str(c.get_collider().get("kit_id")), str(c.get_normal().snappedf(0.1))]
	var by := []
	for o in fighters + hulls:
		if o != u and is_instance_valid(o) and o.global_position.distance_to(u.global_position) < 4.0:
			by.append("%s %.1f" % [str(o.kit_id), o.global_position.distance_to(u.global_position)])
	return out + " near " + str(by)


func free_up(u: Node) -> void:
	if Settings.has_arg("probe") and u.brain != null:
		print("STUCK %s at plan(%.1f, %.1f) h=%.2f ground=%.2f %s going to plan(%.1f, %.1f) path=%d/%d on_floor=%s cover=%s" % [u.kit_id, plan_of(u.global_position).x, plan_of(u.global_position).y,
			u.global_position.y, level.ground_at(u.global_position.x, u.global_position.z), u.brain.tactic if u.brain else "", plan_of(u.brain._path_to).x, plan_of(u.brain._path_to).y, u.brain._pi, u.brain._path.size(),
			str(u.is_on_floor()), str(not u.brain._cover.is_empty())] + " | " + _touching(u))
	if near_camera(u.global_position, 70.0) and in_sight(u.chest()):
		return
	var to: Vector3 = boss_of(u).global_position if me and u.team == 1 else mission.aim if mission.aim != Vector3.INF else Vector3.ZERO
	var p: PackedVector3Array = level.path(u.global_position, to)
	if p.size() > 2:
		u.global_position = p[mini(2, p.size() - 1)] + Vector3(0, 0.15, 0)
		u.velocity = Vector3.ZERO


## A squadmate far behind catches up where you can't see it happen.
func sneak_up(u: Node) -> bool:
	var boss := boss_of(u)
	if boss == null or not boss.active():
		return false
	var yaw := _yaw if boss == me else float(boss.ctl["yaw"])
	var back := Vector3(sin(yaw), 0, cos(yaw))
	for a in [0.0, 0.5, -0.5]:
		var p: Vector3 = boss.global_position + back.rotated(Vector3.UP, a) * randf_range(9.0, 13.0)
		p.y = level.ground_at(p.x, p.z) if level.floor_of(boss.global_position) < 0 else boss.global_position.y
		var path: PackedVector3Array = level.path(p, boss.global_position)
		if path.size() < 2 or path[0].distance_to(p) > 2.5:
			continue
		if in_sight(path[0] + Vector3(0, 1.2, 0)):
			continue
		u.global_position = path[0] + Vector3(0, 0.1, 0)
		u.velocity = Vector3.ZERO
		return true
	return false


# ---------------------------------------------------------------- news
func on_hurt(u: Node, dmg: float, from: Vector3, shooter: int, how: String, _at: Vector3) -> void:
	if u.brain:
		u.brain.alert(from, how != "blast")
	if u == me:
		hud.on_hurt(from, dmg)
		_shake = minf(1.0, _shake + dmg * 0.012)
	elif u.is_player:
		wire.hurt(u, from, dmg)
	var s := by_uid(shooter)
	if s and s.is_player and u.team == 0:
		if s == me:
			stats["hits"] += 1
			hud.on_hit(how == "head", u.hp <= 0.0)
		else:
			wire.tell_to(s.peer, "hit", [how == "head", u.hp <= 0.0])
	calls.on_hurt(u, from, s)


## A hit that armour took most of: a spark and a clank instead of blood.
func on_armor(u: Node, shooter: int, at: Vector3, from: Vector3, gone: bool) -> void:
	if fx and u != me:
		fx.impact(at, (from - at).normalized(), "metal", 0.3)
	if near_camera(at, 45.0):
		bank.play("hit/metal", at, -3.0, 1.35)
	if u == me:
		if gone:
			hud.note("Your armour is gone")
			hud.tip("armor", "Your armour is used up. Green boxes have new plates.", 7.0)
	elif me and shooter == me.uid and u.kit.has("plates"):
		on_plate(gone)
	elif wire and u.is_player:
		wire.tell_to(u.peer, "armor", [gone])
	elif wire and u.kit.has("plates") and is_person(shooter):
		wire.tell_to(by_uid(shooter).peer, "plate", [gone])


## Your bullet hit an armoured soldier's plates.
func on_plate(gone: bool) -> void:
	hud.on_plate()
	hud.tip("plates", "Bullets hardly get through those plates. Aim for the head: one shot is enough." if Settings.blood else "Those plates stop nearly everything. Aim for the helmet: one shot and he's out.", 8.0)
	if gone:
		hud.note("Armour broken")


## You put somebody out of the fight.
func on_kill(how: String) -> void:
	stats["kills"] += 1
	if how == "head":
		stats["heads"] += 1
	hud.coin(8 if how == "head" else 4, ("head shot" if Settings.blood else "bullseye") if how == "head" else "")


## A truck was stopped with soldiers still in it: they count for whoever stopped it.
func truck_stopped(s: Node, inside: int) -> void:
	if s == null or not s.is_player or wire != null and not wire.host:
		return
	if s != me:
		wire.tell_to(s.peer, "truck", [inside])
		return
	stats["kills"] += inside
	hud.note("Truck stopped: %d soldiers are out" % inside)


func on_dead(u: Node, how: String) -> void:
	var s := by_uid(u.last_shooter)
	shots.pool_under(u.global_position, 1.5)
	if wire and not wire.host:          # a friend's computer: the host counts
		_tidy.call_deferred()
		return
	if u.brain:
		u.brain._leave_cover()
	if s and s.is_player and u.team == 0:
		if s == me:
			on_kill(how)
		else:
			wire.tell_to(s.peer, "kill", [u.uid, u.kit_id, how])
	if wire:
		wire.died(u)
	calls.on_dead(u, s, how)
	mission.on_dead(u)
	hud.on_dead(u, s, how)
	if finds:
		finds.from_body(u)
	_tidy.call_deferred()


## Somebody picked the other version in the Esc menu. FAMILY: what lies about goes at once (bodies: fighter.gd).
func version_changed() -> void:
	if not Settings.blood:
		shots.clean_up()


## With the Blood switch off, whoever is out of the fight disappears in a puff of dust.
func vanish(u: Node) -> void:
	if fx and near_camera(u.global_position, 90.0):
		for i in 7:
			fx._puff(u.global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 0.9), randf_range(-0.3, 0.3)), Vector3(randf_range(-0.7, 0.7), randf_range(0.3, 1.1), randf_range(-0.7, 0.7)),
				Color(0.86, 0.83, 0.77, 0.5), 0.25, 1.1, randf_range(0.6, 1.0), 0.15, 2.0, 0.0, 2.0)
	fighters.erase(u)
	if u.brain:
		u.brain._leave_cover()
	u.queue_free()


## The lists only hold the living and the recent.
func _tidy() -> void:
	var bodies := fighters.filter(func(o): return not o.alive)
	bodies.sort_custom(func(a, b): return a.died_t < b.died_t)
	while bodies.size() > 26:
		var b: Node = bodies.pop_front()
		fighters.erase(b)
		b.queue_free()


func on_down(u: Node) -> void:
	shots.pool_under(u.global_position, 1.1)
	u.set_meta("help", 0.0)
	if u == me:
		stats["downs"] += 1
		sight_on = false
		_crouch_on = false
	if wire:
		wire.on_down(u)
	elif u.is_player:
		if alone():
			u.bleed = minf(u.bleed, 7.0)          # nobody is coming: don't make them wait
	elif u.team == 1 and me and me.downed and alone():          # the last one who could have come is down too
		me.bleed = minf(me.bleed, 5.0)
	calls.on_down(u)


func on_up(u: Node) -> void:
	if u == me:
		_crouch_on = false


func by_uid(id: int) -> Node:
	for u in fighters:
		if u.uid == id:
			return u
	return null


func on_awake(u: Node) -> void:
	# one shouts, the ones close by know
	for o in fighters:
		if o.team == 0 and o != u and o.active() and o.brain and not o.brain.awake and o.global_position.distance_to(u.global_position) < 16.0:
			o.brain.alert(u.brain.known if u.brain.known != Vector3.INF else u.global_position)
	calls.on_awake(u)


func on_reload(u: Node) -> void:
	calls.on_reload(u)


## Nobody left who can come for you.
func alone() -> bool:
	return not squad().any(func(s): return s.active())


func on_grenade(u: Node) -> void:
	calls.on_grenade(u)


func on_shot_at(u: Node) -> void:
	calls.on_shot_at(u)


func on_blast(p: Vector3, r: float, who: Node) -> void:
	mines.on_blast(p, r)
	mission.on_blast(p, r, who)


func on_drum(p: Vector3, who: Node) -> void:
	if who and who == me:
		stats["drums"] += 1
		hud.coin(10)
	elif who and who.is_player:
		wire.tell_to(who.peer, "drum", [])
	calls.on_drum(p)


func on_wall_broken(p: Vector3, who: Node) -> void:
	if clock - _wall_t < 0.5:
		return                          # one blast can take out several pieces
	_wall_t = clock
	bank.play("break/rock", p, 3.0, 0.85)
	if wire and not wire.host:
		if who != null and is_instance_valid(who) and who == me:
			hud.tip("wall", "You blew a hole in the wall. A new way in!", 6.0)
		return
	if who != null and is_instance_valid(who) and who == me:
		hud.tip("wall", "You blew a hole in the wall. A new way in!", 6.0)
	calls.on_wall(p)


func shake(p: Vector3, r: float) -> void:
	if wire:
		wire.shook(p, r)
	var d := cam.global_position.distance_to(p)
	_shake = minf(1.2, _shake + clampf(r * 1.6 / maxf(3.0, d), 0.0, 1.0) * 0.7)


# ---------------------------------------------------------------- your hands
## Which of your guns is on key 1 (pistol), 2 (the main one) or 3 (rocket launcher, 40 mm, submachine gun...)? -1: none.
func gun_at(key: int) -> int:
	if key == 2:
		return 0
	for i in range(1, me.guns.size()):
		if (str(me.guns[i]["id"]) in PISTOLS) == (key == 1):
			return i
	return -1


func on_my_weapon() -> void:
	sight_on = false
	if view and me:
		var s: Dictionary = me.gun()
		var mine := str(me.guns.map(func(q): return [q["id"], q.get("fit", {})]))
		if mine != _carried:                   # what you carry gets made in the background, before you ask for it
			_carried = mine
			view.skip = [me.get_rid()] as Array[RID]
			view.carry(me.guns)
			var loud := []
			for q in me.guns:
				if str(q["id"]) in ["p45", "p57", "wheel", "gl40"]:
					loud.append(str(q["id"]))
				if q["g"].get("quiet", false) and not "quiet" in loud:
					loud.append("quiet")
			bank.add_guns(loud)
		view.show_weapon(str(s["id"]), s.get("fit", {}))
	if hud and me:
		hud.on_weapon()


## Your hand has to swing first: the grenade leaves when it opens (viewmodel's signal), everybody else's at once.
func throw_from(u: Node) -> void:
	if u != me or view == null or not view.has_signal("grenade_released") or auto:
		u.grenades -= 1
		shots.throw_grenade(u)
		return
	if not view.busy():
		_grenade_t = -1.0
		view.throw_grenade()
	else:                                      # hands full (the machine gun takes five seconds to reload): it flies as soon as they're free
		_grenade_t = clock + 6.0


func _on_released() -> void:
	if me and me.active() and me.grenades > 0:
		me.grenades -= 1
		shots.throw_grenade(me)


func on_my_reload(secs: float, empty: bool) -> void:
	if view:
		view.reload(secs, empty)
	var id := str(me.gun()["id"])
	var key: String = {"shotgun": "reload/shotgun", "pistol": "reload/pistol", "p45": "reload/pistol", "p57": "reload/pistol", "smg": "reload/rifle_b", "wheel": "reload/wheel", "gl40": "reload/gl40"}.get(id, "reload/rifle")
	if not bank._sets.has(key):
		key = "reload/pistol" if id == "wheel" else "reload/rifle"
	bank.play_flat(key, 2.0, 0.8 if id == "mg" else 1.0)


func _unhandled_input(e: InputEvent) -> void:
	if me == null or auto or hud.menu_up and not e.is_action_pressed("menu"):
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = Settings.mouse_sensitivity / maxf(1.0, _zoom_now())
		if orders.on and hud.map.big:
			hud.map.move_cursor(e.relative * Settings.mouse_sensitivity * 60.0)      # pointing on the map
			return
		var d: Vector2 = e.relative * k
		_yaw = wrapf(_yaw - d.x, -PI, PI)
		_pitch = clampf(_pitch - d.y * (-1.0 if Settings.invert_y else 1.0), -1.45, 1.45)
		_look_d += e.relative
	elif e.is_action_pressed("menu"):
		if orders.on:
			orders.close()
		elif hud.map.big:
			hud.map.shrink()          # Esc puts the big map away first
		else:
			hud.toggle_pause()
	elif e.is_action_pressed("crouch"):
		_crouch_on = not _crouch_on
	elif e.is_action_pressed("weapon_next") and not (night.have and e is InputEventJoypadButton) or e.is_action_pressed("weapon_prev"):
		var row := [1, 2, 3].map(func(k): return gun_at(k)).filter(func(i): return i >= 0)          # in the order of the keys
		_want_slot = row[posmod(row.find(_want_slot) + (-1 if e.is_action_pressed("weapon_prev") else 1), row.size())]
	elif e.is_action_pressed("weapon1") and gun_at(1) >= 0:          # 1 pistol, 2 your main gun, 3 your special one
		_want_slot = gun_at(1)
	elif e.is_action_pressed("weapon2"):
		_want_slot = gun_at(2)
	elif e.is_action_pressed("weapon3") and gun_at(3) >= 0 and not orders.on:
		_want_slot = gun_at(3)
	elif e.is_action_pressed("night") and night.have:
		night.next()
	elif e.is_action_pressed("line_drone") and pixel:
		var say_: String = pixel.call_()
		if say_ != "":
			hud.note(say_)
	elif e.is_action_pressed("line_order"):
		if mission.step > 0 and me.active():
			orders.toggle()
	elif e.is_action_pressed("line_map"):
		if mission.step > 0 and me.active():
			hud.map.toggle()
	elif e.is_action_pressed("line_keys"):
		if hud.map.big:
			hud.map.shrink()          # the list is where the big map is
			Settings.line_keys = true
		else:
			Settings.line_keys = not Settings.line_keys
		Settings.save()
	elif e.is_action_pressed("boom"):
		_bomb_key()
	elif e.is_action_pressed("answer"):
		if mission.step > 0 and me.active():
			if e is InputEventJoypadButton and hud._answers:      # a controller has no button left: twice = send the team
				orders.toggle()
			else:
				orders.close()
				hud.toggle_answers()
	elif e.is_action_pressed("animal"):
		mission.on_animal_key()
	elif e.is_action_pressed("unstuck") and mission.step > 0 and clock > _unstick_t and me.riding == null:
		_unstick_t = clock + 8.0
		if wire:
			wire.jumped()
		me.global_position = mission.checkpoint() + Vector3(0, 0.2, 0)
		me.velocity = Vector3.ZERO
		me._fall = 0.0
	elif e.is_action_pressed("up") and me.downed and me.bleed < G.BLEED - 1.5:      # Space is jump too: not by accident
		mission.give_up()
	elif e.is_action_pressed("up") and mission.step == 0:
		mission.skip()


## B: Barnaby's charges, then your own packs that are out there, and otherwise (engineers) a new pack goes down: on the wall
## or thing in front of you, or at your feet.
func _bomb_key() -> void:
	if not me.active() or mission.blow_gate():
		return
	if shots.set_off(me) > 0:
		return
	if me.satchels <= 0:
		return
	me.satchels -= 1
	_ray.from = cam.global_position
	_ray.to = _ray.from - cam.global_basis.z * 2.6
	_ray.collision_mask = 1 | 512
	_ray.exclude = []
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		hit = ground_under(me.global_position)
	if hit.is_empty():
		hit = {"position": me.global_position, "normal": Vector3.UP}
	shots.plant(me, hit["position"], hit["normal"])
	if not mission.b_waits():
		hud.tip("mypack", "Bomb pack down. Get well back, then press B again.", 7.0)


func _zoom_now() -> float:
	if me == null:
		return 1.0
	var z: float = view.sight_zoom() if view else 1.4
	return lerpf(1.0, z, smoothstep(0.0, 1.0, me.ads))


func _controls(dt: float) -> void:
	var c: Dictionary = me.ctl
	if auto:
		_auto_step(dt)
		_yaw = float(c["yaw"])
		_pitch = float(c["pitch"])
		return
	var on: bool = playing and not hud.menu_up and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Settings.has_arg("line-hands"))     # --line-hands: scripts/dev/line_hands.gd
	# a controller's right stick
	for pad in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if s.length() > 0.14:
			var k := 2.7 * dt * s.length() / maxf(1.0, _zoom_now())
			if orders.on and hud.map.big:
				hud.map.move_cursor(s * dt * 60.0)
				break
			_yaw = wrapf(_yaw - s.x * k, -PI, PI)
			_pitch = clampf(_pitch - s.y * k * 0.7 * (-1.0 if Settings.invert_y else 1.0), -1.45, 1.45)
			on = playing and not get_tree().paused and not hud.menu_up
		break
	c["yaw"] = _yaw + deg_to_rad(_kick.y)
	c["pitch"] = clampf(_pitch + deg_to_rad(_kick.x), -1.5, 1.5)
	if not on:
		c["move"] = Vector2.ZERO
		c["fire"] = false
		return
	c["move"] = Vector2(Input.get_axis("left", "right"), Input.get_axis("back", "forward")) if me.riding == null else Vector2.ZERO
	c["sprint"] = Input.is_action_pressed("sprint")
	if c["sprint"] and c["move"].y > 0.4:
		_crouch_on = false
		sight_on = false
	if Input.is_action_just_pressed("up") and _crouch_on:
		_crouch_on = false
		_no_jump = true
	if not Input.is_action_pressed("up"):
		_no_jump = false
	c["jump"] = Input.is_action_pressed("up") and not _no_jump
	if Input.is_action_just_pressed("melee"):
		stab()
	elif Input.is_action_just_pressed("zoom"):          # (the left bumper is on both: here it's the knife)
		sight_on = not sight_on
	c["crouch"] = _crouch_on
	c["ads"] = sight_on
	c["fire"] = Input.is_action_pressed("fire") and not (calm and use_t > 0.0)
	if c["fire"]:
		hud.map.shrink()
		orders.close()
	c["reload"] = Input.is_action_just_pressed("reload")
	c["grenade"] = Input.is_action_pressed("grenade")
	c["slot"] = _want_slot
	if mounted:
		_on_mount(dt)
		return
	_use(dt, Input.is_action_pressed("use"))
	_knife(dt)


## Behind a fixed gun: the mouse turns it, a click fires, E lets go.
func _on_mount(dt: float) -> void:
	use_now = {}
	if not me.active() or Input.is_action_just_pressed("use") or Input.is_action_just_pressed("up") or Input.is_action_pressed("back"):
		off_mount()
		return
	mounted.use(dt, Input.is_action_pressed("fire"))
	me.ctl["fire"] = false


## Off the fixed gun: before anything moves you somewhere else, or you'd stay stuck to it.
func off_mount() -> void:
	if mounted:
		mounted.leave()
		mounted = null
		if wire:
			wire.ask("off", [])


func take_mount(m: Node) -> void:
	if m.who == null:
		mounted = m
		sight_on = false
		m.take(me)
		hud.tip("mount", "The mouse turns it, a click fires, E lets go. Short bursts, or it gets too hot.", 7.0)


## V: a stab with the left hand. It lands a moment after you press, on whoever is right in front of you.
func stab() -> void:
	if not me.active() or _knife_t > 0.0 or view != null and str(view.get("_act")) == "throw":
		return
	_knife_t = float(G.KNIFE["every"])
	_stab_t = float(G.KNIFE["hit_at"])
	sight_on = false
	me.guns[me.slot]["reload"] = 0.0          # both hands are busy: start the reload again afterwards
	me.guns[me.slot]["cool"] = maxf(float(me.guns[me.slot]["cool"]), 0.5)
	hud.map.shrink()
	if view and view.has_method("stab"):
		view.stab()
	bank.play_flat("knife/swish", -6.0)


func _knife(dt: float) -> void:
	_knife_t = maxf(0.0, _knife_t - dt)
	knife_at = _in_reach()
	if _stab_t < 0.0:
		return
	_stab_t -= dt
	if _stab_t >= 0.0:
		return
	var fwd: Vector3 = -cam.global_basis.z
	if knife_at == null:
		_ray.from = cam.global_position
		_ray.to = _ray.from + fwd * 1.7
		_ray.collision_mask = 1 | 64 | 512
		_ray.exclude = []
		var h := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not h.is_empty():
			if int((h["collider"] as CollisionObject3D).collision_layer) & 64 and level.has_method("break_glass"):
				level.break_glass(h["collider"], h["position"])
			else:
				bank.play_flat("hit/metal" if int((h["collider"] as CollisionObject3D).collision_layer) & 512 else "hit/stone", -4.0, 1.2)
		return
	var u: Node = knife_at
	var quiet: bool = quiet_on(u, me)
	if quiet and u.brain:
		u.brain.awake = true                  # no time to shout
	var at: Vector3 = u.chest()
	if wire and not wire.host:
		wire.ask("stab", [u.uid])
	if Settings.blood:
		shots.bleed_at(at, fwd, 1.2)
		bank.play("hit/wood", at, 4.0, 0.55)
	else:
		bank.play("hit/wood", at, -8.0, 1.5)            # gentle: a tap on the shoulder
	u.take_hit(9999.0 if quiet else float(G.KNIFE["dmg"]), me.global_position, me.uid, at, "knife")


## Somebody who doesn't know you're there, or has their back to you.
func quiet_on(u: Node, by: Node) -> bool:
	if u.copy and u.asleep:
		return true
	if u.brain == null:
		return false
	var to: Vector3 = by.global_position - u.global_position
	to.y = 0.0
	var yaw := float(u.ctl["yaw"])
	return not u.brain.awake or Vector3(-sin(yaw), 0, -cos(yaw)).dot(to.normalized()) < 0.1


func _in_reach() -> Node:
	if not me.active():
		return null
	var best: Node = null
	var bd := float(G.KNIFE["reach"])
	for u in fighters:
		if u.team != 0 or not u.active() or u.kit_id in ["e_car", "e_truck", "e_heli", "e_drone"]:
			continue
		var to: Vector3 = u.global_position - me.global_position
		if absf(to.y) > 1.2:
			continue
		to.y = 0.0
		var d := to.length()
		if d < bd and (d < 0.6 or Vector3(-sin(_yaw), 0, -cos(_yaw)).dot(to / d) > 0.6) and can_see(me, u):
			bd = d
			best = u
	return best


## Hold E: help somebody up, crack the safe, plant a bomb...
func _use(dt: float, held: bool) -> void:
	if not me.active():
		use_now = {}
		use_t = 0.0
		return
	if me.riding:                             # on a helicopter, a boat, a car: E is whatever it offers now
		use_now = {"id": "offer", "text": "Hold E: " + me.riding.offer, "secs": 0.6} if me.riding.offer != "" else {}
		use_t = use_t + dt if held and not use_now.is_empty() else 0.0
		if use_t >= 0.6:
			use_t = 0.0
			me.riding.choose()
		return
	var best := {}
	var bd := 1e9
	for o in fighters:
		if o.team == 1 and o != me and o.downed and o.alive:
			var d: float = o.global_position.distance_to(me.global_position)
			if d < 2.2 and d < bd:
				bd = d
				best = {"id": "help", "who": o, "pos": o.global_position, "text": "Hold E: get %s back up" % o.call_sign, "secs": G.REVIVE * (0.5 if me.kit_id == "medic" else 1.0) * (0.5 if Gear.tier("firstaid") > 0 else 1.0)}
	if best.is_empty():
		for u in uses:
			var d2: float = (u["pos"] as Vector3).distance_to(me.global_position + Vector3(0, 0.8, 0))
			if d2 < float(u["r"]) and d2 < bd:
				bd = d2
				best = u
	if best.get("id", "") != use_now.get("id", "") or best.get("who") != use_now.get("who"):
		use_t = 0.0
	use_now = best
	if best.is_empty() or not held:
		use_t = maxf(0.0, use_t - dt * 2.0)
		return
	use_t += dt
	me.ctl["fire"] = false
	if best["id"] == "help":
		best["who"].bleed = maxf(best["who"].bleed, 5.0)
	if use_t >= float(best["secs"]):
		use_t = 0.0
		if best["id"] == "help" and wire and not wire.host:
			wire.ask("help", [best["who"].uid])
		elif best["id"] == "help":
			best["who"].get_up()
			stats["revives"] += 1
			hud.coin(25, "teammate back up")
			calls.on_revived(me, best["who"])
		else:
			mission.on_use(best)


# ---------------------------------------------------------------- the test player
## It takes cover when it's hurt and stays there till it's better, as anybody would. (--auto-bold: it never does.)
var _auto_hide := Vector3.INF
var _auto_did := ""
var _auto_since := 0.0
var _auto_stand := 0.0             # how long it has stood there shooting; nobody stands for minutes to hit a window 70 m away


func _auto_step(dt: float) -> void:
	var b = _auto_brain
	if not me.active():
		_auto_hide = Vector3.INF
		if me.downed and squad().is_empty():          # nobody left to help: start again, as you would with Space
			me.bleed = minf(me.bleed, 2.0)
		return
	if Settings.has_arg("wire-gun") and _auto_gun(dt):
		return
	b._t -= dt
	if b._t <= 0.0:
		b._t = 0.25
		b._watch()
		var goal: Vector3 = mission.auto_goal() if not Settings.has_arg("wire-idle") else Vector3.INF          # (--wire-idle: he stays where he is, and a friend does everything)
		# nothing has happened for most of a minute (he's shot at from a window, hides, comes back, hides...): then he goes through with it
		var done_ := "%d %d" % [mission.step, int(stats["kills"]) + int(stats["drums"])]
		if done_ != _auto_did:
			_auto_did = done_
			_auto_since = clock
		var idle := clock - _auto_since
		var bold := idle > 50.0 and fmod(idle, 40.0) > 18.0
		if bold:
			_auto_hide = Vector3.INF
			_auto_stand = 9.0
		if not bold and not mission.auto_runs and not me.riding and not Settings.has_arg("auto-bold"):
			if _auto_hide == Vector3.INF and me.hp < me.max_hp * 0.5:
				_auto_hide = mission.quiet_spot(me.global_position, 0.0)
			elif _auto_hide != Vector3.INF and me.hp > me.max_hp * 0.92:
				_auto_hide = Vector3.INF
			if _auto_hide != Vector3.INF:
				goal = _auto_hide
			elif mission._phase == 2 and mission._hold > 0.0 and goal != Vector3.INF and me.global_position.distance_to(goal) < 12.0:          # holding a place: no need to stand in the middle
				goal = me.global_position
		me.ctl["ads"] = b.sees
		me.ctl["jump"] = false
		me.ctl["reload"] = int(me.gun()["ammo"]) < 8 and not b.sees
		me.ctl["crouch"] = b.sees and me.global_position.distance_to(b.known) > 9.0 or _auto_hide != Vector3.INF and me.global_position.distance_to(_auto_hide) < 1.5
		if _auto_hide == Vector3.INF and b.sees and me.global_position.distance_to(b.known) < 60.0 and not mission.auto_runs and _auto_stand < 9.0:
			_auto_stand += 0.25
			b._stop()
		elif goal != Vector3.INF:
			if _auto_stand >= 9.0:          # on for a few seconds, then it may stop and shoot again
				_auto_stand += 0.25
				if _auto_stand > 14.0:
					_auto_stand = 0.0
			if me.global_position.distance_to(goal) > 1.0:
				b._go(goal, me.global_position.distance_to(goal) > 12.0 and _heat < 0.4)
			else:
				b._stop()
	if Settings.has_arg("line-look") and not b.sees:
		var q := Settings.arg("line-look").split(",")
		b._look_at = mission.at(float(q[0]), float(q[1])) + Vector3(0, 0.9, 0)
	b._steer(dt)
	b._aim(dt)
	# E on whatever is there
	if wire:
		use_now = {}
	for u in uses:
		if str(u["id"]) == "mount":              # (it wouldn't know what to do with it)
			continue
		if (u["pos"] as Vector3).distance_to(me.global_position + Vector3(0, 0.8, 0)) < float(u["r"]) and (not b.sees or mission.auto_runs or me.global_position.distance_to(b.known) > 35.0):
			use_t += dt
			if wire:
				use_now = u
			if use_t >= float(u["secs"]):
				use_t = 0.0
				mission.on_use(u)
			break
	mission.auto_keys()


## --wire-gun: the test player goes to the nearest fixed gun and shoots at what flies.
func _auto_gun(dt: float) -> bool:
	if mounted:
		var list: Array = foes().filter(func(u): return u.kit_id == "e_heli" or u.global_position.distance_to(me.global_position) < 90.0)
		list.sort_custom(func(a, b): return (0 if a.kit_id == "e_heli" else 1) < (0 if b.kit_id == "e_heli" else 1))
		if not list.is_empty():
			var to: Vector3 = list[0].chest() + list[0].velocity * 0.1 - mounted.eye()
			_yaw = rotate_toward(_yaw, atan2(-to.x, -to.z), dt * 3.0)
			_pitch = move_toward(_pitch, atan2(to.y, Vector2(to.x, to.z).length()), dt * 3.0)
		mounted.use(dt, not list.is_empty() and not mounted.hot and mounted.heat < 0.8)
		me.ctl["fire"] = false
		return true
	var best: Dictionary = {}
	for u in uses:
		if str(u["id"]) == "mount" and (best.is_empty() or me.global_position.distance_to(u["pos"]) < me.global_position.distance_to(best["pos"])):
			best = u
	if best.is_empty() or mission.step == 0 or not playing:
		return false
	if (best["pos"] as Vector3).distance_to(me.global_position + Vector3(0, 0.8, 0)) < float(best["r"]):
		use_t += dt
		if use_t > 0.5:
			use_t = 0.0
			mission.on_use(best)
	else:
		_auto_brain._go(best["pos"], true)
		_auto_brain._steer(dt)
	return true


# ---------------------------------------------------------------- every step
func _physics_process(dt: float) -> void:
	clock += dt
	_paths_left = 2
	_heat = maxf(0.0, _heat - dt * 0.11)
	if me:
		_controls(dt)
		_kick_v += me.kick * 9.0
		me.kick = Vector2.ZERO
		# your health comes back when nobody has hit you for a while
		if (wire == null or wire.host) and me.active() and clock - me.last_hit_t > float(level_data["heal"]) * (0.65 if Gear.tier("firstaid") > 0 else 1.0) and me.hp < me.max_hp:
			me.hp = minf(me.max_hp, me.hp + 22.0 * dt)
	for u in (fighters if wire == null or wire.host else []):
		if u.brain and playing:
			u.brain.step(dt)
		elif u.brain:
			u.ctl["fire"] = false
		if u.team == 1 and not u.is_player and u.active() and clock - u.last_hit_t > 4.0 and u.hp < u.max_hp:
			u.hp = minf(u.max_hp, u.hp + 22.0 * dt)
	# where everybody is, a few at a time (for the radio)
	_place_t -= dt
	if _place_t <= 0.0 and not fighters.is_empty():
		_place_t = 0.05
		_place_i = (_place_i + 1) % fighters.size()
		var u: Node = fighters[_place_i]
		if is_instance_valid(u) and u.alive:
			u.place = level.place_name(u.global_position)
	if Settings.has_arg("probe"):
		_probe_t -= dt
		if _probe_t <= 0.0:
			_probe_t = 5.0
			_print_probe()


func _process(dt: float) -> void:
	_watch_speed(dt)
	_music_t -= dt
	if _music_t <= 0.0:
		_music_t = 0.25
		if Sfx.has_method("music_intensity"):
			Sfx.music_intensity(clampf(_heat * 1.2, 0.0, 1.0) if playing else 0.15)
	_camera(dt)
	if Settings.has_arg("line-shots") and (playing or Settings.has_arg("shot-films")):
		_shot_t -= dt
		if _shot_t <= 0.0:
			_shot_t = float(Settings.arg("shot-every", "8"))
			_shot_n += 1
			RenderingServer.force_draw(false)          # a hidden window hardly gets any drawing time of its own
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_jpg("%s/%03d_step%d.jpg" % [Settings.arg("line-shots"), _shot_n, mission.step], 0.9)


## With friends: whoever stands where your eyes are loses his head for a moment (only on your screen): you'd look at the inside of a helmet.
func _heads() -> void:
	for u in people():
		if u == me or not is_instance_valid(u) or u.model == null:
			continue
		var gone: bool = cam.global_position.distance_to(u.eye()) < 0.55
		if gone == (u.get_meta("no_head", false) == true):
			continue
		u.set_meta("no_head", gone)
		var sk := u.model.get_node_or_null("Skeleton") as Skeleton3D
		var b := sk.find_bone("Head") if sk else -1
		if b >= 0:
			sk.set_bone_pose_scale(b, Vector3.ONE * (0.01 if gone else 1.0))


func _camera(dt: float) -> void:
	if me == null:
		return
	if wire:
		_heads()
	# recoil: a kick, then a spring back
	_kick += _kick_v * dt
	_kick_v = _kick_v.lerp(Vector2.ZERO, minf(1.0, dt * 13.0))
	_kick = _kick.lerp(Vector2.ZERO, minf(1.0, dt * 5.5))
	_shake = maxf(0.0, _shake - dt * 1.5)
	if wire and wire.curtain:                 # waiting for a friend's computer
		return
	# the goodbye first: a level with a camera of its own mustn't be able to forget it (level 1 did, and stood still at the end)
	if is_instance_valid(mission.farewell) and mission.farewell.camera(dt) or mission.camera(dt):
		if view:
			view.visible = false
		return
	_down_cam = move_toward(_down_cam, 1.0 if not me.active() else 0.0, dt * 2.2)
	var p: Vector3 = mounted.eye() if mounted else me.eye()
	var t := clock * 31.0
	var j := _shake * _shake * 0.05
	var rot := Vector3(_pitch + deg_to_rad(_kick.x) + sin(t) * j, _yaw + deg_to_rad(_kick.y) + sin(t * 1.3 + 2.0) * j, sin(t * 0.9 + 4.0) * j * 1.4 + _down_cam * 0.55)
	if auto:
		rot = Vector3(_pitch, _yaw, _down_cam * 0.55)
	cam.global_position = cam.global_position.lerp(p, 1.0 if cam.global_position.distance_to(p) > 2.0 or me.riding else minf(1.0, dt * 26.0))
	if me.riding:                             # you turn with it, and lean with it
		_yaw = wrapf(_yaw + angle_difference(_ride_yaw, me.riding.rotation.y), -PI, PI)
		_ride_yaw = me.riding.rotation.y
		rot.z += me.riding.rotation.z * cos(angle_difference(_yaw, me.riding.rotation.y)) * 0.7
	cam.rotation = rot
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.fov) * 0.5) / _zoom_now()))
	if view:
		var scoped: bool = view.is_scope() and me.ads > 0.93
		view.visible = me.active() and not scoped and mounted == null
		if me.shot_count != _seen_shots:
			view.fire()
		if _grenade_t > 0.0 and not view.busy():
			if clock < _grenade_t and me.grenades > 0 and me.active():
				throw_from(me)
			_grenade_t = -1.0
		view.update(dt, {"speed": me.speed, "sprint": me.sprinting, "crouch": me.crouch, "aim": me.ads, "air": not me.is_on_floor() and me.riding == null, "look": _look_d, "ammo": int(me.gun()["ammo"])})
	stats["shots"] += maxi(0, me.shot_count - _seen_shots)
	_seen_shots = me.shot_count
	_look_d = Vector2.ZERO


func _print_probe() -> void:
	for h in hulls:
		if is_instance_valid(h) and h.alive:
			print("CAR hp=%.0f/%.0f plan(%.1f, %.1f) road=%d/%d speed=%.1f sees=%s | seen by %s | rockets %s" % [h.hp, h.max_hp, plan_of(h.global_position).x, plan_of(h.global_position).y, h._at, h._road.size(), h.speed,
				str(h._target.call_sign) if h._target and is_instance_valid(h._target) else "-", ", ".join(fighters.filter(func(u): return u.team == 1 and u.active() and can_see(u, h)).map(func(u): return u.kit_id)),
				str(squad().filter(func(u): return u.kit_id == "heavy").map(func(u): return int(u.guns[1]["ammo"]) + int(u.guns[1]["spare"])))])
	var tac := {}
	for u in fighters:
		if u.team == 0 and u.alive and u.brain:
			var k: String = u.brain.tactic if u.brain.awake else "asleep"
			tac[k] = int(tac.get(k, 0)) + 1
	print("LINE t=%.0f step=%d me=%s hp=%.0f %s at %s | squad %s | foes %d %s | kills=%d downs=%d stuck=%d fps=%d" % [clock, mission.step,
		str(me.global_position.snapped(Vector3.ONE * 0.1)) if me else "-", me.hp if me else 0.0, "DOWN" if me and me.downed else "", me.place if me else "",
		", ".join(squad().map(func(s): return "%s %d%s" % [s.kit_id, int(s.hp), "!" if s.downed else ""])), foes().size(), str(tac), stats["kills"], stats["downs"],
		stuck_count, Engine.get_frames_per_second()])
	if Settings.has_arg("probe-foes"):         # where all of them are, and how fast they get on
		var where := {}
		for u in foes():
			var k := "%s %s" % [level.place_name(u.global_position), str((plan_of(u.global_position) / 4.0).round() * 4.0)]
			where[k] = str(where.get(k, "")) + " %s%s" % [u.brain.tactic if u.brain else "-", "" if u.speed > 0.4 else "(stands)"]
		print("LINE foes ", where)
	var few := foes()
	if few.size() <= 2 and me:                # the last ones: where are they, and why are they still there?
		for u in few:
			print("LINE last %s at %s h %.1f (%s) %.0f m away, %s, sees %s, seen %s" % [u.kit_id, str(plan_of(u.global_position).snappedf(0.1)), u.global_position.y, level.place_name(u.global_position), u.global_position.distance_to(me.global_position),
				u.brain.tactic if u.brain else "", str(u.brain.sees) if u.brain else "", str(can_see(me, u))])
