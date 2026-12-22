extends Node
class_name Lessons
## Hunter safety practice. Two kinds of lesson: questions (Quiz, answered in the menu) and scenes in the field, where a
## real animal stands in real country and the hunter decides: shoot, or don't. Every answer is explained, and a shot shows
## where it went. What is taught follows the state agencies' hunter education material (see CREDITS.md); it is practice for
## that course, not a replacement for it. The words are in LessonBook.

const RESERVE := "cascade"
static func in_field(which: String) -> bool: return LessonBook.SCENES.has(which)
static func title(which: String) -> String:
	for l in LessonBook.LIST: if l.id == which: return l.name
	return which

var m                            # the main scene
var id := ""
var scenes := []
var at := -1
var right := 0
var state := ""                  # "look" (deciding), "flying" (the shot is on its way), "told", "end"
var a = null                     # the animal in question
var here := {}                   # where the scene is: {p, a, dir, mark}
var _extra := []                 # others put out for the scene
var _t := 0.0
var _fired := 0
var _used := []
var _panel: FieldPanel
var _rng := RandomNumberGenerator.new()

func begin(which: String) -> void:
	id = which; scenes = LessonBook.SCENES[id].duplicate()
	_rng.randomize()
	if id == "shoot":                                          # the plain one first, the rest in any order
		var first = scenes.pop_front(); scenes.shuffle(); scenes.push_front(first)
	_panel = FieldPanel.new(); _panel.l = self; m.hud.root.add_child(_panel); m.hud.root.move_child(_panel, m.hud.menu.get_index())
	m.world.time_of_day = 9.5; m.world.weather.stop(); m.world.weather.amount = 0.0; m.world.update_sun(1.0)
	next()

func armed() -> bool: return state == "look"

func next() -> void:
	at += 1
	if at >= scenes.size(): _finish(); return
	_clear()
	here = _place(scenes[at])
	if here.is_empty():
		push_warning("lesson: no place for %s" % scenes[at].id)
		scenes.remove_at(at); at -= 1; next(); return
	_stage(scenes[at])

func _clear() -> void:
	for d in m.animals.deer.duplicate(): m.animals.remove(d)
	for n in _extra: if is_instance_valid(n): n.queue_free()
	_extra.clear(); m.weapons.projectiles.clear(); m.shots = []

func _stage(sc: Dictionary) -> void:
	var gun: String = sc.get("gun", "rifle243")
	if m.weapons.items[0].id != gun: m.weapons.lesson_gun = gun; m.weapons.rebuild()
	m.weapons.select(0); m.weapons.scope_zoom = 6.0; m.weapons.current.mag = m.weapons.current.def.magazine; m.weapons.cooldown = 0.0; m.weapons.reloading = 0.0
	m.hud.set_hotbar(m.weapons.items, m.weapons.index)
	var h := atan2(-here.dir.x, -here.dir.z) + deg_to_rad(sc.turn)
	a = m.animals.put(sc.get("sp", "deer"), not sc.has("doe"), here.a, h, "run" if sc.has("run") else "stand")
	if sc.has("second"):
		var b = m.animals.put("deer", false, _down(here.a + here.dir * 2.6 + Vector3(sin(h), 0, cos(h)) * 0.35), h + 0.25, "stand")
		here.mark = b.global_position + Vector3(0, 1.9, 0)
	if sc.at == "person":
		var rh := RemoteHunter.new(); rh.pname = ""; rh.world = m.world; m.add_child(rh); _extra.append(rh)
		rh.receive(PackedFloat32Array([here.man.x, here.man.y, here.man.z, atan2(-here.dir.x, -here.dir.z) + 1.9, 0.0, 0, 0, 0, 1, 1, 1, 1.68])); rh.tag.modulate.a = 0.0; rh.tag.outline_modulate.a = 0.0          # no name over his head to give him away
	m.player.climb({"kind": "lesson", "pos": here.p, "base": here.p, "room": 0.0, "eye": 1.68, "steady": 0.7, "vis": 0.0, "noise": 0.0, "scent": 0.0})
	var to: Vector3 = here.a + Vector3(0, 0.8, 0) - (here.p + Vector3(0, 1.68, 0))
	m.player.yaw = atan2(-to.x, -to.z) + _rng.randf_range(0.05, 0.1) * (1.0 if _rng.randf() < 0.5 else -1.0)
	m.player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	Controls.stop(); _fired = m.weapons.shots_fired; state = "look"; _t = 0.0
	_panel.ask()

func _down(p: Vector3) -> Vector3: return Vector3(p.x, m.world.ground_y(p.x, p.z), p.z)

func tick(dt: float) -> void:
	_t += dt
	if state == "look" and m.weapons.shots_fired != _fired: state = "flying"; _t = 0.0
	elif state == "flying" and _t > 1.3 and m.weapons.projectiles.is_empty(): _tell(true)

## The buttons mean something else here. True if this event was used up.
func takes(e: InputEvent) -> bool:
	if not m.playing or m.hud.quick.visible: return false
	var yes: bool = e.is_action_pressed("interact") or e.is_action_pressed("quick")
	if state == "look":
		if yes and (not m.weapons.aiming or not Controls.one_stick()): _tell(false); return true
		if e.is_action_pressed("do") and not m.weapons.aiming:
			if Controls.one_stick() and Controls.on("interact", Controls.bind_set()).is_empty(): _tell(false)          # his only button
			return true
		for x in ["device", "set_up", "prone", "chat"]: if e.is_action_pressed(x): return true
		return false
	if e.is_action_pressed("pause") or e is InputEventMouseMotion: return false
	if state in ["told", "end"] and _t > 0.6 and (yes or e.is_action_pressed("fire") or e.is_action_pressed("do") or e.is_action_pressed("ui_accept")):
		_t = 0.0
		if state == "end": m._leave_lesson()
		else: next()
	return true

func _tell(shot: bool) -> void:
	var sc: Dictionary = scenes[at]; var good: bool = sc.get("shoot", false)
	var head := ""; var hit: Array = a.hit_zones if is_instance_valid(a) else []
	var vital := hit.has("Heart") or hit.has("Lungs"); var ok := false
	if good and shot:
		ok = vital
		if vital: head = "Good shot: through the %s." % ("heart" if hit.has("Heart") else "lungs")
		elif hit.is_empty(): head = "Right to shoot, but this one missed."
		elif hit.has("Brain") or hit.has("Spine") or hit.has("Neck"): head = "It dropped, but don't count on that. The head and neck are small and never still: aim for the heart and lungs."
		else: head = "Right to shoot, but not a clean kill: it is hit in the %s." % _where(hit)
	elif good: head = "This was a good shot to take."
	elif shot: head = "Not this one."
	else: ok = true; head = "Right, let it go."
	if ok: right += 1
	state = "told"; _t = 0.0
	if here.has("mark") and not good: _mark(here.mark)
	_panel.tell(ok, head, sc.why, a.get_meta("cards", []) if is_instance_valid(a) else [])
	m.sfx.play("cash" if ok else "dry", -10.0)

static func _where(hit: Array) -> String:
	for z in hit: if z != "Body": return str(z).to_lower()
	return "body, away from the vitals"

## Points at what was wrong with the picture.
func _mark(p: Vector3) -> void:
	var l := Label3D.new(); l.text = "▼"; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; l.pixel_size = 0.0016
	l.font_size = 44; l.outline_size = 12; l.modulate = Color(1.0, 0.35, 0.2); m.add_child(l); l.global_position = p; _extra.append(l)

func _finish() -> void:
	state = "end"; _t = 0.0
	for n in _extra: if is_instance_valid(n): n.queue_free()
	record(id, right, scenes.size())
	_panel.done(right, scenes.size())

static func record(which: String, n: int, of: int) -> void:
	if not Game.profile.has("lessons"): Game.profile.lessons = {}
	var was: Dictionary = Game.profile.lessons.get(which, {})
	if was.is_empty() or float(n) / of >= float(was.right) / float(was.of): Game.profile.lessons[which] = {"right": n, "of": of, "date": Time.get_unix_time_from_system()}
	Game.save_profile()

# ------------------------------------------------------------------ finding the place
## How far behind the animal the line of the shot meets the ground (INF: it doesn't within 700 m).
func _stops(chest: Vector3, line: Vector3) -> float:
	var s := 2.0
	while s < 700.0:
		var q := chest + line * s
		if not m.world.in_bounds(q.x, q.z, 0.0): return INF
		if m.world.height_at(q.x, q.z) > q.y: return s
		s += 2.0 if s < 60.0 else 6.0
	return INF

const SOLID := Obstacles.SHOT | Obstacles.SIGHT | Obstacles.COVER
func _seen(eye: Vector3, to: Vector3) -> bool:
	return not m.world.terrain_blocks_sight(eye, to) and m.world.obs.ray(eye, to, SOLID) < 0.0

## Nothing in front of the animal's body: no boughs near the line, and the line clear above the tall grass until close to it.
func _clear_view(eye: Vector3, body: Vector3, skip := Vector3.INF) -> bool:
	var w = m.world; var flat := Vector2(body.x - eye.x, body.z - eye.z); var n := maxi(3, int(flat.length() / 2.5)); var way := flat.normalized()
	for i in range(1, n):
		var q := eye.lerp(body, float(i) / n)
		if q.distance_to(body) > 5.0 and q.y - w.height_at(q.x, q.z) < 0.8: return false
	for i in range(0, n, 4):
		for t in w.trees_near(eye.lerp(body, float(i) / n)):
			var c: Vector3 = t[1].origin; var to := Vector2(c.x - eye.x, c.z - eye.z)
			if c.distance_to(skip) < 1.5: continue
			var along := to.dot(way); var reach := clampf(4.2 * t[1].basis.get_scale().x, 2.6, 7.0)
			if along > -reach and along < flat.length() + 2.0 and absf(to.cross(way)) < reach: return false
	return true

func _place(sc: Dictionary) -> Dictionary:
	var w = m.world; var kind: String = sc.at; var dist := float(sc.dist) * 0.9144
	var houses: Array = w.structures.points.filter(func(pt): return pt.kind in ["lodge", "camp"]); var house := Vector3.ZERO
	var trunks := []
	if kind == "tree":
		for l in w._trees.values():
			for t in l: if t[0] in [0, 1, 2]: trunks.append(t)
		if trunks.is_empty(): return {}
	for n in (150000 if kind in ["house", "sky"] else 30000):          # there are few places with a clear view of a deer and a cabin
		var level := 0.05 if n < 8000 else (0.09 if n < 16000 else 0.14)               # gentle ground if there is any
		var ang := _rng.randf() * TAU; var dir := Vector3(sin(ang), 0, cos(ang)); var side := Vector3(dir.z, 0, -dir.x)
		var x := _rng.randf_range(-820.0, 820.0); var z := _rng.randf_range(-820.0, 820.0); var trunk := Vector3.INF
		if kind == "house":
			house = houses[_rng.randi() % houses.size()].pos; dist = float(sc.dist) * 0.9144 * _rng.randf_range(0.65, 1.1)
			var far := _rng.randf_range(16.0, 80.0); x = house.x - dir.x * far + side.x * _rng.randf_range(-3.0, 3.0); z = house.z - dir.z * far + side.z * _rng.randf_range(-3.0, 3.0)
		elif kind == "tree":
			var t: Array = trunks[_rng.randi() % trunks.size()]; var f: Array = World.TRUNK_FIT[t[0]]; var r: float = f[2] * t[1].basis.get_scale().x
			if r < 0.27 or r > 0.6: continue
			trunk = t[1] * Vector3(f[0], 0, f[1])
			# he stands broadside just behind it (see _stage: turn 90), his chest behind the trunk
			var fw := Vector3(sin(ang + PI * 1.5), 0, cos(ang + PI * 1.5)); var c := trunk + dir * (r + 0.75) - fw * 0.42; x = c.x; z = c.z
		if not w.in_bounds(x, z, 130.0): continue
		var ap := Vector3(x, w.height_at(x, z), z)
		if ap.y < 1.0 or w.slope_at(x, z) > (level * 0.6 if kind == "flat" else level) or (kind != "tree" and (w.density_at(x, z) > 0.35 or w.tree_near(x, z, 1.7))): continue
		var p := ap - dir * dist
		if not w.in_bounds(p.x, p.z, 50.0): continue
		p.y = w.height_at(p.x, p.z)
		if p.y < 0.7 or w.slope_at(p.x, p.z) > 0.3 or w.tree_near(p.x, p.z, 0.9): continue
		if (kind != "house" and _used.any(func(u): return u.distance_to(p) < 30.0)) or ShootingRange.in_lane(p.x, p.z, 12.0) or ShootingRange.in_lane(x, z, 25.0): continue
		var eye := p + Vector3(0, 1.68, 0); var chest := ap + Vector3(0, 0.85, 0); var line := (chest - eye).normalized()
		if absf(line.y) > 0.24 or w.terrain_blocks_sight(eye, ap + Vector3(0, 0.3, 0)): continue
		if kind != "tree" and not (_seen(eye, chest) and _seen(eye, chest + side * 1.0) and _seen(eye, chest - side * 1.0)): continue
		if not _clear_view(eye, ap + Vector3(0, 0.62, 0), trunk): continue
		var out := {"p": p, "a": ap, "dir": dir}
		var stop := _stops(chest, line)
		match kind:
			"hill":
				var far := 110.0 if dist < 200.0 else 200.0
				if stop > far: continue
				var solid := true                            # ground behind all of it, antlers and rump too: no sky showing
				for o in [side * 1.6, side * -1.6, Vector3.ZERO]:
					var q: Vector3 = ap + Vector3(0, 1.9, 0) + o
					if _stops(q, (q - eye).normalized()) > far * 1.6: solid = false; break
				if not solid: continue
				if sc.has("second") and (w.tree_near(ap.x + dir.x * 2.6, ap.z + dir.z * 2.6, 1.4) or w.slope_at(ap.x + dir.x * 2.6, ap.z + dir.z * 2.6) > 0.12): continue
			"sky":
				if stop < INF or line.y < 0.012 or w.obs.ray(chest, chest + line * 300.0, SOLID) >= 0.0: continue
				var open := true
				for s in [8.0, 16.0, 30.0, 50.0, 80.0, 130.0, 200.0]:
					for o in [-0.06, 0.0, 0.06]:
						var q: Vector3 = chest + (line + side * o).normalized() * s
						if w.density_at(q.x, q.z) > 0.12 and q.y - w.height_at(q.x, q.z) < 32.0: open = false
				if not open: continue
				out.mark = ap + Vector3(0, 2.6, 0)
			"person":
				if stop < 26.0 or stop > 130.0: continue
				var man := ap + dir * stop * 0.9 + side * _rng.randf_range(1.3, 2.2) * (1.0 if _rng.randf() < 0.5 else -1.0); man.y = w.height_at(man.x, man.z)
				if w.tree_near(man.x, man.z, 0.6) or not _seen(eye, man + Vector3(0, 0.7, 0)) or not _seen(eye, man + Vector3(0, 1.6, 0)): continue
				out.man = man; out.mark = man + Vector3(0, 2.3, 0)
			"house":
				var t: float = w.obs.ray(chest, chest + line * 90.0, Obstacles.SHOT)
				if t < 0.0 or stop < t * 90.0 or w.obs.hit_flags & Obstacles.COVER or w.obs.hit_mat != Obstacles.WOOD: continue          # a wall, not a tree in front of it
				var wall: Vector3 = chest + line * t * 90.0
				if Vector2(wall.x - house.x, wall.z - house.z).length() > 12.0: continue
				out.mark = Vector3(wall.x, house.y + 4.5, wall.z)
			"flat":
				if stop > 200.0: continue
				var clear := true
				for s in [-32.0, -24.0, -16.0, -8.0, 8.0, 16.0, 24.0, 32.0]:
					var q: Vector3 = ap + side * s; q.y = w.height_at(q.x, q.z)
					if w.slope_at(q.x, q.z) > 0.1 or w.tree_near(q.x, q.z, 1.6) or q.y < 0.7 or not _seen(eye, q + Vector3(0, 0.9, 0)): clear = false; break
				if not clear: continue
			"tree":
				var c := Vector3(trunk.x, w.height_at(trunk.x, trunk.z) + 0.85, trunk.z)
				if w.terrain_blocks_sight(eye, chest) or w.obs.ray(eye, eye.lerp(c, 0.96), SOLID) >= 0.0: continue
				if not _seen(eye, chest + side * 1.25) or not _seen(eye, chest - side * 1.25) or w.obs.overlaps(ap, 0.3): continue          # only the one trunk: head and rump show
		_used.append(p)
		return out
	return {}

# ------------------------------------------------------------------ on screen, in the field
class FieldPanel extends Control:
	var l: Lessons
	var _top: Label
	var _how: Label
	var _box: PanelContainer
	var _head: Label
	var _why: Label
	var _go: Label
	var _card: Trophy.CardView
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bar := PanelContainer.new(); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		bar.offset_top = 60; bar.grow_horizontal = Control.GROW_DIRECTION_BOTH; add_child(bar)
		var v := VBoxContainer.new(); bar.add_child(v)
		_top = _line(v, 19); _how = _line(v, 15); _how.add_theme_color_override("font_color", HUD.ACCENT)
		_box = PanelContainer.new(); _box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; _box.grow_vertical = Control.GROW_DIRECTION_BEGIN; _box.offset_top = -40; _box.offset_bottom = -40; add_child(_box)
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.07, 0.06, 0.93); sb.border_color = HUD.ACCENT; sb.border_width_top = 4; sb.set_content_margin_all(20); _box.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20); _box.add_child(h)
		var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 10); bv.custom_minimum_size.x = 560; h.add_child(bv)
		_head = _line(bv, 22); _why = _line(bv, 17); _go = _line(bv, 16); _go.add_theme_color_override("font_color", HUD.ACCENT)
		for x in [_head, _why, _go]: x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; x.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; x.custom_minimum_size.x = 560
		_card = Trophy.CardView.new(); _card.custom_minimum_size = Vector2(380, 240); h.add_child(_card)
		Controls.hints_changed.connect(_hints)
	func _process(_dt: float) -> void: visible = not l.m.hud.menu.visible
	func _line(v: Control, sz: int) -> Label:
		var x := Label.new(); x.add_theme_font_size_override("font_size", sz); x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(x); return x
	func ask() -> void:
		var sc: Dictionary = l.scenes[l.at]; var sp: String = AnimalManager.SPECIES[sc.get("sp", "deer")].name
		var gun: String = Catalog.WEAPONS[sc.get("gun", "rifle243")].name
		_top.text = "%s  ·  %d of %d\n" % [Lessons.title(l.id), l.at + 1, l.scenes.size()]
		if l.id == "shoot": _top.text += "Your tag is for one buck. You have a %s, and you are steady." % gun
		else: _top.text += "%s, about %s away. You have a %s." % [sp, Game.dist(sc.dist * 0.9144), gun]
		_box.visible = false; _hints()
	func tell(ok: bool, head: String, why: String, cards: Array) -> void:
		_head.text = head; _head.add_theme_color_override("font_color", Color(0.55, 0.86, 0.45) if ok else Color(1.0, 0.55, 0.4)); _why.text = why
		_card.visible = cards.size() > 0; _box.visible = true; _hints(); _fit()
		if cards.size(): _card.show_cards(cards)
	func done(n: int, of: int) -> void:
		_top.text = Lessons.title(l.id); _card.visible = false; _box.visible = true
		_head.text = "%d of %d right." % [n, of]; _head.add_theme_color_override("font_color", HUD.ACCENT)
		_why.text = ("Every one of them. " if n == of else "") + LessonBook.END[l.id] + " " + LessonBook.NOT_A_COURSE
		_hints(); _fit()
	func _fit() -> void:                       # in the middle, above the belt, whatever is in it
		for i in 2:
			_box.reset_size(); _box.position = Vector2((size.x - _box.size.x) * 0.5, size.y - _box.size.y - 100.0)
			await get_tree().process_frame
	func _hints() -> void:
		var via := "quick" if Controls.mode() == "mouse" and not Controls.by_pad else "interact"
		_how.text = Controls.t("Look it over. Shoot, or press {%s} to let it go." % via)
		_how.visible = l.state == "look"
		_go.text = Controls.t("{interact}:  " + ("back to the menu" if l.state == "end" else ("see how you did" if l.at + 1 >= l.scenes.size() else "next")))

# ------------------------------------------------------------------ questions
class Quiz extends PanelContainer:
	signal closed
	var id := ""
	var at := 0
	var right := 0
	var _title: Label
	var _q: Label
	var _why: Label
	var _btns: VBoxContainer
	var _next: Button
	func start(which: String) -> void:
		id = which; at = 0; right = 0; visible = true; _ask()
	func _ready() -> void:
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.07, 0.09, 0.08, 0.98); sb.border_color = HUD.ACCENT; sb.border_width_top = 4; sb.set_content_margin_all(26); add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); v.custom_minimum_size.x = 720; add_child(v)
		_title = _text(v, 15, HUD.ACCENT); _q = _text(v, 24, Color.WHITE)
		_btns = VBoxContainer.new(); _btns.add_theme_constant_override("separation", 8); v.add_child(_btns)
		_why = _text(v, 17, Color(0.86, 0.9, 0.86))
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h)
		_next = Button.new(); _next.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(_next)
		_next.pressed.connect(func():
			at += 1
			if at > LessonBook.QUESTIONS[id].size(): close()
			else: _ask())
		var quit := Button.new(); quit.text = "Leave"; h.add_child(quit); quit.pressed.connect(close)
		visible = false
	func close() -> void: visible = false; closed.emit()
	func _text(v: Control, sz: int, c: Color) -> Label:
		var l := Label.new(); l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 720; v.add_child(l); return l
	func _ask() -> void:
		for c in _btns.get_children(): _btns.remove_child(c); c.queue_free()
		var qs: Array = LessonBook.QUESTIONS[id]
		_next.visible = false; _why.text = ""
		if at >= qs.size():
			Lessons.record(id, right, qs.size())
			_title.text = Lessons.title(id); _q.text = "%d of %d right." % [right, qs.size()]
			_why.text = LessonBook.NOT_A_COURSE; _next.text = "Done"; _next.visible = true
			_fit(); return
		var q: Array = qs[at]
		_title.text = "%s  ·  %d of %d" % [Lessons.title(id), at + 1, qs.size()]; _q.text = q[0]
		var order := [0, 1, 2]; order.shuffle()
		for i in order:
			var b := Button.new(); b.text = q[1][i]; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.set_meta("i", i); _btns.add_child(b)
			b.pressed.connect(_answer.bind(b))
		_fit()
	func _answer(b: Button) -> void:
		if _next.visible: return
		var ok: bool = b.get_meta("i") == 0
		if ok: right += 1
		for c in _btns.get_children():
			c.disabled = true
			var tint := Color(0.2, 0.42, 0.2) if c.get_meta("i") == 0 else (Color(0.5, 0.18, 0.12) if c == b else Color(0, 0, 0, 0))
			if tint.a > 0.0:
				var sb := StyleBoxFlat.new(); sb.bg_color = tint; sb.set_content_margin_all(12); c.add_theme_stylebox_override("disabled", sb); c.add_theme_color_override("font_disabled_color", Color.WHITE)
		_why.text = ("Right. " if ok else "No. ") + LessonBook.QUESTIONS[id][at][2]
		_next.text = "Next" if at + 1 < LessonBook.QUESTIONS[id].size() else "See how you did"; _next.visible = true; _fit()
	func _fit() -> void:
		reset_size()
		await get_tree().process_frame
		reset_size(); position = (get_parent_area_size() - size) * 0.5
