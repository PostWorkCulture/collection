# Plan: Lighthouse Cove, the third map

**Status (11 Dec 2026): phases 0–7 done; phase 8 (frame rate and polish) and the review loop under way. Four independent reviews so far (10–11 Dec), each "not yet" (the fourth: visuals 6.5, landform 5, layout 5, readability 6, life 7, technical 7.5); the first three rounds' fixes done, the fourth's first fixes done (shops in towards the bay, spawns 24 m from shops, the trawler, field hedges), Pete's long zip and wide jetty done, and the bots' cash-in runs fixed (walk-based corner choice, healing first, the shop ping). The landform round is done too (11 Dec: two coves in the north cliff, wandering gullies, a rolling headland, the rock in beds, varied roofs, dinghies aground at low water, foam in the cave mouths; smaller windows left for Pete, as the plan keeps them the Mansion's size). Next: a fifth independent review. Earlier status (10 Dec): phases 0–5 done (the map interface; the grey box, `level/cove.gd` and `level/cove_kit.gd`; the tide; the ground and water art; the village art: finishes, dressing, the lighthouse's lamp room, the boats, the insides; life and sound: gulls, crabs, the bell buoy, sand steps; modes and menus: start-screen stills, loading panels); phase 8 (frame rate and polish) under way: measured, the clifftop meadow; independently reviewed three times (10–11 Dec, each "not yet world-leading"), the first two rounds' fixes done (real shapes, the round lighthouse, stars by cover, cover, spawns, a calmer sea, the bots at high water, the island landform, steps, the wreck, the islet and its tidal causeways, cave lanterns, solid rocks, the tide's wet band and gauges, the lift car, the rooms' walls; a random tide start tried and taken back out), the third round's under way; see DESIGN.md's Decision log.** Pete then asked for it to be finished without stopping ("Continue until it's complete from here, don't stop until independently reviewed as a triple AAA world leading map that would stun hardened world champions. Make any decisions which would improve fps/sound/visuals/playability or code of the map."): phases 4–8 run straight on with Claude's calls logged in DESIGN.md, then an independent review and its fixes. Pete picked it from four pitches (Snowpeak Lodge, Lighthouse Cove, Starlight Funfair, Sunstone Canyon), after seeing three concept pictures of each, then took every recommendation in section 1 ("Yes, all six"); the agreed rules are DESIGN.md §9c. Its two boats were built by another session (`collection/boats/boat.gd`) and go in with the village art. Other numbers here are Claude's first values, not Pete's.

Concept pictures (mood only, more painterly than the game will be; the layout below is the plan, not the pictures): [overview](../screenshots/lighthouse_cove/concept_overview.jpg), [harbour](../screenshots/lighthouse_cove/concept_harbour.jpg), [sea cave](../screenshots/lighthouse_cove/concept_sea_cave.jpg). All twelve pitch pictures are in Pete's Figma file "Collection - map concepts".

## The idea in one paragraph
A fishing village wrapped round a horseshoe bay at golden hour. Pastel cottages climb the west cliff in three tiers, a stone harbour and a wooden pier reach into the bay, a beach and sea caves sit under the north cliff, and a red-and-white lighthouse stands on the rocky east point. **The tide comes in and goes out during the match**: at low tide the beach is wide, the sea caves open and an old wreck shows its hold; at high tide the caves and the low beach are under water and the ways round change. Everything you can stand on is somewhere to fight from: rooftops, terraces, the pier, the lighthouse gallery, the clifftop.

## What doesn't change
- Collection's rules and every (Pete) value; 8 players; the characters, guns, gadgets and bots.
- Every mode plays on it (§13): Collection, King of the Hill, and Hide & Seek when it comes.
- The studio rules (§10): fun, cartoony, premium; white ladders; red spray and mist for hits; shaped effects, no confetti; one-hit upright glass; the twelve master colours (`level/palette.gd`) and the shared trees.
- Windows people use are the Mansion's width (4.4 m), 3.0 m tall with a 0.75 m sill (10 Dec: lower sills let the bots' map walk through them).

## 1. Decisions for Pete (before anything is built)
**Answered 10 Dec: Pete took the recommendation on all six ("Yes, all six"): the full tide, no swimming, the beam a look only, built in code, 150 × 130 m, golden hour all match.**

1. **The tide.** Recommendation: a 1.4 m rise and fall on a 4-minute cycle (90 s low, 30 s rising, 90 s high, 30 s falling), announced by a foghorn and a short HUD line ("The tide's going out"). Water stays waist deep at most where you can walk at high tide, so nobody needs to swim. The sea caves and the wreck's hold close at high tide by filling to the roof of their low entrances, with a slow push back out (no drowning). Or keep it simpler: (b) high and low only change twice a match, or (c) no tide.
2. **Swimming.** The game has none (you wade, and only the Mansion pool slows you). Recommendation: no swimming; open sea beyond the harbour mouth is out of bounds behind a reef and buoys, as the Valley's dark cliffs are. Swimming is a big new system (bots, guns in water, animation) and would go in the Parking lot.
3. **The lighthouse beam.** Recommendation: a look only, sweeping the bay as the sun gets low. The alternative: anyone it crosses glints for a second (a soft counter to the gallery sniper).
4. **How it's made.** 1v1 has no seaside map to export, so it's built in code, like the Fort and the Valley's dressing (the 1 Dec rule: drawn in code, no more imports apart from characters and guns). Recommendation: keep to that for the ground, cliffs, buildings and water. A short Tripo shortlist (boats, lobster pots, the pub's bar, nets) goes to Pete with its cost, as with the Valley's dragon, only if the code-built ones don't please.
5. **Size.** Recommendation: 150 × 130 m inside the bounds, the Valley's size (corner to corner about 23 s at run speed), with the open sea and far headlands as scenery beyond.
6. **Time of day.** Recommendation: fixed golden hour (low warm sun from the west over the sea, long shadows), the sky and the light the same all match. The Funfair's dusk-to-night is the other map's idea; a sunset that moves on through a match costs shadows and light every frame.

## 2. Layout
North is inland; the bay opens to the south. The four ends of the map have their own character and their own way of fighting.

| Where | What | Heights | Fighting |
|---|---|---|---|
| **West: the village** | Cottages in three terraces up the cliff (harbour 1 m, middle 6 m, upper 12 m), stone stairways and lanes between them, two rope bridges from rooftop to terrace, the Anchor pub (two floors and a cellar), a net loft, a lifeboat station with its slipway down into the bay | 1–15 m | Close, door to door and roof to roof; long looks across the bay from the upper terrace |
| **South-west: the harbour** | A stone harbour wall curving out into the bay, the quayside (crates, upturned boats, lobster pots, coiled rope), the ice-cream kiosk, a bandstand on the harbour green, fishing boats moored inside the wall | 1–3 m | Mid-range along the quay, cover everywhere, open water on one side |
| **South: the pier** | A wooden pier on posts out from the harbour wall into the middle of the bay, a little shelter at its end, boats bobbing alongside | 2.5 m | Exposed: quick to cross, a zip lands here from the lighthouse |
| **North: beach, caves, clifftop** | A sandy beach at the head of the bay with beach huts and rock pools; under the north cliff, sea caves joined by a smugglers' tunnel that climbs up inside the cliff to a trapdoor in the pub's cellar; above, the clifftop meadow (16 m) with the café, a bench lookout and the funicular's top station | −1 to 16 m | Low tide: a fight on the sand and in the caves. High tide: the beach shrinks and the caves close. Clifftop: long views over everything |
| **North-east: the wreck** | An old wooden ship on its side in the cove under the headland, its hold open towards the beach | −1 to 4 m | Low tide only: a quick dash in for what's inside; a dead end at high tide |
| **East: the headland and lighthouse** | A rocky point climbing from the beach to 14 m, the keeper's cottage, the coastguard and customs houses, the fish cellar on the lower rock (Pete, 10 Dec: buildings on the east side too), and the lighthouse (22 m tower, its gallery at about 30 m) with a spiral stair inside | 0–30 m | The sniper's perch, with one way up inside it and its gallery open all round to the village terraces and the clifftop |

**Ways up and across** (every one of them a bot link too):
- Stone stairways and lanes through the village; white ladders up to the net loft, the pub's roof and three cottage roofs.
- The funicular: a little car up and down the north cliff face, beach to clifftop (the Mansion's lift, outdoors).
- Vertical zips up the cliff faces where the Valley has them on its rocks: beach to clifftop, harbour to middle terrace, headland foot to the keeper's cottage.
- A cross zip from the lighthouse gallery down to the end of the pier, ridden one way (it's the fast way down and back into the fight).
- The lifeboat slipway: a steep wet ramp from the lifeboat station into the bay that you slide down fast.
- Two boats that drift across the bay and back (Pete, 10 Dec; built: `collection/boats/boat.gd`, a rowing boat and a fishing boat): step or jump in and ride over. Their crossings, jetties and bot links are placed with the grey box (phase 2); add them after the navmesh is baked, and set their `water_y` from the tide each tick.
- A bouncy stack of fishing buoys on the quay (the Valley's bouncy tyres) onto the harbour cottages' roofs.
- Two launch pads (the Valley's rainbow pads): beach onto the headland's lower rock, and the harbour green onto the village's middle terrace.

**Where to snipe from:** the lighthouse gallery (best view, one way up, open all round), the clifftop bench lookout, the pub's roof, the upper terrace. Each one has a counter: the gallery is seen from the clifftop and the upper terrace; the clifftop is reached by the zip and the funicular; the roofs are reached by ladders and the buoys.

**Where to hide:** under upturned boats on the quay, between lobster-pot stacks, inside the beach huts and the net loft, behind the wreck's ribs, in the sea caves' side pockets, in the pub's cellar and under its stairs, behind the bandstand.

## 3. The tide (if Pete keeps it)
- **The water:** one big sea surface (the Valley's water look: crests, foam at the shore, clear shallows and blue deep, the splashes and wading spray) that rises and falls 1.4 m over the cycle. It needs:
  - the depth worked out live from the water's height instead of baked into the flow map, so the foam and colour follow the shore as it moves;
  - waves rolling in onto the beach (the Valley's crests run down a river; here they run up the sand and wash back), with the wet-sand band left behind as the tide goes out;
  - `level_y` updated every tick, which the splashes already read.
- **What changes:**
  - Low tide: the beach is 12 m deeper, the sea caves' mouths are dry, the wreck's hold is open, the rock pools show. Stars and crates can be in the caves and the hold.
  - High tide: the low beach and the cave floor are under water. Waist deep, you wade at 0.8× (the pool's slow, made general: water over your knees slows you); deeper (the cave's low entrances, the wreck's hold) pushes you gently back out, so you can't get in. A star in the hold as the tide comes in floats out onto the beach.
  - Bots: the navmesh is baked twice (low and high) at the start, and the bots switch with the tide; they leave the caves and the hold as the water comes in.
- **Tells:** a foghorn as the tide turns, the HUD line, the water's sound rising and falling, and boats rising on their moorings.

## 4. Look
- **Palette:** the twelve master colours (stone harbour, slate roofs, light and dark wood, water, gold, grass on the clifftops, rock on the cliffs), with the cottages' pastel blues, corals and creams as their own colours (as the Mansion's rooms keep theirs). Sand is new: one warm sand colour, used for the beach and the paths.
- **Cliffs and rock:** the Valley's rock shader (drawn cracks, painted faces, moss on top) in a paler, warmer sea-cliff stone, with a darker wet band up to the high-tide line.
- **Buildings:** a cottage kit in code (walls, slate roof, chimney, windows and doors, balcony), so every cottage is different but they belong together. The pub, the lifeboat station, the lighthouse and the keeper's cottage are built pieces of their own.
- **Inside:** the pub has a bar, tables, a fireplace and a cellar with barrels; the net loft and the lifeboat station follow the huts' rule (shelves and anything that stands out from a wall at 2.15 m or more, hung things at 2.7 m or more, nothing in the way on the floor).
- **Alive** (the existing `wind.gd`, `wildlife.gd` and `ambient.gd`, plus new pieces): gulls wheeling and sitting on the harbour wall and the pub roof (the Valley's roof birds), boats bobbing and swinging on their moorings, bunting flapping across the lanes, washing on a line, crabs scuttling in the rock pools, spray bursting up the headland's rocks, the lighthouse lamp turning, cloud shadows over the bay.
- **Sound:** waves on the beach and the harbour wall, gulls, rigging clinking, a buoy bell, the foghorn at the tide's turn, the pub's muffled music, the caves' drip and echo.

## 5. Modes
- **Collection:** the stars spread across all three heights (ground, inside, tops); 4 shops: the ice-cream kiosk on the quay, the clifftop café, the beach huts and the keeper's cottage, one open at a time and moving, as on the other maps. 12 spawns round the edges, facing the bay.
- **King of the Hill:** the crown's stand is the bandstand on the harbour green, in the middle of everything and seen from every terrace.
- **Hide & Seek** (when it comes): the boats, huts, cellar, caves and wreck give lots of places, and the tide moves hiders on.

## 6. How it gets built (Godot)
There is no map interface yet: map-specific code checks `level.map == "valley"` or `level.valley_map` in about 60 places. So the first job is one:
- **A map interface** (built 10 Dec as `level/maps.gd`, one list of the maps, plus each map's own builder; the Mansion is still built by LevelBuilder itself). Each map supplies what the game asks a map for: the bounds; spawns; the ground, inside and top spots; the shops; ladders, lifts and zips; the bot links (warps); `height()` and `floor_at()`; the minimap picture; backdrop shots; loading-screen pictures and captions; the crown's stand; ticks for its moving parts; and its look settings (light, fog, slopes). The Mansion and the Valley move onto it first, with no change you can see (checked by the existing autotest runs), then the Cove is the third.
- **The ground:** a height grid made in code (like the Valley's 0.65 m grid) from a hand-placed set of shapes: the bay's bowl, the cliffs, the terraces, the beach slope, the headland. The collider is a height map (the 9 Dec review measured this for the Valley). Caves and the smugglers' tunnel are built meshes inside the cliff.
- **The buildings:** the cottage kit and the set pieces in `level/cove/`, colliders on layer 1 for the navmesh bake.
- **Reused:** the Valley's water and spray (made to move with the tide), zips, jump and launch pads, rope bridges (their spans as data rather than the Valley's constants), ladders and lifts, glass, the shop kiosk and cone, crates, wind, wildlife and ambient life.
- **Lighting:** the live sun and SDFGI like the Valley; small bakes or probes for the pub and the caves if needed.
- **Frame rate:** the sea to the horizon and a whole village in view are the risks. MultiMesh for the quay's clutter, rocks and grass; visibility ranges for the village's insides; one merged mesh per cottage; the far headlands as low cards. 11 reference spots for the shot run, with the same 120 fps rule.
- **Bots:** navmesh baked per tide level; links for every ladder, zip, pad, the funicular and the slipway; a whole-match bot run per mode on the Cove (time in each area, nobody stuck, the tide's moves).

## 7. Phases (each ends with preview images for Pete before pushing)
0. **Decisions** (section 1). DESIGN.md gets a §9c with the agreed rules. **Done 10 Dec.**
1. **The map interface.** The Mansion and the Valley on it, the autotests and a bot match on each unchanged. **Done 10 Dec:** `level/maps.gd` lists the maps in order (the start screen's Map row and Next map follow it) with each map's name, words (menus, loading panels, tips, minimap), look and files to read ahead, and the hooks a map's own builder supplies; LevelBuilder builds any map with a builder (`level.site`; the Valley's `valley.gd`, which gained `bounds`, `warps`, `nav_y`, `slope`, `climb_help`, `crown_home`, `tick`, `reset_match`, `hit`, `blast`, `surface` and `escape_for`), and the game, bots, fighter, gadgets, King of the Hill, minimap, loading screen, tips and menus ask `level.site` and `maps.gd` instead of checking for the Valley. Left tied to the Valley, as they're about its own things: the Valley's checks (`valley_ways`, `valley_fort`, `move_sweep` and the rest, through `level.valley_map`), footsteps under its buildings (`audio/surfaces.gd`), and its own wildlife and ambient life (`wildlife.gd`, `ambient.gd` are handed the Valley or nothing). The Cove adds an entry to `maps.gd` and its builder, and gives wildlife and ambient life a way to take any map in phase 2.
2. **Grey box.** The ground, cliffs, flat water at a fixed level, buildings as plain blocks with their doors, windows and roofs, every way up, spawns, spots, shops and the crown's stand. Playable in Collection and King of the Hill with bots. Measured: walk times between areas, sight lines from each perch, bots' time in each area, frame rate at the spots. **Done 10 Dec** (DESIGN.md Decision log): with an old jetty added from the pier's end to the headland, so the bay is a ring; windows 3.0 m tall with a 0.75 m sill (not 3.3 and 0.45: the bots' map stepped through the low sills).
3. **The tide.** The moving water, the slowing and push-back, the caves and the wreck opening and closing, the two navmeshes, the foghorn and HUD line. **Done 10 Dec**: the HUD line is the centre-screen message as the tide turns.
4. **Art: ground and water.** The cliffs, sand, beach waves, rock pools, caves and the wreck. **Done 10 Dec** (DESIGN.md Decision log), with the reef, sea stacks and channel buoys past the harbour mouth, and each map's own haze.
5. **Art: the village.** The cottage kit, the pub, the harbour, pier, lifeboat station, lighthouse and keeper's cottage, insides and dressing. **Done 10 Dec** (DESIGN.md Decision log, two entries), with the boats on the water and the buildings spread round the bay (Pete).
6. **Life and sound.** Gulls, boats, bunting, crabs, spray, the lamp; every sound. **Done 10 Dec** (DESIGN.md Decision log): gulls and their calls, crabs, the bell buoy, sand steps (boats, bunting and the lamp came with phase 5). Parked: the pub's murmur, spray off the rocks.
7. **Modes and menus.** The start screen, loading pictures and captions, tips, minimap, Next map's cycle with three maps. **Done 10 Dec** (DESIGN.md Decision log): the start screen's stills and the loading panels; the rest came with phase 1.
8. **Frame rate and polish** at every spot, then Pete's playtest.

## 8. Risks
- **The tide's cost in bots.** Two navmeshes and bots knowing which one is live: the grey box measures it before any art.
- **The map interface touches about 60 places** in code that both current maps depend on. It's done first, on its own, and checked with both maps' full autotest runs before the Cove exists.
- **Art volume in code.** A whole village built in code is the biggest art job so far. The cottage kit is what makes it possible; the pub and the lighthouse are the two set pieces that need the most care.
- **Frame rate** with the sea and the village in view from the lighthouse and clifftop.
