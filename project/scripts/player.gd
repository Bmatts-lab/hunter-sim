extends Node3D
class_name Hunter
## First-person hunter: movement over Terrain3D, stances, noise & visibility, head bob, footsteps,
## optional head tracking (free look that leaves the weapon where the body aims) and tower perches.

const STANCES := {
	"stand":  {"eye": 1.68, "speed": 1.7,  "run": 5.2, "noise": 0.35, "run_noise": 1.0, "vis": 1.0},
	"crouch": {"eye": 1.05, "speed": 0.95, "run": 1.6, "noise": 0.13, "run_noise": 0.3, "vis": 0.55},
	"prone":  {"eye": 0.32, "speed": 0.38, "run": 0.55, "noise": 0.05, "run_noise": 0.1, "vis": 0.22},
}

signal footstep(loudness: float, in_water: bool)

var world
var camera: Camera3D
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var stance := "stand"
var eye := 1.68
var noise := 0.0        # 0..1 movement noise
var visibility := 1.0   # 0..1 how easy to spot
var moving := false
var running := false
var head_bob := 0.0
var step_dist := 0.0
var enabled := true
var aiming := false
var flashlight: SpotLight3D
var _cam_y := -1.0
# gear effects (set by main from what the hunter owns)
var vis_mul := 1.0
var noise_mul := 1.0
var scent_t := 0.0              # seconds of scent eliminator left
var calm := 1.0                 # below 1 while walking without a gun: animals let him come closer
var call_noise := 0.0           # brief noise spike from blowing a call
# head tracking
var head_rot := Vector3.ZERO    # extra (pitch, yaw, roll) of the head relative to the body
var head_lean := Vector3.ZERO
# up in a tower or tree stand, or sitting in a blind: {"pos": Vector3 (floor centre, world), "base": Vector3 (where you
# get off)}, and what it does for you: room to shuffle, highest eye, share seen / smelled / heard, steadiness
var driving := false
var perch = null
var riding = null               # the ATV under you, or null
var noise_reach := 1.0          # how far the noise you make carries (an engine carries much further)

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = Game.settings.fov
	camera.near = 0.03
	camera.far = 2600.0
	camera.cull_mask &= ~(Trophy.PHOTO_LAYER | Trophy.CARD_LAYER)
	add_child(camera)
	camera.current = true
	flashlight = SpotLight3D.new()
	flashlight.spot_range = 45.0; flashlight.spot_angle = 24.0; flashlight.light_energy = 6.0
	flashlight.light_color = Color(1.0, 0.95, 0.85); flashlight.shadow_enabled = true; flashlight.visible = false
	camera.add_child(flashlight); flashlight.position = Vector3(0.2, -0.15, 0)

func spawn(p: Vector3, facing_yaw := 0.0) -> void:
	if riding != null:
		riding.dismount(); riding = null; noise_reach = 1.0      # the quad stays where it was left
	perch = null
	global_position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	yaw = facing_yaw
	vel = Vector3.ZERO
	_update_camera(0.0)

func look(rel: Vector2, zoom_factor: float) -> void:
	var s := 0.0022 * float(Game.settings.sensitivity) / zoom_factor
	yaw -= rel.x * s
	pitch = clampf(pitch - rel.y * s, -1.45, 1.45)

## Turning with a stick or the arrow keys: radians to the right and up.
func turn(by: Vector2) -> void:
	yaw -= by.x; pitch = clampf(pitch + by.y, -1.45, 1.45)

func set_stance(st: String) -> void:
	if STANCES.has(st): stance = st

func heading_deg() -> float:
	return fposmod(-rad_to_deg(yaw), 360.0)

## Where the body (and so the weapon) points, without any head-tracking offset.
func aim_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))

func forward() -> Vector3:
	return -aim_basis().z

## How far scent carries, as a factor (scent eliminator, height above ground).
func scent_factor() -> float:
	return calm * (0.34 if scent_t > 0.0 else 1.0) * (float(perch.get("scent", 0.5)) if perch != null else 1.0)

## Get on and off a quad. Riding, the hunter sits on the seat and the quad does the moving.
func mount(atv) -> void:
	perch = null; riding = atv; stance = "stand"; vel = Vector3.ZERO
	atv.mount(self)
	yaw = atv.heading
	global_position = atv.seat_point()

func dismount() -> void:
	if riding == null: return
	var p = riding.dismount()
	riding = null; noise_reach = 1.0
	global_position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	vel = Vector3.ZERO

func climb(tower: Dictionary) -> void:
	perch = tower; stance = "crouch" if tower.get("kind", "") == "blind" else "stand"; vel = Vector3.ZERO
	global_position = tower.pos

func climb_down() -> void:
	if perch == null: return
	var b: Vector3 = perch.base
	perch = null; stance = "stand"
	global_position = Vector3(b.x, world.ground_y(b.x, b.z), b.z)

## Called by main every frame (before the weapon adds sway/recoil to the camera).
func tick(dt: float) -> void:
	if world == null: return
	scent_t = maxf(0.0, scent_t - dt)
	call_noise = maxf(0.0, call_noise - dt * 0.5)
	var st: Dictionary = STANCES[stance]
	if riding != null:
		_ride(dt)
		return
	var mv: Vector2 = Controls.move() if enabled else Vector2.ZERO
	var f := mv.y; var r := mv.x; var push := mv.length()          # a stick pushed part of the way is a slower, quieter step
	var want_run: bool = enabled and Controls.running() and not aiming and f > 0.0
	var p := global_position
	var in_water: bool = perch == null and world.height_at(p.x, p.z) < world.WATER_LEVEL - 0.3
	var speed: float = st.run if want_run else st.speed
	if aiming: speed *= 0.5
	if not want_run: speed *= clampf(push, 0.0, 1.0)
	if in_water: speed *= 0.45
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var wish := (fwd * f + right * r)
	if wish.length_squared() > 0.0: wish = wish.normalized()
	var prev := p
	if perch != null:
		# on the tower platform: shuffle about within the railings
		var target := wish * 0.8
		vel.x = lerpf(vel.x, target.x, 1.0 - exp(-dt * 9.0)); vel.z = lerpf(vel.z, target.z, 1.0 - exp(-dt * 9.0))
		p.x += vel.x * dt; p.z += vel.z * dt
		var c: Vector3 = perch.pos
		var off := Vector2(p.x - c.x, p.z - c.z).limit_length(float(perch.get("room", 0.75)))
		p = Vector3(c.x + off.x, c.y, c.z + off.y)
	else:
		# slope: a little slower up steep hills (running suffers more than walking), only real cliffs stop you
		var ahead: float = world.height_at(p.x + wish.x * 1.5, p.z + wish.z * 1.5) - world.height_at(p.x, p.z)
		var grade := ahead / 1.5
		if grade > 0.25: speed *= clampf(1.0 - (grade - 0.25) * (0.75 if want_run else 0.5), 0.5 if want_run else 0.6, 1.0)
		if grade > 1.1: speed = 0.0
		var target := wish * speed
		var a := 1.0 - exp(-dt * 9.0)
		vel.x = lerpf(vel.x, target.x, a); vel.z = lerpf(vel.z, target.z, a)
		p.x += vel.x * dt; p.z += vel.z * dt
		var body_r := 0.45 if stance == "prone" else 0.35
		# the body spans both the old and the new footing, so a rock that widens up- or downhill is caught
		var new_feet: float = world.ground_y(p.x, p.z, prev.y)
		p.y = minf(prev.y, new_feet)
		p = world.collide_trees(p, body_r, maxf(prev.y, new_feet))
		p = world.push_bodies(p, body_r)
		# a gap too narrow to fit through (between two boulders), or a push that slid you down into a rock: stay put
		var fh: float = world.ground_y(p.x, p.z, prev.y)
		if world.obs.overlaps(Vector3(p.x, minf(p.y, fh), p.z), body_r, maxf(maxf(prev.y, new_feet), fh)) and not world.obs.overlaps(prev, body_r): p = prev
		if not world.in_bounds(p.x, p.z, 30.0) or world.deep_water(p.x, p.z): p = prev
		p.y = world.ground_y(p.x, p.z, prev.y)
	global_position = p

	var moved := Vector2(p.x - prev.x, p.z - prev.z).length()
	moving = moved / maxf(dt, 1e-4) > 0.25
	running = want_run and moving
	var target_noise := 0.0
	if moving:
		target_noise = (st.run_noise if running else st.noise) * (1.6 if in_water else 1.0) * (0.8 + 0.4 * world.density_at(p.x, p.z)) * noise_mul * calm * (0.35 + 0.65 * clampf(push, 0.0, 1.0)) * (1.0 - 0.25 * world.weather.wet)          # damp leaves and grass are quiet
		if perch != null: target_noise *= float(perch.get("noise", 0.5))
	target_noise = maxf(target_noise, call_noise)
	noise = lerpf(noise, target_noise, 1.0 - exp(-dt * 6.0))
	visibility = clampf(st.vis * ((1.8 if running else 1.3) if moving else 1.0) * (0.25 + 0.75 * world.daylight) * vis_mul * calm * (float(perch.get("vis", 0.6)) if perch != null else 1.0), 0.0, 1.0)

	step_dist += moved
	var stride := 1.6 if running else 0.85
	if step_dist > stride:
		step_dist = 0.0
		footstep.emit(clampf(target_noise, 0.05, 1.0), in_water)

	var eye_to: float = st.eye
	if perch != null and perch.has("eye"): eye_to = perch.eye if perch.kind == "blind" else minf(st.eye, perch.eye)      # on the stool in a blind
	eye = lerpf(eye, eye_to, 1.0 - exp(-dt * 8.0))
	head_bob += moved * (4.2 if running else 6.5)
	_update_camera(moved / maxf(dt, 1e-4))

## Aboard the quad: W/S throttle, A/D steer, Shift brake. The view turns with the machine, and you can
## still look around with the mouse. An engine is heard a long way off.
func _ride(dt: float) -> void:
	var throttle := 0.0; var turn := 0.0; var brake := false
	if enabled:
		var mv: Vector2 = Controls.move()
		throttle = clampf(mv.y + Controls.throttle(), -1.0, 1.0); turn = -mv.x
		brake = Input.is_action_pressed("run")
	var was: float = riding.heading
	var by_look: bool = Controls.mode() != "off"                   # one hand: the quad goes where he looks
	if by_look: turn = clampf(wrapf(yaw - was, -PI, PI) * 1.8, -1.0, 1.0)
	riding.drive(dt, throttle, turn, brake)
	if not by_look: yaw += riding.heading - was                 # the view goes round with the machine
	global_position = riding.seat_point()
	var spd: float = absf(riding.speed)
	moving = spd > 0.3
	running = false
	noise = clampf(0.55 + riding.engine * 0.45, 0.0, 1.0) * noise_mul
	noise_reach = 2.4
	visibility = clampf(1.25 * (0.3 + 0.7 * world.daylight) * vis_mul, 0.0, 1.0)
	eye = lerpf(eye, 0.78, 1.0 - exp(-dt * 8.0))      # a seated rider: eyes about 1.55 m up, looking over the bars
	head_bob += spd * dt * 7.0
	_update_camera(spd)

## Riding, the head moves with the machine (or the bars would come up into your face on a climb) and the view
## tips most of the way with it. Eased, so rough ground doesn't shake the view.
var _ride_up := Vector3.UP
var _ride_tip := 0.0
func _update_camera(spd: float) -> void:
	var dt := get_process_delta_time()
	var b: Basis = riding.global_transform.basis if riding != null else Basis()
	_ride_up = _ride_up.lerp(b.y, 1.0 - exp(-dt * 7.0)).normalized()
	_ride_tip = lerpf(_ride_tip, asin(clampf(-b.z.y, -1.0, 1.0)) * 0.75 * cos(yaw - (riding.heading if riding != null else yaw)), 1.0 - exp(-dt * 5.0))
	var bob := 0.0 if aiming else (0.06 if running else 0.025) * minf(1.0, spd / 2.0)
	if riding != null: bob = riding.bump * 0.035
	var target_y := global_position.y + eye * _ride_up.y
	if perch == null and riding == null: target_y = maxf(target_y, world.WATER_LEVEL + 0.25)
	if _cam_y < -0.5 or absf(_cam_y - target_y) > 3.0: _cam_y = target_y
	_cam_y = lerpf(_cam_y, target_y, 1.0 - exp(-get_process_delta_time() * 14.0))
	var lean := Basis(Vector3.UP, yaw) * Vector3(head_lean.x, head_lean.y, head_lean.z)
	camera.position = Vector3(_ride_up.x * eye, _cam_y - global_position.y + sin(head_bob) * bob, _ride_up.z * eye) + lean
	camera.rotation = Vector3(clampf(pitch + _ride_tip + head_rot.x, -1.5, 1.5), yaw + head_rot.y, head_rot.z)
