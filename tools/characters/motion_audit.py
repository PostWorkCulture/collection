"""List the jerks in a character's motion log (collection/characters/character_review.gd, --set=motion).

python motion_audit.py <folder of <id>_motion.csv> [--top=12] [--ids=kitty,puffa]     (plain Python 3 with numpy)

The log has where the head, hands, feet, hips and chest are 60 times a second, and which way the face points. A
smooth move changes speed gradually; a glitch (a pop when a clip starts, a loop that doesn't join, a blend that
snaps) shows as one frame where a part's speed jumps. For each part this finds the frames where the speed changes by
more than JUMP m/s in one frame (hands and feet: JUMP_LIMB) or the face swings more than TURN degrees in one frame,
and prints them by segment, worst first, with a one-line verdict per character.
"""
import sys, os, csv
import numpy as np

FPS = 60.0
JUMP = 2.0         # m/s in one frame for the hips, chest and head (120 m/s^2: more than any real start or stop)
JUMP_LIMB = 6.0    # m/s in one frame for hands and feet (the arm pump and footfalls of the sprint, played at 1.34x for
                   # 8.5 m/s, reach 5.6; a pop is tens)
TURN = 9.0         # degrees the face may swing in one frame (540 degrees a second)
LIMBS = ('LeftHand', 'RightHand', 'LeftFoot', 'RightFoot')
# a change of state the player asks for (a jump, going down) is allowed its first frames of snap
SETTLE = 3


def audit(path):
    rows = list(csv.reader(open(path)))
    head, rows = rows[0], rows[1:]
    labels = [r[1] for r in rows]
    A = np.array([[float(x) for x in r[2:]] for r in rows])
    bones = [h[:-2] for h in head[2::3]][:-1]
    out = []
    seg_start = [i for i in range(len(labels)) if i == 0 or labels[i] != labels[i - 1]]
    start_of = np.zeros(len(labels), int)
    for s in seg_start:
        start_of[s:] = s
    for k, b in enumerate(bones):
        p = A[:, k * 3:k * 3 + 3]
        v = np.diff(p, axis=0) * FPS                      # m/s between frames i and i+1
        dv = np.linalg.norm(np.diff(v, axis=0), axis=1)   # the change of speed at frame i+1
        lim = JUMP_LIMB if b in LIMBS else JUMP
        for i in np.nonzero(dv > lim)[0]:
            f = i + 1
            if f - start_of[f] < SETTLE:
                continue
            out.append((dv[i] / lim, labels[f], b, f, f'speed jumps {dv[i]:.1f} m/s in a frame (limit {lim})'))
    fwd = A[:, len(bones) * 3:len(bones) * 3 + 3]
    fwd = fwd / np.maximum(np.linalg.norm(fwd, axis=1), 1e-9)[:, None]
    ang = np.degrees(np.arccos(np.clip((fwd[1:] * fwd[:-1]).sum(1), -1, 1)))
    for i in np.nonzero(ang > TURN)[0]:
        f = i + 1
        if f - start_of[f] < SETTLE:
            continue
        out.append((ang[i] / TURN, labels[f], 'face', f, f'swings {ang[i]:.1f} degrees in a frame (limit {TURN})'))
    # how level the head is kept (degrees the face points up or down), by segment
    pitch = np.degrees(np.arcsin(np.clip(fwd[:, 1], -1, 1)))
    return out, labels, pitch, len(rows)


def main():
    folder = sys.argv[1]
    top = 12
    ids = None
    for a in sys.argv[2:]:
        if a.startswith('--top='):
            top = int(a[6:])
        elif a.startswith('--ids='):
            ids = a[6:].split(',')
    files = sorted(f for f in os.listdir(folder) if f.endswith('_motion.csv'))
    bad = 0
    for f in files:
        cid = f[:-len('_motion.csv')]
        if ids and cid not in ids:
            continue
        out, labels, pitch, n = audit(os.path.join(folder, f))
        # one line per (segment, part): the worst frame and how many
        worst = {}
        for score, seg, b, fr, msg in out:
            key = (seg, b)
            if key not in worst or score > worst[key][0]:
                worst[key] = (score, fr, msg, worst.get(key, (0, 0, '', 0))[3] + 1)
            else:
                worst[key] = worst[key][:3] + (worst[key][3] + 1,)
        segs = sorted({s for s, _ in worst})
        print(f'== {cid}: {n} frames, {len(out)} jerky frames in {len(segs)} of {len(set(labels))} segments' + ('' if out else ': SMOOTH'))
        for (seg, b), (score, fr, msg, cnt) in sorted(worst.items(), key=lambda kv: -kv[1][0])[:top]:
            print(f'   {seg:24s} {b:10s} x{cnt:<3d} worst at frame {fr} ({fr / FPS:.2f} s): {msg}')
        bad += len(out)
    print('AUDIT', 'clean' if bad == 0 else f'{bad} jerky frames')


if __name__ == '__main__':
    main()
