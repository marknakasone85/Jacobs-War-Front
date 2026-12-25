extends RefCounted
## The harbour town's tool box: one mesh builder (Geo), one collision builder (Sol) and ONE shader for everything solid.
## Every vertex carries its colour (COLOR.rgb), its surface kind (COLOR.a = kind / 255) and its light (UV.x = how much sky
## light reaches it, UV.y = warm lamp light), so a whole house is one mesh with one material: one draw call.
## Patterns come from the vertex position (all town meshes sit at the origin), in metres.

const Look := preload("res://scripts/battle/look.gd")

## Surface kinds (see SURFACE_CODE)
const PLASTER := 0
const MASONRY := 1
const WOOD := 2            # planks standing up (on floors: boards along x)
const TILE := 3            # roof tiles
const PAVING := 4          # flagstones with whitewashed joints
const CONCRETE := 5
const PAINT := 6           # painted wood: doors, shutters, boats
const METAL := 7
const STRIPES := 8         # awning cloth
const SAND := 9
const DIRT := 10
const SCRUB := 11          # dry island hillside
const BURLAP := 12
const GLOW := 13
const FLOORTILE := 14
const ROCK := 15
const PLAIN := 16
const GOODS := 17          # rows of books, bottles, boxes
const LEAF := 18
const CLOTH := 19
const SETTS := 20          # square paving stones
const ASHLAR := 21         # the fort's big blocks
const BOARDS := 22         # planks lying down (along x or z)
const RUBBLE := 23         # broken wall edges
const AZULEJO := 24        # glazed tiles on a front: flowers in rings, painted in the colour given
const FACADE := 25         # a far house's wall with its windows painted on (2.7 m apart, a floor every 3.1 m from the water up)
const MOSAIC := 26         # pavement of small pale stones
const DIAMONDS := 27       # glazed tiles: diamonds and squares
const WAVES := 28          # the pale pavement with dark waves in it
const HANG := 29           # 29..32: cloth hanging from a line; 29 holds on to it, 32 is the lower edge (Rooms.laundry)

## the same by name, for colours in a plan: [r, g, b, "kind"]
const KINDS := {"plaster": PLASTER, "masonry": MASONRY, "wood": WOOD, "tile": TILE, "paving": PAVING, "concrete": CONCRETE, "paint": PAINT, "metal": METAL,
	"stripes": STRIPES, "sand": SAND, "dirt": DIRT, "scrub": SCRUB, "burlap": BURLAP, "glow": GLOW, "floortile": FLOORTILE, "rock": ROCK, "plain": PLAIN, "goods": GOODS,
	"leaf": LEAF, "cloth": CLOTH, "setts": SETTS, "ashlar": ASHLAR, "boards": BOARDS, "rubble": RUBBLE,
	"azulejo": AZULEJO, "facade": FACADE, "mosaic": MOSAIC, "diamonds": DIAMONDS, "waves": WAVES}

const SKIP_BOTTOM := 1
const SKIP_TOP := 2
const SKIP_PX := 4
const SKIP_NX := 8
const SKIP_PZ := 16
const SKIP_NZ := 32

static var _mat: ShaderMaterial
static var _glass: ShaderMaterial


## Where the wind goes (a level's plan may say "wind": [x, y, how strong 0..1]).
static func breeze(to: Vector2, how: float) -> void:
	if _mat:
		var d := to.normalized() if to.length() > 0.01 else Vector2(0.8, 0.6)
		_mat.set_shader_parameter("breeze", Vector3(d.x, d.y, how))


## How wet it is outside (0..1) and how hard it rains (0..1).
static func wet(how: float, rain := 0.0) -> void:
	if _mat:
		_mat.set_shader_parameter("wetness", how)
		_mat.set_shader_parameter("raining", rain)


static func C(kind: int, r: float, g: float, b: float) -> Color:
	return Color(r, g, b, kind / 255.0)


static func CK(kind: int, c: Color) -> Color:
	return Color(c.r, c.g, c.b, kind / 255.0)


# ================================================================ meshes
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var i := PackedInt32Array()
	var lit = null                 # an object with light_at(p: Vector3) -> Vector2, or null = full daylight
	var day := Vector2(1.0, 0.0)   # the light used when `lit` is null

	## Corners as seen from outside: top left, top right, bottom right, bottom left.
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, col: Color) -> void:
		var k := v.size()
		v.append(a)
		v.append(b)
		v.append(d)
		v.append(e)
		n.append(nn)
		n.append(nn)
		n.append(nn)
		n.append(nn)
		c.append(col)
		c.append(col)
		c.append(col)
		c.append(col)
		if lit == null:
			t.append(day)
			t.append(day)
			t.append(day)
			t.append(day)
		else:
			t.append(lit.light_at(a))
			t.append(lit.light_at(b))
			t.append(lit.light_at(d))
			t.append(lit.light_at(e))
		i.append(k)
		i.append(k + 1)
		i.append(k + 2)
		i.append(k)
		i.append(k + 2)
		i.append(k + 3)

	## A sheet hanging from its upper edge a-b, w pieces across and 3 down: it swings in the wind. Seen from both sides.
	func hanging(a: Vector3, b: Vector3, down: Vector3, col: Color, w := 2) -> void:
		var nn := (b - a).cross(down).normalized()
		for sd: float in [1.0, -1.0]:
			for x in w:
				for y in 3:
					var p := a.lerp(b, float(x) / w) + down * (y / 3.0)
					var q := a.lerp(b, float(x + 1) / w) + down * (y / 3.0)
					var k := c.size()
					face(p, q, q + down / 3.0, p + down / 3.0, col, nn * sd)
					for m in range(k, k + 4):
						var row := roundi((v[m] - a).dot(down) / down.length_squared() * 3.0)
						c[m] = Color(col.r, col.g, col.b, (HANG + clampi(row, 0, 3)) / 255.0)

	func tri(a: Vector3, b: Vector3, d: Vector3, nn: Vector3, col: Color) -> void:
		if (d - a).cross(b - a).dot(nn) < 0.0:
			var sw := b
			b = d
			d = sw
		var k := v.size()
		for p: Vector3 in [a, b, d]:
			v.append(p)
			n.append(nn)
			c.append(col)
			t.append(day if lit == null else lit.light_at(p))
		i.append(k)
		i.append(k + 1)
		i.append(k + 2)

	## A quad whose winding is worked out from its normal (slower; for odd shapes).
	func face(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, toward: Vector3) -> void:
		var nn := (d - a).cross(b - a)
		if nn.length_squared() < 1.0e-9:
			nn = (e - a).cross(d - a)
		nn = nn.normalized()
		if nn.dot(toward) < 0.0:
			quad(a, e, d, b, -nn, col)
		else:
			quad(a, b, d, e, nn, col)

	func box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, col: Color, skip: int = 0) -> void:
		var keep = lit
		var kd := day
		if lit != null:            # one light sample for the whole box: small things don't need more
			day = lit.light_at(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5))
			lit = null
		if not (skip & 4):
			quad(Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(1, 0, 0), col)
		if not (skip & 8):
			quad(Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(-1, 0, 0), col)
		if not (skip & 16):
			quad(Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(0, 0, 1), col)
		if not (skip & 32):
			quad(Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(0, 0, -1), col)
		if not (skip & 2):
			quad(Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(0, 1, 0), col)
		if not (skip & 1):
			quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(0, -1, 0), col)
		lit = keep
		day = kd

	## A turned box: `xf` places its centre.
	func obox(xf: Transform3D, size: Vector3, col: Color, skip: int = 0) -> void:
		var h := size * 0.5
		var x := xf.basis.x * h.x
		var y := xf.basis.y * h.y
		var z := xf.basis.z * h.z
		var o := xf.origin
		var keep = lit
		var kd := day
		if lit != null:
			day = lit.light_at(o)
			lit = null
		if not (skip & 4):
			quad(o + x + y + z, o + x + y - z, o + x - y - z, o + x - y + z, xf.basis.x.normalized(), col)
		if not (skip & 8):
			quad(o - x + y - z, o - x + y + z, o - x - y + z, o - x - y - z, -xf.basis.x.normalized(), col)
		if not (skip & 16):
			quad(o - x + y + z, o + x + y + z, o + x - y + z, o - x - y + z, xf.basis.z.normalized(), col)
		if not (skip & 32):
			quad(o + x + y - z, o - x + y - z, o - x - y - z, o + x - y - z, -xf.basis.z.normalized(), col)
		if not (skip & 2):
			quad(o - x + y - z, o + x + y - z, o + x + y + z, o - x + y + z, xf.basis.y.normalized(), col)
		if not (skip & 1):
			quad(o - x - y + z, o + x - y + z, o + x - y - z, o - x - y - z, -xf.basis.y.normalized(), col)
		lit = keep
		day = kd

	## A round post, drum, tower or cone between a (radius ra) and b (radius rb).
	func tube(a: Vector3, b: Vector3, ra: float, rb: float, sides: int, col: Color, cap_a: bool = false, cap_b: bool = true) -> void:
		var ax := (b - a).normalized()
		var ref := Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT
		var p := ax.cross(ref).normalized()
		var q := ax.cross(p)
		var base := v.size()
		var la: Vector2 = day if lit == null else lit.light_at(a)
		var lb: Vector2 = day if lit == null else lit.light_at(b)
		for s in sides + 1:
			var g := float(s) / sides * TAU
			var d := p * cos(g) + q * sin(g)
			v.append(a + d * ra)
			v.append(b + d * rb)
			n.append(d)
			n.append(d)
			c.append(col)
			c.append(col)
			t.append(la)
			t.append(lb)
		for s in sides:
			var k := base + s * 2
			i.append(k)
			i.append(k + 1)
			i.append(k + 3)
			i.append(k)
			i.append(k + 3)
			i.append(k + 2)
		if cap_a:
			_cap(a, -ax, p, -q, ra, sides, col, la)
		if cap_b:
			_cap(b, ax, p, q, rb, sides, col, lb)

	func _cap(o: Vector3, nn: Vector3, p: Vector3, q: Vector3, r: float, sides: int, col: Color, l: Vector2) -> void:
		var base := v.size()
		v.append(o)
		n.append(nn)
		c.append(col)
		t.append(l)
		for s in sides + 1:
			var g := float(s) / sides * TAU
			v.append(o + (p * cos(g) + q * sin(g)) * r)
			n.append(nn)
			c.append(col)
			t.append(l)
		for s in sides:
			i.append(base)
			i.append(base + s + 2)
			i.append(base + s + 1)

	## A dome or ball: from latitude `lat0` to the top (radians; 0 = the equator, -PI/2 = a whole ball).
	func dome(o: Vector3, r: Vector3, sides: int, rings: int, col: Color, lat0: float = 0.0) -> void:
		var base := v.size()
		var l: Vector2 = day if lit == null else lit.light_at(o)
		for k in rings + 1:
			var la := lerpf(lat0, PI * 0.5, float(k) / rings)
			for s in sides + 1:
				var g := float(s) / sides * TAU
				var d := Vector3(cos(la) * cos(g), sin(la), cos(la) * sin(g))
				v.append(o + d * r)
				n.append((d / r).normalized())
				c.append(col)
				t.append(l)
		for k in rings:
			for s in sides:
				var a := base + k * (sides + 1) + s
				var b := a + sides + 1
				i.append(a)
				i.append(b + 1)
				i.append(b)
				i.append(a)
				i.append(a + 1)
				i.append(b + 1)

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = t
		arr[Mesh.ARRAY_INDEX] = i
		return arr

	func tris() -> int:
		return i.size() / 3

	func wipe() -> void:
		v = PackedVector3Array()
		n = PackedVector3Array()
		c = PackedColorArray()
		t = PackedVector2Array()
		i = PackedInt32Array()

	func mesh(m: Material) -> ArrayMesh:
		var out := ArrayMesh.new()
		if i.is_empty():
			return out
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		out.surface_set_material(0, m)
		return out


# ================================================================ collision
## Solid shapes by surface name. A box is [centre, size, yaw, tag]; tag >= 0 = the wall panel it belongs to.
class Sol:
	var boxes := {}                # surface -> Array of [Vector3, Vector3, float, int]
	var hulls := {}                # surface -> Array of [PackedVector3Array, int]
	var faces := {}                # surface -> PackedVector3Array (triangles)

	func box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, surf: String, tag: int = -1) -> void:
		if not boxes.has(surf):
			boxes[surf] = []
		boxes[surf].append([Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), 0.0, tag])

	func cbox(centre: Vector3, size: Vector3, yaw: float, surf: String, tag: int = -1) -> void:
		if not boxes.has(surf):
			boxes[surf] = []
		boxes[surf].append([centre, size, yaw, tag])

	func hull(pts: PackedVector3Array, surf: String, tag: int = -1) -> void:
		if not hulls.has(surf):
			hulls[surf] = []
		hulls[surf].append([pts, tag])

	func tri_quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, surf: String) -> void:
		if not faces.has(surf):
			faces[surf] = PackedVector3Array()
		var f: PackedVector3Array = faces[surf]
		f.append(a)
		f.append(b)
		f.append(d)
		f.append(a)
		f.append(d)
		f.append(e)
		faces[surf] = f

	func add_faces(surf: String, f: PackedVector3Array) -> void:
		if not faces.has(surf):
			faces[surf] = PackedVector3Array()
		var g: PackedVector3Array = faces[surf]
		g.append_array(f)
		faces[surf] = g

	func count() -> int:
		var k := faces.size()
		for s in boxes:
			k += (boxes[s] as Array).size()
		for s in hulls:
			k += (hulls[s] as Array).size()
		return k

	## Triangles of everything solid (for baking the navigation mesh).
	func nav_faces() -> PackedVector3Array:
		var out := PackedVector3Array()
		for s in faces:
			out.append_array(faces[s])
		for s in boxes:
			for b: Array in boxes[s]:
				var h: Vector3 = (b[1] as Vector3) * 0.5
				var bs := Basis(Vector3.UP, b[2])
				var o: Vector3 = b[0]
				var p := []
				for k in 8:
					p.append(o + bs * Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z))
				# (Recast reads the winding: tops must face up)
				for q: Array in [[2, 3, 7, 6], [0, 4, 5, 1], [0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3]]:
					out.append_array(PackedVector3Array([p[q[0]], p[q[1]], p[q[2]], p[q[0]], p[q[2]], p[q[3]]]))
				# a thick block is hollow to the baker: fill it with floors too low to stand between
				if h.y > 0.85 and h.x > 0.42 and h.z > 0.42:
					var yy := -h.y + 0.6
					while yy < h.y - 0.1:
						var a := o + bs * Vector3(-h.x, yy, -h.z)
						var c := o + bs * Vector3(h.x, yy, h.z)
						var d := o + bs * Vector3(h.x, yy, -h.z)
						var e := o + bs * Vector3(-h.x, yy, h.z)
						out.append_array(PackedVector3Array([a, d, c, a, c, e]))
						yy += 1.1
		for s in hulls:
			for hl: Array in hulls[s]:
				var cs := ConvexPolygonShape3D.new()
				cs.points = hl[0]
				out.append_array(cs.get_debug_mesh_faces() if cs.has_method("get_debug_mesh_faces") else _hull_faces(hl[0]))
		return out

	## Triangles of a convex hull by brute force (a handful of points each).
	static func _hull_faces(pts: PackedVector3Array) -> PackedVector3Array:
		var out := PackedVector3Array()
		var m := Vector3.ZERO
		for p in pts:
			m += p
		m /= pts.size()
		var np := pts.size()
		for a in np:
			for b in range(a + 1, np):
				for d in range(b + 1, np):
					var nn := (pts[b] - pts[a]).cross(pts[d] - pts[a])
					if nn.length() < 1.0e-6:
						continue
					nn = nn.normalized()
					if nn.dot(pts[a] - m) < 0.0:
						nn = -nn
					var ok := true
					for e in np:
						if nn.dot(pts[e] - pts[a]) > 1.0e-3:
							ok = false
							break
					if not ok:
						continue
					if (pts[d] - pts[a]).cross(pts[b] - pts[a]).dot(nn) >= 0.0:
						out.append_array(PackedVector3Array([pts[a], pts[b], pts[d]]))
					else:
						out.append_array(PackedVector3Array([pts[a], pts[d], pts[b]]))
		return out


## One StaticBody3D per surface, shapes without extra nodes. Returns {surface: body}; `owners` (tag -> Array of
## [body, owner id]) is filled for the tagged shapes so they can be switched off later.
static func bodies(sol: Sol, parent: Node3D, layer: int, owners: Dictionary) -> Dictionary:
	var out := {}
	var names := {}
	for d: Dictionary in [sol.boxes, sol.hulls, sol.faces]:
		for s in d:
			names[s] = true
	for s: String in names:
		var body := StaticBody3D.new()
		body.name = "Solid_" + s
		body.collision_layer = layer
		body.collision_mask = 0
		body.set_meta("surface", s)
		for b: Array in sol.boxes.get(s, []):
			var o := body.create_shape_owner(body)
			body.shape_owner_set_transform(o, Transform3D(Basis(Vector3.UP, b[2]), b[0]))
			body.shape_owner_add_shape(o, box_shape(b[1]))
			if int(b[3]) >= 0:
				if not owners.has(b[3]):
					owners[b[3]] = []
				owners[b[3]].append([body, o])
		for hl: Array in sol.hulls.get(s, []):
			var cs := ConvexPolygonShape3D.new()
			cs.points = hl[0]
			var o := body.create_shape_owner(body)
			body.shape_owner_add_shape(o, cs)
			if int(hl[1]) >= 0:
				if not owners.has(hl[1]):
					owners[hl[1]] = []
				owners[hl[1]].append([body, o])
		if sol.faces.has(s):
			var f: PackedVector3Array = sol.faces[s]
			if not f.is_empty():
				var ts := ConcavePolygonShape3D.new()
				ts.backface_collision = true
				ts.set_faces(f)
				var o := body.create_shape_owner(body)
				body.shape_owner_add_shape(o, ts)
		parent.add_child(body)
		out[s] = body
	return out


static var _boxes := {}

static func box_shape(size: Vector3) -> BoxShape3D:
	var key := Vector3i(roundi(size.x * 200.0), roundi(size.y * 200.0), roundi(size.z * 200.0))
	if _boxes.has(key):
		return _boxes[key]
	var s := BoxShape3D.new()
	s.size = size
	_boxes[key] = s
	return s


# ================================================================ materials
static func material() -> ShaderMaterial:
	if _mat:
		return _mat
	var sh := Shader.new()
	sh.code = SURFACE_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("noise_tex", Look.noise_texture())
	_mat.set_shader_parameter("normal_tex", Look.normal_texture())
	return _mat


static func glass_material() -> ShaderMaterial:
	if _glass:
		return _glass
	var sh := Shader.new()
	sh.code = GLASS_CODE
	_glass = ShaderMaterial.new()
	_glass.shader = sh
	_glass.set_shader_parameter("noise_tex", Look.noise_texture())
	return _glass


const GLASS_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float d = texture(noise_tex, vec2(op.x + op.z, op.y) / 1.9).r;
	float dust = smoothstep(0.35, 0.95, d) * 0.5;
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.10, 0.13, 0.14), vec3(0.62, 0.6, 0.55), dust * 0.6);
	ROUGHNESS = 0.05 + 0.2 * dust;
	SPECULAR = 0.7;
	ALPHA = clamp(0.16 + 0.12 * dust + 0.55 * f, 0.0, 0.9);
}
"""

const SURFACE_CODE := """
// Every place: plaster, stone, wood, tiles, paving... picked per vertex (COLOR.a), coloured by COLOR.rgb.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // fbm, fine, cells, cell edges
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // slopes: fine, rock
uniform vec3 warm : source_color = vec3(1.0, 0.80, 0.58);
uniform float warm_energy = 1.0;
uniform float glow_energy = 3.2;
uniform float wetness = 0.0;          // 0 dry, 0.3 the morning after rain or near the sea, 1 it's pouring
uniform float raining = 0.0;          // rings in the puddles
uniform vec3 breeze = vec3(0.8, 0.6, 0.4);   // where the wind goes (x, z) and how strong it is (0..1)

varying vec3 op;
varying vec3 on;
varying flat int kind;
varying flat vec3 base;
varying float flap;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	op = VERTEX;
	on = NORMAL;
	kind = int(COLOR.a * 255.0 + 0.5);
	int hang = 0;
	if (kind >= 29 && kind <= 32) {       // washing on a line
		hang = kind - 29;
		kind = 19;
	}
	base = pow(COLOR.rgb, vec3(2.2));
	flap = 0.0;
	if (kind == 18 || kind == 19 || kind == 8) {       // leaves, laundry and awnings: gusts run through the streets; indoors it's still
		float gust = textureLod(noise_tex, op.xz * 0.016 - breeze.xy * TIME * 0.045, 0.0).r;
		float g = breeze.z * (0.30 + 1.7 * smoothstep(0.38, 0.72, gust)) * smoothstep(0.45, 0.80, UV.x);
		if (kind == 18) {
			float ph = dot(op.xz, vec2(0.6, 0.45));
			VERTEX.xz += breeze.xy * g * 0.045 * (0.7 + 0.8 * sin(TIME * 1.9 + ph + op.y));
			VERTEX += vec3(sin(TIME * 7.1 + op.x * 11.0 + op.y * 5.0), sin(TIME * 5.7 + op.z * 9.0), cos(TIME * 6.3 + op.z * 11.0)) * 0.009 * g;
		} else {
			vec3 nn = on * sign(dot(on, vec3(0.73, 0.31, 0.61)));      // both sides of a sheet go the same way
			float along = abs(nn.x) > abs(nn.z) ? op.z : op.x;
			float a1 = along * 3.6 + op.y * 2.3 - TIME * 3.4;
			float a2 = along * 9.0 + op.y * 4.1 - TIME * 6.7;
			float s = kind == 8 ? 0.35 : 1.0;
			if (kind == 19 && COLOR.a * 255.0 > 28.0) {               // it swings from the line, the lower edge most
				float h = float(hang) / 3.0;
				float id = floor(along * 0.8);
				float swing = g * (0.34 + 0.26 * sin(TIME * 1.7 + id * 2.1) + 0.12 * sin(TIME * 3.9 + id + along * 2.0));
				VERTEX += nn * sign(dot(nn.xz, breeze.xy) + 0.001) * swing * h;
				VERTEX.y += swing * swing * h * 0.55;
				VERTEX += nn * sin(a2 * 0.7) * 0.05 * g * h;
				flap = (cos(a1) * 0.35 + cos(a2) * 0.2) * g;
			} else {
				// cushions, mats, rolled sails and awnings: every point moves by where it is, never by which way its side looks, or a
				// solid thing comes apart at the edges. What really hangs is made with Geo.hanging().
				float b1 = dot(op, vec3(2.1, 2.3, 1.7)) - TIME * 3.1;
				VERTEX += vec3(breeze.x, kind == 8 ? 0.8 : 0.0, breeze.y) * sin(b1) * 0.022 * g;
				flap = (cos(a1) * 0.24 + cos(a2) * 0.16) * g * s * (1.0 - smoothstep(0.5, 0.9, abs(on.y)));
			}
		}
	}
}

void fragment() {
	vec3 n = normalize(on);
	bool flat_up = abs(n.y) > 0.70;
	vec3 T = flat_up ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 B = flat_up ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 uv = flat_up ? op.xz : vec2(dot(op, T), op.y);
	float fw = max(length(vec2(dFdx(uv.x), dFdy(uv.x))), length(vec2(dFdx(uv.y), dFdy(uv.y))));
	vec4 n1 = texture(noise_tex, uv / 3.7);
	vec4 n2 = texture(noise_tex, uv / 0.83 + 0.3);
	vec4 n3 = texture(noise_tex, uv / 13.0 + 0.6);
	vec3 col = base;
	float rough = 0.9;
	float metal = 0.0;
	float spec = 0.4;
	float ao = 1.0;
	vec2 slope = vec2(0.0);
	vec3 glow = vec3(0.0);
	float wall = 1.0 - smoothstep(0.3, 0.7, abs(n.y));

	if (kind == 0) {                       // whitewashed plaster, laid on by hand, year after year
		col *= 0.93 + 0.10 * n1.r + 0.05 * (n2.g - 0.5);
		float rain = texture(noise_tex, vec2(uv.x / 3.1, uv.y / 17.0) + 0.21).r;
		float dirt = smoothstep(0.44, 0.74, rain * 0.6 + n3.g * 0.4) * wall;
		col = mix(col, col * vec3(0.78, 0.73, 0.67), dirt * 0.5);
		// here and there the plaster has come off the stone
		float where = smoothstep(0.60, 0.74, texture(noise_tex, uv / 23.0 + 0.35).r) * smoothstep(0.80, 0.98, UV.x);
		float off = smoothstep(0.63, 0.65, n1.r * 0.72 + n2.r * 0.05 + 0.23 * where) * step(0.02, where) * wall;
		vec3 stone = mix(vec3(0.27, 0.23, 0.18), vec3(0.42, 0.37, 0.30), n2.g) * (0.7 + 0.5 * n2.r);
		col = mix(col, stone, off);
		slope = (texture(normal_tex, uv / 2.1).rg - 0.5) * 0.30 + (n2.rg - 0.5) * 0.05;
		slope += (texture(normal_tex, uv / 1.1).ba - 0.5) * off * 0.9;
		rough = 0.94;
	} else if (kind == 1 || kind == 23) {  // rough stone wall: uneven courses of field stone
		vec2 q = uv + (texture(noise_tex, uv / 5.5).rr - 0.5) * vec2(0.22, 0.16);
		float rh = 0.235;
		float row = floor(q.y / rh);
		float sw_ = 0.26 + 0.24 * h2(vec2(row, 4.0));
		float qx = q.x / sw_ + h2(vec2(row, 8.0)) * 3.0;
		vec2 id = vec2(floor(qx), row);
		vec2 f = vec2(fract(qx), fract(q.y / rh));
		float aa = 1.0 - smoothstep(0.03, 0.13, fw);
		float edge = min(min(f.x, 1.0 - f.x) * sw_, min(f.y, 1.0 - f.y) * rh);
		float joint = (1.0 - smoothstep(0.012, 0.042, edge + (n2.g - 0.5) * 0.02)) * aa;
		float r1 = h2(id);
		col *= mix(0.85, 0.60 + 0.52 * r1, aa) * (0.72 + 0.5 * n2.g);
		col = mix(col, col * vec3(1.12, 1.0, 0.84), h2(id + 7.0) * aa);
		col = mix(col, vec3(0.42, 0.39, 0.33) * (0.6 + 0.4 * n2.r), joint * 0.7);
		slope = (vec2(f.x, f.y) - 0.5) * -0.5 * aa + (texture(normal_tex, uv / 1.3).ba - 0.5) * 1.1;
		ao = mix(1.0, 0.55, joint);
	} else if (kind == 2 || kind == 22) {  // planks: standing (2) or lying (22)
		vec2 q = kind == 22 ? uv.yx : uv;
		float bw = 0.16;
		float bd = floor(q.x / bw);
		float bx = fract(q.x / bw);
		float id = h2(vec2(bd, 3.1));
		float grain = texture(noise_tex, vec2(q.x * 2.3, q.y * 0.13) + id).g;
		float aa = 1.0 - smoothstep(0.03, 0.09, fw);
		col *= 0.72 + 0.32 * id + 0.34 * (grain - 0.4);
		col = mix(col, vec3(dot(col, vec3(0.33))) * 1.15, smoothstep(0.45, 0.8, n3.r) * 0.45);
		float gap = (1.0 - smoothstep(0.0, 0.06, bx) * smoothstep(1.0, 0.95, bx)) * aa;
		col *= mix(1.0, 0.35, gap);
		slope = vec2((grain - 0.5) * 0.35 * aa, 0.0);
		ao = mix(1.0, 0.6, gap);
		rough = 0.82;
	} else if (kind == 3) {                // clay roof tiles, barrels down the slope
		bool sw = abs(n.x) > abs(n.z);
		vec2 q = flat_up ? (sw ? uv.yx : uv) : uv;
		float tw = 0.24;
		float rh = 0.34;
		float bx = fract(q.x / tw);
		float id = h2(floor(vec2(q.x / tw, q.y / rh)));
		float aa = 1.0 - smoothstep(0.05, 0.16, fw);
		float rnd = sin(bx * 3.14159);
		col *= mix(0.9, 0.62 + 0.55 * id, aa) * (0.8 + 0.35 * n1.r);
		col *= mix(0.85, 0.5 + 0.55 * rnd, aa);
		float cs = cos(bx * 3.14159) * 0.8 * aa;
		slope = sw && flat_up ? vec2(0.0, cs) : vec2(cs, 0.0);
		ao = mix(1.0, 0.55 + 0.45 * rnd, aa);
		rough = 0.8;
	} else if (kind == 4) {                // flagstones with whitewashed joints
		vec4 st = texture(noise_tex, uv / 3.9 + 0.13);
		float aa = 1.0 - smoothstep(0.05, 0.18, fw);
		float joint = 1.0 - smoothstep(0.035, 0.095, st.a + (n2.g - 0.5) * 0.03);
		vec3 stone = col * (0.66 + 0.55 * st.b) * (0.82 + 0.32 * n2.g);
		float worn = smoothstep(0.35, 0.7, n3.r * 0.6 + n1.g * 0.4);
		vec3 lime = vec3(0.70, 0.68, 0.63) * (0.72 + 0.35 * n2.r);
		col = mix(stone, mix(stone * 0.55, lime, 0.25 + 0.6 * worn), joint * mix(0.4, 1.0, aa));
		slope = (texture(normal_tex, uv / 3.9 + 0.13).ba - 0.5) * 0.7 + (n2.rg - 0.5) * 0.14;
		ao = mix(1.0, 0.85, joint);
		rough = 0.78 - 0.16 * st.b;
	} else if (kind == 5) {                // concrete, patched and stained
		col *= 0.80 + 0.26 * n1.r + 0.10 * n2.g;
		float stain = smoothstep(0.52, 0.75, n3.g);
		col = mix(col, col * vec3(0.62, 0.58, 0.52), stain * 0.6);
		float crack = 1.0 - smoothstep(0.0, 0.012, texture(noise_tex, uv / 7.3 + 0.4).a);
		col *= 1.0 - crack * 0.45;
		slope = (texture(normal_tex, uv / 0.7).rg - 0.5) * 0.45;
		rough = 0.92 - 0.25 * stain;
	} else if (kind == 6) {                // painted wood, sun-bleached, chipped at the edges
		float bw = 0.13;
		float bx = fract(uv.x / bw);
		float aa = 1.0 - smoothstep(0.02, 0.07, fw);
		float gap = (1.0 - smoothstep(0.0, 0.07, bx) * smoothstep(1.0, 0.93, bx)) * aa;
		float chip = smoothstep(0.63, 0.67, texture(noise_tex, vec2(uv.x * 1.6, uv.y * 0.35)).g * 0.6 + n2.r * 0.4);
		col *= 0.86 + 0.22 * n1.r;
		col = mix(col, vec3(0.33, 0.26, 0.19) * (0.7 + 0.5 * n2.g), chip * 0.8);
		col *= mix(1.0, 0.6, gap);
		rough = mix(0.55, 0.85, chip);
		slope = vec2(0.0, 0.0);
	} else if (kind == 7) {                // painted or bare metal, rust at the edges
		float rust = smoothstep(0.62, 0.76, n1.r * 0.45 + n2.g * 0.3 + n3.g * 0.25) * 0.8;
		col *= 0.88 + 0.2 * n1.g;
		col = mix(col, vec3(0.115, 0.058, 0.034) * (0.7 + 0.8 * n2.r), rust);
		metal = mix(0.45, 0.05, rust);
		rough = mix(0.42, 0.88, rust);
		slope = (n2.rg - 0.5) * 0.12 * rust;
	} else if (kind == 8) {                // striped awning cloth
		float x = uv.x / 0.5;
		float tr = abs(fract(x) * 2.0 - 1.0);
		float w = fwidth(x) * 1.5 + 0.004;
		float s = mix(smoothstep(0.5 - w, 0.5 + w, tr), 0.5, smoothstep(0.25, 0.6, fwidth(x)));
		col = mix(col, vec3(0.80, 0.77, 0.70), s) * (0.82 + 0.25 * n1.r);
		rough = 0.95;
	} else if (kind == 9) {                // beach
		float rip = texture(noise_tex, vec2(uv.x / 9.0, uv.y / 1.7)).r;
		col *= 0.84 + 0.2 * n1.r + 0.12 * (rip - 0.5) + 0.16 * (n2.g - 0.5);
		float peb = smoothstep(0.80, 0.88, 1.0 - texture(noise_tex, uv / 1.15).b) * smoothstep(0.45, 0.6, n3.r);
		col = mix(col, vec3(0.42, 0.38, 0.33) * (0.6 + 0.8 * n2.r), peb * 0.8);
		float wet = 1.0 - smoothstep(0.10, 0.55, op.y + (n1.r - 0.5) * 0.35);
		col *= mix(1.0, 0.48, wet);
		rough = mix(0.96, 0.32, wet);
		slope = ((texture(normal_tex, uv / 2.3).rg - 0.5) * 0.35 + vec2(0.0, (rip - 0.5) * 0.35)) * (1.0 - wet);
	} else if (kind == 10) {               // trodden earth in the yards: dust, small stones, weeds
		float big = texture(noise_tex, uv / 9.0 + 0.4).r;
		col *= 0.70 + 0.34 * n1.r + 0.26 * (n2.g - 0.5) + 0.22 * (big - 0.5);
		vec4 g = texture(noise_tex, uv / 1.9 + n1.rg * 0.12);
		float stone = smoothstep(0.80, 0.90, 1.0 - g.b) * smoothstep(0.42, 0.58, big) * (1.0 - smoothstep(0.012, 0.05, fw));
		col = mix(col, vec3(0.44, 0.41, 0.35) * (0.6 + 0.7 * n2.r), stone * 0.8);
		float weed = smoothstep(0.52, 0.66, n3.r * 0.55 + n1.g * 0.45);
		col = mix(col, mix(vec3(0.13, 0.145, 0.055), vec3(0.27, 0.24, 0.10), n2.r), weed * 0.62);
		slope = (texture(normal_tex, uv / 2.9).rg - 0.5) * 0.42;
		rough = 0.97;
	} else if (kind == 11 || kind == 15) { // the dry hillside and its rock
		if (kind == 15) {
			uv = vec2(op.x * 0.8 + op.z * 0.6, op.y + op.z * 0.35 - op.x * 0.2);
			n1 = texture(noise_tex, uv / 3.7);
			n2 = texture(noise_tex, uv / 0.83 + 0.3);
		}
		vec4 r = texture(noise_tex, uv / 7.0 + 0.2);
		vec4 h1 = texture(noise_tex, uv / 61.0 + 0.7);       // bushes and bare patches you can see from the harbour
		vec4 h3 = texture(noise_tex, uv / 190.0 + 0.1);
		float steep = 1.0 - smoothstep(0.70, 0.93, n.y + (n1.r - 0.5) * 0.25 + (h1.g - 0.5) * 0.25);
		float rk = kind == 15 ? 1.0 : clamp(steep + smoothstep(0.56, 0.62, r.r * 0.35 + h1.g * 0.65), 0.0, 1.0);
		vec3 earth = mix(vec3(0.29, 0.225, 0.15), vec3(0.37, 0.31, 0.20), n1.r) * (0.75 + 0.4 * n2.g);
		vec3 herb = mix(vec3(0.105, 0.125, 0.055), vec3(0.235, 0.225, 0.105), n2.r * 0.6 + r.g * 0.4);
		float green = smoothstep(0.36, 0.60, n1.g * 0.25 + n3.r * 0.25 + h1.r * 0.3 + h3.g * 0.2);
		vec3 ground = mix(earth, herb, green * 0.9);
		float bush = smoothstep(0.60, 0.68, texture(noise_tex, uv / 17.0).g * 0.6 + r.b * 0.4) * smoothstep(0.04, 0.2, fw);
		ground = mix(ground, vec3(0.055, 0.075, 0.03), bush * 0.75);
		vec4 rc = texture(noise_tex, uv / 4.6);
		vec3 rock = mix(vec3(0.21, 0.195, 0.175), vec3(0.42, 0.39, 0.345), rc.r * 0.6 + h1.r * 0.4) * (0.75 + 0.45 * n2.g);
		rock *= mix(0.6, 1.0, smoothstep(0.0, 0.06, rc.a));
		col = mix(ground, rock, rk) * (base / 0.214);
		slope = mix((texture(normal_tex, uv / 3.1).rg - 0.5) * 0.5, (texture(normal_tex, uv / 4.6).ba - 0.5) * 1.5, rk);
		if (kind == 15) { slope *= 0.8; }
		rough = 0.95;
		float wet = 1.0 - smoothstep(0.05, 0.6, op.y + (n1.r - 0.5) * 0.4);
		col *= mix(1.0, 0.4, wet);
		rough = mix(rough, 0.35, wet);
	} else if (kind == 12) {               // sandbags, sacks, nets
		uv = vec2(op.x * 0.82 + op.z * 0.74, op.y * 1.1 + op.z * 0.28 - op.x * 0.16);
		n1 = texture(noise_tex, uv / 1.7);
		n2 = texture(noise_tex, uv / 0.41 + 0.3);
		float weave = mix(sin(uv.x * 520.0) * sin(uv.y * 520.0) * 0.5 + 0.5, 0.5, smoothstep(0.001, 0.005, fw));
		col *= (0.84 + 0.20 * weave) * (0.74 + 0.36 * n2.g) * (0.80 + 0.36 * n1.r);
		slope = (n2.rg - 0.5) * 0.7 + (n1.rg - 0.5) * 0.5;
		rough = 1.0;
		spec = 0.15;
	} else if (kind == 13) {               // lamps, embers, lit screens
		glow = base * glow_energy;
		col = base * 0.4;
	} else if (kind == 14) {               // floor tiles, two shades
		vec2 q = uv / 0.34;
		vec2 f = fract(q);
		vec2 id = floor(q);
		float aa = 1.0 - smoothstep(0.03, 0.12, fw);
		float grout = max(1.0 - smoothstep(0.0, 0.05, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.0, 0.05, min(f.y, 1.0 - f.y))) * aa;
		float chk = mix(0.5, mod(id.x + id.y, 2.0), aa);
		col *= mix(0.72, 1.12, chk) * (0.86 + 0.14 * h2(id) + 0.12 * (n1.r - 0.5));
		col = mix(col, col * 0.45, grout);
		rough = 0.42 + 0.3 * n1.r + 0.3 * grout;
		spec = 0.45;
		ao = mix(1.0, 0.8, grout);
	} else if (kind == 16) {               // smooth things: crockery, cloth covers, paper
		col *= 0.92 + 0.12 * n1.r;
		rough = 0.8;
	} else if (kind == 17) {               // books, bottles, boxes on a shelf
		float bw = 0.055;
		float idx = floor(uv.x / bw);
		float r1 = h2(vec2(idx, floor(op.y / 0.42)));
		float r2 = h2(vec2(idx, 9.0 + floor(op.y / 0.42)));
		float hh = fract(op.y / 0.42);
		vec3 pal = mix(vec3(0.30, 0.07, 0.05), vec3(0.07, 0.13, 0.24), step(0.35, r1));
		pal = mix(pal, vec3(0.34, 0.25, 0.10), step(0.6, r1));
		pal = mix(pal, vec3(0.42, 0.38, 0.30), step(0.8, r1));
		float aa = 1.0 - smoothstep(0.015, 0.06, fw);
		col = mix(vec3(0.17, 0.12, 0.09), pal * (0.7 + 0.6 * r2), step(hh, 0.55 + 0.35 * r2) * aa + (1.0 - aa) * 0.6) * (base / 0.21);
		float gp = 1.0 - smoothstep(0.0, 0.12, fract(uv.x / bw));
		col *= 1.0 - 0.6 * gp * aa;
		rough = 0.7;
	} else if (kind == 18) {               // leaves and petals
		col *= 0.62 + 0.7 * h2(floor(op.xz * 7.0) + floor(op.y * 7.0));
		rough = 0.75;
	} else if (kind == 19) {               // laundry, sails, curtains
		col *= 0.88 + 0.16 * n1.r;
		rough = 0.95;
		slope = vec2(sin(uv.x * 9.0 + n1.r * 4.0) * 0.12 + flap, 0.0);
	} else if (kind == 20) {               // square setts in rows
		vec2 q = (uv + (n1.rg - 0.5) * 0.05) / vec2(0.285, 0.20);
		float row = floor(q.y);
		q.x += h2(vec2(row, 5.0));
		vec2 f = fract(q);
		vec2 id = vec2(floor(q.x), row);
		float aa = 1.0 - smoothstep(0.02, 0.09, fw);
		float jx = min(f.x, 1.0 - f.x) * 0.285;
		float jy = min(f.y, 1.0 - f.y) * 0.20;
		float joint = (1.0 - smoothstep(0.006, 0.024, min(jx, jy) + (n2.g - 0.5) * 0.012)) * aa;
		col *= mix(0.86, 0.68 + 0.42 * h2(id), aa) * (0.80 + 0.32 * n2.g) * (0.80 + 0.32 * n1.r);
		col = mix(col, vec3(0.30, 0.265, 0.21) * (0.6 + 0.5 * n2.r), joint * 0.75);
		col = mix(col, col * vec3(0.74, 0.70, 0.64), smoothstep(0.5, 0.75, n3.g) * 0.6);
		slope = vec2((f.x - 0.5) * 0.16, (f.y - 0.5) * 0.16) * aa + (n2.rg - 0.5) * 0.16;
		ao = mix(1.0, 0.65, joint);
		rough = 0.72 + 0.2 * n1.r;
	} else if (kind == 21) {               // the fort: long courses of big blocks
		vec2 q = flat_up ? uv / vec2(0.9, 0.9) : uv / vec2(0.95, 0.46);
		float row = floor(q.y);
		q.x += h2(vec2(row, 2.0)) * 0.9;
		vec2 f = fract(q);
		vec2 id = vec2(floor(q.x), row);
		float aa = 1.0 - smoothstep(0.06, 0.25, fw);
		float jx = min(f.x, 1.0 - f.x) * 0.95;
		float jy = min(f.y, 1.0 - f.y) * 0.46;
		float joint = (1.0 - smoothstep(0.012, 0.05, min(jx, jy) + (n2.g - 0.5) * 0.03)) * aa;
		col *= mix(0.86, 0.68 + 0.42 * h2(id), aa) * (0.74 + 0.42 * n2.g) * (0.8 + 0.35 * n1.r);
		float rain = texture(noise_tex, vec2(uv.x / 1.9, uv.y / 21.0) + 0.4).g;
		col = mix(col, col * vec3(0.52, 0.48, 0.43), smoothstep(0.45, 0.72, rain) * wall * 0.7);
		col = mix(col, col * 0.45, joint);
		slope = (texture(normal_tex, uv / 1.6).ba - 0.5) * 0.9;
		ao = mix(1.0, 0.6, joint);
		rough = 0.95;
	} else if (kind == 24 || kind == 27) { // glazed tiles, 15 cm, four of them make one motif
		vec2 q = uv / 0.15;
		vec2 f = fract(q);
		vec2 m = abs(fract(q * 0.5) * 2.0 - 1.0);
		float aa = 1.0 - smoothstep(0.022, 0.075, fw);
		float e = 0.05 + fw * 4.0;
		float d;
		float avg;
		if (kind == 24) {                  // a flower in a ring, quarter flowers in the corners
			float an = atan(m.y, m.x);
			float r = length(m);
			float rc = length(m - 1.0);
			d = 1.0 - smoothstep(0.05, 0.05 + e, abs(r - (0.40 + 0.17 * cos(an * 4.0))));
			d = max(d, 1.0 - smoothstep(0.10, 0.10 + e, r));
			d = max(d, 1.0 - smoothstep(0.05, 0.05 + e, abs(rc - 0.42)));
			d = max(d, 1.0 - smoothstep(0.16, 0.16 + e, rc));
			avg = 0.42;
		} else {                           // diamonds in diamonds
			float dm = m.x + m.y;
			d = 1.0 - smoothstep(0.07, 0.07 + e, abs(dm - 1.0));
			d = max(d, 1.0 - smoothstep(0.26, 0.26 + e, dm));
			d = max(d, 1.0 - smoothstep(0.26, 0.26 + e, 2.0 - dm));
			d = max(d, 0.55 * (1.0 - smoothstep(0.03, 0.03 + e, abs(dm - 0.62))));
			avg = 0.40;
		}
		d = mix(avg, d, aa);
		float r1 = h2(floor(q));
		col = mix(vec3(0.62, 0.635, 0.61), base, d) * mix(1.0, 0.90 + 0.16 * r1, aa) * (0.92 + 0.14 * n1.r);
		float grout = max(1.0 - smoothstep(0.0, 0.05, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.0, 0.05, min(f.y, 1.0 - f.y))) * aa;
		col = mix(col, col * 0.62, grout);
		float gone = step(0.988, h2(floor(q) + 3.7)) * smoothstep(0.45, 0.6, n3.r) * aa;      // a tile has come off here and there
		col = mix(col, vec3(0.40, 0.355, 0.29) * (0.7 + 0.5 * n2.g), gone);
		float rain = texture(noise_tex, vec2(uv.x / 3.1, uv.y / 17.0) + 0.21).r;
		col *= 1.0 - 0.22 * smoothstep(0.5, 0.75, rain) * wall;
		slope = (vec2(r1, h2(floor(q) + 9.0)) - 0.5) * 0.07 * aa;
		rough = mix(0.24 + 0.22 * n1.r, 0.9, max(grout * 0.7, gone));
		spec = 0.5;
		ao = mix(1.0, 0.8, grout);
	} else if (kind == 25) {               // a house far away: its windows are painted on
		vec2 q = vec2(uv.x / 2.7, uv.y / 3.1);
		vec2 id = floor(q);
		vec2 f = fract(q);
		float r1 = h2(id + 3.0);
		float hs = h2(vec2(floor(uv.x / 11.0), 5.0));
		float x = abs(f.x - 0.5);
		float sx = fw / 2.7 * 0.7 + 0.006;
		float sy = fw / 3.1 * 0.7 + 0.006;
		float in_x = 1.0 - smoothstep(0.185 - sx, 0.185 + sx, x);
		float in_y = smoothstep(0.20 - sy, 0.20 + sy, f.y) * (1.0 - smoothstep(0.76 - sy, 0.76 + sy, f.y));
		float out_x = 1.0 - smoothstep(0.245 - sx, 0.245 + sx, x);
		float out_y = smoothstep(0.15 - sy, 0.15 + sy, f.y) * (1.0 - smoothstep(0.815 - sy, 0.815 + sy, f.y));
		float win = in_x * in_y;
		float rim = clamp(out_x * out_y - win, 0.0, 1.0);
		col *= 0.90 + 0.14 * n1.r;
		float rain = texture(noise_tex, vec2(uv.x / 3.1, uv.y / 17.0) + 0.21).r;
		col = mix(col, col * vec3(0.74, 0.70, 0.64), smoothstep(0.5, 0.75, rain) * 0.5);
		col = mix(col, vec3(0.58, 0.55, 0.48), rim);
		vec3 shut = hs > 0.66 ? vec3(0.05, 0.13, 0.10) : (hs > 0.33 ? vec3(0.07, 0.12, 0.20) : vec3(0.30, 0.12, 0.08));
		vec3 pane = mix(vec3(0.035, 0.05, 0.06), vec3(0.24, 0.23, 0.21), step(0.72, r1) * 0.7);
		pane = mix(pane, shut, step(r1, 0.24));
		col = mix(col, pane, win);
		float rail = step(0.42, h2(id + 11.0)) * (1.0 - smoothstep(0.27 - sx, 0.27 + sx, x)) * smoothstep(0.02 - sy, 0.02 + sy, f.y) * (1.0 - smoothstep(0.33 - sy, 0.33 + sy, f.y));
		float bars = mix(step(0.5, fract(uv.x / 0.17)), 0.45, smoothstep(0.03, 0.08, fw));
		col = mix(col, vec3(0.03, 0.035, 0.035), rail * bars * 0.85);
		float base_ = 1.0 - smoothstep(0.05, 0.08, fract(uv.y / 3.1 + 0.0)) ;
		col *= 1.0 - 0.16 * base_ * (1.0 - smoothstep(0.1, 0.5, fw));
		rough = mix(0.92, 0.25, win * (1.0 - step(r1, 0.24)));
	} else if (kind == 26 || kind == 28) { // small pale stones laid by hand; 28: with dark waves
		vec2 q = uv / 0.062 + (n2.rg - 0.5) * 0.35;
		vec2 id = floor(q);
		vec2 f = fract(q);
		float aa = 1.0 - smoothstep(0.012, 0.045, fw);
		float dark = 0.0;
		if (kind == 28) {
			vec2 c = mix(uv, (id + 0.5) * 0.062, aa);      // whole stones are dark or pale
			float wv = sin(c.y * 2.6 + sin(c.x * 1.55) * 1.35);
			dark = smoothstep(0.30 - fw * 2.0 - 0.02, 0.30 + fw * 2.0 + 0.02, wv);
		}
		col = mix(col, vec3(0.075, 0.075, 0.08), dark);
		col *= mix(0.86, 0.66 + 0.42 * h2(id), aa) * (0.84 + 0.26 * n1.r);
		float joint = max(1.0 - smoothstep(0.04, 0.16, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.04, 0.16, min(f.y, 1.0 - f.y))) * aa;
		col = mix(col, vec3(0.30, 0.27, 0.22) * (0.7 + 0.5 * n2.g), joint * 0.62);
		col = mix(col, col * vec3(0.80, 0.77, 0.71), smoothstep(0.46, 0.74, n3.g) * 0.6);
		slope = (vec2(h2(id + 2.0), h2(id + 5.0)) - 0.5) * 0.22 * aa;
		rough = 0.55 + 0.25 * n1.r;                       // worn smooth by feet
		spec = 0.45;
		ao = mix(1.0, 0.7, joint);
	}

	if (wetness > 0.001) {                 // outside only: UV.x is how much sky it sees
		float out_ = smoothstep(0.72, 0.92, UV.x) * wetness;
		float up_ = smoothstep(0.55, 0.92, n.y);
		float soaks = kind == 18 || kind == 13 || kind == 25 ? 0.0 : 1.0;
		col *= mix(1.0, 0.70, out_ * soaks * (0.35 + 0.65 * up_));
		rough = mix(rough, rough * 0.5, out_ * soaks * (0.30 + 0.70 * up_));
		if (up_ > 0.01 && (kind == 4 || kind == 5 || kind == 10 || kind == 20 || kind == 21 || kind == 22 || kind == 26 || kind == 28)) {
			float low = n3.r * 0.58 + texture(noise_tex, uv / 5.1 + 0.77).r * 0.42;
			float edge_ = 0.655 - 0.21 * wetness;
			float pud = smoothstep(edge_, edge_ + 0.055, low) * up_ * smoothstep(0.0, 0.25, out_);
			vec2 ring = vec2(0.0);
			if (raining > 0.01 && pud > 0.01 && fw < 0.03) {
				for (int l = 0; l < 2; l++) {
					vec2 q = uv * (2.6 + 1.3 * float(l)) + float(l) * 7.3;
					vec2 id = floor(q);
					float t = fract(TIME * (0.8 + 0.3 * h2(id + 2.0)) + h2(id));
					vec2 c = fract(q) - 0.5 - (vec2(h2(id + 4.0), h2(id + 9.0)) - 0.5) * 0.4;
					float r = length(c);
					float w = sin((r - t * 0.42) * 70.0) * smoothstep(0.09, 0.0, abs(r - t * 0.42)) * (1.0 - t);
					ring += c / max(r, 0.001) * w * raining;
				}
			}
			rough = mix(rough, 0.03, pud);
			col = mix(col, col * 0.50, pud);
			slope = mix(slope, ring * 0.55 + (n2.rg - 0.5) * 0.012, pud);
			spec = mix(spec, 0.65, pud);
			ao = mix(ao, 1.0, pud);
			metal = mix(metal, 0.0, pud);
		}
	}
	vec3 bump = normalize(n - (T * slope.x + B * slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao * UV.x;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = glow + col * warm * UV.y * warm_energy;
	if (kind == 18 || kind == 19 || kind == 8) { BACKLIGHT = col * 0.6; }
}
"""
