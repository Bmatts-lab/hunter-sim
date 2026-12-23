from pl import F
# ================================================================ main
f = F('main.gd')
f.rep('''var near_hide = null
''', '''var near_hide = null
var cams: TrailCams         # the hunter's trail cameras
var near_cam = null
var signs: BuckSign         # rubs and scrapes
var sign_near := -1
var reading := false        # a trail camera's card is being read: the clock and the sun are elsewhere for a moment
var _season := ""
''')
f.rep('''func _on_settings() -> void:
''', '''func _on_settings() -> void:
	if started and _season != Season.id(): new_season()
''')
f.rep('''func _on_start() -> void:
''', '''## The season was changed on the menu, or a joined player hears the host's.
func new_season() -> void:
	_season = Season.id()
	if world == null or animals == null: return
	world.weather.new_season()
	if not animals.puppets:
		animals.new_season()
		if signs != null: signs.renew()
	if started: hud.show_toast(Season.def().about, 8.0)

func _on_start() -> void:
''')
f.rep('''	elif not animals.puppets and not animals.load_world(Game.load_world(Reserve.id)): animals.populate(player.global_position)
''', '''	elif not animals.puppets:
		saved = Game.load_world(Reserve.id)
		if not animals.load_world(saved): saved = {}; animals.populate(player.global_position)
''')
f.rep('''	if Game.lesson != "": pass                          # a lesson''', '''	var saved := {}
	if Game.lesson != "": pass                          # a lesson''')
f.rep('''	stands._clear_grass()
	weapons = WeaponSystem.new()
''', '''	stands._clear_grass()
	_season = Season.id()
	if Game.lesson == "":
		signs = BuckSign.new(); add_child(signs); signs.setup(world, animals, tr, stands, saved); animals.signs = signs
		animals.new_season()
		cams = TrailCams.new(); add_child(cams); cams.setup(self, world)
	weapons = WeaponSystem.new()
''')
f.rep('''func _save_world(now := false) -> void:
''', '''func _save_world(now := false) -> void:
	if started and cams != null and not reading:
		cams.store()
		if cams.dirty: cams.dirty = false; Game.save_profile()
''')
f.rep('''	dt = minf(dt, 0.05)
	Controls.active = playing''', '''	dt = minf(dt, 0.05)
	if reading: net.tick(dt); return
	Controls.active = playing''')
f.rep('''		if lesson != null: lesson.tick(dt)
		if guide != null: guide.update(dt)
''', '''		if cams != null: cams.update(dt)
		if signs != null: signs.update(dt, player.global_position)
		animals.tracks.set_snow(world.weather.cover)
		if lesson != null: lesson.tick(dt)
		if guide != null: guide.update(dt)
''')
f.rep('''near_hide = stands.near(player.global_position)
			if near_hide == null''', '''near_hide = stands.near(player.global_position); near_cam = cams.near(player.global_position)
			if near_hide == null''')
f.rep('''		elif near_point != null:
			if near_point.kind != "range"''', '''		elif near_cam != null:
			_offer("Check trail camera %s" % near_cam.slot + ("  (%d new)" % near_cam.log.size() if near_cam.log.size() else "")); also = "      [{set_up}]  Take it down"
		elif near_point != null:
			if near_point.kind != "range"''')
f.rep('''blood_near = animals.tracks.nearest_blood(player.global_position, 4.0)
''', '''blood_near = animals.tracks.nearest_blood(player.global_position, 4.0); sign_near = signs.nearest(player.global_position)
''')
f.rep('''			elif track_near >= 0: _offer("Read tracks", "interact", true)
''', '''			elif sign_near >= 0: _offer("Look at the %s" % signs.marks[sign_near].k, "interact", true)
			elif track_near >= 0: _offer("Read tracks", "interact", true)
''')
f.rep('''	if atvs.is_empty() and stands.sets.is_empty(): return''', '''	if atvs.is_empty() and stands.sets.is_empty() and (cams == null or cams.cams.is_empty()): return''')
f.rep('''	for a in atvs:
		if a.rider == null: out.append(''', '''	if cams != null: for c in cams.cams: out.append({"kind": "cam", "name": "Camera %s" % c.slot, "pos": c.pos, "radius": 1.7})
	for a in atvs:
		if a.rider == null: out.append(''')
f.rep('"gobble": 450.0, "yip"', '"gobble": 450.0, "grunt": 130.0, "yip"')
f.rep('"gobble": "Turkey gobble", "yip"', '"gobble": "Turkey gobble", "grunt": "Buck grunting", "yip"')
# setting up
f.rep('''func _set_up() -> void:
	if player.riding != null or player.perch != null: return
	var p := player.global_position
	var by = stands.near(p)
''', '''func _set_up(only := "") -> void:
	if player.riding != null or player.perch != null or cams == null: return
	var p := player.global_position
	var cam = cams.near(p)
	if cam != null and only == "": _take_cam(cam); return
	var by = stands.near(p) if only == "" else null
''')
f.rep('''	if not Game.owns("blind") and not Game.owns("treestand"):
		hud.show_toast("You have nothing to set up. The outfitter sells a ground blind and a tree stand.", 4.0); return
	var has_stand: bool = Game.owns("treestand") and not stands.sets.has(Stands.key(0, "stand"))
	var has_blind: bool = Game.owns("blind") and not stands.sets.has(Stands.key(0, "blind"))
	var tree = stands.tree_spot(p) if has_stand else null
''', '''	if not Game.owns("blind") and not Game.owns("treestand") and not Game.owns("trailcam"):
		hud.show_toast("You have nothing to set up. The outfitter sells a ground blind, a tree stand and trail cameras.", 4.0); return
	var has_stand: bool = Game.owns("treestand") and not stands.sets.has(Stands.key(0, "stand")) and only != "blind"
	var has_blind: bool = Game.owns("blind") and not stands.sets.has(Stands.key(0, "blind")) and only != "stand"
	var tree = stands.tree_spot(p) if has_stand else null
	var left: int = TrailCams.MOST - cams.cams.size() if Game.owns("trailcam") else 0
	if only == "cam" or (only == "" and left > 0):               # more than one thing to put up: ask which
		var ask := []
		if tree is Array: ask.append(["Hang the tree stand", _set_up.bind("stand")])
		if has_blind: ask.append(["Pitch the blind", _set_up.bind("blind")])
		if only == "cam" or ask.is_empty(): _put_cam(); return
		ask.append(["Put up a trail camera (%d left)" % left, _set_up.bind("cam")]); ask.append(["Nothing", func(): pass])
		hud.quick.open(ask); return
''')
f.rep('''func _atv_near():
''', '''func _put_cam() -> void:
	var at = cams.spot(player.global_position, player.yaw)
	if at is String: hud.show_toast(at, 4.0); return
	var c := cams.add(at[0], at[1]); sfx.play("bolt2", -12.0, 1.3); point_t = 0.0
	hud.show_toast("Trail camera %s is up%s. It takes a picture of every animal that passes in front of it, also while you sleep. Come back and press {interact} to look." % [c.slot, " on a stake" if at[1] else ", strapped to the tree"], 8.0)

func _take_cam(c: Dictionary) -> void:
	if c.log.size(): await _check_cam(c)
	if not cams.cams.has(c): return
	cams.take(c); near_cam = null; sfx.play("bolt2", -12.0, 1.1)
	if not hud.cam_view.visible: hud.show_toast("You take down trail camera %s. Its pictures are at the lodge." % c.slot, 4.0)

## Reads the camera's card and shows its pictures.
func _check_cam(c: Dictionary) -> void:
	if reading: return
	var fresh: int = c.log.size()
	if fresh == 0 and TrailCams.pics_of(c.key).is_empty():
		hud.show_toast("No pictures yet. Give it a night.", 3.5); return
	playing = false; Controls.stop()
	if not autotest: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if fresh > 0:
		reading = true
		hud.cam_view.reading(0, fresh)
		await get_tree().process_frame; await get_tree().process_frame
		await cams.read_card(c, hud.cam_view.reading)
		reading = false
	hud.cam_view.open("Trail camera %s   ·   %s" % [c.slot, "%d new" % fresh if fresh else "nothing new"], TrailCams.pics_of(c.key))

func _atv_near():
''')
f.rep('''	var pt = _point_near()
	if pt != null:
		if pt.kind == "tower":''', '''	var cam = cams.near(player.global_position) if cams != null else null
	if cam != null: _check_cam(cam); return
	var pt = _point_near()
	if pt != null:
		if pt.kind == "tower":''')
f.rep('''	if i < 0: i = animals.tracks.nearest(player.global_position, 3.0)
	if i >= 0: _read_tracks(i)
''', '''	var s: int = signs.nearest(player.global_position) if signs != null else -1
	if i < 0 and s >= 0: hud.show_toast(signs.read(s, world.time_of_day), 9.0); sfx.ui_click(); return
	if i < 0: i = animals.tracks.nearest(player.global_position, 3.0)
	if i >= 0: _read_tracks(i)
''')
f.rep('''	var d := fposmod(hour - world.time_of_day, 24.0)
	world.time_of_day = hour
''', '''	var d := fposmod(hour - world.time_of_day, 24.0)
	cams.skip(world.time_of_day, d, animals.tracks.clock)
	world.time_of_day = hour
''')
f.rep('''	else: player.spawn(pt.spawn, pt.yaw)
''', '''	else: player.spawn(pt.spawn, pt.yaw)
	cams.skip(world.time_of_day, 0.5, animals.tracks.clock)
''')
f.rep('''near_hide != null or Game.owns("blind") or Game.owns("treestand")): l.append(["Pack it up" if near_hide != null and near_hide.owner == 0 else "Set up a hide", _set_up])''',
 '''near_hide != null or near_cam != null or Game.owns("blind") or Game.owns("treestand") or Game.owns("trailcam")): l.append(["Pack it up" if near_hide != null and near_hide.owner == 0 or near_cam != null else ("Set up a hide or camera" if Game.owns("trailcam") else "Set up a hide"), _set_up])''')
f.rep('''func _back() -> bool:
	if hud.viewer.visible: hud.viewer.visible = false
''', '''func _back() -> bool:
	if hud.viewer.visible: hud.viewer.visible = false
	elif hud.cam_view.visible: hud.cam_view.close()
''')
f.rep('''	if hud.lodge.visible:
		if e.is_action_pressed("pause"): hud.close_lodge()
		return
''', '''	if reading or hud.cam_view.takes(e) or hud.cam_view.visible: return
	if hud.lodge.visible:
		if e.is_action_pressed("pause"): hud.close_lodge()
		return
''')
f.rep('''	hud.rest_until.connect(_rest)
''', '''	hud.rest_until.connect(_rest)
	hud.cam_view.closed.connect(func(): if started and not hud.lodge.visible and not hud.menu.visible: _resume())
''')
f.save()

# ================================================================ net
f = F('net.gd')
f.rep('''	if m.world == null or m.wind == null or not m.started: return ''', '''	if m.reading: return                                                # (the clock is somewhere else while a trail camera's card is read)
	if m.world == null or m.wind == null or not m.started: return ''')
f.rep('''	if _world_t <= 0.0:
''', '''	if _world_t <= 0.0 and not m.reading:
''')
f.rep('''	for k in m.stands.sets: if m.stands.sets[k].owner == 0: _hide.rpc_id(id, m.stands.sets[k].kind, m.stands.sets[k].at)
''', '''	for k in m.stands.sets: if m.stands.sets[k].owner == 0: _hide.rpc_id(id, m.stands.sets[k].kind, m.stands.sets[k].at)
	if is_host and m.signs != null: _signs.rpc_id(id, m.signs.save())

## The rubs and scrapes, for a hunter who has just arrived.
@rpc("authority", "call_remote", "reliable")
func _signs(list: Array) -> void:
	if m.signs != null: m.signs.put(list)
''')
f.rep('''	peers.clear(); active = false; is_host = false
	_set_status("")
''', '''	peers.clear(); active = false; is_host = false; Season.host = ""
	_set_status("")
''')
f.rep('''	_set_status("The host left the game.")
	active = false
''', '''	_set_status("The host left the game.")
	active = false; Season.host = ""
''')
f.save()
print('main and net done')
