# Bakes one raw Tripo export (art_source/tripo/...) into a game-sized prop for collection/props/.
# Run with Blender 4.2 (no UI):
#   blender -b --factory-startup --python tools/tripo/bake_prop.py -- <in.glb> <out.glb> <tris> <tex_px>
# Joins the meshes, decimates to about <tris> triangles, scales every texture down to <tex_px> (longest side) and writes
# a .glb with JPEG textures and no mesh compression (Godot reads it as is). Size and placement are left to the game
# (level/mansion_props.gd fits each model to its box), so the model keeps Tripo's own unit scale and +Z front.
import bpy, sys, os

argv = sys.argv[sys.argv.index("--") + 1:]
src, dst, tris, tex = argv[0], argv[1], int(argv[2]), int(argv[3])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)

meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

before = tri_count(obj)
if before > tris:
    mod = obj.modifiers.new("dec", 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = tris / before
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
after = tri_count(obj)

for img in bpy.data.images:
    if img.size[0] == 0:
        continue
    w, h = img.size
    s = tex / max(w, h)
    if s < 1.0:
        img.scale(max(1, int(w * s)), max(1, int(h * s)))

os.makedirs(os.path.dirname(dst), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=88,
                          export_draco_mesh_compression_enable=False, export_apply=True, use_selection=False,
                          export_animations=False, export_cameras=False, export_lights=False)
dims = obj.dimensions
print("BAKED %s tris %d -> %d, size %.3f x %.3f x %.3f, %d KB" % (os.path.basename(dst), before, after, dims.x, dims.y, dims.z, os.path.getsize(dst) // 1024))
