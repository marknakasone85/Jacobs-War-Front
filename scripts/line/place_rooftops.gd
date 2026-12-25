extends "res://scripts/line/place_base.gd"
## Level 2, "Rooftops": a steep old city on a river at noon, built from design/rooftops.json. Everything a place needs is in
## place_base.gd; the tram, the stop, the kiosk, the wire and the rest of the city are in place_rooftops_props.gd.
##   props: boats [Node3D x2] (they float at the quay; the mission may drive one away)
## After changing its shape in code, raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=rooftops --bake

const OwnProps := preload("res://scripts/line/place_rooftops_props.gd")


func nav_version() -> int:
	return 1


func _make_props() -> Props:
	return OwnProps.new()


func _own_nodes() -> void:
	props["boats"] = []
	for k in (plan["boats"] as Array).size():
		var e: Array = plan["boats"][k]
		var b := OwnProps.boat_node(k)
		b.name = "Boat%d" % (k + 1)
		add_child(b)
		b.position = _g.W(e[0], e[1], 0.0)
		b.rotation.y = PI * 0.5
		props["boats"].append(b)


## The tram stands in Tram Street and the wire hangs over it: both help to find your way.
func map_shapes() -> Array:
	var out := super.map_shapes()
	for t: Array in plan["things"]:
		if t[0] == "tram":
			out.append({"kind": "poly", "pts": [[t[1] - 5.0, t[2] - 1.2], [t[1] + 5.0, t[2] - 1.2], [t[1] + 5.0, t[2] + 1.2], [t[1] - 5.0, t[2] + 1.2]], "color": Color(0.62, 0.50, 0.14)})
	for y: float in [93.48, 94.92]:
		out.append({"kind": "line", "pts": [[-10, y], [230, y]], "w": 0.3, "color": Color(0.24, 0.24, 0.24), "steps": false})
	for e: Dictionary in _ways:                               # planks and bridges from roof to roof
		if e["kind"] in ["plank", "bridge"]:
			out.append({"kind": "line", "pts": [[e["a"][0], e["a"][1]], [e["b"][0], e["b"][1]]], "w": 1.7, "color": Color(0.60, 0.46, 0.26), "steps": false})
	var w: Array = plan["spots"]["wire"]
	out.append({"kind": "line", "pts": [[w[0][0], w[0][1]], [w[1][0], w[1][1]]], "w": 0.5, "color": Color(0.86, 0.80, 0.55), "steps": false})
	return out
