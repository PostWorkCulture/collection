"""Emo Bunny's hood from behind (Pete, 2 Dec: "head is all black, give some pink detail on the back").

    python hood_detail.py <collection/characters/emobunny/emobunny.glb> [--stats] [--colour=r,g,b] [--debug=<out.png>]

Paints into the game file's own colour texture, working in 3D so the picture runs unbroken across the texture's
many small pieces: a bunny emblem (the jacket badge's shape) on the back of the hood and two bands near the tip of
each ear, in the lilac-pink of the ears' insides (measured from the texture unless --colour gives one, 0-255).
Only texels that are black now are painted, so the face, hair and the ears' insides are never touched, and running it
again on a painted file changes nothing more. Run it after clean_character.py; then let Godot re-import the .glb
(it writes emobunny_colour.jpg again from the picture inside).
Plain Python: numpy and Pillow.
"""
import sys, io, json, struct
import numpy as np
from PIL import Image
from reskin import read_glb, accessor, skinned_node

DARK = 0.2           # a texel darker than this (0-1, the brightest channel) is the black cloth
# the emblem, in units of the hood's width, about the middle of the back of the hood (x across, y up)
EMBLEM = 0.33        # its size: the bunny's head is this much of the hood's width (Pete, 2 Dec: "slightly smaller/more
                     # subtle"; 0.44 at full strength before)
EMBLEM_MIX = 0.78    # ... and this much of the accent over the black (the ear bands are the full colour)
EMBLEM_UP = 0.02     # its middle sits this far above the middle of the hood's back (of the hood's height)
MARGIN = 6           # texels painted out into the empty gaps between the texture's pieces, so the black gaps don't
                     # bleed back in along the pieces' edges in the smaller copies of the texture (mipmaps)
SOFT = 0.006         # the edge is softened over this distance (model units)
# the ear bands, measured up from the ear's tip (of the ear's hanging length)
BANDS = ((0.10, 0.17), (0.22, 0.29))


def ell(x, y, cx, cy, rx, ry, rot=0.0):
    """signed distance-ish to an ellipse (negative inside), in units of its smaller radius"""
    c, s = np.cos(rot), np.sin(rot)
    dx, dy = x - cx, y - cy
    u, v = dx * c + dy * s, -dx * s + dy * c
    return (np.sqrt((u / rx) ** 2 + (v / ry) ** 2) - 1.0) * min(rx, ry)


def bunny(x, y):
    """the emblem: >0 inside, with a soft edge. x, y in emblem units (the head's radius is about 1 across 0.5)"""
    head = ell(x, y, 0.0, -0.22, 0.50, 0.40)
    ear_l = ell(x, y, -0.24, 0.42, 0.15, 0.42, 0.16)
    ear_r = ell(x, y, 0.24, 0.42, 0.15, 0.42, -0.16)
    d = np.minimum(head, np.minimum(ear_l, ear_r))
    eyes = np.minimum(ell(x, y, -0.19, -0.16, 0.065, 0.085), ell(x, y, 0.19, -0.16, 0.065, 0.085))
    return np.maximum(d, -eyes)   # the eyes cut out, black


def main(path, stats=False, colour=None):
    js, bn = read_glb(path)
    if js.get('asset', {}).get('extras', {}).get('hood_detail') and not stats:
        print('already painted: %s (nothing changed)' % path)   # (the measurements shift a little once it's painted)
        return
    bn = bytearray(bn)
    node = js['nodes'][skinned_node(js)]
    skin = js['skins'][node['skin']]
    names = [js['nodes'][j].get('name', '') for j in skin['joints']]
    # the Head bone and everything hanging from it
    kids = {i: n.get('children', []) for i, n in enumerate(js['nodes'])}
    head_node = next(j for j in skin['joints'] if js['nodes'][j].get('name') == 'Head')
    grp, todo = set(), [head_node]
    while todo:
        k = todo.pop()
        grp.add(k)
        todo += kids[k]
    head_slots = np.array([i for i, j in enumerate(skin['joints']) if j in grp])

    prims = js['meshes'][node['mesh']]['primitives']
    mat = js['materials'][prims[0]['material']]
    im = js['images'][js['textures'][mat['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    bv = js['bufferViews'][im['bufferView']]
    o = bv.get('byteOffset', 0)
    img = np.asarray(Image.open(io.BytesIO(bytes(bn[o:o + bv['byteLength']]))).convert('RGB')).astype(np.float32) / 255.0
    H, W = img.shape[:2]

    P, N, UV, HW, TRI = [], [], [], [], []
    base = 0
    for p in prims:
        a = p['attributes']
        pos = accessor(js, bn, a['POSITION']).astype(np.float64)
        nor = accessor(js, bn, a['NORMAL']).astype(np.float64)
        uv = accessor(js, bn, a['TEXCOORD_0']).astype(np.float64)
        jo = accessor(js, bn, a['JOINTS_0']).astype(int)
        we = accessor(js, bn, a['WEIGHTS_0']).astype(np.float64)
        if we.max() > 1.5:
            we = we / we.max()
        hw = (we * np.isin(jo, head_slots)).sum(1) / np.maximum(we.sum(1), 1e-9)
        idx = accessor(js, bn, p['indices']).reshape(-1, 3).astype(int)
        P.append(pos); N.append(nor); UV.append(uv); HW.append(hw); TRI.append(idx + base)
        base += len(pos)
    P, N, UV, HW, TRI = np.vstack(P), np.vstack(N), np.vstack(UV), np.concatenate(HW), np.vstack(TRI)
    px = np.stack([UV[:, 0] * W - 0.5, UV[:, 1] * H - 0.5], 1)   # texel centres at whole numbers

    def tex(uvp):
        x = np.clip(np.round(uvp[:, 0]).astype(int), 0, W - 1); y = np.clip(np.round(uvp[:, 1]).astype(int), 0, H - 1)
        return img[y, x]
    vc = tex(px)
    head = HW > 0.6
    skin_c = head & (vc[:, 0] > 0.8) & (vc[:, 1] > 0.6) & (vc[:, 0] - vc[:, 2] > 0.12)   # the face
    dark = head & (vc.max(1) < DARK)
    lilac = head & (vc[:, 2] > 0.75) & (vc[:, 2] - vc[:, 1] > 0.12) & (vc[:, 0] > 0.55)   # the ears' insides
    front = N[skin_c].mean(0); front[1] = 0.0; front /= np.linalg.norm(front)
    back = -front
    up = np.array([0.0, 1.0, 0.0])
    right = np.cross(up, back)   # to the right as you look at her back
    acc = np.array(colour, float) / 255.0 if colour else np.median(vc[lilac], 0)

    # the hood's dome and the two ears: the ears are the dark head cloth that hangs below the dome's bottom or out
    # past the face's width
    face_c = P[skin_c].mean(0)
    X = (P - face_c) @ right
    Y = P[:, 1]
    D = P[dark]
    top = Y[dark].max()
    # the dome: dark head verts above the chin, within the hood's own width (found from the widest row above the face)
    chin = Y[skin_c].min()
    upper = dark & (Y > Y[skin_c].max())
    dome_half = np.percentile(np.abs(X[upper & (N @ up > 0.3)]), 98)   # the crown's half width
    dome = dark & (np.abs(X) < dome_half * 1.02) & (Y > chin)
    dome_back = dome & (N @ back > 0.5)
    dome_c = 0.5 * (P[dome].min(0) + P[dome].max(0))
    y0, y1 = Y[dome_back].min(), Y[dome_back].max()
    hood_w, hood_h = 2.0 * dome_half, top - chin
    cx, cy = 0.0, 0.5 * (chin + top) + EMBLEM_UP * hood_h
    ear = dark & ~dome
    tip_l, tip_r = Y[ear & (X < 0)].min(), Y[ear & (X > 0)].min()
    ear_len = top - min(tip_l, tip_r)
    if stats:
        print('verts %d, head %d, face %d, dark head %d, lilac %d' % (len(P), head.sum(), skin_c.sum(), dark.sum(), lilac.sum()))
        print('front', np.round(front, 3), 'accent (0-255)', np.round(acc * 255))
        print('face centre', np.round(face_c, 3), 'chin y %.3f, head top y %.3f' % (chin, top))
        print('dome half width %.3f, back of dome y %.3f..%.3f, x %.3f..%.3f' % (dome_half, y0, y1, X[dome_back].min(), X[dome_back].max()))
        print('ears: tips y %.3f / %.3f, x range %.3f..%.3f, hanging length %.3f' % (tip_l, tip_r, X[ear].min(), X[ear].max(), ear_len))
        e01 = np.linalg.norm(P[TRI[:, 1]] - P[TRI[:, 0]], axis=1); t01 = np.linalg.norm(px[TRI[:, 1]] - px[TRI[:, 0]], axis=1)
        sel = dome_back[TRI].all(1)
        print('texels per model unit on the back of the dome: %.0f (hood width %.3f = %.0f texels)' % (np.median(t01[sel] / np.maximum(e01[sel], 1e-9)), hood_w, hood_w * np.median(t01[sel] / np.maximum(e01[sel], 1e-9))))
        return

    # which texels belong to some triangle at all (so a soft edge never spills onto another piece's texels)
    def raster(t, grow):
        a, b, c = px[t]
        x0, x1 = int(np.floor(min(a[0], b[0], c[0]) - grow)), int(np.ceil(max(a[0], b[0], c[0]) + grow))
        yy0, yy1 = int(np.floor(min(a[1], b[1], c[1]) - grow)), int(np.ceil(max(a[1], b[1], c[1]) + grow))
        x0, x1, yy0, yy1 = max(x0, 0), min(x1, W - 1), max(yy0, 0), min(yy1, H - 1)
        if x1 < x0 or yy1 < yy0:
            return None
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(yy0, yy1 + 1))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            return None
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1.0 - w0 - w1
        # how far inside (texels; negative: outside) the point is: each weight times its corner's height over the far edge
        ad = abs(den)
        la, lb, lc = np.linalg.norm(b - c), np.linalg.norm(c - a), np.linalg.norm(a - b)
        inside = np.minimum(w0 * ad / max(la, 1e-9), np.minimum(w1 * ad / max(lb, 1e-9), w2 * ad / max(lc, 1e-9)))
        return gx, gy, w0, w1, w2, inside

    covered = np.zeros((H, W), bool)
    for t in TRI:
        r = raster(t, 0)
        if r is None:
            continue
        gx, gy, _, _, _, inside = r
        m = inside >= 0.0
        covered[gy[m], gx[m]] = True

    out = img.copy()
    painted = 0
    todo_tris = TRI[(head[TRI]).all(1) & (vc[TRI].max(2) < DARK * 1.6).any(1)]
    for t in todo_tris:
        r = raster(t, MARGIN)
        if r is None:
            continue
        gx, gy, w0, w1, w2, inside = r
        m = (inside >= 0.0) | ((inside > -MARGIN) & ~covered[gy, gx])   # its own texels, and the empty margin round it
        if not m.any():
            continue
        gx, gy, w0, w1, w2 = gx[m], gy[m], w0[m], w1[m], w2[m]
        pp = w0[:, None] * P[t[0]] + w1[:, None] * P[t[1]] + w2[:, None] * P[t[2]]
        nn = w0[:, None] * N[t[0]] + w1[:, None] * N[t[1]] + w2[:, None] * N[t[2]]
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        x = (pp - face_c) @ right
        y = pp[:, 1]
        # which way the cloth faces: its own normals, or the triangle's flat one where those are odd (thin triangles
        # along the mesh's seams). A hairline dotted line still crosses the emblem in close-ups: it is the 1v1 model's
        # own seam between two shells (it runs on down the black hood below the emblem), not the paint
        fn = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
        fl = np.linalg.norm(fn)
        facing = np.maximum(nn @ back, (fn @ back) / fl if fl > 1e-12 else -1.0)
        behind = (pp - dome_c) @ back   # how far behind the middle of the head
        alpha = np.zeros(len(x))
        # the emblem on the back of the dome
        s = EMBLEM * hood_w
        d = bunny((x - cx) / s, (y - cy) / s) * s
        on_dome = (np.abs(x) < dome_half * 1.02) & (y > chin)
        alpha = np.where(on_dome & ((facing > 0.25) | (behind > 0.1 * hood_w)), np.clip(0.5 - d / SOFT, 0.0, 1.0), alpha)
        mix = np.where(on_dome, EMBLEM_MIX, 1.0)
        # the bands near each ear's tip (the back and outer side of the ear)
        tip = np.where(x < 0, tip_l, tip_r)
        h = (y - tip) / ear_len
        for b0, b1 in BANDS:
            db = np.maximum(b0 - h, h - b1) * ear_len
            alpha = np.where(~on_dome & (facing > -0.35), np.maximum(alpha, np.clip(0.5 - db / SOFT, 0.0, 1.0)), alpha)
        was = img[gy, gx]
        # only the black cloth, and only where the paint is at least half on: every painted texel then ends up
        # brighter than DARK, so a second run finds nothing left to paint
        ok = (was.max(1) < DARK) & (alpha >= 0.5)
        # ... and the grey texels along the edges of the texture's pieces (black blurred with the light piece packed
        # next to it), which would otherwise stay as a dark dashed line through the paint. Paint is never grey, so
        # these aren't painted twice either
        ok |= (alpha >= 0.999) & (was.max(1) < 0.5) & (was.max(1) - was.min(1) < 0.12)
        if (vc[t].max(1) < DARK).all():   # a triangle of plain black cloth: any other colour in it is the same blur
            ok |= alpha >= 0.5
        if not ok.any():
            continue
        a = (alpha[ok] * mix[ok])[:, None]
        out[gy[ok], gx[ok]] = was[ok] * (1.0 - a) + acc * a
        painted += int(ok.sum())
    print('painted %d texels in %s (accent %s)' % (painted, path, np.round(acc * 255).astype(int)))
    dbg = next((a.split('=', 1)[1] for a in sys.argv[1:] if a.startswith('--debug=')), None)
    if dbg:   # which texels belong to a triangle (grey), which don't (red), over the painted picture
        v = out.copy()
        v[~covered] = v[~covered] * 0.4 + np.array([0.6, 0.0, 0.0])
        Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8)).save(dbg)
    if painted == 0:
        return
    buf = io.BytesIO()
    Image.fromarray(np.clip(np.round(out * 255.0), 0, 255).astype(np.uint8)).save(buf, 'JPEG', quality=95, subsampling=0)
    new = buf.getvalue()
    # the new picture in place of the old one in the file's data; everything after it moves along
    old_len = bv['byteLength']
    pad = (-len(new)) % 4
    delta = len(new) + pad - (old_len + ((-old_len) % 4))
    end_old = o + old_len + ((-old_len) % 4)
    bn2 = bytes(bn[:o]) + new + b'\0' * pad + bytes(bn[end_old:])
    for v in js['bufferViews']:
        if v is not bv and v.get('byteOffset', 0) >= end_old:
            v['byteOffset'] = v.get('byteOffset', 0) + delta
    bv['byteLength'] = len(new)
    js['buffers'][0]['byteLength'] = len(bn2)
    js.setdefault('asset', {}).setdefault('extras', {})['hood_detail'] = 1   # marks the file as painted
    jb = json.dumps(js, separators=(',', ':')).encode()
    jb += b' ' * ((-len(jb)) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(jb) + 8 + len(bn2)))
        f.write(struct.pack('<II', len(jb), 0x4E4F534A)); f.write(jb)
        f.write(struct.pack('<II', len(bn2), 0x004E4942)); f.write(bn2)


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    col = next((a.split('=')[1] for a in sys.argv[1:] if a.startswith('--colour=')), None)
    main(args[0], '--stats' in sys.argv, [float(c) for c in col.split(',')] if col else None)
