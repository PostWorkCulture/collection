"""fighter_stamps.py: adds timing stamps inside fighter.gd's step, so prof.gd can split it (moving, the model, the weapon...).
For a profile run only: python fighter_stamps.py <path to collection/fighter/fighter.gd>, run prof.gd, then
`git checkout -- collection/fighter/fighter.gd`. Never commit the stamped file."""
import io, sys
p = sys.argv[1]
t = io.open(p, encoding="utf-8", newline="").read()
subs = [
    ("func _physics_process(dt: float) -> void:\n",
     "static var prof := {}\nstatic func prof_add(k: String, u0: int) -> void:\n\tprof[k] = int(prof.get(k, 0)) + Time.get_ticks_usec() - u0\n\n"
     "func _physics_process(dt: float) -> void:\n\tvar _u := Time.get_ticks_usec()\n"),
    ("\tvar before := global_position\n\tvar pre_v := velocity\n",
     "\tprof_add(\"a input, weapons, firing, ladders\", _u)\n\t_u = Time.get_ticks_usec()\n\tvar before := global_position\n\tvar pre_v := velocity\n"),
    ("\telif not downed and not lying and not on_ladder and velocity.y <= 1.0 and _step_ahead(hv * dt):\n",
     "\telif not downed and not lying and not on_ladder and velocity.y <= 1.0 and _step_ahead_timed(hv * dt):\n"),
    ("\telse:\n\t\tmove_and_slide()\n\t\tif glide and not downed and not lying and not on_ladder:\n\t\t\t_glide(before, hv, dt, target)\n\t\t_ease_drop(before, grounded)\n\t_perch(before, dt)\n\t_unhang(before)\n",
     "\telse:\n\t\tvar _m := Time.get_ticks_usec()\n\t\tmove_and_slide()\n\t\tprof_add(\"b2   move_and_slide\", _m)\n\t\t_m = Time.get_ticks_usec()\n"
     "\t\tif glide and not downed and not lying and not on_ladder:\n\t\t\t_glide(before, hv, dt, target)\n\t\tprof_add(\"b3   sliding round corners (glide)\", _m)\n\t\t_m = Time.get_ticks_usec()\n"
     "\t\t_ease_drop(before, grounded)\n\t\tprof_add(\"b4   easing drops\", _m)\n\tvar _pp := Time.get_ticks_usec()\n\t_perch(before, dt)\n\t_unhang(before)\n\tprof_add(\"b5   perch, unhang\", _pp)\n"
     "\tprof_add(\"b moving, all\", _u)\n\t_u = Time.get_ticks_usec()\n"),
    ("\t_low_roof_step()\n\t_update_view(dt)\n\n## never jammed",
     "\t_low_roof_step()\n\tprof_add(\"c pushing things, glass, footsteps, low roof\", _u)\n\t_update_view(dt)\n\n"
     "func _step_ahead_timed(m: Vector3) -> bool:\n\tvar u0 := Time.get_ticks_usec()\n\tvar r := _step_ahead(m)\n\tprof_add(\"b1   step-up look ahead\", u0)\n\treturn r\n\n## never jammed"),
    ("func _update_view(dt: float) -> void:\n",
     "func _update_view(dt: float) -> void:\n\tvar _v := Time.get_ticks_usec()\n"),
    ("\t\tif vis:   # (a body out of the picture isn't animated: _in_view)\n\t\t\tmodel.tick(dt, self)\n\t\t\tif reel != Vector2.ZERO and not downed and not lying:   # (tick sets it upright each frame)\n\t\t\t\tmodel.rotation += Vector3(reel.x, 0.0, reel.y)\n\t\t\t_hold_in_hand()\n",
     "\t\tif vis:\n\t\t\tvar _t := Time.get_ticks_usec()\n\t\t\tmodel.tick(dt, self)\n\t\t\tprof_add(\"e character model tick\", _t)\n\t\t\tif reel != Vector2.ZERO and not downed and not lying:\n\t\t\t\tmodel.rotation += Vector3(reel.x, 0.0, reel.y)\n"
     "\t\t\t_t = Time.get_ticks_usec()\n\t\t\t_hold_in_hand()\n\t\t\tprof_add(\"f weapon held in the hand\", _t)\n"),
    ("\tif model:\n\t\tvar vis := _in_view()\n",
     "\tprof_add(\"d camera and first-person hands\", _v)\n\tif model:\n\t\tvar vis := _in_view()\n"),
    ("\t_dizzy_stars(dt)\n\t_track_swing(dt)\n",
     "\tvar _g := Time.get_ticks_usec()\n\t_dizzy_stars(dt)\n\t_track_swing(dt)\n\tprof_add(\"g dizzy stars, bat streak\", _g)\n"),
]
for a, b in subs:
    assert t.count(a) == 1, a
    t = t.replace(a, b)
io.open(p, "w", encoding="utf-8", newline="").write(t)
print("ok")
