import re, sys
R = "E:/Claude/hunter-godot/project/scripts/"
files = {}
def load(f):
    if f not in files: files[f] = open(R + f, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    return files[f]
def sub(f, old, new, n=1):
    s = load(f); c = s.count(old)
    if c != n: print("!!", f, "found", c, "of", n, ":", old[:90]); sys.exit(1)
    files[f] = s.replace(old, new)

# ---- partner: real footsteps, plain comment
s = load("partner.gd")
i = s.index("\t\tif gap < 30.0: sfx.play_at("); j = s.index("\n", i)
files["partner.gd"] = s[:i] + '\t\tif gap < 30.0 and not m.passing: sfx.partner_step(pos, world.density_at(pos.x, pos.z))' + s[j:]
sub("partner.gd", "          # goes round on the side the wind blows from him to nobody", "          # goes round on the downwind side, so the game doesn't smell it coming")
sub("audio.gd", "## Positional one-shot. `unit`", '''## A hunting partner's step.
func partner_step(pos: Vector3, forest: float) -> void:
	var n := "step_leaf_%d" % (rng.randi() % 5) if rng.randf() < forest * 1.3 else "step_grass_%d" % (rng.randi() % 8)
	if ground_snow > 0.45: n = "step_snow_%d" % (rng.randi() % 4)
	play_at(n, pos, -15.0, 40.0, 0.0, 4.0, rng.randf_range(0.9, 1.05))

## Positional one-shot. `unit`''')

# ---- controls
sub("controls.gd", '{"id": "chat", "name": "Chat (multiplayer)", "key": ["k:84"]},', '''{"id": "pass_time", "name": "Let time pass while you sit still", "key": ["k:80"]},
	{"id": "chat", "name": "Talk to your partner (alone) or chat (multiplayer)", "key": ["k:84"]},''')

# ---- main: the partner
sub("main.gd", "var breath: Breath\n", "var breath: Breath\nvar partner: Partner = null  # Sam, on a hunt alone\n")
sub("main.gd", "\tif weapons: weapons.base_fov = Game.settings.fov\n", "\tif weapons: weapons.base_fov = Game.settings.fov; _bring_partner()\n")
sub("main.gd", "\t\tif Game.lesson != \"\": lesson = Lessons.new()", "\t\t_bring_partner()\n\t\tif Game.lesson != \"\": lesson = Lessons.new()")
sub("main.gd", '''		if net.active: net.send_shot(o, loud, kind))
''', '''		if partner != null: partner.shot_past(o, -weapons.global_transform.basis.z)
		if net.active: net.send_shot(o, loud, kind))
''')
sub("main.gd", "\t\tanimals.update(dt, player, wind, net.remote_hunters() if net.is_host else [])\n",
    "\t\tif partner != null: partner.think(dt)\n\t\tanimals.update(dt, player, wind, others() if not net.is_client() else [])\n\t\tif passing: _pass_time(dt)\n")
sub("main.gd", "\t\tfor rh in net.remote_hunters(): Thermal.mark", "\t\tfor rh in others(): Thermal.mark")
sub("main.gd", "\tfor h in net.remote_hunters(): out.append({\"name\": h.pname", "\tfor h in others(): out.append({\"name\": h.pname")
sub("main.gd", "\tif net:\n\t\tfor h in net.remote_hunters():", "\tif net:\n\t\tfor h in others():")
sub("trailcam.gd", "m.net.remote_hunters()", "m.others()")
sub("main.gd", "\telif e.is_action_pressed(\"chat\") and net.active and not hud.chat_open:\n\t\thud.open_chat(); get_viewport().set_input_as_handled()\n",
    '''	elif e.is_action_pressed("chat") and net.active and not hud.chat_open:
		hud.open_chat(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("chat") and playing and partner != null and not hud.quick.visible: hud.quick.open(partner.choices()); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("pass_time") and playing: let_time_pass()
''')
sub("main.gd", "\tif reading or hud.cam_view.takes(e) or hud.cam_view.visible: return\n", '''	if reading or hud.cam_view.takes(e) or hud.cam_view.visible: return
	if passing and e.is_pressed() and not e is InputEventMouseMotion: stop_passing("You stop waiting."); get_viewport().set_input_as_handled(); return
''')
sub("main.gd", '\tl.append(["Map", _toggle_device]); l.append(["Menu", _pause])\n', '''	if partner != null and partner.mode != "gone": l.append(["Ask Sam…", func(): hud.quick.open(partner.choices())])
	if player.riding == null and not net.active: l.append(["Let time pass", let_time_pass])
	l.append(["Map", _toggle_device]); l.append(["Menu", _pause])
''')
sub("main.gd", "\tif clipped and player.perch == null: status.append", '''	if passing: status.append("Time is passing  ·  any button or key stops it")
	if partner != null and playing:
		_line_t -= dt
		if _line_t < 0.0: _line_t = 0.15; _in_line = weapons.aiming and partner.in_line(player.camera.global_position, -weapons.global_transform.basis.z, maxf(1.6, partner.pos.distance_to(player.global_position) * 0.05))
		if _in_line: status.append("DON'T SHOOT: Sam is in your line of fire")
		elif partner.mode in ["leave", "away", "push"]: status.append("Sam is going round" if partner.mode != "push" else "Sam is walking toward you, %s to the %s" % [Game.dist(partner.pos.distance_to(player.global_position)), _bearing_name(partner.pos)])
	if clipped and player.perch == null: status.append''')
sub("main.gd", "# ------------------------------------------------------------------ blinds and tree stands\nconst HIDES", '''# ------------------------------------------------------------------ the partner, and time passing
var _line_t := 0.0
var _in_line := false

## Everyone else out here the animals can notice: friends in a multiplayer hunt, or Sam.
func others() -> Array:
	var out: Array = net.remote_hunters()
	if partner != null and not partner.away: out.append(partner)
	return out

## Sam comes along (or goes home) as the main menu says. Not in lessons, the guided hunt or a multiplayer hunt.
func _bring_partner() -> void:
	var want: bool = started and bool(Game.settings.get("partner", false)) and not net.active and Game.lesson == "" and guide == null
	if want and partner == null and player != null:
		partner = Partner.new(); add_child(partner); partner.begin(self)
		partner.say("Morning. I'll stay behind you. %s" % ("Ask me things with {chat}." if not Controls.by_pad else "Ask me things from the quick menu."), false, 7.0)
	elif not want and partner != null: partner.queue_free(); partner = null

## Sitting still: the clock and the animals run ahead, many times as fast, until something turns up.
const PASS_STEP := 0.1
const PASS_MOST := 5.0          # hours at a time
var passing := false
var _pass_from := 0.0
var _pass_light := 0.0
var _pass_known := {}           # animals that were in view when he sat down: how far off they were

func let_time_pass() -> void:
	if passing: stop_passing("You stop waiting."); return
	if net.active: hud.show_toast("In a multiplayer hunt the clock runs the same for everyone.", 4.0); return
	if player.riding != null or lesson != null or guide != null: hud.show_toast("Not now.", 2.0); return
	if player.moving or weapons.aiming: hud.show_toast("Sit still first.", 2.5); return
	passing = true; _pass_from = animals.tracks.clock; _pass_light = world.daylight; _pass_known = {}
	if partner != null: partner.news = ""
	for a in animals.deer:
		var d: float = a.global_position.distance_to(player.global_position)
		if not a.dead and d < 230.0 and _shows(a, d): _pass_known[a.get_instance_id()] = d
	hud.show_toast("You sit still and let time pass. It stops by itself when something comes close.", 3.5)

func stop_passing(why: String, secs := 6.0) -> void:
	if not passing: return
	passing = false
	var mins := roundi((animals.tracks.clock - _pass_from) * 60.0)
	hud.show_toast("%s\\n%s went by. It is %02d:%02d." % [why, ("%d min" % mins) if mins < 60 else "%d h %02d min" % [mins / 60, mins % 60], int(world.time_of_day), int(fmod(world.time_of_day, 1.0) * 60.0)], secs)

## Could he see this animal from where he sits?
func _shows(a, d: float) -> bool:
	if d < 25.0: return true
	var eye: Vector3 = player.camera.global_position; var chest: Vector3 = a.global_position + Vector3(0, a.sp.eye_h * a.scale_f * 0.75, 0)
	return not world.terrain_blocks_sight(eye, chest) and world.sight_blockers(eye, chest) < 2

## Runs as much time as fits in a frame. It stops when an animal comes into view, one he knew of gets close, the light
## changes, Sam has something to say, or after a few hours.
func _pass_time(_dt: float) -> void:
	var t0 := Time.get_ticks_usec(); var done := 0.0
	while passing and Time.get_ticks_usec() - t0 < 15000 and done < 1.6:
		done += PASS_STEP
		var hrs := PASS_STEP * 24.0 / ((day_minutes_override if day_minutes_override > 0.0 else float(Game.settings.day_minutes)) * 60.0)
		world.time_of_day = fmod(world.time_of_day + hrs, 24.0); animals.tracks.clock += hrs
		if night_lock and Reserve.night_only() and world.time_of_day > Reserve.NIGHT_END and world.time_of_day < Reserve.NIGHT_START: world.time_of_day = Reserve.NIGHT_START
		player.scent_t = maxf(0.0, player.scent_t - PASS_STEP)
		wind.update(PASS_STEP)
		if partner != null: partner.think(PASS_STEP)
		animals.update(PASS_STEP, player, wind, others())
		if cams != null: cams.update(PASS_STEP)
		if partner != null and partner.news != "": var said: String = partner.news; partner.news = ""; stop_passing("Sam: \\"%s\\"" % said, 9.0); return
		for a in animals.deer:
			if a.dead: continue
			var d: float = a.global_position.distance_to(player.global_position); var id: int = a.get_instance_id()
			if d > 170.0 or (_pass_known.has(id) and (d > 70.0 or d > float(_pass_known[id]) * 0.7)) or not _shows(a, d): continue
			stop_passing("%s, %s to the %s." % [Partner.describe(a), Game.dist(d), _bearing_name(a.global_position)], 8.0); return
		if animals.tracks.clock - _pass_from > PASS_MOST: stop_passing("Nothing has come by. Maybe try another spot."); return
	if done > 0.0: world.update_sun(done, wind)
	if not Reserve.night_only():
		if _pass_light > 0.35 and world.daylight < 0.3: stop_passing("It is getting too dark to shoot."); return
		if _pass_light < 0.25 and world.daylight > 0.3: stop_passing("First light."); return
	_pass_light = world.daylight
	if player.moving or Controls.move().length() > 0.3 or Controls.aim(): stop_passing("You stop waiting.")

# ------------------------------------------------------------------ blinds and tree stands
const HIDES''')
# the clock ran by itself in stop_passing: calls and snorts don't pile up while time runs
sub("main.gd", "\tvar dist: float = a.global_position.distance_to(player.global_position)\n\tvar reach: float = {\"bugle\"", "\tif passing and Time.get_ticks_msec() < _call_at: return\n\t_call_at = Time.get_ticks_msec() + 1500\n\tvar dist: float = a.global_position.distance_to(player.global_position)\n\tvar reach: float = {\"bugle\"")
sub("main.gd", "func _on_called(a, kind: String) -> void:", "var _call_at := 0\nfunc _on_called(a, kind: String) -> void:")
sub("main.gd", "sfx.animal_step(d.sp.base, d.global_position, world.density_at(d.global_position.x, d.global_position.z)))", "sfx.animal_step(d.sp.base, d.global_position, world.density_at(d.global_position.x, d.global_position.z)) if not passing else null)")
# Sam's share, and Sam keeps up when the hunter travels
sub("main.gd", "\tif organs.has(\"Stomach\"): pay *= 0.85", "\tif partner != null and partner.mode != \"gone\": pay *= 1.0 - Partner.SHARE; notes.append(\"Sam's share −%d%%\" % roundi(Partner.SHARE * 100.0))\n\tif organs.has(\"Stomach\"): pay *= 0.85")
sub("main.gd", "\thud.show_toast(\"You hike to %s\" % pt.name, 4.0)\n", "\tif partner != null and partner.mode != \"gone\": partner.join()\n\thud.show_toast(\"You hike to %s\" % pt.name, 4.0)\n")
sub("main.gd", "\tguide = Guide.new(); guide.m = self; hud.hud.add_child(guide); _apply_gear()\n", "\tguide = Guide.new(); guide.m = self; hud.hud.add_child(guide); _apply_gear(); _bring_partner()\n")

# ---- the menu: bring Sam along
sub("hud.gd", '\tvar lbtn: Button = mk.call(0, "Safety lessons")\n', '''	partner_btn = mk.call(0, "")
	partner_btn.pressed.connect(func(): Game.settings.partner = not bool(Game.settings.get("partner", false)); Game.save_settings(); _refresh_reserves(); settings_changed.emit())
	partner_btn.tooltip_text = "Sam follows you, points out animals, pushes the game toward you and helps on a blood trail, for a fifth of what a harvest pays."
	var lbtn: Button = mk.call(0, "Safety lessons")
''')
sub("hud.gd", '\twalk_btn.text = "Walk and watch (no gun)" if', '\tpartner_btn.text = "Partner: Sam comes along" if Game.settings.get("partner", false) else "Partner: just me"; partner_btn.disabled = net != null and net.active\n\twalk_btn.text = "Walk and watch (no gun)" if')
sub("hud.gd", "var walk_btn: Button\n", "var walk_btn: Button\nvar partner_btn: Button\n")
sub("main.gd", "\tif started:\n\t\tnet.host(); return\n", "\tif started:\n\t\tnet.host(); _bring_partner(); return\n")
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
print("ok", list(files))
