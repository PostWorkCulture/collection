# Whole-game review, 18 Dec 2026

**Status (18 Dec 2026):** step 1 of the suggested order (the quick fixes) is done (Pete: "Fix the quick bugs"), with his three calls (the guns' fire rate, Sniper Splat!'s eliminations, the gold bat's two hits) and B14, B15: one commit each, every one in DESIGN.md's Decision log on 18 Dec. Pete then answered his calls (below, "Pete's answers"). Done and played the same day, one commit each: the three spec notes (glass rails, map cards, bots and marked players, no sound menus), P3–P11, M4, M7 and M10. Played in my own editor: on the Mansion in Star Hunt a marked bot worth the fight, a hit leaving stamina alone, the streak heal's cap, the pad's aim assist slowing the stick (0.55 dead on, 0.82 at 3°, 1 at 12°), Reduce flashing's grey veil, a SPAS shell (76 at 13 m), a gun crate's smaller picture, the last minute's leader on the minimap with five bots setting off after them, and two shots' red dots; in King of the Hill the Hills by area and the crown's 1.25x; the Valley's and the Cove's 90 m minimap with its icons and marks, and the Valley's shop moving to a nearer one. M6 (the roof's cover) is on its own branch with preview stills sent, waiting for Pete's word; it needs no re-bake after all (built in code, so not in the baked light). Then done and played the same day, one commit each: S3, S4, S9, S11 and T7 (pushed as `cbaa5db`); G3, G6, G7, G8, C10, C11, C13 and T6 (pushed as `e04dbed`, on itch). Played in my own editor on the Mansion in Star Hunt: a hit's flash counted and gone (hard to catch in a still: it may want to be stronger or longer once Pete has tried it), a blast's fireball, dust and scorch fading by 12 s, backing away with the bat keeping the body on the aim (4° off; strafing turns it), the body sinking into the floor in glints before the respawn, the star's glint, and character select's poses. Not played: the far spray (the bot's placing was undone by the out-of-bounds rescue) and the podium's celebrations. Previews sent, waiting for Pete's word: G1 (the glow from 1.8 not 1.1: pale walls and the water's crests lose their white haze, lamps keep a tighter glow; the rim 0.2 not 0.5 on pale clothes) and G9 (about 500 tufts on the Mansion's lawns, on branch look-g1). Shortlists sent, waiting for his picks: C8 (throw clips) and C12 (tread water, swim). Still to build: T1.

Pete asked: "review the whole code, game and setup to identify where we could improve graphics, characters, maps, playability, fun or sound". This review picks up where the 15 Dec one ([`plan_polish.md`](plan_polish.md)) stopped. Its still-open tier 2 items (one art style across the maps, music and voice, 120 fps with bots, the characters' sign-off) are not repeated here. Neither is anything already in DESIGN.md's Known issues or Parking lot.

**How it was done:**
- Six read-only code reviews at `22cae55`: graphics, characters, maps, gameplay, sound, setup.
- New screenshots of a Star Hunt match with Normal bots on all three maps, 1600×900.
- The main claims re-checked in the code, marked ✓ below. The rest are the reviewers' readings of the code (sound levels measured from the files), not re-checked.
- Nothing was played by hand. Feel, balance and sound claims are from the code and the numbers.

Effort: **S** under an hour, **M** half a day, **L** days. **Pete** = his call (it changes the spec, a locked value, the look, or needs new files).

## 1. Bugs: fixable without a design change
| # | What | Where | Fix | Effort |
|---|---|---|---|---|
| B1 ✓ | Every Lighthouse Cove spawn faces away from the bay. Four face the map's edge from 1.5–5 m. Used at the start, every respawn and Hide & Seek's hider placing | `level/cove.gd:2055` | `atan2(mid.x - x, mid.y - z)` (the sign is flipped; the comment says "facing the bay") | S |
| B2 ✓ | Controller aim assist pulls onto people you can't hurt: non-kings in King of the Hill, team-mates and jailed players in Hide & Seek, spawn-shielded players | `fighter/fighter.gd:841` (checks only `alive`) | also require `can_hurt(o)` and no shield | S |
| B3 | The bat hit sound peaks at +3.6 dBFS, so every bat hit trips the Master limiter and the whole mix dips. The headshot ding is just over too | `audio/sfx/swordhit.mp3`, played at 0 dB (`fighter.gd:1346`) | `"swordhit": -6.0` (and `"headshot": -2.0`) in `TRIM_DB` (`audio/sfx.gd:23`) | S |
| B4 ✓ | The "hurt" sound plays once per bullet, with no limit. A Sting burst stacks about 12 copies into one smear | `ui/hud.gd:1186` | at most one every 80–100 ms, the damage summed for its volume, ±6% pitch; the same for `hit_soft` | S |
| B5 ✓ | The characters' ink line goes under half a pixel past about 31 m, so far enemies lose their outline and shimmer. The shader's comment says it never does | `characters/ink.gdshader:27` (the 0.022 m cap comes after the half-pixel floor) | keep a 1-pixel floor and fade the ink's strength with distance | S |
| B6 ✓ | Every match starts everyone at the same spots: you at `spawns[0]` (the Mansion: (-8, 0, -32) by the front door), bot *i* at `spawns[i+1]`. King of the Hill's first race always goes the same way (the Cove: you 78 m from the crown, a bot 36 m) | `main.gd:541-555` | shuffle the spawns each match, 8 m apart; on the Mansion pick yours from the lawn spots like the bots', everyone facing the house | S |
| B7 ✓ | Bots finish off downed players with 0–2 stars when no one else is in view. The −30 score still wins when it's the only target, and the shot isn't checked | `fighter/bot_brain.gd:397-398, 1638` | skip those targets in `_pick_target` and don't fire at them | S |
| B8 ✓ | On the Valley and the Cove, 10 stars still says "Get outside to the shop". DESIGN §6's wording is the Mansion's | `game/collection_game.gd:684` | keep §6's line on the Mansion; elsewhere use the map's `shop_hint` | S |
| B9 | Dances, cheers and the winner's moment fight the weapon hold. The hands stay pinned to the bat or gun (Puffa's raise-the-roof in `docs/screenshots/polish_tier2/emote.jpg`) | `fighter/fighter.gd:2553-2560, 2667-2731`; `characters/character_model.gd:737-739` | while emoting, ease the hand IK out over 0.2 s, stow the weapon, skip the pistol arms | S |
| B10 | A mine's or rocket's victim is thrown and flinches away from the owner, not the blast | `fighter.gd:955, 1058`; `gadgets/gadgets.gd:225-227` | pass the blast's position into `take_damage` | S |
| B11 | On a pad, zooming the sniper scope with the D-pad also starts a dance (up) or shows the scores (down) | `fighter.gd:633, 670`; `main.gd:955`; `ui/hud.gd:566` | skip the dance and scores while the scope uses the press | S |
| B12 | "Reset keys" and "Reset all settings" put your own keys back after any map switch: the defaults are read from the live input map | `main.gd:959-964` | build the defaults from `_inputs()`'s key list | S |
| B13 | `windows.ps1 -Push` can ship files that aren't committed: it checks tracked files only, then copies the folder as it is | `tools/export/windows.ps1:39, 54` | refuse on untracked files under `collection\` too, or export from a clean checkout of HEAD | S |
| B14 | `"speed": 3` check runs make each physics step 1/40 s (`Engine.time_scale`), so the 3× match-length and kill-pace studies measured a coarser game | `main.gd:6560, 7445` | with speed, raise `physics_ticks_per_second` to 120 × speed | S |
| B15 | Real-time bounce light (SDFGI) runs while the Mansion is building, before the lightmap turns it off | `main.gd:120-133` | skip SDFGI on the Mansion from the start | S |

## 2. Bugs that change how the game plays (Pete)
- **The automatic guns fire 5–16% slower than their stats ✓** (`fighter.gd:1281`: `fire_t = rate` throws away the part of a tick left over). MP5 0.055 → 0.058 s, Uzi 0.07 → 0.075, Vector 0.045 → 0.05, P90 0.06 → 0.067, Sting 0.036 → 0.042. Fixing it makes the SMGs as fast as §4's table says, faster than they've been played. The other way is to change the table to match. It is also one of the two things that block 60 physics steps a second (§8, T9).
- **Sniper Splat! gives the elimination to whoever finishes, not whoever downed ✓** (`game/modes/splat_mode.gd:117-119`). Downing someone at 80 m and having a bot finish them gives the bot the point. Fix: credit whoever downed them (if the finish comes within about 10 s), with an assist to the finisher.

## 3. The spec and the code disagree (reported, not fixed: CLAUDE.md rule 6)
**Pete's calls (18 Dec):** §5's gold bat: two hits (done). Glass rails: "dust", so §9 now says dust. Menu sounds and `tests/`: the notes corrected. Map cards: "yes", they say find 10. Marked players: "yes", bots pick fights with them.
- **DESIGN §5 ✓** says the gold bat does "100 a hit, so one hit downs" (26 Nov). §4's table and the code say 50, two hits (Pete, 10 Dec). §5 looks out of date.
- **DESIGN §9** says a shot on a glass rail "leaves a glint". The code throws three grey dust specks (`collection_game.gd:1926-1928`).
- **DESIGN §8** (character select) says "No sound (the menus have none)". The menus have had their move, OK and back sounds since 7 Dec.
- **The map cards** say "10 are hidden" (`level/maps.gd:28, 49, 74`). 9 are out at once (`ON_MAP := 9`, Pete 3 Dec).
- **`bot_brain.gd:1169`** says marked players make bots start a fight. `_worth_fighting` never checks it.
- **CLAUDE.md** points to test suites in `collection/tests/`. That folder has never existed.

## 4. Graphics
- **G1. Sunlit pale things glow.** The glow starts at 1.1 (`main.gd:1061`) and every body has a rim of 0.5 (`character_model.gd:170-172`). Puffa's yellow jacket and the Valley's water halo white (`polish_tier2/fx_tracer_flash.jpg`, `ink_far.jpg`). Raise the threshold to 1.6–2.0, bring the lamps' and signs' glow up to clear it, and soften the rim on pale clothes. S, preview.
- **G2. Stars and the crown go a dull brown indoors on Medium and Low.** The room reflections are tied to screen-space reflections, which those presets turn off, and the sky's reflection is off indoors (`main.gd:1071, 1196, 1238`; `stars/star.gd:68-73`). Keep the room reflections on regardless, or make the star less metallic with a brighter glow. S.
- **G3. Hits are hard to see past about 15 m.** The spray's drops are 2 px at 20 m and lit, so they go dark in shade (`weapons/effects.gd:122-126`). Scale the spray to a minimum size on screen and make it unlit. S. A short flash on the struck body would add to §10's hit rule: Pete.
- **G4. Lighthouse Cove's low sun (13°) leaves the village lanes in shadow.** A 7 m cottage throws a 30 m shadow; the new shots show a wall going pure black on the quay (`maps.gd:86`). Raise it to 20–25° and keep the warm colour. Its clouds aren't warmed by the sun (`sky.gdshader:75`). It has no far headlands, which its own plan asked for (`horizon.gd` is used by the other two maps only). S each.
- **G5. Low uses the house's flat grey ambient on every map** (`main.gd:1035-1037`), the washed-out look Pete called out on the Valley on 4 Dec. Give each map its own Low ambient in `maps.gd`. S.
- **G6. Medium runs real-time bounce light on the Valley and the Cove** (`main.gd:1038`), though Medium's target is a GTX 1660 at 60 fps. Measure on a mid-range card, or swap it for sky light on Medium. M, Pete (what Medium means).
- **G7. Stars are the same gold as the Mansion's rails, trim and frames** (`palette.gd:19`). Give the star a sparkle that sweeps across it now and then, or dull the decor's brass. Pete.
- **G8. Explosions leave nothing behind after 0.6 s.** Add a fading scorch mark and two or three soft dust puffs. S–M, Pete (§10's smoke rule).
- **G9. The Mansion's lawns are flat drawn stripes next to the Valley's tufted meadow.** Scatter the Valley's grass tufts thinly over them. M, Pete.
- **G10. From the new shots:** the Mansion's rooms read plain and over-bright: white ceilings blown out, bare walls (kitchen, upstairs landing). That is the open "one art style" item. In the Cove's caves, close up, the rock drawing's specks show as hard square dots.

## 5. Characters
- **C1. Running with the bat slides the feet ✓.** The run clip's speed is capped at 1.5× (`character_model.gd:672`), about 9.5 m/s, while a bat or fists run is 11.2 m/s and a speed boost or the king 16.8. Raise the cap to about 1.8 and use the sprint's legs above 12 m/s. The review scene only ever films 8.5 m/s. S.
- **C2. No recoil in third person, the default camera.** The kick only moves the first-person gun (`fighter.gd:2522-2543`). Push the held gun and both hands back and up per shot, with a little chest pitch. S.
- **C3. Going down and getting up are 0.4 s cross-fades.** Every model already has the "go_down" and "get_up" clips, but they aren't used. Every Star Hunt elimination passes through being downed. M.
- **C4. Landings play a standing landing at run speed.** The legs plant and skate for about 0.5 s (`character_model.gd:385-401`). Use the top half when moving, plus a quick hip dip. S–M.
- **C5. Zips, the fireman's pole and the roof zips have no ride pose.** The model reads a stale floor flag, so you glide standing idle or frozen mid-jump, and the hands turn with your mouse (`fighter.gd:2680`). Add a hang pose along the line and a slide pose for the pole. M.
- **C6. Hit reactions only play standing on the ground.** A rocket's knock plays a running jump (`character_model.gd:936`). Let the chest rock in any state and give the knock a thrown-back air pose. S.
- **C7. The double jump and long falls have no body move.** A "fall" clip is in every model and unused. S–M.
- **C8. Weapon swaps, stun throws, mines and the bat throw have no body move.** Hide & Seek's throw empties the hand before the swing starts (`game/modes/bat_throw.gd:66-71`). M (a throw clip is Pete's).
- **C9. Faces miss game moments.** A stunned player keeps smiling, as does someone with a gun pointed at them or on low health. Map these to the shocked, cross and hurt looks that already exist. S. (The "happy" face being the usual smile is Pete's 16 Dec choice, not a fault.)
- **C10. The body vanishes in one frame at respawn.** Sink it with a puff of small sparkles. S, preview.
- **C11. Backing away with the bat turns your character to run at the camera.** Keep facing the aim within 60° of straight back. S, Pete (the 30 Nov design says she turns and runs).
- **C12. Swimming in the Cove shows a frozen mid-jump pose.** Needs tread-water and swim clips. M, Pete.
- **C13. Everyone steps out at character select with the same pose,** and the podium's second and third are always the same. Give each character a signature pose and celebration. S–M, Pete.
- **C14. Bodies far away animate in full:** foot rays, sway, hand IK. Drop these past about 30 m. S–M (this frees the main thread, not frames).

## 6. Maps
- **M1.** Same starts every match: see B6.
- **M2. On the Valley only about 3.5% of the star and crate spots are inside buildings,** though its card promises "in the cabins, the barn and the mill" (`valley.gd:762-793`). The barn loft and boathouse get none. Make a 2 m grid inside each building and use the Cove's shelter filter on the ground spots. S–M.
- **M3. Stars favour the Mansion's roof:** about 25% against the 15% set. Another floor counts as 12 m further away, so a roof try nearly always wins (`collection_game.gd:571-588`; bots spent 20–30% of Star Hunt matches on the roof against 7–10% in Hide & Seek). Pick the floor first, then the spot. S.
- **M4. King of the Hill on the Mansion almost never puts the Hill on the ground floor:** lawn 49%, roof 32%, upstairs 15%, ground 4% (estimated by re-running the rule; both logged setups had none) (`king_mode.gd:613-660`). Pick per area. S–M, Pete.
- **M5. Hide & Seek's bots hide in the open on the Valley:** it has no `hiding_spots()`, which the Cove does. Add the building floors, barn loft, boathouse, Fort cave and under the footbridge. S.
- **M6. The Mansion's roof has about 12 m² of cover on 4,000 m²,** yet it holds a shop, about a quarter of the stars, Hills and Sniper Splat! crates. Add water tanks, AC units or a small shed, kept off the skylights. M plus a lightmap re-bake, Pete (look).
- **M7. The minimap shows 60 m on every map** (about 14% of the Valley or the Cove), and no ways up or landmarks. Widen it on the big maps, add icons for zips and lifts and marks for the lighthouse, mill and Fort, and a height badge. M, Pete (HUD look).
- **M8. Mansion respawns bunch in a few rooms:** the master bedroom gets about 29% (the single best score always wins). Pick at random among the best three. S.
- **M9. Seven of the Valley's 15 spawns are within 24 m of a shop** (the closest 11.6 m), against the Cove's 24 m rule. S.
- **M10. The Valley's shops are 80–117 m apart** (five of six pairs). The Cove moved its shops for the same reason. S, Pete.

## 7. Playability and fun
- **P1. Nobody is told that the minimap shows the open shop once you have 10 stars.** It flashes 2.5 s in every 10, but no tip, banner or message says so. Add it to the words. S.
- **P2. On Easy, bots with guns can't down you, but bots with bats can.** An Easy gun bot does 2–4 damage a second with 2.7–4.6 s between bursts, longer than your 2 s regen wait. An Easy bat bot swings without pause, about 32 damage a second ✓ (`bot_brain.gd:29, 1633, 2084-2099`). Give Easy swings a gap and Easy guns more bite. S.
- **P3. Gun roles.** Rifles match or beat most SMGs even up close: time to down is MP5 0.53 s, M4 0.67, AKM 0.71, Sting 0.79, and at 20 m the rifles don't lose any damage. The SPAS one-shots out to about 9–10 m. The crossbow is the slowest to down. Give each gun a job. M, Pete (his 10 Dec numbers; fix the fire-rate bug in §2 first).
- **P4. In Star Hunt the minimap shows no fighting until someone holds 8 stars.** A short red dot where someone fires (within about 40 m) would let you find a fight or avoid one. S–M, Pete.
- **P5. The last minute plays like any other.** A leader on 5–7 stars can hide out the clock, and the bots never look at it. Flash the leader on the minimap in the last 60 s; bots go after the leader, and a leading bot keeps out of fights. M, Pete for the flash.
- **P6. Being hit drains stamina, so the double jump fails without a word under fire** (`fighter.gd:962`; the stamina bar is off the HUD, Pete). Stop the drain on hits, or show a puff and a breathless sound when the jump fails. S, Pete.
- **P7. Controller aim assist is off out of the box** (only with Easy bots) and only pulls the view. Turn it on for pads and slow the stick over a target. S, Pete.
- **P8. Snowballing in Star Hunt:** a streak heals up to 3× as fast, gets ammo back and scoops 7 stars a kill, and a player on 0 gets nothing. Cap the streak heal, or drop an extra star when the leader goes down. M, Pete.
- **P9. The crate's item picture covers the view under the crosshair for about 1.5 s mid-fight** (300 px at 1080p, `crates/item_reveal.gd`). Make it smaller and lower, or skip it if you were hit in the last 2 s. S, Pete (he asked for the spin, 4 Dec).
- **P10. The king outruns everyone:** 16.8 m/s against the chasers' best of 11.2, and the "slip" rule only fires if the king stands still. ×1.2–1.25 speed. S, Pete.
- **P11. No reduce-flashing option for the stun grenade's white flash.** S, Pete (a new setting).
- **P12. No countdown in the last 10 s** of the timed modes (see S10).

## 8. Sound
- **S1. Gunshots die out by about 45 m, snipers included** ✓ (`fighter.gd:1489`; projectiles 25 m). On maps over 100 m across, a sniper kills you without a sound. Distance only makes a shot quieter, not duller. Give each class its own range (SMGs about 90 m, rifles 120, snipers and rockets 200) and dull far shots outdoors. S.
- **S2. You hear from the camera, 4.2 m behind your character** ✓ (there's no AudioListener3D). Someone 2 m behind you sounds in front, and wall muffling is judged from the camera's side of a wall. Put a listener at your character's head. S–M (check with headphones).
- **S3. One gong for 14 events,** captioned just "Gong": a minute left, overtime, someone at 8 stars, the shop moving, the win, and more. Use one, two or three strikes, different pitches and named captions; or new short stings (Pete).
- **S4. In Sniper Splat!, paint lands without a sound** ✓ (`paint/paint.gd` has none), on walls, bodies and goggles. A splat sound (Pete); `splash.mp3` pitched up could stand in.
- **S5. Near misses and rockets in flight are silent.** `nearmiss.mp3` is in the game and never played ✓. S; a rocket whoosh S–M.
- **S6. Dropped stars make no sound.** Play a falling run of the star ding where they land, with a caption. S.
- **S7. The match's end plays three sounds and starts the music in one frame,** and the music stops with a hard cut at Play and at reset. Play the sting first, start the music at the podium, fade out over 0.5–1 s. S.
- **S8. Nothing limits how many sounds play at once:** big fights can reach 60–100. Cap each sound at about 6 nearby, dropping the farthest; key cues always play. M.
- **S9. The endgame heartbeat is on the Music bus.** Turning music off loses a warning, and gunfire ducks it. Give it its own bus. S, Pete (§2 calls it the match's only music).
- **S10. A countdown in the last 10 s** (`count_beat`, rising in the last 3). S.
- **S11. The star's hum is three low pure tones,** hard to place by ear. Add a quiet high sparkle. S, Pete.
- **S12. About two-thirds of the effects are synthesised** (101 of 149), including all footsteps, the SMG shots, gulls, the dragon and the water. Recorded libraries for feet, creatures, water and SMGs. L, Pete (new files).
- **Smaller (S each):** one impact sound for all six surfaces, played 35% of the time; spent shells are silent; no beep while a mine arms; shots on people who can't be hurt make no sound at all; the loading screen is silent; about 15 sound files are loaded and never played.

## 9. Setup, speed and code
- **T1. 221 of the 334 pictures used in 3D ship uncompressed ✓:** props 143, level 31, characters 30, weapon skins 9, paint 7. The guns' and `mansion.glb`'s own pictures are embedded uncompressed too. The editor turns them compressed when it sees them in 3D, but sessions are told to put those `.import` changes back (CLAUDE.md), so the build ships them uncompressed. About 950 MB of video memory if all were loaded (the dragon alone about 63 MB). Compressed would be roughly 4–8× smaller, and the graphics card is what holds the frame rate now. Commit the compressed settings (normal maps as normal maps), set the gun and Mansion models to extract or compress their pictures, warn in `windows.ps1` on any left uncompressed, and change CLAUDE.md's line. S–M, Pete for the CLAUDE.md wording, plus before/after stills of faces and guns.
- **T2. About 128 MB of the 396 MB .pck (32%) is props that nothing places:** the bar counters, kitchen islands, fridges, the master bed and others, plus unused "alt" picks. The Cove's start screen reads the whole props folder ahead. Move them to `props/_unplaced/` and leave that folder out of the build (deleting them is Pete's). S.
- **T3. The checks can't fail on their own.** There are 433 readings to read by eye, only 9 PASS/FAIL lines, and the exit code is always 0. The before-commit set covers one map and one mode, while the Cove and Hide & Seek are among the most-changed files. Add a pass/fail helper with a count and exit code, a runner script, and a 3 maps × 4 modes smoke run (60 s bot matches). M.
- **T4. The checks share Pete's real settings file** (the 17 Dec menu check wrote "glitch" into it). Use a separate settings file whenever the checks run. S.
- **T5. `main.gd` is 86% checks:** 356 of 415 KB, shipped to every player, and where sessions collide (95 of the 191 commits since 10 Dec touched it). Move the checks into their own files that only load when testing, and leave them out of the build. M a stage.
- **T6. DESIGN.md is 783 KB (about 200k tokens),** too big to read whole, and 142 of the last 150 commits edit it near the same line. Move Decision log entries older than a week into monthly files, keep DESIGN.md as the spec plus recent decisions. M, Pete (it changes CLAUDE.md's rules).
- **T7. A tester's report can't be tied to a build.** The game shows no version, doesn't log the graphics card or renderer, and has no way to find its log. Show the version small on the start and pause screens, log the card and renderer, add "Open log folder" in Settings. S, Pete (where the version shows).
- **T8. Every launch opens at 1600×900, then jumps to borderless:** `project.godot` has no window mode. That is a resize under the experimental drawing thread. Set the mode in `project.godot`. S.
- **T9. 60 physics steps a second is blocked by two small things:** the fire-rate leftover (§2) and gravity applied a whole step at a time (`fighter.gd:2069`). With both fixed, 60 steps could be offered on Low for slower PCs (measured 9 Dec: Mansion 146 → 164 fps, Valley 90 → 125). S + M, Pete (feel).
- **T10. Unplugging a controller doesn't pause the match.** S.
- **T11. Impacts, hit spray and spent shells make new particle nodes for every bullet,** unlike the pooled tracers and flashes in `fx.gd`. That could be part of the draw calls doubling over a match (not measured). Pool them in `fx.gd`. M.
- **T12. Mode rules are spread through the shared files:** 439 mode references in 24 files outside `game/modes/`. Hooks per mode, starting with the HUD. L, Pete (only pays if more modes come).

## Pete's answers (18 Dec), to the list of his calls
Asked one by one with a recommendation; "yes" means the recommendation. Approved, each to be built, played and logged in DESIGN.md as it's done:
- **§3:** above.
- **Play (all "yes"):** P3 gun roles (SMGs best up close, the SPAS's one-shot down to about 6–7 m, a stronger crossbow); P4 a short red dot on the minimap where someone fires within 40 m, Star Hunt; P5 the leader flashes on the minimap every 10 s in the last minute, and bots go after the leader; P6 hits stop draining stamina; P7 aim assist on by default for pads, the stick slowing over a target; P8 the streak heal capped at +50% (the recommendation, over the leader's extra star); P9 the crate's picture smaller and lower, skipped if you were hit in the last 2 s; P10 the king at 1.25x, not 1.5x; P11 a setting that softens the stun's white flash.
- **Maps ("yes to all"):** M4 King of the Hill's Hill picked by area on the Mansion, so the ground floor and upstairs get some; M6 cover on the Mansion's roof (water tanks, AC units, a small shed, off the skylights; a lighting re-bake; preview first); M7 the minimap wider on the Valley and the Cove, icons for zips and lifts, marks for the lighthouse, mill and Fort; M10 when the Valley's shop moves it picks one of the nearer two.
- **Look ("all yes"):** G1 the glow's threshold up and the rim softer on pale clothes (preview first); G3 a short flash on a body when it's hit, with the spray's minimum size on screen; G6 no real-time bounce light on Medium on the Valley and the Cove; G7 a sparkle that sweeps across the star now and then (over dulling the brass); G8 a fading scorch mark and a short dust puff after a blast, the puff in the open only; G9 the Valley's grass tufts, thinly, on the Mansion's lawns (preview first).
- **Characters ("all yes"):** C8 a Mixamo throw clip for stuns and the bat throw (a shortlist for Pete); C10 the body sinks away with a puff of sparkles at respawn (preview); C11 backing away with the bat keeps facing the aim; C12 tread-water and swim clips for the Cove (a shortlist); C13 each character's own pose at character select and own celebration.
- **Sound ("yes"):** S3 the gong's events told apart by strikes, pitch and named captions, from the same file; S4 a paint splat in Sniper Splat!, the splash pitched up for now; S9 the heartbeat on its own bus; S11 a quiet high sparkle in the star's hum. S12 (recorded sounds): parked (Pete, asked again: "Park it").
- **Setup ("all yes", the three against my advice asked again):** T1 commit the editor's compressed textures (CLAUDE.md's line changes); T6 Decision log entries older than a week into monthly files (CLAUDE.md's rules change); T7 the version on the start and pause screens and "Open log folder". T2: keep the unused props (Pete: "Keep them"); leaving them out of the build is step 2's. T9 (60 steps on Low): later. T12 (mode hooks): not now.

## Suggested order
1. **Quick fixes, no call needed** (one commit each, each played before pushing): B1–B13, P1, P2, M3, M5, M8, M9, S1, S5 (near miss), S6, S7, S10, C1, C2, C6, C9, G2, G5, T4, T8, T10. **Done 18 Dec**, with B14 and B15. Two went a little differently: B5 keeps the shader's half-pixel floor (the line it promised) rather than a whole pixel, which would have doubled the line from 9 m out; S5's rocket whoosh is left for later. Played in my own editor on the branch: the fire rate (15 AKM shots in 2 s), the kick, a cheer with a gun, the faces (stun, low health, a gun on you), a near miss, dropped stars, the last 10 s, the end's order and the music, Play's fade, an unplugged pad, the gold indoors, the Valley's and the Cove's start, Low on both, the Valley's hiding places. Not played: the D-pad zoom (no pad), the sound levels by ear, B12's keys after a map switch, the run's feet and the air flinch up close.
2. **Bigger, no call needed:** T1 (the textures, the biggest speed and memory win), T2, C3, C4, C5, S2, S8, M2, T3, T5, T11.
3. **Pete's calls:** §2, §3, P3–P11, M4, M6, M7, M10, G1 (preview), G3's body flash, G6–G9, C8, C10–C13, S3, S4, S9, S11, S12, T6, T7, T9, T12. **Approved 18 Dec** (above); §3, P3–P11, M4, M7, M10, G3, G6–G8, C10, C11, C13, S3, S4, S9, S11, T6, T7 done 18 Dec; G1, G9 and M6 previewed, C8 and C12 shortlisted.

## What the review did not do
- Nothing was played by hand.
- Nothing was measured on another PC.
- Medium and Low weren't photographed.
- Sniper Splat!'s sightlines were judged from the code only.
- The bots' Hide & Seek and the Cove's tide weren't watched.
