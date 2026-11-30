# Character review checklist (fixed; the same for every character and every round)

You are checking ONE character of a stylised third-person game: blocky, chibi, toy-like figures with dot eyes, a
line smile, mitt hands with no fingers, big heads and almost no neck. Read-only: do not create or change files.

In your character's folder (next to this file), read EVERY image with the Read tool. Each tile is labelled.
- reference_portrait.jpg: the concept portrait.
- A_body.jpg: standing, front / side / back / three-quarter.
- B_faces.jpg: face close-ups: level, each side, eyes shut (a blink), head turned left / right, tipped up / down.
- C_poses_body.jpg, D_poses_faces.jpg: the poses the game uses in the menu and on the podium (happy idle, bored,
  the arms-wide victory).
- E_moving_1.jpg: walk, run, fist guard, strafe (three frames from three-quarters, one from the side).
- F_moving_2.jpg: back-pedal, crouch-walk, crawl, run with a gun (two three-quarter frames, side, behind).
- G_in_game_weapons.jpg: in the game: bat, bat on the run, SMG aim, dual pistols, jump, ladder, downed, death,
  punch, victory.
Then read motion_audit.txt (this folder) and find your character's "== <id>" section: frames where a tracked
bone's speed changes by more than 2 m/s in one frame at 60 fps (6 m/s for hands and feet).

Not defects (do not count them): the simple face; mitt hands; bloom glow round bright colours; dark studio
lighting; the HUD over the in-game shots; scenery; crouched she looks a little down and crawling she looks at the
floor; hair or a hat covering an eye where the portrait shows it covered; long hair lying on the back; hair and
cloth drawn as chunky stylised locks and folds as in the portrait.

Answer each item YES (clean) or NO (a defect), and for every NO give sheet, tile label, where in the tile, and
minor / moderate / severe:
1. EYES AND MOUTH: in B_faces tiles 05, 09, 10, 11, 12 are the eyes the portrait shows and the mouth all present
   and unbroken (not torn, doubled, smeared or missing)?
2. HOLES: is the body free of holes or see-through gaps in every tile?
3. SPIKES AND SHARDS: is every tile free of thin spikes, slivers or shards sticking out of the body, hair or
   clothes further than about a hand's width (things the standing shots in A_body don't have)?
4. SHEETS: is every tile free of skin, cloth or hair pulled into a flat stretched sheet between two parts of the
   body (for example chin to chest, arm to torso, sleeve to hip)?
5. LIMBS: do arms, legs, hands and feet keep their thickness and shape in every tile (no elbow, shoulder, wrist,
   knee or shoe pinched to a point, crumpled, or folded inside out)?
6. SURFACES: do plain surfaces (shoes, sleeves, hats, skin) look smooth and solid, not mottled, creased along
   seams or see-through?
7. WEAPONS: in G, do the bat, pistols and SMG sit in or against the hands (not floating beside them)?
8. POSES: does each tile read as the action its label names, with a stable, natural pose?
9. MOTION: does the audit section stay within about twice the limits (Head / Hips / Spine2 under 4 m/s, hands and
   feet under 12 m/s) with no more than 12 flagged frames in any one segment?
Then, separately and NOT counted: "MODEL NOTES": things that are part of the model itself (also there standing in
A_body), such as hair shape or eye sharpness against the portrait.
Finish with exactly one line: "CHECKLIST: PASS" if items 1-9 are all YES or have only minor NOs, otherwise
"CHECKLIST: FAIL (items n, n)". Keep the whole report under 250 words. Only report what you can actually see; say
"unsure" rather than guess.
