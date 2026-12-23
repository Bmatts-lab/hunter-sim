extends PanelContainer
class_name Guide
## The guided first hunt: one thing at a time, from the lodge door to the harvest, on an ordinary reserve with ordinary
## deer (they notice him a little less while it lasts). If the herd runs, the guide says why and finds another.

const TITLES := ["Walk", "Mind the wind", "Go quietly", "Find them", "Pick one", "Take the shot", "Follow up", "Harvest", "That's a hunt"]

var m                            # the main scene
var step := 0
var deer = null                  # the one he is led to
var _lbl: Label
var _head: Label
var _from := Vector3.ZERO
var _t := 0.0
var _harvests := 0
var _fired := 0
var _shown := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT); position = Vector2(16, 112); custom_minimum_size.x = 340
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.07, 0.06, 0.88); sb.border_color = HUD.ACCENT; sb.border_width_left = 4; sb.set_content_margin_all(14); add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); add_child(v)
	_head = Label.new(); _head.add_theme_font_size_override("font_size", 14); _head.add_theme_color_override("font_color", HUD.ACCENT); v.add_child(_head)
	_lbl = Label.new(); _lbl.add_theme_font_size_override("font_size", 17); _lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl.custom_minimum_size.x = 312; v.add_child(_lbl)
	_from = m.player.global_position; _harvests = Game.profile.harvests.size()

## The nearest calm deer that isn't too close to the start: a buck if there is one in the herd.
func _choose() -> void:
	var p: Vector3 = m.player.global_position; var list := []; deer = null
	for d in m.animals.deer:
		if d.dead or d.young or d.sp.base != "deer" or not d.state in ["graze", "alert"]: continue
		list.append([absf(d.global_position.distance_to(p) - 260.0) + (0.0 if d.male else 90.0) + m.world.density_at(d.global_position.x, d.global_position.z) * 150.0, d])
	if list.is_empty(): return
	list.sort_custom(func(x, y): return x[0] < y[0])
	# the first one that can be reached from downwind; if none can (hardly ever), the nearest
	for e in list:
		var at = _mark(e[1].global_position)
		if at != null: deer = e[1]; m.waypoint = Vector3(at.x, 0, at.z); return
	deer = list[0][1]; m.waypoint = Vector3(deer.global_position.x, 0, deer.global_position.z)

## Where to come at them from: some 90 m off, on the side the wind blows to, on dry and walkable ground.
func _mark(p: Vector3):
	var down := Vector3(m.wind.dir.x, 0, m.wind.dir.z).normalized()
	for far in [90.0, 75.0, 110.0]:
		for off in [0.0, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 0.95, -0.95]:
			var at: Vector3 = p + down.rotated(Vector3.UP, off) * far
			if m.world.in_bounds(at.x, at.z, 60.0) and m.world.height_at(at.x, at.z) > 0.8 and m.world.slope_at(at.x, at.z) < 0.3: return at
	return null

func _go(to: int) -> void:
	step = to; _t = 0.0; m.sfx.play("beep", -14.0, 1.3)

func _gap() -> float: return deer.global_position.distance_to(m.player.global_position) if deer != null and is_instance_valid(deer) else INF
func _to(p) -> float: return Vector2(p.x - m.player.global_position.x, p.z - m.player.global_position.z).length() if p != null else INF

func update(dt: float) -> void:
	_t += dt
	visible = m.playing
	var p = m.player; var ws = m.weapons; var hit = null
	for s in m.animals.deer: if s.hit_pos != null and (hit == null or not s.dead): hit = s
	if Game.profile.harvests.size() > _harvests and step < 8: _go(8)
	elif hit != null and step in range(1, 6): _go(6); deer = hit
	elif step in range(1, 6) and (deer == null or not is_instance_valid(deer) or deer.dead or (deer.state == "flee" and _t > 2.0)):
		var again: bool = deer != null; _choose()
		if deer == null: _say("The herds here have all been shot at or run off. Reset game, on the main menu, brings the animals back."); return
		if again: _go(2); m.hud.show_toast("They ran. It happens to everybody: slower next time, with the wind in your face. There is another herd at the new mark.", 7.0)
	match step:
		0:
			_say("Use {steer} to walk, and look around with %s." % ("the right stick" if Controls.by_pad and not Controls.one_stick() else ("the stick" if Controls.by_pad else "the mouse")))
			if p.global_position.distance_to(_from) > 7.0: _choose(); _go(1)
		1:
			_say("The arrow at the top right shows where your scent drifts. Deer smell you long before they see you, so come at them with that arrow pointing back at you. The orange mark on the compass leads to a good spot: turn until it is in the middle, and walk to it.")
			if _t > 9.0 and (_to(m.waypoint) < 160.0 or _t > 30.0): _go(2)
		2:
			_say("The deer are %s away. Follow the orange mark on the compass, and stop running well before you get there: every step you run is heard." % Game.dist(_gap()))
			if _to(m.waypoint) < 25.0 or _gap() < 115.0: _go(3)
		3:
			_say("Close now. Crouch with {crouch} and go slowly. The bars at the bottom left show how much they hear and see of you. Then take your binoculars ({binos}), and look through them with {aim}.")
			if ws.current.kind == "binoculars" and ws.aim_blend > 0.9: _go(4)
		4:
			_say("Look for a deer. Put it in the middle and the binoculars tell you what it is, how far, and what it is doing. Fawns are protected. If a deer stares at you, stay still until it looks away.")
			if m._animal_at() != null and ws.current.kind == "binoculars" and ws.aim_blend > 0.9 and _t > 2.0: _go(5)
		5:
			_say("Back to your gun ({binos}). Get within about 100 yards. Wait until the deer stands broadside, then aim ({aim}) just behind its front leg, a third of the way up. Hold your breath ({hold}) and press {fire}.")
			if ws.shots_fired != _fired and _fired > 0 and _t > 3.0 and hit == null and ws.projectiles.is_empty(): _say("Missed, it seems. Always go and look for blood anyway.")
		6:
			if hit == null: _go(2); return
			if hit.dead and hit.has_meta("found"): _go(7)
			_say("You hit it. Remember where it stood: there is a pink X on the compass and the map. A good hit drops it nearby within a minute. Go to the X, look for red on the ground, and press {interact} by it to read what you hit. Then follow it." if not (hit.dead and _to(hit.global_position) < 60.0) else "It is down, close by. Walk up to it from behind.")
			m.waypoint = null
		7:
			_say("There it is. Walk up to it and press {interact} to harvest it.")
		8:
			_say("Well done! You are paid for every harvest: more for a clean shot, and more for a big one. The lodge sells better gear. Bucks with heavy antlers are the old ones, and they are worth the wait. Good hunting.")
			if _t > 16.0: finish()
	_fired = ws.shots_fired

func _say(t: String) -> void:
	t = Controls.t(t.replace("{hold}", "{breath}" if Controls.by_pad else "{run}"))
	var h := "FIRST HUNT  ·  %d of %d  ·  %s" % [step + 1, TITLES.size(), TITLES[step]]
	if t == _shown and _head.text == h: return
	_shown = t; _lbl.text = t; _head.text = h; reset_size()

func finish() -> void:
	Game.profile.guided = true; Game.save_profile(); m.guide = null; m._apply_gear(); queue_free()
