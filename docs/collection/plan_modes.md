# Collection: plan for two new game modes

**Status:** drafted 6 Dec 2026 at Pete's request ("Hide & Seek and Crown Keeper (call it King of the Hill) sound the most fun to me. Set a plan to include both with all rules, changes extra additions for these modes."). Each answer is marked here and moved into DESIGN.md §13 as it comes. **6 Dec: phases 0 and 1 done (King of the Hill built, see Results), except the full Collection split (left for phase 2) and Hard bots guarding the next Hill spot. Questions 4–6 answered. King of the Hill has a 6-minute clock (Pete). Next: phase 2 (Hide & Seek), once Pete answers 1–3.** **8 Dec: 1–3 answered (infection; 3 rounds of 3 minutes; all extras). Phase 2 started (on paper: no Hide & Seek code yet).** **9 Dec: Pete put King of the Hill and the performance work first. Hard bots now guard the next Hill spot, and King of the Hill has its own loading panels and first-run tips (phase 5's share for it): King of the Hill is finished. The Collection split stays with Hide & Seek.** **10 Dec: phase 2 done (Pete: "lets build the Hide and Seek mode"): Hide & Seek plays on both maps, `game/modes/hide_mode.gd`, with the rounds, the pen and counting screen, catching and infection, no damage, points, the match win, the seekers' ring, its HUD, minimap, pause, results and loading captions, and simple bots; DESIGN.md §13 has its table. It hooks in as King of the Hill does, so the Collection split still isn't needed and wasn't done. Next: phase 3 (the bots' hiding spots and room-by-room search).** **14 Dec (Pete): in King of the Hill a dropped crown turns up somewhere else at random and shows on the minimap only 10 s later; it no longer goes back to its stand (§1 below says it does; DESIGN.md §13 has the rule as built).**

**Goal:** two more ways to play on the same two maps, with the same characters, weapons, gadgets and bots. The game keeps Collection as it is. A Mode choice on the start screen picks between:
- **Collection**
- **Hide & Seek**
- **King of the Hill**

**What doesn't change:**
- Collection's rules and every value marked (Pete).
- The studio rules: no confetti or coloured particles; a red spray and mist for hits; a fun, cartoony look made to a premium standard.
- 8 players (you and 7 bots).
- Both maps.

Numbers below are Claude's first values (not Pete's) and get tuned in bot matches. Any change goes into the Decision log.

---

## 1 · King of the Hill

Grab the crown and keep it. While it's on your head you score. Everyone knows where you are, and everyone wants it.

### Rules
| Rule | Value |
|---|---|
| Players | 8, everyone against everyone |
| Kit | As Collection: a bat each spawn; guns and gadgets in crates around the map (same counts, same respawns). |
| Stars and shops | None. The star spots, star alarm and shops are off. |
| The crown | One crown, the leader's crown from Collection (`crown/crown.gd`). After the countdown it appears on a stand in the middle of the map: the Mansion's grand hall, or the Valley's Fort roof. It floats and turns there until someone runs through it. |
| Holding it | It sits on your head and you score 1 point a second. Your score counts up on the HUD's gold plate. |
| The king is shown | The king is outlined through walls and shown on every minimap, the way an 8-star player is in Collection. |
| The Hill (addition) | A glowing gold ring 8 m across marks the Hill. Only one is out at a time. The king scores 2 a second while standing in it. The Hill moves every 60 s to another of 5–6 spots per map, with the gong and "The Hill has moved". It is easy to see: a ring on the floor and a faint column of light. Mansion spots: roof terrace, ballroom, atrium walkway, front lawn, main roof. Valley spots: Fort roof, the Crown rock, barn loft, Lookout, village square, Mill Pond bank. |
| Losing it | Going down or dying knocks the crown off. It flies 1–2 m and lands, and anyone can grab it. Nobody gets it just for landing the knock. Left alone for 10 s, or knocked out of the grounds or into deep water, it goes back to its stand with a chime. |
| No hiding with it | A king who doesn't score a point in 20 s, because they're stuck or tucked away, has the crown slip off. |
| Downed, regen, respawn | As Collection: downed with 30 HP, back up after 5 s, finished by a hit or shot; regen after 3 s; respawn 3 s after death. |
| Win | First to 100 points. Otherwise, the most points when the ~~8-minute~~ **6-minute (Pete, 6 Dec)** clock runs out (it counts down). A tie goes to overtime: ~~the next crown grab wins~~ play on till one of them is ahead (as built). |
| Tension | From the Collection tension cues: from 80 points, the heartbeat plays for everyone. At 90, the alarm lights flash in every room of the Mansion and the siren sounds once. |
| Dragon | Stays on the Valley. A king burnt by it loses the crown like any other knock. |

### What it reuses
- Crown, outline through walls, minimap marker.
- Downed and respawn rules.
- Heartbeat, alarm lights and siren.
- Gong and kill feed.
- Pickups and gadgets.
- Shop-moving timer logic, for the Hill.
- Podium, results and tutorial cards.

### New work
- The crown on its own:
  - its stand
  - a pop off with a bounce, using the bolts' arc maths
  - a ground hover with a ring under it (like an open pickup)
  - the trip back to the stand
- Scoring and the countdown clock.
- The Hill ring, its spots and its moves.
- Sounds made by `tools/sfx_synth/make_sfx.py`:
  - `crown_take`: a bright regal sting
  - `crown_lost`: a falling clink
  - `crown_home`: a soft chime
  - `hill_tick`: a gentle tick each point while in the Hill, heard only by the king
- **HUD:**
  - The gold plate reads "👑 47 / 100" and fills a bar.
  - The banner reads "YOU HAVE THE CROWN · HOLD IT", or "CROWN DOWN · GRAB IT" with a pointer to the crown when it's loose (an edge arrow when it's off screen).
  - The leaderboard columns are Players · 👑 points · K · D.
  - Kill feed lines:
    - "Raven took the crown"
    - "You knocked the crown off Glitch"
    - "The crown went home"
    - "The Hill has moved"
- **Bots** (in `fighter/bot_brain.gd`, a King of the Hill goal set):
  1. As king: go to the Hill, or to cover near it. Fight anyone who comes within fight range. Back off to heal under the bot's usual caution.
  2. Crown loose: go for it. Every bot knows where it is.
  3. Someone else is king: hunt them. Flankers circle round, lurkers wait on the way to the next Hill spot, rushers go straight in. Pick up a gun on the way when unarmed.
  4. Difficulty sets how fast they react and how many chase the king at once:
     - Easy: 3 chase.
     - Normal: 5 chase.
     - Hard: all chase, and they guard the Hill's next spot.
- **Results:** awards for longest reign (most seconds in one go) and most knocks (most crown knock-offs), plus everyone's points, reigns, knocks, eliminations and deaths.

---

## 2 · Hide & Seek

One seeker counts with their eyes shut while everyone else hides. Then the hunt is on. Every hider caught joins the seekers, so the hunt grows until nobody's left or the clock runs out.

### Rules
| Rule | Value |
|---|---|
| Players | 8. Each round starts with 1 seeker and 7 hiders. |
| Rounds | 3 rounds a match (Pete, 8 Dec; was 4). Each round's first seeker is someone who hasn't started a round as seeker yet; you're one of the first two. |
| Hide time | 30 s. The seekers stand frozen at their pen with a black screen, "Counting… 30" and the count ticking. They can't move, look or use anything. Pen: the Mansion's porch, or the Valley's Fort roof. Hiders see a big "HIDE · 0:30" and run. |
| Seek time | 3:00, counting down. |
| Kit | Seekers get a bat (no damage in this mode; a hit catches). Hiders get nothing in their hands and 1 stun grenade (addition). Gun crates are off. Speed boosts are out on the map for anyone; seekers also get their gadget (below). |
| Catching | A seeker's bat hit catches a hider: one hit, no damage, no downing. Caught hiders become seekers at once (infection): their screen flashes, "FOUND · you're a seeker now", they get a bat and the seeker mark, and they carry on from where they stand. |
| Seeker mark (addition) | Seekers wear a small glowing red cap-ring over their head, set like the crown (`crown/crown.gd` with a different mesh). Hiders can tell at a glance who's hunting. It shows only in sight, not through walls. |
| Where hiders can be | Anywhere a player can stand. The roof and the lawns count; the Valley's cave too, dragon and all. Leaving the grounds puts you back inside, as now. Crouching walks quietly (sneak). |
| Ball pit (addition) | Crouch in the ball pit and you sink under the balls. You can't be seen from more than 2 m away; nearer, a seeker sees the balls heave. Up to 2 hiders at once. |
| Sounds give you away | Landing a jump, breaking glass, wading and the pit's balls all make noise. Seekers hear them through the 3D sound and on subtitles; bots hear them through `make_noise`. |
| Taunt (addition) | Hiders can taunt (the emote key): a dance plus a giggle heard 25 m off, for 2 bonus points. At most one every 20 s. |
| Squeak (addition) | Every 45 s, any hider who hasn't moved more than 3 m in that time gives a short squeak (a little toy squeak, heard 18 m). Hiding is still good, but nobody can freeze for 3 minutes. |
| Heartbeat | A hider hears their own heartbeat when a seeker is within 12 m and has them in sight, quicker as the seeker gets closer (reuses `audio/heartbeat.gd`, played only for that hider). |
| Final minute | Every 15 s, every seeker sees every hider outlined through walls for 1.5 s (the marked outline), with a sonar ping. The heartbeat plays for everyone. |
| Seeker gadget (addition) | Each seeker carries 2 trip alarms: the mine, laid with Q, doing no damage. A hider passing within 2 m sets it off: an alarm sounds there, and that hider shows on every seeker's minimap for 3 s. Bots lay theirs in doorways. |
| Hiders' stun | The 1 stun grenade from the start works as now: a seeker in it is stunned for 1 s and can't catch anyone. It's a way out when cornered. |
| Minimap | Hiders see seekers within 15 m. Seekers see each other always, and see hiders only when a trip alarm or the final-minute ping shows them. |
| No damage | No damage in this mode. Nobody goes down or dies (mines are trip alarms; the dragon's fire and the glass do nothing). |
| Round end | All hiders caught: the seekers win the round. The clock runs out with anyone still hidden: those hiders win it. 6 s of the round's score card, then the next round with everyone back at fresh spots. |
| Points | Hider: 1 point per 15 s still hidden (12 for a full round), +5 for still being hidden at the end, +2 for each taunt. Seeker: 3 per catch (to whoever lands the hit). The first seeker gets +4 if every hider is caught. |
| Match win | Most points after 3 rounds. A tie goes to whoever was hidden longest in total. Then the podium. |

### What it reuses
- Maps and every way around them: zips, lifts, portals, trampolines, the pole, windows, skylights.
- Crouch and sneak, ball pit, emotes and dances.
- Stun grenade, mine as a trip alarm, speed boosts.
- Heartbeat, outline through walls, minimap.
- Noise system (`make_noise`), 3D sound and subtitles.
- Glancing heads: a hider's head turns to the seeker in sight.
- Podium, results, loading panels and tutorial cards.

### New work
- **Rounds and roles:** the hide phase, the seeker pen and black screen, the round clock, catching, infection, round end and the score card between rounds.
- **The seeker cap-ring, the trip alarm and hiding in the ball pit.**
- **Taunt, squeak, the final-minute ping and a hider's own heartbeat.**
- **Sounds** (`make_sfx.py`):
  - `found`: a cheeky two-note sting
  - `giggle`: the taunt
  - `squeak`
  - `sonar`: the final-minute ping
  - `trip_alarm`
  - `count_tick`: the counting, one soft tick a second
- **HUD:**
  - A role plate at the top replaces the star plate: "HIDER" in white or "SEEKER" in red, with the round clock and "Round 2 / 3".
  - A count: "4 HIDDEN".
  - Points in the leaderboard (Players · Pts · Found · Caught).
  - Kill feed lines:
    - "Glitch found Kitty (hidden 1:42)"
    - "Kitty is seeking now"
    - "Riptide set off a trip alarm in the library" (room names only for seekers)
- **Bots, the biggest part:**
  - **Hiding spots:** at load, each map gets a list of good spots, using the same "tucked away" test as Collection's double stars (`hard_spot()`: walls on 9 of 12 sides), plus:
    - high spots (roof, rock tops, the loft)
    - the ball pit
    - behind furniture that blocks sight from the doorways
    
    Each spot gets a hiddenness score from how few of the room's doorways can see it.
  - **Hider bots:** in the hide time, each picks a good spot away from the pen and the other hiders, and goes there by the best route. Once there it crouches, and it moves (as the squeak rule asks) to a nearby spot now and then.
    - When a seeker sees it within 10 m, or one is closing in: run along a route away from them, using zips, lifts, portals and windows, throw the stun when cornered within 4 m, then hide again somewhere else.
    - Bots taunt now and then when no seeker is within 20 m (rushers more, lurkers never).
  - **Seeker bots:** only what they see and hear, no cheating.
    - Sweep rooms in order (nearest first, skipping rooms swept in the last 40 s), checking the hiding spots in each by walking to where they can see them.
    - Go to noises and taunts.
    - Chase a hider they see, using the same following as the Valley chase (zips, pads, ledges).
    - Lay trip alarms in busy doorways.
    - With 2+ seekers, split up by floor or side.
  - **Difficulty:**

    | | Easy | Normal | Hard |
    |---|---|---|---|
    | Seekers check | 50% of spots in a room | 80% | 100% |
    | Seekers' sight | 9 m | 15 m | 20 m |
    | Seekers search at | a walk | a jog | a run |
    | Hiders pick from | the middle third of spots | the top half | the top fifth |
- **Results:** awards for best hider (longest hidden in total), top seeker (most catches) and cheekiest (most taunts), plus everyone's points, time hidden, catches and times caught.

---

## 3 · Changes for both

- **Start screen:**
  - A new row: **Mode ‹ Collection / Hide & Seek / King of the Hill ›**, next to Map. It's saved (`Settings.mode`).
  - The blurb changes with the mode:
    - Hide & Seek: "Hide, or seek. Anyone caught joins the hunt. Most points after three rounds wins."
    - King of the Hill: "Grab the crown and keep it. 100 seconds on your head wins."
  - DESIGN.md §8's "no mode picker" changes with this.
- **Match code:**
  - What's Collection's own moves out of `game/collection_game.gd` into `game/modes/collection_mode.gd`: stars, shops, cash-in and the star alarm.
  - Each mode is a script with the same hooks:
    - set up, tick, standings, the win check
    - what a down or a death does
    - what the HUD shows, what bots aim for, and what the results show
  
  Collection plays exactly as now (its checks must give the same results before anything else moves).
- **The pause menu** shows the mode and its own numbers:
  - Hide & Seek: the round, the clock and your role.
  - King of the Hill: your points and who's king.
- **The loading screen:** each mode gets its four comic panels from its own frames:
  - Hide & Seek: Hide · Seek · Caught! · Last one hidden.
  - King of the Hill: Grab the crown · Hold it · Knock it off · Wear it for 100.
  - The loading card's line changes with the mode.
- **The first-run tips** run once per mode: the first time you play a mode, its own four steps.
- **The podium and results** say how the match was won:
  - Hide & Seek: "most points after 3 rounds".
  - King of the Hill: "held the crown for 100".
- **Autotest:**
  - New `"hide_seek"` and `"king"` checks: catching, infection, round end and scoring; crown pick-up, knock-off, return, the Hill and scoring.
  - `"bots_match"` takes `"mode"`.
  - The checks before committing run all three modes.
- **DESIGN.md:**
  - A new §13 Game modes with both rule tables once Pete answers.
  - Changes to §8 (mode picker) and §12 (mode scripts).
  - The Decision log.

---

## 4 · Phases

Each phase ends with its checks passing, preview images to Pete, and a push. As with the AAA plan, phases don't wait for Pete's play-through. His notes come back as fixes.

### 0 · Groundwork
- The Mode choice on the start screen, saved.
- Collection's rules split into a mode script, with no change in play: the Collection checks and an 8-bot match give the same results as before.

### 1 · King of the Hill
- The crown loose, taken, knocked off and sent home.
- Scoring, the clock, the Hill and its moves, and the tension cues.
- HUD, feed, results and bots.
- Checks: `"king"` and a King of the Hill bot match (someone reaches 100 or time runs out; no stuck bots; the crown changes hands).

### 2 · Hide & Seek: rounds and rules
- Roles, the pen and the counting, catching, infection, the clock, round end, points, rounds and the match win.
- HUD, feed and the seeker cap-ring.
- To start with, bots just wander as hiders and chase what they see as seekers.

### 3 · Hide & Seek: bots
- The hiding-spot lists for both maps, hider bots and seeker bots, and difficulty.
- Checks: an all-bot Hide & Seek match at each level. Measured how long hiders last; aimed for at Normal: about half the rounds end with someone still hidden.

### 4 · Hide & Seek: extras
- Hiding in the ball pit, taunt, squeak, the hider's heartbeat, the final-minute ping, trip alarms and the hiders' stun.
- Their sounds.

### 5 · Both: front end and polish
- Loading panels, first-run tips, podium wording and results awards for both modes.
- Balance passes from bot matches.
- Previews of every new screen.

King of the Hill comes first: it's the smaller one, and it proves the mode split before Hide & Seek, which needs the most new bot work.

---

## 5 · Open questions for Pete

Each has Claude's suggestion first. Phases start on the suggestion unless Pete says otherwise.

1. **Hide & Seek, caught hiders:** become seekers (infection, suggested), or sit out and watch? **Pete, 8 Dec: "yes" (infection).**
2. **Hide & Seek, match length:** 4 rounds of 3 minutes with 30 s to hide (suggested), or something else? **Pete, 8 Dec: "3 rounds of 3 mins".**
3. **Hide & Seek, extras:** keep all of them (suggested), or drop any? **Pete, 8 Dec: "All extras".**
   - ball pit hiding
   - taunt for points
   - the squeak if you don't move
   - the final-minute ping
   - seekers' trip alarms
   - hiders' one stun
4. **King of the Hill, the Hill:** keep the moving gold ring where the king scores double (suggested), or crown only? **Pete, 6 Dec: "yes" (keep it).**
5. **King of the Hill, win:** first to 100 points or the most after 8 minutes (suggested), or other numbers? **Pete, 6 Dec: "First to 100"; then, told bot matches took about 11 minutes: "8 minutes is still too long so let's try 6". Built as first to 100 or the most after 6 minutes.**
6. **King of the Hill, the king's kit:** keeps guns and moves at full speed (suggested), or slowed or bat-only? **Pete, 6 Dec: "Yes".**

## Results

- **Phase 0 (6 Dec):** the Mode choice on the start screen, saved (`Settings.mode`, `--mode=`). Collection keeps its code in `collection_game.gd`. King of the Hill's rules are in `game/modes/king_mode.gd`. The full split is left for Hide & Seek (DESIGN.md §13). The Collection checks (combat, stars, mansion, menu) are unchanged.
- **Phase 1 (6 Dec):** King of the Hill (DESIGN.md §13).
  - The `"king"` autotest passes every line (on standing dummies, Mansion).
  - The 400 s 8-bot matches had no errors, and the crown changed hands about every 4 s.
  - Points at 400 s: the leader had 62 on the Mansion (after the chase tuning) and 71 on the Valley. Nobody reached 100, so an all-bot match would have run about 11 minutes. Pete then chose a 6-minute clock.
  - On the Valley, one autopilot wedged under the footbridge (fixed the same day: DESIGN.md Decision log, "nobody gets jammed under a low roof").
  - Previews: `docs/screenshots/modes_king/`.
