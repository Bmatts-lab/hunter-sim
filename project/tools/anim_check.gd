extends Node3D
## For each clip the AI uses: is the flipped doe upright? prints head / pelvis / hoof heights.

func _ready() -> void:
	var holder := Node3D.new(); add_child(holder)
	var doe: Node3D = load("res://assets/sketchfab/doe.glb").instantiate(); holder.add_child(doe)
	var ap: AnimationPlayer = doe.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = doe.find_children("*", "Skeleton3D", true, false)[0]
	print("speeds ", AnimalManager.normalize_doe_anims(ap, sk.global_transform.basis.get_scale().x))
	print("ap root_node=", ap.root_node, " ap parent=", ap.get_parent().name)
	var a0 := ap.get_animation("Run")
	for t in mini(a0.get_track_count(), 6):
		print("  track ", t, " ", a0.track_get_path(t), " type=", a0.track_get_type(t))
	for n in ["Stand_Eating_01", "Stand_Breathing_01", "Stand_Idle_02", "Walk", "Trot", "Run", "Sprint", "Death_Stand_R01", "Lying_Breathing_01"]:
		ap.play(n); ap.seek(0.3, true)
		await get_tree().process_frame; await get_tree().process_frame
		var P := func(b: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin
		print("%-20s head=%s pelvis=%s chest=%s hoof=%s  doe.rot=%s" % [n, str(P.call("RigHead_00")), str(P.call("RigPelvis_02")), str(P.call("RigChest_013")), str(P.call("RigLFLegAnkle_018")), str(doe.rotation_degrees)])
	get_tree().quit()
