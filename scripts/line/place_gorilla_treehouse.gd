extends "res://scripts/line/place_airfield_lookout.gd"
## A sniper's tree house: a watchtower's platform and steps, leaning on a giant tree, under a roof of leaves and hung with
## branches. place_gorilla.gd shake() makes it tremble.

const LEAF_A := Color(0.13, 0.21, 0.07)
const LEAF_B := Color(0.34, 0.30, 0.15)


func breaks() -> Dictionary:
	return {"kind": "treehouse"}


func make() -> void:
	super.make()
	var hi := fh + 2.62
	var lo := fh + 2.30
	for q in 6:                                                     # leaves over the roof, in courses
		for k in 13:
			var t0 := q / 6.0
			var u := lerpf(-1.0, w + 1.0, (k + 0.5) / 13.0) + vis.randf_range(-0.12, 0.12)
			var v0 := lerpf(-1.0, d + 0.6, t0) - vis.randf_range(0.0, 0.3)
			var v1 := lerpf(-1.0, d + 0.6, t0 + 0.24)
			var y0 := lerpf(lo, hi, (v0 + 0.6) / (d + 1.2)) + 0.17
			var y1 := lerpf(lo, hi, (v1 + 0.6) / (d + 1.2)) + 0.13
			var c := (LEAF_A if vis.randf() < 0.45 else LEAF_B) * vis.randf_range(0.8, 1.3)
			shell.face(P(u - 0.32, v0, y0), P(u + 0.32, v0, y0), P(u + 0.26, v1, y1), P(u - 0.26, v1, y1), Kit.CK(Kit.LEAF, c), Vector3.UP)
			shell.face(P(u - 0.32, v0, y0 - 0.01), P(u + 0.32, v0, y0 - 0.01), P(u + 0.26, v1, y1 - 0.01), P(u - 0.26, v1, y1 - 0.01), Kit.CK(Kit.LEAF, c * 0.6), Vector3.DOWN)
			if q == 0:
				shell.tri(P(u - 0.3, v0, y0), P(u + 0.3, v0, y0), P(u, v0 - 0.1, y0 - vis.randf_range(0.3, 0.6)), Vector3(0, 0, 1), Kit.CK(Kit.LEAF, c * 0.8))
				shell.tri(P(u - 0.3, v0, y0), P(u + 0.3, v0, y0), P(u, v0 - 0.1, y0 - vis.randf_range(0.3, 0.6)), Vector3(0, 0, -1), Kit.CK(Kit.LEAF, c * 0.6))
	for side: String in ["S", "N", "W", "E"]:                       # branches tied to the parapet
		var f := _frame(side)
		for q in 26:
			var p := fp(f, vis.randf_range(0.0, w), fh + vis.randf_range(0.0, 1.0), -0.14 - vis.randf() * 0.1)
			if side == str((cfg.get("stairs", ["E", "n"]) as Array)[0]):
				p.y -= 1.1
			_sprig(p, vis.randf_range(0.16, 0.32), LEAF_A * vis.randf_range(0.8, 1.6))


func _sprig(p: Vector3, s: float, c: Color) -> void:
	leaf(det, vis, p, s, c)
