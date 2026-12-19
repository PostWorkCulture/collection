# Kill Race: plan

**Status:** planned 18 Dec 2026 at Pete's request, and his answers came the same day (§7): phase 0 done, the rules in DESIGN.md §13. **Phase 1 done (19 Dec, Pete: "Build phase 1")**: the race is playable on every map (DESIGN.md Decision log, 19 Dec). **Phase 2 done (19 Dec, Pete: "Start phase 2")**: streaks, multi-kills, bounty, match point and frenzy, the race on points (DESIGN.md Decision log, 19 Dec). (§1's regen was already in from phase 1: `fighter.regen_rate` counts every kill outside Star Hunt.) Phase 3 (mystery crates and supply drops) next.

Pete, 18 Dec: "Develop a new mode called kill race - first to X amount of kills in a set time, find weapons at random, double the usual gun availability/likelihood of finding. Make a plan to make this mode insane chaotic fun"

What he set:
- First to a number of eliminations, inside a set time.
- Weapons found at random.
- Twice the usual gun availability.

Everything else here is a proposal. The numbers are ours and get tuned with a bots match on every map. "Kill Race" is the on-screen name, as he called it.

## 1. The core (what makes it a race)
| Rule | Proposal |
|---|---|
| Players and kit | 8, everyone against everyone. **A bat and a random pistol each spawn (Pete: "Bat + random pistol")**: the Pistol or the Revolver, a full load. No stars, no shops, no crown stand. |
| Win | **First to 20 eliminations**, or the most when the **6:00** clock runs out. A tie at the top at 0:00 goes to overtime: the next elimination wins, as Sniper Splat!. |
| Scoring | A point an elimination, to whoever put them out (Sniper Splat!'s rule, 18 Dec). |
| No downs | **At 0 HP you're out at once** (no crawling, no finishing, no bleed-out): a race can't wait for finishers. The body goes with a big red spray and mist (§10), the gun drops. |
| Respawn | **1.5 s** (3 everywhere else), at the best spawn out of sight (§2's rule). The spawn shield is **2 s** (4) and drops the moment you fire. |
| Guns, twice as many | **24 gun crates** (12), back **7.5 s** after they're taken (15). The gadgets double too: 4 mines, 4 stuns, 4 boosts. |
| At random | Every gun in Star Hunt's pool **as likely as any other** (no SMG weighting), so rockets, shotguns, crossbows, rifles and the HDR turn up as often as the SMGs. |
| Ammo | An elimination fills your gun to a **full load** (half everywhere else). A dropped gun lies 10 s (5). With no shops, an empty gun goes back to the bat, as in King of the Hill. |
| Regen | As Star Hunt, with every kill's speed-up counted (as King of the Hill), so a streak keeps you in it. |

## 2. The chaos (what makes it insane)
Each one is its own piece, so any can be left out.

**A. The race track.** Across the top of the HUD, a track with all eight players' faces sliding along it towards a chequered flag at 20. You see the race at a glance. The leader's face is gold; yours has a white edge. A face jumps forward with a little bounce on each elimination.

**B. Streaks** (in one life):
- 3: **ON FIRE**. A flame trail streams behind you (fire, never square blocks), and you show on everyone's minimap.
- 5: **GOLDEN GUN**. Your gun turns gold and hits 1.5x till you're out.
- 8: **RAMPAGE**. A rocket launcher with 8 rockets drops into your hands.
- Ending someone's streak of 3+ is a **SHUTDOWN**: +1 point, and a sting for everyone.

**C. Multi-kills.** Eliminations within 4 s of each other: DOUBLE, TRIPLE, QUAD, then CHAOS!, slammed across the screen with a rising sting each step (the hit pause and `kill_confirm` already land each one).

**D. Bounty on the leader.** The leader wears the crown (Star Hunt's floating crown, `crown/crown.gd`). Taking them out is worth **2**.

**E. Match point.** At 19 the leader is outlined through walls for everyone (Star Hunt's 8-star look), the rooms' alarm lights flash once, and the heartbeat starts.

**F. Frenzy.** The last 30 s: every elimination counts **double**, the clock goes red, and the heartbeat quickens.

**G. Mystery crates.** One crate in four is a gold "?" crate. It can hold anything: every gun, one of Sniper Splat!'s six snipers, the gold bat, a stack of 3 mines or 3 stuns. On opening, its item spins on screen like a slot machine before it lands (`crates/item_reveal.gd`).

**H. Supply drops.** Every 60 s, three crates fall from the sky under the parachute canopy (`chute/chute.gd`, already built). They are marked on the minimap and on screen as they come down, and hold the big guns: rocket launchers, the AKM and M4 in gold, the rainbow sniper. They land in the open, so everyone meets there.

**I. The Chaos Wheel.** *Not picked (Pete, 18 Dec): in DESIGN.md's Parking lot.* At 1:30 and every 75 s after, a wheel spins at the top of the screen with a ratchet sound. It lands on one of these for 20 s:
- **Low gravity**: everyone floats, and jumps go three times as high.
- **Rocket party**: every gun and every crate is a rocket launcher.
- **Bat brawl**: guns away, everyone has a gold bat (2 hits).
- **Speed frenzy**: everyone boosted, with the speed lines and streaks.
- **Big heads**: heads twice the size, and head shots with them.
- **Crate rain**: a dozen extra crates parachute in.

A card names it ("LOW GRAVITY · 20 s"), a ring shows how long it has left, and bots play it too.

## 3. Bots
- Always hunting: they head for the nearest fight they can hear, grab every crate on the way, and make no shop trips.
- The nearest few go for supply drops as they land.
- They lean towards the bounty (the crown) and the match-point leader.

## 4. Results, HUD and the rest
- **The HUD's plate:** KILL RACE, your points "12 / 20" and the leader's. Leaderboard columns: Players · Pts · Streak · D (points since phase 2).
- **The feed:** eliminations, streaks and shutdowns.
- **The win:** "won the race, 20" or "had the most, 17" on time.
- **Awards:** Top racer (eliminations), Longest streak, Shutdowns, Chaos king (multi-kills).
- **The start screen:** the Mode row gets Kill Race with its own mark (`ui/mode_marks.gd`); Random can draw it; it's saved; `--mode=race`.
- **Loading and tips:** its own loading frames and captions, and first-run tips (find a gun, the race, streaks, supply drops). New sounds go through `tools/sfx_synth/make_sfx.py`: the streak stings, multi-kill stings and the supply drop's whistle.

## 5. How it's built
`game/modes/race_mode.gd`, hooked in as Sniper Splat! is (`collection_game.gd` makes it at load and hands it the fight's ticks, hits and deaths; `set_mode` parks it in the other modes).

The work outside that file:
- **`collection_game.gd`:** the crate and gadget counts per mode (24 and 12 placed at load, the extra 12 + 6 parked in other modes), the respawn time, the spawn's pistol and the full-load kill ammo.
- **`fighter.gd`:** going straight out at 0 HP in this mode, and the shield dropping on fire.
- **`weapons.gd`:** a flat-odds `random_any()`.
- **`bot_brain.gd`:** the race.
- **HUD, minimap, pause, results, win screen and `main.gd`:** the Mode row, the autotest's bots-match line ("race:" elims, streaks, events) and a "race" check.

The pieces are reused: the crown, the 8-star outline, the alarm lights, the heartbeat, the parachute, the boost, the gold skin and the item reveal. What's new to build:
- the race track
- the flame trail
- the mystery crate's frame
- the supply crate's fall under its canopy

## 6. Phases
Each phase is checked on the Mansion, the Valley and Lighthouse Cove (and Toybox once it leaves `BUILDING`), played live in my own editor, and published as it lands.

0. **Rules:** Pete's answers into DESIGN.md §13 and this plan.
1. **The race:**
   - race_mode.gd, the clock, target and overtime, and the scoring.
   - No downs, the 1.5 s respawn, 24 crates and the flat odds, the full-load kill ammo.
   - The HUD plate and race track, the leaderboard, results and awards.
   - The Mode row, `--mode=race` and the bots-match line.

   With that in, it's playable and a race.
2. **Streaks, multi-kills, bounty, match point, frenzy.**
3. **Mystery crates and supply drops.**
4. ~~The Chaos Wheel~~: not picked, parked.
5. **Bots** for all of the above. Then a bots match on each map, to tune the target and clock so a race ends at about 4 to 5 minutes.
6. **Mark, loading frames, first-run tips, sounds and captions.**

Risks:
- **Cost:** 24 crates and 12 gadgets is twice the crates' draw calls; measured with the AAA `shots` perf row on each map in phase 1.
- **No downs:** they touch the finishers, the crawl, bleed-out and the awards' counts, so it's gated on the mode, and the other modes are checked unchanged (std, hide, menu checks).
- **Big heads:** they need the head bone scaled with its hit area; if that fights the rig, the event is swapped for another.

## 7. Questions for Pete
1. Target and clock: first to 20 in 6:00 (proposed), 30 in 8:00, or 15 in 5:00?
2. Out at 0 HP with no downs (proposed), or keep downs as the other modes?
3. Spawn kit: the bat only, as every mode (proposed), or a bat and a random pistol?
4. Which chaos pieces: all of them (A to I), or which?

**Pete's answers, 18 Dec:**
1. "20 in 6:00".
2. "Out at once".
3. "Bat + random pistol".
4. "Race track + streaks", "Bounty, match point, frenzy", "Mystery crates + drops": A to H. Not the Chaos Wheel (I), which goes to the Parking lot.
