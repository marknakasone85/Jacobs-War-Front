extends Control
## The team room between missions: an old boat house at Home Plate. Your fire team at ease, every animal you've made friends with
## (one more after each level), the wall map in the corner, and on the right what your coins buy: things for the team
## (gear.gd) and the armoury: pistols and parts for your guns (arms.gd), with the gun turning in front of you.
##   setup()   signal closed

signal closed

const Guns := preload("res://scripts/line/view_guns.gd")
const Gear := preload("res://scripts/line/gear.gd")
const Arms := preload("res://scripts/line/arms.gd")
const G := preload("res://scripts/line/guns.gd")
const Soldiers := preload("res://scripts/line/soldier_model.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")
const Kit := preload("res://scripts/line/town_kit.gd")
const Trophies := preload("res://scripts/line/trophies.gd")
const GOLD := Color(1.0, 0.82, 0.38)
const INK := Color(0.93, 0.93, 0.9)
## Who comes to live here after which level: kind, where, which way it looks (degrees), what it does.
const PETS := [[1, "barnaby", Vector3(-4.3, 0, -3.1), 205.0, {"bags": false, "graze": false}], [2, "pigeon", Vector3(1.05, 1.02, -3.35), 150.0, {}], [3, "saint_bernard", Vector3(-0.55, 0, -1.15), 170.0, {"sit": true}],
	[4, "giant_rat", Vector3(2.05, 0.80, -2.0), 200.0, {}], [5, "gorilla", Vector3(-0.65, 0, -4.35), 178.0, {"sit": true}], [7, "flash", Vector3(-2.35, 0, -0.9), 160.0, {"sit": true, "eat": true}],
	[8, "llama", Vector3(-5.5, 0, -4.9), 160.0, {}], [9, "kangaroo", Vector3(-3.35, 0, -4.95), 185.0, {}], [11, "snow_monkey", Vector3(2.5, 0.80, -2.25), 195.0, {"sit": true}], [12, "polar_bear", Vector3(-4.75, 0, -0.35), 150.0, {}]]

var _view: SubViewport
var _world: Node3D
var _men: Array = []               # [node, st]
var _pets: Array = []              # [node, st]
var _toys: Array = []              # the monsters you've beaten, on their shelf
var _t := 0.0
var _cam: Camera3D
var _list: VBoxContainer
var _head: Label
var _note: Label                   # what just happened: bought, or how many coins are missing
var _page := "gear"
var _gun := "rifle"                # the one on the table in the armoury
var _tabs: HBoxContainer
var _bar: HFlowContainer            # which gun: it stays where it is when the list is turned
var _show: Node3D                  # the gun that turns in front of you
var _shown := ""
var _spin := 0.0
var _stage: Node3D                 # behind and in front of it: a dark curtain and two lights only for the gun
const GUN_LAYER := 1 << 18


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.02, 0.02, 0.025)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	box.add_child(_view)
	_world = Node3D.new()
	_view.add_child(_world)
	_gun = str((G.KIT.get(str(Profile.data.get("line_kit", "rifleman")), G.KIT["rifleman"])["guns"] as Array)[0])          # yours is on the table
	_room()
	_people()
	_shop()


# ---------------------------------------------------------------- the room
func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(size: Vector3, p: Vector3, m: Material, r := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	i.mesh = b
	i.material_override = m
	i.position = p
	i.rotation = r
	_world.add_child(i)
	return i


func _room() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.70, 0.50, 0.38)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.52, 0.46)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.glow_enabled = true
	env.environment = e
	_world.add_child(env)
	var floor_a := _mat(Color(0.36, 0.25, 0.16), 0.7)
	var floor_b := _mat(Color(0.31, 0.21, 0.135), 0.75)
	for i in 40:                           # floor boards
		_box(Vector3(0.44, 0.06, 13.0), Vector3(-8.8 + i * 0.45, -0.03, -1.5), floor_a if i % 3 != 1 else floor_b)
	var wall := _mat(Color(0.47, 0.52, 0.50))
	var wall2 := _mat(Color(0.42, 0.47, 0.455))
	for i in 38:                           # the back wall, planks standing up, a gap in the middle for the big window
		var x := -8.6 + i * 0.47
		if absf(x) < 2.35:
			_box(Vector3(0.45, 1.0, 0.1), Vector3(x, 0.5, -6.0), wall if i % 2 == 0 else wall2)
			_box(Vector3(0.45, 1.3, 0.1), Vector3(x, 3.9, -6.0), wall if i % 2 == 0 else wall2)
		else:
			_box(Vector3(0.45, 4.6, 0.1), Vector3(x, 2.3, -6.0), wall if i % 2 == 0 else wall2)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.12, 4.6, 13.0), Vector3(s * 8.9, 2.3, -0.5), wall2)
	var beam := _mat(Color(0.27, 0.18, 0.11))
	var roof := _mat(Color(0.33, 0.23, 0.15))
	for i in 28:
		_box(Vector3(18.0, 0.05, 0.44), Vector3(0, 4.62, -5.9 + i * 0.46), roof)
	for x in [-6.0, -2.4, 2.4, 6.0]:
		_box(Vector3(0.2, 4.6, 0.2), Vector3(x, 2.3, -5.85), beam)
		_box(Vector3(0.18, 0.26, 12.0), Vector3(x, 4.35, -0.5), beam)
	for q in [[Vector3(4.9, 0.1, 0.16), Vector3(0, 1.02, -5.92)], [Vector3(4.9, 0.1, 0.12), Vector3(0, 3.24, -5.92)], [Vector3(0.09, 2.2, 0.1), Vector3(-0.8, 2.12, -5.95)], [Vector3(0.09, 2.2, 0.1), Vector3(0.8, 2.12, -5.95)], [Vector3(4.8, 0.07, 0.1), Vector3(0, 2.2, -5.95)]]:
		_box(q[0], q[1], beam)
	# outside the window: the sea in the evening
	var sky := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(26, 12)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.30, 0.34, 0.52), Color(0.93, 0.56, 0.36), Color(1.0, 0.80, 0.50), Color(0.32, 0.36, 0.46), Color(0.14, 0.20, 0.29)])
	g.offsets = PackedFloat32Array([0.0, 0.42, 0.545, 0.56, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = gt
	qm.material = sm
	sky.mesh = qm
	sky.position = Vector3(0, 2.7, -13.0)
	_world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.70, 0.42)
	sun.light_energy = 1.5
	sun.rotation = Vector3(-0.36, PI + 0.35, 0)
	sun.shadow_enabled = true
	_world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(1.0, 0.90, 0.78)
	fill.light_energy = 0.75
	fill.rotation = Vector3(-0.7, 0.5, 0)
	_world.add_child(fill)
	# lamps
	var warm := _mat(Color(1.0, 0.86, 0.6))
	warm.emission_enabled = true
	warm.emission = Color(1.0, 0.78, 0.45)
	warm.emission_energy_multiplier = 2.2
	for x in [-3.6, 3.4]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, 3.1, -1.6)
		l.light_color = Color(1.0, 0.80, 0.55)
		l.omni_range = 7.5
		l.light_energy = 2.2
		l.shadow_enabled = true
		_world.add_child(l)
		_box(Vector3(0.02, 1.1, 0.02), Vector3(x, 3.85, -1.6), _mat(Color(0.08, 0.08, 0.08)))
		var shade := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.06
		c.bottom_radius = 0.3
		c.height = 0.22
		shade.mesh = c
		shade.material_override = _mat(Color(0.12, 0.30, 0.24), 0.4)
		shade.position = Vector3(x, 3.28, -1.6)
		_world.add_child(shade)
		var bulb := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.07
		s.height = 0.14
		bulb.mesh = s
		bulb.material_override = warm
		bulb.position = Vector3(x, 3.16, -1.6)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world.add_child(bulb)
	# furniture: a long table with mugs and a map, a bench, lockers, a shelf, crates, a rug, straw for Barnaby
	var wood := _mat(Color(0.45, 0.30, 0.17), 0.6)
	_box(Vector3(2.3, 0.07, 0.95), Vector3(2.0, 0.78, -2.1), wood)
	for x in [1.0, 3.0]:
		for z in [-2.45, -1.75]:
			_box(Vector3(0.08, 0.75, 0.08), Vector3(x, 0.375, z), wood)
	_box(Vector3(0.9, 0.006, 0.62), Vector3(1.35, 0.82, -2.1), _mat(Color(0.86, 0.80, 0.66)), Vector3(0, 0.12, 0))
	for q in [[Vector3(1.8, 0.87, -1.85), Color(0.75, 0.16, 0.13)], [Vector3(2.8, 0.87, -1.9), Color(0.16, 0.33, 0.66)], [Vector3(1.1, 0.87, -2.4), Color(0.9, 0.88, 0.82)]]:
		var mug := MeshInstance3D.new()
		var mc := CylinderMesh.new()
		mc.top_radius = 0.045
		mc.bottom_radius = 0.042
		mc.height = 0.11
		mug.mesh = mc
		mug.material_override = _mat(q[1], 0.35)
		mug.position = q[0]
		_world.add_child(mug)
	_box(Vector3(2.0, 0.06, 0.34), Vector3(2.0, 0.45, -1.2), wood)
	for x in [1.2, 2.8]:
		_box(Vector3(0.07, 0.44, 0.3), Vector3(x, 0.22, -1.2), wood)
	var steel := _mat(Color(0.26, 0.36, 0.38), 0.45, 0.4)
	for i in 5:
		_box(Vector3(0.62, 1.95, 0.5), Vector3(4.2 + i * 0.66, 0.98, -5.6), steel)
		_box(Vector3(0.03, 0.12, 0.03), Vector3(4.42 + i * 0.66, 1.05, -5.33), _mat(Color(0.8, 0.8, 0.78), 0.3, 0.8))
	var green := _mat(Color(0.25, 0.30, 0.17))
	for q in [[Vector3(1.0, 0.56, 0.7), Vector3(1.2, 0.28, -5.3), 0.1], [Vector3(1.0, 0.45, 0.7), Vector3(1.05, 0.79, -5.35), -0.08], [Vector3(1.1, 0.5, 0.7), Vector3(-2.4, 0.25, -5.4), 0.2]]:
		_box(q[0], q[1], green, Vector3(0, q[2], 0))
	_box(Vector3(3.0, 0.012, 2.1), Vector3(-0.9, 0.006, -1.2), _mat(Color(0.36, 0.13, 0.11), 0.95))
	_box(Vector3(2.7, 0.014, 1.8), Vector3(-0.9, 0.008, -1.2), _mat(Color(0.78, 0.66, 0.44), 0.95))
	_box(Vector3(2.4, 0.016, 1.5), Vector3(-0.9, 0.010, -1.2), _mat(Color(0.34, 0.13, 0.11), 0.95))
	var straw := _mat(Color(0.82, 0.66, 0.30))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 70:
		_box(Vector3(0.5, 0.012, 0.02), Vector3(-4.4 + rng.randf_range(-1.3, 1.3), 0.01 + rng.randf() * 0.05, -3.2 + rng.randf_range(-1.1, 1.1)), straw, Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1)))
	_box(Vector3(1.3, 0.55, 0.6), Vector3(-5.6, 0.27, -5.3), straw)
	# the wall map: a cork board with pins for every level you've done
	_box(Vector3(2.5, 1.5, 0.06), Vector3(-4.2, 2.45, -5.9), _mat(Color(0.56, 0.40, 0.24)))
	_box(Vector3(2.2, 1.2, 0.02), Vector3(-4.2, 2.45, -5.86), _mat(Color(0.86, 0.80, 0.67)))
	var done := int(Profile.data.get("line_done", 0))
	for i in mini(done, 13):
		var pin := MeshInstance3D.new()
		var ps := SphereMesh.new()
		ps.radius = 0.035
		ps.height = 0.07
		pin.mesh = ps
		pin.material_override = _mat(Color(0.85, 0.12, 0.1), 0.3)
		pin.position = Vector3(-5.1 + fmod(i * 0.77, 1.8), 2.05 + fmod(i * 0.53, 0.8), -5.83)
		_world.add_child(pin)
	_cam = Camera3D.new()
	_cam.fov = 47.0
	_world.add_child(_cam)
	_cam.current = true


func _people() -> void:
	var kit := str(Profile.data.get("line_kit", "rifleman"))
	var done := int(Profile.data.get("line_done", 0))
	var dog := done >= 3
	# [kit, where, which way they look (degrees), what they do]
	var who := [["rifleman", Vector3(0.62, 0, -3.0), 190.0, {}], ["medic", Vector3(0.35, 0, -0.95) if dog else Vector3(-1.5, 0, -2.4), 90.0 if dog else 170.0, {"kneel": true, "pet": 1.0} if dog else {}],
		["heavy", Vector3(3.45, 0, -1.25), 165.0, {}], ["sniper", Vector3(-2.1, 0, -4.3), 190.0, {}], ["engineer", Vector3(2.35, 0, -3.15), 175.0, {}]]
	for q in who:
		var body := str(G.KIT[q[0]]["body"])
		var m: Node3D = Soldiers.build(body, 1, "medic:desert" if q[0] == "medic" else "desert", 0)
		_world.add_child(m)
		m.position = q[1]
		m.rotation.y = deg_to_rad(float(q[2]))
		var st := {"speed": 0.0, "aim": 0.0, "slung": true, "weapon": "rifle"}
		st.merge(q[3], true)
		if q[0] == kit:
			st["wave"] = true              # that's you
		_men.append([m, st, q[0]])
	for q in PETS:
		if done < int(q[0]):
			continue
		var a: Node3D = Animals.build(q[1], 0)
		_world.add_child(a)
		a.position = q[2]
		a.rotation.y = deg_to_rad(float(q[3]))
		var st := {"speed": 0.0}
		st.merge(q[4], true)
		_pets.append([a, st])
	_toys = Trophies.put_up(_world)
	for m in _men:                         # the medic strokes the dog
		if m[1].has("pet"):
			m[1]["pet_at"] = (m[0] as Node3D).to_local(_world.to_global(Vector3(-0.38, 0.93, -1.05)))


func _process(dt: float) -> void:
	if is_instance_valid(_show):
		_spin += dt
		_show.rotation = Vector3(0.12, PI * 0.5 + 0.25 + _spin * 0.5, 0)
		_shine(_show)
	_t += dt
	for m in _men:
		if m[1].has("wave") and _t > 3.5:
			m[1].erase("wave")
		Soldiers.animate(m[0], m[1], dt)
	for a in _pets:
		Animals.animate(a[0], a[1], dt)
	Trophies.animate(_toys, dt)
	_cam.position = Vector3(1.75 + sin(_t * 0.11) * 0.5, 1.85 + sin(_t * 0.17) * 0.06, 6.0)
	_cam.look_at(Vector3(1.85 + sin(_t * 0.11) * 0.18, 1.12, -2.6), Vector3.UP)


# ---------------------------------------------------------------- the shop
func _label(v: Control, t: String, px: int, c: Color, wrap := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return l


func _shop() -> void:
	var title := VBoxContainer.new()
	title.position = Vector2(56, 40)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	_label(title, "THE TEAM ROOM", 50, GOLD, false)
	var done := int(Profile.data.get("line_done", 0))
	_label(title, "Finish a level and somebody new moves in." if done == 0 else "%d of your friends live here now." % _pets.size() if _pets.size() != 1 else "Barnaby lives here now. He eats the furniture.", 20, INK, false)
	var card := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.015, 0.02, 0.03, 0.80)
	skin.set_corner_radius_all(8)
	skin.set_content_margin_all(20)
	card.add_theme_stylebox_override("panel", skin)
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -560.0
	card.offset_right = -36.0
	card.offset_top = 36.0
	card.offset_bottom = -36.0
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	_head = _label(v, "", 26, GOLD)
	_note = _label(v, "Click something to buy it.", 17, Color(0.82, 0.82, 0.8))
	_note.custom_minimum_size = Vector2(0, 46)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	v.add_child(_tabs)
	for q in [["gear", "THE TEAM"], ["arms", "WEAPONS"]]:
		var tab := Button.new()
		tab.name = "Tab_" + str(q[0])
		tab.text = q[1]
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 44)
		tab.add_theme_font_size_override("font_size", 20)
		var id: String = q[0]
		tab.pressed.connect(func() -> void:
			_page = id
			_say("Click something to buy it.", true)
			(_list.get_parent() as ScrollContainer).scroll_vertical = 0
			_fill())
		_tabs.add_child(tab)
	_bar = HFlowContainer.new()
	_bar.add_theme_constant_override("h_separation", 6)
	_bar.add_theme_constant_override("v_separation", 6)
	v.add_child(_bar)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	var b := Button.new()
	b.name = "Back"
	b.text = "BACK"
	b.custom_minimum_size = Vector2(0, 54)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(_close)
	v.add_child(b)
	_fill()
	b.grab_focus.call_deferred()


func _fill() -> void:
	for c in _list.get_children() + _bar.get_children():
		c.name = "Gone"                       # (it goes at the end of this step, and the new one wants its name)
		c.queue_free()
	_bar.visible = _page == "arms"
	_head.text = "%d coins" % Gear.cash()
	for t in _tabs.get_children():
		(t as Button).set_pressed_no_signal(t.name == "Tab_" + _page)
	_turn_out()
	if _page == "arms":
		_armoury()
		return
	for it in Gear.ITEMS:
		var t: int = Gear.tier(it["id"])
		var steps: int = (it["cost"] as Array).size()
		var p: int = Gear.price(it["id"])
		var id: String = it["id"]
		var nm := str(it["name"])
		_row(nm + ("   " + "●".repeat(t) + "○".repeat(steps - t) if steps > 1 or t > 0 else ""), str(it["text"][mini(t, steps - 1)]), "Buy_" + id, p, "YOURS" if p < 0 else "", t > 0, func() -> String:
			return "%s: it goes with you from the next level on." % nm if Gear.buy(id) else "")
	_label(_list, "Every level pays coins: for finishing it, for what you did, more on Normal and Hard, and 150 for every new medal. Medals: finish it, go down three times at most, shoot well, play on Hard.", 15, Color(0.7, 0.7, 0.68))


# ---------------------------------------------------------------- the armoury
const TABLE := [["rifle", "Rifle"], ["smg", "SMG"], ["shotgun", "Shotgun"], ["mg", "Machine gun"], ["sniper", "Sniper"], ["side", "Pistols"]]


func _armoury() -> void:
	for q in TABLE:
		var b := Button.new()
		b.name = "Gun_" + str(q[0])
		b.text = q[1]
		b.toggle_mode = true
		b.set_pressed_no_signal(q[0] == _gun or q[0] == "side" and Arms.SIDES.has(_gun))
		b.add_theme_font_size_override("font_size", 17)
		b.custom_minimum_size = Vector2(0, 40)
		var id: String = q[0]
		b.pressed.connect(func() -> void:
			_gun = Arms.side() if id == "side" else id
			(_list.get_parent() as ScrollContainer).scroll_vertical = 0
			_fill())
		_bar.add_child(b)
	if Arms.SIDES.has(_gun):
		_label(_list, "Everybody goes out with a pistol. Choose yours.", 15, Color(0.7, 0.7, 0.68))
		for id in Arms.SIDES:
			var g: Dictionary = G.GUNS[id]
			var mine: bool = Arms.owns_side(id)
			var here: String = id
			_row(str(g["name"]), str(g["how"]) + "  %d shots." % int(g["mag"]), "Side_" + id, 0 if mine else int(Arms.SIDES[id]), "WITH YOU" if Arms.side() == id else ("TAKE IT" if mine else ""), Arms.side() == id or id == _gun, func() -> String:
				_gun = here
				if Arms.owns_side(here):
					Arms.set_side(here)
				elif not Arms.buy_side(here):
					return ""
				return "The %s goes with you." % g["name"])
	var gun: Dictionary = G.GUNS[_gun]
	_label(_list, "Parts for: %s" % gun["name"], 20, GOLD)
	var who := _carrier(_gun)
	if who != "":
		_label(_list, who, 15, Color(0.7, 0.7, 0.68))
	var on: Dictionary = Arms.fitted(_gun)
	for place in Arms.PLACES:
		for p in Arms.parts_for(_gun):
			var it: Dictionary = Arms.PARTS[p]
			if it["place"] != place:
				continue
			var mine: bool = Arms.owns(_gun, p)
			var fits: bool = on.get(place, "") == p
			var part: String = p
			_row(str(it["name"]) + "   (%s)" % str(Arms.PLACE_NAMES[place]).to_lower(), str(it["text"]), "Part_" + p, 0 if mine else int(it["cost"]), "ON" if fits else ("PUT ON" if mine else ""), fits, func() -> String:
				if Arms.owns(_gun, part):
					Arms.fit(_gun, part)
					return "%s: %s." % [it["name"], "on" if Arms.fitted(_gun).get(it["place"], "") == part else "off"]
				return "%s: it's on your %s." % [it["name"], str(gun["name"]).to_lower()] if Arms.buy(_gun, part) else "")
	if Arms.parts_for(_gun).is_empty():
		_label(_list, "Nothing to change on this one. It's perfect.", 16, INK)
	_label(_list, "A part is yours for good. Click it to take it off or put it on again. Only one at each place.", 15, Color(0.7, 0.7, 0.68))


## Who carries this gun: parts for somebody else's don't help you.
func _carrier(gun: String) -> String:
	if Arms.SIDES.has(gun):
		return ""
	var you := str(Profile.data.get("line_kit", "rifleman"))
	var names := []
	for k in G.KIT:
		if gun in G.KIT[k]["guns"]:
			if k == you:
				return "You carry this one: you're the %s." % G.KIT[k]["name"]
			names.append(str(G.KIT[k]["name"]))
	return "Only for the %s. You're the %s." % [" and the ".join(names), G.KIT.get(you, G.KIT["rifleman"])["name"]] if not names.is_empty() else ""


## One thing in the shop. The whole of it can be clicked, not only the button (clicking the name did nothing, and it looked as if nothing
## could be bought). `cost` 0: it's yours; `word`: what the button says then. `does` returns what to say, "" when it couldn't be done.
func _row(title: String, text: String, nm: String, cost: int, word: String, lit: bool, does: Callable) -> void:
	var dear := cost > Gear.cash()
	var cell := PanelContainer.new()
	cell.name = "Row_" + nm
	cell.mouse_filter = Control.MOUSE_FILTER_PASS          # (the wheel still turns the list)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(1, 1, 1, 0.0)
	skin.set_corner_radius_all(6)
	skin.content_margin_left = 6.0
	skin.content_margin_top = 3.0
	skin.content_margin_bottom = 3.0
	cell.add_theme_stylebox_override("panel", skin)
	cell.mouse_entered.connect(func() -> void: skin.bg_color.a = 0.09)
	cell.mouse_exited.connect(func() -> void: skin.bg_color.a = 0.0)
	_list.add_child(cell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(row)
	var w := VBoxContainer.new()
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(w)
	_label(w, title, 19, GOLD if lit else INK)
	_label(w, text, 15, Color(0.82, 0.82, 0.8))
	var b := Button.new()
	b.name = nm
	b.text = word if cost <= 0 else ("%d" % cost if dear else "BUY  %d" % cost)
	b.disabled = cost < 0 or dear
	if b.disabled:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE          # (the row answers for it)
	b.custom_minimum_size = Vector2(118, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 18)
	if cost > 0 and not dear:
		for q in [["normal", 0.92], ["hover", 1.12], ["pressed", 0.75], ["focus", 1.12]]:
			var f := StyleBoxFlat.new()
			f.bg_color = Color(GOLD.r * float(q[1]), GOLD.g * float(q[1]), GOLD.b * float(q[1]))
			f.set_corner_radius_all(6)
			b.add_theme_stylebox_override(q[0], f)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, Color(0.10, 0.08, 0.03))
	elif lit:
		b.add_theme_color_override("font_color", GOLD)
	row.add_child(b)
	var go := func() -> void:
		var said := ""
		if cost < 0:
			said = "You have all of that already."
		elif dear:
			said = "That costs %d. You need %d more coins: every level and every hunt pays." % [cost, cost - Gear.cash()]
		else:
			said = does.call()
		if Sfx.has_method("play_ui"):
			Sfx.play_ui("click")
		if cost < 0 or dear:
			_say(said, false)
		else:
			_fill()
			_say(said if said != "" else "That didn't work. Try it again.", said != "")
	b.pressed.connect(go)
	cell.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_held = nm
			elif _held == nm:
				_held = ""
				cell.accept_event()
				go.call())


var _held := ""                    # the row the mouse button went down on

## What just happened, under the coins.
func _say(t: String, good: bool) -> void:
	_note.text = t
	_note.add_theme_color_override("font_color", Color(0.60, 0.95, 0.60) if good else Color(1.0, 0.70, 0.45))


## The gun with everything that's on it, turning slowly in front of the camera.
func _turn_out() -> void:
	var want := "" if _page != "arms" else _gun + str(Arms.fitted(_gun))
	if want == _shown:
		return
	_shown = want
	if is_instance_valid(_show):
		_show.queue_free()
	_show = null
	_spin = 0.0
	if _stage == null:
		_make_stage()
	_stage.visible = want != ""
	if want == "":
		return
	_show = Guns.display(_gun, Arms.fitted(_gun))
	_cam.add_child(_show)
	_show.position = Vector3(-0.32, 0.02, -1.05)
	if _show.has_signal("made") and not _show.has_meta("size"):          # it's still being made
		_show.connect("made", _to_size, CONNECT_ONE_SHOT)
	_to_size()


func _make_stage() -> void:
	_stage = Node3D.new()
	_cam.add_child(_stage)
	var q := QuadMesh.new()
	q.size = Vector2(8, 5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.03, 0.03, 0.04, 0.80)
	q.material = m
	var c := MeshInstance3D.new()
	c.mesh = q
	c.position = Vector3(0, 0, -1.75)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(c)
	for l in [[Vector3(-1.1, 0.7, -0.35), 1.5, Color(1.0, 0.95, 0.88)], [Vector3(0.5, 0.35, -0.3), 0.8, Color(0.80, 0.88, 1.0)], [Vector3(-0.3, 0.6, -1.6), 1.1, Color(1.0, 0.85, 0.6)]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_energy = l[1]
		o.light_color = l[2]
		o.omni_range = 3.0
		o.light_cull_mask = GUN_LAYER
		_stage.add_child(o)


## The lights are only for the gun: it goes on a layer of its own (its parts arrive when they're ready).
func _shine(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = GUN_LAYER
	for c in n.get_children():
		_shine(c)


## A pistol fills as much of the picture as a rifle.
func _to_size() -> void:
	if is_instance_valid(_show) and _show.has_meta("size"):
		var l: float = (_show.get_meta("size") as Vector3).length() if _show.get_meta("size") is Vector3 else float(_show.get_meta("size"))
		_show.scale = Vector3.ONE * clampf(0.62 / maxf(l, 0.05), 0.5, 2.2)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()
