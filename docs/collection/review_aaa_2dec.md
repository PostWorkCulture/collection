# AAA review, 2 Dec 2026

**Scope:** the whole game: both maps, combat and movement, bots, rules, HUD, menus, audio, characters, rendering and performance.

**How it was done:**
- Six reviewers each read one area of the code. A seventh looked at 45 fresh screenshots: the 33 Mansion reference spots and 11 Valley spots, plus one roof-zip shot.
- I played a headless 8-bot Normal match on each map.
- I re-checked the key findings by hand; those are marked **✓**. The rest were checked by the reviewer against the code but not re-run.
- Line numbers are from the working tree on 2 Dec. That includes another session's uncommitted shotgun and rocket work.
- Things already in DESIGN.md → Known issues are left out.

**Not measured:** frame rate. Four other Godot processes were running during the shot pass, so every spot read 10–35 fps. For performance, see the code findings below and the 1 Dec phase 8 numbers in Known issues.

## Fix first (the ten that matter most)

**All ten fixed on 3 Dec** (DESIGN.md → Decision log, 3 Dec). Checked with the headless checks (out of bounds, edge wall) and one 8-bot Normal match on each map. Item 9 (judder) can only be judged by eye on a 144 or 165 Hz screen, and item 8 (camera in walls) wasn't filmed.

1. **✓ You can jump out of the Mansion grounds from the roof and never get back.**
   - The invisible walls round the grounds are 10 m tall. The roof is at 11.35 m, and the front parapet is 8.8 m from the wall.
   - A double jump, or one jump with a speed boost, clears the wall.
   - Nothing catches a fighter outside the play area or falling forever: no kill height and no respawn. Their stars are lost with them.
   - Where: `level_builder.gd:649` (`_edge_walls`).
   - Fix: walls 30 m or more tall (the Valley's are 80 m), and respawn anyone outside the grounds or below y −5.
2. **✓ Anyone standing under the open staircases can vanish from view.**
   - The wall-culling block is built from the layout's original boxes, so it still treats every stair step as solid down to the floor.
   - It came in with the 30 Nov stairs change.
   - The same cause leaves skirting boards floating under all three staircases.
   - Where: `level_builder.gd:202` (`_add_occluders`) and `:263` (`_add_skirting`).
   - Fix: build both from the edited boxes, and leave stair steps out of the culling.
3. **✓ Bots fire whole magazines without their burst pauses.**
   - The fighter fires before the bot's logic runs each tick, so the bot never sees the gun ready and never counts a shot. Bursts almost never end.
   - Easy bots therefore empty all 20 rounds with one fixed aim error, and the difficulty's fire rate, burst and pause settings do almost nothing.
   - The kill-pace tuning (Known issues) was done with this behaviour.
   - Where: `bot_brain.gd:919` (`_gun_rhythm`).
   - Fix: count shots by the ammo going down. Then re-check kill pace.
4. **Bots shoot marked players through walls and floors.**
   - Marked players count as "seen" with no line-of-sight check. Gun bots turn to face them, fire through ceilings, and build up reaction time.
   - §7 says marking is for tracking only.
   - Where: `bot_brain.gd:246`, `:719–747`.
   - Fix: keep "known" and "visible" separate.
5. **Bots following a 10-star carrier shoot them on the way.**
   - Tail distance is 12 m, but potshot range is 14–20 m, and firing ignores the tail state. This is against §7 ("fights nobody unless they start it").
   - Where: `bot_brain.gd:366`, `:724`.
6. **✓ The F3 bot view works in normal play.**
   - It's listed on the controls line, and its labels name the open shop's corner, which §6 says must stay hidden.
   - Where: `main.gd:757`.
   - Fix: dev builds or a `--dev` flag only, and take it off the controls line.
7. **✓ Space or A just after a win restarts the match.**
   - For about 2.5 s before the win screen appears, `ui_accept` (which includes Space and A, the jump keys) reloads the match, so the podium and results are skipped. Esc in the same window quits to the menu.
   - Where: `main.gd:744–753`.
8. **The third-person camera can see into the next room.**
   - The over-the-shoulder offset (0.9 m, 1.45 m when aiming) isn't checked against walls. Stand side-on to a thin wall and aim, and the camera ends up on the far side.
   - Where: `fighter.gd:340`, `:1319`.
9. **✓ Movement and the camera only update 120 times a second, with no smoothing between updates.**
   - On a 144 or 165 Hz screen, mouse look and every fighter judder.
   - Fix: turn on physics interpolation (resetting it on teleports and respawns), and turn the view in `_process`.
   - Where: `project.godot`, `fighter.gd:1299–1304`.
10. **✓ The first-person off hand is a plain blue ball.**
    - It's in every first-person frame, next to the detailed bat, and reads as a prototype.
    - Where: `fighter.gd:284–298`.
    - The empty, dark showcase rooms are the next biggest visual gap (see Look).

## Bugs

### Combat and movement
- **✓** A crouched player can never be headshot: the head counts from 1.7 m up, but a crouched body is only 1.45 m tall (`fighter.gd:877`).
- **✓** The wait before your next attack carries over when you change weapon (`select_slot`, `fighter.gd:534`). After your last crossbow bolt you can't swing the bat for 1.8 s; after a rocket, 1.6 s.
- A gun only counts as "kept" at 10 or more rounds (`weapons.gd:10`). Walking over any gun silently replaces a crossbow (10 bolts) once it has been fired; the old one is deleted, not dropped.
- A swap can undo itself: the gun you swapped out is dropped at your feet and given straight back if the new one has fewer than 10 rounds (`pickup.gd:140`).
- You respawn with a new bat skin, but the model isn't rebuilt, so a Gold bat (double damage) can look like the old skin until you change weapon (`fighter.gd:674`).
- Hitting a spawn-shielded player still shows blood, hit markers and damage numbers, and the bat still knocks them back, but they take no damage (`fighter.gd:779`, `:886`).
- The click that captures the mouse still fires on the next tick, and a right-click can lay a mine on that same click (`main.gd:754`).
- Bolts, rockets and stun grenades can go through a wall you stand against: they start at the muzzle with no check back to the eye (`fighter.gd:845`, `gadgets.gd:63`).
- Mines and stuns don't end your spawn shield, and they work while you're stunned (`fighter.gd:710–718`).
- You can shoot while riding a zip with the gun put away (`can_attack`).
- A crossbow bolt that hits someone sticks to their body's root, not a bone: it floats 1.5 m up when they go down, and travels with them to their spawn (`bolts.gd:264`).
- Health regen and "last hurt" use the real-time clock, so pausing and the 3× test speed change them (`fighter.gd:406`).
- The bat's raise and lower speed depends on frame rate (`fighter.gd:1500`).
- The recoil return pulls too far down if you fought the recoil, and leftover climb carries over death (`fighter.gd:1325`).
- The MP5 and Vector are less accurate aimed than from the hip (`weapons.gd:48`, `:50`).
- A downed body turning beside a wall pushes into it; getting up under something low doesn't check for head room (`fighter.gd:699`, `:631`).

### Bots
- Gun bots finish downed players with fewer than 3 stars; §7 says leave them to get up (`bot_brain.gd:278`).
- A bot shot from behind never turns round, because it only sees in a 155° cone in front (`bot_brain.gd:253`).
- Cover is picked by straight-line distance, so the "nearest" spot is often through the wall in the next room (`bot_brain.gd:465`). A carrier reuses an old cover spot, and leaves cover at 40 HP rather than after healing (`:343`).
- Window glass blocks bots' sight (they can't see stars or players through windows) but counts as cover (`bot_brain.gd:212`).
- The navigation is built for 1.6 m tall bodies, but fighters are 2.25 m, so paths go under overhangs that bots can't fit under (`collection_game.gd:466`).
- Bots' time windows use the real-time clock, so the 3× test runs stretch them. The match-length figures in Known issues were measured that way (`bot_brain.gd:204`).
- Some bat fight moves steer straight at the target and ignore the path, so a bat bot circles under a gunner on the atrium walkway forever (`bot_brain.gd:893`).
- An item a bot can see but can't reach is given up, then picked straight back up in the same think (`bot_brain.gd:301`).
- On the Valley, two rock tops are below the "roof" height of 10 m (`bot_brain.gd:398`).
- Strafing has no wall or ledge check. Bots walk off the roof edge, and the stuck logic takes over mid-gunfight (`bot_brain.gd:876`, `:934`).
- The shop-fight decision gets re-rolled when two carriers swap places as nearest (`:573`). A guard can stand on the cash pad (`:595`). Bots fire out to 32 m at whoever last hit them, with no time limit (`:724`).

### Rules, HUD, menus and audio
- **✓** The star hum ignores the Effects volume: it has no bus, so it plays on Master (`star.gd:30`).
- The face on the health bar shows your last character, not the one you just picked (`hud.gd:660`).
- The "Eliminated by" card stays over the win podium if you're dead when someone wins (`main.gd:283`, `death_card.gd`).
- Rebinding a key can't be cancelled with a controller, and a rebind still waiting carries into the match: the first key or click you press gets bound (`menu.gd:1187`, `:1286`).
- The HUD and menus don't scale with resolution (no stretch mode). Text is tiny at 4K, and at 1280×720 or 1366×768 the win and results screens run off the bottom.
- The settings list doesn't scroll to the option with controller focus (`menu.gd:949`, `follow_focus`).
- Indoor gunfire echo follows the Effects volume, not Weapons (`sfx.gd:32`).
- The results always count one shop move too many (`match_stats.gd:19`).
- The loading screen always says "The Mansion" (`loading_screen.gd:44`).
- "Reset all settings" sets the map back to the Mansion while the Valley stays loaded, and doesn't update the colour-blind marker colour (`settings.gd:140`).
- In-match prompts show keyboard keys when a controller is in use, but §4 says the swap prompt shows X (`hud.gd:1023`).
- Dying to your own mine reads "bled out", and damage to yourself counts towards "Hardest hitter" (`collection_game.gd:749`).
- The kill card names whatever the killer is holding when you die, not what killed you (`death_card.gd:139`).
- Stars probably land on the roof more often than §3's 15% (`collection_game.gd:237`).
- Dropped stars can hang in mid-air: the floor check only reaches 3.6 m down (`collection_game.gd:309`).
- The start screen's camera tour shows where this match's stars are (`collection_game.gd:127`).
- Mansion star spots aren't limited to the walkable area as §3 requires, so some can land on furniture tops bots can't reach (`collection_game.gd:637`).
- Some text is wrong:
  - The tutorial says "you dropped 2 stars" even when you had none.
  - The rules card says "10 are hidden around the house", but only 6 are out at a time.

### Maps
- On 8 upstairs side windows, walking into them bounces you up 0.48 m again and again: they're solid, but treated as broken windows (`mansion_features.gd:305`, layout boxes #327–#356).
- **Valley shops:**
  - The lake-shore shop is built inside 1v1's own shop kiosk, which keeps its look and its collider.
  - The other three shops are grey placeholder boxes (`level_builder.gd:709`, `valley.gd:59`).
- **Valley water:**
  - There's no wading, splashing or wading sound.
  - The lake and plunge pool are up to 1.6 m deep, but §9b says waist deep at most. That's your call: the export and the spec disagree.
- On the Valley, about 70 star and pickup spots overlap a rock, and about 8 are fully inside a boulder (`valley.gd:296`).
- The lighting bake still includes the old portal pieces that the game hides (`make_bake_scene.gd`).
- Three lawn urns and their topiary stick into the moved hedge (boxes #24–#26).
- Ball-pit balls can float over the pole hole and settle inside furniture (`mansion_features.gd:100`).
- A felled Valley tree has no collision while it lies on the ground (`valley_features.gd:486`).
- Wall culling stays on after switching to the Valley (`level_builder.gd:235`).
- The zip skylight pane comes back without checking whether someone is in its way, and the rider's legs go through the roof at the end of the hall zip (`ziplines.gd:307`).

### Characters and rendering
- **Guns and the bat are placed against the animation clip's pose, not the body as drawn.**
  - The body is drawn with its turns, steadying and foot fixes on top of the clip, so held weapons don't match it.
  - Aiming steeply up or down moves the drawn hands 15–20 cm off the gun. On the run, the bat leaves the hands while the chest turns into a swing.
  - This is likely the cause of the known "gun floats beside the hand in the dual-pistol front view".
  - Where: `character_model.gd:1007`.
  - Fix: read the hands after the skeleton updates.
- Under sustained fire, the hit flinch snaps back on every hit, so a target's chest and head buzz at 10–28 Hz (`character_model.gd:855`).
- **✓** The Medium shadow setting is the same as High (`main.gd:589–611`).
- The quality of ambient occlusion and indirect light follows the Shadows setting, not its own (`main.gd:589`).
- The sun's shadow map is 8192² on every preset, about 128 MB of video memory even on Low (`project.godot`).
- The Valley runs real-time bounce light (SDFGI) on Medium and up, and no setting turns it off (`main.gd:581`).
- The marked see-through effect and the blink shader aren't warmed up at load, so they may compile mid-match. This may explain the open 60–450 ms hitches.

## AAA gaps

### Look (from the screenshots)
1. **Lighting has no range.**
   - Bright rooms are evenly lit from the ceiling, with blown-out discs at the downlights.
   - The dark rooms (cinema **✓**, library, games, observatory, panic room, garage) go to black instead of having pools of light from lamps.
   - This is the single biggest step towards "premium".
2. **The showcase rooms are empty.**
   - Library bookcases have no books **✓**; the dressing room's clothes are flat coloured slabs.
   - The gallery's paintings are clip-art; the trophy room holds two cases.
   - The garage has no car; the mirror room shows no mirrors; the kitchen is mostly bare floor.
   - Web-export boxes sit next to Tripo models, and the clash is obvious (the grand stairs next to the grandfather clock).
3. **Many upstairs rooms are the same box.** Same crossed skylight, trim and downlights, no doors or door frames; they differ mainly by wall colour.
4. **Materials.**
   - Floor tiling repeats are obvious.
   - Wood normals are over-bevelled ("chocolate bar"), and dark floors sparkle.
   - Some surfaces have no texture: the terrace deck, lab benches, the telescope and the fountain.
5. **Outside.**
   - Clouds are hard-edged shards.
   - The hedge is a flat green wall, and the facade is one repeated brick.
   - The ballroom's stage-light cones are flat opaque triangles.
6. **First person.** The blue ball hand, and a wide field of view that stretches the screen edges.
7. **HUD.**
   - The controls hint line along the bottom reads as a dev overlay and is unreadable on light floors.
   - Kill-feed lines are cut off at the right edge.
   - The "1st floor" label loses its "1".
   - In the Valley the minimap image doesn't fill the circle, and the feed covers the map label.
8. **Valley.**
   - Rock textures are low resolution up close.
   - The top of the waterfall is a hard-edged box.
   - The lake has a ring of foam blobs and no blend into the shore.
   - The hut-inside spot shows grey-box geometry.

### Feel
- No coyote time or jump buffer. Jumping just after running off a ledge spends your double jump and stamina. The shotgun and crossbow drop a trigger pull made just before they're ready.
- A bat hit lands the instant you press, before the swing is drawn, with no hit-stop or camera jolt when it connects.
- The first-person gun and bat go into walls and doors when you stand close: they're drawn in the world, not on their own layer.
- Changing weapon has no lower-and-raise; the model just pops in.
- **Third-person aiming:**
  - Shots come from the eye, but the crosshair is from the shoulder camera, and nothing tells you when a corner blocks the eye's line.
  - The stun grenade follows the camera's forward, not the crosshair.
- Footsteps play every 2.6 m, not when the feet land, so they drift against the animation.

### Bots
- **Aim looks robotic:**
  - one fixed error per burst;
  - straight-line turning with no ease, overshoot or settling;
  - no lag when the target changes direction;
  - no lead on crossbow bolts.
- Bots don't avoid each other in doorways or on stairs, which causes shoving and stuck hops.
- Bots ignore mines and stun grenades, and lay their own mines at random rather than in doorways.
- **Some senses are too exact:**
  - an item taken anywhere is forgotten at once;
  - one sight ray to the chest, so a head showing over cover is never seen;
  - exact positions from sounds;
  - stars' hum is never used.
- Lurkers have no doors to ambush on the Valley.
- **From the two test matches:**
  - **Mansion:** bots spent 47% of the match on the roof (62% outside or on the roof).
  - **Valley:** bots spent 0% of the match in a building or on a rock top.
  - **Unused Mansion features:** in a 145 s match no bot used the portals or the springboard, or slid down the pole.
  - **Match length:** 145 s on the Mansion and 124 s on the Valley, both still short of 4–6 minutes (known).

### Front end and audio
- No ambient sound anywhere: no waterfall, river, mill, pool, garden or wind.
- The countdown only ticks at 2 and 1. There's no sound for cashing in or for a cash-in cut short, and the menus are silent.
- The game doesn't pause when the window loses focus or a controller is unplugged.
- When a bot wins, the camera stays on you, so you never see the winner.
- The kill feed is crowded with bot pickups and get-ups, which push out the lines that matter.
- Focus jumps back to the top after changing a setting or binding a key.
- Key names assume a QWERTY layout.
- Render scales under 100% only offer FSR 1 on top of anti-aliasing; there's no FSR 2.

### Performance (from the code)
- **No animation LOD:**
  - All eight fighters run the full animation and five skeleton modifiers every frame, wherever they are, including foot IK with four rays each.
  - Throttling characters that are off screen or far away is the main lever for the known "eight rigged characters" cost.
- **Per-frame allocations:**
  - Every shot makes a new mesh, material and light, and every bolt makes a new tracer every tick.
  - Every sound makes a new audio player and casts two rays, with no limit on how many play at once.
  - Bone names are looked up every frame.
- The disco light always casts shadows and is never culled (`mansion_features.gd:483`).
- **Valley game logic:** it looked about four times heavier per frame than the Mansion's in the headless match (13–34 fps against 45–131 at 3× speed). That isn't confirmed while other Godot processes were running; worth a profile.
- **Loading:** start to playable took 16–19 s in a window, against about 3 s headless. Again not confirmed with the other processes running, so worth timing on a quiet PC.

## Not counted (in progress in the other session)
- **Shotgun and rocket launcher:**
  - The rocket's weight 1.12 makes it the fastest thing to run with.
  - A rocket hitting a wall passes the wrong surface direction.
  - Both are always replaced by any pickup (the 10-round rule).
  - Neither is in DESIGN.md yet.
- **Aim speed:** SMG aim time is 0.12 s in the code, but DESIGN.md §4 says 0.07 s.
