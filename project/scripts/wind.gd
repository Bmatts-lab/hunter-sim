extends RefCounted
class_name Wind
## Slowly drifting wind with gusts. `dir` is where the wind blows TOWARDS (where scent travels).

var rng := RandomNumberGenerator.new()
var angle := 0.0
var target_angle := 0.0
var base := 2.0
var target_base := 2.0
var speed := 2.0
var dir := Vector3.FORWARD
var t := 0.0
var change := 40.0

func _init() -> void:
	rng.randomize()
	angle = rng.randf() * TAU; target_angle = angle
	base = 1.5 + rng.randf() * 3.0; target_base = base
	_apply()

func _apply() -> void:
	dir = Vector3(sin(angle), 0, -cos(angle))

func update(dt: float) -> void:
	t += dt; change -= dt
	if change < 0.0:
		change = 45.0 + rng.randf() * 90.0
		target_angle = angle + rng.randf_range(-0.8, 0.8)
		target_base = clampf(base + rng.randf_range(-1.5, 1.5), 0.4, 7.0)
	angle += (target_angle - angle) * minf(1.0, dt * 0.05)
	base += (target_base - base) * minf(1.0, dt * 0.05)
	speed = base + maxf(0.0, sin(t * 0.37) * sin(t * 0.11 + 1.0)) * base * 0.6
	_apply()

## Compass bearing (deg) the wind blows towards.
func bearing() -> float:
	return fposmod(rad_to_deg(angle), 360.0)
