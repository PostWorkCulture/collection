"""A character's mouth and eyes as clean drawn shapes (Pete, 13 Dec: "Some of the characters mouths have rough
edges, check those and any other flaws that could be smoothed out").

python draw_face.py <collection/characters/<id>/<id>.glb> [<check picture .png> [dry]]
(plain Python 3 with numpy and Pillow; run after clean_character.py, step 8 in the README; "dry" writes only the
check picture)

The mouths are part of each model's 1024 colour texture, about four texels thick: jagged close up, and on some
models sculpted into the face as well (a groove with a lip that catches the light). The eyes are soft, lumpy blobs
of a dozen texels, some cut in two by a seam of the texture. The game now draws both itself
(characters/blink.gdshader): the mouth as a curve with round ends, each eye as a rounded oval, sharp at any
distance, over patches of the face's own skin colour that cover the old ones. This script measures what that needs
from the model and writes it:

- into the .glb: a second UV set (TEXCOORD_1) holding where each vertex of the face's front is on the face, in the
  model's own units (x across, y up from the mouth's middle), so the shader knows where on the face it is whatever
  the head is doing. Every other vertex is sent 8 units up, out of the way. The face round the mouth is pressed
  onto the smooth sheet fitted through the skin and lit as that sheet (as MOUTH_FLAT in clean_character.py does
  for the four worst), so no sculpted lip is left under the drawn one.
- into the .json, "_mouth": the curve (y = a + b x + c x^2 between two ends), half its thickness, its colour, how
  far the patch reaches, a skin texel to take the colour from and how the skin's shade runs across the patch
  (relative to that texel, so a recoloured template character keeps its own skin).
- into the .json, "_eyes" "drawn": each eye's middle, the half-width, half-height and roundness they share (2 an
  oval, 4 nearly a rounded box), their colour, how far their patches reach and the skin's shade across each. An eye
  a fringe or a seam hides too much of to measure is the other one mirrored.

Run on a file it has already done, it measures the mouth again and leaves the face's shape alone.
"""
import sys, json, os, io
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from reskin import skinned_node
from clean_character import Glb, quad, ss

LUM = np.array([0.299, 0.587, 0.114])
SLOTS = ["keep", "skin", "hair", "top", "bottom", "shoes", "accent", "trim"]
AWAY = 8.0            # vertices that aren't the face's front go this far up in the second UV set
SHEET_TOL = 0.035     # this near the fitted sheet is on the face's front
RIM = 0.012           # the patch fades out over this
PRESS = 0.9           # how far the face round the mouth is pressed onto the sheet
RES = 0.0015          # the face is measured as a picture from in front, this much of the model to a pixel
BOX_X = 0.3           # ... this far each side of the middle
BOX_UP, BOX_DOWN = 0.02, 0.5   # ... and from this far above the eyes to this far below
SKIN_TOL = 0.13       # a colour this near the skin's is skin
EYE_PROUD = 0.010     # the face by an eye is whatever stands no further out than the eye does, and this (hair does)
EYE_BEHIND = 0.02     # ... nor further in than this
EYE_UP = 0.12         # the eyes are measured in a picture from this far above them to as far below
EYE_GOOD = 0.72       # an eye's mark overlapping its fitted shape this well was measured; less, and it is the other's
EYE_N = (2.0, 4.0)    # how round a mark can measure: an oval .. nearly a rounded box
EYE_SOFTEN = 0.6      # ... and how much of that the drawn eye keeps (a blurred blob measures boxier than it reads)
EYE_N_MOST = 2.6      # ... up to this
EYE_SURE = 0.85       # an eye overlapping its shape this well is sure of its roundness and of how far its mark reaches


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def unlin(c):
    c = np.clip(np.asarray(c, float), 0, None)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def poly(S):
    return np.stack([np.ones(len(S)), S[:, 0], S[:, 1], S[:, 0] ** 2, S[:, 1] ** 2, S[:, 0] * S[:, 1]], 1)


def recolour(img, look, chars_dir):
    """characters/character_look.gd's recolour, so a template character is measured as the game shows it"""
    cols = look.get('colours', {})
    rp = look.get('regions', '')
    if not rp:
        return img, None
    from PIL import Image
    reg = np.asarray(Image.open(os.path.join(chars_dir, *rp.replace('res://characters/', '').split('/'))).convert('RGB'))
    slot = reg[:, :, 0] >> 5
    sh = reg[:, :, 1] / 127.5
    out = img.copy()
    for name, v in cols.items():
        if name not in SLOTS[1:]:
            continue
        c = np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0 if isinstance(v, str) else np.array(v[:3], float)
        m = slot == SLOTS.index(name)
        out[m] = np.clip(np.floor(c[None, :] * 255.0 * sh[m][:, None] + 0.5), 0, 255) / 255.0
    return out, slot


def texels(P, UV, I, tris, shape):
    """every texel inside these triangles: where it is on the model, and which texel"""
    h, w = shape
    pos, tex = [], []
    for t in tris:
        a, b, c = I[t]
        uv = UV[[a, b, c]] * [w, h] - 0.5
        lo = np.floor(uv.min(0)).astype(int); hi = np.ceil(uv.max(0)).astype(int)
        d = (uv[1, 0] - uv[0, 0]) * (uv[2, 1] - uv[0, 1]) - (uv[2, 0] - uv[0, 0]) * (uv[1, 1] - uv[0, 1])
        if abs(d) < 1e-9 or (hi - lo).max() > 2000:
            continue
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        q = np.stack([xs.ravel(), ys.ravel()], 1).astype(float)
        l1 = ((q[:, 0] - uv[0, 0]) * (uv[2, 1] - uv[0, 1]) - (uv[2, 0] - uv[0, 0]) * (q[:, 1] - uv[0, 1])) / d
        l2 = ((uv[1, 0] - uv[0, 0]) * (q[:, 1] - uv[0, 1]) - (q[:, 0] - uv[0, 0]) * (uv[1, 1] - uv[0, 1])) / d
        l0 = 1 - l1 - l2
        ins = (l0 >= -0.01) & (l1 >= -0.01) & (l2 >= -0.01)
        if ins.any():
            pos.append(l0[ins, None] * P[a] + l1[ins, None] * P[b] + l2[ins, None] * P[c])
            tex.append(q[ins].astype(int))
    pos, tex = np.vstack(pos), np.vstack(tex)
    _, first = np.unique(tex[:, 1] % h * w + tex[:, 0] % w, return_index=True)   # one of each texel
    return pos[first], tex[first] % [w, h]


def curve_near(q, co, x0, x1):
    """how far each point is from the curve y = a + bx + cx^2 between x0 and x1 (round ends), and the x of the
    curve's nearest point"""
    a, b, c = co
    x = np.clip(q[:, 0], x0, x1)
    for _ in range(8):
        f = a + b * x + c * x * x
        d1 = b + 2 * c * x
        g1 = (x - q[:, 0]) + (f - q[:, 1]) * d1
        g2 = 1 + d1 * d1 + (f - q[:, 1]) * 2 * c
        x = np.clip(x - g1 / np.maximum(g2, 0.25), x0, x1)
    return np.hypot(x - q[:, 0], a + b * x + c * x * x - q[:, 1]), x


def curve_dist(q, co, x0, x1):
    return curve_near(q, co, x0, x1)[0]


def skin_like(c, skin_c):
    """is this colour the skin's, lighter or darker (a face's own shading) but the same hue"""
    l = np.maximum(c @ LUM, 1e-4)
    sl = skin_c @ LUM
    hue = np.abs(c / l[..., None] - skin_c / sl).max(-1)
    return ((hue < 0.12) & (l > 0.5 * sl) & (l < 1.5 * sl)) | (np.linalg.norm(c - skin_c, axis=-1) < SKIN_TOL)


def blobs(M):
    """label the connected marks in a mask (1, 2, ...; 0 outside)"""
    lab = np.zeros(M.shape, int)
    nxt = 0
    for y0, x0 in zip(*np.nonzero(M)):
        if lab[y0, x0]:
            continue
        nxt += 1
        lab[y0, x0] = nxt
        stack = [(y0, x0)]
        while stack:
            cy, cx = stack.pop()
            for ny in (cy - 1, cy, cy + 1):
                for nx in (cx - 1, cx, cx + 1):
                    if 0 <= ny < M.shape[0] and 0 <= nx < M.shape[1] and M[ny, nx] and not lab[ny, nx]:
                        lab[ny, nx] = nxt
                        stack.append((ny, nx))
    return lab


def box_mean(A, k):
    """the mean over a square of 2k+1 pixels"""
    C = np.pad(A, ((k + 1, k), (k + 1, k))).cumsum(0).cumsum(1)
    return (C[2 * k + 1:, 2 * k + 1:] - C[:-2 * k - 1, 2 * k + 1:] - C[2 * k + 1:, :-2 * k - 1] + C[:-2 * k - 1, :-2 * k - 1]) / (2 * k + 1) ** 2


def measure(g, meta, chars_dir, cid):
    from PIL import Image
    js = g.js
    n = skinned_node(js)
    sk = js['skins'][js['nodes'][n]['skin']]
    names = [js['nodes'][j]['name'] for j in sk['joints']]
    prim = js['meshes'][js['nodes'][n]['mesh']]['primitives'][0]
    at = prim['attributes']
    P = g.get(at['POSITION']).astype(float)
    UV = g.get(at['TEXCOORD_0']).astype(float)
    J = g.get(at['JOINTS_0']).astype(int)
    W4 = g.get(at['WEIGHTS_0']).astype(float)
    I = g.get(prim['indices']).ravel().astype(int).reshape(-1, 3)
    hi = names.index('Head')
    wh = ((J == hi) * W4).sum(1) / np.maximum(W4.sum(1), 1e-9)
    eyed = meta.get('_eyes', {})
    eyes = np.array([e['pos'] for e in eyed.get('eyes', [])], float)
    assert len(eyes), cid + ': no "_eyes" in the json (find_eyes.py first)'
    eye_y, eye_z = eyes[:, 1].mean(), eyes[:, 2].mean()
    eh = max(e['h'] for e in eyed['eyes'])
    mat = js['materials'][prim['material']]
    im = js['images'][js['textures'][mat['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    bv = js['bufferViews'][im['bufferView']]
    o = bv.get('byteOffset', 0)
    img = np.asarray(Image.open(io.BytesIO(bytes(g.bn[o:o + bv['byteLength']]))).convert('RGB')).astype(float) / 255.0
    img, slot = recolour(img, meta.get('_look', {}), chars_dir)
    th, tw = img.shape[:2]

    # ---- the texels of the head's front under the eyes (triangles by the box they reach into, not by their
    # corners: Wednesday's face is a few big ones)
    box_lo = np.array([-BOX_X, eye_y - BOX_DOWN, eye_z - 0.16]); box_hi = np.array([BOX_X, eye_y + BOX_UP, 9.0])
    T = P[I]
    reach = (wh[I] > 0.5).all(1) & (T.max(1) > box_lo).all(1) & (T.min(1) < box_hi).all(1)
    sp, st = texels(P, UV, I, np.nonzero(reach)[0], (th, tw))
    inb = ((sp > box_lo) & (sp < box_hi)).all(1)
    sp, st = sp[inb], st[inb]
    sc = img[st[:, 1], st[:, 0]]
    lum = sc @ LUM
    under_y = eye_y - eh * 0.5 - 0.035
    mid = (sp[:, 1] < under_y) & (np.abs(sp[:, 0]) < 0.16) & (sp[:, 1] > eye_y - 0.36) & (sp[:, 2] > eye_z - 0.1)
    # (the skin's colour: what lies just under and between the eyes, above any mouth)
    cheek = (np.abs(sp[:, 0]) < 0.11) & (sp[:, 1] < under_y) & (sp[:, 1] > under_y - 0.07) & (sp[:, 2] > eye_z - 0.06)
    skin_c = np.median(sc[cheek], 0)
    is_skin = skin_like(sc, skin_c) if slot is None else (slot[st[:, 1], st[:, 0]] == 1)
    fit = mid & is_skin
    coef = np.linalg.lstsq(quad(sp[fit]), sp[fit, 2], rcond=None)[0]
    fit &= np.abs(sp[:, 2] - quad(sp) @ coef) < 0.012
    coef = np.linalg.lstsq(quad(sp[fit]), sp[fit, 2], rcond=None)[0]
    on = np.abs(sp[:, 2] - quad(sp) @ coef) < SHEET_TOL

    # ---- the face from in front, as a picture: each texel on the sheet splatted where it sits
    W_, H_ = int(2 * BOX_X / RES), int((BOX_UP + BOX_DOWN) / RES)
    px = ((sp[on, 0] + BOX_X) / RES).astype(int)
    py = ((eye_y + BOX_UP - sp[on, 1]) / RES).astype(int)
    texel = float(np.sqrt(len(np.unique((py // 4) * 9999 + px // 4)) * (4 * RES) ** 2 / max(on.sum(), 1)))
    r = max(1, int(np.ceil(texel / RES * 0.75)))
    pic = np.zeros((H_, W_, 3)); cnt = np.zeros((H_, W_))
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1):
            wgt = max(0.05, 1.0 - np.hypot(dx, dy) / (r + 0.5))
            ix = np.clip(px + dx, 0, W_ - 1); iy = np.clip(py + dy, 0, H_ - 1)
            np.add.at(pic, (iy, ix), sc[on] * wgt); np.add.at(cnt, (iy, ix), wgt)
    have = cnt > 0
    pic = pic / np.maximum(cnt, 1e-9)[:, :, None]
    X = (np.arange(W_) + 0.5) * RES - BOX_X
    Y = eye_y + BOX_UP - (np.arange(H_) + 0.5) * RES
    XX, YY = np.meshgrid(X, Y)
    plum = pic @ LUM
    pskin = have & skin_like(pic, skin_c)
    k = int(0.045 / RES)
    near_skin = box_mean(pskin.astype(float), k)
    skin_here = box_mean(plum * pskin, k) / np.maximum(near_skin, 1e-6)   # the skin's own light and dark round each pixel

    # ---- the drawn mouth: the biggest dark mark under the eyes with skin all the way round it (so not the collar
    # under the chin, hair at the cheeks or the eyes), and a curve through it
    darkm = have & (near_skin > 0.15) & (plum < 0.6 * skin_here)
    lab = blobs(box_mean(darkm.astype(float), 2) > 0) * darkm   # (pieces a seam or a jag cut apart count as one)
    best, pick = 0, 0
    grow = int(0.009 / RES)
    for i in range(1, lab.max() + 1):
        m = lab == i
        n_px = int(m.sum())
        if n_px < 40 or n_px <= best:
            continue
        ys_, xs_ = np.nonzero(m)
        if Y[ys_.min()] > under_y or np.abs(X[xs_]).max() > 0.2:
            continue
        ringm = (box_mean(m.astype(float), grow) > 0) & ~darkm
        if (pskin & ringm).sum() < 0.6 * ringm.sum():   # (a template character's has specks of other colours round it)
            continue
        best, pick = n_px, i
    assert pick, cid + ': no drawn mouth found'
    cand = lab == pick
    if os.environ.get('MOUTH_DEBUG'):
        from PIL import Image as _I
        dbg = np.stack([have * 0.3 + cand * 0.7, pskin * 0.6, darkm * 0.8], 2)
        _I.fromarray((np.clip(dbg, 0, 1) * 255).astype(np.uint8)).save(os.path.join(os.environ['MOUTH_DEBUG'], cid + '_mask.png'))
    dark_l = np.percentile(plum[cand], 8)
    dk = np.clip((skin_here - plum) / np.maximum(skin_here - dark_l, 1e-6), 0, 1) * have * (near_skin > 0.15)
    x, y, w = XX[cand], YY[cand], dk[cand]
    A = np.stack([np.ones(len(x)), x, x * x], 1)
    co = np.linalg.lstsq(A * w[:, None], y * w, rcond=None)[0]
    # (again with its soft edge and any piece a seam cut off: whatever is dark within reach of the curve)
    soft = have & (dk > 0.25) & (YY < under_y)
    pts, pw = np.stack([XX[soft], YY[soft]], 1), dk[soft]
    xa, xb = float(x.min()) - 0.03, float(x.max()) + 0.03
    for _ in range(5):
        near = curve_dist(pts, co, xa, xb) < 0.02
        A = np.stack([np.ones(near.sum()), pts[near, 0], pts[near, 0] ** 2], 1)
        co = np.linalg.lstsq(A * pw[near, None], pts[near, 1] * pw[near], rcond=None)[0]
        xa, xb = float(pts[near, 0].min()) - 0.03, float(pts[near, 0].max()) + 0.03
    q = np.stack([XX.ravel(), YY.ravel()], 1)
    Dw, Xn = curve_near(q, co, xa, xb)
    band = have & (Dw.reshape(H_, W_) < 0.028) & (near_skin > 0.15) & (YY < under_y)
    # how thick it is along its length: the dark in each slice across it, by the length along the curve
    xs = np.linspace(xa, xb, 2001)
    arc = np.concatenate([[0.0], np.cumsum(np.hypot(np.diff(xs), np.diff(co[0] + co[1] * xs + co[2] * xs * xs)))])
    step = 0.003
    sb = (np.interp(Xn.reshape(H_, W_)[band], xs, arc) / step).astype(int)
    Tk = np.zeros(int(arc[-1] / step) + 2)
    np.add.at(Tk, sb, dk[band] * RES * RES / step)
    Ts = np.convolve(Tk, np.ones(3) / 3, 'same')
    thick = float(np.median(Ts[Ts > 0.5 * Ts.max()]))
    half = thick / 2
    inside = np.nonzero(Ts > 0.5 * thick)[0]
    runs = np.split(inside, np.nonzero(np.diff(inside) > 4)[0] + 1)   # (a seam's gap doesn't end it)
    run = max(runs, key=len)
    x0 = float(np.interp(run[0] * step + 0.87 * half, arc, xs))
    x1 = float(np.interp((run[-1] + 1) * step - 0.87 * half, arc, xs))
    dark_c = np.median(pic[band & (dk > 0.85)], 0)

    # ---- the patch: far enough out to cover everything of the old mouth (its soft edge, jags, speckles)
    D = curve_dist(q, co, x0, x1).reshape(H_, W_)
    lpic = lin(pic)
    yc = float(co[0] + co[1] * (x0 + x1) / 2 + co[2] * ((x0 + x1) / 2) ** 2)
    S2 = np.stack([XX.ravel(), YY.ravel() - yc], 1)
    ring0 = (pskin & (D > half + 0.03) & (D < half + 0.1) & (YY < under_y)).ravel()
    kc = np.linalg.lstsq(poly(S2[ring0]), lpic.reshape(-1, 3)[ring0], rcond=None)[0]
    fitc = unlin(poly(S2) @ kc).reshape(H_, W_, 3)
    off = np.linalg.norm(pic - fitc, axis=2)              # how far each pixel is from the skin there
    odd = have & (D < half + 0.045) & (off > 0.1) & (near_skin > 0.25)
    reach = D[odd]
    r_in = float(np.clip((np.percentile(reach, 99.5) if len(reach) else half) + 1.5 * texel, half + 0.01, half + 0.045))
    r_out = r_in + RIM

    # ---- the skin's colour across the patch, from the skin just round it
    ring = (pskin & (D > r_in) & (D < r_in + 0.07) & (off < 0.08) & (YY < under_y + 0.02)).ravel()
    kc = np.linalg.lstsq(poly(S2[ring]), lpic.reshape(-1, 3)[ring], rcond=None)[0]
    err = np.abs(lpic.reshape(-1, 3)[ring] - poly(S2[ring]) @ kc)
    # ... relative to one quiet texel there: skin on every side for 3 texels, as flat as can be, near the middle
    ds = curve_dist(np.stack([sp[:, 0], sp[:, 1]], 1), co, x0, x1)
    best, ref = 1e9, None
    for i in np.nonzero(on & is_skin & (ds > r_out + 2 * texel) & (ds < r_out + 0.06) & (sp[:, 1] < under_y))[0]:
        tx, ty = st[i]
        if tx < 3 or ty < 3 or tx > tw - 4 or ty > th - 4:
            continue
        blk = img[ty - 3:ty + 4, tx - 3:tx + 4].reshape(-1, 3)
        if not skin_like(blk, skin_c).all() or (slot is not None and (slot[ty - 3:ty + 4, tx - 3:tx + 4] != 1).any()):
            continue
        sd = float(blk.std(0).sum()) + 0.02 * abs(float(sp[i, 0]))
        if sd < best:
            best, ref = sd, i
    assert ref is not None, cid + ': no quiet skin texel by the mouth'
    tx, ty = st[ref]
    tap5 = np.mean([lin(img[ty, tx]), lin(img[ty, tx - 1]), lin(img[ty, tx + 1]), lin(img[ty - 1, tx]), lin(img[ty + 1, tx])], 0)   # (the shader's five taps)
    ratio = kc / np.maximum(tap5, 1e-4)[None, :]

    out = {
        "y": round(yc, 5),
        "curve": [round(float(co[0] - yc), 5), round(float(co[1]), 5), round(float(co[2]), 5)],
        "x": [round(float(x0), 5), round(float(x1), 5)],
        "half": round(float(half), 5),
        "patch": [round(r_in, 5), round(r_out, 5)],
        "dark": [round(float(v), 4) for v in lin(dark_c)],
        "ref": [round((tx + 0.5) / tw, 6), round((ty + 0.5) / th, 6)],
        "skin": [[round(float(v), 5) for v in ratio[:, ch]] for ch in range(3)],
    }
    eyes_out, einfo = measure_eyes(cid, P, UV, I, wh, img, slot, skin_c, eyed, eye_y, eye_z, yc, tap5)
    vcol = img[np.clip((UV[:, 1] % 1.0 * th).astype(int), 0, th - 1), np.clip((UV[:, 0] % 1.0 * tw).astype(int), 0, tw - 1)]
    vt = (np.clip((UV[:, 1] % 1.0 * th).astype(int), 0, th - 1), np.clip((UV[:, 0] % 1.0 * tw).astype(int), 0, tw - 1))
    vskin = skin_like(vcol, skin_c) if slot is None else (slot[vt] == 1)
    vdark = (vcol @ LUM) < 0.45 * (skin_c @ LUM)
    info = dict(I=I, P=P, wh=wh, coef=coef, at=at, eye_y=eye_y, eye_z=eye_z, yc=yc, vskin=vskin, vdark=vdark,
                pic=pic, have=have, S2=S2, kc=kc, dark_c=dark_c, D=D, shape=(H_, W_), eyes=einfo)
    print(f'MOUTH {cid}: texel {texel * 1000:.1f} mm; {eye_y - yc:.3f} under the eyes, tilt {co[1]:+.3f}, bend {co[2]:.2f}, x {x0:+.3f}..{x1:+.3f}, '
          f'thick {thick * 1000:.1f} mm; patch out to {r_in * 1000:.0f} mm ({int(odd.sum())} odd pixels); '
          f'skin fit off by {err.mean() * 255:.1f}/255 mean, {np.percentile(err, 99) * 255:.1f} at worst')
    return out, eyes_out, info


def sup(dx, dy, a, b, n):
    """1 on the edge of the rounded oval, less inside"""
    return (np.abs(dx / a) ** n + np.abs(dy / b) ** n) ** (1.0 / n)


def measure_eyes(cid, P, UV, I, wh, img, slot, skin_c, eyed, eye_y, eye_z, yc, tap5):
    """the eyes as the texture has them, from in front: where, how big, how round, what colour, and the skin round each"""
    th, tw = img.shape[:2]
    je = eyed['eyes']
    lo = np.array([-BOX_X, eye_y - EYE_UP, eye_z - 0.16]); hi = np.array([BOX_X, eye_y + EYE_UP, 9.0])
    T = P[I]
    reach = (wh[I] > 0.5).all(1) & (T.max(1) > lo).all(1) & (T.min(1) < hi).all(1)
    sp, st = texels(P, UV, I, np.nonzero(reach)[0], (th, tw))
    inb = ((sp > lo) & (sp < hi)).all(1)
    sp, st = sp[inb], st[inb]
    sc = img[st[:, 1], st[:, 0]]
    is_skin = skin_like(sc, skin_c) if slot is None else (slot[st[:, 1], st[:, 0]] == 1)
    # the smooth sheet through the skin round the eyes; an eye may be a bump on it, hair is further out
    fit = is_skin & (np.abs(sp[:, 0]) < 0.2) & (sp[:, 2] > eye_z - 0.1)
    for tol in (0.03, 0.015, 0.012):
        coef = np.linalg.lstsq(quad(sp[fit]), sp[fit, 2], rcond=None)[0]
        fit &= np.abs(sp[:, 2] - quad(sp) @ coef) < tol
    res = sp[:, 2] - quad(sp) @ coef
    bump = max(0.0, max(float(e['pos'][2] - (quad(np.array([e['pos']], float)) @ coef)[0]) for e in je))
    proud = max(0.012, bump + EYE_PROUD)
    on = (res > -EYE_BEHIND) & (res < proud)
    W_, H_ = int(2 * BOX_X / RES), int(2 * EYE_UP / RES)
    px = ((sp[on, 0] + BOX_X) / RES).astype(int)
    py = ((eye_y + EYE_UP - sp[on, 1]) / RES).astype(int)
    texel = float(np.sqrt(len(np.unique((py // 4) * 9999 + px // 4)) * (4 * RES) ** 2 / max(on.sum(), 1)))
    r = max(1, int(np.ceil(texel / RES * 0.75)))
    pic = np.zeros((H_, W_, 3)); cnt = np.zeros((H_, W_))
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1):
            wgt = max(0.05, 1.0 - np.hypot(dx, dy) / (r + 0.5))
            ix = np.clip(px + dx, 0, W_ - 1); iy = np.clip(py + dy, 0, H_ - 1)
            np.add.at(pic, (iy, ix), sc[on] * wgt); np.add.at(cnt, (iy, ix), wgt)
    have = cnt > 0
    pic = pic / np.maximum(cnt, 1e-9)[:, :, None]
    X = (np.arange(W_) + 0.5) * RES - BOX_X
    Y = eye_y + EYE_UP - (np.arange(H_) + 0.5) * RES
    XX, YY = np.meshgrid(X, Y)
    plum = pic @ LUM
    pskin = have & skin_like(pic, skin_c)
    k = int(0.045 / RES)
    near_skin = box_mean(pskin.astype(float), k)
    skin_here = box_mean(plum * pskin, k) / np.maximum(near_skin, 1e-6)
    sl = skin_c @ LUM
    skin_here = np.where(near_skin > 0.05, skin_here, sl)

    found = []
    for e in je:
        ex, ey = e['pos'][0], e['pos'][1]
        core = have & (sup(XX - ex, YY - ey, e['w'] * 0.3, e['h'] * 0.3, 2.0) < 1)
        if core.sum() < 8:
            found.append(None); continue
        dark_l = float(np.percentile(plum[core], 15))
        dk = np.clip((skin_here - plum) / np.maximum(skin_here - dark_l, 1e-6), 0, 1) * have
        win = (np.abs(XX - ex) < 0.075) & (np.abs(YY - ey) < 0.085)
        lab = blobs((dk > 0.5) & win)
        ids = lab[core & (dk > 0.5)]
        if not len(ids):
            found.append(None); continue
        m = lab == np.bincount(ids).argmax()
        soft = (box_mean(m.astype(float), 3) > 0) & win           # (with its soft edge)
        wsum = (dk * soft).sum()
        cx = float((dk * soft * XX).sum() / wsum); cy = float((dk * soft * YY).sum() / wsum)
        ys_, xs_ = np.nonzero(m)
        bh = (Y[ys_.min()] - Y[ys_.max()]) / 2 + RES / 2
        bw = (X[xs_.max()] - X[xs_.min()]) / 2 + RES / 2
        # its half-width through the middle rows and half-height through the middle columns, to the half-dark line
        rows = np.abs(YY - cy) < 0.25 * bh
        cols = np.abs(XX - cx) < 0.25 * bw
        a = float((dk * soft * rows).sum() * RES / max(int((np.abs(Y - cy) < 0.25 * bh).sum()), 1) / 2)
        b = float((dk * soft * cols).sum() * RES / max(int((np.abs(X - cx) < 0.25 * bw).sum()), 1) / 2)
        area = float(wsum * RES * RES)
        lo_n, hi_n = EYE_N
        from math import gamma
        ratio = area / max(4 * a * b, 1e-9)
        for _ in range(40):
            mid_n = (lo_n + hi_n) / 2
            if gamma(1 + 1 / mid_n) ** 2 / gamma(1 + 2 / mid_n) < ratio: lo_n = mid_n
            else: hi_n = mid_n
        n = (lo_n + hi_n) / 2
        shape = sup(XX - cx, YY - cy, a, b, n) < 1
        both = (m & shape).sum(); either = (m | shape).sum()
        iou = float(both / max(either, 1))
        col = np.median(pic[m & (dk > 0.85)], 0) if (m & (dk > 0.85)).sum() > 4 else np.median(pic[m], 0)
        found.append(dict(c=(cx, cy), a=a, b=b, n=n, iou=iou, col=col, moved=float(np.hypot(cx - ex, cy - ey)), m=soft, dk=dk))
    ok = [f is not None and f['iou'] >= EYE_GOOD and f['moved'] < 0.02 and 0.5 < f['a'] / (0.5 * je[i]['w']) < 1.6
          and 0.5 < f['b'] / (0.5 * je[i]['h']) < 1.6 for i, f in enumerate(found)]
    good = [f for f, o in zip(found, ok) if o]
    if good:
        a = float(np.mean([f['a'] for f in good])); b = float(np.mean([f['b'] for f in good]))
        sure = [f for f in good if f['iou'] >= EYE_SURE]
        n = min(2.0 + EYE_SOFTEN * (float(np.mean([f['n'] for f in sure])) - 2.0), EYE_N_MOST) if sure else 2.3
        dark_c = np.mean([f['col'] for f in good], 0)
    else:
        a = float(np.mean([e['w'] for e in je]) * 0.5); b = float(np.mean([e['h'] for e in je]) * 0.5); n = 2.3
        cols = [f['col'] for f in found if f is not None]
        dark_c = np.mean(cols, 0) if cols else np.array([0.05, 0.05, 0.06])
    mid_x = float(np.mean([e['pos'][0] for e in je]))
    cs, how = [], []
    for i, e in enumerate(je):
        if ok[i]:
            cs.append(found[i]['c']); how.append('measured (%.2f)' % found[i]['iou'])
        else:
            others = [j for j in range(len(je)) if j != i and ok[j]]
            why = 'not found' if found[i] is None else '%.2f' % found[i]['iou']
            if others:
                o = found[others[0]]['c']; je_o = je[others[0]]['pos']
                cs.append((2 * mid_x - o[0], o[1] + (e['pos'][1] - je_o[1]))); how.append('the other, mirrored (%s)' % why)
            else:
                cs.append((e['pos'][0], e['pos'][1])); how.append('where find_eyes.py put it (%s)' % why)
    # ---- each eye's patch and the skin's shade across it
    lpic = lin(pic)
    m_ab = min(a, b)
    reaches, skins, errs, ring_all = [], [], [], np.zeros((H_, W_), bool)
    for i, (cx, cy) in enumerate(cs):
        F = sup(XX - cx, YY - cy, a, b, n)
        f99 = 1.5                                                 # (an eye that couldn't be measured: this far, and no fringe is painted out)
        if found[i] is not None and ok[i] and found[i]['iou'] >= EYE_SURE:
            old = found[i]['m'] & (found[i]['dk'] > 0.25) & (F < 2.6)
            if old.sum():
                f99 = max(f99, float(np.percentile(F[old], 99.5)))
        reaches.append(f99 + 2.0 * texel / m_ab)
    p_in = float(np.clip(max(reaches), 1.3, 2.1))
    p_out = p_in + RIM / m_ab
    for i, (cx, cy) in enumerate(cs):
        F = sup(XX - cx, YY - cy, a, b, n)
        S = np.stack([(XX - cx).ravel(), (YY - cy).ravel()], 1)
        flat = lpic.reshape(-1, 3)
        ring = (pskin & (F > p_in) & (F < p_out + 0.03 / m_ab)).ravel()
        if ring.sum() < 60:
            ring = (pskin & (F > 1.2) & (F < p_out + 0.05 / m_ab)).ravel()
        if ring.sum() < 20:
            kc = np.zeros((6, 3)); kc[0] = lin(skin_c); err = np.zeros(1)
        else:
            kc = np.linalg.lstsq(poly(S[ring]), flat[ring], rcond=None)[0]
            off = np.abs(flat - poly(S) @ kc).max(1)
            ring &= off < 0.06
            kc = np.linalg.lstsq(poly(S[ring]), flat[ring], rcond=None)[0]
            err = np.abs(flat[ring] - poly(S[ring]) @ kc)
        ring_all |= ring.reshape(H_, W_)
        skins.append(kc); errs.append(float(err.mean()))
    out = {
        "c": [[round(float(c[0]), 5), round(float(c[1] - yc), 5)] for c in cs],
        "ab": [round(a, 5), round(b, 5)],
        "n": round(n, 3),
        "patch": [round(p_in, 4), round(p_out, 4)],
        "dark": [round(float(v), 4) for v in lin(dark_c)],
        "skin": [[[round(float(v), 5) for v in (kc / np.maximum(tap5, 1e-4)[None, :])[:, ch]] for ch in range(3)] for kc in skins],
    }
    info = dict(pic=pic, have=have, XX=XX, YY=YY, cs=cs, a=a, b=b, n=n, p_in=p_in, p_out=p_out, dark_c=dark_c, skins=skins,
                coef=coef, proud=proud, shape=(H_, W_))
    print(f'EYES {cid}: {a * 2000:.0f} x {b * 2000:.0f} mm, roundness {n:.2f}, at ' + ' and '.join(f'({c[0]:+.3f}, {c[1] - eye_y:+.3f}) {h}' for c, h in zip(cs, how))
          + f'; they stand up to {bump * 1000:.0f} mm proud; patch out to {p_in:.2f}x; skin fit off by ' + ', '.join(f'{e * 255:.1f}' for e in errs) + '/255')
    return out, info


def press_and_map(g, info, out, eyes_out, cid):
    """the face round the mouth onto its smooth sheet; the second UV set"""
    P, at, coef = info['P'].copy(), info['at'], info['coef']
    nv = len(P)
    res = P[:, 2] - quad(P) @ coef
    d = curve_dist(np.stack([P[:, 0], P[:, 1] - info['yc']], 1), out['curve'], out['x'][0], out['x'][1])
    # the face's front: on the sheet, or skin-coloured (a low-poly face's far corners curve away from the sheet)
    on_sheet = (np.abs(res) < SHEET_TOL) & (np.abs(P[:, 0]) < 0.26) & (P[:, 1] < info['eye_y'] + 0.1) & (P[:, 1] > info['eye_y'] - BOX_DOWN)
    front = (info['wh'] > 0.5) & (P[:, 2] > info['eye_z'] - 0.3) & (on_sheet | info['vskin'])
    # ... but by the eyes only what stands no further out than they do: skin and the eyes' own dark, not a fringe
    E = info['eyes']
    res_e = P[:, 2] - quad(P) @ E['coef']
    f_eye = np.min([sup(P[:, 0] - c[0], P[:, 1] - c[1], E['a'], E['b'], E['n']) for c in E['cs']], 0)
    by_eye = f_eye < E['p_out'] + 0.5
    face_e = (res_e > -EYE_BEHIND) & (res_e < E['proud']) & (info['vskin'] | info['vdark'])
    front &= ~by_eye | face_e
    # ... and every corner of a triangle the patch lies on (Wednesday's face is a few big triangles: one corner left
    # out and the mouth is drawn askew across all of it). A triangle of the head lying in the sheet, with a corner
    # in the patch or a point of the curve inside it.
    I = info['I']
    T = P[I]
    T2 = np.stack([T[:, :, 0], T[:, :, 1] - info['yc']], 2)
    facing = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 2] > 0
    under = np.zeros(nv, bool)

    def topmost(q, sheet, near, far):
        """the corners of the triangle on top at each of these points of the face (x, y from the mouth's middle),
        of those lying between near and far of the sheet there"""
        zs = quad(np.stack([q[:, 0], q[:, 1] + info['yc'], np.zeros(len(q))], 1)) @ sheet
        cand = np.nonzero(facing & (info['wh'][I] > 0.5).all(1) & (T2[:, :, 0].min(1) < q[:, 0].max()) & (T2[:, :, 0].max(1) > q[:, 0].min())
                          & (T2[:, :, 1].min(1) < q[:, 1].max()) & (T2[:, :, 1].max(1) > q[:, 1].min()))[0]
        best_z = np.full(len(q), -9.0); best_t = np.full(len(q), -1)
        for t in cand:
            a_, b_, c_ = T2[t]
            den = (b_[1] - c_[1]) * (a_[0] - c_[0]) + (c_[0] - b_[0]) * (a_[1] - c_[1])
            if abs(den) < 1e-12:
                continue
            w0 = ((b_[1] - c_[1]) * (q[:, 0] - c_[0]) + (c_[0] - b_[0]) * (q[:, 1] - c_[1])) / den
            w1 = ((c_[1] - a_[1]) * (q[:, 0] - c_[0]) + (a_[0] - c_[0]) * (q[:, 1] - c_[1])) / den
            w2 = 1 - w0 - w1
            z = w0 * T[t, 0, 2] + w1 * T[t, 1, 2] + w2 * T[t, 2, 2]
            up = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (z > best_z) & (z - zs > near) & (z - zs < far)
            best_z[up] = z[up]; best_t[up] = t
        return np.unique(best_t[best_t >= 0])

    gx = np.linspace(out['x'][0] - out['patch'][1], out['x'][1] + out['patch'][1], 90)
    gy = np.linspace(-0.1, 0.1, 80)
    q = np.stack([a_.ravel() for a_ in np.meshgrid(gx, gy)], 1)
    q = q[curve_dist(q, out['curve'], out['x'][0], out['x'][1]) < out['patch'][1]]
    under[I[topmost(q, coef, -0.05, 0.05)].ravel()] = True
    for c in E['cs']:
        reach_x, reach_y = E['a'] * E['p_out'], E['b'] * E['p_out']
        q = np.stack([a_.ravel() for a_ in np.meshgrid(np.linspace(c[0] - reach_x, c[0] + reach_x, 50), np.linspace(c[1] - reach_y, c[1] + reach_y, 60))], 1)
        q = q[sup(q[:, 0] - c[0], q[:, 1] - c[1], E['a'], E['b'], E['n']) < E['p_out']]
        q[:, 1] -= info['yc']
        under[I[topmost(q, E['coef'], -EYE_BEHIND - 0.01, E['proud'] + 0.004)].ravel()] = True
    added = int((under & ~front).sum())
    front |= under
    w = 1.0 - ss((d - (out['patch'][1] + 0.01)) / 0.04)
    sel = front & on_sheet & (w > 0)
    lump = float(np.abs(res[sel] * w[sel]).max()) if sel.any() else 0.0
    if 'TEXCOORD_1' in at:
        print(f'MOUTH {cid}: done before: the face is left as it is (the biggest lump {lump * 1000:.1f} mm)')
    elif lump > 0.002:
        P[sel, 2] -= res[sel] * w[sel] * PRESS
        N = g.get(at['NORMAL']).astype(float)
        nf = np.stack([-(coef[1] + 2 * coef[3] * P[:, 0] + coef[5] * P[:, 1]), -(coef[2] + 2 * coef[4] * P[:, 1] + coef[5] * P[:, 0]), np.ones(nv)], 1)
        nf /= np.linalg.norm(nf, axis=1)[:, None]
        N[sel] = N[sel] * (1 - w[sel])[:, None] + nf[sel] * w[sel][:, None]
        N[sel] /= np.maximum(np.linalg.norm(N[sel], axis=1), 1e-9)[:, None]
        g.put(at['NORMAL'], N)
        if 'TANGENT' in at:
            Tg = g.get(at['TANGENT']).astype(float)
            t3 = Tg[:, :3] - N * (Tg[:, :3] * N).sum(1)[:, None]
            Tg[:, :3] = t3 / np.maximum(np.linalg.norm(t3, axis=1), 1e-9)[:, None]
            g.put(at['TANGENT'], Tg)
        g.put(at['POSITION'], P)
        print(f'MOUTH {cid}: pressed flat: {int(sel.sum())} vertices, the biggest lump {lump * 1000:.1f} mm')
    else:
        print(f'MOUTH {cid}: already flat ({int(sel.sum())} vertices, the biggest lump {lump * 1000:.1f} mm)')
    uv2 = np.stack([P[:, 0], P[:, 1] - info['yc']], 1)
    uv2[~front, 1] += AWAY
    if 'TEXCOORD_1' in at:
        g.put(at['TEXCOORD_1'], uv2)
    else:
        like = at['TEXCOORD_0']
        assert g.js['accessors'][like]['componentType'] == 5126, 'float UVs expected'
        at['TEXCOORD_1'] = g.add(like, uv2.astype(np.float32))
    print(f'MOUTH {cid}: {int(front.sum())} of {nv} vertices are the face\'s front ({added} of them only as corners of triangles under a patch)')
    info['front'] = front


def check_picture(info, out, path):
    """the face as the texture has it, and with the mouth as the game will draw it, from in front, twice the size"""
    from PIL import Image
    H_, W_ = info['shape']
    old = info['pic'] * info['have'][:, :, None]
    d = info['D'].ravel()
    skin = poly(info['S2']) @ info['kc']
    line = np.clip((out['half'] - d) / RES + 0.5, 0, 1)[:, None]
    col = unlin(skin * (1 - line) + lin(info['dark_c'])[None, :] * line)
    patch = (1.0 - ss((d - out['patch'][0]) / (out['patch'][1] - out['patch'][0])))[:, None]
    new = (old.reshape(-1, 3) * (1 - patch) + col * patch).reshape(H_, W_, 3) * info['have'][:, :, None]
    E = info['eyes']
    He, We = E['shape']
    eold = E['pic'] * E['have'][:, :, None]
    enew = eold.reshape(-1, 3).copy()
    for c, kc in zip(E['cs'], E['skins']):
        dx, dy = (E['XX'] - c[0]).ravel(), (E['YY'] - c[1]).ravel()
        F = sup(dx, dy, E['a'], E['b'], E['n'])
        ink = np.clip((1.0 - F) / (RES / min(E['a'], E['b'])) + 0.5, 0, 1)[:, None]
        col = unlin((poly(np.stack([dx, dy], 1)) @ kc) * (1 - ink) + lin(E['dark_c'])[None, :] * ink)
        pw = (1.0 - ss((F - E['p_in']) / (E['p_out'] - E['p_in'])))[:, None]
        enew = enew * (1 - pw) + col * pw
    enew = enew.reshape(He, We, 3) * E['have'][:, :, None]
    cut = int((EYE_UP + BOX_UP) / RES)                         # (the eyes' picture, then the mouth's from where that ends)
    old = np.concatenate([eold, old[cut:]], 0); new = np.concatenate([enew, new[cut:]], 0)
    both = (np.clip(np.concatenate([old, new], 1), 0, 1) * 255).astype(np.uint8)
    Image.fromarray(both).resize((W_ * 4, both.shape[0] * 2), Image.LANCZOS).save(path)


def main(game_p, check_p=None, dry=None):
    cid = os.path.splitext(os.path.basename(game_p))[0]
    chars_dir = os.path.dirname(os.path.dirname(os.path.abspath(game_p)))
    meta_p = os.path.splitext(game_p)[0] + '.json'
    raw = open(meta_p, encoding='utf-8-sig').read()
    meta = json.loads(raw)
    g = Glb(game_p)
    out, eyes_out, info = measure(g, meta, chars_dir, cid)
    press_and_map(g, info, out, eyes_out, cid)
    if check_p:
        check_picture(info, out, check_p)
    if dry:
        return
    g.save(game_p)
    meta['_mouth'] = out
    meta['_eyes']['drawn'] = eyes_out
    with open(meta_p, 'w', encoding='utf-8', newline='\n') as f:
        f.write(json.dumps(meta, indent=1, ensure_ascii=False) + ('\n' if raw.endswith('\n') else ''))
    print(f'FACE {cid}: wrote {game_p}, and "_mouth" and "_eyes" "drawn" in {os.path.basename(meta_p)}')


if __name__ == '__main__':
    main(*sys.argv[1:4])
