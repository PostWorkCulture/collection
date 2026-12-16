# profile: where a frame goes in a bot match

`prof.gd` plays one 8-bot match from the command line (no editor, no `autotest.json`) and prints how each frame's time
splits: the bots' thinking, the fighters' own step, the other physics scripts, the physics engine, the per-frame
scripts, the HUD, the animation trees, skeletons and IK, and drawing (with the graphics card's own time alongside).
It takes about two minutes for a 90 s match. First used 8 Dec 2026 (DESIGN.md, Decision log).

```powershell
& $godot --path collection -s tools\profile\prof.gd --windowed --resolution 1920x1080 -- --secs=90 --map=mansion
```

Lines starting `PROF` are the result. After the `--`:

- `--map=mansion` or `--map=valley`; `--secs=N` (it stops early if the match is won).
- `--hz=60`: physics steps a second for this run only (the game's is 120).
- `--ab`: every 2 s one thing is switched off in turn (animation, the characters, the HUD, the bots' thinking,
  shadows) and the frame rate with each off is printed.
- `--split` (15 Dec): every other script's own step and frame are timed too, by script (the game's step, the
  pickups, the zips, the HUD...). Scripts that switch their own processing on and off are left as they are and
  listed.
- `--ab --burn=2000` (15 Dec): two seconds as it is, two with the main thread kept busy 2000 usec more a frame,
  in turn. If each frame gets that much longer the main thread is what holds the frame rate; if it hardly
  changes, drawing or the graphics card is. Run it at `--resolution 960x540` too: a quarter of the pixels takes
  the card out of it.
- `--gpu` (15 Dec): every 7 s the match is held still where it is and each screen effect is switched off in turn
  (SSIL, SSR, SSAO, light shafts, glow, TAA, the sun's shadow, lamp shadows, the ink outlines, the 3D view at 77%), 40 frames
  each, and the graphics card's time with each off is printed. The run's own frame rate means nothing.
- `--nocull` (15 Dec): every body animated whether the camera can show it or not (`fighter.gd` `_in_view`), to
  compare; a plain run prints how many of the others' steps went without.
- A plain run also prints, every 5 s, the timed scripts' share of a frame, the fighters' step, objects and draw
  calls, nodes and bodies moving, to see what grows over a match.
- Drawing has had its own thread since 8 Dec (`project.godot`, `thread_model=2`), where the drawing stamps mean
  nothing, so a plain run reports the frame rate and the physics side only (`--nodraw` forces that). To time
  drawing as well, put Godot's own `--render-thread safe` before the `--`: that run draws on the main thread, as
  the game did before.

It always plays Collection on Normal in a window with v-sync off, whatever the saved settings say; nothing is saved.

To split the fighters' step further (moving, the character model, the weapon in the hand), stamp a copy first and
put it back after:

```powershell
python tools\profile\fighter_stamps.py collection\fighter\fighter.gd
# ... run prof.gd ...
git checkout -- collection/fighter/fighter.gd
```

How it times things: the bots' brains and the fighters have their own physics step switched off and are called from
the script instead, so each can be timed; marker nodes with very late priorities stamp the end of each stage. Matches
differ from run to run, so compare runs by the milliseconds per physics step and per frame, and treat frame rates as
good to about 10 fps.
