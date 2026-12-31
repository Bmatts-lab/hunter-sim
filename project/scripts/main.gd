extends Node3D
## Hunter Sim main scene: menu → builds the chosen reserve → runs the hunt
## (player, weapons, animals, wind, weather, HUD, lodge and camps, harvests).

const TrackScript := preload("res://scripts/tracks.gd")
const WorldScript := preload("res://scripts/world.gd")

var world
var player: Hunter
var weapons: WeaponSystem
var animals: AnimalManager
var wind: Wind
var sfx: SoundFX
var hud: HUD
var ht := HeadTrack.new()
var started := false
var playing := false
var harvesting = null
var waypoint = null
var start_pos := Vector3.ZERO
var bino_range := 0
var bino_t := 0.0
var bino_id := ""
var effects := []
var autotest := false
var water_near := 0.0
var water_t := 0.0
var msg_cool := 0.0
var heard = null          # last animal call the hunter heard: {text, x, z, at}
var near_point = null     # lodge / camp / tower within reach
var atvs := []            # parked quads (one at the lodge and at each camp) if the hunter owns one
var near_atv = null
var stands: Stands          # blinds and tree stands: mine (owner 0) and my friends'
var near_hide = null
var cams: TrailCams         # the hunter's trail cameras
var near_cam = null
var signs: BuckSign         # rubs and scrapes
var breath: Breath
var partner: Partner = null  # Sam, on a hunt alone
var birds: Birds             # geese going south, ravens over a carcass
var sign_near := -1
var reading := false        # a trail camera's card is being read: the clock and the sun are elsewhere for a moment
var _season := ""
var _still_t := 0.0         # how long the hunter has stood still
var _tree_hint := false
var _perch_t := 0.0
var point_t := 0.0
var track_near := -1
var blood_near := -1
var track_t := 0.0
var net: Net                # co-op multiplayer
var joined := false         # (joined player) the host's animals have arrived
var day_minutes_override := 0.0
var _host_after_build := false

func _ready() -> void:
	sfx = SoundFX.new(); add_child(sfx)
	net = Net.new(); net.name = "Net"; net.m = self; add_child(net)
	hud = HUD.new(); add_child(hud)
	hud.attach_net(net)
	hud.mp_host.connect(request_host)
	hud.mp_join.connect(request_join)
	hud.mp_leave.connect(leave_multiplayer)
	hud.chat_sent.connect(func(t): net.send_chat(t))
	hud.start_pressed.connect(_on_start)
	hud.travel.connect(_travel)
	hud.harvest_closed.connect(_on_harvest_closed)
	hud.waypoint_set.connect(func(p): waypoint = p)
	hud.time_pick.connect(_on_time_pick)
	hud.settings_changed.connect(_on_settings)
	hud.lodge_changed.connect(_apply_gear)
	hud.hall_open.connect(func(room):
		if started and animals != null: room.am = animals; room.daylight = world.daylight
		else:
			var hr: int = Time.get_time_dict_from_system().hour; room.daylight = 1.0 if hr > 7 and hr < 18 else 0.0
		if sfx != null: room.crackle = sfx.streams.get("crackle"))
	hud.lodge_closed.connect(func(): if started and hud.lodge_in_world: _resume())
	hud.rest_until.connect(_rest)
	hud.cam_view.closed.connect(func(): if started and not hud.lodge.visible and not hud.menu.visible: _resume())
	hud.fast_travel.connect(_fast_travel)
	hud.reset_game.connect(_reset)
	hud.walk_pressed.connect(_set_peaceful)
	hud.lesson_pressed.connect(_start_lesson)
	hud.lesson_left.connect(func(): _leave_lesson())
	hud.device_closed.connect(_toggle_device)
	Controls.pads_changed.connect(func(): hud.show_toast("Controller connected: %s" % Input.get_joy_name(Controls.pad) if Controls.pad >= 0 else "No controller connected.", 3.0) if started else null)
	_on_settings()
	autotest = Game.testing
	if autotest: _run_autotest()
	elif Game.pending_join != "":
		var a := Game.pending_join; Game.pending_join = ""
		request_join.call_deferred(a)
	elif Game.auto_start:
		Game.auto_start = false
		_on_start.call_deferred()

func _on_settings() -> void:
	if started and _season != Season.id(): new_season()
	if animals: animals.color_blood()
	if weapons: weapons.base_fov = Game.settings.fov; _bring_partner()
	if Game.settings.head_tracking:
		if not ht.bound or ht.port != int(Game.settings.ht_port): ht.start(int(Game.settings.ht_port))
	else: ht.stop()

## The season was changed on the menu, or a joined player hears the host's.
func new_season() -> void:
	_season = Season.id()
	if world == null or animals == null: return
	world.weather.new_season()
	if not animals.puppets:
		animals.new_season()
		if signs != null: signs.renew()
	if started: hud.show_toast(Season.def().about, 8.0)

func _on_start() -> void:
	if not started:
		hud.loading.text = "Travelling to %s…" % Reserve.cfg.name
		hud.start_btn.disabled = true
		await get_tree().process_frame; await get_tree().process_frame
		await _build()
		started = true
		hud.start_btn.disabled = false
		hud.loading.text = ""
		if _host_after_build: _host_after_build = false; net.host()
		if net.is_client(): _arrive_as_guest()
		elif Game.lesson == "" and (Game.guide or (not Game.testing and not net.active and not _host_after_build and not Game.peaceful and Game.profile.harvests.is_empty() and not Game.profile.get("guided", false))): _begin_guide()
		_bring_partner()
		if Game.lesson == "" and not net.active: _goal_check()
		if Game.lesson != "": lesson = Lessons.new(); lesson.m = self; add_child(lesson); lesson.begin(Game.lesson)
	_resume()

## Start (or switch to) another reserve: the scene reloads and goes straight in.
func _travel(id: String) -> void:
	if id == Reserve.id and not started:
		_on_start(); return
	if lesson != null: _leave_lesson(id); return
	if net.active:
		hud.show_toast("You are in a multiplayer hunt. Leave it first ({pause} > Multiplayer > Leave) to travel to another reserve.", 6.0); return
	_save_world(true)
	Game.settings.reserve = id; Game.save_settings(); Game.save_profile()
	Reserve.select(id)
	Game.auto_start = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func _build() -> void:
	Game.top_up_starter_ammo()
	world = WorldScript.new(); add_child(world)
	world.progress.connect(func(t): hud.loading.text = "%s  ·  %s…" % [Reserve.cfg.name, t])
	await world.build(Game.settings.quality)
	world.time_of_day = float(Game.settings.start_hour)
	if Reserve.night_only(): world.time_of_day = 21.0
	world.update_sun(1.0)
	hud.loading.text = "%s  ·  Releasing the game…" % Reserve.cfg.name
	await get_tree().process_frame
	player = Hunter.new(); player.world = world; add_child(player)
	world.bodies_near = _bodies_near
	start_pos = world.structures.spawn_pos
	player.spawn(start_pos, world.structures.spawn_yaw)
	world.terrain.set_camera(player.camera)
	# Terrain3D stops following for good if there was no camera when it was made (there never is: the world is built
	# before the hunter). Without this the fine ground stays in the middle of the map and everything else is drawn coarsely.
	world.terrain.set_physics_process(true)
	world.grass.target = player.camera
	player.footstep.connect(func(l, w): sfx.footstep(l, w, world.density_at(player.global_position.x, player.global_position.z)))
	wind = Wind.new()
	animals = AnimalManager.new(); add_child(animals)
	await animals.setup(world)
	animals.net = net
	animals.puppets = net.is_client()
	if net.active or _host_after_build: RemoteHunter.warm_up()
	var saved := {}
	if Game.lesson != "": pass                          # a lesson puts out its own animals, and nothing of it is saved
	elif not animals.puppets:
		saved = Game.load_world(Reserve.id)
		if not animals.load_world(saved, player.global_position): saved = {}; animals.populate(player.global_position)
	var tr := TrackScript.new(); add_child(tr); tr.setup(world); animals.tracks = tr
	if Game.lesson == "": animals.load_trails()
	for d in animals.deer:
		if not d.dead and d.hit_pos == null and d.global_position.distance_to(player.global_position) < 450.0: tr.seed_trail(d)
	animals.snort.connect(func(d): if d.global_position.distance_to(player.global_position) < 260.0: sfx.alarm(d.sp.base, d.global_position))
	animals.hooves.connect(func(d): if d.global_position.distance_to(player.global_position) < 160.0: sfx.flee_steps(d.sp.base, d.global_position))
	sfx.lightning.connect(func(k): world.flash = maxf(world.flash, k))
	animals.stomped.connect(func(d): if d.global_position.distance_to(player.global_position) < 90.0: sfx.stomp(d.global_position))
	animals.stepped.connect(func(d): sfx.animal_step(d.sp.base, d.global_position, world.density_at(d.global_position.x, d.global_position.z)) if not passing else null)
	animals.spooked.connect(_on_spooked)
	animals.called.connect(_on_called)
	animals.floated.connect(_on_floated)
	world.structures.range_.grouped.connect(func(): if not Goals.done("group"): tally("group"))
	stands = Stands.new(); stands.world = world; stands.animals = animals; animals.stands = stands; add_child(stands)
	stands._clear_grass()
	_season = Season.id()
	if Game.lesson == "":
		signs = BuckSign.new(); add_child(signs); signs.setup(world, animals, tr, stands, saved); animals.signs = signs
		animals.new_season()
		cams = TrailCams.new(); add_child(cams); cams.setup(self, world)
	breath = Breath.new(); add_child(breath); breath.setup(self)
	if Game.lesson == "": birds = Birds.new(); add_child(birds); birds.setup(self)
	weapons = WeaponSystem.new()
	weapons.player = player; weapons.world = world; weapons.wind = wind; weapons.animals = animals; weapons.audio = sfx
	player.camera.add_child(weapons)
	weapons.fired.connect(func(o, loud, kind):
		if weapons.at_bench: kind = "range:" + kind                    # the game round the lodge is used to the range
		elif not net.is_client(): animals.on_gunshot(o, loud, kind == "quiet")
		if partner != null: partner.shot_past(o, -weapons.global_transform.basis.z)
		if net.active: net.send_shot(o, loud, kind))
	weapons.hit.connect(_on_hit)
	weapons.used.connect(_on_used)
	weapons.changed.connect(func(): hud.set_hotbar(weapons.items, weapons.index))
	_apply_gear()
	hud.map_view.tex = ImageTexture.create_from_image(Game.load_image(Reserve.dir() + "map.png"))
	weapons.device.map_tex = hud.map_view.tex; weapons.device.audio = sfx
	for f in world.structures.fires: sfx.fire_at(f)

## Gear the hunter owns takes effect; the belt is rebuilt after shopping or a loadout change.
func _apply_gear() -> void:
	if player == null: return
	player.vis_mul = 0.6 if Game.owns("ghillie") else (0.8 if Game.owns("camo_forest") else 1.0)
	player.noise_mul = 0.72 if Game.owns("boots_soft") else 1.0
	player.calm = 0.55 if Game.peaceful else (0.7 if guide != null else 1.0)
	weapons.steady = 0.6 if Game.owns("sticks") else 1.0
	weapons.bipod = Game.owns("bipod")
	weapons.suppressor = Game.owns("suppressor")
	if Game.lesson == "":
		_park_atvs()
		if stands.sets.is_empty(): _restore_hides()
	weapons.rebuild()
	hud.set_hotbar(weapons.items, weapons.index)

func _resume() -> void:
	playing = true
	hud.show_menu(false, true)
	hud.show_hud(true)
	if not autotest: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pause() -> void:
	playing = false; Controls.stop()
	_save_world()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_menu(true, true)

# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion and not Controls.edge: return            # a trigger sends a stream of events: act on the first
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		if e.is_action_pressed("ui_cancel") and _back(): get_viewport().set_input_as_handled(); return
		if hud.pad_tab(e): return
	if lesson != null and lesson.takes(e): return
	if not started: return
	if hud.viewer.visible:
		if e.is_action_pressed("pause"): hud.viewer.visible = false
		return
	if reading or hud.cam_view.takes(e) or hud.cam_view.visible: return
	if passing and e.is_pressed() and not e is InputEventMouseMotion: stop_passing("You stop waiting."); get_viewport().set_input_as_handled(); return
	if hud.lodge.visible:
		if e.is_action_pressed("pause"): hud.close_lodge()
		return
	if e is InputEventMouseMotion:
		if playing and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: player.look(e.relative, weapons.zoom_factor)
	elif e.is_action_pressed("chat") and net.active and not hud.chat_open:
		hud.open_chat(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("chat") and playing and partner != null and not hud.quick.visible: hud.quick.open(partner.choices()); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("pass_time") and playing: let_time_pass()
	elif e.is_action_pressed("pause"):
		if hud.device.visible: _toggle_device()
		elif harvesting == null:
			if playing: _pause()
			else: _resume()
	elif e.is_action_pressed("device"):
		if harvesting == null and (playing or hud.device.visible): _toggle_device()
	elif playing:
		var wheel := 0
		if e is InputEventMouseButton and e.pressed: wheel = int(e.button_index == MOUSE_BUTTON_WHEEL_UP) - int(e.button_index == MOUSE_BUTTON_WHEEL_DOWN)
		var scout: bool = weapons.current.kind == "device"
		var looking: bool = weapons.aiming or (scout and Controls.aim())             # some buttons do another job while he aims
		if wheel != 0:
			if not looking: _belt(-wheel)
			elif scout: weapons.device.zoom(float(wheel))
			else: weapons.zoom_by(0.5 * wheel)
		elif e.is_action_released("do"):
			if Controls.mode() == "mouse" and Controls.do_up(): _do()
		elif e.is_action_pressed("do"): _do_press()
		elif scout and e.is_action_pressed("fire"): weapons.device.next_page()
		elif looking and (e.is_action_pressed("zoom_in") or e.is_action_pressed("zoom_out")):
			if scout: weapons.device.zoom(1.0 if e.is_action_pressed("zoom_in") else -1.0)
		elif not looking and e.is_action_pressed("next_item"): _belt(1)
		elif not looking and e.is_action_pressed("prev_item"): _belt(-1)
		elif not looking and e.is_action_pressed("quick"): _open_quick()
		elif looking and e is InputEventJoypadButton and _shares_with_aim(e): pass
		elif e.is_action_pressed("crouch"):
			player.set_stance("stand" if player.stance == "crouch" else "crouch"); _crouch_t = 0.0
		elif e.is_action_pressed("prone"): _lie_down()
		elif e.is_action_pressed("flashlight"): player.flashlight.visible = not player.flashlight.visible
		elif e.is_action_pressed("interact"): _interact()
		elif e.is_action_pressed("set_up"): _set_up()
		elif e.is_action_pressed("binos"): weapons.swap_binos(); hud.set_hotbar(weapons.items, weapons.index)
		else:
			for i in 10:
				if e.is_action_pressed("slot_%d" % (i + 1)):
					weapons.select(i); hud.set_hotbar(weapons.items, weapons.index)

## While he aims, a button that zooms or holds the breath does only that.
func _shares_with_aim(e: InputEvent) -> bool:
	return e.is_action_pressed("zoom_in") or e.is_action_pressed("zoom_out") or e.is_action_pressed("breath")

func _belt(by: int) -> void: weapons.cycle(by); hud.set_hotbar(weapons.items, weapons.index)

func _lie_down() -> void:
	if player.perch == null: player.set_stance("stand" if player.stance == "prone" else "prone")

## The one button of one-handed play.
func _do_press() -> void:
	if weapons.aiming: Controls.trigger = true
	elif Controls.mode() == "mouse" and not Controls.by_pad: Controls.do_down()          # a click or a hold? it shows when he lets go
	else: _do()

func _do() -> void:
	var it: Dictionary = weapons.current
	if Controls.walk and player.riding != null: Controls.walk = false
	elif _prompt_for == "interact" and not _prompt_weak: Controls.walk = false; _interact()
	elif it.kind == "device": weapons.device.next_page()
	elif it.kind in ["call", "spray"]: Controls.trigger = true
	elif Controls.mode() == "mouse": Controls.walk = not Controls.walk
	elif _prompt_for == "interact": _interact()

## The ring of everything a hand can't reach, and what the screen offers right now.
func _open_quick() -> void:
	var l := []
	if _prompt_for == "interact": l.append([_prompt_text, _interact])
	if _prompt_for == "set_up" or player.perch == null and player.riding == null and (near_hide != null or near_cam != null or _has_gear()): l.append(["Pack it up" if near_hide != null and near_hide.owner == 0 or near_cam != null else ("Set up a hide or camera" if Game.owns("trailcam") else "Set up a hide"), _set_up])
	if Controls.mode() == "mouse": l.append(["Stop" if Controls.walk else ("Drive on" if player.riding != null else "Walk on"), func(): Controls.walk = not Controls.walk])
	l.append(["Swap to gun" if weapons.current.kind == "binoculars" and not Game.peaceful else "Binoculars", func(): weapons.swap_binos(); hud.set_hotbar(weapons.items, weapons.index)])
	if player.riding == null:
		l.append(["Stand up" if player.stance != "stand" else "Crouch", func(): player.set_stance("crouch" if player.stance == "stand" else "stand")])
		if player.perch == null and player.stance != "prone": l.append(["Lie down", _lie_down])
	if weapons.current.kind == "weapon" and weapons.current.def.kind != "bow" and weapons.current.mag < weapons.current.def.magazine: l.append(["Reload", weapons.reload])
	if weapons.has_thermal(weapons.current): l.append(["Thermal off" if weapons.thermal else "Thermal on", func(): weapons.thermal = not weapons.thermal])
	l.append(["Flashlight", func(): player.flashlight.visible = not player.flashlight.visible])
	if guide != null: l.append(["Leave the guide", func(): guide.finish()])
	if partner != null and partner.mode != "gone": l.append(["Ask Sam…", func(): hud.quick.open(partner.choices())])
	if player.riding == null and not net.active: l.append(["Let time pass", let_time_pass])
	l.append(["Map", _toggle_device]); l.append(["Menu", _pause])
	hud.quick.open(l)

## The controller's back button: closes whatever is open. False if nothing was.
func _back() -> bool:
	if hud.viewer.visible: hud.viewer.visible = false
	elif hud.cam_view.visible: hud.cam_view.close()
	elif hud.harvest_panel.visible: hud.harvest_panel.visible = false; hud.harvest_closed.emit()
	elif hud.device.visible: _toggle_device()
	elif hud.lodge.visible: hud.close_lodge()
	elif hud.menu.visible:
		if not hud.menu_back():
			if not started: return false
			_resume()
	else: return false
	return true

# ------------------------------------------------------------------ the world between hunts
const SAVE_EVERY := 90.0
var _save_t := SAVE_EVERY
var _told_empty := false

## Keeps this reserve's animals as they are now. A joined player's animals are the host's: the host keeps them.
func _save_world(now := false) -> void:
	if started and cams != null and not reading:
		cams.store()
		if cams.dirty: cams.dirty = false; Game.save_profile()
	if not started or animals == null or animals.puppets or net.is_client() or Game.lesson != "": return
	_save_t = SAVE_EVERY
	if not Game.profile.has("left"): Game.profile.left = {}
	Game.profile.left[Reserve.id] = [animals.alive(), animals.first_count]
	Game.save_world(Reserve.id, animals.save_world(), now)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and started: _save_world(true); Game.save_profile()

## Reset game, from the main menu: "animals" or "all" (see Game.reset). The scene starts over, back at the menu.
func _reset(what: String) -> void:
	if net.active:
		hud.show_toast("Leave the multiplayer hunt first (Multiplayer > Leave).", 5.0); return
	started = false; playing = false
	Game.reset(what)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func _toggle_device() -> void:
	Controls.stop()
	var open := hud.toggle_device()
	playing = not open
	if not autotest: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------------------ frame
var prof := {}                  # per-system script time (us), read by the test's performance report
func _p(key: String, t0: int) -> int:
	var t := Time.get_ticks_usec(); prof[key] = prof.get(key, 0) + t - t0; return t

func _process(dt: float) -> void:
	if not started:
		if hud.ht_status and hud.menu_settings.visible: _ht_status(dt)
		return
	dt = minf(dt, 0.05)
	if reading: net.tick(dt); return
	Controls.active = playing and not hud.chat_open and not hud.quick.visible
	var sim := playing or hud.device.visible or harvesting != null or net.active
	if Game.settings.head_tracking:
		ht.poll(dt, bool(Game.settings.ht_inv_yaw), bool(Game.settings.ht_inv_pitch))
		var k: float = 1.0 - weapons.aim_blend       # eyes return to the sights when you aim
		player.head_rot = ht.rot * k; player.head_lean = ht.lean * k
	else:
		player.head_rot = Vector3.ZERO; player.head_lean = Vector3.ZERO
	if hud.menu.visible and hud.menu_settings.visible: _ht_status(0.0)
	if sim:
		var hrs := dt * 24.0 / ((day_minutes_override if day_minutes_override > 0.0 else float(Game.settings.day_minutes)) * 60.0)
		world.time_of_day = fmod(world.time_of_day + hrs, 24.0)
		if night_lock and Reserve.night_only() and world.time_of_day > Reserve.NIGHT_END and world.time_of_day < Reserve.NIGHT_START:
			world.time_of_day = Reserve.NIGHT_START      # night maps: dawn never comes, the next night begins
			hud.show_toast("Dawn would break here, but the predators bed down: a new night begins.", 5.0)
		animals.tracks.clock += hrs
		wind.update(dt)
		var _t := Time.get_ticks_usec()
		world.update_sun(dt, wind)
		_t = _p("sun+sky", _t)
		world.structures.update(dt, world.daylight, wind)
		_t = _p("structures", _t)
		world.grass.set_wind(Vector2(wind.dir.x, wind.dir.z), clampf(wind.speed / 5.0, 0.15, 1.4))
		var on: bool = playing and not hud.chat_open
		if Controls.active:
			player.turn(Controls.look(dt, weapons.zoom_factor, _aim_near()))
			var dz := Input.get_action_strength("zoom_in") - Input.get_action_strength("zoom_out")
			if dz != 0.0: weapons.zoom_by(dz * dt * 7.0)
			if _crouch_t >= 0.0:                                   # crouch held down: all the way to the ground
				_crouch_t += dt
				if not Input.is_action_pressed("crouch"): _crouch_t = -1.0
				elif _crouch_t > 0.45: _crouch_t = -1.0; if player.perch == null and player.riding == null: player.set_stance("prone")
		player.enabled = on
		player.tick(dt)
		weapons.at_bench = player.riding == null and player.perch == null and world.structures.range_.at_bench(player.global_position)
		_t = _p("player", _t)
		if lesson != null: weapons.at_bench = true
		weapons.update(dt, on and not hud.quick.visible and player.riding == null and (lesson == null or lesson.armed()))
		if weapons.visible == (player.riding != null): weapons.visible = player.riding == null
		_update_thermal()
		# the camera sees better in the dark than he does: a longer exposure while he looks through it
		var lens: float = lerpf(2.6, 1.0, clampf(world.daylight * 1.6, 0.0, 1.0)) if weapons.current.kind == "camera" and weapons.aim_blend > 0.9 else 1.0
		if world.env.tonemap_exposure != lens: world.env.tonemap_exposure = lens
		_t = _p("weapons", _t)
		if partner != null: partner.think(dt)
		animals.update(dt, player, wind, others() if not net.is_client() else [])
		if passing: _pass_time(dt)
		if cams != null: cams.update(dt)
		stands.update(dt, player.global_position)
		if signs != null: signs.update(dt, player.global_position)
		animals.tracks.set_snow(world.weather.cover)
		breath.update(dt, world.weather.temperature(world.time_of_day), world.thermal)
		if birds != null: birds.update(dt, player.global_position)
		if lesson != null: lesson.tick(dt)
		if guide != null: guide.update(dt)
		_t = _p("animals", _t)
		water_t -= dt
		if water_t < 0.0: water_t = 0.5; water_near = _water_near()
		_weather_notice()
		sfx.set_rain(0.0 if world.weather.snow else world.weather.amount)
		sfx.ground_snow = world.weather.cover; sfx.ground_wet = world.weather.wet
		sfx.temp_c = world.weather.temperature(world.time_of_day)
		sfx.heavy_rain = 0.0 if world.weather.snow else world.weather.amount
		sfx.cover = world.density_at(player.global_position.x, player.global_position.z)
		sfx.update(dt, wind.speed, world.daylight, player.global_position, world.time_of_day, water_near)
		_t = _p("sound+water", _t)
		world.water_mat.set_shader_parameter("wind", clampf(wind.speed / 8.0, 0.1, 1.0))
		msg_cool -= dt
		_save_t -= dt
		if _save_t <= 0.0: _save_world()
	net.tick(dt)
	_update_effects(dt)
	_prompt_for = ""; _prompt_text = ""; _prompt_weak = false; var also := ""
	_perch_t = _perch_t + dt if player.perch != null else 0.0          # "climb down" shows at first, then only when you look down
	if playing and lesson == null:
		var c = animals.nearest_carcass(player.global_position, 3.2)
		point_t -= dt
		if point_t < 0.0:
			point_t = 0.2; near_point = _point_near(); near_hide = stands.near(player.global_position); near_cam = cams.near(player.global_position)
			if near_hide == null and player.perch == null: clipped = false          # walked off: unclipped from the lifeline
			_still_t = 0.0 if player.moving else _still_t + 0.2
			_tree_hint = _still_t > 1.0 and Game.owns("treestand") and not stands.sets.has(Stands.key(0, "stand")) and stands.tree_spot(player.global_position) is Array
		near_atv = _atv_near()
		if player.riding != null: _offer("Get off the quad")
		elif near_atv != null: _offer("Ride the quad")
		elif player.perch != null:
			if not weapons.aiming and (_perch_t <= 6.0 or player.pitch <= -0.7): _offer("Get out of the blind" if player.perch.get("kind", "") == "blind" else "Climb down")
		elif c: _offer("Harvest " + c.sp.name)
		elif near_hide != null and Stands.DECOYS.has(near_hide.kind):
			_offer("Pick up the %s" % Stands.what_of(near_hide.kind) if near_hide.owner == 0 else near_hide.name)
		elif near_hide != null:
			_offer("Get in the blind" if near_hide.kind == "blind" else ("Climb the tree stand" if clipped else "Clip your harness to the lifeline"))
			if near_hide.owner == 0: also = "      [{set_up}]  Pack it up"
		elif near_cam != null:
			_offer("Check trail camera %s" % near_cam.slot + ("  (%d new)" % near_cam.log.size() if near_cam.log.size() else "")); also = "      [{set_up}]  Take it down"
		elif near_point != null:
			if near_point.kind != "range": _offer({"tower": "Climb the tower", "lodge": "Enter the lodge"}.get(near_point.kind, "Use the camp"))
			elif world.structures.range_.card != null and not weapons.aiming: _offer("Put up fresh targets")
		else:
			track_t -= dt
			if track_t < 0.0: track_t = 0.25; track_near = animals.tracks.nearest(player.global_position, 3.0); blood_near = animals.tracks.nearest_blood(player.global_position, 4.0); sign_near = signs.nearest(player.global_position)
			if blood_near >= 0: _offer("Read the blood", "interact", true)
			elif sign_near >= 0: _offer("Look at the %s" % signs.marks[sign_near].k, "interact", true)
			elif track_near >= 0: _offer("Read tracks", "interact", true)
			elif _tree_hint: _offer("Hang the tree stand here", "set_up", true)
	var via := "quick" if _prompt_weak and Controls.mode() == "mouse" and not Controls.by_pad else _prompt_for
	var prompt: String = Controls.t("[{%s}]  %s%s" % [via, _prompt_text, also]) if _prompt_for != "" else ""
	if weapons.current.kind in ["binoculars", "camera"] and weapons.aim_blend > 0.9:
		bino_t -= dt
		if bino_t < 0.0: bino_t = 0.2; bino_range = _range_to_target()
	var cam := player.camera
	var aim_px: Vector2 = get_viewport().get_visible_rect().size / 2.0
	if player.head_rot.length_squared() > 1e-6:
		var ahead := cam.global_position - weapons.global_transform.basis.z * 60.0
		aim_px = cam.unproject_position(ahead) if not cam.is_position_behind(ahead) else Vector2(-100, -100)
	var status := []
	if player.scent_t > 0.0: status.append("Scent masked  %d:%02d" % [int(player.scent_t) / 60, int(player.scent_t) % 60])
	if player.perch != null: status.append({"lesson": "", "blind": "In the blind: hard to see, and quieter", "stand": "In the tree stand, clipped to the lifeline: your scent goes over their heads"}.get(player.perch.get("kind", ""), "In the tower: harder to see and smell"))
	if player.riding != null: status.append("On the quad: %d mph%s  ·  the engine carries far  ·  no shooting from the saddle" % [roundi(absf(player.riding.speed) * 2.237), "  ·  on the trail" if player.riding.on_trail else ""])
	if passing: status.append("Time is passing  ·  any button or key stops it")
	if partner != null and playing:
		_line_t -= dt
		if _line_t < 0.0: _line_t = 0.15; _in_line = weapons.aiming and partner.in_line(player.camera.global_position, -weapons.global_transform.basis.z, maxf(1.6, partner.pos.distance_to(player.global_position) * 0.05))
		if _in_line: status.append("DON'T SHOOT: Sam is in your line of fire")
		elif partner.mode in ["leave", "away", "push"]: status.append("Sam is going round" if partner.mode != "push" else "Sam is walking toward you, %s to the %s" % [Game.dist(partner.pos.distance_to(player.global_position)), _bearing_name(partner.pos)])
	if playing and lesson == null and weapons.aiming and weapons.current.kind == "weapon" and not Game.peaceful:          # the sight rests on something the law protects
		_law_t -= dt
		if _law_t < 0.0:
			_law_t = 0.15; var on = _animal_at(0.008); _law_n = _law_n + 1 if on != null and not on.dead and on.protected() else 0
			if _law_n > 0: _law = "DON'T SHOOT: %s. Protected, and the fine is $%d" % ["this is a %s" % on.sex_name.to_lower() if on.young else "she has cubs with her", 250 if on.sp.base == "deer" else 500]
		if _law_n >= 2: status.append(_law)
	else: _law_n = 0
	if clipped and player.perch == null: status.append("Harness clipped to the lifeline")
	if weapons.at_bench and lesson == null: status.append("At the range: steadied on the bench, free ammunition, and the animals are used to the noise")
	if Game.settings.head_tracking and not ht.receiving(): status.append("Head tracking: waiting for OpenTrack (Output must be \"UDP over network\", port %d)" % int(Game.settings.ht_port))
	hud.state = {"heading": player.heading_deg(), "wind": wind, "time": world.time_of_day, "player": player, "weapons": weapons,
		"cash": Game.profile.cash, "prompt": prompt, "waypoint": waypoint, "bino_range": bino_range, "bino_id": bino_id, "lodge": start_pos,
		"tracks": animals.tracks, "heard": heard, "clock": animals.tracks.clock, "aim_px": aim_px, "pins": weapons.pins(), "holds": weapons.holds(), "zero": weapons.current.def.get("zero", 0) if weapons.current.kind == "weapon" else 0, "fov": cam.fov,
		"status": "\n".join(status), "points": _map_points(), "weather": world.weather_text(), "friends": _friends(), "shots": shots, "card": world.structures.range_.card if weapons.at_bench else null,
		"temp_c": world.weather.temperature(world.time_of_day), "left": [] if animals.puppets else [animals.alive(), animals.first_count]}
	shots_t -= dt
	if shots_t < 0.0:
		shots_t = 0.25; shots = _open_shots()
		var lying = animals.nearest_carcass(player.global_position, 70.0)
		world.grass.press(lying.global_position if lying != null else null, 0.55 + lying.body_front if lying != null else 1.0)
	var dev = weapons.device
	var hold: bool = weapons.current.kind == "device"
	if dev.visible != hold: dev.set_held(hold)
	if hold:
		dev.state = hud.state
		dev.update(dt, playing and Controls.aim(), sin(player.head_bob) * 0.008 if player.moving else 0.0)

var _law := ""                # what the sight is on, if it is protected
var _law_n := 0
var _law_t := 0.0
var _prompt_for := ""         # what the screen offers now: the action that does it, its words, and whether it can wait (tracks underfoot)
var _prompt_text := ""
var _prompt_weak := false
var _crouch_t := -1.0
var clipped := false          # the harness is on the tree stand's lifeline
func _offer(text: String, act := "interact", weak := false) -> void: _prompt_text = text; _prompt_for = act; _prompt_weak = weak

## Is the sight on or right beside an animal? A stick turns slower there (Controls: "Aiming help").
func _aim_near() -> bool:
	if not weapons.aiming or Controls.by_pad == false: return false
	var o := player.camera.global_position; var d := -player.camera.global_transform.basis.z
	for a in animals.deer:
		if a.dead or not a.visible: continue
		var to: Vector3 = a.global_position + Vector3(0, a.sp.eye_h * a.scale_f * 0.62, 0) - o; var dist := to.length()
		if dist < 600.0 and d.angle_to(to) < (0.9 * a.scale_f + 0.25) / maxf(dist, 3.0) * 1.6: return true
	return false

var _ht_t := 0.0
func _ht_status(dt: float) -> void:
	if not started and Game.settings.head_tracking: ht.poll(maxf(dt, 0.016), false, false)
	_ht_t -= maxf(dt, 0.016)
	if _ht_t > 0.0: return
	_ht_t = 0.3
	if not Game.settings.head_tracking: hud.ht_status.text = "In OpenTrack choose Output: \"UDP over network\", address 127.0.0.1, port 4242."
	elif not ht.bound: hud.ht_status.text = "Head tracking: could not open UDP port %d (is another program using it?)" % int(Game.settings.ht_port)
	elif ht.receiving(): hud.ht_status.text = "Head tracking: receiving  ·  turn %+.0f°  nod %+.0f°" % [rad_to_deg(-ht.rot.y), rad_to_deg(ht.rot.x)]
	elif ht.odd > 0: hud.ht_status.text = "Head tracking: OpenTrack is sending, but in another format. In OpenTrack set Output to \"UDP over network\" (not FreeTrack)."
	else: hud.ht_status.text = "Head tracking: listening on port %d, nothing yet. In OpenTrack: Output \"UDP over network\" (click the hammer: 127.0.0.1, port %d), then Start. The tracker preview must be moving." % [int(Game.settings.ht_port), int(Game.settings.ht_port)]

var _wx_told := {}
## Says what the weather means for the hunt, once for rain and once for snow.
func _weather_notice() -> void:
	var wx = world.weather
	if wx.amount < 0.1: return
	var k := "snow" if wx.snow else "rain"
	if _wx_told.has(k): return
	_wx_told[k] = true
	hud.show_toast("Snow: animals see and smell you from less far." if wx.snow else "Rain: your scent and footsteps carry less far, and animals see less.", 6.0)

## Animals this hunter has hit and not yet harvested, newest first, for the map, compass and Scout. The mark is
## where the animal stood when it was hit; where it fell is only given once the hunter has found it (walked up
## to it, or seen it lying there through the binoculars), so following the blood is still the hunter's job.
## Read straight from the animals, so a harvested one drops off by itself.
const FOUND_M := 20.0
var shots := []
var shots_t := 0.0
func _open_shots() -> Array:
	var out := []
	for a in animals.deer:
		if a.hit_pos == null or (net.active and a.shooter != 0 and a.shooter != net.my_id): continue
		if a.dead and a.global_position.distance_to(player.global_position) < FOUND_M: a.set_meta("found", true)
		out.append({"name": a.sp.name, "pos": a.hit_pos, "at": a.hit_clock, "found": a.global_position if a.dead and a.has_meta("found") else null})
	out.sort_custom(func(x, y): return x.at > y.at)
	return out

## What the map shows: the lodge, camps and towers, plus any quad that is parked out in the country.
func _map_points() -> Array:
	if atvs.is_empty() and stands.sets.is_empty() and (cams == null or cams.cams.is_empty()): return world.structures.points
	var out: Array = world.structures.points.duplicate()
	for k in stands.sets: out.append({"kind": "hide", "what": stands.sets[k].kind, "name": stands.sets[k].name, "pos": stands.sets[k].pos, "radius": 2.0})
	if cams != null: for c in cams.cams: out.append({"kind": "cam", "name": "Camera %s" % c.slot, "pos": c.pos, "radius": 1.7})
	for a in atvs:
		if a.rider == null: out.append({"kind": "atv", "name": "Quad", "pos": a.global_position, "radius": 2.6})
	return out

func _point_near():
	var p := player.global_position
	for pt in world.structures.points:
		if Vector2(pt.pos.x - p.x, pt.pos.z - p.z).length() < pt.radius: return pt
	return null

## 0..1: how close the hunter stands to a shore.
func _water_near() -> float:
	var p := player.global_position
	if player.perch != null: return 0.0
	for r in [3.0, 8.0, 15.0, 24.0, 36.0]:
		for k in 10:
			var a := k * TAU / 10.0
			if world.height_at(p.x + sin(a) * r, p.z + cos(a) * r) < world.WATER_LEVEL - 0.1: return 1.0 - r / 45.0
	return 0.0

func _bearing_name(to: Vector3) -> String:
	var d := to - player.global_position
	var b := fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][int(round(b / 45.0)) % 8]

## Tell the hunter why an animal bolted, so the mistake can be fixed next time.
## An animal died in the water: tell whoever shot it that the carcass floats and will drift ashore.
func _on_floated(a) -> void:
	var mine: bool = not net.active or a.shooter == net.my_id or a.shooter == 0
	if not mine and a.global_position.distance_to(player.global_position) > 200.0: return
	hud.show_toast("Your %s died in the water. It's floating and will drift to the nearest shallows - wade out to it there." % a.sp.name if mine else "A %s died in the water and is drifting ashore." % a.sp.name, 7.0)

func _on_spooked(a, cause: String) -> void:
	var dist: float = a.global_position.distance_to(player.global_position)
	if cause == "shot" or dist > 320.0 or msg_cool > 0.0: return
	msg_cool = 5.0
	var why: String = {"scent": "caught your scent on the wind", "sight": "saw you", "sound": "heard you"}.get(cause, "sensed you")
	var tip: String = {"scent": "Approach with the wind in your face.", "sight": "Stay low, use cover, and move while its head is down.", "sound": "Slow down: walk or crouch when you are close."}.get(cause, "")
	hud.show_toast("%s spooked: it %s  (%s, %s)\n%s" % [a.sp.name, why, Game.dist(dist), _bearing_name(a.global_position), tip], 7.0)

var _call_at := 0
func _on_called(a, kind: String) -> void:
	if passing and Time.get_ticks_msec() < _call_at: return
	_call_at = Time.get_ticks_msec() + 1500
	var dist: float = a.global_position.distance_to(player.global_position)
	var reach: float = {"bugle": 900.0, "mew": 300.0, "bleat": 170.0, "gobble": 450.0, "grunt": 130.0, "moose": 380.0, "yip": 1500.0, "bark": 600.0}[kind]
	if dist > reach: return
	sfx.animal_call(kind, a.global_position)
	var what: String = {"bugle": "Elk bugle", "mew": "Elk cow call", "bleat": "Deer bleat", "gobble": "Turkey gobble", "grunt": "Buck grunting", "moose": "Bull moose grunting", "yip": "Coyotes yipping", "bark": "Fox barking"}[kind]
	heard = {"text": what, "x": a.global_position.x, "z": a.global_position.z, "at": animals.tracks.clock}
	if msg_cool <= 0.0:
		msg_cool = 20.0
		hud.show_toast("%s heard to the %s" % [what, _bearing_name(a.global_position)], 4.0)

## A game call was blown or the scent spray used.
var ecaller: Node3D = null          # the e-caller's speaker, once it's been set down
var _thermal_on := false
var night_lock := true              # night-only maps keep the clock at night (tests switch it off for a daylight look)

## Thermal optics: the world switches to the heat picture while the hunter looks through one (see Thermal).
func _update_thermal() -> void:
	var on: bool = weapons.thermal_view()
	if on != _thermal_on:
		_thermal_on = on
		world.set_thermal(on)
		for a in animals.deer: Thermal.mark(a, Thermal.hot_material() if on and not a.dead else null)
		for rh in others(): Thermal.mark(rh, Thermal.hot_material() if on else null)
	if on:
		# carcasses cool over about half an hour of game time
		for a in animals.deer:
			if a.dead and a.visible:
				var since: float = (animals.tracks.clock - float(a.get_meta("died_clock", animals.tracks.clock))) * 60.0
				if not a.has_meta("died_clock"): a.set_meta("died_clock", animals.tracks.clock)
				var heat := clampf(1.0 - since / 30.0, 0.0, 1.0)
				var cur: float = a.get_meta("heat_shown", -1.0)
				if absf(cur - heat) > 0.05: a.set_meta("heat_shown", heat); Thermal.mark(a, Thermal.hot_material(heat))
			elif not a.dead and a.visible and a.get_meta("thermal_marked", false) == false:
				a.set_meta("thermal_marked", true); Thermal.mark(a, Thermal.hot_material())
	else:
		for a in animals.deer: if a.has_meta("thermal_marked"): a.remove_meta("thermal_marked")

## Walk and watch: a camera instead of a gun, and animals that let you come closer. Can be switched in the middle of a hunt.
func _set_peaceful(on: bool) -> void:
	if Game.peaceful != on:
		Game.peaceful = on
		if player != null: _apply_gear(); weapons.index = 0; hud.set_hotbar(weapons.items, weapons.index)
	if not on: return
	hud.show_toast("No gun today: just walk, watch and take pictures. Hold {aim} to look through the camera, {fire} takes the picture. Animals let you come closer than they would a hunter." if Controls.opt("aim_mode") == "hold" and Controls.mode() == "off" else "No gun today: just walk, watch and take pictures. {aim} looks through the camera, {fire} takes the picture.", 9.0)

## Takes the picture in the viewfinder and notes the animal in it in the wildlife journal.
func _snap() -> void:
	sfx.play("bolt", -12.0, 1.9); sfx.play("bolt2", -14.0, 2.2)
	var a = _animal_at(player.camera.fov * 0.006)
	hud.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	hud.visible = true; hud.blink()
	var h := img.get_height(); var w := mini(img.get_width(), int(h * 1.5))                 # the viewfinder's frame
	img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
	if a == null or not is_instance_valid(a) or a.dead:
		hud.show_toast("A picture of the view. (Put an animal in the middle of the frame for the wildlife journal.)", 3.5)
		Game.save_photo(img, "View", true); return
	var before := {}
	for s in Game.sightings(): before[s.species] = true
	var dist: float = a.global_position.distance_to(player.global_position)
	var s := {"species": a.sp.name, "sex": a.sex_name, "doing": a.doing(), "dist": dist, "reserve": Reserve.id, "date": Time.get_unix_time_from_system(), "photo": Game.save_photo(img, a.sp.name, true)}
	Game.add_sighting(s); _goal_check.call_deferred()
	hud.show_toast("%s, %s  ·  %s  ·  %s%s" % [s.species, s.sex.to_lower(), s.doing.to_lower(), Game.dist(dist), "" if before.has(s.species) else "\nFirst one in your wildlife journal! See the journal at any lodge or camp."], 4.5)

func _on_used(id: String) -> void:
	if id == "camera": _snap(); return
	if id == "scent_spray":
		Game.profile.uses[id] = Game.uses(id) - 1
		Game.save_profile()
		player.scent_t = 300.0
		sfx.spray()
		hud.show_toast("Scent eliminator applied: your scent carries a third as far for 5 minutes", 4.0)
		if Game.uses(id) <= 0: _apply_gear()
		return
	var at := player.global_position
	if id == "ecaller":
		# the speaker: set it down where you stand, walk off, then play it from the remote; use it beside the speaker to pick it up
		if ecaller == null:
			ecaller = ViewModels.ecaller_unit(); world.add_child(ecaller)
			var f := -player.global_transform.basis.z; f.y = 0.0; f = f.normalized()
			var p := player.global_position + f * 1.2
			ecaller.global_position = Vector3(p.x, world.ground_y(p.x, p.z), p.z); ecaller.rotation.y = player.rotation.y
			hud.show_toast("E-caller set down. Walk off 50 to 100 %s, crosswind, and play it from the remote." % Game.unit(), 6.0)
			return
		if ecaller.global_position.distance_to(player.global_position) < 3.0:
			ecaller.queue_free(); ecaller = null
			hud.show_toast("You pick up the e-caller.", 3.0)
			return
		at = ecaller.global_position
		sfx.ecaller_at(at)
	else:
		sfx.blow_call(id)
		player.call_noise = 0.7
	if net.is_client():
		net.send_call(id, at)
		hud.show_toast("You call. Stay still, watch downwind, and give it a few minutes.", 4.0); return
	var n: int = animals.on_call(id, at)
	hud.show_toast("You call. Stay still, watch downwind, and give it a few minutes." if n > 0 else "You call. Nothing nearby seems to answer.", 4.0)

## The animal nearest the centre of view, within `best_score` radians, that is not behind a hill.
func _animal_at(best_score := 0.012):
	var o := player.camera.global_position; var d := -player.camera.global_transform.basis.z
	var best = null
	for a in animals.deer:
		var to: Vector3 = a.global_position + Vector3(0, 0.8, 0) - o
		var dist := to.length()
		if dist > 900.0 or dist < 1.0: continue
		var score := d.angle_to(to) - 1.2 / dist
		if score < best_score and not world.terrain_blocks_sight(o, a.global_position + Vector3(0, 0.8, 0)):
			best = a; best_score = score
	return best

func _range_to_target() -> int:
	var o := player.camera.global_position; var d := -player.camera.global_transform.basis.z
	bino_id = ""
	var best = _animal_at()          # slightly forgiving, so deer at range are easy to tag
	if best:
		var act: String = best.doing()
		if best.dead: best.set_meta("found", true)         # seen lying there: the map may show it now
		bino_id = "%s · %s%s · %s%s" % [best.sp.name, best.sex_name, (" · " + best.rack()) if best.rack() != "" else "", act, "" if not best.protected() else (" · Protected" if best.young else " · With cubs: protected")]
		return int(o.distance_to(best.global_position))
	var s := 2.0
	while s < 1600.0:
		var q := o + d * s
		if q.y < world.height_at(q.x, q.z): return int(s)
		s += 2.0
	return 0

# ------------------------------------------------------------------ shooting
func _on_hit(h: Dictionary) -> void:
	if h.kind == "animal":
		var a = h.animal
		a.shots_taken += 1
		a.set_meta("weapon", h.weapon)
		for z in h.zones: a.hit_zones.append(z.name)
		if a.first_hit_dist < 0.0: a.first_hit_dist = h.dist; a.hit_pos = a.global_position; a.hit_clock = animals.tracks.clock
		if a.shooter == 0: a.shooter = net.my_id
		if not a.has_meta("from"):
			a.set_meta("from", player.perch.get("kind", "tower") if player.perch != null else ""); a.set_meta("called", animals.tracks.clock - a.came_at < 2.5)
		if not a.dead: Trophy.shot_card(self, a, h)
		if net.is_client(): net.send_hit(a.nid, h.zones, h.energy, player.global_position, h.cut)
		else: a.apply_hit(h.zones, h.energy, player.global_position, h.cut)
		for i in 3: animals.drop_blood(h.point, 0.03)
		hud.hit_marker()
	elif h.kind == "target": hud.hit_marker()
	elif not h.get("arrow", false):
		var col := Color(0.45, 0.4, 0.32)
		if h.kind == "tree" or h.kind == "wood": col = Color(0.35, 0.27, 0.19)
		elif h.kind == "rock": col = Color(0.62, 0.62, 0.6)
		_dust(h.point, col)

func _dust(p: Vector3, col: Color) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true; ps.amount = 24; ps.lifetime = 1.2; ps.explosiveness = 0.95
	ps.direction = Vector3.UP; ps.spread = 50.0; ps.initial_velocity_min = 1.0; ps.initial_velocity_max = 3.5
	ps.gravity = Vector3(0, -3, 0); ps.scale_amount_min = 0.6; ps.scale_amount_max = 1.4
	var m := SphereMesh.new(); m.radius = 0.06; m.height = 0.12
	var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.material = mat
	ps.mesh = m
	var grad := Gradient.new(); grad.set_color(0, col); grad.set_color(1, Color(col, 0.0)); ps.color_ramp = grad
	add_child(ps); ps.global_position = p; ps.emitting = true
	effects.append({"node": ps, "t": 2.0})

func _update_effects(dt: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		effects[i].t -= dt
		if effects[i].t <= 0.0: effects[i].node.queue_free(); effects.remove_at(i)

## One quad at the lodge and one at each camp, the first time the hunter owns one. They stay wherever
## they are left after that.
func _park_atvs() -> void:
	if not Game.owns("atv") or not atvs.is_empty() or world == null: return
	var spots := [start_pos]
	for pt in world.structures.points:
		if pt.kind == "camp": spots.append(pt.pos)
	for s in spots:
		var p: Vector3 = world.find_spawn(s.x, s.z, 14.0, false, 2.2)
		var a := ATV.new()
		a.world = world; a.audio = sfx
		add_child(a)
		a.park(p, randf() * TAU)
		atvs.append(a)

# ------------------------------------------------------------------ the partner, and time passing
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
	hud.show_toast("%s\n%s went by. It is %02d:%02d." % [why, ("%d min" % mins) if mins < 60 else "%d h %02d min" % [mins / 60, mins % 60], int(world.time_of_day), int(fmod(world.time_of_day, 1.0) * 60.0)], secs)

## Could he see this animal from where he sits?
func _shows(a, d: float) -> bool:
	if d < 25.0: return true
	var eye: Vector3 = player.camera.global_position; var chest: Vector3 = a.global_position + Vector3(0, a.sp.eye_h * a.scale_f * 0.75, 0)
	return not world.terrain_blocks_sight(eye, chest) and world.sight_blockers(eye, chest) < 2

## Runs as much time as fits in a frame. It stops when an animal comes into view, one he knew of gets close, the light
## changes, Sam has something to say, or after a few hours.
func _pass_time(_dt: float) -> void:
	var t0 := Time.get_ticks_usec(); var done := 0.0
	while passing and Time.get_ticks_usec() - t0 < 28000 and done < 2.5:
		done += PASS_STEP
		var hrs := PASS_STEP * 24.0 / ((day_minutes_override if day_minutes_override > 0.0 else float(Game.settings.day_minutes)) * 60.0)
		world.time_of_day = fmod(world.time_of_day + hrs, 24.0); animals.tracks.clock += hrs
		if night_lock and Reserve.night_only() and world.time_of_day > Reserve.NIGHT_END and world.time_of_day < Reserve.NIGHT_START: world.time_of_day = Reserve.NIGHT_START
		player.scent_t = maxf(0.0, player.scent_t - PASS_STEP)
		wind.update(PASS_STEP)
		if partner != null: partner.think(PASS_STEP)
		animals.update(PASS_STEP, player, wind, others())
		if cams != null: cams.update(PASS_STEP)
		if partner != null and partner.news != "": var said: String = partner.news; partner.news = ""; stop_passing("Sam: \"%s\"" % said, 9.0); return
		for a in animals.deer:
			if a.dead: continue
			var d: float = a.global_position.distance_to(player.global_position); var id: int = a.get_instance_id()
			if d > 170.0 or (_pass_known.has(id) and (d > 70.0 or d > float(_pass_known[id]) * 0.7)) or not _shows(a, d): continue
			stop_passing("%s, %s to the %s." % [Partner.describe(a), Game.dist(d), _bearing_name(a.global_position)], 8.0); return
		if animals.tracks.clock - _pass_from > PASS_MOST: stop_passing("Nothing has come by. Maybe try another spot."); return
	if done > 0.0: world.update_sun(done, wind)
	if not Reserve.night_only():
		if _pass_light > 0.3 and world.daylight < 0.3: stop_passing("It is getting too dark to shoot."); return
		if _pass_light < 0.25 and world.daylight > 0.3: stop_passing("First light."); return
	if player.moving or Controls.move().length() > 0.3 or Controls.aim(): stop_passing("You stop waiting.")

# ------------------------------------------------------------------ blinds and tree stands
const HIDES := {"blind": "blind", "treestand": "stand"}          # what the store sells -> what it sets up

## Puts back what was left standing in this reserve last time.
func _restore_hides() -> void:
	var here: Dictionary = Game.profile.get("hides", {}).get(Reserve.id, {})
	for kind in here.keys():
		var at: Array = here[kind]
		if at.size() == 3 and stands.put(0, kind, [float(at[0]), float(at[1]), float(at[2])]): continue
		here.erase(kind)
		hud.show_toast("The tree your stand hung in isn't there at this graphics quality, so it is back in your pack.", 7.0)

func _save_hide(kind: String, at) -> void:
	if not Game.profile.has("hides"): Game.profile.hides = {}
	if not Game.profile.hides.has(Reserve.id): Game.profile.hides[Reserve.id] = {}
	if at == null: Game.profile.hides[Reserve.id].erase(kind)
	else: Game.profile.hides[Reserve.id][kind] = at
	Game.save_profile(); net.send_hide(kind, at if at != null else [])

## B: pack up the hide you stand beside, hang the stand on the tree you stand against, or pitch the blind in front of you.
func _set_up(only := "") -> void:
	if player.riding != null or player.perch != null or cams == null: return
	var p := player.global_position
	var cam = cams.near(p)
	if cam != null and only == "": _take_cam(cam); return
	var by = stands.near(p) if only == "" else null
	if by != null:
		if by.owner != 0: hud.show_toast("That is %s." % by.name, 3.0); return
		stands.take(0, by.kind); _save_hide(by.kind, null); sfx.footstep(0.5, false)
		near_hide = null; point_t = 0.0; hud.show_toast("You pack up the %s." % Stands.what_of(by.kind), 3.0); return
	if not _has_gear():
		hud.show_toast("You have nothing to set up. The outfitter sells a ground blind, a tree stand, trail cameras and decoys.", 4.0); return
	if Stands.DECOYS.has(only): _put_decoy(only); return
	var has_stand: bool = Game.owns("treestand") and not stands.sets.has(Stands.key(0, "stand")) and only != "blind"
	var has_blind: bool = Game.owns("blind") and not stands.sets.has(Stands.key(0, "blind")) and only != "stand"
	var tree = stands.tree_spot(p) if has_stand else null
	var left: int = TrailCams.MOST - cams.cams.size() if Game.owns("trailcam") else 0
	var fakes := decoys_left()
	if only == "cam" or (only == "" and (left > 0 or fakes.size())):               # more than one thing to put up: ask which
		var ask := []
		if tree is Array: ask.append(["Hang the tree stand", _set_up.bind("stand")])
		if has_blind: ask.append(["Pitch the blind", _set_up.bind("blind")])
		if only == "cam" or (ask.is_empty() and fakes.is_empty()): _put_cam(); return
		if left > 0: ask.append(["Put up a trail camera (%d left)" % left, _set_up.bind("cam")])
		for k in fakes: ask.append(["Set out the %s" % Stands.what_of(k), _set_up.bind(k)])
		if ask.size() == 1: ask[0][1].call(); return
		ask.append(["Nothing", func(): pass])
		hud.quick.open(ask); return
	if tree is Array:
		if stands.put(0, "stand", tree): _save_hide("stand", tree)
		sfx.play("bolt2", -10.0, 0.7); hud.show_toast("Tree stand hung, with its lifeline. Press {interact} to clip in, then to climb. {set_up} takes it down.", 5.0); return
	if has_blind:
		var spot = stands.blind_spot(p, player.yaw)
		if spot is Array:
			stands.put(0, "blind", spot); _save_hide("blind", spot); sfx.footstep(0.6, false)
			hud.show_toast("Blind set up. Press {interact} to get in, {set_up} to pack it away.", 5.0); return
		hud.show_toast(spot, 4.0); return
	if tree is String: hud.show_toast(tree, 4.0); return
	if has_stand: hud.show_toast("Stand right up against a tall bare trunk to hang the tree stand.", 4.0); return
	for k in stands.sets:
		var e: Dictionary = stands.sets[k]
		if e.owner == 0: hud.show_toast("%s is already up, %s %s of here. Pack it up there first." % [e.name, Game.dist(e.pos.distance_to(p)), _bearing_name(e.pos)], 5.0); return

func _has_gear() -> bool: return ["blind", "treestand", "trailcam", "decoy_deer", "decoy_turkey"].any(func(x): return Game.owns(x))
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
		var bucks := TrailCams.big_bucks(c)
		await cams.read_card(c, hud.cam_view.reading)
		if bucks: tally("cam_buck")
		reading = false
	hud.cam_view.open("Trail camera %s   ·   %s" % [c.slot, "%d new" % fresh if fresh else "nothing new"], TrailCams.pics_of(c.key))

func _atv_near():
	if player.riding != null or atvs.is_empty(): return null
	var p := player.global_position
	for a in atvs:
		if Vector2(a.global_position.x - p.x, a.global_position.z - p.z).length() < 2.6: return a
	return null

# ------------------------------------------------------------------ interaction
func _interact() -> void:
	if player.riding != null:
		player.dismount(); sfx.ui_click(); hud.show_toast("", 0.0); return
	var quad = _atv_near()
	if quad != null:
		player.mount(quad); sfx.ui_click()
		hud.show_toast("Look where you want to go. {interact} gets off." if Controls.mode() != "off" else ("Triggers drive, {steer} steers, {interact} gets off. Animals hear the engine a long way off." if Controls.by_pad else "{steer} drive and steer, {brake} brakes, {interact} gets off. Animals hear the engine a long way off."), 6.0)
		return
	if player.perch != null:
		player.climb_down(); sfx.ui_click(); hud.show_toast("", 0.0); return
	if animals.nearest_carcass(player.global_position, 3.2): _try_harvest(); return
	var hide = stands.near(player.global_position)
	if hide != null and Stands.DECOYS.has(hide.kind):
		if hide.owner == 0: _set_up()
		return
	if hide != null:
		if hide.kind == "stand" and not clipped:
			clipped = true; sfx.play("bolt", -6.0, 1.25); sfx.play("bolt2", -10.0, 1.5)
			hud.show_toast("Harness on, clipped to the lifeline. Stay clipped from the ground up and back down again: most falls happen getting on and off the stand. Your gun comes up after you on a line, unloaded." if not Game.profile.get("clip_told", false) else "Clipped to the lifeline.", 9.0 if not Game.profile.get("clip_told", false) else 2.5)
			Game.profile.clip_told = true; return
		player.climb(Stands.perch_of(hide)); sfx.ui_click()
		if hide.kind == "stand": player.yaw = hide.at[2]
		return
	var cam = cams.near(player.global_position) if cams != null else null
	if cam != null: _check_cam(cam); return
	var pt = _point_near()
	if pt != null:
		if pt.kind == "tower":
			player.climb({"pos": pt.top, "base": pt.base}); sfx.ui_click()
			hud.show_toast("%s: animals see and smell you less up here. Press {interact} to climb down." % pt.name, 5.0)
		elif pt.kind == "range": world.structures.range_.reset(); sfx.ui_click()
		else: _open_lodge(pt)
		return
	var i: int = animals.tracks.nearest_blood(player.global_position, 4.0)          # blood first: that is the trail to follow
	var s: int = signs.nearest(player.global_position) if signs != null else -1
	if i < 0 and s >= 0: hud.show_toast(signs.read(s, world.time_of_day), 9.0); sfx.ui_click(); tally("sign"); return
	if i < 0: i = animals.tracks.nearest(player.global_position, 3.0)
	if i >= 0: _read_tracks(i)

func _open_lodge(pt: Dictionary) -> void:
	playing = false; Controls.stop()
	if not autotest: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.open_lodge(true, pt.name, world.structures.points)

## Sleep at the lodge or a camp until the given hour.
func _rest(hour: float) -> void:
	if net.is_client():
		hud.show_toast("In a multiplayer hunt only the host can rest and move the clock on.", 5.0); return
	var d := fposmod(hour - world.time_of_day, 24.0)
	cams.skip(world.time_of_day, d, animals.tracks.clock)
	world.time_of_day = hour
	animals.tracks.clock += d
	world.weather.skip(d)
	world.update_sun(1.0, wind)
	for a in animals.deer:
		if not a.dead and a.state != "wounded": a.awareness = 0.0; a.set_state("graze", 2.0)
	hud.show_toast("You rest. It is now %02d:%02d  ·  %s" % [int(hour), int(fmod(hour, 1.0) * 60.0), world.weather_text()], 5.0)
	if net.active:
		for id in net.peers:
			if net.peers[id].ready: net._world.rpc_id(id, net.world_state())
		net.notice_all("%s rested at camp. It is now %02d:%02d." % [net.my_name(), int(hour), int(fmod(hour, 1.0) * 60.0)])

func _fast_travel(pt: Dictionary) -> void:
	if pt.kind == "lodge": player.spawn(start_pos, world.structures.spawn_yaw)
	else: player.spawn(pt.spawn, pt.yaw)
	cams.skip(world.time_of_day, 0.5, animals.tracks.clock)
	world.time_of_day = fmod(world.time_of_day + 0.5, 24.0); animals.tracks.clock += 0.5
	if partner != null and partner.mode != "gone": partner.join()
	hud.show_toast("You hike to %s" % pt.name, 4.0)

## Something that counts toward a goal: says so when that reaches one.
func tally(what: String) -> void:
	Goals.note(what); _goal_check()
func _goal_check() -> void:
	var told := Goals.check()
	if told != "": hud.show_toast(told if hud.toast_t <= 0.5 else hud.toast.text + "\n" + told, 8.0); sfx.cash()

func _read_tracks(i: int) -> void:
	hud.show_toast(animals.tracks.inspect(i, world.time_of_day), 9.0)
	sfx.ui_click(); tally("sign")

func _on_time_pick(h: float) -> void:
	if net.is_client(): return
	if world != null:
		world.time_of_day = h; world.update_sun(1.0)

# ------------------------------------------------------------------ harvest
func _try_harvest() -> void:
	var a = animals.nearest_carcass(player.global_position, 3.2)
	if a == null: return
	if net.active and a.shooter != 0 and a.shooter != net.my_id:
		hud.show_toast("%s shot this %s: it is theirs to harvest." % [net.peer_name(a.shooter), a.sp.name], 4.0); return
	harvesting = a
	playing = false; Controls.stop()
	if not autotest: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var organs := []
	for w in a.wounds: if not organs.has(w): organs.append(w)
	var vital := organs.any(func(o): return o in ["Heart", "Lungs", "Brain", "Spine", "Neck"])
	var clean: bool = vital and a.shots_taken <= 1
	var pay: float = Catalog.pay(a.sp, a.trophy_score)
	var notes := []
	var wid: String = a.get_meta("weapon", "rifle243")
	var wdef: Dictionary = Catalog.WEAPONS.get(wid, Catalog.WEAPONS["rifle243"])
	if clean: pay *= 1.25; notes.append("Clean one-shot kill +25%")
	if wdef.kind == "bow": pay *= 1.2; notes.append("Archery harvest +20%")
	elif wdef.kind == "crossbow": pay *= 1.1; notes.append("Crossbow harvest +10%")
	elif wid == "muzzle50": pay *= 1.15; notes.append("Muzzleloader harvest +15%")
	elif wdef.kind == "handgun": pay *= 1.1; notes.append("Handgun harvest +10%")
	if partner != null and partner.mode != "gone": pay *= 1.0 - Partner.SHARE; notes.append("Sam's share −%d%%" % roundi(Partner.SHARE * 100.0))
	if organs.has("Stomach"): pay *= 0.85; notes.append("Gut shot, meat damage −15%")
	if a.shots_taken > 2: pay *= 0.9; notes.append("Multiple shots −10%")
	if a.protected() or a.has_meta("fine"):                     # the warden: nothing for it, and a fine (never more than he has)
		if not a.has_meta("fine"): a.set_meta("fine", mini(int(Game.profile.cash), 250 if a.sp.base == "deer" else 500))
		pay = -float(a.get_meta("fine")); notes = ["%s protected. The warden takes it and fines you" % ("Fawns, calves, lambs and cubs are" if a.young else "A sow with cubs is")]
	a.set_meta("pay", int(round(pay))); a.set_meta("clean", clean)
	var best := 0.0; var had := false
	for h in Game.profile.harvests: if h.species == a.sp.name: had = true; best = maxf(best, float(h.score))
	if had and pay > 0.0 and a.trophy_score > best: notes.append("Your best %s so far (it was %s)" % [a.sp.name, str(best)])
	var tracked := 0.0
	if a.hit_pos != null and a.death_pos != null: tracked = a.hit_pos.distance_to(a.death_pos)
	hud.show_harvest({
		"species": a.sp.name, "sex": a.sex_name, "weight": a.weight_kg,
		"score_text": ("%s · %s" % [str(a.trophy_score), a.rack()]) if a.rack() != "" else str(a.trophy_score),
		"distance": maxf(a.first_hit_dist, 0.0), "shots": maxi(a.shots_taken, 1), "tracked": tracked,
		"organs": ", ".join(organs) if organs.size() else "Unknown", "pay": int(round(pay)), "weapon": wdef.name,
		"notes": " · ".join(notes) if notes.size() else "Standard payout", "cards": a.get_meta("cards", []), "meat": meat_of(a) if pay > 0.0 else 0.0})
	_photograph(a)

## Boneless meat an animal gives, in kilograms (nothing from predators).
const MEAT := {"deer": 0.36, "elk": 0.38, "moose": 0.38, "pronghorn": 0.36, "bighorn": 0.36, "bear": 0.3, "turkey": 0.45}
const GIVE_PAY := 0.4                 # what a harvest still pays when the meat is given away: the hide and antlers
static func meat_of(a) -> float: return a.weight_kg * float(MEAT.get(a.sp.base, 0.0))
static func meals(kg: float) -> int: return roundi(kg * 2.2046 * 4.0)          # a quarter pound each

## The trophy photo: taken once per animal, while the harvest screen is up.
func _photograph(a) -> void:
	if a.has_meta("photo"): hud.set_photo(a.get_meta("photo_tex", null)); return
	a.set_meta("photo", "")
	if partner != null: partner.visible = false                 # Sam holds the camera
	var img: Image = await Trophy.photo(self, a)
	if partner != null: partner.visible = not partner.away
	if img == null or not is_instance_valid(a): return
	a.set_meta("photo", Game.save_photo(img, a.sp.name))
	var tex := ImageTexture.create_from_image(img)
	a.set_meta("photo_tex", tex)
	if harvesting == a: hud.set_photo(tex)

func _on_harvest_closed() -> void:
	var a = harvesting
	if a == null: return
	var pay: int = a.get_meta("pay"); var gave := 0.0
	if hud.harvest_given and pay > 0: gave = meat_of(a); pay = roundi(pay * GIVE_PAY); Goals.note("meals", meals(gave))
	Game.profile.cash = int(Game.profile.cash) + pay
	var organs := []
	for w in a.wounds: if not organs.has(w): organs.append(w)
	Game.profile.harvests.append({"species": a.sp.name, "sex": a.sex_name, "weight": a.weight_kg, "score": a.trophy_score,
		"distance": maxf(a.first_hit_dist, 0.0), "pay": pay, "organs": organs, "date": Time.get_unix_time_from_system(),
		"x": a.global_position.x, "z": a.global_position.z, "reserve": Reserve.id, "weapon": a.get_meta("weapon", "rifle243"), "photo": a.get_meta("photo", ""),
		"clean": a.get_meta("clean", false), "points": a.points, "av": a.antler_variant, "years": snappedf(a.years, 0.1), "season": Season.id(), "hour": snappedf(world.time_of_day, 0.1), "from": a.get_meta("from", ""), "called": a.get_meta("called", false),
		"tracked": a.hit_pos.distance_to(a.death_pos) if a.hit_pos != null and a.death_pos != null else 0.0, "team": partner != null and partner.mode != "gone", "gave": snappedf(gave, 0.1)})
	if net.active: net.send_harvested(a.nid)
	if is_instance_valid(a) and animals.deer.has(a): animals.remove(a)
	_save_world(); Game.save_profile()
	harvesting = null
	sfx.cash()
	var told := Goals.check()
	hud.show_toast("You gave %s of meat to the food pantry: about %d meals  ·  +$%d" % [Game.weight(gave), meals(gave), pay] if gave > 0.0 else "Harvest recorded · +$%d" % pay if pay >= 0 else "Fined $%d. Look with the binoculars first: they say what is protected." % -pay)
	if not _told_empty and not net.is_client() and animals.alive() <= animals.first_count * 0.2:
		_told_empty = true
		hud.show_toast("Harvest recorded · +$%d\nThere is little game left here. Reset game, on the main menu, brings the animals back." % pay, 8.0)
	if told != "": hud.show_toast(hud.toast.text + "\n" + told, 8.0)
	_resume()

# ------------------------------------------------------------------ multiplayer
func request_host() -> void:
	if net.active: return
	Game.save_settings()
	if started:
		net.host(); _bring_partner(); return
	if hud.picked_reserve != Reserve.id:
		Reserve.select(hud.picked_reserve); Game.settings.reserve = hud.picked_reserve; Game.save_settings()
	_host_after_build = true
	_on_start()

func request_join(address: String) -> void:
	if net.active: return
	Game.settings.mp_address = address; Game.save_settings()
	if started:       # leave the solo hunt first: start fresh and join from the menu
		Game.pending_join = address; Game.save_profile()
		get_tree().reload_current_scene(); return
	net.join(address)

## Joined player: the host told us where to go.
func join_world(reserve_id: String, ws: Dictionary) -> void:
	if reserve_id != Reserve.id: Reserve.select(reserve_id)
	hud.picked_reserve = reserve_id
	_pending_world = ws
	await _on_start()

var _pending_world := {}
func _arrive_as_guest() -> void:
	if not _pending_world.is_empty(): net.apply_world(_pending_world)
	world.update_sun(1.0, wind)
	# stand a few steps aside from the host at the lodge
	var side := Vector3(cos(world.structures.spawn_yaw), 0, -sin(world.structures.spawn_yaw))
	player.spawn(start_pos + side * (2.5 + (net.my_id % 5) * 1.5), world.structures.spawn_yaw)
	hud.loading.text = "Waiting for the animals…"
	net._in_world.rpc_id(1)

func on_joined() -> void:
	joined = true
	hud.loading.text = ""
	net.swap_hides()
	hud.show_toast("You joined %s's hunt. Press {chat} to chat." % net.peer_name(1), 6.0)

func on_host_left() -> void:
	hud.show_toast("The host ended the hunt. Returning to the menu…", 5.0)
	await get_tree().create_timer(4.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func leave_multiplayer() -> void:
	if not net.active: return
	var was_client := net.is_client()
	_save_world()
	net.leave()
	if was_client:      # the animals were the host's: start over on our own
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().reload_current_scene()

## Another hunter's shot, heard from where it was fired.
func remote_gunshot(origin: Vector3, kind := "gun") -> void:
	if player == null: return
	var d := origin.distance_to(player.global_position)
	match kind.trim_prefix("range:"):
		"bow": sfx.play_at("twang", origin, -4.0, 80.0, d / 340.0, 6.0, randf_range(0.95, 1.05))
		"quiet":
			sfx.play_at("shot_quiet", origin, 0.0, 1500.0, d / 340.0, 25.0, randf_range(0.95, 1.05))
			sfx.echo(-14.0 - linear_to_db(maxf(d / 60.0, 1.0)) * 0.5, d / 340.0)
		_:
			sfx.play_at("gunshot", origin, 0.0, 5000.0, d / 340.0, 60.0, randf_range(0.97, 1.03))
			sfx.echo(-linear_to_db(maxf(d / 60.0, 1.0)) * 0.5, d / 340.0)

func _friends() -> Array:
	var out := []
	for h in others(): out.append({"name": h.pname, "x": h.global_position.x, "z": h.global_position.z})
	return out

func _run_autotest() -> void:
	var t: Node = load("res://scripts/autotest.gd").new()
	t.m = self; add_child(t); t.run()

## Circles [x, z, r] of the animals (alive or dead) and other hunters within `reach` of p, for the hunter's collisions.
func _bodies_near(p: Vector3, reach: float) -> Array:
	var out := []
	if animals:
		for a in animals.deer:
			var ap: Vector3 = a.global_position
			if absf(ap.x - p.x) > reach + 2.0 or absf(ap.z - p.z) > reach + 2.0: continue
			var f := Vector3(sin(a.heading), 0.0, cos(a.heading))
			for off in [0.0, a.body_front, -a.body_back]:
				var q: Vector3 = ap + f * off
				out.append([q.x, q.z, a.body_r])
	if net:
		for h in others():
			var hp: Vector3 = h.global_position
			if absf(hp.x - p.x) < reach and absf(hp.z - p.z) < reach: out.append([hp.x, hp.z, 0.3])
	return out

# ------------------------------------------------------------------ safety lessons
var lesson: Lessons = null

## From the menu. Lessons made of questions run right there; the ones with animals need the country, so the scene starts over.
var guide: Guide = null

## The guided first hunt: starts by itself for a hunter who has never harvested anything, and any time from the lessons page.
func _begin_guide() -> void:
	Game.guide = false; Game.peaceful = false
	if guide != null: guide.queue_free()
	guide = Guide.new(); guide.m = self; hud.hud.add_child(guide); _apply_gear(); _bring_partner()

func _start_lesson(id: String) -> void:
	if id == "guide":
		if net.active: hud.show_toast("Leave the multiplayer hunt first (Multiplayer > Leave).", 5.0); return
		if not Reserve.DEFS[hud.picked_reserve].species.keys().any(func(k): return AnimalManager.SPECIES[k].base == "deer"): hud.picked_reserve = "cascade"
		Game.peaceful = false
		if started and hud.picked_reserve == Reserve.id: _begin_guide(); _resume()
		else: Game.guide = true; _travel(hud.picked_reserve)
		return
	if net.active: hud.show_toast("Leave the multiplayer hunt first (Multiplayer > Leave).", 5.0); return
	if not Lessons.in_field(id): hud.ask_questions(id); return
	if started: _save_world(true); Game.save_profile()
	Game.lesson = id
	if started or Reserve.id != Lessons.RESERVE:
		Reserve.select(Lessons.RESERVE); Game.auto_start = true
		get_tree().reload_current_scene()
	else: _on_start()

func _leave_lesson(id := "") -> void:
	Game.lesson = ""; Controls.stop()
	Reserve.select(id if id != "" else str(Game.settings.reserve))
	if id != "": Game.settings.reserve = id; Game.save_settings(); Game.auto_start = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()
