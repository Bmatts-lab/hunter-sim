import bpy, sys, math, mathutils
a = sys.argv[sys.argv.index("--") + 1:]; out = a[0]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
sc.render.resolution_x = 900; sc.render.resolution_y = 700
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
s = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); s.data.energy = 3; s.rotation_euler = (0.8, 0.2, 0.6); sc.collection.objects.link(s)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"
for p in a[1:]:
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p); new = [o for o in bpy.data.objects if o not in before]
    arm = [o for o in new if o.type == "ARMATURE"][0]
    act = [x for x in bpy.data.actions if x.name.startswith("Stand_Breathing_01")]
    if arm.animation_data:
        for t in arm.animation_data.nla_tracks: t.mute = True
        if act: arm.animation_data.action = act[-1]
    sc.frame_set(5); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    lo = mathutils.Vector((1e9,) * 3); hi = -lo
    for o in new:
        if o.type != "MESH" or o.name.startswith("Ico"): continue
        e = o.evaluated_get(dg); m = e.to_mesh(); l2 = mathutils.Vector((1e9,) * 3); h2 = -l2
        for v in m.vertices:
            q = e.matrix_world @ v.co
            for i in range(3): lo[i] = min(lo[i], q[i]); hi[i] = max(hi[i], q[i]); l2[i] = min(l2[i], q[i]); h2[i] = max(h2[i], q[i])
        print("MESH", o.name, [round(x, 2) for x in l2], [round(x, 2) for x in h2])
    c = (lo + hi) / 2; size = (hi - lo).length; name = p.replace("\\", "/").split("/")[-1].split("_")[0].split(".")[0]
    print("BOX", name, [round(x, 2) for x in lo], [round(x, 2) for x in hi])
    cam.data.ortho_scale = max(hi - lo) * 1.15
    for vname, d in [("side", (1, -0.15, 0.1)), ("front", (0.6, -1, 0.25))]:
        d = mathutils.Vector(d).normalized(); cam.location = c + d * size * 3; cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); cam.data.clip_end = 1e5
        sc.render.filepath = "%s/%s_%s.png" % (out, name, vname); bpy.ops.render.render(write_still=True)
    for o in new: bpy.data.objects.remove(o)
    for x in list(bpy.data.actions): bpy.data.actions.remove(x)
