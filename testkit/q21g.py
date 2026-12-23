exec(open("E:/Claude/hunter-godot/testkit/q21a.py").read().split("# ---- partner:")[0])
# pushed animals take a steeper way when there is no gentle one
sub("animals.gd", "func _toward(to: Vector3, gap: float):", "func _toward(to: Vector3, gap: float, steep := 0.2):")
sub("animals.gd", "world.slope_at(q.x, q.z) < 0.2 and world.in_bounds(q.x, q.z, 80.0): return q", "world.slope_at(q.x, q.z) < steep and world.in_bounds(q.x, q.z, 80.0): return q")
sub("animals.gd", "		var g = _toward(global_position + (away.normalized() + Vector3(-sin(course), 0, -cos(course)) * 1.3).normalized() * 70.0, rnd.randf_range(50.0, 72.0))\n",
"		var to := global_position + (away.normalized() + Vector3(-sin(course), 0, -cos(course)) * 1.3).normalized() * 70.0; var far := rnd.randf_range(50.0, 72.0)\n		var g = _toward(to, far)\n		if g == null: g = _toward(to, far, 0.5)                          # in the mountains there may be no gentle way out\n")
sub("animals.gd", "0.9 if base == \"deer\" else 0.4, 0)", "0.9 if base == \"deer\" else 0.6, 0)")
# the first press only shows what is picked; it does not move on from it
sub("hud.gd", "		_focus_at = Vector2.ZERO\n		best.grab_focus()\n", "		_focus_at = Vector2.ZERO\n		for act in WAYS: if Input.is_action_pressed(act): _way = act; _way_t = 0.42          # this press only shows what is picked\n		best.grab_focus()\n")
A = "autotest.gd"
sub(A, "var h0: float = w.time_of_day; var t0 := Time.get_ticks_msec()\n		var ev := InputEventAction.new(); ev.action = \"pass_time\"", "var h0: float = an.tracks.clock; var t0 := Time.get_ticks_msec()\n		var ev := InputEventAction.new(); ev.action = \"pass_time\"")
sub(A, "var went: float = fposmod(w.time_of_day - h0, 24.0); spent += ms", "var went: float = an.tracks.clock - h0; spent += ms")
sub(A, "	w.time_of_day = 17.0; await _wait(3); m.let_time_pass(); await _wait_until(func(): return not m.passing, 60.0)\n	_check(", "	if not Reserve.night_only():\n		w.time_of_day = 17.0; await _wait(3); m.let_time_pass(); await _wait_until(func(): return not m.passing, 60.0)\n		_check(")
sub(A, "	var a = bucks[0]; _bring_down(a); a.set_meta(\"from\", \"blind\")", """	if bucks.is_empty():                                                    # the night reserve: predators, nothing to give away, no decoys that work
		var c = an.deer.filter(func(x): return not x.dead and not x.young and w.height_at(x.global_position.x, x.global_position.z) > 1.0)[0]; _bring_down(c)
		p.spawn(c.global_position + Vector3(1.2, 0, 0)); m._try_harvest(); await _wait(60)
		_check(m.hud.harvest_panel.visible and not m.hud.give_btn.visible, "no meat to give from a %s" % c.sp.name); await _shot("g1_harvest")
		Game.profile.owned.append_array(["decoy_deer", "decoy_turkey"]); m._apply_gear(); _check(m.decoys_left().is_empty(), "no use for the decoys here"); return
	var a = bucks[0]; _bring_down(a); a.set_meta(\"from\", \"blind\")""")
sub(A, "and goals_pay == 60 * 2 + 160 * 2, \"four goals", "and goals_pay == new_pay and new_pay >= 60 * 2 + 160 * 2, \"four goals")
sub(A, "	cash = Game.profile.cash; m.hud.give_btn.pressed.emit(); await _wait(3)\n", "	cash = Game.profile.cash; var had: Array = Goals.LIST.filter(func(g): return Goals.done(g[0])).map(func(g): return g[0]); m.hud.give_btn.pressed.emit(); await _wait(3)\n	var new_pay := 0; for g in Goals.LIST: if Goals.done(g[0]) and not g[0] in had: new_pay += Goals.PAY[g[1]]          # a very big buck reaches more than four\n")
sub(A, "var t: Vector3 = dc.pos + Vector3(sin(k * 0.7), 0, cos(k * 0.7)) * (30.0 + k); t.y = w.height_at(t.x, t.z)\n", "var t: Vector3 = dc.pos + Vector3(sin(k * 0.7), 0, cos(k * 0.7)) * (30.0 + k); t.y = w.height_at(t.x, t.z); var eye: Vector3 = t + Vector3(0, x.sp.eye_h * x.scale_f, 0); var top: Vector3 = dc.pos + Vector3(0, 0.9 if trial[1] == \"deer\" else 0.6, 0)\n")
sub(A, "not w.terrain_blocks_sight(t + Vector3(0, 1.0, 0), dc.pos + Vector3(0, 0.6, 0)) and w.sight_blockers(t + Vector3(0, 1.0, 0), dc.pos + Vector3(0, 0.6, 0)) < 1", "not w.terrain_blocks_sight(eye, top) and w.sight_blockers(eye, top) < 1")
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
