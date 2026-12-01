# Plan: Valley Estate, a small battle-royale map round the Mansion

**Status (1 Dec 2026): Pete chose to start with the Valley round the house; the arenas come later. Phase 1 (grey box) built as a dev-only map (`--map=valley`), waiting for Pete's look.** The game itself still has only The Mansion, with 8 players; the mode, player count and arenas (section 1) are still his to decide before the Valley becomes a real map.

**Order now (Pete, 1 Dec):** the Valley round the house first (phases 1–3 below), playable with no arenas; the arenas (phase 4) only after that.

Layout sketch: [`valley_estate_map.svg`](valley_estate_map.svg) (north up, 2 px = 1 m).

## The idea in one paragraph
A billionaire's estate in a mountain valley. The Mansion and its grounds stay exactly as they are and sit in the middle of a much wider Valley: 1v1's river, waterfall, mill, lake and island, rock masses, village, barn, boathouse and Spire are spread round the house in a ring of cliffs. Four gaps in the cliffs lead out to distinct arenas, each with its own way of fighting, all built from the same materials, light and sky. Around the outside, trails, a haul road and a railway join the arenas into a loop, so the map has no dead ends.

## 0. The size problem, and the answer
- 1v1's Valley is 120 × 100 m, and the Mansion's plot is 120 × 90 m. The house can't go "into the middle" of the Valley as built: it would fill it.
- **Proposal: grow the Valley round the house.** The basin inside the cliff ring becomes about 260 × 220 m, with the Mansion's plot (unchanged, 120 × 90 m) in the middle, leaving a band of 65–70 m of valley on every side.
- Whole map: about **480 × 440 m** (0.21 km²) including the outer arenas. At the run speed of 8.5 m/s that's about 55 s corner to corner and 30 s from the house to any arena. The vertical zips and a cable car make it faster.
- The Valley's features keep their own sizes (the Crown 7 m, the Spire 14 m, the cabins, the rope bridges 3.4 m wide). They are spread out with new meadow, woods and rock between them, rather than stretched.

## 1. Decisions for Pete (before anything is built)
1. **Mode.** Pick one:
   - (a) Collection on the big map: stars across the whole map and a shop in each district;
   - (b) a real battle royale: last one standing, with a shrinking zone that ends near the house;
   - (c) both, as two modes.

   Recommendation: (b) as a new mode, with the Mansion staying the Collection map. Collection needs everyone near the stars, and a map this size spreads 8 players too thin for it.
2. **Players.** 8 is locked. A small BR plays better with 16–24, but each extra bot costs frame rate (eight rigged characters is already the slowest part of the game; see Known issues). Recommendation: keep 8 for the first playable version, then measure 12 and 16.
3. **The Mansion as its own map.** Recommendation: keep it. "The Mansion" stays as now (side walls and lawns), and "Valley Estate" is a second map that reuses the same house.
4. **Which arenas, and in what order** (section 4). Recommendation: Rail Yard and Estate Village first, since both exist in 1v1 as Railed and Street Life. Then the Dam and the Quarry. The Lodge and the Lake Club come later, if at all.
5. **Terrain tool.** Recommendation: the Terrain3D add-on (free, open source: clipmap LOD, slope-based texture painting, holes for tunnels, collision). It is a compiled GDExtension, not GDScript, so it needs Pete's OK under CLAUDE.md. The fallback is our own chunked height mesh with `HeightMapShape3D`, which is simpler and uglier.

## 2. Making the house sit seamlessly in the Valley
- **A ha-ha instead of a fence.** Country estates use a sunken wall in a ditch: you see unbroken lawn running into the landscape, but there's a drop at the edge. The plot's boundary hedge and invisible side walls are replaced with one: a 1.6 m stone-faced drop on the outside, an easy jump down and a climb back up only at steps and ramps.
  - It keeps the Mansion's fighting space readable without a visible wall.
  - Bots get clear nav links at the steps.
- **The terrain meets the plot level.** The house stands on a slight rise (plot at +1.5 m), so the valley floor falls gently away on every side and the house is the landmark from anywhere in the basin.
- **The river frames the estate.**
  - It runs from the waterfall at the north cliff, past the mill, down the west side of the estate, into the lake in front of the house, then east out through the cave.
  - The drive crosses the lake on a stone causeway with the island beside it.
  - Two footbridges cross the river at the back and at the west side, so it's never a wall.
- **The side lawns open up.**
  - The east and west sides of the house, closed today, become formal gardens: clipped hedges and urn topiary (already made in phase 4), and gravel paths out to the ha-ha.
  - The four cash-in shops move or go, depending on the mode.
- **Shared materials.** The Mansion's red brick and pale stone trims appear at the estate's own buildings: gatehouse, boathouse, bridges, and dam control house. The Valley's honey timber, cream zip rings and banded rock stay in the wild parts, and the two meet at the ha-ha's stone face.
- **One sky and one sun** across the whole map. The house keeps its baked lighting (interior and walls); outdoors is lit live by the sun.

## 3. The Valley ring (1v1's Valley, re-placed)
| Where (sketch) | What | From 1v1 |
|---|---|---|
| North cliff | waterfall, plunge pool, mill with turning wheel | as is |
| West | the Crown, west rise and rocks, the high route along the cliff with the two rope bridges | as is, spread along the longer cliff |
| East | the village of five coloured cabins, the red barn with its loft (white ladder), on the sand terrace | as is |
| South, in front of the house | lake with the rock island, stepping stones, boathouse on stilts | lake bigger, island kept |
| South-east | the Spire (sandstone, 14 m, red flag) at the head of the drive | as is: the map's landmark from everywhere |
| South-west | lookout hill, lakeside rocks | as is |
| Throughout | the four big outcrops, lift ziplines and cross ziplines (wood kit), trees that fall when shot, grass, flowers | more outcrops to fill the bigger floor |

In 1v1 the cliffs, trees and lookout platforms outside the edge are darker and duller than the rock you can climb, so you can see what's out of bounds. That rule stays.

**Pete's changes to 1v1's Valley pieces (1 Dec):**
- Nobody sinks into the rocks: every rock's collider follows its look (1v1's rocks look bigger than their colliders, so characters melt into them).
- Fewer huts in the village group, bigger, each with two doors (opposite ends) so they're easy to get in and out of. Grey box: three cabins of 11 × 8 m instead of five.
- The tops of the rocks you zip up to get a wooden fence along a couple of sides, for cover. Grey box: two outcrops with a vertical zip up the face towards the house and a fence along that face (open where the zip sets you down) and the side beside it.

## 4. Arenas beyond the cliffs (concepts)
Each arena is about 100–150 m across, has its own fighting style, and connects to the basin through one choke point and to its neighbours on the outer loop. They keep the same premium, realistic look: real materials, no toy colours, white ladders, and red spray for hits.

1. **The Rail Yard** (east, through a rail tunnel beside the river cave). This is 1v1's Railed:
   - two live lines, with a freight train every half minute or so;
   - goods and engine sheds with roof zips;
   - containers.

   **Fighting:** mid-range, with trains as moving cover that cuts sight lines and a hazard on the tracks. The line carries on south to a station at the Estate Village, which is the outer loop's south-east side.
2. **Estate Village** (south, through the gatehouse at the valley mouth). This is 1v1's Street Life reworked:
   - the estate's own little village (a clinic in place of the hospital, homes with front yards, a shop row, the station);
   - a road with parked cars;
   - the gatehouse and the main gates up the drive.

   **Fighting:** close, house to house and across the street. This is the drop-in that feels most like a BR town.
3. **The Dam** (north, above the waterfall; up a stair path cut in the cliff, with a lift zip beside the falls):
   - a concrete arch dam with a long crest walkway;
   - the spillway that feeds the waterfall;
   - a turbine hall inside (gantries, pipes, big machines).

   **Fighting:** long sight lines on the crest, close quarters inside, and a high view over the house. Being able to see the basin makes it a sniper's perch, so the crest needs cover.
4. **The Quarry** (north-west, through a cliff pass). This is where the house's stone came from:
   - stepped benches cut into the rock, joined by ramps and vertical zips (steel kit);
   - a tower crane;
   - a crusher house and conveyor, and a haul road out to the Dam.

   **Fighting:** vertical, with shots across the pit and fights for the high benches.
5. *Later or optional:* **Mountain Lodge** (north-east high ground): a glass-and-timber lodge reached by a cable car from the village, with a cable car ride that can be shot at.
6. *Later or optional:* **Lake Club** (south-west): a timber beach club on a second lake. Beach Please's layout without the tiki look.

**Not proposed:** Sky High and Lagoon (they don't fit a mountain valley), and The House (the Mansion already covers houses).

## 5. How it gets built (Godot)
- **Porting the 1v1 pieces.** Use the same route as the Mansion:
  - export each 1v1 map's geometry from the web game to glTF, with a layout JSON (colliders, zips, spawns, ladders, water);
  - then rebuild the look in Godot (Tripo props, Godot materials, our water and sky shaders).

  The Valley's ground is generated by one height function in `valleyMap()` (1v1 `index.html`). Port that function to a tool that writes a 16-bit heightmap, then shape the bigger basin round the house by hand.
- **Districts as scenes.** `level/valley_estate/` holds the terrain and basin, and one scene per arena. Each scene has its own layout JSON, nav region, lights and reference shots, so arenas can be built, tested and switched off one at a time.
- **Frame rate**. This is the biggest risk. The lawns and kitchen already run at 85–100 fps on High against the 120 budget, and the Mansion will now be seen from much further away. Needed before or alongside:
  - merge the house's static meshes per room (already open in Known issues);
  - occluders, so the house hides what's behind it and cliffs hide the arenas;
  - visibility ranges with merged low-detail versions of each district for distance;
  - `MultiMesh` for trees, rocks and grass;
  - shadows only near the camera.

  Add reference spots per district to the 33 in `autotest.json`, with the same 120 fps rule.
- **Lighting.**
  - The house keeps its lightmap.
  - The terrain and arenas use the live sun with cascaded shadows, sky ambient and ambient occlusion.
  - Arena interiors (turbine hall, sheds, village houses) get their own small bakes.
- **Bots.**
  - Navigation is baked per district and joined with links: zips, tunnels, cable car, ha-ha steps.
  - Their explore spots and roof checks become district-aware.
  - In BR mode they also know the zone and move in ahead of it.
  - The `bots_match` autotest gets a whole-map version (time in each district, nobody stuck).
- **HUD.** The minimap zooms out with speed, and a full map opens on M. It shows districts, the zone in BR, and shops in Collection.
- **Sound.** Each district gets its own ambience (waterfall, river, trains, the dam's hum, village birds), and the existing wall muffling also works through cliffs.

## 6. Phases (each ends with preview images for Pete before pushing)
0. **Decisions** (section 1). DESIGN.md gets the agreed rules, and this plan's status moves on.
1. **Grey box. Built 1 Dec (`level/valley.gd`, run with `--map=valley`), waiting for Pete.**
   - The terrain basin (260 × 220 m inside the cliffs) with the house dropped in unchanged.
   - River, lake and plunge pool as one flat water level; a flat waterfall sheet.
   - The cliff ring, closed for now (its gaps come with the arenas).
   - The ha-ha with a ramp in the middle of each side, and the side lawns opened.
   - 1v1's Valley pieces as labelled grey blocks, with Pete's changes (section 3).
   - Measured: front lawn to any landmark 4–18 s at run speed, across the valley 24–29 s; bots explore it; looking at the house from the valley runs at 28–37 fps (DESIGN.md Known issues), so the house's frame-rate work moves up to phase 3.
2. **Valley port.** Export from 1v1 and re-place everything round the estate: water, waterfall, rope bridges, zips and village.
3. **Estate integration.** The ha-ha, gardens, causeway, bridges and the drive to the gatehouse; materials matched; first frame-rate pass.
4. **Arenas, one at a time.** Each goes grey box → preview → art → frame rate. The recommended order is Rail Yard, Estate Village, Dam, Quarry.
5. **The mode.**
   - BR: the zone, spawns or drop-in, end of match and results.
   - Or Collection: stars across the map and district shops.
   - Bots, the full map screen and the HUD for either.
6. **Frame-rate and polish pass** at every reference spot, followed by Pete's playtest.

## 7. Risks
- **Frame rate.** The Mansion is already CPU-bound from its lawns, and opening the view makes that worse. Phase 1 measures it before any art goes in.
- **Pace with 8 players.** A 480 m map may feel empty without a zone or more players. Phase 1's bot runs show this early.
- **Art volume.** Five arenas of Tripo props mean many credits. Each arena's shortlist goes to Pete with its cost first, as in phase 4.
- **Scope.** This is bigger than any phase so far. Keeping arenas as separate scenes means the map is playable after phase 3 with no arenas at all.
