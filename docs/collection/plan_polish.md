# Polish plan: from the whole-game review (15 Dec 2026)

**Status (15 Dec 2026):** review done; Pete: "Start on tier 1". Tier 1 done 15 Dec, one commit a task: see the ticks below. **Tier 2 started 15 Dec (Pete: "Let's move to tier 2"):** effects and bots done; frame rate measured again and a first fix in (the graphics card is what holds it at Pete's settings: his call), characters: faces, hit reactions and emotes in (the sign-off not); ink outlines on the characters in (16 Dec, Pete: "Characters only"); music and voice and the maps' one art style wait for Pete; see its ticks and order. Tier 3 is ideas only (DESIGN.md → Parking lot) until Pete picks it.

Pete asked for a review of the whole game against a top-tier stylised game ("recommend how and where we can improve graphics, sounds, menus, gameplay, rules or other improvements to make this a AAA game that would impress world leading experts"). Four code audits (graphics, sound, menus, gameplay) and a look at the start screen, the Cove and the Valley in play. What an expert would mark down first:

1. **Three maps, three art styles.** The Valley is a cohesive cartoon; the Mansion is the web export with realistic props; the Cove is code-built blocks with a flat sea. Characters have no outline or toon shading.
2. **Sound is half there.** No announcer or any voice (the Voice slider does nothing), no music in a match (by rule, §2 Heartbeat), no limiter or ducking, seven guns on one shot sound.
3. **Feel is basic.** No jump forgiveness, hit-stop, explosion shake, kill-confirm sound or low-health effect.
4. **Nothing persists** but settings: no stats, unlocks, achievements or online play.

## Tier 1: cheap, big gains (Pete, 15 Dec: "Start on tier 1")
Each line is one commit; values picked while building are logged in DESIGN.md's Decision log as they go in.

- [x] **Feel: jump forgiveness** (a jump just after running off an edge, or pressed just before landing, still counts).
- [x] **Feel: hit-stop, shake, kill confirm** (a held frame on your downs and bat hits, the view shaken by explosions, a sound of your own when you eliminate someone; a setting to turn shake off).
- [x] **Feel: low health and the winning moment** (a low-health state you can see and hear; slow motion on the win).
- [x] **Sound mix** (a limiter on the master, the quiet beds ducked under gunfire, the old 1v1 files matched for loudness, a shot sound per gun).
- [x] **Menus** (the UI scaled to the window, a hold-to-show scoreboard, a quit confirmation, pause when the window loses focus, the game's icon and version on the .exe).
- [x] **Rules** (Star Hunt gets a time limit with sudden death; spawns out of enemies' sight; the guns' roles widened). The guns: a first step only (run speed by class, the P90); damage, fire rate and ammo are Pete's 10 Dec numbers and were left, see the Decision log.
- [x] **Open items** (Sniper Splat!'s tips and loading frames, the Random-map loading-screen bug). The tips and the nine frames were made 15 Dec; the Random-map bug was fixed by another session the same day (`83f9646`). Hide & Seek's bots and its tips are left to the session working on Hide & Seek.

## Tier 2: weeks (Pete, 15 Dec: "Let's move to tier 2")
In this order: what needs nothing from Pete first, what needs his call last. One commit a task, as tier 1.

- [x] **Effects:** muzzle flashes, tracers, explosions and impact bursts in place of the small bursts and the box tracer. Done 15 Dec (`weapons/fx.gd`; DESIGN.md Decision log). Left for another day: a hit's red spray is as it was (the studio rule's own look), and the dragon's fire.
- [x] **Bots:** lead moving targets, swap guns (15 Dec, DESIGN.md §7). Difficulty that adapts to you changes what Easy, Normal and Hard mean: not built, asked first.
- [ ] **Frame rate:** 120 fps with bots (the Mansion's slowest spots run 70–85, the Valley dips to 50–64); the drawing thread Godot calls experimental. **15 Dec, not there yet:** with Pete's settings at 1080p the Mansion runs 105–124 fps in a bot match and the Valley 84–98; the graphics card holds it (8.5 and 11.3 ms a frame) with the main thread just behind (7.3 and 9.4). Done: bodies out of the picture aren't animated (the fighters' step 15–17% shorter). Left: the card's side needs Pete's call (TAA, the sun's shadow, SSIL and glow cost about 1 ms each; what High means is his); on the main thread, the pickups', zips' and game's own steps, and the Mansion's draw calls doubling over a match. DESIGN.md → Known issues has the numbers.
- [ ] **Characters:** the animation sign-off (8 of 10 pass), more hit reactions, facial expressions, emotes in play. **15 Dec:** the reactions, faces and emotes are in (DESIGN.md Decision log; previews in `docs/screenshots/polish_tier2/`); the sign-off is still open (rig work in Blender on the two that fail).
- [ ] **Music and voice:** match music per map that builds in the endgame, an announcer, character shouts, ambient beds and reverb on the Valley and the Cove. Needs Pete: music in a match changes §2's "no music in a match" and the heartbeat's place; the music and the voices have to come from somewhere (files to download or to have made), which is his yes each time.
- [ ] **One art style:** the Valley's as the standard, the Cove's buildings and sea rebuilt to it, the Mansion pulled towards it; ink outlines on characters and pickups. Needs Pete: the outlines are a style call (a preview first), and the Cove is another session's map in work. **15 Dec:** the outline preview is made and sent (`docs/screenshots/polish_tier2/outline_*.jpg`). **16 Dec: outlines done** (Pete: "Characters only"; DESIGN.md Decision log); the maps' looks are what's left.

## Tier 3: big (not approved)
- Online multiplayer (already in the Parking lot).
- Progression: stats, unlockable skins, achievements.
- Languages, PlayStation and Switch button icons, controller rebinding, code signing.
- Practice mode, match options (length, bot count, mutators), photo mode.

## What the review did not do
A full match of each mode played through; frame rates re-measured (the figures are DESIGN.md's).
