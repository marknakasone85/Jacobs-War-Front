extends Control
## H: every button and what it does, beside the picture, while you go on playing. A key lights up while you press it, glows
## when it's the one you need now, and is grey when it can't do anything yet. H again puts it away.

const INK := Color(0.94, 0.95, 0.92)
const GOLD := Color(1.0, 0.82, 0.38)

## [actions, on the keyboard, on a controller ("" = not there), what it does]; an empty row is a gap
const ROWS := [
	[["forward", "left", "back", "right"], "W A S D", "L stick", "walk"],
	[["sprint"], "Shift", "L press", "run (hold it)"],
	[["up"], "Space", "A", "jump"],
	[["crouch"], "C", "R press", "crouch, stand up"],
	[],
	[["fire"], "Click", "R trigger", "shoot"],
	[["zoom"], "Q", "L trigger", "aim through the sights"],
	[["reload"], "R", "X", "reload"],
	[["weapon1", "weapon2", "weapon_next"], "1  2", "R bumper", "change your gun"],
	[["grenade"], "G", "B", "throw a grenade"],
	[["melee"], "V", "L bumper", "quiet, from behind"],
	[["boom"], "B", "Pad down", "bomb pack, then boom"],
	[],
	[["use"], "E", "Y", "hold: help, plant, open"],
	[["answer"], "T", "Pad right", "talk to your squad"],
	[["line_order"], "X", "Right twice", "send your fire team"],
	[["night"], "N", "R bumper", "night vision, thermal"],
	[["animal"], "F", "Pad left", "send the animal"],
	[["line_drone"], "O", "", "call the drone guy"],
	[],
	[["line_map"], "M", "Back", "big map, small map"],
	[["line_keys"], "H", "Pad up", "show or hide this list"],
	[["unstuck"], "U", "", "stuck? back to checkpoint"],
	[["menu"], "Esc", "Start", "pause"],
]
const W := 356.0

var game: Node
var hud: CanvasLayer
var _cap := StyleBoxFlat.new()
var _k := 0.0


func setup(g: Node, h: CanvasLayer) -> void:
	game = g
	hud = h
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cap.set_corner_radius_all(5)
	_cap.set_border_width_all(1)
	_cap.border_width_bottom = 3
	visible = false


func _process(dt: float) -> void:
	var m: Node = game.mission
	_k = move_toward(_k, 1.0 if Settings.line_keys and not hud.map.big else 0.0, dt * 7.0)
	visible = _k > 0.0 and game.me != null and m != null and m.step > 0 and not m.done
	if visible:
		queue_redraw()


static func pad() -> bool:
	return not Input.get_connected_joypads().is_empty()


## 0 = nothing to do for it now, 1 = works, 2 = this is the one you need.
func _use_of(a: String) -> int:
	var me: Node = game.me
	var m: Node = game.mission
	match a:
		"boom":
			if m.charges or not game.shots.packs_of(me).is_empty():
				return 2
			return 1 if me.satchels > 0 else 0
		"line_drone":
			return (2 if game.pixel.ready_() else 0) if game.pixel else 0
		"night":
			return 1 if game.night.have else 0
		"animal":
			return 2 if str(m.animal_state) == "waiting" and m.animal and me.global_position.distance_to(m.animal.global_position) < 40.0 else 0
		"grenade":
			return 1 if me.grenades > 0 else 0
		"use":
			return 2 if not game.use_now.is_empty() else 1
		"reload":
			var s: Dictionary = me.gun()
			return 2 if int(s["ammo"]) <= int(int(s["g"]["mag"]) * 0.25) and int(s["spare"]) > 0 and float(s["reload"]) <= 0.0 else 1
	return 1


func _draw() -> void:
	var top: float = hud.map.small_rect(size).end.y + 54.0
	var rh := clampf((size.y - 158.0 - top - 16.0) / lines_high(), 19.0, 27.0)
	paint(self, Vector2(size.x - 24.0 - W * _k, top), rh, _k, true)


## The rows there are for what's plugged in, and how many row heights they take.
static func rows() -> Array:
	return ROWS.filter(func(r): return r.is_empty() or not pad() or str(r[2]) != "")


static func lines_high() -> float:
	var h := 0.0
	for r in rows():
		h += 0.3 if r.is_empty() else 1.0
	return h


## Draws the list. `live` = keys light up, glow and go grey with what's happening.
func paint(on: Control, at: Vector2, rh: float, a0: float, live: bool) -> void:
	var with_pad := pad()
	var tall := rh * lines_high() + 16.0
	on.draw_rect(Rect2(at, Vector2(W, tall)), Color(0.02, 0.025, 0.03, 0.62 * a0))
	on.draw_rect(Rect2(at, Vector2(3, tall)), Color(GOLD, a0))
	var x := at.x
	var y := at.y + 8.0
	var cw := 98.0
	var f: Font = hud.font
	for r in rows():
		if r.is_empty():
			y += rh * 0.3
			continue
		var acts: Array = r[0]
		var down: bool = live and acts.any(func(n): return Input.is_action_pressed(n))
		var state := _use_of(str(acts[0])) if live else 1
		var glow := 0.5 + 0.5 * sin(game.clock * 7.0) if state == 2 else 0.0
		var a := a0 * (0.42 if state == 0 else 1.0)
		_cap.bg_color = Color(GOLD, a) if down else Color(0.16, 0.17, 0.18, a).lerp(Color(GOLD, a), glow * 0.45)
		_cap.border_color = Color(GOLD if state == 2 else Color(0.62, 0.62, 0.58), a)
		on.draw_style_box(_cap, Rect2(x + 12, y + 1.5, cw, rh - 3.0))
		var word := str(r[2] if with_pad else r[1])
		var fs := 15 if with_pad else 16
		var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		on.draw_string(f, Vector2(x + 12 + (cw - ww) * 0.5, y + rh * 0.5 + fs * 0.33), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color(0.06, 0.05, 0.03) if down else INK, a))
		var p := Vector2(x + cw + 24, y + rh * 0.5 + 5.5)
		on.draw_string_outline(f, p, str(r[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 3, Color(0, 0, 0, 0.6 * a))
		on.draw_string(f, p, str(r[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(GOLD if state == 2 else INK, a))
		y += rh


## The same list as a page, for the pause menu.
func sheet() -> Control:
	var c := Control.new()
	c.name = "KeySheet"
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(W, 27.0 * lines_high() + 16.0)
	c.draw.connect(func() -> void: paint(c, Vector2.ZERO, 27.0, 1.0, false))
	return c
