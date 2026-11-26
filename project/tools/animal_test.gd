extends Node3D
## Renders the doe (walking) next to the buck demo so orientation, scale and antlers can be checked.

func _ready() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.6, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.shadow_enabled = true; add_child(sun)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); ground.mesh = pm; add_child(ground)
	# 1 m grid markers
	for i in range(-3, 4):
		var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.02, 0.02 + (0.5 if i == 0 else 0.0), 0.02); m.mesh = bm
		m.position = Vector3(i, 0.01, 1.5); add_child(m)
	var pole := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(0.03, 2.0, 0.03); pole.mesh = cm; pole.position = Vector3(0, 1.0, 1.5); add_child(pole)

	var holder := Node3D.new(); holder.position = Vector3(-1.5, 0, 0); add_child(holder)
	var doe: Node3D = load("res://assets/sketchfab/doe.glb").instantiate(); holder.add_child(doe)
	doe.rotation_degrees = Vector3(180, 0, 0)
	doe.position = Vector3(0, 0, -0.84)
	holder.rotation_degrees.y = 90   # side view
	var ap: AnimationPlayer = doe.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play("Walk")
	var buck: Node3D = load("res://assets/sketchfab/buck_demo.glb").instantiate(); add_child(buck)
	buck.position = Vector3(1.5, 0, 0)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.2, 6); cam.fov = 50; add_child(cam); cam.current = true
	var sk0: Skeleton3D = doe.find_children("*", "Skeleton3D", true, false)[0]
	var rb := sk0.find_bone("RigRoot_01")
	for k in 8:
		for f in 8: await get_tree().process_frame
		print("t=%.2f root=%s" % [ap.current_animation_position, str((sk0.global_transform * sk0.get_bone_global_pose(rb)).origin)])
	var sk: Skeleton3D = doe.find_children("*", "Skeleton3D", true, false)[0]
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if n in ["RigRoot_01", "RigPelvis_02", "RigChest_013", "RigHead_00", "RigLFLegAnkle_018", "RigLBLegAnkle_06", "RigNeck1_019", "RigSpine1_011"]:
			print("doe bone %-18s %s" % [n, str((sk.global_transform * sk.get_bone_global_pose(b)).origin)])
	var bsk: Skeleton3D = buck.find_children("*", "Skeleton3D", true, false)[0]
	var hb := bsk.find_bone("Head_08")
	print("buck head ", (bsk.global_transform * bsk.get_bone_global_pose(hb)))
	for mi in buck.find_children("Deer_Antler*", "MeshInstance3D", true, false):
		print("antler ", mi.name, " global ", mi.global_transform, " parent ", mi.get_parent().name)
	# debug organ spheres from bones
	var P := func(n) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n))).origin
	var up := Vector3.UP
	var fwd: Vector3 = (P.call("RigChest_013") - P.call("RigPelvis_02")).normalized()
	var zones := {
		"brain": [P.call("RigHead_00") + up * 0.03, 0.06, Color.RED],
		"heart": [P.call("RigChest_013") - up * 0.42 + fwd * 0.05, 0.08, Color.MAGENTA],
		"lungs": [P.call("RigChest_013") - up * 0.28 - fwd * 0.08, 0.16, Color.ORANGE],
		"liver": [P.call("RigSpine1_011").lerp(P.call("RigChest_013"), 0.4) - up * 0.33, 0.1, Color.BROWN],
		"spine": [P.call("RigSpine1_011") + up * 0.02, 0.05, Color.YELLOW],
	}
	for k in zones:
		var z = zones[k]
		var s := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = z[1]; sm.height = z[1] * 2; s.mesh = sm
		var mat := StandardMaterial3D.new(); mat.albedo_color = z[2]; mat.no_depth_test = true; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color.a = 0.6
		s.material_override = mat; add_child(s); s.global_position = z[0]
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://animal_test.png")
	print("anims: ", ap.get_animation_list().size())
	get_tree().quit()
