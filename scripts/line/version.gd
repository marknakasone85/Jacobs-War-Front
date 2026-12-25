extends RefCounted
## The two versions of the game (the owner, 2026-12-25: "2 versions. It gives us different audiences. That can be like a
## pop-up that's selected at the beginning. And also like during gameplay when you hit escape").
## REALISTIC = Settings.blood on, FAMILY = off. Asked once every time the game is opened, because different people play on
## one computer; after that it's two buttons on the start screen and in the Esc menu.

const NAMES := {true: "REALISTIC", false: "FAMILY"}
const SAYS := {true: "Blood, wounds and a knife.\nFor teenagers and grown-ups.",
	false: "No blood and no knife. Whoever is out\nsits down and vanishes in a puff of dust.\nFor everybody."}
const GOLD := Color(1.0, 0.82, 0.38)
const GREEN := Color(0.5, 0.9, 0.55)

static var asked := false


static func pick(real: bool, tree: SceneTree) -> void:
	asked = true
	Settings.blood = real
	Settings.version_chosen = true
	Settings.save()
	for b in tree.get_nodes_in_group("version_pick"):
		(b as Button).set_pressed_no_signal(bool(b.get_meta("real")) == real)
	var g := tree.current_scene
	if g and g.has_method("version_changed"):
		g.version_changed()


## The chosen button of a row: gold, so you see at once which one it is.
static func gold(b: Button) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = GOLD
	box.set_corner_radius_all(4)
	box.set_content_margin_all(6)
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, box)
	for cn in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(cn, Color(0.08, 0.07, 0.05))


## Two buttons side by side, for the settings on the start screen and in the Esc menu.
static func row(v: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = "Version"
	l.custom_minimum_size = Vector2(150, 0)
	l.add_theme_font_size_override("font_size", 18)
	h.add_child(l)
	for real in [false, true]:
		var b := Button.new()
		b.text = NAMES[real]
		b.toggle_mode = true
		b.button_pressed = Settings.blood == real
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(120, 42)
		b.tooltip_text = SAYS[real]
		b.add_theme_font_size_override("font_size", 18)
		gold(b)
		b.set_meta("real", real)
		b.add_to_group("version_pick")
		b.pressed.connect(func() -> void: pick(real, b.get_tree()))
		h.add_child(b)
	v.add_child(h)


## The question at the beginning. `done` is called when somebody has chosen.
static func popup(over: Control, done: Callable) -> void:
	var back := ColorRect.new()
	back.name = "VersionPopup"
	back.color = Color(0.01, 0.015, 0.02, 0.6)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(mid)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	mid.add_child(v)
	_words(v, "HOLD THE LINE", 64, GOLD)
	_words(v, "Which version do you want to play?", 30, Color(0.95, 0.95, 0.92))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var first: Button = null
	for real in [false, true]:
		var b := Button.new()
		b.name = "Pick_%s" % NAMES[real]
		b.custom_minimum_size = Vector2(470, 210)
		var tint: Color = GOLD if real else GREEN
		for st in [["normal", 0.12, 2], ["hover", 0.3, 4], ["focus", 0.0, 4], ["pressed", 0.45, 4]]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(0.03, 0.04, 0.05, 0.9).lerp(tint, st[1])
			box.draw_center = st[0] != "focus"
			box.border_color = tint
			box.set_border_width_all(st[2])
			box.set_corner_radius_all(10)
			b.add_theme_stylebox_override(st[0], box)
		var t := VBoxContainer.new()
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.add_theme_constant_override("separation", 14)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		_words(t, NAMES[real], 40, tint)
		_words(t, SAYS[real], 20, Color(0.92, 0.92, 0.9))
		b.pressed.connect(func() -> void:
			pick(real, over.get_tree())
			back.queue_free()
			done.call())
		h.add_child(b)
		if first == null or Settings.blood == real and Settings.version_chosen:
			first = b
	_words(v, "You can change it any time: press Esc while you play.", 20, Color(0.8, 0.8, 0.78))
	over.add_child(back)
	first.grab_focus.call_deferred()          # what was picked last time; the very first time: FAMILY


static func _words(v: Control, s: String, size_px: int, c: Color) -> void:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", c)
	v.add_child(l)
