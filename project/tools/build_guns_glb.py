# Hunter Sim - prepares the Sketchfab gun models added in v0.10 (see CREDITS.md) for the game.
# Run:  blender -b --python project/tools/build_guns_glb.py
#
# For each model: keeps only the gun's own parts, turns it so the muzzle points forward (Godot -Z) with the top up,
# scales it to the real gun's length, puts the origin on the trigger (the grip hand), cuts textures to 2K, and
# writes assets/sketchfab/<name>.glb. Prints the sight height above the grip for viewmodels.gd.
import bpy, os, glob
import numpy as np
from mathutils import Vector, Matrix

SRC = r"E:\Claude\hunter-godot\downloads\sketchfab_v010"
OUT = r"E:\Claude\hunter-godot\project\assets\sketchfab"
TEX = 2048

# drop: name fragments of parts to delete; front/up: the model's own axes; length: real overall length (m);
# grip: name fragment of the trigger part (or an explicit point in the model's units); sight: parts on the sight line
GUNS = {
    "ar15": {"file": "ar-15_style_rifle.glb", "drop": ["gps", "belt", "bullets"], "front": (0, 1, 0), "up": (0, 0, 1),
             "length": 0.86, "grip": "trigger", "sight": ["optic"]},
    "r700": {"file": "remington_model_700_bdl.glb", "drop": [], "front": (0, 1, 0), "up": (0, 0, 1), "barrel_tail": 0.3,
             "length": 1.08, "grip": None, "sight": ["Object_5"]},
    "lever": {"file": "marlin_30-30_lever_action_rifle.glb", "drop": ["supra"], "front": (1, 0, 0), "up": (0, 0, 1), "axis_part": "barrel_low",
              "length": 0.96, "grip": "trigger", "sight": ["scope_low"]},
    "muzzle": {"file": "plains_precussion_rifle.glb", "keep": ["PlainsRifle_Frame", "PlainsRifle_Hammer", "PlainsRifle_BackTrigger",
               "PlainsRifle_FrontTrigger", "PlainsRifle_RammindRod", "Cap_PlainsRifle"], "front": None, "up": None,
               "length": 1.2, "grip": "PlainsRifle_BackTrigger", "sight": None, "barrel_tail": 0.35},
    "xbow": {"file": "low-poly_compound_crossbow.glb", "drop": [], "front": (1, 0, 0), "up": (0, 0, 1),
             "length": 0.92, "grip": "Material.006", "sight": ["Material.018", "Material.020", "Material.021"]},
}

def world_verts(objs):
    pts = []
    for o in objs:
        m = o.matrix_world
        pts += [m @ v.co for v in o.data.vertices]
    return np.array([p[:] for p in pts])

for key, g in GUNS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, g["file"]))
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    for o in list(meshes):
        kill = o.name == "Icosphere" or any(d in o.name for d in g.get("drop", []))
        if "keep" in g: kill = kill or not any(k in o.name for k in g["keep"])
        if kill:
            bpy.data.objects.remove(o, do_unlink=True); meshes.remove(o)
    pts = world_verts(meshes)
    centre = pts.mean(axis=0)
    def part_centre(frag):
        ps = world_verts([o for o in meshes if frag in o.name])
        return (ps.min(axis=0) + ps.max(axis=0)) / 2
    if g["front"] is None:
        # lying at an angle in the file: the long axis by PCA; top is the side the hammer is on
        u, s, vt = np.linalg.svd(pts - centre, full_matrices=False)
        front = vt[0]; up = vt[1]
        trig = part_centre(g["grip"])
        if (trig - centre) @ front > 0: front = -front                  # the trigger is behind the middle
        ham = part_centre("PlainsRifle_Hammer")
        if (ham - trig) @ up < 0: up = -up                              # the hammer is above the trigger
    else:
        front = np.array(g["front"], float); up = np.array(g["up"], float)
        if g.get("axis_part"):
            # the gun is tilted in the file: take the bore line from the barrel itself
            bp = world_verts([o for o in meshes if g["axis_part"] in o.name])
            u, s, vt = np.linalg.svd(bp - bp.mean(axis=0), full_matrices=False)
            f = vt[0] if vt[0] @ front > 0 else -vt[0]
            front = f
    if g.get("barrel_tail"):
        # the bore line from the front part of the gun, which is only barrel
        a = (pts - centre) @ front
        bp = pts[a > a.max() - g["barrel_tail"] * (a.max() - a.min())]
        u, s, vt = np.linalg.svd(bp - bp.mean(axis=0), full_matrices=False)
        front = vt[0] if vt[0] @ front > 0 else -vt[0]
    up = up - front * (up @ front); up = up / np.linalg.norm(up)
    side = np.cross(front, up)
    # rows of R map the model's axes onto Blender's: side -> X, front -> +Y (glTF/Godot -Z), up -> +Z
    R = np.array([side, front, up])
    along = (pts - centre) @ front
    scale = g["length"] / (along.max() - along.min())
    if g["grip"] is None:
        # no trigger part: the trigger sits about 40% of the length forward of the butt
        grip = centre + front * (along.min() + 0.40 * (along.max() - along.min()))
        lo_up = ((pts - centre) @ up).min(); grip = grip + up * 0.0
    else:
        grip = part_centre(g["grip"])
    M = Matrix(((*(R[0] * scale), 0), (*(R[1] * scale), 0), (*(R[2] * scale), 0), (0, 0, 0, 1)))
    M = Matrix.Translation(-(M @ Vector(grip))) @ M
    for o in meshes:
        if o.parent is None or o.parent.type != 'MESH':
            pass
    roots = [o for o in bpy.data.objects if o.parent is None]
    for o in roots: o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()
    pts2 = world_verts(meshes)
    sight_h = None
    if g["sight"]:
        sp = world_verts([o for o in meshes if any(f in o.name for f in g["sight"])])
        sight_h = (sp[:, 2].min() + sp[:, 2].max()) / 2
    # side view for checking (scratch render, not part of the game)
    cam_d = bpy.data.cameras.new("c"); cam_d.type = 'ORTHO'; cam_d.ortho_scale = 1.35
    cam = bpy.data.objects.new("c", cam_d); bpy.context.scene.collection.objects.link(cam)
    cam.location = (3, 0.2, 0.0); cam.rotation_euler = (1.5708, 0, 1.5708)
    sc = bpy.context.scene; sc.camera = cam; sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.color_type = 'TEXTURE'; sc.render.resolution_x = 900; sc.render.resolution_y = 500
    sc.render.filepath = os.path.join(os.environ.get("TMP", "."), "gun_%s.png" % key); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    for img in bpy.data.images:
        if img.size[0] > TEX: img.scale(TEX, TEX * img.size[1] // img.size[0])
    out = os.path.join(OUT, key + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='WEBP', export_yup=True, export_apply=True)
    print("GUN %s scale %.4f  y %.3f..%.3f  z %.3f..%.3f  sight_h %s  -> %d KB" % (key, scale, pts2[:, 1].min(), pts2[:, 1].max(),
          pts2[:, 2].min(), pts2[:, 2].max(), None if sight_h is None else round(sight_h, 4), os.path.getsize(out) // 1024))
