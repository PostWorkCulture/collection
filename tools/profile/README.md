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
