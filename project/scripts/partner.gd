extends RemoteHunter
class_name Partner
## Sam, a hunting partner for a hunt on your own. Sam walks where you walked, a few steps behind, crouches when you crouch,
## and points out animals you may have missed. Ask (T, or the quick menu) and Sam waits, walks round the far side of the
## woods and pushes the game toward you, or follows a blood trail with you. To the animals Sam is one more hunter: they see,
## hear and smell both of you. Sam takes a fifth of what the harvest pays.

const SHARE := 0.2
const GAP := 6.0                    # how far behind Sam walks
const PUSH := [290.0, 245.0, 200.0, 160.0]          # how far out a push starts
const AWAY_FOR := 40.0              # seconds to walk round and get in place

var m                               # the main scene
var mode := "follow"                # follow, wait, leave (walking off), away (out of sight, going round), push, track, gone
var pos := Vector3.ZERO
var course := 0.0                   # which way Sam walks (as a yaw)
var away := false                   # neither seen nor sensed
var news := ""                      # the last thing Sam said that matters; waiting for time to pass ends on it
var crumbs: Array[Vector3] = []     # where the hunter walked
var way: Array[Vector3] = []        # the push, or the blood trail
var quarry = null                   # the animal whose blood Sam follows
var _start := Vector3.ZERO
var _t := 0.0
var _look_t := 0.0; var _look_at = null
var _watch_t := 3.0
var _say_t := 0.0
var _off := 0.0; var _off_t := 0.0; var _side := 1.0
var _stuck_t := 0.0; var _stuck_d := INF; var _stuck_n := 0
var _going := 0.0                   # how fast Sam walks this moment
var _step := 0.0
var _rest := false                  # close enough: stands until you move on
var _trail_t := 0.0; var _trail_at := -INF

func begin(main) -> void:
	m = main; world = m.world; sfx = m.sfx; pname = "Sam"; item = 6          # binoculars in hand
	join()

## Sam turns up beside you (at the start, and after you travel).
func join() -> void:
	var p: Vector3 = m.player.global_position; var back := -Vector3(-sin(m.player.yaw), 0, -cos(m.player.yaw))
	var at: Vector3 = world.find_spawn(p.x + back.x * 5.0 + back.z * 1.5, p.z + back.z * 5.0 - back.x * 1.5, 2.0, false, 0.6)
	pos = at if at.distance_to(p) < 25.0 else p + back * 2.5
	pos.y = world.ground_y(pos.x, pos.z); course = m.player.yaw
	crumbs.clear(); mode = "follow"; away = false; visible = true; riding = false
	global_position = pos; _target = pos; _last_pos = pos; yaw = course; _target_yaw = course; _has = true

func say(text: String, matters := true, secs := 6.0) -> void:
	if matters: news = text
	m.hud.show_toast("Sam: \"%s\"" % text, secs); _say_t = 8.0; m.msg_cool = maxf(m.msg_cool, 4.0)

# ------------------------------------------------------------ what you can ask
func follow_me() -> void:
	if mode == "gone": return
	quarry = null; mode = "follow"; crumbs.clear(); say("Right behind you.", false, 3.0)
func wait_here() -> void:
	if mode == "gone": return
	quarry = null; mode = "wait"; say("I'll sit tight here.", false, 3.0)

## Sam walks round to the far side of the country you look at, and comes back through it toward you.
func push_to_me() -> void:
	if mode in ["gone", "leave", "away", "push"]: return
	var p: Vector3 = m.player.global_position; var yw: float = m.player.yaw
	for d: float in PUSH:
		for a: float in [0.0, 0.2, -0.2, 0.42, -0.42]:
			var f := Vector3(-sin(yw + a), 0, -cos(yw + a)); var q := p + f * d
			if not world.in_bounds(q.x, q.z, 60.0) or world.height_at(q.x, q.z) < world.WATER_LEVEL + 0.6 or world.slope_at(q.x, q.z) > 0.4: continue
			var wet := 0
			for k in range(1, 12): if world.deep_water(p.x + f.x * d * k / 12.0, p.z + f.z * d * k / 12.0): wet += 1
			if wet > 1: continue
			_start = world.find_spawn(q.x, q.z, 12.0, false, 0.8); mode = "leave"; _t = 0.0; quarry = null
			var side := 1.0 if m.wind.dir.dot(Vector3(f.z, 0, -f.x)) < 0.0 else -1.0          # goes round on the downwind side, so the game doesn't smell it coming
			way = [p + f.rotated(Vector3.UP, side * 1.15) * 90.0]
			say("OK. I'll go round and walk back to you from %s out. Give me a minute, then watch the edges. And know where I am before you shoot." % Game.dist(_start.distance_to(p)), false, 8.0)
			return
	say("I can't get round behind that. Look somewhere else and ask me again.", false, 4.0)

## Sam leads along the blood of the animal you hit last.
func track_it() -> void:
	if mode == "gone": return
	var best = null
	for a in m.animals.deer: if a.hit_pos != null and (best == null or a.hit_clock > best.hit_clock): best = a
	if best == null: say("You haven't hit anything I could look for.", false, 4.0); return
	quarry = best; mode = "track"; way = [best.hit_pos]; _trail_at = -INF; _trail_t = 0.0
	say("Let's start where it stood when you hit it.", false, 4.0)

func leave(why := "") -> void:
	if mode == "gone": return
	say(why if why != "" else "See you back at the lodge."); mode = "gone"; _t = 0.0
	way = [pos + (pos - m.player.global_position).normalized() * 120.0]

func choices() -> Array:
	var l := []
	if mode != "follow": l.append(["Follow me", follow_me])
	if mode != "wait": l.append(["Wait here", wait_here])
	if not mode in ["leave", "away", "push"]: l.append(["Push the game toward me", push_to_me])
	if m.shots.size() and mode != "track": l.append(["Follow the blood trail", track_it])
	l.append(["Head home", leave]); l.append(["Never mind", func(): pass])
	return l

# ------------------------------------------------------------ every moment
func think(dt: float) -> void:
	_t += dt; _say_t -= dt; _look_t -= dt; _going = 0.0
	var h = m.player; var p: Vector3 = h.global_position; var gap := Vector2(pos.x - p.x, pos.z - p.z).length()
	if h.perch == null and mode in ["follow", "track"] and (crumbs.is_empty() or crumbs[-1].distance_to(p) > 1.4):
		if crumbs.size() and crumbs[-1].distance_to(p) > 30.0: join(); return          # he took a ride or a hike: Sam came along
		crumbs.append(p)
		if crumbs.size() > 90: crumbs.pop_front()
	var ride := false
	match mode:
		"follow":
			ride = h.riding != null
			stance = "crouch" if h.stance != "stand" and not ride else "stand"
			if gap > (60.0 if not ride else 110.0) and not _seen(): join()
			else: _follow(dt, gap, ride)
			if h.perch != null and _going == 0.0: stance = "crouch"
		"wait": stance = "crouch"
		"leave":
			stance = "stand"; _go(way[0], 1.9, dt)
			if (gap > 55.0 and not _seen()) or _t > 50.0 or gap > 110.0: mode = "away"; _t = 0.0; away = true; visible = false
		"away":
			if _t > AWAY_FOR and (_t > AWAY_FOR + 30.0 or not _seen(_start)): _begin_push()
		"push": stance = "stand"; _push(dt, gap)
		"track": stance = "stand"; _track(dt, gap)
		"gone":
			stance = "stand"
			if not away:
				_go(way[0], 1.8, dt)
				if (gap > 45.0 and not _seen()) or _t > 60.0: away = true; visible = false
	if away: return
	riding = ride and mode == "follow"
	# what the animals notice: Sam knows how to move, except when the point is to be noticed
	driving = mode == "push"
	moving = _going > 0.2; running = _going > 2.6
	eye = 1.68 if stance == "stand" else 1.1
	noise_reach = 2.4 if riding else (1.35 if driving else 1.0)
	noise = 0.8 if riding else (0.0 if not moving else (0.75 if driving else (0.5 if running else (0.12 if stance == "crouch" else 0.22)))) * (0.8 + 0.4 * world.density_at(pos.x, pos.z))
	visibility = ((1.1 if driving else (0.7 if stance == "stand" else 0.35)) * (1.2 if moving else 1.0) * (0.3 if h.perch != null and not driving else 1.0)) * (0.25 + 0.75 * world.daylight)
	_scent = 1.0 if driving else (0.25 if h.perch != null else 0.6)
	_step += _going * dt
	if _step > (1.6 if running else 0.85) and not riding:
		_step = 0.0
		if gap < 30.0 and not m.passing: sfx.partner_step(pos, world.density_at(pos.x, pos.z))
	_target = pos
	if _look_at != null and _look_t > 0.0 and not riding and _going < 0.3:
		var to: Vector3 = _look_at - pos; _target_yaw = atan2(-to.x, -to.z); aiming = true; pitch = clampf(to.y / maxf(Vector2(to.x, to.z).length(), 1.0), -0.5, 0.5)
	else:
		aiming = false; pitch = lerpf(pitch, 0.0, minf(1.0, dt * 3.0))
		if _going > 0.2 or riding: _target_yaw = course
		elif mode == "wait" or h.perch != null: _target_yaw = course + sin(_t * 0.21) * 1.1          # looks slowly about
	_watch(dt, h)

func _follow(dt: float, gap: float, ride: bool) -> void:
	while crumbs.size() and Vector2(crumbs[0].x - pos.x, crumbs[0].z - pos.z).length() < (0.7 if not ride else 3.0): crumbs.pop_front()
	var keep := GAP if not ride else 14.0
	if gap < keep or m.player.perch != null and gap < 9.0: _rest = true
	elif gap > keep + 2.0: _rest = false
	if _rest: return
	var v := clampf(1.1 + (gap - keep) * 0.35, 0.8, 4.4) if not ride else clampf((gap - keep) * 0.9, 0.0, 12.0)
	if stance == "crouch": v = minf(v, 1.5)
	# along the hunter's own steps; straight at him when there are none, or when they lead a long way round
	var to: Vector3 = crumbs[0] if crumbs.size() and Vector2(crumbs[0].x - pos.x, crumbs[0].z - pos.z).length() < maxf(gap, 12.0) else m.player.global_position
	_go(to, v, dt)
	_q = Vector3(course, _going, 0.0)

func _begin_push() -> void:
	away = false; visible = true; pos = _start; global_position = pos; _target = pos; _last_pos = pos
	mode = "push"; _t = 0.0; _stuck_d = INF
	var p: Vector3 = m.player.global_position; var to := p - pos; to.y = 0.0; var d := to.length(); var f := to.normalized(); var side := Vector3(f.z, 0, -f.x)
	course = atan2(-f.x, -f.z); way = []
	var n := maxi(2, int(d / 55.0))
	for i in range(1, n + 1):                                              # back and forth through the cover
		var q := pos + f * (d - 32.0) * i / n + side * ((32.0 if i % 2 else -32.0) if i < n else 0.0)
		if world.in_bounds(q.x, q.z, 40.0) and not world.deep_water(q.x, q.z): way.append(q)
	say("I'm in place, %s %s of you. Starting to walk." % [Game.dist(d), m._bearing_name(pos)])

func _push(dt: float, gap: float) -> void:
	while way.size() and Vector2(way[0].x - pos.x, way[0].z - pos.z).length() < 4.0: way.pop_front(); _stuck_d = INF
	if way.is_empty() or gap < 28.0 or _t > 600.0:
		mode = "follow"; crumbs.clear(); say("That's all of it. If anything was in there, it went past you."); return
	_go(way[0], 1.6, dt)

func _track(dt: float, gap: float) -> void:
	if not is_instance_valid(quarry): quarry = null; mode = "follow"; crumbs.clear(); return
	_trail_t -= dt
	if _trail_t < 0.0:
		_trail_t = 2.0; var tr = m.animals.tracks; var id: int = quarry.get_instance_id(); var l := []
		for i in tr.count: if tr.owner_id[i] == id and tr.stamp[i] > _trail_at and tr.stamp[i] >= quarry.hit_clock - 0.002: l.append([tr.stamp[i], tr.pos[i]])
		l.sort_custom(func(x, y): return x[0] < y[0])
		for e in l:
			_trail_at = e[0]
			if way.is_empty() or way[-1].distance_to(e[1]) > 3.0: way.append(e[1])
	while way.size() > 1 and Vector2(way[0].x - pos.x, way[0].z - pos.z).length() < 1.5: way.pop_front(); _stuck_d = INF
	var d := pos.distance_to(quarry.global_position)
	if quarry.dead and d < 14.0 or quarry.dead and way.size() <= 1 and d < 60.0:
		if d < 2.6:
			quarry.set_meta("found", true); say("Here it is. %s" % ("One shot. Nicely done." if quarry.shots_taken <= 1 else "It's down.")); mode = "wait"; quarry = null; return
		_go(quarry.global_position, 1.5, dt); return
	if not quarry.dead and d < 75.0 and quarry.state != "flee" and quarry.speed < 1.0:
		_look_at = quarry.global_position; _look_t = 6.0
		say("Wait. It's still alive, lying down %s %s. Give it time, or finish it from here." % [Game.dist(quarry.global_position.distance_to(m.player.global_position)), "to the " + m._bearing_name(quarry.global_position)]); mode = "wait"; quarry = null; return
	if gap > 16.0 and pos.distance_to(way[0]) > 2.0 and _t > 4.0 and m.player.global_position.distance_to(way[0]) > pos.distance_to(way[0]): course = _yaw_to(m.player.global_position); return          # waits for you
	if way.size() == 1 and Vector2(way[0].x - pos.x, way[0].z - pos.z).length() < 1.5: return          # the end of what there is so far
	_go(way[0], 1.5 if gap < 10.0 else 1.2, dt)

func _yaw_to(q: Vector3) -> float: return atan2(-(q.x - pos.x), -(q.z - pos.z))

# ------------------------------------------------------------ walking
## One step toward `to`, round whatever is in the way.
func _go(to: Vector3, v: float, dt: float) -> void:
	var d := Vector2(to.x - pos.x, to.z - pos.z).length()
	if d < 0.4 or v <= 0.0: return
	var want := _yaw_to(to)
	_off_t -= dt
	if _off_t <= 0.0:
		_off_t = 0.15
		if absf(_off) < 2.0 or _stuck_n == 0:
			_off = 0.0
			for a: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.1, -2.1]:
				if _open(want + a * _side): _off = a * _side; break
			if absf(_off) > 0.6: _side = 1.0; _side = signf(_off) if _off != 0.0 else 1.0
	course = lerp_angle(course, want + _off, 1.0 - exp(-dt * (6.0 if v < 6.0 else 3.0)))
	var f := Vector3(-sin(course), 0, -cos(course))
	var grade: float = (world.height_at(pos.x + f.x * 1.5, pos.z + f.z * 1.5) - world.height_at(pos.x, pos.z)) / 1.5
	if grade > 0.25: v *= clampf(1.0 - (grade - 0.25) * 0.5, 0.5, 1.0)
	var prev := pos; var q := pos + f * minf(v * dt, d)
	var feet: float = world.ground_y(q.x, q.z, prev.y); q.y = minf(prev.y, feet)
	q = world.collide_trees(q, 0.35, maxf(prev.y, feet))
	if not world.in_bounds(q.x, q.z, 20.0) or world.deep_water(q.x, q.z): q = prev
	q.y = world.ground_y(q.x, q.z, prev.y); pos = q
	_going = Vector2(pos.x - prev.x, pos.z - prev.z).length() / maxf(dt, 1e-4)
	# no nearer after a few seconds: try the other way round; after that, a hop when nobody is looking
	_stuck_t += dt
	if _stuck_t > 4.0:
		_stuck_t = 0.0
		if d < _stuck_d - 1.0: _stuck_n = 0
		else:
			_stuck_n += 1; _side = -_side; _off = _side * 1.6; _off_t = 1.8
			if _stuck_n >= 3 and not _seen():
				var step := pos.move_toward(Vector3(to.x, pos.y, to.z), minf(d, 9.0)); pos = world.find_spawn(step.x, step.z, 4.0, false, 0.6); _stuck_n = 0; _stuck_d = INF; return
			if _stuck_n >= 5 and way.size() > 1: way.pop_front(); _stuck_n = 0; _stuck_d = INF; return
		_stuck_d = d

func _open(yw: float) -> bool:
	var f := Vector3(-sin(yw), 0, -cos(yw)); var h0: float = world.height_at(pos.x, pos.z)
	for s: float in [0.9, 1.9, 3.0]:
		var q := pos + f * s
		if world.deep_water(q.x, q.z) or not world.in_bounds(q.x, q.z, 20.0) or absf(world.height_at(q.x, q.z) - h0) > s * 0.95: return false
		if world.obs.near(q.x, q.z, 0.36): return false
	return true

## Is Sam (or this place) in the hunter's view?
func _seen(at = null) -> bool:
	var q: Vector3 = (pos if at == null else at) + Vector3(0, 1.2, 0); var cam: Camera3D = m.player.camera
	if cam.is_position_behind(q) or not cam.is_position_in_frustum(q): return false
	return not world.terrain_blocks_sight(cam.global_position, q) and world.sight_blockers(cam.global_position, q) < 3

# ------------------------------------------------------------ a second pair of eyes
func _watch(dt: float, h) -> void:
	_watch_t -= dt
	if _watch_t > 0.0 or mode in ["push", "track"] or riding or _say_t > 0.0: return
	_watch_t = 1.6
	var from := pos + Vector3(0, eye, 0); var far: float = 330.0 * lerpf(0.25, 1.0, world.daylight) * world.weather.sight(); var best = null; var bd := INF
	var now := Time.get_ticks_msec(); var cam: Vector3 = -h.camera.global_transform.basis.z
	for a in m.animals.deer:
		if a.dead or a.young or a.state in ["flee", "wounded"]: continue
		var d := pos.distance_to(a.global_position)
		if d > far or d > bd or now < int(a.group.get("sam_at", 0)): continue
		var chest: Vector3 = a.global_position + Vector3(0, a.sp.eye_h * a.scale_f * 0.7, 0)
		if randf() > (0.5 if _going < 0.3 else 0.18) * (1.3 - d / far): continue
		if world.terrain_blocks_sight(from, chest) or world.sight_blockers(from, chest) > 1: continue
		best = a; bd = d
	if best == null: return
	best.group.sam_at = now + 240000
	var to: Vector3 = best.global_position - h.global_position
	if cam.angle_to(to) < 0.16 and h.aiming: return                         # he is looking right at it
	_look_at = best.global_position + Vector3(0, 0.8, 0); _look_t = 5.0
	m.heard = {"text": "Sam saw: %s" % best.sp.name, "x": best.global_position.x, "z": best.global_position.z, "at": m.animals.tracks.clock}
	var others: int = best.group.members.filter(func(x): return is_instance_valid(x) and not x.dead).size() - 1
	say("%s, %s to the %s%s." % [describe(best), Game.dist(to.length()), m._bearing_name(best.global_position), "" if others < 1 else (", and one more" if others == 1 else ", with %d others" % others)])

static func describe(a) -> String:
	if a.protected(): return "%s with young, so leave her be" % a.sp.name
	if a.points > 0: return "%s, %s %d points" % [a.sp.name, "maybe" if a.points < 8 else "a good one,", a.points]
	if a.horn > 0.0: return "%s, %s, horns about %d inches" % [a.sp.name, a.sex_name.to_lower(), roundi(a.horn / 2.0) * 2]
	return "%s, %s" % [a.sp.name, a.sex_name.to_lower()]

# ------------------------------------------------------------ the line of fire
## Would a shot from `o` along `d` pass within `room` metres of Sam?
func in_line(o: Vector3, d: Vector3, room: float) -> bool:
	if away or mode == "gone": return false
	var c := pos + Vector3(0, 1.1 if stance == "stand" else 0.7, 0); var t := (c - o).dot(d)
	if t < 0.5 or t > 700.0 or (o + d * t).distance_to(c) > room: return false
	return not world.terrain_blocks_sight(o, c)

func shot_past(o: Vector3, d: Vector3) -> void:
	if in_line(o, d, 1.6) and world.segment_tree_hit(o, pos + Vector3(0, 1.1, 0)) < 0.0:
		leave("That shot went right past me! Know where I am before you shoot. I'm done for today.")
