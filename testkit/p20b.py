import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
a = F('animals.gd')
a.rep('''		_play(n, 0.25)
		var ns: float''', '''		if posed == "stand": n = "Stand_Breathing_01"                  # head up, looking on
		_play(n, 0.25)
		var ns: float''')
a.rep('''func drop_blood(pos: Vector3,''', '''## Blood is red, or blue for hunters who can't tell red from green (Settings: Colors).
func color_blood() -> void:
	if blood_tex == null: return
	var img := _make_blood_texture().get_image()
	if str(Game.settings.get("colors", "normal")) == "safe":
		if img.is_compressed(): img.decompress()
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y); var v := maxf(c.r, maxf(c.g, c.b))
				img.set_pixel(x, y, Color(v * 0.1, minf(1.0, v * 1.1), minf(1.0, v * 2.4), c.a))
	blood_tex.set_image(img)

func drop_blood(pos: Vector3,''')
a.rep('''	blood_tex = _make_blood_texture()
''', '''	blood_tex = _make_blood_texture(); color_blood()
''')
a.save()

c = F('controls.gd')
c.rep('''.replace("{steer}", ("the stick" if one_stick() else "the left stick") if by_pad else "W, A, S and D")''', '''.replace("{steer}", ("the stick" if one_stick() else "the left stick") if by_pad else ("a click of the mouse" if mode() == "mouse" else "W, A, S and D"))''')
c.save()

g = F('game.gd')
g.rep('''var pending_join := ""''', '''var guide := false              # start the next hunt with the guide (Guide)
var pending_join := ""''')
g.rep('''## Full screen, from Settings,''', '''## Text size, from Settings: everything drawn flat on the screen grows, as far as the menus still fit the window.
const TEXT_SIZES := {"normal": 1.0, "large": 1.25, "huge": 1.5}
func text_scale() -> float:
	return clampf(minf(float(TEXT_SIZES.get(str(settings.get("text_size", "normal")), 1.0)), get_window().size.y / 700.0), 1.0, 1.5)
func apply_text_size() -> void:
	if not is_equal_approx(get_window().content_scale_factor, text_scale()): get_window().content_scale_factor = text_scale()

## Full screen, from Settings,''')
g.rep('''	apply_vsync()
	apply_render_scale.call_deferred()
''', '''	apply_vsync()
	get_window().size_changed.connect(apply_text_size, CONNECT_DEFERRED); apply_text_size.call_deferred()
	apply_render_scale.call_deferred()
''')
g.save()

h = F('hud.gd')
h.rep('''	opts.add_child(_row("Full screen" if Game.on_mac() else "Full screen (F11)", fs))
''', '''	opts.add_child(_row("Full screen" if Game.on_mac() else "Full screen (F11)", fs))
	var ts := OptionButton.new(); var tkeys: Array = Game.TEXT_SIZES.keys()
	for o in ["Normal", "Large", "Extra large"]: ts.add_item(o)
	ts.selected = maxi(0, tkeys.find(str(Game.settings.get("text_size", "normal"))))
	ts.item_selected.connect(func(i): Game.settings.text_size = tkeys[i]; Game.save_settings(); Game.apply_text_size())
	opts.add_child(_row("Text size (as big as the window has room for)", ts))
	var co := OptionButton.new(); co.add_item("Normal"); co.add_item("Easy to tell apart")
	co.selected = 1 if str(Game.settings.get("colors", "normal")) == "safe" else 0
	co.item_selected.connect(func(i): Game.settings.colors = ["normal", "safe"][i]; Game.save_settings(); settings_changed.emit())
	opts.add_child(_row("Colors (for color blindness: blood is blue instead of red)", co))
''')
# prompts and messages on a dark strip, so they can be read against the sky and the grass
h.rep('''func set_hotbar(items: Array, index: int) -> void:
''', '''func _backed(l: Label) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.03, 0.05, 0.04, 0.55); sb.set_corner_radius_all(5); sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 6; sb.content_margin_bottom = 7
	l.add_theme_stylebox_override("normal", sb)

func set_hotbar(items: Array, index: int) -> void:
''')
h.rep('''	toast.offset_left = -520; toast.offset_right = 520                  # long ones wrap instead of running off a small screen
''', '''	_backed(prompt); _backed(toast); _backed(status_lbl)
''')
h.rep('''	toast.text = Controls.t(msg); toast.modulate.a = 1.0; toast_t = secs
''', '''	toast.text = Controls.t(msg); toast.modulate.a = 1.0 if msg != "" else 0.0; toast_t = secs
	# as wide as it needs to be; long ones wrap instead of running off a small screen
	var w := minf(1040.0, minf(root.size.x - 40.0, toast.get_theme_font("font").get_multiline_string_size(toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34.0))
	toast.offset_left = -w * 0.5; toast.offset_right = w * 0.5; toast.reset_size()
''')
h.rep('''	status_lbl.text = state.get("status", "")
''', '''	status_lbl.text = state.get("status", ""); status_lbl.visible = status_lbl.text != ""
''')
h.save()
b = F('lesson_book.gd')
b.rep('''const LIST := [
''', '''const LIST := [
	{"id": "guide", "name": "Your first hunt", "what": "a guide walks you through it"},
''')
b.save()

m = F('main.gd')
m.rep('''func _on_settings() -> void:
''', '''func _on_settings() -> void:
	if animals: animals.color_blood()
''')
m.rep('''		if Game.lesson != "": lesson = Lessons.new()''', '''		elif Game.lesson == "" and (Game.guide or (not Game.testing and not net.active and not _host_after_build and not Game.peaceful and Game.profile.harvests.is_empty() and not Game.profile.get("guided", false))): _begin_guide()
		if Game.lesson != "": lesson = Lessons.new()''')
m.rep('''		if lesson != null: lesson.tick(dt)
''', '''		if lesson != null: lesson.tick(dt)
		if guide != null: guide.update(dt)
''')
m.rep('''	player.calm = 0.55 if Game.peaceful else 1.0
''', '''	player.calm = 0.55 if Game.peaceful else (0.7 if guide != null else 1.0)
''')
m.rep('''func _start_lesson(id: String) -> void:
''', '''var guide: Guide = null

## The guided first hunt: starts by itself for a hunter who has never harvested anything, and any time from the lessons page.
func _begin_guide() -> void:
	Game.guide = false; Game.peaceful = false
	if guide != null: guide.queue_free()
	guide = Guide.new(); guide.m = self; hud.hud.add_child(guide); _apply_gear()

func _start_lesson(id: String) -> void:
	if id == "guide":
		if net.active: hud.show_toast("Leave the multiplayer hunt first (Multiplayer > Leave).", 5.0); return
		if not Reserve.DEFS[hud.picked_reserve].species.keys().any(func(k): return AnimalManager.SPECIES[k].base == "deer"): hud.picked_reserve = "cascade"
		Game.peaceful = false
		if started and hud.picked_reserve == Reserve.id: _begin_guide(); _resume()
		else: Game.guide = true; _travel(hud.picked_reserve)
		return
''')
m.rep('''	l.append(["Map", _toggle_device]); l.append(["Menu", _pause])
''', '''	if guide != null: l.append(["Leave the guide", func(): guide.finish()])
	l.append(["Map", _toggle_device]); l.append(["Menu", _pause])
''')
m.save()
t = F('autotest.gd')
t.rep('find_children("*", "Button", true, false)[1] as Button).pressed.emit()', 'find_children("*", "Button", true, false)[2] as Button).pressed.emit()')
t.rep('''	if args.has("bucks"):
''', '''	if args.has("guide"):
		await _guided(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("bucks"):
''')
t.rep('m.hud.visible = false; m.weapons.visible = false\n	p.spawn(at + Vector3(0, 0, 9.5))', 'm.hud.visible = false; p.camera.cull_mask &= ~2\n	p.spawn(at + Vector3(0, 0, 9.5))')
t.rep('	m.hud.visible = true; m.weapons.visible = true\n	# --- shooting one costs money', '	m.hud.visible = true; p.camera.cull_mask |= 2\n	# --- shooting one costs money')
t.add('''
## The guided first hunt from start to finish, then the text sizes and the other colors.
func _guided() -> void:
	var p: Hunter = m.player; var ws: WeaponSystem = m.weapons; var hud: HUD = m.hud; var told := {}
	m._start_lesson("guide"); await _wait(10); var g: Guide = m.guide
	_check(g != null and g.step == 0 and p.calm < 1.0, "the guide starts: " + g._lbl.text); await _shot("b0_guide")
	for a in m.animals.deer: a.sense_t = 1e9
	Input.action_press("move_forward"); await _wait_secs(6.0); Input.action_release("move_forward"); await _wait(5)
	_check(g.step >= 1 and g.deer != null and m.waypoint != null, "a few steps, and it points to a herd %s away" % Game.dist(g._gap())); await _shot("b0_guide_wind")
	var up := (Vector3(m.waypoint.x, 0, m.waypoint.z) - g.deer.global_position); up.y = 0.0
	_check(up.normalized().dot(Vector3(m.wind.dir.x, 0, m.wind.dir.z).normalized()) > 0.5, "the mark is downwind of them")
	g._t = 10.0; p.spawn(Vector3(m.waypoint.x, 0, m.waypoint.z)); await _wait(20); _check(g.step == 3, "at the mark: go quietly (%d)" % g.step)
	# a deer to look at and shoot, side on
	var d = g.deer; var at := Vector3.ZERO; var from := Vector3.ZERO
	for i in 400:
		at = m.world.find_spawn(p.global_position.x, p.global_position.z, 160.0, true, 4.0); from = at + Vector3(45, 0, 0); from.y = m.world.height_at(from.x, from.z)
		if from.y > 0.8 and _lane_clear(m.world, from + Vector3(0, 1.6, 0), at + Vector3(0, 0.7, 0)): break
	d.global_position = at; d.home = at; d.goal = null; d.heading = 0.0; d.posed = "stand"; d.set_state("alert", 1e9); d.threat = at + Vector3(0, 0, 40); d.set_far(false)
	p.spawn(from); await _press("binos"); _look(at + Vector3(0, 0.9, 0)); Input.action_press("aim"); await _wait(60); _check(g.step >= 4, "binoculars up (%d)" % g.step); await _wait_secs(3.0); _check(g.step == 5, "it has seen the deer: %s" % g._lbl.text.left(60)); await _shot("b0_guide_binos"); Input.action_release("aim")
	await _press("binos"); await _wait(30); Input.action_press("aim"); await _wait(50); var lungs: Vector3
	for z in d.zones(): if z.name == "Lungs": lungs = z.a
	_look(lungs); await _wait(2); _look(lungs); p.yaw -= ws.sway.x; p.pitch -= ws.sway.y; Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(30); Input.action_release("aim")
	_check(d.hit_pos != null and g.step == 6, "hit, and on to the follow-up (%d)" % g.step); await _shot("b0_guide_hit")
	for i in 90:
		if d.dead: break
		await _wait(30)
	if not d.dead: d.die(false)
	p.spawn(d.global_position + Vector3(1.5, 0, 0)); await _wait(60); _check(g.step == 7, "found: harvest it (%d)" % g.step); await _press("interact"); await _wait(60); hud.harvest_panel.visible = false; hud.harvest_closed.emit(); await _wait(10)
	_check(g.step == 8, "done: " + g._lbl.text.left(60)); await _shot("b0_guide_done"); g._t = 17.0; await _wait(5); _check(m.guide == null and Game.profile.guided and p.calm == 1.0, "and it leaves him to it")
	# --- bigger text: everything still fits
	for s in ["large", "huge"]:
		Game.settings.text_size = s; Game.apply_text_size(); await _wait(10); hud.show_toast("Spooked: it caught your scent on the wind. Approach with the wind in your face, stay low, use cover, and move while its head is down.", 9.0)
		await _wait(10); await _shot("b1_text_%s_hud" % s); var win := get_viewport().get_visible_rect()
		m._pause(); await _wait(8); await _shot("b1_text_%s_menu" % s)
		for q in hud.menu_main.find_children("*", "Button", true, false): if q.is_visible_in_tree() and not win.encloses(q.get_global_rect()): _check(false, "%s text: %s is off the screen" % [s, q.text])
		for page in [hud.menu_settings, hud.menu_controls, hud.menu_reset, hud.menu_mp, hud.menu_lessons]:
			if page == hud.menu_lessons: hud._render_lessons()
			hud.open_page(page); await _wait(8); var bk: Button = page.get_child(-1); _check(win.encloses(bk.get_global_rect()), "%s text: Back is on the screen (%s)" % [s, page.get_child(0).get_class()])
		m._resume(); m._open_lodge(m.world.structures.points[0]); await _wait(8); _check(win.encloses(hud.lodge.get_global_rect()), "%s text: the lodge fits" % s); hud.close_lodge()
		m._toggle_device(); await _wait(8); _check(win.encloses(hud.device.get_global_rect()), "%s text: the map fits" % s); m._toggle_device()
		hud.quiz.start("handling"); await _wait(8); _check(win.encloses(hud.quiz.get_global_rect()), "%s text: the questions fit" % s); hud.quiz.close(); m._resume()
	Game.settings.text_size = "normal"; Game.apply_text_size()
	# --- blood that isn't red
	Game.settings.colors = "safe"; m._on_settings(); var img: Image = m.animals.blood_tex.get_image(); var sum := Color(0, 0, 0, 0)
	for y in img.get_height(): for x in img.get_width(): sum += img.get_pixel(x, y)
	_check(sum.b > sum.r * 2.0, "blood is blue when red is hard to see (%.0f against %.0f)" % [sum.b, sum.r]); p.spawn(m.world.find_spawn(p.global_position.x, p.global_position.z, 40.0, true, 3.0))
	for i in 9: m.animals.drop_blood(p.global_position - Vector3(sin(p.yaw), 0, cos(p.yaw)) * (1.5 + i * 0.4), 0.06)
	p.pitch = -0.6; await _wait(20); await _shot("b2_blood_safe"); Game.settings.colors = "normal"; m._on_settings()
''')
t.save()
