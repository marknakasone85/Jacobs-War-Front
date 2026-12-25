extends CharacterBody3D
## One soldier: you, a squadmate or one of Scorn's. People and brains fill in the same `ctl`, so everybody moves, aims,
## reloads and bleeds by the same rules. The sizes are in CONTRACT.md.

const G := preload("res://scripts/line/guns.gd")
const Models := preload("res://scripts/line/soldier_model.gd")
const GD := preload("res://scripts/data/game_data.gd")

const GRAVITY := 11.0
const TALL := 1.8
const LOW := 1.2
const EYE := 1.62
const EYE_LOW := 1.05
const STEP_UP := 0.38

var game: Node
var uid := 0
var team := 0                       # 1 = us, 0 = Scorn's army
var kit_id := "rifleman"
var kit: Dictionary = {}
var call_sign := ""
var role := ""                      # what the radio calls them: "sniper", "medic"...
var is_player := false              # a person, on this computer or on a friend's (the one on this computer is game.me)
var peer := 0                       # Wi-Fi: whose computer moves this one. 0 = a brain, 1 = the host, more = a friend
var copy := false                   # Wi-Fi, on a friend's computer: everything about this one comes from the host (wire.gd)
var grounded := true                # Wi-Fi: feet on the ground, on the computer that moves him
var asleep := false                 # (such a copy has no brain: does he not know yet that you're there?)
var brain = null
var hp := 100.0
var max_hp := 100.0
var alive := true
var downed := false
var bleed := 0.0                    # seconds left while wounded
var ctl := {"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "fire": false, "ads": false, "sprint": false, "crouch": false,
	"jump": false, "reload": false, "slot": 0, "grenade": false}
var guns: Array = []                # guns.gd state()
var slot := 0
var grenades := 0
var satchels := 0
var crouch := 0.0                   # 0 standing .. 1 crouching (smoothed)
var ads := 0.0                      # 0 hip .. 1 looking down the sights
var speed := 0.0
var model: Node3D
var place := ""                     # where they are, for the radio (refreshed by game.gd)
var last_hit_t := -99.0
var last_hit_from := Vector3.ZERO
var last_shooter := 0
var suppressed := 0.0               # bullets close by: people keep their heads down
var fired_t := 0.0
var shot_count := 0
var died_t := 0.0
var sprinting := false
var carried_by := 0

var _cs: CollisionShape3D
var _cap: CapsuleShape3D
var _step := 0.0
var _anim := {}
var _was_fire := false
var _was_grenade := false
var _fall := 0.0
var _surface := "stone"
var _surf_t := 0.0
var _dead_t := 0.0
var tossed_t := -9.0                # when they last threw something, and last helped somebody up (for the body others see)
var helped_t := -9.0
var last_how := ""                 # what put him out of the fight
var last_push := Vector3.ZERO      # which way it threw him
var last_blown := false
var _anim_skip := 0
var armor := 0.0                    # plates: they take most of a hit until they're used up
var max_armor := 0.0
var riding: Node3D = null          # a helicopter, a boat, a car (carrier.gd): you sit on it and shoot
var seat := Vector3.ZERO
var kick := Vector2.ZERO            # recoil to add to the view (the player's camera reads and clears it)


func setup(g: Node, id: int, tm: int, kit_name: String, sign_name: String) -> void:
	game = g
	uid = id
	team = tm
	kit_id = kit_name
	kit = G.KIT[kit_name]
	call_sign = sign_name
	max_hp = float(kit["hp"])
	hp = max_hp
	max_armor = float(kit.get("armor", 0.0))
	armor = max_armor
	grenades = int(kit.get("grenades", 0))
	satchels = int(kit.get("satchels", 0))
	for w in kit["guns"]:
		guns.append(G.state(str(w)))
	collision_layer = 4
	collision_mask = 1 | 256            # the world, and the town's invisible edges (level.gd BARRIER)
	floor_max_angle = deg_to_rad(47.0)
	floor_snap_length = 0.35
	safe_margin = 0.02
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.35
	_cap.height = TALL
	_cs = CollisionShape3D.new()
	_cs.shape = _cap
	_cs.position.y = TALL * 0.5
	add_child(_cs)
	var m = Models.build_soldier(str(kit["body"]), team, looks(), uid if team == 0 else 0)          # (0: our story squad keeps its faces)
	if m:
		model = m
		model.name = "Model"
		add_child(model)
		_layer(model)


## What they wear: Scorn's grey (with steel plates or without), or our cloth for this place, with a heart for the medic.
func looks() -> String:
	if team == 0:
		return "scorn:armor" if kit.has("plates") else "scorn"
	var cloth := str(game.level_info.get("cloth", "desert"))
	return "medic:" + cloth if kit_id == "medic" else cloth


## Soldier models sit on render layer 3, which the marks on the ground leave alone.
func _layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 4
	for c in n.get_children():
		_layer(c)


func eye() -> Vector3:
	return global_position + Vector3(0, lerpf(EYE, EYE_LOW, crouch) if not downed else 0.55, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, lerpf(1.25, 0.75, crouch) if not downed else 0.35, 0)


func look() -> Vector3:
	var y := float(ctl["yaw"])
	var p := float(ctl["pitch"])
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))


func gun() -> Dictionary:
	return guns[slot]


func active() -> bool:
	return alive and not downed


## Feet on the ground? (Whoever another computer moves says so himself.)
func on_ground() -> bool:
	return grounded if copy or peer > 1 and self != game.me else is_on_floor()


## Where the bullet leaves the gun you can see.
func muzzle() -> Node3D:
	if model == null:
		return self
	var held: Array = GD.CLASSES[str(kit["body"])]["weapons"]
	var m: Node3D = model.get_node_or_null("Muzzle2" if held.find(str(gun()["g"]["third"])) == 1 else "Muzzle1")
	return m if m else self


# ---------------------------------------------------------------- every step
func _physics_process(dt: float) -> void:
	if game.wire and alive and game.wire.steer(self, dt):          # Wi-Fi: another computer moves this one
		return
	if not alive:
		_dead_t += dt
		if not is_on_floor():
			velocity.y -= GRAVITY * dt
			velocity.x *= 0.97
			velocity.z *= 0.97
			move_and_slide()
		_animate(dt)
		if not Settings.blood:
			if _dead_t > ({"gorilla": 1.5, "sloth": 3.6}.get(last_how, 0.85)) and not is_player:      # the gentle version: a puff of dust, and nobody lies about
				game.vanish(self)
		elif _dead_t > 45.0 and not is_player and game.far_from_people(global_position):
			game.fighters.erase(self)
			queue_free()
		return
	suppressed = maxf(0.0, suppressed - dt * 0.55)
	fired_t = maxf(0.0, fired_t - dt)
	if riding and not is_instance_valid(riding):
		riding = null
	if riding:
		global_position = riding.to_global(seat)
		velocity = Vector3.ZERO
		speed = 0.0
		sprinting = false
		crouch = 1.0
		rotation.y = float(ctl["yaw"])
		if downed:
			bleed -= dt
			if bleed <= 0.0 and not is_player:
				_die(Vector3.ZERO, "bled", false)
		else:
			_shoot(dt)
		_animate(dt)
		return
	if downed:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * dt)
		velocity.y -= GRAVITY * dt
		move_and_slide()
		bleed -= dt
		if bleed <= 0.0 and not is_player:
			_die(Vector3.ZERO, "bled", false)
		_animate(dt)
		return
	_move(dt)
	_shoot(dt)
	_animate(dt)


func _move(dt: float) -> void:
	var want_low: bool = ctl["crouch"]
	if not want_low and crouch > 0.5 and not _room_to_stand():
		want_low = true
	crouch = move_toward(crouch, 1.0 if want_low else 0.0, dt * 5.0)
	var h := lerpf(TALL, LOW, crouch)
	if absf(_cap.height - h) > 0.01:
		_cap.height = h
		_cs.position.y = h * 0.5
	var mv: Vector2 = ctl["move"]
	if mv.length() > 1.0:
		mv = mv.normalized()
	sprinting = ctl["sprint"] and mv.y > 0.4 and crouch < 0.4 and not ctl["fire"] and not ctl["ads"] and float(gun()["reload"]) <= 0.0
	var spd := G.WALK
	if sprinting:
		spd = G.RUN
	elif crouch > 0.4:
		spd = G.CROUCH
	spd *= float(kit["speed"]) * lerpf(1.0, 0.62, ads)
	if mv.y < 0.0:
		spd *= 0.8
	var yaw := float(ctl["yaw"])
	rotation.y = yaw
	var want := Vector3(cos(yaw) * mv.x - sin(yaw) * mv.y, 0.0, -sin(yaw) * mv.x - cos(yaw) * mv.y) * spd
	var on := is_on_floor()
	var acc := 34.0 if on else 7.0
	if not game.ice.is_empty() and is_on_floor():
		acc *= game.grip(global_position)          # on ice your feet do what they like
	velocity.x = move_toward(velocity.x, want.x, acc * dt)
	velocity.z = move_toward(velocity.z, want.z, acc * dt)
	if on:
		if _fall > 7.5:
			take_hit((_fall - 7.5) * 11.0, global_position, 0, chest(), "fall")
			if not active():
				return
		_fall = 0.0
		velocity.y = -0.6
		if ctl["jump"] and crouch < 0.3:
			velocity.y = G.JUMP
	else:
		velocity.y -= GRAVITY * dt
		_fall = maxf(_fall, -velocity.y)
	if on and want.length() > 0.5:
		_climb_step(want, dt)
	move_and_slide()
	speed = Vector2(velocity.x, velocity.z).length()
	if global_position.y < game.too_deep:
		game.out_of_world(self)
	_footsteps(dt, on)


## Kerbs, thresholds and single steps: lift over anything up to STEP_UP.
func _climb_step(want: Vector3, dt: float) -> void:
	var ahead := want.normalized() * maxf(0.12, want.length() * dt * 2.0)
	if not test_move(global_transform, ahead):
		return
	var up := global_transform
	if test_move(up, Vector3(0, STEP_UP, 0)):
		return
	up.origin.y += STEP_UP
	if test_move(up, ahead):
		return
	up.origin += ahead
	var hit := KinematicCollision3D.new()
	if test_move(up, Vector3(0, -STEP_UP, 0), hit):
		if hit.get_normal().y > 0.7:
			global_position.y += maxf(0.0, STEP_UP - hit.get_travel().length() + 0.01)


func _room_to_stand() -> bool:
	return not test_move(global_transform, Vector3(0, TALL - _cap.height + 0.05, 0))


func _footsteps(dt: float, on: bool) -> void:
	if not on or speed < 0.8:
		_step = 0.6
		return
	_step -= dt * speed
	if _step > 0.0:
		return
	_step = 2.1 if sprinting else (1.7 if crouch < 0.5 else 1.4)
	var s: Dictionary = game.ground_under(global_position)
	_surface = str(s.get("surface", "stone"))
	if game.prints:
		game.prints.step(self, s, global_position.y < game.water_at - 0.03)
	var key: String = {"stone": "step/concrete", "concrete": "step/concrete", "wood": "step/wood", "gravel": "step/gravel",
		"sand": "step/grass", "snow": "step/snow", "ice": "step/snow", "mud": "step/mud", "scrub": "step/grass", "grass": "step/grass", "metal": "step/stairs", "water": "step/mud"}.get(_surface, "step/concrete")
	var db := (3.0 if sprinting else 0.0) - 9.0 * crouch
	if self == game.me:
		game.bank.play_flat(key, db - 3.0)
	else:
		game.bank.play(key, global_position, db)
	if team == 1 and crouch < 0.5:
		game.noise(global_position, 13.0 if sprinting else 6.0, self)


# ---------------------------------------------------------------- the gun
func _shoot(dt: float) -> void:
	for s in guns:
		s["cool"] = maxf(0.0, float(s["cool"]) - dt)
		s["heat"] = maxf(0.0, float(s["heat"]) - dt * 3.2)
	var want_slot := clampi(int(ctl["slot"]), 0, guns.size() - 1)
	if want_slot != slot:
		guns[slot]["reload"] = 0.0
		slot = want_slot
		guns[slot]["cool"] = 0.45
		if self == game.me:
			game.on_my_weapon()
	var s := gun()
	var g: Dictionary = s["g"]
	ads = move_toward(ads, 1.0 if ctl["ads"] and not sprinting and float(s["reload"]) <= 0.0 else 0.0, dt / 0.18)
	if float(s["reload"]) > 0.0:
		s["reload"] = float(s["reload"]) - dt
		if float(s["reload"]) <= 0.0:
			var n := mini(int(g["mag"]) - int(s["ammo"]), int(s["spare"]))
			s["ammo"] = int(s["ammo"]) + n
			s["spare"] = int(s["spare"]) - (n if team == 1 else 0)      # Scorn's men never run dry
	elif (ctl["reload"] and int(s["ammo"]) < int(g["mag"])) or (int(s["ammo"]) <= 0 and float(s["cool"]) <= 0.0):
		if int(s["spare"]) > 0:
			s["reload"] = float(g["reload"])
			if self == game.me:
				game.on_my_reload(float(g["reload"]), int(s["ammo"]) <= 0)
			else:
				game.bank.play("reload/shotgun" if str(s["id"]) == "shotgun" else "reload/rifle", global_position)
			game.on_reload(self)
	var pull: bool = ctl["fire"]
	var press := pull and not _was_fire
	_was_fire = pull
	if pull and (bool(g["auto"]) or press or (brain != null and float(s["cool"]) <= 0.0)) and not sprinting:
		if float(s["cool"]) <= 0.0 and float(s["reload"]) <= 0.0:
			if int(s["ammo"]) > 0:
				s["ammo"] = int(s["ammo"]) - 1
				s["cool"] = 60.0 / float(g["rpm"])
				s["heat"] = minf(1.0, float(s["heat"]) + 0.16)
				fired_t = 0.12
				shot_count += 1
				var k: Array = g["kick"]
				kick += Vector2(float(k[0]) * randf_range(0.8, 1.2), float(k[1]) * randf_range(-1.0, 1.0)) * lerpf(1.0, 0.72, maxf(crouch, ads))
				game.shots.fire(self, s, spread())
			elif press and self == game.me:
				game.bank.play_flat("hit/metal", -14.0, 1.8)
	var throwing: bool = ctl["grenade"]
	if throwing and not _was_grenade and grenades > 0:
		tossed_t = game.clock
		game.throw_from(self)
	_was_grenade = throwing


## How far a bullet may stray now, in degrees.
func spread() -> float:
	var g: Dictionary = gun()["g"]
	var a := lerpf(float(g["hip"]), float(g["aim"]), ads)
	a *= 1.0 + clampf(speed / G.WALK, 0.0, 1.5) * lerpf(0.55, 0.9, ads)
	a *= lerpf(1.0, 0.7, crouch)
	a += float(gun()["heat"]) * lerpf(1.6, 0.45, ads) * (0.4 if str(gun()["id"]) == "mg" and crouch > 0.5 else 1.0)
	if not is_on_floor():
		a += 4.0
	return a


# ---------------------------------------------------------------- getting hurt
var pierced := 0.0                 # how much of the armour the bullet that's hitting now goes through (shots.gd)


func take_hit(dmg: float, from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	if not alive or dmg <= 0.0 or game.is_protected(self):
		return
	if game.wire and not game.wire.host:          # a friend's computer: only the host decides who is hurt
		game.wire.felt(self, dmg, how)
		return
	if how == "bullet" and at.y - global_position.y > (1.48 if crouch < 0.5 else 0.92) and not downed:
		dmg *= G.HEAD if team == 0 else 1.4
		if team == 0 and game.is_person(shooter):
			dmg = 9999.0                       # you hit the head: one bullet, whatever they wear
		how = "head"
	if team == 1:
		dmg *= float(game.level_data["hurt"] if is_player else game.level_data["squad"]) * (0.5 if riding else 1.0)      # a moving thing is hard to hit
	last_hit_t = game.clock
	last_hit_from = from
	last_shooter = shooter
	suppressed = minf(1.0, suppressed + 0.5)
	if armor > 0.0 and not downed and (how == "bullet" or how == "blast"):
		var soak := minf(armor, dmg * float((G.SOAK_PLATES if kit.has("plates") else G.SOAK)[how]) * (1.0 - pierced if how == "bullet" else 1.0))
		armor -= soak
		dmg -= soak
		game.on_armor(self, shooter, at, from, armor <= 0.0)
	if downed:
		if how == "blast" and not is_player:
			_die((global_position - from).normalized() * 5.0, how, dmg > 90.0)
		return
	var before := hp
	hp -= dmg
	game.on_hurt(self, dmg, from, shooter, how, at)
	if hp > 0.0:
		return
	hp = 0.0
	var away := (global_position - from)
	away.y = 0.0
	away = away.normalized()
	var blown := how == "blast" and dmg > before + 45.0
	if team == 1 and not (blown and not is_player):
		_go_down()
	else:
		_die(away * (7.0 if how == "blast" else 1.6) + Vector3(0, 3.5 if how == "blast" else 0.0, 0), how, blown)


## A gorilla picks him up and throws him into the bushes. He's out, whatever he wears.
func fling(push: Vector3, by: int, how := "gorilla") -> void:
	if not alive:
		return
	last_shooter = by
	hp = 0.0
	armor = 0.0
	_die(push, how, false)


func _go_down() -> void:
	downed = true
	bleed = G.BLEED
	ctl["fire"] = false
	_cap.height = 0.8
	_cs.position.y = 0.4
	crouch = 1.0
	game.on_down(self)


func get_up(share := 0.6) -> void:
	if not downed or not alive:
		return
	downed = false
	hp = max_hp * share
	_cap.height = LOW
	_cs.position.y = LOW * 0.5
	crouch = 1.0
	suppressed = 0.0
	game.on_up(self)


func _die(push: Vector3, how: String, blown: bool) -> void:
	if not alive:
		return
	alive = false
	last_how = how
	last_push = push
	last_blown = blown
	died_t = game.clock
	downed = false
	collision_layer = 0
	velocity = push if Settings.blood or how in ["gorilla", "sloth"] else push * 0.2               # gentle: they sit down, they don't fly (unless a gorilla throws them)
	floor_snap_length = 0.0
	_cap.height = 0.8
	_cs.position.y = 0.4
	if blown and model and Settings.blood:
		model.visible = false
		game.shots.blow_apart(self, push)
	game.on_dead(self, how)


# ---------------------------------------------------------------- the body others see
func _animate(dt: float) -> void:
	if model == null or not model.visible:
		return
	# far away, every other or every third frame is enough
	_anim_skip += 1
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_squared_to(global_position) if cam else 0.0
	var every := 1 if d < 1600.0 else (2 if d < 6400.0 else 3)
	if (_anim_skip + uid) % every != 0:
		return
	var local := global_basis.inverse() * velocity
	_anim["speed"] = speed if active() else 0.0
	_anim["move"] = Vector2(local.x, -local.z) / maxf(1.0, speed) if speed > 0.2 else Vector2.ZERO
	_anim["aim_pitch"] = float(ctl["pitch"])
	_anim["sprint"] = sprinting
	_anim["crouch"] = crouch if active() else 0.0
	_anim["downed"] = downed
	_anim["gentle"] = not Settings.blood          # out of the fight = he sits down (and is gone a second later)
	_anim["flying"] = not alive and last_how in ["gorilla", "sloth"] and not is_on_floor()
	_anim["air"] = active() and not on_ground() and absf(velocity.y) > 2.0
	_anim["firing"] = fired_t > 0.0
	_anim["dead"] = not alive
	_anim["seed"] = uid
	_anim["aim"] = 1.0 if ctl["ads"] or fired_t > 0.0 or suppressed > 0.6 else 0.0
	_anim["hurt"] = 1.0 if game.clock - last_hit_t < 0.12 else 0.0
	_anim["help"] = game.clock - helped_t < 0.25
	_anim["throw"] = clampf((game.clock - tossed_t) / 0.8, 0.01, 1.0) if game.clock - tossed_t < 0.8 else 0.0
	var rl := float(gun()["reload"])
	_anim["reload"] = clampf(1.0 - rl / maxf(0.01, float(gun()["g"]["reload"])), 0.01, 1.0) if rl > 0.0 else 0.0
	_anim["weapon"] = str(gun()["g"]["third"])
	Models.animate_soldier(model, _anim, dt * every)
