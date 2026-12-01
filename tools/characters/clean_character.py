"""Clean up a game character: a rigid face, the head turning at the chin, a fringe that leaves the eyes clear, and
looping clips that join.

python clean_character.py <1v1 model .glb> <collection/characters/<id>/<id>.glb> [<out.glb>]
(plain Python 3 with numpy; Pillow to read the texture)

Works on the game file as it is (skeleton, clips and material kept), so it needs neither Blender nor the Mixamo
files. Run it after reskin.py (step 7 in the README); run on a file it has cleaned, it changes nothing more.

What it does (Pete, 30 Nov: Wednesday missing an eye, faces deformed; "favour simple smoothness over complexity"):
- Looping clips start at their first key and their ends meet (clean_loops below).
- The head is one rigid piece. Every vertex of the 1v1 model's head part from just under the chin up moves with the
  Head bone only (its share of the swaying Hair bones is kept). Before, the rig put the neck at the top of the 1v1
  torso part, and where that part reaches high (Kitty's hair, Puffa's collar, Raven's coat) the Head bone sat at eye
  height: the face below it followed the neck and the chest, so it bent and tore when the head turned.
- For those characters the Neck and Head bones are moved down so the head turns just above the chin. The clips only
  turn those bones, so they play as before.
- A fringe hanging over an eye the 1v1 portrait shows (FRINGE below) is shortened until the eye is clear.
"""
import sys, json, struct, os
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from reskin import read_glb, accessor, skinned_node, mat4, CT, NC

HAIR = ('Hair', 'HairL', 'HairR')
CHAINS = ('LeftChain', 'RightChain')
MOUTH_FLAT = ('emobunny', 'glitch', 'puffa', 'toxic')   # mouths sculpted into the 1v1 model that light as torn
COLLAR_ON_CHEST = ('puffa', 'northwest')  # a collar, headphones or hoodie strings that the rig shared with the head
HAIR_ON_ARMS = ('raven',)    # locks of hair in the 1v1 arm parts, the same colour as the coat (found by their shape)
HAND_MIN = 0.05              # a wrist joint this far or more from the middle of the wrist is moved into it
HAIR_OFF_ARMS = ('kitty',)   # long hair in the 1v1 torso part that lies over the arms, in a colour the sleeves don't have
CHIN_UP = 0.02        # the Head bone sits this far above the chin (model units; the models are about 3 tall)
EYE_DOWN = 0.30       # ... but no more than this under the eyes
EYE_NEAR = 0.20       # a Head bone less than this under the eyes is too high: those are the ones moved
NECK_BAND = 0.10      # below the chin the head part blends into what it had (hanging hair, the neck stub) over this
TWIST_ENDS = 0.1      # an arm segment's first and last tenth take none and all of its roll; between, it grows evenly
HIPS_MIN = 0.12      # a Hips bone this far or more under the top of the legs is moved up to it
MOVE_MIN = 0.05      # the bones only move if the Head bone is more than this above where it should be
# eyes (index in the game json's _eyes.eyes) that the 1v1 portrait shows but the model's fringe hangs over
FRINGE = {'wednesday': [1], 'lilpink': [1]}
EYE_HALF_H = 0.034    # half the height of an eye on the face
FRINGE_CLEAR = 0.022  # the fringe ends this far above the top of the eye
FRINGE_TOP = 0.34     # hair this far above the eye and higher stays where it is


def ss(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def quad(Q):
    """rows for fitting z = a + bx + cy + dx^2 + ey^2 + fxy (a face's front is that smooth)"""
    return np.stack([np.ones(len(Q)), Q[:, 0], Q[:, 1], Q[:, 0] ** 2, Q[:, 1] ** 2, Q[:, 0] * Q[:, 1]], 1)


class Glb:
    """a GLB whose accessors can be rewritten (same count and type) and saved"""
    def __init__(self, path):
        self.js, bn = read_glb(path)
        self.bn = bytearray(bn)

    def get(self, i):
        return accessor(self.js, bytes(self.bn), i)

    def put(self, i, arr):
        a = self.js['accessors'][i]
        dt = np.dtype(CT[a['componentType']])
        n = NC[a['type']]
        arr = np.ascontiguousarray(np.asarray(arr).reshape(a['count'], n).astype(dt))
        bv = self.js['bufferViews'][a['bufferView']]
        start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        stride = bv.get('byteStride', dt.itemsize * n)
        if stride == dt.itemsize * n:
            self.bn[start:start + arr.nbytes] = arr.tobytes()
        else:
            for k in range(a['count']):
                self.bn[start + k * stride:start + k * stride + dt.itemsize * n] = arr[k].tobytes()
        if 'min' in a:
            a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()

    def add(self, like, arr):
        """a new accessor shaped like accessor `like`, holding arr (for data another user of `like` must not see change)"""
        a = {k: v for k, v in self.js['accessors'][like].items() if k not in ('bufferView', 'byteOffset', 'min', 'max', 'sparse')}
        arr = np.ascontiguousarray(np.asarray(arr).reshape(-1, NC[a['type']]).astype(CT[a['componentType']]))
        self.bn += b'\0' * (-len(self.bn) % 4)
        self.js['bufferViews'].append({'buffer': 0, 'byteOffset': len(self.bn), 'byteLength': arr.nbytes})
        self.bn += arr.tobytes()
        a['bufferView'] = len(self.js['bufferViews']) - 1
        a['count'] = int(arr.shape[0])
        if 'min' in self.js['accessors'][like]:
            a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
        self.js['accessors'].append(a)
        return len(self.js['accessors']) - 1

    def save(self, path):
        self.js['buffers'] = [{'byteLength': len(self.bn)}]
        jb = json.dumps(self.js, separators=(',', ':')).encode()
        jb += b' ' * (-len(jb) % 4)
        bn = bytes(self.bn) + b'\0' * (-len(self.bn) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(jb) + 8 + len(bn)))
            f.write(struct.pack('<II', len(jb), 0x4E4F534A)); f.write(jb)
            f.write(struct.pack('<II', len(bn), 0x004E4942)); f.write(bn)


def source_parts(path):
    S, sb = read_glb(path)
    parts = {}
    for nd in S['nodes']:
        if 'mesh' in nd:
            M = mat4(S, nd)
            Q = np.vstack([accessor(S, sb, p['attributes']['POSITION']).astype(float) for p in S['meshes'][nd['mesh']]['primitives']])
            parts[nd['name']] = (M[:3, :3] @ Q.T).T + M[:3, 3]
    return parts


def in_part(P, Q, tol=2e-4):
    """which rows of P are a vertex of Q (the game body keeps the 1v1 positions)"""
    key = lambda A: {tuple(r) for r in np.round(A / tol).astype(np.int64)}
    qs = set()
    for d in ((0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):   # rounding either way
        qs |= {tuple(np.add(r, d)) for r in np.round(Q / tol).astype(np.int64)}
    return np.array([tuple(r) in qs for r in np.round(P / tol).astype(np.int64)])


def skin_mask(g, prim, eyed, tol=0.12):
    """which vertices are skin: their colour in the texture against the skin under the eyes (needs Pillow; None without)"""
    try:
        from PIL import Image
        import io
    except ImportError:
        print('HEAD (no Pillow: the face is taken to be all in the head part)')
        return None, None
    js = g.js
    if 'uv' not in eyed:
        return None, None
    mat = js['materials'][prim['material']]
    im = js['images'][js['textures'][mat['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    bv = js['bufferViews'][im['bufferView']]
    o = bv.get('byteOffset', 0)
    img = np.asarray(Image.open(io.BytesIO(bytes(g.bn[o:o + bv['byteLength']]))).convert('RGB')).astype(float) / 255.0
    h, w = img.shape[:2]
    UV = g.get(prim['attributes']['TEXCOORD_0']).astype(float)
    col = img[np.clip((UV[:, 1] % 1.0) * h, 0, h - 1).astype(int), np.clip((UV[:, 0] % 1.0) * w, 0, w - 1).astype(int)]
    su, sv = eyed['uv']
    ref = img[int(np.clip(sv * h, 0, h - 1)), int(np.clip(su * w, 0, w - 1))]
    return col, np.linalg.norm(col - ref, axis=1) < tol


def world_mats(js):
    parent = {}
    for i, nd in enumerate(js['nodes']):
        for c in nd.get('children', []):
            parent[c] = i
    W = {}
    def w(i):
        if i not in W:
            L = mat4(js, js['nodes'][i])
            W[i] = (w(parent[i]) @ L) if i in parent else L
        return W[i]
    for i in range(len(js['nodes'])):
        w(i)
    return W, parent


def hits(o, d, T):
    e1 = T[:, 1] - T[:, 0]; e2 = T[:, 2] - T[:, 0]
    p = np.cross(d, e2)
    det = (e1 * p).sum(1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    tv = o - T[:, 0]
    u = (tv * p).sum(1) * inv
    q = np.cross(tv, e1)
    v = (q * d).sum(1) * inv
    t = (e2 * q).sum(1) * inv
    return ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4) & (t < 1.0)


def eye_seen(P, I, e, pitch_deg=0.0, yaw_deg=0.0):
    """how much of an eye shows from in front (0..1): rays from a camera 6.6 units off to 15 points over the eye"""
    e = np.asarray(e, float)
    a, b = np.radians(yaw_deg), np.radians(pitch_deg)
    cam = np.array([0.0, e[1], e[2]]) + np.array([np.sin(a) * np.cos(b), np.sin(b), np.cos(a) * np.cos(b)]) * 6.6
    T = P[I]
    T = T[T[:, :, 1].max(1) > e[1] - 0.3]
    seen = 0
    for dx in (-0.018, 0.0, 0.018):
        for dy in (-0.03, -0.015, 0.0, 0.015, 0.03):
            tgt = e + np.array([dx, dy, 0.012])
            seen += 0 if hits(cam, tgt - cam, T).any() else 1
    return seen / 15.0


def worst_seen(P, I, e):
    return min(eye_seen(P, I, e, p, y) for p, y in ((0, 0), (10, 0), (-6, 0), (0, 12), (0, -12)))


def qmul(a, b):
    """quaternion product, (x, y, z, w) rows"""
    ax, ay, az, aw = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    bx, by, bz, bw = b[..., 0], b[..., 1], b[..., 2], b[..., 3]
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def clean_loops(g, meta):
    """Looping clips that join. retarget.py keys each clip from frame 1 to its last frame, and a Mixamo loop's last
    frame is its first again: played round, the clip stood on that pose for the empty frame before its first key (a
    hitch in every stride). Each looping clip now starts at its first key, so its last key runs straight into its
    first. Where a loop's last pose isn't its first (the crawl, a few strafes and dances), the difference is eased
    in over the clip's last frames, so it joins without a jump."""
    js = g.js
    shifted = eased = 0
    worst = 0.0
    for an in js.get('animations', []):
        if not meta.get(an['name'], {}).get('loop'):
            continue
        ins = sorted({sm['input'] for sm in an['samplers']})
        t0 = min(float(g.get(i).ravel()[0]) for i in ins)
        if t0 > 1e-4:
            new_in = {i: g.add(i, g.get(i).astype(np.float64) - t0) for i in ins}   # (inputs can be shared with other clips)
            for sm in an['samplers']:
                sm['input'] = new_in[sm['input']]
            shifted += 1
        did = False
        for ch in an['channels']:
            sm = an['samplers'][ch['sampler']]
            path = ch['target']['path']
            if path not in ('rotation', 'translation') or sm.get('interpolation', 'LINEAR') != 'LINEAR':
                continue
            v = g.get(sm['output']).astype(float)
            n = len(v)
            if n < 6:
                continue
            m = min(8, n // 3)                      # the frames the difference is spread over
            w = ss(np.arange(1, m + 1) / m)[:, None]
            if path == 'rotation':
                a, b = v[-1], v[0] if (v[0] * v[-1]).sum() >= 0 else -v[0]
                gap = 2 * np.degrees(np.arccos(np.clip(abs(float((a * b).sum())), 0, 1)))
                if gap < 0.2:
                    continue
                worst = max(worst, gap)
                # the turn from the last pose to the first, applied by degrees to the last m keys
                d = qmul(b[None], a[None] * np.array([-1, -1, -1, 1.0]))[0]
                d = d if d[3] >= 0 else -d
                ang = 2 * np.arccos(np.clip(d[3], -1, 1))
                axis = d[:3] / max(np.linalg.norm(d[:3]), 1e-12)
                part = np.concatenate([axis[None] * np.sin(ang * w / 2), np.cos(ang * w / 2)], 1)
                v[-m:] = qmul(part, v[-m:])
                v[-m:] /= np.linalg.norm(v[-m:], axis=1)[:, None]
            else:
                gap = float(np.linalg.norm(v[0] - v[-1]))
                if gap < 1e-4:
                    continue
                v[-m:] += (v[0] - v[-1])[None] * w
            sm['output'] = g.add(sm['output'], v)
            did = True
        eased += 1 if did else 0
    print(f'CLIPS {shifted} looping clips now start at their first key; {eased} whose ends did not meet were eased to join (the biggest turn {worst:.1f} degrees)')


def main(src_p, game_p, out_p=None):
    out_p = out_p or game_p
    cid = os.path.splitext(os.path.basename(game_p))[0]
    g = Glb(game_p)
    js = g.js
    n = skinned_node(js)
    sk = js['skins'][js['nodes'][n]['skin']]
    joints = sk['joints']
    names = [js['nodes'][j]['name'] for j in joints]
    prims = js['meshes'][js['nodes'][n]['mesh']]['primitives']
    assert len(prims) == 1, 'one body expected'
    at = prims[0]['attributes']
    P = g.get(at['POSITION']).astype(float)
    J = g.get(at['JOINTS_0']).astype(int)
    Wa = js['accessors'][at['WEIGHTS_0']]
    wscale = {5126: 1.0, 5121: 255.0, 5123: 65535.0}[Wa['componentType']]
    W4 = g.get(at['WEIGHTS_0']).astype(float) / wscale
    nv = len(P)
    full = np.zeros((nv, len(names)))
    for c in range(J.shape[1]):
        np.add.at(full, (np.arange(nv), J[:, c]), W4[:, c])
    full /= np.maximum(full.sum(1), 1e-9)[:, None]
    parts = source_parts(src_p)
    head = in_part(P, parts['head'])
    print(f'HEAD {cid}: {int(head.sum())} of {nv} vertices are the 1v1 head part ({len(parts["head"])} there)')
    ibm = g.get(sk['inverseBindMatrices']).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
    hi, ni = names.index('Head'), names.index('Neck')
    head_y = float(np.linalg.inv(ibm[hi])[1, 3])
    meta_p = os.path.splitext(game_p)[0] + '.json'
    eyed = json.load(open(meta_p, encoding='utf-8-sig')).get('_eyes', {})
    eyes = [e['pos'] for e in eyed.get('eyes', [])]
    eye_y = float(np.mean([e[1] for e in eyes])) if eyes else head_y + 0.3
    eye_z = float(np.mean([e[2] for e in eyes])) if eyes else 0.3

    # ---- the chin: the lowest point of the front of the head near the middle (not hair hanging at the sides)
    hp = P[head]
    front = hp[(np.abs(hp[:, 0]) < 0.2) & (hp[:, 2] > 0.1)]
    chin = float(front[:, 1].min())

    # ---- a face the 1v1 cut runs through (Kitty, Puffa: the mouth and chin are in the torso part): the skin of the
    # face below the head part joins the head. Skin is told by its colour in the texture, on the front of the head
    # under the eyes; from there it spreads over the skin it touches (the jaw), never below the chin it found.
    I = g.get(prims[0]['indices']).ravel().astype(int).reshape(-1, 3)
    col, skin = skin_mask(g, prims[0], eyed)
    if skin is not None and eyes:
        slab = (P[:, 2] > eye_z - 0.12) & (np.abs(P[:, 0]) < 0.35) & (P[:, 1] > eye_y - 0.45) & (P[:, 1] < eye_y)
        seed = slab & skin & ~head
        if seed.sum() >= 8:
            chin_face = float(P[seed, 1].min())
            # vertices at the same place are one (the file splits them along texture seams)
            _, same = np.unique(np.round(P / 2e-4).astype(np.int64), axis=0, return_inverse=True)
            same = same.ravel()
            tri = same[I]
            ok_place = (P[:, 1] >= chin_face - 1e-4) & (P[:, 1] < eye_y + 0.1)
            in_set = np.zeros(same.max() + 1, bool)
            in_set[same[seed]] = True
            can = np.zeros(same.max() + 1, bool)
            can[same[skin & ok_place & ~head]] = True
            grew = True
            while grew:   # over the skin it touches
                t_in = in_set[tri].any(1)
                new = np.zeros_like(in_set)
                new[tri[t_in].ravel()] = True
                new &= can & ~in_set
                grew = bool(new.any())
                in_set |= new
            # and the drawn mouth: dark vertices on the front of the face touching that skin
            canf = np.zeros(same.max() + 1, bool)
            canf[same[slab & ok_place & ~head]] = True
            t_in = in_set[tri].any(1)
            ring = np.zeros_like(in_set)
            ring[tri[t_in].ravel()] = True
            in_set |= ring & canf
            extra = in_set[same] & ~head
            # and whatever else of the torso part lies in the face's own surface there: the colour test misses the
            # drawn mouth's dark vertices and shaded skin, and those stayed on the neck (Puffa's lip tore away
            # from his smile, 30 Nov). The face is a smooth sheet: fitted through its skin, then anything within
            # 3.5 cm of it from the chin up belongs to it (a collar or headphones stand well off it).
            wide = (P[:, 2] > eye_z - 0.12) & (np.abs(P[:, 0]) < 0.3) & (P[:, 1] > eye_y - 0.45) & (P[:, 1] < eye_y + 0.1)
            fs = wide & (head | extra) & skin
            if fs.sum() >= 12:
                res = P[:, 2] - quad(P) @ np.linalg.lstsq(quad(P[fs]), P[fs, 2], rcond=None)[0]
                extra |= ~head & wide & (np.abs(res) < 0.035) & (P[:, 1] >= chin_face - 0.02)
            print(f'HEAD {cid}: the face runs below the 1v1 head part: {int(extra.sum())} vertices of skin down to {chin_face:.3f} join the head')
            head = head | extra
            chin = min(chin, chin_face)
    # the head turns just above the chin. Hair hanging in front can pass for a chin, so never lower than EYE_DOWN
    # under the eyes; and only the heads whose bone sits close under the eyes (or above them) are moved.
    want_y = max(chin + CHIN_UP, eye_y - EYE_DOWN)
    drop = head_y - want_y
    high = eye_y - head_y < EYE_NEAR
    print(f'HEAD {cid}: chin {chin:.3f}, eyes {eye_y:.3f}, Head bone at {head_y:.3f}' + (f', should be about {want_y:.3f}' if high else ''))

    # ---- the Neck and Head bones down to the chin (both by the same amount, so the head's own offset is unchanged)
    if high and drop > MOVE_MIN:
        Wm, parent = world_mats(js)
        for k in (ni, hi) + tuple(names.index(h) for h in HAIR if h in names):
            assert np.abs(np.linalg.inv(ibm[k]) - Wm[joints[k]]).max() < 1e-3, names[k] + ': bind and rest differ'
        T = np.eye(4); T[1, 3] = -drop
        moved = {}   # node -> its new local translation
        nn, hn = joints[ni], joints[hi]
        Ln = np.linalg.inv(Wm[parent[nn]]) @ T @ Wm[nn]
        moved[nn] = Ln[:3, 3]
        for c in js['nodes'][hn].get('children', []):   # what hangs off the head (hair bones, the head's end) stays put
            Lc = np.linalg.inv(T @ Wm[hn]) @ Wm[c]
            moved[c] = Lc[:3, 3]
        olds = {}
        for node, t in moved.items():
            nd = js['nodes'][node]
            assert 'matrix' not in nd
            olds[node] = np.array(nd.get('translation', [0, 0, 0]), float)
            nd['translation'] = [float(x) for x in t]
        for k in (ni, hi):
            ibm[k] = np.linalg.inv(T @ np.linalg.inv(ibm[k]))
        g.put(sk['inverseBindMatrices'], ibm.transpose(0, 2, 1).reshape(-1, 16))
        # the clips key every bone's place too (always its rest place): move those keys with the bones
        users = {}
        for an in js.get('animations', []):
            for ch in an['channels']:
                if ch['target']['path'] == 'translation':
                    users.setdefault(an['samplers'][ch['sampler']]['output'], set()).add(ch['target']['node'])
        done = 0
        for acc, nodes in users.items():
            hit = nodes & set(moved)
            if not hit:
                continue
            assert len(nodes) == 1, 'a translation track shared between bones'
            node = next(iter(nodes))
            v = g.get(acc).astype(float)
            assert np.abs(v - olds[node]).max() < 1e-3, js['nodes'][node]['name'] + ' moves in a clip'
            g.put(acc, np.tile(moved[node], (len(v), 1)))
            done += 1
        print(f'HEAD {cid}: Neck and Head bones down {drop:.3f} (Head now {want_y:.3f}); {done} clip tracks moved with them')
    else:
        print(f'HEAD {cid}: bones left where they are')
        want_y = head_y

    # ---- the Hips bone up to the top of the legs. The rig put it at the bottom of the 1v1 torso part, and under a long
    # coat or hoodie that is well below where the legs join (Raven 0.24, North West 0.26 of a body 3 tall): every tilt
    # of the hips in a clip then swung the whole upper body about a point down by the knees, so the head bobbed and
    # swayed more than the clip's (the worst head bob in the gun run, 30 Nov review). What hangs off the Hips stays
    # where it is; the clips' keys for where the Hips are move up with the bone.
    pi = names.index('Hips')
    Wm, parent = world_mats(js)
    leg_y = float(np.mean([np.linalg.inv(ibm[names.index(nm)])[1, 3] for nm in ('LeftUpLeg', 'RightUpLeg')]))
    hips_y = float(np.linalg.inv(ibm[pi])[1, 3])
    lift = leg_y - hips_y
    if lift > HIPS_MIN:
        pn = joints[pi]
        assert np.abs(np.linalg.inv(ibm[pi]) - Wm[pn]).max() < 1e-3, 'Hips: bind and rest differ'
        T = np.eye(4); T[1, 3] = lift
        new_local = {pn: ((np.linalg.inv(Wm[parent[pn]]) if pn in parent else np.eye(4)) @ T @ Wm[pn])[:3, 3]}
        for c in js['nodes'][pn].get('children', []):
            new_local[c] = (np.linalg.inv(T @ Wm[pn]) @ Wm[c])[:3, 3]
        shift = {}
        for node, t in new_local.items():
            nd = js['nodes'][node]
            assert 'matrix' not in nd
            shift[node] = t - np.array(nd.get('translation', [0, 0, 0]), float)
            nd['translation'] = [float(x) for x in t]
        ibm[pi] = np.linalg.inv(T @ np.linalg.inv(ibm[pi]))
        g.put(sk['inverseBindMatrices'], ibm.transpose(0, 2, 1).reshape(-1, 16))
        users = {}
        for an in js.get('animations', []):
            for ch in an['channels']:
                if ch['target']['path'] == 'translation':
                    users.setdefault(an['samplers'][ch['sampler']]['output'], set()).add(ch['target']['node'])
        done = 0
        for acc, nodes in users.items():
            if not (nodes & set(shift)):
                continue
            assert len(nodes) == 1, 'a translation track shared between bones'
            g.put(acc, g.get(acc).astype(float) + shift[next(iter(nodes))])
            done += 1
        print(f'BODY {cid}: Hips bone up {lift:.3f} to the top of the legs ({leg_y:.3f}); {done} clip tracks moved with it')

    # ---- a rigid head: the head part from the chin up is all Head (and what sways with the hair bones)
    hair_ix = [names.index(h) for h in HAIR if h in names]
    k_head = ss((P[:, 1] - (chin - NECK_BAND)) / NECK_BAND) * head
    hair = full[:, hair_ix].sum(1) if hair_ix else np.zeros(nv)
    other = full.copy()
    other[:, hair_ix + [hi]] = 0.0
    osum = other.sum(1)
    was_loose = int((head & (P[:, 1] >= chin) & (osum > 0.02)).sum())
    lone = (osum < 1e-6)
    other[lone, ni] = 1.0   # all head before: under the chin it shares with the neck
    other /= np.maximum(other.sum(1), 1e-9)[:, None]
    new = full.copy()
    m = head
    rest_share = (1.0 - hair[m])
    new[m] = other[m] * (rest_share * (1.0 - k_head[m]))[:, None]
    new[np.ix_(m, hair_ix)] = full[np.ix_(m, hair_ix)] if hair_ix else 0.0
    new[m, hi] = rest_share * k_head[m]
    new /= np.maximum(new.sum(1), 1e-9)[:, None]

    # ---- hair that hangs rides the head and its own bones, nothing else (30 Nov, second pass). The rig left North
    # West's tails with up to a third on the Neck and one lock wholly on it: when the hair bones swing or hang and the
    # neck doesn't, those pulled out into slivers (a thin strand by her shoulder in every pose, a sheet in the crouch).
    if hair_ix:
        hs = new[:, hair_ix].sum(1)
        sel = (hs >= 0.25) & (new[:, hair_ix + [hi]].sum(1) < 0.999)
        only = np.zeros_like(new)
        only[:, hair_ix + [hi]] = new[:, hair_ix + [hi]]
        new[sel] = only[sel] / only[sel].sum(1)[:, None]
        hv = np.nonzero(hs >= 0.5)[0]
        cand = np.nonzero(~head & (new[:, ni] > 0.5))[0]   # a lock the rig gave to the neck, lying in the hair
        moved_n = 0
        if len(hv) and len(cand):
            d = ((P[cand][:, None, :] - P[hv][None, :, :]) ** 2).sum(2)
            near = d.min(1) < 0.08 ** 2
            new[cand[near]] = new[hv[d.argmin(1)[near]]]
            moved_n = int(near.sum())
        if sel.any() or moved_n:
            print(f'BODY {cid}: {int(sel.sum())} hanging-hair vertices taken off the neck and body; {moved_n} stray ones off the neck')

    # ---- a collar or headphones round the neck stay on the chest (COLLAR_ON_CHEST): the rig shared them with the Head
    # (up to nine tenths), so with the head held level over a leaning chest they stretched into a slab under the chin
    # with the pale tee showing through as shards (Puffa, crouching and crawling). The neck's own skin keeps its blend.
    if cid in COLLAR_ON_CHEST and skin is not None:
        s2 = names.index('Spine2')
        sel = ~head & ~skin & (new[:, [hi, ni]].sum(1) > 0.0) & (new[:, hair_ix].sum(1) < 0.25 if hair_ix else True)
        new[sel, s2] += new[sel, hi] + new[sel, ni]
        new[sel, hi] = 0.0
        new[sel, ni] = 0.0
        print(f'BODY {cid}: {int(sel.sum())} collar vertices taken off the head and neck (they ride the chest)')

    # ---- the top of a stand-up collar that the 1v1 cut put in the head part rides the chest too (1 Dec: Puffa aiming
    # the SMG, jagged yellow spikes at the collar by his right shoulder). The 1v1 cut runs through his collar at 2.35:
    # its rolled top, round the back from one front point to the other (284 vertices, up to 2.50), is in the head part,
    # so the rigid-head rule gave it all to the Head. The collar under it rides the chest, and where it meets the
    # jacket's shoulders the rig gave it 0.5-0.8 of the Shoulder. Aiming, the head tips 32 degrees onto the stock and
    # the right Shoulder bone rolls 42 degrees about its own length (the jacket over it swings 0.3 back): the 93
    # triangles joining the rolled top to the collar under it were pulled to 3-22x, the spikes. Now the rolled top is
    # the chest's (easing into the Head over the 0.10 next to the neck's skin, inside the collar), and the jacket near
    # it gives up its share of the shoulder and arm: none within 0.08 of the rolled top, all it had from 0.25 on.
    if cid in ('puffa',) and col is not None:
        rim_band, d0, d1 = 0.10, 0.08, 0.25     # model units (the body is about 3 tall)
        h_i, s2 = names.index('Head'), names.index('Spine2')
        arm_ix = [k for k, nm in enumerate(names) if 'Shoulder' in nm or 'Arm' in nm]
        torso_m = in_part(P, parts['torso'])
        jc = np.median(col[torso_m & ~head & ~skin & (new[:, arm_ix].sum(1) > 0.3)], 0)   # the jacket's colour
        like = ((col @ jc) / np.maximum(np.linalg.norm(col, axis=1) * np.linalg.norm(jc), 1e-9) > 0.97) & (col.max(1) > 0.15) & ~skin
        rim = np.nonzero(head & like)[0]                    # the jacket's colour in the head part: the collar's top
        if len(rim):
            inner = np.nonzero(head & ~like & (P[:, 1] < P[rim, 1].max() + 0.1))[0]   # the neck and hair it meets
            k_rim = ss(np.sqrt(((P[rim][:, None, :] - P[inner][None, :, :]) ** 2).sum(2).min(1)) / rim_band)
            new[rim] = 0.0
            new[rim, h_i] = 1.0 - k_rim
            new[rim, s2] = k_rim
            near = np.nonzero(like & ~head)[0]
            dr = np.sqrt(((P[near][:, None, :] - P[rim][None, :, :]) ** 2).sum(2).min(1))
            near, cap = near[dr < d1], ss((dr[dr < d1] - d0) / (d1 - d0))   # the most of the shoulder and arm a vertex may keep
            share = new[near][:, arm_ix].sum(1)
            over = share > cap + 0.01
            near, f = near[over], (cap[over] / share[over])[:, None]
            new[near, s2] += share[over] - cap[over]
            new[np.ix_(near, arm_ix)] *= f
            head = head & ~like                             # (the collar's top is no longer counted as head below)
            print(f'BODY {cid}: {len(rim)} vertices of the collar\'s top in the 1v1 head part ride the chest; {len(near)} jacket vertices next to it give up shoulder')

    # ---- a collar that the 1v1 cut put in the head part blends into the chest (1 Dec, r10 review: Johnny Rotten's open
    # vest pulled into flat, creased dark planes across the chest, crouched and running). On him the 1v1 head part runs
    # down to the shoulders: it holds the whole of the vest's collar, from the cut (2.07-2.14) up to where it meets the
    # jaw (2.20), and `chin` above finds the bottom of that collar (2.08), not his chin (2.17). So the rigid-head rule
    # gave the collar to the Head while the vest under it rides the chest, and all of the head's turn against the chest
    # (60 degrees in the sneak, 40-50 running) fell on the one row of triangles under the collar, all the way round:
    # the lapels were dragged up to the chin as planes. Now the head part under the jaw blends by height: all Head at
    # the jaw, none a NECK_BAND lower, and the rest of each vertex is what the nearest vertex of the torso part has.
    # The face above the jaw stays one rigid piece. (The closing "face: Head + hair bones" line counts from `chin`, so
    # for him it now reports the collar's share, under 1.)
    jaw_y = {'johnnyrotten': 2.20}.get(cid)   # where the collar meets the jaw (model units; the body is about 3 tall)
    if jaw_y is not None:
        h_i = names.index('Head')
        hair_i = [names.index(h) for h in HAIR if h in names]
        k_jaw = ss((P[:, 1] - (jaw_y - NECK_BAND)) / NECK_BAND)
        sel = np.nonzero(head & (k_jaw < 1.0) & (new[:, hair_i].sum(1) < 0.25))[0]
        donor = np.nonzero(in_part(P, parts['torso']) & ~head)[0]
        if len(sel) and len(donor):
            d = ((P[sel][:, None, :] - P[donor][None, :, :]) ** 2).sum(2)
            body = new[donor[d.argmin(1)]].copy()
            body[:, h_i] = 0.0
            body[body.sum(1) < 1e-6, names.index('Spine2')] = 1.0
            body[(body < np.sort(body, 1)[:, -3:-2]) & (k_jaw[sel] > 0.002)[:, None]] = 0.0   # (the file keeps four bones a vertex: the Head and three of these)
            body /= body.sum(1)[:, None]
            new[sel] = body * (1.0 - k_jaw[sel])[:, None]
            new[sel, h_i] = k_jaw[sel]
            print(f'BODY {cid}: {len(sel)} vertices of the head part under the jaw ({jaw_y:.2f}: the collar, the neck) blended into the chest over {NECK_BAND:.2f}')

    # ---- the head's turn is spread below the cut (1 Dec, r10 review: Lil Pink crouched, a flat grey-white panel from
    # the chin to the chest). The head is one rigid piece down to the 1v1 cut between the head and torso parts, and
    # the torso part's vertices one edge under the cut had no Head at all, so the whole of the head's turn against the
    # chest (60 degrees in the sneak, 40-50 running) fell on one row of triangles all the way round. On her that row
    # is the strip of neck skin between the chin and the top's neckline (0.03 high, drawn out to 0.3: the panel), the
    # top of the two locks that hang over her shoulders (a kink) and her hair where it lies on her back. Each vertex of
    # the torso part now takes a share of the Head that falls off smoothly with its distance from the cut, down to
    # none at 0.20, so the neckline, the locks and the hair follow the head part of the way and nothing is drawn flat.
    if cid in ('lilpink',):
        spread_band = 0.20                    # model units (the body is about 3 tall)
        h_i = names.index('Head')
        torso_m = in_part(P, parts['torso'])
        cut = np.nonzero(head & torso_m)[0]   # the vertices both parts have: the cut
        sel = np.nonzero(torso_m & ~head)[0]
        if len(cut) and len(sel):
            d = np.sqrt(((P[sel][:, None, :] - P[cut][None, :, :]) ** 2).sum(2))
            k_cut = (1.0 - ss(d.min(1) / spread_band)) * new[cut[d.argmin(1)], h_i]
            sel, k_cut = sel[k_cut > 0.002], k_cut[k_cut > 0.002]   # (the rest of the body is left as it is)
            body = new[sel].copy()
            body[:, h_i] = 0.0
            body[body.sum(1) < 1e-6, names.index('Neck')] = 1.0
            body[body < np.sort(body, 1)[:, -3:-2]] = 0.0   # (the file keeps four bones a vertex: the Head and three of these)
            body /= body.sum(1)[:, None]
            new[sel] = body * (1.0 - k_cut)[:, None]
            new[sel, h_i] = k_cut
            print(f'BODY {cid}: {len(sel)} vertices of the torso part within {spread_band:.2f} of the cut take a share of the Head (the neck is spread, not one row of triangles)')

    # ---- trouser chains ride with the trousers (30 Nov review). They had bones of their own that swung on springs,
    # and what the rig took for chain was told by its grey colour vertex by vertex: parts of one link swung and parts
    # didn't, and Kitty's pale knee rips counted as chain and stayed with the thigh when the knee bent. Either way
    # the links sheared into spikes whenever a leg lifted. Each chain vertex now takes the weights of the trouser
    # right under it.
    chain_ix = [names.index(c) for c in CHAINS if c in names]
    if chain_ix:
        cw = new[:, chain_ix].sum(1)
        sel = np.nonzero(cw > 0.02)[0]
        leg_ix = [k for k, nm in enumerate(names) if nm == 'Hips' or 'Leg' in nm or 'Foot' in nm or 'Toe' in nm]
        donor = np.nonzero((cw < 1e-3) & (new[:, leg_ix].sum(1) > 0.95))[0]
        if len(sel) and len(donor):
            d = ((P[sel][:, None, :] - P[donor][None, :, :]) ** 2).sum(2)
            new[sel] = new[donor[d.argmin(1)]]
            print(f'BODY {cid}: {len(sel)} chain vertices now move with the trousers under them')

    # ---- long hair that lies over the arms stays with the body (HAIR_OFF_ARMS): the rig's arm weights took the hair
    # resting on the shoulders with them, and a raised arm pulled it out into a sheet
    if cid in HAIR_OFF_ARMS and col is not None:
        arm_ix = [k for k, nm in enumerate(names) if nm.endswith(('Arm', 'Hand'))]
        torso_only = in_part(P, parts['torso']) & ~head
        beside = torso_only & (P[:, 1] > eye_y - 0.25) & ~skin        # what the torso part has up beside the face: hair
        if beside.sum() >= 30:
            hc = np.median(col[beside], 0)
            hairy = torso_only & (np.linalg.norm(col - hc, axis=1) < 0.12)
            aw = new[:, arm_ix].sum(1)
            sel = np.nonzero(hairy & (aw > 0.02))[0]
            donor = np.nonzero(hairy & (aw < 0.02))[0]
            if len(sel) and len(donor):
                d = ((P[sel][:, None, :] - P[donor][None, :, :]) ** 2).sum(2)
                near = new[donor[d.argmin(1)]]
                keep = new[sel].copy()
                keep[:, arm_ix] = 0.0
                rest = keep.sum(1)[:, None]
                new[sel] = np.where(rest > 0.3, keep / np.maximum(rest, 1e-9), near)
                print(f'BODY {cid}: {len(sel)} hair vertices (colour {np.round(hc, 2).tolist()}) taken off the arm bones')
    # ---- a shoe is one piece on the foot (30 Nov, third review round). The rig weighted the lower leg by height: the
    # sole on the Foot and Toe, everything above the ankle on the shin, so the toe box and vamp (which rise above the
    # ankle, in front of the shin) stayed with the shin while the sole turned under them: boots that smeared and
    # merged back-pedalling, trainers that crumpled. Now everything in front of the shin up to the top of the toe box
    # is Foot, blending into the shin above it, and the sole doesn't bend at the toe.
    for side in ('Left', 'Right'):
        li, fi, ti = names.index(side + 'Leg'), names.index(side + 'Foot'), names.index(side + 'ToeBase')
        tot = new[:, li] + new[:, fi] + new[:, ti]
        knee_y = float(np.linalg.inv(ibm[li])[1, 3])
        ankle = float(np.linalg.inv(ibm[fi])[1, 3])
        lower = (tot > 0.5) & (P[:, 1] < knee_y)
        shin = lower & (P[:, 1] > (knee_y + ankle) / 2)
        if shin.sum() < 10:
            continue
        zf = float(np.percentile(P[shin, 2], 98))          # the front of the shin
        box = lower & (P[:, 2] > zf + 0.05)
        if box.sum() < 5:
            continue
        top = float(P[box, 1].max())                       # the top of the toe box
        y, z = P[:, 1], P[:, 2]
        kf = np.maximum(1.0 - ss((y - (ankle + 0.03)) / (top + 0.08 - (ankle + 0.03))),
                        ss((z - (zf - 0.02)) / 0.08) * (1.0 - ss((y - top) / 0.08)))
        new[lower, li] = tot[lower] * (1.0 - kf[lower])
        new[lower, fi] = tot[lower] * kf[lower]
        new[lower, ti] = 0.0
    print(f'BODY {cid}: shoes moved onto the feet (uppers were on the shins), soles rigid')

    # ---- the leg's joints onto the leg's middle line (LEG_MIN). The rig put hip, knee and ankle on one upright line
    # at the median depth of the leg part's upper half, and where the front of the leg is busy (Kitty's rips and
    # chains, pockets, laces) that median is the leg's front face: Kitty's knee sat 0.19 in front of the middle of a
    # leg 0.49 deep (0.06 behind its front), Glitch's 0.20 (in front of the leg altogether). A knee bent 110-130
    # degrees in the run then swung the shin and boot about the kneecap, up through the thigh: the dark angular lump.
    # All three joints of both legs move back by the same amount (the mean of the two legs, so they stay a pair), in
    # the bind, so nothing moves at rest, bone lengths and every clip's turns stay as they are and a flat foot under
    # upright hips lands where it did. What hangs off the legs (chains, toes) stays put. The cost: the sole now turns
    # about an ankle further back, so a foot pitched toe-down reaches lower at push-off (Kitty's walk: 0.07 on average).
    LEG_MIN = 0.12       # leg joints this far or more in front of (or behind) the middle of the knee are moved onto it
    KNEE_BAND = 0.14     # the knee's bend is shared between thigh and shin this far above and below the joint (it was 0.09)
    Wm, parent = world_mats(js)
    leg_off = []
    for side in ('Left', 'Right'):
        ui, li = names.index(side + 'UpLeg'), names.index(side + 'Leg')
        knee = np.linalg.inv(ibm[li])[:3, 3]
        ring = (new[:, ui] + new[:, li] > 0.9) & (np.abs(P[:, 1] - knee[1]) < 0.06)   # the leg's own skin round the knee
        if ring.sum() >= 6:
            leg_off.append(float((P[ring, 2].min() + P[ring, 2].max()) / 2 - knee[2]))
    leg_dz = float(np.mean(leg_off)) if len(leg_off) == 2 else 0.0
    if abs(leg_dz) >= LEG_MIN:
        d = np.array([0.0, 0.0, leg_dz])
        moved_w = {}   # node -> its new rest matrix in the model's space
        for side in ('Left', 'Right'):
            for b in ('UpLeg', 'Leg', 'Foot'):
                k = names.index(side + b)
                node = joints[k]
                T = np.eye(4); T[:3, 3] = (Wm[node] @ ibm[k])[:3, :3] @ d   # (through the rest's skin matrix, as the wrist)
                moved_w[node] = T @ Wm[node]
                Tb = np.eye(4); Tb[:3, 3] = d
                ibm[k] = np.linalg.inv(Tb @ np.linalg.inv(ibm[k]))
        shift = {}     # node -> the change in its own translation (the moved bones and what hangs off them)
        for node in sorted(set(moved_w) | {ch for m_ in moved_w for ch in js['nodes'][m_].get('children', [])}):
            nd = js['nodes'][node]
            assert 'matrix' not in nd
            t = (np.linalg.inv(moved_w.get(parent[node], Wm[parent[node]])) @ moved_w.get(node, Wm[node]))[:3, 3]
            old = np.array(nd.get('translation', [0, 0, 0]), float)
            if np.abs(t - old).max() > 1e-7:
                shift[node] = t - old
                nd['translation'] = [float(x) for x in t]
        g.put(sk['inverseBindMatrices'], ibm.transpose(0, 2, 1).reshape(-1, 16))
        users = {}
        for an in js.get('animations', []):
            for ch in an['channels']:
                if ch['target']['path'] == 'translation':
                    users.setdefault(an['samplers'][ch['sampler']]['output'], set()).add(ch['target']['node'])
        done = 0
        for acc, nodes in users.items():
            if not (nodes & set(shift)):
                continue
            assert len(nodes) == 1, 'a translation track shared between bones'
            g.put(acc, g.get(acc).astype(float) + shift[next(iter(nodes))])
            done += 1
        print(f'BODY {cid}: leg joints moved {leg_dz:+.3f} onto the middle of the legs; {done} clip tracks moved with them')
        # and on those legs the knee's bend is taken over a longer stretch: with the joint in the middle the front
        # of the knee has to stretch round it, and over the rig's band (0.09 either side) big trouser triangles
        # pulled to 3.8x (2.6x now). Legs whose joints stay where they are keep the rig's band (it made no clear
        # difference there). A second run finds the joints in the middle and leaves both alone.
        for side in ('Left', 'Right'):
            ui, li = names.index(side + 'UpLeg'), names.index(side + 'Leg')
            knee_y = float(np.linalg.inv(ibm[li])[1, 3])
            tot = new[:, ui] + new[:, li]
            sel = (tot > 0.5) & (np.abs(P[:, 1] - knee_y) < KNEE_BAND)
            up = ss((P[:, 1] - (knee_y - KNEE_BAND)) / (2 * KNEE_BAND))
            new[sel, ui] = tot[sel] * up[sel]
            new[sel, li] = tot[sel] * (1.0 - up[sel])

    # ---- locks of hair that the 1v1 cut put in the arm parts hang with the body (HAIR_ON_ARMS; her hair and coat are
    # one black, so Kitty's colour test can't find them). They took the shoulder's and arm's weights at the top and
    # the spine's at the tip: with an arm raised the top lifted and the tip stayed, a ribbon under each arm (Raven,
    # taken for a belt strap). A piece of an arm part, below the shoulder, with no hand in it is such a lock.
    if cid in HAIR_ON_ARMS:
        _, same_h = np.unique(np.round(P / 2e-4).astype(np.int64), axis=0, return_inverse=True)
        same_h = same_h.ravel()
        arm_ix = [k for k, nm in enumerate(names) if nm.endswith(('Shoulder', 'Arm', 'Hand'))]
        torso_m = in_part(P, parts['torso'])
        donors = np.nonzero(torso_m & (new[:, arm_ix].sum(1) < 0.02))[0]
        locks = 0
        for part, side in (('armL', 'Right'), ('armR', 'Left')):
            sh_y = float(np.linalg.inv(ibm[names.index(side + 'Arm')])[1, 3])
            m = in_part(P, parts[part]) & (P[:, 1] < sh_y - 0.05)
            par = np.arange(same_h.max() + 1)
            def find(a):
                while par[a] != a:
                    par[a] = par[par[a]]
                    a = par[a]
                return a
            for tri in I[m[I].all(1)]:
                r = [find(x) for x in same_h[tri]]
                par[r[1]] = r[0]
                par[find(r[2])] = r[0]
            root = np.array([find(a) for a in same_h])
            hand_w = new[:, names.index(side + 'Hand')]
            for r in np.unique(root[m]):
                piece = m & (root == r)
                if piece.sum() < 5 or (hand_w[piece] > 0.5).any():
                    continue
                sel = np.nonzero(piece)[0]
                keep = new[sel].copy()
                keep[:, arm_ix] = 0.0
                left = keep.sum(1)[:, None]
                d = ((P[sel][:, None, :] - P[donors][None, :, :]) ** 2).sum(2)
                stripped = np.where(left > 0.3, keep / np.maximum(left, 1e-9), new[donors[d.argmin(1)]])
                f = ss((P[sel, 1].max() - P[sel, 1]) / 0.12)[:, None]   # eased in from the root, so the join doesn't crack
                new[sel] = new[sel] * (1.0 - f) + stripped * f
                locks += len(sel)
        print(f'BODY {cid}: {locks} vertices of hair in the arm parts taken off the arms')

    # ---- the wrist joint into the wrist (HAND_MIN). The rig put shoulder, elbow and wrist on one upright line, but
    # the 1v1 arms hang about 30 degrees out, so the Hand bone sat beside the cuff, outside the sleeve (Toxic: 0.22
    # from the cuff's middle, the cuff 0.14 wide): a wrist bent back in the crawl swung the whole mitt a third of a
    # unit up the forearm and tore it into shards. The bone moves to the middle of the ring where hand and forearm
    # meet (in the bind, through the rest's skin matrix, so nothing moves at rest), and the hand's skin is blended
    # over the wrist by height.
    for side in ('Left', 'Right'):
        hb, fb = names.index(side + 'Hand'), names.index(side + 'ForeArm')
        tot = new[:, hb] + new[:, fb]
        share = new[:, hb] / np.maximum(tot, 1e-9)
        ring = (tot > 0.5) & (share > 0.15) & (share < 0.85)
        if ring.sum() < 6:
            continue
        cen = (P[ring].min(0) + P[ring].max(0)) / 2
        B = np.linalg.inv(ibm[hb])
        d = cen - B[:3, 3]
        if np.linalg.norm(d) < HAND_MIN:
            continue
        Wm, parent = world_mats(js)
        hn = joints[hb]
        S3 = (Wm[hn] @ ibm[hb])[:3, :3]
        nd = js['nodes'][hn]
        assert 'matrix' not in nd
        dl = np.linalg.inv(Wm[parent[hn]][:3, :3]) @ S3 @ d
        nd['translation'] = [float(x) for x in np.array(nd.get('translation', [0, 0, 0]), float) + dl]
        for c in nd.get('children', []):
            cn = js['nodes'][c]
            cn['translation'] = [float(x) for x in np.array(cn.get('translation', [0, 0, 0]), float) - np.linalg.inv(Wm[hn][:3, :3]) @ S3 @ d]
        T = np.eye(4); T[:3, 3] = d
        ibm[hb] = np.linalg.inv(T @ B)
        g.put(sk['inverseBindMatrices'], ibm.transpose(0, 2, 1).reshape(-1, 16))
        seen = set()
        for an in js.get('animations', []):
            for ch in an['channels']:
                acc = an['samplers'][ch['sampler']]['output']
                if ch['target']['path'] == 'translation' and ch['target']['node'] == hn and acc not in seen:
                    seen.add(acc)
                    g.put(acc, g.get(acc).astype(float) + dl)
        up = np.linalg.inv(ibm[fb])[:3, 3] - cen
        up /= np.linalg.norm(up)
        hs_ = 1.0 - ss((((P - cen) @ up) + 0.06) / 0.16)
        wr = tot > 0.5
        new[wr, hb] = tot[wr] * hs_[wr]
        new[wr, fb] = tot[wr] * (1.0 - hs_[wr])
        print(f'BODY {cid}: {side} wrist joint moved {np.linalg.norm(d):.3f} into the wrist; {len(seen)} clip tracks moved with it')

    # ---- copies of one vertex move as one. The file splits a vertex along texture seams and where two 1v1 parts
    # meet; where the copies' weights differ, the surface cracks or pulls a spike when the bones part (North West: a
    # point of a tail that was also the corner of a sleeve triangle, the thin strand by her shoulder). Hair wins (the
    # copies take the hair's weights), otherwise they share the average. The two legs' inner faces meet down the middle
    # and are meant to part: those are left.
    _, same_w = np.unique(np.round(P / 2e-4).astype(np.int64), axis=0, return_inverse=True)
    same_w = same_w.ravel()
    order_w = np.argsort(same_w, kind='stable')
    cuts = np.nonzero(np.diff(same_w[order_w]))[0] + 1
    left_leg = np.array([nm.startswith('Left') and ('Leg' in nm or 'Foot' in nm or 'Toe' in nm) for nm in names])
    right_leg = np.array([nm.startswith('Right') and ('Leg' in nm or 'Foot' in nm or 'Toe' in nm) for nm in names])
    joined = 0
    for grp in np.split(order_w, cuts):
        if len(grp) < 2:
            continue
        w = new[grp]
        if np.abs(w - w[0]).max() < 0.02:
            continue
        hs_g = w[:, hair_ix].sum(1) if hair_ix else np.zeros(len(grp))
        if (hs_g >= 0.25).any():
            new[grp] = w[hs_g >= 0.25].mean(0)
        elif (w[:, left_leg].sum(1) > 0.4).any() and (w[:, right_leg].sum(1) > 0.4).any():
            continue
        else:
            new[grp] = w.mean(0)
        joined += 1
    if joined:
        print(f'BODY {cid}: {joined} vertices whose copies had different weights now move as one')

    # ---- nothing above the elbow follows the forearm. Blender's bone-heat weights were solved with the arms hanging,
    # the forearm lying along the body: the hem of a short sleeve, the armpit and the top of the sleeve under it took
    # up to eight tenths of the ForeArm (Lil Pink: 87 + 79 vertices of her tee, 0.3 on average, as high as the
    # shoulder joint). With the elbow bent 70-120 degrees (the victory, every run) the forearm dragged them round with
    # it: the sleeve's hem pulled to 4x, a pinched shoulder. Above the elbow that share now goes to the upper arm,
    # easing in over the last third of the upper arm so the elbow keeps its bend.
    for side in ('Left', 'Right'):
        ai, fi, hb = names.index(side + 'Arm'), names.index(side + 'ForeArm'), names.index(side + 'Hand')
        top = np.linalg.inv(ibm[ai])[:3, 3]
        along = np.linalg.inv(ibm[fi])[:3, 3] - top
        u = ((P - top) @ along) / float(along @ along)        # 0 at the shoulder joint, 1 at the elbow
        keep = ss((u - 0.45) / 0.35)                          # how much of its forearm share a vertex keeps
        gone = (new[:, fi] + new[:, hb]) * (1.0 - keep)
        sel = gone > 0.002
        new[sel, fi] *= keep[sel]
        new[sel, hb] *= keep[sel]
        new[sel, ai] += gone[sel]
        print(f'BODY {cid}: {side} forearm share taken off {int(sel.sum())} vertices above the elbow (they follow the upper arm)')

    # ---- twist bones in the arms (30 Nov, third review round). The clips roll the upper arm about its own length by
    # 60-130 degrees (hand on hip, the victory, the crawl, the sprint, the bat) and the forearm by up to 130, and with
    # one bone per segment all of that landed where the sleeve joins the shoulder (or the elbow): torn, pinched
    # sleeves, a sheet of jacket, warped stripes. Each segment gets a second bone at its top, <bone>Untwist, which the
    # game (characters/arm_twist.gd) turns back by the segment's roll, so it swings with the arm but doesn't roll.
    # The segment's skin is shared between the two along its length: no roll at the top, all of it at the bottom, so
    # the roll is spread evenly down the sleeve.
    if 'LeftArmUntwist' not in names:
        nodes = js['nodes']
        add_ibm = []
        for side in ('Left', 'Right'):
            for bone, child in ((side + 'Arm', side + 'ForeArm'), (side + 'ForeArm', side + 'Hand')):
                bi, ci = names.index(bone), names.index(child)
                top = np.linalg.inv(ibm[bi])[:3, 3]            # where the body was bound (the arms hanging)
                end = np.linalg.inv(ibm[ci])[:3, 3]
                along = end - top
                ln = float(np.linalg.norm(along))
                t = np.clip((((P - top) @ along) / (ln * ln) - TWIST_ENDS) / (1.0 - 2 * TWIST_ENDS), 0.0, 1.0)
                nodes.append({'name': bone + 'Untwist', 'translation': [0.0, 0.0, 0.0], 'rotation': [0.0, 0.0, 0.0, 1.0]})
                nodes[joints[bi]].setdefault('children', []).append(len(nodes) - 1)
                joints.append(len(nodes) - 1)
                names.append(bone + 'Untwist')
                add_ibm.append(ibm[bi])                        # (the bind pose has no roll against the rest pose)
                w = new[:, bi].copy()
                new = np.hstack([new, (w * (1.0 - t))[:, None]])
                new[:, bi] = w * t
        ibm = np.concatenate([ibm, np.array(add_ibm)], 0)
        sk['inverseBindMatrices'] = g.add(sk['inverseBindMatrices'], ibm.transpose(0, 2, 1).reshape(-1, 16))
        print(f'BODY {cid}: twist bones added to both arms and forearms ({len(names)} bones)')

    # the four strongest per vertex, as the file stores them
    order = np.argsort(-new, 1)[:, :J.shape[1]]
    w4 = np.take_along_axis(new, order, 1)
    w4 = np.where(w4 > 0.002, w4, 0.0)
    w4 /= np.maximum(w4.sum(1), 1e-9)[:, None]
    j4 = np.where(w4 > 0, order, 0)
    g.put(at['JOINTS_0'], j4)
    g.put(at['WEIGHTS_0'], w4 * wscale if wscale == 1.0 else np.round(w4 * wscale))
    face = head & (P[:, 1] >= chin) & (P[:, 2] > 0.0)
    print(f'HEAD {cid}: {was_loose} head vertices from the chin up followed other bones; now none do '
          f'(face: Head + hair bones = {float((new[face][:, [hi] + hair_ix].sum(1)).min()):.3f} at least)')

    # ---- the 1v1 model's own normals (30 Nov, third review round). The rig's trip through Blender left the wrong
    # normal on most vertices that the file splits along a texture seam (a quarter of Emo Bunny's shoe vertices over
    # 10 degrees out, 12,600 of Toxic's 17,800 vertices): every seam lit as a crease, so plain surfaces looked
    # mottled, crumpled or see-through (Emo Bunny's white trainers) and hair and hats faceted. Each vertex takes the
    # normal of the 1v1 vertex at the same place; one the 1v1 model doesn't have takes the smooth normal of its place.
    table = {}
    S_js, S_bn = read_glb(src_p)
    for snd in S_js['nodes']:
        if 'mesh' not in snd:
            continue
        M = mat4(S_js, snd)
        Rn = np.linalg.inv(M[:3, :3]).T
        for sp in S_js['meshes'][snd['mesh']]['primitives']:
            if 'NORMAL' not in sp['attributes']:
                continue
            Q = accessor(S_js, S_bn, sp['attributes']['POSITION']).astype(float)
            Nq = (Rn @ accessor(S_js, S_bn, sp['attributes']['NORMAL']).astype(float).T).T
            Nq /= np.maximum(np.linalg.norm(Nq, axis=1), 1e-12)[:, None]
            Qk = np.round(((M[:3, :3] @ Q.T).T + M[:3, 3]) / 2e-4).astype(np.int64)
            for kk, nn in zip(map(tuple, Qk), Nq):
                table.setdefault(kk, []).append(nn)
    fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])     # (area-weighted)
    own = np.zeros_like(P)
    for c in range(3):
        np.add.at(own, I[:, c], fn)
    keys = np.round(P / 2e-4).astype(np.int64)
    _, same_n = np.unique(keys, axis=0, return_inverse=True)
    same_n = same_n.ravel()
    weld = np.zeros((same_n.max() + 1, 3))
    np.add.at(weld, same_n, own)
    weld = weld[same_n]
    weld /= np.maximum(np.linalg.norm(weld, axis=1), 1e-12)[:, None]
    own /= np.maximum(np.linalg.norm(own, axis=1), 1e-12)[:, None]
    Nold = g.get(at['NORMAL']).astype(float)
    if float((weld * Nold).sum(1).mean()) < 0:   # (the faces wound the other way round)
        weld, own = -weld, -own
    Nnew = weld.copy()
    found = 0
    near7 = ((0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
    for v in range(nv):
        cands = None
        for dd in near7:
            cands = table.get((keys[v, 0] + dd[0], keys[v, 1] + dd[1], keys[v, 2] + dd[2]))
            if cands is not None:
                break
        if cands is None:
            continue
        found += 1
        Nnew[v] = cands[0] if len(cands) == 1 else cands[int(np.argmax(np.array(cands) @ own[v]))]
    turned = int((np.degrees(np.arccos(np.clip((Nnew * Nold).sum(1) / np.maximum(np.linalg.norm(Nold, axis=1), 1e-9), -1, 1))) > 10).sum())
    g.put(at['NORMAL'], Nnew)
    if 'TANGENT' in at:   # kept square to the new normals
        Tg = g.get(at['TANGENT']).astype(float)
        t3 = Tg[:, :3] - Nnew * (Tg[:, :3] * Nnew).sum(1)[:, None]
        Tg[:, :3] = t3 / np.maximum(np.linalg.norm(t3, axis=1), 1e-9)[:, None]
        g.put(at['TANGENT'], Tg)
    print(f'BODY {cid}: normals from the 1v1 model on {found} of {nv} vertices (the rest smoothed by place); {turned} turned by more than 10 degrees')

    # ---- a flat mouth (MOUTH_FLAT): on these 1v1 models the mouth is sculpted as well as drawn, a groove with a raised
    # lip and, on Emo Bunny, a fold of skin across the smile. Under the menu's key light that read as a torn mouth.
    # The face from under the eyes to the chin is pressed onto the smooth sheet fitted through its skin (nine tenths
    # of the way, so what was in front stays just in front and nothing flickers), and lit as that sheet.
    if cid in MOUTH_FLAT and skin is not None and eyes:
        y_lo = max(chin, eye_y - 0.42)
        zone = head & (np.abs(P[:, 0]) < 0.24) & (P[:, 1] > y_lo - 0.02) & (P[:, 1] < eye_y - 0.03) & (P[:, 2] > eye_z - 0.12)
        fs = zone & skin
        if fs.sum() >= 12:
            coef = np.linalg.lstsq(quad(P[fs]), P[fs, 2], rcond=None)[0]
            keep = fs & (np.abs(P[:, 2] - quad(P) @ coef) < 0.012)   # again without the lumps themselves
            if keep.sum() >= 12:
                coef = np.linalg.lstsq(quad(P[keep]), P[keep, 2], rcond=None)[0]
            res = P[:, 2] - quad(P) @ coef
            w = (1.0 - ss((np.abs(P[:, 0]) - 0.19) / 0.05)) * ss((P[:, 1] - y_lo) / 0.04) * (1.0 - ss((P[:, 1] - (eye_y - 0.09)) / 0.05))
            sel = zone & (np.abs(res) < 0.03) & (w > 0)
            lump = float(np.abs(res[sel] * w[sel]).max()) if sel.any() else 0.0
            if lump > 0.002:
                P[sel, 2] -= res[sel] * w[sel] * 0.9
                Nrm = g.get(at['NORMAL']).astype(float)
                nf = np.stack([-(coef[1] + 2 * coef[3] * P[:, 0] + coef[5] * P[:, 1]), -(coef[2] + 2 * coef[4] * P[:, 1] + coef[5] * P[:, 0]), np.ones(nv)], 1)
                nf /= np.linalg.norm(nf, axis=1)[:, None]
                Nrm[sel] = Nrm[sel] * (1 - w[sel])[:, None] + nf[sel] * w[sel][:, None]
                Nrm[sel] /= np.maximum(np.linalg.norm(Nrm[sel], axis=1), 1e-9)[:, None]
                g.put(at['NORMAL'], Nrm)
                g.put(at['POSITION'], P)
                print(f'HEAD {cid}: mouth flattened: {int(sel.sum())} vertices, the biggest lump {lump:.3f}')

    # ---- the fringe off the eyes
    for ei in FRINGE.get(cid, []):
        e = np.array(eyes[ei], float)
        before = worst_seen(P, I, e)
        if before >= 0.9:
            print(f'HEAD {cid}: eye {ei} already clear ({before:.2f})')
            continue
        # hair in front of the face over this eye, from under the eye up to the hairline
        clear_y = e[1] + EYE_HALF_H + FRINGE_CLEAR
        top_y = e[1] + FRINGE_TOP
        wx = 1.0 - ss((np.abs(P[:, 0] - e[0]) - 0.06) / 0.07)
        sel = head & (P[:, 2] > e[2] + 0.012) & (P[:, 1] < top_y) & (P[:, 1] > e[1] - 0.2) & (wx > 0)
        lo = float(P[sel, 1].min())
        if lo >= clear_y:
            print(f'HEAD {cid}: eye {ei} hidden by something that is not a fringe; left alone')
            continue
        y = P[sel, 1]
        y2 = clear_y + (y - lo) * (top_y - clear_y) / (top_y - lo)   # the lock squeezed up between the hairline and the eye
        P[sel, 1] = y + (y2 - y) * wx[sel]
        after = worst_seen(P, I, e)
        g.put(at['POSITION'], P)
        print(f'HEAD {cid}: eye {ei}: fringe shortened by up to {clear_y - lo:.3f} ({int(sel.sum())} vertices); seen {before:.2f} -> {after:.2f}')
    for ei, e in enumerate(eyes):
        print(f'HEAD {cid}: eye {ei} seen from in front: {eye_seen(P, I, e):.2f} (worst of five views {worst_seen(P, I, e):.2f})')
    clean_loops(g, json.load(open(meta_p, encoding='utf-8-sig')))
    g.save(out_p)
    print('HEAD wrote', out_p)


if __name__ == '__main__':
    main(*sys.argv[1:4])
