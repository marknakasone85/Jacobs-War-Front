extends RefCounted
## What you see through the scopes from the armoury (viewmodel.gd scope_kind()): the 3x sight's glowing horseshoe, and the 10x
## scope's fine cross with its scale. hud.gd draws it instead of its own scope picture:
##   paint(draw, size, kind, font)
## Bullets fly straight here, so the middle is where they land; the marks are only for measuring by eye.

const RED := Color(1.0, 0.13, 0.05)
const INK := Color(0.0, 0.0, 0.0, 0.88)


static func paint(c: CanvasItem, sz: Vector2, kind: String, font: Font) -> void:
	var m := sz * 0.5
	var r := sz.y * (0.46 if kind == "x3" else 0.445)
	_tube(c, sz, m, r)
	if kind == "x3":
		_horseshoe(c, m, r)
	else:
		_cross(c, m, r, font)


## Black round the lens, a soft shadow along its rim, a thin coloured gleam where the glass bends the light.
static func _tube(c: CanvasItem, sz: Vector2, m: Vector2, r: float) -> void:
	var far := sz.length()
	var steps := [[1.0, 1.0], [0.985, 0.62], [0.955, 0.30], [0.90, 0.10], [0.82, 0.0]]
	const N := 72
	for i in N:
		var a := Vector2.from_angle(TAU * i / N)
		var b := Vector2.from_angle(TAU * (i + 1) / N)
		c.draw_colored_polygon(PackedVector2Array([m + a * r, m + b * r, m + b * far, m + a * far]), Color(0.006, 0.006, 0.007))
		for k in steps.size() - 1:
			var o := Color(0.0, 0.0, 0.0, steps[k][1])
			var n := Color(0.0, 0.0, 0.0, steps[k + 1][1])
			var r0: float = r * float(steps[k][0])
			var r1: float = r * float(steps[k + 1][0])
			c.draw_polygon(PackedVector2Array([m + a * r0, m + b * r0, m + b * r1, m + a * r1]), PackedColorArray([o, o, n, n]))
	c.draw_arc(m, r * 0.988, -2.5, -0.9, 40, Color(0.45, 0.35, 0.75, 0.16), r * 0.010, true)
	c.draw_arc(m, r * 0.984, 0.7, 2.2, 40, Color(0.75, 0.50, 0.25, 0.12), r * 0.010, true)


## A ring open at the bottom with a dot in it, thin dark lines to both sides: you find it with both eyes open.
static func _horseshoe(c: CanvasItem, m: Vector2, r: float) -> void:
	var w := maxf(2.5, r * 0.0105)
	var q := r * 0.165
	for s: float in [-1.0, 1.0]:
		c.draw_line(m + Vector2(s * r * 0.30, 0), m + Vector2(s * r * 0.97, 0), INK, w * 0.55, true)
		c.draw_line(m + Vector2(s * r * 0.62, 0), m + Vector2(s * r * 0.97, 0), INK, w * 1.7, true)
		c.draw_line(m + Vector2(s * r * 0.30, -r * 0.018), m + Vector2(s * r * 0.30, r * 0.018), INK, w * 0.55, true)
	c.draw_line(m + Vector2(0, r * 0.62), m + Vector2(0, r * 0.97), INK, w * 1.7, true)
	# dark under the glow, so it shows against a white sky too
	c.draw_arc(m, q, PI * 0.5 + 0.62, PI * 2.5 - 0.62, 56, Color(0, 0, 0, 0.45), w * 1.9, true)
	c.draw_arc(m, q, PI * 0.5 + 0.62, PI * 2.5 - 0.62, 56, RED, w, true)
	c.draw_circle(m, w * 1.45, Color(0, 0, 0, 0.45))
	c.draw_circle(m, w * 0.95, RED)
	for i in 3:
		var y := q * (0.42 + 0.30 * i)
		var l := q * (0.20 - 0.045 * i)
		c.draw_line(m + Vector2(-l, y), m + Vector2(l, y), Color(0, 0, 0, 0.45), w * 1.3, true)
		c.draw_line(m + Vector2(-l, y), m + Vector2(l, y), RED, w * 0.6, true)


## Fine lines that don't cover what's far away, a tick every step, a number every second one, dots that spread out below.
static func _cross(c: CanvasItem, m: Vector2, r: float, font: Font) -> void:
	var w := maxf(1.2, r * 0.0034)
	var st := r * 0.088
	var gap := st * 0.30
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		c.draw_line(m + d * gap, m + d * r * 0.98, INK, w, true)
		c.draw_line(m + d * r * 0.80, m + d * r * 0.98, INK, w * 4.2, true)
		var side := d.orthogonal()
		for i in range(1, 9):
			var p := m + d * st * i
			var l := r * (0.020 if i % 2 == 0 else 0.012)
			c.draw_line(p - side * l, p + side * l, INK, w, true)
			var h := p - d * st * 0.5
			c.draw_line(h - side * r * 0.007, h + side * r * 0.007, INK, w, true)
			if i % 2 == 0 and font and d != Vector2.UP:
				var fs := int(r * 0.034)
				var t := str(i)
				var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				c.draw_string(font, p + (Vector2(-tw * 0.5, r * 0.062) if d.y == 0.0 else Vector2(r * 0.030, fs * 0.35)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	for row in range(1, 7):
		for i in range(1, row + 1):
			for s: float in [-1.0, 1.0]:
				if row % 2 == 0 or i < row:
					c.draw_circle(m + Vector2(s * st * 0.5 * i, st * row), w * (1.5 if i % 2 == 0 else 1.0), INK)
	c.draw_circle(m, w * 3.0, Color(0, 0, 0, 0.40))
	c.draw_circle(m, w * 2.1, RED)
	if font:
		c.draw_string(font, m + Vector2(-r * 0.70, r * 0.66), "10x", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.040), Color(0, 0, 0, 0.7))
