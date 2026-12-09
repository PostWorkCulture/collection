# Collection: plan to AAA

**Status:** approved by Pete on 25 Nov 2026, after he signed off all six phases of `plan.md`. Phase 0 done. Phase 1 (characters): all ten characters rigged and animated and pushed (`e843186`, 27 Nov) without the reviewer's AAA sign-off; more animation work on hold since 28 Nov (Pete, see DESIGN.md Decision log), except the shoulder tears (fixed at Pete's request on 29 Nov and pushed in `322f341`; Wednesday's own shoulders done the same day and waiting for him) and the bat in third person (Pete, 29 Nov; redone 30 Nov and waiting for him). Phase 3 (materials and light) built and waiting for Pete (28 Nov): materials and light first part, then baked lighting; light shafts and wear dropped and trees and hedges moved to phase 4 (Pete, 28 Nov). Phase 4 (props and set dressing): first part built and waiting for Pete (28 Nov): all 51 shortlisted Tripo models bought, the vertical slice's blockiest furniture, the lawn hedges and the urn topiary replaced, trees beyond the boundary; pushed 28 Nov, its frame-rate cost fixed 29 Nov. Phase 5 (sound) being done in another session (29 Nov). Phase 6 (front end) started 29 Nov: the menus (full screen, new typeface) and a loading screen pushed (`2661e36`, 30 Nov); character select with the 3D line-up pushed (`928190b`, 30 Nov); the win podium pushed (`71348b2`, 30 Nov); the kill-cam and "who got you" card pushed (`e058006`, 30 Nov); the results screen built and pushed 30 Nov (auto publish from then on, Pete); the HUD polished (`8cafd6d`, 30 Nov); the first-run tutorial (`8a8c1a7`, 30 Nov); the settings extras on 1 Dec: graphics presets (`47ee117`), colour-blind markers (`ee84270`), subtitles (`f5bd889`) and the controller pass (`3c8f7b4`). Phase 6 is built and waiting for Pete's look and play. Phase 7 (bots) started 1 Dec: personalities and calmer movement. From 1 Dec phases no longer wait for Pete's play-through (Pete). Phase 2 (weapons and combat feel) started 1 Dec: recoil, sway, hit feedback, impacts and bullet holes built; 1v1's gun models in (1 Dec); ADS by kind of gun, the shotgun and the rocket launcher, the crossbow and launcher firing on letting go (2 Dec); a mini reflex sight on the SMGs and ultra-fast aiming on every gun (3 Dec). Phase 8 (performance) started 1 Dec for both maps: walls hide what's behind them and lighter sun shadows, every spot over 120 fps without bots; then (1 Dec) broken glass no longer keeps the physics busy all match, effects and sounds are made at load, cheaper shadow updates; (8 Dec) the short hitches in a bot match found and fixed, and the hour-long test passed (21 matches, no crash or leak); the Windows build made (9 Dec: `tools/export/windows.ps1`, shaders baked at export); where to publish it, an icon and code signing wait on Pete. Then props (drawn in code only, Pete 1 Dec) and sound.

**Goal:** the same game, which is still DESIGN.md (Collection mode, 8 players, The Mansion, 10 stars), made to look, sound and feel like a premium shooter all the way through.

Nothing new gets built until Pete approves it. The new features below were approved on 25 Nov.

## Where we start

- **What's working:** the full game loop, bots at three levels, the web Mansion's look with its moving parts, per-room lights, 3D sound and the menus. It runs at 120–165 fps on High on the RTX 5060 laptop.
- **What looks least premium:**
  1. **Characters.** Everyone is a grey capsule with a band and gloves in their character's colour: no faces, no models, no animation.
  2. **Materials.** The Mansion uses the web game's flat canvas textures, with no surface detail and no real wood, marble or carpet.
  3. **Weapons and hits.** Guns are block models, and recoil, ADS, impacts and hit feedback are basic.
  4. **Front end.** The menus are functional rather than showpieces, and there is no win moment with the characters.

## Decisions (Pete, 25 Nov)

1. **Platform: Windows PC.** The frame-rate budget is set for PC; web and Android may come later as cut-down builds.
2. **Character models: start from the 1v1 Tripo models Pete has just made.** In phase 1, one character (Wednesday) is tried first: its six parts are joined into one body and rigged, then shown to Pete in third person, first person and close up. New higher-detail versions are only made for any character that doesn't hold up close.
3. **New features: yes to all.** Character select with a 3D line-up, the win podium, the kill-cam or "who got you" card, an announcer voice and a first-run tutorial are approved and listed in DESIGN.md.
4. **Asset spend: yes, where needed.** That means Tripo or Meshy credits for characters and props, and ElevenLabs for sound and voice.

## Rules for every phase

- **The design stays as it is.** DESIGN.md rules and the values marked (Pete) hold.
- **Studio rules apply:**
  - Hits show as a red spray and mist.
  - No confetti or coloured particles.
  - White ladders.
  - A fun, cartoony look made to a premium standard (not photoreal) that stays minimal and clean (Pete, 4 Dec; was "realistic").
- **The Mansion flow rules from 24 Nov apply:** wide doorways, furniture against the walls, and nothing covering a window.
- **Every phase ends with Pete playing it.** He gets preview images first, then a build on the PC. ~~Nothing moves on until he's happy.~~ From 1 Dec the next phase starts without waiting for him (Pete); his notes come back as fixes.
- **The checks must pass, and frame rate is part of the gate.** The headless checks and the 8-bot match have to pass. The frame-rate budget must hold on High at 1080p:
  - at least 120 fps on the RTX 5060 laptop
  - at least 60 fps on Medium for a mid-range card (GTX 1660 / RTX 3050 class)

## Phases

| # | Phase | What gets built | Gate: what Pete plays and checks | Needs |
|---|---|---|---|---|
| 0 | Groundwork | See below | The game opens instantly in the editor and in a build; the frame-rate readout is on in F3 | — |
| 1 | Characters | See below | Watch an 8-bot match in third person and play in first person: every character reads as themselves, moves naturally, falls and dies convincingly | Tripo credits if a character needs remaking |
| 2 | Weapons and combat feel | See below | A firing range plus a match: every gun feels distinct, ADS feels right, every hit is unmistakable | Pete's ADS notes |
| 3 | The Mansion: materials and light | See below | Walk all 30 rooms and the grounds against the reference shots: it reads as a real house in afternoon light | — |
| 4 | Props and set dressing | See below | Walk every room: each has its own character, and the flow is unchanged | Tripo or Meshy credits |
| 5 | Sound and music | See below | Play a match with headphones: you can place every shot and footstep; the music lifts and drops with the match | ElevenLabs credits |
| 6 | Front end and moments | See below | From launch to rematch, every screen feels finished | — |
| 7 | Bots 2.0 | See below | Play Easy, Normal and Hard: bots feel human, varied and fair | — |
| 8 | Performance, polish, ship | See below | A clean hour of play on the chosen platform; the build is ready to share | How to publish the PC build |

### 0 · Groundwork

- Import the Mansion into the editor once, so it stops loading from the raw file at start-up.
- Set a frame-rate budget and record it in DESIGN.md.
- Take reference shots: 30 rooms plus the lawn, from fixed spots, used to compare before and after every phase.
- Name a "vertical slice" of five rooms (hall, kitchen, bar, gym, master bedroom) to take each art change to final first.

### 1 · Characters

- **Models:** the 10 cast characters from 1v1, each joined into one body and rigged to one shared humanoid skeleton (Wednesday first, as the test); any that don't hold up close are remade at higher detail.
- **Animations:**
  - an 8-way walk and run blend
  - sprint, crouch, jump, fall and land
  - ladder, lift and pole
  - fists and bat swings
  - aiming up and down
  - hit reactions, the downed crawl, and death into a ragdoll
  - a win pose
- **Detail:**
  - feet that plant on stairs
  - heads that look where they're aiming
  - lower detail at a distance
- **First person:** arms and hands match the character you're playing.
- **Pipeline:** the humanoid template and the Mixamo animation skill, with a picture shortlist for Pete before anything is imported.

### 2 · Weapons and combat feel

- **Gun models:** the SMG family, Dual Pistols and the bat, in the 1v1 MP5 style (detailed real-gun shapes, vivid colours).
- **Per-gun handling:**
  - recoil patterns
  - ADS refined to Pete's notes
  - sway and the movement-to-aim blend
- **Effects:**
  - muzzle flash light, shell ejection and tracers
  - impacts per surface (wood, plaster, marble, metal, glass, fabric), with marks that fade
- **Feedback:**
  - hit markers and a cue showing which way damage came from
  - a light camera kick
  - the red spray and mist kept to the studio rule

### 3 · The Mansion: materials and light

- **Materials:** a PBR material library (oak, marble, tile, carpet, plaster, brick, brushed metal, leather, fabric) with real surface and roughness detail. It's mapped onto the web Mansion's surfaces automatically at import, so the layout and colliders stay as they are.
- **Detail on surfaces:** skirting, trims and wear on the walls.
- **Lighting:**
  - baked lighting inside (with real-time bounce light as the fallback)
  - reflections set up per room
  - window light shafts
- **Water:** a proper surface for the pool and hot tubs.
- **Outside:** grass, real trees and hedges, and a sky with soft clouds.

### 4 · Props and set dressing

- **Signature pieces:** 3–5 per room, made with Tripo or Meshy and picked through the picture shortlist (the triposelect skill), replacing the blockiest web props.
- **Physics:** chairs and small items that get knocked about. Smashable pieces get proper breakage, with debris in their own colours.
- **Flow:** the flow rules are kept: furniture against the walls, windows clear.
- **Outside (moved from phase 3, Pete 28 Nov):** real trees, clipped hedges and topiary, picked from the same shortlist.

### 5 · Sound and music

- **Sound effects:** a new ElevenLabs set:
  - every gun, fists and the bat
  - glass, props and doors
  - footsteps per floor type
  - lifts, pole, portals, pool and tubs
- **Mix:** mixed properly on the existing buses.
- **Music:** dark, bass-led trap beats in layers, for the menu, the match and the final star, rising as someone nears 10. A preview goes to Pete before anything is published.
- **Announcer voice:** optional.

### 6 · Front end and moments

- **Already in the design:**
  - the start, pause and settings menus redesigned (minimal, premium)
  - a loading screen
  - HUD polish
  - the results screen
- **New (approved 25 Nov):**
  - character select with the 3D line-up
  - the win podium
  - the kill-cam or "who got you" card
  - the first-run tutorial
- **Settings:** graphics presets, accessibility options (colour-blind-safe markers, subtitles), and a pass over the controller.

### 7 · Bots 2.0

- **Smarter play:** cover and flanking, using doors and windows, and smarter cash-in runs.
- **Personalities:** each character's look matched to a play style, so bots feel human and varied.
- **Tuning:** difficulty set against the match length Pete wants.

### 8 · Performance, polish, ship

- **Rendering performance:**
  - hiding what you can't see (baked occlusion)
  - shaders prepared at load so nothing stutters mid-match
  - lower-detail versions of models at a distance
- **Stability:** an hour-long soak test with no crashes and no stuck bots.
- **Shipping** (once the platform is decided): saved settings, exports for the chosen platform, and capture for a trailer and screenshots.

## After this plan (parking lot)

- Online multiplayer. Family play by room code, one host plus friends, with bots filling the empty slots. It's a large job of its own and is best started once phase 8 is done.

## Results

### Phase 0 · Groundwork (25 Nov 2026)

- The Mansion is imported by Godot instead of read from the raw file at start-up, so the game is playable in 3.4 s instead of 4.8 s. Generated levels of detail and separate shadow meshes are off: with them on, the house drew 15% slower.
- The frame-rate budget is in DESIGN.md. On High it averages 149 fps across 33 spots. Five spots are under 120 fps: games room 99, cinema 104, lawn front 107, lawn back 116 and kitchen 117.
- F3 now shows fps, average and worst frame time, draw calls, triangles, objects and video memory.
- There are 33 reference shots (every room from a fixed spot, both lawns and the shop) with the performance at each, in `docs/screenshots/aaa_reference/` (`perf_high.csv`). The shot run writes `shots/perf.csv` every time, so any later phase can be compared spot by spot.
- The vertical slice is the hall, kitchen, bar, gym and master bedroom.

### Phase 3 · The Mansion: materials and light, first part (25 Nov 2026)

- **Materials:** the web Mansion's textures are flat greyscale patterns tinted by each material. A pass that runs after every export (`tools/mansion_export/surface_pass.py`) works out a height field for each of the 36 patterns on lit surfaces (matched by pixel hash in `surfaces.json`, so a fresh export still maps) and adds a normal map and a roughness map, giving 200 materials real surface detail: sunk grout and board seams, shiny tile and wood, matte carpet, fabric and plaster, polished marble, brick with sunk mortar. Layout, colliders, colours and UVs are unchanged.
- **Water:** the pool and both hot tubs are clear water you see the tiles through, bent by small moving ripples, bluer where deeper, with sharp reflections; the pool floor has moving light (caustics).
- **Sky:** soft fair-weather clouds and a sun disc; it doesn't move, so the sky light is worked out once.
- **Detail on surfaces:** skirting boards along every inside wall on both floors (235, drawn in one call).
- **Frame rate (High, two runs):** every one of the 33 spots is at 120 fps or above, including the five that were under it (games room 134–147, cinema 145–149, lawn front 122–125, lawn back 124–127, kitchen 120–122). The pool view costs most (155 → 131) because of its water. A clear-coat on the big glossy floors cost the kitchen about 10 fps, so only marble keeps it. Before/after pictures and the numbers: `docs/screenshots/aaa_phase3/`.
- **Still to do in phase 3:** baked lighting inside (a lightmap bake in the editor), window light shafts, trims and wear, real trees and hedges outside (with phase 4's models).
- **Window light shafts, first try (28 Nov, not kept):** indoor haze lit by the sun read as mist, not beams, because the windows and skylights are as wide as the beams; from outside the windows went milky. See DESIGN.md Decision log.
- **Pete, 28 Nov:** light shafts dropped; no wear on the walls (trims done with the skirting); real trees and hedges moved to phase 4. What's left of phase 3 is the baked lighting.

### Phase 3 · The Mansion: materials and light, baked lighting (28 Nov 2026)

- **Baked lighting:** the sky light, the sun's bounce and the steady lamps' bounce are baked into a lightmap of the house (1,594 meshes, 18.6 MB) on every quality setting; the sun's and lamps' direct light stays real-time, and the moving lights stay out of the bake. Characters and moving parts are lit by the bake's probes. The real-time bounce light (SDFGI) is off when the bake is in.
- **How to re-bake:** `tools/lightmap/bake.ps1` (about a minute, editor closed). Needed whenever the Mansion's layout or furniture changes.
- **Frame rate (High, same conditions):** hall 105 → 131, library 113 → 127, study 116 → 161, gallery 132 → 166; master bedroom, ballroom and lawns about the same. All headless checks pass.
- **Pictures:** `docs/screenshots/aaa_phase3_bake/` (before on the left).
- **Phase 3 is then complete** apart from Pete's walk-through: light shafts and wear dropped, trees and hedges moved to phase 4 (Pete, 28 Nov).

### Phase 4 · Props and set dressing, first part (28 Nov 2026)

- **Bought:** all 51 models on the shortlist (Pete: "take all of them"), 260 Tripo credits. Raw exports stay on the PC (`art_source/tripo/`, gitignored, listed in `tools/tripo/sources.json`); the game's copies are baked by `tools/tripo/bake_all.ps1` (Blender) into `collection/props/`.
- **In the game** (`level/mansion_props.gd`): the slice rooms' clock, sculptures, palms, island, fridge, cooker, stools, back bar, wine rack, sofas, tables, pendants, treadmills, bench, weights rack, punching bags, bed, bedside tables, chest of drawers and armchairs; the ten lawn hedges; topiary in the five lawn urns; oaks and cypresses beyond the boundary hedge. Colliders, hit points, smashing, growing back and loose things are unchanged (each model sits in the old piece's look node). The second choice for each spot is listed beside it.
- **Not placed:** the two console tables (no spot for them in the hall) and the second choices.
- **Lighting** re-baked for the new furniture. All headless checks pass.
- **Frame rate:** fixed 29 Nov. The cost was Godot updating every probe-lit mesh each frame, surface by surface; the multi-colour pieces (stools, pendants, armchairs) now take the sky's ambient light instead. With and without the props the seven reference spots now match within ±4 fps (High, three alternating runs; DESIGN.md Decision log).
- **Pictures:** `docs/screenshots/aaa_phase4/` (before on the left; `c_*` close-ups of each spot, `01`–`07` the reference spots, plus both lawns looking out).
- **Next in phase 4:** Pete's walk-through and picks, then the rest of the house's rooms and the physics and breakage items.

### Phase 6 · Front end and moments, first part (29 Nov 2026)

- **Pete's calls:** full screen with no card, a premium bundled typeface (Barlow Condensed and Inter, both OFL), menus and the loading screen first.
- **Menus:** the start, pause, settings and controls screens redrawn full screen with the same options: big condensed items down the left that light up with a gold bar, dark glass panels on the right, key hints along the bottom (controller buttons when one is plugged in), a short fade and slide between screens.
- **Behind them:** the start screen has a slow camera through seven spots (front lawn, grand hall, pool, ballroom, bar, conservatory, back lawn); pause blurs the match; settings and controls blur and darken it more.
- **Loading screen:** from launch, black, the title and loading lines, a gold line that fills as the game is built, then a fade into the menu. (2 Dec, Pete: now the rules as four comic panels, and ten stars that fill in place of the gold line; held 7 s or until a key. See DESIGN.md §8.)
- **Pictures:** `docs/screenshots/aaa_phase6/` (the old menus are in `docs/screenshots/phase5/`).
- **Next in phase 6:** Pete's look at the menus, then character select with the 3D line-up.

### Phase 6 · Character select (30 Nov 2026)

- **Pete:** approved the menus (pushed in `2661e36`) and said to start character select.
- **Flow:** PLAY on the start screen opens character select; PLAY there starts the match, BACK or Esc returns.
- **The line-up:** all ten characters in a row in a dark studio of their own (`ui/line_up.gd`), with a glossy floor and a warm glow on the wall behind the chosen one. The chosen one steps forward into the light and plays a celebration, then a pose, and the camera glides along the row to them.
- **Choosing:** left and right, A and D, the D-pad, the arrows, the ten bars or the mouse wheel.
- **Your pick:** remembered and left out of the bots; a bot that had that character takes over who you were.
- **Pictures:** `docs/screenshots/aaa_phase6/13_select_*` to `17_select_*`.
- **Next in phase 6:** Pete's look at character select, then the win podium.

### Phase 6 · Win podium (30 Nov 2026)

- **Pete:** approved character select (pushed in `928190b`) and said to start the podium.
- **The sequence:** the winner's moment where they cashed in, then after 2.2 s a dip to black and the podium in the studio from character select: the winner on the tall middle step celebrating, then dancing; 2nd and 3rd posing either side.
- **Beside it:** "Victory" or "X wins", "Cashed in 10 stars", the standings, PLAY AGAIN and MENU, in the menus' style.
- **Code:** the studio is shared (`ui/studio.gd`) by the line-up and the podium (`ui/podium.gd`); the overlay is `ui/win_screen.gd`.
- **Pictures:** `docs/screenshots/aaa_phase6/18_podium_you_win.png`, `19_podium_bot_wins.png`.
- **Next in phase 6:** Pete's look at the podium, then the kill-cam or "who got you" card.

### Phase 6 · Kill-cam and "who got you" (30 Nov 2026)

- **Pete:** approved the podium (pushed in `71348b2`) and said to start the kill card.
- **Both in one:** when you're eliminated, the camera stays on your body for under a second, then swings round and zooms in on whoever got you until you respawn. They show through walls in white while it does.
- **The card**, low in the middle in the menus' style: "Eliminated by", their name, what they got you with, their stars and health, and a gold line filling to the respawn.
- **Code:** `ui/death_card.gd`.
- **Pictures:** `docs/screenshots/aaa_phase6/20_who_got_you.png`, `21_who_got_you_through_glass.png`.
- **Next in phase 6:** Pete's look at it, then the results screen.

### Phase 6 · Results (30 Nov 2026)

- **Pete:** approved the kill card (on GitHub in `e058006`), said to start the results, and moved to auto publish (push once the checks pass).
- **The screen:** RESULTS on the podium opens it over the blurred podium:
  - a line on the match (time, who cashed in, bots, how often the shop moved)
  - four awards (most stars found, eliminations, damage, headshots)
  - everyone's stars at the end, found, lost, eliminations, downs, deaths, damage and headshots
  - BACK returns to the podium.
- **Code:** the numbers come from `game/match_stats.gd`, which only listens to the fighters, so the game's code is unchanged; the screen is in `ui/win_screen.gd`.
- **Pictures:** `docs/screenshots/aaa_phase6/22_results.png`, `23_podium_with_results_item.png`.
- **Next in phase 6:** HUD polish.

### Phase 6 · HUD polish (30 Nov 2026)

- **The look:** the HUD now matches the menus. The cards are dark glass, the numbers are in Barlow Condensed and the words in Inter, with small spaced capitals for labels and thinner bars. What it shows and where is unchanged, apart from the big centre messages, which moved under the star counter.
- **Pictures:** `docs/screenshots/aaa_phase6/24_hud_ten_stars.png` to `27_hud_cashing_in.png`.
- **1 Dec, redone:** Pete found it "a bit boring" and picked "Broadcast" (slanted plates, the star count on gold with pips, a banner when your stars change) with "Collectible" health and ammo (rounded pills, your face, a green bar, a tick per bullet) from three mock-ups. Pictures: `40_hud_lawn.png` to `42_hud_hurt.png`.
- **Next in phase 6:** the first-run tutorial.

### Phase 6 · First-run tutorial (30 Nov 2026)

- **Pete:** said to start the tutorial (HUD polish on GitHub in `8cafd6d`).
- **How it works:** tips through your first match rather than a separate practice level: four steps in order (Move, Your bat, Find the stars, Cash in), each going once you've done it, and a tip for each thing that happens the first time (a gun, a mine, a stun grenade, going down, coming back after dying, someone marked, you marked, ten stars). It turns itself off afterwards; Settings → Gameplay → Tutorial tips brings it back.
- **Code:** `ui/tutorial.gd`; the checks' `"tutorial": true` walks it.
- **Pictures:** `docs/screenshots/aaa_phase6/28_tutorial_move.png` to `33_tutorial_marked.png`.
- **Next in phase 6:** the settings extras (graphics presets, colour-blind-safe markers, subtitles, a controller pass).

### Phase 6 · Settings extras: graphics presets (1 Dec 2026)

- **Pete:** said to start the settings extras (tutorial on GitHub in `8a8c1a7`).
- **Presets:** Settings → Graphics opens with Low, Medium, High and Ultra, and each thing they set is its own row (anti-aliasing, shadows, ambient occlusion, indirect light, reflections, light shafts, glow); changing one reads Custom. High is the default and the same as before.
- **Pictures:** `docs/screenshots/aaa_phase6/34_settings_graphics_presets.png`.
- **Next:** colour-blind-safe markers, then subtitles and the controller pass.

### Phase 6 · Settings extras: colour-blind markers (1 Dec 2026)

- **The option:** Settings → Display → Colour-blind markers: Off, Red-green or Blue-yellow. It changes every colour that means something: you and the others, marked players through walls, the crosshair on target, headshots, low health and ammo.
- **Pictures:** `docs/screenshots/aaa_phase6/35_colours_off.png`, `36_colours_red_green.png`, `37_colours_blue_yellow.png`.
- **Next:** subtitles, then the controller pass.

### Phase 6 · Settings extras: subtitles (1 Dec 2026)

- **What they are:** with no speech in the game, Settings → Sound → Subtitles names the sounds you'd otherwise only hear (gunfire, a star humming, glass, mines, the gong and more) and which way they are. Off by default.
- **Pictures:** `docs/screenshots/aaa_phase6/38_subtitles.png`.
- **Next:** the controller pass.

### Phase 6 · Settings extras: controller pass (1 Dec 2026)

- **Sticks:** smaller deadzones, and a curve on the look stick for fine aim with a faster turn when it's held right over.
- **Vibration:** on by default (Settings → Mouse & controller → Vibration): shots, hits you land, hits you take, going down, dying, stuns.
- **Controls line:** the controller's buttons when one is plugged in; your keys as you've bound them otherwise.
- **Not felt on a real pad yet** (none on this PC).
- **Phase 6 is then built:** everything on its list is in, waiting for Pete's look and play.

### Phase 7 · Bots 2.0, first part (1 Dec 2026)

- **Pete's calls:** a Normal match 4–6 minutes; calmer movement; Claude picks the personalities.
- **Personalities:** each character plays one style with its own leanings (DESIGN.md §7).
- **Calmer:** far fewer hops and slower side-steps, with a dodge hop just after being hit.
- **Cover, flanking, doors and windows** (second commit): hurt bots fall back out of sight and heal; flankers and hunters circle; bats curve in at guns; lurkers wait beside doorways; bots go out through the windows when it's quicker (DESIGN.md §7).
- **Cash-in runs** (third commit): with 10 stars a bot clears the shop of anyone close before standing still, heals in cover first if badly hurt, and marked bots back off sooner.
- **Tuning (fourth commit):** 26 measured matches; the bot-side levers leave a Normal match at about 3–3½ minutes, because a dying bot's whole pile goes to its killer. Kept: bots notice items only in front of them, and pick their fights. The rule-level options are for Pete (DESIGN.md Known issues).
- **Dying drops half** (Pete's pick, 1 Dec): tried and taken out; at the bots' kill pace (a kill every 3 s) it stalls matches (DESIGN.md Known issues).
- **Kill pace cut** (Pete, 1 Dec): a kill every 6–8 s instead of 3. Dying drops half retried on top: it still stalls (DESIGN.md Known issues), so it's out. Normal matches run about 2–4 minutes.
- **Dropped stars last 10 s** (Pete's pick): in; Normal matches still about 2–4 minutes. Then 5 s (Pete, 1 Dec).
- **Difficulty scaled** (Pete, 1 Dec): Easy bots rarely take cover, don't flank or wait by doors, and dodge less; Hard bots wait by doors more, dodge more and shoot further while busy (DESIGN.md §7). Easy runs about 1.4 × a Normal match and Hard about 0.8 ×.
- **Shop fights** (Pete, 1 Dec): when someone has 10 stars, bots go after them (by level), following them to the shop or waiting there, and all go in once the carrier is close to it (DESIGN.md §7). Normal matches about 3½ minutes.
- **Next:** Pete's play-through of Easy, Normal and Hard; the Normal length is still short of 4–6 minutes.

### Phase 2 · Weapons and combat feel, first part (1 Dec 2026)

- **Built:** per-gun recoil (climb, drift, camera kick, settle back), sway and bob, hit flinch, a damage-direction marker, muzzle flash along the barrel, shells, impacts by surface, bullet holes that fade.
- **Checks:** standard checks pass; the MP5 still lands 20 of 20 on the dummy. Firing first person: 119–166 fps in the preview spots.
- **Previews:** `docs/screenshots/aaa_phase2/` (MP5 and dual pistols mid-burst, UMP holes on a wall, the damage marker).
- **Built later:** 1v1's gun models (1 Dec); ADS by kind of gun, 1v1's SPAS-12 and Rocket Launcher, the crossbow and launcher fire on letting go (Pete's notes, 2 Dec; DESIGN.md §4).
- **Next:** Pete's feel of the ADS and the new guns.

### Phase 8 · Performance, first part (1 Dec 2026)

- **Both maps measured:** 33 Mansion spots, 11 new Valley spots. The Valley was already at 161–166 fps; 15 Mansion spots were under 120.
- **Built:** walls and floors hide what's behind them (occlusion culling from the layout); two sun-shadow cascades up to High and a 45 m sun-shadow reach inside the house; furniture far away or on the other floor casts no sun shadow while you're inside.
- **Result (High, no bots):** every Mansion spot 122–166 fps, draw calls down 40–70%; the Valley 165–166 everywhere. Pictures compared spot by spot: nothing missing.
- **Next:** the bots' cost (70–85 fps with all 7 in), the first-sight hitches, then the hour-long test.
- **Pictures and numbers:** `docs/screenshots/aaa_phase8/`.

### Phase 8 · Performance, second part: a match with bots (1 Dec 2026)

- **Found:** in a 60 s bot match the physics bodies still moving grew from 8 to 150–165, and the frame rate fell from the 60s–80s to 23–39 fps by the minute mark. Almost all were glass shards: the tiny pieces never went to sleep on their own.
- **Built:** shards and prop chunks are held still 2.5 s after they land. Every effect (blood, impacts by surface, muzzle flash, tracer, shell, glass, bullet hole) and every sound file is made under the loading screen. The indoor shadow update reads no node properties now (it took 3.5 ms each time).
- **Result:** moving bodies stay at 8–18 between breaks (up to about 90 just after a window goes); 61–87 fps across the minute, 81 at the end (was 23–39). Loading takes 0.6–2.7 s longer.
- **Still there:** one to four 60–450 ms hitches per 15 s with bots in. Scripts, physics and rendering show no matching cost, they don't line up with glass breaking or deaths, and another Godot process was running on the PC during the test. The bot match log now prints the worst frame, hitches over 50 ms and moving bodies every 15 s, for the hour-long test.
- **Checks:** standard checks pass. The MP5 line ("20 hits, target hp 100") reads the same without this change.

### Phase 8 · Performance, third part: the hitches (8 Dec 2026)

- **Found** (a probe in the bot match, `"hitch_probe": true`): the see-through (X-ray) look built anew at each kill or marking; gun models loaded the first time one came out of a crate; a new viewport for each item picture; a blast's flashes and smoke made new each time; each fighter's own copy of the boost streaks' shader; and the warm-up done before the reflection probes went in, so its shaders didn't carry over.
- **Built:** shaders kept for the match (`collection_game.keep_shaders`), every gun, skin and gadget made under the loading screen, one item picture and a few blast flashes and smokes kept and used again, one shared boost material, the warm-up moved to the end of loading.
- **Result (90 s Mansion bot match, windowed):** one frame over 40 ms (54 ms), was 15–20 of up to 438 ms. Loading about the same (10.9 s).
- **Hour-long test (8 Dec):** `"hour_secs": 3600` plays bot matches back to back through Play again. 21 matches in 60 min, no crash, no script error; memory level at 425–448 MB after the first five matches, orphan nodes 0; 5 frames over 40 ms in the hour (worst 59 ms); fps 75 on average. Open: short stuck reports in 7 matches (DESIGN.md Known issues). The Mansion lightmap, stale since 2 Dec, was re-baked the same day.
- **Next:** the Windows build (needs Pete's OK to download Godot's export templates).

### Phase 8 · Shipping: the Windows build (9 Dec 2026)

- **Built** (Pete: "Ok let's start with Windows"): Godot's 4.7.2 export templates installed, the "Windows Desktop" preset (`collection/export_presets.cfg`) and `tools/export/windows.ps1`, which exports with the shader baker from a copy of the project with the godot-ai plugin off and zips the .exe and .pck (330 MB). See DESIGN.md (Build status, Known issues "The Windows build", Decision log).
- **Result:** the build plays both maps with no error in its log; a first launch from an empty user folder is 27.5–35 s to playable (106 s without the shader baker), later launches 19 s. Played by hand: start screen, character select, a Mansion match, pause, settings, Quit to menu (slow, Known issues) and Quit.
- **Quit to menu** (Pete: "Yes, look into it"): the loading screen's steps no longer run on inside one frame, and each map builds over a few frames; a stale pipeline cache on the PC made the build itself slow (45 s to playable, now 11 s). Back at the start screen in 20.5 s in the build (was about 60 s); one 8.5 s frame is left there with drawing on its own thread. DESIGN.md Decision log, 9 Dec.
- **Next:** where to publish it, an icon and code signing (Pete; DESIGN.md Open questions). Saved settings were already in; capture for a trailer and screenshots can use `tools/movie/record.ps1`.

## How progress is tracked

- **This file:** each phase gets a results section, as `plan.md` did.
- **DESIGN.md:** Build status and the Decision log are updated in the same commit as the code.
- **Previews:** screenshots for each phase go in `docs/screenshots/aaa_<phase>/`.
