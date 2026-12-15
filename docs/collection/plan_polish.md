# Polish plan: from the whole-game review (15 Dec 2026)

**Status (15 Dec 2026):** review done; Pete: "Start on tier 1". Tier 1 done 15 Dec, one commit a task: see the ticks below. Tiers 2 and 3 are ideas only (DESIGN.md → Parking lot) until Pete picks them.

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

## Tier 2: weeks (not approved)
- One art style: the Valley's as the standard, the Cove's buildings and sea rebuilt to it, the Mansion pulled towards it; ink outlines on characters and pickups (a style call).
- Effects: muzzle flashes, tracers, explosions and impact bursts in place of the small bursts and the box tracer.
- Characters: the animation sign-off (8 of 10 pass), more hit reactions, facial expressions, emotes in play.
- Music and voice: match music per map that builds in the endgame (changes §2's "no music in a match"), an announcer, character shouts, ambient beds and reverb on the Valley and the Cove.
- Frame rate: 120 fps with bots (the Mansion's slowest spots run 70–85, the Valley dips to 50–64); the drawing thread Godot calls experimental.
- Bots: lead moving targets, swap guns, difficulty that adapts to you.

## Tier 3: big (not approved)
- Online multiplayer (already in the Parking lot).
- Progression: stats, unlockable skins, achievements.
- Languages, PlayStation and Switch button icons, controller rebinding, code signing.
- Practice mode, match options (length, bot count, mutators), photo mode.

## What the review did not do
A full match of each mode played through; frame rates re-measured (the figures are DESIGN.md's).
