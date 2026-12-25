extends Node
## Level 10: how the rain colours the air. weather.gd makes the fog of every level grey and thick as the rain gets stronger; here
## it stays the colour of wet paper, and thin enough that you see the bridge from the hill and the hills from the bridge. (How far
## people can see, game.see_far, is weather.gd's and stays as it is.) Runs after weather.gd every frame.
##   look(env, rain)      the same for pictures without a game

const PAPER := Color(0.80, 0.79, 0.715)
const POURING := Color(0.60, 0.63, 0.615)

var _env: Environment


func _ready() -> void:
	process_priority = 200


static func look(env: Environment, rain: float) -> void:
	env.fog_density = lerpf(0.0014, 0.0056, rain * rain)
	env.fog_light_color = PAPER.lerp(POURING, smoothstep(0.55, 1.0, rain))
	env.fog_light_energy = 1.0


func _process(_dt: float) -> void:
	var gm := get_parent().get_parent()
	if gm == null or not "weather" in gm or gm.weather == null or gm.weather.kind != "rain":
		return
	if _env == null:
		var sky := get_parent().get_node_or_null("Sky") as WorldEnvironment
		if sky == null:
			return
		_env = sky.environment
	look(_env, gm.weather.strength)
