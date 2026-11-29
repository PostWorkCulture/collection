"""Rig a six-part imok character (torso, head, armL, armR, legL, legR) as one skinned humanoid.

Run with Blender's Python (bpy):  python3 rig_wednesday.py <in.glb> <out.glb> [out.blend]
- Builds a humanoid skeleton with Mixamo's bone names (no prefix) in the T-pose (arms turned out about each shoulder
  pivot), fitted to the parts' sizes.
- The body: the parts as authored (arms hanging) welded back into one skin along their cuts (29 Nov), weighted with
  the arms out, bone heat round the shoulders; bound with the arms hanging (writes <out>_bind.json for reskin.py).
  A model whose cuts don't close (Wednesday: separate shells overlapping at the joins) is bound the same way, with
  its shells tied together for the weights where they overlap and a closed core inside the open trunk.
Game axes: Y up, +Z forward. Blender: Z up, -Y forward. The part at game +x is the character's LEFT (it faces +Z).
"""
import sys, math
import bpy, bmesh
from mathutils import Vector, Matrix
import numpy as np

src, dst = sys.argv[-3], sys.argv[-2]
blend_out = sys.argv[-1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
parts = {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}
assert set(parts) >= {'torso', 'head', 'armL', 'armR', 'legL', 'legR'}, list(parts)

# pivots (each part's own origin) in Blender coords
piv = {n: o.matrix_world.translation.copy() for n, o in parts.items()}
# the parts as authored (arms hanging): the 1v1 parts are one Tripo mesh cut along jagged lines, so welded back
# together in this pose they make one closed skin (29 Nov: the shoulder tears came from turning each arm part out to
# a T-pose on its own, which opened the cut before any weighting)
_auth = {}
for _n, _o in parts.items():
    _m = _o.data.copy()
    _m.transform(_o.matrix_world)
    _auth[_n] = _m

def side_of(n):  # game armR / legR sit at +x = character's left
    return 'Left' if piv[n].x > 0 else 'Right'

# --- pieces the 1v1 split put in an arm part that belong to the trunk (27 Nov review: Glitch's hip straps flew out
# with the arms and hung off the forearms). Growing out from the arm's biggest piece, any loose piece of the arm part
# that touches the arm (within 6 cm) stays with it; a piece left over that is nearer the torso than the arm goes to
# the torso (marked here, moved back after the T-pose turn).
from mathutils.kdtree import KDTree
def _islands(me):
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    seen = set(); out = []
    for v in bm.verts:
        if v.index in seen: continue
        st = [v]; comp = []
        while st:
            x = st.pop()
            if x.index in seen: continue
            seen.add(x.index); comp.append(x.index)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen: st.append(y)
        out.append(comp)
    bm.free()
    return sorted(out, key=len, reverse=True)
def _tree(pts):
    t = KDTree(len(pts))
    for i, c in enumerate(pts): t.insert(c, i)
    t.balance()
    return t
_tw = [parts['torso'].matrix_world @ v.co for v in parts['torso'].data.vertices]
_kt = _tree(_tw)
to_trunk = {}
for n in ('armL', 'armR'):
    o = parts[n]
    W = [o.matrix_world @ v.co for v in o.data.vertices]
    isl = _islands(o.data)
    arm = list(isl[0]); left = isl[1:]
    grew = True
    while grew and left:
        grew = False
        ka = _tree([W[i] for i in arm])
        for comp in list(left):
            if min(ka.find(W[i])[2] for i in comp) < 0.06:
                arm += comp; left.remove(comp); grew = True
    ka = _tree([W[i] for i in arm])
    move = []
    for comp in left:
        if min(_kt.find(W[i])[2] for i in comp) < min(ka.find(W[i])[2] for i in comp):
            move += comp
    to_trunk[n] = move
    print('RIG', n, 'pieces to the torso', len(move), 'verts')
# and the other way: loose pieces of the torso part lying on an arm (bits of sleeve or skin the split left in the
# torso; with the arm raised they hung down the side as flaps). Most of the piece within 8 cm of the arm: it's the arm's.
# (and in the arm's colour: a jacket panel hugging the arm stays with the jacket)
def _rgb(o):
    me = o.data
    img = None
    for node in me.materials[0].node_tree.nodes:
        if node.type == 'TEX_IMAGE' and node.image and 'emiss' not in node.image.name.lower():
            img = node.image
            break
    if img is None:
        return None
    w, h = img.size
    px = np.array(img.pixels[:]).reshape(h, w, 4)
    uvl = me.uv_layers.active.data
    c = np.zeros((len(me.vertices), 3)); k = np.zeros(len(me.vertices))
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            u, v = uvl[li].uv
            c[vi] += px[int((v % 1) * (h - 1)), int((u % 1) * (w - 1))][:3]; k[vi] += 1
    return c / np.maximum(k, 1)[:, None]
_ta = {n: _tree([parts[n].matrix_world @ v.co for v in parts[n].data.vertices]) for n in ('armL', 'armR')}
_tc = _rgb(parts['torso'])
_ac = {n: (np.median(_rgb(parts[n]), 0) if _tc is not None else None) for n in ('armL', 'armR')}
to_arm = {'armL': [], 'armR': []}
_twa = np.array([c[:] for c in _tw])
_shz = max(piv['armL'].z, piv['armR'].z)
_fr = (_twa[:, 1] < np.percentile(_twa[:, 1], 30)) & (_twa[:, 2] > _shz - 0.5) & (_twa[:, 2] < _shz - 0.1)
_cloth = np.median(_tc[_fr], 0) if (_tc is not None and _fr.sum() > 10) else None
for comp in _islands(parts['torso'].data)[1:]:
    if _cloth is not None and np.linalg.norm(np.median(_tc[comp], 0) - _cloth) < 0.2:
        continue   # the jacket's own colour: a jacket panel, leave it with the jacket (round 3: Glitch's hoodie flaps)
    for n in ('armL', 'armR'):
        if np.mean([_tw[i].z for i in comp]) < piv[n].z - 0.45:   # only round the shoulder, where the flaps were
            continue
        if np.median([_ta[n].find(_tw[i])[2] for i in comp]) < 0.08 and \
                (_tc is None or np.linalg.norm(np.median(_tc[comp], 0) - _ac[n]) < 0.25):
            to_arm[n] += comp
            break
print('RIG pieces of the torso to the arms', {n: len(v) for n, v in to_arm.items()})

# --- T-pose the arms: rotate about the shoulder pivot round the front-back axis
_tpose = {}
for n in ('armL', 'armR'):
    o = parts[n]
    p = piv[n]
    ang = -math.pi / 2 if p.x > 0 else math.pi / 2      # +x arm swings out to +x
    R = Matrix.Translation(p) @ Matrix.Rotation(ang, 4, 'Y') @ Matrix.Translation(-p)
    o.matrix_world = R @ o.matrix_world
    _tpose[n] = R

# bake transforms into the meshes, tag each part with a vertex group
for n, o in parts.items():
    o.data.transform(o.matrix_world)
    o.matrix_world = Matrix.Identity(4)
    vg = o.vertex_groups.new(name='part_' + n)
    vg.add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
# the arms' pieces from the torso: turned with the arm and weighted with it
for n in ('armL', 'armR'):
    if not to_arm.get(n):
        continue
    t = parts['torso']
    for i in to_arm[n]:
        t.data.vertices[i].co = _tpose[n] @ t.data.vertices[i].co
    t.vertex_groups['part_torso'].remove(to_arm[n])
    t.vertex_groups.new(name='part_' + n).add(to_arm[n], 1.0, 'REPLACE')
# the trunk's pieces: turned back to where they were and weighted with the torso
for n in ('armL', 'armR'):
    if not to_trunk.get(n):
        continue
    o = parts[n]
    back = _tpose[n].inverted()
    for i in to_trunk[n]:
        o.data.vertices[i].co = back @ o.data.vertices[i].co
    o.vertex_groups['part_' + n].remove(to_trunk[n])
    o.vertex_groups.new(name='part_torso').add(to_trunk[n], 1.0, 'REPLACE')

# --- a closed core inside the trunk (27 Nov review): the 1v1 torsos are open shells with big holes at the sides,
# hidden in 1v1 by arms hanging over them. Once the arms move (reaching, crawling, ragdolls) you could see into and
# through the jacket. A convex hull of the trunk, pulled in a little, in the jacket's own colour, fills it: a gap now
# shows more jacket, never the inside or the world behind.
# --- long hair the 1v1 split put in the torso part (North West's tails): pieces in the head's hair colour, clearly
# not the clothes' colour. They get their own bones (HairL / HairR, from where they leave the head) instead of
# following the back, so they hang and swing (27 Nov review, round 3). Marked with tail_L / tail_R groups.
def find_tails():
    hd_o = parts['head']
    Hh = np.array([v.co[:] for v in hd_o.data.vertices]); hc = _rgb(hd_o)
    t = parts['torso']
    T = np.array([v.co[:] for v in t.data.vertices]); tc = _rgb(t)
    if hc is None or tc is None:
        return {}
    x0, x1 = Hh[:, 0].min(), Hh[:, 0].max(); y0, y1 = Hh[:, 1].min(), Hh[:, 1].max(); z0, z1 = Hh[:, 2].min(), Hh[:, 2].max()
    u = np.abs(Hh[:, 0] - (x0 + x1) / 2) / max(0.01, (x1 - x0) / 2)
    v = (Hh[:, 1] - (y0 + y1) / 2) / max(0.01, (y1 - y0) / 2)
    hg = (Hh[:, 2] - z0) / max(0.01, z1 - z0)
    side_back = (hg < 0.6) & (np.maximum(u, np.abs(v)) > 0.62) & (v > -0.25)
    if side_back.sum() < 10:
        return {}
    hair_col = np.median(hc[side_back], 0)
    sh_z = max(piv['armL'].z, piv['armR'].z)
    front = (T[:, 1] < np.percentile(T[:, 1], 30)) & (T[:, 2] > sh_z - 0.5) & (T[:, 2] < sh_z - 0.1)
    cloth_col = np.median(tc[front], 0) if front.sum() > 10 else np.median(tc, 0)
    if np.linalg.norm(hair_col - cloth_col) < 0.25:
        return {}   # hair the colour of the clothes: can't tell them apart, leave it
    out = {'L': [], 'R': []}
    half_w = (abs(piv['armL'].x) + abs(piv['armR'].x)) * 0.5
    back_y = np.percentile(T[:, 1], 75)
    seeds, rest = [], []
    for comp in _islands(t.data):
        if len(comp) < 10:
            continue
        P = T[comp]
        col = np.median(tc[comp], 0)
        dh, dc = np.linalg.norm(col - hair_col), np.linalg.norm(col - cloth_col)
        if dh < 0.25 and dc > 0.15 and not (dh < 0.12 and dc > 0.25):
            rest.append(comp)   # a strand a little off the hair colour: joins only if it touches the tail (round 4: slivers)
            continue
        if not (dh < 0.12 and dc > 0.25):
            continue
        outside = P[:, 1].mean() > back_y or np.abs(P[:, 0]).mean() > half_w * 0.9    # behind the back or out wide
        if not outside:
            continue
        hangs = P[:, 2].max() > z0 - 0.05 and (P[:, 2].max() - P[:, 2].min()) > 0.3     # from the head, and long
        (seeds if hangs else rest).append(comp)
    got = list(seeds)
    grew = bool(got)
    while grew and rest:   # the rest of each tail: hair-coloured pieces touching what's already in
        grew = False
        kt = _tree([Vector(T[i]) for c in got for i in c])
        for comp in list(rest):
            if min(kt.find(Vector(T[i]))[2] for i in comp) < 0.06:
                got.append(comp); rest.remove(comp); grew = True
    for comp in got:
        out['L' if T[comp][:, 0].mean() > 0 else 'R'] += comp   # +x is her left
    for k, idx in out.items():
        if idx:
            t.vertex_groups.new(name='tail_' + k).add(idx, 1.0, 'REPLACE')
    # the top of each tail is in the head part (round 4: the halves moved apart): hair-coloured head vertices out at
    # the sides, low on the head, joined on to the tail by distance, go on the tail's bone too
    hx = (x0 + x1) / 2
    cand = np.nonzero((np.linalg.norm(hc - hair_col, axis=1) < 0.2) & (u > 0.62) & (hg < 0.75))[0]
    hout = {}
    for k, idx in out.items():
        if not idx or not len(cand):
            continue
        sel = set()
        frontier = [Vector(T[i]) for i in idx]
        ck = _tree([Vector(Hh[i]) for i in cand])
        while frontier:
            nxt = []
            for pnt in frontier:
                for (_, ci, dd) in ck.find_range(pnt, 0.05):
                    if ci not in sel and ((Hh[cand[ci], 0] - hx) > 0) == (k == 'L'):
                        sel.add(ci); nxt.append(Vector(Hh[cand[ci]]))
            frontier = nxt
        hidx = [int(cand[ci]) for ci in sel]
        if hidx:
            hd_o.vertex_groups.new(name='tail_' + k).add(hidx, 1.0, 'REPLACE')
        hout[k] = hidx
    print('RIG tails', {k: len(v) for k, v in out.items()}, 'and from the head', {k: len(v) for k, v in hout.items()})
    return {k: np.vstack([T[v]] + ([Hh[hout[k]]] if hout.get(k) else [])) for k, v in out.items() if v}
tails = find_tails()

_cores = {}   # part -> (first, end) of its core's vertices in the part's mesh

def add_core(n, sel, axis_of, colour_at):
    """a closed hull of the part's vertices `sel`, pulled 4 cm inside its surface along lines out from `axis_of(p)`,
    textured with the commonest colour of the part's outermost cloth, joined into the part (`colour_at` is unused)"""
    o = parts[n]
    me = o.data
    co_p = np.array([v.co[:] for v in me.vertices])
    gi = o.vertex_groups['part_' + n].index
    tg = [o.vertex_groups[g].index for g in ('tail_L', 'tail_R') if o.vertex_groups.get(g)]
    own = np.array([any(g.group == gi and g.weight > 0.5 for g in v.groups) and not any(g.group in tg for g in v.groups)
                    for v in me.vertices])   # not pieces sent to the trunk, nor long hair (round 3: North West's tails)
    pts = co_p[sel(co_p) & own]
    if len(pts) < 20:
        return
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    res = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    drop = list({g for g in res['geom_interior'] + res['geom_unused'] if isinstance(g, bmesh.types.BMVert)})
    if drop:
        bmesh.ops.delete(bm, geom=drop, context='VERTS')
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    from mathutils.bvhtree import BVHTree
    polys = [p for p in me.polygons if all(own[i] for i in p.vertices)]
    tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in polys])
    nohit = []
    hz = []
    for v in bm.verts:
        a = axis_of(v.co)
        d = v.co - a
        L = d.length
        if L < 1e-4:
            continue
        v.co = a + d * 0.9   # a little in to start with
        L *= 0.9
        hit, nrm, idx, dist = tree.ray_cast(a, d.normalized(), L + 0.3)
        if hit is not None and dist - 0.04 < L:
            v.co = a + d.normalized() * max(0.02, dist - 0.04)
            hz.append((float(a.z), float(a.x), max(0.02, dist - 0.04)))
        elif hit is None:
            nohit.append(v)
    # a point that sees no cloth at all (below a hem, between hanging pieces): no further out than the cloth found
    # at that height (round 3: a flat sheet stuck out between North West's tails)
    if hz:
        H = np.array(hz)
        for v in nohit:
            a = axis_of(v.co)
            d = v.co - a
            near = H[(np.abs(H[:, 0] - a.z) < 0.12) & (np.abs(H[:, 1] - a.x) < 0.12)]
            lim = float(np.median(near[:, 2])) if len(near) else float(np.median(H[:, 2]))
            if d.length > lim:
                v.co = a + d.normalized() * lim
    # the colour: the commonest colour of the outermost cloth (rays from outside in, over the whole core), so a gap
    # shows the jacket's main colour (round 3: not the hair, not a shirt under it, not one odd spot)
    cols = _rgb(o)
    q = []
    for v in bm.verts:
        a = axis_of(v.co)
        d = v.co - a
        if d.length < 1e-4:
            continue
        hit, nrm, idx, dist = tree.ray_cast(a + d.normalized() * 1.5, -d.normalized(), 1.5)
        if hit is not None and cols is not None:
            p = polys[idx]
            q.append((tuple((cols[p.vertices[0]] * 8).astype(int)), p.loop_indices[0]))
    uv = None
    if q:
        keys = [k for k, _ in q]
        common = max(set(keys), key=keys.count)
        uv = me.uv_layers.active.data[q[keys.index(common)][1]].uv.copy()
    core = bpy.data.meshes.new('core_' + n)
    bm.to_mesh(core)
    bm.free()
    for uvl_name in [l.name for l in me.uv_layers]:
        lay = core.uv_layers.new(name=uvl_name)
        for d in lay.data:
            d.uv = uv if uv is not None else (0.5, 0.5)
    core.materials.append(me.materials[0])
    co_obj = bpy.data.objects.new('core_' + n, core)
    bpy.context.scene.collection.objects.link(co_obj)
    bpy.ops.object.select_all(action='DESELECT')
    co_obj.select_set(True)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    n0 = len(me.vertices)
    bpy.ops.object.join()
    o.vertex_groups['part_' + n].add(list(range(n0, len(o.data.vertices))), 1.0, 'REPLACE')
    _cores[n] = (n0, len(o.data.vertices))
    print('CORE', n, len(o.data.vertices) - n0, 'verts, uv', tuple(uv) if uv is not None else None)

_tg = [parts['torso'].vertex_groups[g].index for g in ('tail_L', 'tail_R') if parts['torso'].vertex_groups.get(g)]
_ct = np.array([v.co[:] for v in parts['torso'].data.vertices if not any(g.group in _tg for g in v.groups)])   # not the tails
_sh_z = max(piv['armL'].z, piv['armR'].z)
_legs_top = max(float(max((parts[n].matrix_world @ v.co).z for v in parts[n].data.vertices)) for n in ('legL', 'legR'))
_z0, _z1 = max(_ct[:, 2].min() + 0.04, _legs_top + 0.05), _sh_z + 0.06   # from the top of the legs (no lower: round 3)
_c = np.array([(piv['armL'].x + piv['armR'].x) * 0.5, (piv['armL'].y + piv['armR'].y) * 0.5, 0.0])   # between the shoulders
add_core('torso', lambda P: (P[:, 2] > _z0) & (P[:, 2] < _z1), lambda p: Vector((_c[0], _c[1], min(max(p.z, _z0 + 0.1), _z1 - 0.1))),
         (_c[0] + (_ct[:, 0].max() - _c[0]) * 0.9, _c[1], _sh_z - 0.25))
for _n in ('armL', 'armR'):   # the top of each sleeve (its open end at the shoulder)
    _p = piv[_n]
    _sx = 1.0 if _p.x > 0 else -1.0
    add_core(_n, lambda P, _p=_p, _sx=_sx: ((P[:, 0] - _p.x) * _sx > -0.05) & ((P[:, 0] - _p.x) * _sx < 0.42),
             lambda p, _p=_p, _sx=_sx: Vector((min(max(p.x * _sx, _p.x * _sx + 0.04), _p.x * _sx + 0.38) * _sx, _p.y, _p.z)),
             (_p.x + _sx * 0.25, _p.y, _p.z + 0.15))

def verts(n):
    o = parts[n]
    return np.array([v.co[:] for v in o.data.vertices])

V = {n: verts(n) for n in parts}

# texture luminance per vertex (to find where the white glove / hand begins)
def vertex_lum(n):
    o = parts[n]
    me = o.data
    mat = me.materials[0]
    img = None
    for node in mat.node_tree.nodes:
        if node.type == 'TEX_IMAGE' and node.image:
            img = node.image
            break
    if img is None:
        return None
    w, h = img.size
    px = np.array(img.pixels[:]).reshape(h, w, 4)
    uvl = me.uv_layers.active.data
    lum = np.zeros(len(me.vertices))
    cnt = np.zeros(len(me.vertices))
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            u, v = uvl[li].uv
            c = px[int((v % 1) * (h - 1)), int((u % 1) * (w - 1))]
            lum[vi] += 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
            cnt[vi] += 1
    return lum / np.maximum(cnt, 1)

def vertex_rgb(n):
    o = parts[n]
    me = o.data
    mat = me.materials[0]
    img = None
    for node in mat.node_tree.nodes:   # the colour texture (not the emissive one)
        if node.type == 'TEX_IMAGE' and node.image and 'emiss' not in node.image.name.lower():
            img = node.image
            break
    if img is None:
        return None
    w, h = img.size
    px = np.array(img.pixels[:]).reshape(h, w, 4)
    uvl = me.uv_layers.active.data
    rgb = np.zeros((len(me.vertices), 3))
    cnt = np.zeros(len(me.vertices))
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            u, v = uvl[li].uv
            rgb[vi] += px[int((v % 1) * (h - 1)), int((u % 1) * (w - 1))][:3]
            cnt[vi] += 1
    return rgb / np.maximum(cnt, 1)[:, None]

# ---------------------------------------------------------------- skeleton layout
tor, hd = V['torso'], V['head']
hips_z = float(tor[:, 2].min())               # bottom of the torso block (top of the legs)
neck_z = float(tor[:, 2].max())
head_top = float(hd[:, 2].max())
legs = {side_of(n): n for n in ('legL', 'legR')}
arms = {side_of(n): n for n in ('armL', 'armR')}

J = {}
J['Hips'] = Vector((0, 0, hips_z + 0.02))
span = neck_z - J['Hips'].z
J['Spine'] = Vector((0, 0, J['Hips'].z + span * 0.18))
J['Spine1'] = Vector((0, 0, J['Hips'].z + span * 0.42))
J['Spine2'] = Vector((0, 0, J['Hips'].z + span * 0.66))
J['Neck'] = Vector((0, 0, neck_z - 0.06))
J['Head'] = Vector((0, 0, neck_z + 0.08))
J['HeadTop_End'] = Vector((0, 0, head_top))

arm_info = {}
for s, n in arms.items():
    a = V[n]
    sx = 1 if s == 'Left' else -1
    p = piv[n]
    t = (a[:, 0] - p.x) * sx                   # distance out along the T-posed arm
    length = float(t.max())
    lum = vertex_lum(n)
    wrist_t = length * 0.76
    if lum is not None:
        far = t > length * 0.45
        bright = far & (lum > 0.55)
        if bright.sum() > 10:
            wrist_t = float(np.percentile(t[bright], 3))
    elbow_t = wrist_t * 0.52
    cz = float(np.median(a[:, 2]))
    cy = float(np.median(a[:, 1]))
    J[s + 'Shoulder'] = Vector((sx * 0.14, cy, J['Spine2'].z + 0.04))
    J[s + 'Arm'] = Vector((p.x + sx * 0.04, cy, cz))
    J[s + 'ForeArm'] = Vector((p.x + sx * elbow_t, cy, cz))
    J[s + 'Hand'] = Vector((p.x + sx * wrist_t, cy, cz))
    J[s + 'HandEnd'] = Vector((p.x + sx * length, cy, cz))
    arm_info[s] = dict(t0=p.x, sx=sx, elbow=elbow_t, wrist=wrist_t, length=length)

leg_info = {}
for s, n in legs.items():
    l = V[n]
    cx = float(np.median(l[:, 0]))
    top = float(l[:, 2].max())
    foot_front = float(l[:, 1].min())          # forward is -Y
    heel = float(l[:, 1].max())
    ankle_z = top * 0.13
    knee_z = ankle_z + (top - ankle_z) * 0.47
    cy = float(np.median(l[l[:, 2] > top * 0.5][:, 1]))
    J[s + 'UpLeg'] = Vector((cx, cy, top - 0.08))
    J[s + 'Leg'] = Vector((cx, cy, knee_z))
    J[s + 'Foot'] = Vector((cx, cy, ankle_z))
    J[s + 'ToeBase'] = Vector((cx, cy + (foot_front - cy) * 0.6, 0.06))
    J[s + 'Toe_End'] = Vector((cx, foot_front, 0.06))
    leg_info[s] = dict(top=top, knee=knee_z, ankle=ankle_z, toe_y=J[s + 'ToeBase'].y, cy=cy)

# hair (27 Nov): what hangs off the head sways on its own bone. Hair is what lies low and out at the sides and back
# of the head (hanging locks, tails, a bob), plus anything sticking up off the top (ears, bunches) at half; the face
# and the front of the skull stay with the head. The bone pivots in the middle of the head.
hx0, hx1 = float(hd[:, 0].min()), float(hd[:, 0].max())
hy0, hy1 = float(hd[:, 1].min()), float(hd[:, 1].max())     # -y is the front
hz0, hz1 = float(hd[:, 2].min()), float(hd[:, 2].max())
hcx, hcy = (hx0 + hx1) * 0.5, (hy0 + hy1) * 0.5
hcz = hz0 + (hz1 - hz0) * 0.55
J['Hair'] = Vector((hcx, hcy, hcz))
J['HairEnd'] = Vector((hcx, hy1, hz0))
# trouser chains (27 Nov): grey metal on the front of a thigh swings from its top
chain_info = {}
for s, n in legs.items():
    l = V[n]
    rgb = vertex_rgb(n)
    li = leg_info[s]
    if rgb is None:
        continue
    mx, mn, lum = rgb.max(1), rgb.min(1), rgb.mean(1)
    front = l[:, 1] < li['cy'] - 0.02
    band = (l[:, 2] > li['knee'] - 0.05) & (l[:, 2] < li['top'] - 0.02)
    grey = (mx - mn < 0.08) & (lum > 0.36) & (lum < 0.85)
    m = front & band & grey
    if m.sum() < 12 or m.sum() > 400:
        continue
    pts = l[m]
    top = float(pts[:, 2].max())
    cx = float(np.median(pts[:, 0]))
    cy = float(np.median(pts[:, 1]))
    J[s + 'Chain'] = Vector((cx, cy, top))
    J[s + 'ChainEnd'] = Vector((cx, cy, float(pts[:, 2].min())))
    chain_info[s] = dict(top=top, bot=float(pts[:, 2].min()), x0=float(pts[:, 0].min()) - 0.02,
                         x1=float(pts[:, 0].max()) + 0.02, y1=cy + 0.06, g=grey)

# ---------------------------------------------------------------- armature
arm_data = bpy.data.armatures.new('Armature')
rig = bpy.data.objects.new('Armature', arm_data)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
eb = arm_data.edit_bones

def bone(name, head, tail, parent=None, roll=0.0):
    b = eb.new(name)
    b.head, b.tail = head, tail
    b.roll = roll
    if parent:
        b.parent = eb[parent]
        b.use_connect = False
    return b

bone('Hips', J['Hips'], J['Spine'])
bone('Spine', J['Spine'], J['Spine1'], 'Hips')
bone('Spine1', J['Spine1'], J['Spine2'], 'Spine')
bone('Spine2', J['Spine2'], J['Neck'], 'Spine1')
bone('Neck', J['Neck'], J['Head'], 'Spine2')
bone('Head', J['Head'], J['HeadTop_End'], 'Neck')
for s in ('Left', 'Right'):
    bone(s + 'Shoulder', J[s + 'Shoulder'], J[s + 'Arm'], 'Spine2')
    bone(s + 'Arm', J[s + 'Arm'], J[s + 'ForeArm'], s + 'Shoulder')
    bone(s + 'ForeArm', J[s + 'ForeArm'], J[s + 'Hand'], s + 'Arm')
    bone(s + 'Hand', J[s + 'Hand'], J[s + 'HandEnd'], s + 'ForeArm')
    bone(s + 'UpLeg', J[s + 'UpLeg'], J[s + 'Leg'], 'Hips')
    bone(s + 'Leg', J[s + 'Leg'], J[s + 'Foot'], s + 'UpLeg')
    bone(s + 'Foot', J[s + 'Foot'], J[s + 'ToeBase'], s + 'Leg')
    bone(s + 'ToeBase', J[s + 'ToeBase'], J[s + 'Toe_End'], s + 'Foot')
bone('Hair', J['Hair'], J['HairEnd'], 'Head')
tail_info = {}
for k, P in tails.items():   # long tails: a bone each from where they leave the head down to their ends
    top = float(P[:, 2].max()); bot = float(P[:, 2].min())
    rt = P[P[:, 2] > top - 0.15]; bt = P[P[:, 2] < bot + 0.15]
    root = Vector((float(rt[:, 0].mean()), float(rt[:, 1].mean()), top))
    end = Vector((float(bt[:, 0].mean()), float(bt[:, 1].mean()), bot))
    bone('Hair' + k, root, end, 'Head')
    tail_info[k] = dict(top=top, root=root, end=end)
for s in chain_info:
    bone(s + 'Chain', J[s + 'Chain'], J[s + 'ChainEnd'], s + 'UpLeg')
bpy.ops.object.mode_set(mode='OBJECT')

# ---------------------------------------------------------------- weights
def ss(x):  # smoothstep 0..1
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)

def chain(param, cuts, names, widths):
    """param along a chain; cuts = joint positions between consecutive bones; blend +-width at each cut."""
    w = {n: np.zeros_like(param) for n in names}
    prev = np.ones_like(param)
    for i, c in enumerate(cuts):
        f = ss((param - (c - widths[i])) / (2 * widths[i]))   # 0 before the joint, 1 after
        w[names[i]] += prev * (1 - f)
        prev = prev * f
    w[names[-1]] += prev
    return w

def part_weights(co, part_of):
    """each part on its own bones, from positions with the arms out in the T-pose (co)"""
    nv = len(co)
    W = {}
    def add(names_w, mask):
        for n, arr in names_w.items():
            W.setdefault(n, np.zeros(nv))
            W[n][mask] += arr[mask] if hasattr(arr, '__len__') else arr
    z = co[:, 2]
    # head: rigid, a little neck at the very bottom
    add(chain(z, [J['Head'].z + 0.04], ['Neck', 'Head'], [0.06]), part_of == 'head')
    # torso: spine chain by height
    add(chain(z, [J['Spine'].z, J['Spine1'].z, J['Spine2'].z, J['Neck'].z + 0.02],
              ['Hips', 'Spine', 'Spine1', 'Spine2', 'Neck'], [0.06, 0.08, 0.08, 0.04]), part_of == 'torso')
    # arms: along the T-pose
    for s, n in arms.items():
        ai = arm_info[s]
        t = (co[:, 0] - ai['t0']) * ai['sx']
        add(chain(t, [0.06, ai['elbow'], ai['wrist']], [s + 'Shoulder', s + 'Arm', s + 'ForeArm', s + 'Hand'],
                  [0.08, 0.09, 0.035]), part_of == n)
    # legs: by height, toes by how far forward
    for s, n in legs.items():
        li = leg_info[s]
        w = chain(-z, [-(li['top'] - 0.05), -li['knee'], -li['ankle']], ['Hips', s + 'UpLeg', s + 'Leg', s + 'Foot'],
                  [0.06, 0.09, 0.05])
        toe = ss((li['toe_y'] + 0.04 - co[:, 1]) / 0.08) * (z < li['ankle'])
        w[s + 'ToeBase'] = w[s + 'Foot'] * toe
        w[s + 'Foot'] = w[s + 'Foot'] * (1 - toe)
        add(w, part_of == n)
    return W

def hair_weights(W, co, part_of):
    """hair: low and out at the sides and back of the head (27 Nov review: nothing on top sways: hats, hoods, ears)"""
    m = part_of == 'head'
    u = np.abs(co[:, 0] - hcx) / max(0.01, (hx1 - hx0) * 0.5)
    v = (co[:, 1] - hcy) / max(0.01, (hy1 - hy0) * 0.5)         # + = back
    hgt = (co[:, 2] - hz0) / max(0.01, hz1 - hz0)
    rho = np.maximum(u, np.abs(v))
    low_out = ss((0.6 - hgt) / 0.35) * ss((rho - 0.62) / 0.25) * np.where(v < -0.25, ss((u - 0.82) / 0.12), 1.0)
    hw = np.clip(low_out * 0.85, 0.0, 0.85) * m
    W['Hair'] = W['Head'] * hw
    W['Head'] = W['Head'] * (1 - hw)

def chain_weights(W, co, part_of, grey):
    """chains: the grey links on the front of the thigh (grey[s]: which vertices are those links), pinned at the top"""
    for s, ci in chain_info.items():
        m = part_of == legs[s]
        sel = (co[:, 0] > ci['x0']) & (co[:, 0] < ci['x1']) & (co[:, 2] > ci['bot'] - 0.02) & (co[:, 2] < ci['top'] + 0.02) & (co[:, 1] < ci['y1']) & m & grey[s]
        cw = sel.astype(float) * ss((ci['top'] - co[:, 2]) / 0.12)
        for k in list(W.keys()):
            W[k] = W[k] * (1 - cw)
        W[s + 'Chain'] = cw

def tail_weights(W, co, tail_idx):
    """long tails: all on the head and their own bone (not the back), free below their roots"""
    for k, ti in tail_info.items():
        idx = tail_idx.get(k)
        if idx is None or not len(idx):
            continue
        w = ss((ti['top'] - co[idx, 2]) / 0.35)   # one ramp from the very top of the tail (head and body halves alike)
        for kk in list(W.keys()):
            W[kk][idx] = 0.0
        W['Head'][idx] = 1.0 - w
        W['Hair' + k] = np.zeros(len(co))
        W['Hair' + k][idx] = w
        print('RIG tail', k, len(idx), 'verts, length', round((ti['root'] - ti['end']).length, 2))

def write_groups(body, W, most=None):
    names = list(W.keys())
    M = np.stack([W[n] for n in names], 1)
    if most:   # the strongest few per vertex (what the game skins with), then normalised
        cut = np.sort(M, 1)[:, -most][:, None]
        M = np.where(M >= cut, M, 0.0)
    M = np.where(M > 0.002, M, 0.0)
    M = M / np.maximum(M.sum(1), 1e-9)[:, None]
    for j, n in enumerate(names):
        vg = body.vertex_groups.get(n) or body.vertex_groups.new(name=n)
        for i in np.nonzero(M[:, j] > 0)[0]:
            vg.add([int(i)], float(M[i, j]), 'REPLACE')

def geodesic(co, E, seeds, limit):
    """distance over the surface from the seed vertices, up to limit"""
    import heapq
    nv = len(co)
    L = np.linalg.norm(co[E[:, 0]] - co[E[:, 1]], axis=1)
    adj = [[] for _ in range(nv)]
    for (i, j), l in zip(E.tolist(), L.tolist()):
        adj[i].append((j, l)); adj[j].append((i, l))
    d = np.full(nv, np.inf)
    h = [(0.0, int(s)) for s in seeds]
    for _, s in h:
        d[s] = 0.0
    heapq.heapify(h)
    while h:
        dd, i = heapq.heappop(h)
        if dd > d[i] or dd > limit:
            continue
        for j, l in adj[i]:
            nd = dd + l
            if nd < d[j]:
                d[j] = nd
                heapq.heappush(h, (nd, j))
    return d

def relax(W, E, zone, iters):
    """smooth the weights over the surface inside zone (the rest held), so they blend like one skin"""
    names = list(W.keys())
    M = np.stack([W[n] for n in names], 1)
    ez = zone[E[:, 0]] | zone[E[:, 1]]
    Ez = E[ez]
    deg = np.bincount(Ez.ravel(), minlength=len(M)).astype(float)
    zi = np.nonzero(zone)[0]
    for _ in range(iters):
        S = np.zeros_like(M)
        np.add.at(S, Ez[:, 0], M[Ez[:, 1]])
        np.add.at(S, Ez[:, 1], M[Ez[:, 0]])
        M[zi] = (S[zi] + M[zi]) / (deg[zi] + 1)[:, None]
    for j, n in enumerate(names):
        W[n] = M[:, j]

def heat_weights(body, keep=None):
    """Blender's bone heat weights for the welded body (arms hanging), from a copy of the skeleton with each arm's
    bones turned down the hanging arm. {bone: weights}, empty if Blender found no solution."""
    ba = rig.copy()
    ba.data = rig.data.copy()
    bpy.context.scene.collection.objects.link(ba)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = ba
    bpy.ops.object.mode_set(mode='EDIT')
    for s, n in arms.items():
        M = _tpose[n].inverted()
        for b in (s + 'Arm', s + 'ForeArm', s + 'Hand'):
            eb = ba.data.edit_bones[b]
            eb.head, eb.tail = M @ eb.head, M @ eb.tail
    bpy.ops.object.mode_set(mode='OBJECT')
    nv = len(body.data.vertices)
    tm = body.data.copy()
    at = tm.attributes.new('hid', 'INT', 'POINT')
    at.data.foreach_set('value', np.arange(nv, dtype=np.int32))
    if keep is not None:   # only the trunk and arms: hair hanging loose made Blender's solve fail (North West)
        bm = bmesh.new(); bm.from_mesh(tm)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep[v.index]], context='VERTS')
        bm.to_mesh(tm); bm.free()
    tmp = bpy.data.objects.new('heat', tm)
    bpy.context.scene.collection.objects.link(tmp)
    tmp.vertex_groups.clear()
    bpy.ops.object.select_all(action='DESELECT')
    tmp.select_set(True); ba.select_set(True)
    bpy.context.view_layer.objects.active = ba
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    hid = np.zeros(len(tm.vertices), dtype=np.int32)
    tm.attributes['hid'].data.foreach_get('value', hid)
    H = {}
    for g in tmp.vertex_groups:
        a = np.zeros(nv)
        for v in tmp.data.vertices:
            for e in v.groups:
                if e.group == g.index:
                    a[hid[v.index]] = e.weight
        if a.any():
            H[g.name] = a
    me_t = tmp.data
    bpy.data.objects.remove(tmp); bpy.data.meshes.remove(me_t)
    arm_d = ba.data
    bpy.data.objects.remove(ba); bpy.data.armatures.remove(arm_d)
    print('RIG bone heat', len(H), 'bones')
    return H

OVERLAP = 0.08   # an unwelded body's shells closer than this at a join are tied together for the weights (m)

def overlap_edges(co, part_of, tails_of):
    """pairs of vertices on two parts that join (trunk to each arm, the head and each leg) lying within OVERLAP of
    each other: up to four per vertex, the nearest first"""
    from mathutils.kdtree import KDTree
    joins = {('torso', 'armL'), ('torso', 'armR'), ('torso', 'head'), ('torso', 'legL'), ('torso', 'legR')}
    joins |= {(b, a) for a, b in joins}
    kd = KDTree(len(co))
    for i, c in enumerate(co):
        kd.insert(c, i)
    kd.balance()
    out = []
    for i in range(len(co)):
        if tails_of[i]:
            continue
        k = 0
        for (_, j, d) in kd.find_n(co[i], 24):
            if d > OVERLAP or k >= 4:
                break
            if j > i and not tails_of[j] and (part_of[i], part_of[j]) in joins:
                out.append((i, j)); k += 1
    print('RIG shells tied where they overlap:', len(out), 'pairs')
    return np.array(out, dtype=int).reshape(-1, 2)

WELD_TOL = 0.0002   # the cut's two sides are the same points
SHOULDER_BLEND = 0.14   # over the surface either side of the cut round each shoulder (m)

def welded_body():
    """the parts as authored (arms hanging), welded along the cuts into one skin, weighted in that pose.
    Returns (body, weights, part of each vertex, whether the cuts closed into one skin)."""
    objs, lab, coT, grey_l, tail_l = [], [], [], [], []
    k0 = 0
    for n in ('torso', 'head', 'armL', 'armR', 'legL', 'legR'):
        me = _auth[n]
        A = np.array([v.co[:] for v in me.vertices])
        N = len(A)
        L = np.array([n] * N, dtype=object)
        T = A.copy()   # where each vertex is with the arms out in the T-pose (what the weights are measured on)
        if n in ('armL', 'armR'):
            M = np.array(_tpose[n])
            T = A @ M[:3, :3].T + M[:3, 3]
            if to_trunk.get(n):
                idx = np.array(to_trunk[n], dtype=int)
                L[idx] = 'torso'
                T[idx] = A[idx]
        if n == 'torso':
            for m in ('armL', 'armR'):
                if to_arm.get(m):
                    M = np.array(_tpose[m])
                    idx = np.array(to_arm[m], dtype=int)
                    L[idx] = m
                    T[idx] = A[idx] @ M[:3, :3].T + M[:3, 3]
        tl = np.array([''] * N, dtype=object)
        if n in ('torso', 'head'):
            for k in ('L', 'R'):
                g = parts[n].vertex_groups.get('tail_' + k)
                if g:
                    for v in parts[n].data.vertices:
                        if v.index < N and any(e.group == g.index and e.weight > 0.5 for e in v.groups):
                            tl[v.index] = k
        gr = {s: np.zeros(N, dtype=bool) for s in chain_info}
        for s, ci in chain_info.items():
            if legs[s] == n and len(ci['g']) == N:
                gr[s] = ci['g'].copy()
        o = bpy.data.objects.new('w_' + n, me)
        bpy.context.scene.collection.objects.link(o)
        at = me.attributes.new('oid', 'INT', 'POINT')
        at.data.foreach_set('value', np.arange(k0, k0 + N, dtype=np.int32))
        objs.append(o); lab.append(L); coT.append(T); grey_l.append(gr); tail_l.append(tl)
        k0 += N
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active
    me = body.data
    bm = bmesh.new()
    bm.from_mesh(me)
    n0 = len(bm.verts)
    # weld only parts that really join: the trunk to each arm, the head and each leg; long tails (North West) only to
    # each other and the head. Where a hood (Emo Bunny) or a tail lies against a sleeve or the back, Tripo fused the
    # surfaces; welded there they stretched into sheets as the arm or head moved
    lay = bm.verts.layers.int.get('oid')
    grp = np.concatenate(lab).astype(object)
    grp[np.concatenate(tail_l) != ''] = 'tail'
    for pair in (('torso', 'armL'), ('torso', 'armR'), ('torso', 'head'), ('torso', 'legL'), ('torso', 'legR'),
                 ('head', 'tail')):
        bm.verts.ensure_lookup_table()
        bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if grp[v[lay]] in pair], dist=WELD_TOL)
    # where such a fused join was left apart, each side is now open: close both (a sleeve with hair grown out of it
    # showed its inside, North West's arms raised), the cap taking the colours round its rim
    from mathutils.kdtree import KDTree
    bnd = [e for e in bm.edges if e.is_boundary]
    bv = list({v for e in bnd for v in e.verts})
    kd = KDTree(len(bv))
    for i, v in enumerate(bv):
        kd.insert(v.co, i)
    kd.balance()
    split = set()
    for v in bv:
        if any(bv[j] is not v and grp[bv[j][lay]] != grp[v[lay]] for (_, j, _) in kd.find_range(v.co, WELD_TOL)):
            split.add(v)
    seam = [e for e in bnd if e.verts[0] in split and e.verts[1] in split]
    capped = bmesh.ops.holes_fill(bm, edges=seam, sides=0)['faces'] if seam else []
    if capped:
        uvl = bm.loops.layers.uv.active
        for f in capped:   # facing the same way as the surface round it (a cap shares each rim edge, run backwards)
            for lp in f.loops:
                nb = [l for l in lp.edge.link_loops if l.face is not f and l.face not in capped]
                if nb:
                    if nb[0].vert is lp.vert:
                        f.normal_flip()
                    break
        for f in capped:
            for lp in f.loops:
                other = [l for l in lp.vert.link_loops if l.face not in capped]
                if other:
                    lp[uvl].uv = other[0][uvl].uv.copy()
        bmesh.ops.triangulate(bm, faces=capped)
    print('RIG fused joins left apart:', len(seam), 'open edges,', len(capped), 'caps')
    bm.to_mesh(me)
    bm.free()
    # does the cut close? open edges round the shoulders
    bm = bmesh.new(); bm.from_mesh(me)
    open_sh = {n: 0 for n in ('armL', 'armR')}
    for e in bm.edges:
        if e.is_boundary:
            for n in open_sh:
                if min((v.co - piv[n]).length for v in e.verts) < 0.45:
                    open_sh[n] += 1
    bm.free()
    print('RIG welded', n0, '->', len(me.vertices), 'verts; open edges round the shoulders', open_sh)
    closed = max(open_sh.values()) <= 30
    if not closed and 'torso' in _cores:
        # not one skin (Wednesday): her trunk is an open shell, so the closed core made for it above goes inside it
        # (as in the old T-pose rig): between the trouser legs and under the arms a gap shows cloth, not the inside
        c0, c1 = _cores['torso']
        cm = parts['torso'].data.copy()
        bmc = bmesh.new(); bmc.from_mesh(cm); bmc.verts.ensure_lookup_table()
        bmesh.ops.delete(bmc, geom=[v for v in bmc.verts if not (c0 <= v.index < c1)], context='VERTS')
        bmc.to_mesh(cm); bmc.free()
        N = len(cm.vertices)
        cm.attributes.new('oid', 'INT', 'POINT').data.foreach_set('value', np.arange(k0, k0 + N, dtype=np.int32))
        lab.append(np.array(['torso'] * N, dtype=object))
        coT.append(np.array([v.co[:] for v in cm.vertices]))
        tail_l.append(np.array([''] * N, dtype=object))
        grey_l.append({s: np.zeros(N, dtype=bool) for s in chain_info})
        k0 += N
        co_o = bpy.data.objects.new('core', cm)
        bpy.context.scene.collection.objects.link(co_o)
        bpy.ops.object.select_all(action='DESELECT')
        co_o.select_set(True); body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.join()
        me = body.data
        print('RIG the trunk core inside the open shell:', N, 'verts')
    nv = len(me.vertices)
    oid = np.zeros(nv, dtype=np.int32)
    me.attributes['oid'].data.foreach_get('value', oid)
    part_of = np.concatenate(lab)[oid]
    cT = np.concatenate(coT)[oid]
    tails_of = np.concatenate(tail_l)[oid]
    grey = {s: np.concatenate([g[s] for g in grey_l])[oid] for s in chain_info}
    co = np.array([v.co[:] for v in me.vertices])
    E = np.array([e.vertices[:] for e in me.edges], dtype=int)
    if not closed:
        # the cut doesn't close (Wednesday, 29 Nov: her parts are separate shells that overlap at the shoulders, waist
        # and neck, not one mesh cut up): still bound with the arms hanging, where the shells sit as modelled, and for
        # the weights each vertex is tied to the nearest few of the part it overlaps, so the overlapping shells blend
        # (and move) as one skin
        E = np.vstack([E, overlap_edges(co, part_of, tails_of)])
    # round each shoulder the 1v1 cut is no guide (North West's runs halfway down the arm, so her shoulder and upper
    # sleeve were in the torso part, followed the chest and turned inside out with the arms up): which vertices are
    # arm comes from Blender's bone heat on the welded skin with the arms' bones lying down the hanging arms, and near
    # the shoulders the weights are the heat's too. Heat follows the surface, so the side of the body under a hanging
    # arm stays with the body.
    H = heat_weights(body)
    if not H:
        H = heat_weights(body, ((part_of == 'torso') | (part_of == 'armL') | (part_of == 'armR')) & (tails_of == ''))
    trunk = (part_of == 'torso') | (part_of == 'armL') | (part_of == 'armR')
    for s, n in arms.items():
        ha = sum(H.get(s + k, 0) for k in ('Arm', 'ForeArm', 'Hand'))
        if not hasattr(ha, '__len__'):
            continue
        hs = sum(H.get(k, 0) for k in ('Spine', 'Spine1', 'Spine2', 'Hips', 'Neck'))
        # only the upper arm by the shoulder: lower down, jacket fronts and hood strings hanging by the hands take
        # the forearm's heat (Emo Bunny) and must stay with the body
        jb = np.array((_tpose[n].inverted() @ J[s + 'Arm'])[:])
        near = np.linalg.norm(co - jb, axis=1) < 0.6
        to_a = trunk & (part_of != n) & (tails_of == '') & near & (ha > 0.5)
        to_t = (part_of == n) & (ha < 0.2) & (hs > 0.6)
        M = np.array(_tpose[n])
        part_of[to_a] = n
        cT[to_a] = co[to_a] @ M[:3, :3].T + M[:3, 3]
        part_of[to_t] = 'torso'
        cT[to_t] = co[to_t]
        print('RIG by bone heat', n, int(to_a.sum()), 'verts to the arm,', int(to_t.sum()), 'to the trunk')
    # stray bits the 1v1 cut left in the wrong part (a patch of Raven's coat in the arm part tore out of the coat as
    # the arm swung; chips of Emo Bunny's hood in the arm part, wisps of North West's hair in the trunk floated off):
    # any patch of a part not joined to that part's main piece takes the part round it, or if it is a loose piece,
    # the part of whatever is nearest
    key = np.array([p + '|' + t for p, t in zip(part_of, tails_of)], dtype=object)
    par = np.arange(nv)
    def find(i):
        while par[i] != i:
            par[i] = par[par[i]]
            i = par[i]
        return i
    same = key[E[:, 0]] == key[E[:, 1]]
    for i, j in E[same]:
        a_, b_ = find(i), find(j)
        if a_ != b_:
            par[a_] = b_
    root = np.array([find(i) for i in range(nv)])
    biggest = {}
    for r_, c_ in zip(*np.unique(root, return_counts=True)):
        k = key[r_]
        if c_ > biggest.get(k, (0, -1))[0]:
            biggest[k] = (c_, r_)
    from mathutils.kdtree import KDTree
    kd = KDTree(nv)
    for i in range(nv):
        kd.insert(co[i], i)
    kd.balance()
    moved = 0
    cross = E[~same]
    for r_ in (np.unique(root) if closed else []):   # a body of separate shells (Wednesday): each shell is a piece
        k = key[r_]                                   # of its own on purpose (and the trunk's core too)
        if k.split('|')[1]:
            continue   # long tails keep what they are
        if biggest[k][1] == r_:
            continue
        idx = np.nonzero(root == r_)[0]
        inside = np.zeros(nv, dtype=bool); inside[idx] = True
        nb = np.concatenate([cross[inside[cross[:, 0]], 1], cross[inside[cross[:, 1]], 0]])
        if len(nb):
            votes = key[nb]
        else:
            votes = []
            for i in idx[::max(1, len(idx) // 20)]:
                for (_, j, _) in kd.find_n(co[i], 12):
                    if not inside[j]:
                        votes.append(key[j]); break
        if not len(votes):
            continue
        vals, cnt = np.unique(np.array(votes, dtype=object), return_counts=True)
        new = vals[np.argmax(cnt)]
        if new == k:
            continue
        p_new, t_new = new.split('|')
        part_of[idx] = p_new
        tails_of[idx] = t_new
        if p_new in ('armL', 'armR'):
            M = np.array(_tpose[p_new])
            cT[idx] = co[idx] @ M[:3, :3].T + M[:3, 3]
        else:
            cT[idx] = co[idx]
        moved += len(idx)
    print('RIG stray bits moved to the part round them:', moved, 'verts')
    W = part_weights(cT, part_of)
    hair_weights(W, cT, part_of)
    chain_weights(W, cT, part_of, grey)
    tail_weights(W, cT, {k: np.nonzero(tails_of == k)[0] for k in tail_info})
    upper = [b for b in H if b.startswith('Spine') or b == 'Neck' or any(b == s + k for s in ('Left', 'Right')
                                                                         for k in ('Shoulder', 'Arm', 'ForeArm'))]
    if upper:
        Hm = np.stack([H[b] for b in upper], 1)
        tot = Hm.sum(1)
        own = ((part_of == 'torso') | (part_of == 'armL') | (part_of == 'armR')) & (tails_of == '') & (tot > 0.5)
        r = np.zeros(nv)
        for s, n in arms.items():
            jb = np.array((_tpose[n].inverted() @ J[s + 'Arm'])[:])   # the shoulder joint, arm hanging
            r = np.maximum(r, ss((0.55 - np.linalg.norm(co - jb, axis=1)) / 0.2))
        r = r * own
        Hm = Hm / np.maximum(tot, 1e-9)[:, None]
        for k in list(W.keys()):
            W[k] = W[k] * (1 - r)
        for j, b in enumerate(upper):
            W.setdefault(b, np.zeros(nv))
            W[b] = W[b] + Hm[:, j] * r
        print('RIG bone heat round the shoulders on', int((r > 0.01).sum()), 'verts')
    # the shoulders: across the cut round each arm the weights are smoothed over the surface, so the chest, the top
    # of the shoulder and the sleeve stretch as one skin (the arm's own side stays the arm's further out)
    is_arm = (part_of == 'armL') | (part_of == 'armR')
    is_tor = part_of == 'torso'
    cut = (is_arm[E[:, 0]] & is_tor[E[:, 1]]) | (is_tor[E[:, 0]] & is_arm[E[:, 1]])
    seeds = np.unique(E[cut].ravel())
    zone = geodesic(co, E, seeds, SHOULDER_BLEND) <= SHOULDER_BLEND
    relax(W, E, zone, 300)
    # the other cuts (neck, hips, a piece moved to another part) where the weights still jump from one side to the
    # other: a narrow blend so nothing there can open either (only across a cut: the chains hang free on purpose)
    names = list(W.keys())
    M = np.stack([W[k] for k in names], 1)
    jump = (np.abs(M[E[:, 0]] - M[E[:, 1]]).sum(1) > 0.3) & (part_of[E[:, 0]] != part_of[E[:, 1]])
    seeds2 = np.unique(E[jump].ravel())
    zone2 = (geodesic(co, E, seeds2, 0.05) <= 0.05) & ~zone if len(seeds2) else np.zeros(nv, dtype=bool)
    if zone2.any():
        relax(W, E, zone2, 60)
    print('RIG shoulder blend', int(zone.sum()), 'verts from', len(seeds), 'on the cut; other seams', int(zone2.sum()), 'verts')
    write_groups(body, W, most=4)
    if me.attributes.get('oid'):
        me.attributes.remove(me.attributes['oid'])
    for o in parts.values():
        bpy.data.objects.remove(o)
    return body, W, part_of, closed

body, W, part_of, welded = welded_body()
body.name = 'Body'
me = body.data
nv = len(me.vertices)
body.parent = rig
mod = body.modifiers.new('Armature', 'ARMATURE')
mod.object = rig

# normalise
bpy.context.view_layer.objects.active = body
bpy.ops.object.vertex_group_normalize_all(lock_active=False)

print('RIG verts', nv, 'welded', welded, 'bones', len(arm_data.bones))
print('RIG joints', {k: tuple(round(c, 3) for c in v) for k, v in J.items()})
print('RIG arms', arm_info)
print('RIG legs', leg_info)
print('RIG hair verts', int((W['Hair'] > 0.05).sum()), 'chains', {s: int((W[s + 'Chain'] > 0.05).sum()) for s in chain_info})

# the bind pose: welded, the mesh keeps its arms hanging as authored while the skeleton's rest stays the T-pose the
# clips were made on, so each arm's bones are bound turned back down by the same turn (reskin.py puts this into the
# game file's inverse bind matrices; Blender's own preview of the .blend is wrong at the arms for a welded body)
import json
bind = {'welded': welded, 'hanging': True, 'arms': {}}
if True:
    for s, n in arms.items():
        bind['arms'][s] = {'bones': [s + 'Arm', s + 'ForeArm', s + 'Hand'],
                           'tpose': [list(r) for r in _tpose[n]]}   # Blender coords: authored -> T-pose
with open(dst[:-4] + '_bind.json', 'w') as f:
    json.dump(bind, f, indent=1)

bpy.ops.wm.save_as_mainfile(filepath=blend_out)
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_skins=True, export_animations=False,
                          export_yup=True, export_apply=False)
print('RIG wrote', dst)
