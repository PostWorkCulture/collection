# Bakes a raw Tripo gun (millions of triangles, or no texture at all) into collection/weapons/guns/<id>.glb, set up
# the way weapon_model.gd wants a gun: pointing down -Z, real size, the right hand's grip at fighter.gd's GUN_GRIP
# (PISTOL_GRIP for a pistol), "Muzzle", "Sight" and "Fore" markers, a few thousand triangles and one set of textures
# (colour, normal, roughness + metal) baked from the detailed model. See README.md.
#   blender -b --factory-startup --python tools/gun_bake/bake_gun.py -- <id> <raw.glb> <out.glb> [preview.png]
# With a preview path it only paints the detailed model and renders it (to settle a paint job before the slow bake).
import bpy, sys, os, json, math, time
from mathutils import Vector, Matrix
T0 = time.time()
def say(*a):
    print('STEP %5.0fs' % (time.time() - T0), *a, flush=True)

argv = sys.argv[sys.argv.index("--") + 1:]
gid, src, dst = argv[0], argv[1], argv[2]
preview = argv[3] if len(argv) > 3 else ""
cfg = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "guns.json")))[gid]
GRIPS = {"gun": (0.0, -0.08, 0.03), "pistol": (0.0, -0.05, 0.0)}   # fighter.gd GUN_GRIP / PISTOL_GRIP (game axes)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
say('imported')
parts = sorted([o for o in sc.objects if o.type == 'MESH'], key=lambda o: o.name)
parts_names = [o.name for o in parts]
part_index = {o.name: i for i, o in enumerate(parts)}
for i in cfg.get("drop_parts", []):   # parts left off the game's gun (the AUG's scope and its mount)
    bpy.data.objects.remove(parts[i])
parts = [o for i, o in enumerate(parts) if i not in cfg.get("drop_parts", [])]

def hexcol(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c) + (1.0,)

# ---- a paint job for a model that came without one: a colour, roughness and metal per part, with the raised edges
# picked out in a second colour, the creases darkened, and (the body) whatever stands proud of the sides in the trim
def paint(o, p, s):
    m = bpy.data.materials.new("paint_" + o.name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    def ao(dist, inside):
        n = nt.nodes.new("ShaderNodeAmbientOcclusion")
        n.samples = 16; n.inside = inside; n.only_local = True
        n.inputs["Distance"].default_value = dist * s
        return n.outputs["AO"]
    def ramp(sock, lo, hi):
        n = nt.nodes.new("ShaderNodeMapRange")
        n.inputs["From Min"].default_value = lo; n.inputs["From Max"].default_value = hi
        nt.links.new(sock, n.inputs["Value"])
        return n.outputs["Result"]
    def mix(fac, a, b, colour=True):
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type = 'RGBA' if colour else 'FLOAT'
        A, B, R = (n.inputs[6], n.inputs[7], n.outputs[2]) if colour else (n.inputs[2], n.inputs[3], n.outputs[0])
        for sock, v in ((A, a), (B, b)):
            if isinstance(v, bpy.types.NodeSocket):
                nt.links.new(v, sock)
            else:
                sock.default_value = v
        nt.links.new(fac, n.inputs[0])
        return R
    edge = ramp(ao(p.get("edge_r", 0.004), True), 0.93, 0.6)      # 1 on a raised edge or a thin fin
    if "proud" in p:   # standing proud of the sides (the dragon's head): object Y is across the gun at paint time
        geo = nt.nodes.new("ShaderNodeTexCoord")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Object"], sep.inputs[0])
        ab = nt.nodes.new("ShaderNodeMath"); ab.operation = 'ABSOLUTE'
        nt.links.new(sep.outputs["Y"], ab.inputs[0])
        pr = ramp(ab.outputs[0], p["proud"][0], p["proud"][1])
        mx = nt.nodes.new("ShaderNodeMath"); mx.operation = 'MAXIMUM'
        nt.links.new(edge, mx.inputs[0]); nt.links.new(pr, mx.inputs[1])
        edge = mx.outputs[0]
    cav = ramp(ao(p.get("cav_r", 0.012), False), 0.35, 0.95)      # 0 deep in a crease
    col = mix(edge, hexcol(p["col"]), hexcol(p["edge"]))
    dark = nt.nodes.new("ShaderNodeMix"); dark.data_type = 'RGBA'; dark.blend_type = 'MULTIPLY'
    dark.inputs[0].default_value = 1.0
    nt.links.new(col, dark.inputs[6])
    shade = mix(cav, (0.32, 0.32, 0.34, 1.0), (1.0, 1.0, 1.0, 1.0))
    nt.links.new(shade, dark.inputs[7])
    nt.links.new(dark.outputs[2], bsdf.inputs["Base Color"])
    nt.links.new(mix(edge, p["rough"], p.get("edge_rough", 0.3), False), bsdf.inputs["Roughness"])
    nt.links.new(mix(edge, p["metal"], p.get("edge_metal", 1.0), False), bsdf.inputs["Metallic"])
    o.data.materials.clear()
    o.data.materials.append(m)

# ---- size and place: the barrel along Blender +Y (the game's -Z), the grip where the hand is
length = max(max((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in parts) - \
    min(min((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in parts)
s = cfg["length"] / length
if "paint" in cfg:
    for o in parts:
        paint(o, cfg["paint"][part_index[o.name]], 1.0)
g = GRIPS[cfg["grip_kind"]]
grip_to = Vector((g[0], -g[2], g[1]))
turn = Matrix.Rotation(math.radians(cfg["turn"]), 4, 'Z')
def place(x, z):   # a point on the raw model's middle plane (x along it, z up) -> where it ends up
    return turn @ (Vector((x, 0.0, z)) * s)
shift = grip_to - place(*cfg["grip"])
M = Matrix.Translation(shift) @ turn @ Matrix.Scale(s, 4)

bpy.ops.object.select_all(action='DESELECT')
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
if len(parts) > 1:
    bpy.ops.object.join()
high = bpy.context.view_layer.objects.active
high.name = "high"
say('joined')
if high.parent:
    mw = high.matrix_world.copy(); high.parent = None; high.matrix_world = mw
if "paint" in cfg:   # the paint measures in object space: keep the raw mesh, move the object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    high.matrix_world = M
else:
    high.matrix_world = M @ high.matrix_world
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
say('placed')
high.data.polygons.foreach_set('use_smooth', [True] * len(high.data.polygons))
say('smooth')

sc.render.engine = 'CYCLES'
try:
    prefs = bpy.context.preferences.addons['cycles'].preferences
    for kind in ('OPTIX', 'CUDA'):
        try:
            prefs.compute_device_type = kind
            prefs.get_devices()
            if any(d.type == kind for d in prefs.devices):
                for d in prefs.devices:
                    d.use = d.type == kind
                sc.cycles.device = 'GPU'
                break
        except Exception:
            pass
except Exception:
    pass
say('device', sc.cycles.device)

def look_at(obj, at, frm):
    obj.location = frm
    obj.rotation_euler = (Vector(at) - Vector(frm)).to_track_quat('-Z', 'Y').to_euler()

def render(path, objs_size, both=True):
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.43, 0.46, 1.0)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 3.0; sun.data.angle = 0.3
    cam_d = bpy.data.cameras.new("c"); cam_d.type = 'ORTHO'; cam_d.ortho_scale = objs_size * 1.12
    cam = bpy.data.objects.new("c", cam_d); sc.collection.objects.link(cam); sc.camera = cam
    sc.render.resolution_x = 1600; sc.render.resolution_y = 900
    sc.cycles.samples = 48; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'Standard'
    gun = next(o for o in sc.objects if o.type == 'MESH')
    ctr = sum((gun.matrix_world @ Vector(c) for c in gun.bound_box), Vector()) / 8.0
    for nm, d in (("right", (1, 0.25, 0.25)), ("left", (-1, 0.25, 0.25))) if both else (("right", (1, 0.25, 0.25)),):
        dv = Vector(d).normalized()
        look_at(cam, ctr, ctr + dv * 3.0)
        look_at(sun, ctr, ctr + Vector((dv.x * 1.0, -1.0, 2.0)))
        sc.render.filepath = path.replace(".png", "_%s.png" % nm)
        bpy.ops.render.render(write_still=True)
        say('rendered', nm)

if preview:
    render(preview, cfg["length"])
    sys.exit(0)

# ---- the game's mesh: a copy cut down to a few thousand triangles, unwrapped afresh
bpy.ops.object.select_all(action='DESELECT')
high.select_set(True); bpy.context.view_layer.objects.active = high
bpy.ops.object.duplicate()
low = bpy.context.view_layer.objects.active
low.name = "Gun"
before = sum(len(p.vertices) - 2 for p in low.data.polygons)
if "paint" not in cfg:   # (weld the seams of the old unwrap first, so the cut-down mesh doesn't open along them)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=1e-6); bpy.ops.object.mode_set(mode='OBJECT')
mod = low.modifiers.new("dec", 'DECIMATE')
mod.ratio = min(1.0, cfg["tris"] / before)
mod.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=mod.name)
after = sum(len(p.vertices) - 2 for p in low.data.polygons)
say('cut down', before, after)
for uv in list(low.data.uv_layers):
    low.data.uv_layers.remove(uv)
low.data.uv_layers.new(name="UVMap")
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, area_weight=0.0)
bpy.ops.object.mode_set(mode='OBJECT')
say('unwrapped')
for p in low.data.polygons:
    p.use_smooth = True

# which of its faces take a weapon skin (weapon_model.gd's "accent"): the parts named in guns.json
accent_names = {"paint_" + parts_names[i] for i in cfg.get("accent_parts", [])}
accent_slots = {i for i, sl in enumerate(low.material_slots) if sl.material and sl.material.name in accent_names}
accent_faces = [p.index for p in low.data.polygons if p.material_index in accent_slots]

# ---- bake the detailed model onto it
T = cfg["tex"]
def image(name, colour):
    im = bpy.data.images.new(name, T, T, alpha=False)
    im.colorspace_settings.name = 'sRGB' if colour else 'Non-Color'
    return im
bake_mat = bpy.data.materials.new("bake"); bake_mat.use_nodes = True
tex = bake_mat.node_tree.nodes.new("ShaderNodeTexImage")
bake_mat.node_tree.nodes.active = tex
low.data.materials.clear(); low.data.materials.append(bake_mat)
for p in low.data.polygons:
    p.material_index = 0

def route(sock_name):   # every detailed material shows just this input, as light (so metal doesn't bake black)
    undo = []
    for m in [sl.material for sl in high.material_slots]:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output)
        bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
        em = nt.nodes.new("ShaderNodeEmission")
        inp = bsdf.inputs[sock_name]
        if inp.is_linked:
            nt.links.new(inp.links[0].from_socket, em.inputs[0])
        else:
            v = inp.default_value
            em.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1.0)
        old = out.inputs[0].links[0].from_socket
        nt.links.new(em.outputs[0], out.inputs[0])
        undo.append((nt, old, out, em))
    return undo

def bake(kind, im):
    tex.image = im
    bpy.ops.object.select_all(action='DESELECT')
    high.select_set(True); low.select_set(True)
    bpy.context.view_layer.objects.active = low
    sc.cycles.samples = 12
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = cfg.get("cage", 0.004)
    sc.render.bake.max_ray_distance = cfg.get("cage", 0.004) * 2.5
    sc.render.bake.margin = 8
    bpy.ops.object.bake(type=kind)
    say('baked', kind, im.name)

im_n = image(gid + "_normal", False)
bake('NORMAL', im_n)
maps = {}
for nm, sock, colour in (("colour", "Base Color", True), ("rough", "Roughness", False), ("metal", "Metallic", False)):
    undo = route(sock)
    maps[nm] = image(gid + "_" + nm, colour)
    bake('EMIT', maps[nm])
    for nt, old, out, em in undo:
        nt.links.new(old, out.inputs[0])
        nt.nodes.remove(em)
import numpy as np
def px(im):
    a = np.empty(T * T * 4, dtype=np.float32); im.pixels.foreach_get(a); return a.reshape(-1, 4)
orm = image(gid + "_orm", False)
o = np.ones((T * T, 4), dtype=np.float32)
o[:, 1] = px(maps["rough"])[:, 0]; o[:, 2] = px(maps["metal"])[:, 0]
orm.pixels.foreach_set(o.ravel())
for im in (im_n, maps["colour"], orm):
    im.pack()

# ---- the game's materials: "gun", and "accent" (the same textures) on the faces a weapon skin takes over
def game_mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = maps["colour"]
    nt.links.new(tc.outputs[0], b.inputs["Base Color"])
    to = nt.nodes.new("ShaderNodeTexImage"); to.image = orm
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(to.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], b.inputs["Roughness"]); nt.links.new(sep.outputs[2], b.inputs["Metallic"])
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = im_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m
low.data.materials.clear()
low.data.materials.append(game_mat("gun"))
if accent_faces:
    low.data.materials.append(game_mat("accent"))
    for i in accent_faces:
        low.data.polygons[i].material_index = 1

bpy.data.objects.remove(high)
for nm in ("Muzzle", "Sight", "Fore"):
    if nm.lower() in cfg:
        e = bpy.data.objects.new(nm, None)
        e.location = place(*cfg[nm.lower()]) + shift
        sc.collection.objects.link(e)
os.makedirs(os.path.dirname(dst), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=90,
                          export_draco_mesh_compression_enable=False, export_apply=True, use_selection=False,
                          export_animations=False, export_cameras=False, export_lights=False, export_yup=True)
d = low.dimensions
print("BAKED %s tris %d -> %d, %.3f x %.3f x %.3f m, %d KB" % (gid, before, after, d.x, d.y, d.z, os.path.getsize(dst) // 1024))
if len(argv) > 4:   # a picture of the finished gun with its markers, to check them
    for e in [x for x in sc.objects if x.type == 'EMPTY']:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.006, location=e.location)
    render(argv[4], cfg["length"])
