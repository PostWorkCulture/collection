"""Makes the game's synthesised sound cues (Pete, 3 Dec) into collection/audio/sfx/ as mp3s.

    python tools/sfx_synth/make_sfx.py            (needs numpy and ffmpeg on PATH)

The web game's sounds (1v1's own files) are left alone; these fill the gaps found in the 3 Dec sound review:
- star_last:   the 10th star, a brighter four-note chime than the usual pickup ("bing")
- cash_in:     5 s of depositing at the shop (CASH_TIME; 2 s until Pete's 4 Dec change), a rising shimmer with coins ticking faster
- cash_fail:   a cash-in cut short (shot or stepped off), a soft falling two-note
- aim_a..aim_d: four subtle options for "someone is aiming at you" (Pete picks one)
Every sound is deterministic (fixed seed), so a re-run makes the same files.
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "collection", "audio", "sfx")
rng = np.random.default_rng(7)


def t_of(secs):
    return np.arange(int(SR * secs)) / SR


def bell(freq, secs, decay, partials=((1, 1.0), (2.0, 0.35), (3.01, 0.12), (4.23, 0.06))):
    t = t_of(secs)
    s = np.zeros_like(t)
    for mul, amp in partials:
        s += amp * np.sin(2 * np.pi * freq * mul * t) * np.exp(-t * decay * (0.7 + mul * 0.3))
    attack = np.minimum(1.0, t / 0.004)
    return s * attack


def place(buf, snd, at):
    i = int(at * SR)
    end = min(len(buf), i + len(snd))
    buf[i:end] += snd[: end - i]


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def finish(x, peak=0.89, fade=0.02):
    n = int(SR * fade)
    if n:
        x[-n:] *= np.linspace(1, 0, n)
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


# ---------------------------------------------------------------- the cues

def star_last():
    # G5 D6 G6 B6, rolled quickly upward, a high shimmer over the top
    out = np.zeros(int(SR * 1.8))
    for k, f in enumerate([784.0, 1174.7, 1568.0, 1975.5]):
        place(out, bell(f, 1.6, 3.2) * (0.8 + 0.1 * k), 0.055 * k)
    t = t_of(1.5)
    shimmer = np.sin(2 * np.pi * 3951 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 11 * t)) * np.exp(-t * 3.0) * np.minimum(1, t / 0.12)
    place(out, shimmer * 0.12, 0.17)
    return finish(out, 0.9, 0.15)


def cash_in():
    secs = 5.0   # CASH_TIME (Pete, 4 Dec: 5 s, was 2)
    t = t_of(secs)
    # a soft pad rising a fifth over the cash-in
    f = 392.0 * (1.5 ** (t / secs))
    ph = 2 * np.pi * np.cumsum(f) / SR
    pad = np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    pad *= (0.25 + 0.75 * (t / secs) ** 1.5) * np.minimum(1, t / 0.08) * 0.32
    # coins ticking faster, from 7 a second to 22
    out = pad.copy()
    rate = 7 + 15 * (t / secs) ** 1.3
    when = 0.0
    k = 0
    while when < secs - 0.05:
        tick = bell(2600 + 250 * (k % 3) + rng.uniform(-60, 60), 0.12, 38.0, ((1, 1.0), (2.76, 0.4)))
        place(out, tick * (0.25 + 0.35 * when / secs), when)
        when += 1.0 / rate[int(when * SR)]
        k += 1
    return finish(out, 0.75, 0.05)


def cash_fail():
    out = np.zeros(int(SR * 0.6))
    for k, (f, at) in enumerate([(329.6, 0.0), (233.1, 0.12)]):
        t = t_of(0.45)
        tone = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 3 * f * t) + 0.1 * np.sin(2 * np.pi * 5 * f * t)
        tone *= np.exp(-t * 7.0) * np.minimum(1, t / 0.005)
        place(out, tone * (1.0 if k == 0 else 0.9), at)
    # a soft muffled thump under the first note
    t = t_of(0.15)
    thump = np.sin(2 * np.pi * (90 - 40 * t / 0.15) * t) * np.exp(-t * 30)
    place(out, thump * 0.6, 0.0)
    return finish(lowpass(out, 3500), 0.8, 0.05)


def aim_a():
    """a: focus tick. Two tiny dry clicks, like a lens finding focus."""
    out = np.zeros(int(SR * 0.2))
    for at, f in [(0.0, 2100), (0.075, 2500)]:
        t = t_of(0.03)
        click = np.sin(2 * np.pi * f * t) * np.exp(-t * 260) + rng.normal(0, 0.15, len(t)) * np.exp(-t * 500)
        place(out, click, at)
    return finish(highpass(out, 900), 0.6, 0.02)


def aim_b():
    """b: low pressure. A short sub swell you feel more than hear."""
    t = t_of(0.55)
    env = np.sin(np.pi * np.minimum(1, t / 0.55)) ** 2
    s = (np.sin(2 * np.pi * 98 * t) + 0.35 * np.sin(2 * np.pi * 196 * t) + 0.08 * np.sin(2 * np.pi * 294 * t)) * env
    return finish(s, 0.7, 0.03)


def aim_c():
    """c: glint. A single small high glassy ping, quick to die."""
    s = bell(3520.0, 0.35, 16.0, ((1, 1.0), (2.41, 0.25), (3.9, 0.08)))
    return finish(s, 0.45, 0.03)


def aim_d():
    """d: air. A breath of filtered noise rising, no tone at all."""
    t = t_of(0.45)
    n = rng.normal(0, 1, len(t))
    n = highpass(lowpass(n, 2600), 500)
    env = (t / 0.45) ** 1.6 * np.minimum(1, (0.45 - t) / 0.06)
    return finish(n * env, 0.5, 0.01)


def write(name, x):
    wav = os.path.join(OUT, name + ".wav")
    mp3 = os.path.join(OUT, name + ".mp3")
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-codec:a", "libmp3lame", "-b:a", "128k", mp3], check=True)
    os.remove(wav)
    print(name, f"{len(x) / SR:.2f} s")


if __name__ == "__main__":
    # names given (python make_sfx.py cash_in): only those files are written; every sound is still made in order, so
    # the shared random numbers, and so the others, stay as they were
    only = sys.argv[1:]
    for fn in (star_last, cash_in, cash_fail, aim_a, aim_b, aim_c, aim_d):
        x = fn()
        if not only or fn.__name__ in only:
            write(fn.__name__, x)
