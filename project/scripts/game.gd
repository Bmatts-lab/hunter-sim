extends Node
## Autoload: input bindings, settings and the saved hunter profile (cash, gear, ammunition, harvest log).

const SETTINGS_PATH := "user://settings.json"
const PROFILE_PATH := "user://profile.json"
const WELCOME_GRANT := 1000

var settings := {"quality": "medium", "sensitivity": 1.0, "volume": 0.8, "fov": 70.0, "day_minutes": 48.0, "start_hour": 5.67,
	"reserve": "cascade", "head_tracking": false, "ht_port": 4242, "ht_inv_yaw": false, "ht_inv_pitch": false, "vsync": "smooth",
	"player_name": "", "mp_address": "", "yards": true, "precip": true}
var profile := {"cash": 0, "harvests": []}
var testing := false            # automated test run: uses a throw-away profile and never saves
var auto_start := false         # set before reloading the scene to travel straight into another reserve
var pending_join := ""          # set before reloading the scene to join a multiplayer hunt from a solo one

func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("autotest")
	_bind_inputs()
	settings.merge(_load(SETTINGS_PATH), true)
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
	apply_vsync()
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

## V-Sync: "smooth" (mailbox: no tearing, and no drop to 30 fps when a frame runs long), "off", or "classic" (strict 60/30).
const VSYNC_MODES := {"smooth": DisplayServer.VSYNC_MAILBOX, "off": DisplayServer.VSYNC_DISABLED, "classic": DisplayServer.VSYNC_ENABLED}
func apply_vsync() -> void:
	DisplayServer.window_set_vsync_mode(VSYNC_MODES.get(str(settings.vsync), DisplayServer.VSYNC_MAILBOX))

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
	if mode == "normal" or not GRAPHICS_MODES.has(mode):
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

func _bind_inputs() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"run": KEY_SHIFT, "crouch": KEY_C, "prone": KEY_Z, "reload": KEY_R, "interact": KEY_E,
		"device": KEY_M, "device_alt": KEY_TAB, "pause": KEY_ESCAPE, "flashlight": KEY_F, "ammo_type": KEY_X, "chat": KEY_T,
		"slot_1": KEY_1, "slot_2": KEY_2, "slot_3": KEY_3, "slot_4": KEY_4, "slot_5": KEY_5, "slot_6": KEY_6, "slot_7": KEY_7, "slot_8": KEY_8,
		"slot_9": KEY_9, "slot_10": KEY_0, "thermal": KEY_V,
	}
	for action in keys:
		if not InputMap.has_action(action): InputMap.add_action(action)
		var ev := InputEventKey.new(); ev.physical_keycode = keys[action]
		InputMap.action_add_event(action, ev)
	for pair in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]): InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new(); mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)

func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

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
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(settings))

func save_profile() -> void:
	if testing: return   # test runs never touch the real save
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(profile))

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
