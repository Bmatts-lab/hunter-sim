# Hunter Sim - builds the multiplayer hunter (assets/characters/steve/hunter.glb) from the Mixamo downloads.
# Run:  blender -b --python project/tools/build_hunter_glb.py
#
# - Steve (Mixamo character, olive field clothes and boots) without his army helmet and chin straps
# - a blaze-orange cap (modelled here) and a blaze-orange vest (a shell made from the jacket) skinned to the rig
# - textures cut from 4K to 2K, roughness made from the glossiness maps, WebP inside the GLB
# - every animation clip from downloads/mixamo/*.fbx as its own glTF animation, named after the file
import bpy, bmesh, os, math, glob
import numpy as np
from mathutils import Vector

SRC = r"E:\Claude\hunter-godot\downloads\mixamo"
OUT = r"E:\Claude\hunter-godot\project\assets\characters\steve\hunter.glb"
TEX = 2048
UNUSED_CLIPS = {"rifle_kneel", "rifle_kneel_aim"}
HELMET_PIECES = [30, 53, 48, 49, 21, 26, 27, 28, 29, 22, 23, 24, 25, 50, 51, 52]   # islands of Ch49_body1 (helmet, liner, straps, buckles)
ORANGE = (1.0, 0.33, 0.03)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, "Steve.fbx"))
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
body1 = bpy.data.objects["Ch49_body1"]     # head, hands, boots, webbing, eyelashes
body2 = bpy.data.objects["Ch49_body2"]     # jacket and trousers


def islands(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    seen = set(); out = []
    for v in bm.verts:
        if v.index in seen: continue
        stack = [v]; comp = []; seen.add(v.index)
        while stack:
            x = stack.pop(); comp.append(x.index)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen: seen.add(y.index); stack.append(y)
        out.append(comp)
    bm.free()
    return out


# ---- the helmet comes off
isl = islands(body1)
kill = set()
for k in HELMET_PIECES: kill.update(isl[k])
bm = bmesh.new(); bm.from_mesh(body1.data); bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.verts[i] for i in kill], context='VERTS')
bm.to_mesh(body1.data); bm.free()
print("helmet removed:", len(kill), "verts")


# ---- textures: 2K, roughness = 1 - glossiness, specular maps dropped
def load_img(img):
    img.scale(TEX, TEX)
    return img

def material_textures(mat):
    found = {}
    for n in mat.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image:
            nm = n.image.filepath.lower()
            for key in ("diffuse", "normal", "glossiness", "specular"):
                if key in nm and key not in found: found[key] = n.image
    return found

made = {}
def rough_from_gloss(gloss):
    if gloss.name in made: return made[gloss.name]
    load_img(gloss)
    px = np.empty(TEX * TEX * 4, dtype=np.float32); gloss.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    r = 1.0 - px[:, 0]
    out = np.stack([r, r, r, np.ones_like(r)], axis=1).ravel()
    img = bpy.data.images.new(gloss.name + "_rough", TEX, TEX, alpha=False)
    img.pixels.foreach_set(out); img.pack()
    made[gloss.name] = img
    return img

def rebuild(mat, alpha=False):
    t = material_textures(mat)
    nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs[0])
    if "diffuse" in t:
        d = nt.nodes.new("ShaderNodeTexImage"); d.image = load_img(t["diffuse"])
        nt.links.new(d.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            nt.links.new(d.outputs["Alpha"], bsdf.inputs["Alpha"])
            mat.surface_render_method = 'BLENDED'
    if "normal" in t:
        nimg = load_img(t["normal"]); nimg.colorspace_settings.name = 'Non-Color'
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = nimg
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(n.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if "glossiness" in t:
        r = nt.nodes.new("ShaderNodeTexImage"); r.image = rough_from_gloss(t["glossiness"]); r.image.colorspace_settings.name = 'Non-Color'
        nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = 0.8
    bsdf.inputs["Metallic"].default_value = 0.0
    print("material", mat.name, sorted(t))

for m in list(bpy.data.materials):
    if m.node_tree: rebuild(m, alpha=("eyelash" in m.name.lower()))


# ---- helpers to skin new pieces to the rig
def skin_to(obj, weights_fn):
    """weights_fn(world_pos) -> {bone: weight}"""
    mod = obj.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
    obj.parent = arm; obj.matrix_parent_inverse = arm.matrix_world.inverted()
    groups = {}
    mw = obj.matrix_world
    for v in obj.data.vertices:
        for b, w in weights_fn(mw @ v.co).items():
            if b not in groups: groups[b] = obj.vertex_groups.new(name=b)
            groups[b].add([v.index], w, 'REPLACE')

def orange_mat(name, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in ORANGE], 1.0)
    b.inputs["Roughness"].default_value = rough
    return m


# ---- blaze-orange cap: a six-panel crown fitted over the skull, a curved brim and a top button
head_bone = arm.data.bones["mixamorig:Head"]
head_pts = [body1.matrix_world @ v.co for v in body1.data.vertices if v.co is not None]
skull = [p for p in head_pts if p.z > 1.68 and abs(p.x) < 0.12 and -0.16 < p.y < 0.12]
cx = sum(p.x for p in skull) / len(skull); cy = sum(p.y for p in skull) / len(skull)
top = max(p.z for p in skull)
rx = max(abs(p.x - cx) for p in skull if p.z > 1.70) + 0.012
ry_f = max(cy - p.y for p in skull if p.z > 1.70) + 0.014     # forehead side (-Y is the front)
ry_b = max(p.y - cy for p in skull if p.z > 1.70) + 0.012
band = 1.695                                                   # where the cap meets the forehead
hgt = top - band + 0.012
print("skull centre %.3f %.3f top %.3f rx %.3f front %.3f back %.3f" % (cx, cy, top, rx, ry_f, ry_b))

bm = bmesh.new()
RINGS, SEG = 10, 48
rows = []
for i in range(RINGS + 1):
    t = i / RINGS                       # 0 = band, 1 = top
    phi = t * math.pi / 2
    row = []
    for j in range(SEG):
        a = j / SEG * 2 * math.pi
        sx, sy = math.sin(a), -math.cos(a)        # j = 0 points to the front (-Y)
        ry = ry_f if sy < 0 else ry_b
        r = math.cos(phi)
        row.append(bm.verts.new((cx + sx * rx * r, cy + sy * ry * r, band + math.sin(phi) * hgt)))
    rows.append(row)
for i in range(RINGS):
    for j in range(SEG):
        bm.faces.new((rows[i][j], rows[i][(j + 1) % SEG], rows[i + 1][(j + 1) % SEG], rows[i + 1][j]))
# brim: from the front half of the band, reaching forward and curving down at the sides
brim_rows = []
for k in range(4):
    t = k / 3
    row = []
    for j in range(-12, 13):
        a = j / SEG * 2 * math.pi
        sx, sy = math.sin(a), -math.cos(a)
        reach = 0.075 * t * (1.0 - 0.45 * (abs(j) / 12) ** 2)
        x = cx + sx * (rx + reach * 0.35 * abs(sx))
        y = cy + sy * ry_f - reach
        z = band - 0.004 - 0.018 * t * t - 0.012 * t * (abs(j) / 12) ** 2
        row.append(bm.verts.new((x, y, z)))
    brim_rows.append(row)
for k in range(3):
    for j in range(24):
        bm.faces.new((brim_rows[k][j], brim_rows[k][j + 1], brim_rows[k + 1][j + 1], brim_rows[k + 1][j]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
me = bpy.data.meshes.new("HunterCap"); bm.to_mesh(me); bm.free()
cap = bpy.data.objects.new("HunterCap", me); bpy.context.scene.collection.objects.link(cap)
sol = cap.modifiers.new("Solid", 'SOLIDIFY'); sol.thickness = 0.006; sol.offset = 1.0
bpy.context.view_layer.objects.active = cap; cap.select_set(True)
bpy.ops.object.modifier_apply(modifier="Solid")
for f in cap.data.polygons: f.use_smooth = True
cap.data.materials.append(orange_mat("BlazeCap", 0.85))
skin_to(cap, lambda p: {"mixamorig:Head": 1.0})


# ---- blaze-orange vest: the jacket's torso, copied and pushed out, keeping the jacket's skin weights
vest = body2.copy(); vest.data = body2.data.copy(); vest.name = "HunterVest"
bpy.context.scene.collection.objects.link(vest)
bm = bmesh.new(); bm.from_mesh(vest.data)
mw = vest.matrix_world
def keep(f):
    c = mw @ f.calc_center_median()
    return 1.0 < c.z < 1.47 and abs(c.x) < (0.205 if c.z > 1.30 else 0.235)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f)], context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
# neckline: open V at the front
bmesh.ops.delete(bm, geom=[f for f in bm.faces if (lambda c: c.z > 1.37 and abs(c.x) < 0.065 + (c.z - 1.37) * 0.9 and c.y < -0.02)(mw @ f.calc_center_median())], context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
# straighten the cut edges (deleting whole faces leaves a saw-tooth): relax each edge vertex toward its two edge
# neighbours a few times
for it in range(12):
    moves = {}
    for v in bm.verts:
        nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
        if len(nb) == 2:
            moves[v] = v.co.lerp((nb[0].co + nb[1].co) * 0.5, 0.5)
    for v, c in moves.items(): v.co = c
bm.normal_update()
inv = mw.inverted_safe()
for v in bm.verts:
    v.co = v.co + v.normal * (1.6 / 0.01 / 100.0)  # 1.6 cm out (mesh space is centimetres under the armature's 0.01 scale)
bm.to_mesh(vest.data); bm.free()
vest.data.materials.clear(); vest.data.materials.append(orange_mat("BlazeVest", 0.9))
sol = vest.modifiers.new("Solid", 'SOLIDIFY'); sol.thickness = 0.5; sol.offset = -1.0    # 5 mm, in mesh units (cm)
# keep the armature modifier last so the shell is made before skinning
for mod in list(vest.modifiers):
    if mod.type == 'ARMATURE':
        vest.modifiers.remove(mod)
bpy.context.view_layer.objects.active = vest
for o in bpy.context.selected_objects: o.select_set(False)
vest.select_set(True)
bpy.ops.object.modifier_apply(modifier="Solid")
m = vest.modifiers.new("Armature", 'ARMATURE'); m.object = arm
print("vest faces", len(vest.data.polygons))


# ---- animations: every downloads/mixamo/*.fbx except the character, one NLA track each
arm.animation_data_create()
clips = []
for path in sorted(glob.glob(os.path.join(SRC, "*.fbx"))):
    name = os.path.splitext(os.path.basename(path))[0]
    if name == "Steve" or name in UNUSED_CLIPS: continue
    before = set(bpy.data.objects); acts_before = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=path)
    new_objs = set(bpy.data.objects) - before
    act = [a for a in bpy.data.actions if a not in acts_before][0]
    act.name = name
    for o in new_objs: bpy.data.objects.remove(o, do_unlink=True)
    arm.animation_data.action = act
    tr = arm.animation_data.nla_tracks.new(); tr.name = name
    st = tr.strips.new(name, int(act.frame_range[0]), act)
    arm.animation_data.action = None
    clips.append((name, tuple(act.frame_range)))
print("clips", clips)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_image_format='WEBP',
                          export_animation_mode='NLA_TRACKS', export_force_sampling=True,
                          export_yup=True, export_apply=False, export_skins=True, export_morph=False,
                          export_def_bones=False, export_optimize_animation_size=True)
print("WROTE", OUT, os.path.getsize(OUT))
