extends ColorRect
class_name CamView
## Looks through a trail camera's pictures, one at a time, with the hours at which animals pass it.

signal closed

var pics := []
var at := 0
var _pic: TextureRect
var _title: Label
var _cap: Label
var _count: Label
var _older: Button
var _newer: Button
var _shut: Button
var _hours: Hours
var _wait: Label

func _ready() -> void:
	color = Color(0.02, 0.03, 0.025, 0.97); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); visible = false; z_index = 4
	var pad := MarginContainer.new(); pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(pad)
	for s in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + s, 16)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); pad.add_child(v)
	var top := HBoxContainer.new(); v.add_child(top)
	_title = _label(22, HUD.ACCENT); _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _title.clip_text = true; top.add_child(_title)
	_count = _label(16, HUD.MUTED); top.add_child(_count)
	_pic = TextureRect.new(); _pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; _pic.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(_pic)
	_cap = _label(18, Color.WHITE); _cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _cap.clip_text = true; v.add_child(_cap)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); v.add_child(row)
	_hours = Hours.new(); _hours.custom_minimum_size = Vector2(430, 64); _hours.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(_hours)
	_older = _button(row, "Older", func(): turn(-1)); _newer = _button(row, "Newer", func(): turn(1)); _shut = _button(row, "Close", close)
	_wait = _label(24, Color.WHITE); _wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _wait.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_wait)

func _label(px: int, c: Color) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", px); l.add_theme_color_override("font_color", c); return l
func _button(row: Control, text: String, f: Callable) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(110, 44); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.pressed.connect(f); row.add_child(b); return b

## Covers the screen while the card is read.
func reading(done: int, of: int) -> void:
	visible = true; move_to_front(); get_child(0).visible = false; color.a = 1.0
	_wait.text = "Reading the card…\n%d of %d" % [mini(done + 1, of), of]

func open(title: String, list: Array) -> void:
	pics = list; visible = true; move_to_front(); get_child(0).visible = true; color.a = 0.97; _wait.text = ""
	_title.text = title; _hours.pics = pics; _hours.queue_redraw(); at = pics.size() - 1; _show()

func turn(by: int) -> void: at = clampi(at + by, 0, pics.size() - 1); _show()

func _show() -> void:
	_older.disabled = at <= 0; _newer.disabled = at >= pics.size() - 1
	if pics.is_empty(): _pic.texture = null; _cap.text = ""; _count.text = ""; return
	var p: Dictionary = pics[at]; var img := Game.load_photo(str(p.photo))
	_pic.texture = ImageTexture.create_from_image(img) if img != null else null
	_cap.text = "%s   ·   %s   ·   %s" % [p.what, TrailCams.clock_text(float(p.hr)), Game.temp(float(p.c))] + ("" if img != null else "   ·   (the picture file is gone)")
	_count.text = "%d of %d" % [at + 1, pics.size()]; _hours.mark = int(float(p.hr)); _hours.queue_redraw()

func close() -> void:
	if not visible: return
	visible = false; _pic.texture = null; closed.emit()

## Left and right turn the pictures; true if the key was used.
func takes(e: InputEvent) -> bool:
	if not visible: return false
	if e.is_action_pressed("pause"): close(); return true
	return false

## How many pictures each hour of the day has.
class Hours extends Control:
	var pics := []
	var mark := -1
	func _draw() -> void:
		var n := PackedInt32Array(); n.resize(24); var most := 1
		for p in pics: var h := clampi(int(float(p.hr)), 0, 23); n[h] += 1; most = maxi(most, n[h])
		var font := get_theme_default_font(); var w := minf(size.x, 620.0) / 24.0; var base := size.y - 18.0; var tall := base - 16.0
		draw_string(font, Vector2(0, 11), "When they pass", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HUD.MUTED)
		draw_line(Vector2(0, base), Vector2(w * 24.0, base), Color(1, 1, 1, 0.25), 1.0)
		for h in 24:
			if n[h] > 0: draw_rect(Rect2(h * w + 1.5, base - tall * n[h] / most, w - 3.0, tall * n[h] / most), HUD.ACCENT if h == mark else Color(0.55, 0.72, 0.5))
			if h % 6 == 0: draw_string(font, Vector2(h * w, size.y - 3), ["midnight", "6 AM", "noon", "6 PM"][h / 6], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HUD.MUTED)
