# 0.21 second round: photos (dry open spot, clear view, hunter at the neck), scope warning, sliding carcasses
import re,json
P='project/scripts/'
def sub(f,a,b,n=1):
    s=open(P+f,encoding='utf-8').read()
    assert s.count(a)>=1,(f,a[:70],s.count(a))
    s=s.replace(a,b,n); open(P+f,'w',encoding='utf-8',newline='\n').write(s)
# ---------------------------------------------------------------- world: brush that hides things but isn't solid
sub('world.gd','''	_index_trees(lists)
	var total := 0''','''	_index_trees(lists)
	for id in BRUSH: _brush[id] = lists.get(id, [])
	var total := 0''')
sub('world.gd','''## Every tree of trunk size, by 12 m square''','''## Plants you walk through but can't see through: [kind -> how much it hides].
const BRUSH := {5: 1.5, 8: 0.35, 9: 0.35, 10: 1.2, 19: 0.4, 22: 1.0, 23: 1.4}
var _brush := {}
## Those within r of a spot: Vector3(x, z, how much it hides) each.
func brush_near(p: Vector3, r: float) -> Array:
	var out := []; var rr := r * r
	for id in _brush:
		for xf: Transform3D in _brush[id]:
			var dx := xf.origin.x - p.x
			if absf(dx) > r: continue
			var dz := xf.origin.z - p.z
			if dx * dx + dz * dz < rr: out.append(Vector3(xf.origin.x, xf.origin.z, BRUSH[id]))
	return out

## Every tree of trunk size, by 12 m square''')
# ---------------------------------------------------------------- trophy photo
s=open(P+'trophy.gd',encoding='utf-8').read()
i=s.index('## Poses the hunter behind the animal and takes the picture.'); j=s.index('	# the hunter: the same figure friends see')
new='''## Where the picture is taken: dry, fairly level ground out of the reeds and brush, as near as can be to where it fell.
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
	var by: Vector3 = chest.lerp(head, 0.5 if a.sp.base != "bear" else 0.25) if big else c; by.y = c.y
	var girth: float = a.body_r
	var back: float = 0.42 + girth * (0.75 if big else 1.1)
	var wide: float = long * 0.5 + 0.5 + (0.4 if a.antler_size > 0.0 and a.sp.base in ["elk", "moose"] else (0.15 if big else 0.0))
	var mid := (rump + head) * 0.5 + f * (0.12 if a.antler_size > 0.0 else 0.0); mid.y = c.y
	var far := clampf(wide / 0.577 * 1.08, 2.5, 5.6)
	var sun: Vector3 = w.sun_vector(); sun.y = 0.0
	var best := {}; var best_s := -INF
	for k in 32:
		var d := Vector3(sin(k * TAU / 32.0), 0, cos(k * TAU / 32.0))       # from the animal to the camera
		var cam_p := mid + d * far; var low: float = maxf(w.height_at(cam_p.x, cam_p.z), w.WATER_LEVEL); cam_p.y = maxf(low + 0.6, c.y + 0.95 + girth * 0.5)
		var man: Vector3 = by - d * back; man.y = w.ground_y(man.x, man.z)
		var face: Vector3 = man + Vector3(0, 1.0, 0)
		var s: float = (1.0 - absf(d.dot(f))) * 2.4 + d.dot(sun) * w.daylight * 0.9 - absf(low - c.y) * 0.9 - absf(man.y - c.y) * 1.2
		if w.obs.overlaps(man, 0.3): s -= 4.0
		for q in [face, by + Vector3(0, 0.25, 0), head + Vector3(0, 0.2, 0), rump + Vector3(0, 0.2, 0), face + (face - cam_p) * 0.25]:
			if w.obs.ray(cam_p, q, Obstacles.SHOT | Obstacles.SIGHT) >= 0.0: s -= 2.6
		if w.obs.near(cam_p.x, cam_p.z, 0.5): s -= 3.0
		if w.terrain_blocks_sight(cam_p, face) or w.terrain_blocks_sight(cam_p, c + Vector3(0, 0.3, 0)): s -= 4.0
		var o2 := Vector2(cam_p.x, cam_p.z)
		for b in brush:                                             # nothing growing in front of the lens
			var q := Vector2(b.x, b.y)
			if q.distance_squared_to(o2) > far * far * 1.3: continue
			for e in [man, head, rump]:
				if Geometry2D.get_closest_point_to_segment(q, o2, Vector2(e.x, e.z)).distance_to(q) < 0.65: s -= b.z; break
		if s > best_s: best_s = s; best = {"cam": cam_p, "man": man, "d": d}
'''
s=s[:i]+new+s[j:]
def r(a,b):
    global s
    assert a in s,a[:60]; s=s.replace(a,b,1)
r('''	var aim: Vector3 = c.lerp(best.man, 0.4) + f * long * 0.14; aim.y = (c.y + best.man.y) * 0.5 + 0.62''','''	var aim: Vector3 = mid; aim.y = (c.y + best.man.y) * 0.5 + 0.6''')
r('bulb.light_energy = 5.0 * (1.0 - w.daylight)','bulb.light_energy = 5.0 * (1.0 - w.daylight) * clampf(pow(far / 4.4, 2.0), 0.3, 1.3) * (1.0 - 0.35 * w.weather.cover)')
r('''	if bulb != null: bulb.queue_free()
	return img''','''	if bulb != null: bulb.queue_free()
	if is_instance_valid(a) and to.distance_to(c) < 0.01 and a.is_inside_tree(): a.global_transform = was
	if is_instance_valid(still): still.queue_free()
	return img''')
r('''	w.grass.press(c + best.d * far * 0.42, far * 0.95, true)''','''	w.grass.press(c + best.d * far * 0.42, far * 1.0, true)''')
open(P+'trophy.gd','w',encoding='utf-8',newline='\n').write(s)
