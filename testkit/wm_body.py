import bpy, sys, mathutils
for p in sys.argv[sys.argv.index("--") + 1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=p); arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    for t in arm.animation_data.nla_tracks: t.mute = True
    arm.animation_data.action = [x for x in bpy.data.actions if x.name.startswith("Stand_Breathing_01")][-1]; bpy.context.scene.frame_set(5); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    pos = {b.name: arm.matrix_world @ b.head for b in arm.pose.bones}; g = lambda s: next(v for k, v in pos.items() if k.startswith(s)); c, sp, pe, hd, nk = g("RigChest"), g("RigSpine1"), g("RigPelvis"), g("RigHead"), g("RigNeck1")
    V = []
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith(("Horn", "Chifre", "Ico")): e = o.evaluated_get(dg); m = e.to_mesh(); V += [e.matrix_world @ v.co for v in m.vertices]
    def sect(y): 
        q = [v for v in V if abs(v.y - y) < 0.07 and abs(v.x - c.x) < 0.14]; return (round(min(v.z for v in q), 2), round(max(v.z for v in q), 2)) if q else None
    print("BODY", p.split("/")[-1], "chest %.2f,%.2f spine %.2f,%.2f pelvis %.2f,%.2f head %.2f,%.2f neck %.2f,%.2f" % (c.y, c.z, sp.y, sp.z, pe.y, pe.z, hd.y, hd.z, nk.y, nk.z), "sections (from chest back)", [sect(c.y + d) for d in (-0.2, -0.1, 0.0, 0.1, 0.2, 0.3, 0.4, 0.5)])
