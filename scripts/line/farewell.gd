extends Node3D
## Goodbye to the animal that helped (the owner, 2026-12-25: "a cool cutscene when the level is complete of the soldiers or fire
## team saying goodbye to the animal, and you get some nice scenes of the animal with the fire team"). About twenty seconds
## after a level is won, before the wall map: everybody round the animal with their guns on their backs, somebody strokes it, it
## gets a medal, does its own thing, and then they walk off while it looks after them. Space skips it.
##   play(game, kind, name)   -> signal finished          camera(dt) -> true while it runs (mission_base asks it)
## Everybody here is a stand-in: the real soldiers and the real animal are only hidden, so nothing in the mission changes.

signal finished

var _all_t := 0.0

const Soldiers := preload("res://scripts/line/soldier_model.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")
const Banana := preload("res://scripts/line/banana.gd")
const G := preload("res://scripts/line/guns.gd")
const KITS := ["rifleman", "medic", "heavy", "sniper", "engineer"]

## Per animal. head: where its face is (its own space), size: how much room it needs (camera and circle), pet: where the hand
## goes, medal: where the medal hangs, on: something it stands on (m), does: what it does in the 2nd, 3rd and 4th picture.
## lines: [who, what], one for each of the first three pictures; end: the words at the last.
const WHO := {
	"barnaby": {"head": Vector3(0, 1.17, -0.86), "size": 1.0, "pet": Vector3(0.06, 1.09, -0.57), "medal": Vector3(0, 0.79, -0.57), "stand": true, "does": [{"nuzzle": 1.0}, {"nuzzle": 0.6, "chew": true}, {"alert": true}],
		"lines": [["engineer", "Best partner I ever had. Never argued once."], ["medic", "He ate the ribbon."], ["heavy", "Come on, before I start crying."]], "end": "Barnaby went back to the stables. There were carrots."},
	"pigeon": {"head": Vector3(0, 0.24, -0.09), "size": 0.34, "pet": Vector3(0.05, 0.20, 0.02), "medal": Vector3(0, 0.13, -0.095), "on": 0.95, "does": [{}, {"graze": true}, {"alert": true}],
		"lines": [["engineer", "Eyes like that, and he works for bread."], ["sniper", "Better than any scope I've had."], ["medic", "He did it again. On my helmet."]], "end": "Pip has the best roof in Lisbon now. All of them, really."},
	"saint_bernard": {"head": Vector3(0, 0.95, -0.72), "size": 0.85, "pet": Vector3(0.12, 0.92, -0.42), "medal": Vector3(0, 0.52, -0.52), "does": [{"sit": true}, {"sit": true}, {"sit": false, "alert": true}],
		"lines": [["medic", "You're a better medic than I am. Don't tell anyone."], ["heavy", "He's licking my face. Make him stop. No, don't."], ["sniper", "He'll wait for us. That's what they do."]], "end": "Bruno got a medal. He ate it."},
	"giant_rat": {"head": Vector3(0, 0.12, -0.22), "size": 0.42, "pet": Vector3(0.05, 0.14, 0.0), "medal": Vector3(0, 0.055, -0.13), "on": 0.62, "does": [{}, {"sniff": true}, {"alert": true}],
		"lines": [["engineer", "She found every single one. Every one."], ["heavy", "I used to be scared of rats."], ["medic", "She's asking if you have any peanuts left."]], "end": "Peanut has a field with no mines in it. She cleared it herself."},
	"gorilla": {"head": Vector3(0, 1.45, -0.95), "size": 1.5, "pet": Vector3(0.42, 1.25, -0.50), "medal": Vector3(0, 0.98, -0.80), "does": [{"sit": true}, {"sit": true, "eat": true}, {"up": 1.0, "beat": true}],
		"lines": [["heavy", "He hugged me. I heard something crack. Worth it."], ["medic", "The little one still has my hat."], ["sniper", "Listen. He's saying goodbye."]], "end": "The forest belongs to Tumbo again. It always did."},
	"duchess": {"head": Vector3(0, 2.25, -1.72), "size": 1.5, "pet": Vector3(0.13, 1.60, -1.42), "medal": Vector3(0, 1.11, -0.78), "does": [{"chew": true}, {"nuzzle": 1.0, "chew": true}, {"alert": true}],
		"lines": [["engineer", "A metre of steel door, and she didn't even blink."], ["heavy", "She's chewing my sleeve."], ["medic", "Leave it. It looks better on her."]], "end": "Duchess never looked back. Then, once, she did."},
	"sloth": {"head": Vector3(0, 0.3, -0.3), "size": 0.55, "pet": Vector3(0.10, 0.30, -0.05), "medal": Vector3(0, 0.14, -0.24), "on": 0.7, "does": [{}, {"wave": true}, {"wave": true}],
		"lines": [["sniper", "Quietest spy I ever worked with."], ["medic", "He's waving. He started this morning."], ["engineer", "Wait for it... there."]], "end": "Flash is on his way home. He'll be there by spring."},
	"flash": {"head": Vector3(0, 0.78, -0.12), "size": 0.8, "pet": Vector3(0.12, 0.88, -0.02), "medal": Vector3(0, 0.42, -0.20), "on": 0.5, "does": [{"eat": true}, {"wave": true}, {"wave": true}],
		"lines": [["sniper", "Quietest partner I ever had. And then: SLAP."], ["medic", "He's waving. He started this morning."], ["engineer", "Wait for it... there."]], "end": "Flash is on his way home. He'll be there by spring."},
	"llama": {"head": Vector3(0, 1.65, -0.72), "size": 1.1, "pet": Vector3(0.14, 1.25, -0.50), "medal": Vector3(0, 0.95, -0.52), "does": [{}, {"cross": true, "spit": true}, {"cross": true}],
		"lines": [["medic", "You know what? I think she likes me."], ["heavy", "She does not like you."], ["medic", "She missed on purpose. That's love."]], "end": "Carmen runs the mine now. Nobody has complained."},
	"kangaroo": {"head": Vector3(0, 1.4, -0.35), "size": 1.0, "pet": Vector3(0.14, 1.25, -0.22), "medal": Vector3(0, 0.85, -0.30), "does": [{"alert": true}, {"alert": true}, {}],
		"lines": [["engineer", "Fastest delivery in Australia."], ["heavy", "I let her win the boxing match."], ["medic", "You were asleep on your feet, big fella."]], "end": "There was a little one in the pouch the whole time."},
	"elephant": {"head": Vector3(0, 2.2, -1.9), "size": 2.0, "pet": Vector3(0.36, 1.55, -1.70), "medal": Vector3(0, 1.35, -1.55), "does": [{}, {"trumpet": true}, {"trumpet": true}],
		"lines": [["heavy", "Finally. Somebody who can lift more than me."], ["medic", "She just gave me a shower. I needed one."], ["sniper", "They never forget. Good. Neither will I."]], "end": "She remembers every one of them. By name."},
	"snow_monkey": {"head": Vector3(0, 0.55, -0.27), "size": 0.55, "pet": Vector3(0.09, 0.55, -0.10), "medal": Vector3(0, 0.33, -0.20), "on": 0.45, "does": [{"sit": true}, {"sit": true, "hold": true}, {"alert": true}],
		"lines": [["engineer", "Where are my keys?"], ["medic", "Where's my watch?"], ["heavy", "Where's my lunch?!"]], "end": "They found the keys in the hot spring. And eleven watches."},
	"polar_bear": {"head": Vector3(0, 1.3, -1.35), "size": 1.8, "pet": Vector3(0.34, 1.25, -1.05), "medal": Vector3(0, 0.95, -1.05), "does": [{}, {}, {"roar": true}],
		"lines": [["heavy", "Nice bear. Good bear. Very big bear."], ["medic", "He's purring. Do bears purr?"], ["sniper", "Walk. Don't run. Smile."]], "end": "The guards are still running."},
}
## How long each picture stays.
const CUTS := [5.4, 5.0, 4.4, 6.4]

var game: Node
var kind := ""
var pet_name := ""
var _w := {}
var _t := 0.0
var _cut := -1
var _on := false
var _pet: Node3D                  # the animal
var _pet_st := {}
var _more: Array = []             # the rest of a troop: [node, st]
var _men: Array = []              # {node, st, pos, yaw, k}
var _hid: Array = []              # what was hidden for this
var _sun := Vector3(0, 1, 0)      # towards the sun
var _at := Vector3.ZERO
var _front := Vector3(0, 0, -1)   # which way the animal looks: into the light
var _layer: CanvasLayer
var _black: ColorRect
var _words: Label
var _who: Label
var _medal: Node3D
var _fill: OmniLight3D
var _was_fov := 75.0


func play(g: Node, what: String, nm: String) -> void:
	game = g
	kind = what
	pet_name = nm
	_w = WHO.get(kind, WHO["barnaby"])
	for l in g.find_children("*", "DirectionalLight3D", true, false):
		_sun = (l as DirectionalLight3D).global_basis.z
		break
	_at = _find_place(g.me.global_position)
	var flat := Vector3(_sun.x, 0, _sun.z)
	_front = flat.normalized() if flat.length() > 0.1 else Vector3(0, 0, -1)
	_front = _open_side(_front)
	_hide_everybody()
	_make()
	_fill = OmniLight3D.new()                # a soft light from where the camera is: dark fur in the shade needs it
	_fill.light_color = Color(1.0, 0.93, 0.84)
	_fill.omni_range = 9.0 + float(_w["size"]) * 2.0
	_fill.omni_attenuation = 0.8
	_fill.light_energy = {"gorilla": 2.6, "polar_bear": 0.5, "saint_bernard": 0.6}.get(kind, 1.1)
	_fill.light_specular = 0.25
	add_child(_fill)
	_screen()
	_was_fov = g.cam.fov
	_on = true
	_next()


# ---------------------------------------------------------------- where
## A flat place in the open, near where the mission ended, with nothing within a few steps.
func _find_place(p: Vector3) -> Vector3:
	var s = game.level.spots.get("goodbye", null)
	if s is Vector3:
		return s
	var best := p
	var bk := -1e9
	for r: float in [0.0, 5.0, 9.0, 14.0, 20.0, 28.0]:
		for k in (1 if r == 0.0 else 10):
			var a := TAU * k / 10.0 + r
			var q: Vector3 = game.level.near(p + Vector3(cos(a) * r, 0, sin(a) * r)) if game.level.has_method("near") else p
			var score := _room(q) - r * 0.06
			if score > bk:
				bk = score
				best = q
		if bk > 6.6:
			break
	return best


## How open it is round `q` (0 = in a cupboard, 8 = a square).
func _room(q: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var from := q + Vector3(0, 1.1, 0)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 9, 0), 1)).is_empty():
		return -4.0
	var sum := 0.0
	for k in 12:
		var a := TAU * k / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 8.0, 1 | 256))
		sum += 8.0 if h.is_empty() else from.distance_to(h["position"])
		var y: float = game.level.ground_at(q.x + d.x * 2.4, q.z + d.z * 2.4)
		sum -= clampf(absf(y - q.y) - 0.15, 0.0, 2.0) * 6.0
	return sum / 12.0


## The camera stands in front of the animal: turn it a little if there's a wall there.
func _open_side(d: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := _at + Vector3(0, 1.4, 0)
	var best := d
	var bl := 0.0
	for a: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, PI]:
		var e := d.rotated(Vector3.UP, a)
		var l := 9.0
		for b: float in [-0.35, 0.0, 0.35]:
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + e.rotated(Vector3.UP, b) * 9.0, 1 | 256))
			if not h.is_empty():
				l = minf(l, from.distance_to(h["position"]))
		if l > bl + 1.2:
			bl = l
			best = e
		if bl > 7.5:
			break
	return best


func _ground(p: Vector3) -> Vector3:
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.8, 0))
	return g["position"] if not g.is_empty() else Vector3(p.x, _at.y, p.z)


# ---------------------------------------------------------------- who
func _hide_everybody() -> void:
	for u in game.fighters:
		if u is Node3D and is_instance_valid(u) and u.visible and not (u.kit_id in ["e_car", "e_truck"]):
			u.visible = false
			_hid.append(u)
	var m: Node = game.mission
	for n in [m.animal, m.get("troop"), m.get("_marshal"), m.get("_colonel"), m.get("_falconer")]:
		if n != null and is_instance_valid(n) and n.visible:
			n.visible = false
			_hid.append(n)
	if game.view:
		game.view.visible = false


func _make() -> void:
	var s := float(_w["size"])
	var yaw := atan2(-_front.x, -_front.z)
	var lift := float(_w.get("on", 0.0))
	if lift > 0.0:                         # the small ones sit on a crate, so you can see them
		var box := _crate(lift)
		box.global_position = _at
		box.rotation.y = yaw + 0.12
	_pet = Animals.build(kind, 0 if kind == "gorilla" else 1)
	add_child(_pet)
	_pet.global_position = _at + Vector3(0, lift, 0)
	_pet.rotation.y = yaw
	_medal = _make_medal(clampf(s, 0.4, 1.15))
	_medal.visible = false
	var hook := _pet.find_child("Medal", true, false) as Node3D          # some of them have a place for it that moves with them
	(hook if hook else _pet).add_child(_medal)
	_medal.position = Vector3.ZERO if hook else _w["medal"]
	if kind == "gorilla":                  # the whole family
		for i in [1, 2, 3, 4]:
			var n: Node3D = Animals.build("gorilla", i)
			add_child(n)
			var side: float = [-1.0, 1.0, -1.0, 1.0][i - 1]
			n.global_position = _ground(_at + Basis(Vector3.UP, yaw) * Vector3(side * (2.3 if i < 3 else 3.7), 0, 0.9 if i < 3 else -0.1))
			n.rotation.y = yaw - side * 0.5
			var st := {"speed": 0.0, "sit": i != 1}
			_more.append([n, st])
			if i == 1:
				var back := n.find_child("Rider", true, false)
				if back:
					var baby: Node3D = Animals.build("gorilla", 5)
					back.add_child(baby)
					_more.append([baby, {"ride": true}])
	if kind == "kangaroo" and Animals.kinds().has("quokka"):          # the grenade delivery has come along
		for i in 3:
			var n: Node3D = Animals.build("quokka", i)
			add_child(n)
			n.global_position = _ground(_at + Basis(Vector3.UP, yaw) * Vector3([-0.62, 0.70, 1.15][i], 0, [-0.75, -0.90, -0.35][i]))
			n.rotation.y = yaw + [0.35, -0.2, -0.6][i]
			_more.append([n, {"speed": 0.0, "sit": true, "quokka": i}])
	# the fire team, in a half circle: two of them kneel beside it, the others stand behind
	var cloth := str(game.level_info.get("cloth", "desert"))
	var small := lift > 0.0 or s < 1.05
	for i in KITS.size():
		var k: String = KITS[i]
		var man: Node3D = Soldiers.build(str(G.KIT[k]["body"]), 1, "medic:" + cloth if k == "medic" else cloth, 0)
		add_child(man)
		var place: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(-0.55, 0, 1), Vector3(0.55, 0, 1), Vector3(1.55, 0, 0.75)][i]
		var out := Vector3(place.x * (0.62 + s * 0.42), 0, place.z * (0.75 + s * 0.55) + float((_w["pet"] as Vector3).z) * (1.0 if i < 2 else 0.35))
		var p := _ground(_at + Basis(Vector3.UP, yaw) * out)
		man.global_position = p
		var to: Vector3 = _pet.to_global(_w["pet"] if i < 2 else (_w["head"] as Vector3) * Vector3(1, 1, 0.6)) - p
		man.rotation.y = atan2(-to.x, -to.z) if i < 2 else lerp_angle(yaw, atan2(-to.x, -to.z), 0.55)
		var st := {"speed": 0.0, "aim": 0.0, "slung": true, "weapon": "rifle", "kneel": small and i < 2 and lift < 0.8 and not _w.get("stand", false), "crouch": 0.0}
		_men.append({"node": man, "st": st, "kit": k, "yaw": man.rotation.y, "v": 0.0})
	for q in _men + []:
		_layers(q["node"])


## A wooden crate of planks, h high, standing on its origin.
func _crate(h: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var wood: Array = []
	for c in [Color(0.38, 0.30, 0.21), Color(0.32, 0.25, 0.18), Color(0.43, 0.35, 0.26), Color(0.20, 0.15, 0.10)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		wood.append(m)
	var w := 0.92
	var d := 0.72
	var part := func(at: Vector3, size: Vector3, m: Material) -> void:
		var q := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		b.material = m
		q.mesh = b
		q.position = at
		n.add_child(q)
	part.call(Vector3(0, h * 0.5, 0), Vector3(w - 0.06, h - 0.04, d - 0.06), wood[3])          # the dark between the planks
	var rows := maxi(2, roundi(h / 0.15))
	var ph := (h - 0.02) / rows
	for i in rows:
		var y := 0.01 + ph * (i + 0.5)
		for s in [-1.0, 1.0]:
			part.call(Vector3(0, y, s * (d * 0.5 - 0.025)), Vector3(w - 0.04, ph - 0.014, 0.025), wood[(i * 2 + int(s > 0.0)) % 3])
			part.call(Vector3(s * (w * 0.5 - 0.025), y, 0), Vector3(0.025, ph - 0.014, d - 0.04), wood[(i + 1 + int(s > 0.0)) % 3])
	for i in 5:                            # the lid
		part.call(Vector3(-w * 0.5 + w * (i + 0.5) / 5.0, h - 0.012, 0), Vector3(w / 5.0 - 0.012, 0.026, d), wood[i % 3])
	for sx in [-1.0, 1.0]:                 # posts at the corners
		for sz in [-1.0, 1.0]:
			part.call(Vector3(sx * (w * 0.5 - 0.035), h * 0.5 - 0.01, sz * (d * 0.5 - 0.006)), Vector3(0.075, h - 0.03, 0.028), wood[1])
			part.call(Vector3(sx * (w * 0.5 - 0.006), h * 0.5 - 0.01, sz * (d * 0.5 - 0.035)), Vector3(0.028, h - 0.03, 0.075), wood[1])
	return n


func _layers(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 4
	for c in n.get_children():
		_layers(c)


## Gold, on a blue and white ribbon.
func _make_medal(k: float) -> Node3D:
	var n := Node3D.new()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.22)
	gold.metallic = 0.85
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.7, 0.2)
	gold.emission_energy_multiplier = 0.15
	var c := CylinderMesh.new()
	c.top_radius = 0.055 * k
	c.bottom_radius = 0.055 * k
	c.height = 0.012 * k
	c.material = gold
	var coin := MeshInstance3D.new()
	coin.mesh = c
	coin.rotation.x = PI * 0.5
	coin.position.y = -0.09 * k
	n.add_child(coin)
	var star := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.03 * k
	sm.bottom_radius = 0.03 * k
	sm.height = 0.018 * k
	sm.radial_segments = 5
	sm.material = gold
	star.mesh = sm
	star.rotation.x = PI * 0.5
	star.position.y = -0.09 * k
	n.add_child(star)
	for i in 3:
		var r := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.016, 0.085, 0.006) * k
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.30, 0.66) if i != 1 else Color(0.95, 0.95, 0.93)
		b.material = m
		r.mesh = b
		r.position = Vector3((i - 1) * 0.016 * k, 0.0, 0)
		n.add_child(r)
	return n


# ---------------------------------------------------------------- the screen
func _screen() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 60
	add_child(_layer)
	for top in [true, false]:              # like in the cinema
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_bottom = 70.0 if top else 0.0
		bar.offset_top = 0.0 if top else -70.0
		_layer.add_child(bar)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_top = -168.0
	v.offset_bottom = -84.0
	v.alignment = BoxContainer.ALIGNMENT_END
	_layer.add_child(v)
	_who = _label(v, 19, Color(1.0, 0.82, 0.38))
	_words = _label(v, 27, Color(0.97, 0.97, 0.94))
	var skip := _label(_layer, 16, Color(0.75, 0.75, 0.72))
	skip.text = "Space: skip"
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -150.0
	skip.offset_top = -46.0
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)


func _label(v: Node, px: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	v.add_child(l)
	return l


# ---------------------------------------------------------------- the pictures
func _next() -> void:
	_cut += 1
	_t = 0.0
	if _cut >= CUTS.size():
		_end()
		return
	_pet_st = {"speed": 0.0}
	_pet_st.merge((_w["does"] as Array)[clampi(_cut - 1, 0, 2)] if _cut > 0 else {"sit": true} if kind in ["saint_bernard", "gorilla", "snow_monkey"] else {}, true)
	_medal.visible = _cut >= 1
	var pet: Vector3 = _pet.to_global(_w["pet"])
	for i in _men.size():
		var q: Dictionary = _men[i]
		var st: Dictionary = q["st"]
		var n: Node3D = q["node"]
		st["pet"] = 1.0 if (i == 0 or i == 1 and _cut == 0) and _cut < 3 else 0.0
		st["pet_at"] = n.to_local(pet) if i == 0 else n.to_local(_pet.to_global((_w["pet"] as Vector3) * Vector3(-1, 1, 1)))
		st["look_at"] = n.to_local(_pet.to_global(_w["head"]))
		st["salute"] = _cut == 2 and i in [2, 3]
		st["wave"] = _cut == 3 and i in [1, 4]
	if _cut < 3:
		var l: Array = (_w["lines"] as Array)[_cut]
		var sign_name := _sign(str(l[0]))
		_who.text = sign_name
		_words.text = str(l[1])
		game.calls.to_me(sign_name, str(l[1]), 5, "", 0.0)          # (with friends every computer plays its own goodbye)
	else:
		_who.text = ""
		_words.text = str(_w["end"])
		for q in _men:                     # and off they go
			q["st"]["kneel"] = false


## The real call sign of the one with that job (you, if it's yours).
func _sign(role: String) -> String:
	if game.me.kit_id == role:
		return game.me.call_sign
	for u in game.squad():
		if u.kit_id == role:
			return u.call_sign
	return game.me.call_sign


func camera(dt: float) -> bool:
	if not _on:
		return false
	_t += dt
	var long: float = CUTS[_cut]
	var k := clampf(_t / long, 0.0, 1.0)
	_black.color.a = maxf(1.0 - smoothstep(0.0, 0.7, _t) if _cut == 0 else 1.0 - smoothstep(0.0, 0.18, _t) if _cut == 3 else 0.0, smoothstep(long - 1.1, long - 0.1, _t) if _cut == 3 else 0.0)
	_live(dt)
	var s := float(_w["size"])
	var head: Vector3 = _pet.to_global(_w["head"])
	var right := _front.cross(Vector3.UP)
	var pos := Vector3.ZERO
	var to := Vector3.ZERO
	var fov := 40.0
	match _cut:
		0:                                     # everybody, the camera glides past
			var r := 3.9 + s * 1.7
			pos = _at + _front.rotated(Vector3.UP, lerpf(0.55, 0.10, k)) * r + Vector3(0, 1.45 + s * 0.12, 0)
			to = _at + Vector3(0, 0.95 + s * 0.18, 0)
			fov = 46.0
		1:                                     # its face, and a hand
			var r := 0.75 + s * 1.15
			pos = head + _front.rotated(Vector3.UP, lerpf(-0.62, -0.42, k)) * r + Vector3(0, 0.06 + 0.08 * s, 0)
			to = head.lerp(_pet.to_global(_w["pet"]), 0.35)
			fov = lerpf(38.0, 33.0, k)
		2:                                     # over its shoulder: who it's looking at
			pos = _pet.to_global((_w["head"] as Vector3) * Vector3(1, 1, 0.2)) - _front * (1.0 + s * 1.3) * 0.0 + _front * (2.2 + s * 1.5) + right * (1.7 + s * 0.4) * lerpf(1.0, 0.75, k) + Vector3(0, 0.35, 0)
			to = _at + Vector3(0, 1.05 + s * 0.12, 0) - _front * 0.4
			fov = 42.0
		3:                                     # from behind it, low: they walk off
			pos = _pet.to_global(Vector3(0, 0, 0)) - _front * (1.9 + s * 1.6) + right * (0.55 + s * 0.35) + Vector3(0, float((_w["head"] as Vector3).y) * 0.75 + 0.35 + 0.25 * k, 0)
			to = _at + _front * 5.0 + Vector3(0, 0.9 + float(_w.get("on", 0.0)) * 0.4, 0)
			fov = 44.0
	pos = _clear(to, pos)
	game.cam.global_position = pos
	game.cam.look_at(to, Vector3.UP)
	game.cam.fov = fov
	_fill.global_position = pos + Vector3(0, 1.1, 0) + right * 0.8
	if _t >= long:
		_next()
	return true


## Nothing between the camera and what it looks at.
func _clear(to: Vector3, pos: Vector3) -> Vector3:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(to, pos, 1))
	return pos if h.is_empty() else (h["position"] as Vector3).lerp(to, 0.08)


func _live(dt: float) -> void:
	Animals.animate(_pet, _pet_st, dt)
	for m in _more:
		if m[1].has("quokka"):
			m[1]["happy"] = maxf(0.0, sin((_t - 0.7 * int(m[1]["quokka"])) * 3.2)) if _cut in [1, 3] and _t > 0.7 * int(m[1]["quokka"]) else 0.0
			Animals.animate(m[0], m[1], dt)
			continue
		if _cut == 3 and m[1].has("sit"):
			m[1]["sit"] = false
			m[1]["beat"] = _t > 1.0
			m[1]["up"] = 1.0 if _t > 1.0 else 0.0
		Animals.animate(m[0], m[1], dt)
	for i in _men.size():
		var q: Dictionary = _men[i]
		var st: Dictionary = q["st"]
		var n: Node3D = q["node"]
		if _cut == 3 and _t > 0.15 * i:
			var dir := _front.rotated(Vector3.UP, (i - 2) * 0.10)
			q["v"] = move_toward(float(q["v"]), 1.55, dt * 1.8)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 3.2))
			var p := n.global_position - n.global_basis.z * float(q["v"]) * dt
			n.global_position = p.lerp(_ground(p), minf(1.0, dt * 12.0)) if absf(_ground(p).y - p.y) < 0.6 else p
			st["speed"] = float(q["v"])
			st["move"] = Vector2(0, 1)
			if st["wave"]:                    # they look back while they wave
				st["look_at"] = n.to_local(_pet.to_global(_w["head"]))
		Soldiers.animate(n, st, dt)


## Whatever goes wrong, nobody waits here for ever.
func _process(dt: float) -> void:
	if not _on:
		return
	_all_t += dt
	var limit := 6.0
	for c in CUTS:
		limit += float(c)
	if _all_t > limit:
		print("LINE the goodbye took too long and was ended")
		_end()


func _unhandled_input(e: InputEvent) -> void:
	if _on and _t > 0.4 and (e.is_action_pressed("up") or e.is_action_pressed("use") or e.is_action_pressed("menu")):
		get_viewport().set_input_as_handled()
		_end()


func _end() -> void:
	if not _on:
		return
	_on = false
	for n in _hid:
		if is_instance_valid(n):
			n.visible = true
	_hid.clear()
	game.cam.fov = _was_fov
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) and DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()
	finished.emit()
	queue_free()
