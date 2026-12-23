extends Node3D
class_name WeaponSystem
## The hunter's hands: rifles, shotgun, revolver, bows (ballistics, sway, recoil, reloads),
## binoculars, the Scout device, game calls and scent spray. Definitions live in Catalog.

const G := 9.81
const VIEW := {   # model kind -> [hip position, hip rotation, aimed position, aimed rotation]
	"rifle": [Vector3(0.16, -0.17, -0.38), Vector3(0, 0.05, 0), Vector3(0, 0, -0.05), Vector3.ZERO],
	"shotgun": [Vector3(0.15, -0.12, -0.26), Vector3(0, 0.06, 0), Vector3(0, -0.004, -0.2), Vector3.ZERO],
	"revolver": [Vector3(0.17, -0.15, -0.42), Vector3(0.05, 0.08, 0), Vector3(0, -0.002, -0.42), Vector3.ZERO],
	"compound": [Vector3(-0.2, -0.12, -0.55), Vector3(0, 0.12, 0.3), Vector3(-0.06, -0.06, -0.62), Vector3(0, 0, 0.05)],
	"recurve": [Vector3(-0.2, -0.12, -0.55), Vector3(0, 0.12, 0.4), Vector3(-0.05, -0.05, -0.62), Vector3(0, 0, 0.25)],
	# v0.10 guns: the models' sight line is on y = 0 (see ViewModels._gun), so the aimed pose is straight ahead
	"ar15": [Vector3(0.15, -0.15, -0.12), Vector3(0, 0.05, 0), Vector3(0, 0, 0.02), Vector3.ZERO],
	"r700": [Vector3(0.16, -0.15, -0.14), Vector3(0, 0.05, 0), Vector3(0, 0, 0.0), Vector3.ZERO],
	"lever": [Vector3(0.16, -0.15, -0.12), Vector3(0, 0.05, 0), Vector3(0, 0, 0.0), Vector3.ZERO],
	"muzzle": [Vector3(0.16, -0.14, -0.12), Vector3(0, 0.05, 0), Vector3(0, 0, 0.0), Vector3.ZERO],
	"xbow": [Vector3(0.15, -0.15, -0.1), Vector3(0, 0.05, 0), Vector3(0, 0, 0.02), Vector3.ZERO],
}
## Guns that are cycled by hand (a bolt or lever sound after each shot).
const HAND_CYCLED := ["rifle", "r700", "lever", "shotgun"]

## kind: "gun", "quiet" (suppressed) or "bow"
signal fired(origin: Vector3, loud: float, kind: String)
signal hit(info: Dictionary)
signal used(id: String)          # a call was blown or scent spray applied
signal changed                   # the item list changed (hotbar needs a refresh)

var player: Hunter
var world
var wind                         # Wind: bullets and arrows drift on it
var animals
var audio
var items := []
var index := 0
var aiming := false
var aim_blend := 0.0
var scope_zoom := 4.0
var cooldown := 0.0
var reloading := 0.0
var breath := 1.0
var holding := false
var winded := false             # ran out of breath: no holding again until you have some back
var sway_amp := 0.0             # the sway size, eased twice (no kinks): breath held, stopping or a rest never jerk the view
var _amp_to := 0.0
var exertion := 0.0
var sway_t := randf() * 100.0
var sway := Vector2.ZERO
var recoil := 0.0
var projectiles := []
var zoom_factor := 1.0
var base_fov := 70.0
var shots_fired := 0
var draw := 0.0                  # bow draw 0..1
var hold_t := 0.0                # seconds at full draw
var use_t := 0.0                 # call / spray raise animation
var steady := 1.0                # shooting sticks etc.
var bipod := false               # owns a bipod: steadier prone and crouched with rifles and the crossbow
var at_bench := false            # standing at the shooting range's bench: steady rest, free ammunition
var suppressor := false          # owns a suppressor: fitted to every rifle but the muzzleloader
var thermal := false             # the scope / monocular is showing the thermal picture (toggled with V)
var _zero := {}
var models := []                 # view model per item (or null)
var flash: OmniLight3D
var device
var arms: FPArms
var _raise := 1.0                # 0 just taken in hand, 1 up
var _body := [Vector3.ZERO, Vector3.ZERO]      # the weapon's shift and turn while it is worked (eased)
var _snd_t := 0.0
var _lag := Vector2.ZERO
var _block := 0.0               # metres the held thing is pushed back by something solid in front of it
var _last_aim := Vector2.ZERO

func _ready() -> void:
	base_fov = Game.settings.fov
	device = preload("res://scripts/device.gd").new(); add_child(device)
	flash = OmniLight3D.new(); flash.light_color = Color(1, 0.7, 0.4); flash.omni_range = 14; flash.light_energy = 0
	add_child(flash); flash.position = Vector3(0.1, -0.05, -1.2)
	arms = FPArms.new(); add_child(arms)
	rebuild()

var current: Dictionary:
	get: return items[index]

## Rebuilds the carried items from the saved loadout (called at start and after shopping).
const CALLS := {"call_deer": ["deer"], "call_grunt": ["deer", "moose"], "rattle": ["deer"], "call_elk": ["elk"], "call_turkey": ["turkey"], "call_predator": ["coyote", "fox", "bobcat"], "ecaller": ["coyote", "fox", "bobcat"]}
func rebuild() -> void:
	var keep: String = items[index].get("id", "") if items.size() else ""
	for m in models:
		if m: m.queue_free()
	items.clear(); models.clear()
	var guns: Array = Game.profile.loadout if not Game.peaceful else []
	if Game.lesson != "": guns = [lesson_gun]
	for wid in guns:
		if str(wid) != "" and Catalog.WEAPONS.has(wid) and (Game.owns(wid) or Game.lesson != ""):
			var def: Dictionary = Catalog.WEAPONS[wid]
			var it := {"kind": "weapon", "id": wid, "def": def, "name": def.slot, "ammo_i": 0, "mag": 0}
			it.mag = mini(def.magazine, Game.ammo(def.ammo[0]))
			items.append(it)
	items.append({"kind": "binoculars", "id": "binoculars", "name": "Binoculars", "zoom": 8.0})
	if Game.peaceful and Game.lesson == "": items.append({"kind": "camera", "id": "camera", "name": "Camera", "zoom": 4.0})
	items.append({"kind": "device", "id": "scout", "name": "Scout"})
	for cid in CALLS:                                          # only the calls something here will answer
		if Game.owns(cid) and Reserve.cfg.species.keys().any(func(k): return AnimalManager.SPECIES[k].base in CALLS[cid]): items.append({"kind": "call", "id": cid, "name": {"call_deer": "Deer Call", "call_grunt": "Grunt Call", "rattle": "Antlers", "call_elk": "Elk Call", "call_turkey": "Turkey Call",
			"call_predator": "Predator Call", "ecaller": "E-Caller"}[cid]})
	if Game.uses("scent_spray") > 0: items.append({"kind": "spray", "id": "scent_spray", "name": "Scent Spray"})
	for it in items:
		var m: Node3D = null
		match it.kind:
			"weapon":
				m = rifle_model(it.def) if it.def.model == "rifle" else ViewModels.build(it.def.model)
				if it.def.has("tint") and it.def.model != "rifle": ViewModels.tint(m, it.def.tint)
				if suppressed(it.def): ViewModels.add_suppressor(m)
			"binoculars": m = ViewModels.build_binoculars()
			"camera": m = ViewModels.build_camera()
			"call", "spray": m = ViewModels.build(it.id)
		if m: add_child(m); m.visible = false
		models.append(m)
	index = 0
	for i in items.size():
		if items[i].get("id", "") == keep: index = i
	reloading = 0.0; cooldown = 0.0; _auto_reload_t = 0.0
	scope_zoom = clampf(scope_zoom, scope_range()[0], scope_range()[1])
	changed.emit()

func suppressed(def: Dictionary) -> bool:
	return suppressor and def.get("kind", "") == "rifle" and def.get("model", "") != "muzzle"

## Zoom range of the scope on the gun in hand: guns with their own optic keep it; the bolt rifles take the best
## scope you own.
func scope_range() -> Array:
	var def: Dictionary = current.get("def", {}) if current else {}
	if def.get("own_scope", false): return def.zoom
	if Game.owns("scope_pro"): return [5.0, 25.0]
	return [4.0, 16.0] if Game.owns("scope_lr") else [3.0, 9.0]

func bino_range() -> Array:
	if current and current.kind == "camera": return [1.5, 14.0]
	return [6.0, 12.0] if Game.owns("binos_rf") else [8.0, 8.0]

## Zooms whatever he is looking through by `dz` steps.
func zoom_by(dz: float) -> void:
	if not aiming: return
	if current.kind in ["binoculars", "camera"]:
		var br := bino_range(); current.zoom = clampf(current.zoom + dz * (1.0 if current.kind == "binoculars" else 0.6 * sqrt(current.zoom)), br[0], br[1])
	else:
		var sr := scope_range(); scope_zoom = clampf(scope_zoom + dz, sr[0], sr[1])

static func rifle_model(def: Dictionary) -> Node3D:
	var root := Node3D.new()
	var r: Node3D = load("res://assets/polyhaven/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62_2k.gltf").instantiate()
	# model: barrel along +X, scope on top. Turn it so the barrel points down -Z (camera forward)
	r.rotation_degrees = Vector3(0, 90, 0)
	r.position = Vector3(0, -0.066, -0.25)     # scope axis on the camera axis, eyepiece just ahead of the eye
	root.add_child(r)
	var bolts := []; var rest := []
	for n in ["bolt_action_rifle_7_62_bolt_a", "bolt_action_rifle_7_62_bolt_b"]:
		var b: Node3D = r.find_child(n, true, false)
		if b: bolts.append(b); rest.append(b.position)
	if bolts.size() == 2: ViewModels.part(root, "bolt", bolts[0]); ViewModels.part(root, "bolt_b", bolts[1])
	var bullet := r.find_child("bolt_action_rifle_7_62_bullet_54mm", true, false)
	if bullet: bullet.visible = false
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 2   # viewmodel layer
		if def.has("tint"):     # the magnum wears a darker stock and blued steel
			for si in mi.mesh.get_surface_count():
				var m = mi.get_active_material(si)
				if m is BaseMaterial3D:
					m = m.duplicate(); m.albedo_color = def.tint; mi.set_surface_override_material(si, m)
	return root

# ------------------------------------------------------------ ballistics
func ammo_of(it: Dictionary) -> Dictionary:
	return Catalog.AMMO[it.def.ammo[it.ammo_i]]

## How deep a shot goes into this animal, in metres: less once it has slowed down, less in a tougher animal.
func penetration(p: Dictionary, speed: float, animal) -> float:
	return float(p.get("pen", 0.6)) * clampf(speed / float(p.v0), 0.3, 1.0) / sqrt(float(animal.sp.tough)) * (1.35 if float(animal.sp.tough) < 0.6 else 1.0)

func muzzle_vel(it: Dictionary) -> float:
	return it.def.get("vel", ammo_of(it).vel)

## Launch angle that puts the shot on the line of sight at `dist` metres.
func zero_angle(it: Dictionary, dist: float) -> float:
	var key := "%s|%s|%d" % [it.id, it.def.ammo[it.ammo_i], int(dist)]
	if _zero.has(key): return _zero[key]
	var drag: float = ammo_of(it).drag
	var lo := 0.0; var hi := 0.6
	for iter in 22:
		var a := (lo + hi) * 0.5
		var v0 := muzzle_vel(it)
		var vx := v0 * cos(a); var vy := v0 * sin(a); var x := 0.0; var y := 0.0
		var h := 0.001 if v0 > 200.0 else 0.004
		while x < dist and y > -50.0:
			var v := sqrt(vx * vx + vy * vy)
			vx -= drag * v * vx * h; vy -= (G + drag * v * vy) * h
			x += vx * h; y += vy * h
		if y < 0.0: lo = a
		else: hi = a
	_zero[key] = (lo + hi) * 0.5
	return _zero[key]

## Sight pins for bows: [[distance, angle below the top pin], ...]
func pins() -> Array:
	var it: Dictionary = current
	if it.kind != "weapon" or not it.def.has("pins"): return []
	var out := []
	var a0 := zero_angle(it, Game.u(it.def.pins[0]))
	for d in it.def.pins: out.append([d, zero_angle(it, Game.u(d)) - a0])
	return out

## Holdover marks under a scope's crosshair: [[distance in the player's unit, angle below the crosshair], ...].
## Worked out from the loaded ammunition, so they are right for whatever is in the magazine.
func holds() -> Array:
	var it: Dictionary = current
	if it.kind != "weapon" or not it.def.has("holds"): return []
	var out := []
	var a0 := zero_angle(it, Game.u(it.def.zero))
	for d in it.def.holds: out.append([d, zero_angle(it, Game.u(d)) - a0])
	return out

var _before_binos := 0
var lesson_gun := "rifle243"      # what a safety lesson puts in his hands
## The next thing on the belt, or the one before it.
func cycle(by: int) -> void: if items.size() > 1: select(posmod(index + by, items.size()))
## The binoculars, or back to what was in hand before them.
func swap_binos() -> void:
	if current.kind == "binoculars": select(_before_binos if _before_binos < items.size() and items[_before_binos].kind != "binoculars" else 0); return
	for i in items.size(): if items[i].kind == "binoculars": select(i); return

var _auto_reload_t := 0.0        # single-shot guns start reloading on their own after the shot

func select(i: int) -> void:
	if i < 0 or i >= items.size() or i == index: return
	if current.kind != "binoculars": _before_binos = index
	Controls.lower()
	index = i; aiming = false; reloading = 0.0; draw = 0.0; hold_t = 0.0; use_t = 0.0
	_auto_reload_t = 0.4 if _empty_single(current) else 0.0
	_raise = 0.0
	if audio: audio.ui_click()

## Can this item show a thermal picture? Any scoped gun with the thermal scope, or the binoculars with the monocular.
func has_thermal(it: Dictionary) -> bool:
	if it.kind == "binoculars": return Game.owns("thermal_mono")
	return it.kind == "weapon" and it.def.has("zoom") and Game.owns("thermal_scope")

## Looking through a thermal optic right now (thermal switched on, fully aimed through it).
func thermal_view() -> bool:
	return thermal and aim_blend > 0.92 and has_thermal(current)

## A single-shot gun (muzzleloader, crossbow) with nothing in it: it reloads itself when taken in hand.
func _empty_single(it: Dictionary) -> bool:
	return it.kind == "weapon" and it.def.get("auto_reload", false) and it.mag <= 0

func reload() -> void:
	var it: Dictionary = current
	if it.kind != "weapon" or it.def.kind == "bow" or reloading > 0.0 or it.mag >= it.def.magazine: return
	if Game.ammo(it.def.ammo[it.ammo_i]) - it.mag <= 0: return
	reloading = it.def.reload_time; aiming = false
	if audio and not it.def.get("per_round", false): audio.reload()

## Shotgun: switch between buckshot and slugs (empties the tube).
func cycle_ammo() -> void:
	var it: Dictionary = current
	if it.kind != "weapon" or it.def.ammo.size() < 2: return
	it.ammo_i = (it.ammo_i + 1) % it.def.ammo.size()
	it.mag = 0; reloading = 0.0
	reload()
	changed.emit()

func stance_sway() -> float:
	var s := 0.22 if player.stance == "prone" else (0.55 if player.stance == "crouch" else 1.0)
	var def: Dictionary = current.get("def", {}) if current and current.kind == "weapon" else {}
	if player.perch != null and player.perch.has("steady"): s = minf(s, float(player.perch.steady))         # seated in a blind or a stand
	if bipod and def.get("kind", "") in ["rifle", "crossbow"] and def.get("model", "") != "muzzle":
		s *= 0.4 if player.stance == "prone" else (0.7 if player.stance == "crouch" else 1.0)
	return s

func update(dt: float, active: bool) -> void:
	var it: Dictionary = current
	var def: Dictionary = it.get("def", {})
	var is_bow: bool = it.kind == "weapon" and def.kind == "bow"
	# the weapon follows the body's aim; head tracking only moves the eyes
	transform = Transform3D(player.camera.transform.basis.inverse() * player.aim_basis(), Vector3.ZERO)
	aiming = active and Controls.aim() and reloading <= 0.0 and not it.kind in ["device", "call", "spray"]
	if is_bow: aiming = aiming and it.mag > 0 and cooldown <= 0.0
	player.aiming = aiming; Controls.aiming = aiming
	aim_blend = lerpf(aim_blend, 1.0 if aiming else 0.0, 1.0 - exp(-dt * 14.0))
	if is_bow:
		draw = move_toward(draw, 1.0 if aiming else 0.0, dt / def.draw_time * (1.0 if aiming else 2.0))
		hold_t = hold_t + dt if draw > 0.98 else 0.0
	else:
		draw = 0.0; hold_t = 0.0
	var zoom: float = 1.0
	if aiming:
		if it.kind in ["binoculars", "camera"]: zoom = it.zoom
		elif def.has("zoom"): zoom = scope_zoom
		else: zoom = lerpf(1.0, def.ads_zoom, draw if is_bow else 1.0)
	var cam := player.camera
	var target_fov := base_fov / zoom
	var scoped: bool = it.kind in ["binoculars", "camera"] or def.has("zoom")
	cam.fov = target_fov if aiming and aim_blend > 0.9 and scoped else lerpf(cam.fov, base_fov if not aiming else target_fov, 1.0 - exp(-dt * 16.0))
	zoom_factor = base_fov / cam.fov

	exertion = clampf(exertion + (dt * 0.12 if player.running else -dt * 0.05), 0.0, 1.0)
	if breath <= 0.02: winded = true
	elif winded and breath >= (0.35 if not Controls.breath_pressed() else 1.0): winded = false
	holding = aiming and Controls.breath() and not winded
	breath = clampf(breath + (-dt / 6.0 if holding else dt / 4.0), 0.0, 1.0)
	sway_t += dt * (1.0 + exertion * 1.5)
	var rest := steady if not player.moving and player.stance != "prone" else 1.0
	if at_bench and not player.moving: rest = minf(rest, 0.3)         # elbows and fore-end on the bench
	if def.get("kind", "") == "crossbow": rest *= 0.9
	var fatigue := 1.0 + clampf((hold_t - float(def.get("hold", 99.0))) / 3.0, 0.0, 1.0) * 3.5 if is_bow else 1.0
	var amp: float = (def.sway if it.kind == "weapon" else 0.5) * stance_sway() * rest * fatigue * (1.0 + exertion * 2.5) * (0.15 if holding else 1.0) * Controls.steady() * 0.0018
	if not scoped: amp *= 2.2       # open sights and bows wander more in the hand (no magnification hides it)
	var ease := 1.0 - exp(-dt * 5.0)
	_amp_to = lerpf(_amp_to, amp, ease); sway_amp = lerpf(sway_amp, _amp_to, ease)
	sway = Vector2(sin(sway_t * 0.9) * 0.7 + sin(sway_t * 2.3) * 0.3, sin(sway_t * 1.3 + 1.0) * 0.6 + sin(sway_t * 0.5) * 0.4) * sway_amp * aim_blend
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-dt * 7.0))
	cam.rotation.x += sway.y + recoil
	cam.rotation.y += sway.x

	if cooldown > 0.0:
		cooldown -= dt
		if cooldown <= 0.0 and is_bow: it.mag = mini(1, Game.ammo("arrow"))       # nock the next arrow
	if use_t > 0.0: use_t -= dt
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0:
			var have: int = Game.ammo(def.ammo[it.ammo_i]) - it.mag
			if def.get("per_round", false):
				if have > 0: it.mag += 1; audio.play("reload", -8.0, 0.8)
				if it.mag < def.magazine and have > 1 and not Input.is_action_pressed("fire"): reloading = def.reload_time
			else:
				it.mag += mini(def.magazine - it.mag, have)
	if _auto_reload_t > 0.0:
		_auto_reload_t -= dt
		if _auto_reload_t <= 0.0 and it.kind == "weapon" and it.def.get("auto_reload", false): reload()
	if active and (Input.is_action_just_pressed("reload") or (Controls.auto_reload() and it.kind == "weapon" and it.mag <= 0 and cooldown <= 0.0 and reloading <= 0.0)): reload()
	if active and Input.is_action_just_pressed("ammo_type"): cycle_ammo()
	if active and Input.is_action_just_pressed("thermal") and has_thermal(it):
		thermal = not thermal
		if audio: audio.ui_click()
	var pull: bool = Input.is_action_just_pressed("fire") or Controls.trigger
	Controls.trigger = false
	if active and pull:
		if it.kind == "weapon":
			if is_bow:
				if draw > 0.95: _fire(it)
			elif reloading > 0.0 and def.get("per_round", false): reloading = 0.0      # stop topping up the tube
			elif reloading <= 0.0 and cooldown <= 0.0:
				if it.mag <= 0:
					if audio: audio.dry_fire()
				else: _fire(it)
		elif it.kind == "camera":
			if cooldown <= 0.0 and aim_blend > 0.9: cooldown = 0.7; used.emit("camera")
		elif it.kind in ["call", "spray"] and cooldown <= 0.0:
			if it.kind == "spray" and Game.uses("scent_spray") <= 0:
				if audio: audio.dry_fire()
			else:
				cooldown = 4.0 if it.kind == "call" else 2.0; use_t = 1.6
				used.emit(it.id)

	_raise = minf(1.0, _raise + dt / 0.35)
	_place_viewmodel(it, dt)
	flash.light_energy = maxf(0.0, flash.light_energy - dt * 80.0)
	_update_projectiles(dt)

func _place_viewmodel(it: Dictionary, dt: float) -> void:
	for i in models.size():
		if models[i]: models[i].visible = i == index
	var m: Node3D = models[index]
	var kind: String = it.def.model if it.kind == "weapon" else ("device" if it.kind == "device" else str(it.id))
	if it.kind == "device": m = device
	if m == null: arms.visible = false; return
	var bob := sin(player.head_bob) * 0.012 if player.moving and not aiming else 0.0
	var bobx := cos(player.head_bob * 0.5) * 0.008 if player.moving and not aiming else 0.0
	# the weapon trails a little behind a quick turn of the body
	var aim_now := Vector2(player.yaw, player.pitch)
	var turn := Vector2(wrapf(aim_now.x - _last_aim.x, -PI, PI), aim_now.y - _last_aim.y); _last_aim = aim_now
	if turn.length() > 0.5: turn = Vector2.ZERO
	_lag = (_lag - turn * 0.35) * exp(-dt * 11.0); _lag = _lag.limit_length(0.06)
	var lag := _lag * (1.0 - aim_blend)
	var up := _raise * _raise * (3.0 - 2.0 * _raise)
	var low := Vector3(0.02, -0.28, 0.06) * (1.0 - up)
	var move := {}; var t := 0.0; var state := "idle"
	var px := {}
	var bow_hand := 0.0
	match it.kind:
		"binoculars", "camera":
			m.visible = aim_blend < 0.92
			m.position = Vector3(lerpf(0.07, 0.0, aim_blend), lerpf(-0.12, -0.03, aim_blend) + bob, lerpf(-0.3, -0.12, aim_blend)) + low
			m.rotation = Vector3(lerpf(-0.5, 0.0, aim_blend), lerpf(0.12, 0.0, aim_blend), lerpf(-0.06, 0.0, aim_blend))
			if it.kind == "camera": m.position += Vector3(0.03, -0.02, -0.08) * (1.0 - aim_blend); m.rotation.y += 0.28 * (1.0 - aim_blend)          # held a little away, turned so the lens shows
		"call", "spray":
			var lift := clampf(sin(clampf(use_t / 1.6, 0.0, 1.0) * PI), 0.0, 1.0)
			m.position = Vector3(lerpf(0.15, 0.05, lift), lerpf(-0.17, -0.07, lift) + bob, lerpf(-0.34, -0.24, lift)) + low
			m.rotation = Vector3(lerpf(0.3, 1.1 if it.id == "call_elk" else 0.5, lift), lerpf(-0.3, 0.0, lift), 0.0) if it.kind == "call" else Vector3(0, 0.4, 0)
			if it.id == "call_elk": m.rotation.x = lerpf(0.5, -0.3, lift)
			if it.id == "rattle":                              # the two halves swing together and apart
				m.position = Vector3(0.0, lerpf(-0.17, -0.1, lift) + bob, lerpf(-0.46, -0.44, lift)) + low; m.rotation = Vector3(0.1, 0, 0)
				var hit := absf(sin(use_t * 13.0)) * lift
				for s in [-1.0, 1.0]:
					var x := Transform3D(Basis(Vector3(0, 0, 1), s * 0.5 * hit) * Basis(Vector3.RIGHT, 0.25 * hit * s), Vector3(-s * 0.07 * hit, 0.01 * hit, 0))
					px["a%d" % int(s)] = x; (m.get_node("a%d" % int(s)) as Node3D).transform = x
		"weapon":
			var def: Dictionary = it.def
			var v: Array = VIEW[def.model]
			var scoped: bool = def.has("zoom")
			var is_bow: bool = def.kind == "bow"
			m.visible = not scoped or aim_blend < 0.92
			var cyc := 0.0
			if cooldown > 0.0: cyc = clampf(1.0 - cooldown / def.cycle_time, 0.0, 1.0)
			var moves: Dictionary = FPGrips.MOVES.get(kind, {})
			if reloading > 0.0 and moves.has("reload"):
				move = moves.reload; t = clampf(1.0 - reloading / def.reload_time, 0.0, 1.0); state = "reload"
			elif cooldown > 0.0 and moves.has("cycle"): move = moves.cycle; t = cyc; state = "cycle"
			for s in move.get("snd", []):
				if _snd_t < s[0] and t >= s[0] and audio: audio.play(s[1], s[2], s[3])
			_snd_t = t
			px = FPGrips.parts_at(kind, move, t)
			for n in m.get_meta("parts", {}): ViewModels.set_part(m, n, px.get(n, Transform3D()))
			var b := FPGrips.body_at(move, t)
			var ease_b := 1.0 - exp(-dt * 13.0)
			_body = [(_body[0] as Vector3).lerp(b[0], ease_b), (_body[1] as Vector3).lerp(b[1], ease_b)]
			var kick := sin(cyc * PI) * 0.03 if cyc > 0.0 and scoped and not is_bow else 0.0
			var bt := aim_blend if not is_bow else maxf(draw, aim_blend)
			var p: Vector3 = (v[0] as Vector3).lerp(v[2], bt); var r: Vector3 = (v[1] as Vector3).lerp(v[3], bt)
			m.position = p + _body[0] + low + Vector3(bobx, bob - kick + recoil * 0.25, recoil * 0.6)
			m.rotation = r + (_body[1] as Vector3) * (PI / 180.0) + Vector3(kick + recoil * 1.2 - 0.5 * (1.0 - up), 0, kick * 3.0)
			if is_bow:
				var vis := smoothstep(0.2, 1.0, draw)
				bow_hand = smoothstep(0.0, 0.2, draw)
				ViewModels.set_draw(m, vis, it.mag > 0 or (state == "cycle" and t > 0.74))
				px["nock"] = Transform3D(Basis(), Vector3(0, 0, vis * float(m.get_meta("pull"))))
			if m.has_meta("bolt_arrow"): m.get_meta("bolt_arrow").visible = it.mag > 0 or (state == "reload" and t > 0.78)
	if it.kind != "device":
		m.position += Vector3(-lag.x * 0.5, lag.y * 0.5, 0); m.rotation += Vector3(lag.y, lag.x, 0)
	if it.kind != "device": _push_back(m, dt)       # (the Scout's pose isn't rebuilt every frame)
	arms.visible = m.visible
	if not m.visible or not FPGrips.GRIPS.has(kind): arms.visible = false; return
	var want := [FPGrips.hand_at(kind, move, "L", t, px), FPGrips.hand_at(kind, move, "R", t, px)]
	if it.kind == "weapon" and it.def.kind == "bow" and state == "idle":         # the string hand comes up to draw
		want[1] = [["pocket", 1.0 - bow_hand, Transform3D()], ["R", bow_hand, px.nock]]
	arms.pose(m, kind, state, want, dt)
	var prop := ""; var hand := 1
	for q in move.get("prop", []):
		if t >= q[0] and t < q[1]: prop = q[2]; hand = q[3]
	arms.hold_prop(prop, hand)

## Held things are solid too: when a tree, rock or wall is closer than the muzzle (or the front of whatever
## is in hand), the gun is drawn back toward the body and its muzzle tips up along the obstacle instead of
## passing into it.
func _push_back(m: Node3D, dt: float) -> void:
	var reach := _reach(m)
	var cam := player.camera
	var a := cam.global_position
	var dir := -cam.global_transform.basis.z
	var into := 0.0
	if world != null and reach > 0.05 and not (player.perch != null and player.perch.get("kind", "") == "blind"):      # (out of the blind's window)
		var t: float = world.obs.ray(a, a + dir * reach, Obstacles.WALK | Obstacles.SHOT)
		if t >= 0.0: into = reach * (1.0 - t)
	_block = lerpf(_block, into, 1.0 - exp(-dt * (20.0 if into > _block else 8.0)))
	if _block < 0.002: return
	var k := clampf(_block / maxf(reach * 0.6, 0.1), 0.0, 1.0)
	# a little back toward the chest; the rest is taken up by raising the muzzle, so the gun stays in view
	m.position += Vector3(0.04 * k, -0.06 * k, minf(_block, 0.22))
	m.rotation.x += 1.15 * k             # muzzle up, along the trunk
	m.rotation.z -= 0.3 * k

## How far in front of the eye the held model reaches, measured from the model once.
func _reach(m: Node3D) -> float:
	if not m.has_meta("reach"):
		var box := ShapeFit.node_aabb(m)
		m.set_meta("reach", maxf(-box.position.z, box.end.z) * maxf(m.scale.z, 0.01))
	return float(m.get_meta("reach")) - m.position.z

static func shaft_gun(def: Dictionary) -> bool: return def.kind in ["bow", "crossbow"]

func _fire(it: Dictionary) -> void:
	var def: Dictionary = it.def
	var am := ammo_of(it)
	it.mag -= 1
	if not at_bench: Game.add_ammo(def.ammo[it.ammo_i], -1)          # range ammunition is on the lodge
	cooldown = def.cycle_time; shots_fired += 1
	var cam := player.camera
	var origin := cam.global_position
	var dir := -global_transform.basis.z
	if aim_blend < 0.8 and def.kind != "bow":   # hip fire is inaccurate
		var slop := 0.03 if def.has("zoom") else 0.018
		dir = (dir + Vector3(randf_range(-slop, slop), randf_range(-slop, slop), randf_range(-slop, slop))).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	dir = dir.rotated(right, zero_angle(it, Game.u(def.zero)))
	var v0 := muzzle_vel(it)
	var spread: float = am.get("spread", 0.0)
	for k in int(am.get("pellets", 1)):
		var d := dir
		if spread > 0.0: d = (d + Vector3(randfn(0.0, spread), randfn(0.0, spread), randfn(0.0, spread))).normalized()
		var shaft: bool = def.kind in ["bow", "crossbow"]
		projectiles.append({"pos": origin, "start": origin, "vel": d * v0, "v0": v0, "drag": am.drag, "life": 7.0 if shaft else 3.0,
			"power": am.power * def.get("power_mul", 1.0), "pen": am.pen * def.get("power_mul", 1.0), "cut": am.get("cut", 1.0), "weapon": it.id, "arrow": shaft})
	var quiet := suppressed(def)
	recoil += def.recoil * (0.5 if player.stance == "prone" else 1.0) * (0.8 if quiet else 1.0)
	Controls.rumble(0.3, clampf(float(def.recoil) * 14.0, 0.15, 1.0), 0.09 if shaft_gun(def) else 0.18)
	if def.kind == "bow":
		draw = 0.0; hold_t = 0.0
		if audio: audio.bow_shot()
	elif def.kind == "crossbow":
		if audio: audio.bow_shot()
	else:
		flash.light_energy = 1.2 if quiet else 6.0
		if audio:
			if quiet: audio.gunshot_quiet(def.pitch, def.db)
			else: audio.gunshot(def.pitch, def.db)
			if def.model in HAND_CYCLED: audio.bolt_cycle(0.8 if def.kind == "shotgun" else 1.0)
	if def.get("auto_reload", false) and it.mag <= 0: _auto_reload_t = def.cycle_time
	fired.emit(origin, def.loud * (0.4 if quiet else 1.0), "bow" if def.kind in ["bow", "crossbow"] else ("quiet" if quiet else "gun"))

func _update_projectiles(dt: float) -> void:
	var h := 1.0 / 400.0
	var gust: Vector3 = wind.dir * wind.speed if wind != null else Vector3.ZERO
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var remaining := dt
		var done := false
		while remaining > 0.0 and not done:
			var step := minf(h, remaining); remaining -= step
			var v: Vector3 = p.vel
			# drag acts against the air, and the air is moving: that is all wind drift is
			var air: Vector3 = v - gust
			var push: float = p.drag * air.length() * step
			v.x -= push * air.x
			v.y -= G * step + push * air.y
			v.z -= push * air.z
			p.vel = v
			var a: Vector3 = p.pos
			var b: Vector3 = a + v * step
			var cands := []
			var ah = animals.raycast(a, b)
			if ah: cands.append(["animal", ah.t])
			var tt: float = world.segment_tree_hit(a, b)
			if tt >= 0.0: cands.append([world.last_hit_kind, tt])
			var butt = world.structures.range_.crossing(a, b)          # a target on the lodge's shooting range
			if butt != null and butt.target.kind != "paper": cands.append(["target", butt.t])
			if b.y < world.height_at(b.x, b.z):
				var lo := 0.0; var hi := 1.0
				for k in 10:
					var m := (lo + hi) * 0.5; var q := a.lerp(b, m)
					if q.y < world.height_at(q.x, q.z): hi = m
					else: lo = m
				cands.append(["ground", hi])
			if cands.size() > 1: cands.sort_custom(func(x, y): return x[1] < y[1])
			if butt != null and (cands.is_empty() or butt.t <= cands[0][1]): world.structures.range_.strike(butt, p.arrow, v.normalized(), audio)
			if cands.size():
				var kind: String = cands[0][0]
				var at := a.lerp(b, cands[0][1])
				var dist := at.distance_to(p.start)
				var energy: float = clampf(pow(v.length() / p.v0, 2.0) * 1.15, 0.45, 1.2) * p.power
				if kind == "animal":
					var line := v.normalized()
					var path: Dictionary = ah.animal.shot_path(at, line, penetration(p, v.length(), ah.animal))
					var struck: Array = path.zones if path.zones.size() else ah.zones
					hit.emit({"kind": kind, "animal": ah.animal, "zones": struck, "path": path, "line": line, "point": at, "dist": dist, "energy": energy, "cut": p.cut, "weapon": p.weapon, "arrow": p.arrow})
				else:
					hit.emit({"kind": kind, "point": at, "dist": dist, "arrow": p.arrow})
				if audio: audio.impact(kind, dist, p.arrow)
				projectiles.remove_at(i); done = true
				break
			p.pos = b
			p.life -= step
			if p.life <= 0.0:
				projectiles.remove_at(i); done = true
