extends Node
## The recorded sounds (res://sounds, cut by tools/make_sounds.py, credits in sounds/CREDITS.md).
## `play("guns/rifle_near", pos)` picks one of rifle_near_1, _2, ... at random, never the same twice in a row.
## Everything was cut to the same peak, so how loud a thing is lives here (LOUD).

const DIR := "res://sounds"
const VOICES := 44
const SOUND_SPEED := 340.0
## Decibels for a whole group, or for one name (the name wins). Measured with scripts/dev/sound_levels.gd, not guessed.
const LOUD := {
	"big/howitzer": 2.0, "big/howitzer_short": 1.4, "big/rocket": 7.0, "big/rocket_close": 3.5, "big/tank_gun": 9.6,
	"boom/bang": 2.8, "boom/blast": 11.9, "boom/cannon": 5.3, "boom/distant": -5.0, "break/glass": -0.3,
	"break/glass_big": 9.7, "break/metal": -3.4, "break/rock": 8.5, "break/wood": 3.9, "door/metal_open": -3.1,
	"door/wood_slam": -9.9, "guns/ak_far": 5.5, "guns/ak_near": 3.8, "guns/mg_far": 6.2, "guns/mg_near": 4.0,
	"guns/pistol_far": 12.9, "guns/pistol_near": 5.4, "guns/rifle_far": 6.1, "guns/rifle_near": 4.1,
	"guns/shotgun_far": 6.8, "guns/shotgun_near": 4.5, "guns/smg_far": 10.4, "guns/smg_near": 6.8,
	"guns/sniper_far": 5.2, "guns/sniper_near": 5.2, "hit/metal": 7.5, "hit/stone": -8.3, "hit/wood": -17.6,
	"loop": -6.0, "reload/pistol": -5.0, "reload/pump": -17.5, "reload/rifle": -8.4, "reload/rifle_b": -12.5,
	"reload/shotgun": -17.0, "knife/swish": -15.0, "fire/crackle": -11.0, "step/concrete": -12.2, "step/grass": -1.0, "step/gravel": -7.7, "step/mud": -4.6,
	"step/snow": -13.0, "step/stairs": -13.7, "step/stone": -6.7, "step/wood": -16.2, "weather/siren": 14.7,
	"weather/thunder": -6.0, "ape/drum": -7.0, "ape/grunt": -5.0, "ape/hoot": -14.0, "ape/munch": -20.0, "sloth/up": -10.0, "sloth/stars": -6.0, "ape/slam": 6.0,
	"guns/p45_near": -3.6, "guns/p45_far": 3.0, "guns/p57_near": -1.0, "guns/p57_far": 6.0, "guns/wheel_near": -5.0, "guns/wheel_far": 3.0, "guns/gl40_near": -7.6, "guns/gl40_far": -1.0,
	"guns/quiet_near": -6.7, "guns/quiet_far": -5.0, "reload/wheel": -5.0, "reload/gl40": -6.0}
## The same for your own gun, hands and feet (play_flat).
const MINE := {
	"knife/swish": -8.0,
	"guns/ak_near": 13.9, "guns/mg_near": 18.8, "guns/pistol_near": 15.5, "guns/rifle_near": 15.0,
	"guns/shotgun_near": 18.4, "guns/smg_near": 16.3, "guns/sniper_near": 20.1, "reload/pistol": -14.0,
	"reload/pump": -16.6, "reload/rifle": -8.5, "reload/rifle_b": -14.1, "reload/shotgun": -17.6,
	"step/concrete": -12.8, "step/grass": -14.1, "step/gravel": -14.6, "step/mud": -7.6, "step/snow": -13.8,
	"step/stairs": -16.2, "step/stone": -6.6, "step/wood": -19.1,
	"guns/p45_near": -2.4, "guns/p57_near": 0.4, "guns/wheel_near": -3.8, "guns/gl40_near": -5.0, "guns/quiet_near": -6.8, "reload/wheel": -6.0, "reload/gl40": -9.0}
## How far away a sound is still as loud as beside you (metres): big things carry.
const SIZE := {"guns": 16.0, "big": 45.0, "boom": 34.0, "break": 9.0, "hit": 6.0, "step": 4.0, "reload": 4.0, "loop": 18.0,
	"door": 7.0, "weather": 60.0, "ape": 12.0}

var _sets := {}                 # "guns/rifle_near" -> [streams]
var _last := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _busy_until := PackedFloat32Array()
var _flat: Array[AudioStreamPlayer] = []
var _flat_next := 0
var _later: Array = []          # [time, name, pos, db, pitch]
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for g in ResourceLoader.list_directory(DIR):
		if not str(g).ends_with("/"):
			continue
		var group := str(g).trim_suffix("/")
		for f in ResourceLoader.list_directory(DIR + "/" + group):
			var file := str(f)
			if not (file.ends_with(".wav") or file.ends_with(".ogg")):
				continue
			var s: AudioStream = load("%s/%s/%s" % [DIR, group, file])
			if s == null:
				continue
			var base := file.get_basename()
			var cut := base.rfind("_")
			if cut > 0 and base.substr(cut + 1).is_valid_int():
				base = base.substr(0, cut)
			var key := group + "/" + base
			if group == "loop" and s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			if not _sets.has(key):
				_sets[key] = []
			_sets[key].append(s)
	_sets["fire/crackle"] = [_crackle()]
	_sets["knife/swish"] = [_swish(0.20, 1.0), _swish(0.17, 1.25)]
	var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_db = 8.0
		p.panning_strength = 1.3
		add_child(p)
		_pool.append(p)
	_busy_until.resize(VOICES)
	for i in 10:
		var q := AudioStreamPlayer.new()
		q.bus = bus
		add_child(q)
		_flat.append(q)


## The sounds of the guns from the armoury (gun_sounds.gd makes them): only the ones somebody carries. Started when you put them on,
## fetched when they're done, so nobody waits for them.
func add_guns(names: Array) -> void:
	if names.is_empty():
		return
	var s := load("res://scripts/line/gun_sounds.gd") as GDScript
	s.start(names)
	while not s.ready():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_sets.merge(s.take(), true)


## The gorillas' voices are only made in the level that has gorillas.
func add_apes() -> void:
	_sets.merge((load("res://scripts/line/ape_sounds.gd") as GDScript).all(), true)


func has(key: String) -> bool:
	return _sets.has(key)


func count() -> int:
	var n := 0
	for k in _sets:
		n += (_sets[k] as Array).size()
	return n


static func _table(t: Dictionary, key: String, fallback: float) -> float:
	if t.has(key):
		return float(t[key])
	return float(t.get(key.get_slice("/", 0), fallback))


func _pick(key: String) -> AudioStream:
	var a: Array = _sets.get(key, [])
	if a.is_empty():
		return null
	var i := randi() % a.size()
	if a.size() > 1 and i == int(_last.get(key, -1)):
		i = (i + 1) % a.size()
	_last[key] = i
	return a[i]


## A fire: a low rumble, a hiss, and snaps at odd moments. The end runs into the start.
static func _crackle() -> AudioStreamWAV:
	const N := 55125
	var v := PackedFloat32Array()
	v.resize(N)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var low := 0.0
	var snap := 0.0
	for i in N:
		var x := rng.randf_range(-1.0, 1.0)
		low += (x - low) * 0.035
		if rng.randf() < 0.0011:
			snap = rng.randf_range(0.25, 0.9)
		snap *= 0.985
		v[i] = low * 1.5 + x * 0.018 + x * snap * snap * 0.6
	var d := PackedByteArray()
	d.resize((N - 4000) * 2)
	for i in N - 4000:
		var y := v[i]
		if i < 4000:
			y = lerpf(v[N - 4000 + i], v[i], i / 4000.0)
		d.encode_s16(i * 2, int(clampf(y, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.data = d
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = N - 4000
	return s


## A blade through the air: noise through a filter that opens and closes. (No recording needed for this one.)
static func _swish(secs: float, high: float) -> AudioStreamWAV:
	var n := int(secs * 22050.0)
	var d := PackedByteArray()
	d.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(high * 100.0)
	var low := 0.0
	var band := 0.0
	for i in n:
		var u := float(i) / n
		var f := (0.12 + 0.42 * sin(PI * pow(u, 0.7))) * high
		var x := rng.randf_range(-1.0, 1.0)
		low += f * band
		band += f * (x - low - 0.55 * band)
		d.encode_s16(i * 2, int(clampf(band * pow(sin(PI * u), 1.6) * 0.75, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.data = d
	return s


## A sound in the world. Far away it arrives late, as it does in life.
func play(key: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if is_instance_valid(Net.wire) and Net.wire.loud > 0:          # the mission plays it: for everybody (wire.gd)
		Net.wire.pass_on("sound", [key, pos, float(db), float(pitch)])
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(pos)
		if d > 45.0:
			_later.append([_t + d / SOUND_SPEED, key, pos, db, pitch])
			return
	_play_now(key, pos, db, pitch)


func _play_now(key: String, pos: Vector3, db: float, pitch: float) -> void:
	var s := _pick(key)
	if s == null:
		return
	var best := 0
	for i in VOICES:
		if _busy_until[i] < _busy_until[best]:
			best = i
	var p := _pool[best]
	p.stream = s
	p.volume_db = db + _table(LOUD, key, 0.0)
	p.unit_size = _table(SIZE, key, 10.0)
	p.max_distance = p.unit_size * 40.0
	p.pitch_scale = clampf(pitch * randf_range(0.96, 1.04), 0.3, 3.0)
	p.global_position = pos
	p.play()
	_busy_until[best] = _t + s.get_length() * 0.7


## Your own gun, hands and head: no position.
func play_flat(key: String, db := 0.0, pitch := 1.0) -> void:
	if is_instance_valid(Net.wire) and Net.wire.loud > 0 and Net.wire.pass_on("sound2", [key, float(db), float(pitch)]):
		return
	var s := _pick(key)
	if s == null:
		return
	var p := _flat[_flat_next]
	_flat_next = (_flat_next + 1) % _flat.size()
	p.stream = s
	p.volume_db = db + _table(MINE, key, 0.0)
	p.pitch_scale = clampf(pitch * randf_range(0.97, 1.03), 0.3, 3.0)
	p.play()


## A shot: the close recording near you, the one made from farther away beyond that.
func gun(id: String, pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(pos) if cam else 0.0
	play("guns/%s_%s" % [id, "near" if d < 28.0 else "far"], pos, 0.0 if d < 28.0 else 3.0)


## A loop that stays with a node until the node goes or `stop()` is called on what this returns.
func loop_on(key: String, node: Node3D, db := 0.0) -> AudioStreamPlayer3D:
	var s := _pick(key)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = _pool[0].bus
	p.volume_db = db + _table(LOUD, key, 0.0)
	p.unit_size = _table(SIZE, key, 10.0)
	p.max_db = 6.0
	node.add_child(p)
	p.play()
	return p


func _process(dt: float) -> void:
	_t += dt
	var i := 0
	while i < _later.size():
		if float(_later[i][0]) <= _t:
			var l: Array = _later[i]
			_later.remove_at(i)
			_play_now(str(l[1]), l[2], float(l[3]), float(l[4]))
		else:
			i += 1
