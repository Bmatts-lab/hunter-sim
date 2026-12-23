extends Node
## Autoload: every way of steering the hunter - keys and mouse, a game controller, or one hand - and what the screen
## calls each button. The rest of the game asks this for movement, looking and aiming, and names buttons in its texts
## as {interact}, {set_up} and so on, which t() turns into "E" or "A" depending on what was used last.

signal hints_changed             # the hunter switched between keys and controller, or changed a button
signal pads_changed              # a controller was plugged in or pulled out

## What each thing is on. Buttons are written "k:<physical key>", "m:<mouse button>", "b:<pad button>", "a:<axis><+ or ->".
## when: "any", "walk" (not while aiming) or "aim" (only while aiming), so one button can do two jobs.
## pad / pad_left / pad_right: an ordinary grip, only the left hand, only the right hand.
const ACTIONS := [
	{"id": "move_forward", "name": "Walk forward", "key": ["k:87"]}, {"id": "move_back", "name": "Walk back", "key": ["k:83"]},
	{"id": "move_left", "name": "Step left", "key": ["k:65"]}, {"id": "move_right", "name": "Step right", "key": ["k:68"]},
	{"id": "look_left", "name": "Look left", "key": ["k:4194319"]}, {"id": "look_right", "name": "Look right", "key": ["k:4194321"]},
	{"id": "look_up", "name": "Look up", "key": ["k:4194320"]}, {"id": "look_down", "name": "Look down", "key": ["k:4194322"]},
	{"id": "aim", "name": "Aim, look through the binoculars, draw the bow", "key": ["m:2"], "pad": ["a:4+"], "pad_left": ["a:4+"], "pad_right": ["b:10"]},
	{"id": "fire", "name": "Fire, use what you hold", "key": ["m:1"], "pad": ["a:5+"]},
	{"id": "do", "name": "One button: fire when aiming, otherwise do what the screen offers", "key": [], "pad_left": ["b:9"], "pad_right": ["a:5+"], "one_hand": true},
	{"id": "interact", "name": "Harvest, read tracks, enter, climb", "key": ["k:69"], "pad": ["b:0"], "pad_right": ["b:0"], "right_when": "walk"},
	{"id": "run", "name": "Run (and hold your breath while aiming)", "key": ["k:4194325"], "pad": ["b:7"], "pad_left": ["b:7"], "pad_right": ["b:8"]},
	{"id": "breath", "name": "Hold your breath", "key": [], "pad": ["b:9"], "when": "aim"},
	{"id": "crouch", "name": "Crouch (hold to lie down)", "key": ["k:67"], "pad": ["b:1"], "pad_left": ["b:12"], "pad_right": ["b:1"], "left_when": "walk"},
	{"id": "prone", "name": "Lie down", "key": ["k:90"], "pad": ["b:8"]},
	{"id": "reload", "name": "Reload", "key": ["k:82"], "pad": ["b:2"]},
	{"id": "binos", "name": "Swap gun and binoculars", "key": ["k:81"], "pad": ["b:3"]},
	{"id": "next_item", "name": "Next item on the belt", "key": [], "pad": ["b:10"], "pad_left": ["b:14"], "pad_right": ["b:2"], "when": "walk"},
	{"id": "prev_item", "name": "Previous item on the belt", "key": [], "pad": ["b:9"], "pad_left": ["b:13"], "when": "walk"},
	{"id": "zoom_in", "name": "Zoom in", "key": ["k:61"], "pad": ["b:11"], "pad_left": ["b:11"], "pad_right": ["b:3"], "when": "aim"},
	{"id": "zoom_out", "name": "Zoom out", "key": ["k:45"], "pad": ["b:12"], "pad_left": ["b:12"], "pad_right": ["b:0"], "when": "aim"},
	{"id": "quick", "name": "Quick menu", "key": ["k:71", "m:3"], "pad": ["b:13"], "pad_left": ["b:11"], "pad_right": ["b:3"], "left_when": "walk", "right_when": "walk"},
	{"id": "flashlight", "name": "Flashlight", "key": ["k:70"], "pad": ["b:11"], "when": "walk"},
	{"id": "set_up", "name": "Set up or pack up a blind, tree stand, decoy or trail camera", "key": ["k:66"], "pad": ["b:12"], "when": "walk"},
	{"id": "thermal", "name": "Thermal view on or off", "key": ["k:86"], "pad": ["b:14"]},
	{"id": "ammo_type", "name": "Shotgun: buckshot or slugs", "key": ["k:88"], "pad": ["b:14"], "with": "thermal"},
	{"id": "device", "name": "Map", "key": ["k:77", "k:4194306"], "pad": ["b:4"]},
	{"id": "pause", "name": "Menu", "key": ["k:4194305"], "pad": ["b:6"], "pad_left": ["b:4"], "pad_right": ["b:6"]},
	{"id": "pass_time", "name": "Let time pass while you sit still", "key": ["k:80"]},
	{"id": "chat", "name": "Talk to your partner (alone) or chat (multiplayer)", "key": ["k:84"]},
	{"id": "slot_1", "name": "Belt item 1", "key": ["k:49"]}, {"id": "slot_2", "name": "Belt item 2", "key": ["k:50"]}, {"id": "slot_3", "name": "Belt item 3", "key": ["k:51"]},
	{"id": "slot_4", "name": "Belt item 4", "key": ["k:52"]}, {"id": "slot_5", "name": "Belt item 5", "key": ["k:53"]}, {"id": "slot_6", "name": "Belt item 6", "key": ["k:54"]},
	{"id": "slot_7", "name": "Belt item 7", "key": ["k:55"]}, {"id": "slot_8", "name": "Belt item 8", "key": ["k:56"]}, {"id": "slot_9", "name": "Belt item 9", "key": ["k:57"]},
	{"id": "slot_10", "name": "Belt item 10", "key": ["k:48"]},
]
const DEFAULTS := {"one_hand": "off", "aim_mode": "hold", "run_mode": "hold", "breath_mode": "hold", "steady": "normal", "auto_reload": false,
	"aim_help": true, "pad_sens": 1.0, "invert_y": false, "swap_sticks": false, "vibrate": true, "pad_pick": "auto", "binds": {}}
const ONE_HAND := [["off", "Two hands"], ["mouse", "One hand on the mouse"], ["pad_left", "Left hand on a controller"], ["pad_right", "Right hand on a controller"]]
const STEADY := {"normal": 1.0, "steady": 0.45, "rock": 0.1}

var pad := -1                    # the controller in use (-1: none)
var by_pad := false              # the last thing touched was the controller: hints name its buttons
var nav := false                 # menus are being worked with the controller or the arrow keys, not the mouse
var aiming := false              # set by the weapons: some buttons do something else while aiming
var walk := false                # one hand on the mouse: walking on by itself
var edge := true                 # for a trigger or stick event: it has only just gone past the point where it counts
var trigger := false             # "do" fires the gun: picked up by the weapons
var capture := Callable()        # the settings page is waiting for a new button
var active := false              # the hunter is out in the field and answering the controls (set by main)

var _aim_on := false
var _run_on := false
var _breath_on := false
var _look_t := 0.0
var _axis_was := {}
var _do_t := -1.0                # one hand on the mouse: how long the button has been down
var _held_walk := false
var _wait := 0.0

func _ready() -> void:
	process_priority = -100
	for k in DEFAULTS: if not Game.settings.has(k): Game.settings[k] = DEFAULTS[k] if not DEFAULTS[k] is Dictionary else {}
	Input.joy_connection_changed.connect(func(_d, _on): _pick_pad(); pads_changed.emit())
	_pick_pad()

func opt(k: String): return Game.settings.get(k, DEFAULTS[k])
func mode() -> String: return str(opt("one_hand"))
func bind_set() -> String: return mode() if mode() in ["pad_left", "pad_right"] else "pad"
func one_stick() -> bool: return mode() in ["pad_left", "pad_right"]

# ------------------------------------------------------------------ which controller
## Only controllers the game knows the layout of are picked by themselves: a radio-control transmitter or a flight stick that
## happens to be plugged in would otherwise walk the hunter off on its own. Those can still be chosen by hand in Controls.
func pads() -> Array:
	return Input.get_connected_joypads()

func _pick_pad() -> void:
	var pick := str(opt("pad_pick")); var was := pad
	pad = -1
	if pick != "none" and not Game.testing:                     # (the tests plug in a pretend one: use_pad)
		for d in pads():
			if (pick == "auto" and Input.is_joy_known(d)) or Input.get_joy_name(d) == pick: pad = d; break
	if pad < 0 and by_pad: by_pad = false
	if pad != was or not InputMap.has_action("do"): bind()

func use_pad(id: int) -> void: pad = id; bind()          # (the tests plug in a pretend one)

func set_option(k: String, v) -> void:
	Game.settings[k] = v; Game.save_settings()
	stop()
	if k == "pad_pick": _pick_pad()
	if k in ["one_hand", "swap_sticks", "binds", "pad_pick"]: bind()
	hints_changed.emit()

# ------------------------------------------------------------------ binding
func _action(id: String) -> Dictionary:
	for a in ACTIONS: if a.id == id: return a
	return {}

## The buttons an action is on now, for "key" or a controller grip ("pad", "pad_left", "pad_right").
func on(id: String, set_name: String) -> Array:
	var mine = opt("binds").get(set_name + "/" + id)
	return mine if mine is Array else _action(id).get(set_name, [])

func _when(a: Dictionary, set_name: String) -> String:
	return a.get({"pad_left": "left_when", "pad_right": "right_when"}.get(set_name, "when"), a.get("when", "any"))

func bind() -> void:
	var ps := bind_set()
	for a in ACTIONS:
		if InputMap.has_action(a.id): InputMap.action_erase_events(a.id)
		else: InputMap.add_action(a.id)
		InputMap.action_set_deadzone(a.id, 0.15 if a.id.begins_with("move_") or a.id.begins_with("look_") else 0.4)
		for b in on(a.id, "key"):
			if mode() == "mouse" and b == "m:1": continue           # the left button is "do" then
			InputMap.action_add_event(a.id, _event(b))
		if pad >= 0:
			for b in on(a.id, ps): InputMap.action_add_event(a.id, _event(b))
	if mode() == "mouse": InputMap.action_add_event("do", _event("m:1"))
	if pad >= 0 and not one_stick():
		var mv := 0 if not opt("swap_sticks") else 2; var lk := 2 - mv
		for x in [["move_left", mv, "-"], ["move_right", mv, "+"], ["move_forward", mv + 1, "-"], ["move_back", mv + 1, "+"],
				["look_left", lk, "-"], ["look_right", lk, "+"], ["look_up", lk + 1, "-"], ["look_down", lk + 1, "+"]]:
			InputMap.action_add_event(x[0], _event("a:%d%s" % [x[1], x[2]]))
	# menus: the engine's own controls answer any stick that is plugged in; ours answer the chosen controller only
	var side := 2 if ps == "pad_right" else 0
	var ui := {"ui_accept": ["b:0"] if ps != "pad_left" else ["b:9"], "ui_cancel": ["b:1"] if ps != "pad_left" else ["a:4+"], "ui_select": [],
		"ui_up": ["b:11", "a:%d-" % (side + 1)], "ui_down": ["b:12", "a:%d+" % (side + 1)], "ui_left": ["b:13", "a:%d-" % side], "ui_right": ["b:14", "a:%d+" % side]}
	for act in ui:
		for e in InputMap.action_get_events(act):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion: InputMap.action_erase_event(act, e)
		if pad >= 0:
			for b in ui[act]: InputMap.action_add_event(act, _event(b))
	hints_changed.emit()

func _event(b: String) -> InputEvent:
	var n := b.substr(2)
	match b[0]:
		"k": var k := InputEventKey.new(); k.physical_keycode = int(n) as Key; return k
		"m": var m := InputEventMouseButton.new(); m.button_index = int(n) as MouseButton; return m
		"b": var j := InputEventJoypadButton.new(); j.device = pad; j.button_index = int(n) as JoyButton; return j
	var a := InputEventJoypadMotion.new(); a.device = pad; a.axis = int(n.left(-1)) as JoyAxis; a.axis_value = 1.0 if n.ends_with("+") else -1.0
	return a

func _code(e: InputEvent) -> String:
	if e is InputEventKey: return "k:%d" % (e.physical_keycode if e.physical_keycode != 0 else e.keycode)
	if e is InputEventMouseButton: return "m:%d" % e.button_index
	if e is InputEventJoypadButton: return "b:%d" % e.button_index
	if e is InputEventJoypadMotion: return "a:%d%s" % [e.axis, "+" if e.axis_value > 0.0 else "-"]
	return ""

## Puts an action on another button. Whatever was on that button, at a time it would clash, gets the old one.
func rebind(id: String, set_name: String, code: String) -> void:
	var binds: Dictionary = opt("binds"); var a := _action(id); var old: Array = on(id, set_name).duplicate()
	for o in ACTIONS:
		if o.id == id or not on(o.id, set_name).has(code) or o.get("with", "") == id or a.get("with", "") == o.id: continue
		var w1 := _when(a, set_name); var w2 := _when(o, set_name)
		if w1 != "any" and w2 != "any" and w1 != w2: continue
		var rest: Array = on(o.id, set_name).filter(func(b): return b != code)
		if rest.is_empty() and old.size(): rest = [old[0]]
		binds[set_name + "/" + o.id] = rest
	binds[set_name + "/" + id] = [code]
	set_option("binds", binds)

func reset_binds() -> void: set_option("binds", {})

# ------------------------------------------------------------------ what things are called
const KEY_NAMES := {4194319: "Left arrow", 4194321: "Right arrow", 4194320: "Up arrow", 4194322: "Down arrow", 4194325: "Shift", 4194326: "Ctrl", 4194328: "Alt", 4194305: "Esc", 4194306: "Tab", 4194309: "Enter", 32: "Space"}
const MOUSE_NAMES := {1: "Left click", 2: "Right click", 3: "Wheel click", 4: "Wheel up", 5: "Wheel down", 8: "Side button 1", 9: "Side button 2"}
const PAD_NAMES := {
	"xbox": ["A", "B", "X", "Y", "View", "Xbox", "Menu", "Left stick click", "Right stick click", "LB", "RB", "D-pad up", "D-pad down", "D-pad left", "D-pad right", "LT", "RT"],
	"ps": ["Cross", "Circle", "Square", "Triangle", "Create", "PS", "Options", "L3", "R3", "L1", "R1", "D-pad up", "D-pad down", "D-pad left", "D-pad right", "L2", "R2"],
	"switch": ["B", "A", "Y", "X", "Minus", "Home", "Plus", "Left stick click", "Right stick click", "L", "R", "D-pad up", "D-pad down", "D-pad left", "D-pad right", "ZL", "ZR"]}
func pad_style() -> String:
	var n := Input.get_joy_name(pad).to_lower() if pad >= 0 else ""
	for w in ["dualsense", "dualshock", "ps3", "ps4", "ps5", "playstation", "sony"]: if n.contains(w): return "ps"
	for w in ["nintendo", "switch", "joy-con", "pro controller"]: if n.contains(w): return "switch"
	return "xbox"

func code_name(b: String) -> String:
	if b == "": return "-"
	var n := b.substr(2)
	match b[0]:
		"k":
			if KEY_NAMES.has(int(n)): return KEY_NAMES[int(n)]
			return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(int(n) as Key) if DisplayServer.get_name() != "headless" else int(n) as Key)
		"m": return MOUSE_NAMES.get(int(n), "Mouse button %s" % n)
		"b": return PAD_NAMES[pad_style()][int(n)] if int(n) < 15 else "Button %s" % n
	var ax := int(n.left(-1))
	if ax >= 4 and ax <= 5: return PAD_NAMES[pad_style()][11 + ax]
	return ["Left stick ", "Left stick ", "Right stick ", "Right stick "][ax] + (["left", "up", "left", "up"][ax] if n.ends_with("-") else ["right", "down", "right", "down"][ax]) if ax < 4 else "Axis %s" % n

func names(id: String, set_name: String) -> String:
	var out := []
	for b in on(id, set_name): out.append(code_name(b))
	return " or ".join(out) if out.size() else "-"

## The button to show for an action, by what the hunter is using.
func label(id: String) -> String:
	if mode() == "mouse" and not by_pad:
		if id in ["interact", "fire", "do"]: return "Click"
		if id == "aim": return "Right click"
		if id == "quick": return "Wheel click"
		return "Wheel click"
	if by_pad:
		var ps := bind_set()
		if one_stick() and id == "fire": id = "do"
		if one_stick() and on(id, ps).is_empty(): id = "do" if id == "interact" else "quick"
		var b := on(id, ps)
		if b.size(): return code_name(b[0])
	var k := on(id, "key")
	return code_name(k[0]) if k.size() else ("Mouse wheel" if id in ["next_item", "prev_item"] else "-")

## Text with {interact} and the like filled in. Driving and walking have no single button, so they are words here.
func t(s: String) -> String:
	if not s.contains("{"): return s
	s = s.replace("{steer}", ("the stick" if one_stick() else "the left stick") if by_pad else ("a click of the mouse" if mode() == "mouse" else "W, A, S and D")).replace("{brake}", label("run"))
	for a in ACTIONS:
		var k: String = "{" + a.id + "}"; var i := s.find(k)
		while i >= 0:
			var n := label(a.id)
			if n.contains(" ") and not n.begins_with("D-pad") and i > 1 and s[i - 1] != "[" and not s[i - 2] in [".", ":", "\n"]: n = n.left(1).to_lower() + n.substr(1)          # "right click" inside a sentence
			s = s.left(i) + n + s.substr(i + k.length()); i = s.find(k)
	return s

# ------------------------------------------------------------------ every event passes here first
func _input(e: InputEvent) -> void:
	edge = true
	if e is InputEventJoypadMotion:
		if e.device != pad and not capture.is_valid(): return
		var k := "%d%d" % [e.device, e.axis]; var was: float = _axis_was.get(k, 0.0); _axis_was[k] = e.axis_value
		edge = absf(e.axis_value) >= 0.4 and (absf(was) < 0.4 or signf(was) != signf(e.axis_value))
		if absf(e.axis_value) > 0.4: _using(true)
	elif e is InputEventJoypadButton:
		if e.device != pad: return
		if e.pressed: _using(true)
	elif e is InputEventKey and e.pressed:
		_using(false)
		if e.physical_keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]: nav = true
	elif e is InputEventMouseButton and e.pressed: _using(false); nav = false
	elif e is InputEventMouseMotion and e.relative.length() > 3.0: _using(false); nav = false
	if capture.is_valid() and ((e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) and e.pressed or (e is InputEventJoypadMotion and edge)):
		var c := capture; capture = Callable()
		c.call(_code(e), e is InputEventJoypadButton or e is InputEventJoypadMotion); get_viewport().set_input_as_handled()

func _using(p: bool) -> void:
	if p: nav = true
	if p == by_pad: return
	by_pad = p; hints_changed.emit()

func _process(dt: float) -> void:
	# working a menu with the controller: no arrow in the way
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and by_pad: Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif Input.mouse_mode == Input.MOUSE_MODE_HIDDEN and not by_pad: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not active: _wait = 0.12; return
	if _wait > 0.0: _wait -= dt; return             # the press that closed a menu is not also a press out here
	if opt("aim_mode") == "toggle" or mode() != "off":
		if Input.is_action_just_pressed("aim"): _aim_on = not _aim_on
	else: _aim_on = false
	if Input.is_action_just_pressed("run"):
		if opt("breath_mode") == "toggle" and aiming: _breath_on = not _breath_on
		elif by_pad or opt("run_mode") == "toggle" or mode() != "off": _run_on = not _run_on
	if Input.is_action_just_pressed("breath") and opt("breath_mode") == "toggle": _breath_on = not _breath_on
	if not aiming: _breath_on = false
	if move().length() < 0.25 or aiming: _run_on = false
	if _do_t >= 0.0:
		_do_t += dt
		if _do_t > 0.25 and not _held_walk: _held_walk = true; walk = true
		if not Input.is_action_pressed("do") and _held_walk: _do_t = -1.0; _held_walk = false; walk = false

# ------------------------------------------------------------------ asked by the game every frame
## Walking: x to the right, y forward, length 0 to 1 (a stick pushed halfway is a slow, quiet step).
func move() -> Vector2:
	if walk: return Vector2(0, 1)
	var v := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_forward") - Input.get_action_strength("move_back"))
	if one_stick() and pad >= 0 and not aiming:
		var s := _stick(); v += Vector2(0.0, -s.y if absf(s.y) > 0.2 else 0.0)              # sideways on the only stick turns him
	return v.limit_length(1.0)

func _stick() -> Vector2:
	var ax := 2 if mode() == "pad_right" else 0
	return Vector2(Input.get_joy_axis(pad, ax as JoyAxis), Input.get_joy_axis(pad, (ax + 1) as JoyAxis))

## Turning, in radians for this frame: x to the right, y up. From the right stick, the arrow keys, or the only stick.
func look(dt: float, zoom: float, near_animal: bool) -> Vector2:
	var v := Vector2(Input.get_action_strength("look_right") - Input.get_action_strength("look_left"), Input.get_action_strength("look_up") - Input.get_action_strength("look_down"))
	if one_stick() and pad >= 0:
		var s := _stick(); if s.length() < 0.15: s = Vector2.ZERO
		v += Vector2(s.x, -s.y) if aiming else Vector2(s.x if absf(s.x) > 0.25 else 0.0, 0.0)
	var m := minf(v.length(), 1.0)
	if m < 0.01: _look_t = 0.0; return Vector2.ZERO
	_look_t += dt
	var gain := pow(m, 1.9)                                                   # fine near the middle, quick at the rim
	if not by_pad: gain *= clampf(0.12 + _look_t * 1.1, 0.0, 1.0)             # an arrow key is all or nothing: start slowly
	elif m > 0.95 and not aiming: gain *= 1.0 + clampf((_look_t - 0.3) * 1.5, 0.0, 0.5)
	var rate := v.normalized() * gain * Vector2(2.6, 1.7) * float(opt("pad_sens"))
	if aiming: rate *= 0.65 / maxf(zoom, 1.0)
	if near_animal and aiming and bool(opt("aim_help")): rate *= 0.45
	if by_pad and bool(opt("invert_y")): rate.y = -rate.y
	return rate * dt

func aim() -> bool:
	if opt("aim_mode") == "toggle" or mode() != "off": return _aim_on
	return Input.is_action_pressed("aim")
## Lowers the gun when aiming is switched on and off by a press (he starts to run, changes what he holds, opens a menu).
func lower() -> void: _aim_on = false; _breath_on = false
## Everything that runs on by itself stops: a menu opens, the lodge, a harvest.
func stop() -> void: lower(); aiming = false; _run_on = false; walk = false; _do_t = -1.0; _held_walk = false; trigger = false

func running() -> bool:
	return _run_on or (Input.is_action_pressed("run") and not by_pad and opt("run_mode") != "toggle" and mode() == "off")

func breath_pressed() -> bool:
	if opt("breath_mode") == "toggle": return _breath_on
	return Input.is_action_pressed("run") or Input.is_action_pressed("breath")
func breath() -> bool:
	return breath_pressed() or opt("breath_mode") == "auto" or mode() != "off"

func steady() -> float: return STEADY.get(str(opt("steady")), 1.0)
func auto_reload() -> bool: return bool(opt("auto_reload")) or mode() != "off"

## Quad: the triggers are the throttle and reverse on an ordinary grip.
func throttle() -> float:
	if pad < 0 or one_stick(): return 0.0
	return clampf(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0) - clampf(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0)

## One hand on the mouse: a short click does what the screen offers, holding the button walks.
func do_down() -> void: _do_t = 0.0; _held_walk = false
func do_up() -> bool:                 # true: it was a short click
	var short := _do_t >= 0.0 and not _held_walk
	if _held_walk: walk = false
	_do_t = -1.0; _held_walk = false
	return short

func rumble(weak: float, strong: float, secs: float) -> void:
	if pad >= 0 and by_pad and bool(opt("vibrate")): Input.start_joy_vibration(pad, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs)
