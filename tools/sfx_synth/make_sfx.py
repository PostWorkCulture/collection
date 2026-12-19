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
- the parachute (18 Dec): chute_open (the pack's flap, a rush, the whump as it fills), chute_wind (a 2 s loop as .ogg: wind and
  the canopy's flutter), chute_fold (landing: a sigh of air and the cloth settling)
- King of the Hill (6 Dec): crown_take (a regal sting; 8 Dec: a short power-up, Pete's pick), crown_lost (a falling clink), crown_home (a soft chime),
  hill_tick (a gentle tick each point in the Hill)
- the missing sounds (7 Dec): plank1-3 and rope_creak (the Valley's rope bridges), ui_move, ui_ok, ui_back (the menus),
  pole_slide and lift_ride (the Mansion's pole and lifts), zip_run (a 1 s loop) and zip_end (zip lines), and two
  ambient loops written as .ogg: waterfall (6 s) and mill_wheel (3.93 s, half the wheel's turn)
- the pistols (8 Dec): pistol_shot and revolver_shot, in place of 1v1's pistol.mp3 (these need scipy too)
- your shot landing (8 Dec): hit_soft, a deeper, softer thud in place of 1v1's hit.mp3 (the headshot keeps its own)
- footsteps by surface (8 Dec): step_wood1-4, step_carpet1-4, step_tile1-4, step_stone1-4, step_grass1-4
- the match countdown (8 Dec): count_beat (3, 2, 1), count_go
- wildlife (8 Dec): wings, birds flapping off a roof
- the rest of the life review (8 Dec): fire_crackle, clock_tick, vacuum_hum and fountain (loops, as .ogg), vacuum_bump
- taking a star, bigger (10 Dec): star_ding, a bright ding over the pluck, played higher for each star you hold
- jump pads and crates (10 Dec): pad_boing, a cartoon spring for the launch and jump pads; crate_open, a pickup's
  crate cracking open with a pop and sparkle
- Lighthouse Cove (10 Dec): foghorn (the tide turning), and two loops as .ogg: surf (waves on the beach, 8 s) and
  harbour_lap (water at the harbour wall and the pier, 5 s)
- Sniper Splat! (12 Dec): paint_shot, a cartoon pop-gun "thwup" for every paint shot in place of the rifles' crack
  (Pete's pick, B of four)
- the stun grenade (12 Dec): stun_ring, your ears ringing with soft cartoon tweets while you're stunned
- Hide & Seek's jail (15 Dec): bar_clang1-2, a bat on the jail's iron bars, calling your team to come and free you
- Toybox's toys that harm (18 Dec; each has its own seed): the truck's truck_engine (a loop) and truck_hit; the wind-up robot's
  robot_tick and robot_wind (loops: walking, and run down winding itself back up), robot_raise (its foot up: the warning),
  robot_step and robot_stamp; a jack-in-the-box's jack_tune (2.5 s, getting faster, the game's own phrase) and jack_pop;
  the marbles' marble_rumble (a loop) and marble_hit
- Toybox's life and sound (19 Dec): the train's train_wheels (a loop) and train_whistle, the biplane's plane_hum (a loop), a
  clockwork mouse's mouse_squeak, the ballerina's music_box and the birds outside the window, birdsong (loops), and three new footsteps, four takes each: step_card (cardboard), step_brick (plastic), step_soft (bedding)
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

def _square(f, secs, decay):
    t = t_of(secs)
    ph = 2 * np.pi * f * t
    s = np.zeros_like(t)
    for h in (1, 3, 5, 7, 9):
        s += np.sin(h * ph) / h
    return s * np.exp(-t * decay) * np.minimum(1, t / 0.003)


def crown_take():
    """a power-up (Pete, 8 Dec, option d of four: "shorter and slightly quieter/lower pitch"): a quick rising arcade
    run in G (G4 B4 D5 G5 B5), a bass hit and a soft chord stab, 0.75 s; the 6 Dec brass sting was 1.5 s in C"""
    r = np.random.default_rng(81)
    out = np.zeros(int(SR * 0.75))
    notes = [392.0, 493.9, 587.3, 784.0, 987.8]
    for k, f in enumerate(notes):
        place(out, _square(f, 0.08, 20) * 0.35, 0.032 * k)
    at = 0.032 * len(notes)
    for f in [784.0, 987.8, 1174.7, 1568.0]:
        place(out, _square(f, 0.55, 4.0) * 0.18, at)
        place(out, _square(f * 1.004, 0.55, 4.0) * 0.12, at)
    t = t_of(0.4)
    place(out, np.sin(2 * np.pi * np.cumsum(42 + 88 * np.exp(-t * 38)) / SR) * np.exp(-t * 10) * 0.45, at)
    t = t_of(0.02)
    place(out, highpass(r.normal(0, 1, len(t)), 4000) * np.exp(-t * 520) * 0.2, at)
    return finish(lowpass(out, 6000), 0.88, 0.15)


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


# ---------------------------------------------------------------- 7 Dec: the missing sounds (Pete: "No sound effect from
# crossing the rickety wooden bridges? ... I feel like there are sound effects missing"). Each has its own random seed.

def stick_slip(r, secs, rate0, rate1, res, decay, wobble=0.15):
    """a creak: the stick-slip of wood or rope, a train of tiny clicks (its rate gliding from rate0 to rate1 Hz), each
    ringing the material's resonances (res: [(Hz, amp)]) for a moment"""
    t = t_of(secs)
    rate = rate0 + (rate1 - rate0) * (t / secs)
    rate *= 1.0 + wobble * np.sin(2 * np.pi * r.uniform(3, 7) * t + r.uniform(0, 6))
    ph = np.cumsum(rate) / SR
    clicks = np.zeros_like(t)
    idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
    clicks[idx] = r.uniform(0.5, 1.0, len(idx))
    n = int(SR * 0.03)
    tk = np.arange(n) / SR
    kern = np.zeros(n)
    for f, a in res:
        kern += a * np.sin(2 * np.pi * f * tk) * np.exp(-tk * decay)
    return np.convolve(clicks, kern)[: len(t)]


def _plank(seed, f0, creak_res):
    r = np.random.default_rng(seed)
    secs = 0.5
    t = t_of(secs)
    # the knock: a hollow plank under a boot, its body and two woody overtones, and a scuff of grit
    knock = (np.sin(2 * np.pi * f0 * t) + 0.45 * np.sin(2 * np.pi * f0 * 2.31 * t) + 0.2 * np.sin(2 * np.pi * f0 * 4.12 * t)) * env_ad(t, 0.0015, 26)
    knock += lowpass(r.normal(0, 1, len(t)), 2200) * env_ad(t, 0.001, 70) * 0.45
    # then it gives: a short creak where it's tied to the ropes
    creak = np.zeros_like(t)
    c = stick_slip(r, 0.3, r.uniform(110, 150), r.uniform(55, 75), creak_res, 380)
    place(creak, c * np.sin(np.pi * np.minimum(1, t_of(0.3) / 0.3)) ** 0.8, 0.05)
    return finish(knock * 0.9 + creak * 0.5, 0.6, 0.05)


def plank1():
    """a rope bridge plank stepped on: a hollow wooden knock, then a short creak as it gives"""
    return _plank(71, 175, [(820, 1.0), (1370, 0.45), (2300, 0.2)])


def plank2():
    """the same, another plank: a little higher"""
    return _plank(72, 205, [(760, 1.0), (1240, 0.5), (2150, 0.2)])


def plank3():
    """and a third, lower and looser"""
    return _plank(73, 150, [(900, 1.0), (1480, 0.4), (2500, 0.15)])


def rope_creak():
    """the bridge's ropes taking the weight: a slow strained creak of fibres, rising then easing off"""
    r = np.random.default_rng(74)
    secs = 0.85
    t = t_of(secs)
    a = stick_slip(r, secs, 38, 70, [(480, 1.0), (1150, 0.5), (1900, 0.18)], 260, 0.25)
    a *= np.sin(np.pi * t / secs) ** 1.5
    fibre = highpass(lowpass(r.normal(0, 1, len(t)), 5000), 1500) * np.sin(np.pi * t / secs) ** 2 * 0.12
    return finish(lowpass(a, 4000) + fibre, 0.5, 0.06)


def ui_move():
    """the menus: moving to another item, a tiny soft tick"""
    out = np.zeros(int(SR * 0.08))
    place(out, bell(2350, 0.07, 80, ((1, 1.0), (2.0, 0.15))), 0.0)
    return finish(out, 0.3, 0.01)


def ui_ok():
    """the menus: a choice made, two quick soft ticks stepping up"""
    out = np.zeros(int(SR * 0.22))
    place(out, bell(1568, 0.1, 50, ((1, 1.0), (2.0, 0.2))) * 0.8, 0.0)
    place(out, bell(2349, 0.15, 36, ((1, 1.0), (2.0, 0.2))), 0.055)
    return finish(out, 0.4, 0.02)


def ui_back():
    """the menus: back out, the same two ticks stepping down"""
    out = np.zeros(int(SR * 0.22))
    place(out, bell(2093, 0.1, 50, ((1, 1.0), (2.0, 0.2))) * 0.8, 0.0)
    place(out, bell(1397, 0.15, 36, ((1, 1.0), (2.0, 0.2))), 0.055)
    return finish(out, 0.35, 0.02)


def pole_slide():
    """the fireman's pole: hands and legs whizzing along polished brass, a singing metal zing"""
    r = np.random.default_rng(75)
    secs = 0.75
    t = t_of(secs)
    env = np.minimum(1, t / 0.04) * np.exp(-np.maximum(0, t - 0.45) * 9)
    ring = np.zeros_like(t)
    for mul, amp in [(1, 1.0), (2.76, 0.45), (5.4, 0.2)]:
        f = 980 * mul * (1 + 0.04 * t / secs)
        ring += amp * np.sin(2 * np.pi * np.cumsum(f) / SR)
    rub = highpass(lowpass(r.normal(0, 1, len(t)), 6500), 1800) * (0.7 + 0.3 * np.sin(2 * np.pi * 31 * t))
    thump = np.zeros_like(t)
    place(thump, np.sin(2 * np.pi * 85 * t_of(0.12)) * env_ad(t_of(0.12), 0.002, 30), 0.0)
    return finish(ring * env * 0.25 + rub * env * 0.45 + thump * 0.5, 0.5, 0.08)


def lift_ride():
    """a lift: its motor whirring up to speed for the short ride, a soft clunk and a ding on arrival"""
    r = np.random.default_rng(76)
    secs = 1.1
    t = t_of(secs)
    f = 70 + 60 * np.minimum(1, t / 0.35)
    ph = np.cumsum(f) / SR
    motor = lowpass(2 * (ph % 1.0) - 1, 900) * np.minimum(1, t / 0.06) * np.exp(-np.maximum(0, t - 0.5) * 14)
    air = highpass(lowpass(r.normal(0, 1, len(t)), 2500), 300) * np.sin(np.pi * np.minimum(1, t / 0.55)) ** 2 * 0.4
    out = motor * 0.7 + air
    place(out, np.sin(2 * np.pi * 110 * t_of(0.1)) * env_ad(t_of(0.1), 0.002, 40) * 0.6, 0.52)
    place(out, bell(1318.5, 0.55, 5.5) * 0.35, 0.55)
    return finish(out, 0.5, 0.1)


def zip_run():
    """riding a zip line (loops, 1 s): the trolley's wheels whining along the cable, a light rattle"""
    r = np.random.default_rng(77)
    secs = 1.0
    t = t_of(secs)
    whine = (np.sin(2 * np.pi * 310 * t) * 0.5 + np.sin(2 * np.pi * 620 * t) * 0.3 + np.sin(2 * np.pi * 1247 * t) * 0.12) \
        * (0.75 + 0.25 * np.sin(2 * np.pi * 23 * t))
    hiss = _loop(highpass(lowpass(r.normal(0, 1, len(t) + SR // 5), 4500), 900), len(t))
    rattle = np.zeros(len(t) + SR // 50)
    for k in range(12):   # 12 even ticks a second: wraps cleanly
        place(rattle, highpass(r.normal(0, 1, SR // 200), 2000) * np.exp(-np.arange(SR // 200) / SR * 900) * r.uniform(0.4, 1.0), k / 12.0)
    tail = rattle[len(t):]
    rattle = rattle[: len(t)]
    rattle[: len(tail)] += tail
    return finish(lowpass(whine, 5000) * 0.6 + hiss * 0.35 + rattle * 0.25, 0.5, 0.0)


def zip_end():
    """off a zip line: the handle's metal clunk"""
    out = np.zeros(int(SR * 0.4))
    place(out, bell(520, 0.35, 16, ((1, 1.0), (2.76, 0.5), (5.4, 0.2))), 0.0)
    place(out, np.sin(2 * np.pi * 120 * t_of(0.1)) * env_ad(t_of(0.1), 0.002, 35) * 0.6, 0.0)
    return finish(out, 0.45, 0.05)


def _loop(x, n):
    """x (longer than n) cut to n samples that loop seamlessly: its end crossfaded (equal power) into its start"""
    f = len(x) - n
    out = x[:n].copy()
    k = np.linspace(0, 1, f)
    out[:f] = out[:f] * np.sin(k * np.pi / 2) + x[n:] * np.cos(k * np.pi / 2)
    return out


def waterfall():
    """the Valley's waterfall (loops, 6 s): a deep roar of falling water, its rush, and a breath of spray"""
    r = np.random.default_rng(78)
    secs = 6.0
    n = int(SR * secs)
    m = n + SR
    w = r.normal(0, 1, m)
    roar = lowpass(lowpass(w, 500), 700)
    rush = highpass(lowpass(r.normal(0, 1, m), 3200), 350)
    spray = highpass(r.normal(0, 1, m), 4500)
    s = lowpass(lowpass(r.normal(0, 1, m), 2.0), 2.0)
    surge = 1.0 + 0.12 * (s - s.mean()) / s.std()
    roar *= 0.55 / roar.std()
    rush *= 0.25 / rush.std()
    spray *= 0.05 / spray.std()
    x = (roar + rush + spray) * np.clip(surge, 0.7, 1.3)
    return finish(_loop(x, n), 0.6, 0.0)


def mill_wheel():
    """the mill wheel (loops, half its turn: 3.93 s): water slopping out of its buckets and dripping, a wooden groan
    from its axle"""
    r = np.random.default_rng(79)
    secs = np.pi / 0.8   # (mill_water.gd SPIN 0.8 rad/s: two groans a turn)
    n = int(SR * secs)
    m = n + SR // 2
    t = np.arange(m) / SR
    slosh = lowpass(highpass(r.normal(0, 1, m), 150), 1400) * (0.6 + 0.4 * np.sin(2 * np.pi * (8 / secs) * t) ** 2)
    drops = np.zeros(m)
    for at in r.uniform(0, secs, 46):
        dn = int(SR * 0.05)
        td = np.arange(dn) / SR
        f = r.uniform(600, 1700)
        place(drops, np.sin(2 * np.pi * np.cumsum(f * (1 + 6 * td)) / SR) * np.exp(-td * 70) * r.uniform(0.3, 1.0), at)
    groan = np.zeros(m)
    g = stick_slip(r, 0.9, 22, 34, [(210, 1.0), (520, 0.5), (980, 0.2)], 140, 0.2)
    place(groan, g * np.sin(np.pi * t_of(0.9) / 0.9) ** 1.2, 1.0)
    x = slosh * 0.5 + drops * 0.35 + lowpass(groan, 2500) * 0.55
    return finish(_loop(x, n), 0.55, 0.0)


MISSING = (plank1, plank2, plank3, rope_creak, ui_move, ui_ok, ui_back, pole_slide, lift_ride, zip_run, zip_end)
LOOPS = (waterfall, mill_wheel)   # written as .ogg: an mp3 starts with a gap, which you'd hear each time round


# ---------------------------------------------------------------- 8 Dec: the Pistol's and Revolver's shot (Pete: "when
# shooting the pistols", a better sound; he picked "a, punchy" of four). Both used 1v1's pistol.mp3 (the Revolver
# slowed to 0.72). Its own random numbers; second-order filters from scipy. Each is set to a loudness, the loudest 400 ms
# (EBU R128 momentary) measured by ffmpeg: the Pistol -17 LUFS, the Revolver -15, between the SMGs (-27) and the
# shotgun (-13.5); 1v1's shot was -21.

def _sos(x, f, kind, order=2):
    from scipy.signal import butter, sosfilt
    return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x)


def _max_momentary(x):
    import re
    path = os.path.join(OUT, "_measure.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(np.concatenate([x, np.zeros(SR // 2)]), -1, 1) * 32767).astype(np.int16).tobytes())
    o = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    os.remove(path)
    return max(float(v) for v in re.findall(r"M:\s*(-?[\d.]+)", o))


def _limit(x, ceiling=0.78):
    """soft-limit the peaks (an mp3 overshoots a hard edge)"""
    k = ceiling * 0.7
    return np.where(np.abs(x) > k, np.sign(x) * (k + (ceiling - k) * np.tanh((np.abs(x) - k) / (ceiling - k))), x)


def _loudness(x, target):
    """the loudest 400 ms set to target LUFS, peaks soft-limited"""
    x = _sos(x, 14000, "low", 4)   # the very top of a crack makes an mp3 overshoot 0 dB
    for _ in range(3):
        x = _limit(x * 10 ** ((target - _max_momentary(x)) / 20))
    return x


def _shot(r, heavy):
    """punchy: a tight crack, a solid thump, a short room tail; the Pistol's slide clacks back, the Revolver's hammer
    and cylinder click round after it"""
    def nz(secs):
        return r.normal(0, 1, int(SR * secs))

    def thump(f0, f1, secs, decay):
        t = t_of(secs)
        ph = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t * 38)) / SR
        return np.sin(ph) * np.exp(-t * decay) * np.minimum(1, t / 0.0015)

    def clack(f, decay=60.0):
        t = t_of(0.06)
        metal = ((1, 1.0), (2.31, 0.6), (3.87, 0.35), (5.93, 0.2))
        return bell(f, 0.06, decay, metal) + _sos(nz(0.06), 3000, "high") * np.exp(-t * 300) * 0.6

    out = np.zeros(int(SR * (0.75 if heavy else 0.5)))
    t = t_of(0.012)
    place(out, _sos(nz(0.012), 5000, "high") * np.exp(-t * 520) * 0.9, 0.0)
    place(out, thump(150 if heavy else 190, 42 if heavy else 55, 0.25, 15 if heavy else 22), 0.0)
    t = t_of(0.14)
    place(out, _sos(nz(0.14), 1900 if heavy else 2600, "low") * np.exp(-t * (24 if heavy else 34)) * np.minimum(1, t / 0.001) * 0.55, 0.0)
    secs = 0.7 if heavy else 0.5
    t = t_of(secs)
    place(out, _sos(nz(secs), 1500, "low") * np.exp(-t * (6 if heavy else 9)) * np.minimum(1, t / 0.01) * 0.13, 0.008)
    if not heavy:
        place(out, clack(2300) * 0.16, 0.055)
    out = np.tanh(out * 2.2) / np.tanh(2.2)
    if heavy:
        place(out, clack(3400, 140) * 0.10, 0.36)
        place(out, clack(2700, 160) * 0.08, 0.405)
    n = int(SR * 0.05)
    out[-n:] *= np.linspace(1, 0, n) ** 2
    return out


def pistol_shot():
    return _loudness(_shot(np.random.default_rng(91), False), -17.0)


def revolver_shot():
    return _loudness(_shot(np.random.default_rng(92), True), -15.0)


SHOTS = (pistol_shot, revolver_shot)


def hit_soft():
    """your shot landing (Pete, 8 Dec: "as long as it's subtle and a deeper sound"): a soft padded thud, like a fist
    into a cushion, with a muffled tick on top so it still reads at speed; 0.12 s, in place of 1v1's bright hit.mp3"""
    r = np.random.default_rng(93)
    secs = 0.12
    t = t_of(secs)
    f = 85 + 95 * np.exp(-t * 45)   # 180 Hz falling to 85
    thud = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 38) * np.minimum(1, t / 0.002)
    pad = _sos(r.normal(0, 1, len(t)), 700, "low") * np.exp(-t * 60) * 0.5
    tick = _sos(r.normal(0, 1, len(t)), [900, 2200], "band") * np.exp(-t * 260) * 0.35
    x = thud + pad + tick
    x = np.tanh(x * 1.6) / np.tanh(1.6)
    n = int(SR * 0.02)
    x[-n:] *= np.linspace(1, 0, n)
    return x / np.max(np.abs(x)) * 0.8


HITS = (hit_soft,)


# ---------------------------------------------------------------- 8 Dec: footsteps by surface (Pete: "Footsteps yes",
# to footsteps that sound different on wood, grass or stone). Five kinds, four takes each (step_<kind>1-4), in place of
# 1v1's five step files: a heel then the toe rolling down 40-70 ms later, the surface's own sound on each. The level
# says which kind is underfoot (audio/surfaces.gd). Peaks at 0.85 like 1v1's steps; carpet and grass a little softer.

def _step(kind, take):
    r = np.random.default_rng(1000 + 10 * ["wood", "carpet", "tile", "stone", "grass"].index(kind) + take)
    secs = 0.3
    out = np.zeros(int(SR * secs))
    toe_at = r.uniform(0.04, 0.07)

    def nz(n_secs):
        return r.normal(0, 1, int(SR * n_secs))

    def env(n_secs, decay, attack=0.0015):
        t = t_of(n_secs)
        return np.exp(-t * decay) * np.minimum(1, t / attack)

    for part, at, amp in (("heel", 0.0, 1.0), ("toe", toe_at, r.uniform(0.45, 0.6))):
        if kind == "wood":
            # a hollow board under a shoe: its body and two woody overtones, and a little scuff
            f0 = r.uniform(170, 230) * (1.15 if part == "toe" else 1.0)
            t = t_of(0.16)
            knock = (np.sin(2 * np.pi * f0 * t) + 0.5 * np.sin(2 * np.pi * f0 * 2.37 * t) + 0.22 * np.sin(2 * np.pi * f0 * 4.1 * t)) * env(0.16, 34)
            knock += _sos(nz(0.16), [500, 3000], "band") * env(0.16, 70) * 0.5
            place(out, knock * amp, at)
        elif kind == "carpet":
            # a muffled pad: a low thump and a soft brush of pile
            t = t_of(0.14)
            thump = np.sin(2 * np.pi * np.cumsum(70 + 60 * np.exp(-t * 40)) / SR) * env(0.14, 30, 0.004)
            brush = _sos(nz(0.14), [1500, 5000], "band") * env(0.14, 40, 0.01) * 0.12
            place(out, (thump + _sos(nz(0.14), 500, "low") * env(0.14, 45, 0.003) * 0.6 + brush) * amp, at)
        elif kind == "tile":
            # a crisp heel click with a short bright ring off the hard floor
            t = t_of(0.12)
            click = _sos(nz(0.12), [1200, 4500], "band") * env(0.12, 200, 0.0008) * 0.8
            f = r.uniform(1500, 1900)
            ring = (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 1.53 * t)) * env(0.12, 70) * 0.12
            body = np.sin(2 * np.pi * np.cumsum(120 + 140 * np.exp(-t * 60)) / SR) * env(0.12, 45) * 0.6
            place(out, (click + ring + body) * amp, at)
        elif kind == "stone":
            # grit under a sole: a dull thud and a scatter of tiny crackles
            t = t_of(0.15)
            thud = np.sin(2 * np.pi * np.cumsum(90 + 90 * np.exp(-t * 50)) / SR) * env(0.15, 40) * 0.55
            grit = np.zeros(len(t))
            for _ in range(28):
                i = int(r.uniform(0, 0.07) * SR)
                grit[i] += r.uniform(-1, 1)
            grit = _sos(grit, [900, 4500], "band") * 3.0 * env(0.15, 25, 0.002)
            scuff = _sos(nz(0.15), [600, 3000], "band") * env(0.15, 55) * 0.35
            place(out, (thud + grit + scuff) * amp, at)
        else:   # grass
            # blades crunching flat: a spread of tiny dry clicks, a swish, and a soft low pad
            t = t_of(0.18)
            crunch = np.zeros(len(t))
            for _ in range(60):
                i = int(abs(r.normal(0, 0.035)) * SR)
                if i < len(t):
                    crunch[i] += r.uniform(-1, 1)
            crunch = _sos(crunch, [1000, 4500], "band") * 2.2 * env(0.18, 18, 0.004)
            swish = _sos(nz(0.18), [700, 3000], "band") * env(0.18, 26, 0.012) * 0.25
            pad = _sos(nz(0.18), 300, "low") * env(0.18, 40, 0.004) * 1.4
            place(out, (crunch + swish + pad) * amp, at)
    n = int(SR * 0.04)
    out[-n:] *= np.linspace(1, 0, n)
    peak = {"wood": 0.8, "carpet": 0.42, "tile": 0.85, "stone": 0.85, "grass": 0.75}[kind]
    return out / np.max(np.abs(out)) * peak


def _steps():
    fns = []
    for kind in ["wood", "carpet", "tile", "stone", "grass"]:
        for take in range(1, 5):
            def f(kind=kind, take=take):
                return _step(kind, take)
            f.__name__ = "step_%s%d" % (kind, take)
            fns.append(f)
    return tuple(fns)


STEPS = _steps()


# ---------------------------------------------------------------- 8 Dec: the match countdown (Pete: "Countdown yes but
# need to find a subtle one not annoying high pitch"; he picked "B marimba" of four). A muted marimba G3 on 3, 2 and 1,
# and a soft C major chord with a low C under it on GO, in place of 1v1's tick and silence. Made at -18.6 / -16.6 LUFS
# and played 8 dB down, as quiet as 1v1's tick was.

def _marimba(f, secs, decay, partials, attack):
    t = t_of(secs)
    s = np.zeros_like(t)
    for m, a in partials:
        s += a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * decay * (1 + 0.6 * (m - 1)))
    return s * np.minimum(1, t / attack)


def _fade_out(x, secs):
    n = int(SR * secs)
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def count_beat():
    """3, 2, 1: one soft marimba G3"""
    return _loudness(_fade_out(_marimba(196.0, 0.45, 9, ((1, 1.0), (4, 0.12), (10, 0.02)), 0.003), 0.08), -18.6)


def count_go():
    """GO: a soft C major chord, a low C under it"""
    out = np.zeros(int(SR * 1.3))
    for f, a in ((261.6, 1.0), (329.6, 0.7), (392.0, 0.6), (130.8, 0.5)):
        place(out, _marimba(f, 1.2, 3.2, ((1, 1.0), (4, 0.08)), 0.004) * a, 0.0)
    return _loudness(_fade_out(out, 0.35), -16.6)


COUNT = (count_beat, count_go)


def wings():
    """birds flapping off a roof (8 Dec, wildlife.gd): a quick clatter of wingbeats, two or three birds out of step,
    slowing as they climb away; soft, papery and low, 0.9 s"""
    r = np.random.default_rng(94)
    secs = 0.9
    out = np.zeros(int(SR * secs))
    for bird in range(3):
        at = r.uniform(0.0, 0.07)
        gap = r.uniform(0.055, 0.07)
        amp = r.uniform(0.6, 1.0)
        while at < secs - 0.12:
            n = int(SR * r.uniform(0.045, 0.06))
            t = np.arange(n) / SR
            # one beat: a soft whump of air with a dry feathery rustle on it
            whump = lowpass(r.normal(0, 1, n), r.uniform(700, 1000)) * np.maximum(0, np.sin(np.pi * t / t[-1])) ** 1.5
            rustle = highpass(lowpass(r.normal(0, 1, n), 5200), 1600) * np.exp(-t * 55) * 0.35
            place(out, (whump + rustle) * amp, at)
            at += gap
            gap *= 1.09
            amp *= 0.9
    return finish(out, 0.55, 0.12)


LIFE = (wings,)


def fire_crackle():
    """the library's fire (8 Dec, loops, 5 s): a low soft roar, a breath of hiss, and crackles and pops, some in
    little runs"""
    r = np.random.default_rng(95)
    secs = 5.0
    n = int(SR * secs)
    m = n + SR // 2
    roar = lowpass(lowpass(r.normal(0, 1, m), 180), 260)
    s = lowpass(lowpass(r.normal(0, 1, m), 1.5), 1.5)
    roar *= 1.0 + 0.25 * (s - s.mean()) / s.std()
    hiss = highpass(lowpass(r.normal(0, 1, m), 3500), 900)
    pops = np.zeros(m)
    at = 0.0
    while at < m / SR - 0.1:
        for j in range(int(r.integers(1, 4))):   # a pop, or a little run of them
            dn = int(SR * r.uniform(0.002, 0.008))
            td = np.arange(dn) / SR
            click = highpass(r.normal(0, 1, dn), 1200) * np.exp(-td * r.uniform(400, 1100))
            place(pops, click * r.uniform(0.25, 1.0), at + j * r.uniform(0.012, 0.04))
        at += r.exponential(0.11)
    roar *= 0.5 / roar.std()
    hiss *= 0.06 / hiss.std()
    return finish(_loop(roar + hiss + pops * 0.9, n), 0.5, 0.0)


def clock_tick():
    """the hall's grandfather clock (8 Dec, loops, 2 s): a dry wooden tick and a slightly lower tock, a second apart"""
    r = np.random.default_rng(96)
    out = np.zeros(int(SR * 2.0))
    for at, f in ((0.0, 2600.0), (1.0, 2150.0)):
        dn = int(SR * 0.09)
        t = np.arange(dn) / SR
        knock = (np.sin(2 * np.pi * f * t) * np.exp(-t * 260) * 0.6 + np.sin(2 * np.pi * f * 1.53 * t) * np.exp(-t * 380) * 0.3
                 + np.sin(2 * np.pi * f * 0.36 * t) * np.exp(-t * 120) * 0.5)
        click = highpass(r.normal(0, 1, dn), 2500) * np.exp(-t * 900) * 0.5
        place(out, (knock + click) * np.minimum(1.0, t / 0.0008), at + 0.01)
    return finish(out, 0.5, 0.0)


def vacuum_hum():
    """the robot vacuum (8 Dec, loops, 3 s): a small motor's whine, its fan's soft rush and its brushes whirring"""
    r = np.random.default_rng(97)
    secs = 3.0
    n = int(SR * secs)
    m = n + SR // 2
    t = np.arange(m) / SR
    ph = np.cumsum(2 * np.pi * 205.0 * (1.0 + 0.004 * np.sin(2 * np.pi * 0.6 * t))) / SR
    motor = np.sin(ph) * 0.35 + np.sin(2 * ph) * 0.2 + np.sin(3 * ph) * 0.08 + np.sin(5.5 * ph) * 0.04
    fan = highpass(lowpass(r.normal(0, 1, m), 2400), 350)
    brush = highpass(lowpass(r.normal(0, 1, m), 5000), 2500) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * t))
    fan *= 0.35 / fan.std()
    brush *= 0.06 / brush.std()
    return finish(_loop(motor + fan + brush, n), 0.45, 0.0)


def vacuum_bump():
    """the robot vacuum bumping into something (8 Dec): a soft plastic tock"""
    r = np.random.default_rng(98)
    n = int(SR * 0.25)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * 380 * t) * np.exp(-t * 45) * 0.7 + np.sin(2 * np.pi * 1150 * t) * np.exp(-t * 90) * 0.35
    x += lowpass(r.normal(0, 1, n), 2500) * np.exp(-t * 220) * 0.4
    return finish(x * np.minimum(1.0, t / 0.001), 0.6, 0.05)


def fountain():
    """the front fountain (8 Dec, loops, 5 s): water pouring off its bowls and pattering into its basin"""
    r = np.random.default_rng(99)
    secs = 5.0
    n = int(SR * secs)
    m = n + SR // 2
    pour = highpass(lowpass(r.normal(0, 1, m), 1800), 250)
    s = lowpass(lowpass(r.normal(0, 1, m), 3.0), 3.0)
    pour *= 1.0 + 0.15 * (s - s.mean()) / s.std()
    patter = np.zeros(m)
    for at in r.uniform(0, m / SR - 0.03, 900):
        dn = int(SR * r.uniform(0.006, 0.02))
        td = np.arange(dn) / SR
        f = r.uniform(900, 3200)
        blip = np.sin(2 * np.pi * np.cumsum(f * (1 + 3 * td)) / SR) * np.exp(-td * r.uniform(150, 350))
        place(patter, blip * r.uniform(0.1, 0.6), at)
    hiss = highpass(r.normal(0, 1, m), 4000)
    pour *= 0.3 / pour.std()
    hiss *= 0.05 / hiss.std()
    return finish(_loop(pour + patter * 0.5 + hiss, n), 0.5, 0.0)


AMBIENCE = (fire_crackle, clock_tick, vacuum_hum, vacuum_bump, fountain)
AMBIENT_LOOPS = (fire_crackle, clock_tick, vacuum_hum, fountain)   # (as .ogg, like LOOPS)


# ---------------------------------------------------------------- 10 Dec: taking a star, bigger (Pete: "Yes, all three")

def star_ding():
    """a short bright ding over the pluck (star_b): E6 with glassy overtones and a breath of sparkle. The game plays it
    a step up the scale for each star you hold (collection_game.gd DING_STEPS), so a run of stars climbs"""
    out = np.zeros(int(SR * 0.65))
    place(out, bell(1318.5, 0.6, 7.5, ((1, 1.0), (2.0, 0.28), (2.76, 0.22), (5.4, 0.08))), 0.0)
    t = t_of(0.3)
    sh = highpass(noise(0.3), 7000) * env_ad(t, 0.005, 14.0)
    place(out, sh * 0.06, 0.0)
    return finish(out, 0.8, 0.08)


DING = (star_ding,)


def pad_boing():
    """a jump pad throwing you (10 Dec, Pete: "a better boing sound for jumping on a jump pad"): a cartoon spring, a
    thump as it's squashed, then a tone that leaps up and wobbles as the spring rings out, with a little metal twang"""
    r = np.random.default_rng(41)
    secs = 0.85
    t = t_of(secs)
    # the pitch: up from 150 Hz to 420 Hz in 70 ms, then wobbling round it, the wobble slowing and dying away
    rise = 150 + 270 * np.minimum(1, t / 0.07) ** 0.7
    wob = 1 + 0.22 * np.sin(2 * np.pi * (19 - 6 * t) * t) * np.exp(-t * 4.5)
    f = rise * wob * (1 + 0.12 * t)
    ph = np.cumsum(f) / SR
    tone = (np.sin(2 * np.pi * ph) + 0.35 * np.sin(4 * np.pi * ph) + 0.12 * np.sin(6 * np.pi * ph)) * env_ad(t, 0.004, 4.2)
    # the spring's metal: a thin twang high above, ringing with the same wobble
    twang = np.sin(2 * np.pi * ph * 5.03) * env_ad(t, 0.002, 9.0) * 0.12
    # the squash: a soft low thump and a breath of air
    tt = t_of(0.12)
    thump = np.sin(2 * np.pi * (110 - 260 * tt) * tt) * env_ad(tt, 0.002, 30)
    air = lowpass(r.normal(0, 1, len(tt)), 1800) * env_ad(tt, 0.002, 40)
    out = tone * 0.75 + twang
    place(out, thump * 0.7 + air * 0.25, 0.0)
    return finish(out, 0.85, 0.08)


def crate_open():
    """a pickup's crate bursting open (10 Dec, Pete: "there's also no crate collection sounds"): a dry wooden crack, a
    few planks clattering apart, and a bright rising pop and sparkle as what's inside comes out"""
    r = np.random.default_rng(43)
    out = np.zeros(int(SR * 0.75))
    # the crack: a sharp burst of band-limited noise over a woody knock
    t = t_of(0.07)
    crack = highpass(lowpass(r.normal(0, 1, len(t)), 5200), 700) * env_ad(t, 0.0006, 70)
    knock = (np.sin(2 * np.pi * 260 * t) + 0.5 * np.sin(2 * np.pi * 410 * t)) * env_ad(t, 0.001, 55)
    place(out, crack * 0.9 + knock * 0.6, 0.0)
    # the planks clattering apart: four short hollow taps, each a little lower and softer
    for k, (at, f) in enumerate([(0.05, 520), (0.095, 430), (0.15, 600), (0.21, 380)]):
        t = t_of(0.06)
        tap = (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.7 * t)) * env_ad(t, 0.0008, 70)
        tap += lowpass(r.normal(0, 1, len(t)), 3000) * env_ad(t, 0.0005, 110) * 0.4
        place(out, tap * (0.45 - 0.07 * k), at)
    # the reveal: a rounded pop rising an octave, then two bright notes and a shimmer
    t = t_of(0.16)
    f = 520 * 2 ** (np.minimum(1, t / 0.1))
    pop = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(t, 0.003, 20)
    place(out, pop * 0.5, 0.04)
    place(out, bell(1568.0, 0.35, 11.0) * 0.32, 0.1)
    place(out, bell(2093.0, 0.4, 10.0) * 0.28, 0.16)
    t = t_of(0.4)
    place(out, highpass(r.normal(0, 1, len(t)), 6500) * env_ad(t, 0.01, 9.0) * 0.07, 0.1)
    return finish(out, 0.85, 0.06)


CRATE_PAD = (pad_boing, crate_open)


# ---------------------------------------------------------------- Lighthouse Cove (10 Dec)

def foghorn():
    """the tide turning: the lighthouse's diaphone, a deep two-tone "beee-ohhh" over the bay (3.6 s)"""
    secs = 3.6
    t = t_of(secs)
    # the high part then the drop, a glide between them
    f = np.where(t < 1.6, 182.0, 182.0 + (128.0 - 182.0) * np.clip((t - 1.6) / 0.18, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.zeros_like(t)
    for k, a in ((1, 1.0), (2, 0.7), (3, 0.45), (4, 0.3), (5, 0.18), (6, 0.1)):
        s += a * np.sin(ph * k)
    s = np.tanh(s * 1.6)   # (the reed's buzz)
    s = lowpass(lowpass(s, 900), 1400)
    env = np.minimum(1, t / 0.25) * np.where(t > secs - 1.1, np.clip((secs - t) / 1.1, 0, 1) ** 1.5, 1.0)
    env *= np.where((t > 1.55) & (t < 1.8), 0.82, 1.0)
    # the bay answers: a late, soft echo off the far headland
    x = s * env
    echo = np.zeros_like(x)
    d = int(0.42 * SR)
    echo[d:] = x[:-d] * 0.22
    return finish(lowpass(x + echo, 2200), 0.85, 0.05)


def surf():
    """the waves on the beach (loops, 8 s): two slow breakers washing up the sand and hissing back"""
    r = np.random.default_rng(301)
    secs = 8.0
    n = int(SR * secs)
    m = n + SR
    t = np.arange(m) / SR
    body = lowpass(lowpass(r.normal(0, 1, m), 600), 900)
    hiss = highpass(lowpass(r.normal(0, 1, m), 5200), 1200)
    wave_env = np.zeros(m)
    for at in (0.3, 4.4, 8.3):
        k = t - at
        wave_env += np.where(k > 0, (1 - np.exp(-k * 4.0)) * np.exp(-k * 0.9), 0.0)
    wash = np.zeros(m)
    for at in (1.6, 5.7, 9.6):
        k = t - at
        wash += np.where(k > 0, np.clip(k / 0.4, 0, 1) * np.exp(-k * 1.1), 0.0)
    body *= 0.5 / body.std()
    hiss *= 0.18 / hiss.std()
    x = body * (0.25 + wave_env) + hiss * (0.1 + wash)
    return finish(_loop(x, n), 0.55, 0.0)


def harbour_lap():
    """water lapping at the harbour wall and the pier's posts (loops, 5 s): soft slaps and gurgles"""
    r = np.random.default_rng(302)
    secs = 5.0
    n = int(SR * secs)
    m = n + SR
    x = lowpass(r.normal(0, 1, m), 300) * 0.3
    x *= 0.12 / x.std()
    for k in range(14):
        at = r.uniform(0, secs + 0.9)
        dur = r.uniform(0.12, 0.3)
        tt = t_of(dur)
        slap = lowpass(r.normal(0, 1, len(tt)), r.uniform(500, 1100)) * np.exp(-tt * r.uniform(14, 26))
        gl = np.sin(2 * np.pi * r.uniform(180, 340) * tt) * np.exp(-tt * 30) * 0.3
        place(x, (slap / (np.abs(slap).max() + 1e-9) + gl) * r.uniform(0.25, 0.6), at)
    return finish(_loop(x, n), 0.5, 0.0)


def _gull(seed, calls, f0):
    """a herring gull's call: a nasal 'kee-ow', its pitch flicking up then sliding down, rich in harmonics"""
    r = np.random.default_rng(seed)
    out = np.zeros(t_of(0.35 + 0.42 * calls + 0.5).size)
    at = 0.02
    for k in range(calls):
        dur = r.uniform(0.28, 0.42) if k == 0 else r.uniform(0.16, 0.24)
        t = t_of(dur)
        u = t / dur
        # the pitch: up fast, then a long fall (the first call), short yelps after it
        f = f0 * (1.0 + 0.55 * np.minimum(1, u / 0.18) - (0.75 if k == 0 else 0.4) * np.maximum(0, u - 0.18)) * r.uniform(0.95, 1.05)
        f *= 1.0 + 0.012 * np.sin(2 * np.pi * 28 * t)
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = sum(a * np.sin(n * ph) for n, a in ((1, 1.0), (2, 0.8), (3, 0.55), (4, 0.3), (5, 0.18), (6, 0.08)))
        tone += lowpass(r.normal(0, 1, len(t)), 3000) * 0.12
        env = np.sin(np.pi * np.minimum(1, u)) ** 0.6 * np.exp(-u * 0.8)
        place(out, highpass(tone * env, 600), at)
        at += dur + r.uniform(0.06, 0.12)
    return finish(out, 0.6, 0.04)


def gull1():
    """a gull over the bay: one long 'kee-ow'"""
    return _gull(301, 1, 1250)


def gull2():
    """another: a 'kee-ow' and three laughing yelps after it"""
    return _gull(302, 4, 1150)


def bell_buoy():
    """the bell buoy rocking: its clapper strikes twice, a bronze ring with a slow beat between its partials"""
    secs = 3.4
    out = np.zeros(t_of(secs).size)
    for at, a in ((0.0, 1.0), (0.42, 0.6)):
        b = bell(392, secs - at, 1.1, ((1, 1.0), (2.01, 0.55), (2.42, 0.3), (3.0, 0.22), (4.16, 0.12), (5.43, 0.06)))
        place(out, b * a, at)
    return finish(lowpass(out, 6000), 0.6, 0.3)


def _sand(seed):
    """a step on sand: a soft thud and a short crunch of grains, no ring at all"""
    r = np.random.default_rng(seed)
    secs = 0.32
    t = t_of(secs)
    thud = lowpass(r.normal(0, 1, len(t)), 220) * env_ad(t, 0.004, 22)
    thud *= 0.5 / (np.abs(thud).max() + 1e-9)
    grains = np.zeros_like(t)
    for k in range(int(r.integers(26, 40))):
        g = lowpass(r.normal(0, 1, 90), r.uniform(2500, 5000)) * np.exp(-np.arange(90) / 25.0)
        place(grains, g * r.uniform(0.2, 0.6), r.uniform(0.0, 0.12) ** 1.5 * 1.6)
    grains = highpass(lowpass(grains, 6000), 900)
    grains *= 0.45 / (np.abs(grains).max() + 1e-9)
    return finish(thud + grains * env_ad(t, 0.01, 12), 0.55, 0.03)


def step_sand1():
    return _sand(311)


def step_sand2():
    return _sand(312)


def step_sand3():
    return _sand(313)


def step_sand4():
    return _sand(314)


COVE_LIFE = (gull1, gull2, bell_buoy, step_sand1, step_sand2, step_sand3, step_sand4)

COVE = (foghorn, surf, harbour_lap)
COVE_LOOPS = (surf, harbour_lap)


# ---------------------------------------------------------------- 12 Dec: Sniper Splat!'s shot (Pete, 11 Dec: "a more fun
# sound for firing snipers in this mode which sounds more like a paintball gun"; he picked "b" of four previews). A cork
# pop that bends up then down, a click on its front and a puff of air behind. Made exactly as the preview he heard (its
# own random numbers, seed 11, after the first preview's draws; an RBJ band-pass), then set to -22 LUFS, a touch over
# the HDR's crack (-23) it replaces and under the pistols (-17).

def _band_rbj(x, f, q):
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b0, b2 = al, -al
    a0, a1, a2 = 1 + al, -2 * np.cos(w), 1 - al
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        v = (b0 * x[i] + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x[i], y1, v
        y[i] = v
    return y


def paint_shot():
    r = np.random.default_rng(11)
    r.standard_normal(int(SR * 0.12))   # (the first preview's draws, so this one comes out as Pete heard it)
    r.standard_normal(int(SR * 0.3))

    def env(t, attack, decay):
        return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / decay)

    buf = np.zeros(int(SR * 0.5))
    t = t_of(0.18)
    f = 260 + 900 * np.exp(-((t - 0.018) / 0.012) ** 2) + 120 * np.exp(-t * 18)
    pop = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(t, 0.002, 0.045)
    click = _band_rbj(r.standard_normal(int(SR * 0.03)), 5000, 1.2) * env(t_of(0.03), 0.0005, 0.006) * 0.9
    puff = _band_rbj(r.standard_normal(int(SR * 0.35)), 1400, 0.7) * env(t_of(0.35), 0.006, 0.07) * 0.45
    place(buf, pop, 0.0)
    place(buf, click, 0.0)
    place(buf, puff, 0.01)
    buf = buf - np.mean(buf)
    buf = buf * np.minimum(1.0, (len(buf) - np.arange(len(buf))) / (SR * 0.02))
    return _loudness(buf / np.max(np.abs(buf)) * 0.89, -22.0)


PAINT = (paint_shot,)


def stun_ring():
    """a stun grenade getting you (12 Dec, Pete: "Stun still doesn't seem to have much effect?"): your ears ring, a high
    tone that comes in fast, beats slowly and fades over 3 s, with soft cartoon tweets circling round it (the dizzy
    stars over your head). Played flat on the Master bus, so the stun's muffling of everything else doesn't dull it"""
    r = np.random.default_rng(57)
    secs = 3.0
    t = t_of(secs)
    env = np.minimum(1, t / 0.04) * np.exp(-t * 0.75) * (1 - np.clip((t - 2.4) / 0.6, 0, 1))
    # two close tones beat about 5 times a second, with a faint octave below so it isn't a bare whistle
    ring = (np.sin(2 * np.pi * 2650 * t) + 0.7 * np.sin(2 * np.pi * 2655.3 * t) + 0.18 * np.sin(2 * np.pi * 1325 * t)) * env
    out = ring * 0.32
    # the tweets: short rising chirps, a little uneven in time and pitch, fading with the ring
    at = 0.22
    i = 0
    while at < 2.5:
        n = 0.09 + 0.03 * r.random()
        tt = t_of(n)
        f0 = 2100 + 260 * (i % 3) + 120 * r.random()
        f = f0 + 1500 * (tt / n) ** 1.4
        ph = np.cumsum(f) / SR
        chirp = (np.sin(2 * np.pi * ph) + 0.2 * np.sin(4 * np.pi * ph)) * np.sin(np.pi * tt / n) ** 2
        place(out, chirp * 0.2 * np.exp(-at * 0.45), at)
        at += 0.3 + 0.12 * r.random()
        i += 1
    return finish(out, 0.7, 0.1)


STUN = (stun_ring,)


# ---------------------------------------------------------------- 15 Dec: game feel (the review's tier 1)

def kill_confirm():
    """your own sound when you eliminate someone (feel/feel.gd), for you only: a soft deep thump with two quick notes
    rising over it (G5 to D6). Deep and short, as the hit sound is (Pete, 8 Dec: "subtle and a deeper sound")"""
    out = np.zeros(int(SR * 0.5))
    t = t_of(0.16)
    thump = np.sin(2 * np.pi * (95 * t - 110 * t * t)) * env_ad(t, 0.003, 26.0)
    place(out, thump * 0.9, 0.0)
    soft = ((1, 1.0), (2.0, 0.22), (3.0, 0.06))
    place(out, bell(784.0, 0.22, 16.0, soft) * 0.42, 0.015)
    place(out, bell(1174.7, 0.36, 11.0, soft) * 0.5, 0.085)
    return finish(lowpass(out, 6500), 0.8, 0.06)


def low_health():
    """you've dropped under 30 health (feel/feel.gd), for you only: one soft low swell that sinks, like the air going
    out of something. Not a heartbeat: the heartbeat is the endgame's (heartbeat.gd)"""
    secs = 0.9
    t = t_of(secs)
    env = np.minimum(1.0, t / 0.09) * np.exp(-np.maximum(t - 0.09, 0.0) * 4.2)
    tone = np.sin(2 * np.pi * (82 * t - 14 * t * t)) + 0.35 * np.sin(2 * np.pi * (164 * t - 28 * t * t))
    air = lowpass(noise(secs), 900) * 2.2
    return finish(lowpass((tone * 0.8 + air * 0.5) * env, 2200), 0.7, 0.1)


FEEL = (kill_confirm, low_health)


# ---------------------------------------------------------------- 15 Dec: a shot of its own for each SMG and the AUG
# (the review's tier 1). All seven played 1v1's smgnova.mp3 at seven pitches. Each is now built from the same four
# parts as the pistols' (_shot above): a crack, a thump, a body of filtered noise and a short room tail, plus the
# gun's own action; what differs is where each part sits and how long it rings. Their own random numbers.
# Loudness is set as you hear the gun, held down at its own fire rate (the loudest 400 ms of that, EBU R128): one shot
# of an SMG measures about -27 LUFS but 18 a second of them -16 to -20, which is what sits next to the Pistol's -14.5.

GUN_RATE = {"mp5": 0.055, "uzi": 0.07, "vector": 0.045, "p90": 0.06, "ump": 0.095, "sting": 0.036, "aug": 0.1}   # weapons.gd
HELD_LUFS = {"mp5": -17.0, "uzi": -17.0, "vector": -17.5, "p90": -17.5, "ump": -16.5, "sting": -18.5, "aug": -16.0}


def _held(x, rate):
    """the shot fired at its rate for 1.2 s"""
    out = np.zeros(int(SR * 1.2) + len(x))
    at = 0.0
    while at < 1.2:
        i = int(at * SR)
        out[i:i + len(x)] += x
        at += rate
    return out


def _auto(name, seed, secs, crack, thump, body, tail, action=(), drive=2.0, buzz=0.0):
    """crack (high-pass Hz, decay, level), thump (from Hz, to Hz, decay, level), body (low-pass Hz, decay, level),
    tail (low-pass Hz, decay, level), action ((Hz, seconds in, level, decay), ...): the bolt or the case"""
    r = np.random.default_rng(seed)

    def nz(s):
        return r.normal(0, 1, int(SR * s))

    out = np.zeros(int(SR * secs))
    t = t_of(0.012)
    place(out, _sos(nz(0.012), crack[0], "high") * np.exp(-t * crack[1]) * crack[2], 0.0)
    t = t_of(0.2)
    ph = 2 * np.pi * np.cumsum(thump[1] + (thump[0] - thump[1]) * np.exp(-t * 42)) / SR
    place(out, np.sin(ph) * np.exp(-t * thump[2]) * np.minimum(1, t / 0.0012) * thump[3], 0.0)
    t = t_of(0.12)
    place(out, _sos(nz(0.12), body[0], "low") * np.exp(-t * body[1]) * np.minimum(1, t / 0.001) * body[2], 0.0)
    if buzz > 0.0:   # the P90's: a narrow band that rings a moment, so a burst hums
        place(out, _sos(_sos(nz(0.12), 1500, "high"), 2600, "low") * np.exp(-t * 55) * buzz, 0.0)
    t = t_of(secs - 0.01)
    place(out, _sos(nz(secs - 0.01), tail[0], "low") * np.exp(-t * tail[1]) * np.minimum(1, t / 0.008) * tail[2], 0.006)
    out = np.tanh(out * drive) / np.tanh(drive)
    metal = ((1, 1.0), (2.31, 0.6), (3.87, 0.35), (5.93, 0.2))
    for f, at, level, decay in action:
        t = t_of(0.05)
        place(out, (bell(f, 0.05, decay, metal) + _sos(nz(0.05), 3200, "high") * np.exp(-t * 320) * 0.5) * level, at)
    n = int(SR * 0.04)
    out[-n:] *= np.linspace(1, 0, n) ** 2
    out = _sos(out, 14000, "low", 4)
    for _ in range(3):
        out = _limit(out * 10 ** ((HELD_LUFS[name] - _max_momentary(_held(out, GUN_RATE[name]))) / 20))
    return out


def shot_mp5():
    """the middle one: a tight, even crack and a short thump, its bolt a small click"""
    return _auto("mp5", 201, 0.34, (4500, 560, 0.9), (175, 62, 30, 1.0), (2800, 46, 0.55), (1500, 14, 0.12), ((2100, 0.034, 0.10, 90),))


def shot_uzi():
    """open bolt: lower and rattlier, the heavy bolt slamming after each shot"""
    return _auto("uzi", 202, 0.38, (3600, 480, 0.8), (150, 54, 26, 1.0), (2200, 38, 0.6), (1300, 12, 0.13), ((1450, 0.030, 0.22, 70), (1900, 0.052, 0.10, 110)), 2.4)


def shot_vector():
    """the fastest: bright and very short, a snap more than a bang"""
    return _auto("vector", 203, 0.24, (6200, 700, 1.0), (215, 84, 46, 0.85), (3500, 72, 0.5), (1900, 22, 0.09), ((2900, 0.022, 0.07, 140),), 1.8)


def shot_p90():
    """smooth: a small sharp round, a hiss on top and a band that rings, so a burst hums"""
    return _auto("p90", 204, 0.28, (5600, 620, 0.85), (200, 72, 40, 0.8), (3900, 60, 0.42), (1700, 18, 0.10), (), 1.7, 0.5)


def shot_ump():
    """the .45: slow, deep thuds with more room after each"""
    return _auto("ump", 205, 0.46, (3900, 500, 0.85), (132, 45, 21, 1.15), (1900, 31, 0.62), (1200, 9, 0.16), ((1800, 0.045, 0.09, 80),), 2.3)


def shot_sting():
    """the little one: a quick high pop, nearly a buzz when held"""
    return _auto("sting", 206, 0.18, (7000, 800, 0.9), (265, 112, 62, 0.7), (4300, 95, 0.42), (2300, 30, 0.07), (), 1.6)


def shot_aug():
    """the rifle: a harder crack, a low thump and the longest tail of the seven"""
    return _auto("aug", 207, 0.6, (5000, 430, 1.1), (160, 50, 19, 1.1), (2400, 27, 0.6), (1400, 6.5, 0.2), ((2400, 0.05, 0.08, 100),), 2.5)


GUNS = (shot_mp5, shot_uzi, shot_vector, shot_p90, shot_ump, shot_sting, shot_aug)


# ---------------------------------------------------------------- Hide & Seek's jail (15 Dec)

def _clang(seed, f0, rattle):
    """a bat on the jail's iron bars: a woody knock, the struck bar ringing (inharmonic, like a rod) and the bars beside
    it buzzing against their rails"""
    r = np.random.default_rng(seed)
    secs = 1.1
    out = np.zeros(int(SR * secs))
    t = t_of(0.05)
    knock = lowpass(r.normal(0, 1, len(t)), 2600) * env_ad(t, 0.0006, 90) + np.sin(2 * np.pi * 230 * t) * env_ad(t, 0.001, 70) * 0.7
    place(out, knock * 0.8, 0.0)
    # a free bar's modes go as 1 : 2.76 : 5.40 : 8.93
    place(out, bell(f0, 1.05, 4.2, ((1, 1.0), (2.76, 0.55), (5.40, 0.3), (8.93, 0.14))) * 0.75, 0.002)
    place(out, bell(f0 * 1.37, 0.8, 6.0, ((1, 1.0), (2.76, 0.4), (5.40, 0.2))) * 0.3, 0.006)
    t = t_of(0.35)
    buzz = highpass(r.normal(0, 1, len(t)), 2500) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 38 * t))) * env_ad(t, 0.002, 11.0)
    place(out, buzz * rattle, 0.01)
    return finish(out, 0.85, 0.1)


def bar_clang1():
    """(Pete, 15 Dec: "you can hit the bars to make cling sounds to ask for people to come and find you quicker")"""
    return _clang(401, 612.0, 0.12)


def bar_clang2():
    return _clang(402, 547.0, 0.16)


JAIL = (bar_clang1, bar_clang2)


# ---------------------------------------------------------------- the parachute (18 Dec; Pete: "Create a parachute that
# auto activates when you jump off tall buildings"). Each its own random numbers.

def _flutter(r, n, rate, depth):
    """a cloth's flutter: an uneven tremble at about `rate` a second, 1 - depth .. 1"""
    t = np.arange(n) / SR
    wob = np.sin(2 * np.pi * rate * t + 1.3 * np.sin(2 * np.pi * rate * 0.37 * t)) * 0.6 \
        + np.sin(2 * np.pi * rate * 1.61 * t) * 0.4
    return 1.0 - depth * (0.5 + 0.5 * wob)


def chute_open():
    """it opens: the pack's flap, a rising rush of cloth pulled out, the deep WHUMP as the air fills it, and a flutter
    that settles"""
    r = np.random.default_rng(501)
    secs = 1.2
    n = int(SR * secs)
    out = np.zeros(n)
    tf = t_of(0.03)   # the flap: a snap
    place(out, highpass(r.normal(0, 1, len(tf)), 1500) * env_ad(tf, 0.0008, 140) * 0.5, 0.0)
    tr = t_of(0.32)   # pulled out: cloth rushing, rising and growing
    rush = lowpass(highpass(r.normal(0, 1, len(tr)), 500), 2600) * np.minimum(1, tr / 0.28) ** 2
    place(out, rush * 0.55, 0.02)
    tw = t_of(0.5)    # the whump: a low drum of air with a cloth crack on top
    whump = np.sin(2 * np.pi * np.cumsum(95 * 2 ** (-1.2 * tw)) / SR) * env_ad(tw, 0.004, 9)
    crack = lowpass(highpass(r.normal(0, 1, len(tw)), 300), 3200) * env_ad(tw, 0.002, 22)
    place(out, whump * 1.0 + crack * 0.7, 0.32)
    tt = t_of(0.85)   # the flutter settling
    fl = lowpass(highpass(r.normal(0, 1, len(tt)), 250), 1800) * _flutter(r, len(tt), 16, 0.8) * env_ad(tt, 0.02, 3.2)
    place(out, fl * 0.35, 0.36)
    return finish(out, 0.8, 0.12)


def chute_wind():
    """flying under it (loops, 2 s): wind past you and the canopy's soft, uneven flutter"""
    r = np.random.default_rng(502)
    secs = 2.0
    n = int(SR * secs)
    m = n + SR // 2
    wind = lowpass(lowpass(r.normal(0, 1, m), 700), 900)
    s = lowpass(lowpass(r.normal(0, 1, m), 3.0), 3.0)
    wind *= 1.0 + 0.25 * (s - s.mean()) / s.std()
    cloth = lowpass(highpass(r.normal(0, 1, m), 300), 2200) * _flutter(r, m, 11, 0.7)
    wind *= 0.5 / wind.std()
    cloth *= 0.16 / cloth.std()
    return finish(_loop(wind + cloth, n), 0.5, 0.0)


def chute_fold():
    """it folds as you land: a soft sigh of air out of the cells and the cloth settling"""
    r = np.random.default_rng(503)
    t = t_of(0.7)
    sigh = lowpass(highpass(r.normal(0, 1, len(t)), 200), 1500) * env_ad(t, 0.05, 4.5)
    rustle = lowpass(highpass(r.normal(0, 1, len(t)), 900), 4000) * _flutter(r, len(t), 9, 0.9) * env_ad(t, 0.03, 6)
    return finish(sigh * 0.6 + rustle * 0.3, 0.5, 0.1)


CHUTE = (chute_open, chute_wind, chute_fold)
CHUTE_LOOPS = (chute_wind,)


# ---------------------------------------------------------------- Toybox's toys that harm (18 Dec)

def _tin(r, secs, f0, decay, rattle=0.3):
    """a knock on a hollow tin toy: a few clangy partials that don't line up, and a short rattle of its loose parts"""
    t = t_of(secs)
    x = np.zeros_like(t)
    for mul, amp in ((1.0, 1.0), (1.47, 0.6), (2.09, 0.45), (2.83, 0.3), (3.71, 0.2), (5.2, 0.1)):
        x += amp * np.sin(2 * np.pi * f0 * mul * t + r.uniform(0, 6.28)) * np.exp(-t * decay * (0.6 + 0.4 * mul))
    x += highpass(r.normal(0, 1, len(t)), 2500) * np.exp(-t * decay * 2.5) * rattle
    return x * np.minimum(1.0, t / 0.001)


def truck_engine():
    """the monster truck (loops, 2 s; the game raises its pitch with its speed): a toy's electric motor, its gears' buzz
    and its big plastic tyres' rumble"""
    r = np.random.default_rng(601)
    n = int(SR * 2.0)
    m = n + SR // 2
    t = np.arange(m) / SR
    ph = np.cumsum(2 * np.pi * 96.0 * (1.0 + 0.012 * np.sin(2 * np.pi * 1.0 * t))) / SR
    motor = np.sin(ph) * 0.4 + np.sin(2 * ph) * 0.28 + np.sin(3 * ph) * 0.16 + np.sign(np.sin(6 * ph)) * 0.05
    gears = highpass(lowpass(r.normal(0, 1, m), 3200), 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 48 * t))
    tyres = lowpass(lowpass(r.normal(0, 1, m), 140), 180)
    gears *= 0.1 / gears.std()
    tyres *= 0.3 / tyres.std()
    return finish(_loop(motor + gears + tyres, n), 0.5, 0.0)


def truck_hit():
    """the truck's front knocking someone flying: a hard plastic whack, a low thump and a toy horn's short honk"""
    r = np.random.default_rng(602)
    t = t_of(0.55)
    thump = np.sin(2 * np.pi * (70 + 60 * np.exp(-t * 30)) * t) * np.exp(-t * 14) * 0.9
    whack = lowpass(highpass(r.normal(0, 1, len(t)), 500), 3500) * np.exp(-t * 60) * 0.8
    honk = (np.sign(np.sin(2 * np.pi * 392 * t)) * 0.5 + np.sign(np.sin(2 * np.pi * 494 * t)) * 0.5) * env_ad(np.maximum(t - 0.06, 0), 0.01, 9) * (t > 0.06)
    return finish(thump + whack + lowpass(honk, 2600) * 0.22, 0.8, 0.05)


def robot_tick():
    """the wind-up robot walking (loops, 1 s; the game slows it as the spring runs down): clockwork, tick and tock, over
    the whirr of its gears"""
    r = np.random.default_rng(603)
    n = SR
    out = np.zeros(n)
    for i in range(4):
        f = 2300.0 if i % 2 == 0 else 1750.0
        dn = int(SR * 0.07)
        t = np.arange(dn) / SR
        k = np.sin(2 * np.pi * f * t) * np.exp(-t * 240) * 0.6 + np.sin(2 * np.pi * f * 0.41 * t) * np.exp(-t * 130) * 0.4
        k += highpass(r.normal(0, 1, dn), 3000) * np.exp(-t * 800) * 0.4
        place(out, k * np.minimum(1.0, t / 0.0008), i * 0.25 + 0.005)
    m = n + SR // 2
    t = np.arange(m) / SR
    whirr = highpass(lowpass(r.normal(0, 1, m), 1800), 600) * (0.7 + 0.3 * np.sin(2 * np.pi * 16 * t))
    whirr *= 0.07 / whirr.std()
    return finish(out + _loop(whirr, n), 0.5, 0.0)


def robot_wind():
    """the robot run down, its key winding itself back up (loops, 1.2 s): a ratchet's quick clicks and the spring's creak"""
    r = np.random.default_rng(604)
    n = int(SR * 1.2)
    out = np.zeros(n)
    for i in range(12):
        dn = int(SR * 0.04)
        t = np.arange(dn) / SR
        f = 1500.0 + 60.0 * (i % 6)
        k = np.sin(2 * np.pi * f * t) * np.exp(-t * 330) * 0.5 + highpass(r.normal(0, 1, dn), 2500) * np.exp(-t * 700) * 0.5
        place(out, k * np.minimum(1.0, t / 0.0006), i * 0.1 + 0.004)
    m = n + SR // 2
    t = np.arange(m) / SR
    creak = np.sin(2 * np.pi * 310 * t + 3.0 * np.sin(2 * np.pi * (1 / 1.2) * 5 * t)) * 0.08
    return finish(out + _loop(creak, n), 0.45, 0.0)


def robot_raise():
    """its foot going up before a stamp (1 s): a servo's rising whine and three warning pips, quicker each time"""
    r = np.random.default_rng(605)
    t = t_of(1.0)
    ph = np.cumsum(2 * np.pi * (180.0 + 520.0 * (t / 1.0) ** 1.5)) / SR
    whine = (np.sin(ph) * 0.5 + np.sin(2 * ph) * 0.2) * np.minimum(1.0, t / 0.05)
    whine += highpass(lowpass(r.normal(0, 1, len(t)), 3000), 1200) * 0.05
    out = whine * 0.6
    for at in (0.1, 0.5, 0.78):
        p = t_of(0.12)
        place(out, np.sin(2 * np.pi * 1320 * p) * env_ad(p, 0.004, 26) * 0.5, at)
    return finish(out, 0.6, 0.03)


def robot_step():
    """one of its footfalls: a tin foot down flat on a wooden floor, the thud under it"""
    r = np.random.default_rng(606)
    t = t_of(0.5)
    thud = np.sin(2 * np.pi * (52 + 40 * np.exp(-t * 28)) * t) * np.exp(-t * 11)
    out = thud * 0.9
    place(out, _tin(r, 0.3, 430.0, 28, 0.25) * 0.35, 0.0)
    return finish(out, 0.75, 0.05)


def robot_stamp():
    """the stamp: a great tin foot slammed down, a deep boom, the floorboards' crack and everything on it rattling"""
    r = np.random.default_rng(607)
    t = t_of(1.3)
    boom = np.sin(2 * np.pi * (38 + 75 * np.exp(-t * 20)) * t) * np.exp(-t * 4.5)
    crack = lowpass(highpass(r.normal(0, 1, len(t)), 300), 2600) * np.exp(-t * 42)
    out = boom * 1.0 + crack * 0.7
    place(out, _tin(r, 0.8, 260.0, 9, 0.5) * 0.45, 0.0)
    for i in range(7):   # (what's on the floor nearby, settling)
        place(out, _tin(r, 0.12, r.uniform(900, 2200), 60, 0.6) * 0.1 * (1.0 - i / 9.0), 0.12 + i * 0.07 + r.uniform(0, 0.03))
    return finish(out, 0.89, 0.1)


def _comb(f, secs, decay):
    """one tooth of a music box's comb"""
    return bell(f, secs, decay, ((1, 1.0), (2.0, 0.25), (3.0, 0.08), (5.4, 0.12), (8.9, 0.04)))


def jack_tune():
    """a jack-in-the-box about to go (2.5 s): its music box plays a little climbing phrase, each note sooner than the last,
    the crank clicking round under it, stopping on the note before home (the pop is the answer). The phrase is the game's own."""
    r = np.random.default_rng(608)
    out = np.zeros(int(SR * 2.5))
    C5, D5, E5, F5, G5, A5, B5, C6, D6, E6 = 523.25, 587.33, 659.25, 698.46, 783.99, 880.0, 987.77, 1046.5, 1174.66, 1318.51
    notes = [G5, E5, G5, C6, A5, F5, A5, D6, B5, G5, B5, D6, E6, D6, C6, B5, C6, D6, B5]
    at = 0.03
    gap = 0.25
    for i, f in enumerate(notes):
        if at > 2.42:
            break
        place(out, _comb(f, 0.5, 9) * 0.5, at)
        if i % 2 == 0:
            place(out, _comb(f / 2, 0.5, 9) * 0.2, at)
        c = t_of(0.02)
        place(out, highpass(r.normal(0, 1, len(c)), 2000) * np.exp(-c * 400) * 0.12, at + gap * 0.5)   # (the crank)
        at += gap
        gap = max(0.075, gap * 0.9)
    return finish(out, 0.6, 0.01)


def jack_pop():
    """it goes: the lid's bang, a big spring's boing and the glove's whoosh and thwack"""
    r = np.random.default_rng(609)
    t = t_of(0.9)
    bang = lowpass(r.normal(0, 1, len(t)), 3000) * np.exp(-t * 55) * 0.9 + np.sin(2 * np.pi * 150 * t) * np.exp(-t * 24) * 0.7
    f = 150.0 + 380.0 * np.exp(-t * 3.2) * (1.0 + 0.35 * np.sin(2 * np.pi * 15 * t) * np.exp(-t * 3))
    boing = np.sin(np.cumsum(2 * np.pi * f) / SR) * np.exp(-t * 4.2) * 0.6
    boing += np.sin(2.0 * np.cumsum(2 * np.pi * f) / SR) * np.exp(-t * 6) * 0.2
    out = bang + boing
    w = t_of(0.2)
    place(out, lowpass(highpass(r.normal(0, 1, len(w)), 600), 3500) * np.sin(np.pi * w / 0.2) ** 2 * 0.3, 0.02)
    p = t_of(0.25)
    place(out, (np.sin(2 * np.pi * (95 + 70 * np.exp(-p * 40)) * p) * np.exp(-p * 20) + lowpass(r.normal(0, 1, len(p)), 1800) * np.exp(-p * 70) * 0.7) * 0.8, 0.13)
    return finish(out, 0.89, 0.08)


def marble_rumble():
    """the marbles on their way (loops, 2 s): heavy glass rolling on wood, a low rumble that wobbles as they turn, and
    their small clicks against the chute's sides"""
    r = np.random.default_rng(610)
    n = int(SR * 2.0)
    m = n + SR // 2
    t = np.arange(m) / SR
    low = lowpass(lowpass(r.normal(0, 1, m), 110), 160) * (0.75 + 0.25 * np.sin(2 * np.pi * 3.5 * t) * np.sin(2 * np.pi * 0.5 * t + 1.0))
    grit = highpass(lowpass(r.normal(0, 1, m), 1400), 400) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t))
    low *= 0.5 / low.std()
    grit *= 0.09 / grit.std()
    x = _loop(low + grit, n)
    for i in range(9):
        c = t_of(0.05)
        f = r.uniform(2400, 3800)
        place(x, np.sin(2 * np.pi * f * c) * np.exp(-c * 200) * r.uniform(0.05, 0.12), r.uniform(0.02, 1.9))
    return finish(x, 0.5, 0.0)


def marble_hit():
    """a marble knocking someone out of its lane: a glassy clack and the thump of its weight"""
    r = np.random.default_rng(611)
    t = t_of(0.5)
    thump = np.sin(2 * np.pi * (80 + 70 * np.exp(-t * 35)) * t) * np.exp(-t * 15) * 0.9
    clack = (np.sin(2 * np.pi * 2900 * t) * 0.5 + np.sin(2 * np.pi * 4350 * t) * 0.3 + np.sin(2 * np.pi * 6100 * t) * 0.15) * np.exp(-t * 90)
    knock = lowpass(r.normal(0, 1, len(t)), 2200) * np.exp(-t * 80) * 0.5
    return finish(thump + clack * 0.6 + knock, 0.8, 0.05)


TOYS = (truck_engine, truck_hit, robot_tick, robot_wind, robot_raise, robot_step, robot_stamp, jack_tune, jack_pop, marble_rumble, marble_hit)
TOY_LOOPS = (truck_engine, robot_tick, robot_wind, marble_rumble)


# ---------------------------------------------------------------- Toybox's life and sound (19 Dec, its plan's phase 6)

def _wrap(n, parts):
    """sounds placed in a loop n samples long: what runs past its end comes back in at its start"""
    out = np.zeros(n)
    for snd, at in parts:
        i = int(at * SR) % n
        for k in range(0, len(snd), n):
            seg = snd[k:k + n]
            end = min(n, i + len(seg))
            out[i:end] += seg[: end - i]
            if end - i < len(seg):
                out[: len(seg) - (end - i)] += seg[end - i:]
    return out


def train_wheels():
    """the wooden train on the move (loops, 2 s; the game sets its level and pitch by its speed): wooden wheels rolling
    on wooden rails, and the clack-clack of each pair over a joint"""
    r = np.random.default_rng(620)
    n = int(SR * 2.0)
    m = n + SR // 2
    t = np.arange(m) / SR
    roll = lowpass(lowpass(r.normal(0, 1, m), 240), 320) * (0.8 + 0.2 * np.sin(2 * np.pi * 4 * t))
    roll *= 0.3 / roll.std()
    parts = []
    for i in range(4):
        for j, f in enumerate((520.0, 440.0)):
            c = t_of(0.09)
            k = (np.sin(2 * np.pi * f * c) + 0.5 * np.sin(2 * np.pi * f * 2.4 * c)) * np.exp(-c * 70) * np.minimum(1.0, c / 0.001)
            k += lowpass(r.normal(0, 1, len(c)), 2500) * np.exp(-c * 160) * 0.5
            parts.append((k * (0.55 if j == 0 else 0.4), i * 0.5 + j * 0.085 + 0.01))
    return finish(_loop(roll, n) + _wrap(n, parts), 0.5, 0.0)


def train_whistle():
    """the train's whistle before a station (1.1 s): a wooden toy whistle, two notes together, a short toot and a long one"""
    r = np.random.default_rng(621)
    out = np.zeros(int(SR * 1.1))
    for at, secs in ((0.0, 0.22), (0.32, 0.72)):
        t = t_of(secs)
        vib = 1.0 + 0.006 * np.sin(2 * np.pi * 5.5 * t)
        x = np.zeros_like(t)
        for f, a in ((784.0, 0.6), (987.8, 0.5)):
            ph = np.cumsum(2 * np.pi * f * vib) / SR
            x += a * (np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph))
        x += highpass(lowpass(r.normal(0, 1, len(t)), 4000), 1500) * 0.12
        env = np.minimum(1.0, t / 0.025) * np.minimum(1.0, (secs - t) / 0.08)
        place(out, x * env, at)
    return finish(out, 0.5, 0.02)


def plane_hum():
    """the biplane on its string (loops, 2 s): a toy propeller's buzz, fluttering, and the air off its wings"""
    r = np.random.default_rng(622)
    n = int(SR * 2.0)
    m = n + SR // 2
    t = np.arange(m) / SR
    ph = np.cumsum(2 * np.pi * 82.0 * (1.0 + 0.01 * np.sin(2 * np.pi * 1.5 * t))) / SR
    buzz = (np.sin(ph) * 0.5 + np.sin(2 * ph) * 0.3 + np.sin(3 * ph) * 0.2 + np.sin(4 * ph) * 0.12) * (0.75 + 0.25 * np.sin(2 * np.pi * 27.33 * t))
    air = highpass(lowpass(r.normal(0, 1, m), 2200), 500)
    air *= 0.12 / air.std()
    return finish(_loop(lowpass(buzz, 900) + air, n), 0.45, 0.0)


def mouse_squeak():
    """a clockwork mouse scurrying off (0.45 s): two quick squeaks and the whirr of its little motor"""
    r = np.random.default_rng(623)
    out = np.zeros(int(SR * 0.45))
    for at, f0, f1 in ((0.0, 3100.0, 4300.0), (0.13, 3400.0, 4700.0)):
        t = t_of(0.09)
        ph = np.cumsum(2 * np.pi * (f0 + (f1 - f0) * (t / 0.09) ** 0.6)) / SR
        place(out, (np.sin(ph) + 0.3 * np.sin(2 * ph)) * np.sin(np.pi * t / 0.09) ** 1.5 * 0.6, at)
    t = t_of(0.45)
    whirr = highpass(lowpass(r.normal(0, 1, len(t)), 3500), 1400) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 55 * t))) * np.exp(-t * 4)
    return finish(out + whirr * 0.12, 0.4, 0.05)


def music_box():
    """the music box ballerina's tune (loops, 9.6 s): the jack-in-the-box's phrase played slowly on a music box's comb,
    twice, the second time an octave's shadow under it (the game's own phrase)"""
    C5, D5, E5, F5, G5, A5, B5, C6, D6, E6 = 523.25, 587.33, 659.25, 698.46, 783.99, 880.0, 987.77, 1046.5, 1174.66, 1318.51
    notes = [G5, E5, G5, C6, A5, F5, A5, D6, B5, G5, B5, D6, E6, D6, C6, 0.0]
    n = int(SR * 9.6)
    parts = []
    for rep in range(2):
        for i, f in enumerate(notes):
            if f > 0.0:
                at = rep * 4.8 + i * 0.3
                parts.append((_comb(f, 1.6, 3.2) * 0.5, at))
                if rep == 1 and i % 2 == 0:
                    parts.append((_comb(f / 2, 1.6, 3.2) * 0.22, at))
    return finish(_wrap(n, parts), 0.45, 0.0)


def birdsong():
    """birds outside the bedroom window (loops, 10 s): a few small birds heard through the glass, chirps and a short trill,
    with long gaps"""
    r = np.random.default_rng(626)
    n = int(SR * 10.0)
    parts = []
    at = 0.4
    while at < 9.4:
        kind = r.integers(0, 3)
        f = r.uniform(2600, 4200)
        amp = r.uniform(0.4, 1.0)
        for k in range((2, 3, 6)[kind]):
            d = (0.07, 0.05, 0.035)[kind]
            t = t_of(d)
            sweep = f * (1.0 + (0.25 if kind != 1 else -0.2) * (t / d)) * (1.0 + 0.03 * k)
            chirp = np.sin(np.cumsum(2 * np.pi * sweep) / SR) * np.sin(np.pi * t / d) ** 2
            parts.append((chirp * amp, at + k * d * (1.9 if kind == 0 else 1.5)))
        at += r.uniform(0.7, 1.9)
    return finish(lowpass(_wrap(n, parts), 5000), 0.3, 0.0)


def _toy_step(kind, take):
    """Toybox's own footsteps (audio/surfaces.gd): card (a cardboard box's hollow thud), brick (hard hollow plastic),
    soft (bedding: a muffled puff). A heel then a toe, as _step makes the others"""
    r = np.random.default_rng(1300 + 10 * ["card", "brick", "soft"].index(kind) + take)
    out = np.zeros(int(SR * 0.3))
    toe_at = r.uniform(0.04, 0.07)
    for part, at, amp in (("heel", 0.0, 1.0), ("toe", toe_at, r.uniform(0.45, 0.6))):
        if kind == "card":
            t = t_of(0.16)
            f0 = r.uniform(120, 160) * (1.2 if part == "toe" else 1.0)
            body = (np.sin(2 * np.pi * f0 * t) + 0.4 * np.sin(2 * np.pi * f0 * 1.8 * t)) * np.exp(-t * 45) * np.minimum(1.0, t / 0.002)
            flap = _sos(r.normal(0, 1, len(t)), [250, 1400], "band") * np.exp(-t * 55) * np.minimum(1.0, t / 0.002) * 0.9
            paper = _sos(r.normal(0, 1, len(t)), [2000, 6000], "band") * np.exp(-t * 90) * 0.12
            place(out, (body + flap + paper) * amp, at)
        elif kind == "brick":
            t = t_of(0.12)
            f = r.uniform(820, 1050) * (1.12 if part == "toe" else 1.0)
            ring = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.62 * t) + 0.25 * np.sin(2 * np.pi * f * 2.7 * t)) * np.exp(-t * 95)
            click = _sos(r.normal(0, 1, len(t)), [1500, 5500], "band") * np.exp(-t * 260) * 0.7
            body = np.sin(2 * np.pi * np.cumsum(180 + 120 * np.exp(-t * 70)) / SR) * np.exp(-t * 60) * 0.5
            place(out, (ring * 0.45 + click + body) * np.minimum(1.0, t / 0.0008) * amp, at)
        else:   # soft
            t = t_of(0.18)
            puff = _sos(r.normal(0, 1, len(t)), 320, "low") * np.exp(-t * 28) * np.minimum(1.0, t / 0.012) * 1.6
            thump = np.sin(2 * np.pi * np.cumsum(55 + 40 * np.exp(-t * 35)) / SR) * np.exp(-t * 30) * np.minimum(1.0, t / 0.006) * 0.7
            rustle = _sos(r.normal(0, 1, len(t)), [1800, 5000], "band") * np.exp(-t * 35) * np.minimum(1.0, t / 0.015) * 0.07
            place(out, (puff + thump + rustle) * amp, at)
    n = int(SR * 0.04)
    out[-n:] *= np.linspace(1, 0, n)
    return out / np.max(np.abs(out)) * {"card": 0.72, "brick": 0.8, "soft": 0.36}[kind]


def _toy_steps():
    fns = []
    for kind in ["card", "brick", "soft"]:
        for take in range(1, 5):
            def f(kind=kind, take=take):
                return _toy_step(kind, take)
            f.__name__ = "step_%s%d" % (kind, take)
            fns.append(f)
    return tuple(fns)


TOY_LIFE = (train_wheels, train_whistle, plane_hum, mouse_squeak, music_box, birdsong) + _toy_steps()
TOY_LIFE_LOOPS = (train_wheels, plane_hum, music_box, birdsong)


def write(name, x, ext="mp3"):
    wav = os.path.join(OUT, name + ".wav")
    out = os.path.join(OUT, name + "." + ext)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    codec = ["-codec:a", "libmp3lame", "-b:a", "128k"] if ext == "mp3" else ["-codec:a", "libvorbis", "-q:a", "5"]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav] + codec + [out], check=True)
    os.remove(wav)
    print(name + "." + ext, f"{len(x) / SR:.2f} s")


if __name__ == "__main__":
    # names given (python make_sfx.py cash_in): only those files are written; every sound is still made in order, so
    # the shared random numbers, and so the others, stay as they were
    only = sys.argv[1:]
    for fn in (star_last, cash_in, cash_fail, aim_a, aim_b, aim_c, aim_d, dragon_roar, dragon_fire, dragon_snore) + SMALL + KING + MISSING + LOOPS + SHOTS + HITS + STEPS + COUNT + LIFE + AMBIENCE + DING + CRATE_PAD + COVE + COVE_LIFE + PAINT + STUN + FEEL + GUNS + JAIL + CHUTE + TOYS + TOY_LIFE:
        x = fn()
        if not only or fn.__name__ in only:
            write(fn.__name__, x, "ogg" if fn in LOOPS or fn in AMBIENT_LOOPS or fn in COVE_LOOPS or fn in CHUTE_LOOPS or fn in TOY_LOOPS or fn in TOY_LIFE_LOOPS else "mp3")
