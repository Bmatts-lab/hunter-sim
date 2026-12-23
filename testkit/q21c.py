p="E:/Claude/hunter-godot/project/scripts/autotest.gd"; s=open(p,encoding="utf-8").read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a[:80]); s=s.replace(a,b)
r('var herds := {}; for a in an.deer: if not a.dead and a.sp.base in ["deer", "elk"]: herds[a.group] = a\n	for g in herds:','var herds := []; for a in an.deer: if not a.dead and a.group.leader == a and a.sp.base in ["deer", "elk"]: herds.append(a)\n	herds.shuffle()\n	for a in herds:')
r('		var a = herds[g]; if not is_instance_valid(a) or a.dead: continue\n','		if not is_instance_valid(a) or a.dead: continue\n		var g: Dictionary = a.group\n')
r('	await _wait(150); _look(s.pos + Vector3(0, 1.0, 0)); await _wait(20); await _shot("p2_walked")','	await _wait(500); _look(s.pos + Vector3(0, 1.0, 0)); await _wait(20); await _shot("p2_walked")')
r('p.spawn(w.find_spawn(s.pos.x + 12, s.pos.z, 6.0, true)); s.shot_past','''
	for k in 40:
		p.spawn(w.find_spawn(s.pos.x, s.pos.z, 14.0)); await _wait(1)
		if p.global_position.distance_to(s.pos) > 3.0 and w.segment_tree_hit(p.camera.global_position, s.pos + Vector3(0, 1.1, 0)) < 0.0 and not w.terrain_blocks_sight(p.camera.global_position, s.pos + Vector3(0, 0.7, 0)): break
	s.shot_past''')
r('''	if args.has("passing"):''','''	if args.has("goals"):
		await _goals(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("passing"):''')
s+='''
## Goals, personal bests, giving the meat away, and decoys.
func _bring_down(a) -> void:
	a.hit_pos = a.global_position; a.hit_clock = m.animals.tracks.clock; a.shooter = m.net.my_id; a.wounds = ["Lungs"]; a.shots_taken = 1; a.first_hit_dist = 80.0; a.die()

func _goals() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	# an older hunter: what is in the log counts, without pay
	Game.profile.erase("goals"); var cash: int = Game.profile.cash
	Game.profile.harvests = [{"species": "Mule Deer", "sex": "Buck", "weight": 90.0, "score": 100.0, "distance": 100.0, "pay": 100, "organs": ["Heart"], "date": 0, "reserve": "granite", "weapon": "bow_recurve"},
		{"species": "Wild Turkey", "sex": "Tom", "weight": 9.0, "score": 10.0, "distance": 30.0, "pay": 30, "organs": [], "date": 0, "reserve": "cascade", "weapon": "shotgun12"}]
	m._goal_check(); await _wait(2)
	_check(Goals.count() == 4 and int(Game.profile.cash) == cash and Goals.rank() == "Hunter", "an older log counts, unpaid: %d goals, %s, %s" % [Goals.count(), Goals.rank(), m.hud.toast.text])
	# a harvest: how it was taken is remembered, the best so far is told, and the meat can go to the food pantry
	for a in an.deer: a.sense_t = 1e9
	var bucks := an.deer.filter(func(a): return not a.dead and not a.young and a.sp.base == "deer" and a.points > 0 and w.height_at(a.global_position.x, a.global_position.z) > 1.0)
	var a = bucks[0]; _bring_down(a); a.set_meta("from", "blind"); a.set_meta("called", true)
	Game.profile.harvests.append({"species": a.sp.name, "sex": "Buck", "weight": 60.0, "score": 1.0, "distance": 50.0, "pay": 50, "organs": [], "date": 0, "reserve": Reserve.id, "weapon": "rifle243"})
	p.spawn(a.global_position + Vector3(1.2, 0, 0)); m._try_harvest(); await _wait(60)
	var kg: float = m.meat_of(a); var full: int = a.get_meta("pay")
	_check(m.hud.harvest_body.get_parsed_text().contains("Your best %s so far" % a.sp.name), "a personal best is told")
	_check(m.hud.give_btn.visible and m.hud.give_btn.text.contains(str(m.meals(kg))), "the meat can be given away: " + m.hud.give_btn.text); await _shot("g1_harvest")
	_check(get_viewport().get_visible_rect().encloses(m.hud.harvest_panel.get_global_rect()), "the harvest screen fits")
	cash = Game.profile.cash; m.hud.give_btn.pressed.emit(); await _wait(3)
	var h: Dictionary = Game.profile.harvests[-1]; var goals_pay: int = int(Game.profile.cash) - cash - roundi(full * m.GIVE_PAY)
	print("gave %.0f kg of a %.0f kg deer, %d meals; paid %d of %d and %d for goals; %s" % [kg, a.weight_kg if is_instance_valid(a) else 0.0, Goals.counted("meals"), roundi(full * m.GIVE_PAY), full, goals_pay, m.hud.toast.text.replace("\\n", " | ")])
	_check(float(h.gave) > 5.0 and Goals.counted("meals") == m.meals(kg) and h.from == "blind" and h.called and h.clean, "and is written down with how it was taken")
	_check(Goals.done("give") and Goals.done("sit") and Goals.done("called") and Goals.done("clean") and goals_pay == 60 * 2 + 160 * 2, "four goals reached and paid ($%d)" % goals_pay)
	await _wait(20); await _shot("g2_told")
	for i in 10: m.tally("sign")
	_check(Goals.done("sign") and m.hud.toast.text.contains("Reading the woods"), "reading sign counts")
	# the range: three close together
	var holes := [Vector2(0, 0), Vector2(0.5, 0.5), Vector2(-0.6, 0.2)]
	_check(ShootingRange.tight(holes) and not ShootingRange.tight(holes + [Vector2(3, 0)]), "a tight group is told from a loose one")
	_select("rifle243"); w.structures.range_.reset(); p.spawn(w.structures.range_.bench); await _wait(10)
	w.structures.range_.grouped.emit(); _check(Goals.done("group"), "and counts")
	# the page at the lodge
	m._open_lodge(w.structures.points[0]); m.hud.lodge_tabs.current_tab = 6; await _wait(20); await _shot("g3_goals")
	var cards: int = m.hud.goals_box.find_children("*", "PanelContainer", true, false).size()
	_check(cards == Goals.LIST.size(), "the lodge lists every goal (%d)" % cards)
	_check(get_viewport().get_visible_rect().encloses(m.hud.lodge.get_global_rect()), "the lodge fits the window")
	m.hud.lodge_tabs.current_tab = 0; m.hud.shop_cat = 5; m.hud._render_shop(); await _wait(5); await _shot("g4_shop"); m.hud.close_lodge(); await _wait(3)
	# --- decoys
	_check(m.decoys_left().is_empty(), "no decoys yet"); Game.profile.owned.append_array(["decoy_deer", "decoy_turkey"]); m._apply_gear()
	print("decoys that work here: ", m.decoys_left())
	var mine: Array = m.decoys_left(); _check(mine.has("doe") if Reserve.id != "prairie" else mine.is_empty(), "the doe decoy is in the pack")
	if mine.is_empty(): return
	p.spawn(w.find_spawn(0, 0, 500.0, true, 2.5)); await _wait(5)
	m._set_up(); await _wait(3)
	if mine.size() > 1: _check(m.hud.quick.visible, "with two to choose from it asks"); m.hud.quick.close(); m._set_up("doe")
	await _wait(3); _check(m.stands.sets.has("0:doe"), "the doe decoy stands: " + m.hud.toast.text)
	var e: Dictionary = m.stands.sets["0:doe"]
	_look(e.pos + Vector3(0, 0.8, 0)); await _wait(30); await _shot("g5_doe"); var held: Array = e.body.sk.get_children().size() * [0]
	_check(m._prompt_text == "Pick up the doe decoy", "and can be picked up: " + m._prompt_text)
	_check(Game.profile.hides[Reserve.id].has("doe") and m._map_points().any(func(x): return x.name == "Your doe decoy"), "it is saved and on the map")
	if mine.has("hen"):
		p.global_position += Vector3(4, 0, 0); m._set_up("hen"); await _wait(20); _check(m.stands.sets.has("0:hen"), "the hen too")
		if m.stands.sets.has("0:hen"): _look(m.stands.sets["0:hen"].pos + Vector3(0, 0.3, 0)); await _wait(20); await _shot("g6_hen")
	# who comes: bucks put down in sight of it, in the rut and out of it, and toms
	p.spawn(Vector3(e.pos.x, 0, e.pos.z) + Vector3(0, 0, 400)); var tally := {}
	for trial in [["doe", "deer", true, "rut"], ["doe", "deer", true, "fall"], ["doe", "deer", false, "rut"], ["hen", "turkey", true, "fall"]]:
		if not m.stands.sets.has("0:" + trial[0]): continue
		Game.settings.season = trial[3]; var dc: Dictionary = m.stands.sets["0:" + trial[0]]; var came := 0; var asked := 0; var near := 0
		for x in an.deer.filter(func(x): return not x.dead and not x.young and x.sp.base == trial[1] and x.male == trial[2]).slice(0, 16):
			var q := Vector3.INF
			for k in 40:
				var t: Vector3 = dc.pos + Vector3(sin(k * 0.7), 0, cos(k * 0.7)) * (30.0 + k); t.y = w.height_at(t.x, t.z)
				if t.y > 1.0 and not w.tree_near(t.x, t.z, 1.0) and not w.terrain_blocks_sight(t + Vector3(0, 1.0, 0), dc.pos + Vector3(0, 0.6, 0)) and w.sight_blockers(t + Vector3(0, 1.0, 0), dc.pos + Vector3(0, 0.6, 0)) < 1: q = t; break
			if q == Vector3.INF: continue
			for other in an.deer: other.decoy_ms = Time.get_ticks_msec()
			x.global_position = q; x.set_state("graze", 60.0); x.lure = null; x.resting = false; x.decoy_ms = -1000000; asked += 1; an._decoy_t = 0.0
			an._decoys(0.1)
			if x.lure != null:
				came += 1
				if came <= 3:
					for i in 900:
						x.tick(0.1, false)
						if x.global_position.distance_to(dc.pos) < 16.0: near += 1; break
		tally["%s %s %s" % [trial[1], "male" if trial[2] else "female", trial[3]]] = [came, asked, near]
	print("decoys drew [came, saw it, of the first three got there]: ", tally)
	_check(tally["deer male rut"][0] * 2 > tally["deer male rut"][1] and tally["deer male rut"][0] > tally["deer male fall"][0] and tally["deer male rut"][2] >= 2, "bucks come to the doe decoy, most of all in the rut")
	if tally.has("turkey male fall"): _check(tally["turkey male fall"][0] * 2 > tally["turkey male fall"][1], "toms come to the hen decoy")
	p.spawn(e.pos + Vector3(1.2, 0, 0)); await _wait(20); var body = e.body; m._interact(); await _wait(5)
	_check(not m.stands.sets.has("0:doe") and not is_instance_valid(body) and not Game.profile.hides[Reserve.id].has("doe"), "and it packs away again")
'''
s=s.replace('; var held: Array = e.body.sk.get_children().size() * [0]','')
open(p,"w",encoding="utf-8",newline="\n").write(s)
