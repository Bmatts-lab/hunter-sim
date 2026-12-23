exec(open("E:/Claude/hunter-godot/testkit/q21a.py", encoding="utf-8").read().split("# ---- partner:")[0])
# ---- harvest: what to remember, personal bests, giving the meat away
sub("main.gd", '''	a.set_meta("pay", int(round(pay)))
''', '''	a.set_meta("pay", int(round(pay))); a.set_meta("clean", clean)
	var best := 0.0; var had := false
	for h in Game.profile.harvests: if h.species == a.sp.name: had = true; best = maxf(best, float(h.score))
	if had and pay > 0.0 and a.trophy_score > best: notes.append("Your best %s so far (it was %s)" % [a.sp.name, str(best)])
''')
sub("main.gd", '''"cards": a.get_meta("cards", [])})
	_photograph(a)''', '''"cards": a.get_meta("cards", []), "meat": meat_of(a) if pay > 0.0 else 0.0})
	_photograph(a)''')
sub("main.gd", '''## The trophy photo: taken once per animal''', '''## Boneless meat an animal gives, in kilograms (nothing from predators).
const MEAT := {"deer": 0.36, "elk": 0.38, "moose": 0.38, "bear": 0.3, "turkey": 0.45}
const GIVE_PAY := 0.4                 # what a harvest still pays when the meat is given away: the hide and antlers
static func meat_of(a) -> float: return a.weight_kg * float(MEAT.get(a.sp.base, 0.0))
static func meals(kg: float) -> int: return roundi(kg * 2.2046 * 4.0)          # a quarter pound each

## The trophy photo: taken once per animal''')
sub("main.gd", '''	var img: Image = await Trophy.photo(self, a)
''', '''	if partner != null: partner.visible = false                 # Sam holds the camera
	var img: Image = await Trophy.photo(self, a)
	if partner != null: partner.visible = not partner.away
''')
sub("main.gd", '''	var pay: int = a.get_meta("pay")
	Game.profile.cash = int(Game.profile.cash) + pay
''', '''	var pay: int = a.get_meta("pay"); var gave := 0.0
	if hud.harvest_given and pay > 0: gave = meat_of(a); pay = roundi(pay * GIVE_PAY); Goals.note("meals", meals(gave))
	Game.profile.cash = int(Game.profile.cash) + pay
''')
sub("main.gd", '''"weapon": a.get_meta("weapon", "rifle243"), "photo": a.get_meta("photo", "")})
	if net.active''', '''"weapon": a.get_meta("weapon", "rifle243"), "photo": a.get_meta("photo", ""),
		"clean": a.get_meta("clean", false), "points": a.points, "years": snappedf(a.years, 0.1), "season": Season.id(), "hour": snappedf(world.time_of_day, 0.1), "from": a.get_meta("from", ""), "called": a.get_meta("called", false),
		"tracked": a.hit_pos.distance_to(a.death_pos) if a.hit_pos != null and a.death_pos != null else 0.0, "team": partner != null and partner.mode != "gone", "gave": snappedf(gave, 0.1)})
	if net.active''')
sub("main.gd", '''	hud.show_toast("Harvest recorded · +$%d" % pay if pay >= 0 else''', '''	var told := Goals.check()
	hud.show_toast("You gave %s of meat to the food pantry: about %d meals  ·  +$%d" % [Game.weight(gave), meals(gave), pay] if gave > 0.0 else "Harvest recorded · +$%d" % pay if pay >= 0 else''')
sub("main.gd", '''brings the animals back." % pay, 8.0)
	_resume()''', '''brings the animals back." % pay, 8.0)
	if told != "": hud.show_toast(hud.toast.text + "\\n" + told, 8.0)
	_resume()''')
sub("main.gd", '''		if a.shooter == 0: a.shooter = net.my_id
''', '''		if a.shooter == 0: a.shooter = net.my_id
		if not a.has_meta("from"):
			a.set_meta("from", player.perch.get("kind", "tower") if player.perch != null else ""); a.set_meta("called", animals.tracks.clock - a.came_at < 2.5)
''')
# goals reached outside a harvest
sub("main.gd", '''func _read_tracks(i: int) -> void:
	hud.show_toast(animals.tracks.inspect(i, world.time_of_day), 9.0)
	sfx.ui_click()
''', '''## Something that counts toward a goal: says so when that reaches one.
func tally(what: String) -> void:
	Goals.note(what); _goal_check()
func _goal_check() -> void:
	var told := Goals.check()
	if told != "": hud.show_toast(told if hud.toast_t <= 0.5 else hud.toast.text + "\\n" + told, 8.0); sfx.cash()

func _read_tracks(i: int) -> void:
	hud.show_toast(animals.tracks.inspect(i, world.time_of_day), 9.0)
	sfx.ui_click(); tally("sign")
''')
sub("main.gd", "hud.show_toast(signs.read(s, world.time_of_day), 9.0); sfx.ui_click(); return", 'hud.show_toast(signs.read(s, world.time_of_day), 9.0); sfx.ui_click(); tally("sign"); return')
sub("main.gd", '''	Game.add_sighting(s)
''', '''	Game.add_sighting(s); _goal_check.call_deferred()
''')
sub("main.gd", '''		await cams.read_card(c, hud.cam_view.reading)
''', '''		var bucks := TrailCams.big_bucks(c)
		await cams.read_card(c, hud.cam_view.reading)
		if bucks: tally("cam_buck")
''')
sub("trailcam.gd", "static func pics_of(key: int)", '''## Did a buck with eight points or more walk past since the card was last read?
static func big_bucks(c: Dictionary) -> bool: return c.log.any(func(e): return e.who.any(func(w): return int(w.get("pts", 0)) >= 8 and bool(w.m)))
static func pics_of(key: int)''')
sub("shooting_range.gd", '''	if arrow and tg.kind == "straw": _stick''', '''	if tg.kind == "paper" and int(tg.range) == 100 and tight(tg.holes): grouped.emit()
	if arrow and tg.kind == "straw": _stick''')
sub("shooting_range.gd", "## Fresh paper everywhere", '''signal grouped                       # the last three shots at 100 are within two inches of each other
static func tight(holes: Array) -> bool:
	if holes.size() < 3: return false
	var l := holes.slice(-3)
	return maxf(maxf(l[0].distance_to(l[1]), l[1].distance_to(l[2])), l[0].distance_to(l[2])) <= 2.0

## Fresh paper everywhere''')
sub("main.gd", "	stands = Stands.new(); stands.world = world; add_child(stands)\n", '''	world.structures.range_.grouped.connect(func(): if not Goals.done("group"): tally("group"))
	stands = Stands.new(); stands.world = world; stands.animals = animals; animals.stands = stands; add_child(stands)
''')
sub("main.gd", "\t\t_bring_partner()\n\t\tif Game.lesson != \"\": lesson = Lessons.new()", "\t\t_bring_partner()\n\t\tif Game.lesson == \"\" and not net.active: _goal_check()\n\t\tif Game.lesson != \"\": lesson = Lessons.new()")
# ---- animals: when it last came to a call; decoys
sub("animals.gd", "	var called_n := 0\n", '''	var called_n := 0
	var came_at := -1e9          # the clock when it last set off toward a call or a decoy
	var fooled := false          # it is a decoy that draws it, and keeps its eyes busy
	var decoy_ms := -1000000     # when it last made up its mind about a decoy
''')
sub("animals.gd", "		if sp.base in [\"elk\", \"turkey\"] and male: call_t = rnd.randf_range(2.0, 6.0)        # the bull", '''		if mgr.tracks != null: came_at = mgr.tracks.clock
		fooled = false
		if sp.base in ["elk", "turkey"] and male: call_t = rnd.randf_range(2.0, 6.0)        # the bull''')
sub("animals.gd", "		if doe != null: stim *= 0.6 ", "		if fooled and lure != null: stim *= 0.6                         # its eyes are on the decoy\n		if doe != null: stim *= 0.6 ")
sub("animals.gd", '		if lure != null: return "Coming to the call"', '		if lure != null: return "Coming to the decoy" if fooled else "Coming to the call"')
sub("animals.gd", "	prof.sense = prof.get(\"sense\", 0) + t_sense;", "	_decoys(dt)\n	prof.sense = prof.get(\"sense\", 0) + t_sense;")
sub("animals.gd", "# ------------------------------------------------------------ the saved world\n", '''# ------------------------------------------------------------ decoys
var stands = null
var _decoy_t := 0.0
## An animal that catches sight of a decoy of its own kind may walk over to it: toms nearly always, bucks in the rut mostly.
func _decoys(dt: float) -> void:
	_decoy_t -= dt
	if _decoy_t > 0.0 or stands == null: return
	_decoy_t = 1.0; var now := Time.get_ticks_msec()
	for k in stands.sets:
		var e: Dictionary = stands.sets[k]
		if not Stands.DECOYS.has(e.kind): continue
		var base: String = Stands.DECOYS[e.kind].base; var top: Vector3 = e.pos + Vector3(0, 0.9 if base == "deer" else 0.4, 0)
		for a in deer:
			if a.dead or a.young or a.sp.base != base or a.state != "graze" or a.lure != null or now - a.decoy_ms < 240000: continue
			var d: float = a.global_position.distance_to(e.pos)
			if d > 150.0 or d < 14.0: continue
			var eye: Vector3 = a.global_position + Vector3(0, a.sp.eye_h * a.scale_f, 0)
			if world.terrain_blocks_sight(eye, top) or world.sight_blockers(eye, top) > 1: continue
			a.decoy_ms = now
			if rng.randf() < decoy_odds(a):
				a.come_to(e.pos); a.fooled = true
				a.lure = e.pos + (a.global_position - e.pos).normalized() * a.rnd.randf_range(5.0, 11.0); a.goal = a.lure

static func decoy_odds(a) -> float:
	if a.sp.base == "turkey": return 0.85 if a.male else 0.35
	if a.male: return 0.8 if Season.rut() else 0.25
	return 0.2

## A decoy: the animal's own shape, standing still.
func statue(key: String, at: Vector3, yaw: float) -> Node3D:
	var d := Deer.new(); d.mgr = self; d.world = world; d.sp = SPECIES[key]; d.puppet = true
	d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; add_child(d)
	d.init(false, at, yaw + PI, {"yr": 3.0}); d.posed = "stand"; d.state = "alert"
	return d

# ------------------------------------------------------------ the saved world
''')
# ---- stands: decoys are set up and packed away the same way
sub("stands.gd", "var world\n", '''## Decoys: what stands there, and which animals it speaks to.
const DECOYS := {"doe": {"base": "deer", "gear": "decoy_deer", "name": "doe decoy"}, "hen": {"base": "turkey", "gear": "decoy_turkey", "name": "hen decoy"}}

var world
var animals = null
''')
sub("stands.gd", '+ ("blind" if kind == "blind" else "tree stand")}', '+ what_of(kind)}')
sub("stands.gd", '''		world.obs.add_box(e.pos + Vector3(0, BLIND_H * 0.5, 0), Vector3(BLIND_W, BLIND_H * 0.5 + 0.3, BLIND_W), yaw, Obstacles.WALK, Obstacles.CANVAS, tag)
	else:''', '''		world.obs.add_box(e.pos + Vector3(0, BLIND_H * 0.5, 0), Vector3(BLIND_W, BLIND_H * 0.5 + 0.3, BLIND_W), yaw, Obstacles.WALK, Obstacles.CANVAS, tag)
	elif DECOYS.has(kind):
		if animals == null: node.free(); return false
		e.pos = Vector3(at[0], world.height_at(at[0], at[1]), at[1]); e.base = e.pos; e.reach = 1.7
		add_child(node); e.body = animals.statue(kind_key(kind), e.pos, yaw)
		if kind == "doe": world.obs.add_box(e.pos + Vector3(0, 0.8, 0), Vector3(0.16, 0.3, 0.5), yaw, Obstacles.SHOT, Obstacles.WOOD, tag)
	else:''')
sub("stands.gd", "	sets[k].node.queue_free(); sets.erase(k)\n", '''	sets[k].node.queue_free()
	if sets[k].has("body") and is_instance_valid(sets[k].body): sets[k].body.queue_free()
	sets.erase(k)
''')
sub("stands.gd", '	for kind in ["blind", "stand"]: take(owner, kind)', '	for kind in ["blind", "stand"] + DECOYS.keys(): take(owner, kind)')
sub("stands.gd", "# ------------------------------------------------------------ choosing the place\n", '''static func what_of(kind: String) -> String: return DECOYS[kind].name if DECOYS.has(kind) else ("blind" if kind == "blind" else "tree stand")
## A doe decoy looks like the deer of this reserve.
static func kind_key(kind: String) -> String:
	for k in Reserve.cfg.species: if AnimalManager.SPECIES[k].base == DECOYS[kind].base: return k
	return "deer" if kind == "doe" else "turkey"

## Decoys near the hunter are posed (and sharp); far ones are left as they are.
func update(dt: float, p: Vector3) -> void:
	for k in sets:
		if sets[k].has("body") and is_instance_valid(sets[k].body) and sets[k].pos.distance_to(p) < 90.0: sets[k].body.tick(dt, false)

# ------------------------------------------------------------ choosing the place
## Room for a decoy a few steps in front of the hunter? [x, z, yaw], or why not.
func decoy_spot(p: Vector3, yaw: float):
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var q := p + f * 2.2
	if world.height_at(q.x, q.z) < world.WATER_LEVEL + 0.1: return "Too wet here for a decoy."
	if world.obs.near(q.x, q.z, 0.6): return "No room here for the decoy: something solid is in the way."
	if world.slope_at(q.x, q.z) > 0.35: return "Too steep here for the decoy."
	return [q.x, q.z, yaw + PI * 0.5]                    # side on, so it shows from far off

''')
sub("stands.gd", 'var c: Vector3 = e.pos if e.kind == "blind" else e.base', 'var c: Vector3 = e.pos if e.kind == "blind" or DECOYS.has(e.kind) else e.base')
sub("main.gd", "		if cams != null: cams.update(dt)\n", "		if cams != null: cams.update(dt)\n		stands.update(dt, player.global_position)\n")
sub("main.gd", '''		elif near_hide != null:
			_offer(''', '''		elif near_hide != null and Stands.DECOYS.has(near_hide.kind):
			_offer("Pick up the %s" % Stands.what_of(near_hide.kind) if near_hide.owner == 0 else near_hide.name)
		elif near_hide != null:
			_offer(''')
sub("main.gd", '''	if hide != null:
		if hide.kind == "stand" and not clipped:''', '''	if hide != null and Stands.DECOYS.has(hide.kind):
		if hide.owner == 0: _set_up()
		return
	if hide != null:
		if hide.kind == "stand" and not clipped:''')
sub("main.gd", 'hud.show_toast("You pack up the %s." % ("blind" if by.kind == "blind" else "tree stand"), 3.0); return', 'near_hide = null; point_t = 0.0; hud.show_toast("You pack up the %s." % Stands.what_of(by.kind), 3.0); return')
sub("main.gd", '''	if not Game.owns("blind") and not Game.owns("treestand") and not Game.owns("trailcam"):
		hud.show_toast("You have nothing to set up. The outfitter sells a ground blind, a tree stand and trail cameras.", 4.0); return
''', '''	if not _has_gear():
		hud.show_toast("You have nothing to set up. The outfitter sells a ground blind, a tree stand, trail cameras and decoys.", 4.0); return
	if Stands.DECOYS.has(only): _put_decoy(only); return
''')
sub("main.gd", '''	if only == "cam" or (only == "" and left > 0):               # more than one thing to put up: ask which
''', '''	var fakes := decoys_left()
	if only == "cam" or (only == "" and (left > 0 or fakes.size())):               # more than one thing to put up: ask which
''')
sub("main.gd", '''		if only == "cam" or ask.is_empty(): _put_cam(); return
		ask.append(["Put up a trail camera (%d left)" % left, _set_up.bind("cam")]); ask''', '''		if only == "cam" or (ask.is_empty() and fakes.is_empty()): _put_cam(); return
		if left > 0: ask.append(["Put up a trail camera (%d left)" % left, _set_up.bind("cam")])
		for k in fakes: ask.append(["Set out the %s" % Stands.what_of(k), _set_up.bind(k)])
		if ask.size() == 1: ask[0][1].call(); return
		ask''')
sub("main.gd", '''func _put_cam() -> void:
''', '''func _has_gear() -> bool: return ["blind", "treestand", "trailcam", "decoy_deer", "decoy_turkey"].any(func(x): return Game.owns(x))
## Decoys in the pack that some animal on this reserve would look at.
func decoys_left() -> Array:
	return Stands.DECOYS.keys().filter(func(k): return Game.owns(Stands.DECOYS[k].gear) and not stands.sets.has(Stands.key(0, k)) and Reserve.cfg.species.keys().any(func(s): return AnimalManager.SPECIES[s].base == Stands.DECOYS[k].base))
func _put_decoy(kind: String) -> void:
	var at = stands.decoy_spot(player.global_position, player.yaw)
	if at is String: hud.show_toast(at, 4.0); return
	if not stands.put(0, kind, at): return
	_save_hide(kind, at); sfx.footstep(0.5, false); point_t = 0.0
	hud.show_toast("The doe decoy is out. Bucks that see it come closer, most of all in the rut. Get downwind of it, 20 to 40 %s off." % Game.unit() if kind == "doe" else "The hen decoy is out. Toms that see it come strutting in. Sit against a tree 20 to 30 %s off and don't move." % Game.unit(), 6.0)

func _put_cam() -> void:
''')
sub("main.gd", '(near_hide != null or near_cam != null or Game.owns("blind") or Game.owns("treestand") or Game.owns("trailcam"))', '(near_hide != null or near_cam != null or _has_gear())')
# ---- the store
sub("catalog.gd", '	"scope_pro": {"name": "5-25x56', '''	"decoy_deer": {"name": "Doe Decoy", "price": 240, "desc": "A life-size doe that stands where you put it with {set_up}. Bucks that see it within about 150 m walk over, most of all in the rut, and watch it instead of you."},
	"decoy_turkey": {"name": "Hen Turkey Decoy", "price": 130, "desc": "Set it out with {set_up} in an open spot. Toms that see it come strutting in, and keep their eyes on it. Goes well with the gobble call."},
	"scope_pro": {"name": "5-25x56''')
sub("catalog.gd", '{"cat": "Calls & Scent", "ids": ["call_deer", "call_grunt", "rattle", "call_elk", "call_turkey", "call_predator", "ecaller", "scent_spray"]}', '{"cat": "Calls, Decoys, Scent", "ids": ["call_deer", "call_grunt", "rattle", "call_elk", "call_turkey", "call_predator", "ecaller", "decoy_deer", "decoy_turkey", "scent_spray"]}')
sub("controls.gd", '"Set up or pack up a blind, tree stand or trail camera"', '"Set up or pack up a blind, tree stand, decoy or trail camera"')
# ---- screens: two ways to finish a harvest, and the Goals page
sub("hud.gd", '''	b.pressed.connect(func(): harvest_panel.visible = false; harvest_closed.emit())
''', '''	b.pressed.connect(func(): harvest_given = false; harvest_panel.visible = false; harvest_closed.emit())
	give_btn = Button.new(); v.add_child(give_btn)
	give_btn.pressed.connect(func(): harvest_given = true; harvest_panel.visible = false; harvest_closed.emit())
	give_btn.tooltip_text = "Many states have programs like this: hunters bring in a deer, and a butcher prepares it for food banks."
''')
sub("hud.gd", "func show_harvest(info: Dictionary) -> void:\n", '''var harvest_given := false             # the hunter gave the meat to the food pantry
var give_btn: Button
func show_harvest(info: Dictionary) -> void:
	harvest_given = false; var meat: float = info.get("meat", 0.0); give_btn.visible = meat > 0.0
	if meat > 0.0: give_btn.text = "Give the meat to a food pantry: about %d meals  (+$%d)" % [get_parent().meals(meat), roundi(info.pay * get_parent().GIVE_PAY)]
''')
sub("hud.gd", "	lodge_tabs.tab_changed.connect(func(_i): _render_lodge())\n", '''	var gsc := ScrollContainer.new(); gsc.follow_focus = true; gsc.name = "Goals"; gsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; lodge_tabs.add_child(gsc)
	goals_box = VBoxContainer.new(); goals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; goals_box.add_theme_constant_override("separation", 8); gsc.add_child(goals_box)
	lodge_tabs.tab_changed.connect(func(_i): _render_lodge())
''')
sub("hud.gd", "	if lodge_tabs.current_tab == 5: _render_cams()\n", "	if lodge_tabs.current_tab == 5: _render_cams()\n	if lodge_tabs.current_tab == 6: _render_goals()\n")
sub("hud.gd", "func _render_trophies() -> void:\n", '''var goals_box: VBoxContainer
const DONE := Color(0.56, 0.82, 0.48)
func _render_goals() -> void:
	Goals.check()
	for c in goals_box.get_children(): goals_box.remove_child(c); c.queue_free()
	var nx := Goals.next_rank()
	goals_box.add_child(_label(Goals.rank(), 24, ACCENT))
	goals_box.add_child(_label("%d of %d goals reached%s" % [Goals.count(), Goals.LIST.size(), "" if nx.is_empty() else "  ·  %d more for the title %s" % [int(nx[0]) - Goals.count(), nx[1]]], 15, MUTED))
	var gave := Goals.counted("meals")
	if gave > 0: goals_box.add_child(_label("Meat for about %s meals given to the food pantry" % _money(gave), 15, DONE))
	for i in Goals.GROUPS.size():
		goals_box.add_child(_label("%s   ($%d each)" % [Goals.GROUPS[i], Goals.PAY[i]], 19, ACCENT))
		var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8); goals_box.add_child(grid)
		for g in Goals.LIST:
			if int(g[1]) != i: continue
			var ok := Goals.done(g[0]); var need := Goals.need(g); var have := mini(Goals.have(g[0]), need)
			var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.custom_minimum_size = Vector2(440, 0); grid.add_child(box)
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.3, 0.5, 0.25, 0.28) if ok else Color(1, 1, 1, 0.05); sb.set_content_margin_all(9); sb.set_corner_radius_all(4)
			if ok: sb.border_color = DONE; sb.border_width_left = 4
			box.add_theme_stylebox_override("panel", sb)
			var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 1); box.add_child(v)
			var top := HBoxContainer.new(); v.add_child(top)
			var name := _label(g[2], 16, Color.WHITE if ok else Color(0.88, 0.9, 0.88)); name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(name)
			top.add_child(_label("Done" if ok else ("%s of %s" % [_money(have), _money(need)] if need > 1 else ""), 14, DONE if ok else MUTED))
			var what := _label(g[3], 13, MUTED); what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(what)

func _render_trophies() -> void:
''')
sub("hud.gd", '''	bank_lbl.text = "Bank: $%s · %d harvest%s" % [_money(Game.profile.cash), n, "" if n == 1 else "s"]''', '''	bank_lbl.text = "%s · Bank: $%s · %d harvest%s" % [Goals.rank(), _money(Game.profile.cash), n, "" if n == 1 else "s"]''')
sub("hud.gd", '''				if pt.what == "blind": draw_colored_polygon''', '''				if Stands.DECOYS.has(pt.what): draw_circle(q, 4.5, leaf); draw_line(q + Vector2(0, 4), q + Vector2(0, 9), leaf, 2.0)
				elif pt.what == "blind": draw_colored_polygon''')
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
print("ok", list(files))
