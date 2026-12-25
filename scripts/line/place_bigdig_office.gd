extends "res://scripts/line/place_bigdig_house.gd"
## The Colonel's office: four floors hung on the wall of the pit, 3 m above its floor and up to the terrace above; you see the steel
## that holds it from below. The stairs outside are a tower of place_bigdig_steel.gd at its south end; floor 2 opens onto the fourth
## terrace at its north end. The front is mostly glass, and lit.


func _plinth() -> void:                                             # nothing under it but air
	var st := Steel.new(shell, sol, edges_out)
	var iron := Kit.C(Kit.METAL, 0.42, 0.20, 0.10)
	_sheet(shell, 0.0, 0.0, w, d, -0.32, false, Rect2(), Kit.C(Kit.METAL, 0.30, 0.22, 0.17), 3.0)
	for side: String in ["S", "N", "W"]:
		var f := _frame(side)
		fbox(shell, f, -0.05, (w if side in ["S", "N"] else d) + 0.05, -0.36, 0.0, -0.06, 0.3, iron)
		_sbox(f, 0.0, w if side in ["S", "N"] else d, -0.32, -0.01, 0.0, 0.3, "metal", -1)
	var n := 6
	for q in n:                                                     # long brackets back to the rock
		var v := lerpf(0.5, d - 0.5, float(q) / (n - 1))
		_strut_box(P(0.0, v, -0.34), P(w, v, -0.34), 0.30, iron)
		st.strut(P(0.5, v, -0.45), P(w - 0.02, v, -2.9), 0.26, iron)
		st.strut(P(w * 0.5, v, -0.45), P(w - 0.02, v, -2.0), 0.18, iron)
	for q in n - 1:
		var v0 := lerpf(0.5, d - 0.5, float(q) / (n - 1))
		var v1 := lerpf(0.5, d - 0.5, float(q + 1) / (n - 1))
		st.strut(P(0.6, v0, -0.5), P(w * 0.6, v1, -1.6), 0.10, iron)


func _strut_box(a: Vector3, b: Vector3, s: float, col: Color) -> void:
	shell.box(minf(a.x, b.x), a.y - s * 0.5, minf(a.z, b.z) - s * 0.5, maxf(a.x, b.x), a.y + s * 0.5, maxf(a.z, b.z) + s * 0.5, col)


func make() -> void:
	super.make()
	var iron := Kit.C(Kit.METAL, 0.42, 0.20, 0.10)
	var f := _frame("W")
	for k in floors + 1:                                            # steel between the floors, fins between the windows
		fbox(shell, f, -0.1, d + 0.1, k * fh - 0.18, k * fh + 0.10, -0.16, 0.0, iron)
	for i in nv + 1:
		var a := clampf(i * bh, 0.06, d - 0.06)
		fbox(shell, f, a - 0.09, a + 0.09, -0.3, floors * fh, -0.24, 0.0, iron)
	# aerials and an air cooler on the roof
	var top := floors * fh
	for e: Array in [[1.2, 19.8, 5.4], [2.6, 20.6, 3.6]]:
		var a := P(e[0], e[1], top)
		shell.tube(a, a + Vector3(0, e[2], 0), 0.045, 0.025, 6, STEEL, false, true)
		for q in 3:
			shell.tube(a + Vector3(0, float(e[2]) * (0.5 + q * 0.17), -0.5 + q * 0.1), a + Vector3(0, float(e[2]) * (0.5 + q * 0.17), 0.5 - q * 0.1), 0.014, 0.014, 4, STEEL, false, false)
		sol.cbox(a + Vector3(0, 1.0, 0), Vector3(0.14, 2.0, 0.14), 0.0, "metal")
