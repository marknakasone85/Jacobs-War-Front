extends "res://scripts/line/place_base.gd"
## Level 4, "Savanna Airfield": an old bush airfield taken over by the enemy's helicopters, on a hot dusty afternoon, built
## from design/airfield.json. Everything a place needs is in place_base.gd; here is what only this one has:
##   place_airfield_ground.gd    rolling grassland, the river bed, and the shader for dust, tracks, old concrete and its paint
##   place_airfield_house.gd     sheds and huts of corrugated iron, and what stands in them; _hangar, _tower, _lookout, _hut
##                               build the hangars, the control tower, the watchtowers and the rangers' round huts on it
##   place_airfield_props.gd     fence, gates, the hole, gun rings, bridge, containers, planes, trees, termite mounds
##   place_airfield_wild.gd      grass, giraffes and zebras far off, the mountain (nothing of it without a screen)
##   props: tanks [Node3D x3], children "Mesh" and "Wreck"; wreck("tank", i) leaves one burst open
##   spots, besides the plan's own: pads, tanks, aa [[x, y, compass degrees], ...] in plan metres, where mount.gd wants them
## After changing its shape in code, raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=airfield --bake

const OwnGround := preload("res://scripts/line/place_airfield_ground.gd")
const OwnProps := preload("res://scripts/line/place_airfield_props.gd")
const Wild := preload("res://scripts/line/place_airfield_wild.gd")
const MAKES := {
	"shed": preload("res://scripts/line/place_airfield_house.gd"), "hangar": preload("res://scripts/line/place_airfield_hangar.gd"),
	"tower": preload("res://scripts/line/place_airfield_tower.gd"), "lookout": preload("res://scripts/line/place_airfield_lookout.gd"),
	"hut": preload("res://scripts/line/place_airfield_hut.gd"),
}

var wild: Wild


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


## Every house whose row says how it's made gets built by its own script.
func _own_plan() -> void:
	var lines := _house_lines()
	for k in _houses.size():
		var h: House = _houses[k]
		var make_ := str(h.cfg.get("make", ""))
		if MAKES.has(make_):
			var own: House = (MAKES[make_] as GDScript).new()
			own.setup(_g, lines[k][0], k, false)
			_houses[k] = own
	Wild.make_trees()


func _own_nodes() -> void:
	var land := get_node("Land")
	(land.get_node("Sea") as Node3D).visible = false
	var mat: ShaderMaterial = (_g as OwnGround).material()
	for nm: String in ["Ground", "Hills"]:
		var mi := land.get_node_or_null(nm) as MeshInstance3D
		if mi:
			mi.material_override = mat
	var out := _out as OwnProps
	var net := MeshInstance3D.new()
	net.name = "Netting"
	net.mesh = out.wire.mesh(_net_material())
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(net)
	for l: Array in out.labels:
		_sign(self, l)
		var t := get_child(-1) as Label3D
		t.modulate = l[4]
	for h: House in _houses:                                   # you see into an open hangar from across the airfield
		if h.cfg.get("make", "") == "hangar":
			for nm: String in ["Inside", "Glass"]:
				((_nodes[h.id] as Node3D).get_node(nm) as MeshInstance3D).visibility_range_end = 0.0
	props["tanks"] = []
	for k in (plan["tanks"] as Array).size():
		var t := OwnProps.tank_node(k)
		t.name = "Tank%d" % (k + 1)
		add_child(t)
		t.position = at(plan["tanks"][k][0], plan["tanks"][k][1])
		props["tanks"].append(t)
	if DisplayServer.get_name() != "headless":
		wild = Wild.new()
		wild.name = "Wild"
		add_child(wild)
		wild.setup(_g, plan, quality)


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	for p: Array in plan["tanks"]:
		src.add_faces(OwnProps.tank_solid().nav_faces(), Transform3D(Basis(), at(p[0], p[1])))


func _own_spots() -> void:
	spots["pads"] = (plan["pads"] as Array).map(func(e: Array) -> Vector3: return at(e[0], e[1]))
	spots["tanks"] = (plan["tanks"] as Array).map(func(e: Array) -> Vector3: return at(e[0], float(e[1]) - 4.5))
	spots["aa"] = plan["aa"]


## The walkway round the tower's cab belongs to the tower.
func _house_at(p: Vector3, grow: float = 0.0) -> House:
	var h := super._house_at(p, grow)
	if h == null and p.y > 22.0:
		h = super._house_at(p, grow + OwnProps.WALK + 0.1)
		if h and h.nm != "Control Tower":
			return null
	return h


## A tank after the bang: torn open, black.
func wreck(what: String, i: int = 0) -> void:
	if what == "tank" and i < (props["tanks"] as Array).size():
		var t: Node3D = props["tanks"][i]
		(t.get_node("Mesh") as Node3D).visible = false
		(t.get_node("Wreck") as Node3D).visible = true


# ================================================================ the netting
static var _net_mat: ShaderMaterial

static func _net_material() -> ShaderMaterial:
	if _net_mat == null:
		var sh := Shader.new()
		sh.code = NET
		_net_mat = ShaderMaterial.new()
		_net_mat.shader = sh
	return _net_mat


const NET := """
// Chain-link netting: diamonds of wire close by, a grey veil further off. UV = metres along and up; above 10: barbed wire.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) / 0.085;
	float fw = max(length(vec2(dFdx(q.x), dFdy(q.x))), length(vec2(dFdx(q.y), dFdy(q.y))));
	vec2 f = abs(fract(q) - 0.5);
	float d = 0.5 - max(f.x, f.y);
	float w = 0.040;
	float a = (1.0 - smoothstep(w, w + max(fw, 0.012), d)) * clamp(w * 2.6 / max(fw, w * 2.6), 0.30, 1.0);
	a = mix(a, 0.17, smoothstep(0.35, 1.1, fw));
	if (UV.y > 9.0) {
		float s = abs(fract((UV.y - 10.0) / 0.12) - 0.5) * 0.12;
		float fs = fwidth(UV.y);
		float barb = step(0.93, fract(UV.x / 0.11)) * step(s, 0.022);
		a = max(1.0 - smoothstep(0.004, 0.004 + fs, abs(s)), barb) * clamp(0.006 / max(fs, 0.006), 0.12, 1.0);
	}
	ALBEDO = vec3(0.27, 0.26, 0.23);
	METALLIC = 0.3;
	ROUGHNESS = 0.6;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALPHA = a * 0.9;
}
"""


# ================================================================ the map (M)
const MAP_DUST := Color(0.40, 0.345, 0.255)

func map_shapes() -> Array:
	var out := super.map_shapes()
	var own := []
	for t: Array in plan["tracks"]:
		own.append({"kind": "line", "pts": t.slice(1), "w": t[0], "color": MAP_DUST, "steps": false})
	for s: Array in plan["slabs"]:
		own.append({"kind": "poly", "pts": [[s[0], s[1]], [s[0] + s[2], s[1]], [s[0] + s[2], s[1] + s[3]], [s[0], s[1] + s[3]]], "color": MAP_LIKE["concrete"]})
	for p: Array in plan["pads"]:
		own.append({"kind": "circle", "at": p, "r": OwnGround.PAD_R, "color": MAP_LIKE["concrete"].lightened(0.16)})
	for p: Array in plan["tanks"]:
		own.append({"kind": "circle", "at": p, "r": 3.4, "color": Color(0.46, 0.30, 0.20)})
	for e: Array in plan["bund"]:
		own.append({"kind": "line", "pts": [[e[0], e[1]], [e[2], e[3]]], "w": 0.7, "color": MAP_STONE.lightened(0.1), "steps": false})
	var r: Array = plan["fence"]["rect"]
	var x1: float = float(r[0]) + float(r[2])
	var y1: float = float(r[1]) + float(r[3])
	var gates: Dictionary = {}
	for e: Array in plan["fence"]["gates"]:
		gates[e[0]] = e
	var hy := float(plan["fence"]["hole"][1])
	for l: Array in [[[r[0], r[1]], [x1, r[1]]], [[r[0], y1], [x1, y1]], [[r[0], r[1]], [r[0], hy - 0.9]], [[r[0], hy + 0.9], [r[0], gates["W"][1]]], [[r[0], gates["W"][2]], [r[0], y1]],
			[[x1, r[1]], [x1, gates["E"][1]]], [[x1, gates["E"][2]], [x1, y1]]]:
		own.append({"kind": "line", "pts": l, "w": 0.6, "color": Color(0.62, 0.60, 0.52), "steps": false})
	var at_ := out.size()                                      # under the houses
	for k in out.size():
		if out[k]["kind"] == "house":
			at_ = k
			break
	return out.slice(0, at_) + own + out.slice(at_)
