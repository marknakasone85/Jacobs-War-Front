extends Node
## Controls, options and command-line flags (for testing).
## Flags go after "--" on the command line, e.g.  godot --path . -- --solo --map=dunes --vehicle=mbt

const SAVE_PATH := "user://settings.cfg"

var mouse_sensitivity := 0.0025
var invert_y := false
var master_volume := 0.85
var music_volume := 0.6
var quality := 2          # 0 low, 1 high, 2 ultra
var fov := 70.0
var show_help := true     # the controls bar and tips (H hides them)
var radio_english := true # the radio speaks real English with the computer's own voices (when it has some)
var blood := true         # Hold the Line: on = the REALISTIC version, off = the FAMILY one (scripts/line/version.gd)
var version_chosen := false          # has anybody on this computer picked one yet?
var line_help := true     # Hold the Line: tips on the screen (its own switch: the vehicle game's may be off)
var line_wifi := false    # Hold the Line: somebody on this computer has pressed PLAY TOGETHER (from then on the start screen looks for games)
var line_keys := true     # Hold the Line: the list of every button is on the screen, middle left; H hides it (the owner, 2026-12-25)
var args := {}


func _ready() -> void:
	_parse_args()
	_setup_inputs()
	if not apple_gpu():
		quality = 1
	_load()
	if has_arg("family"):                  # tests and shows: this version, whatever was picked (nothing is saved with --profile=)
		blood = false
	if has_arg("quality"):
		quality = clampi(int(arg("quality")), 0, 2)
	apply_audio()
	get_tree().auto_accept_quit = false
	if has_arg("exit-after"):
		get_tree().create_timer(float(arg("exit-after")), true, false, true).timeout.connect(quit_game)


var _closing := false


## Quit cleanly, and really quit. Sounds stop first (they show up as leaks otherwise). Then everything that's still waiting for a
## worker thread is let through: Godot 4.7.2 never closes if low-priority jobs (shaders, sounds being made) are in the queue when it
## quits. Its threads fall asleep uncounted and exit_languages_threads() waits for them for ever (worker_thread_pool.cpp,
## found 2026-12-25; `scripts/dev/quit_check.gd` proves it both ways). Never call get_tree().quit() directly.
func quit_game(code := 0) -> void:
	if _closing:
		return
	_closing = true
	var sfx = get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("stop_all"):
		sfx.stop_all()
	var dark := CanvasLayer.new()
	dark.layer = 128
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.add_child(r)
	get_tree().root.add_child.call_deferred(dark)
	get_tree().root.disable_3d = true          # nothing new to draw: no new shaders
	for v in get_tree().root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	await get_tree().create_timer(0.12, true, false, true).timeout
	var last := WorkerThreadPool.add_task(func() -> void: pass, false, "the last one")          # first in, first out: when this one is done, the queue is empty
	var t := Time.get_ticks_msec()
	var limit := 4000 if args.is_empty() else 60000          # (a test may wait longer: it wants its exit code)
	while not WorkerThreadPool.is_task_completed(last):
		if Time.get_ticks_msec() - t > limit:          # whatever it is: nobody should have to look at a window that won't close
			print("SETTINGS closing the hard way")
			OS.kill(OS.get_process_id())
			return
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(last)
	get_tree().quit(code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:          # the window's own button, and Cmd+Q
		quit_game()


static func apple_gpu() -> bool:
	return "apple" in RenderingServer.get_video_adapter_name().to_lower()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s: String = a
		if not s.begins_with("--"):
			continue
		s = s.substr(2)
		var eq := s.find("=")
		if eq >= 0:
			args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			args[s] = "1"


func has_arg(n: String) -> bool:
	return args.has(n)


func arg(n: String, fallback: String = "") -> String:
	return str(args.get(n, fallback))


# ---------------------------------------------------------------- controls
## Every action, its keys and buttons. Mouse buttons: 1 left, 2 right, 3 middle. Joy buttons use Godot's numbers.
const BINDINGS := {
	"forward": {"keys": [KEY_W, KEY_UP]},
	"back": {"keys": [KEY_S, KEY_DOWN]},
	"left": {"keys": [KEY_A, KEY_LEFT]},
	"right": {"keys": [KEY_D, KEY_RIGHT]},
	"up": {"keys": [KEY_SPACE], "joy": [JOY_BUTTON_A]},              # jump, helicopter up
	"down": {"keys": [KEY_SHIFT, KEY_CTRL]},                          # helicopter down (Shift is sprint on foot)
	"sprint": {"keys": [KEY_SHIFT], "joy": [JOY_BUTTON_LEFT_STICK]},
	"fire": {"mouse": [MOUSE_BUTTON_LEFT]},
	"zoom": {"mouse": [MOUSE_BUTTON_RIGHT], "keys": [KEY_Q], "joy": [JOY_BUTTON_LEFT_SHOULDER]},   # optics on / off (a press, not a hold: trackpads)
	"zoom_step": {"keys": [KEY_Z], "joy": [JOY_BUTTON_DPAD_UP]},          # the sight's magnification x3 / x6 / x10
	"weapon_next": {"mouse": [MOUSE_BUTTON_WHEEL_DOWN], "joy": [JOY_BUTTON_RIGHT_SHOULDER]},
	"weapon_prev": {"mouse": [MOUSE_BUTTON_WHEEL_UP]},
	"weapon1": {"keys": [KEY_1]},
	"weapon2": {"keys": [KEY_2]},
	"weapon3": {"keys": [KEY_3]},
	"weapon4": {"keys": [KEY_4]},
	"boom": {"keys": [KEY_B], "joy": [JOY_BUTTON_DPAD_DOWN]},          # last stand (hold) / set off your satchel charge
	"flares": {"keys": [KEY_F, KEY_X], "joy": [JOY_BUTTON_B]},
	"use": {"keys": [KEY_E], "joy": [JOY_BUTTON_Y]},
	"reload": {"keys": [KEY_R], "joy": [JOY_BUTTON_X]},
	"freelook": {"keys": [KEY_C, KEY_ALT]},
	"scoreboard": {"keys": [KEY_TAB], "joy": [JOY_BUTTON_BACK]},
	"map": {"keys": [KEY_M]},
	"menu": {"keys": [KEY_ESCAPE], "joy": [JOY_BUTTON_START]},
	"deploy": {"keys": [KEY_ENTER, KEY_KP_ENTER]},
	"help": {"keys": [KEY_H]},
	"unstuck": {"keys": [KEY_U]},
	# Hold the Line (on foot)
	"crouch": {"keys": [KEY_C, KEY_CTRL], "joy": [JOY_BUTTON_RIGHT_STICK]},     # a press switches it: nothing to hold down
	"grenade": {"keys": [KEY_G], "joy": [JOY_BUTTON_B]},
	"animal": {"keys": [KEY_F], "joy": [JOY_BUTTON_DPAD_LEFT]},
	"answer": {"keys": [KEY_T], "joy": [JOY_BUTTON_DPAD_RIGHT]},
	"night": {"keys": [KEY_N], "joy": [JOY_BUTTON_RIGHT_SHOULDER]},                # night vision, thermal (where you have them)
	"melee": {"keys": [KEY_V], "joy": [JOY_BUTTON_LEFT_SHOULDER]},              # the knife (Hold the Line)
	"line_drone": {"keys": [KEY_O]},                                             # Pixel, the drone guy (team room)
	"line_order": {"keys": [KEY_X]},                                             # send your fire team (controller: the calls button twice)
	"line_map": {"keys": [KEY_M], "joy": [JOY_BUTTON_BACK]},                    # big map, small map
	"line_keys": {"keys": [KEY_H], "joy": [JOY_BUTTON_DPAD_UP]},                # every button on the screen, on and off
}


func _setup_inputs() -> void:
	for action in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var b: Dictionary = BINDINGS[action]
		for k in b.get("keys", []):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		for m in b.get("mouse", []):
			var e := InputEventMouseButton.new()
			e.button_index = m
			InputMap.action_add_event(action, e)
		for j in b.get("joy", []):
			var e := InputEventJoypadButton.new()
			e.button_index = j
			InputMap.action_add_event(action, e)
	# a controller's A button presses buttons in menus
	var acc := InputEventJoypadButton.new()
	acc.button_index = JOY_BUTTON_A
	if InputMap.has_action("ui_accept") and not InputMap.action_has_event("ui_accept", acc):
		InputMap.action_add_event("ui_accept", acc)
	# controller sticks and triggers
	_axis("forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("back", JOY_AXIS_LEFT_Y, 1.0)
	_axis("left", JOY_AXIS_LEFT_X, -1.0)
	_axis("right", JOY_AXIS_LEFT_X, 1.0)
	_axis("fire", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis("zoom", JOY_AXIS_TRIGGER_LEFT, 1.0)
	# (the left trigger switches the optics on and off like Q)


func _axis(action: String, axis: int, dir: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = dir
	InputMap.action_add_event(action, e)


# ---------------------------------------------------------------- save / load
func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) != OK:
		return
	mouse_sensitivity = float(c.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	invert_y = bool(c.get_value("controls", "invert_y", invert_y))
	master_volume = float(c.get_value("audio", "master", master_volume))
	music_volume = float(c.get_value("audio", "music", music_volume))
	quality = int(c.get_value("video", "quality", quality))
	fov = float(c.get_value("video", "fov", fov))
	show_help = bool(c.get_value("controls", "show_help", show_help))
	radio_english = bool(c.get_value("audio", "radio_english", radio_english))
	blood = bool(c.get_value("game", "blood", blood))
	version_chosen = bool(c.get_value("game", "version_chosen", version_chosen))
	line_help = bool(c.get_value("game", "line_help", line_help))
	line_wifi = bool(c.get_value("game", "wifi", line_wifi))
	line_keys = bool(c.get_value("game", "keys_shown", line_keys))          # (a new name: under the old one everybody has "off" saved)


func save() -> void:
	if has_arg("profile"):          # a test: the settings of whoever plays here stay as they are
		return
	var c := ConfigFile.new()
	c.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	c.set_value("controls", "invert_y", invert_y)
	c.set_value("audio", "master", master_volume)
	c.set_value("audio", "music", music_volume)
	c.set_value("video", "quality", quality)
	c.set_value("video", "fov", fov)
	c.set_value("controls", "show_help", show_help)
	c.set_value("audio", "radio_english", radio_english)
	c.set_value("game", "blood", blood)
	c.set_value("game", "version_chosen", version_chosen)
	c.set_value("game", "line_help", line_help)
	c.set_value("game", "wifi", line_wifi)
	c.set_value("game", "keys_shown", line_keys)
	c.save(SAVE_PATH)


func apply_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
