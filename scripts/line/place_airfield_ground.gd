extends "res://scripts/line/site_ground.gd"
## The ground of level 4, the savanna airfield: gently rolling grassland, a dry river bed, and flat pieces for the runway,
## the apron and the yards. The plan's areas only say where it's level and what it feels like underfoot; how it looks comes
## from one shader of its own (material()), so tracks, yards and broken concrete run into the grass without straight edges.
##   plan "flats": [[x, y, w, d], ...]         level ground that isn't an area (under the huts and the watchtowers)
##   plan "river": [[y, x of its middle], ...]  the dry bed, from north to south or the other way; "river_bed": its height
##   plan "tracks": [[width, [x, y], ...], ...] dirt tracks (looks only); "worn": [[x, y, r], ...] trodden round spots
##   plan "slabs": [[x, y, w, d], ...]          concrete; "pads": helicopter pads, 16 m across

const BASE := 10.0
const MASK := [-60.0, -60.0, 420.0, 360.0]      # plan x, y, width, depth covered by the mask; one dot a metre
const TRACK_EDGE := 8.0
const PAD_R := 8.0
const YARDS := {"the apron": 0.62, "the barracks yard": 0.86, "the terminal yard": 0.50, "the fuel depot": 0.86, "the workshop yard": 0.70, "the generator yard": 0.66, "the west gate": 0.62, "the east gate": 0.58, "the bunker": 0.9}      # how trodden each piece of ground is

var flats := PackedFloat64Array()              # x0, y0, x1, y1 of everything at the base height
var river: Array = []
var bed := 8.2
var mask: Image                                 # r = bare earth, g = metres from the middle of a track, b = dark stains


func setup(p: Dictionary) -> void:
	super.setup(p)
	river = p.get("river", [])
	bed = float(p.get("river_bed", 8.2))
	for a: Dictionary in _areas:
		var h: PackedFloat64Array = a["h"]
		if h[0] == BASE and h[1] == BASE and h[2] == BASE and h[3] == BASE:
			for v: float in a["r"]:
				flats.append(v)
	for f: Array in p.get("flats", []):
		flats.append_array(PackedFloat64Array([float(f[0]), float(f[1]), float(f[0]) + float(f[2]), float(f[1]) + float(f[3])]))


## Metres to the nearest level piece.
func _to_flat(x: float, y: float) -> float:
	var best := 99.0
	var n := flats.size()
	var k := 0
	while k < n:
		var dx := maxf(maxf(flats[k] - x, x - flats[k + 2]), 0.0)
		if dx < best:
			var dy := maxf(maxf(flats[k + 1] - y, y - flats[k + 3]), 0.0)
			if dy < best:
				var d := sqrt(dx * dx + dy * dy)
				if d < best:
					best = d
					if d <= 0.0:
						return 0.0
		k += 4
	return best


func nature(x: float, y: float) -> float:
	var f := _to_flat(x, y)
	if f <= 0.0:
		return BASE
	var out := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	var h := BASE
	var inside := clampf(minf(minf(x - 72.0, 284.0 - x), minf(y - 20.0, 226.0 - y)) / 12.0, 0.0, 1.0)
	h += noise.get_noise_2d(x, y) * lerpf(1.9, 0.75, inside)
	if out > 0.0:                                                # further and further out it becomes real hills
		var k := smooth(20.0, 420.0, out)
		h += k * (9.0 + 26.0 * noise.get_noise_2d(x * 0.16 + 40.0, y * 0.16)) + minf(out, 900.0) * 0.012
	if f < 9.0:
		h = lerpf(BASE, h, smooth(0.0, 9.0, f))
	if river and out < 260.0:
		var d := absf(x - along(river, y))
		if d < 14.0:
			var bank := bed + 0.22 * noise.get_noise_2d(x * 2.2, y * 2.2) + maxf(0.0, d - 2.4) * 0.58
			if out > 160.0:
				bank += (out - 160.0) * 0.03
			h = minf(h, bank)
	return maxf(h, bed - 0.3)


## Lines across the map every `cell` metres (finer round the river), further and further apart outside it.
func _far_lines(size: float, cell: float) -> Array:
	var out := []
	var n := maxi(1, roundi(size / cell))
	for k in n + 1:
		out.append(size * k / n)
	if size == half.x * 2.0 and river:
		var x := 36.0
		while x < 74.0:
			out.append(x)
			x += 1.5
	var step := cell
	var o := 0.0
	while o < float(_land.get("reach", 900.0)):
		step = minf(step * 1.28, 150.0)
		o += step
		out.append_array([-o, size + o])
	return out


## (the tracks are painted by the shader)
func build_paths(_geo: Kit.Geo) -> void:
	pass


func build_town(geo: Kit.Geo, sol: Kit.Sol) -> void:
	super.build_town(geo, sol)
	_paint_mask()


# ================================================================ the mask
func _paint_mask() -> void:
	var w := int(MASK[2])
	var h := int(MASK[3])
	var px := PackedByteArray()
	px.resize(w * h * 3)
	for k in w * h:                                             # (g = 255: no track near)
		px[k * 3 + 1] = 255
	var put := func(i: int, j: int, r: float) -> void:
		if i >= 0 and j >= 0 and i < w and j < h:
			var k := (j * w + i) * 3
			px[k] = maxi(px[k], int(clampf(r, 0.0, 1.0) * 255.0))
	# yards: worn right up to a ragged edge (the shader makes it ragged)
	for a: Dictionary in _areas:
		if not YARDS.has(a["name"]):
			continue
		var r: Array = a["r"]
		var strong: float = YARDS[a["name"]]
		for j in range(int(float(r[1]) - MASK[1]) - 2, int(float(r[3]) - MASK[1]) + 3):
			for i in range(int(float(r[0]) - MASK[0]) - 2, int(float(r[2]) - MASK[0]) + 3):
				var x := i + 0.5 + float(MASK[0])
				var y := j + 0.5 + float(MASK[1])
				var d := maxf(maxf(float(r[0]) - x, x - float(r[2])), maxf(float(r[1]) - y, y - float(r[3])))
				put.call(i, j, strong * (1.0 - smooth(-3.5, 1.5, d)))
	for c: Array in plan.get("worn", []):
		var rr := float(c[2])
		for j in range(int(float(c[1]) - rr - MASK[1]), int(float(c[1]) + rr - MASK[1]) + 1):
			for i in range(int(float(c[0]) - rr - MASK[0]), int(float(c[0]) + rr - MASK[0]) + 1):
				var d := Vector2(i + 0.5 + float(MASK[0]) - float(c[0]), j + 0.5 + float(MASK[1]) - float(c[1])).length() / rr
				put.call(i, j, 0.95 * (1.0 - smooth(0.35, 1.0, d)))
	for t: Array in plan.get("tracks", []):
		var hw := float(t[0]) * 0.5
		for k in range(2, t.size()):
			var a := Vector2(t[k - 1][0], t[k - 1][1])
			var b := Vector2(t[k][0], t[k][1])
			var ab := b - a
			var ln2 := ab.length_squared()
			var reach := hw + 4.0
			for j in range(maxi(0, int(minf(a.y, b.y) - reach - MASK[1])), mini(h, int(maxf(a.y, b.y) + reach - MASK[1]) + 1)):
				for i in range(maxi(0, int(minf(a.x, b.x) - reach - MASK[0])), mini(w, int(maxf(a.x, b.x) + reach - MASK[0]) + 1)):
					var q := Vector2(i + 0.5 + float(MASK[0]), j + 0.5 + float(MASK[1])) - a
					var d := (q - ab * clampf(q.dot(ab) / ln2, 0.0, 1.0)).length()
					if d > reach:
						continue
					var kk := (j * w + i) * 3
					px[kk + 1] = mini(px[kk + 1], int(minf(d / TRACK_EDGE, 1.0) * 255.0))
					put.call(i, j, 0.95 * (1.0 - smooth(hw - 0.6, hw + 1.1, d)))
	for c: Array in plan.get("stains", []):
		var rr := float(c[2])
		for j in range(int(float(c[1]) - rr - MASK[1]), int(float(c[1]) + rr - MASK[1]) + 1):
			for i in range(int(float(c[0]) - rr - MASK[0]), int(float(c[0]) + rr - MASK[0]) + 1):
				var d := Vector2(i + 0.5 + float(MASK[0]) - float(c[0]), j + 0.5 + float(MASK[1]) - float(c[1])).length() / rr
				if d < 1.0 and i >= 0 and j >= 0 and i < w and j < h:
					var kk := (j * w + i) * 3 + 2
					px[kk] = maxi(px[kk], int((1.0 - smooth(0.2, 1.0, d)) * 255.0))
	mask = Image.create_from_data(w, h, false, Image.FORMAT_RGB8, px)


## How bare the earth is at a spot (0 grass .. 1 dust).
func bare(x: float, y: float) -> float:
	var i := int(x - float(MASK[0]))
	var j := int(y - float(MASK[1]))
	if mask == null or i < 0 or j < 0 or i >= mask.get_width() or j >= mask.get_height():
		return 0.0
	return mask.get_pixel(i, j).r


## Is there concrete here? (metres: below 0 = inside)
func to_slab(x: float, y: float) -> float:
	var best := 99.0
	for s: Array in plan.get("slabs", []):
		best = minf(best, maxf(maxf(float(s[0]) - x, x - float(s[0]) - float(s[2])), maxf(float(s[1]) - y, y - float(s[1]) - float(s[3]))))
	for p: Array in plan.get("pads", []):
		best = minf(best, Vector2(x - float(p[0]), y - float(p[1])).length() - PAD_R)
	return best


# ================================================================ how it looks
const GRASS := {"grass_lush": Color(0.60, 0.51, 0.27), "grass_dry": Color(0.79, 0.63, 0.35), "grass_dark": Color(0.47, 0.37, 0.19)}

func material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", Kit.Look.noise_texture())
	m.set_shader_parameter("normal_tex", Kit.Look.normal_texture())
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(mask))
	m.set_shader_parameter("mask_rect", Vector4(wx(float(MASK[0])), wz(float(MASK[1])), float(MASK[2]), float(MASK[3])))
	var slabs := PackedVector4Array()
	for s: Array in plan.get("slabs", []):
		slabs.append(Vector4(wx(float(s[0])), wz(float(s[1]) + float(s[3])), wx(float(s[0]) + float(s[2])), wz(float(s[1]))))
	m.set_shader_parameter("slab_n", slabs.size())
	while slabs.size() < 10:
		slabs.append(Vector4(9999, 9999, 9999, 9999))
	m.set_shader_parameter("slabs", slabs)
	var pads := PackedVector2Array()
	for p: Array in plan.get("pads", []):
		pads.append(Vector2(wx(float(p[0])), wz(float(p[1]))))
	while pads.size() < 6:
		pads.append(Vector2(9999, 9999))
	m.set_shader_parameter("pads", pads)
	m.set_shader_parameter("pad_r", PAD_R)
	m.set_shader_parameter("runway", slabs[0])
	m.set_shader_parameter("taxi", slabs[1])
	m.set_shader_parameter("bed", bed)
	for k: String in GRASS:
		m.set_shader_parameter(k, GRASS[k])
	return m


const CODE := """
// The airfield's ground: golden grass, dust, wheel tracks, old concrete with weeds in its joints, a dry river bed.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // fbm, fine, cells, cell edges
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // slopes: fine, rock
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec4 mask_rect;
uniform vec4 slabs[10];
uniform int slab_n = 0;
uniform vec2 pads[6];
uniform float pad_r = 8.0;
uniform vec4 runway;
uniform vec4 taxi;
uniform float bed = 8.2;
uniform vec3 grass_lush : source_color;
uniform vec3 grass_dry : source_color;
uniform vec3 grass_dark : source_color;
uniform float dryness = 0.62;

varying vec3 op;
varying vec3 on;
varying flat vec3 base;

const mat2 ROT1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat2 ROT2 = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28));
const mat2 ROT3 = mat2(vec2(-0.5, 0.866), vec2(-0.866, -0.5));

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float bar(vec2 p, vec2 c, vec2 h) { vec2 q = abs(p - c) - h; return max(q.x, q.y); }

// a stencilled figure 3 wide and 5.4 high; which = the seven strokes as bits
float figure(vec2 p, int which) {
	float d = 9.0;
	if ((which & 1) != 0) { d = min(d, bar(p, vec2(0.0, 2.4), vec2(1.2, 0.32))); }
	if ((which & 2) != 0) { d = min(d, bar(p, vec2(1.2, 1.25), vec2(0.32, 1.05))); }
	if ((which & 4) != 0) { d = min(d, bar(p, vec2(1.2, -1.25), vec2(0.32, 1.05))); }
	if ((which & 8) != 0) { d = min(d, bar(p, vec2(0.0, -2.4), vec2(1.2, 0.32))); }
	if ((which & 16) != 0) { d = min(d, bar(p, vec2(-1.2, -1.25), vec2(0.32, 1.05))); }
	if ((which & 32) != 0) { d = min(d, bar(p, vec2(-1.2, 1.25), vec2(0.32, 1.05))); }
	if ((which & 64) != 0) { d = min(d, bar(p, vec2(0.0, 0.0), vec2(1.2, 0.32))); }
	return d;
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
	base = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 n = normalize(on);
	bool up = n.y > 0.45;
	vec3 T = up ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 B = up ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 uv = up ? op.xz : vec2(dot(op, T), op.y);
	float fw = max(length(vec2(dFdx(uv.x), dFdy(uv.x))), length(vec2(dFdx(uv.y), dFdy(uv.y))));
	vec4 n1 = texture(noise_tex, uv / 3.7);
	vec4 n2 = texture(noise_tex, uv / 0.83 + 0.3);
	vec4 n3 = texture(noise_tex, uv / 13.0 + 0.6);
	vec3 col;
	float rough = 0.95;
	float spec = 0.3;
	float ao = 1.0;
	vec2 slope = vec2(0.0);

	if (!up) {                                 // the sides of a cutting: poured concrete, stained by the rain
		float rain = texture(noise_tex, vec2(uv.x / 1.9, uv.y / 9.0) + 0.4).g;
		col = base * (0.78 + 0.28 * n1.r + 0.10 * n2.g);
		col = mix(col, col * vec3(0.60, 0.50, 0.40), smoothstep(0.42, 0.70, rain) * 0.7);
		slope = (texture(normal_tex, uv / 0.7).rg - 0.5) * 0.4;
	} else {
		vec3 m = texture(mask_tex, vec2((uv.x - mask_rect.x) / mask_rect.z, (mask_rect.y - uv.y) / mask_rect.w)).rgb;
		// grass: the same colours as the clumps that stand on it
		vec4 mA = texture(noise_tex, ROT1 * uv / 911.0 + vec2(0.13, 0.71));
		vec4 mB = texture(noise_tex, ROT2 * uv / 233.0 + vec2(0.37, 0.05));
		vec4 mC = texture(noise_tex, ROT3 * uv / 61.0 + vec2(0.71, 0.29));
		vec4 d3 = texture(noise_tex, ROT1 * uv / 19.0 + 0.3);
		float macro = mA.r * 0.5 + mB.r * 0.33 + mC.r * 0.17;
		float dry = smoothstep(0.22, 0.85, macro + (dryness - 0.5) * 0.7);
		vec3 g = mix(grass_lush, grass_dry, dry);
		g = mix(g, grass_dark, smoothstep(0.38, 0.72, mB.g * 0.55 + mC.r * 0.45) * 0.55);
		g = mix(g, mix(grass_dry, grass_lush, 0.35) * 1.06, smoothstep(0.55, 0.8, mC.g * 0.6 + d3.g * 0.4) * 0.4);
		float blades = texture(noise_tex, vec2(uv.x * 0.62 + uv.y * 0.22, uv.y * 2.1 - uv.x * 0.4)).g;
		vec3 grass = g * (0.60 + 0.34 * n2.g + 0.36 * blades) * (0.82 + 0.30 * n1.r);
		vec3 earth = mix(vec3(0.335, 0.190, 0.098), vec3(0.480, 0.305, 0.168), n1.r * 0.6 + n3.r * 0.4) * (0.74 + 0.42 * n2.g);
		float gaps = smoothstep(0.50, 0.72, n1.g * 0.5 + n2.r * 0.28 + d3.g * 0.30);          // the red earth shows between the tufts
		vec3 ground = mix(grass, earth * 0.92, gaps * 0.62);
		vec2 gs = (texture(normal_tex, uv / 1.9).rg - 0.5) * 0.50;

		// bare, trodden earth with small stones
		float ragged = (n1.r - 0.5) * 0.55 + (d3.g - 0.5) * 0.5 + (n2.r - 0.5) * 0.18;
		float bare = smoothstep(0.34, 0.60, m.r + ragged * (1.0 - abs(m.r * 2.0 - 1.0) * 0.55));
		float peb = smoothstep(0.80, 0.90, 1.0 - texture(noise_tex, uv / 1.15).b) * smoothstep(0.40, 0.62, n3.g) * (1.0 - smoothstep(0.012, 0.05, fw));
		vec3 dust = mix(vec3(0.440, 0.275, 0.150), vec3(0.590, 0.410, 0.250), n3.r * 0.55 + n1.r * 0.45) * (0.80 + 0.28 * n2.g);
		dust = mix(dust, vec3(0.40, 0.33, 0.26) * (0.6 + 0.8 * n2.r), peb * 0.75);
		float across = m.g * 8.0;
		float ln = texture(noise_tex, uv / 5.1 + 0.8).r - 0.5;
		float rut = exp(-pow((across + ln * 0.4 - 0.92) / 0.26, 2.0)) * step(0.55, m.r);
		float mid = exp(-pow(max(across + ln * 0.5, 0.0) / 0.46, 2.0)) * smoothstep(0.42, 0.60, d3.r);
		dust *= mix(1.0, 0.76, rut);
		bare = clamp(max(bare, rut * 0.9) - mid * 0.75, 0.0, 1.0);
		col = mix(ground, dust, bare);
		slope = mix(gs, (texture(normal_tex, uv / 3.4).rg - 0.5) * 0.22, bare);
		rough = mix(0.97, 0.93, bare);

		// old concrete
		float d = 99.0;
		for (int k = 0; k < slab_n; k++) {
			vec2 c = (slabs[k].xy + slabs[k].zw) * 0.5;
			d = min(d, bar(uv, c, (slabs[k].zw - slabs[k].xy) * 0.5));
		}
		float pd = 99.0;
		vec2 pv = vec2(0.0);
		for (int k = 0; k < 6; k++) {
			float q = length(uv - pads[k]);
			if (q < pd) { pd = q; pv = uv - pads[k]; }
		}
		float edge = d + (n1.g - 0.5) * 0.9 + (n2.r - 0.5) * 0.5;
		float con = 1.0 - smoothstep(-0.10, 0.06, edge);
		float pad = 1.0 - smoothstep(-0.05, 0.03, pd - pad_r + (n2.r - 0.5) * 0.12);
		float hard = max(con, pad);
		if (hard > 0.0) {
			vec3 c = mix(vec3(0.355, 0.310, 0.250), vec3(0.480, 0.430, 0.350), n1.r) * (0.80 + 0.26 * n2.g);
			float big = pad > 0.5 ? 40.0 : 5.0;
			vec2 q = (uv + vec2(1.0, 0.5)) / big;
			vec2 id = floor(q);
			vec2 f = (fract(q) - 0.5) * big;
			float jd = big * 0.5 - max(abs(f.x), abs(f.y));                                     // metres to the nearest joint
			c *= mix(0.86 + 0.26 * h2(id), 1.0, pad);                                           // every slab was poured on another day
			float crack = 1.0 - smoothstep(0.004, 0.022 + fw * 0.6, texture(noise_tex, uv / 7.3 + 0.4).a);
			float shat = smoothstep(0.52, 0.66, mC.g * 0.5 + n3.g * 0.5);
			crack = max(crack * (0.35 + 0.65 * shat), (1.0 - smoothstep(0.006, 0.05 + fw, texture(noise_tex, uv / 2.6 + 0.1).a)) * shat);
			float joint = (1.0 - smoothstep(0.025, 0.055 + fw, jd)) * (1.0 - pad);
			c *= 1.0 - 0.52 * max(crack, joint);
			c = mix(c, vec3(0.150, 0.138, 0.122) * (0.8 + 0.5 * n2.r), step(0.86, h2(id + 4.0)) * smoothstep(0.30, 0.5, jd - (n1.g - 0.5)) * (1.0 - pad) * 0.45);   // here and there a slab was mended with tar
			float oil = smoothstep(0.62, 0.80, n3.g * 0.55 + n1.g * 0.45);
			c *= 1.0 - 0.34 * oil;
			// tyre marks where they touch down
			vec2 rc = (runway.xy + runway.zw) * 0.5;
			vec2 rh = (runway.zw - runway.xy) * 0.5;
			vec2 rp = uv - rc;
			float on_runway = step(abs(rp.y), rh.y) * step(abs(rp.x), rh.x);
			float st = texture(noise_tex, vec2(uv.x / 71.0, uv.y / 1.45)).g * texture(noise_tex, vec2(uv.x / 23.0 + 0.4, uv.y / 0.55)).r;
			float zone = exp(-pow((abs(rp.x) - rh.x + 46.0) / 24.0, 2.0)) * exp(-pow(rp.y / 4.2, 2.0));
			c = mix(c, vec3(0.045, 0.042, 0.040), smoothstep(0.17, 0.36, st) * zone * on_runway * 0.85);
			// paint, most of it gone
			float wear = smoothstep(0.40, 0.62, n1.g * 0.45 + n2.r * 0.35 + d3.g * 0.25);
			float ptw = 9.0;
			float along = rh.x - abs(rp.x);                                                      // metres from the nearer end
			if (on_runway > 0.5) {
				ptw = min(ptw, abs(abs(rp.y) - rh.y + 0.9) - 0.16);
				ptw = min(ptw, max(max(abs(rp.y) - 0.20, abs(fract(rp.x / 16.0) - 0.5) * 16.0 - 4.0), 36.0 - along));
				ptw = min(ptw, max(max(abs(fract(abs(rp.y) / 1.7) - 0.5) * 1.7 - 0.52, abs(along - 10.0) - 6.0), abs(rp.y) - rh.y + 1.7));
				vec2 fp = rp.x < 0.0 ? vec2(rp.y, along - 22.5) : vec2(-rp.y, along - 22.5);
				ptw = min(ptw, min(figure(fp + vec2(2.0, 0.0), rp.x < 0.0 ? 63 : 91), figure(fp - vec2(2.0, 0.0), rp.x < 0.0 ? 111 : 7)));
			}
			c = mix(c, vec3(0.66, 0.62, 0.53) * (0.8 + 0.3 * n2.g), (1.0 - smoothstep(-fw * 0.5, 0.02 + fw * 0.5, ptw)) * (1.0 - wear * 0.85) * 0.85);
			float yel = 9.0;
			if (pad > 0.5) {                                                                     // a ring and an H
				yel = min(yel, abs(pd - pad_r + 0.75) - 0.17);
				yel = min(yel, min(bar(abs(pv), vec2(1.35, 0.0), vec2(0.26, 2.1)), bar(pv, vec2(0.0), vec2(1.2, 0.26))));
				c = mix(c, vec3(0.70, 0.66, 0.57), (1.0 - smoothstep(0.0, 0.02 + fw * 0.5, yel)) * (1.0 - wear * 0.62) * 0.9);
			} else {
				vec2 tc = (taxi.xy + taxi.zw) * 0.5;
				yel = bar(uv, tc, vec2(0.10, (taxi.w - taxi.y) * 0.5 + 6.0));
				c = mix(c, vec3(0.52, 0.33, 0.055), (1.0 - smoothstep(0.0, 0.02 + fw * 0.5, yel)) * (1.0 - wear * 0.8) * 0.8);
			}
			// weeds in the joints and the cracks, dust blown over it
			float wd = smoothstep(0.50, 0.62, n3.r * 0.5 + d3.g * 0.5);
			float weed = max((1.0 - smoothstep(0.05, 0.20, jd + (n2.g - 0.5) * 0.12)) * (1.0 - pad), crack * 0.8) * wd;
			c = mix(c, g * vec3(0.62, 0.72, 0.50) * (0.6 + 0.6 * n2.g), weed * 0.85);
			float blown = smoothstep(0.44, 0.74, mC.r * 0.35 + n3.r * 0.35 + n1.r * 0.30) * 0.72;
			blown = max(blown, smoothstep(-2.2, 0.2, min(d, pd - pad_r) + (n1.r - 0.5) * 2.0) * 0.75);
			c = mix(c, dust, blown * (0.75 + 0.25 * n2.g));
			col = mix(col, c, hard);
			slope = mix(slope, (texture(normal_tex, uv / 1.3).rg - 0.5) * 0.16, hard);
			rough = mix(rough, 0.88, hard);
			ao = mix(1.0, mix(1.0, 0.75, max(joint, crack * 0.7)), hard);
		}
		col = mix(col, vec3(0.050, 0.040, 0.032) * (0.7 + 0.6 * n2.r), smoothstep(0.30, 0.75, m.b + (n1.r - 0.5) * 0.5) * 0.72);

		// the river bed: pale sand, dried mud in plates, bare banks
		float low = 1.0 - smoothstep(bed + 0.30, bed + 1.05, op.y + (n1.r - 0.5) * 0.5);
		if (low > 0.0) {
			vec4 pl = texture(noise_tex, uv / 2.9 + 0.17);
			float plate = smoothstep(0.42, 0.56, n3.g * 0.6 + d3.r * 0.4);
			vec3 sand = mix(vec3(0.500, 0.375, 0.240), vec3(0.630, 0.500, 0.340), n1.r) * (0.84 + 0.24 * n2.g);
			vec3 mud = vec3(0.420, 0.320, 0.225) * (0.74 + 0.40 * pl.b) * (0.85 + 0.2 * n2.g);
			mud *= mix(1.0, 0.36, 1.0 - smoothstep(0.012, 0.055 + fw, pl.a));
			vec3 bc = mix(sand, mud, plate);
			bc = mix(bc, vec3(0.33, 0.27, 0.21) * (0.6 + 0.8 * n2.r), smoothstep(0.84, 0.90, 1.0 - texture(noise_tex, uv / 1.7).b) * smoothstep(0.50, 0.66, n1.g) * 0.7);
			col = mix(col, bc, low);
			slope = mix(slope, (texture(normal_tex, uv / 2.3).rg - 0.5) * 0.5, low);
		}
		float steep = (1.0 - smoothstep(0.86, 0.95, n.y + (n1.r - 0.5) * 0.12)) * (1.0 - low);
		col = mix(col, earth * vec3(1.08, 0.94, 0.84), steep * 0.85);
		// close by, the ground lies in the shade of the blades standing on it
		col *= mix(0.80, 0.94, smoothstep(0.02, 0.16, fw)) * (1.0 - max(hard, bare)) + max(hard, bare);
	}
	vec3 bump = normalize(n - (T * slope.x + B * slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao * UV.x;
	AO_LIGHT_AFFECT = 0.0;
}
"""
