extends RefCounted
class_name HeadTrack
## Head tracking through OpenTrack's "UDP over network" output (six little-endian doubles:
## x, y, z in centimetres, then yaw, pitch, roll in degrees). OpenTrack does the curve mapping,
## so the angles are applied as they arrive; turning your head looks around while the weapon stays put.

var udp := PacketPeerUDP.new()
var bound := false
var port := 0
var rot := Vector3.ZERO          # smoothed (pitch, yaw, roll) in radians, Godot camera convention
var lean := Vector3.ZERO         # smoothed head translation in metres (right, up, back)
var _rot_t := Vector3.ZERO
var _lean_t := Vector3.ZERO
var _last := -100.0
var packets := 0
var odd := 0                     # packets that arrived but weren't OpenTrack's 48-byte "UDP over network" format

func start(p: int) -> bool:
	stop()
	port = p
	# every address on this PC: OpenTrack may be set to send to 127.0.0.1, "localhost" or the PC's own network address
	bound = udp.bind(p, "*") == OK
	return bound

func stop() -> void:
	if bound: udp.close()
	bound = false

## True while data arrived within the last second.
func receiving() -> bool:
	return bound and Time.get_ticks_msec() / 1000.0 - _last < 1.0

func poll(dt: float, inv_yaw: bool, inv_pitch: bool) -> void:
	if not bound: return
	var raw := PackedByteArray()
	while udp.get_available_packet_count() > 0:
		var p := udp.get_packet()
		if p.size() >= 48: raw = p
		else: odd += 1
	if raw.size() >= 48:
		packets += 1
		_last = Time.get_ticks_msec() / 1000.0
		var yaw := deg_to_rad(clampf(raw.decode_double(24), -180.0, 180.0))
		var pitch := deg_to_rad(clampf(raw.decode_double(32), -90.0, 90.0))
		var roll := deg_to_rad(clampf(raw.decode_double(40), -90.0, 90.0))
		_rot_t = Vector3(pitch * (-1.0 if inv_pitch else 1.0), -yaw * (-1.0 if inv_yaw else 1.0), -roll * 0.5)
		_lean_t = Vector3(clampf(raw.decode_double(0) * 0.01, -0.15, 0.15), clampf(raw.decode_double(8) * 0.01, -0.1, 0.1), clampf(raw.decode_double(16) * 0.01, -0.12, 0.12))
	if not receiving(): _rot_t = Vector3.ZERO; _lean_t = Vector3.ZERO
	var k := 1.0 - exp(-dt * 30.0)
	rot = rot.lerp(_rot_t, k); lean = lean.lerp(_lean_t, k)
