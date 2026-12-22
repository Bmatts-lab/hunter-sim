extends Control
class_name QuickMenu
## A ring of things to do, for hands that can't reach every button: open it, point the mouse or a stick at one, and click
## (or let go of the button, if it was held). The hunt goes on behind it.

signal closed

const R := 190.0                 # how far out the choices sit
const GO := 46.0                 # how far the pointer must move before it counts as pointing at something

var items := []                  # [text, what to do]
var at := -1                     # the one pointed at
var _p := Vector2.ZERO           # where the pointer is, from the middle
var _held := 0.0                 # how long the button that opened it has been down; -1 once it was let go

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false

func open(list: Array) -> void:
	items = list; at = -1; _p = Vector2.ZERO; _held = 0.0; visible = true; queue_redraw()

func close() -> void:
	if visible: visible = false; closed.emit()

func choose() -> void:
	var pick: Callable = items[at][1] if at >= 0 and at < items.size() else Callable()
	close()
	if pick.is_valid(): pick.call()

func point(v: Vector2) -> void:
	_p = v.limit_length(R)
	var was := at
	at = -1 if _p.length() < GO else posmod(roundi((_p.angle() + PI * 0.5) / (TAU / items.size())), items.size())
	if at != was: queue_redraw()

func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseMotion: point(_p + e.relative); get_viewport().set_input_as_handled(); return
	if e is InputEventJoypadMotion and not Controls.edge: return
	if not (e is InputEventMouseButton or e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion): return
	var arrow := Vector2(int(e.is_action_pressed("look_right")) - int(e.is_action_pressed("look_left")), int(e.is_action_pressed("look_down")) - int(e.is_action_pressed("look_up")))
	if e is InputEventKey and arrow != Vector2.ZERO: point(Vector2.from_angle(((0 if at < 0 else at) + (0 if at < 0 else int(signf(arrow.x + arrow.y)))) * TAU / items.size() - PI * 0.5) * R)
	elif e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT): close()
	elif e.is_action_pressed("quick") or e.is_action_pressed("ui_accept") or e.is_action_pressed("fire") or e.is_action_pressed("do") or e.is_action_pressed("interact"): choose()
	elif not e.is_action_released("quick"): return
	get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if not visible: return
	if Controls.pad >= 0 and Controls.by_pad:
		var v := Vector2.ZERO
		for ax in ([0] if Controls.mode() == "pad_left" else ([2] if Controls.mode() == "pad_right" else [0, 2])):
			var s := Vector2(Input.get_joy_axis(Controls.pad, ax as JoyAxis), Input.get_joy_axis(Controls.pad, (ax + 1) as JoyAxis))
			if s.length() > v.length(): v = s
		if v.length() > 0.5: point(v * R)                          # it stays where it was pointed when the stick goes back
	if _held >= 0.0:
		_held += dt
		if not Input.is_action_pressed("quick"):
			var long := _held > 0.3; _held = -1.0
			if long and at >= 0: choose()                          # held, pointed, let go

func _draw() -> void:
	var c := size * 0.5; var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))
	for i in items.size():
		var p := c + Vector2.from_angle(i * TAU / items.size() - PI * 0.5) * R * Vector2(1.35, 1.0)
		var text: String = items[i][0]; var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var r := Rect2(p - Vector2(w * 0.5 + 16, 22), Vector2(w + 32, 44))
		draw_rect(r, Color(0.06, 0.08, 0.07, 0.9)); draw_rect(r, HUD.ACCENT if i == at else Color(1, 1, 1, 0.18), false, 3.0 if i == at else 1.0)
		draw_string(font, Vector2(p.x - w * 0.5, p.y + 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE if i == at else Color(0.82, 0.86, 0.82))
	var tip: String = items[at][0] if at >= 0 else Controls.t("Point, then {fire}" if not Controls.by_pad else "Point with the stick")
	var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, c + Vector2(-tw * 0.5, 5), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, HUD.ACCENT if at >= 0 else Color(0.8, 0.84, 0.8))
