extends Node
## Autoload: settings and the saved hunter profile (cash, gear, ammunition, harvest log).

## Progress and settings live in a "Saved" folder next to the game, so a copy on a thumb drive keeps its
## hunter on every PC. If that folder can't be written (the game sits in Program Files, a read-only share),
## they fall back to the per-PC folder (user://). Graphics mode stays per PC on purpose: each PC has its own card.
const SAVE_FOLDER := "Saved"
var data_dir := "user://"
var data_dir_portable := false
var SETTINGS_PATH := "user://settings.json"
var PROFILE_PATH := "user://profile.json"
const WELCOME_GRANT := 1000

var settings := {"quality": "medium", "sensitivity": 1.0, "volume": 0.8, "fov": 70.0, "day_minutes": 48.0, "start_hour": 5.67,
	"reserve": "cascade", "head_tracking": false, "ht_port": 4242, "ht_inv_yaw": false, "ht_inv_pitch": false, "vsync": "smooth",
	"player_name": "", "mp_address": "", "yards": true, "precip": true, "fps_limit": "screen", "render_scale": "auto", "wildlife": "normal"}
var profile := {"cash": 0, "harvests": []}
var testing := false            # automated test run: uses a throw-away profile and never saves
var auto_start := false         # set before reloading the scene to travel straight into another reserve
var peaceful := false           # walking and watching: no gun on the belt, a camera instead
var lesson := ""                # set before reloading the scene to start a safety lesson in the field ("" = an ordinary hunt)
var guide := false              # start the next hunt with the guide (Guide)
var pending_join := ""          # set before reloading the scene to join a multiplayer hunt from a solo one

func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("autotest")
	_pick_data_dir()
	settings.merge(_load(SETTINGS_PATH), true)
	if not WILDLIFE.has(str(settings.wildlife)): settings.wildlife = "normal"
	if testing:
		profile = {"cash": 50000, "harvests": [], "owned": ["rifle243", "binoculars", "scout"], "ammo": {"a243": 24}, "uses": {}, "loadout": ["rifle243", ""], "v": 3}
		if OS.get_cmdline_user_args().has("old_save"):        # test the 0.10 cash adjustment on a pre-0.10 save
			profile.v = 2; profile.cash = 25300; _migrate()
		settings.head_tracking = false
		for a in OS.get_cmdline_user_args():
			if a.begins_with("reserve="): settings.reserve = a.substr(8)
			if a == "headtrack": settings.head_tracking = true
	else:
		profile.merge(_load(PROFILE_PATH), true)
		_migrate()
	Reserve.select(str(settings.reserve))
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))
	if bool(settings.get("fullscreen", false)) and not testing: set_fullscreen(true)
	apply_vsync()
	get_window().size_changed.connect(apply_text_size, CONNECT_DEFERRED); apply_text_size.call_deferred()
	apply_render_scale.call_deferred()
	# started from one of the "If it crashes - try Mode N" files: that mode works on this PC, so keep it for
	# the next start too (and after updates, which restart the game without the batch file)
	var cl := OS.get_cmdline_args()
	if not testing and (cl.has("--rendering-method") or cl.has("--rendering-driver")):
		set_graphics_mode(running_graphics_mode())

# ------------------------------------------------------------------ distance units
## The player picks yards (default) or metres in Settings. The game itself always works in metres.
func yards() -> bool: return bool(settings.get("yards", true))
func unit() -> String: return "yd" if yards() else "m"
## A round number in the player's unit (a sight pin, a rifle's zero, a scope mark), in metres.
func u(n: float) -> float: return n * 0.9144 if yards() else n
## A measured distance in metres, as text in the player's unit: "142 yd".
func dist(m: float) -> String: return "%d %s" % [roundi(m * 1.0936 if yards() else m), unit()]
## Weight as text: pounds with yards, kilograms with metres.
func weight(kg: float) -> String: return ("%d lb" % roundi(kg * 2.2046)) if yards() else ("%.1f kg" % kg)
## Temperature as text: Fahrenheit with yards, Celsius with metres.
func temp(c: float) -> String: return ("%d °F" % roundi(c * 1.8 + 32.0)) if yards() else ("%d °C" % roundi(c))
## Wind speed (m/s) as text: mph with yards, m/s with metres.
func wind_speed(ms: float) -> String: return ("%d mph" % roundi(ms * 2.237)) if yards() else ("%.1f m/s" % ms)
## Muzzle velocity (m/s) as text: feet per second with yards.
func velocity(ms: float) -> String: return ("%d fps" % roundi(ms * 3.281)) if yards() else ("%d m/s" % roundi(ms))
## Store text: "{100}" is a round distance in the player's unit ("100 yd"); "35 m" is a real distance, converted.
var _re_unit := RegEx.create_from_string("\\{(\\d+)\\}")
var _re_m := RegEx.create_from_string("(\\d[\\d,]*) m\\b")
func text(s: String) -> String:
	for mt in _re_unit.search_all(s): s = s.replace(mt.get_string(), "%s %s" % [mt.get_string(1), unit()])
	if not yards(): return s
	var out := ""; var at := 0
	for mt in _re_m.search_all(s):
		var v := float(mt.get_string(1).replace(",", "")) * 1.0936
		var r := roundi(v / 5.0) * 5 if v >= 50.0 else roundi(v)
		var t := str(r) if r < 1000 else "%d,%03d" % [r / 1000, r % 1000]
		out += s.substr(at, mt.get_start() - at) + t + " yd"; at = mt.get_end()
	return out + s.substr(at)

## Text size, from Settings: everything drawn flat on the screen grows, as far as the menus still fit the window.
const TEXT_SIZES := {"normal": 1.0, "large": 1.25, "huge": 1.5}
func text_scale() -> float:
	return clampf(minf(float(TEXT_SIZES.get(str(settings.get("text_size", "normal")), 1.0)), get_window().size.y / 700.0), 1.0, 1.5)
func apply_text_size() -> void:
	if not is_equal_approx(get_window().content_scale_factor, text_scale()): get_window().content_scale_factor = text_scale()

## Full screen, from Settings, F11 or Alt+Enter. Leaving it puts the window back the way it was.
signal fullscreen_changed(on)
var _window_mode := DisplayServer.WINDOW_MODE_WINDOWED
func is_fullscreen() -> bool: return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
func set_fullscreen(on: bool) -> void:
	if on != is_fullscreen():
		if on: _window_mode = DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else _window_mode)
	if bool(settings.get("fullscreen", false)) != on:
		settings.fullscreen = on; save_settings()
	fullscreen_changed.emit(on)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_F11 or (e.keycode == KEY_ENTER and e.alt_pressed)):
		set_fullscreen(not is_fullscreen()); get_viewport().set_input_as_handled()

## V-Sync: "smooth" (mailbox: no tearing, and no drop to 30 fps when a frame runs long), "off", or "classic" (strict 60/30).
const VSYNC_MODES := {"smooth": DisplayServer.VSYNC_MAILBOX, "off": DisplayServer.VSYNC_DISABLED, "classic": DisplayServer.VSYNC_ENABLED}
func apply_vsync() -> void:
	var mode: int = VSYNC_MODES.get(str(settings.vsync), DisplayServer.VSYNC_MAILBOX)
	if vsync_paces(): mode = DisplayServer.VSYNC_ENABLED
	DisplayServer.window_set_vsync_mode(mode)
	apply_fps_limit()

# ------------------------------------------------------------------ frame limit and render scale
## "Smooth" V-Sync (mailbox) keeps drawing frames the screen never shows: a 60 Hz screen and a card that
## can do 140 fps meant the card ran flat out for nothing. The limit stops at the screen's rate (or 60/30).
const FPS_LIMITS := ["screen", "60", "30", "off"]
func screen_hz() -> float:
	var hz := DisplayServer.screen_get_refresh_rate()
	return hz if hz > 20.0 else 60.0
func fps_target() -> float:
	match str(settings.get("fps_limit", "screen")):
		"60": return 60.0
		"30": return 30.0
		"off": return 0.0
	return roundf(screen_hz())
## A timer-made limit at the screen's rate never lines up with the screen: a "60" Hz screen really runs at
## 59.94, so every few seconds a frame is shown twice and the next one skipped - a jitter you see most through
## a scope, where the slightest motion is magnified. So when the limit is the screen's rate and V-Sync is on,
## V-Sync itself paces the frames (one per refresh, the card idles in between) and the timer stays off.
func vsync_paces() -> bool:
	if testing or str(settings.vsync) == "off": return false
	var lim := str(settings.get("fps_limit", "screen"))
	return lim == "screen" or (lim == "60" and absf(screen_hz() - 60.0) < 1.5)
func apply_fps_limit() -> void:
	Engine.max_fps = 0 if testing or vsync_paces() else int(fps_target())     # tests measure the real speed

## 3D drawn at a lower resolution and scaled up (FSR sharpening on Vulkan; plain on OpenGL). The HUD stays
## sharp. "auto" lowers the scale only while the game can't keep up, and raises it again when it can.
const RENDER_SCALES := ["auto", "100", "85", "70", "55"]
var render_scale := 1.0
var _rs_slow := 0.0; var _rs_fast := 0.0; var _rs_hold := 0.0; var _rs_frames := 0; var _rs_time := 0.0
func apply_render_scale() -> void:
	var v := str(settings.get("render_scale", "auto"))
	if v != "auto": render_scale = float(v) / 100.0
	elif testing: render_scale = 1.0
	_set_scale(render_scale)
func _set_scale(x: float) -> void:
	render_scale = clampf(x, 0.5, 1.0)
	var vp := get_viewport()
	if vp == null: return
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if gl or render_scale >= 0.999 else Viewport.SCALING_3D_MODE_FSR
	vp.fsr_sharpness = 0.35
	vp.scaling_3d_scale = render_scale

func _process(dt: float) -> void:
	if _queued.size() and WorkerThreadPool.is_task_completed(_writer):
		var q := _queued; _queued = []; _write_later(q[0], q[1])
	if testing or str(settings.get("render_scale", "auto")) != "auto": return
	if get_tree().paused: return
	_rs_frames += 1; _rs_time += dt; _rs_hold = maxf(_rs_hold - dt, 0.0)
	if _rs_time < 1.0: return
	var fps := _rs_frames / _rs_time
	_rs_frames = 0; _rs_time = 0.0
	if dt > 0.5: return                         # loading hitch, not a slow card
	var target := fps_target()
	if target <= 0.0: target = 60.0
	target = minf(target, 60.0) * 0.92          # aim for a steady 55+; higher refresh screens don't push the scale down
	if fps < target:
		_rs_slow += 1.0; _rs_fast = 0.0
		if _rs_slow >= 3.0 and render_scale > 0.6:
			_set_scale(render_scale - 0.05); _rs_slow = 0.0; _rs_hold = 20.0
	else:
		_rs_slow = 0.0; _rs_fast += 1.0
		if _rs_fast >= 6.0 and _rs_hold <= 0.0 and render_scale < 1.0:
			_set_scale(render_scale + 0.05); _rs_fast = 0.0; _rs_hold = 8.0

# ------------------------------------------------------------------ graphics mode (renderer)
## Which renderer the game starts with. Saved in user://graphics.cfg, which project.godot names as its settings
## override, so Godot reads it before it starts drawing - and it lives with the saves, so updates keep it.
## The "If it crashes - try Mode N" batch files still win (command-line options beat the file).
const GRAPHICS_PATH := "user://graphics.cfg"
const GRAPHICS_MODES := {
	"normal": {"name": "Normal (Vulkan, best looking)", "method": "forward_plus", "driver": "vulkan"},
	"simple": {"name": "Simpler graphics (Mobile)", "method": "mobile", "driver": "vulkan"},
	"older": {"name": "Older PCs (OpenGL)", "method": "gl_compatibility", "driver": ""},
	"dx12": {"name": "DirectX 12", "method": "forward_plus", "driver": "d3d12"},
}

func on_mac() -> bool: return OS.get_name() == "macOS"
## The modes this computer can use (DirectX is Windows only).
func graphics_modes() -> Array:
	return GRAPHICS_MODES.keys().filter(func(k): return k != "dx12" or OS.get_name() == "Windows")
func graphics_mode_name(k: String) -> String:
	if on_mac(): return {"normal": "Normal (best looking)", "simple": "Simpler graphics", "older": "Older Macs (OpenGL)"}.get(k, k)
	return GRAPHICS_MODES[k].name

## The mode saved for the next start ("normal" when there is no file).
func graphics_mode() -> String:
	var cf := ConfigFile.new()
	if cf.load(GRAPHICS_PATH) != OK: return "normal"
	return str(cf.get_value("hunter_sim", "mode", "normal"))

## The renderer actually running now, as one of the mode keys.
func running_graphics_mode() -> String:
	var m := RenderingServer.get_current_rendering_method()
	if m == "gl_compatibility": return "older"
	if m == "mobile": return "simple"
	return "dx12" if RenderingServer.get_current_rendering_driver_name() == "d3d12" else "normal"

## Saves the mode for the next start. Normal removes the file, so a fresh install and "Normal" are the same thing.
func set_graphics_mode(mode: String) -> void:
	if mode == "normal" or not graphics_modes().has(mode):
		if FileAccess.file_exists(GRAPHICS_PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(GRAPHICS_PATH))
		return
	var g: Dictionary = GRAPHICS_MODES[mode]
	var cf := ConfigFile.new()
	cf.set_value("rendering", "renderer/rendering_method", g.method)
	cf.set_value("rendering", "renderer/rendering_method.mobile", g.method)
	if g.driver != "": cf.set_value("rendering", "rendering_device/driver.windows", g.driver)
	cf.set_value("hunter_sim", "mode", mode)
	cf.save(GRAPHICS_PATH)

## Older saves (and brand-new ones) get the starter kit and a one-time grant to spend at the outfitter.
## v3 (0.10): harvests pay about a third of what they did, so cash saved under the old pay is divided by 3 once.
func _migrate() -> void:
	var v := int(profile.get("v", 0))
	if v == 2:
		var before := int(profile.get("cash", 0))
		profile.cash = int(round(before / 3.0))
		profile.v = 3
		if before > 0:
			profile.notice = "Hunter Sim 0.10 economy: harvests now pay less and the store costs more, so the cash you saved under the old pay was rescaled once, from $%s to $%s. Everything you own is kept." % [HUD._money(before), HUD._money(profile.cash)]
		save_profile()
		return
	if v >= 3: return
	profile.v = 3
	profile.cash = int(profile.get("cash", 0)) + WELCOME_GRANT
	profile.owned = ["rifle243", "binoculars", "scout"]
	profile.ammo = {"a243": 24}
	profile.uses = {}
	profile.loadout = ["rifle243", ""]
	save_profile()

func _load(path: String) -> Dictionary:
	for p in [path, path + ".bak"]:        # a damaged save (drive pulled mid-write) falls back to the last good one
		if not FileAccess.file_exists(p): continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null: continue
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			if p != path: print("saves: %s was damaged, using the backup" % path.get_file())
			return d
	return {}

## Loads a raw image shipped with the game (works in exported builds).
func load_image(path: String) -> Image:
	return Image.load_from_file(path)

## Raw little-endian float32 square image (height maps, Terrain3D control maps).
func load_raw_f32(path: String) -> Image:
	var b := FileAccess.get_file_as_bytes(path)
	var n := int(sqrt(b.size() / 4.0))
	return Image.create_from_data(n, n, false, Image.FORMAT_RF, b)

func save_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))
	if testing: return   # test runs never touch the real settings either
	_write_safely(SETTINGS_PATH, JSON.stringify(settings))

func save_profile() -> void:
	if testing: return   # test runs never touch the real save
	_write_safely(PROFILE_PATH, JSON.stringify(profile))

# ------------------------------------------------------------ where saves live
## Exported game: <game folder>/Saved when it can be written there. The first time, the hunter saved on
## this PC by an older version (in user://) is copied in, so nobody loses progress. Editor and tests: user://.
## Mac: also user:// (Library/Application Support), because the game folder there is the app itself, and
## replacing the app with a new version would take the saves with it.
func _pick_data_dir() -> void:
	var args := OS.get_cmdline_user_args()
	var forced := ""
	for a in args:
		if a.begins_with("save_dir="): forced = a.substr(9)      # tests: try the portable folder somewhere else
	if forced == "" and (testing or on_mac() or not OS.has_feature("template")): return
	var dir := forced if forced != "" else OS.get_executable_path().get_base_dir().path_join(SAVE_FOLDER)
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir): return
	var probe := dir.path_join(".write_test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null: return
	f.store_string("ok"); f.close(); DirAccess.remove_absolute(probe)
	data_dir = dir; data_dir_portable = true
	SETTINGS_PATH = dir.path_join("settings.json")
	PROFILE_PATH = dir.path_join("profile.json")
	# first start of a portable copy: bring this PC's existing hunter along
	for n in ["profile.json", "settings.json"]:
		var src := ProjectSettings.globalize_path("user://" + n)
		var dst := dir.path_join(n)
		if not FileAccess.file_exists(dst) and not FileAccess.file_exists(dst + ".bak") and FileAccess.file_exists(src):
			DirAccess.copy_absolute(src, dst)
			print("saves: copied %s from %s" % [n, src])
	print("saves: %s" % dir)

## Writes a save so that pulling a thumb drive mid-save can't wipe it: new file first, the old one kept as
## .bak, then the new one moved into place. _load falls back to the .bak if the main file is damaged.
func _write_safely(path: String, text: String) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("couldn't save %s (%s)" % [path, error_string(FileAccess.get_open_error())]); return
	f.store_string(text); f.flush(); f.close()
	var gp := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(gp + ".bak")
		DirAccess.rename_absolute(gp, gp + ".bak")
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), gp) != OK:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(tmp), gp)

# ------------------------------------------------------------ the world between hunts
## Each reserve's animals are kept in their own file next to the hunter's save, so they are where they were left the
## next time (and after an update). Only Reset game brings animals back.
const WILDLIFE := {"few": ["Few", 0.6], "normal": ["Normal", 1.0], "many": ["Many", 1.8]}
var _writer := -1

func world_path(id: String) -> String:
	if not testing: return data_dir.path_join("world_%s.json" % id)
	for a in OS.get_cmdline_user_args(): if a.begins_with("world_dir="): return a.substr(10).path_join("world_%s.json" % id)
	return ""                                    # tests start from a fresh reserve unless they ask for this

func load_world(id: String) -> Dictionary:
	var p := world_path(id)
	return _load(p) if p != "" else {}

## The writing is done on another thread (a thumb drive can take its time); `now` waits for it, for when the game is closing.
func save_world(id: String, w: Dictionary, now := false) -> void:
	var p := world_path(id)
	if p == "": return
	if now:
		if _writer >= 0: WorkerThreadPool.wait_for_task_completion(_writer); _writer = -1
		_queued = []; _write_safely(p, JSON.stringify(w)); return
	if _writer >= 0 and not WorkerThreadPool.is_task_completed(_writer): _queued = [p, w]; return          # still busy with the last one: this one goes next
	_write_later(p, w)

var _queued := []
func _write_later(p: String, w: Dictionary) -> void:
	if _writer >= 0: WorkerThreadPool.wait_for_task_completion(_writer)
	_writer = WorkerThreadPool.add_task(func(): _write_safely(p, JSON.stringify(w)))          # turning it into text takes longer than writing it

func forget_worlds() -> void:
	_queued = []
	if _writer >= 0: WorkerThreadPool.wait_for_task_completion(_writer); _writer = -1
	for id in Reserve.ORDER:
		var p := world_path(id)
		if p == "": continue
		for ext in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(p + ext): DirAccess.remove_absolute(ProjectSettings.globalize_path(p + ext))
	profile.erase("left")

## Reset game. "animals": every reserve is filled again. "all": the hunter starts over as well - money, gear, ammunition
## and the harvest log - with a copy of the old hunter kept beside the save. Settings and photos stay either way.
func reset(what: String) -> void:
	forget_worlds()
	if what == "all":
		if not testing and FileAccess.file_exists(PROFILE_PATH):
			save_profile()
			DirAccess.copy_absolute(ProjectSettings.globalize_path(PROFILE_PATH), ProjectSettings.globalize_path(data_dir.path_join("profile before reset.json")))
		var keep := {}
		for k in ["sightings", "lessons"]: if profile.has(k): keep[k] = profile[k]          # the photos stay, and so does what he learned
		profile = {"cash": 0, "harvests": []}
		_migrate()
		profile.merge(keep)
		profile.notice = "You start over: a .243 rifle, 24 rounds and $%s. Every reserve is full of game again. (Your old hunter is kept as \"profile before reset.json\" next to the save.)" % HUD._money(profile.cash)
	else: profile.notice = "The animals are back: every reserve is full of game again. Your money, gear and trophies are as they were."
	save_profile()

# ------------------------------------------------------------ trophy photos
## Pictures live next to the save ("Photos"), as ordinary JPEGs the hunter can copy or send.
func photo_dir() -> String:
	if testing:
		for a in OS.get_cmdline_user_args(): if a.begins_with("out="): return a.substr(4).path_join("photos")
	return ProjectSettings.globalize_path(data_dir).path_join("Photos")

var _photo_job := -1
## Anything still being written is finished before the game closes.
func _exit_tree() -> void:
	for t in [_writer, _photo_job]: if t >= 0: WorkerThreadPool.wait_for_task_completion(t)
	_writer = -1; _photo_job = -1
	if _queued.size(): _write_safely(_queued[0], JSON.stringify(_queued[1])); _queued = []

## Saves a picture and returns its file name ("" if it couldn't be written).
func save_photo(img: Image, what: String, later := false) -> String:
	if img == null or img.is_empty(): return ""
	var dir := photo_dir()
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir): return ""
	var name := "%s %s.jpg" % [Time.get_datetime_string_from_system().replace("T", " ").replace(":", "."), what.validate_filename()]
	if later:
		if _photo_job >= 0: WorkerThreadPool.wait_for_task_completion(_photo_job)
		_photo_job = WorkerThreadPool.add_task(func(): img.save_jpg(dir.path_join(name), 0.88)); return name          # don't hold up the hunt
	return name if img.save_jpg(dir.path_join(name), 0.88) == OK else ""

## Waits for the last picture to be on disk (it is about to be looked at).
func finish_photos() -> void:
	if _photo_job >= 0: WorkerThreadPool.wait_for_task_completion(_photo_job); _photo_job = -1

func load_photo(name: String) -> Image:
	if name == "" or name.get_file() != name: return null
	var p := photo_dir().path_join(name)
	return Image.load_from_file(p) if FileAccess.file_exists(p) else null

# ------------------------------------------------------------ inventory
func owns(id: String) -> bool:
	return profile.owned.has(id)

func ammo(id: String) -> int:
	return int(profile.ammo.get(id, 0))

func add_ammo(id: String, n: int) -> void:
	profile.ammo[id] = maxi(0, ammo(id) + n)

func uses(id: String) -> int:
	return int(profile.uses.get(id, 0))

## Buys one unit (a weapon, a box of ammunition, a piece of gear). Returns "" on success or the reason it failed.
func buy(id: String) -> String:
	var it := Catalog.item(id)
	if it.is_empty(): return "Unknown item"
	var kind := Catalog.kind(id)
	if kind in ["weapon", "gear"] and owns(id): return "Already owned"
	if int(profile.cash) < int(it.price): return "Not enough money"
	profile.cash = int(profile.cash) - int(it.price)
	match kind:
		"ammo": add_ammo(id, int(it.box))
		"uses": profile.uses[id] = uses(id) + int(it.uses)
		_:
			profile.owned.append(id)
			if kind == "weapon":
				add_ammo(it.ammo[0], Catalog.AMMO[it.ammo[0]].box)      # a new weapon comes with one box
				if str(profile.loadout[1]) == "" and str(profile.loadout[0]) != id: profile.loadout[1] = id
	save_profile()
	return ""

## The warden never sends a hunter out empty-handed: a few .243 rounds are always on the house.
func top_up_starter_ammo() -> void:
	if ammo("a243") < 8: profile.ammo["a243"] = 8

# ------------------------------------------------------------ wildlife journal
## Every animal photographed alive: {species, sex, doing, dist, photo, reserve, date}, oldest first.
func sightings() -> Array: return profile.get("sightings", [])
func add_sighting(s: Dictionary) -> void:
	if not profile.has("sightings"): profile.sightings = []
	profile.sightings.append(s)
	if profile.sightings.size() > 400: profile.sightings.pop_front()
	save_profile()
