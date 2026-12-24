extends Node
## The recorded sounds (res://sounds, cut by tools/make_sounds.py, credits in sounds/CREDITS.md).
## `play("guns/rifle_near", pos)` picks one of rifle_near_1, _2, ... at random, never the same twice in a row.
## Everything was cut to the same peak, so how loud a thing is lives here (LOUD).

const DIR := "res://sounds"
const VOICES := 44
const SOUND_SPEED := 340.0
## Decibels for a whole group, or for one name (the longest match wins). 0 = as loud as the file.
const LOUD := {
	"guns": 4.0, "guns/rifle_far": 2.0, "guns/pistol_near": 2.0, "reload": -10.0, "big": 10.0, "boom": 9.0,
	"boom/distant": 4.0, "break": -1.0, "hit": -9.0, "door": -6.0, "step": -15.0, "step/snow": -13.0, "loop": -6.0, "weather": 0.0}
## How far away a sound is still as loud as beside you (metres): big things carry.
const SIZE := {"guns": 16.0, "big": 45.0, "boom": 34.0, "break": 9.0, "hit": 6.0, "step": 4.0, "reload": 4.0, "loop": 18.0,
	"door": 7.0, "weather": 60.0}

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


## A sound in the world. Far away it arrives late, as it does in life.
func play(key: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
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
	var s := _pick(key)
	if s == null:
		return
	var p := _flat[_flat_next]
	_flat_next = (_flat_next + 1) % _flat.size()
	p.stream = s
	p.volume_db = db + _table(LOUD, key, 0.0) - 6.0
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
