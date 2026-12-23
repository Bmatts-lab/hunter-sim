exec(open("E:/Claude/hunter-godot/testkit/q21a.py", encoding="utf-8").read().split("# ---- partner:")[0])
sub("audio.gd", '"wind_gust", "amb_dawn"', '"geese", "wind_gust", "amb_dawn"')
sub("main.gd", "var partner: Partner = null  # Sam, on a hunt alone\n", "var partner: Partner = null  # Sam, on a hunt alone\nvar birds: Birds             # geese going south, ravens over a carcass\n")
sub("main.gd", "	breath = Breath.new(); add_child(breath); breath.setup(self)\n", "	breath = Breath.new(); add_child(breath); breath.setup(self)\n	if Game.lesson == \"\": birds = Birds.new(); add_child(birds); birds.setup(self)\n")
sub("main.gd", "		breath.update(dt, world.weather.temperature(world.time_of_day), world.thermal)\n", "		breath.update(dt, world.weather.temperature(world.time_of_day), world.thermal)\n		if birds != null: birds.update(dt, player.global_position)\n")
for f in ["project/CREDITS.md", "project/assets/sounds/SOUND_CREDITS.md"]:
    p="E:/Claude/hunter-godot/"+f; s=open(p,encoding="utf-8",newline="").read()
    a="- Common raven, ruffed grouse, American robin: Yellowstone sound library (NPS / David Restivo; NPS and MSU Acoustic Atlas / Jennifer Jerrett)."
    assert s.count(a)==1; s=s.replace(a,a.replace("American robin:","American robin, Canada geese:")); open(p,"w",encoding="utf-8",newline="").write(s)
p=R+"autotest.gd"; s=open(p,encoding="utf-8").read()
s=s.replace('''	if args.has("goals"):''','''	if args.has("birds"):
		await _birds(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("goals"):''',1)
s+='''
## Geese crossing, and ravens over a carcass.
func _birds() -> void:
	var w = m.world; var p: Hunter = m.player; var b: Birds = m.birds; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	b.next_geese = 0.0; await _wait(5); _check(not b.flock.is_empty() and b.honk.playing, "geese come over in the fall, %d of them" % b.flock.get("n", 0))
	if b.flock.is_empty(): b.send_geese(p.global_position)
	var near := INF
	for i in 1200:
		b._fly_geese(0.1, p.global_position)
		if b.flock.is_empty(): break
		var d: float = b.flock.pos.distance_to(p.camera.global_position)
		if d > near: break
		near = d
	print("the flock passes %.0f m from the hunter, %.0f m up" % [near, b.flock.pos.y - p.global_position.y if not b.flock.is_empty() else 0.0])
	_check(near < 330.0, "they pass within sight"); _look(b.flock.pos + b.flock.dir * 6.0); await _wait(20); _look(b.flock.pos - b.flock.dir * 14.0); await _wait(3); await _shot("b1_geese")
	_select("binoculars"); m.weapons.aim_blend = 1.0; Input.action_press("aim"); for i in 40: _look(b.flock.pos - b.flock.dir * 14.0); await _wait(1)
	await _shot("b2_geese_near"); Input.action_release("aim"); await _wait(20)
	for i in 1500: if not b.flock.is_empty(): b._fly_geese(0.1, p.global_position)
	_check(b.flock.is_empty() and not b.honk.playing and b.geese.multimesh.visible_instance_count == 0, "and are gone")
	# a carcass out in the country
	for a in an.deer: a.sense_t = 1e9
	var dead = null; for a in an.deer: if not a.dead and a.sp.base == "deer" and w.height_at(a.global_position.x, a.global_position.z) > 1.0: dead = a; break
	_bring_down(dead); await _wait(5); b._find(dead.global_position + Vector3(150, 0, 0)); _check(b.rings.is_empty(), "not at once")
	an.tracks.clock += 1.0
	for k in 60:
		var q: Vector3 = dead.global_position + Vector3(sin(k * 0.4), 0, cos(k * 0.4)) * (90.0 + k); q.y = w.height_at(q.x, q.z)
		p.spawn(q); if q.y > 1.0 and not w.terrain_blocks_sight(q + Vector3(0, 1.7, 0), dead.global_position + Vector3(0, 30, 0)) and w.sight_blockers(q + Vector3(0, 1.7, 0), dead.global_position + Vector3(0, 30, 0)) == 0: break
	await _wait(200); _check(b.rings.size() == 1 and b.ravens.multimesh.visible_instance_count == Birds.RAVENS, "an hour later ravens circle over it")
	b._caw_t = 0.0; await _wait(3); _check(m.hud.toast.text.contains("Ravens"), "the hunter is told once: " + m.hud.toast.text)
	await _wait(300); _look(dead.global_position + Vector3(0, 32, 0)); await _wait(5); await _shot("b3_ravens")
	p.spawn(dead.global_position + Vector3(6, 0, 0)); _look(dead.global_position + Vector3(0, 40, 12)); await _wait(100); await _shot("b4_lift"); await _wait(500)
	_check(b.rings.is_empty() and b.ravens.multimesh.visible_instance_count == 0, "they leave when he walks up")
	m._try_harvest(); await _wait(5); m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(30)
	print("birds cost: %d us a frame" % (func(): var t := Time.get_ticks_usec(); for i in 100: b.update(0.0, p.global_position); return (Time.get_ticks_usec() - t) / 100).call())
'''
open(p,"w",encoding="utf-8",newline="\n").write(s)
for f, s in files.items():
    open(R + f, "w", encoding="utf-8", newline="\n").write(s)
print("ok", list(files))
