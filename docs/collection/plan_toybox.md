# Plan: Toybox, the fourth map

**Status (19 Dec 2026): phases 1 to 6 done: the grey box is built and plays in every mode with bots (`--map=toybox`; hidden from players), its rides run (two trains, the truck's bed, the biplane; section 13), its four toys that harm are in (the truck's front, the robot, three jack-in-the-boxes, the marbles; section 14), its room and furniture are dressed (section 15), so are its toys and hidden places (section 16), and it has its life and sound (clockwork mice, dust bunnies, a mobile, a windmill, a clock, the curtains, dust in the sun, a music box whose stand carries you round; the trains' wheels and whistles, the biplane's hum, birdsong, footsteps on cardboard, bricks and bedding; section 17). Numbers are in sections 12 to 17 and DESIGN.md's Decision log. Before phase 5 the drawing cost was cut (19 Dec, Pete: "Cut cost first"): the sun through the window is drawn by the room's shader in place of a spot light with shadows, and only the big dressing casts shadows. Still owed: the frame-rate run with bots on an idle graphics card (not measured since the cost cut: another session's game was on the card all day). Phase 7, modes and menus, is next.**

Pete, 18 Dec: "Let's go with Toybox, start putting together a solid concept to build including: Clear identified areas to snipe/fight from. Hidden sections To explore. Moving toys. Multiple big toys that can harm you. Multi levels (we should have the highest points in the game too for this one. Vehicles to ride (train etc)". And the same day: "We must ensure the FPS is top, it fits the same style as previous levels and we keep all of the movement/smoothing options we've already discovered and implemented too".

Pictures:
- The layout, first pass: [toybox_layout.jpg](../screenshots/toybox/toybox_layout.jpg). How high you can stand: [toybox_heights.jpg](../screenshots/toybox/toybox_heights.jpg).
- Concept pictures (mood only, more painterly and more orange than the game will be; the layout here is the plan, not the pictures): [the room](../screenshots/toybox/concept_overview.jpg), [the castle from the rug](../screenshots/toybox/concept_castle.jpg), [the desk](../screenshots/toybox/concept_desk.jpg). All twelve pictures of the 18 Dec pitches are in Pete's Figma file "Collection - map concepts".

## The idea in one paragraph
You are the size of a toy figure (7.5 cm) in a child's bedroom on a sunny afternoon. The floorboards and the rug are the ground, the furniture is the landscape, and the toys are the buildings, the rides and the dangers. A brick castle stands on the rug in the middle; the bed is a range of soft hills with a dark den underneath; the desk, the bookcase and the wardrobe are cliffs with flat tops you fight from, and the wardrobe's top is the highest place in the game. A train runs round the whole room, a biplane circles overhead on its string, and four big toys can hurt you if you get in their way.

## Three rules for the whole build (Pete, 18 Dec)
These come before anything else in this plan. Each phase is checked against all three before it is pushed.

1. **Top frame rate.** The game's budget (DESIGN.md, Performance budget) holds here as on every map: High at 120 fps or more at every reference spot, Medium at 60 on a mid-range card. Toybox gets 12 reference spots in the shot run. The grey box is measured with 8 bots before any art goes on, and no phase may land a spot under 120. Section 7 says how.
2. **The same style as the other maps.** DESIGN.md §10 applies in full: fun and cartoony to a premium standard, not photoreal; the twelve master colours (`level/palette.gd`) for everything that plays one of their parts (the floor and furniture are the light and dark wood, the walls the plaster); white ladders; red spray and mist for hits; shaped effects, no confetti; one-hit upright glass; the ink line on characters only. Toys keep bright colours of their own, as the Mansion's rooms do. Built with the shared finishes (`level/materials.gd` `kit()`), so a wooden block here is the same wood as a Valley hut.
3. **Every movement and smoothing feature kept.** Nothing in `fighter/fighter.gd` changes for this map. The map is built to the rules those features need, and the existing movement checks are run on it. Section 6 lists them.

## What doesn't change
- Collection's rules and every (Pete) value; 8 players; the characters, guns, gadgets and bots.
- Every mode plays on it (§13): Collection (Star Hunt), King of the Hill, Hide & Seek, Sniper Splat!.
- No fall damage, as on every map: you can jump from any height.
- Doorways people use are 2.6 m wide or more (Pete, 13 Dec, the Cove's rule).

## 1. Decisions for Pete (before anything is built)
**Answered 18 Dec: Pete took the recommendation on all seven ("Yes, all seven").**

1. **How small you are, and the room's size.** Recommendation: you are 7.5 cm tall (the room is 30 times life size), which makes a 5 × 4.3 m bedroom 150 × 130 m, the Valley's and the Cove's size (corner to corner about 23 s at a run). Smaller players would make a bigger, emptier room.
2. **The highest point.** Recommendation: the wardrobe's top at 48 m, with the wall shelf (42 m), the bookcase (39 m) and the desk lamp (36 m) under it. The highest place today is the Cove's lighthouse gallery at about 30 m (the Valley's rock tops are 16 m, the Mansion's roof 11 m). Every high place is reached by a fast way up (a zip, a balloon, the biplane), never a long ladder: a 48 m ladder would take 24 s.
3. **The toys that harm.** Recommendation: four (section 4): the monster truck, the wind-up robot, three jack-in-the-boxes and the giant marbles. A fifth, a spinning top that wanders the floor, is kept back in case the floor plays too safe. Their numbers are mine, to tune. A toy's elimination shows as the toy's in the kill feed, as the dragon's burn does, and nobody scores it.
4. **Vehicles.** Recommendation: you ride, you don't drive. The train, the biplane and the truck's back carry you on their own routes, as the Cove's boats do. Bots can use them as they use the boats. A car you steer yourself is a new system (controls, a camera, bots that drive, guns from a seat): it goes in the Parking lot unless you want it in this map.
5. **Time of day.** Recommendation: a fixed sunny late afternoon, with the sun through the window, the desk lamp on, and the den under the bed dark with fairy lights. A night version ("lights out": the lamp, fairy lights and glow-in-the-dark stars on the ceiling) is a good second look for later, not a second map to build now.
6. **How it's made.** Recommendation: in code, like the Cove (the 1 Dec rule). Toys suit it: bricks, blocks, books, boxes and wheels are simple shapes. If a code-built toy doesn't please (the robot is the likeliest), a short Tripo shortlist goes to you with its cost first, as with the Valley's dragon.
7. **The name.** Recommendation: "Toybox". Others: "The Playroom", "Bedtime".

## 2. Layout
North is the window wall. Numbers are the first pass; the grey box settles them. Heights are the tops you stand on.

| Where | What | Heights | Fighting |
|---|---|---|---|
| **Middle: the rug and the brick castle** | A round rug 50 m across with a castle of chunky building bricks in its middle: a courtyard, walls with a walkway, four towers, a keep, gates north and south, a dungeon under the keep | walls 9 m, keep 15 m, towers 18 m | The centre of every fight. Close inside, mid-range from the walls, and seen from every high place |
| **North-west: the bed** | A bed along the west wall: duvet hills, a pillow fort at the head, the headboard as a ledge. Underneath, the den | duvet 15–19 m, pillow fort 26 m, headboard 30 m; the den's roof is 9 m up | Rolling soft ground with dips to drop into; the den is dark and close |
| **North: the box fort and the windowsill** | A fort of cardboard boxes on two floors with flap doors and a tube tunnel; behind it the windowsill with plant pots, between the curtains | fort roof 15 m, sill 27 m | The fort is a maze for close fights; the sill is a long ledge that looks over the whole north floor |
| **North-east: the desk** | A desk along the east wall with a sketchbook, a pencil pot, a stack of books, a snow globe and the lamp. A chair beside it is the steps up. Its drawers are pulled out like a staircase. Under it, open leg room | chair seat 13 m, desk 22 m, lamp 36 m | A wide plateau with cover, and a covered arena underneath |
| **East: the marble run** | A tall tower of spiral chutes. You ride its slide down. Its marbles roll out along the lane across the floor | 30 m | The quick way down from the desk side, in the open |
| **South-east: the bookcase** | Four shelves of books stepped like ledges, a book tunnel behind one row | shelves at 10, 20 and 30 m, top 39 m | Ledge to ledge, with cover at every step |
| **South: the wardrobe** | A wardrobe with its door ajar. Inside: hanging coats, a hill of shoes, hat boxes, a shelf. On top: a suitcase and a toy rocket | inside shelf 36 m, top 48 m | The top is the highest perch in the game. Inside is the darkest, closest place on the map |
| **South: the dollhouse** | A three-floor dollhouse with its front open, small stairs inside, an attic and a roof | floors at 0, 9 and 18 m, roof 27 m | Room to room, the Mansion in small |
| **South-west: the toy chest and the rocking horse** | An open chest with a pit of small toys inside; a rocking horse beside it that rocks when you run along it | chest rim 13 m, horse 12 m | A pit to drop into and climb out of; the horse is a see-saw |
| **The floor** | Floorboards with blocks, a ball, pencils, a slipper and a skateboard lying about as cover | 0 m | Fast and exposed. The train, the truck, the robot and the marbles all work here |

**Ways up and across** (every one a bot link too):
As built in the grey box (18 Dec; the first pass had more ladders, and long ladders became zips, which bots ride both ways):
- White toy ladders: only the castle's four towers, from the wall-walk to their tops. Stairs everywhere else: the castle's walls, the duvet, the pillow fort and headboard, the box fort, the chair's books, the bookcase's books shelf to shelf, the dollhouse's three flights.
- Thirteen zips straight up (the game's own, 11 m/s), each a cord, a string or a bunch of balloons: two up the keep, the bed's cord, the shelf's balloons (the bed's blanket, 22 m, up to the wall shelf), two curtain cords to the windowsill, the chair's seat up to the top of its back, the desk's cord, the marble run's cord, the bookcase's balloons, the wardrobe's balloons (floor to its inside shelf), the kite string (inside shelf to the wardrobe's top) and the toy chest's cord.
- Three zips across, one way: the lamp's shade down to the marble run, the bunting from the bookcase's top down to the desk, the ribbon from the wardrobe's top down to the keep (the fast way back into the fight).
- The chair to the desk; books and the lamp's arm up to its shade; the drawer pulled out under the desk.
- The marble run's slide and the hanging blanket at the bed's side: both slides down, like the Cove's slipway.
- A bouncy rubber ball east of the castle onto its wall; three launch pads: the floor onto the bed's foot, onto the toy chest, and onto the rocking horse.
- The rides (section 4): phase 2.

## 3. Where to snipe, where to fight, where to hide

**Sniping perches.** Each one has a named counter, so none is safe for long.

| | Perch | Height | Sees | Way up | Counter |
|---|---|---|---|---|---|
| A | Wardrobe top | 48 m | The whole room but the den, the desk's underside and the insides | The kite-string zip inside; the biplane | Little cover (a suitcase, the rocket). Seen from B, C and D. The zip brings people up behind you. Stars up here come as two |
| B | Wall shelf over the bed | 42 m | The bed, the fort, the rug, the north floor | Balloons from the pillow fort; the biplane | A narrow ledge with three trophies for cover; seen from A and D |
| C | Bookcase top | 39 m | The rug, the truck's road, the wardrobe's front, the south floor | Balloons; up the shelves | Seen from A; the bunting zip is its only fast way off |
| D | Desk lamp's shade | 36 m | The desk, the north floor, the rug | The ruler and the lamp's arm | One way up, and you stand lit by the lamp |
| E | Headboard | 30 m | The bed, the fort, the rug's north side | From the pillow fort | Open along its length from the windowsill |
| F | Windowsill | 27 m | The north floor, the fort's roof, the desk | A white ladder up the radiator; the curtains' foot | Plant pots are the only cover; open to B and D |
| G | Dollhouse roof | 27 m | The south floor, the rug, the toy chest | A white ladder; the attic hatch | Under the wardrobe top's eye |
| H | Castle towers | 18 m | The rug and the floor all round | Ladders inside the walls | Every higher perch looks down on them; they're for holding the middle, not for hiding |

**Fighting areas.** Close: the castle's courtyard and dungeon, the box fort, the dollhouse, the den, inside the wardrobe, under the desk. Mid-range: the castle walls, the bed's hills, the desk top, the bookcase's shelves. Long: the open floor and perch to perch.

**Hidden places to explore.** Each has two ways in or out, so none is a trap, and each is a star and weapon spot.
1. **The den under the bed.** The whole of the bed's underside: dark, lit by a string of fairy lights, with shoeboxes, a lost slipper, dust bunnies that drift, and the train's tunnel through it. Open along the bed's east side and at its foot.
2. **The mouse tunnel.** A mouse hole in the skirting board by the door. The tunnel runs inside the south wall and comes out through a knothole in the back of the toy chest and through a gap at the back of the wardrobe.
3. **Inside the wardrobe.** A forest of hanging coats, pockets you can stand in, the hill of shoes, a hat box with its lid off.
4. **The bottom desk drawer.** Pulled out a little: you crouch in through the gap to a stationery cave lit by a small torch, and out through the drawer's missing back panel to under the desk.
5. **The book tunnel.** A row of books on the bookcase leans, leaving a passage behind it; one fat book is hollow, with a room inside.
6. **The toy chest's pit.** Inside the chest, a pit of small toys you wade through (the Mansion's ball pit). In by the ladder over the rim, out by the knothole.
7. **The castle's dungeon.** A trapdoor in the keep's floor down to a brick cellar, with a low gate out to the courtyard.
8. **Inside the pillow fort.** Cushion tunnels under a blanket roof, with a way out onto the headboard.

## 4. Things that move

**Vehicles you ride.** Each is a moving floor on its own route, as the Cove's boats are (`boats/boat.gd`): it carries whoever stands on it, and shots from it and at it work as anywhere.
- **The train.** A wooden engine and three open wagons on a loop of the whole room, about 400 m: under the bed, through the box fort, under the chair and the desk, past the marble run and the bookcase, along the wardrobe and the dollhouse, and round. Four stations, where it stops for 5 s: Under-Bed, Fort, Desk and Castle Halt. About 6 m/s, so a lap takes about 90 s; two trains half a lap apart mean one comes by every 45 s. The wagons' floors are low enough to run straight onto. The engine pushes you off the track and does no harm. It whistles before each station.
  *As built (phase 2, section 13):* 390 m and 97 s a lap, a train every 48 s. East along the north wall through the box fort's two south rooms, south down the east side past the desk and the bookcase, west along the rug's south edge (not right along the wardrobe and the dollhouse: too much stands there), north under the bed.
- **The biplane.** A toy biplane hanging on a string from a hook in the ceiling, flying a slow circle of the room that climbs and dips between 36 and 50 m. You stand on its wings. It passes close enough to step off at the wall shelf and the wardrobe's top, and close to the windowsill's curtain rail. One lap is about 40 s. It's the most exposed place on the map.
  *As built:* 36.4 to 49.1 m, a lap 53 s: 9.5 m/s round the room, slowing to 3.5 m/s along the wall shelf and the wardrobe's top with its wing tip level with each, so you can walk on and off. It doesn't pass the windowsill.
- **The monster truck's back.** The truck that harms (below) has a flat load bed. Jump onto it from a block as it passes and it carries you round its road at 12 m/s.
  *As built:* its road is a 93 m loop on the floor east of the rug, inside the train's loop (they never cross), a lap 15.8 s with 6 s at its charger. A block stands beside the charger, level with the bed: walk on from it, or jump up from the road. Its front moves you aside with no harm until phase 3.
- **Balloons.** The three bunches under "Ways up": hold the string and rise.

**Big toys that harm you.** Each is seen and heard well before it hits, each has a safe time, and bots keep clear of each (`escape_for()`, the hook the dragon uses).

| Toy | Where | What it does | The tell | Harm (mine, to tune) |
|---|---|---|---|---|
| **The monster truck** | A road of sticky tape on the south-east floor, between the rug, the bookcase and the wardrobe | Laps its road at 12 m/s (faster than you run), then sits at its charger for 6 s every lap | Its engine, its headlights on the floor ahead of it | Its front knocks you flying: 60. Its sides and back do nothing |
| **The wind-up robot** | A line between the bed and the rug, the door end to the bed's foot | A tin robot 12 m tall walks its line at 3 m/s and stamps. After 40 s it runs down and stands still for 15 s while its key turns back | Its footsteps shake the view near it; its eyes go from green to red a second before a stamp | A stamp hits everyone within 4 m of its foot: 35 and a push away. Run down, it's safe, and its head and shoulders are a perch |
| **Jack-in-the-boxes (three)** | At three pinch points: the den's south entrance, the wardrobe's door, the corner by the bookcase | A closed box plays its tune as you come near, and 2.5 s later the lid flies open and a boxing glove punches out. It closes after 3 s and can go again after 12 s | The music box tune, getting faster; the lid rattling | The glove: 40 and it throws you 15 m. It's also a jump you can choose to take: stand on the lid and it throws you up onto the nearest high place, unhurt |
| **The giant marbles** | The lane from the marble run across the north floor to a sock at the bed's side | Every 30 s three glass marbles as tall as you roll down the tower and along the lane, one after another | A rumble as they drop through the tower (about 4 s before they reach the floor); the lane is a wooden gutter you can see | Each: 50 and it knocks you down. Jump them or step out of the gutter |

*As built (phase 3, section 14):* the numbers above, with these differences. **The truck** harms only at 5 m/s or more (pulling away from its charger it moves you aside) and throws you about 11 m. **The robot's** line is west of the rug at x -29, 44 m long; it stamps after every three steps, a red ring on the floor shows the stamp's reach while its foot is up, and its shoulders are reached with a running double jump off the mattress. **The jack-in-the-boxes** throw you about 20 m; the lid throws you onto the mattress (the den's), the wardrobe's top (the wardrobe's) and the bookcase's first shelf; the bookcase's stands north of the balloons facing south, not at their foot (the balloons lifted you out of the punch). **A marble** throws you out of the lane; it doesn't put you in the downed state. The lane is 77 m, drawn only, and the marbles roll at 11 m/s.

**Toys that move and do no harm** (for a room that feels alive):
- Three clockwork mice that scurry along the skirting boards and scatter when you come close (the Cove's crabs).
- The rocking horse, which tips as you run along its back; the rubber ball, which squashes when you land on it.
- A music box ballerina on the desk: her stand turns, a floor that carries you round.
- A mobile of a moon and stars turning over the bed; the curtains breathing at the open window; the fairy lights twinkling; the lamp's shade swaying a little when someone lands on it.
- Dust in the sunbeams and drifting dust bunnies in the den (`level/ambient.gd`); a paper windmill in the pencil pot turning.

## 5. Look and sound
- **Scale is the look.** What sells being small is big familiar detail: wide floorboards with their grain and gaps, the rug's thick woolly loops, stitching on the duvet, the studs on the bricks, pencil wood and lead, the print on a book's spine (no real words or brands). All drawn in code in the kit's finishes.
- **Palette.** Floor and furniture from the master wood colours, walls the plaster, the rug and bedding in the blues of the concept, toys in clean primaries (red, yellow, blue, green) plus the stars' gold kept for stars alone (the 18 Dec review's note G7).
- **Light.** One warm sun through the window, the desk lamp's pool on the desk, fairy lights under the bed and in the pillow fort, a soft bounce from the floor. The den and the inside of the wardrobe are properly dark, with lights of their own to steer by.
- **Outside the room.** The window shows sky and treetops, the door shows a bright strip of landing. Both are out of bounds; the gap under the door is too low to get through.
- **Sound.** A quiet house: a clock ticking, birds outside the window, the train's wheels and whistle, the plane's hum, the truck's engine, the robot's clockwork and stamps, the jack-in-the-box tune, marbles rumbling. Footsteps: the existing wood and carpet, plus new ones for cardboard, plastic bricks and bedding (made by `tools/sfx_synth/make_sfx.py`).

## 6. Movement: what the map must respect
Nothing in the fighter changes. These are the rules the map is built to, from what's already in the game:
- **Steps you run up:** anything up to 0.55 m with standing room on top, with the view and body eased over about 0.2 s. So kerbs, book edges, wagon floors, the rug's edge and brick studs are either under 0.55 m or tall enough to be a wall. Nothing in between at shin height.
- **Pull-ups onto ledges** (`climb_help`): on for this map, with ledges given clean square edges so the pull-up finds them.
- **Sliding round the edges you clip:** corners are either square and clean or clearly rounded, with no thin lips or part-height slivers to catch on; `move_sweep`'s "edges" run finds any that snag.
- **Slopes:** the duvet, the blanket, the lamp's arm and the books' ramps stay under the map's walk-up angle; the slides are over it on purpose.
- **Head room and width:** you are 2.25 m tall. Every tunnel, drawer and passage is at least 3.2 m high and 2.6 m wide, so the third-person camera and a held weapon behave as they do in the Mansion's doorways.
- **Ladders, zips and pads** are the game's own, so the zip's ring, the ladder's hold and jump-off, and the pads' arcs are unchanged.
- **Moving floors** (the train, the plane, the truck, the ballerina) carry you the way the boats and the rope bridges' planks do.
- **Checks run on it every phase:** `move_sweep` (true, "both" and "edges") with no stuck spots and no snags, plus a new "toybox_ways" check that rides every way up and every ride, as "valley_ways" and "mansion" do. And it is played through the editor bridge before each push.

## 7. Frame rate: how it stays on top
A closed room is the cheapest kind of map this game has had: no horizon, no sea, no ground shader, no grass or trees, and big solid things that hide what's behind them.
- **Measured first.** The grey box, with 8 bots and every moving toy running, goes through the shot run (12 spots: the middle of the rug, each perch, the den, inside the wardrobe, under the desk, the floor's four corners) and `tools/profile/prof.gd` before any art. If the grey box isn't comfortably over 120, the layout changes then, not later.
- **Lighting is the main choice.** The room and furniture never move, so its light can be baked as the Mansion's is (the cheapest at run time), with the moving toys and the players lit live. The grey box measures baked light against the Valley's live bounce light and the plan takes the faster one that looks right.
- **Few live shadows.** The sun and the desk lamp cast shadows. The fairy lights, the toys' lights and the torch don't.
- **Hiding what you can't see.** The bed, the wardrobe, the desk and the walls are occluders, so the den, the wardrobe's inside, the drawer, the dungeon and the dollhouse's rooms aren't drawn from outside. Small dressing has a visibility range.
- **Few draw calls.** One merged mesh per finish (the Cove's kit does this); bricks, blocks, books, pencils and marbles as MultiMesh.
- **Cheap moving parts.** About ten moving bodies in all, each a few boxes for collision, moved in the map's one `tick()`. The bots' map is baked once; the rides are links on it, as the boats are. The game's limit is its main processor thread (the 8 Dec profile), so nothing here adds per-frame script work that scales with the room.
- **Pictures compressed** from the start (the 18 Dec review's T1), so the map adds little video memory.
- **No hitches.** The hitch probe (`"hitch_probe": true`) is run on a whole bot match, and whatever it names (a shader built late, nodes added mid-match) is fixed before the phase is pushed.

## 8. Modes
- **Collection (Star Hunt):** stars on all three kinds of spot (floor, inside, tops). A star on the wardrobe's top or the wall shelf always comes as two (the Valley's perches' rule). Four shops, one open at a time and moving as on the other maps: by the castle's south gate, on the desk, on the bed's foot, in front of the dollhouse. 12 spawns round the walls, facing the rug.
- **King of the Hill:** the crown's stand is the castle's keep.
- **Hide & Seek:** the jail stands on the rug just west of the castle (the game's own rule: the open ground nearest the crown's stand; the courtyard, the first idea, shut the south gate to bots). The room is full of places, and the cloth covers fit as socks, flannels and blankets.
- **Sniper Splat!:** nothing special needed; paint shows well on the toys.

## 9. How it gets built (Godot)
- One more entry in `level/maps.gd` and a builder, `level/toybox.gd`, supplying what the game asks a map for (the list at the top of `maps.gd`). No change to the map interface is expected.
- The room and furniture with the Cove's kit (`level/cove_kit.gd`: boxes, stairs, walls with openings, round shapes, one merged mesh per finish). If Toybox needs more than the kit has, the kit grows; the Cove is another session's map, so its own files are left alone.
- New pieces, each in its own folder and reusable: `toys/train.gd`, `toys/biplane.gd`, `toys/truck.gd`, `toys/robot.gd`, `toys/jack_box.gd`, `toys/marbles.gd`. The rides start from the boat's moving-floor code.
- Reused as they are: zips, ladders, launch pads, the bouncy tyres' code, the ball pit, the shop kiosk and cone, crates, glass, the cloth covers, ambient dust.
- Bots: the navmesh baked once; links for every ladder, zip, balloon, pad, slide and ride; `escape_for()` for the four toys; a whole bot match per mode, with the time bots spend in each area and on each perch measured, and nobody stuck.

## 10. Phases (each ends with preview pictures for Pete before pushing)
0. **Decisions** (section 1). DESIGN.md gets a §9d with what's agreed. **Done 18 Dec.**
1. **Grey box. Done 18 Dec (section 12).** The room, every piece of furniture and big toy as plain blocks, every way up, spawns, spots, shops, the crown's stand, the bots' map. Playable in every mode with bots. Measured: frame rate at the 12 spots, walk and ride times between areas, what each perch sees, where bots spend their time.
2. **Rides. Done 18 Dec (section 13).** The train, the biplane, the balloons, the truck as a ride; bots using them.
3. **Toys that harm. Done 18 Dec (section 14).** The truck's front, the robot, the jack-in-the-boxes, the marbles; their tells, sounds, the kill feed, bots keeping clear.
4. **Art: the room and furniture. Done 19 Dec (section 15).** Floor, walls, window, bed and bedding, desk, bookcase, wardrobe, light.
5. **Art: the toys and the hidden places. Done 19 Dec (section 16).** The castle, the fort, the dollhouse, the chest, the marble run, the rides and the four dangers; the den, the mouse tunnel and the rest.
6. **Life and sound. Done 19 Dec (section 17).** The harmless moving toys, dust, every sound, the new footsteps.
7. **Modes and menus.** Start-screen stills, loading pictures and captions, tips, the minimap, Next map's cycle with four maps.
8. **Frame rate and polish** at every spot, an independent review as the Cove had, then Pete's playtest.

## 11. Risks
- **Reading the scale.** If the detail is thin it looks like a normal-sized room of plain blocks. The floor, the rug and the castle are done first in phase 4 and shown before the rest.
- **Height.** A 48 m perch over a 150 m room could rule the match. The counters in section 3 are the answer, and the grey box measures what each perch really sees and how long anyone survives there against bots.
- **Bots on many levels and moving rides.** More links than any map so far. The boats' way of doing it works on the Cove; the grey box and phase 2 each end with a whole bot match.
- **Tight places and the camera.** The den, drawer, tunnels and dungeon are where a third-person camera and a held weapon misbehave. The sizes in section 6 are the guard, and `move_sweep` plus live play are the check.
- **Art volume in code.** A room full of toys is a lot to draw. The kit and MultiMesh make the repeats cheap; the robot, the train and the biplane are the three pieces that need the most care.

## 12. Phase 1 results (18 Dec)
The grey box is `collection/level/toybox.gd`. What changed from this plan while building it, and what was measured, is in DESIGN.md's Decision log (18 Dec, "Toybox's grey box"). In short:
- **Bots:** their map reaches every star spot but the one under Hide & Seek's jail; nobody stuck in Star Hunt, King of the Hill or Sniper Splat! matches; matches run like the Valley's, slower than the Mansion's.
- **Movement:** `move_sweep` true, "both" and "edges" are clean. The "toybox_ways" check (section 6) was not written in phase 1: every way was played by hand instead. Phase 2 wrote it, for the rides (section 13).
- **Frame rate:** not shown against the 120 rule yet (the PC was busy); no slower than the Mansion in the same minutes. The wardrobe's top and the windowsill were the two slow spots in the one quiet run.
- **Perches:** none sees more than 55% of the open floor or 29% of the indoor spots; bots spent under 5% of their time on any of them.
- **The parachute** (added to the game the same day) opens off every high place: from the wardrobe's top you glide most of the way across the room. Section 3's counters to the high perches should be read again with that in mind before phase 2.
- **Pictures:** `docs/screenshots/toybox/greybox_*.jpg`.

## 13. Phase 2 results (18 Dec)
The rides are `collection/toys/` (train.gd, truck.gd, biplane.gd on toy_track.gd and toy_parts.gd), placed by `level/toybox.gd`. What changed from section 4 is noted there under each ride and in DESIGN.md's Decision log (18 Dec, "Toybox's rides"). In short:
- **Built:** two trains (390 m loop, a lap 97 s, four stations, one by every 48 s), the truck on a 93 m road with a block beside its charger to board from, the biplane (36 to 49 m, a lap 53 s, slow along the wall shelf and the wardrobe's top). The balloons were phase 1's zips. All plain colours, no sound.
- **A ride's nose** moves you aside and does no harm. The truck's front starts to harm in phase 3.
- **Bots** take a train 0 to 3 times a match, when it is going their way; they don't use the truck or the biplane.
- **Checks:** "toybox_ways" (new) passes: nothing solid in any ride's way, each ride carries you, each nose moves you aside unharmed. Bot matches in all four modes: no errors. `move_sweep` true, "both" and "edges": clean.
- **Frame rate:** not shown (the PC was busy again). Draw calls are the same as before the rides.
- **Played by hand:** every ride on and off, both noses, a bot on a wagon. Not: stepping off the wing in mid-flight, boarding the truck at speed.
- **Pictures:** `docs/screenshots/toybox/rides_*.jpg`.

## 14. Phase 3 results (18 Dec)
The toys that harm are `collection/toys/` (truck.gd's front, robot.gd, jack_box.gd, marbles.gd, and toy_knock.gd for the harm and the throw), placed by `level/toybox.gd`. What changed from section 4 is noted under its table and in DESIGN.md's Decision log (18 Dec, "Toybox's toys that harm"). In short:
- **Built:** all four, in plain blocks, with their tells (headlights and engine; red eyes, a ring on the floor and a whine; the tune and the rattling lid; the rumble) and eleven sounds. A toy's elimination reads as the toy's in the kill feed and is nobody's kill.
- **Thrown, not downed:** every hit throws you clear, so one toy doesn't hit you twice.
- **Bots** step out of each toy's way and are caught 0 to 2 times a match. That may be too careful for the toys to matter in a bot match: a tuning choice left open.
- **Checks:** "toybox_ways" has six new parts, all passing. Bot matches in all four modes: no errors, nobody stuck. `move_sweep` true, "both" and "edges": 0 stuck; one small snag on the castle's wall (phase 1's).
- **Frame rate:** not shown against the 120 rule. One run of the 22 spots on High with 8 bots, with other sessions at work on the PC: 20 spots at 141 to 167 fps, the castle's courtyard 127, the castle's wall walk 113 (under 120); 169 to 699 draw calls a spot. No earlier run was kept to set it beside, so whether phase 3 costs anything at the castle isn't known; the quiet-PC run is still owed (Known issues).
- **Played by hand:** hit by and dodged every toy, every lid throw, the robot's shoulder. Not: a controller, the other three modes, a fight beside a toy.
- **Pictures:** `docs/screenshots/toybox/dangers_*.jpg`.

## 15. Phase 4 results (19 Dec)
The look is `level/toybox_look.gd` (the finishes, the soft bedding, the dressing, the light) and `level/toybox_room.gdshader` (one shader for every finish), wired in by `level/toybox.gd`. The choices are in DESIGN.md's Decision log (19 Dec, "Toybox's room and furniture dressed"). In short:
- **Dressed:** the floorboards, the wallpaper with its bunting and skirting, the rug and its fringe, the castle's building bricks and studs (first, with the floor and the rug, as section 11 asks), the window with its curtains and pots and the hills outside, the door, the bed and all its bedding, the desk and what stands on it, the bookcase's books, the wardrobe, the wall shelf.
- **Nothing solid changed** but the rug's rim (64 sides for 48): every other collider is phase 3's. Soft bedding and all the dressing are drawn only.
- **No new textures:** every pattern is drawn by the shader from where a thing is in the room. The Cove's kit is untouched; Toybox gives its finish names their own looks.
- **Light:** the map's sun through the walls, a spot with the window's shape for the patch of sun (it needs its shadows on), the desk lamp. The stand-in ceiling lights stay till phase 5.
- **Not dressed (phase 5):** the marble run, box fort, dollhouse, chest, the rides, the toys that harm, the den and the other hidden places.
- **Checks:** "toybox_ways": every part passes (the rides and the toys that harm, as in phase 3). `move_sweep`: 196 runs, 0 stuck, 1 snag (0.33 m on the castle's wall at 1.3, 0.4, 4.3: phase 1's, as before); "both": the same with the edge sliding off, and with it on 197 runs, 0 stuck, 2 snags (that one, and 0.42 m on the castle's east steps at 7.5, 0.3, 7.3); "edges": 0 of 159 caught with the edge sliding off, 0 of 174 with it on. Bot matches (8 bots, Normal, 240 s at 3x) in all five modes, Kill Race included (and Star Hunt and Kill Race again after rebasing onto Kill Race's phase 2): no script errors, and the bots' map and jump links are phase 3's to the number (3,090 route spots with the same one unreached; 117 links up, 558 down). In King of the Hill one bot stood on the sill of the box fort's upstairs west window for 7 of the match's 16 checks (how it got there wasn't seen), and across the seven matches drops and climbs were given up six times (off the low block onto the truck's charger in three matches; off the block on the wardrobe's top; off the dollhouse's roof; one climb of 2.6 m near the wardrobe). The colliders, the map and the links are phase 3's, so I can't see how the look would cause that, but none of it showed in phase 3's four matches and the cause wasn't found (Known issues). The full checks (headless): no failures, no script errors.
- **Frame rate:** at the 22 spots on High with 8 bots, the window shown. Phase 3's run: 113 to 167, mean 155. Two runs on the final code with the graphics card otherwise idle: 105 to 160, mean 142, and 116 to 150, mean 131. The better of the two at each spot is 120 or more (the lowest is the castle's walkway, 117 and 120, which read 113 in phase 3). Single runs dipped under 120 at four spots in one (the bookcase's top 105, the bookcase 114, the walkway 117, the box fort 119) and at three in the other (under the desk 116, the floor's south-east 117, the keep's top 118), never the same spot twice. So the look costs about a tenth (200 to 300 more draw calls and 150,000 or more triangles a spot, and the sunbeam's shadow pass; live, with the bots frozen, a frame's GPU time was 4.9 to 7.2 ms, the sunbeam 0.03 to 0.85 ms of it), and the 120 rule holds only on the better of two runs: phase 5's art has no room left unless cost is cut first (Known issues). Before the last cost cuts two runs had means of 137 and 141; one more, 60 at every spot, was spoiled by another session's game on the graphics card.
- **Played by hand:** the castle's gate, courtyard, steps, a tower ladder and the keep's zip; the bedding; the windowsill; the desk; the hanging blanket's slide; gunfire at bricks, rug and floor. Not: a controller, the other four modes, Low or Medium quality.
- **Pictures:** `docs/screenshots/toybox/art_room_*.jpg`.

## 16. Phase 5 results (19 Dec)
The toys' and hidden places' dressing is `level/toybox_toys.gd` (with `toybox_glow.gdshader` for the fairy lights), in a fifth kit of finishes ("toys" in `toybox_look.gd`); the rides and the toys that harm are detailed in their own files (`toys/`). The choices are in DESIGN.md's Decision log (19 Dec, "Toybox's toys and hidden places dressed"). In short:
- **Dressed:** the box fort (cardboard, crayon, flaps, a flag), the den (shoeboxes, a slipper, fairy lights), the pillow fort's fairy lights, the toy chest and its pit of small toys, the rocking horse, the marble run, the dollhouse, the wardrobe's coats and what stands on its top, the desk's drawers, the bookcase's bookmarks, the dungeon, the mouse hole, the floor's blocks, pencils, sock and road; the engine and wagons, the truck, the biplane, the robot, the jack-in-the-boxes and the marbles in painted detail.
- **Nothing solid changed:** every collider is the same box in the same place (some blocks are now colliders only, their look the dressing's). All of it is looked at only.
- **No new textures:** four new patterns in the room's shader (cardboard, the marble run's plastic, the dollhouse, a toy's paint). The rides and the toys that harm are painted by the room's shader, so the patch of sun falls on them.
- **Light:** the nine stand-in ceiling lights are gone; ten warm lights with no shadows stand in the dark places, each at its lantern, fairy lights or torch. The fairy lights twinkle and cost no light.
- **Checks:** "toybox_ways": every part passes. `move_sweep`: 196 runs, 0 stuck, 1 snag (the castle wall's, phase 1's); "both": the same, and 197 runs, 0 stuck, 1 snag with the edge sliding on; "edges": caught 1 of 137 and 1 of 144, each on a moving toy's body as it came by (the truck, the robot), none on anything that stands still. Bot matches (8 bots, Normal, 240 s at 3x) in all five modes: no script errors, the bots' map phase 3's to the number. One bot stood still for one check inside the wardrobe in King of the Hill; one leap (the windowsill) and one drop (the block by the truck's charger, twice) were given up. The full checks (headless): no failures, no script errors.
- **Cost:** at the 22 spots on High, no bots, against the cost cut's: 0 to 57 more draw calls a spot and 7,000 to 50,000 more triangles, all still under phase 4's. **With 8 bots: not measured** (another session's game was on the graphics card all day); the 120 rule is not shown for phase 5.
- **Played by hand:** the den, the box fort, the chest's pit, the wardrobe and through its back into the tunnel, the drawer, the dungeon, the pillow fort, the blocks, gunfire at the cardboard; a wagon, the truck's bed and the biplane's wing ridden; a jack-in-the-box's mat. Not: a controller, the other four modes, Low or Medium quality, a toy's hit taken for real.
- **Pictures:** `docs/screenshots/toybox/art_toys_places_1.jpg`, `art_toys_places_2.jpg`, `art_toys_rides.jpg`.

## 17. Phase 6 results (19 Dec)
The room's life is `level/toybox_life.gd`; the sounds are made by `tools/sfx_synth/make_sfx.py`. The choices are in DESIGN.md's Decision log (19 Dec, "Toybox comes alive"). In short:
- **Toys that move and do no harm:** three clockwork mice along the skirting boards that squeak and dash off, five dust bunnies in the den that roll away from feet, the mobile over the bed, a paper windmill in the pencil pot, a wall clock that ticks, the curtains breathing, dust in the sunbeam, and the music box on the desk, whose stand turns once in 12.6 s and carries you round.
- **The horse and the lamp's shade give under you**, in their looks only (1.7 degrees at most); what you stand on doesn't move.
- **Not as section 4 says:** the mobile has no stars (the game's stars' own, §10); the rubber ball is the bouncy ball already by the castle (a jump pad that squashes), not a second toy; the music box is the only new solid thing.
- **Sounds:** the train's wheels and whistle, the biplane's hum, birdsong, the clock's tick, the music box's tune, a mouse's squeak, and footsteps on cardboard, plastic bricks and bedding. Silent steps on the truck's bed and the robot's shoulders fixed.
- **Checks:** "toybox_ways" (22 parts with the life's five): every part passes. `move_sweep`: 196 runs, 0 stuck, 1 snag (the castle wall's); "both": the same, and 197 runs, 0 stuck, that snag and one stop at the castle's east steps with the edge sliding on; "edges": 0 of 155 caught with the edge sliding on (the music box 0 of 36), 2 of 143 with it off. Bot matches in all five modes: no script errors; the bots' map 3,086 route spots (four fewer: under the music box), the same one unreached. In Sniper Splat! two bots held each other up on a castle ladder for 45 s and one stood 75 s on the box fort's upstairs sill (Known issues). The full headless checks: no failures, no script errors.
- **Cost:** about 20 more things to draw and 2,000 to 30,000 more triangles a spot, no bots. **With 8 bots: not measured** (another session's game was on the graphics card).
- **Played by hand:** a mouse, a dust bunny, the duvet, the keep, the box fort's roof, the horse's back, the lamp's shade, the music box (stood on and walked onto), the rug, a wagon, the biplane's wing, under the window, the truck's bed, the robot's shoulder, the windowsill. Not: a controller, the other four modes, Low or Medium quality. Sounds are checked as playing and measured from their files, not heard.
- **Pictures:** `docs/screenshots/toybox/life_1.jpg`, `life_2.jpg`.
