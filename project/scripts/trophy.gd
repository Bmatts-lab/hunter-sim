extends RefCounted
class_name Trophy
## The pictures on the harvest screen. shot_card(): the animal seen from the side at the moment it was hit, with its
## organs and the shot's path, so the hunter can see what the bullet did. photo(): the hunter kneeling behind the animal
## where it fell, taken by a second camera and kept in the Photos folder and the lodge's Trophy Room.

const PHOTO_LAYER := 1 << 13          # things only the photographer sees (the hunter's own body)
const CARD_LAYER := 1 << 12           # things only the shot card's camera sees
const ALL := 0xFFFFF

# ------------------------------------------------------------ where the shot went
## Takes the picture in the frame the shot lands and leaves it on the animal: get_meta("cards"), one per hit.
static func shot_card(m, a, h: Dictionary) -> void:
	if not h.has("path") or h.path.zones.is_empty(): return
	var zones: Array = a.zones()
	var side := Vector3(cos(a.heading), 0.0, -sin(a.heading))
	if h.line.dot(side) > 0.0: side = -side                       # look from the side the shot came from
	var right := (-side).cross(Vector3.UP)
	# frame the whole animal: every organ, the feet, and room above for antlers
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF); var o: Vector3 = a.global_position
	for z in zones:
		for q in ([z.a, z.b] if z.has("b") else [z.a]):
			var p := Vector2((q - o).dot(right), q.y - o.y)
			lo = lo.min(p - Vector2.ONE * z.r); hi = hi.max(p + Vector2.ONE * z.r)
	var s: float = maxf(hi.x - lo.x, 0.2)
	lo.y = minf(lo.y, 0.0) - s * 0.05; hi.y += s * (0.42 if a.points > 0 else 0.12); lo.x -= s * 0.2; hi.x += s * 0.2
	var aspect := 1.6
	var tall := maxf(hi.y - lo.y, (hi.x - lo.x) / aspect) * 1.5
	var mid := (lo + hi) * 0.5; var c: Vector3 = o + right * mid.x + Vector3.UP * mid.y
	var on_card := func(q: Vector3) -> Vector2: return Vector2((q - c).dot(right) / (tall * aspect) + 0.5, 0.5 - (q.y - c.y) / tall)
	var card := {"organs": [], "entry": on_card.call(h.point), "end": on_card.call(h.point + h.line * h.path.depth), "from": on_card.call(h.point - h.line * tall * 0.3),
		"out": h.path.out, "depth": h.path.depth, "through": h.path.through.map(func(t): return t[0]), "dist": h.dist, "aspect": aspect, "tex": null}
	for z in zones:
		if z.type == "muscle": continue
		card.organs.append({"name": z.name, "a": on_card.call(z.a), "b": on_card.call(z.b if z.has("b") else z.a), "r": z.r / tall, "hit": card.through.has(z.name)})
	var cards: Array = a.get_meta("cards", []); cards.append(card); a.set_meta("cards", cards.slice(-4))
	# the picture itself
	var vp := SubViewport.new(); vp.size = Vector2i(int(720 * aspect), 720); vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = tall; cam.near = 0.05; cam.far = 20.0; cam.cull_mask = CARD_LAYER
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.9; cam.environment = env
	vp.add_child(cam); m.add_child(vp)
	cam.global_transform = Transform3D(Basis(right, Vector3.UP, side), c + side * 8.0)
	var meshes: Array = a.model.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes: mi.layers |= CARD_LAYER
	for tries in 4:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp): return
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty() and img.get_used_rect().size.x > 20:
			_crop(card, img); break
	vp.queue_free()
	for mi in meshes: if is_instance_valid(mi): mi.layers &= ~CARD_LAYER

## Cuts the picture down to the animal (keeping its shape) and moves the organs and the shot with it.
static func _crop(card: Dictionary, img: Image) -> void:
	var full := Vector2(img.get_size()); var u := Rect2(img.get_used_rect())
	u = u.expand(card.entry * full).expand(card.end * full).grow(full.y * 0.03)
	var size := Vector2(maxf(u.size.x, u.size.y * card.aspect), 0.0); size.y = size.x / card.aspect
	var at := u.get_center() - size * 0.5
	var out := Image.create_empty(int(size.x), int(size.y), false, Image.FORMAT_RGBA8)
	img.convert(Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(at, size).intersection(Rect2i(Vector2i.ZERO, img.get_size())), Vector2i(maxi(0, int(-at.x)), maxi(0, int(-at.y))))
	card.tex = ImageTexture.create_from_image(out)
	var move := func(p: Vector2) -> Vector2: return (p * full - at) / size
	for k in ["entry", "end", "from"]: card[k] = move.call(card[k])
	for o in card.organs: o.a = move.call(o.a); o.b = move.call(o.b); o.r *= full.y / size.y

## What the card says under the picture.
static func card_text(card: Dictionary) -> String:
	var names := []
	for n in card.through: if not n in ["Body", "Hindquarter"] and not n.to_lower() in names: names.append(n.to_lower())
	var deep: String = "%d in" % maxi(1, roundi(card.depth * 39.37)) if Game.yards() else "%d cm" % maxi(1, roundi(card.depth * 100.0))
	return "Through %s  ·  %s" % [", ".join(names) if names.size() else "muscle only", "passed clean through" if card.out else "stopped %s deep" % deep]

# ------------------------------------------------------------ the trophy photo
## Where the picture is taken: dry, fairly level ground out of the reeds and brush, as near as can be to where it fell.
## (Hunters drag a deer out into the open first.) A good enough spot is left alone.
static func _spot(w, c: Vector3, long: float, brush: Array) -> Vector3:
	var best := c; var best_s := -INF
	for ring in 9:
		for k in (1 if ring == 0 else 8 + ring * 2):
			var t := TAU * k / (8.0 + ring * 2.0) + ring * 0.4; var r := ring * 2.5
			var p := c + Vector3(sin(t) * r, 0, cos(t) * r)
			if not w.in_bounds(p.x, p.z, 8.0): continue
			p.y = w.height_at(p.x, p.z)
			var s := -r * 0.09 - absf(p.y - c.y) * 0.12
			if p.y < w.WATER_LEVEL + 0.12: s -= 4.0
			s -= maxf(0.0, w.slope_at(p.x, p.z) - 0.05) * 26.0
			if w.obs.overlaps(p, 0.45 + long * 0.45): s -= 4.0
			elif w.obs.near(p.x, p.z, 1.6 + long * 0.5): s -= 0.8
			for b in brush:
				var d := Vector2(b.x - p.x, b.y - p.z).length()
				if d < 2.6: s -= b.z * 0.8 * (1.4 - d / 2.6)
			if s > best_s: best_s = s; best = p
		if best_s > -0.9 - ring * 0.12: break                    # near enough to good
	return best

## Poses the hunter behind the animal and takes the picture. Returns an Image (or null if there is nowhere to stand).
static func photo(m, a) -> Image:
	var w = m.world
	# where the body lies now (straight from the skeleton: bone_pos() can still remember it standing)
	var bone := func(b: String) -> Vector3: return a.sk.global_transform * a.sk.get_bone_global_pose(a.bones[b]).origin
	var chest: Vector3 = bone.call("RigChest_013"); var rump: Vector3 = bone.call("RigPelvis_02"); var head: Vector3 = bone.call("RigHead_00")
	var c := (chest + rump) * 0.5
	c.y = w.height_at(c.x, c.z) if not a.floating else a.global_position.y
	var long := clampf(Vector2(head.x - rump.x, head.z - rump.z).length(), 0.3, 3.4)
	var brush: Array = w.brush_near(c, 32.0)
	# out of the water, the reeds or the rocks for the picture, and back afterwards (the hunter sees the last frame meanwhile)
	var was: Transform3D = a.global_transform; var still: CanvasLayer = null
	var to: Vector3 = _spot(w, c, long, brush)
	if to.distance_to(c) > 0.5:
		var shot := m.get_viewport().get_texture().get_image() as Image
		if shot != null and not shot.is_empty():
			still = CanvasLayer.new(); still.layer = -5; var tr := TextureRect.new(); tr.texture = ImageTexture.create_from_image(shot)
			tr.set_anchors_preset(Control.PRESET_FULL_RECT); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; still.add_child(tr); m.add_child(still)
		var n0: Vector3 = w.normal_at(c.x, c.z) if not a.floating else Vector3.UP
		var turn := Basis(Quaternion(n0, w.normal_at(to.x, to.z)))
		a.global_transform = Transform3D(turn * was.basis, to + turn * (was.origin - c))
		chest = bone.call("RigChest_013"); rump = bone.call("RigPelvis_02"); head = bone.call("RigHead_00"); c = to
	var f := Vector3(chest.x - rump.x, 0, chest.z - rump.z)
	f = f.normalized() if f.length() > 0.02 else Vector3(sin(a.heading), 0, cos(a.heading))
	# he kneels behind the neck of a big animal, where he can be seen, and behind the middle of a small one
	var big: bool = a.sp.base in AnimalManager.HOOFED or a.sp.base == "bear"
	var by: Vector3 = chest.lerp(head, 0.7 if a.sp.base == "bear" else (0.1 if a.antler_size > 0.0 and a.sp.base in ["elk", "moose"] else (0.3 if a.antler_size > 0.0 else 0.5))) if big else c; by.y = c.y
	var girth: float = a.body_r
	var back: float = 0.42 + girth * (0.75 if big else 1.1)
	var wide: float = long * 0.5 + 0.5 + (0.4 if a.antler_size > 0.0 and a.sp.base in ["elk", "moose"] else (0.15 if big else 0.0))
	var mid := (rump + head) * 0.5 + f * (0.12 if a.antler_size > 0.0 else 0.0); mid.y = c.y
	var far := clampf(wide / 0.577 * 1.24, 2.7, 6.2)
	var sun: Vector3 = w.sun_vector(); sun.y = 0.0
	var trees: Array = w.trees_near(mid)
	var best := {}; var best_s := -INF
	for k in 32:
		var d := Vector3(sin(k * TAU / 32.0), 0, cos(k * TAU / 32.0))       # from the animal to the camera
		var cam_p := mid + d * far; var low: float = maxf(w.height_at(cam_p.x, cam_p.z), w.WATER_LEVEL); cam_p.y = maxf(low + 0.6, c.y + 0.95 + girth * (0.9 if girth > 0.3 else 0.5))
		var man: Vector3 = by - d * back; man.y = w.ground_y(man.x, man.z)
		var face: Vector3 = man + Vector3(0, 1.0, 0)
		var s: float = (1.0 - absf(d.dot(f))) * 2.4 + d.dot(sun) * w.daylight * 0.9 - absf(low - c.y) * 0.9 - absf(man.y - c.y) * 1.2
		if w.obs.overlaps(man, 0.3): s -= 4.0
		for q in [face, by + Vector3(0, 0.25, 0), head + Vector3(0, 0.2, 0), rump + Vector3(0, 0.2, 0), face + (face - cam_p) * 0.25]:
			if w.obs.ray(cam_p, q, Obstacles.SHOT | Obstacles.SIGHT) >= 0.0: s -= 2.6
		if w.obs.near(cam_p.x, cam_p.z, 0.5): s -= 3.0
		for t in trees:                                             # low branches
			var q := Vector2(t[1].origin.x, t[1].origin.z); var arm: float = 1.3 + t[1].basis.get_scale().y * (1.0 if t[0] in [3, 4] else 0.6)
			if Geometry2D.get_closest_point_to_segment(q, Vector2(cam_p.x, cam_p.z), Vector2(mid.x, mid.z)).distance_to(q) < arm: s -= 1.1
		if w.terrain_blocks_sight(cam_p, face) or w.terrain_blocks_sight(cam_p, c + Vector3(0, 0.3, 0)): s -= 4.0
		var o2 := Vector2(cam_p.x, cam_p.z)
		for b in brush:                                             # nothing growing in front of the lens
			var q := Vector2(b.x, b.y)
			if q.distance_squared_to(o2) > far * far * 1.3: continue
			for e in [man, head, rump]:
				if Geometry2D.get_closest_point_to_segment(q, o2, Vector2(e.x, e.z)).distance_to(q) < 0.65: s -= b.z; break
		if s > best_s: best_s = s; best = {"cam": cam_p, "man": man, "d": d}
	# the hunter: the same figure friends see in a multiplayer hunt, on one knee, rifle across him, looking at the camera
	var rh := RemoteHunter.new(); rh.pname = ""; rh.world = w; m.add_child(rh)
	var item: String = Catalog.WEAPONS.get(a.get_meta("weapon", "rifle243"), Catalog.WEAPONS.rifle243).model
	var yaw := atan2(-best.d.x, -best.d.z)
	rh.receive(PackedFloat32Array([best.man.x, best.man.y, best.man.z, yaw - 0.3, 0.0, 1, 0, 0, 1, 1, 0, 1.05]))
	for i in 8: rh._process(0.1)
	rh.set_process(false)
	_kneel(rh, item, best.cam, a.body_r)
	for n in rh.find_children("*", "VisualInstance3D", true, false): n.layers = PHOTO_LAYER
	rh.tag.visible = false
	var vp := SubViewport.new(); vp.size = Vector2i(1280, 800); vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new(); cam.fov = 40.0; cam.near = 0.1; cam.far = 2600.0; cam.cull_mask = ALL & ~2 & ~CARD_LAYER
	vp.add_child(cam); m.add_child(vp)
	# turn and zoom until he, the legs and the antlers are all in the frame
	var rackh: float = {"elk": 1.0, "moose": 0.9}.get(a.sp.base, 0.4) if a.antler_size > 0.0 else 0.15
	var pts := [best.man + Vector3(0, 1.32, 0), best.man, head + Vector3(0, rackh, 0), head + f * rackh * 0.8 - Vector3(0, 0.1, 0), rump - f * girth - Vector3(0, 0.15, 0), rump + best.d * long * 0.32 - Vector3(0, 0.15, 0), chest + best.d * long * 0.32 - Vector3(0, 0.15, 0)]
	var aim: Vector3 = mid + Vector3(0, 0.5, 0); var half := Vector2.ONE
	for i in 4:
		var see := Transform3D(Basis.looking_at(aim - best.cam, Vector3.UP), best.cam); var lo := Vector2(INF, INF); var hi := -lo
		for q in pts:
			var v: Vector3 = see.affine_inverse() * q; var t := Vector2(v.x, v.y) / maxf(-v.z, 0.3); lo = lo.min(t); hi = hi.max(t)
		var turn := (lo + hi) * 0.5; half = (hi - lo) * 0.5; aim = see * (Vector3(turn.x, turn.y, -1.0) * (aim - best.cam).length())
	cam.fov = clampf(rad_to_deg(2.0 * atan(maxf(half.y * 1.12, half.x / 1.6 * 1.1))), 32.0, 72.0)
	cam.look_at_from_position(best.cam, aim, Vector3.UP)
	var bulb: SpotLight3D = null
	var dark: float = clampf(1.0 - w.daylight / 0.35, 0.0, 1.0) * (1.0 - w.daylight)                   # after dark: a flash
	if dark < 0.2:                                                                                     # in the shade: a little of it
		var up: Vector3 = w.sun_vector(); var in_sun := 0; var look: Vector3 = best.man + Vector3(0, 1.0, 0)
		for q in [look, c + Vector3(0, 0.6, 0), head + Vector3(0, 0.4, 0)]:
			if up.y > 0.05 and w.obs.ray(q, q + up * 70.0, Obstacles.SIGHT) < 0.0 and not w.terrain_blocks_sight(q, q + up * 300.0): in_sun += 1
		dark = maxf(dark, 0.15 * (3 - in_sun))
	if dark > 0.0:
		bulb = SpotLight3D.new(); bulb.spot_range = 16.0; bulb.spot_angle = 38.0; bulb.shadow_enabled = true
		bulb.light_energy = 5.0 * dark * clampf(pow(far / 4.4, 2.0), 0.3, 1.5) * (1.0 - 0.35 * w.weather.cover)
		m.add_child(bulb); bulb.global_transform = cam.global_transform.translated_local(Vector3(0.12, 0.2, 0.0))
	w.grass.press(c + best.d * far * 0.42, far * 1.0, true); w.grass.posing = true          # he treads the grass down in front of the camera
	for i in 6: await RenderingServer.frame_post_draw            # fog and shadows settle over a few frames
	if is_instance_valid(w): w.grass.posing = false
	var img: Image = null
	if is_instance_valid(vp): img = vp.get_texture().get_image(); vp.queue_free()
	if is_instance_valid(rh): rh.queue_free()
	if bulb != null: bulb.queue_free()
	if is_instance_valid(a) and to.distance_to(c) < 0.01 and a.is_inside_tree(): a.global_transform = was
	if is_instance_valid(still): still.queue_free()
	return img

## One knee down, the gun stood upright in his right hand with its butt on the ground, the left hand resting on the
## animal, looking into the camera.
static func _kneel(rh: RemoteHunter, item: String, cam: Vector3, girth: float) -> void:
	var fwd := Vector3(-sin(rh.yaw), 0, -cos(rh.yaw)); var right := Vector3(cos(rh.yaw), 0, -sin(rh.yaw)); var o := rh.global_position
	var b: Dictionary = rh._bone
	# back straight, face to the camera
	var lean := (rh._world(b.Neck) - rh._world(b.Hips)).normalized()
	var over := lean.signed_angle_to(Vector3.UP, right)
	for s in ["Spine", "Spine1", "Spine2"]: rh._turn_bone(b[s], right, (over - 0.12) * 0.3)
	for s in ["Neck", "Head"]:            # (the head bone's own +Z is the way the face points)
		var face: Vector3 = (rh.skel.global_transform.basis * rh.skel.get_bone_global_pose(b.Head).basis.z).normalized()
		var to: Vector3 = (cam - Vector3(0, 0.05, 0) - rh._world(b.Head)).normalized()
		rh._swing(b[s], face, face.slerp(to, 0.4 if s == "Neck" else 0.92))
	# the gun, bow or handgun
	var hand: Vector3 = o + right * 0.4 + fwd * 0.34 + Vector3.UP * 0.74
	var m := rh._model_for(item)
	if m != null:
		m.visible = true
		if item in RemoteHunter.LONG_GUNS or item in ["compound", "recurve"]:
			var bow: bool = item in ["compound", "recurve"]
			var barrel := (Vector3.UP - fwd * 0.05 + right * 0.1).normalized() if not bow else fwd
			var z := -barrel; var x := (-fwd if not bow else Vector3.UP).cross(z).normalized()
			m.global_transform = Transform3D(Basis(x, z.cross(x), z), (hand - barrel * 0.34) if not bow else hand)
		else: m.global_transform = Transform3D(Basis.looking_at((fwd - Vector3.UP * 0.5 + right * 0.2).normalized(), Vector3.UP), hand - Vector3.UP * 0.12)
	rh._reach(b.RightArm, b.RightForeArm, b.RightHand, hand - fwd * 0.075 - Vector3.UP * 0.02, Vector3.DOWN + right * 0.6)
	rh._orient_hand(b.RightHand, b.RightHandMiddle1, b.RightHandIndex1, b.RightHandPinky1, (fwd * 0.8 - right * 0.45).normalized(), Vector3.UP)
	var rest: Vector3 = o + fwd * 0.42 - right * 0.24 + Vector3.UP * (0.12 + girth * 1.3)
	rh._reach(b.LeftArm, b.LeftForeArm, b.LeftHand, rest, Vector3.DOWN * 0.4 - right - fwd * 0.3)
	rh._orient_hand(b.LeftHand, b.LeftHandMiddle1, b.LeftHandIndex1, b.LeftHandPinky1, (fwd - Vector3.UP * 0.35).normalized(), right)

# ------------------------------------------------------------ on screen
## The animal's picture tinted like an x-ray, organs and the shot drawn over it.
class CardView extends Control:
	var cards := []
	var at := 0
	var _pic: TextureRect
	var _over: Control
	const TINT := {"Heart": Color(1.0, 0.2, 0.2), "Lungs": Color(1.0, 0.56, 0.62), "Liver": Color(0.72, 0.3, 0.22), "Stomach": Color(0.75, 0.72, 0.3),
		"Neck": Color(0.95, 0.75, 0.6), "Spine": Color(0.95, 0.95, 0.85), "Brain": Color(0.95, 0.85, 0.95), "Head": Color(0.95, 0.85, 0.95)}
	func _ready() -> void:
		clip_contents = true
		_pic = TextureRect.new(); _pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _pic.stretch_mode = TextureRect.STRETCH_SCALE
		var sm := ShaderMaterial.new(); var sh := Shader.new()
		sh.code = "shader_type canvas_item; void fragment() { vec4 t = texture(TEXTURE, UV); float l = dot(t.rgb, vec3(0.3, 0.6, 0.1)); float e = clamp((t.a - texture(TEXTURE, UV + vec2(0.004, 0.0)).a) + (t.a - texture(TEXTURE, UV - vec2(0.004, 0.0)).a) + (t.a - texture(TEXTURE, UV + vec2(0.0, 0.006)).a) + (t.a - texture(TEXTURE, UV - vec2(0.0, 0.006)).a), 0.0, 1.0); COLOR = vec4(mix(vec3(0.07, 0.15, 0.19), vec3(0.5, 0.74, 0.82), pow(l, 0.7)) + e * vec3(0.35, 0.5, 0.55), t.a); }"
		sm.shader = sh; _pic.material = sm; add_child(_pic)
		_over = Control.new(); _over.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_over); _over.draw.connect(_draw_shot)
	func show_cards(list: Array) -> void:
		cards = list; at = 0; _refresh()
	func next() -> void:
		at = (at + 1) % maxi(1, cards.size()); _refresh()
	func _refresh() -> void:
		if cards.is_empty(): return
		var c: Dictionary = cards[at]
		var h := minf(size.y - 34.0, size.x / c.aspect); var r := Rect2((size.x - h * c.aspect) * 0.5, 4, h * c.aspect, h)
		_pic.position = r.position; _pic.size = r.size; _over.position = r.position; _over.size = r.size
		_pic.texture = c.tex; _over.queue_redraw(); queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.055)); draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12), false, 1.0)
		if cards.is_empty(): return
		var font := get_theme_default_font()
		draw_string(font, Vector2(10, 20), "SHOT PLACEMENT" + ("  ·  shot %d of %d" % [at + 1, cards.size()] if cards.size() > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HUD.ACCENT)
		draw_string(font, Vector2(10, size.y - 11), Trophy.card_text(cards[at]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 14, Color(0.9, 0.93, 0.9))
	func _draw_shot() -> void:
		if cards.is_empty(): return
		var c: Dictionary = cards[at]; var sz := _over.size; var font := get_theme_default_font()
		for hit in [false, true]:                                 # what was hit goes on top
			for o in c.organs:
				if o.hit != hit: continue
				var a: Vector2 = o.a * sz; var b: Vector2 = o.b * sz; var r: float = o.r * sz.y
				var col: Color = TINT.get(o.name, Color.WHITE); col.a = 0.75 if hit else 0.24
				if a.distance_to(b) > 2.0: _over.draw_line(a, b, col, r * (0.9 if o.name == "Spine" else 1.7), true)
				else: _over.draw_circle(a, r, col, true, -1.0, true)
				if hit and a.distance_to(b) <= 2.0: _over.draw_arc(a, r, 0, TAU, 40, Color(1, 1, 1, 0.8), 1.2, true)
		var e: Vector2 = c.entry * sz; var x: Vector2 = c.end * sz
		_over.draw_dashed_line(c.from * sz, e, Color(1.0, 0.85, 0.3, 0.75), 2.0, 6.0)
		_over.draw_line(e, x, Color(1.0, 0.85, 0.3), 3.0, true)
		_over.draw_circle(x, 3.5, Color(1.0, 0.85, 0.3) if c.out else Color(0.9, 0.9, 0.9))
		_over.draw_circle(e, 6.0, Color.BLACK); _over.draw_circle(e, 4.4, Color(1.0, 0.25, 0.15))
		_over.draw_string_outline(font, e + Vector2(10, -8), "in", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8)); _over.draw_string(font, e + Vector2(10, -8), "in", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		if x.distance_to(e) > 26.0:
			var word := "out" if c.out else "stopped"
			_over.draw_string_outline(font, x + Vector2(8, 16), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8)); _over.draw_string(font, x + Vector2(8, 16), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and _pic != null: _refresh()
