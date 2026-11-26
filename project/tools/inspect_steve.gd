extends SceneTree
## Prints the imported multiplayer hunter's structure and measurements used by remote_hunter.gd:
##   godot --headless --path project -s tools/inspect_steve.gd

func _init() -> void:
	var s: Node3D = load("res://assets/characters/steve/hunter.glb").instantiate()
	root.add_child(s)
	_walk(s, 0)
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var xf := sk.global_transform
	for b in ["mixamorig_Hips", "mixamorig_Head", "mixamorig_HeadTop_End", "mixamorig_RightHand", "mixamorig_LeftHand", "mixamorig_LeftToeBase"]:
		print(b, " rest world ", xf * sk.get_bone_global_rest(sk.find_bone(b)).origin)
	# per clip: hands apart (long-gun grip), foot fore-aft range -> rough ground speed
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lf := sk.find_bone("mixamorig_LeftFoot"); var rh := sk.find_bone("mixamorig_RightHand"); var lh := sk.find_bone("mixamorig_LeftHand")
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		ap.play(n); ap.seek(0.0, true)
		var zmin := 1e9; var zmax := -1e9; var hd := 0.0; var steps := 40
		for i in steps:
			ap.seek(a.length * i / steps, true)
			var f := xf * sk.get_bone_global_pose(lf).origin
			zmin = minf(zmin, f.z); zmax = maxf(zmax, f.z)
			hd += (xf * sk.get_bone_global_pose(rh).origin).distance_to(xf * sk.get_bone_global_pose(lh).origin) / steps
		print("clip %-18s len %.2f foot z range %.3f  ~speed walk %.2f run %.2f  hands apart %.2f" % [n, a.length, zmax - zmin, (zmax - zmin) / (0.6 * a.length), (zmax - zmin) / (0.38 * a.length), hd])
	var r: Node3D = load("res://assets/polyhaven/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62_2k.gltf").instantiate()
	print("rifle aabb ", _aabb(r))
	for k in ["shotgun", "revolver", "compound", "recurve"]:
		print(k, " aabb ", _aabb(ViewModels.build(k)))
	print("binoculars aabb ", _aabb(ViewModels.build_binoculars()))
	quit()

func _aabb(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D(); var p: Node = mi
		while p != n and p != null:
			t = (p as Node3D).transform * t; p = p.get_parent()
		var b := t * mi.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

func _walk(n: Node, d: int) -> void:
	var extra := ""
	if n is MeshInstance3D: extra = " surfaces %d" % n.mesh.get_surface_count()
	if n is Node3D: extra += " pos %s rot %s scale %s" % [n.position, n.rotation_degrees, n.scale]
	print("  ".repeat(d), n.name, " (", n.get_class(), ")", extra)
	for c in n.get_children(): _walk(c, d + 1)
