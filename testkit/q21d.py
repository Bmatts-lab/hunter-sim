exec(open("E:/Claude/hunter-godot/testkit/q21a.py", encoding="utf-8").read().split("# ---- partner:")[0])
sub("animals.gd", '''	## A buck bothers her: she trots off a little way.''', '''	## Someone walks slowly through the woods toward it: it slips away ahead of them instead of bolting.
	var driven_ms := -100000
	func driven(from: Vector3, course: float) -> void:
		var now := Time.get_ticks_msec(); var ms := 5000 if hurry > 0.0 and goal != null else 1500
		if now - driven_ms < ms and not Engine.get_physics_frames() < 0 and drive_t > 0.0: return
		driven_ms = now; drive_t = 6.0
		var away := (global_position - from); away.y = 0.0
		var g = _toward(global_position + (away.normalized() + Vector3(-sin(course), 0, -cos(course)) * 1.3).normalized() * 70.0, rnd.randf_range(50.0, 72.0))
		if g == null: return
		if state == "alert": set_state("graze", 12.0)
		goal = g; hurry = sp.trot * rnd.randf_range(0.6, 0.85); resting = false; state_t = 14.0

	## A buck bothers her: she trots off a little way.''')
s = load("animals.gd")
s = s.replace('''		var now := Time.get_ticks_msec(); var ms := 5000 if hurry > 0.0 and goal != null else 1500
		if now - driven_ms < ms and not Engine.get_physics_frames() < 0 and drive_t > 0.0: return
		driven_ms = now; drive_t = 6.0
''', '''		if drive_t > 0.0: return
		drive_t = 6.0
''').replace("	var driven_ms := -100000\n", "	var drive_t := 0.0\n")
files["animals.gd"] = s
sub("animals.gd", '''		if state == "flee" or state == "wounded": return
		if stim > 0.02: last_cause''', '''		if state == "flee" or state == "wounded": return
		if player.driving and d > 28.0:
			drive_t -= 0.2
			if stim > 0.03 or d < 60.0: awareness = minf(awareness, 0.3); driven(pp, player.yaw)
			return
		if stim > 0.02: last_cause''')
sub("animals.gd", '''			if s > 0.55:
				spook(pp, "scent"); return''', '''			if s > 0.55 and not (player.driving and d > 28.0):
				spook(pp, "scent"); return''')
sub("remote_hunter.gd", "var perch = null\n", "var perch = null\nvar driving := false        # (Partner) walking through the woods to move the game along\n")
sub("player.gd", "var perch = null", "var driving := false\nvar perch = null") if load("player.gd").count("var perch = null") == 1 else sub("player.gd", "class_name Hunter\n", "class_name Hunter\nvar driving := false        # only Sam does that (see Partner)\n")
sub("partner.gd", '	var driving := mode == "push"\n', '	driving = mode == "push"\n')
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
print("ok", list(files))
