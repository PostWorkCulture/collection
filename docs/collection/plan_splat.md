# Splat Snipers: plan

**Status:** started 11 Dec 2026 at Pete's request. Rules agreed the same day (DESIGN.md §13, Splat Snipers). Phases 0 to 5 done 11 Dec, and phase 6's captions; checked on all three maps and played live on the Valley. Phase 6 finished 15 Dec (the polish plan's open items): first-run tips and its own loading-screen frames on all three maps. Nothing left in this plan.

Pete, 11 Dec: "develop a fun, timed, snipers only mode where you have to find a sniper (bring snipers over from 1v1). Other lethals collectable still and open to some other fun suggestions to make it a truely unique mode. Maybe snipers could be paintball sniper so each fires tiny colourful balls that splat everywhere and if you hit someone it oozes all over them and they stay painted until death."

His answers the same day:
- Winning: most eliminations in 5 minutes.
- Extras: all four offered (painted footprints, goggle splat, scope glint, a rainbow sniper at 1:00).
- Paint colour: each player's own.
- Name: Splat Snipers.

## Phases
0. **Rules** into DESIGN.md §13 and this plan. *Done 11 Dec.*
1. **1v1's other five snipers**: Kar98, Reaper, Titan .50, Vanguard and Phantom.
   - Models: `tools/gun_export/` from collection-v1, as the HDR was.
   - Numbers: collection-v1's, with rounds a pickup in place of 1v1's magazines and reloads.
   - Sounds: 1v1's `hdr` and `kar` shots at its pitches.
   - The HDR's scope, and its hold-and-release with no hip shots.
   - They appear only in this mode.
2. **The mode** (`game/modes/splat_mode.gd`, hooked in as King of the Hill is):
   - A 5:00 clock with overtime on a tie at the top.
   - A point an elimination.
   - Every gun crate holds a sniper, in its purple crate; the gadgets stay; no stars or shops.
   - Its HUD plate, leaderboard, pause standings, results and awards.
   - The start screen's Mode row and `--mode=splat`.
3. **Paint**:
   - Each player's colour.
   - A ball seen flying along each shot.
   - Splats where it lands that stay for the match.
   - A hit oozes paint over whoever it hits, there until they're eliminated, and the paint replaces the red spray in this mode.
4. **The extras**: painted footprints, goggle splat, scope glint, and the rainbow sniper at 1:00.
5. **Bots**:
   - Go for a sniper crate when they have none.
   - Use each sniper's range.
   - The nearest few go for the rainbow crate.
6. **Loading screen and tips**: its own captions now, its own frames and first-run tips later. *Captions done 11 Dec; frames and tips not started.*

Phases 1 to 5 *done 11 Dec*:
- `weapons/weapons.gd` (the five's stats, `SNIPER_IDS`, `random_sniper()`, the rainbow sniper), `weapons/guns/` (their models, by the export agent's `tools/gun_export/` run), `audio/sfx/kar.mp3` (1v1's own).
- `game/modes/splat_mode.gd` (clock, overtime, eliminations, the awards' counts, the rainbow crate and which bots go for it), hooked into `game/collection_game.gd`, `main.gd`, the HUD, minimap, pause standings, loading, death and results screens.
- `paint/paint.gd` (balls, splats, body paint, footprints, goggle splat, glint) and its pictures, `paint/tex/`, made by `tools/paint_tex/make_paint.gd`.
- Bots: `fighter/bot_brain.gd` finishes downed players in this mode (eliminations are the score), makes no shop trips, and the nearest few go for the rainbow crate. With a sniper they peek from cover, stop to shoot at a crouch and sometimes climb to a high post (Pete, 18 Dec; `_snipe_goal`, DESIGN.md §13).

Each phase is checked on all three maps (Mansion, Valley, Lighthouse Cove) and played live before it's pushed.
