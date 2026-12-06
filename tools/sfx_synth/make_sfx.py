"""Makes the game's synthesised sound cues (Pete, 3 Dec) into collection/audio/sfx/ as mp3s.

    python tools/sfx_synth/make_sfx.py            (needs numpy and ffmpeg on PATH)

The web game's sounds (1v1's own files) are left alone; these fill the gaps found in the 3 Dec sound review:
- star_last:   the 10th star, a brighter four-note chime than the usual pickup ("bing")
- cash_in:     5 s of depositing at the shop (CASH_TIME; 2 s until Pete's 4 Dec change), a rising shimmer with coins ticking faster
- cash_fail:   a cash-in cut short (shot or stepped off), a soft falling two-note
- aim_a..aim_d: four subtle options for "someone is aiming at you" (Pete picks one)
- dragon_roar, dragon_fire, dragon_snore: the Valley fort's cave dragon (4 Dec) waking, breathing fire, asleep
- star_a..star_d: four options for an ordinary star pickup in place of "bing" (Pete picks one)
- the small sounds (5 Dec): pick_gun, pick_ammo, pick_item, pick_boost, pick_bat, jump, jump_air,
  land_soft, ladder1, ladder2, crouch
- the speed boost (6 Dec): pick_boost (now a punchy zap), boost_hum (a seamless 1 s loop while it runs), boost_end
- King of the Hill (6 Dec): crown_take (a regal sting), crown_lost (a falling clink), crown_home (a soft chime),
  hill_tick (a gentle tick each point in the Hill)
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


def dragon_roar():
    """the cave dragon waking: a low growl falling in pitch, rough with a fast flutter"""
    secs = 1.6
    t = t_of(secs)
    f = 96.0 - 28.0 * (t / secs) + 3.0 * np.sin(2 * np.pi * 5.5 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = sum(np.sin(k * ph) / k for k in range(1, 14))
    growl = saw * (0.7 + 0.3 * np.sin(2 * np.pi * 27 * t)) + rng.normal(0, 0.35, len(t))
    env = np.minimum(1, t / 0.18) * np.minimum(1, (secs - t) / 0.5)
    return finish(lowpass(growl * env, 900), 0.85, 0.05)


def dragon_fire():
    """its fire: a roaring rush of air with a deep rumble and crackle under it"""
    secs = 2.6
    t = t_of(secs)
    rush = lowpass(rng.normal(0, 1, len(t)), 1700)
    rush = highpass(rush, 120)
    rumble = np.sin(2 * np.pi * (52 + 10 * np.sin(2 * np.pi * 0.7 * t)) * t) * 0.5
    crackle = np.zeros(len(t))
    for _ in range(90):
        i = int(rng.uniform(0.1, secs - 0.3) * SR)
        n = int(SR * 0.006)
        crackle[i:i + n] += rng.normal(0, 1, n) * np.exp(-np.arange(n) / (SR * 0.0015)) * rng.uniform(0.3, 1.0)
    env = np.minimum(1, t / 0.12) * np.minimum(1, (secs - t) / 0.45)
    swell = 0.8 + 0.2 * np.sin(2 * np.pi * 1.3 * t)
    return finish((rush * 1.0 + rumble + crackle * 0.5) * env * swell, 0.85, 0.05)


def dragon_snore():
    """asleep: a slow breath in and a rumbling breath out (loops)"""
    secs = 3.2
    t = t_of(secs)
    breath = lowpass(rng.normal(0, 1, len(t)), 700)
    inhale = np.sin(np.pi * np.clip(t / 1.3, 0, 1)) ** 2 * 0.5
    exhale = np.sin(np.pi * np.clip((t - 1.5) / 1.6, 0, 1)) ** 2
    rumble = np.sin(2 * np.pi * 38 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 19 * t)) * exhale
    return finish(breath * (inhale + exhale * 0.7) + rumble * 0.8, 0.6, 0.0)


# ---------------------------------------------------------------- 5 Dec: the small sounds (Pete: "we need alot more
# fx sounds - subtle ones"), each short and quiet, played at small ranges

def noise(secs):
    return rng.normal(0, 1, int(SR * secs))


def env_ad(t, attack, decay):
    return np.minimum(1, t / attack) * np.exp(-t * decay)


def star_a():
    """star option a, sparkle: a quick bright two-note rise (E6, B6) with a breath of shimmer"""
    out = np.zeros(int(SR * 0.9))
    place(out, bell(1318.5, 0.8, 7.0), 0.0)
    place(out, bell(1975.5, 0.8, 6.0) * 0.8, 0.06)
    t = t_of(0.6)
    sh = highpass(noise(0.6), 6000) * env_ad(t, 0.02, 9.0)
    place(out, sh * 0.08, 0.04)
    return finish(out, 0.75, 0.1)


def star_b():
    """star option b, pluck: three soft marimba notes running up (C6 E6 G6), woody and round"""
    out = np.zeros(int(SR * 0.7))
    for k, f in enumerate([1046.5, 1318.5, 1568.0]):
        t = t_of(0.4)
        s = (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 4.0 * f * t) * np.exp(-t * 40)) * env_ad(t, 0.002, 14)
        place(out, s * (0.8 + 0.1 * k), 0.05 * k)
    return finish(lowpass(out, 6000), 0.7, 0.08)


def star_c():
    """star option c, glass: one clear high chime that blooms and rings, a slow shimmer on its tail"""
    t = t_of(1.2)
    s = bell(1760.0, 1.2, 3.5, ((1, 1.0), (2.0, 0.2), (2.76, 0.18), (5.4, 0.05)))
    s *= 1.0 + 0.15 * np.sin(2 * np.pi * 6 * t)
    return finish(s, 0.6, 0.15)


def star_d():
    """star option d, coin blip: a short ting that flicks up an octave, playful"""
    out = np.zeros(int(SR * 0.5))
    place(out, bell(1567.98, 0.08, 30.0, ((1, 1.0), (2.0, 0.3))), 0.0)
    place(out, bell(3135.96, 0.45, 10.0, ((1, 1.0), (2.0, 0.2), (3.0, 0.08))), 0.07)
    return finish(out, 0.6, 0.06)


def pick_gun():
    """a gun picked up: a hand closing on metal and a short slide click"""
    out = np.zeros(int(SR * 0.4))
    t = t_of(0.08)
    grab = lowpass(noise(0.08), 1800) * env_ad(t, 0.002, 60) + np.sin(2 * np.pi * 140 * t) * env_ad(t, 0.002, 45) * 0.6
    place(out, grab, 0.0)
    for at, f in [(0.12, 3100), (0.19, 2300)]:
        t = t_of(0.04)
        clk = (np.sin(2 * np.pi * f * t) + highpass(noise(0.04), 2500) * 0.6) * env_ad(t, 0.0008, 160)
        place(out, clk * 0.7, at)
    return finish(out, 0.7, 0.03)


def pick_ammo():
    """ammo topped up: three little shell clinks"""
    out = np.zeros(int(SR * 0.35))
    for k, at in enumerate([0.0, 0.055, 0.12]):
        f = 4200 + rng.uniform(-400, 400)
        s = bell(f, 0.15, 45.0, ((1, 1.0), (1.47, 0.5), (2.32, 0.25))) * (1.0 - 0.2 * k)
        place(out, s, at)
    return finish(highpass(out, 1200), 0.55, 0.03)


def pick_item():
    """a mine or stun picked up: a soft rounded pop, rising"""
    t = t_of(0.18)
    f = 380 + 520 * (t / 0.18) ** 0.6
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(t, 0.004, 22)
    t2 = t_of(0.05)
    tap = lowpass(noise(0.05), 2500) * env_ad(t2, 0.001, 120)
    out = np.zeros(int(SR * 0.25))
    place(out, s, 0.0)
    place(out, tap * 0.4, 0.0)
    return finish(out, 0.6, 0.03)


def pick_boost():
    """a speed boost picked up (6 Dec, Pete: "much more fun"): a punchy electric zap, a quick crackle and a bright
    whoosh that shoots up two octaves"""
    noise(0.45)   # (the old swish's draw: keeps the shared random numbers where they were for the sounds after it)
    r = np.random.default_rng(31)
    secs = 0.6
    t = t_of(secs)
    # the zap: a buzzy saw that leaps up, square-ish and bright, quickly gone
    f = 220 * 2 ** (2.2 * np.minimum(1, t / 0.25))
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1.0) - 1
    zap = np.tanh(3 * saw) * env_ad(t, 0.002, 7.5)
    # crackle: sparse sharp clicks in the first quarter second
    crk = np.zeros_like(t)
    for at in r.uniform(0.0, 0.22, 18):
        place(crk, highpass(r.normal(0, 1, int(SR * 0.006)), 3000) * np.exp(-np.arange(int(SR * 0.006)) / SR * 600), at)
    # the whoosh riding up
    air = highpass(lowpass(r.normal(0, 1, len(t)), 7000), 1500) * np.sin(np.pi * np.minimum(1, t / 0.5)) ** 2
    thump = np.sin(2 * np.pi * (90 - 40 * t) * t) * env_ad(t, 0.002, 25)
    return finish(zap * 0.45 + crk * 0.5 + air * 0.35 + thump * 0.6, 0.8, 0.06)


def boost_hum():
    """the boost running (6 Dec): a light electric hum with a soft crackle, 1 s, loops seamlessly (whole-hertz
    partials and a crackle pattern that wraps)"""
    r = np.random.default_rng(41)
    secs = 1.0
    t = t_of(secs)
    hum = (np.sin(2 * np.pi * 110 * t) * 0.5 + np.sin(2 * np.pi * 220 * t) * 0.3 + np.sin(2 * np.pi * 333 * t) * 0.12
           + np.sin(2 * np.pi * 660 * t) * 0.08) * (0.8 + 0.2 * np.sin(2 * np.pi * 6 * t))
    crk = np.zeros(len(t) + int(SR * 0.01))
    for at in r.uniform(0.0, secs, 14):
        n = int(SR * 0.005)
        place(crk, highpass(r.normal(0, 1, n), 3500) * np.exp(-np.arange(n) / SR * 700) * r.uniform(0.3, 1.0), at)
    tail = crk[len(t):]
    crk = crk[: len(t)]
    crk[: len(tail)] += tail   # wrap
    return finish(hum * 0.7 + crk * 0.35, 0.5, 0.0)


def boost_end():
    """the boost running out (6 Dec): a power-down, a falling buzzy tone and a soft fizzle"""
    r = np.random.default_rng(51)
    secs = 0.7
    t = t_of(secs)
    f = 520 * 2 ** (-2.0 * t / secs)
    ph = np.cumsum(f) / SR
    tone = np.tanh(2.5 * (2 * (ph % 1.0) - 1)) * env_ad(t, 0.005, 4.5)
    fizz = highpass(lowpass(r.normal(0, 1, len(t)), 5000), 1200) * env_ad(t, 0.01, 6)
    return finish(lowpass(tone, 3500) * 0.6 + fizz * 0.25, 0.55, 0.08)


def pick_bat():
    """the bat picked up: a dry wooden knock in the hand"""
    t = t_of(0.2)
    knock = (np.sin(2 * np.pi * 420 * t) + 0.5 * np.sin(2 * np.pi * 980 * t) + 0.25 * np.sin(2 * np.pi * 1730 * t)) * env_ad(t, 0.001, 38)
    knock += lowpass(noise(0.2), 3000) * env_ad(t, 0.001, 90) * 0.5
    return finish(knock, 0.6, 0.03)


def jump():
    """a jump: a short cloth swish and a soft push off the floor"""
    secs = 0.22
    t = t_of(secs)
    swish = highpass(lowpass(noise(secs), 3200), 400) * np.sin(np.pi * np.minimum(1, t / secs)) ** 1.5
    push = np.sin(2 * np.pi * (110 - 50 * t / secs) * t) * env_ad(t, 0.003, 40)
    return finish(swish * 0.5 + push * 0.6, 0.5, 0.03)


def jump_air():
    """the double jump: a lighter puff of air, a touch higher"""
    secs = 0.26
    t = t_of(secs)
    puff = highpass(lowpass(noise(secs), 4500), 900) * env_ad(t, 0.01, 14)
    return finish(puff, 0.45, 0.04)


def land_soft():
    """a short drop: a padded little thump, no crunch"""
    t = t_of(0.16)
    thud = np.sin(2 * np.pi * (95 - 35 * t / 0.16) * t) * env_ad(t, 0.002, 30)
    scuff = lowpass(noise(0.16), 1800) * env_ad(t, 0.002, 45) * 0.5
    return finish(thud + scuff, 0.5, 0.03)


def ladder1():
    """a hand or foot on a ladder rung: a small hollow tap"""
    t = t_of(0.14)
    s = (np.sin(2 * np.pi * 620 * t) + 0.4 * np.sin(2 * np.pi * 1550 * t)) * env_ad(t, 0.001, 45)
    s += lowpass(noise(0.14), 2500) * env_ad(t, 0.001, 110) * 0.6
    return finish(s, 0.5, 0.02)


def ladder2():
    """the other rung tap, a little lower"""
    t = t_of(0.14)
    s = (np.sin(2 * np.pi * 540 * t) + 0.4 * np.sin(2 * np.pi * 1380 * t)) * env_ad(t, 0.001, 42)
    s += lowpass(noise(0.14), 2500) * env_ad(t, 0.001, 110) * 0.6
    return finish(s, 0.5, 0.02)


def crouch():
    """crouching or standing: a quiet cloth rustle"""
    secs = 0.25
    t = t_of(secs)
    n = highpass(lowpass(noise(secs), 2800), 300)
    flutter = 0.6 + 0.4 * np.sin(2 * np.pi * 23 * t)
    return finish(n * flutter * np.sin(np.pi * t / secs) ** 2, 0.4, 0.02)


SMALL = (star_a, star_b, star_c, star_d,pick_gun, pick_ammo, pick_item, pick_boost, pick_bat, jump, jump_air, land_soft, ladder1, ladder2, crouch, boost_hum, boost_end)


# ---------------------------------------------------------------- King of the Hill (6 Dec)

def crown_take():
    """a bright regal sting: a brass-like fanfare figure (C5 G5 C6, the last held) over a soft bell shimmer"""
    out = np.zeros(int(SR * 1.5))
    for k, (f, at, secs) in enumerate([(523.3, 0.0, 0.16), (784.0, 0.1, 0.16), (1046.5, 0.2, 1.1)]):
        t = t_of(secs)
        ph = 2 * np.pi * f * t + 0.004 * np.sin(2 * np.pi * 5.5 * t) * (t > 0.25)   # a little vibrato on the held note
        tone = np.zeros_like(t)
        for h, a in [(1, 1.0), (2, 0.55), (3, 0.35), (4, 0.2), (5, 0.12), (6, 0.06)]:
            tone += a * np.sin(h * ph)
        env = np.minimum(1, t / 0.012) * np.exp(-t * (9.0 if secs < 0.5 else 1.8))
        place(out, tone * env * (0.7 if k < 2 else 0.9), at)
    for k, f in enumerate([2093.0, 2637.0, 3136.0]):
        place(out, bell(f, 1.0, 4.0) * 0.12, 0.2 + 0.04 * k)
    return finish(lowpass(out, 7000), 0.85, 0.2)


def crown_lost():
    """a falling clink: two metal pings dropping, then a bounce and a small rattle on the floor"""
    out = np.zeros(int(SR * 1.0))
    metal = ((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.9, 0.1))
    for k, (f, at, amp) in enumerate([(1568.0, 0.0, 1.0), (1175.0, 0.09, 0.8), (880.0, 0.34, 0.55), (880.0, 0.5, 0.3), (880.0, 0.58, 0.18)]):
        place(out, bell(f, 0.45, 9.0 + 3 * k, metal) * amp, at)
    return finish(out, 0.8, 0.1)


def crown_home():
    """a soft chime: two gentle bell notes rising (E6 then A6)"""
    out = np.zeros(int(SR * 1.4))
    place(out, bell(1318.5, 1.2, 3.0) * 0.8, 0.0)
    place(out, bell(1760.0, 1.2, 2.6), 0.16)
    return finish(lowpass(out, 6000), 0.7, 0.2)


def hill_tick():
    """a gentle tick each point in the Hill, heard only by the king: a short soft wooden-bell tap"""
    out = np.zeros(int(SR * 0.18))
    place(out, bell(1975.5, 0.16, 30.0, ((1, 1.0), (2.0, 0.2))), 0.0)
    return finish(out, 0.6, 0.02)


KING = (crown_take, crown_lost, crown_home, hill_tick)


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
    for fn in (star_last, cash_in, cash_fail, aim_a, aim_b, aim_c, aim_d, dragon_roar, dragon_fire, dragon_snore) + SMALL + KING:
        x = fn()
        if not only or fn.__name__ in only:
            write(fn.__name__, x)
