extends Control
## Behind the start screen: pictures from the game itself (scripts/dev/line_poster.gd takes them), drifting slowly and
## fading into each other, with sparks rising in front and the left side darkened so the words stay easy to read.

const Version := preload("res://scripts/line/version.gd")
const DIR := "res://art/start_%d.jpg"
const ROUGH := [1, 2, 6]          # people close to an explosion: only in the REALISTIC version, and never before somebody has picked it
const EACH := 11.0
const FADE := 2.2

var _pics: Array = []
var _a: TextureRect
var _b: TextureRect
var _t := 0.0
var _i := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_find()
	var sky := _shade(PackedColorArray([Color(0.05, 0.07, 0.13), Color(0.27, 0.2, 0.27), Color(0.75, 0.43, 0.3), Color(0.1, 0.1, 0.13)]), PackedFloat32Array([0.0, 0.45, 0.66, 0.67]), Vector2.ZERO, Vector2(0, 1))
	add_child(sky)
	if not _pics.is_empty():
		_i = randi() % _pics.size()
		_a = _pic(_pics[_i])
		_b = _pic(_pics[(_i + 1) % _pics.size()])
		_b.modulate.a = 0.0
	add_child(_shade(PackedColorArray([Color(0.01, 0.012, 0.02, 0.88), Color(0.01, 0.012, 0.02, 0.62), Color(0.01, 0.012, 0.02, 0.12), Color(0.01, 0.012, 0.02, 0.0)]), PackedFloat32Array([0.0, 0.32, 0.62, 1.0]), Vector2.ZERO, Vector2(1, 0)))
	add_child(_shade(PackedColorArray([Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.6)]), PackedFloat32Array([0.0, 0.2, 0.72, 1.0]), Vector2.ZERO, Vector2(0, 1)))
	_sparks()


func _find() -> void:
	_pics.clear()
	for i in range(1, 20):
		if ResourceLoader.exists(DIR % i) and (not i in ROUGH or Version.asked and Settings.blood):
			_pics.append(load(DIR % i))


## The other version was picked: other pictures.
func pictures() -> void:
	if _a == null:
		return
	_find()
	_a.texture = _pics[_i % _pics.size()]
	_b.texture = _pics[(_i + 1) % _pics.size()]


func _shade(c: PackedColorArray, at: PackedFloat32Array, from: Vector2, to: Vector2) -> TextureRect:
	var g := Gradient.new()
	g.colors = c
	g.offsets = at
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	var r := TextureRect.new()
	r.texture = t
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return r


func _pic(t: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(r)
	return r


func _sparks() -> void:
	var p := CPUParticles2D.new()
	p.amount = 70
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(900, 20)
	p.position = Vector2(960, 930)
	p.direction = Vector2(0.35, -1)
	p.spread = 22.0
	p.gravity = Vector2(6, -8)
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 130.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.2
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.75, 0.3, 0.0), Color(1.0, 0.65, 0.22, 0.95), Color(1.0, 0.32, 0.08, 0.55), Color(0.6, 0.1, 0.02, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	p.color_ramp = g
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)


func _process(dt: float) -> void:
	if _pics.is_empty():
		return
	_t += dt
	_move(_a, _t + FADE, _i)
	_move(_b, _t - (EACH - FADE), _i + 1)
	_b.modulate.a = smoothstep(EACH - FADE, EACH, _t) if _pics.size() > 1 else 0.0
	if _t >= EACH and _pics.size() > 1:
		_t -= EACH
		_i += 1
		_a.texture = _pics[_i % _pics.size()]
		_b.texture = _pics[(_i + 1) % _pics.size()]
		_b.modulate.a = 0.0
		_move(_a, _t + FADE, _i)


## A slow push in, each picture from its own side.
func _move(r: TextureRect, t: float, n: int) -> void:
	var u := clampf(t / (EACH + FADE), 0.0, 1.0)
	var k := lerpf(1.03, 1.11, u)
	r.pivot_offset = size * Vector2(0.75 if n % 2 == 0 else 0.45, 0.55)
	r.scale = Vector2.ONE * k
