extends "res://scripts/line/mission_hunt.gd"
## Hunt 8: the Ember Queen on the volcano island. Everything on the beach is burnt, a shadow with wings runs over the sand, and then the smoke
## over the volcano opens two eyes. Three phases: the beach, the gun terrace, the court in front of the Keep. She has to land when you've
## shot at her long enough, always beside a water tank: empty it over her and her fire is out. At the end the tanks are dry, and Lotus the
## elephant brings the last bucket. Then she only sits there and looks at the Keep. Scorn stole her egg: it's in his great hall, on a
## cushion. Carry it out and give it back.
##   fin     "" "dry" (no water, Lotus is on her way) "egg" (she sits there: fetch it) "carry" "given"          egg_with     who has the egg
## With friends (mission_hunt.gd, CONTRACT.md): _each() is the host's; _each_seen() is what every computer does. Who has the egg is decided by
## the host, everybody draws it in his arms (egg_by, egg_at).

const Tank := preload("res://scripts/line/water_tank.gd")
const Dragon := preload("res://scripts/battle/models_monster_dragon.gd")
const TANKS := {1: [[136.0, 21.5], [160.0, 18.5], [186.0, 21.0], [207.0, 19.5]], 2: [[158.5, 83.5], [186.5, 86.5], [206.0, 78.5]], 3: [[143.0, 147.0], [178.5, 146.5]]}
const ROOST := [[160.0, 24.0, 30.0], [176.0, 81.0, 26.0], [160.0, 134.0, 22.0]]          # the middle of her round (plan), and how wide
const CHECKS := [[160.0, 12.0], [171.0, 76.5], [147.0, 160.0]]
const EGG := [160.0, 177.4]
const LAST := [183.0, 160.5]                     # where she sits in the end
const CRATER := Vector2(60, 640)

var fin := ""
var egg_with: Node = null
var _told := {}
var _after := []
var _hint_t := 6.0
var _tanks: Array = []
var _shadow: Decal
var _shadow_t := -1.0
var _shadow_way := []
var _eyes: Array = []
var _egg: Node3D
var _egg_home := Vector3.ZERO
var _lotus: Node3D
var _lotus_way := PackedVector3Array()
var _lotus_i := 0
var _lotus_v := 0.0
var _lotus_at := Vector3.ZERO
var _lotus_st := {"speed": 0.0}
var _lotus_was := Vector3.ZERO
var egg_by := 0                    # the uid of whoever has it; 0: it stands at egg_at
var egg_at := Vector3.ZERO
var egg_seen := true
var eyes := 0.0                    # how far the eyes in the smoke are open


func more_shared() -> Array:
	return ["fin", "egg_by", "egg_at", "egg_seen", "eyes", "fills"]


func more_shows() -> Array:
	return ["_tank_falls", "_tanks_dry", "_send_shadow", "_lotus_comes", "_squirts", "_hold_egg", "_quiet_mountain"]


## How full they all are: whoever comes in late sees the empty ones empty, too.
var fills: Array:
	get: return _tanks.map(func(t): return snappedf(t.fill, 0.1))
	set(v):
		for i in mini(v.size(), _tanks.size()):
			if (v[i] is float or v[i] is int) and absf(_tanks[i].fill - float(v[i])) > 0.16:
				_tanks[i].fill = clampf(float(v[i]), 0.0, 1.0)
				_tanks[i]._show_fill()


## A tank opens, on every computer; the host knows who was under it.
func _tank_falls(i: int) -> void:
	if i >= 0 and i < _tanks.size():
		_tanks[i].dump()


func _tanks_dry() -> void:
	for t in _tanks:
		t.fill = 0.0
		t.refill = 1e6
var _jet_t := -1.0
var _jet_from := Vector3.ZERO


func _place() -> void:
	_check = at(160, 9.5)
	for id: String in ["west", "east"]:          # we've been here before: the ways are open
		level.break_wall(id)
	for id: String in ["gate2", "gate3"]:
		level.open_gate(id)
	if level.has_method("dawn"):
		level.dawn(1.0, 0.1)
	for d in [[118.0, 38.4], [196.0, 44.0], [203.6, 68.0], [147.4, 62.0], [172.8, 92.6], [130.0, 76.0], [184.8, 168.4], [134.4, 163.0]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[150, 11], [172, 12], [128, 30], [196, 30], [137.4, 62.2], [178, 76], [148, 92], [203, 90], [160, 112], [187.6, 124], [150.4, 162], [171, 150], [138, 158]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	beast.put(at(150, 200), 0.0)
	beast.visible = false
	beast.look_at_me = false
	for n in TANKS:
		for q in TANKS[n]:
			var t: Node = Tank.new()
			game.add_child(t)
			t.setup(game, "tank_%d_%d" % [n, _tanks.size()])
			t.global_position = at(q[0], q[1])
			t.rotation.y = 0.17 * (_tanks.size() % 4)          # (nothing by chance here: every computer builds its own)
			t.takes = float({"easy": 85.0, "normal": 120.0, "hard": 160.0}[game.difficulty])
			t.refill = float({"easy": 24.0, "normal": 30.0, "hard": 34.0}[game.difficulty])
			t.set_meta("zone", n)
			t.opens.connect(_spilled)
			game.blocks.append([t, 1.7, 1.7])
			beast.ways.shut(t.global_position, 3.4)
			_tanks.append(t)
	_burnt()
	_put_egg()
	if game.wire:                     # whoever hangs in her claws rides on it (wire.gd "sit")
		carriers.append(beast.seat)


## What she has been at: black patches, and what's left of some of Scorn's boxes.
func _burnt() -> void:
	var im := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.frequency = 0.06
	for y in 96:
		for x in 96:
			var d := Vector2(x - 47.5, y - 47.5).length() / 47.0 + n.get_noise_2d(x, y) * 0.35
			im.set_pixel(x, y, Color(0.02, 0.018, 0.016, clampf(smoothstep(1.0, 0.55, d), 0.0, 1.0) * 0.88))
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	for q in [[158.0, 27.0, 9.0], [150.0, 33.0, 7.0], [171.0, 34.0, 8.0], [142.0, 28.0, 6.0], [163.0, 40.0, 7.0]]:
		var d := Decal.new()
		d.texture_albedo = tex
		d.size = Vector3(q[2], 3.0, float(q[2]) * 1.3)
		d.cull_mask = 1
		game.add_child(d)
		d.global_position = at(q[0], q[1])
		d.rotation.y = q[0]


# ---------------------------------------------------------------- her egg: in Scorn's great hall, on a red cushion
func _put_egg() -> void:
	var p := at(EGG[0], EGG[1])
	var g: Dictionary = game.ground_under(Vector3(p.x, 28.0 + 1.6, p.z))
	p.y = (g["position"] as Vector3).y if not g.is_empty() else 28.0
	_egg_home = p + Vector3(0, 0.62, 0)
	egg_at = _egg_home
	var stand := StaticBody3D.new()
	stand.collision_layer = 1
	stand.set_meta("surface", "stone")
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 0.6, 1.0)
	cs.shape = b
	cs.position.y = 0.3
	stand.add_child(cs)
	for q: Array in [[Vector3(1.0, 0.42, 1.0), 0.21, Color(0.72, 0.70, 0.66), 0.5], [Vector3(1.08, 0.20, 1.08), 0.51, Color(0.62, 0.04, 0.05), 0.95]]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = q[0]
		var mt := StandardMaterial3D.new()
		mt.albedo_color = q[2]
		mt.roughness = q[3]
		bm.material = mt
		m.mesh = bm
		m.position.y = q[1]
		stand.add_child(m)
	game.add_child(stand)
	stand.global_position = p
	_egg = Dragon.make_egg()
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.omni_range = 5.0
	l.light_energy = 1.3
	l.position.y = 0.8
	_egg.add_child(l)
	game.add_child(_egg)
	_egg.global_position = _egg_home


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, 0.0)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(160, 9.5) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
		_ready_to_fight(mini(3, n - 1))


func _ready_to_fight(n: int) -> void:
	var r: Array = ROOST[n - 1]
	beast.visible = true
	beast.roost = at(r[0], r[1])
	if n == 3:
		beast.roost.y = 28.0
	beast.wide = float(r[2])
	beast.tanks = _tanks.filter(func(t): return t.get_meta("zone") == n)
	beast.put_air(beast.roost + Vector3(beast.wide, beast.HIGH, 0), Vector3(0, 0, -13))
	beast.look_at_me = true
	beast.downed = false
	beast.mood = "fight"
	beast.tired = 0.0
	beast._wait = 2.0
	game.calm = false


func _zone(n: int) -> void:
	var r: Array = ROOST[n - 1]
	beast.roost = at(r[0], r[1])
	if n == 3:
		beast.roost.y = 28.0
	beast.wide = float(r[2])
	beast.tanks = _tanks.filter(func(t): return t.get_meta("zone") == n)


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Find out who burnt the beach"
			hint = "Up the beach, to the black patch."
			aim = at(160, 33) + Vector3(0, 1.4, 0)
			aim_name = "The burnt patch"
			tasks = [["Look at what's left up there", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.8, "from": at(150, -120) + Vector3(0, 46, 0), "to": at(154, -84) + Vector3(0, 34, 0), "at": at(120, 260) + Vector3(0, 52, 0), "fov": 50.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. Scorn is gone, but something on his island still burns every boat that comes near. Find out what.", "s1")
			say("medic", "The mountain was quiet when we left.", "s2")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Calm the Ember Queen"
			hint = "Shoot her while she flies: she gets tired and has to land. Get out of the red."
			aim_name = ""
			tasks = []
			game.hud.tip("hunt8", "Every hit in the air makes her tired. Then she lands beside a water tank. Shoot that tank, and her fire goes out.", 10.0)
			say("sniper", "The smoke had eyes. You all saw that, right?", "w1", Vector3.INF, 0.5)
			say("engineer", "Those water tanks! If one of them empties on her, her fire's out!", "w2", _tanks[1].where(), 0.8)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "The gun terrace"
			hint = "Shoot her until she lands, then shoot the tank."
			beast.phase = 2
			_zone(2)
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "She's at the Keep"
			hint = "Two tanks up here. After that there's no more water."
			beast.phase = 3
			_zone(3)
			if beast.mood != "own":
				beast.mood = "fight"
		5:
			title = ""
			hint = ""
			aim = Vector3.INF
			_goodbye()


func _soon(secs: float, what: Callable) -> void:
	_after.append([secs, what])


func _each(dt: float) -> void:
	for q in _after.duplicate():
		q[0] = float(q[0]) - dt
		if float(q[0]) <= 0.0:
			_after.erase(q)
			(q[1] as Callable).call()
	_hint_t -= dt
	_lotus_walks(dt)
	_carry(dt)
	if _jet_t > 1.1 and fin == "dry":
		_soaked_for_good()


func _each_seen(dt: float) -> void:
	_shadow_flies(dt)
	_squirt(dt)
	_lotus_moves(dt)
	if eyes > 0.0 or not _eyes.is_empty():
		_make_eyes()
		for e in _eyes:
			(e[1] as ShaderMaterial).set_shader_parameter("open", eyes)
	_egg_goes()
	if is_instance_valid(_egg):
		(_egg.get_child(0) as GeometryInstance3D).set_instance_shader_parameter("glow", 0.7 + 0.5 * pow(maxf(0.0, sin(game.clock * 2.4)), 6.0) + 0.3 * pow(maxf(0.0, sin(game.clock * 2.4 - 0.6)), 6.0))          # (a small heart)


func _hunting(_dt: float, me: Vector3) -> void:
	var q: Vector2 = game.plan_of(me)
	if step == 1:
		_way_in(me, q)
		return
	aim_name = str(row["name"])
	_tag = "THE WATER TANK" if beast.aim_spot != Vector3.INF else "THE CRACKS IN HER CHEST"
	if fin != "":
		_last_part(me)
		return
	var far := Vector2(beast.roost.x - me.x, beast.roost.z - me.z).length()
	aim = beast.roost + Vector3(0, 3, 0) if far > 42.0 or absf(beast.roost.y - me.y) > 5.0 else Vector3.INF
	if beast.mood == "fight" and beast.air and not beast.waits and beast.carried == null and _hint_t <= 0.0:
		_hint_t = 13.0
		now("SHOOT HER! EVERY HIT MAKES HER TIRED, AND SHE HAS TO LAND", 5.0)
		if not _told.has("air%d" % step):
			_told["air%d" % step] = true
			shout("heavy", ["Shoot her down! Well, not down. Tired! Shoot her tired!", "Keep shooting! She can't fly for ever!", "One more time! Make her land!"][step - 2], beast.global_position)
	if step == 4 and beast.phase == 3 and beast.mood in ["fight", "stun"] and beast.hp <= beast.max_hp / 3.0 * 0.101:
		_no_more_water()


func _way_in(me: Vector3, q: Vector2) -> void:
	if q.y > 14.5 and not _told.has("sh1"):
		_told["sh1"] = true
		all_do("_send_shadow", [at(120, 6), at(214, 44), 2.4], false)
		say("medic", "Did a cloud just go by?", "t1", Vector3.INF, 0.4)
		say("sniper", "There are no clouds.", "t2")
	if q.y > 21.5 and not _told.has("sh2"):
		_told["sh2"] = true
		say("engineer", "This was a landing boat. Now it's a puddle.", "t3", at(158, 27))
		_soon(1.6, func() -> void:
			all_do("_send_shadow", [at(206, 48), at(108, 10), 2.0], false)
			game.shake(lead.global_position, 3.0))
	if q.y > 28.0 or me.distance_to(at(160, 33)) < 5.0:
		_meet_her()


# ---- the shadow of something with wings
func _send_shadow(a: Vector3, b: Vector3, secs: float) -> void:
	if _shadow == null:
		var im := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var u := absf(x - 63.5) / 63.5
				var v := (y - 63.5) / 63.5
				var body := smoothstep(0.07, 0.03, u - 0.03 * (1.0 - absf(v))) * smoothstep(1.0, 0.9, absf(v))
				var front := -0.30 + 0.35 * absf(u - 0.35)
				var back := 0.28 - 0.30 * u + 0.10 * absf(sin(u * PI * 3.0))
				var wing := smoothstep(front - 0.05, front + 0.02, v) * smoothstep(back + 0.05, back - 0.02, v) * smoothstep(1.0, 0.93, u)
				im.set_pixel(x, y, Color(0, 0, 0, clampf(maxf(body, wing), 0.0, 1.0) * 0.72))
		im.generate_mipmaps()
		_shadow = Decal.new()
		_shadow.texture_albedo = ImageTexture.create_from_image(im)
		_shadow.size = Vector3(30, 24, 26)
		_shadow.cull_mask = 1 | 4
		game.add_child(_shadow)
	_shadow_way = [a, b, clampf(secs, 0.5, 6.0)]
	_shadow_t = 0.0
	_shadow.visible = true
	Sfx.play3d("wing_beat", (a + b) * 0.5 + Vector3(0, 30, 0), 8.0, 0.7)


func _shadow_flies(dt: float) -> void:
	if _shadow_t < 0.0:
		return
	var was := _shadow_t
	_shadow_t += dt / float(_shadow_way[2])
	if was < 0.45 and _shadow_t >= 0.45 and game.me:
		Sfx.play3d("monster_whoosh", game.me.global_position + Vector3(0, 12, 0), 6.0, 0.6)          # (every computer hears its own)
	var a: Vector3 = _shadow_way[0]
	var b: Vector3 = _shadow_way[1]
	_shadow.global_position = a.lerp(b, _shadow_t) + Vector3(0, 4, 0)
	var d := b - a
	_shadow.rotation.y = atan2(-d.x, -d.z)
	if _shadow_t >= 1.0:
		_shadow_t = -1.0
		_shadow.visible = false


# ---------------------------------------------------------------- two eyes in the smoke
func _crater() -> Vector3:
	var c := at(CRATER.x, CRATER.y)
	c.y = 262.0
	return c


func _make_eyes() -> void:
	if not _eyes.is_empty():
		return
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float open = 0.0;
uniform float side = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.x *= side;
	p.y += p.x * 0.28;
	float lid = mix(0.02, 0.62, open) * (1.0 - p.x * p.x);
	float e = smoothstep(lid + 0.05, lid - 0.10, abs(p.y));
	float slit = smoothstep(0.05, 0.13, abs(p.x) + abs(p.y) * 0.10);
	float halo = exp(-dot(p, p) * 3.2) * 0.35 * open;
	vec3 c = mix(vec3(1.0, 0.35, 0.03), vec3(1.0, 0.80, 0.25), exp(-dot(p, p) * 2.0));
	ALBEDO = c * (e * slit * 2.4 * step(0.03, open) + halo);
	ALPHA = clamp(e * slit + halo, 0.0, 1.0);
}
"""
	var c := _crater() + Vector3(26, 42, 26)
	for s: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(26, 26)
		var mt := ShaderMaterial.new()
		mt.shader = sh
		mt.set_shader_parameter("side", s)
		q.material = mt
		m.mesh = q
		m.extra_cull_margin = 200.0
		game.add_child(m)
		m.global_position = c + Vector3(s * 17.0, 0, 0)
		_eyes.append([m, mt])


func _eye_open(k: float) -> void:
	eyes = k


func _meet_her() -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	tasks[0][1] = true
	beast.mood = "film"
	game.calls._queue.clear()
	var c := _crater() + Vector3(26, 42, 26)
	var spot := at(160, 28)
	var cam := at(160, 24) + Vector3(0, 1.8, 0)
	beast.look_at_me = false
	play_film([
		{"secs": 4.4, "from": cam, "to": cam + Vector3(0, 0.6, 0), "at": c - Vector3(0, 18, 0), "fov": 20.0, "text": "The smoke is looking at us.", "each": func(_dt: float, k: float) -> void:
			_eye_open(smoothstep(0.28, 0.50, k) * (1.0 - 0.9 * smoothstep(0.62, 0.66, k) * (1.0 - smoothstep(0.68, 0.73, k)))), "run": func() -> void:
			_soon(1.1, func() -> void:
				beast.rumble(3.0, 6.0)
				game.shake(cam, 5.0)
				game.big_sound("roar_dragon", cam + Vector3(-8, 30, -40), 2.0, 0.7))},
		{"secs": 3.4, "from": at(152, 21) + Vector3(0, 1.5, 0), "to": at(152, 20) + Vector3(0, 1.6, 0), "at": func() -> Vector3: return beast.global_position + Vector3(0, 4.5, 0), "fov": 60.0, "run": func() -> void:
			_eye_open(0.0)
			beast.visible = true
			beast.put_air(at(128, 150) + Vector3(0, 48, 0), Vector3(10, -9, 34))
			beast._leg(at(154, 34) + Vector3(0, 9, 0), Vector3(7, -2, 30), 2.7)
			beast._leg(at(170, -14) + Vector3(0, 22, 0), Vector3(10, 8, 22), 1.5)
			_soon(2.2, func() -> void:
				game.big_sound("monster_whoosh", cam + Vector3(0, 8, 0), 9.0, 0.6)
				game.shake(cam, 7.0))},
		{"secs": 4.9, "from": at(146, 14) + Vector3(0, 1.3, 0), "to": at(147.5, 15.5) + Vector3(0, 1.5, 0), "at": func() -> Vector3: return beast.global_position + Vector3(0, 5.6, 0), "fov": 66.0, "name": true, "run": func() -> void:
			put_us(at(CHECKS[0][0], CHECKS[0][1]), 0.0)
			beast._legs = []
			beast.put_air(spot + Vector3(3, 9.5, -13), Vector3(0, -5, 8))
			beast._land_yaw = PI
			beast._leg(spot, Vector3(0, -2, 0), 1.2, func() -> void:
				beast._touch_down(spot)
				beast.mood = "film"
				beast.roar(), true)}],
		func() -> void:
			_eye_open(0.0)
			beast._legs = []
			beast.visible = true
			beast._stop_act()
			if beast.air:
				beast._touch_down(spot)
			beast.put(spot, PI)
			_zone(1)
			beast.look_at_me = true
			beast.downed = false
			beast.mood = "fight"
			beast.target = lead
			beast._take_off()
			beast._wait = 3.0
			beast.calm_t = 3.0
			game.calm = false
			_begin(2))


# ---------------------------------------------------------------- water
func _spilled(tank: Node, by_: Node) -> void:
	all_do("_tank_falls", [_tanks.find(tank)], false)
	for f in fires.duplicate():                    # it puts fires out, too
		if (f["pos"] as Vector3).distance_to(tank.global_position) < tank.SPLASH + 1.0:
			f["t"] = 0.0
	_soon(0.42, func() -> void:
		for u in [game.me] + game.squad():
			if u.is_player and u.active() and u.global_position.distance_to(tank.global_position) < 3.4:
				game.note_for(u.uid, "Brrr! Cold!")
		if step >= 2 and step <= 4:
			beast.splash(tank, by_))


func on_wasted(_tank: Node, _by_: Node) -> void:
	if fin == "":
		now("SHE WASN'T UNDER IT. WAIT UNTIL SHE HAS LANDED BESIDE ONE", 4.0)


func on_soaked(_by_: Node) -> void:
	tricks += 1
	for t in _tanks:
		t.help = 0.0
	_everybody_gets(25, "splash!")
	now("HER FIRE IS OUT! SHOOT THE CRACKS IN HER CHEST!", beast.stun_t, true)
	shout("heavy", ["Bath time! Shoot the cracks in her chest!", "Ha! Soaked! Like a dog in a pond! Fire!", "Sssss! Her fire's out! Now, everybody!"][randi() % 3], beast.weak_point(), func() -> bool: return beast.mood == "stun")


func _everybody_gets(n: int, word: String) -> void:
	for u in game.people():
		game.reward(u.uid, n, word)


func on_landing(_tank: Node) -> void:
	now("SHE HAS TO LAND! OUT OF THE RED!", 2.6, true)
	if not _told.has("land%d" % step):
		_told["land%d" % step] = true
		shout("sniper", ["She's coming down! By the water tank!", "She's landing! Watch the tank!", "Down she comes!"][step - 2], beast.by_tank.where())


func on_down(tank: Node) -> void:
	if fin != "":
		now("NO WATER LEFT. KEEP AWAY FROM HER FIRE UNTIL LOTUS IS HERE", 5.0)
	elif tank and tank.full():
		now("SHOOT THE WATER TANK ABOVE HER!", beast.stay, true)
		shout("engineer", ["Now! Shoot the water tank! The tank!", "She's right under it! Shoot the tank!", "The tank! Quick, before she's off again!"][randi() % 3], tank.where(), func() -> bool: return not beast.air and beast.mood == "fight")
	else:
		now("THAT TANK IS EMPTY. HOLD ON UNTIL SHE FLIES AGAIN", 4.0)


func on_up() -> void:
	now("SHE'S UP AGAIN. SHOOT HER, AND SHE'LL COME BACK DOWN", 4.0)
	_hint_t = 12.0


func on_grabbed(who: Node) -> void:
	if Settings.has_arg("probe"):
		print("QUEEN has peer %d (%s)" % [who.peer, who.call_sign])
	if who.is_player:
		now_for(who, "SHE'S GOT YOU! SHOOT HER AND SHE LETS GO!", 5.0, true)
	if who == game.me and game.people().size() == 1:
		shout("medic", "She's got you! Hang on! Shoot her, she'll put you down!", Vector3.INF, func() -> bool: return beast.carried != null)
	else:
		shout("medic", "She's flying off with %s! Shoot!" % who.call_sign, who.global_position, func() -> bool: return beast.carried != null)


func on_ouch(who: Node) -> void:
	if who.is_player:
		now_for(who, "THAT HURT! SHE'S PUTTING YOU DOWN", 2.5, true)


# ---------------------------------------------------------------- between the phases
func give_up(all := false) -> void:
	var everybody: bool = game.wire == null or all
	if is_instance_valid(beast) and everybody:
		beast.let_go()
	var was := fin
	super.give_up(all)
	if step == 4 and was != "" and everybody:                    # so near the end: that part goes on
		if was == "dry":
			beast._legs = []
			beast.mood = "fight"
			_sit_down_there()


func _phase_over(n: int) -> void:
	beast.roar()
	if n == 1:
		game.hud.banner("She's had enough of the beach", "")
		shout("sniper", "She's going up! To the gun terrace!", at(176, 84))
	else:
		game.hud.banner("She's flying to the Keep", "")
		shout("sniper", "She's flying to the Keep! She always looks at the Keep!", at(160, 160))
	_soon(3.0, func() -> void: _fly_on(n))


## She flies up, and you're there: nobody has to run after her for a minute with nothing to shoot at.
func _fly_on(n: int) -> void:
	dangers.clear()
	beast._stop_act()
	beast._legs = []
	beast.mood = "film"
	if not beast.air:
		beast._take_off()
	_zone(n + 1)
	var me: Vector3 = lead.global_position
	var to: Vector3 = beast.roost + Vector3(-beast.wide * 0.6, beast.HIGH + 4.0, beast.wide * 0.8)
	var there := at(CHECKS[n][0], CHECKS[n][1])
	var d: Vector3 = (to - beast.global_position) * Vector3(1, 0, 1)
	beast._leg(beast.global_position + d * 0.35 + Vector3(0, 14, 0), d.normalized() * 15.0 + Vector3(0, 4, 0), 2.4)
	beast._leg(to, d.normalized() * 13.0, 3.6)
	var back: Vector3 = (there - beast.roost) * Vector3(1, 0, 1)
	back = back.normalized() if back.length() > 3.0 else Vector3(0, 0, 1)
	play_film([
		{"secs": 2.6, "from": me + Vector3(0, 2.2, 0), "to": me + Vector3(0, 3.0, 0), "at": func() -> Vector3: return beast.global_position + Vector3(0, 4, 0), "fov": 62.0},
		{"secs": 3.2, "from": there + back * 5.0 + Vector3(0, 2.6, 0), "to": there + back * 4.4 + Vector3(0, 2.9, 0), "at": func() -> Vector3: return beast.global_position + Vector3(0, 4, 0), "fov": 66.0, "text": ["", "Up to the gun terrace.", "The Keep. She always looks at the Keep."][n], "run": func() -> void:
			for u in [game.me] + game.squad():
				if u.downed:
					u.get_up(1.0)
			put_us(there, atan2(back.x, back.z))}],
		func() -> void:
			beast.mood = "fight"
			beast.calm_t = 1.5
			beast._wait = 1.5
			beast.tired = 0.0
			_hint_t = 0.0
			_begin(n + 2))


# ---------------------------------------------------------------- the last bucket
func _no_more_water() -> void:
	fin = "dry"
	beast.let_go()
	beast._stop_act()
	beast._legs = []
	beast.ask("sit", 0.0, 0.5)
	beast.ask("lid", 0.05)
	beast.stun_t = 0.0
	beast.open_t = 0.0
	dangers.clear()
	all_do("_tanks_dry")                           # her last fire has boiled them dry
	beast.tanks = []
	game.hud.banner("The tanks are empty", "She won't let anybody near the Keep.")
	beast.fly_to(at(LAST[0], LAST[1]) + Vector3(-3, 8, 14), func() -> void:
		_sit_down_there())
	_soon(1.5, func() -> void: say("hq", "The tanks are dry. Hold on. Somebody down here has heard you need a bucket of water.", "h1"))
	_soon(5.0, func() -> void: _call_lotus())


## She lands in front of the Keep and guards it.
func _sit_down_there() -> void:
	var p := beast.ways.near(at(LAST[0], LAST[1]))
	p.y = level.ground_at(p.x, p.z)
	beast.mood = "fight"
	beast._land_yaw = PI * 0.5
	if not beast.air:
		beast._take_off()
		beast._land_yaw = PI * 0.5
	beast._leg(p, Vector3(0, -2, 0), 1.6, func() -> void:
		beast._touch_down(p)
		beast.stay = 1e6
		beast._wait = 2.0, true)


func _call_lotus() -> void:
	if _lotus:
		return
	all_do("_lotus_comes")
	var from := at(160, 128)
	_lotus_at = at(163.5, 161.2)
	_lotus_way = level.path(level.near(from), level.near(_lotus_at))
	if _lotus_way.is_empty():
		_lotus_way = PackedVector3Array([from, at(160, 141), at(160, 159), _lotus_at])
	_lotus_i = 0
	game.big_sound("monster_whoosh", from, -4.0, 1.4)
	game.hud.banner("Lotus is coming!", "She's bringing the last bucket. Meet her at the top of the grand stair.")
	say("medic", "Lotus! It's Lotus! She's got a trunk full of water!", "l1", from, 0.9)


func _lotus_comes() -> void:
	if _lotus:
		return
	_lotus = Animals.build("elephant", 1)
	game.add_child(_lotus)
	_lotus.global_position = at(160, 128)
	_lotus_was = _lotus.global_position
	mover("lotus", _lotus)


## Her legs and her trunk (every computer).
func _lotus_moves(dt: float) -> void:
	if _lotus == null:
		return
	if _only_seen():
		_lotus_v = lerpf(_lotus_v, Vector2(_lotus.global_position.x - _lotus_was.x, _lotus.global_position.z - _lotus_was.z).length() / maxf(dt, 0.001), minf(1.0, dt * 6.0))
		_lotus_was = _lotus.global_position
	_lotus_st["speed"] = _lotus_v
	_lotus_st["trumpet"] = _jet_t >= 0.0
	Animals.animate(_lotus, _lotus_st, dt)


func _lotus_walks(dt: float) -> void:
	if _lotus == null:
		return
	var want := 0.0
	if _lotus_i < _lotus_way.size():
		var to := _lotus_way[_lotus_i] - _lotus.global_position
		to.y = 0.0
		if to.length() < 1.0:
			_lotus_i += 1
		else:
			want = 3.4
			_lotus.global_position += to.normalized() * _lotus_v * dt
			_lotus.rotation.y = lerp_angle(_lotus.rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 3.0))
		if _lotus_i >= _lotus_way.size() and fin == "dry":
			game.uses.append({"id": "lotus", "pos": _lotus.global_position + Vector3(0, 0.9, 0), "r": 4.6, "text": "Hold E: now, Lotus!", "secs": 0.7, "mark": "Lotus", "job": "hold E beside her"})
			now("LOTUS HAS THE WATER. GO TO HER AND HOLD E!", 12.0, true)
			say("engineer", "Go and tell Lotus when! She's a professional.", "l2", _lotus.global_position, 0.6)
	elif is_instance_valid(beast):
		var d := beast.global_position - _lotus.global_position
		_lotus.rotation.y = lerp_angle(_lotus.rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 2.5))
	var g: Dictionary = game.ground_under(_lotus.global_position + Vector3(0, 1.2, 0))
	if not g.is_empty():
		_lotus.global_position.y = lerpf(_lotus.global_position.y, (g["position"] as Vector3).y, minf(1.0, dt * 9.0))
	_lotus_v = move_toward(_lotus_v, want, dt * 4.0)


func _squirts() -> void:
	_jet_t = 0.0


## All of it, in one go, out of a trunk.
func _squirt(dt: float) -> void:
	if _jet_t < 0.0 or _lotus == null:
		return
	_jet_t += dt
	var from := _lotus.global_position + Vector3(0, 3.0, 0) + Vector3(-sin(_lotus.rotation.y), 0, -cos(_lotus.rotation.y)) * 2.2
	var to := beast.weak_point() + Vector3(0, 0.8, 0)
	if _jet_t > 0.35 and _jet_t < 1.9 and game.fx:
		for i in 16:
			var t := 0.75
			var v := (to - from) / t + Vector3(0, 0.5 * 9.8 * t, 0)
			var s := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
			game.fx._spark(from + s * 0.12, v + s * 0.9, t * randf_range(0.95, 1.2), 0.20, 1.1, Color(0.72, 0.90, 1.0), 1.0, 0.0, 0.05, 0.4)
			if i < 8:
				game.fx._puff(from + s * 0.15, v + s * 0.7, Color(0.72, 0.88, 0.99, 0.75), 0.4, randf_range(1.1, 1.9), t, -9.8, 0.0, 0.0, 2.0)
	if _jet_t > 2.2:
		_jet_t = -1.0


func _soaked_for_good() -> void:
	fin = "egg"
	tricks += 1
	dangers.clear()
	beast.soak(0.0)
	beast.tricked = false
	beast.mood = "own"
	beast.downed = true
	beast.open_t = 0.0
	beast.doing = "rest"
	beast.aim_spot = Vector3.INF
	game.calm = true
	_everybody_gets(25, "splash!")
	now("HER FIRE IS OUT, AND SHE'S TOO TIRED TO FLY", 6.0, true)
	_soon(3.0, func() -> void:
		beast.ask("sit", 0.35, 1.5)
		beast.look_at_me = false
		say("sniper", "Hold your fire. She isn't looking at us. She's looking at the Keep.", "e1", at(160, 170), 0.1)
		say("medic", "Listen. Something's knocking in there.", "e2", _egg_home, 0.1)
		say("hq", "I've found Scorn's diary. \"Day twelve. Took the big warm egg from the mountain. It looks good in the hall.\" Oh, you didn't.", "e3")
		game.hud.banner("Her egg is in the Keep", "Scorn stole it. Fetch it, and give it back to her.")
		title = "Give her egg back"
		hint = "It's in the great hall, on a red cushion. Through the big door."
		tasks = [["Fetch the egg from the great hall", false, "hold E there"], ["Give it to the Ember Queen", false, "she won't hurt you now"]]
		_egg_job())


func _egg_job() -> void:
	job_gone("egg")
	game.uses.append({"id": "egg", "pos": egg_at + Vector3(0, 0.3, 0), "r": 2.7, "text": "Hold E: pick up the egg", "secs": 1.0, "mark": "The egg", "job": "hold E, then carry it out"})


func _last_part(me: Vector3) -> void:
	aim = Vector3.INF
	match fin:
		"dry":
			if _hint_t <= 0.0:
				_hint_t = 14.0
				if _lotus == null or _lotus_i < _lotus_way.size():
					now("NO WATER LEFT. KEEP AWAY FROM HER FIRE UNTIL LOTUS IS HERE", 5.0)
				else:
					now("LOTUS HAS THE WATER. GO TO HER AND HOLD E!", 7.0, true)
		"egg":
			beast.look_spot = _egg_home
		"carry":
			if egg_with and _hint_t <= 0.0:
				_hint_t = 15.0
				now("GO TO HER, SLOWLY, AND HOLD E", 6.0)


func _used(u: Dictionary) -> void:
	match str(u["id"]):
		"lotus":
			job_gone("lotus")
			all_do("_squirts", [], false)
			game.big_sound("water_fall", _lotus.global_position + Vector3(0, 3, 0), 2.0, 1.2)
			shout("heavy", "Now, Lotus! NOW!")
		"egg":
			job_gone("egg")
			egg_with = by()
			fin = "carry"
			if tasks.size() > 0:
				tasks[0][1] = true
			egg_by = int(egg_with.uid)
			if Settings.has_arg("probe"):
				print("QUEEN's egg: peer %d has it" % egg_with.peer)
			game.sound("hit/wood", egg_at, -2.0, 0.6)
			game.note_for(egg_by, "It's warm. You can feel it knocking")
			say("medic", "You've got it. Both hands. Walk, don't run.", "c1", Vector3.INF, 0.0)
			_soon(1.2, func() -> void:
				beast.ask("sit", 0.0, 1.6)
				beast.ask("lid", 0.1, 1.0))
			_give_job()
		"give":
			if egg_with == null or by() != egg_with:
				return
			job_gone("give")
			fin = "given"
			if tasks.size() > 1:
				tasks[1][1] = true
			beast.downed = false
			beast.mood = "own"
			beast.tricked = true
			egg_with = null
			egg_by = 0
			egg_at = _on_floor(_by(beast.global_position + beast.look() * 11.3))
			beast.phase = 3
			beast._phase_done()


func _give_job() -> void:
	job_gone("give")
	game.uses.append({"id": "give", "pos": _by(beast.global_position + beast.look() * 7.6) + Vector3(0, 0.8, 0), "r": 4.2, "text": "Hold E: give her the egg", "secs": 1.6, "mark": "The Ember Queen", "job": "give her the egg"})


## Whoever has the egg holds it in both arms: no shooting, no running. Down? Then it lies there and waits.
func _carry(_dt: float) -> void:
	if fin == "given" or not is_instance_valid(_egg):
		return
	if fin == "carry" and (egg_with == null or not is_instance_valid(egg_with) or not egg_with.active() or not egg_with.is_player):          # (a friend who has gone home: his soldier plays on by itself, and that one can't give it back)
		if is_instance_valid(egg_with):
			egg_at = _on_floor(beast.room_by(egg_with.global_position))          # (where somebody can get at it)
		egg_with = null
		egg_by = 0
		fin = "egg"
		job_gone("give")
		_egg_job()
		return
	if egg_with == null:
		return
	var near: bool = egg_with.global_position.distance_to(beast.global_position) < 24.0 and absf(egg_with.global_position.y - beast.global_position.y) < 4.0 and (_told.has("sees") or game.clear_line(egg_with.eye(), beast.eye()))          # (once she has seen it, a lamp post in between changes nothing)
	beast.ask("bow", 1.0 if near else 0.0, 1.6)
	beast.look_spot = egg_with.global_position + Vector3(0, 0.8, 0)
	if near and not _told.has("sees"):
		_told["sees"] = true
		beast.voice("dragon_purr", 4.0)
		say("sniper", "She's seen it. Don't make any sudden moves.", "c2", Vector3.INF, 0.0)


## Right on the stones: the walking map lies a hand's breadth higher.
func _on_floor(p: Vector3) -> Vector3:
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.6, 0))
	return g["position"] if not g.is_empty() else p


## In whose arms it is, or where it stands (every computer). Both hands full: no shooting, no running; that's for his own computer.
func _egg_goes() -> void:
	if not is_instance_valid(_egg):
		return
	_egg.visible = egg_seen
	var u: Node = game.by_uid(egg_by) if egg_by != 0 else null
	if u == null:
		_egg.global_position = egg_at
		_egg.rotation = Vector3.ZERO
		return
	if game.wire == null or not game.wire.not_mine(u):
		for k in ["fire", "ads", "sprint"]:
			u.ctl[k] = false
	var y := float(u.ctl["yaw"])
	var f := Vector3(-sin(y), 0, -cos(y))
	_egg.global_position = u.global_position + f * 0.95 + Vector3(0, lerpf(0.34, 0.05, u.crouch) + 0.03 * sin(game.clock * 7.0) * minf(1.0, u.speed), 0)
	_egg.rotation = Vector3(0.10, y, 0.05 * sin(game.clock * 3.5))


## You don't see your gun either.
func _process(_dt: float) -> void:
	if egg_by != 0 and game.me and egg_by == int(game.me.uid) and game.view:
		game.view.visible = false


func _beaten() -> void:
	_begin.call_deferred(5)


# ---------------------------------------------------------------- she stops, she looks at every one of you, and she flies home
func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	fires.clear()
	beast.let_go()
	beast._stop_act()
	beast._legs = []
	beast.mood = "film"
	beast.downed = true
	beast.doing = "rest"
	beast.air = false
	beast.glow = 0.5
	beast.look_at_me = false
	beast.look_spot = Vector3.INF
	for k in [["sit", 0.0], ["bow", 1.0], ["lid", 0.35]]:
		beast.ask(k[0], k[1], 0.6)
	var p := beast.ways.near(at(LAST[0], LAST[1]))
	beast.put(p, PI * 0.5)
	var b := beast.global_position
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var head := b + f * 7.4
	egg_with = null
	egg_by = 0
	egg_at = _on_floor(_by(b + f * 11.3 - side * 0.5))
	var line_up := func() -> void:
		_stand_round(b + f * 14.5 + side * 0.5, side, b + Vector3(0, 3, 0))
	var watch := {"t": 0.0}
	play_film([
		{"secs": 4.8, "from": at(173.5, 155.0) + Vector3(0, 1.55, 0), "to": at(173.3, 155.7) + Vector3(0, 1.4, 0), "at": func() -> Vector3: return beast.eye().lerp(egg_at, 0.55) + Vector3(0, 0.6, 0), "fov": 60.0, "text": "It's warm. It's all right. It's hers.", "run": func() -> void:
			line_up.call()
			beast.voice("dragon_purr", 5.0)
			_soon(2.2, func() -> void: beast.ask("lid", 0.75, 0.5))
			_soon(3.4, func() -> void: beast.ask("lid", 0.1, 0.4))},
		{"secs": 5.2, "from": b + f * 15.5 - side * 5.5 + Vector3(0, 1.9, 0), "to": b + f * 15.0 - side * 4.4 + Vector3(0, 2.0, 0), "at": func() -> Vector3: return beast.eye() + Vector3(0, 0.2, 0), "fov": 56.0, "text": "She looks at every one of you.", "each": func(dt: float, k: float) -> void:
			watch["t"] = float(watch["t"]) + dt
			var us: Array = [game.me] + game.squad()
			var u: Node = us[clampi(int(k * us.size()), 0, us.size() - 1)]
			beast.look_spot = u.eye(), "run": func() -> void:
			beast.ask("bow", 0.45, 1.2)
			beast.look_at_me = true
			beast.target = lead
			egg_seen = false
			beast.holding = 1.0
			all_do("_hold_egg")},
		{"secs": 5.0, "from": b + f * 18.0 - side * 7.0 + Vector3(0, 1.7, 0), "to": b + f * 18.5 - side * 7.4 + Vector3(0, 2.4, 0), "at": func() -> Vector3: return beast.global_position + Vector3(0, 4.5, 0), "fov": 64.0, "run": func() -> void:
			beast.look_at_me = false
			beast.look_spot = Vector3.INF
			beast.ask("bow", 0.0, 0.5)
			beast.ask("lid", 0.05)
			_soon(0.5, func() -> void:
				beast._take_off()
				beast._leg(b + Vector3(0, 15, 0) + f * 6.0, f * 6.0 + Vector3(0, 6, 0), 1.7)
				beast._leg(b + Vector3(-38, 27, 9), Vector3(-14, 6, -8), 2.7)
				beast._leg(_crater() + Vector3(20, 14, 20), Vector3(-10, 0, -30), 9.0))},
		{"secs": 6.0, "from": b + f * 12.0 + Vector3(0, 21.5, 0), "to": b + f * 12.0 + Vector3(0, 23.0, 0), "at": _crater() + Vector3(20, -6, 0), "fov": 26.0, "text": "And the mountain goes quiet.", "run": func() -> void:
			beast.visible = true
			var c := _crater() + Vector3(16, 18, 30)
			beast.put_air(c + Vector3(150, 34, 230), Vector3(-20, -4, -34))
			beast._leg(c, Vector3(-3, -3, -5), 4.4)
			_soon(4.3, func() -> void:
				beast.visible = false
				game.big_sound("roar_dragon", game.cam.global_position + Vector3(-10, 10, -30), -4.0, 1.1))
			all_do("_quiet_mountain")}],
		func() -> void:
			beast.mood = "gone"
			beast.visible = false
			game.fighters.erase(beast)
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("medic", "Look at her. She only wanted her egg.", "g1", Vector3.INF, 0.1)
	say("heavy", "She looked at me. Right at me. I think she likes me.", "g2", Vector3.INF, 0.2)
	say("sniper", "She looks at sheep like that.", "g3", Vector3.INF, 0.0)


## In her hand now, against her chest.
func _hold_egg() -> void:
	var n := Dragon.make_egg()
	for h in beast._hits:
		if h["part"] == "ForeR":
			(h["node"] as Node3D).add_child(n)
			n.position = Vector3(-0.10, 1.05, -0.55)
			n.rotation = Vector3(PI * 0.8, 0, 0)


func _quiet_mountain() -> void:
	var far: Node = level.get("far_") if level.get("far_") is Node else null
	var smoke := far.get_node_or_null("Smoke") as MultiMeshInstance3D if far else null
	if smoke == null:
		return
	var n := smoke.multimesh.instance_count
	var tw := smoke.create_tween()                 # thinner and thinner
	tw.tween_interval(1.2)
	tw.tween_property(smoke.multimesh, "visible_instance_count", 0, 3.6).from(n)


# ---------------------------------------------------------------- the screen: how tired she is
func paint_over(hud: Node, sz: Vector2) -> void:
	super.paint_over(hud, sz)
	if step < 2 or step > 4 or fin != "" or beast.mood != "fight" or not beast.air or beast.waits:
		return
	var w := 120.0
	var x := sz.x * 0.5 + minf(560.0, sz.x * 0.36) * 0.5 + 16.0
	var y := 88.0
	var draw: Control = hud.draw
	draw.draw_rect(Rect2(x - 3, y - 2, w + 6, 16), Color(0, 0, 0, 0.62))
	draw.draw_rect(Rect2(x, y, w, 12), Color(0.10, 0.14, 0.18, 0.85))
	draw.draw_rect(Rect2(x, y, w * beast.tired, 12), Color(0.35, 0.75, 1.0))
	hud._txt(Vector2(x + w * 0.5, y - 9.0), "TIRED", 15, Color(0.55, 0.85, 1.0), HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- the test player
func _auto() -> Vector3:
	if fin in ["egg", "carry", "dry"] and danger_at(game.me.global_position, 0.8).is_empty():
		for u in game.uses:
			if str(u["id"]) in ["lotus", "egg", "give"]:
				auto_runs = true
				return _by(u["pos"])
	return super._auto()


func _auto_fight(me: Vector3) -> Vector3:
	var c: Vector3 = beast.roost
	if absf(c.y - me.y) > 5.0 or Vector2(c.x - me.x, c.z - me.z).length() > 34.0:
		auto_runs = beast.waits
		return _by(_tanks_mid())
	if beast.air:
		return me
	if beast.aim_spot != Vector3.INF and beast.by_tank and not _in_the_open(beast.aim_spot):          # she's in the line of fire: round to the other side of the tank
		var t: Vector3 = beast.by_tank.global_position
		var o: Vector3 = (t - beast.global_position) * Vector3(1, 0, 1)
		return _by(t + o.normalized() * 11.0)
	return super._auto_fight(me)


func _tanks_mid() -> Vector3:
	var t: Array = _tanks.filter(func(q): return q.get_meta("zone") == clampi(step - 1, 1, 3))
	return (t[0].global_position + t[t.size() - 1].global_position) * 0.5 if not t.is_empty() else beast.roost
