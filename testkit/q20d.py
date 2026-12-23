from pl import F
# ================================================================ store
f = F('catalog.gd')
f.rep('"name": "Harris Bipod"', '"name": "Folding Bipod"')
f.rep('''	"call_elk": {"name": "Elk Bugle Tube"''', '''	"call_grunt": {"name": "Grunt Call", "price": 110, "desc": "Talks like a buck. In the rut, bucks within about 230 m come to see who it is; at other times only now and then."},
	"rattle": {"name": "Rattling Antlers", "price": 160, "desc": "A pair of shed antlers to knock together, like two bucks fighting. In the rut it can bring a mature buck from 450 m away, in a hurry. Does and young bucks keep clear."},
	"call_elk": {"name": "Elk Bugle Tube"''')
f.rep('''	"suppressor": {"name": "Rifle Suppressor"''', '''	"trailcam": {"name": "Trail Cameras (set of four)", "price": 680, "desc": "Strap one to a tree, or stand it on its stake, with {set_up}. It takes a picture of every animal that walks past, with the time and temperature, also while you sleep. Walk back and press {interact} to look through them. Best at water, on the edge of a meadow, and over a scrape."},
	"suppressor": {"name": "Rifle Suppressor"''')
f.rep('"ids": ["call_deer", "call_elk",', '"ids": ["call_deer", "call_grunt", "rattle", "call_elk",')
f.rep('''	{"cat": "Stands & Blinds", "ids": ["blind", "treestand"]},''', '''	{"cat": "Stands & Cameras", "ids": ["blind", "treestand", "trailcam"]},''')
f.save()

# ================================================================ belt
f = F('weapons.gd')
f.rep('''	for cid in ["call_deer", "call_elk", "call_turkey", "call_predator", "ecaller"]:
		if Game.owns(cid): items.append({"kind": "call", "id": cid, "name": {"call_deer": "Deer Call",''', '''	for cid in CALLS:                                          # only the calls something here will answer
		if Game.owns(cid) and Reserve.cfg.species.keys().any(func(k): return AnimalManager.SPECIES[k].base in CALLS[cid]): items.append({"kind": "call", "id": cid, "name": {"call_deer": "Deer Call", "call_grunt": "Grunt Call", "rattle": "Antlers",''')
f.rep('''func rebuild() -> void:
''', '''const CALLS := {"call_deer": ["deer"], "call_grunt": ["deer"], "rattle": ["deer"], "call_elk": ["elk"], "call_turkey": ["turkey"], "call_predator": ["coyote", "fox", "bobcat"], "ecaller": ["coyote", "fox", "bobcat"]}
func rebuild() -> void:
''')
f.rep('''			if it.id == "call_elk": m.rotation.x = lerpf(0.5, -0.3, lift)
''', '''			if it.id == "call_elk": m.rotation.x = lerpf(0.5, -0.3, lift)
			if it.id == "rattle":                              # the two halves swing together and apart
				m.position = Vector3(0.0, lerpf(-0.2, -0.13, lift) + bob, lerpf(-0.42, -0.4, lift)) + low; m.rotation = Vector3(0.25, 0, 0)
				var hit := absf(sin(use_t * 13.0)) * lift
				for s in [-1.0, 1.0]:
					var x := Transform3D(Basis(Vector3(0, 0, 1), s * 0.5 * hit) * Basis(Vector3.RIGHT, 0.25 * hit * s), Vector3(-s * 0.07 * hit, 0.01 * hit, 0))
					px["a%d" % int(s)] = x; (m.get_node("a%d" % int(s)) as Node3D).transform = x
''')
f.save()

f = F('fp_grips.gd')
f.rep('''	"ecaller": {"R": {''', '''	"call_grunt": {"R": {"p": Vector3(0.005, -0.017, -0.02), "f": Vector3(-0.8, 0.15, -0.5), "n": Vector3(0.1, 1, 0)}},
	"rattle": {
		"R": {"p": Vector3(0.13, -0.075, 0.03), "f": Vector3(-0.35, 0.25, -0.9), "n": Vector3(-0.9, 0.3, 0.3), "curl": FIST, "free": true, "part": "a1"},
		"L": {"p": Vector3(-0.13, -0.075, 0.03), "f": Vector3(0.35, 0.25, -0.9), "n": Vector3(0.9, 0.3, 0.3), "curl": FIST, "free": true, "part": "a-1"}},
	"ecaller": {"R": {''')
f.save()

f = F('viewmodels.gd')
f.rep('''		"call_predator": return finish(_predator_call())
''', '''		"call_predator": return finish(_predator_call())
		"call_grunt": return finish(_grunt_call())
		"rattle": return finish(_rattle())
''')
f.rep('''## Electronic predator caller: a camo speaker box''', '''## Grunt call: a dark barrel with a short ribbed hose.
static func _grunt_call() -> Node3D:
	var r := Node3D.new(); var black := mat(Color(0.035, 0.035, 0.035), 0.55)
	cyl(r, 0.0135, 0.0135, 0.075, Vector3(0, 0, 0.0), mat(Color(0.2, 0.15, 0.09), 0.5), "z", 20)
	cyl(r, 0.0095, 0.0115, 0.03, Vector3(0, 0, 0.05), black, "z", 16)
	for k in 11: cyl(r, 0.0165 if k % 2 == 0 else 0.0138, 0.0165 if k % 2 == 0 else 0.0138, 0.0075, Vector3(0, 0, -0.042 - k * 0.0072), black, "z", 18)
	cyl(r, 0.019, 0.0165, 0.012, Vector3(0, 0, -0.126), black, "z", 18)
	return r

## Two shed antlers, one for each hand, beams up and tines toward each other.
static func _rattle() -> Node3D:
	var r := Node3D.new()
	for s in [-1.0, 1.0]:
		var part := Node3D.new(); part.name = "a%d" % int(s); r.add_child(part)
		var mi := MeshInstance3D.new(); mi.mesh = Antlers.shed(s); part.add_child(mi)
		mi.transform = Transform3D(Basis(Vector3.UP, s * 0.5) * Basis(Vector3(0, 0, 1), s * 0.55), Vector3(s * 0.13, -0.09, 0.03)).scaled_local(Vector3.ONE * 0.85)
	return r

## Electronic predator caller: a camo speaker box''')
f.save()

f = F('antlers.gd')
f.rep('''static func _build(style: String, n: int, variant: int) -> ArrayMesh:
''', '''## One side of a good whitetail rack, its burr at the origin: a shed antler.
static func shed(side: float) -> ArrayMesh:
	_thick = 1.15; _long = 1.1
	return _build("typical", 5, 1, [side], Vector3.ZERO)

static func _build(style: String, n: int, variant: int, sides := [1.0, -1.0], at := Vector3(PEDICLE_X, 0.0, 0.0)) -> ArrayMesh:
''')
f.rep('''	for side in [1.0, -1.0]:
		rng.seed''', '''	for side in sides:
		rng.seed''')
f.rep('var base := Vector3(PEDICLE_X * side, 0.0, 0.0)', 'var base := Vector3(at.x * side, at.y, at.z)')
f.save()

# ================================================================ sound
f = F('audio.gd')
f.rep('''	streams.distress = _distress()
''', '''	streams.distress = _distress()
	for i in 3: streams["grunt_%d" % i] = _grunt(i)
	for i in 2: streams["rattle_%d" % i] = _antlers(i)
''')
f.rep('''## A boot in snow:''', '''## A buck's grunt: a slow, raspy flutter of the voice through a deep throat, half a second or so.
func _grunt(k: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 410 + k
	var dur: float = [0.5, 0.72, 0.42][k]; var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n)
	var next := 0.0; var push := 0.0; var a1 := 0.0; var a2 := 0.0; var b1 := 0.0; var b2 := 0.0; var lp := 0.0
	var f1 := 310.0; var f2 := 860.0; var q1 := exp(-PI * 95.0 / RATE); var q2 := exp(-PI * 160.0 / RATE)
	for i in n:
		var t := float(i) / RATE; var u := t / dur
		if t >= next:                                          # each flap of the voice, about fifty a second, never quite even
			push = r.randf_range(0.75, 1.0); next += 1.0 / (lerpf(58.0, 44.0, u) * r.randf_range(0.93, 1.07))
		push *= exp(-900.0 / RATE)
		var src := push + r.randf_range(-1.0, 1.0) * 0.12 * push + r.randf_range(-1.0, 1.0) * 0.012
		var o1 := src + 2.0 * q1 * cos(TAU * f1 / RATE) * a1 - q1 * q1 * a2; a2 = a1; a1 = o1         # throat and mouth
		var o2 := src + 2.0 * q2 * cos(TAU * f2 / RATE) * b1 - q2 * q2 * b2; b2 = b1; b1 = o2
		lp += (o1 * 0.045 + o2 * 0.022 - lp) * 0.35
		out[i] = lp * minf(1.0, t / 0.05) * (1.0 - smoothstep(0.72, 1.0, u))
	return _even(out, 0.8)

## Two racks knocked and ground together: hard, dry clacks of bone in bursts, with a scrape between.
func _antlers(k: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 77 + k * 9
	var n := int(2.6 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var t := 0.05
	while t < 2.2:
		for hit in r.randi_range(2, 5):
			var at := int(t * RATE); var g := r.randf_range(0.35, 1.0)
			for f in [r.randf_range(900.0, 1300.0), r.randf_range(1900.0, 2700.0), r.randf_range(3300.0, 4600.0)]:
				var fall := r.randf_range(75.0, 130.0) * (0.6 + f / 3000.0); var amp: float = g * 700.0 / f
				for i in int(0.07 * RATE):
					if at + i < n: out[at + i] += sin(TAU * f * i / RATE) * exp(-fall * i / RATE) * amp
			for i in int(0.004 * RATE): if at + i < n: out[at + i] += r.randf_range(-1.0, 1.0) * g * 0.5
			t += r.randf_range(0.035, 0.11)
		var s0 := int(t * RATE); var len := int(r.randf_range(0.08, 0.2) * RATE); var lp := 0.0            # tines sliding past each other
		for i in len:
			var w := r.randf_range(-1.0, 1.0); lp += (w - lp) * 0.5
			if s0 + i < n: out[s0 + i] += (w - lp) * 0.16 * sin(PI * i / len) * (0.6 + 0.4 * sin(i * 0.02))
		t += r.randf_range(0.12, 0.34)
	return _even(out, 0.85)

func _even(s: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var top := 0.001
	for v in s: top = maxf(top, absf(v))
	for i in s.size(): s[i] *= peak / top
	return _wav(s)

## A boot in snow:''')
f.rep('''	elif id == "call_predator": play("distress", -5.0, rng.randf_range(0.95, 1.05))
''', '''	elif id == "call_predator": play("distress", -5.0, rng.randf_range(0.95, 1.05))
	elif id == "call_grunt": play("grunt_%d" % (rng.randi() % 3), -7.0, rng.randf_range(0.94, 1.06))
	elif id == "rattle": play("rattle_%d" % (rng.randi() % 2), -6.0, rng.randf_range(0.96, 1.05))
''')
f.rep('''		"yip": play_at("coyote"''', '''		"grunt": play_at("grunt_%d" % (rng.randi() % 3), pos, -6.0, 200.0, 0.0, 18.0, rng.randf_range(0.9, 1.1))
		"yip": play_at("coyote"''')
f.save()

# ================================================================ screen
f = F('hud.gd')
f.rep('''var start_btn: Button
''', '''var start_btn: Button
var season_pick: OptionButton
var cam_view: CamView           # a trail camera's pictures
''')
f.rep('''	menu_main.add_child(start_btn)
	start_btn.pressed.connect(''', '''	var go := HBoxContainer.new(); go.add_theme_constant_override("separation", 10); menu_main.add_child(go)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; go.add_child(start_btn)
	season_pick = OptionButton.new(); season_pick.custom_minimum_size = Vector2(214, 0); go.add_child(season_pick)
	for s in Season.ORDER: season_pick.add_item(Season.DEFS[s].name)
	season_pick.item_selected.connect(func(i): Game.settings.season = Season.ORDER[i]; Game.save_settings(); settings_changed.emit(); _refresh_reserves())
	start_btn.pressed.connect(''')
f.rep('''	if left.size() == 2: sub_lbl.text += "  ·  %d of %d animals left" % [int(left[0]), int(left[1])]
''', '''	if left.size() == 2: sub_lbl.text += "  ·  %d of %d animals left" % [int(left[0]), int(left[1])]
	season_pick.visible = Game.lesson == ""; season_pick.selected = Season.ORDER.find(Season.id())
	season_pick.disabled = Season.host != ""; season_pick.tooltip_text = "The host's season" if Season.host != "" else str(Season.def().about)
''')
f.rep('''	if viewer.visible or quick.visible: return null
	for p in [harvest_panel,''', '''	if viewer.visible or quick.visible: return null
	for p in [cam_view, harvest_panel,''')
f.rep('''			elif pt.kind == "range":
				draw_circle(q, 6, Color(0.95, 0.9, 0.75));''', '''			elif pt.kind == "cam":
				draw_rect(Rect2(q - Vector2(6, 4), Vector2(12, 9)), Color(0.1, 0.12, 0.1)); draw_rect(Rect2(q - Vector2(6, 4), Vector2(12, 9)), Color(0.75, 0.85, 1.0), false, 1.5); draw_circle(q + Vector2(0, 0.5), 2.2, Color(0.75, 0.85, 1.0))
				if zoom >= 2.0: draw_string(font, q + Vector2(9, 4), pt.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.88, 1.0))
			elif pt.kind == "range":
				draw_circle(q, 6, Color(0.95, 0.9, 0.75));''')
f.rep('''id in ["blind", "treestand"] else "")''', '''id in ["blind", "treestand", "trailcam"] else "")''')
f.rep('''	lodge_tabs.tab_changed.connect(''', '''	var csc := ScrollContainer.new(); csc.follow_focus = true; csc.name = "Trail Cameras"; csc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; lodge_tabs.add_child(csc)
	cams_box = VBoxContainer.new(); cams_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cams_box.add_theme_constant_override("separation", 10); csc.add_child(cams_box)
	lodge_tabs.tab_changed.connect(''')
f.rep('''	if lodge_tabs.current_tab == 3: _render_journal()
''', '''	if lodge_tabs.current_tab == 3: _render_journal()
	if lodge_tabs.current_tab == 5: _render_cams()
''')
f.rep('''# ------------------------------------------------------------------ wildlife journal
''', '''# ------------------------------------------------------------------ trail cameras
var cams_box: VBoxContainer
## What each camera on this reserve has seen, the newest place first.
func _render_cams() -> void:
	for c in cams_box.get_children(): cams_box.remove_child(c); c.queue_free()
	var up := {}
	for c in Game.profile.get("cams", {}).get(Reserve.id, []): up[int(c.key)] = c
	var by := {}
	for p in TrailCams._pics():
		if not by.has(int(p.key)): by[int(p.key)] = []
		by[int(p.key)].append(p)
	cams_box.add_child(_label("%s: %d of %d cameras out" % [Reserve.cfg.name, up.size(), TrailCams.MOST if Game.owns("trailcam") else 0], 20, ACCENT))
	var say := "Every place you have had a camera here. The bars show the hours at which animals passed: be there then."
	if not Game.owns("trailcam"): say = "The outfitter sells a set of four trail cameras. Put them where animals walk, and they show you who comes by, and when."
	elif by.is_empty(): say = "No pictures yet. In the field, {set_up} puts a camera up. Try the edge of a meadow, the water, or a scrape, then rest until morning and go and look."
	var l := _label(Controls.t(say), 14, MUTED); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(900, 0); cams_box.add_child(l)
	var keys := by.keys(); keys.sort(); keys.reverse()
	for k in keys:
		var list: Array = by[k]; var last: Dictionary = list[-1]
		var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 14); cams_box.add_child(head)
		var t := _label("Camera %s   ·   %s%s" % [last.cam, last.place, "" if up.has(k) else "   (taken down)"], 17); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(t)
		var b := Button.new(); b.text = "Look through %d picture%s" % [list.size(), "" if list.size() == 1 else "s"]; head.add_child(b)
		b.pressed.connect(func(): cam_view.open("Trail camera %s   ·   %s" % [last.cam, last.place], list))
		var bars := CamView.Hours.new(); bars.pics = list; bars.custom_minimum_size = Vector2(620, 64); cams_box.add_child(bars)

# ------------------------------------------------------------------ wildlife journal
''')
f.rep('''	root.add_child.call_deferred(viewer)
''', '''	root.add_child.call_deferred(viewer)
	cam_view = CamView.new(); root.add_child.call_deferred(cam_view)
''')
f.rep('Calls and scent spray appear on your belt after the Scout.', 'Calls and scent spray appear on your belt after the Scout, but only the calls something on this reserve answers to.')
f.save()
print('store, belt, sound and screen done')
