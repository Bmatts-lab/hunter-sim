extends Node3D
class_name FieldDevice
## Hand-held "Scout" unit: a rugged device held in the left hand with a live screen
## (map, track scanner, shots to follow up, weather, hunter stats). Fire = next page, aim = raise it, and then
## the mouse wheel zooms the map. The screen is a SubViewport drawn by the Screen control below.

const PAGES := ["MAP", "TRACKS", "SHOTS", "WEATHER", "HUNTER"]
var page := 0
var raise := 0.0
var map_range := 160.0          # metres from centre to screen edge
var state := {}
var map_tex: Texture2D
var sub: SubViewport
var screen: Control
var audio

func _ready() -> void:
	var rub := StandardMaterial3D.new(); rub.albedo_color = Color(0.05, 0.055, 0.05); rub.roughness = 0.9
	var accent := StandardMaterial3D.new(); accent.albedo_color = Color(0.75, 0.38, 0.06); accent.roughness = 0.6
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.015, 0.015, 0.015); dark.roughness = 0.3
	var W := 0.086; var H := 0.152; var D := 0.024; var R := 0.014
	# rounded-rectangle body: two crossing slabs plus a cylinder in each corner
	for sz in [Vector3(W - 2.0 * R, H, D), Vector3(W, H - 2.0 * R, D)]:
		var slab := MeshInstance3D.new(); var sm0 := BoxMesh.new(); sm0.size = sz; slab.mesh = sm0; slab.material_override = rub; add_child(slab)
	for cx in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = R; cm.bottom_radius = R; cm.height = D; cm.radial_segments = 20
			c.mesh = cm; c.rotation_degrees.x = 90; c.material_override = rub; c.position = Vector3(cx * (W / 2.0 - R), cy * (H / 2.0 - R), 0); add_child(c)
		# orange side bumpers with grip ribs
		var bump := MeshInstance3D.new(); var bmm := BoxMesh.new(); bmm.size = Vector3(0.005, 0.07, D + 0.003)
		bump.mesh = bmm; bump.material_override = accent; bump.position = Vector3(cx * (W / 2.0 + 0.0005), -0.01, 0); add_child(bump)
	var bez := MeshInstance3D.new(); var bzm := BoxMesh.new(); bzm.size = Vector3(0.076, 0.114, 0.003); bez.mesh = bzm
	bez.material_override = dark; bez.position = Vector3(0, 0.012, D / 2.0); add_child(bez)
	var ant := MeshInstance3D.new(); var am := CylinderMesh.new(); am.top_radius = 0.0055; am.bottom_radius = 0.0075; am.height = 0.045
	ant.mesh = am; ant.material_override = rub; ant.position = Vector3(0.026, H / 2.0 + 0.02, 0); add_child(ant)
	for k in 3:
		var b := MeshInstance3D.new(); var cb := CylinderMesh.new(); cb.top_radius = 0.0065; cb.bottom_radius = 0.0065; cb.height = 0.004
		b.mesh = cb; b.rotation_degrees.x = 90; b.position = Vector3(-0.022 + k * 0.022, -0.06, D / 2.0 + 0.001)
		b.material_override = accent if k == 0 else dark; add_child(b)
	sub = SubViewport.new(); sub.size = Vector2i(300, 450); sub.transparent_bg = false
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	screen = Screen.new(); screen.dev = self; screen.size = Vector2(300, 450); sub.add_child(screen)
	var scr := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.105); scr.mesh = qm
	var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = sub.get_texture(); sm.albedo_color = Color(0.92, 0.92, 0.92)
	scr.material_override = sm; scr.position = Vector3(0, 0.012, 0.0142); add_child(scr)
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = 2
	visible = false

func set_held(on: bool) -> void:
	visible = on
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func next_page() -> void:
	page = (page + 1) % PAGES.size()
	if audio: audio.play("beep", -12.0, 1.0)

func zoom(dir: float) -> void:
	map_range = clampf(map_range * (0.8 if dir > 0 else 1.25), 60.0, 600.0)
	if audio: audio.play("beep", -16.0, 1.4)

func update(dt: float, raised: bool, bob: float) -> void:
	raise = lerpf(raise, 1.0 if raised else 0.0, 1.0 - exp(-dt * 10.0))
	position = Vector3(lerpf(-0.11, -0.02, raise), lerpf(-0.15, -0.035, raise) + bob, lerpf(-0.3, -0.19, raise))
	rotation = Vector3(lerpf(0.55, 0.12, raise), lerpf(0.35, 0.05, raise), lerpf(0.12, 0.0, raise))
	screen.queue_redraw()


class Screen extends Control:
	var dev
	const BG := Color(0.05, 0.08, 0.06)
	const FG := Color(0.78, 0.92, 0.72)
	const DIM := Color(0.45, 0.58, 0.45)
	const HOT := Color(1.0, 0.62, 0.18)

	func _txt(p: Vector2, t: String, sz := 16, c := FG) -> void:
		draw_string(get_theme_default_font(), p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

	func _draw() -> void:
		var s: Dictionary = dev.state
		draw_rect(Rect2(Vector2.ZERO, size), BG)
		if s.is_empty(): return
		var h := int(s.time) % 24; var m := int(fmod(s.time, 1.0) * 60.0)
		draw_rect(Rect2(0, 0, size.x, 30), Color(0.1, 0.16, 0.11))
		_txt(Vector2(10, 21), "SCOUT", 15, HOT)
		_txt(Vector2(size.x - 64, 21), "%02d:%02d" % [h, m], 15)
		var tab_w: float = size.x / dev.PAGES.size()
		for i in dev.PAGES.size():
			var r: Rect2 = Rect2(i * tab_w, 30, tab_w, 24)
			draw_rect(r, Color(0.16, 0.26, 0.17) if i == dev.page else Color(0.07, 0.11, 0.08))
			_txt(r.position + Vector2(4, 17), dev.PAGES[i], 11, FG if i == dev.page else DIM)
		var body := Rect2(0, 56, size.x, size.y - 82)
		match dev.page:
			0: _map(s, body)
			1: _tracks(s, body)
			2: _shots(s, body)
			3: _weather(s, body)
			4: _hunter(s, body)
		_txt(Vector2(8, size.y - 8), Controls.t("{fire}: page   {aim}: raise and zoom"), 11, DIM)

	func _map(s: Dictionary, r: Rect2) -> void:
		var pp: Vector3 = s.player.global_position
		var world_size := 2048.0
		var R: float = dev.map_range
		if dev.map_tex:
			var tw := float(dev.map_tex.get_width())
			var asp := r.size.y / r.size.x
			var src := Rect2((Vector2(pp.x - R, pp.z - R * asp) + Vector2.ONE * world_size / 2.0) / world_size * tw, Vector2(R * 2.0, R * 2.0 * asp) / world_size * tw)
			draw_texture_rect_region(dev.map_tex, r, src)
		var c: Vector2 = r.get_center(); var k: float = r.size.x / (R * 2.0)
		var to := func(x: float, z: float) -> Vector2: return c + Vector2(x - pp.x, z - pp.z) * k
		var tr = s.get("tracks")
		if tr:
			for i in tr.highlighted:
				var q: Vector2 = to.call(tr.pos[i].x, tr.pos[i].z)
				if r.has_point(q): draw_circle(q, 2.0, HOT)
			for e in tr.read_log:
				var q: Vector2 = to.call(e.x, e.z)
				if r.has_point(q): draw_arc(q, 5, 0, TAU, 12, HOT, 2.0)
		var hd = s.get("heard")
		if hd != null and float(s.clock) - float(hd.at) < 0.25:
			var hq: Vector2 = to.call(hd.x, hd.z)
			if r.has_point(hq): draw_arc(hq, 9, 0, TAU, 20, Color(0.5, 0.85, 1.0), 2.0); draw_circle(hq, 2.5, Color(0.5, 0.85, 1.0))
		for sh in s.get("shots", []):
			var hit: Vector2 = to.call(sh.pos.x, sh.pos.z)
			if r.has_point(hit): HUD.draw_shot(self, hit, 5.0, false)
			if sh.found != null:
				var lies: Vector2 = to.call(sh.found.x, sh.found.z)
				if r.has_point(lies): HUD.draw_shot(self, lies, 5.0, true)
		if s.waypoint != null:
			var w: Vector2 = to.call(s.waypoint.x, s.waypoint.z)
			if r.has_point(w): draw_arc(w, 6, 0, TAU, 4, Color(1, 0.85, 0.3), 2.5)
		if s.has("lodge"):
			var l: Vector2 = to.call(s.lodge.x, s.lodge.z)
			if r.has_point(l): draw_rect(Rect2(l - Vector2(4, 4), Vector2(8, 8)), Color(0.35, 0.22, 0.1))
		var a := deg_to_rad(s.heading)
		var arrow := PackedVector2Array([Vector2(0, -9), Vector2(6, 7), Vector2(0, 3), Vector2(-6, 7)])
		for i in arrow.size(): arrow[i] = c + arrow[i].rotated(a)
		draw_colored_polygon(arrow, Color.WHITE)
		draw_rect(Rect2(r.position.x + 6, r.end.y - 22, 70, 16), Color(0, 0, 0, 0.6))
		var bar_n := 50.0 if R < 150 else 100.0
		var bar := Game.u(bar_n)
		draw_line(Vector2(r.position.x + 10, r.end.y - 10), Vector2(r.position.x + 10 + bar * k, r.end.y - 10), Color.WHITE, 2.0)
		_txt(Vector2(r.position.x + 14 + bar * k, r.end.y - 9), "%d %s" % [int(bar_n), Game.unit()], 11, Color.WHITE)
		_txt(Vector2(r.end.x - 24, r.position.y + 18), "N", 15, Color.WHITE)

	func _tracks(s: Dictionary, r: Rect2) -> void:
		var tr = s.get("tracks"); var pp: Vector3 = s.player.global_position
		var y := r.position.y + 26
		_txt(Vector2(10, y), "TRACK SCANNER", 15, HOT); y += 26
		var best := -1; var bd := 40.0 * 40.0
		if tr:
			for i in tr.count:
				var dd: float = Vector2(tr.pos[i].x - pp.x, tr.pos[i].z - pp.z).length_squared()
				if dd < bd: bd = dd; best = i
		if best >= 0:
			var d: Vector3 = tr.pos[best] - pp
			var brg := fposmod(rad_to_deg(atan2(d.x, -d.z)) - s.heading, 360.0)
			var c := Vector2(size.x / 2.0, y + 60)
			draw_arc(c, 52, 0, TAU, 40, DIM, 2.0)
			var dir := Vector2(0, -44).rotated(deg_to_rad(brg))
			draw_line(c, c + dir, HOT, 4.0); draw_circle(c + dir, 6, HOT)
			_txt(Vector2(10, y + 140), "Prints %s away" % Game.dist(sqrt(bd)), 16)
			var age: float = (tr.clock - tr.stamp[best]) * 60.0
			_txt(Vector2(10, y + 162), ("Fresh (%d min)" % int(age)) if age < 60.0 else ("%.1f hours old" % (age / 60.0)), 14, DIM)
			y += 180
		else:
			_txt(Vector2(10, y + 10), "No prints within %s." % Game.dist(40), 15, DIM)
			_txt(Vector2(10, y + 30), "Try meadows, timber edges", 14, DIM)
			_txt(Vector2(10, y + 48), "and near water.", 14, DIM)
			y += 70
		_txt(Vector2(10, y + 14), "LAST READ", 13, HOT); y += 32
		if tr and tr.read_log.size():
			var line: String = tr.read_log[-1].line
			for part in line.split(" · "):
				_txt(Vector2(10, y), part.strip_edges(), 13); y += 17
		else:
			_txt(Vector2(10, y), Controls.t("Stand on prints and press {interact}"), 13, DIM); y += 17
		var hd = s.get("heard")
		if hd != null:
			y = maxf(y + 8.0, r.end.y - 58.0)
			_txt(Vector2(10, y), "LAST CALL HEARD", 13, HOT); y += 18
			var dv := Vector3(hd.x, 0, hd.z) - Vector3(pp.x, 0, pp.z)
			var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
			var brg2 := fposmod(rad_to_deg(atan2(dv.x, -dv.z)), 360.0)
			var mins := int((float(s.clock) - float(hd.at)) * 60.0)
			_txt(Vector2(10, y), "%s  ·  %s  ·  %d min ago" % [hd.text, names[int(round(brg2 / 45.0)) % 8], mins], 13)

	## Animals hit and not yet harvested: an arrow and distance to where each was hit, or to where it lies once found.
	func _shots(s: Dictionary, r: Rect2) -> void:
		var y := r.position.y + 26; var pp: Vector3 = s.player.global_position
		var list: Array = s.get("shots", [])
		_txt(Vector2(10, y), "SHOT, NOT HARVESTED", 15, HOT); y += 30
		if list.is_empty():
			_txt(Vector2(10, y), "Nothing to follow up.", 15, DIM); return
		var room := 6
		for sh in list.slice(0, room):
			var at: Vector3 = sh.pos if sh.found == null else sh.found
			var d := Vector2(at.x - pp.x, at.z - pp.z)
			var a := atan2(d.x, -d.y) - deg_to_rad(s.heading)
			var c := Vector2(24, y + 4)
			var arrow := PackedVector2Array([Vector2(0, -12), Vector2(8, 9), Vector2(0, 4), Vector2(-8, 9)])
			for i in arrow.size(): arrow[i] = c + arrow[i].rotated(a)
			draw_colored_polygon(arrow, HUD.SHOT)
			_txt(Vector2(46, y), sh.name, 15)
			var mins := maxi(0, int((float(s.clock) - float(sh.at)) * 60.0))
			var ago := ("%d min ago" % mins) if mins < 60 else ("%.1f h ago" % (mins / 60.0))
			_txt(Vector2(46, y + 18), ("Shot here  ·  %s  ·  %s" if sh.found == null else "Lying here  ·  %s  ·  %s") % [Game.dist(d.length()), ago], 12, DIM); y += 50
		if list.size() > room: _txt(Vector2(10, y), "and %d more on the map" % (list.size() - room), 13, DIM)
		else: _txt(Vector2(10, r.end.y - 6), "Start at the mark and look for blood.", 12, DIM)

	func _weather(s: Dictionary, r: Rect2) -> void:
		var y := r.position.y + 26
		var wind = s.wind
		_txt(Vector2(10, y), "CONDITIONS", 15, HOT); y += 30
		var from := fposmod(rad_to_deg(wind.angle) + 180.0, 360.0)
		var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
		_txt(Vector2(10, y), "Wind %s from %s" % [Game.wind_speed(wind.speed), names[int(round(from / 45.0)) % 8]], 16); y += 24
		var c := Vector2(size.x / 2.0, y + 58)
		draw_arc(c, 50, 0, TAU, 40, DIM, 2.0)
		var rel := deg_to_rad(rad_to_deg(wind.angle) - s.heading)
		var v := Vector2(0, -42).rotated(rel)
		draw_line(c - v, c + v, Color(0.55, 0.8, 1.0), 3.0); draw_circle(c + v, 5, Color(0.55, 0.8, 1.0))
		_txt(c + Vector2(-46, 70), "scent drifts this way", 11, DIM)
		y += 140
		var t: float = s.time
		_txt(Vector2(10, y), "Temperature  %s" % Game.temp(float(s.get("temp_c", 0.0))), 15); y += 22
		_txt(Vector2(10, y), "Sky: %s" % s.get("weather", ""), 15); y += 22
		_txt(Vector2(10, y), "Sunrise 06:00   Sunset 18:00", 14, DIM); y += 22
		var need := AnimalManager.need_at(t)
		var act: String = {"feed": "Feeding in the open", "drink": "Moving to water", "rest": "Bedded in cover"}[need]
		_txt(Vector2(10, y), "Game: " + act, 14)

	func _hunter(s: Dictionary, r: Rect2) -> void:
		var y := r.position.y + 26
		_txt(Vector2(10, y), "HUNTER", 15, HOT); y += 30
		_txt(Vector2(10, y), "Bank  $%d" % int(s.cash), 18, Color(0.55, 0.9, 0.45)); y += 28
		var hs: Array = Game.profile.harvests
		_txt(Vector2(10, y), "Harvests  %d" % hs.size(), 15); y += 22
		var best := 0.0
		for h in hs: best = maxf(best, float(h.score))
		_txt(Vector2(10, y), "Best score  %s" % str(best), 15); y += 22
		var left: Array = s.get("left", [])
		if left.size() == 2: _txt(Vector2(10, y), "Game left here  %d of %d" % left, 15); y += 30
		_txt(Vector2(10, y), "RECENT", 13, HOT); y += 20
		for i in range(hs.size() - 1, maxi(-1, hs.size() - 9), -1):
			var h: Dictionary = hs[i]
			_txt(Vector2(10, y), "%s %s  %s  $%d" % [h.sex, h.species.split(" ")[-1], Game.weight(h.weight), int(h.pay)], 13); y += 18
