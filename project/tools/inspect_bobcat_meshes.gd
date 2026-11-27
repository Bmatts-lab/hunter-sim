extends SceneTree
## Bobcat model: how far each foot slides back while planted in each clip (gives the clip's ground speed).
func _initialize() -> void:
	await process_frame
	var s: Node3D = load("res://assets/sketchfab/bobcat.glb").instantiate()
	root.add_child(s)
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	for clip in ["metarig|walk", "metarig|run", "metarig|idle", "metarig|idle_001", "metarig|eating"]:
		var len := ap.get_animation(clip).length
		ap.play(clip)
		for bn in ["f_toe.L_016", "r_toe.L_026"]:
			var b := sk.find_bone(bn)
			var pts := []
			for k in 40:
				ap.seek(len * k / 40.0, true); await process_frame
				pts.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
			var ymin := 1e9
			for p in pts: ymin = minf(ymin, p.y)
			var xs := []
			for p in pts: if p.y < ymin + 0.03: xs.append(p.x)
			var lo := 1e9; var hi := -1e9; var y_lo := 1e9; var y_hi := -1e9
			for p in pts: lo = minf(lo, p.x); hi = maxf(hi, p.x)
			var plo := 1e9; var phi := -1e9
			for x in xs: plo = minf(plo, x); phi = maxf(phi, x)
			print(clip, " ", bn, " len ", snappedf(len, 0.01), " x range ", snappedf(hi - lo, 0.01), " planted frames ", xs.size(), "/40 planted slide ", snappedf(phi - plo, 0.01), " -> ", snappedf((phi - plo) / (len * xs.size() / 40.0), 0.01) if xs.size() > 1 else 0.0, " m/s  foot min y ", snappedf(ymin, 0.01))
	quit()
