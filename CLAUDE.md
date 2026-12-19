# CLAUDE.md — rules for any AI agent working in this repo

Read this file and `DESIGN.md` before doing anything. If a request conflicts with either, stop and ask Pete before changing code.

## What this repo is
- **Collection** (`PostWorkCulture/collection`): one Godot game — the Collection mode from imok 1v1 (8 players, The Mansion, find 10 stars, cash in at the shop) rebuilt as a standalone game. Spec: DESIGN.md.
  Players see it as **FunTazeeYah**, with Collection called Star Hunt and Splat Snipers called Sniper Splat! **(Pete, 11 Dec 2026)**; nothing a player sees says "imok". The code, folders and docs keep "collection".
- Engine: **Godot 4.7.x stable**, GDScript only (no C#) unless DESIGN.md says otherwise.
- Reference for porting: `PostWorkCulture/1v1`, branch `collection-v1`, commit `76738cc`, `index.html` (port the logic, don't copy three.js code). The 1v1 README has the full Mansion layout.
- Values in DESIGN.md marked **(Pete)** are locked. Other numbers are the browser build's and may be tuned, but record any change in the Decision log.
- Local working copy: `Documents\AI\Claude\Projects\Games\Collection Godot` on the "bakes" PC.
- `main` on GitHub is the source of truth. Local copies, chat history and memory are not.

## Anti-drift rules
1. **DESIGN.md is the spec.** Do not add, remove or rename features, games, characters, maps, controls or art style unless DESIGN.md already says so or Pete asks.
2. **Same-commit rule.** Any change to a design decision updates DESIGN.md (and its Decision log) in the same commit as the code.
3. **No silent scope creep.** Ideas go in DESIGN.md → "Parking lot", not into code.
4. **Start every session with:** `git pull`, read CLAUDE.md + DESIGN.md, `git status`. Say if the working tree is dirty before touching it.
   The active plan is `docs/collection/plan_aaa.md` (the finished one is `docs/collection/plan.md`); read its Status line and the phase you're working on.
   The new game modes (Hide & Seek, King of the Hill) have their own plan, `docs/collection/plan_modes.md` (6 Dec): read its Status line before working on them.
   The third map, Lighthouse Cove, has its own plan, `docs/collection/plan_lighthouse_cove.md` (10 Dec): read its Status line before working on it.
   The fourth mode, Splat Snipers, has its own plan, `docs/collection/plan_splat.md` (11 Dec): read its Status line before working on it.
   The polish from the whole-game review has its own plan, `docs/collection/plan_polish.md` (15 Dec): read its Status line and ticks before working on it.
   The fourth map, Toybox, has its own plan, `docs/collection/plan_toybox.md` (18 Dec): read its Status line before working on it.
   The fifth mode, Kill Race, has its own plan, `docs/collection/plan_killrace.md` (18 Dec): read its Status line before working on it.
   **After a context compaction** (or when unsure what was agreed), do the same before carrying on: re-read DESIGN.md (Build status, Known issues, latest Decision log entries) and the plan's Status line, and run `git status` and `git log --oneline -10`. Chat history before the compaction is not a source of truth.
   **Keep the logs current as you go:** anything agreed with Pete, tried and rejected, or left half done goes into DESIGN.md (Decision log / Known issues / Build status) in the same commit, and the plan's Status line moves when a phase does. Before a long task or a natural break, write down where things stand so nothing lives only in the chat.
   **The Decision log holds the last week (Pete, 18 Dec 2026):** older entries are in `docs/collection/decisions/<yyyy-mm>.md`,
   word for word, newest first; search there for an older decision. New entries still go at the top of DESIGN.md's log.
   Moving the old ones out is a commit of its own (`docs: ...`): `python tools/docs/split_log.py` moves everything more than
   a week old. Never edit or reword a moved entry: a later decision gets its own new entry.
5. **One task per commit.** Don't bundle unrelated fixes.
6. If something in the code disagrees with DESIGN.md, report it; don't "fix" either side on your own.

## Structure
One Godot project in `/collection/` (open `collection/project.godot`). Folders are grouped by feature, scene and script side by side:
```
/collection/project.godot, main.tscn, main.gd   entry point
/collection/autoload/      singletons (settings.gd)
/collection/addons/        godot_ai/ (the godot-ai editor bridge, see "Live editor bridge" below; third-party, don't edit) and
                           lightmap_bake/ (used by tools/lightmap/bake.ps1)
/.mcp.json                 registers godot-ai for Claude Code in this project only
/collection/game/          the match node: state and clock, fighters, stars, pickups, shop cash-in, win, respawns, glass, kill feed;
                           modes/: King of the Hill, Hide & Seek, Splat Snipers (splat_mode.gd) and Kill Race (race_mode.gd; race_fire.gd its ON FIRE flames) rules
/collection/characters/    rigged characters: character_model.gd (animation tree, clip speeds, emotes), spine_twist.gd and hand_ik.gd
                           (after-animation turns and hand IK), blink.gdshader (the face's drawn mouth and eyes, their expressions, and the blink; measured
                           per character by tools/characters/draw_face.py), ink.gdshader (the thin ink line round every character), one folder per character (<id>.glb + <id>.json clip list)
/collection/fighter/       player/bot body, movement, camera, health, weapons in hand; view_hands.gd (the first-person hands on the bat and on every gun, the bat's swing, and drawing them and the weapon in front of the world); bot_brain.gd (the bots); dummy_brain.gd for tests
/collection/weapons/       weapon stats (from the web game), weapon_model.gd (the bat, and the guns from guns/: 1v1's models, and Pete's AUG, Pistol and Revolver), hit/gun effects (effects.gd; fx.gd keeps the ones used many times a second: tracers, muzzle flashes, rings, a blast's drawn fire, with fx_add.gdshader and fx_fire.gdshader)
/collection/pickups/       weapon pickups
/collection/crates/        the wooden crate (crate.gd, reusable), the pickups' crates bursting (crate_burst.gd), item pictures
                           (item_view.gd) and the HUD's spin of what came out (item_reveal.gd)
/collection/feel/          feel.gd: the hit pause on your bat hits, downs and eliminations, your elimination's own sound, the low-health look and the win's slow motion (the view's shake is fighter.gd shake())
/collection/jump_pad/      the small round jump pad (reusable; the Valley barn's way up to its loft)
/collection/boats/         boat.gd: the two boats you ride across the water (a rowing boat and a fishing boat, built in code, reusable;
                           for Lighthouse Cove's bay, no map places them yet)
/collection/toys/          Toybox's rides, moving floors as the boats are (reusable): train.gd (a wooden engine and three open wagons), truck.gd (the monster
                           truck: its load bed, and its front, which harms at speed), biplane.gd (the biplane on its string: its wings); toy_track.gd (a closed route and its
                           timetable: stops, slow stretches) and toy_parts.gd (a toy's body, its look as one mesh of boxes, round bars, cones, balls and wheels with its colours in its corners, painted by the map's own paint if it gives one, its moving parts and lamps, and moving people out of its way);
                           and its toys that harm (reusable): robot.gd (the wind-up robot: walks a line, stamps, runs down), jack_box.gd (a jack-in-the-box: its tune,
                           its glove's punch, its lid's throw up), marbles.gd (the giant marbles down their lane), toy_knock.gd (the harm and the throw every one of them deals,
                           as the toy's own in the kill feed and nobody's kill)
/collection/shop/          shop_cover.gd: the rainbow cone over each shop; kiosk.scn: the Mansion's kiosk for the Valley's shops
                           (made by tools/shop_export/extract_kiosk.gd)
/collection/stars/         the gold star (mesh, hum, dropped stars), star_glint.gdshader (the glint that sweeps across it) and star_burst.gd (it breaks into tiny sparkly stars when taken)
/collection/crown/         the gold crown that floats over whoever has the most stars
/collection/chute/         the parachute's canopy (chute.gd + chute.gdshader: built in code, its opening, swing and fold; fighter.gd flies you under it)
/collection/shield/        the protection bubble (shield.gd + shield.gdshader: honeycomb glass round whoever can't be hurt just now: the spawn shield, the half second after getting up, a new king's 2 s in gold; fighter.gd ticks it)
/collection/paint/         Splat Snipers' paint (paint.gd: the balls and their trails of drops, splats on the map, paint on bodies, footprints, goggle splat,
                           scope glint; made by game/modes/splat_mode.gd) and its pictures, tex/ (made by /tools/paint_tex/make_paint.gd)
/collection/covers/        Hide & Seek's cloth covers: covers.gd places them (drapes on the Mansion's windows, lean-tos against walls, cabanas on its roof),
                           sheet.gd + sheet.gdshader build one (soft cloth that bulges round whoever presses on it)
/collection/dragon/        dragon.gd: the Valley fort cave's dragon (Pete's Tripo model, props/valley/red_dragon.glb), its fire and the jet out of the crack
/collection/ui/            HUD, minimap and menus (start, pause, settings, keys); minimap_plan.gd (the minimap's pictures, drawn smooth); start_tile.gd (the start screen's choice cards), cog_button.gd (its settings cog); mode_marks.gd (the game's title and each mode's mark); race_track.gd (Kill Race's track of faces under the clock); race_callout.gd (its streaks and multi-kills slammed across your screen); version.gd (which build this is: the start and pause screens, the log's first line),
                           play_button.gd (the gold PLAY); fonts/ (Barlow Condensed, Inter, Lilita One, Bungee, Rubik Wet Paint, Chewy, with their licences)
/collection/audio/         sfx.gd (buses, wall muffling, the mix: the beds and music ducked under gunfire, a limiter) + sfx/ and music/ (1v1's own sound and music files; the menu's four songs, music/menu1-4.mp3, are Pixabay's (DESIGN.md §8); plus the cues made by
                           /tools/sfx_synth/make_sfx.py: star_last, cash_in, cash_fail, aim_a-d, dragon_roar, dragon_fire, dragon_snore, star_a-d, star_ding, the pick_* pickups, jump, jump_air, land_soft, ladder1-2, crouch, boost_hum, boost_end, plank1-3, rope_creak, ui_move, ui_ok, ui_back, pole_slide, lift_ride, zip_run, zip_end, pistol_shot, revolver_shot, paint_shot (Sniper Splat!'s pop-gun shot), stun_ring (your ears ringing while stunned), kill_confirm (your own sound when you eliminate someone), chute_open, chute_fold and the .ogg loop chute_wind (the parachute), low_health (dropping under 30 health), shot_mp5/uzi/vector/p90/ump/sting/aug (each SMG's and the AUG's own shot), hit_soft, the footsteps step_wood/carpet/tile/stone/grass 1-4, the countdown's count_beat and count_go, the birds' wings, vacuum_bump, pad_boing (the jump pads), crate_open (a pickup's crate bursting), the Cove's foghorn, gull1-2, bell_buoy and step_sand1-4, Toybox's toys that harm (truck_hit, robot_raise, robot_step, robot_stamp, jack_tune, jack_pop, marble_hit and the .ogg loops truck_engine, robot_tick, robot_wind, marble_rumble), Toybox's life (train_whistle, mouse_squeak, the footsteps step_card/brick/soft 1-4, and the .ogg loops train_wheels, plane_hum, music_box, birdsong), and the .ogg loops waterfall, mill_wheel, fire_crackle, clock_tick, vacuum_hum and fountain); surfaces.gd (which footstep kind is underfoot); aim_warning.gd (the aim warning's sound); heartbeat.gd (the endgame
                           heartbeat from 8 stars, music/heartbeat.mp3)
/collection/level/         maps.gd (every map in order, its words and look; any map but the Mansion is built by its own builder,
                           level.site, and maps.gd lists what the game asks of one), Mansion builder + mansion_layout.json (colliders, ladders, lifts, spawns, short cuts), mansion.glb (its look,
                           exported from the web game with /tools/mansion_export/), mansion_features.gd (lifts, pole, trampolines,
                           portals, pool, ball pit, ballroom, windows, hot tubs, Hall of Fame, star ceiling, telescope),
                           mansion_edits.gd (Pete's room changes on top of the export), mansion_roof.gd (the roof's cover: a shed, water tanks, air-con units), hall_of_fame/ (its posters),
                           mansion_lights.gd (each room's lights), mansion_props.gd (the Tripo props in place of web furniture,
                           hedges, urn topiary and the trees outside), water/caustics/sky shaders,
                           valley.gd (the Valley, the second map, built from valley/valley.glb and valley_layout.json, exported from 1v1 by tools/valley_export/; `--map=valley` or the start screen's Map),
                           cove.gd (Lighthouse Cove, the third map, built in code: its ground, cliffs, caves and tunnel, the village, harbour, pier,
                           beach, wreck, headland and lighthouse, every way up, and the hooks maps.gd lists; `--map=cove`),
                           cove_kit.gd (its building kit: boxes, solid stairs, walls with openings, round shapes (lathes, rods, barrels), whole buildings dressed, one merged mesh per finish) + cove_build.gdshader (their finishes),
                           cove_look.gd + cove_ground.gdshader + cove_sea.gdshader (its ground, cliffs and sea: one ground shader by kind and slope, a sea that reads its depth),
                           cove_reef.gd (the reef, sea stacks and channel buoys past the harbour mouth; the beach's rock pools; solid boulders), cove_wreck.gd (the wreck: its hull, its shader and what fell out of it), cove_life.gd (its crabs),
                           toybox.gd (Toybox, the fourth map: a child's bedroom 30 times life size in blocks on the Cove's kit, its room, furniture, toys and hidden places dressed, every way up, spots, spawns, shops and the hooks maps.gd lists, and its rides from toys/: two trains round the room, the truck on its road, the biplane overhead, and when a bot takes a train; its toys that harm: the robot's line, three jack-in-the-boxes, the marbles' lane, and where a bot steps out of each one's way (escape_for); `--map=toybox`; maps.gd BUILDING keeps it off the start screen outside the editor),
                           toybox_look.gd + toybox_room.gdshader (Toybox's look: what each of the kit's finish names means there, all drawn by one shader with no picture files (floorboards, wallpaper with its bunting and skirting, the rug, furniture wood, bedding, building bricks, books, cardboard, the dollhouse, painted wood, the marble run's plastic, the toys' paint); soft shapes for the bedding; the dressing that is only looked at (the window, curtains, door, lamp, pencils, studs, the hills outside); the sun through the window, worked out by the shader from the window's shape, and the desk lamp),
                           toybox_toys.gd + toybox_glow.gdshader (Toybox's toys and hidden places dressed, all only looked at: the box fort's crayon and flaps, the den's shoeboxes and fairy lights, the chest's lid and its pit of small toys, the rocking horse, the marble run, the wardrobe's coats, the drawers, the blocks' faces, the road's lines; a warm light in each dark place; the fairy lights' twinkle),
                           toybox_life.gd (Toybox's life: three clockwork mice along the skirting boards, dust bunnies in the den, the mobile over the bed, a paper windmill, a wall clock, the curtains, dust in the sunbeam, the rocking horse's and the lamp shade's looks that give under you, the music box's turning stand on the desk (its one solid thing, a moving floor), birdsong and the clock's tick),
                           toybox_check.gd (the "toybox_ways" check: the rides, the toys that harm and the room's life),
                           valley_features.gd (its moving water and mill wheel, grass and flowers, falling trees, breaking windows),
                           mill_water.gd (the mill's water: down the chute, the jet onto the wheel, round in its buckets and into the race),
                           mill_chute.gd (the mill's wooden chute turned to run straight down onto its wheel, its feed and frames to match),
                           valley_water.gd + valley_water.gdshader (its flowing river, lake and plunge pool, from valley/valley_flow.bin, the flow map made by tools/valley_water/make_flow.py),
                           valley_spray.gd (splashes when you jump in or wade, spray up the banks as the crests arrive), valley_fall.gd + valley_fall.gdshader (the waterfall: its falling sheets, crashing white water, mist),
                           valley_dressing.gd (its launch pads, bouncy tyres, wooden walkways, signposts, crates and hay),
                           valley_decor.gd (its three huts' own characters: shelves, pictures and hanging things on the walls and roof beams, nothing on the floor),
                           rope_bridges.gd (its two rope bridges' planks dip underfoot, their ropes sway and give),
                           valley_buildings.gd (its buildings' big open windows, the walls and things taken out),
                           valley_fort.gd (the Fort in its pond: the roof, the rocks you jump up to it, the dark cave, its goodies and its dragon),
                           valley_perches.gd (its two perches: a rock buttress up each end wall with a rope ladder; a star up there comes as two),
                           palette.gd (the twelve master colours both maps' materials are pulled to),
                           wind.gd (the wind on both maps: trees, grass and flowers sway in gusts and part round you, the Fort's flag ripples),
                           wildlife.gd (birds overhead on both maps; the Valley's roof birds, butterflies, dragonflies and jumping fish),
                           ambient.gd (both maps: cloud shadows, falling leaves, dust in the sunbeams indoors; wisps() for steam),
                           mansion_life.gd (the Mansion's turning fans, library fire, tub steam, flowing fountains, ticking clock), mansion_grass.gd (grass tufts on its lawns) and
                           robot_vacuum.gd (its robot vacuum on the ground floor),
                           trees.gd (plants the Valley's own tree models, from valley_trees/ made by tools/valley_export/extract_trees.gd, on the Mansion), materials.gd (the shared surface finishes: matte,
                           wood, tile, prop; and kit(): one shared material per thing built in code, for both maps) and style/ (drawn brick and lawn, made by /tools/stylise/make_textures.py)
/collection/props/         Tripo props baked for the game, one folder per room (made by tools/tripo/bake_all.ps1)
/collection/autotest.json  scripted checks ("enabled": true runs them and quits; "combat" and "stars" check fights and Collection rules on standing dummies; "bots_match" plays a whole 8-bot match, with "difficulty", "match_secs" and "speed", and logs the bots' jump links by kind and those they gave up on (with "mode": "race" a "race:" line: the clock, eliminations and best streaks, spawn pistols, downs (want 0), the crates out and the guns found; with "mode": "splat" a "splat:" line too: eliminations, paint counts, the rainbow crate, and a "splat snipers:" line: the bots' peeks from cover, steady stops and high posts; "hitch_probe": true, run windowed, logs what each frame over 40 ms was: shaders built, nodes added, script and render time; "hour_secs": 3600 plays matches back to back through Play again, into one log, with memory and objects every 15 s; with "map": "toybox" it also logs the routes' lengths between its places, what each perch sees, the bots' time in each part of the room, any star spot their map doesn't reach, and the rides' timetables with how often bots took a train, and a "dangers" line: how often each toy hit someone and how often a bot was sent out of one's way); "guns" photographs every gun in first person, in hand and as a pickup ("gun_at" [x, y, z] and "gun_yaw" stand you somewhere else, for the Valley); "menu" walks the start screen, pause, settings and rebinding; "mansion" rides the lifts, pole, trampolines and portals and tries the pool and ball pit; "sounds" checks the 10th star, cash-in and aim warning sounds; "valley_ways" (with "map": "valley") tries the Valley's launch pads, tyres and ramp, and crouching out from under the footbridge; "valley_fort" (with "map": "valley") checks the Fort's roof, the rocks up to it (your jumps, the bots' links), a weapon held at a wall, the perches' rope ladders (up, down, the bots' way, the star pair), the bots' way onto the boathouse roof by its pine, cave goodies and dragon; "toybox_ways" (with "map": "toybox", "bots": false) checks Toybox's rides: nothing solid in any ride's way round its loop, a wagon, the truck's bed and the biplane's wing carry you, the engine moves you aside with no harm, the wing runs level with the wall shelf and the wardrobe's top; and its toys that harm: the truck's front at speed and pulling away, the robot's stamp near, far and run down and a ride on its shoulder, each jack-in-the-box's tune, punch, rest and lid throw, a marble in its lane and beside it, and a toy's elimination in the kill feed; and its life: a mouse running off, the music box carrying you round, the trains' whistles and the loops playing, each kind of footstep where it should be, the dust bunnies rolling away, the horse's and the lamp shade's looks giving and settling; "lair_corners" (with "map": "valley") runs into the corners round the Fort cave's crack and out again, for traps; "reset" tries the pause menu's Reset position; "quit_menu" presses Quit to menu "quit_after" seconds in (20) and times the way back to the start screen, the map kept (`<log>_quit.txt`: the time, the reset under the black, the start screen's state, every frame over 250 ms; run windowed); "rematch" lets the bots play "rematch_secs" (30) at "speed" (3), breaks glass, a prop and a tree, drops a gun and gives you stars, then Play again, again, and Quit to menu at the last of "rounds" (3), and compares each new match with a fresh build's (glass, holes, crates, stars, scores, the bots' brains) and, with 4 or more rounds, which nodes grew from the second Play again to the last (the shard, chunk and hole pools and the crates' pictures fill up to their caps as matches are played); "star_burst" takes a star in front of you and films it breaking into sparkles; every run logs a "life" line (wind and wildlife counts, clouds, leaves, the Mansion's fans, loops and robot vacuum, the rope bridges' ropes, their cost; headless shows 0 butterflies, as it keeps no MultiMesh data) and "life": true (with "map": "valley") walks up to a roof bird, which should fly off; "move_sweep" runs about the map for snags and stuck spots (true; "both": the edge sliding off, then on, from the same spots; "edges": runs clipping things' edges and brushing along rocks; "trace_spots" [[x, y, z, degrees], ...] logs a run frame by frame; fighter/move_sweep.gd); "bots": false leaves the house empty for preview shots and "dummies": true puts the standing dummies in; "tutorial" with "mode": "king" or "splat" checks King of the Hill's or Sniper Splat!'s own tips; "hide_seek" with "mode": "hide" plays Hide & Seek's rules through with you as the first seeker (game/modes/hide_mode.gd); "covers_tour" with "mode": "hide" (and "bots": false, run windowed) photographs every cover on the map, a map of them and a contact sheet ("tour_kinds": ["cabana"] only those kinds); a shot's "king_crown": [back, side], "king_wear" (with "hill": spot) and "king_knock": [ahead, right] stage King of the Hill's loading-screen frames; a shot's "move": [right, forward] walks you till the picture, "quick": true takes it straight after the wait with no perf row and "stay": true leaves you where the last shot left you (frames of one walk); "shots" are the 33 AAA reference spots and each run writes `shots/perf.csv` with fps, worst frame, draw calls and triangles per spot)
/collection/<feature>/     new features get their own folder
/docs/screenshots/         preview images for Pete, one folder per phase
/tools/                    helpers outside the game (docs: split_log.py moves DESIGN.md's Decision log entries more than a week old into docs/collection/decisions/; paint_tex: make_paint.gd draws Splat Snipers' splat, drip, footprint and glint pictures; godot_bridge: bridge.py drives the godot-ai bridge from a script, for playing the game when a session's own godot-ai tools are missing; profile: prof.gd plays one bot match from the command line and prints where each frame's time goes, see its README; mansion_export: rebuilds level/mansion.glb from the web game, then surface_pass.py adds its normal and roughness maps; gun_export: rebuilds weapons/guns/ from 1v1's gun models, see its README; gun_bake: bakes a raw Tripo gun (the AUG, Pistol and Revolver) into weapons/guns/, see its README; characters: rigs a 1v1 model and moves the Mixamo clips onto it, see its README; hall_of_fame: makes the trophy room's posters; movie: record.ps1 records a bot match with Godot's Movie Maker into a phone-sized MP4, for previews of things that move (needs ffmpeg); icon: make_icon.py draws the game's icon, collection/icon.png, which the .exe and the game's window wear; export: windows.ps1 makes the Windows build, the .exe and .pck zipped in build\, the .exe stamped with a version, the commit's date and main's commit count (export_presets.cfg's "Windows Desktop", shaders baked, from a copy of collection\ with the godot-ai plugin off; see its README); lightmap: bake.ps1 re-bakes the house's lighting into level/lightmap/, using the addons/lightmap_bake plugin for one editor run;
                           tripo: file_export.ps1 files a Tripo download into art_source/tripo/ (raw exports, gitignored, on the PC
                           only) and sources.json, bake_all.ps1 / bake_prop.py make the game's copies in collection/props/ with Blender)
```
Update DESIGN.md → "Build status" when a part moves forward.

## Godot conventions
- Files and folders: `snake_case` (`player_controller.gd`, `main_menu.tscn`).
- Scripts load each other with `const Name := preload("res://...")`, not `class_name`: runs from the command line (Godot MCP, headless checks) don't have the editor's class list. Don't add autoloads either; the open editor rewrites `project.godot`.
  **One exception (Pete, 4 Dec 2026):** `_mcp_game_helper`, which the godot-ai plugin needs to reach the running game.
  It is the plugin's own, does nothing outside play-from-editor, and is stripped from exported builds. No others.
- Static typing everywhere (`var speed: float = 5.0`, typed function args and returns).
- One script per scene root; signals over direct node paths across scenes.
- Autoloads listed in DESIGN.md; don't add one without recording it.
- Commit `.tscn`, `.tres`, `.gd`, `.import`, `project.godot`, `export_presets.cfg`. Never commit `.godot/` or build output (see `.gitignore`).
- Large binaries (models, audio, textures over ~50 MB): ask before adding; use Git LFS if needed.

## Live editor bridge (godot-ai) **(Pete, 4 Dec 2026)**
godot-ai v4.5.3 (`collection/addons/godot_ai/`, MIT, github.com/hi-godot/godot-ai) connects Claude Code to the open Godot
editor and the game running from it. Its tools show up as `mcp__godot-ai__*` once the editor is open with the project.
- **Use it to play, watch and check:** drive the running game (keys, mouse, pad, frame-timed `input_sequence`), read and
  evaluate state in it (`game_manage`, `editor_manage` `game_eval`), screenshot the game or editor (`editor_screenshot`),
  pause and step frames, read errors with file and line (`logs_read` `include_details`), read live perf from inside the
  game (`game_eval` on `Performance`; `monitors_get` only reports the editor), and run quick rule tests (`test_run`;
  there are no suites yet: they would go in `collection/tests/`, and they can't wait across frames, so `autotest.json`
  stays the check before committing).
- **Don't use it to build:** scenes, materials, UI and levels are made in code here; editing them through the editor
  tools would be overwritten on the next rebuild. Change the code instead.
- **The editor must be open** for it; one session at a time drives the editor. Close it before `tools/lightmap/bake.ps1`.
- **Play what you change before calling it checked (Pete, 7 Dec 2026).** Stills and `autotest.json` don't show how a
  thing behaves while you move and fire. If the `mcp__godot-ai__*` tools are missing (they only connect when the editor
  was already open as the session started), open the editor and use `tools/godot_bridge/bridge.py`, which runs the same
  `godot-ai attach` command from a script. Say plainly what was played and what was not.
  Working in a worktree, open a second editor on the worktree's own `collection\` (`--editor --path`): it joins the
  bridge as its own session (pass its `session_id`), so the editor on Pete's folder is left alone; put back the
  `project.godot` and `.import` files it rewrites, and quit it before the checks. A run of your own from a script
  (`godot -s`) is not playing it **(Pete, 11 Dec 2026: "changes are being made and the game still hasn't been played")**.
- Needs `uv` (installed with winget). Telemetry is off (`GODOT_AI_DISABLE_TELEMETRY=true` for this Windows user, and
  `--disable-telemetry` in `.mcp.json`). Don't press the dock's Configure buttons: they rewrite Claude Code's global settings.
- The version is pinned in `.mcp.json` and the add-on folder; update both together, on purpose, and log it in DESIGN.md.
  Use the dock's Update button only with Pete's OK.

## Before committing
- Run the checks: set `collection/autotest.json` to `"enabled": true` (with `"combat"`, `"stars"` and `"mansion"` true), run it (Godot MCP `run_project`, or headless: `godot --headless --render-thread safe --path collection`; the flag matters since 8 Dec, when drawing got its own thread: Godot's headless stand-in renderer isn't built for one and logs about 60 "material is null" / "uninitialized RID" errors that aren't the game's), read the results in `collection/shots/autotest.txt` and any script errors in the console (`get_debug_output`), then set it back to `false`. Headless runs skip the screenshots.
- If the Mansion's layout, furniture or lamps changed, re-bake its lighting first (`.\tools\lightmap\bake.ps1`, editor closed) and commit `collection/level/lightmap/` with it.
- Commit message: `<area>: <what changed>` e.g. `stars: add spawn spacing`, `bots: add room exploring`, `docs: update DESIGN.md`.
- Studio rules (DESIGN.md §10) apply to every change: sparks and effects are fine but never plain square blocks, no confetti, red spray + mist for hits, a fun, cartoony look made to a premium standard (not photoreal), white ladders.

## Publishing
- Auto publish **(Pete, 30 Nov 2026)**: once the checks pass, commit and push (or merge) to `main` without waiting for his approval. Anything new that Pete will see (models, rooms, effects, UI) still gets preview images sent to him. Say what was pushed and the commit hash.
- Auto local and itch **(Pete, 11 Dec 2026: "From now on we should auto push to local and itch unless stated otherwise")**:
  after every push to `main`, bring Pete's folder up to it (`git merge --ff-only origin/main` there; `git reset --keep origin/main`
  if his `main` holds a commit of yours that went up rebased). If the push changed the game (`collection/`), push a new build to
  itch.io too (`.\tools\export\windows.ps1 -Push`). Make it from a clean worktree at the pushed commit, because the script won't build
  a `collection\` with uncommitted changes and Pete's folder often has other sessions' files. Only checked commits go up: every
  player's copy updates. Docs-only pushes make no build. Skip either step when Pete says so for that change. Say which commit
  went up.
- Other sessions share this checkout: before pushing, check `git log origin/main..main` and push only up to your own commit (`git push origin <sha>:main`).
- End every reply with one of: "Published" (this reply pushed to `main`), "Unpublished" (this reply changed files that aren't pushed yet) or "Nothing to publish" (this reply changed no files).
- Builds **(Pete, 9 Dec 2026: "let's start with Windows")**: the Windows build is set up. `.\tools\export\windows.ps1` makes `build\funtazeeyah-windows-<commit>.zip` (see `tools/export/README.md`); `build\` is gitignored, never commit it. Builds are published on itch.io **(Pete, 10 Dec 2026)** with `.\tools\export\windows.ps1 -Push` (butler; see `tools/export/README.md`), to the page in `tools/export/itch.txt`. When builds go up: see "Auto local and itch" above. Don't change the page's visibility, price or text without his say-so, and don't upload builds anywhere else. Mobile is parked (DESIGN.md → "Parking lot"); don't set up other exports until Pete asks.
