extends SceneTree
func _init() -> void:
	var doe: Node3D = load("res://assets/sketchfab/doe.glb").instantiate()
	var ap: AnimationPlayer = doe.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ["Walk", "Run"]:
		var a := ap.get_animation(n)
		var bones := {}
		for t in a.get_track_count():
			var p := str(a.track_get_path(t))
			var key := p.get_slice(":", 1) if p.contains(":") else ("NODE " + p)
			bones[key] = bones.get(key, []) + [a.track_get_type(t)]
		print(n, " tracks=", a.get_track_count(), " targets=", bones.size())
		for k in bones:
			if k.begins_with("NODE") or k in ["RigRoot_01", "RigPelvis_02", "_rootJoint"]:
				print("   ", k, " types=", bones[k])
		for t in a.get_track_count():
			var p := str(a.track_get_path(t))
			if p.ends_with(":RigPelvis_02") and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				print("   pelvis rot k0=", a.track_get_key_value(t, 0))
			if p.ends_with(":RigRoot_01") and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				print("   root rot k0=", a.track_get_key_value(t, 0))
	quit()
