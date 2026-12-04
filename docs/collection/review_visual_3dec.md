# Visual review of both maps, 3 Dec 2026

**Scope:** how the Mansion and the Valley look, and what it would take to make them look like a top-tier shooter.

**How it was done:**
- I shot 70 fresh screenshots:
  - Mansion: the 33 reference spots plus 20 new views of the grounds, roof, hedges and windows looking out, including four aerials.
  - Valley: the 11 perf spots plus three aerials and three views from the edge.
- Two reviewers scored every shot out of 10 for "looks like a premium shipped shooter". I checked the big calls myself; those are marked **✓**.
- A throwaway script tested every tree, topiary and plant mesh against every wall and hedge box in the Mansion.
- Pictures are in `docs/screenshots/review_3dec/`.

**Limits:**
- A live 8-bot match ran during the shots. Some frames have kill-feed lines, an "Eliminated" panel or the win screen on top, and the three `ref_00` lawn spots caught the player somewhere else.
- Another session's Godot was running at the same time, so the frame rates are rough.

## The tree through the wall

**✓ No tree passes through a wall or hedge.** The geometry check found no overlap anywhere in the Mansion.
- The nearest canopy edges, from the oaks at the back, stop 8 m beyond the back hedge.
- The house's outer walls are at least 15 m from any tree.

**✓ What does look wrong:**
- **From the lawns and the ground floor, the 3 m hedge hides every trunk** (`x13_bar_window_out`, `x18_side_left_walk`). Each oak shows as a lone canopy sitting on the hedge top, as if it grows out of the wall.
- **Through the upstairs windows, a tree seems to start at the sill** (kids, mirrors).
- **The five urns with spiral topiary now stand outside the hedges** (z ±38 to 40 against hedges at ±36), since the garden was made half as deep on 1 Dec.
  - Their tips stand 0.25 m above the hedge, so from inside the garden they poke up over it.
  - The fountain and the end of the front path are outside too (`x08_aerial_front`).

**If it's something else,** send me the room, or a screenshot, and I'll fix it there.

**The fix I'd make:** replace the four lone oaks with a proper tree line (see B1 below). The hedge then has a wall of trees behind it instead of one cut-off blob. Also move the five urns and the fountain inside the hedge, or take them out.

## Where each map stands

**Mansion: about 3.5/10 on average.**
- **Best rooms:** hall and kids, 5/10.
- **Worst rooms, 2/10:**
  - library, cinema, garage, observatory, panic room, mirrors (too dark or empty);
  - the outside, which is an endless flat lawn.
- **Programmer art against Tripo models:** most rooms still show the web game's box furniture next to detailed Tripo pieces, which is a jarring mix. Examples: bookcases with no books, the piano as a black block, beds as boxes, no car in the garage.
- **Dark rooms:** cinema, games, library, observatory, panic and garage read as near black.
- **Materials:** normal maps are too strong (the hedge looks like dimpled plastic, and floors sparkle), the same stain blotches repeat on many floors, and plank bevels look like chocolate bars.
- **✓ Sky:**
  - The clouds are hard-edged flat slabs (`x12_terrace_out`, `x13`).
  - There is no visible sun.
- **✓ Outside:**
  - The lawn runs flat to the horizon with nothing on it: no wall, drive, fields, woods or hills.
  - The hedge is a flat green box.
  - From above, the house is a flat-roofed brick box. It doesn't read as a mansion.
- **Repeats:** every ground-floor room has the same glass well. Every upstairs room has the same four-pane skylight and glass floor panel, and the same diamond rug in different colours.
- **Bugs spotted:**
  - the fire pole stops short of the ceiling (play room);
  - the orrery's planets float with no stand (observatory);
  - the mirrors room has no visible mirrors;
  - ceiling fan blades and the foyer chandelier hang low enough to clip the first-person camera;
  - a red shape floats on the panic room's wall.

**Valley: about 3.5/10 on average.**
- **✓ Style clash:**
  - The Valley is 1v1's low-poly cartoon look: faceted rocks with drawn-on cracks, cone pines and puffball trees.
  - That broke the studio rule as worded then, "realistic premium look" (DESIGN.md §10). Next to the Mansion it looks like a different game.
  - *4 Dec: Pete reworded the rule to a fun, cartoony look made to a premium standard, so the cartoon look is right; the job is polish, not a rebuild.*
- **✓ The world's edge:** the cliff ring stands on an endless flat blue sea with a visible tiling grid. Beyond it is a flat haze (`vx01_aerial_south`).
- **Textures:**
  - Rock textures turn blocky and pixelated up close, and rock fills 40–70% of most frames.
  - The water has no depth colour.
  - The shoreline foam is a ring of round blotches.
  - The waterfall is one flat card with a hard top edge, and a rock slab cuts through it.
- **Bugs spotted:**
  - a dark box floats near the middle deck (`vperf_01`);
  - a large pale disc lies on the sand by the hut (`vperf_11`);
  - a pickup clips the barn ladder (`vperf_04`);
  - a lighter rectangle shows in the water round the lake island (`vperf_09`);
  - a black upright box stands near the south-west edge (`vx05`).
- **Frame rate:** 26–49 fps in the long open views (mid north, east–west, lake, meadow), against 87–97 in the enclosed ones.
  - East–west and meadow draw over a million triangles while showing mostly one rock, which suggests very little is being culled.
  - Re-measure without other Godot windows open before acting on this.

## How we get there

Ordered by how much each lifts the look for the effort.

### A. Quick wins (a day or two each, no new art)

1. **Lighting and post.**
   - Turn on SSAO and SSIL.
   - Use the AgX tonemapper with slightly less saturation.
   - Lift the ambient in the six dark rooms and soften the hot downlight spots.
   - Give the sun a visible disc and a little light through the fog.
2. **Sky.**
   - Use a proper sky with soft clouds, either a physical sky with a cloud layer or an HDRI, in place of the slab clouds.
   - Do the same on both maps.
3. **Material pass.**
   - Halve the normal-map strength on the hedges, floors and walls.
   - Take out the repeating stain blotches and soften the plank bevels.
   - Sharpen the Valley's low-res rock texture in its own drawn style (4 Dec: started with the cliffs' crack drawing).
4. **Bug sweep.** Fix the bugs listed above on both maps.
5. **Shot pipeline.**
   - Take the reference shots with `"bots": false`.
   - Re-aim the Valley perf spots that face a rock from 1 m or sit under the deck.
   - Without this, the before/after pictures for every step below can't be trusted.

### B. The world beyond the walls (the biggest single lift)

1. **Mansion estate.**
   - Put a deep belt of mixed trees behind the hedge on all four sides, with two or three heights and some overlap.
   - Make the hedge a real mesh with leaf cards and an uneven top.
   - Add a gravel drive to the front gate.
   - Put rolling fields and a distant tree line or village on the horizon.
   - Move the urns and the fountain inside the hedge.
   - Keep all of it scenery that casts no shadow, like the current oaks, to protect the frame rate.
   - This also fixes the "tree growing out of the hedge" look.
2. **Valley horizon.** Replace the sea slab with a ring of distant mountains, haze that thickens with distance, and the new sky.

### C. Hero art (weeks, Tripo or bought models)

1. **Furniture pass in every room, like phase 4's.**
   - Books on every shelf (library and study), the piano, beds, the dining table, clothes rails, trophies, an orrery stand, mirrors.
   - A car and garage door.
   - Real light fittings in place of flat discs.
   - Doors and frames on the bare openings.
2. **Mansion outside.**
   - Cornices, window surrounds and stone quoins on the brick box.
   - A grander front porch.
   - Parapet detail on the roof.
   - The roof stays flat and walkable because it's a play space.
3. **Ceilings and rugs.** Give each room its own ceiling (coffers or mouldings) and rug, so rooms stop looking alike above eye level.
4. **Valley art direction: decided 4 Dec, keep the cartoon look (DESIGN.md §9b).**
   - Pete then reworded the studio rule (§10): the whole game is fun and cartoony, made to a premium standard, not photoreal.
   - So no realistic rebuild: the work is sharper textures, cleaner materials and finish in each map's own style.

### D. Performance budget, alongside B and C

**Target:** 144 fps at High on the RTX 5060 laptop.
- **Valley:**
  - Use the cliff ring as an occluder.
  - Add visibility ranges (LOD) on trees, boulders and pebbles.
  - Stop grass, flowers and pebbles from casting shadows.
  - Shorten the sun's shadow distance.
  - Do this before adding denser grass.
- **Mansion:** re-bake the lighting after each room change (it's still owed for the gym and stair skirting).

### What "best ever" needs beyond the maps

These are not in this review's scope but count just as much:
- the first-person hands and weapon animation;
- the hit effects;
- footsteps and room sound;
- the characters.

A separate review of those, like this one, would be the next step.
