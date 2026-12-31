P='project/scripts/'
def sub(f,a,b,n=1):
    s=open(P+f,encoding='utf-8').read()
    assert s.count(a)>=1,(f,a[:70],s.count(a))
    s=s.replace(a,b,n); open(P+f,'w',encoding='utf-8',newline='\n').write(s)
H='hud.gd'
sub(H,'''	photo_head = HBoxContainer.new(); photo_head.add_child(''','''	mount_box = VBoxContainer.new(); mount_box.add_theme_constant_override("separation", 8); trv.add_child(mount_box)
	photo_head = HBoxContainer.new(); photo_head.add_child(''')
sub(H,'''var photo_grid: HFlowContainer''','''var photo_grid: HFlowContainer
var mount_box: VBoxContainer
var hall: TrophyRoom              # he is walking about in the trophy room''')
sub(H,'''	if viewer.visible or quick.visible: return null
	for p in''','''	if viewer.visible or quick.visible or hall != null: return null
	for p in''')
sub(H,'''const PHOTOS_SHOWN := 24''','''## The door to the trophy room and the taxidermist's list.
func _render_mounts() -> void:
	for c in mount_box.get_children(): mount_box.remove_child(c); c.queue_free()
	var up := TrophyRoom.hung(); var offers := TrophyRoom.offers()
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); mount_box.add_child(row)
	var go := Button.new(); go.text = "Walk into the trophy room"; go.add_theme_font_size_override("font_size", 18); go.pressed.connect(visit_hall); row.add_child(go)
	row.add_child(_label("%d of %d places filled" % [up.size(), TrophyRoom.places()], 15, MUTED))
	if offers.is_empty() and up.is_empty():
		mount_box.add_child(_label("Harvest an animal and the taxidermist can mount it for you.", 14, MUTED)); return
	if not offers.is_empty():
		mount_box.add_child(_label("Taxidermist", 20, ACCENT))
		var say := _label("Your best animals that aren't on the wall. Pay once, and you can take a mount down and hang it again for free.", 14, MUTED); say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; mount_box.add_child(say)
		var grid := GridContainer.new(); grid.columns = 2 if Game.settings.get("text_size", "normal") == "normal" else 1; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 6); mount_box.add_child(grid)
		for h in offers:
			var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.add_child(box)
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(1, 1, 1, 0.05); sb.set_content_margin_all(8); sb.set_corner_radius_all(4); box.add_theme_stylebox_override("panel", sb)
			var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10); box.add_child(line)
			var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); line.add_child(v)
			v.add_child(_label("%s, %s" % [h.species, h.sex], 15)); v.add_child(_label("score %s  ·  %s" % [str(h.score), Game.dist(h.distance)], 13, MUTED))
			var paid: bool = int(h.get("mount", 0)) == 2; var cost := TrophyRoom.price(h); var b := Button.new(); b.add_theme_font_size_override("font_size", 14); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.text = "Hang it again" if paid else "Mount it: $%s" % _money(cost); line.add_child(b)
			var room := TrophyRoom.free_places(TrophyRoom.KIND[TrophyRoom.base_of(h)]) > 0
			b.disabled = not room or (not paid and int(Game.profile.cash) < cost)
			if not room: b.text = "No room left"
			b.pressed.connect(func():
				var no := TrophyRoom.hang(h); var told := "" if no != "" else Goals.check()
				show_toast(no if no != "" else "The %s hangs in the trophy room.%s" % [str(h.species), "\\n" + told if told != "" else ""], 6.0)
				_focus_at = b.get_global_rect().get_center(); _render_lodge())
	if not up.is_empty():
		mount_box.add_child(_label("On the wall", 20, ACCENT))
		var flow := HFlowContainer.new(); flow.add_theme_constant_override("h_separation", 8); flow.add_theme_constant_override("v_separation", 6); mount_box.add_child(flow)
		for h in up:
			var b := Button.new(); b.text = "%s %s   (take down)" % [h.species, str(h.score)]; b.add_theme_font_size_override("font_size", 13); flow.add_child(b)
			b.pressed.connect(func(): TrophyRoom.take_down(h); _focus_at = b.get_global_rect().get_center(); _render_lodge())
	mount_box.add_child(HSeparator.new())

signal hall_open(room)
## Into the trophy room. The lodge screen waits behind it.
func visit_hall() -> void:
	if hall != null: return
	var own := get_viewport().gui_get_focus_owner()
	if own != null: own.release_focus()
	hall = TrophyRoom.new(); hall_open.emit(hall)              # main hands it the animals, the fire's sound and the daylight
	hall.left.connect(func(): hall = null; _render_lodge())
	root.add_child(hall)

const PHOTOS_SHOWN := 24''')
sub(H,'''	if lodge_tabs.current_tab == 2: _render_photos()
	var hs''','''	if lodge_tabs.current_tab == 2: _render_mounts(); _render_photos()
	var hs''')
M='main.gd'
sub(M,'''	hud.lodge_closed.connect(''','''	hud.hall_open.connect(func(room):
		if started and animals != null: room.am = animals; room.daylight = world.daylight
		else:
			var hr: int = Time.get_time_dict_from_system().hour; room.daylight = 1.0 if hr > 7 and hr < 18 else 0.0
		if sfx != null: room.crackle = sfx.streams.get("crackle"))
	hud.lodge_closed.connect(''')
sub(M,'''"points": a.points, "years"''','''"points": a.points, "av": a.antler_variant, "years"''')
G='goals.gd'
sub(G,'''	["far", 2, "Long shot",''','''	["wall", 1, "On the wall", "Have the taxidermist mount an animal for the trophy room.", 1],
	["far", 2, "Long shot",''')
sub(G,'''	["lessons", 2, "Safe hunter",''','''	["wall12", 2, "A full wall", "Have 12 animals mounted.", 12],
	["lessons", 2, "Safe hunter",''')
sub(G,'''		"all": return _different(hs, "species")''','''		"wall", "wall12": return TrophyRoom.made()
		"all": return _different(hs, "species")''')
T='trophy_room.gd'
sub(T,'''	elif e.is_action_pressed("set_up"): get_viewport().set_input_as_handled(); put_away()''','''	elif e.is_action_pressed("set_up"): put_away()
	get_viewport().set_input_as_handled()                 # nothing else hears the keys in here''')
A='autotest.gd'
sub(A,'''	if args.has("photos"):''','''	if args.has("hall"):
		await _hall(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("photos"):''')
sub(A,'''## What dies on a cliff slides down it''','''## The trophy room: buying mounts from the taxidermist, walking in, looking, taking down, leaving. profile=<a copy of a
## save> fills it from a real log; without it, one of every kind.
func _hall() -> void:
	var hud = m.hud
	if _arg("profile") != "":
		Game.profile.harvests = JSON.parse_string(FileAccess.get_file_as_string(_arg("profile"))).harvests
	else:
		Game.profile.harvests = []; var i := 0
		for key in AnimalManager.SPECIES:
			for male in [true, false]:
				var sp: Dictionary = AnimalManager.SPECIES[key]; var a = m.animals.put(key, male, m.start_pos + Vector3(30, 0, 30), 0.0, "stand"); i += 1
				Game.profile.harvests.append({"species": sp.name, "sex": a.sex_name, "weight": a.weight_kg, "score": a.trophy_score, "distance": 90.0 + i * 7.0, "pay": 100, "organs": [], "date": 1798241604.0 + i * 86400.0,
					"reserve": Reserve.id, "weapon": "rifle65", "photo": "", "points": a.points, "years": a.years, "av": a.antler_variant})
				m.animals.remove(a)
	Game.profile.cash = 200000; Game.profile.goals = {}; Goals.check()
	var fined: Dictionary = {"species": "Black Bear", "sex": "Sow", "weight": 78.0, "score": 86.0, "distance": 100.0, "pay": -500, "date": 0.0}
	_check(not TrophyRoom.can(fined), "what the warden took can't be mounted")
	m._open_lodge(m.world.structures.points[0]); hud.lodge_tabs.current_tab = 2; await _wait(10); await _shot("h0_list")
	var offers := TrophyRoom.offers(3); var cash: int = int(Game.profile.cash); var cost := TrophyRoom.price(offers[0])
	var buy: Button = null
	for b in hud.mount_box.find_children("*", "Button", true, false): if b.text.begins_with("Mount it"): buy = b; break
	_check(buy != null, "the taxidermist offers %d animals" % offers.size()); buy.pressed.emit(); await _wait(5)
	var goal := 160 if Goals.done("wall") else 0
	_check(TrophyRoom.hung().size() == 1 and int(Game.profile.cash) == cash - cost + goal, "the first one is mounted for $%d (and the goal pays $%d)" % [cost, goal])
	var one: Dictionary = TrophyRoom.hung()[0]; TrophyRoom.take_down(one); cash = int(Game.profile.cash); _check(TrophyRoom.hung().is_empty() and TrophyRoom.hang(one) == "" and int(Game.profile.cash) == cash, "taken down and hung again for free")
	for h in TrophyRoom.offers(9): TrophyRoom.hang(h)
	for k in TrophyRoom.PLACES: _check(TrophyRoom.free_places(k) >= 0, "%s: %d places left of %d" % [k, TrophyRoom.free_places(k), TrophyRoom.PLACES[k].size()])
	var broke := int(Game.profile.cash); Game.profile.cash = 0
	for h in TrophyRoom.offers(1): _check(TrophyRoom.hang(h) != "", "without the money or the room, it stays off the wall"); break
	Game.profile.cash = broke; hud._render_lodge(); await _wait(5); await _shot("h1_list")
	var t0 := Time.get_ticks_msec(); hud.visit_hall(); var room: TrophyRoom = hud.hall
	await _wait_until(func(): return room.ready_to_walk, 30.0); var ms := Time.get_ticks_msec() - t0
	_check(room.ready_to_walk, "the trophy room opens in %.1f s with %d animals" % [ms / 1000.0, TrophyRoom.hung().size()]); await _wait(50)
	for v in [["h2_door", 0.0, 3.1, 0.0, 0.06], ["h3_left", -1.0, -1.6, 0.62, 0.12], ["h4_right", 1.0, -1.6, -0.62, 0.12], ["h5_west", 0.4, -0.1, 1.45, 0.1], ["h6_east", -0.4, -0.1, -1.45, 0.1], ["h7_back", 0.0, -2.6, 3.14, 0.04], ["h8_near", -2.4, -2.9, 0.5, -0.1], ["h9_up", -4.2, -2.6, 0.5, 0.35], ["ha_bear", -2.6, 0.9, 2.5, -0.2], ["hb_top", -3.6, -2.7, 0.15, -0.35]]:
		room.pos = Vector3(v[1], TrophyRoom.EYE, v[2]); room.yaw = v[3]; room.pitch = v[4]; await _wait(6); await _shot(v[0])
	_check(Performance.get_monitor(Performance.TIME_FPS) > 25.0, "it runs at %d fps" % int(Performance.get_monitor(Performance.TIME_FPS)))
	# walking: he can't walk through the walls, the sofa or a bear
	room.yaw = 0.0; room.pitch = 0.0; room.pos = Vector3(0, TrophyRoom.EYE, 3.1)
	Input.action_press("move_forward"); await _wait(160); Input.action_release("move_forward"); _check(room.pos.z > 1.2 and room.pos.z < 1.6, "the sofa is in the way (z %.2f)" % room.pos.z)
	room.pos = Vector3(-1.45, TrophyRoom.EYE, 2.0); Input.action_press("move_forward"); await _wait(220); Input.action_release("move_forward"); _check(room.pos.z > -3.6 and not room._blocked(room.pos.x, room.pos.z), "and so are the chairs or the wall (z %.2f)" % room.pos.z)
	# looking at one, and taking it down
	var th = room.things.filter(func(t): return t.has("node"))[0]; room.pos = Vector3(th.at.x, TrophyRoom.EYE, th.at.z + 2.2); var to: Vector3 = th.at - room.pos
	room.yaw = atan2(-to.x, -to.z); room.pitch = atan2(to.y, Vector2(to.x, to.z).length()); await _wait(5); await _shot("hc_look")
	_check(room.at != null and room._cap.text.contains(str(th.h.species)), "looking at it tells what it is: %s / %s" % [room._cap.text, room._sub.text])
	var up := TrophyRoom.hung().size(); await _key("set_up"); await _wait(4); _check(TrophyRoom.hung().size() == up - 1, "it can be taken down from here")
	await _key("pause"); await _wait(10)
	_check(hud.hall == null and hud.lodge.visible and not get_viewport().disable_3d, "and back to the lodge screen"); await _shot("hd_after")
	hud.close_lodge(); await _wait(5)

func _key(act: String) -> void:
	for e in InputMap.action_get_events(act):
		if e is InputEventKey:
			for down in [true, false]:
				var k := InputEventKey.new(); k.physical_keycode = e.physical_keycode; k.keycode = e.keycode; k.pressed = down; Input.parse_input_event(k); await _wait(2)
			return

## What dies on a cliff slides down it''')
