extends Node
class_name SoundFX
signal lightning(strength)
## Game audio. Wildlife, footsteps, water, wind and the rifle report are field recordings
## (assets/sounds, see CREDITS.md); only small mechanical clicks and UI tones are synthesised.

const RATE := 22050
const CLIPS := ["step_grass_0", "step_grass_1", "step_grass_2", "step_grass_3", "step_grass_4", "step_grass_5", "step_grass_6", "step_grass_7",
	"step_leaf_0", "step_leaf_1", "step_leaf_2", "step_leaf_3", "step_leaf_4",
	"elk_bugle_0", "elk_bugle_1", "elk_bugle_2", "elk_bugle_3", "elk_bugle_4", "elk_mew_0", "elk_mew_1",
	"coyote", "fox_0", "fox_1", "wolves_0", "wolves_1", "squirrel", "solitaire", "owl", "raven", "grouse", "woodpecker", "robin", "turkey",
	"geese", "wind_gust", "amb_dawn", "amb_stream", "gunshot"]
var streams := {}
var chorus: AudioStreamPlayer
var stream_loop: AudioStreamPlayer
var gust: AudioStreamPlayer
var wild_t := 8.0
var gust_t := 30.0
var rain: AudioStreamPlayer
var rain_amount := 0.0
var rng := RandomNumberGenerator.new()
var crickets: AudioStreamPlayer
var thunder_t := 40.0
var ground_snow := 0.0          # 0..1, set by main from the weather: footsteps crunch
var ground_wet := 0.0
var temp_c := 15.0              # air temperature: crickets only sing on mild nights
var heavy_rain := 0.0
var cover := 0.0                # forest density where the hunter stands: thick forest swallows echoes
const ECHO_BUS := "Echo"

func _ready() -> void:
	rng.randomize()
	for n in CLIPS: streams[n] = load("res://assets/sounds/%s.wav" % n)
	streams.bolt = _click(0.05, 2600.0, 0.5)
	streams.bolt2 = _click(0.07, 1500.0, 0.6)
	streams.dry = _click(0.03, 3500.0, 0.4)
	streams.reload = _click(0.05, 1800.0, 0.5)
	streams.step_water = _noise(0.28, 900.0, 0.4, 0.01, 0.26)
	streams.impact_flesh = _noise(0.15, 450.0, 0.9, 0.002, 0.14)
	streams.impact_ground = _noise(0.1, 1600.0, 0.6, 0.001, 0.09)
	streams.snort = _blow()
	streams.click = _tone(880.0, 880.0, 0.06, 0.25)
	streams.cash = _tone(1320.0, 1760.0, 0.3, 0.3)
	streams.beep = _tone(2400.0, 2400.0, 0.05, 0.25)
	streams.twang = _twang()
	streams.thwack = _noise(0.12, 700.0, 0.9, 0.001, 0.1)
	streams.hiss = _hiss()
	streams.crackle = _crackle()
	streams.distress = _distress()
	for i in 3: streams["grunt_%d" % i] = _grunt(i)
	for i in 2: streams["rattle_%d" % i] = _antlers(i)
	chorus = _loop_player("amb_dawn")
	stream_loop = _loop_player("amb_stream")
	streams.rain = _rain()
	rain = AudioStreamPlayer.new(); rain.stream = streams.rain; rain.volume_db = -60.0; add_child(rain)
	gust = AudioStreamPlayer.new(); gust.stream = streams.wind_gust; gust.volume_db = -20.0; add_child(gust)
	for i in 4: streams["step_snow_%d" % i] = _crunch(i)
	streams.stomp = _stomp()
	streams.gong = _gong()
	streams.shot_quiet = _quiet_shot()
	streams.engine = _engine()
	streams.thunder_0 = _thunder(0); streams.thunder_1 = _thunder(1)
	streams.crickets = _crickets()
	crickets = _loop_player("crickets")
	_make_echo_bus()

## Echoes: a copy of the shot sent through a dull, roomy bus, as the report comes back off hills and timber.
func _make_echo_bus() -> void:
	if AudioServer.get_bus_index(ECHO_BUS) >= 0: return
	AudioServer.add_bus(); var b := AudioServer.bus_count - 1
	AudioServer.set_bus_name(b, ECHO_BUS); AudioServer.set_bus_send(b, "Master")
	var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 1400.0; AudioServer.add_bus_effect(b, lp)
	var rv := AudioEffectReverb.new(); rv.room_size = 0.95; rv.damping = 0.75; rv.spread = 1.0; rv.wet = 0.55; rv.dry = 0.45; rv.predelay_msec = 60.0
	AudioServer.add_bus_effect(b, rv)

func _loop_player(n: String) -> AudioStreamPlayer:
	var s: AudioStreamWAV = streams[n]
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = s.data.size() / 2
	var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -60.0; add_child(p); p.play()
	return p

# ------------------------------------------------------------ synthesis helpers
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray(); bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS; s.mix_rate = RATE; s.stereo = false; s.data = bytes
	return s

## Low-passed noise burst with attack/decay envelope.
func _noise(dur: float, cutoff: float, gain: float, attack: float, decay: float) -> AudioStreamWAV:
	var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n)
	var a := 1.0 - exp(-TAU * cutoff / RATE); var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		y += a * (rng.randf_range(-1, 1) - y); y2 += a * (y - y2)
		var env := minf(1.0, t / maxf(attack, 1e-4)) * exp(-maxf(0.0, t - attack) / maxf(decay, 1e-4) * 3.0)
		out[i] = y2 * gain * env * 3.0
	return _wav(out)

func _click(dur: float, freq: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (rng.randf_range(-1, 1) * 0.6 + sin(TAU * freq * t) * 0.4) * exp(-t * 60.0) * gain
	return _wav(out)

func _tone(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n); var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * lerpf(f0, f1, t / dur) / RATE
		out[i] = sin(ph) * gain * minf(1.0, t * 80.0) * exp(-t / dur * 3.0)
	return _wav(out)

## Bow string: a short, dull thrum.
func _twang() -> AudioStreamWAV:
	var n := int(0.22 * RATE); var out := PackedFloat32Array(); out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 92.0 * t) * 0.6 + sin(TAU * 184.0 * t) * 0.25 + rng.randf_range(-1, 1) * 0.25 * exp(-t * 90.0)) * exp(-t * 22.0) * 0.8
	return _wav(out)

## Scent spray: a quick airy burst.
func _hiss() -> AudioStreamWAV:
	var n := int(0.45 * RATE); var out := PackedFloat32Array(); out.resize(n); var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		out[i] = (w - prev) * 0.35 * smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.3, 0.45, t)); prev = w
	return _wav(out)

## Campfire: sparse soft pops over a faint low rumble (looped).
func _crackle() -> AudioStreamWAV:
	var n := int(4.0 * RATE); var out := PackedFloat32Array(); out.resize(n); var y := 0.0; var pop := 0.0
	for i in n:
		y += 0.02 * (rng.randf_range(-1, 1) - y)
		if rng.randf() < 0.0009: pop = rng.randf_range(0.3, 1.0)
		pop *= 0.992
		out[i] = y * 1.2 + rng.randf_range(-1, 1) * pop * 0.22
	for i in 400:      # cross-fade the loop point
		var k := i / 400.0
		out[n - 400 + i] = out[n - 400 + i] * (1.0 - k) + out[i] * k
	var s := _wav(out); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = n
	return s

## Deer alarm "blow": a soft, breathy nasal exhale that swells in and fades (no sharp attack).
func _blow() -> AudioStreamWAV:
	var n := int(0.7 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var hp_y := 0.0; var hp_prev := 0.0; var l1 := 0.0; var l2 := 0.0
	var c_hp := exp(-TAU * 500.0 / RATE)
	for i in n:
		var t := float(i) / RATE
		var a := 1.0 - exp(-TAU * lerpf(2400.0, 1100.0, t / 0.7) / RATE)
		var w := rng.randf_range(-1, 1)
		hp_y = c_hp * (hp_y + w - hp_prev); hp_prev = w
		l1 += a * (hp_y - l1); l2 += a * (l1 - l2)
		var env := smoothstep(0.0, 0.16, t) * exp(-maxf(0.0, t - 0.2) * 6.0)
		out[i] = l2 * 1.4 * env
	return _wav(out)

## Rain: a soft wash with separate drops pattering on leaves and jacket (looped).
func _rain() -> AudioStreamWAV:
	var n := int(5.0 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var lo := 0.0; var hp := 0.0; var prev := 0.0
	for i in n:
		var w := rng.randf_range(-1, 1)
		hp = 0.72 * (hp + w - prev); prev = w
		lo += 0.22 * (hp - lo)
		out[i] = lo * 0.16 + w * 0.012
	for k in 900:              # drops: tiny damped ticks of different pitch
		var at := rng.randi() % (n - 400); var f := rng.randf_range(900.0, 4200.0); var g := pow(rng.randf(), 3.0) * 0.16 + 0.01; var dec := rng.randf_range(250.0, 700.0)
		for j in 260:
			var t := float(j) / RATE
			out[at + j] += (sin(TAU * f * t) * 0.5 + rng.randf_range(-0.5, 0.5)) * exp(-t * dec) * g
	var fade := int(0.4 * RATE)
	for i in fade:
		var k := float(i) / fade
		out[n - fade + i] = out[n - fade + i] * (1.0 - k) + out[i] * k
	var s := _wav(out.slice(fade)); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = n - fade
	return s

func set_rain(a: float) -> void: rain_amount = a

# ------------------------------------------------------------ playback
## The electronic predator caller playing where it sits (loud: it carries a long way at night).
func ecaller_at(pos: Vector3) -> void: play_at("distress", pos, 2.0, 1200.0, 0.0, 60.0, rng.randf_range(0.97, 1.03))

## A cottontail in distress: a run of shrill, wavering cries, each sliding up then down, with breathy rasp.
func _distress() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	var ph := 0.0; var t_all := 0.0
	for k in 6:
		var dur := rng.randf_range(0.32, 0.5); var gap := rng.randf_range(0.12, 0.3)
		var n := int(dur * RATE)
		var f0 := rng.randf_range(1700.0, 2100.0)
		for i in n:
			var u := float(i) / n
			var f := f0 * (1.0 + 0.32 * sin(u * PI)) * (1.0 + 0.03 * sin(t_all * TAU * 24.0))      # rise and fall, with a quaver
			ph += TAU * f / RATE; t_all += 1.0 / RATE
			var env := pow(sin(u * PI), 0.6) * (0.85 + 0.15 * sin(t_all * TAU * 9.0))
			var v := sin(ph) * 0.55 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.12 + (rng.randf() * 2.0 - 1.0) * 0.12
			out.append(v * env * 0.75)
		for i in int(gap * RATE): out.append(0.0); t_all += 1.0 / RATE
	return _wav(out)

## A buck's grunt: a slow, raspy flutter of the voice through a deep throat, half a second or so.
func _grunt(k: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 410 + k
	var dur: float = [0.5, 0.72, 0.42][k]; var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n)
	var next := 0.0; var push := 0.0; var a1 := 0.0; var a2 := 0.0; var b1 := 0.0; var b2 := 0.0; var lp := 0.0
	var f1 := 310.0; var f2 := 860.0; var q1 := exp(-PI * 95.0 / RATE); var q2 := exp(-PI * 160.0 / RATE)
	for i in n:
		var t := float(i) / RATE; var u := t / dur
		if t >= next:                                          # each flap of the voice, about fifty a second, never quite even
			push = r.randf_range(0.75, 1.0); next += 1.0 / (lerpf(58.0, 44.0, u) * r.randf_range(0.93, 1.07))
		push *= exp(-900.0 / RATE)
		var src := push + r.randf_range(-1.0, 1.0) * 0.12 * push + r.randf_range(-1.0, 1.0) * 0.012
		var o1 := src + 2.0 * q1 * cos(TAU * f1 / RATE) * a1 - q1 * q1 * a2; a2 = a1; a1 = o1         # throat and mouth
		var o2 := src + 2.0 * q2 * cos(TAU * f2 / RATE) * b1 - q2 * q2 * b2; b2 = b1; b1 = o2
		lp += (o1 * 0.045 + o2 * 0.022 - lp) * 0.35
		out[i] = lp * minf(1.0, t / 0.05) * (1.0 - smoothstep(0.72, 1.0, u))
	return _even(out, 0.8)

## Two racks knocked and ground together: hard, dry clacks of bone in bursts, with a scrape between.
func _antlers(k: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 77 + k * 9
	var n := int(2.6 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var t := 0.05
	while t < 2.2:
		for hit in r.randi_range(2, 5):
			var at := int(t * RATE); var g := r.randf_range(0.35, 1.0)
			for f in [r.randf_range(900.0, 1300.0), r.randf_range(1900.0, 2700.0), r.randf_range(3300.0, 4600.0)]:
				var fall: float = r.randf_range(75.0, 130.0) * (0.6 + f / 3000.0); var amp: float = g * 700.0 / f
				for i in int(0.07 * RATE):
					if at + i < n: out[at + i] += sin(TAU * f * i / RATE) * exp(-fall * i / RATE) * amp
			for i in int(0.004 * RATE): if at + i < n: out[at + i] += r.randf_range(-1.0, 1.0) * g * 0.5
			t += r.randf_range(0.035, 0.11)
		var s0 := int(t * RATE); var len := int(r.randf_range(0.08, 0.2) * RATE); var lp := 0.0            # tines sliding past each other
		for i in len:
			var w := r.randf_range(-1.0, 1.0); lp += (w - lp) * 0.5
			if s0 + i < n: out[s0 + i] += (w - lp) * 0.16 * sin(PI * i / len) * (0.6 + 0.4 * sin(i * 0.02))
		t += r.randf_range(0.12, 0.34)
	return _even(out, 0.85)

func _even(s: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var top := 0.001
	for v in s: top = maxf(top, absf(v))
	for i in s.size(): s[i] *= peak / top
	return _wav(s)

## A boot in snow: a quick run of tiny crackles as the crust gives, low and soft underneath.
func _crunch(seed_n: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 7001 + seed_n * 31
	var n := int(0.3 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.02) * exp(-t * 9.0)
		var w := r.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.25                                   # body of the crunch
		var grain := 0.0
		if r.randf() < 0.035 * env * 4.0: grain = r.randf_range(-1.0, 1.0) * 1.4      # crystals snapping
		var v := (lp * 0.9 + grain) * env
		out[i] = v
	return _wav(out)

## A deer stamping a front hoof: a dull knock in the ground.
func _stomp() -> AudioStreamWAV:
	var n := int(0.18 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
		out[i] = (sin(TAU * 70.0 * t) * 0.8 + lp * 2.5) * exp(-t * 30.0) * minf(1.0, t / 0.002)
	return _wav(out)

## A steel plate struck by a bullet: a hard smack, then the plate's own clashing notes dying away.
func _gong() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 5
	var n := int(1.9 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var notes := [[612.0, 0.34, 2.4], [987.0, 0.27, 3.1], [1433.0, 0.22, 4.2], [2071.0, 0.17, 6.0], [2890.0, 0.12, 9.0], [4105.0, 0.08, 14.0]]
	for i in n:
		var t := float(i) / RATE
		var v := r.randf_range(-1.0, 1.0) * exp(-t * 220.0) * 0.7
		for p in notes: v += sin(TAU * p[0] * t) * p[1] * exp(-t * p[2])
		out[i] = v * 0.72 * minf(1.0, t / 0.0006) * minf(1.0, (1.9 - t) / 0.2)
	return _wav(out)

## A suppressed rifle: no boom, but the bullet's supersonic crack, a deep cough from the can and the action.
func _quiet_shot() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 7
	var n := int(0.55 * RATE); var out := PackedFloat32Array(); out.resize(n)
	var lp := 0.0; var lp2 := 0.0; var hp_prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := r.randf_range(-1.0, 1.0)
		var crack := (w - hp_prev) * exp(-t * 1400.0) * 1.1; hp_prev = w          # sharp, bright: the bullet
		lp += (w - lp) * 0.06; lp2 += (lp - lp2) * 0.12
		var cough := (lp2 * 5.0 + sin(TAU * 85.0 * t) * 0.5) * exp(-t * 16.0) * minf(1.0, t / 0.003)
		var tail := lp * 0.5 * exp(-t * 6.0)                                        # gas hiss out of the can
		out[i] = clampf(crack + cough + tail, -1.0, 1.0)
	return _wav(out)

## A single-cylinder four-stroke idling: an uneven thump with a ragged exhaust note, made to be looped
## and pitched up as the throttle opens.
func _engine() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 31
	var fires := 11.0                                    # thumps per second at idle
	var n := int(RATE / fires * 8.0)                     # eight fires: loops without a click
	var out := PackedFloat32Array(); out.resize(n)
	var lp := 0.0; var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var cyc := fmod(t * fires, 1.0)
		var thump: float = exp(-cyc * 9.0) * (1.0 - cyc * 0.3)
		ph += TAU * (62.0 + thump * 30.0) / RATE
		lp += (r.randf_range(-1.0, 1.0) - lp) * 0.22
		var body := sin(ph) * 0.55 + sin(ph * 2.0) * 0.22 + sin(ph * 3.0) * 0.1
		out[i] = clampf((body * thump + lp * thump * 0.35 + lp * 0.05) * 0.9, -1.0, 1.0)
	return _wav(out)

## A looping engine note for the quad. The caller adds it to the machine and places it.
func engine_at() -> AudioStreamPlayer3D:
	var s: AudioStreamWAV = streams.engine
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = s.data.size() / 2
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.volume_db = -10.0
	p.max_distance = 600.0; p.unit_size = 14.0; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 20500.0; p.max_db = 0.0
	p.autoplay = true
	return p

## Far thunder: brown noise in slow swells that roll on for several seconds.
func _thunder(v: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new(); r.seed = 4242 + v
	var dur := 6.5 + v * 1.5
	var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n)
	var b := 0.0; var lp := 0.0
	var swells := []
	for k in 5 + v * 2: swells.append([r.randf_range(0.0, dur * 0.6), r.randf_range(0.4, 1.0), r.randf_range(0.6, 2.0)])
	for i in n:
		var t := float(i) / RATE
		b = clampf(b + r.randf_range(-1.0, 1.0) * 0.06, -1.0, 1.0) * 0.998
		lp += (b - lp) * 0.05
		var env := 0.0
		for sw in swells:
			var x: float = (t - sw[0]) / sw[2]
			if x > 0.0: env += sw[1] * x * exp(1.0 - x * 2.0)
		out[i] = lp * env * 2.2 * minf(1.0, (dur - t) / 1.5)
	return _wav(out)

## Field crickets on a summer night: several insects at different distances, each with its own pitch and pace.
func _crickets() -> AudioStreamWAV:
	var dur := 8.0
	var n := int(dur * RATE); var out := PackedFloat32Array(); out.resize(n)
	var r := RandomNumberGenerator.new(); r.seed = 99
	for c in 6:
		var f := r.randf_range(3900.0, 4900.0)
		var gain := r.randf_range(0.04, 0.16)
		var period := r.randf_range(0.42, 0.75)           # one chirp each period
		var pulses := r.randi_range(2, 4)
		var t0 := r.randf_range(0.0, period)
		var t := t0
		while t < dur - 0.2:
			for k in pulses:
				var start := int((t + k * 0.034) * RATE)
				for j in int(0.022 * RATE):
					var i := start + j
					if i >= n: break
					var e := sin(PI * float(j) / (0.022 * RATE))
					out[i] += sin(TAU * f * float(i) / RATE) * e * gain
			t += period * r.randf_range(0.93, 1.07)
	# fade the seam so the loop doesn't click
	for i in 400: out[i] *= i / 400.0; out[n - 1 - i] *= i / 400.0
	return _wav(out)

func play(name: String, db := 0.0, pitch := 1.0, bus := "Master") -> void:
	var p := AudioStreamPlayer.new(); p.stream = streams[name]; p.volume_db = db; p.pitch_scale = pitch; p.bus = bus
	add_child(p); p.play(); p.finished.connect(p.queue_free)

## The shot rolling back off the hills: a few late, dull copies. Open country echoes most; thick timber
## soaks it up. delay: when the report itself reaches the hunter (far shots).
func echo(db := 0.0, delay := 0.0, pitch := 1.0) -> void:
	var open := 1.0 - clampf(cover, 0.0, 1.0) * 0.6
	var t := delay
	for k in 3:
		t += rng.randf_range(0.35, 1.1) * (1.0 + k * 0.6)
		var lvl := db - 12.0 - k * 6.0 + linear_to_db(open)
		_later("gunshot", t, lvl, pitch * rng.randf_range(0.86, 0.94))

func _later(name: String, t: float, db: float, pitch: float) -> void:
	await get_tree().create_timer(t).timeout
	play(name, db, pitch, ECHO_BUS)

## A suspicious deer stamping a hoof.
func stomp(pos: Vector3) -> void:
	play_at("stomp", pos, -4.0, 90.0, 0.0, 8.0, rng.randf_range(0.9, 1.1))
	play_at("stomp", pos, -6.0, 90.0, rng.randf_range(0.5, 0.9), 8.0, rng.randf_range(0.9, 1.1))

## An undisturbed animal walking close by: soft steps in grass, leaves or snow.
func animal_step(base: String, pos: Vector3, forest: float) -> void:
	var big: bool = base in ["elk", "bear", "moose"]
	var small: bool = base in ["fox", "raccoon", "bobcat", "turkey", "coyote"]
	var n := "step_leaf_%d" % (rng.randi() % 5) if rng.randf() < forest * 1.3 else "step_grass_%d" % (rng.randi() % 8)
	if ground_snow > 0.45: n = "step_snow_%d" % (rng.randi() % 4)
	var db := -13.0 if big else (-24.0 if small else -17.0)
	play_at(n, pos, db, 45.0, 0.0, 4.0, rng.randf_range(0.7, 0.8) if big else rng.randf_range(0.95, 1.15))

## A hunting partner's step.
func partner_step(pos: Vector3, forest: float) -> void:
	var n := "step_leaf_%d" % (rng.randi() % 5) if rng.randf() < forest * 1.3 else "step_grass_%d" % (rng.randi() % 8)
	if ground_snow > 0.45: n = "step_snow_%d" % (rng.randi() % 4)
	play_at(n, pos, -15.0, 40.0, 0.0, 4.0, rng.randf_range(0.9, 1.05))

## Positional one-shot. `unit` is the distance (m) at which the clip plays at full level.
func play_at(name: String, pos: Vector3, db := 0.0, max_dist := 400.0, delay := 0.0, unit := 12.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new(); p.stream = streams[name]; p.volume_db = db; p.pitch_scale = pitch
	p.max_distance = max_dist; p.unit_size = unit; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 20500.0      # no distance muffling: it turns breathy sounds into thuds
	p.max_db = 0.0
	add_child(p); p.global_position = pos
	if delay > 0.0: await get_tree().create_timer(delay).timeout
	if is_instance_valid(p): p.play(); p.finished.connect(p.queue_free)

func gunshot(pitch := 1.0, db := 0.0) -> void:
	play("gunshot", db, pitch * rng.randf_range(0.97, 1.03))
	echo(db, 0.0, pitch)
func gunshot_quiet(pitch := 1.0, db := 0.0) -> void:
	play("shot_quiet", db - 3.0, pitch * rng.randf_range(0.95, 1.05))
	echo(db - 14.0, 0.0, pitch)
func bolt_cycle(pitch := 1.0) -> void:
	await get_tree().create_timer(0.3 * pitch).timeout; play("bolt", -6.0, pitch)
	await get_tree().create_timer(0.35 * pitch).timeout; play("bolt2", -6.0, pitch)
func bow_shot() -> void: play("twang", -4.0, rng.randf_range(0.95, 1.05))
func spray() -> void: play("hiss", -8.0)
## A looping, positional campfire. Returns the player so the caller can fade it.
func fire_at(pos: Vector3) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = streams.crackle; p.volume_db = -14.0; p.max_distance = 30.0; p.unit_size = 3.0
	p.attenuation_filter_cutoff_hz = 20500.0
	add_child(p); p.global_position = pos; p.play()
	return p
## The hunter blowing a game call (heard at full level, it is in your hand).
func blow_call(id: String) -> void:
	if id == "call_elk": play("elk_bugle_%d" % (rng.randi() % 5), -4.0, 1.04)
	elif id == "call_turkey": play("turkey", -4.0, 1.05)
	elif id == "call_predator": play("distress", -5.0, rng.randf_range(0.95, 1.05))
	elif id == "call_grunt": play("grunt_%d" % (rng.randi() % 3), -7.0, rng.randf_range(0.94, 1.06))
	elif id == "rattle": play("rattle_%d" % (rng.randi() % 2), -6.0, rng.randf_range(0.96, 1.05))
	else: play("elk_mew_%d" % (rng.randi() % 2), -7.0, 1.45)
func dry_fire() -> void: play("dry", -6.0)
func reload() -> void:
	for i in 4:
		play("reload", -8.0, 0.9 + i * 0.1); await get_tree().create_timer(0.5).timeout
func impact(kind: String, dist: float, arrow := false) -> void:
	await get_tree().create_timer(minf(1.5, dist / 340.0)).timeout
	if arrow: play("thwack" if kind != "animal" else "impact_flesh", -8.0 - dist / 12.0, 1.2)
	elif kind != "target": play("impact_flesh" if kind == "animal" else "impact_ground", -6.0 - dist / 25.0)

## cover: 0 = open grass, 1 = forest floor litter
func footstep(loud: float, water: bool, cover := 0.0) -> void:
	var n := "step_grass_%d" % (rng.randi() % 8)
	if rng.randf() < cover * 1.4: n = "step_leaf_%d" % (rng.randi() % 5)
	if ground_snow > 0.45 and not water: n = "step_snow_%d" % (rng.randi() % 4)
	if water: n = "step_water"
	play(n, lerpf(-17.0, -1.0, sqrt(clampf(loud, 0.0, 1.0))), rng.randf_range(0.94, 1.06))
func ui_click() -> void: play("click", -10.0)
func cash() -> void: play("cash", -6.0)

## Alarm call of a spooked animal.
func alarm(key: String, pos: Vector3) -> void:
	match key:
		"deer": play_at("snort", pos, -9.0, 250.0, 0.0, 14.0)
		"elk": play_at("elk_mew_%d" % (rng.randi() % 2), pos, -6.0, 500.0, 0.0, 30.0, 0.82)
		"bear": play_at("snort", pos, -8.0, 200.0, 0.0, 14.0, 0.6)
		"moose": play_at("snort", pos, -7.0, 260.0, 0.0, 16.0, 0.68)
		"bighorn": play_at("snort", pos, -9.0, 250.0, 0.0, 14.0, 1.12)
		"pronghorn": play_at("snort", pos, -8.0, 300.0, 0.0, 16.0, 1.4)
		"turkey": play_at("grouse", pos, -8.0, 200.0, 0.0, 14.0, 1.15)
		"coyote": play_at("fox_1", pos, -6.0, 400.0, 0.0, 25.0, 0.8)
		"fox": play_at("fox_1", pos, -8.0, 300.0, 0.0, 18.0)

## An animal bounding away through the brush: a few quiet, quick footfalls.
func flee_steps(key: String, pos: Vector3) -> void:
	var t := 0.2
	for i in 6:
		play_at("step_leaf_%d" % (rng.randi() % 5), pos, -10.0 if key in ["deer", "pronghorn", "bighorn"] else -6.0, 200.0, t, 9.0, rng.randf_range(0.85, 1.0))
		t += rng.randf_range(0.14, 0.24)

## Contact calls from undisturbed animals, heard from where the animal really is.
func animal_call(kind: String, pos: Vector3) -> void:
	match kind:
		"bugle": play_at("elk_bugle_%d" % (rng.randi() % 5), pos, -3.0, 1500.0, 0.0, 130.0)
		"mew": play_at("elk_mew_%d" % (rng.randi() % 2), pos, -8.0, 400.0, 0.0, 30.0)
		"bleat": play_at("elk_mew_%d" % (rng.randi() % 2), pos, -12.0, 250.0, 0.0, 22.0, 1.45)
		"gobble": play_at("turkey", pos, -5.0, 600.0, 0.0, 45.0)
		"grunt": play_at("grunt_%d" % (rng.randi() % 3), pos, -6.0, 200.0, 0.0, 18.0, rng.randf_range(0.9, 1.1))
		"moose": play_at("grunt_%d" % (rng.randi() % 3), pos, -3.0, 500.0, 0.0, 34.0, rng.randf_range(0.5, 0.58))
		"yip": play_at("coyote", pos, -3.0, 1800.0, 0.0, 140.0, rng.randf_range(0.95, 1.08))
		"bark": play_at("fox_%d" % (rng.randi() % 2), pos, -6.0, 700.0, 0.0, 45.0)

## water_near: 0..1, how close the hunter is to a shore (stream sound only plays near water).
func update(dt: float, wind_speed: float, daylight: float, pos := Vector3.ZERO, hour := 12.0, water_near := 0.0) -> void:
	# dawn chorus: full at first light, a faint background by day, silent at night
	var morning := smoothstep(4.6, 5.6, hour) * (1.0 - smoothstep(8.5, 10.5, hour))
	var evening := smoothstep(17.0, 18.0, hour) * (1.0 - smoothstep(19.6, 20.6, hour))
	var chorus_lin := maxf(morning, evening * 0.6) * 0.22 + daylight * 0.03
	chorus.volume_db = lerpf(chorus.volume_db, linear_to_db(maxf(chorus_lin, 0.0005)), minf(1.0, dt * 0.5))
	stream_loop.volume_db = lerpf(stream_loop.volume_db, linear_to_db(maxf(water_near * water_near * 0.35, 0.0005)), minf(1.0, dt * 2.0))
	if rain_amount > 0.01:
		if not rain.playing: rain.play()
		rain.volume_db = lerpf(rain.volume_db, linear_to_db(0.08 + rain_amount * 0.75), minf(1.0, dt * 1.5))
	elif rain.playing:
		rain.volume_db = move_toward(rain.volume_db, -60.0, dt * 12.0)
		if rain.volume_db < -55.0: rain.stop()
	# crickets on mild nights (not in rain or snow); in thick forest a little quieter
	var night := 1.0 - smoothstep(4.8, 5.8, hour) if hour < 12.0 else smoothstep(20.0, 21.2, hour)
	var warm := smoothstep(7.0, 13.0, temp_c)
	var cr := night * warm * (1.0 - clampf(rain_amount * 2.0, 0.0, 1.0)) * (1.0 - ground_snow) * 0.5
	crickets.volume_db = lerpf(crickets.volume_db, linear_to_db(maxf(cr, 0.0005)), minf(1.0, dt * 0.4))
	# thunder now and then in a downpour
	if heavy_rain > 0.7:
		thunder_t -= dt
		if thunder_t < 0.0:
			thunder_t = rng.randf_range(35.0, 110.0)
			var ang := rng.randf() * TAU; var d := rng.randf_range(1200.0, 4500.0)
			lightning.emit(clampf(1.6 - d / 3000.0, 0.25, 1.0))           # the flash now, the thunder when the sound gets here
			play_at("thunder_%d" % (rng.randi() % 2), pos + Vector3(sin(ang) * d, 300.0, cos(ang) * d), 0.0, 20000.0, minf(d / 340.0, 9.0), 3000.0, rng.randf_range(0.8, 1.05))
	# wind is heard as occasional gusts through the trees, not a constant hiss
	gust_t -= dt
	if gust_t < 0.0:
		gust_t = rng.randf_range(70.0, 200.0) / clampf(wind_speed / 3.0, 0.4, 2.0)
		if wind_speed > 1.8 and not gust.playing:
			gust.volume_db = linear_to_db(clampf(wind_speed / 8.0, 0.1, 0.8) * 0.25); gust.play()
	# distant wildlife somewhere out in the reserve
	wild_t -= dt
	if wild_t < 0.0:
		wild_t = rng.randf_range(16.0, 45.0)
		var pool := ["raven", "woodpecker", "robin", "solitaire", "squirrel", "grouse", "turkey", "robin", "solitaire"]
		if hour < 4.8 or hour > 20.8: pool = ["owl", "owl", "coyote", "wolves_0", "wolves_1", "fox_0", "fox_1"]; wild_t *= 2.0
		elif hour < 7.5 or hour > 18.5: pool = ["robin", "solitaire", "raven", "grouse", "turkey", "owl", "coyote", "fox_0", "fox_1", "wolves_0"]
		var n: String = pool[rng.randi() % pool.size()]
		var far: bool = n in ["coyote", "wolves_0", "wolves_1"]
		var d := rng.randf_range(350.0, 700.0) if far else rng.randf_range(60.0, 260.0); var ang := rng.randf() * TAU
		play_at(n, pos + Vector3(sin(ang) * d, 8.0, cos(ang) * d), -6.0, 3000.0, 0.0, 110.0 if far else 26.0)
