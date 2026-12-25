extends Node3D
## Everything that flies, bangs and bleeds: bullets, tracers, rockets, grenades, bomb packs, fuel drums, explosions, blood.
## Bullets arrive at once (nothing here is farther than 250 m); the tracer you see runs along the same line.

const G := preload("res://scripts/line/guns.gd")

const HIT_MASK := 1 | 4 | 64 | 512       # the world, people, glass, wrecks
const RANGE := 300.0
const TRACERS := 56
const POOLS := 48                 # blood on the ground
const GIB_LIFE := 26.0
const THUMP := {"rifle": "rifle", "smg": "smg", "mg": "mg", "sniper": "sniper", "shotgun": "hmg", "pistol": "smg", "p45": "smg", "p57": "rifle", "wheel": "sniper", "gl40": "hmg"}

var game: Node
var _q := PhysicsRayQueryParameters3D.new()
var _tr: Array[MeshInstance3D] = []
var _tr_data: Array = []          # [from, dir, length, travelled]
var _tr_next := 0
var _flying: Array = []           # grenades and rockets: dictionaries
var _packs: Array = []            # planted bomb packs: {node, owner, pos, body}
var drums: Array = []             # {node, body, pos, hp, burn, id}
var _drum_n := 0
var _pools: Array[Decal] = []
var _pool_next := 0
var _gibs: Array = []             # [RigidBody3D, dies at]
var _blood_tex: ImageTexture
var _drum_mesh: ArrayMesh
var _drum_mats: Array = []


func setup(g: Node) -> void:
	game = g
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.013, 0.013, 1.0)
	for team in 2:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.45, 0.25) if team == 0 else Color(1.0, 0.86, 0.55)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 5.0
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_drum_mats.append(mat)
	for i in TRACERS:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_tr.append(m)
		_tr_data.append(null)


# ---------------------------------------------------------------- bullets
func fire(who: Node, s: Dictionary, spread_deg: float) -> void:
	fire_from(who, s, spread_deg, who.eye(), who.look(), game.my_muzzle() if who == game.me else who.muzzle())


## Wi-Fi: a shot from another computer. On the host it is a friend's: `dirs` = where each bullet went, `back` = the moment the friend
## saw, and everybody is where they were then (wire.gd back_then).
func fire_for(who: Node, s: Dictionary, from: Vector3, dirs: PackedVector3Array, back: float, mz: Node3D = null) -> void:
	if mz == null:
		mz = who.muzzle()
	_bang(who, s, from, mz)
	var tip: Vector3 = mz.global_position
	var g: Dictionary = s["g"]
	for i in dirs.size():
		_bullet(who, s, from, dirs[i], tip, i == 0 or i % 3 == 0, back)
	who.fired_t = 0.12
	who.shot_count += 1
	who.kick = Vector2.ZERO
	if g.has("projectile"):
		push_warning("a friend's projectile came as a bullet")


## The same from somewhere else than your own eyes: a gun fixed to the ground.
func fire_from(who: Node, s: Dictionary, spread_deg: float, from: Vector3, dir: Vector3, mz: Node3D) -> void:
	var g: Dictionary = s["g"]
	var tip := mz.global_position if mz else from + dir * 0.6
	_bang(who, s, from, mz)
	if g.has("projectile") and not game.clear_line(tip, tip + dir * 1.6) and game.clear_line(from, from + dir * 2.6):
		tip = from + dir * 0.6                  # your eyes are over the sandbags but the tube isn't: it doesn't blow up in your face
	if str(g.get("projectile", "")) == "shell40":
		_lob40(who, _bend(dir, spread_deg), tip, g)
		return
	if g.has("projectile"):
		_launch(who, _bend(dir, spread_deg), tip, g)
		return
	var w: Node = game.wire
	var dirs := PackedVector3Array()
	for i in int(g.get("pellets", 1)):
		var d := _bend(dir, spread_deg)
		_bullet(who, s, from, d, tip, i == 0 or i % 3 == 0)
		if w and not w.host:
			dirs.append(d)
	if w and not w.host:          # a friend's own shot: seen and heard here at once, and the host says what it did
		w.i_fired(from, dirs)


## The flash, the noise, and who hears it.
func _bang(who: Node, s: Dictionary, from: Vector3, mz: Node3D) -> void:
	var g: Dictionary = s["g"]
	var tip: Vector3 = mz.global_position if mz else from
	if game.fx and not (who == game.me and mz and mz == game.my_muzzle() and game.view.get("fx") != null):       # your own flash, smoke and cases: view_fx.gd
		game.fx.muzzle_flash(mz if mz else who, 0.5 if str(s["id"]) == "pistol" else 0.8)
	var quiet := bool(g.get("quiet", false))
	var snd := "quiet" if quiet else str(g["snd"])
	var less := 0.0
	if snd != "" and not game.bank.has("guns/%s_near" % snd):          # (not recorded yet: the nearest thing we have)
		less = -13.0 if quiet else 0.0
		snd = str(g["snd"]) if quiet and game.bank.has("guns/%s_near" % g["snd"]) else "pistol"
	if snd != "":
		if who == game.me:
			game.bank.play_flat("guns/%s_near" % snd, less)
			if not quiet:
				Sfx.play2d(str(THUMP.get(str(s["id"]), "rifle")), -11.0)      # the low thump you feel in your shoulder
		else:
			game.bank.gun(snd, tip)
	game.noise(from, float(g["loud"]), who)
	if g.has("projectile") and str(g["projectile"]) != "shell40":
		if who == game.me:
			game.bank.play_flat("big/rocket_close", -10.0, 1.25)
		else:
			game.bank.play("big/rocket_close", tip, -8.0, 1.25)


static func _bend(dir: Vector3, deg: float) -> Vector3:
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up := side.cross(dir)
	var r := deg_to_rad(deg) * sqrt(randf())
	var a := randf() * TAU
	return (dir + side * cos(a) * r + up * sin(a) * r).normalized()


func _bullet(who: Node, s: Dictionary, from: Vector3, dir: Vector3, tip: Vector3, tracer: bool, back := -1.0) -> void:
	var g: Dictionary = s["g"]
	var w: Node = game.wire
	var looks: bool = w != null and not w.host          # a friend's computer: only what it looks like, the host decides
	var then: Dictionary = w.back_then(who, from, dir, back) if back >= 0.0 else {}          # {who, at, d}: who stood in the way on the friend's screen
	var struck := 0                                       # what others see at the end of it: 0 nothing, 1 a wall, 2 somebody
	var space := get_world_3d().direct_space_state
	_q.from = from
	_q.to = from + dir * RANGE
	_q.collision_mask = HIT_MASK
	var skip: Array[RID] = [who.get_rid()]
	var end := _q.to
	for tries in (6 if back < 0.0 else 40):
		_q.exclude = skip
		var hit := space.intersect_ray(_q)
		if not then.is_empty() and (hit.is_empty() or from.distance_to(hit["position"]) > float(then["d"])):
			var v: Node = then["who"]
			end = then["seen"]
			struck = 2
			if "pierced" in v:
				v.pierced = float(g.get("pierce", 0.0))
			v.take_hit(float(g["dmg"]) * G.falloff(g, float(then["d"])), from, int(who.uid), then["at"], "bullet")
			bleed_at(then["at"], dir, 1.0)
			break
		if hit.is_empty():
			break
		var body: Object = hit["collider"]
		if back >= 0.0 and body is CharacterBody3D and "guns" in body:          # where he is now doesn't count
			skip.append(hit["rid"])
			continue
		var p: Vector3 = hit["position"]
		if body is CollisionObject3D and ((body as CollisionObject3D).collision_layer & 64) != 0:
			game.level.break_glass(body, p)
			if w and w.host:
				w.glass(body, p)
			game.bank.play("break/glass", p, -4.0)
			skip.append(hit["rid"])
			continue
		if body.has_meta("of") and is_instance_valid(body.get_meta("of")) and body.get_meta("of").alive:
			body = body.get_meta("of")          # the outside of a car or truck
		if body.has_method("take_hit") and (body.collision_layer & 512) == 0:
			if int(body.team) == int(who.team) or not body.alive:
				skip.append(hit["rid"])       # no friendly fire: the bullet goes past
				continue
			end = p
			struck = 2
			if looks:
				if "guns" in body and not (body.kit.has("plates") and p.y - body.global_position.y < 1.48):
					bleed_at(p, dir, 1.0)
				elif game.fx:
					game.fx.impact(p, -dir, "metal", 0.3)
				break
			var d := from.distance_to(p)
			if "pierced" in body:              # the 5.7 mm goes through armour
				body.pierced = float(g.get("pierce", 0.0))
			body.take_hit(float(g["dmg"]) * G.falloff(g, d), from, int(who.uid), p, "bullet")
			if body.kit_id in ["beast", "thing"]:          # monsters don't bleed, in no version (thing: a bell)
				if game.fx:
					game.fx.impact(p, hit["normal"], "rock" if body.kit_id == "beast" else "metal", 0.35)
				break
			bleed_at(p, dir, 1.0)
			break
		end = p
		struck = 1
		var drum = body.get_meta("drum") if body.has_meta("drum") else null
		if drum != null and not looks:
			hurt_drum(drum, float(g["dmg"]), who)
		_mark(body, p, hit["normal"], g)
		break
	if tracer:
		_tracer(tip, end, int(who.team))
		if w and w.host:
			w.shot(who, str(s["id"]), end, struck)
	if not looks:
		_close_calls(who, from, end)


## Wi-Fi, a friend's computer: somebody else fired (wire.gd). `first` = the shot itself, not one more pellet of it.
func show_shot(who: Node, s: Dictionary, end: Vector3, struck: int, first: bool) -> void:
	var mz: Node3D = who.muzzle()
	var from: Vector3 = who.eye()
	if first:
		_bang(who, s, from, mz)
		who.fired_t = 0.12
		if "shot_count" in who:          # (the armoured car has none)
			who.shot_count += 1
	_tracer(mz.global_position if mz else from, end, int(who.team))
	var dir := (end - from).normalized()
	if struck == 2:
		bleed_at(end, dir, 1.0)
	elif struck == 1 and game.near_camera(end, 80.0):
		_q.from = end - dir * 0.6
		_q.to = end + dir * 0.4
		_q.collision_mask = 1 | 512
		_q.exclude = [] as Array[RID]
		var hit := get_world_3d().direct_space_state.intersect_ray(_q)
		if not hit.is_empty():
			_mark(hit["collider"], hit["position"], hit["normal"], s["g"])
	_close_calls(who, from, end)


func _mark(body: Object, p: Vector3, n: Vector3, g: Dictionary) -> void:
	var surf := str(body.get_meta("surface", "stone"))
	var look: String = {"stone": "concrete", "gravel": "dirt", "glass": "concrete", "ice": "concrete"}.get(surf, surf)
	if game.fx:
		game.fx.impact(p, n, look, clampf(float(g["dmg"]) / 90.0, 0.2, 0.7))
	var snd: String = {"metal": "hit/metal", "wood": "hit/wood", "water": "", "sand": "", "grass": "", "snow": "", "mud": ""}.get(surf, "hit/stone")
	if snd != "" and game.near_camera(p, 45.0):
		game.bank.play(snd, p, 0.0, 1.5 if snd == "hit/stone" else 1.1)


## Bullets that pass close: brains duck, and you hear the crack.
func _close_calls(who: Node, a: Vector3, b: Vector3) -> void:
	for u in game.fighters:
		if int(u.team) == int(who.team) or not u.active():
			continue
		var c: Vector3 = u.chest()
		var near := Geometry3D.get_closest_point_to_segment(c, a, b)
		var d := near.distance_to(c)
		if d < 2.2:
			u.suppressed = minf(1.0, u.suppressed + (0.34 if d < 1.0 else 0.16))
			if u.last_shooter == 0 or game.clock - u.last_hit_t > 3.0:
				u.last_hit_from = a
			if u == game.me and d > 0.3:
				Sfx.play3d("crack", near, -11.0)
				game.on_shot_at(who)


func _tracer(a: Vector3, b: Vector3, team: int) -> void:
	var l := a.distance_to(b)
	if l < 4.0:
		return
	var m := _tr[_tr_next]
	var skip := minf(2.2, l * 0.3)          # not from right in front of your eyes
	_tr_data[_tr_next] = [a + (b - a) / l * skip, (b - a) / l, l - skip, 0.0]
	m.material_override = _drum_mats[team]
	m.visible = false
	_tr_next = (_tr_next + 1) % TRACERS


# ---------------------------------------------------------------- things that fly
func _launch(who: Node, dir: Vector3, tip: Vector3, g: Dictionary) -> void:
	var n := _stick(0.05, 0.5, Color(0.2, 0.22, 0.18))
	add_child(n)
	n.global_position = tip
	n.look_at(tip + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	var trail = game.fx.attach_trail(n, "rocket") if game.fx else null
	_up({"node": n, "vel": dir * 75.0, "kind": "rocket", "who": who, "team": int(who.team), "t": 6.0, "drop": 1.0,
		"dmg": float(g["dmg"]), "blast": float(g["blast"]), "trail": trail, "from": tip})


## Something is in the air now. Wi-Fi: the others see it fly too, and only the host's goes off.
func _up(f: Dictionary) -> void:
	_flying.append(f)
	if game.wire:
		game.wire.thrown(f)


## Wi-Fi: the same thing flies here (wire.gd). A friend's computer only shows it (`show`); on the host it's a friend's and real.
func fly_for(who: Node, kind: String, from: Vector3, vel: Vector3, secs: float, id: int, show_only: bool, g: Dictionary) -> void:
	var n: MeshInstance3D = {"rocket": _stick.bind(0.05, 0.5, Color(0.2, 0.22, 0.18)), "shell40": _stick.bind(0.022, 0.09, Color(0.55, 0.47, 0.20))}.get(kind, _stick.bind(0.045, 0.1, Color(0.16, 0.2, 0.12))).call()
	add_child(n)
	n.global_position = from
	if kind != "grenade" and vel.length() > 0.1:
		n.look_at(from + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
	var f := {"node": n, "vel": vel, "kind": kind, "who": who, "team": int(who.team) if who else 0, "t": secs, "drop": {"rocket": 1.0, "shell40": 9.8}.get(kind, 11.0),
		"dmg": float(g.get("dmg", 0.0)), "blast": float(g.get("blast", 0.0)), "trail": game.fx.attach_trail(n, "rocket") if game.fx and kind == "rocket" else null, "from": from, "id": id}
	if show_only:
		f["show"] = true
	_flying.append(f)


## Wi-Fi, a friend's computer: the host's one has gone off.
func landed(id: int) -> void:
	for f in _flying.duplicate():
		if int(f.get("id", 0)) == id:
			_flying.erase(f)
			if f["trail"] and game.fx:
				game.fx.detach_trail(f["trail"])
			(f["node"] as Node).queue_free()


## The 40 mm shell: slower than a bullet, in an arc, and it goes off on whatever it hits.
func _lob40(who: Node, dir: Vector3, tip: Vector3, g: Dictionary) -> void:
	var n := _stick(0.022, 0.09, Color(0.55, 0.47, 0.20))
	add_child(n)
	n.global_position = tip
	n.look_at(tip + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	_up({"node": n, "vel": dir * float(g.get("speed", 62.0)), "kind": "shell40", "who": who, "team": int(who.team), "t": 7.0, "drop": 9.8,
		"dmg": float(g["dmg"]), "blast": float(g["blast"]), "trail": null, "from": tip})


func throw_grenade(who: Node) -> void:
	var dir: Vector3 = who.look()
	var from: Vector3 = who.eye() + dir * 0.5 + Vector3(0, 0.05, 0)
	var n := _stick(0.045, 0.1, Color(0.16, 0.2, 0.12))
	add_child(n)
	n.global_position = from
	var v: Vector3 = dir * float(G.GRENADE["speed"]) + Vector3(0, 3.2, 0) + Vector3(who.velocity.x, 0, who.velocity.z) * 0.6
	_up({"node": n, "vel": v, "kind": "grenade", "who": who, "team": int(who.team), "t": float(G.GRENADE["fuse"]), "drop": 11.0,
		"dmg": float(G.GRENADE["dmg"]), "blast": float(G.GRENADE["blast"]), "trail": null, "from": from})
	game.on_grenade(who)
	if who == game.me:
		game.bank.play_flat("hit/wood", -12.0, 1.4)


## A brain throws so that it lands at `target`.
func lob(who: Node, target: Vector3) -> void:
	if who is CharacterBody3D and "tossed_t" in who:
		who.tossed_t = game.clock
	var from: Vector3 = who.eye() + Vector3(0, 0.2, 0)
	var to := target - from
	var flat := Vector2(to.x, to.z).length()
	var t := clampf(flat / 12.0, 0.7, 1.9)
	var v := Vector3(to.x / t, to.y / t + 5.5 * t, to.z / t)
	var n := _stick(0.045, 0.1, Color(0.16, 0.2, 0.12))
	add_child(n)
	n.global_position = from
	who.grenades -= 1
	_up({"node": n, "vel": v, "kind": "grenade", "who": who, "team": int(who.team), "t": t + 1.6, "drop": 11.0,
		"dmg": float(G.GRENADE["dmg"]), "blast": float(G.GRENADE["blast"]), "trail": null, "from": from})
	game.on_grenade(who)


static func _stick(r: float, l: float, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(l, r * 2.0)
	cm.radial_segments = 10
	cm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.6
	cm.material = mat
	m.mesh = cm
	return m


## Live grenades (for the DODGE! marks and for brains that should run).
func grenades_near(p: Vector3, r: float, team: int) -> Array:
	var out := []
	for f in _flying:
		if str(f["kind"]) == "grenade" and int(f["team"]) != team and (f["node"] as Node3D).global_position.distance_to(p) < r:
			out.append(f)
	return out


func _fly(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var i := 0
	while i < _flying.size():
		var f: Dictionary = _flying[i]
		var n: Node3D = f["node"]
		f["t"] = float(f["t"]) - dt
		if f.get("over", false):                   # a friend's computer: it has landed here and waits for the host's bang
			if float(f["t"]) < -1.5:
				n.queue_free()
				_flying.remove_at(i)
				continue
			i += 1
			continue
		var v: Vector3 = f["vel"]
		v.y -= float(f["drop"]) * dt
		var a := n.global_position
		var b := a + v * dt
		_q.from = a
		_q.to = b + v.normalized() * 0.06
		_q.collision_mask = 1 | 64 | 512 | 1024 | (4 if str(f["kind"]) in ["rocket", "shell40"] else 0)          # (1024: a monster; grenades bounce off it)
		var who = f["who"]
		_q.exclude = [who.get_rid()] as Array[RID] if is_instance_valid(who) else [] as Array[RID]
		var hit := space.intersect_ray(_q)
		var done := false
		if not hit.is_empty():
			var body: Object = hit["collider"]
			if ((body as CollisionObject3D).collision_layer & 64) != 0:
				game.level.break_glass(body, hit["position"])
				if game.wire and game.wire.host:
					game.wire.glass(body, hit["position"])
				game.bank.play("break/glass", hit["position"])
			elif str(f["kind"]) in ["rocket", "shell40"]:
				if body.has_method("take_hit") and int(body.team) == int(f["team"]):
					pass
				else:
					b = hit["position"] + (hit["normal"] as Vector3) * 0.15
					done = true
			else:
				b = hit["position"] + (hit["normal"] as Vector3) * 0.05
				v = v.bounce(hit["normal"]) * 0.38
				if v.length() > 1.2:
					game.bank.play("hit/metal", b, -6.0, 1.7)
				else:
					v = Vector3.ZERO
		n.global_position = b
		n.rotate_object_local(Vector3.RIGHT, dt * v.length() * (0.9 if str(f["kind"]) == "grenade" else 0.0))
		f["vel"] = v
		if done or float(f["t"]) <= 0.0:
			if f["trail"] and game.fx:
				game.fx.detach_trail(f["trail"])
				f["trail"] = null
			if f.has("show"):
				f["over"] = true
				f["t"] = 0.0
				n.visible = str(f["kind"]) == "grenade"
				continue
			n.queue_free()
			if game.wire:
				game.wire.landed(f)
			_flying.remove_at(i)
			explode(b, float(f["dmg"]), float(f["blast"]), who if is_instance_valid(who) else null, int(f["team"]))
			continue
		i += 1


# ---------------------------------------------------------------- explosions
func explode(p: Vector3, dmg: float, r: float, who: Node, team: int, big := false) -> void:
	var w: Node = game.wire
	if w and not w.boom(p, dmg, r, who, team, big):          # a friend's computer: only the host's explosions
		return
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.3, 0))
	var n: Vector3 = g.get("normal", Vector3.UP)
	if game.fx:
		game.fx.explosion(p, n, clampf(r * r / 14.0, 1.6, 9.0) * (1.4 if big else 1.0), "he", "concrete")
	game.bank.play("boom/cannon" if r > 7.5 or big else "boom/bang", p, 4.0 if big else 0.0, 0.8 if big else 0.95)
	game.bank.play("boom/distant", p, -2.0, 0.7)
	game.noise(p, 60.0, who)
	game.shake(p, r)
	game._blaster = who
	game.level.blast(p, r * 0.62, dmg)
	if w:
		if not w.host:
			return
		w.boom_over()
	var shooter: int = int(who.uid) if who else 0
	for u in game.fighters.duplicate():
		if not is_instance_valid(u) or not u.alive:
			continue
		if int(u.team) == team and u != who:
			continue                      # your own side's bombs don't kill friends (but they do hurt whoever threw them)
		if u.has_method("blast_hit"):      # bigger than any bang: it counts from its hide, not from its middle
			u.blast_hit(p, dmg, r, shooter)
			continue
		var c: Vector3 = u.chest()
		var d := c.distance_to(p)
		if d > r:
			continue
		var share := 1.0 - pow(d / r, 1.5)
		if d > 1.2 and _wall_between(p + n * 0.35, c, u):
			share *= 0.18
		u.take_hit(dmg * share, p, shooter, c, "blast")
	for dr in drums.duplicate():
		if (dr["pos"] as Vector3).distance_to(p) < r * 0.9:
			dr["burn"] = minf(float(dr["burn"]), randf_range(0.12, 0.45)) if float(dr["burn"]) >= 0.0 else randf_range(0.12, 0.45)
			dr["by"] = who
	game.on_blast(p, r, who)


func _wall_between(a: Vector3, b: Vector3, u: Node) -> bool:
	_q.from = a
	_q.to = b
	_q.collision_mask = 1
	_q.exclude = [u.get_rid()] as Array[RID]
	return not get_world_3d().direct_space_state.intersect_ray(_q).is_empty()


# ---------------------------------------------------------------- bomb packs
func plant(who: Node, p: Vector3, n: Vector3) -> Dictionary:
	if game.wire and not game.wire.host and not game.wire.showing:          # a friend: the host puts it there, and everybody sees it
		game.wire.ask("plant", [p, n])
		return {}
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.14, 0.24)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.25, 0.17)
	bm.material = mat
	m.mesh = bm
	add_child(m)
	m.global_position = p + n * 0.07
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.15, 0.1)
	l.omni_range = 1.4
	l.light_energy = 1.5
	l.position = Vector3(0, 0.15, 0)
	m.add_child(l)
	var pack := {"node": m, "who": who, "pos": p}
	_packs.append(pack)
	if game.wire and game.wire.host:
		game.wire.planted(pack, n)
	game.bank.play("hit/wood", p, 0.0, 0.8)
	return pack


func packs_of(who: Node) -> Array:
	return _packs.filter(func(k): return k["who"] == who)


func set_off(who: Node) -> int:
	var mine := packs_of(who)
	if game.wire and not game.wire.host:
		if not mine.is_empty():
			game.wire.ask("b", [])
		return mine.size()
	for k in mine:
		_packs.erase(k)
		(k["node"] as Node).queue_free()
		if game.wire:
			game.wire.tell("pack_gone", [k["pos"]])
		explode(k["pos"], float(G.SATCHEL["dmg"]), float(G.SATCHEL["blast"]), who, int(who.team), true)
	return mine.size()


# ---------------------------------------------------------------- fuel drums
func add_drum(p: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.3
	cy.height = 0.9
	cs.shape = cy
	cs.position.y = 0.45
	body.add_child(cs)
	var m := MeshInstance3D.new()
	m.mesh = _drum()
	body.add_child(m)
	add_child(body)
	body.global_position = p
	body.rotation.y = randf() * TAU
	_drum_n += 1
	var d := {"node": body, "pos": p + Vector3(0, 0.5, 0), "hp": 40.0, "burn": -1.0, "by": null, "id": _drum_n}
	body.set_meta("drum", d)
	drums.append(d)
	if game.wire:
		game.wire.did("shots", "add_drum", [p])


func _drum() -> ArrayMesh:
	if _drum_mesh:
		return _drum_mesh
	var st := SurfaceTool.new()
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.07, 0.05)
	red.roughness = 0.5
	red.metallic = 0.3
	var prof := [[0.0, 0.29], [0.02, 0.3], [0.28, 0.29], [0.3, 0.305], [0.32, 0.29], [0.58, 0.29], [0.6, 0.305], [0.62, 0.29], [0.88, 0.3], [0.9, 0.29]]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var sides := 20
	for i in prof.size() - 1:
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var p0 := Vector3(cos(a0) * prof[i][1], prof[i][0], sin(a0) * prof[i][1])
			var p1 := Vector3(cos(a1) * prof[i][1], prof[i][0], sin(a1) * prof[i][1])
			var p2 := Vector3(cos(a1) * prof[i + 1][1], prof[i + 1][0], sin(a1) * prof[i + 1][1])
			var p3 := Vector3(cos(a0) * prof[i + 1][1], prof[i + 1][0], sin(a0) * prof[i + 1][1])
			for v in [p0, p1, p2, p0, p2, p3]:
				st.add_vertex(v)
	st.set_smooth_group(-1)
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		for v in [Vector3(0, 0.88, 0), Vector3(cos(a0) * 0.29, 0.88, sin(a0) * 0.29), Vector3(cos(a1) * 0.29, 0.88, sin(a1) * 0.29)]:
			st.add_vertex(v)
	st.generate_normals()
	st.set_material(red)
	_drum_mesh = st.commit()
	# a big yellow warning triangle on all four sides and on the lid: only what blows up when you shoot it has one
	var lab := SurfaceTool.new()
	lab.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.77                      # how far round the drum it reaches, either way (radians)
	for n in 4:
		var mid := TAU * n / 4.0
		for k in 10:
			var u0 := k / 10.0
			var u1 := (k + 1) / 10.0
			var a0 := mid + lerpf(half, -half, u0)
			var a1 := mid + lerpf(half, -half, u1)
			for v in [[a0, u0, 0.0], [a1, u1, 1.0], [a1, u1, 0.0], [a0, u0, 0.0], [a0, u0, 1.0], [a1, u1, 1.0]]:
				lab.set_normal(Vector3(cos(float(v[0])), 0, sin(float(v[0]))))
				lab.set_uv(Vector2(float(v[1]), 1.0 - float(v[2])))
				lab.add_vertex(Vector3(cos(float(v[0])) * 0.3085, 0.22 + 0.45 * float(v[2]), sin(float(v[0])) * 0.3085))
	for v in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
		lab.set_normal(Vector3.UP)
		lab.set_uv(Vector2(v[0] * 0.5 + 0.5, v[1] * 0.5 + 0.5))
		lab.add_vertex(Vector3(v[0] * 0.21, 0.886, v[1] * 0.21))
	var yel := StandardMaterial3D.new()
	yel.albedo_texture = boom_sign()
	yel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	yel.alpha_scissor_threshold = 0.5
	yel.cull_mode = BaseMaterial3D.CULL_DISABLED
	yel.roughness = 0.55
	yel.emission_enabled = true            # a little light of its own: you see it in the shade too
	yel.emission_texture = yel.albedo_texture
	yel.emission_energy_multiplier = 0.22
	lab.set_material(yel)
	lab.commit(_drum_mesh)
	return _drum_mesh


static var _sign: ImageTexture


## A yellow triangle with a black edge and an explosion in it.
static func boom_sign() -> ImageTexture:
	if _sign:
		return _sign
	const N := 192
	var im := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var yellow := Color(1.0, 0.78, 0.05)
	var black := Color(0.04, 0.035, 0.03)
	for y in N:
		for x in N:
			var p := Vector2((x + 0.5) / N * 2.0 - 1.0, 1.0 - (y + 0.5) / N * 2.0)          # -1 to 1, y up
			# how far inside the triangle's three sides (corners rounded by taking the soft smallest)
			var q := p + Vector2(0, 0.30)
			var e := [q.y + 0.52, 0.52 - q.dot(Vector2(0.866, 0.5)) + 0.13, 0.52 - q.dot(Vector2(-0.866, 0.5)) + 0.13]
			var d := -log(exp(-24.0 * float(e[0])) + exp(-24.0 * float(e[1])) + exp(-24.0 * float(e[2]))) / 24.0
			var col := yellow
			col.a = smoothstep(-0.01, 0.01, d)
			col = Color(black.lerp(yellow, smoothstep(0.075, 0.095, d)), col.a)
			# the explosion: a black star with a small yellow one inside, and three bits flying off
			var c := p - Vector2(0, -0.285)
			var a := atan2(c.x, c.y)
			var spike := absf(fposmod(a / TAU * 11.0, 1.0) * 2.0 - 1.0)
			var long := 0.85 + 0.15 * sin(a * 3.0 + 0.6)
			var r := c.length()
			col = Color(Color(col.r, col.g, col.b).lerp(black, smoothstep(0.012, -0.012, r - lerpf(0.235, 0.47 * long, spike))), col.a)
			col = Color(Color(col.r, col.g, col.b).lerp(yellow, smoothstep(0.012, -0.012, r - lerpf(0.10, 0.215, spike))), col.a)
			im.set_pixel(x, y, col)
	im.generate_mipmaps()
	_sign = ImageTexture.create_from_image(im)
	return _sign


func hurt_drum(d: Dictionary, dmg: float, who: Node) -> void:
	if not drums.has(d):
		return
	d["hp"] = float(d["hp"]) - dmg
	d["by"] = who
	if float(d["hp"]) <= 0.0 and float(d["burn"]) < 0.0:
		d["burn"] = randf_range(0.5, 1.1)
		if game.fx:
			game.fx.wreck_fire(d["pos"], 0.5, 1.5)
		if game.wire:
			game.wire.tell("fire", [d["pos"], 0.5, 1.5])


## Wi-Fi, a friend's computer: this one is gone (the bang comes by itself).
func drum_gone(id: int) -> void:
	for d in drums.duplicate():
		if int(d["id"]) == id:
			drums.erase(d)
			(d["node"] as Node).queue_free()


func _burn_drums(dt: float) -> void:
	for d in drums.duplicate():
		if float(d["burn"]) < 0.0:
			continue
		d["burn"] = float(d["burn"]) - dt
		if float(d["burn"]) <= 0.0:
			drums.erase(d)
			var p: Vector3 = d["pos"]
			(d["node"] as Node).queue_free()
			if game.wire:
				game.wire.did("shots", "drum_gone", [int(d["id"])])
			var by = d["by"]
			# drums hurt everybody: nobody's side
			explode(p, float(G.DRUM["dmg"]), float(G.DRUM["blast"]), by if is_instance_valid(by) else null, -1)
			game.on_drum(p, by if is_instance_valid(by) else null)


# ---------------------------------------------------------------- blood
func bleed_at(p: Vector3, dir: Vector3, k: float) -> void:
	if game.fx == null:
		return
	if not Settings.blood:
		game.fx.impact(p, -dir, "soldier", 0.5)
		return
	if not game.near_camera(p, 90.0):
		return
	var dark := Color(0.16, 0.004, 0.003, 0.85)
	for i in 3:
		game.fx._puff(p, dir * randf_range(0.6, 2.4) + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.7), randf_range(-0.6, 0.6)),
			dark, 0.08 * k, randf_range(0.3, 0.55) * k, randf_range(0.3, 0.6), -0.4, 3.5, 0.0, 5.0)
	for i in int(9 * k):
		var v := dir * randf_range(1.0, 5.0) + Vector3(randf_range(-1.6, 1.6), randf_range(-0.4, 2.4), randf_range(-1.6, 1.6))
		game.fx._drop(p, v, Color(0.2, 0.006, 0.004, 1.0), randf_range(0.5, 0.9), randf_range(0.008, 0.02), 1.0, 0.4, 0.008, p.y - 2.2)
	# what's behind them gets some too
	_q.from = p
	_q.to = p + (dir + Vector3(0, -0.12, 0)) * 3.2
	_q.collision_mask = 1
	_q.exclude = [] as Array[RID]
	var hit := get_world_3d().direct_space_state.intersect_ray(_q)
	if not hit.is_empty():
		_stain(hit["position"], hit["normal"], randf_range(0.35, 0.8) * k)


## Every stain and every piece goes: the FAMILY version was just picked.
func clean_up() -> void:
	for d in _pools:
		d.visible = false
	for g in _gibs:
		(g[0] as Node).queue_free()
	_gibs.clear()


## A pool that grows under somebody who's down.
func pool_under(p: Vector3, size: float) -> void:
	if not Settings.blood:
		return
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.4, 0))
	if g.is_empty():
		return
	var d := _stain(g["position"], g["normal"], size * 0.3)
	if d:
		var tw := create_tween()
		tw.tween_property(d, "size", Vector3(size, 0.5, size), 7.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _stain(p: Vector3, n: Vector3, size: float) -> Decal:
	if _blood_tex == null:
		_make_blood()
	var d: Decal
	if _pools.size() < POOLS:
		d = Decal.new()
		d.texture_albedo = _blood_tex
		d.cull_mask = 1
		d.distance_fade_enabled = true
		d.distance_fade_begin = 45.0
		d.distance_fade_length = 15.0
		add_child(d)
		_pools.append(d)
	else:
		d = _pools[_pool_next]
		_pool_next = (_pool_next + 1) % POOLS
	d.size = Vector3(size, 0.5, size)
	d.visible = true
	var up := n.normalized()
	var x := up.cross(Vector3(0.3, 0.2, 0.93)).normalized()
	d.global_transform = Transform3D(Basis(x, up, x.cross(up)).rotated(up, randf() * TAU), p)
	return d


func _make_blood() -> void:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.frequency = 0.045
	var c := Vector2(sz, sz) * 0.5
	for y in sz:
		for x in sz:
			var v := Vector2(x, y) - c
			var edge := 0.66 + 0.3 * nz.get_noise_2d(v.normalized().x * 60.0, v.normalized().y * 60.0) + 0.12 * nz.get_noise_2d(x * 3.0, y * 3.0)
			var r := v.length() / (sz * 0.5)
			var a := smoothstep(edge, edge - 0.12, r)
			if nz.get_noise_2d(x * 2.4 + 300.0, y * 2.4) > 0.42 and r < 0.92:
				a = maxf(a, 0.85)
			img.set_pixel(x, y, Color(0.17 + 0.05 * (1.0 - r), 0.008, 0.006, a * 0.93))
	img.generate_mipmaps()
	_blood_tex = ImageTexture.create_from_image(img)


## A big explosion right beside somebody: what's left flies.
func blow_apart(who: Node, push: Vector3) -> void:
	var c: Vector3 = who.chest()
	var cloth := Color(0.12, 0.12, 0.13) if int(who.team) == 0 else Color(0.42, 0.36, 0.26)
	for i in 5:
		bleed_at(c + Vector3(randf_range(-0.3, 0.3), randf_range(-0.5, 0.4), randf_range(-0.3, 0.3)), Vector3(randf_range(-1, 1), randf_range(0.0, 1.0), randf_range(-1, 1)).normalized(), 1.4)
	pool_under(who.global_position, 2.4)
	# arms, legs, a boot, a helmet: plain rounded pieces in the colour of the uniform, dark at the torn end
	var parts := [[0.06, 0.42], [0.06, 0.4], [0.085, 0.5], [0.085, 0.52], [0.13, 0.3], [0.17, 0.42]]
	for pt in parts:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 4.0
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = float(pt[0])
		cap.height = float(pt[1])
		cs.shape = cap
		b.add_child(cs)
		var a := _stick(float(pt[0]), float(pt[1]), cloth)
		b.add_child(a)
		var torn := _stick(float(pt[0]) * 0.92, float(pt[0]) * 1.9, Color(0.24, 0.015, 0.012))
		torn.position.y = float(pt[1]) * 0.5 - float(pt[0]) * 0.75
		b.add_child(torn)
		add_child(b)
		b.global_position = c + Vector3(randf_range(-0.25, 0.25), randf_range(-0.5, 0.5), randf_range(-0.25, 0.25))
		b.linear_velocity = push * randf_range(0.5, 1.2) + Vector3(randf_range(-3, 3), randf_range(2.0, 6.0), randf_range(-3, 3))
		b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		_gibs.append([b, game.clock + GIB_LIFE])


func _physics_process(dt: float) -> void:
	_fly(dt)
	if game.wire == null or game.wire.host:
		_burn_drums(dt)
	while not _gibs.is_empty() and (float(_gibs[0][1]) < game.clock or _gibs.size() > 60):
		(_gibs[0][0] as Node).queue_free()
		_gibs.remove_at(0)


func _process(dt: float) -> void:
	for i in TRACERS:
		var t = _tr_data[i]
		if t == null:
			continue
		t[3] = float(t[3]) + 420.0 * dt
		var l := float(t[2])
		var head := minf(l, float(t[3]))
		var tail := maxf(0.0, float(t[3]) - 9.0)
		var m := _tr[i]
		if tail >= l:
			m.visible = false
			_tr_data[i] = null
			continue
		var a: Vector3 = t[0]
		var dir: Vector3 = t[1]
		var mid := a + dir * (head + tail) * 0.5
		m.visible = true
		m.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT), mid)
		m.scale = Vector3(1, 1, maxf(0.1, head - tail))
