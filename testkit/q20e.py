from pl import F
f = F('autotest.gd')
f.rep('''	if args.has("keep"):
		await _keep(); return
''', '''	if args.has("keep"):
		await _keep(); return
	if args.has("trailcam"):
		await _trailcam(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("rut"):
		await _rut_test(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("winter"):
		await _winter(); print("FAILS=%d" % fails); get_tree().quit(); return
''')
f.add('''
# ------------------------------------------------------------ 0.20: seasons, trail cameras, rubs and scrapes
func _pick_season(id: String) -> void:
	m.hud.season_pick.select(Season.ORDER.find(id)); m.hud.season_pick.item_selected.emit(Season.ORDER.find(id)); await _wait(10)

## The rut: bucks on their own, going to does, tending scrapes, coming to the grunt call and the antlers; rubs and scrapes to read.
func _rut_test() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	var solo0: int = an.deer.filter(func(a): return a.male and a.sp.base == "deer" and a.group.members.size() == 1).size()
	var marks0: int = m.signs.marks.size()
	_check(marks0 > 8 and m.signs.marks.all(func(e): return e.k == "rub"), "early fall: a few rubs, no scrapes (%d)" % marks0)
	await _pick_season("rut")
	_check(Season.id() == "rut" and m.hud.toast.text.contains("The rut"), "the menu changes the season: " + m.hud.toast.text)
	var bucks := an.deer.filter(func(a): return a.ruts() and not a.dead)
	_check(bucks.size() > 5 and bucks.all(func(a): return a.group.members.size() == 1 and a.group.leader == a), "%d grown bucks go their own way (%d were alone before)" % [bucks.size(), solo0])
	for a in an.deer: _check(a.group.members.has(a) and (a.group.leader == null or a.group.members.has(a.group.leader)), "%s belongs to its group" % a.sex_name) if not (a.group.members.has(a) and a.group.members.has(a.group.leader)) else null
	var rubs: int = m.signs.marks.filter(func(e): return e.k == "rub").size(); var scrapes: int = m.signs.marks.size() - rubs
	print("rut: %d rubs, %d scrapes for %d bucks" % [rubs, scrapes, bucks.size()])
	_check(rubs > marks0 and scrapes >= bucks.size() / 2, "the rut leaves more sign")
	# what they do with their time: let the reserve run from ten in the morning, when a herd would be lying down
	p.global_position = Vector3(-1000, 0, -1000); for a in an.deer: a.sense_t = 1e9
	w.time_of_day = 12.5; await _wait(5)
	var from := {}; for a in bucks: from[a] = a.global_position
	var grunts := [0]; var fresh := [0]; var count := func(_a, kind): if kind == "grunt": grunts[0] += 1
	an.called.connect(count)
	var met := {}; var clock0: float = an.tracks.clock; an.tracks.clock += 0.01
	for i in 5400:                                                       # nine minutes, a tenth of a second at a time
		for a in an.deer: a.tick(0.1, true)
		if i % 20 == 0: for a in bucks: if a.doe != null and is_instance_valid(a.doe) and a.doe.global_position.distance_to(a.global_position) < 16.0: met[a] = true
		if i % 600 == 0: await get_tree().process_frame
	an.called.disconnect(count)
	fresh[0] = m.signs.marks.filter(func(e): return e.at > clock0).size()
	var went := bucks.map(func(a): return from[a].distance_to(a.global_position)); went.sort()
	var idle := an.deer.filter(func(a): return a.sp.base == "deer" and not a.male and a.resting).size()
	print("rut after 9 min: bucks moved %s m, %d of %d met a doe, %d grunts, %d scrapes worked, %d does bedded" % [str(went.map(func(x): return int(x))), met.size(), bucks.size(), grunts[0], fresh[0], idle])
	_check(went[went.size() / 2] > 60.0, "bucks are on the move at midday (half of them went more than %.0f m)" % went[went.size() / 2])
	_check(met.size() >= bucks.size() / 3 and grunts[0] > 0, "they find does, and grunt")
	_check(fresh[0] > 0, "they work the scrapes (%d)" % fresh[0])
	var bad := an.deer.filter(func(a): return not a.dead and w.height_at(a.global_position.x, a.global_position.z) < w.WATER_LEVEL - 1.2)
	_check(bad.is_empty(), "nobody wandered into deep water (%d)" % bad.size())
	# --- calls
	Game.profile.owned.append_array(["call_deer", "call_grunt", "rattle", "call_predator", "ecaller"]); m._apply_gear()
	var ids: Array = m.weapons.items.map(func(it): return it.id)
	_check(ids.has("call_grunt") and ids.has("rattle") and not ids.has("ecaller"), "the belt has the calls that work here: " + str(ids))
	var tally := {}
	for kind in ["rattle", "call_grunt"]:
		for sn in ["rut", "fall"]:
			Game.settings.season = sn; var came := 0; var asked := 0
			for round in 12:
				for a in bucks:
					a.set_state("graze", 30.0); a.called_n = 0; a.lure = null
				var at: Vector3 = bucks[round % bucks.size()].global_position + Vector3(120, 0, 0)
				asked += bucks.filter(func(a): return a.global_position.distance_to(at) < (450.0 if kind == "rattle" else 230.0) and a.global_position.distance_to(at) > 22.0).size()
				an.on_call(kind, at); came += an.deer.filter(func(a): return a.lure != null).size()
				_check(an.deer.all(func(a): return a.lure == null or a.male and not a.young), "only bucks come to the %s" % kind) if round == 0 else null
				for a in an.deer: a.lure = null; a.goal = null
			tally[kind + " " + sn] = float(came) / maxf(asked, 1)
	Game.settings.season = "rut"
	print("answers: ", tally)
	_check(tally["rattle rut"] > 0.3 and tally["rattle rut"] > tally["rattle fall"] * 1.8 and tally["call_grunt rut"] > tally["call_grunt fall"] * 1.6, "calls work best in the rut: " + str(tally))
	# --- pictures: hands and calls
	w.time_of_day = 9.5; w.update_sun(1.0); p.spawn(m.start_pos, w.structures.spawn_yaw + PI); await _wait(40)
	for id in ["call_grunt", "rattle"]:
		_select(id); await _wait(40); await _shot("a1_%s" % id)
		Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(14); await _shot("a1_%s_use" % id); await _wait(8); await _shot("a1_%s_use2" % id); await _wait(100)
	_select("rifle243")
	# --- the sign itself
	for kind in ["rub", "scrape"]:
		var shown := 0
		for i in m.signs.marks.size():
			var e: Dictionary = m.signs.marks[i]
			if e.k != kind or shown >= 3: continue
			var out := Vector3(sin(e.yaw), 0, cos(e.yaw)); var at: Vector3 = e.p + out * (e.r + 1.35)
			if w.obs.near(at.x, at.z, 0.35) or w.height_at(at.x, at.z) < 0.3: continue
			shown += 1
			p.spawn(at); _look(e.p + (Vector3(0, 0.75, 0) if kind == "rub" else Vector3.ZERO)); await _wait(70); await _shot("a2_%s_%d" % [kind, shown])
			if shown == 1:
				_check(m.hud.state.prompt.contains("Look at the " + kind) or m.hud.state.prompt.contains("Read"), "%s: the prompt offers it: %s" % [kind, m.hud.state.prompt])
				var n0: int = an.tracks.read_log.size(); m.signs.marks[i].at = an.tracks.clock - 5.0; await _press("interact"); await _wait(5)
				_check(m.hud.toast.text.contains("Buck rub" if kind == "rub" else "Scrape") and an.tracks.read_log.size() == n0 + 1, "%s reads: %s" % [kind, m.hud.toast.text.replace("\\n", " / ")])
				await _shot("a2_%s_read" % kind)
				p.spawn(e.p + out * 6.0); _look(e.p + Vector3(0, 0.5, 0)); await _wait(60); await _shot("a2_%s_far" % kind)
		_check(shown > 0, "a %s to look at" % kind)
	# --- a buck with a doe
	var pair = null
	for a in bucks: if a.doe != null and is_instance_valid(a.doe) and a.doe.global_position.distance_to(a.global_position) < 20.0: pair = a; break
	if pair != null:
		p.spawn(w.find_spawn(pair.global_position.x + 30.0, pair.global_position.z + 10.0, 6.0)); _look(pair.global_position + Vector3(0, 0.8, 0)); await _wait(60); _look(pair.global_position + Vector3(0, 0.8, 0)); m.player.camera.fov = 22.0; await _wait(4); await _shot("a3_pair"); print("pair: ", pair.doing())
	# --- through the save file and back
	var s: Dictionary = JSON.parse_string(JSON.stringify(an.save_world()))
	_check(s.season == "rut" and s.sign.size() == m.signs.marks.size(), "the sign is saved with the world")
	var was: Array = m.signs.save(); m.signs.put(s.sign); var now: Array = m.signs.save()
	_check(JSON.stringify(was) == JSON.stringify(now), "and comes back the same")
	await _pick_season("fall"); _check(m.signs.marks.all(func(e): return e.k == "rub"), "back in early fall the scrapes are gone")

## Late season: snow on the ground from the start and for good, cold, tracks that show; deer up and feeding by day.
func _winter() -> void:
	var w = m.world; var p: Hunter = m.player; var wx = w.weather
	for a in m.animals.deer: a.sense_t = 1e9
	var t0: float = wx.temperature(10.0); await _pick_season("winter")
	_check(wx.cover >= 0.89 and wx.temperature(10.0) < t0 - 12.0, "snow lies, and it is cold (%.0f degrees C)" % wx.temperature(10.0))
	for i in 3000: wx.update(1.0, m.wind)
	_check(wx.cover >= 0.89, "it stays (%.2f)" % wx.cover)
	wx.skip(14.0); _check(wx.cover >= 0.89, "also overnight")
	wx.amount = 0.0; wx.target = 0.0; wx.frozen = true; w.cover = 0.25; w.cover_target = 0.25; w._weather_t = 1e9
	_check(AnimalManager.need_at(10.0) == "feed" and AnimalManager.need_at(15.0) == "feed" and AnimalManager.need_at(2.0) == "rest", "they feed by day")
	for v in [["lodge", 9.0], ["dusk", 17.6]]:
		w.time_of_day = v[1]; w._sky_t = 0.0; w.update_sun(1.0); p.spawn(m.start_pos, w.structures.spawn_yaw); await _wait(70); await _shot("b1_%s" % v[0])
	var open: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true); w.time_of_day = 9.5
	_stand(open, open + Vector3(50, -2, 20)); await _wait(70); await _shot("b1_open")
	# tracks: a deer walks across in front of him
	var d = null
	for a in m.animals.deer: if a.sp.base == "deer" and a.male and not a.dead: d = a; break
	if d == null: for a in m.animals.deer: if not a.dead: d = a; break
	var f := Vector3(50, 0, 20).normalized(); var side := Vector3(-f.z, 0, f.x)
	for lane in [[7.0, 1.0], [16.0, 1.0], [40.0, 5.0], [70.0, 1.0]]:
		for i in 60:
			var q: Vector3 = open + f * lane[0] + side * (i - 30) * 0.75; q.y = w.height_at(q.x, q.z); m.animals.tracks.add(d, q, atan2(side.x, side.z), lane[1], i % 2 == 0, 0.5)
	await _wait(20); await _shot("b2_tracks")
	p.pitch = -0.5; await _wait(10); await _shot("b2_tracks_near")
	_check(m.animals.tracks._snow > 0.9, "prints are drawn for snow")
	d.global_position = open + f * 14.0; d.global_position.y = w.ground_y(d.global_position.x, d.global_position.z); d.heading = atan2(side.x, side.z); d.set_state("graze", 60.0); d.goal = null
	_look(d.global_position + Vector3(0, 0.7, 0)); await _wait(60); await _shot("b3_deer")
	await _pick_season("fall"); _check(wx.cover == 0.0 and wx.temperature(10.0) == t0, "back in early fall the ground is bare")

## Trail cameras: put up on a tree and on a stake, tripped by a passing animal and by the hours slept through, read, looked at.
func _trailcam() -> void:
	var w = m.world; var p: Hunter = m.player; var tc: TrailCams = m.cams; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.35; w.cover_target = 0.35; w._weather_t = 1e9
	for a in an.deer: a.sense_t = 1e9
	w.time_of_day = 10.0; w.update_sun(1.0)
	Game.profile.owned.append("trailcam"); m._apply_gear()
	# --- on a tree near a herd's home
	var home: Vector3 = m.start_pos
	for a in an.deer: if a.sp.base in ["deer", "coyote"] and not a.young and a.group.members.size() >= 2: home = a.home; break
	var tree_at = null; var rr := RandomNumberGenerator.new(); rr.seed = 4
	for i in 4000:
		var q: Vector3 = home + Vector3(rr.randf_range(-90, 90), 0, rr.randf_range(-90, 90)); var l: Array = w.trees_near(q)
		if l.is_empty() or not w.in_bounds(q.x, q.z, 60.0): continue
		var t: Array = l[rr.randi() % l.size()]; var fit: Array = World.TRUNK_FIT[t[0]]; var c: Vector3 = t[1] * Vector3(fit[0], 0, fit[1]); var a := rr.randf() * TAU
		var at := c + Vector3(sin(a), 0, cos(a)) * (fit[2] * t[1].basis.get_scale().x + 0.6); at.y = w.height_at(at.x, at.z)
		if w.obs.near(at.x, at.z, 0.35) or at.y < 1.0 or w.density_at(at.x + sin(a) * 10.0, at.z + cos(a) * 10.0) > 0.35: continue
		var s = tc.spot(at, 0.0)
		if s is Array and not s[1]: tree_at = [at, a, c]; break
	_check(tree_at != null, "a tree for a camera")
	if tree_at == null: return
	p.spawn(tree_at[0]); p.yaw = tree_at[1]; await _wait(30); await _press("set_up"); await _wait(20)
	_check(tc.cams.size() == 1 and not tc.cams[0].stake, "the button straps it to the tree: " + m.hud.toast.text)
	if tc.cams.is_empty(): return
	var c: Dictionary = tc.cams[0]
	_check(m.hud.state.prompt.contains("Check trail camera A") and m.hud.state.prompt.contains("Take it down"), "prompt: " + m.hud.state.prompt)
	await _press("interact"); await _wait(5); _check(m.hud.toast.text.contains("No pictures yet") and m.playing, "nothing on it yet: " + m.hud.toast.text)
	p.spawn(c.pos + c.dir * 1.5 + Vector3(0.6, 0, 0.6)); _look(c.pos); await _wait(60); await _shot("c1_cam_tree")
	# --- one on a stake, in the open
	var open: Vector3 = w.find_spawn(home.x, home.z, 160.0, true, 3.0)
	for i in 60:
		if tc.spot(open, 0.6) is Array: break
		open = w.find_spawn(home.x, home.z, 200.0, true, 3.0)
	p.spawn(open, 0.6); await _wait(30); await _press("set_up"); await _wait(20)
	_check(tc.cams.size() == 2 and tc.cams[1].stake and tc.cams[1].slot == "B", "in the open it stands on a stake: " + m.hud.toast.text)
	var c2: Dictionary = tc.cams[1]
	p.spawn(c2.pos + c2.dir * 1.6 + Vector3(0.5, 0, -0.4)); _look(c2.pos - Vector3(0, 0.3, 0)); await _wait(60); await _shot("c1_cam_stake")
	# --- an animal walks past while the hunter is far off
	p.spawn(m.start_pos); await _wait(30)
	var d = null
	for a in an.deer: if not a.dead and not a.young and (a.male and a.points >= 8 or not a.sp.base in ["deer"]): d = a; break
	var flat := Vector3(c2.dir.x, 0, c2.dir.z).normalized()
	d.global_position = c2.pos + flat * 6.0; d.global_position.y = w.ground_y(d.global_position.x, d.global_position.z); d.heading = atan2(-flat.z, flat.x); d.set_state("graze", 30.0); d.goal = null
	await _wait_until(func(): return c2.log.size() > 0, 5.0)
	_check(c2.log.size() == 1 and c2.log[0].who[0].k == d.sp.key and bool(c2.log[0].who[0].m) == d.male, "it trips the camera")
	d.global_position = c2.pos - flat * 6.0; d.global_position.y = w.ground_y(d.global_position.x, d.global_position.z); c2.wait = 0.0; tc._last.clear(); var n1: int = c2.log.size(); await _wait_secs(1.5)
	_check(c2.log.filter(func(e): return e.who[0].w == snappedf(d.weight_kg, 0.01)).size() == 1, "behind it nothing does")
	c2.wait = 1e9
	# --- a night's sleep, many times over: how many pictures a night brings
	var counts := []; var keep: Array = c.log.duplicate(); var keep2: Array = c2.log.duplicate(true)
	for night in 30: c.log = []; c2.log = []; tc.skip(18.0, 12.0, an.tracks.clock); counts.append([c.log.size(), c2.log.size()])
	var a1 := 0.0; var a2 := 0.0
	for k in counts: a1 += k[0] / 30.0; a2 += k[1] / 30.0
	print("pictures a night (18:00 to 06:00): %.1f at the tree, %.1f at the stake  %s" % [a1, a2, str(counts.slice(0, 8))])
	_check(a1 + a2 > 2.0 and a1 + a2 < 26.0, "a night brings a few pictures, not a flood")
	c.log = []; c2.log = keep2
	w.time_of_day = 16.0; m._rest(8.0); await _wait(5)
	for k in 8: if c.log.size() < 4: tc.skip(17.0, 14.0, an.tracks.clock - 14.0)
	_check(c.log.all(func(e): return e.hr >= 0.0 and e.hr < 24.0 and e.who.size() > 0), "the night is on the card (%d + %d)" % [c.log.size(), c2.log.size()])
	c.log = c.log.slice(0, 9)
	# --- saved and put back
	tc.store(); var js = JSON.parse_string(JSON.stringify(Game.profile.cams)); var n_log: int = c.log.size()
	Game.profile.cams = js; for q in tc.cams: q.node.queue_free()
	tc.cams.clear(); tc.setup(m, w); c = tc.cams[0]; c2 = tc.cams[1]
	_check(tc.cams.size() == 2 and c.log.size() == n_log and c.slot == "A" and not c.stake, "cameras and cards survive a restart")
	# --- reading the card
	var hour: float = w.time_of_day; var n_animals: int = an.deer.size()
	p.spawn(tree_at[0]); _look(tree_at[2] + Vector3(0, 1.0, 0)); await _wait(40)
	_check(m.hud.state.prompt.contains("(%d new)" % n_log), "the prompt counts the new ones: " + m.hud.state.prompt)
	var t0 := Time.get_ticks_msec(); await _press("interact"); await _wait(8); await _shot("c2_reading")
	await _wait_until(func(): return not m.reading, 60.0); await _wait(10)
	print("read %d pictures in %.1f s" % [n_log, (Time.get_ticks_msec() - t0) / 1000.0])
	_check(m.hud.cam_view.visible and not m.playing and TrailCams.pics_of(c.key).size() == n_log and c.log.is_empty(), "the pictures are shown (%d)" % TrailCams.pics_of(c.key).size())
	_check(absf(w.time_of_day - hour) < 0.2 and an.deer.size() == n_animals and an.deer.any(func(a): return a.visible), "the clock and the animals are as they were (%.2f, was %.2f)" % [w.time_of_day, hour])
	await _wait_secs(1.0)
	for i in n_log:
		await _shot("c3_pic_%d" % i)
		print("  picture: ", m.hud.cam_view._cap.text)
		if i < n_log - 1: m.hud.cam_view._older.pressed.emit(); await _wait(6)
	_check(TrailCams.pics_of(c.key).all(func(q): return Game.load_photo(q.photo) != null), "every picture is a file")
	m.hud.cam_view.close(); await _wait(5); _check(m.playing and not m.hud.cam_view.visible, "closing it goes back to the hunt")
	p.spawn(c2.pos + flat * 1.2); _look(c2.pos); await _wait(30); await _press("interact"); await _wait_until(func(): return not m.reading, 60.0); await _wait(60); await _shot("c4_real"); print("  picture: ", m.hud.cam_view._cap.text); m.hud.cam_view.close()
	# --- the lodge's page, the map, the choice of what to put up
	m.hud.lodge_tabs.current_tab = 5; m.hud.open_lodge(true, "Lodge", w.structures.points); await _wait(10); await _shot("c5_lodge"); m.hud.close_lodge(); await _wait(5)
	m._toggle_device(); m.hud.map_view.zoom = 4.0; m.hud.map_view.centre_on(c.pos); await _wait(10); await _shot("c6_map"); m._toggle_device(); await _wait(5)
	Game.profile.owned.append_array(["blind", "treestand"]); p.spawn(open + Vector3(12, 0, 0)); await _wait(20); await _press("set_up"); await _wait(5)
	_check(m.hud.quick.visible and m.hud.quick.items.any(func(e): return e[0].contains("trail camera (2 left)")) and m.hud.quick.items.any(func(e): return e[0] == "Pitch the blind"), "with more than one thing to put up it asks"); await _shot("c7_choose")
	m.hud.quick.at = 0; m.hud.quick.choose(); await _wait(10); _check(m.stands.sets.has("0:blind"), "and does what was picked: " + m.hud.toast.text)
	# --- taken down again
	p.spawn(c2.pos + flat * 1.0); await _wait(20); await _press("set_up"); await _wait(10)
	_check(tc.cams.size() == 1 and Game.profile.cams[Reserve.id].size() == 1, "taken down: " + m.hud.toast.text)
''')
f.save()
print('tests added')
