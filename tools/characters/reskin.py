"""Put a rigged body into a character file that already has its clips, binding the arms where the body has them.

python reskin.py <mesh.glb> <bind.json> <anims.glb> <out.glb>      (plain Python 3 with numpy; no Blender)

- mesh.glb: rig_wednesday.py's output: the skinned body (welded, arms hanging as authored) and its weights.
- bind.json: rig_wednesday.py's <out>_bind.json: for a welded body, each arm's turn from as authored to the T-pose.
- anims.glb: the file whose skeleton, clips and material are kept (retarget.py's output, or the game's own file).
Everything in anims.glb is kept except the body's triangles and weights, which come from mesh.glb (joints matched by
name), and the arm bones' inverse bind matrices, which are turned back down by the arm's turn: the skeleton's rest
and every clip stay on the T-pose they were made for, while the body is bound with its arms hanging, so the cut
between arm and body is never opened. In build_character.sh mesh.glb and anims.glb can be the same file.
"""
import sys, json, struct
import numpy as np

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT2': 4, 'MAT3': 9, 'MAT4': 16}


def read_glb(path):
    b = open(path, 'rb').read()
    magic, _, length = struct.unpack_from('<III', b, 0)
    assert magic == 0x46546C67, path + ' is not a GLB'
    off, js, bn = 12, None, b''
    while off < length:
        clen, ctype = struct.unpack_from('<II', b, off)
        off += 8
        if ctype == 0x4E4F534A:
            js = json.loads(b[off:off + clen])
        elif ctype == 0x004E4942:
            bn = b[off:off + clen]
        off += clen
    return js, bn


def accessor(js, bn, i):
    a = js['accessors'][i]
    dt = np.dtype(CT[a['componentType']])
    n = NC[a['type']]
    bv = js['bufferViews'][a['bufferView']]
    start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride', dt.itemsize * n)
    rows = [np.frombuffer(bn, dt, n, start + k * stride) for k in range(a['count'])] if stride != dt.itemsize * n \
        else [np.frombuffer(bn, dt, n * a['count'], start).reshape(-1, n)]
    out = np.vstack(rows) if stride != dt.itemsize * n else rows[0]
    return out.reshape(a['count'], n).copy()


class Packer:
    """collects data for a fresh, tightly packed binary chunk"""
    def __init__(self):
        self.buf = bytearray(); self.views = []; self.accs = []

    def view(self, data, target=None):
        while len(self.buf) % 4:
            self.buf.append(0)
        v = {'buffer': 0, 'byteOffset': len(self.buf), 'byteLength': len(data)}
        if target:
            v['target'] = target
        self.buf += data
        self.views.append(v)
        return len(self.views) - 1

    def acc(self, arr, like, target=None, minmax=False):
        a = {k: v for k, v in like.items() if k not in ('bufferView', 'byteOffset', 'min', 'max', 'sparse')}
        arr = np.ascontiguousarray(arr.astype(CT[a['componentType']]))
        a['count'] = int(arr.shape[0])
        a['bufferView'] = self.view(arr.tobytes(), target)
        if minmax or 'min' in like:
            a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
        self.accs.append(a)
        return len(self.accs) - 1


def skinned_node(js):
    for i, n in enumerate(js['nodes']):
        if 'mesh' in n and 'skin' in n:
            return i
    raise ValueError('no skinned mesh')


def mat4(js, n):
    """a node's local matrix (row-major)"""
    if 'matrix' in n:
        return np.array(n['matrix'], float).reshape(4, 4).T
    t = n.get('translation', [0, 0, 0]); r = n.get('rotation', [0, 0, 0, 1]); s = n.get('scale', [1, 1, 1])
    x, y, z, w = r
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M = np.eye(4); M[:3, :3] = R * np.array(s); M[:3, 3] = t
    return M


def main(mesh_p, bind_p, anim_p, out_p):
    B, bb = read_glb(mesh_p)
    A, ab = read_glb(anim_p)
    bind = json.load(open(bind_p))
    na, nb = skinned_node(A), skinned_node(B)
    skA, skB = A['skins'][A['nodes'][na]['skin']], B['skins'][B['nodes'][nb]['skin']]
    namesA = [A['nodes'][j]['name'] for j in skA['joints']]
    namesB = [B['nodes'][j]['name'] for j in skB['joints']]
    remap = np.array([namesA.index(n) for n in namesB])   # B joint slot -> A joint slot
    ibmA = accessor(A, ab, skA['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
    ibmB = accessor(B, bb, skB['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
    # the two files must share the skeleton's rest (same rig build): compare the rest binds of every bone but the
    # arms' (anims.glb may already be bound with its arms hanging: running this again gives the same file)
    armb = {b for arm in bind.get('arms', {}).values() for b in arm['bones']}
    diff = max(float(np.abs(ibmA[namesA.index(n)] - ibmB[k]).max()) for k, n in enumerate(namesB) if n not in armb)
    print('RESKIN rest binds differ by at most', round(diff, 6))
    assert diff < 1e-3, 'mesh.glb and anims.glb were rigged on different skeletons'
    ibm = ibmA.copy()
    for k, n in enumerate(namesB):   # mesh.glb's binds are the T-pose rest (rig_wednesday.py exports it that way)
        ibm[namesA.index(n)] = ibmB[k]
    C = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], float)   # Blender -> glTF axes
    if bind.get('hanging', bind.get('welded')):   # bound with the arms hanging (every body since 29 Nov)
        for s, arm in bind['arms'].items():
            Tg = C @ np.array(arm['tpose'], float) @ np.linalg.inv(C)   # authored -> T-pose, glTF axes
            for bone in arm['bones']:
                k = namesA.index(bone)
                ibm[k] = ibm[k] @ Tg
                print('RESKIN', bone, 'bound with the arm hanging')
    # the new body's triangles, positions, normals, UVs, joints (renumbered) and weights
    P = Packer()
    out = json.loads(json.dumps(A))
    out['bufferViews'] = []; out['accessors'] = []
    keep = {}
    def carry(i, target=None):   # an accessor of A, copied over
        if i not in keep:
            keep[i] = P.acc(accessor(A, ab, i), A['accessors'][i], target)
        return keep[i]
    for an in out.get('animations', []):
        for sm in an['samplers']:
            sm['input'] = carry(sm['input']); sm['output'] = carry(sm['output'])
    for im in out.get('images', []):
        if 'bufferView' in im:
            v = A['bufferViews'][im['bufferView']]
            im['bufferView'] = P.view(ab[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])
    mA = A['nodes'][na]['mesh']
    for mi, m in enumerate(out['meshes']):
        if mi == mA:
            continue
        for pr in m['primitives']:   # any other mesh is carried over as it is
            pr['attributes'] = {k: carry(v) for k, v in pr['attributes'].items()}
            if 'indices' in pr:
                pr['indices'] = carry(pr['indices'])
    prims = []
    matA = A['meshes'][mA]['primitives'][0].get('material')
    for pr in B['meshes'][B['nodes'][nb]['mesh']]['primitives']:
        q = {'mode': pr.get('mode', 4), 'attributes': {}}
        if matA is not None:
            q['material'] = matA
        for k, i in pr['attributes'].items():
            arr = accessor(B, bb, i)
            if k.startswith('JOINTS_'):
                arr = remap[arr.astype(int)]
            q['attributes'][k] = P.acc(arr, B['accessors'][i], 34962, minmax=(k == 'POSITION'))
        if 'indices' in pr:
            q['indices'] = P.acc(accessor(B, bb, pr['indices']).ravel(), B['accessors'][pr['indices']], 34963)
        prims.append(q)
    out['meshes'][mA]['primitives'] = prims
    sk = out['skins'][A['nodes'][na]['skin']]
    sk['inverseBindMatrices'] = P.acc(ibm.transpose(0, 2, 1).reshape(-1, 16), A['accessors'][skA['inverseBindMatrices']])
    for s in out['skins']:
        if s is not sk and 'inverseBindMatrices' in s:
            s['inverseBindMatrices'] = carry(s['inverseBindMatrices'])
    out['bufferViews'] = P.views; out['accessors'] = P.accs
    out['buffers'] = [{'byteLength': len(P.buf)}]
    jb = json.dumps(out, separators=(',', ':')).encode()
    jb += b' ' * (-len(jb) % 4)
    bn = bytes(P.buf) + b'\0' * (-len(P.buf) % 4)
    with open(out_p, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(jb) + 8 + len(bn)))
        f.write(struct.pack('<II', len(jb), 0x4E4F534A)); f.write(jb)
        f.write(struct.pack('<II', len(bn), 0x004E4942)); f.write(bn)
    nv = sum(B['accessors'][p['attributes']['POSITION']]['count'] for p in B['meshes'][B['nodes'][nb]['mesh']]['primitives'])
    print('RESKIN wrote', out_p, nv, 'vertices,', len(out.get('animations', [])), 'clips,', len(jb) + len(bn), 'bytes')


if __name__ == '__main__':
    main(*sys.argv[1:5])
