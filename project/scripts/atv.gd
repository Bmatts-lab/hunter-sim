extends Node3D
class_name ATV
## A quad bike the hunter can ride: built from shaped parts, driven over the terrain (it climbs what a
## real quad climbs, is stopped by trees, rocks and deep water), with a four-stroke engine note that
## every animal for a quarter of a mile can hear.

const MAX_SPEED := 11.0            # m/s on the flat (about 25 mph)
const REVERSE_SPEED := 3.0
const ACCEL := 5.0
const BRAKE := 9.0
const DRAG := 0.55
const TURN := 1.5                  # rad/s at walking pace; less the faster you go
const MAX_GRADE := 0.62            # steeper than this and the wheels just spin
const BODY_R := 0.95
const WHEEL_R := 0.33

var world
var audio
var rider = null                   # the Hunter aboard, or null
var speed := 0.0                   # m/s, negative in reverse
var heading := 0.0                 # yaw, radians
var engine := 0.0                  # 0..1 how hard it is working (sound and noise)
var wheel_spin := 0.0
var steer := 0.0                   # -1..1, eased, for the front wheels
var bump := 0.0                    # shaken by rough ground
var on_trail := false              # on an old road: faster and smoother than crashing through the brush
var _engine_snd: AudioStreamPlayer3D
var _body: Node3D
var _parts := {}

## Where the rider's backside sits, in the quad's own space.
const SEAT := Vector3(0, 0.78, 0.1)

func _ready() -> void:
	_build()

func park(pos: Vector3, yaw := 0.0) -> void:
	heading = yaw; speed = 0.0; engine = 0.0
	global_position = Vector3(pos.x, world.ground_y(pos.x, pos.z) if world else pos.y, pos.z)
	_settle()

## The seat in world space (the hunter's feet sit here while riding).
func seat_point() -> Vector3:
	return global_transform * SEAT

func mount(h) -> void:
	rider = h
	if audio and _engine_snd == null:
		_engine_snd = audio.engine_at()
		add_child(_engine_snd); _engine_snd.position = Vector3(0, 0.5, 0.2)

func dismount() -> Vector3:
	rider = null; speed = 0.0; engine = 0.0
	if _engine_snd: _engine_snd.queue_free(); _engine_snd = null
	# step off to the left, onto ground the hunter can stand on
	for side in [-1.0, 1.0, -1.6, 1.6]:
		var p := global_transform * Vector3(side, 0.0, 0.0)
		p.y = world.ground_y(p.x, p.z)
		if world.in_bounds(p.x, p.z, 30.0) and not world.deep_water(p.x, p.z) and world.collide_trees(p, 0.35).distance_to(p) < 0.05:
			return p
	return global_position

## throttle: -1..1 (back is reverse), turn: -1..1, brake: true while the rider holds the brake.
func drive(dt: float, throttle: float, turn: float, brake: bool) -> void:
	var p := global_position
	# how steeply the ground rises ahead of the nose, in metres per metre (negative pointing downhill)
	var grade: float = _slope_ahead(p)
	on_trail = world.trail_at(p.x, p.z) > 0.45
	var top: float = MAX_SPEED * clampf(1.0 - maxf(grade, 0.0) * 1.3, 0.25, 1.0) * (1.0 if on_trail else 0.78)
	if grade > MAX_GRADE: throttle = minf(throttle, 0.0)            # too steep to climb
	if -grade > MAX_GRADE: throttle = maxf(throttle, 0.0)           # too steep to back up
	var want: float = throttle * (top if throttle > 0.0 else REVERSE_SPEED)
	var a := ACCEL * (1.0 - clampf(grade * signf(throttle if throttle != 0.0 else 1.0), -0.5, 0.9) * 0.8)
	if brake or (throttle == 0.0 and absf(speed) > 0.01):
		speed = move_toward(speed, 0.0, (BRAKE if brake else DRAG + absf(speed) * 0.25) * dt)
	if throttle != 0.0 and not brake:
		speed = move_toward(speed, want, a * dt)
	speed -= grade * 9.0 * 0.35 * dt                     # gravity pulls it back down the slope
	speed = clampf(speed, -REVERSE_SPEED, top)
	# steering: quick at walking pace, lazy at speed, reversed going backwards
	steer = lerpf(steer, turn, 1.0 - exp(-dt * 8.0))
	var rate: float = TURN * clampf(1.0 - absf(speed) / (MAX_SPEED * 1.6), 0.25, 1.0)
	var turned: float = steer * rate * dt * clampf(absf(speed) / 2.0, 0.0, 1.0) * signf(speed if absf(speed) > 0.01 else 1.0)
	heading += turned

	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var prev := p
	p += fwd * speed * dt
	var hit := false
	if not world.in_bounds(p.x, p.z, 30.0) or world.deep_water(p.x, p.z): p = prev; hit = true
	else:
		var ground: float = world.ground_y(p.x, p.z, prev.y)
		var pushed: Vector3 = world.collide_trees(Vector3(p.x, ground, p.z), BODY_R, maxf(prev.y, ground))
		if pushed.distance_to(Vector3(p.x, ground, p.z)) > 0.02: p = prev; hit = true
		else: p = Vector3(p.x, ground, p.z)
	if hit and absf(speed) > 0.5:
		if audio: audio.play_at("stomp", global_position, -6.0, 120.0, 0.0, 10.0, 0.7)
		bump = maxf(bump, minf(absf(speed) / MAX_SPEED, 1.0))
	if hit: speed = -speed * 0.12
	global_position = p

	var moved := prev.distance_to(p)
	wheel_spin += (moved / WHEEL_R) * signf(speed if absf(speed) > 0.001 else 1.0)
	engine = clampf(maxf(absf(throttle) * 0.75, absf(speed) / MAX_SPEED) + maxf(grade, 0.0) * 0.5, 0.18, 1.0)
	bump = maxf(bump * exp(-dt * 3.0), absf(world.slope_at(p.x, p.z)) * absf(speed) / MAX_SPEED * (0.2 if on_trail else 0.5))
	_settle(turned, dt)
	_sound()

func _sound() -> void:
	if _engine_snd:
		_engine_snd.pitch_scale = 0.75 + engine * 0.85 + absf(speed) / MAX_SPEED * 0.45
		_engine_snd.volume_db = lerpf(-14.0, 0.0, engine)

## Another player's quad: it goes where the network says its rider is (`seat` is the rider's seat in the world).
func follow(dt: float, seat: Vector3, h: float, spd: float, turn: float) -> void:
	var was := heading
	heading = lerp_angle(heading, h, 1.0 - exp(-dt * 12.0)); speed = spd
	steer = lerpf(steer, turn, 1.0 - exp(-dt * 8.0))
	var p := seat - Basis(Vector3.UP, heading) * Vector3(SEAT.x, 0.0, SEAT.z)
	global_position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	wheel_spin += speed * dt / WHEEL_R
	engine = clampf(absf(speed) / MAX_SPEED, 0.18, 1.0)
	bump = maxf(bump * exp(-dt * 3.0), absf(world.slope_at(p.x, p.z)) * absf(speed) / MAX_SPEED * 0.4)
	_settle(wrapf(heading - was, -PI, PI), dt)
	_sound()

## Sit the quad on the ground: pitched and rolled to the slope under its wheels, shaken by rough going.
func _settle(turned := 0.0, dt := 0.0) -> void:
	if world == null: return
	var p := global_position
	var f := Vector3(-sin(heading), 0.0, -cos(heading))
	var r := Vector3(-f.z, 0.0, f.x)
	var fy: float = world.ground_y(p.x + f.x * 0.75, p.z + f.z * 0.75) - world.ground_y(p.x - f.x * 0.75, p.z - f.z * 0.75)
	var ry: float = world.ground_y(p.x + r.x * 0.5, p.z + r.z * 0.5) - world.ground_y(p.x - r.x * 0.5, p.z - r.z * 0.5)
	var shake := sin(wheel_spin * 2.3) * bump * 0.05
	# turning positive about X lifts the nose, about Z lifts the right side; the springs roll it a little out of a turn
	var lean := clampf(-turned / maxf(dt, 1e-3) * 0.04, -0.08, 0.08) if dt > 0.0 else 0.0
	var basis := Basis.from_euler(Vector3(atan2(fy, 1.5) + shake, heading, atan2(ry, 1.0) + lean + shake * 0.5))
	global_transform = Transform3D(basis, p)
	if _parts.has("steer"): (_parts.steer as Node3D).rotation.y = steer * 0.46       # steer is positive to the left, and so is a turn about Y
	if _parts.has("bars"): (_parts.bars as Node3D).rotation.y = steer * 0.46
	for n in ["wf_l", "wf_r", "wb_l", "wb_r"]:
		if _parts.has(n): (_parts[n] as Node3D).rotation.x = -wheel_spin

## Metres of rise per metre, two metres ahead of the nose.
func _slope_ahead(p: Vector3) -> float:
	var f := Vector3(-sin(heading), 0.0, -cos(heading))
	return (world.ground_y(p.x + f.x * 2.0, p.z + f.z * 2.0) - world.ground_y(p.x, p.z)) / 2.0

# ---------------------------------------------------------------- the machine itself
static func _mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = m; mi.position = pos; mi.rotation_degrees = rot
	parent.add_child(mi); return mi

func _cyl(parent: Node3D, rad: float, length: float, pos: Vector3, m: Material, axis := "y", top := -1.0, sides := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = rad if top < 0.0 else top; cm.bottom_radius = rad; cm.height = length; cm.radial_segments = sides; cm.rings = 1
	mi.mesh = cm; mi.material_override = m; mi.position = pos
	if axis == "x": mi.rotation_degrees.z = 90
	elif axis == "z": mi.rotation_degrees.x = 90
	parent.add_child(mi); return mi

func _wheel(name: String, parent: Node3D, pos: Vector3, rubber: Material, rim: Material) -> Node3D:
	var hub := Node3D.new(); hub.name = name; hub.position = pos; parent.add_child(hub); _parts[name] = hub
	_cyl(hub, WHEEL_R - 0.03, 0.23, Vector3.ZERO, rubber, "x", -1.0, 20)
	for k in 12:                                  # chunky tread blocks around the carcass
		var ang := k * TAU / 12.0
		_box(hub, Vector3(0.245, 0.07, 0.11), Vector3(0, cos(ang) * (WHEEL_R - 0.04), sin(ang) * (WHEEL_R - 0.04)), rubber, Vector3(-rad_to_deg(ang), 0, 0))
	_cyl(hub, 0.155, 0.24, Vector3.ZERO, rim, "x", -1.0, 14)      # rim
	_cyl(hub, 0.06, 0.27, Vector3.ZERO, rim, "x", -1.0, 10)       # hub
	return hub

## A rack: a slatted tray on four short legs that stand on the fender below it.
func _rack(parent: Node3D, w: float, d: float, y: float, z: float, m: Material, fender_y: float) -> void:
	_box(parent, Vector3(w, 0.035, d), Vector3(0, y, z), m)
	for k in 4: _box(parent, Vector3(w - 0.08, 0.05, 0.035), Vector3(0, y + 0.03, z - d * 0.5 + 0.06 + k * (d - 0.12) / 3.0), m)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var h := y - fender_y
			_cyl(parent, 0.022, h, Vector3(sx * (w * 0.5 - 0.07), fender_y + h * 0.5, z + sz * (d * 0.5 - 0.07)), m, "y", -1.0, 8)

func _build() -> void:
	var green := _mat(Color(0.16, 0.24, 0.15), 0.55)         # hunting-green plastic
	var dark := _mat(Color(0.1, 0.14, 0.1), 0.6)
	var black := _mat(Color(0.05, 0.05, 0.055), 0.8)
	var rubber := _mat(Color(0.045, 0.045, 0.05), 0.95)
	var steel := _mat(Color(0.33, 0.34, 0.36), 0.35, 0.9)
	var rack := _mat(Color(0.11, 0.12, 0.11), 0.6, 0.3)
	var seat := _mat(Color(0.07, 0.07, 0.08), 0.9)
	_body = Node3D.new(); add_child(_body)
	# ---- wheels. The front pair turns about the front axle; the bars turn about their own stem.
	var front := Node3D.new(); front.name = "steer"; front.position = Vector3(0, 0, -0.66); add_child(front); _parts.steer = front
	_wheel("wf_l", front, Vector3(-0.47, WHEEL_R, 0), rubber, steel)
	_wheel("wf_r", front, Vector3(0.47, WHEEL_R, 0), rubber, steel)
	_wheel("wb_l", self, Vector3(-0.49, WHEEL_R, 0.66), rubber, steel)
	_wheel("wb_r", self, Vector3(0.49, WHEEL_R, 0.66), rubber, steel)
	# ---- frame and engine, low between the wheels
	_box(_body, Vector3(0.44, 0.1, 1.62), Vector3(0, 0.3, 0), black)              # skid plate / frame rails
	_box(_body, Vector3(0.42, 0.3, 0.72), Vector3(0, 0.46, 0.06), black)          # engine block
	_cyl(_body, 0.09, 0.3, Vector3(0, 0.62, -0.12), _mat(Color(0.14, 0.14, 0.15), 0.5, 0.6), "y", -1.0, 10)   # cylinder head
	for s in [-1.0, 1.0]:
		_box(_body, Vector3(0.26, 0.04, 0.64), Vector3(s * 0.4, 0.34, 0.06), black)     # footboards
		_box(_body, Vector3(0.05, 0.16, 0.62), Vector3(s * 0.52, 0.42, 0.06), dark)     # footwell wall
	# ---- bodywork: nose, fenders over each wheel, tank and seat
	_box(_body, Vector3(1.06, 0.12, 0.58), Vector3(0, 0.64, -0.66), green)        # front fender
	_box(_body, Vector3(0.86, 0.1, 0.3), Vector3(0, 0.6, -0.98), green)           # nose, a step lower
	_box(_body, Vector3(1.1, 0.12, 0.62), Vector3(0, 0.66, 0.66), green)          # rear fender
	for s in [-1.0, 1.0]:                                                          # fender skirts down the wheels
		_box(_body, Vector3(0.06, 0.2, 0.56), Vector3(s * 0.52, 0.56, -0.66), green)
		_box(_body, Vector3(0.06, 0.2, 0.6), Vector3(s * 0.54, 0.58, 0.66), green)
	_box(_body, Vector3(0.46, 0.26, 0.56), Vector3(0, 0.7, -0.2), green)          # fuel tank
	_box(_body, Vector3(0.34, 0.14, 0.22), Vector3(0, 0.86, -0.3), dark)          # tank top / console
	_box(_body, Vector3(0.44, 0.14, 0.56), Vector3(0, 0.79, 0.22), seat)          # seat
	_box(_body, Vector3(0.44, 0.1, 0.18), Vector3(0, 0.85, 0.45), seat, Vector3(-18, 0, 0))   # seat back rise
	# ---- racks over both fenders
	_rack(_body, 0.8, 0.42, 0.86, -0.78, rack, 0.7)
	_rack(_body, 0.86, 0.5, 0.88, 0.78, rack, 0.72)
	# ---- handlebars on a stem, with the headlight pod
	var bars := Node3D.new(); bars.name = "bars"; bars.position = Vector3(0, 0.88, -0.36); _body.add_child(bars); _parts.bars = bars
	_cyl(bars, 0.03, 0.26, Vector3(0, 0.13, 0), steel, "y", -1.0, 10)             # stem
	_cyl(bars, 0.022, 0.7, Vector3(0, 0.26, -0.02), steel, "x", -1.0, 10)         # crossbar
	_box(bars, Vector3(0.26, 0.03, 0.03), Vector3(0, 0.3, -0.02), black)          # bar pad brace
	for s in [-1.0, 1.0]:
		_cyl(bars, 0.032, 0.16, Vector3(s * 0.27, 0.26, -0.02), black, "x", -1.0, 10)        # grips
		_box(bars, Vector3(0.015, 0.025, 0.11), Vector3(s * 0.19, 0.24, -0.08), steel)       # levers
		_cyl(bars, 0.012, 0.1, Vector3(s * 0.1, 0.21, -0.02), steel, "y", -1.0, 6)           # bar clamps
	_box(bars, Vector3(0.22, 0.11, 0.08), Vector3(0, 0.2, -0.12), black)          # headlight pod
	_cyl(bars, 0.042, 0.03, Vector3(0, 0.2, -0.17), _mat(Color(0.92, 0.93, 0.82), 0.12), "z", -1.0, 12)
	# ---- brush guard, lights in the nose, exhaust and towbar
	for s in [-1.0, 1.0]:
		_cyl(_body, 0.018, 0.34, Vector3(s * 0.3, 0.52, -1.1), steel, "y", -1.0, 8)
		_cyl(_body, 0.05, 0.03, Vector3(s * 0.22, 0.66, -1.12), _mat(Color(0.9, 0.9, 0.8), 0.12), "z", -1.0, 12)
	_cyl(_body, 0.018, 0.62, Vector3(0, 0.68, -1.1), steel, "x", -1.0, 8)
	_cyl(_body, 0.05, 0.95, Vector3(0.26, 0.56, 0.5), _mat(Color(0.2, 0.2, 0.22), 0.4, 0.8), "z", -1.0, 10)   # silencer
	_cyl(_body, 0.025, 0.4, Vector3(0.22, 0.6, -0.1), steel, "z", -1.0, 8)                                    # header pipe
	_box(_body, Vector3(0.1, 0.06, 0.2), Vector3(0, 0.44, 1.02), steel)                                       # towbar
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
