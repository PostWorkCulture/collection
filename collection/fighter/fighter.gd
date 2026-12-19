extends CharacterBody3D
## One player: you, a test dummy, and later every bot. All of them obey the same physics, weapons and rules.
## Movement (phase 1) uses the web game's numbers: run 12.7 m/s (x1.2 with fists or bat out), ground acceleration 70,
## air 28, gravity 36 (x1.2 falling), jump 12, a double jump for 15 stamina, crouch, 0.55 m step-up, ladders.
## Combat (phase 2): 100 HP, regen 10 HP/s after 3 s unhurt; at 0 HP you go down (30 downed HP, crawl, back up on
## your own after 5 s, 15 s bleed-out backstop); finished off = dead; respawn after 3 s with a 2 s spawn shield.
## Weapons: fists or a bat in the melee slot, one picked-up gun (20 bullets, no reload) in the gun slot.
## Whoever drives the fighter (keyboard and mouse, or a brain) fills in in_move / in_jump / in_fire / in_aim.

signal hurt(amount: int, src: Node, head: bool)
signal went_down(src: Node)
signal died(src: Node)
signal got_up
signal respawned
signal dealt_hit(target: Node, amount: int, head: bool, finished: bool)
signal took_out(victim: Node)   # you eliminated them, with anything (15 Dec)
signal weapon_changed
signal model_changed   # a new body, switch_character (16 Dec: Sniper Splat!'s paint puts its layer on it again)

const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const Effects := preload("res://weapons/effects.gd")
const Sfx := preload("res://audio/sfx.gd")
const Surfaces := preload("res://audio/surfaces.gd")
const CharacterModel := preload("res://characters/character_model.gd")
const SwingTrail := preload("res://weapons/swing_trail.gd")
const ViewHands := preload("res://fighter/view_hands.gd")
const Chute := preload("res://chute/chute.gd")
const Shield := preload("res://shield/shield.gd")
const Uniform := preload("res://game/modes/uniform.gd")
const ThrowArc := preload("res://gadgets/throw_arc.gd")
const Dizzy := preload("res://fighter/dizzy.gd")

const RADIUS := 0.45
const HEIGHT := 2.25
const CROUCH_HEIGHT := 1.45
const BOOST_MUL := 1.5           # speed boost pickup: half as fast again for 10 s (Pete, 26 Nov)
const BOOST_T := 10.0
# (6 Dec, Pete: "speed boost needs making much more fun") jumps 30% higher while boosted (height goes with the square
# of the take-off speed: 1.14^2), the speed eases back over its last 0.8 s, the view widens (and kicks wider as you
# take it), and gadgets/boost_fx.gd draws the trail and plays the hum
const BOOST_JUMP := 1.14
const BOOST_EASE := 0.8
const BOOST_FOV := 7.0          # degrees wider while boosted and running
const BOOST_KICK_FOV := 12.0    # and this much more for a moment as you take it
const BoostFx := preload("res://gadgets/boost_fx.gd")
const GOLD_BAT := 2.0            # the gold bat hits twice as hard (Pete, 26 Nov)
const AUTO_ADS_HOLD := 0.15      # (Pete, 9 Dec: 0.35 s was sluggish coming down after shooting; just enough between taps)
const ADS_OUT := 0.6             # coming down takes this much of the gun's aim time
const RUN := 8.6               # Pete, 4 Dec: "Reduce the speed by 25% for all characters and bots" (11.5 x 0.75); 3 Dec: "increase speed" (was 10.5); 1 Dec: 8.5 was "very slow" (24 Nov: the web's 11.25 x 1.125 = 12.7 m/s was far too fast)
const FISTS_MUL := 1.3   # with the bat (Pete, 7 Dec: "a small speed boost running with bats compared to weapons"; was 1.2)
const CROUCH_MUL := 0.5
const ACC_GROUND := 55.0        # was 70, eased with the slower run
const ACC_AIR := 22.0           # was 28
const GRAV := 36.0
const JUMP := 12.0
const STEP := 0.55
const STEP_IN := 0.2             # a step up carries you at least this far onto it (a footing for the rounded capsule)
## (the Valley) climbing the rocks (Pete, 4 Dec: "smoothly walk up all rocks/ramps and improve the overall jumping on/
## scaling rocks as sometimes it's a bit tricky/clunky"): in the air and pushing at a ledge whose top is no more than
## MANTLE_UP above your feet, you're pulled up onto it (_mantle); and slopes up to VALLEY_SLOPE are walked up, not slid
## down (the rocks' faceted faces were 50–58° in places, each a little slide back)
const MANTLE_UP := 1.25
const MANTLE_REACH := 0.45
const VALLEY_SLOPE := 58.0
const LADDER_SPEED := 2.0   # (Pete, 27 Nov: 2 m/s so the climb plays at 3x, not 4.5x; 26 Nov: 3, the web's 6 before)
const LADDER_HOLD := 0.34    # on the rungs the body is held this far out from them, in the middle of the ladder (Pete,
                             # 26 Nov: locked on and straight while climbing; only a jump takes you off)
const LADDER_OFF := Vector2(4.5, 0.55)   # jumping off a ladder: out from the wall at 4.5 m/s, up at 0.55 of a jump
const STAM_MAX := 100.0
const DJ_COST := 15.0
## jump forgiveness (15 Dec, the review's tier 1): a jump pressed up to COYOTE after you ran off an edge still goes
## off the ground (no stamina, the double jump kept), and one pressed up to JUMP_BUFFER before you land goes as you
## touch down. You only: the bots' jumps are planned from where they stand.
const COYOTE := 0.1
const JUMP_BUFFER := 0.12
const DJ_KICK := 0.016       # radians the view kicks up on a double jump (16 Dec)
const STAM_REGEN := 40.0
const STAM_DELAY := 0.5
const EYE := 2.0
const EYE_CROUCH := 1.3
const EYE_DOWN := 0.75

const HP_MAX := 100.0
const DOWN_HP := 30.0
const GET_UP := 5.0
const UP_GRACE := 0.5     # s nothing hurts you once you're back up (16 Dec)
var _up_grace := false    # the shield now is that grace, not a spawn's (its bubble blinks)
const BLEED := 15.0
const REGEN_DELAY := 2.0          # (Pete, 10 Dec: "let's speed health generation up too"; 3 s and 10 HP/s before)
const REGEN_RATE := 15.0
const STILL_AFTER := 1.0          # still this long (on the ground, not moving) ...
const STILL_SPEED := 0.5          # (m/s: slower than this counts as still)
const STILL_REGEN := 2.0          # ... and regen runs twice as fast (Pete, 10 Dec: "if you hide and stand still")
const REGEN_CAP := 60.0           # HP/s at most, kill streak and standing still together
const KILL_REGEN := 0.5          # each kill this life: regen +50% (Pete, 4 Dec)
const KILL_REGEN_MAX := 4        # counted up to 4 kills (3x)
const KILL_REGEN_MAX_HUNT := 1   # in Star Hunt only the first (+50% at most; Pete, 18 Dec: a streak healed 3x as fast and a leader ran away with it)
const KILL_REGEN_WAIT := 0.5     # and the wait after a hit 0.5 s shorter a kill
const REGEN_DELAY_MIN := 1.5
const CRAWL := 1.2               # downed (Pete, 27 Nov: "crawl slowly"; was 3, which made the crawl glide)
const RESPAWN := 3.0
const SINK := 0.6          # (Pete, 18 Dec, the review's C10) the last 0.6 s before a respawn the body sinks away ...
const SINK_DEPTH := 0.45   # ... this far, into the ground, in a puff of glints (it vanished in one frame)
const SHIELD := 4.0   # spawn shield (Pete, 26 Nov: doubled from 2 s)
const SWAP := 0.3
const HEAD_TOP := 0.55          # the top 0.55 m of a standing body counts as the head

const LAYER_WORLD := 1
const LAYER_BODY := 2           # standing players: solid to each other and to bullets
const LAYER_DOWNED := 4         # downed players: bullets hit them, people walk over them
const SHOT_MASK := LAYER_WORLD | LAYER_BODY | LAYER_DOWNED

# who this is
var is_player := true
var display_name := "You"
var band_color := Color(0.18, 0.5, 0.88)
var character := ""              # rigged model id (characters/<id>/); "" = from the display name
var model: Node3D = null         # the rigged, motion-captured body when this character has one (AAA phase 1)
var binos: Node = null           # Hide & Seek: everyone's binoculars (game/modes/binoculars.gd; Pete, 12 and 13 Dec)
var game: Node = null            # the match (main.gd's CollectionGame node), set before add_child
var home: Variant = null         # test dummies respawn at their own spot: [Vector3, yaw]

# input (filled by the keyboard/mouse for you, by a brain for dummies and bots)
var in_move := Vector2.ZERO
var in_jump := false
var in_fire := false
var in_aim := false
var dmg_mul := 1.0               # bots on Easy deal 30% less damage
var can_headshot := true         # and never land headshots
var force_input := false         # the autotest presses fire without the mouse captured
var _was_held := false            # (Hide & Seek) held still last tick: a counting seeker, or the round's card
var _held_look := Vector2.ZERO    # the yaw and pitch it's held at
var autopilot := false
var invulnerable := false        # the autotest's screenshots: nobody can hurt you           # the autotest's bot match: your fighter is driven by a bot brain too

# movement
var yaw := 0.0     # web convention: facing (sin yaw, 0, cos yaw)
var pitch := 0.0
var crouching := false
var stamina := STAM_MAX
var stam_rest := 0.0
var air_jumps := 1
var ladders: Array[AABB] = []
var ladder_normals: Array[Vector3] = []
var ladder_n := Vector3.ZERO      # the ladder being climbed: out from its wall
var ladder_rungs := 0.0            # and the rungs' distance along ladder_n (the middle of the zone)
var on_ladder := false
var ladder_c := Vector3.ZERO      # the middle of the ladder being climbed
var ladder_top := 0.0             # and the height of its top
var ladder_off_t := 0.0           # just jumped off a ladder: don't grab it again for a moment
var wish_dir := Vector3.ZERO      # where the stick or keys push you this tick (flat; the roof zips take you when it's into the wall)
var _climb_dir := 1              # on the rungs with no key held you keep going this way (1 up, -1 down)
var _was_latched := false
var _climb_held := 0   # the up/down key that was down as you stepped onto the rungs (it doesn't turn you round)
var lifts: Array = []            # lifts and the fireman's pole (level.lifts): ride at 14 m/s, can't steer
var ride := -1                   # the lift being ridden, or -1
var ride_dir := 1
var ride_cd := 0.0               # no getting straight back on for 0.6 s
var clock := 0.0                 # this fighter's own running time (lift, trampoline and portal cooldowns)
var death_gun: Array = []        # [id, bullets, skin] of the gun held when last eliminated, or empty
var wading := false
var wade_below := 0.25   # (wading slows you only below this: the Mansion's pool; Lighthouse Cove sets it from its tide)
## out of your depth (Lighthouse Cove, cove.gd _deep_water): held up at the surface with your feet at float_y, you
## paddle about yourself at PADDLE_MUL of a run (Pete, 12 Dec: it "pulls you in weird directions and not natural/able to
## walk around"); jump kicks you up, to catch a ledge. The sea drifts you towards the nearest way out (sea_pull) only
## once you've let go for FLOAT_IDLE seconds; bots always take the drift
const PADDLE_MUL := 0.45
const FLOAT_IDLE := 1.0
var afloat := false
var float_y := 0.0
var sea_pull := Vector3.ZERO
var _float_idle := 0.0
var _step_dy := 0.0              # camera lag after a step-up (smooths kerbs, sills and odd steps)
var _climb_help := -1            # (the Valley) mantling and steeper slopes: 1 on, 0 off, -1 not looked yet
var mantles := 0                 # (the checks)
var lift_arm := true             # leave a lift before it takes you again              # in the indoor pool: 20% slower (set by the Mansion features)

# health
var alive := true
var hp := HP_MAX
var hp_max := HP_MAX     # (King of the Hill: double for the king, king_mode.gd)
var speed_mul := 1.0     # (King of the Hill: 1.25 for the king)
var downed := false
var dhp := 0.0
var bleed := 0.0
var revive := 0.0
var last_hurt := -99.0
var last_by: Node = null
var respawn_t := 0.0
var _sinking := false
var shield_t := 0.0
var shield_whole := 0.0   # how long the cover you have now was when it began (the HUD's bar)
var shield_gold := false  # (King of the Hill) it's the crown's: a gold bubble
var _shield_was := 0.0
var stars := 0
var marked := false              # 8+ stars: outlined through walls for everyone
var kills := 0
var streak := 0                  # kills since you last died (faster regen)
var lost_streak := 0             # (Kill Race) the streak you had when you were last put out: a shutdown if 3 or more
var race_fire := false           # (Kill Race) ON FIRE, a streak of 3: flames (game/modes/race_fire.gd) and on everyone's minimap
var golden := false              # (Kill Race) the GOLDEN GUN, a streak of 5: every gun you hold is gold and hits GOLD_GUN x
var still_t := 0.0               # seconds standing still on the ground (faster regen, Pete, 10 Dec)
var deaths := 0
var killed_by := {}              # who has eliminated you this match: their instance id → how many times (the death card's head-to-head, Pete, 10 Dec)

# weapons
var gun_id := ""                 # "" = no gun
var ammo := 0
var has_bat := true               # everyone carries a bat (Pete, 26 Nov: no fists)
var bat_skin := "classic"        # the bat's skin (WeaponModel.SKINS), picked at random every spawn; gold hits twice as hard
var gun_skin := "classic"        # the gun's, from the pickup
var empty_gun: Array = []        # [id, skin] of the gun you emptied: the open shop refills it (Pete, 5 Dec); [] = none
var out_of_ammo_n := 0           # counts running out and each pull on an empty gun: the HUD shakes the ammo box (8 Dec)
var swap_offer: Node = null       # a gun pickup you're standing on and could swap your gun for (interact)
var swap_offer_t := 0.0
## gadgets (Pete, 26 Nov; gadgets/gadgets.gd): proximity mines and stun grenades, up to ITEMS_MAX of each (Pete, 4 Dec:
## "You should be able to collect multiple lethals"; was one of each)
const ITEMS_MAX := 3
var mines := 0
var stuns := 0
var has_mine: bool:
	get:
		return mines > 0
	set(v):
		mines = maxi(mines, 1) if v else 0
var has_stun: bool:
	get:
		return stuns > 0
	set(v):
		stuns = maxi(stuns, 1) if v else 0
var last_item := ""               # "mine" or "stun": the one picked up last, which right click uses first (Pete, 27 Nov)
var _last_dmg := 0                # the last hit's damage (how hard a killing hit shoves the body)
var _aim_eaten := false           # this press of aim (right click) used an item, so it doesn't aim too
var throw_aim := false            # (you) holding the throw: the arc shows (gadgets/throw_arc.gd); letting go throws
var _throw_arc: Node3D = null
var _fire_eaten := false          # this press of fire called a stun's throw off, so it doesn't shoot too
var throws_called_off := 0        # (the checks)
var _aim_on := false              # Settings → aim toggle: aiming until you press aim again
var boost_t := 0.0                # speed boost left (seconds)
var boost_kick := 0.0             # 1 as a boost is taken, fading (the view's kick, the HUD's flash)
var _boost_fov := 0.0
var _boost_fx: Node3D
var daze_t := 0.0                 # stunned: a quarter speed, can't attack, jump or use items
var daze_max := 0.0               # how long this stun was when it landed
var flash_a := 0.0                # the white flash of a stun grenade on your own screen (the player)
## (12 Dec, Pete: "Stun still doesn't seem to have much effect?") a stun shows: your flash holds a moment, the view
## reels, your ears ring and the rest goes dull (Sfx.muffle); everyone sees the stunned body sway under dizzy stars
const FLASH_HOLD := 0.4           # the flash stays full this long
const FLASH_FADE := 0.7           # then fades this much a second while stunned (1.2 otherwise)
var _dizzy: Node3D = null
var zip_ride := false             # on a zipline (ziplines/ziplines.gd moves you)
var zip_handle := Vector3.INF     # where the handle is, for the hands
var _fire_was := false            # fire was held last tick (single-shot weapons need a fresh pull)
var _fire_ads_t := 0.0            # firing aims for you (Pete, 26 Nov): you stay aimed this long after letting go
var _draw_id := ""                # the bow or launcher being held ready (fires on letting go)
var _draw_cancel := false         # right click called the drawn shot off: fire stays down without aiming till let go
var slot := "melee"              # "melee" (fists or bat), "gun" or (Hide & Seek) "binos"
var fire_t := 0.0
## (you, 16 Dec, a review's feel list) a pull of a one-shot-a-pull gun, or the let-go of a held one (the shotgun, the
## launcher, the snipers), up to FIRE_BUFFER before it's ready again isn't lost: it fires the moment it's ready
const FIRE_BUFFER := 0.12
var _fire_buf := 0.0
var _buf_id := ""
var swap_t := 0.0
var bloom := 0.0
var ads := false
var ads_k := 0.0                 # 0 = hip, 1 = fully aimed
## (Pete, 18 Dec: "I still want the ADS you get in TPV as FPV") aiming a gun in third person, the view goes in from
## over your shoulder to your eye and you get the first-person sights: the gun's own sight, a sniper's scope, the
## launcher's optic, their full zoom. It comes back out as the gun comes down. Till then third person only zoomed in
## to 45 degrees over the shoulder, with the crosshair and no sights (so a sniper had no scope).
var aim_view := 0.0              # 0 = over the shoulder, 1 = at your eye
var _aim_fp := false             # the view is close enough in to be first person: your body out of the way, hands up
const AIM_VIEW_IN := 0.08        # seconds in (the gun's own time to the eye is 0.05 to 0.12)
const AIM_VIEW_OUT := 0.1        # seconds back out
const AIM_VIEW_FP := 0.7         # from here in it's first person (the camera is under a metre from your eye)
var punch_left := false
var swing_t := 0.0
const SWING := 0.3               # a bat swing (or a punch) lasts this long on screen (Pete, 27 Nov: a more obvious swing; was 0.26)
var _trail: MeshInstance3D       # the faint streak behind a swung bat (weapons/swing_trail.gd)
var _bat_marks: Array = []       # the visible bat's tip and middle: [view tip, view mid, held tip, held mid]
var kick_t := 0.0
var shots := 0
## combat feel (AAA phase 2): the view's jolt (pitch, yaw, roll; springs back), the aim's climb still to come back
## down once you stop firing, the gun's sway behind your turns and its bob as you move
var punch := Vector3.ZERO
var trauma := 0.0   # the view's shake, 0-1 (shake(); it falls away by itself, and its square is what you see)
var _climb_debt := 0.0
var _since_shot := 9.0
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _bob_ph := 0.0
var _kick_rise := 0.05
var _kick_back := 0.03

var _shape: CapsuleShape3D
var _cs: CollisionShape3D
var _body_mesh: MeshInstance3D
var _body_mat: StandardMaterial3D
var _bubble: Node3D               # the protection bubble (shield/shield.gd)
var _pivot: Node3D
var _arm: SpringArm3D
var cam: Camera3D
var _held: Node3D                # weapon in the hand, seen in third person and by everyone else
var _view: Node3D                # first person hands and weapon, on the camera
var _view_model: Node3D
var view_front := 0   # (the checks) the first-person weapon's surfaces drawn in front of the world
var _held_model: Node3D
var _held_lift := 0.0           # the weapon in the hand turned up out of a wall's way: radians for a gun, 0..1 for the bat
var _held_pull := 0.0           # and a gun drawn back towards her (m), when the wall is nearer than its grip
var _held_shift := Vector3.ZERO # that, as the move made this frame (the hands go with it)
var _bat_ready := 0.0           # 0 = the bat carried on the shoulder, 1 = held up in both hands ready to swing
var _hands: Array = []           # the first person hands on the bat or the gun (view_hands.gd)
var _bat_back := 1.0             # first person: the bat coming back to rest after a swing (0..1)
const BAT_BACK := 0.2            # and how long that takes
var _eye := EYE
var _jump_held := false
var _coyote_t := 99.0   # s since you last stood on something (99 once a jump has used it)
var _jump_buf := 0.0    # s left of a jump pressed in the air, waiting for the ground
var late_jumps := 0     # (the checks) jumps taken just off an edge
var early_jumps := 0    # (the checks) jumps taken from a press just before landing
var _shown_weapon := "?"
var _look_pad := Vector2.ZERO
var _step_dist := 0.0
var _step_n := 0
var step_kind := ""              # what the last step landed on (audio/surfaces.gd, 8 Dec)
var steps_by_kind := {}          # (the checks) steps taken on each kind
var _last_take := 0
var _air_t := 0.0
var _fall_v := 0.0       # the fastest you've been falling since you left the ground (m/s), for the landing's weight
var _land_u := 1.0       # (you) the landing's dip of the view: 0 at touchdown, 1 done
var _land_depth := 0.0   # how far it dips (m)
var land_dips := 0       # (the checks) landings that dipped the view
var _rung_dist := 0.0   # metres climbed since the last rung tap
var _rung_n := 0
var _pad_used := false
var _tilt_t := 0.0          # how long the look stick has been held right over (it turns faster)

func _ready() -> void:
	bat_skin = WeaponModel.SKINS.pick_random()
	collision_layer = LAYER_BODY
	collision_mask = LAYER_WORLD | LAYER_BODY
	_shape = CapsuleShape3D.new()
	_shape.radius = RADIUS
	_shape.height = HEIGHT
	_cs = CollisionShape3D.new()
	_cs.shape = _shape
	_cs.position.y = HEIGHT * 0.5
	_cs.name = "Shape"
	add_child(_cs)
	# grey capsule figure with a coloured band (you = blue, everyone else red)
	_body_mesh = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = RADIUS
	cm.height = HEIGHT
	_body_mesh.mesh = cm
	_body_mesh.position.y = HEIGHT * 0.5
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.72, 0.72, 0.74)
	_body_mesh.material_override = _body_mat
	add_child(_body_mesh)
	chute = Chute.new()   # the parachute's canopy, hidden till it opens (its mesh is built once, here, not mid-fall)
	chute.fighter = self
	add_child(chute)
	var band := MeshInstance3D.new()
	var bandm := CylinderMesh.new()
	bandm.top_radius = RADIUS + 0.02
	bandm.bottom_radius = RADIUS + 0.02
	bandm.height = 0.16
	band.mesh = bandm
	var bandmat := StandardMaterial3D.new()
	bandmat.albedo_color = band_color
	band.material_override = bandmat
	band.position = Vector3(0, HEIGHT * 0.12, 0)
	_body_mesh.add_child(band)
	var visor := MeshInstance3D.new()   # a dark visor so you can see which way a figure faces
	var vm := BoxMesh.new()
	vm.size = Vector3(0.5, 0.16, 0.2)
	visor.mesh = vm
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.12, 0.12, 0.14)
	visor.material_override = vmat
	visor.position = Vector3(0, HEIGHT * 0.33, RADIUS - 0.04)
	_body_mesh.add_child(visor)
	# the protection bubble: the spawn shield, the cover after getting up, a new king's (shield/shield.gd)
	_bubble = Shield.new()
	add_child(_bubble)
	# held weapon in the right hand (body faces +Z, so the right hand is at -X)
	_held = Node3D.new()
	_held.position = Vector3(-0.42, 0.15, 0.32)
	_held.rotation.y = PI    # models point down -Z
	_body_mesh.add_child(_held)
	_make_model()
	# drawn between physics ticks (review, 2 Dec): movement and the view ran at the 120 Hz tick, so on a 144/165 Hz
	# screen they juddered. Fighters (and their camera) are interpolated; the rest of the game is left as it was
	# (main.gd turns it off at the root). Teleports call reset_physics_interpolation() so they don't slide.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	# camera rig: pivot at the eyes, spring arm for the third person view (pulls in when a wall is behind you)
	_pivot = Node3D.new()
	_pivot.position.y = EYE
	add_child(_pivot)
	_arm = SpringArm3D.new()
	_arm.collision_mask = LAYER_WORLD
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.add_excluded_object(get_rid())
	_pivot.add_child(_arm)
	cam = Camera3D.new()
	cam.current = is_player
	cam.near = 0.05
	_arm.add_child(cam)
	# first person: the weapon's holder (the bat and the guns have their own hands, view_hands.gd). With fists
	# nothing is shown (Pete, 10 Dec: "remove the random blue circles for fists too - just have nothing"; they were
	# two blue balls, seen by Hide & Seek's hiders)
	_view = Node3D.new()
	cam.add_child(_view)
	# other players are never a moving floor: standing on someone who respawns or gets moved must not launch you
	platform_floor_layers = LAYER_WORLD
	platform_wall_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_snap_length = STEP + 0.1
	floor_max_angle = deg_to_rad(50)
	apply_camera_mode()
	_refresh_weapon_models()

# ---------------------------------------------------------------- views and models

## the rigged character, if this one has been built (characters/<id>/<id>.glb); otherwise the grey capsule stays
func _make_model() -> void:
	var cid := character if character != "" else display_name.to_lower().replace(" ", "")
	if not CharacterModel.exists(cid):
		return
	character = cid
	model = CharacterModel.new()
	model.name = "Model"
	add_child(model)
	model.setup(cid)
	_body_mesh.mesh = null
	for c in _body_mesh.get_children():
		if c != _held:
			c.queue_free()

## put a different rigged character on this fighter (the checks and, later, character select)
func switch_character(cid: String) -> void:
	if model:
		model.queue_free()
		remove_child(model)
		model = null
	character = cid
	_make_model()
	if model:
		model.restart()
		apply_camera_mode()
	_shown_weapon = ""   # the first-person hands take the new character's colours
	_refresh_weapon_models()
	model_changed.emit()

func apply_camera_mode() -> void:
	var fp := first_person()
	_arm.spring_length = 0.0 if fp else (EMOTE_ARM if _emote_view else 4.2)
	_arm.position = Vector3.ZERO if fp else (Vector3(0, 0.2, 0) if _emote_view else Vector3(0.9, 0.55, 0))   # over the right shoulder
	_emote_turn = _emote_side(PI) if _emote_view else 0.0   # (dancing: the camera comes round in front of you)
	_arm.rotation.y = _emote_turn
	_body_mesh.visible = (not fp) and alive
	_view.visible = fp and alive and is_player and not lying   # (flat on the floor: no hands up in front of you)
	if model:
		model.set_shadow_only(fp and alive)
	cam.fov = Settings.fov

func first_person() -> bool:
	return is_player and (Settings.camera_mode == "first" or _aim_fp) and not downed and not _emote_view

## aiming a gun in third person: should the view be on its way in to your eye? Not on a ladder, a zip or under the
## parachute, where the first-person gun is put away
func _aim_view_wanted() -> bool:
	return is_player and ads and alive and not downed and not lying and not _emote_view and slot == "gun" \
			and Settings.camera_mode != "first" and not chute_on and not zip_ride and not (on_ladder and not is_on_floor())

## straight back over the shoulder (down, out, a new match)
func _aim_view_off() -> void:
	aim_view = 0.0
	_aim_fp = false

## ---- emotes in play (15 Dec, the review's tier 2): a dance or a cheer where you stand, on B or D-pad up ("emote").
## Standing on the ground only; it ends when you move, jump, fire, aim or are hit. While yours lasts the camera
## comes round in front of you, in first person too, so you see it. Each press is the next of PLAY_EMOTES. Bots
## cheer after an elimination when nobody is about (bot_brain.gd).
const PLAY_EMOTES := ["dance_raise_roof", "cel_cheer", "dance_shimmy", "cel_flex", "dance_kick_step", "dance_twist",
		"dance_salsa", "dance_arm_wave", "dance_running_man", "cel_arms_back"]
var _emote_view := false
var _emote_n := -1
var emotes_done := 0              # (the checks)
var _emote_turn := 0.0            # how far round you the camera stands: PI in front, 0 behind
const EMOTE_ARM := 3.4            # metres out
const EMOTE_ROOM := 2.4           # this much clear is enough to see all of you
const EMOTE_SIDES := [PI, PI - 0.5, PI + 0.5, PI - 1.0, PI + 1.0, PI - 1.6, PI + 1.6, PI - 2.2, PI + 2.2, 0.0]

## the way round you for the dance's camera: `now` while it has the room, else the nearest to your front that does, or
## whichever has the most (16 Dec: facing a wall the arm was pushed back in past you, and you saw the room behind)
func _emote_side(now: float) -> float:
	if not is_inside_tree() or _emote_room(now) >= EMOTE_ROOM:
		return now
	var best := now
	var most := 0.0
	for a: float in EMOTE_SIDES:
		var r := _emote_room(a)
		if r >= EMOTE_ROOM:
			return a
		if r > most + 0.1:
			most = r
			best = a
	return best

func _emote_room(a: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _arm.shape
	q.collision_mask = LAYER_WORLD
	q.exclude = [get_rid()]
	var b := Basis.from_euler(Vector3(pitch, yaw + PI, 0.0))
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (_eye + _step_dy) + b * Vector3(0.0, 0.2, 0.0))
	q.motion = b * Basis(Vector3.UP, a) * Vector3(0.0, 0.0, EMOTE_ARM)
	return get_world_3d().direct_space_state.cast_motion(q)[0] * EMOTE_ARM

func emote_now(which := "") -> bool:
	if model == null or not alive or downed or lying or zip_ride or not is_on_floor() \
			or Vector2(velocity.x, velocity.z).length() > 0.8 or (game != null and not game.fighting()):
		return false
	_emote_n += 1
	model.emote(which if which != "" else PLAY_EMOTES[_emote_n % PLAY_EMOTES.size()])
	emotes_done += 1
	return model.is_emoting()

func emoting() -> bool:
	return model != null and model.is_emoting()

func stop_emote() -> void:
	if model:
		model.stop_emote()

## yours: the camera out in front while it lasts, and any button ends it (that press does nothing else)
func _emote_input() -> void:
	if emoting() and (in_fire or in_aim or in_jump):
		stop_emote()
		in_fire = false
		in_aim = false
		in_jump = false
	if _emote_view != emoting():
		_emote_view = emoting()
		apply_camera_mode()

func current_weapon() -> String:
	if slot == "binos" and is_instance_valid(binos):   # (Hide & Seek: the binoculars as a weapon of their own, Pete, 14 Dec)
		return "binos"
	if slot == "gun" and gun_id != "":
		return gun_id
	return "bat" if has_bat else "fists"

func _refresh_weapon_models() -> void:
	var id := current_weapon()
	var gilt := golden and id != "bat" and id != "fists"   # (Kill Race's GOLDEN GUN: the whole gun gold)
	var shown := "%s:%s%s" % [id, bat_skin if id == "bat" else gun_skin, ":gilt" if gilt else ""]
	if shown == _shown_weapon:
		return
	_shown_weapon = shown
	if _held_model:
		_held_model.queue_free()
	if _view_model:
		_view_model.queue_free()
	_held_model = WeaponModel.make(id, bat_skin if id == "bat" else gun_skin)
	_held.add_child(_held_model)
	_view_model = WeaponModel.make(id, bat_skin if id == "bat" else gun_skin, true)
	if gilt:
		WeaponModel.gild(_held_model)
		WeaponModel.gild(_view_model)
	_view.add_child(_view_model)
	if is_player:   # drawn in front of the world, so a wall you're up against doesn't swallow it (view_hands.gd in_front)
		view_front = ViewHands.in_front(_view_model)
	_bat_marks = []
	_held_lift = 0.0
	_held_pull = 0.0
	_held_shift = Vector3.ZERO
	_bat_back = 1.0   # a newly drawn bat is at rest, not part-way back from a swing made before the switch
	if id == "bat":
		for m in [_view_model, _held_model]:
			_bat_marks.append(m.find_child("Tip", true, false))
			_bat_marks.append(m.find_child("Mid", true, false))
	# the first-person hands on it (view_hands.gd; Pete, 7 Dec): your character's own hand and sleeve colours, one
	# on the bat's handle, both on a gun. They are on the weapon, so they move with it; each sleeve is turned to
	# its elbow every frame (_update_view)
	var cols := ViewHands.colours(model)
	if is_player and Uniform.worn(model):   # (Hide & Seek: a seeker's red uniform, Pete, 12 Dec)
		cols = cols.duplicate()
		cols["sleeve"] = Uniform.RED
	_hands = ViewHands.add(_view_model, id, cols) if is_player else []
	if is_player:
		WeaponModel.plain_sight(_view_model)   # (your own hands: no marked player's red over them either)
	weapon_changed.emit()

## where shots come from: the barrel tip of the visible weapon
func muzzle_pos() -> Vector3:
	var model := _view_model if first_person() else _held_model
	if model:
		var m := model.find_child("Muzzle", true, false)
		if m:
			return (m as Node3D).global_position
	return eye_pos() + aim_forward() * 0.9

func eye_pos() -> Vector3:
	return _pivot.global_position

func aim_forward() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func right() -> Vector3:
	return Vector3(-cos(yaw), 0, sin(yaw))

func place(p: Vector3, y: float) -> void:
	global_position = p
	yaw = y
	_turn_left = 0.0
	pitch = 0.0
	velocity = Vector3.ZERO
	teleported()

## a jump to somewhere else (placed, respawned, a portal): drawn there at once, not slid there between ticks
func teleported() -> void:
	if _pivot:
		_pivot.rotation = Vector3(pitch, yaw + PI, 0)
	if is_inside_tree():
		reset_physics_interpolation()

## the match's time as this fighter has lived it: stands still while the game is paused (16 Dec: it was the PC's clock,
## so a pause of 2 s let your health start coming back the moment you went on, and shortened the bots' memories)
func _now() -> float:
	return _game_t

var _game_t := 0.0

# ---------------------------------------------------------------- input (you)

func _unhandled_input(e: InputEvent) -> void:
	if not is_player:
		return
	if e is InputEventMouseMotion or e is InputEventKey:
		_pad_used = false
	elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
		_pad_used = true
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# aiming down sights slows the look to 65% of your sensitivity, times Settings → Aim sensitivity (less again
		# with the crossbow's 2x and through the launcher's optic, weapons.gd ADS look)
		var s := 0.0006 * (0.5 + Settings.sensitivity * 0.25) * (lerpf(1.0, 0.65 * _ads_look() * Settings.ads_sensitivity / 100.0, ads_k)) * _binos_look()
		yaw -= e.relative.x * s
		_look_pitch(-e.relative.y * s * (-1.0 if Settings.invert_y else 1.0))
	if e.is_action_pressed("emote") and not (e is InputEventJoypadButton and dpad_zooms()):   # (18 Dec: D-pad up zooms a scope too)
		emote_now()
	if e.is_action_pressed("camera_toggle"):
		Settings.camera_mode = "first" if Settings.camera_mode == "third" else "third"
		Settings.save()
		apply_camera_mode()
	if e.is_action_pressed("crouch") and not downed and not Settings.crouch_hold:
		_crouch_press()
	if throw_aim and e.is_action_pressed("fire"):
		# (16 Dec, a review's feel list) holding a stun grenade's throw: fire calls it off and you keep the grenade;
		# that press of fire shoots nothing (till it's let go)
		throw_aim = false
		_fire_eaten = true
		throws_called_off += 1
		return
	if e.is_action_pressed("aim") and in_fire and _draw_id != "" and _draw_id == current_weapon():
		# the crossbow, launcher or shotgun drawn: right click calls the shot off and lowers it (Pete, 9 Dec: "like
		# snipers"); letting go of fire then shoots nothing, and holding aim doesn't raise it again till you let go
		_draw_id = ""
		_draw_cancel = true
		_fire_ads_t = 0.0
		_aim_eaten = true
	elif e.is_action_pressed("aim") and slot != "binos" and game != null and game.get("hide_seek") != null and game.hide_seek.is_seeker(self):
		game.hide_seek.throw_bat(self)   # (Hide & Seek: right click throws a seeker's bat, Pete, 11 Dec; bat_throw.gd)
		_aim_eaten = true
	elif e.is_action_pressed("aim") and slot != "binos" and (has_mine or has_stun) and not downed and daze_t <= 0.0:
		if item_next() == "stun":
			throw_aim = true   # (4 Dec) held: the arc shows; let go to throw (_read_player_input)
		else:
			use_item()   # right click uses your item; with none, it aims (Pete, 27 Nov)
		_aim_eaten = true
	elif e.is_action_pressed("aim") and Settings.aim_toggle:
		_aim_on = not _aim_on
	# (Hide & Seek: with the binoculars in your hands and up at your eyes, left click tags the hider seen through them,
	# Pete, 13 Dec; it was right click till they became a weapon of their own, 14 Dec)
	if e.is_action_pressed("fire") and slot == "binos" and is_instance_valid(binos) and game != null and game.get("hide_seek") != null:
		game.hide_seek.binos_fire(self)
	var zd := _zoom_step(e)
	if zd != 0:   # (a sniper scoped: the wheel or d-pad up and down zoom it, not swap weapons)
		scope_zoom(zd)
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(binos) and binos.up():   # (Hide & Seek's binoculars up: the same zooms them, 2x to 6x)
		var bd := _zoom_step(e, true)
		if bd != 0:
			binos.step(bd)
			get_viewport().set_input_as_handled()
			return
	if e.is_action_pressed("weapon_melee"):
		select_slot("melee")
	elif e.is_action_pressed("weapon_gun"):   # (with no gun and binoculars, Hide & Seek: the binoculars)
		select_slot("binos" if gun_id == "" and is_instance_valid(binos) else "gun")
	elif e.is_action_pressed("weapon_next"):
		select_slot(_next_slot())
	elif e.is_action_pressed("interact") and is_instance_valid(swap_offer) and swap_offer_t > 0.0:
		swap_offer.swap(self)
	elif e.is_action_pressed("use_mine") and is_instance_valid(binos) and not has_mine:
		select_slot("melee" if slot == "binos" else "binos")   # (Q flicks to the binoculars and back)
	elif e.is_action_pressed("use_mine"):
		use_mine()
	elif e.is_action_pressed("use_stun") and has_stun and not downed and daze_t <= 0.0:
		throw_aim = true
	elif e.is_action_pressed("weapon_fists"):
		select_slot("melee")

func _read_player_input(dt: float) -> void:
	in_move = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	in_jump = Input.is_action_pressed("jump")
	if not Input.is_action_pressed("fire"):
		_fire_eaten = false
	in_fire = Input.is_action_pressed("fire") and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or force_input) and not _fire_eaten
	# the stun throw: held, the arc shows; let go of both buttons and it's thrown (Pete, 4 Dec: easier to aim)
	if throw_aim:
		if not has_stun or downed or not alive:
			throw_aim = false
		elif not Input.is_action_pressed("use_stun") and not Input.is_action_pressed("aim"):
			throw_aim = false
			use_stun()
	if not Input.is_action_pressed("aim"):
		_aim_eaten = false
	if Settings.aim_toggle:
		_aim_on = _aim_on and (slot == "binos" or not Weapons.is_melee(current_weapon())) and not downed and alive
		in_aim = _aim_on
	else:
		in_aim = Input.is_action_pressed("aim") and not _aim_eaten
	_emote_input()
	_crouch_input(dt)
	# controller right stick looks around: its own deadzone and a curve (fine aim near the middle, full speed at the
	# edge), and held right over it turns faster after a moment (controller pass, AAA phase 6)
	var raw := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0)
	var look := pad_look(raw)
	_tilt_t = _tilt_t + dt if raw.length() > 0.93 else 0.0
	_assist_find()
	if look != Vector2.ZERO:
		_pad_used = true
		var boost := 1.0 + 0.6 * clampf((_tilt_t - 0.2) / 0.35, 0.0, 1.0)
		var r := 2.6 * (0.5 + Settings.pad_sensitivity * 0.15) * lerpf(1.0, 0.6 * _ads_look() * Settings.ads_sensitivity / 100.0, ads_k) * boost * _binos_look() * _assist_slow()
		yaw -= look.x * r * dt
		_look_pitch(-look.y * r * 0.7 * dt * (-1.0 if Settings.pad_invert_y else 1.0))
	_aim_assist(dt)

## turn you to face yaw y over a moment rather than at once (16 Dec: grabbing a zipline); your own look still adds on
var _turn_left := 0.0
func turn_to(y: float) -> void:
	_turn_left = wrapf(y - yaw, -PI, PI)

## your own look up or down (mouse or stick). Pulled down against a gun's climb, it counts against the climb-back
## (_recoil's _climb_debt): the aim used to come 65% of the way down after a burst whatever you'd already pulled, so
## holding the climb down left you aiming low once you stopped (16 Dec, a review's feel list)
func _look_pitch(d: float) -> void:
	var was := pitch
	pitch = clamp(pitch + d, -1.45, 1.45)
	if pitch < was and _climb_debt > 0.0:
		_climb_debt = maxf(0.0, _climb_debt - (was - pitch) / 0.65)

## how much slower you look while aimed with this gun, on top of the usual (weapons.gd ADS); a sniper zoomed past its
## own magnification slows with it, so the crosshair moves across the target as fast at any zoom
func _ads_look() -> float:
	var adsd := Weapons.ads(current_weapon())
	if String(adsd.get("sight", "")) == "scope":
		return float(adsd.look) * float(adsd.zoom_x) / zoom_x()
	return float(adsd.look)

## the snipers' zoom (Pete, 12 Dec: "Allow zoom in & out with the sniper up to 6x zoom", "fixed notches of 1 zoom at a
## time"): 2x to 6x, one notch at a time, starting at the gun's own (rounded) each time you take up another kind
const SCOPE_MIN := 2
const SCOPE_MAX := 6
var scope_x := 0
var _scope_for := ""
var _zx_shown := 0.0   # the magnification on screen, easing to the notch

## the magnification aimed now: a sniper's notch, else the gun's own zoom_x (0 for guns zoomed by field of view)
func zoom_x() -> float:
	var id := current_weapon()
	var adsd := Weapons.ads(id)
	if String(adsd.get("sight", "")) != "scope":
		return float(adsd.get("zoom_x", 0.0))
	if _scope_for != id:
		_scope_for = id
		scope_x = clampi(roundi(float(adsd.zoom_x)), SCOPE_MIN, SCOPE_MAX)
	return float(scope_x)

## one notch in (+1) or out (-1), with a soft click; nothing past 2x or 6x
func scope_zoom(d: int) -> void:
	zoom_x()
	var was := scope_x
	scope_x = clampi(scope_x + d, SCOPE_MIN, SCOPE_MAX)
	if scope_x != was:
		Sfx.play_ui(self, "ui_move", -4.0, 0.9 + 0.06 * scope_x)

## the wheel (up in, down out) or the d-pad (up in, down out) while a sniper is aimed in (or, any: binoculars up)
## (18 Dec) the D-pad's up and down zoom what's at your eye just now (a sniper's scope, the binoculars), so they
## don't dance (up, "emote") or show the scores (down, "scoreboard", ui/hud.gd) as well
func dpad_zooms() -> bool:
	return _scoped() or (is_instance_valid(binos) and binos.up())

func _scoped() -> bool:
	return slot == "gun" and ads_k >= 0.5 and not downed and String(Weapons.ads(current_weapon()).get("sight", "")) == "scope"

func _zoom_step(e: InputEvent, any := false) -> int:
	if not any and not _scoped():
		return 0
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			return 1
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return -1
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_DPAD_UP:
			return 1
		if e.button_index == JOY_BUTTON_DPAD_DOWN:
			return -1
	return 0

## the look slowed with the binoculars' zoom, so things cross the lenses as fast at any zoom
func _binos_look() -> float:
	if not is_instance_valid(binos) or not binos.up():
		return 1.0
	return 1.4 / maxf(1.0, binos.view_x())

## how far up your binoculars are (0 down, 1 at your eyes), 0 without them
func binos_k() -> float:
	return float(binos.up_k) if is_instance_valid(binos) else 0.0

## aimed through the launcher's optic or the HDR's scope in first person: the gun gives way to it (the HUD draws it)
func scoped() -> bool:
	if not is_player or not alive or downed or not first_person() or ads_k < 0.9:
		return false
	return slot == "gun" and String(Weapons.ads(current_weapon()).sight) in ["rpg", "scope"]

## the look stick after its deadzone (0.12, measured round the middle) and a curve (power 1.6)
static func pad_look(raw: Vector2) -> Vector2:
	var m := raw.length()
	if m <= 0.12:
		return Vector2.ZERO
	return raw / m * pow(minf(1.0, (m - 0.12) / 0.88), 1.6)

## a rumble on the controller (Settings → Vibration), for you only: weak and strong motors 0-1, for `secs`
func rumble(weak: float, strong: float, secs: float) -> void:
	if not is_player or autopilot or not Settings.vibration:
		return
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs)

## controller only (Settings → Aim assist: Off / Easy bots only / On; On by default since 18 Dec, Pete: the review's
## P7, it was Easy bots only): while you look around with the stick or fire with the trigger, your aim drifts gently
## onto anyone you could hurt within 8° of it and 40 m away, in sight, and the stick turns slower over them (to 55%
## of its speed with them dead ahead, full speed again 5° off)
const ASSIST_A := 8.0           # degrees off your aim it reaches
const ASSIST_SLOW := 0.55       # the stick's speed with them dead ahead
const ASSIST_SLOW_A := 5.0      # and back to full this many degrees off
var _assist_at := Vector3.INF   # who it found this frame (where it aims on them), or INF
var _assist_a := PI             # and how far off your aim, radians

func assist_on() -> bool:
	return _pad_used and game != null and Settings.aim_assist != "off" and not (Settings.aim_assist == "easy" and Settings.bots != "easy")

## the one to drift onto and slow over: anyone you could hurt, in sight, nearest your aim within ASSIST_A
func _assist_find() -> void:
	_assist_at = Vector3.INF
	_assist_a = PI
	if not assist_on():
		return
	var eye := eye_pos()
	var fwd := aim_forward()
	var best_a := deg_to_rad(ASSIST_A)
	for o in game.fighters:
		if not can_hurt(o):   # (18 Dec: it was anyone alive, so it pulled onto non-kings, team-mates, the jailed and the shielded)
			continue
		var tp: Vector3 = o.global_position + Vector3.UP * (0.4 if o.downed else 1.3)
		var d := tp - eye
		if d.length() > 40.0:
			continue
		var a := fwd.angle_to(d.normalized())
		if a < best_a:
			var q := PhysicsRayQueryParameters3D.create(eye, tp, LAYER_WORLD)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best_a = a
				_assist_a = a
				_assist_at = tp

## the stick's speed over someone (1 with no one near your aim)
func _assist_slow() -> float:
	if _assist_at == Vector3.INF:
		return 1.0
	return lerpf(ASSIST_SLOW, 1.0, clampf(_assist_a / deg_to_rad(ASSIST_SLOW_A), 0.0, 1.0))

func _aim_assist(dt: float) -> void:
	if _assist_at == Vector3.INF:
		return
	var pad_active := pad_look(Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0)) != Vector2.ZERO or Input.get_action_strength("fire") > 0.3
	if not pad_active:
		return
	var eye := eye_pos()
	var best: Vector3 = _assist_at
	var d2 := best - eye
	var want_yaw := atan2(d2.x, d2.z)
	var want_pitch := atan2(d2.y, Vector2(d2.x, d2.z).length())
	yaw += clampf(wrapf(want_yaw - yaw, -PI, PI), -1.2 * dt, 1.2 * dt)
	pitch = move_toward(pitch, want_pitch, 0.8 * dt)

## the wheel's or RB's next weapon: the bat, your gun, then (Hide & Seek) the binoculars, round again
func _next_slot() -> String:
	var all := ["melee"]
	if gun_id != "":
		all.append("gun")
	if is_instance_valid(binos):
		all.append("binos")
	return all[(all.find(slot) + 1) % all.size()]

func select_slot(s: String) -> void:
	if s == "gun" and gun_id == "":
		return
	if s == "binos" and not is_instance_valid(binos):
		return
	if s == slot:
		return
	slot = s
	var w := Weapons.stat(current_weapon())
	swap_t = float(w.get("swap", SWAP))
	ads = false
	if is_player:
		Sfx.play(get_parent(), "swap", global_position, -8.0, 1.0, 8.0)
	_refresh_weapon_models()

## marked (8+ stars): Godot's X-ray stencil draws the body in red wherever a wall hides it, for everyone
func set_marked(on: bool) -> void:
	if on == marked:
		return
	marked = on
	refresh_mark()

## the marked colour again (the colour-blind setting changed)
func refresh_mark() -> void:
	var on := marked
	_body_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY if on else BaseMaterial3D.STENCIL_MODE_DISABLED
	_body_mat.stencil_color = preload("res://ui/ui_style.gd").col("marked")
	if model:
		model.set_marked(on)

# ---------------------------------------------------------------- pickups

func can_take_gun() -> bool:
	return alive and not downed and not (gun_id != "" and ammo >= Weapons.keep_at(gun_id))

## the same gun as yours: you take its ammo instead (Pete, 4 Dec: "if you find the same weapon as you have then you
## just get the ammo for it"), up to AMMO_MAX_MUL full loads
const AMMO_MAX_MUL := 2

func ammo_cap(id: String) -> int:
	return Weapons.full(id) * AMMO_MAX_MUL

func can_take_ammo(id: String) -> bool:
	return alive and not downed and gun_id == id and ammo < ammo_cap(id)

## adds up to `bullets` to your gun; returns how many it took
func give_ammo(bullets: int) -> int:
	var took := mini(bullets, ammo_cap(gun_id) - ammo)
	ammo += took
	if took > 0:
		empty_gun = []   # (your empty gun has bullets again)
	return took

func can_take_bat() -> bool:
	return alive and not downed and not has_bat

func give_gun(id: String, bullets := Weapons.AMMO, skin := "classic") -> void:
	gun_id = id
	gun_skin = "gold" if golden else skin   # (Kill Race's GOLDEN GUN: whatever you pick up is gold)
	ammo = bullets
	empty_gun = []   # (a new gun replaces the empty one waiting for the shop)
	slot = "gun"
	swap_t = float(Weapons.stat(id).get("swap", SWAP))
	fire_t = 0.0   # a new gun doesn't wait out the last one's gap (the crossbow's 1.8 s)
	_refresh_weapon_models()

## (Kill Race) the hands' and the back's weapons again: the gun just turned gold
func refresh_weapons() -> void:
	_refresh_weapon_models()

## what your shots' damage is multiplied by: Easy bots' less, Kill Race's golden gun more
const GOLD_GUN := 1.5
func shot_mul() -> float:
	return dmg_mul * (GOLD_GUN if golden else 1.0)

func give_bat() -> void:
	has_bat = true
	_refresh_weapon_models()

# ---------------------------------------------------------------- damage

## (18 Dec) where the hit came from, if not from where src stands: a blast's middle (gadgets.gd explode sets it for
## its take_damage call), so a mine's victim flinches and is thrown away from the mine, not from the one who laid it
var hit_from := Vector3.INF

## where the hit came from: hit_from, else src's position, else INF
func _hit_origin(src: Node) -> Vector3:
	if hit_from != Vector3.INF:
		return hit_from
	if src is Node3D and src != self:
		return (src as Node3D).global_position
	return Vector3.INF

## returns true when this hit put them down or finished them
func take_damage(amount: float, src: Node, head := false, _gun := "") -> bool:
	if not hurtable():
		return false
	var dmg := maxi(1, roundi(amount))
	_last_dmg = dmg
	last_hurt = _now()
	last_by = src
	hurt.emit(dmg, src, head)
	_flinch(dmg, src)
	stop_emote()
	if model and not downed:
		# the bigger flinch for a heavy hit or a headshot, away from where it came from
		var ho := _hit_origin(src)
		model.hurt(dmg >= 40 or head, (ho - global_position) if ho != Vector3.INF else Vector3.ZERO)
	if downed:
		dhp -= dmg
		if dhp <= 0.0:
			_die(src)
			return true
		return false
	# (hits don't touch stamina, nor hold up its refill: Pete, 18 Dec; they took 1.2 a point of damage, so the double
	# jump failed under fire with nothing on the HUD to say why)
	hp = maxf(0.0, hp - dmg)
	if hp <= 0.0:
		if _race():   # (Kill Race, Pete 18 Dec: "Out at once") no downs: 0 health is an elimination
			_die(src)
		else:
			_go_down(src)
		return true
	return false

## whether a hit does anything to this fighter now (take_damage's tests): a spray and the shooter's hit mark only then
## (16 Dec: rockets, their blasts and bolts showed both on a player no hit could hurt)
func hurtable() -> bool:
	if not alive or shield_t > 0.0 or invulnerable:
		return false
	if game != null and game.get("hide_seek") != null:
		return false   # (Hide & Seek: no damage at all; a seeker's bat catches instead, in _melee)
	return not untouchable()

## whether your gun or swing would do anything to o just now, by the mode's rules: your crosshair goes red over them,
## and their aim at you warns you, only then (16 Dec: it was anyone alive, so red over a team-mate or a jailed hider in
## Hide & Seek, over anyone but the king in King of the Hill, and over a player still shielded from their spawn)
func can_hurt(o: Node) -> bool:
	if o == self or not o.alive or o.shield_t > 0.0 or o.invulnerable or o.untouchable():
		return false
	var hs: Node = game.get("hide_seek") if game else null
	if hs != null:   # (no damage in Hide & Seek: a seeker's bat catches a free hider; in jail, a bat bonks a team-mate)
		if not hs.can_swing(self):
			return false
		return hs.is_jailed(o) if hs.is_jailed(self) else hs.catchable(self, o)
	return true

## (Pete, 12 Dec: "In King of the Hill, only the player with the crown can be downed/killed") everyone but the king is
## out of harm's way while the crown is out; one already down (a king who just lost it) can still be finished
func untouchable() -> bool:
	if game == null or game.get("king") == null or downed:
		return false
	return game.king.on and game.king.holder != self

func _go_down(src: Node) -> void:
	downed = true
	lying = false
	dhp = DOWN_HP
	bleed = BLEED
	revive = 0.0
	ads = false
	in_aim = false
	on_ladder = false
	crouching = false
	velocity.x = 0.0
	velocity.z = 0.0
	collision_layer = LAYER_DOWNED
	collision_mask = LAYER_WORLD
	slot = "gun" if slot == "gun" and gun_id != "" else "melee"
	_aim_view_off()
	_refresh_weapon_models()
	Effects.hit_spray(get_parent(), global_position + Vector3.UP * 1.0, Vector3.ZERO, true)
	Sfx.play(get_parent(), "down", global_position, 0.0, 1.0, 30.0)
	apply_camera_mode()
	went_down.emit(src)

## (Hide & Seek's jail, Pete 15 Dec: "you can get downed after 4 hits but only for 2 seconds then get back up") down
## as usual, but up again after secs (nothing can finish you in that mode)
func knock_down(src: Node, secs: float) -> void:
	if downed or not alive:
		return
	_go_down(src)
	revive = clampf(1.0 - secs / GET_UP, 0.0, 1.0)

func _get_up() -> void:
	downed = false
	hp = maxf(1.0, roundf(dhp))   # back up with whatever downed health was left; regen waits the usual 3 s
	if game != null and game.get("hide_seek") != null:
		hp = hp_max   # (Hide & Seek's jail knockdowns: nothing hurts in that mode, so up again whole)
	last_hurt = _now()
	revive = 0.0
	collision_layer = LAYER_BODY
	collision_mask = LAYER_WORLD | LAYER_BODY
	# on to your feet only if there's the height, else a crouch (a crawl can take you under a footbridge)
	crouching = false
	_set_pose_standing()
	if _squeezed():
		crouching = true
		_set_pose_standing()
		_low_roof = true
		low_roof_crouches += 1
	apply_camera_mode()
	# (16 Dec, a review's feel list) up with a whoosh, and UP_GRACE of the spawn shield's cover (its bubble blinks), so
	# getting up isn't straight back down: it ends early if you attack, as the spawn shield does
	shield_t = maxf(shield_t, UP_GRACE)
	_up_grace = true
	Sfx.play(get_parent(), "fistwhoosh", global_position + Vector3.UP, -5.0, 0.7, 14.0, 0.05)
	if is_player:
		_small_sound("crouch", -8.0, 8.0)
		rumble(0.25, 0.1, 0.1)
	got_up.emit()

func _die(src: Node) -> void:
	if model:   # the body is shoved the way the killing hit was going: harder for a bigger hit (a ragdoll, 27 Nov)
		var from: Vector3 = _hit_origin(src)
		if from == Vector3.INF:
			from = global_position - forward()
		model.set_push(global_position - from, clampf(2.0 + _last_dmg * 0.09, 2.5, 8.0), velocity)
	alive = false
	downed = false
	lying = false
	deaths += 1
	lost_streak = streak
	streak = 0
	if src and src != self and "kills" in src:
		src.kills += 1
		src.streak += 1
		if src.get("model") != null and src.model != null:   # (15 Dec) pleased with it
			src.model.face("happy", 2.2)
		if src.has_signal("took_out"):
			src.took_out.emit(self)
		killed_by[src.get_instance_id()] = int(killed_by.get(src.get_instance_id(), 0)) + 1
	collision_layer = 0
	collision_mask = LAYER_WORLD
	velocity = Vector3.ZERO
	respawn_t = game.race.RESPAWN if _race() else RESPAWN   # (Kill Race: 1.5 s)
	death_gun = [gun_id, ammo, "classic" if golden else gun_skin] if gun_id != "" and ammo > 0 else []   # (the match drops it where you fell: collection_game._on_died; a golden gun drops plain: its gold was yours)
	gun_id = ""
	ammo = 0
	empty_gun = []     # (you come back with just the bat)
	has_mine = false   # gadgets are lost with the gun
	has_stun = false
	boost_t = 0.0
	boost_kick = 0.0
	daze_t = 0.0
	if _dizzy:
		_dizzy.visible = false
	if is_player:
		Sfx.muffle(0.0)
	slot = "melee"
	ads = false
	_aim_view_off()
	shield_t = 0.0
	_bubble.clear()
	_set_pose_standing()
	_refresh_weapon_models()
	Effects.hit_spray(get_parent(), global_position + Vector3.UP * 0.5, Vector3.ZERO, true)
	Sfx.play(get_parent(), "kill", global_position, -2.0, 1.0, 40.0)
	apply_camera_mode()
	died.emit(src)

## back in the game at a new spot with just the bat, and a 2 s spawn shield
func respawn_at(p: Vector3, y: float, quiet := false) -> void:
	alive = true
	downed = false
	lying = false
	_sinking = false
	bat_skin = WeaponModel.SKINS.pick_random()   # a new bat skin every spawn (as on the web)
	hp_max = HP_MAX
	speed_mul = 1.0
	hp = HP_MAX
	stamina = STAM_MAX
	shield_t = game.race.SHIELD if _race() else SHIELD   # (Kill Race: 2 s)
	_up_grace = false
	_aim_view_off()
	bloom = 0.0
	collision_layer = LAYER_BODY
	collision_mask = LAYER_WORLD | LAYER_BODY
	ride = -1
	afloat = false
	sea_pull = Vector3.ZERO
	place(p, y)
	_set_pose_standing()
	if model:
		model.restart()
	apply_camera_mode()
	if not quiet:
		Sfx.play(get_parent(), "respawn", global_position, -4.0, 1.0, 20.0)
	respawned.emit()

## (12 Dec, Play again and Quit to menu keep the world: main.gd _reset_match) as this fighter was made, at p: no score,
## just the bat, nothing carried, standing, no spawn shield
func reset_match(p: Vector3, y: float) -> void:
	stars = 0
	set_marked(false)
	kills = 0
	streak = 0
	lost_streak = 0
	race_fire = false
	golden = false
	deaths = 0
	killed_by.clear()
	death_gun = []
	last_by = null
	last_hurt = -99.0
	respawn_t = 0.0
	_sinking = false
	still_t = 0.0
	gun_id = ""
	gun_skin = "classic"
	ammo = 0
	empty_gun = []
	out_of_ammo_n = 0
	swap_offer = null
	swap_offer_t = 0.0
	mines = 0
	stuns = 0
	last_item = ""
	has_bat = true
	slot = "melee"
	boost_t = 0.0
	boost_kick = 0.0
	daze_t = 0.0
	daze_max = 0.0
	flash_a = 0.0
	if _dizzy:
		_dizzy.visible = false
	throw_aim = false
	ads = false
	ads_k = 0.0
	_aim_on = false
	_scope_for = ""   # (a sniper taken up starts at its own zoom again)
	scope_x = 0
	_zx_shown = 0.0
	_draw_id = ""
	_draw_cancel = false
	fire_t = 0.0
	swap_t = 0.0
	in_move = Vector2.ZERO
	in_jump = false
	in_fire = false
	in_aim = false
	_was_held = false
	crouching = false
	_low_roof = false
	on_ladder = false
	zip_ride = false
	zip_handle = Vector3.INF
	_chute_drop()
	wading = false
	air_jumps = 1
	ride_cd = 0.0
	lift_arm = true
	steps_by_kind.clear()
	if is_player:
		Sfx.muffle(0.0)
	respawn_at(p, y, true)
	shield_t = 0.0
	shield_gold = false
	_bubble.clear()
	_refresh_weapon_models()

func _set_pose_standing() -> void:
	_shape.radius = RADIUS
	_shape.height = CROUCH_HEIGHT if crouching else HEIGHT
	_cs.basis = Basis()
	_cs.position = Vector3(0, _shape.height * 0.5, 0)
	_body_mesh.basis = Basis(Vector3.UP, yaw)
	_body_mesh.position = Vector3(0, HEIGHT * 0.5, 0)

## lying flat: body and collider both turn horizontal along the facing, so a downed player never pokes through walls
func _set_pose_downed() -> void:
	_shape.radius = 0.4
	_shape.height = 1.5
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)
	_cs.basis = b
	_cs.position = Vector3(0, 0.4, 0)
	_body_mesh.basis = b * Basis.from_scale(Vector3(0.88, 0.66, 0.88))
	_body_mesh.position = Vector3(0, 0.4, 0)

# ---------------------------------------------------------------- attacking

func can_attack() -> bool:
	if slot == "binos":
		return false   # (binoculars in your hands: nothing to swing)
	if game != null and game.get("hide_seek") != null and not game.hide_seek.can_swing(self):
		return false   # (Hide & Seek: hiders have nothing to swing, and seekers only swing in the hunt)
	return alive and not downed and not lying and not on_ladder and not chute_on and swap_t <= 0.0 and daze_t <= 0.0

## gadgets: lay your mine / throw your stun grenade (gadgets/gadgets.gd), and what happens when one gets you
func use_mine() -> bool:   # (not while stunned: 12 Dec)
	return game != null and game.fighting() and daze_t <= 0.0 and game.gadgets.lay_mine(self)

func use_stun() -> bool:
	return game != null and game.fighting() and daze_t <= 0.0 and game.gadgets.throw_stun(self)

## right click: the item you picked up last (a mine is laid, a stun thrown), or the other one if that's gone
func use_item() -> bool:
	match item_next():
		"mine":
			return use_mine()
		"stun":
			return use_stun()
	return false

## the item right click uses next: "mine", "stun" or ""
func item_next() -> String:
	var order := ["stun", "mine"] if last_item == "stun" else ["mine", "stun"]
	for k in order:
		if (k == "mine" and has_mine) or (k == "stun" and has_stun):
			return k
	return ""

func stun(secs: float, strength: float) -> void:
	if secs >= daze_t:
		daze_t = secs
		daze_max = secs
	ads = false
	ads_k = 0.0
	throw_aim = false   # (a held throw is dropped)
	if model:   # (15 Dec) wide eyes, mouth an O
		model.face("shock", minf(secs, 1.6))
	if is_player:
		flash_a = maxf(flash_a, clampf(0.7 + 0.3 * strength, 0.0, 1.0))
		rumble(0.6, 0.75, minf(secs, 0.8))
		Sfx.play_ui(self, "stun_ring", -9.0 + 3.0 * strength, 1.0, "Master")

## how much stun is left to show: 1, down to 0 over its last second
func daze_k() -> float:
	return clampf(daze_t, 0.0, 1.0)

## how close to going down you are (15 Dec, the review's tier 1): 0 at LOW_HP health or more, rising to 1 with none
## left, and 1 while you're down. The screen's colour drains with it (feel/feel.gd) and the sound dulls a little.
const LOW_HP := 30.0
const LOW_MUFFLE := 0.35   # of a stun's full muffle (about 6 kHz at the worst)
func low_k() -> float:
	if not alive:
		return 0.0
	return 1.0 if downed else clampf(1.0 - hp / LOW_HP, 0.0, 1.0)

func _notification(what: int) -> void:
	# (the stun's muffling is the player's alone, driven each tick: it's let go while paused, and when you're gone)
	if is_player and (what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE):
		Sfx.muffle(0.0)

func _attack() -> void:
	var id := current_weapon()
	if not Weapons.is_melee(id) and ammo <= 0:   # an empty gun kept for the shop
		_dry_pull()
		return
	var g := Weapons.stat(id)
	shield_t = 0.0    # attacking ends your spawn shield
	# (Pete, 18 Dec: "faster is more fun") the part of a tick the last gap ran over is carried into this one, so a held
	# trigger fires at the gun's own rate: it went up to whole ticks, 5–16% slower (the Sting 0.036 s as 0.042). Capped
	# at one tick, so a fresh pull after a pause doesn't get a short second gap
	fire_t = float(g.rate) + clampf(fire_t, -get_physics_process_delta_time(), 0.0)
	if Weapons.is_melee(id):
		_melee(id, g)
	else:
		_shoot(id, g)

func _melee(id: String, g: Dictionary) -> void:
	swing_t = SWING
	punch_left = not punch_left
	if model:
		model.attack(id, punch_left)
	var lunge: float = g.lunge
	velocity.x += sin(yaw) * lunge
	velocity.z += cos(yaw) * lunge
	var world := get_parent()
	Sfx.play(world, "fistwhoosh" if id == "fists" else "batswing", global_position, -4.0, 1.0, 14.0, 0.08)
	if game:
		game.make_noise(global_position, 12.0, self)
	var reach: float = g.reach
	var arc: float = g.arc
	var eye := eye_pos()
	var hs: Node = game.get("hide_seek") if game else null
	if hs != null and hs.is_jailed(self):   # (Hide & Seek, Pete 15 Dec: in jail, a team-mate or the bars)
		hs.jail_swing(self, arc)
		return
	# (Hide & Seek: a hider's punch never touches anyone, Pete 14 Dec: at the jail's lock it's a hit on it; anywhere else it
	# only breaks glass in front of you, Pete 16 Dec: asked whether hiders' punches should break the Mansion's windows
	# again, "Yes, let them")
	var glass_only: bool = hs != null and not hs.is_seeker(self)
	if glass_only and hs.at_lock(self):
		hs.lock_hit(self)
		return
	var foes: Array = game.fighters.duplicate() if game and not glass_only else []
	foes.sort_custom(func(a, b): return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	for foe in foes:
		if foe == self or not foe.alive:
			continue
		if hs != null and not hs.catchable(self, foe):
			continue   # (Hide & Seek: a seeker's bat only finds hiders)
		if foe.untouchable():
			continue   # (King of the Hill: the swing goes past everyone but the king)
		var d: Vector3 = foe.global_position - global_position
		var dist := Vector2(d.x, d.z).length()
		if dist > reach or absf(d.y) > 1.9:
			continue
		var ang := absf(wrapf(atan2(d.x, d.z) - yaw, -PI, PI))
		if ang > arc:
			continue
		var chest: Vector3 = foe.global_position + Vector3.UP * (0.4 if foe.downed or foe.lying else 1.2)
		var q := PhysicsRayQueryParameters3D.create(eye, chest, LAYER_WORLD, [get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q):
			continue   # a wall in the way
		if hs != null:   # caught: no damage, no spray, no knock (hide_mode.gd catch)
			hs.catch(foe, self)
			return
		var dmg: float = float(g.dmg) * dmg_mul * (GOLD_BAT if id == "bat" and bat_skin == "gold" else 1.0)
		var hd := Vector3(d.x, 0, d.z).normalized()
		var knock: float = g.knock
		foe.velocity.x += hd.x * knock
		foe.velocity.z += hd.z * knock
		# (16 Dec: no pop up off their feet: tried, and off the ground the knock carried twice as far, past the bat's
		# reach, so the second swing missed)
		if is_player and Settings.shake:   # (16 Dec) the view jolts with the swing that lands: a nod and a roll its way
			punch += Vector3(-0.022, 0.0, 0.035 if punch_left else -0.035)
		Effects.hit_spray(world, foe.global_position + Vector3.UP * (0.5 if foe.downed else 1.4), hd)
		Sfx.play(world, "fisthit" if id == "fists" else "swordhit", foe.global_position, 0.0, 1.0, 20.0, 0.07)
		var fin: bool = foe.take_damage(dmg, self, false, id)
		dealt_hit.emit(foe, roundi(dmg), false, fin)
		return
	# nobody in reach: a punch or swing still breaks glass in front of you
	for hy in [0.0, -0.9]:
		var o: Vector3 = eye + Vector3.UP * hy
		var q2 := PhysicsRayQueryParameters3D.create(o, o + forward() * reach, LAYER_WORLD, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q2)
		if hit and game:
			if glass_only and not (hit.collider as Node).has_meta("glass"):
				return   # (a hider's punch leaves no mark on a wall)
			game.hit_world(hit.collider, hit.position, hit.normal, forward(), 25.0, true)
			return

## where you're actually aiming: for you, the point under the crosshair (so third person shots go where the
## camera looks, fired from your eyes); for brains, straight down yaw/pitch
func aim_direction() -> Vector3:
	if not is_player:
		return aim_forward()
	var co := cam.global_position
	var cd := -cam.global_basis.z
	var eye := eye_pos()
	var t0 := maxf(0.0, (eye - co).dot(cd))
	var q := PhysicsRayQueryParameters3D.create(co + cd * t0, co + cd * 300.0, SHOT_MASK, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var p: Vector3 = hit.position if hit else co + cd * 300.0
	var d := p - eye
	return d.normalized() if d.length() > 0.5 else cd

func current_spread() -> float:
	var g := Weapons.stat(current_weapon())
	if Weapons.is_melee(current_weapon()):
		return 0.0
	var s := lerpf(float(g.spread), float(g.ads_spread), ads_k)
	if Vector2(velocity.x, velocity.z).length() > 2.0:
		s *= 1.45
	if not is_on_floor() and not on_ladder:
		s *= 2.2
	if ads_k > 0.5 and Weapons.ads(current_weapon()).get("sight", "") == "scope" and Vector2(velocity.x, velocity.z).length() > 2.0:
		s += 1.2   # (1v1's: the HDR scoped on the move)
	if crouching:
		s *= 0.65
	return s + bloom * (0.3 if ads_k > 0.9 else 1.0)

func _shoot(id: String, g: Dictionary) -> void:
	ammo -= 1
	shots += 1
	kick_t = 1.0
	if model:
		model.fired(_kick_rise)
	var world := get_parent()
	var origin := eye_pos()
	var aim := aim_direction()
	var dir := Weapons.spread_dir(aim, current_spread())
	if g.get("proj", false):   # the crossbow's bolt or a rocket: they fly (weapons/bolts.gd); the bolt is silent, no flash
		var mzp := muzzle_pos()
		var rocket := id == "rocket"
		if game and game.bolts:
			# from the bow or the tube, aimed where the eye ray lands so it goes where the crosshair is
			var aim_hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * 250.0, SHOT_MASK, [get_rid()]))
			var to: Vector3 = aim_hit.position if aim_hit else origin + dir * 250.0
			var start := origin if mzp.distance_to(origin) > 1.5 else mzp
			if rocket:
				game.bolts.fire_rocket(self, start, (to - start).normalized())
			else:
				game.bolts.fire(self, start, (to - start).normalized())
		var snd0: Array = g.sound
		Sfx.play(world, snd0[0], mzp, -1.0 if rocket else -4.0, float(snd0[1]), shot_range(id), 0.03, 60.0 * 0.18 if rocket else 0.0)
		if rocket:
			Effects.muzzle_flash(world, mzp, dir)
			if game:
				game.make_noise(global_position, 40.0, self)
		_recoil(id, g)
		_after_shot(world)
		return
	# bullets, or the shotgun's 9 pellets (each its own spread): a player's pellets add up to one hit on them
	var pellets := int(g.get("pellets", 1))
	var on_foe := {}    # foe -> [damage, head, where]
	var end := origin + dir * 180.0
	var ends: Array[Vector3] = []
	# (Splat Snipers, 11 Dec) the paint takes the place of the red spray and the streak: each shot's ball, where it
	# ends, the surface it struck and whoever it hit
	var paint: Node = game.paint if game and game.get("paint") != null and game.paint.on else null
	var balls: Array = []
	for i in pellets:
		if i > 0:
			dir = Weapons.spread_dir(aim, current_spread())
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 250.0, SHOT_MASK, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		end = origin + dir * 180.0
		var struck: Node = null
		var struck_head := false
		if hit:
			end = hit.position
			var col: Object = hit.collider
			if col and col.has_method("take_damage") and col != self:
				var foe = col
				var dist := origin.distance_to(end)
				var foe_y: float = foe.global_position.y
				var head: bool = can_headshot and (not foe.downed) and end.y - foe_y > float(foe.head_from() if foe.has_method("head_from") else HEIGHT - HEAD_TOP)
				var dmg: float = float(g.dmg) * (float(g.head) if head else 1.0) * Weapons.falloff(id, dist) * shot_mul()
				if not on_foe.has(foe):
					on_foe[foe] = [0.0, false, end]
				on_foe[foe][0] = float(on_foe[foe][0]) + dmg
				on_foe[foe][1] = bool(on_foe[foe][1]) or head
				struck = foe
				struck_head = head
			elif game:
				game.hit_world(col, end, hit.normal, dir, float(g.dmg) * Weapons.falloff(id, origin.distance_to(end)) * shot_mul())
		ends.append(end)
		if paint and balls.size() < 3:
			balls.append([end, hit.normal if hit else Vector3.ZERO, struck, struck_head])
	_near_miss(origin, ends[0], on_foe.keys().any(func(o: Object) -> bool: return o.get("is_player") == true))
	for foe in on_foe:
		var h: Array = on_foe[foe]
		if foe.has_method("hurtable") and not foe.hurtable():
			continue   # (no spray or hit mark where it does nothing: anyone but the king in King of the Hill, a spawn's shield)
		if paint == null:
			Effects.hit_spray(world, h[2], dir, pellets > 1)
		var fin: bool = foe.take_damage(float(h[0]), self, bool(h[1]), id)
		dealt_hit.emit(foe, roundi(float(h[0])), bool(h[1]), fin)
	var mz := muzzle_pos()
	if paint:
		for b: Array in balls:
			paint.shot(self, mz, b[0], b[1], b[2], b[3], id == Weapons.RAINBOW)
	elif pellets > 1:   # a few streaks from the pellets
		for i in mini(3, ends.size()):
			Effects.tracer(world, mz, ends[i])
	elif shots % 2 == 1 or Weapons.is_sniper(id):   # a thin streak on every other bullet (every sniper round)
		Effects.tracer(world, mz, end)
	var bdir := (end - mz).normalized() if end.distance_to(mz) > 0.1 else dir
	# (your own flash is drawn at half size while you aim through a reflex sight: it sits in the bottom of the window)
	var through_sight: bool = is_player and ads_k > 0.5 and first_person() and String(Weapons.ads(id).get("sight", "")) == "optic"
	Effects.muzzle_flash(world, mz, bdir, 0.5 if through_sight else 1.0)
	# a spent case out of the right side, for you and anyone near the camera
	var vcam := get_viewport().get_camera_3d() if is_inside_tree() else null
	# (not the revolver: its cases stay in the cylinder)
	if id != "revolver" and (is_player or (vcam and vcam.global_position.distance_to(mz) < 18.0)):
		var right := bdir.cross(Vector3.UP).normalized()
		Effects.shell(world, mz - bdir * (0.12 if id in Weapons.PISTOL_IDS else 0.22) + Vector3.UP * 0.02, right)
	var snd: Array = g.sound
	if paint:   # (Sniper Splat!, Pete's pick of four, 12 Dec) a pop-gun "thwup" in place of the rifle's crack, each gun a little higher or lower as its own was
		snd = ["paint_shot", 1.0 + (float(snd[1]) - 1.0) * 0.5]
	Sfx.play(world, snd[0], mz, -3.0, float(snd[1]), shot_range(id) if paint == null else 90.0, 0.03, SHOT_UNIT)
	bloom = minf(bloom + float(g.bloom), 3.0)
	if game and (shots % 3 == 1 or Weapons.is_sniper(id)):   # (every sniper shot is heard)
		game.make_noise(global_position, 40.0, self)
	_recoil(id, g)
	_after_shot(world)

## (18 Dec, the review's S5) someone else's bullet that goes past your head without hitting you whizzes by (1v1's
## nearmiss.mp3, in the game but never played): within NEAR_MISS of the camera, where it passed, at most every 0.12 s.
## Not when it stopped short of you or you're behind whoever fired.
const NEAR_MISS := 1.5
static var _whizz_ms := 0
static var near_misses := 0   # (the checks)
func _near_miss(from: Vector3, to: Vector3, hit_you: bool) -> void:
	if is_player or hit_you or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := cam.global_position
	var seg := to - from
	var l2 := seg.length_squared()
	if l2 < 1.0:
		return
	var t := (c - from).dot(seg) / l2
	if t <= 0.0 or t >= 1.0:
		return
	var p := from + seg * t
	if p.distance_to(c) > NEAR_MISS:
		return
	var now := Time.get_ticks_msec()
	if now - _whizz_ms < 120:
		return
	_whizz_ms = now
	near_misses += 1
	Sfx.play(get_parent(), "nearmiss", p, -4.0, randf_range(0.9, 1.1), 10.0)

## (18 Dec, the review's S1) how far a gun's shot is heard, by kind: every gun faded out by 45 m (the rocket 60, the
## crossbow 25), so on maps over 100 m across a sniper could kill you without a sound. Far away, out in the open, a shot
## comes through duller too (audio/sfx.gd). The crossbow stays near-silent; Sniper Splat!'s pop guns 90 m. As loud as
## before up close (SHOT_UNIT, the old 45 m range's), only carrying further.
const SHOT_UNIT := 45.0 * 0.18
func shot_range(id: String) -> float:
	if id == "crossbow":
		return 25.0
	if id == "rocket" or Weapons.is_sniper(id):
		return 200.0
	if id in ["akm", "m4", "aug"]:
		return 120.0
	return 90.0   # SMGs, pistols, the shotgun

## each gun's kick (weapons.gd RECOIL): the aim climbs and drifts its own way, the view jolts and springs back, the gun
## kicks back and tips up in your hands; aiming takes 40% off
func _recoil(id: String, g: Dictionary) -> void:
	var r := Weapons.recoil(id)
	_kick_rise = float(r.get("rise", 0.05))
	_kick_back = float(r.get("back", 0.03))
	if not is_player:
		return
	var m := 0.6 if ads else 1.0
	var climb := float(g.kick) * m
	var side := float(r.get("side", 0.0))
	var dx := (side + (randf() - 0.5) * 2.0 * float(r.get("jit", 0.0))) * m
	pitch = clamp(pitch + climb, -1.45, 1.45)
	yaw -= dx   # (yaw grows to the left)
	if _since_shot > 0.25:
		_climb_debt = 0.0
	_climb_debt += climb
	_since_shot = 0.0
	var p := float(r.get("punch", 0.0)) * m
	punch += Vector3(p, (randf() - 0.5) * p * 0.6, (randf() - 0.5) * p * 0.8)

## a hit on you jolts the view, harder for bigger hits (AAA phase 2)
func _flinch(dmg: int, src: Node) -> void:
	if not is_player:
		return
	var k := clampf(dmg / 40.0, 0.25, 1.0) * 0.035
	var side := randf() - 0.5
	var ho := _hit_origin(src)
	if ho != Vector3.INF:   # a little away from where it came from
		var to := ho - global_position
		var left := Vector3(cos(yaw), 0, -sin(yaw))   # (facing is sin yaw, cos yaw)
		side = -signf(to.dot(left)) * 0.5   # + turns the view left
	punch += Vector3(k * 0.7, side * k, side * k * 1.4)

## shake your view (15 Dec, the review's tier 1): an explosion near you, being put down. k adds up to 1; what you
## see is its square, so small knocks stay small. Settings → Display → "Shake and hit pause" turns it off.
const SHAKE_FADE := 1.5       # trauma lost a second
const SHAKE_TURN := 0.06      # radians at full trauma (pitch and yaw; the roll 1.6 times it). 0.045 till it was played: too faint
func shake(k: float) -> void:
	if is_player and Settings.shake:
		trauma = minf(1.0, trauma + maxf(k, 0.0))

func _shake_wave(seed: float) -> float:
	return sin(clock * 47.0 + seed) * 0.6 + sin(clock * 83.0 + seed * 1.7) * 0.4

## out of bullets: the empty gun waits for a refill at the open shop (Pete, 5 Dec). You keep it in your hands, empty
## (Pete, 7 Dec: "When you run out of ammo you should still have the weapon because you need to be able to go to the
## shop and refill ammo"): pulling the trigger clicks, 1 takes out the bat, the open shop fills it, and walking over a
## gun takes that one instead. In King of the Hill too, where a shop stands open for refills only (Pete, 8 Dec: "We are
## still not keeping the guns after they go empty"). Bots go back to the bat as before (and now and then go to refill).
func keeps_empty_gun() -> bool:   # (Splat Snipers and Kill Race have no shop to fill it: back to the bat, as bots)
	return is_player and not (game != null and (game.get("splat") != null or game.get("race") != null))

## Kill Race is on (game/modes/race_mode.gd)
func _race() -> bool:
	return game != null and game.get("race") != null

## an empty gun's trigger: a dry click, and a reminder where to fill it
func _dry_pull() -> void:
	fire_t = 0.45
	out_of_ammo_n += 1
	Sfx.play(get_parent(), "dry", global_position, -8.0, 1.0, 8.0)
	if game and game.has_signal("center_msg"):
		game.center_msg.emit("OUT OF AMMO", "Refill it at the shop", 1.2)

func _after_shot(world: Node) -> void:
	if gun_id == "rocket" or gun_id == "shotgun":   # a kick on the controller for each shot (controller pass)
		rumble(0.5, 0.45, 0.2)
	elif gun_id == "crossbow":
		rumble(0.3, 0.2, 0.12)
	else:
		rumble(0.14, 0.0, 0.05)
	if ammo <= 0:
		empty_gun = [gun_id, gun_skin]
		out_of_ammo_n += 1
		if keeps_empty_gun():   # yours stays in your hands, empty, for the shop (Pete, 7 Dec)
			Sfx.play(world, "dry", global_position, -6.0, 1.0, 8.0)
			if game:
				game.feed_out_of_ammo(self)
			return
		gun_id = ""
		slot = "melee"
		ads = false
		swap_t = SWAP
		Sfx.play(world, "dry", global_position, -6.0, 1.0, 8.0)
		if game:
			game.feed_out_of_ammo(self)
		_refresh_weapon_models()

## jumping on glass breaks it (Pete, 30 Nov / 1 Dec): jump off a roof skylight and you come back down through the
## hole; land on one from a jump or a drop and you go straight through. A ray down finds it (standing still on the
## glass leaves no slide contact to read, which is why the first version missed most jumps).
## All ceiling glass (Pete, 7 Dec): one ray down the middle missed a pane when you stood across the seam between two
## panes or with one foot on the roof, so the feet are read in a ring as well, and every pane under them breaks.
func _jump_off_glass() -> void:
	if game == null:
		return
	for col in _glass_below():
		game.break_glass(col, global_position)

## (Pete, 16 Dec: "Everyone should be able to run punch or smash their way through glass") anyone, bots too, running
## into any upright pane on any map goes through it: it breaks, the shards thrown on ahead, and the run carries on.
## (The Mansion's windows also break as you walk or jump at them, mansion_features.gd _window_step.)
const GLASS_RUN := 2.0   # m/s into the pane
var glass_runs := 0      # (the checks)
func _run_through_glass(pre_v: Vector3) -> void:
	if game == null:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider() as Node
		if not (col is StaticBody3D) or not col.has_meta("glass") or col.has_meta("rail") or not game.glass_whole(col):
			continue   # (a glass railing stays solid: Pete, 16 Dec)
		var n := c.get_normal()
		if absf(n.y) > 0.5:
			continue   # (glass underfoot or overhead: _jump_off_glass)
		var flat := Vector3(pre_v.x, 0.0, pre_v.z)
		if -flat.dot(Vector3(n.x, 0.0, n.z).normalized()) < GLASS_RUN:
			continue
		game.break_glass(col as StaticBody3D, global_position + Vector3.UP * 1.2, flat)
		glass_runs += 1
		velocity.x = pre_v.x
		velocity.z = pre_v.z

func _glass_below() -> Array[StaticBody3D]:
	var found: Array[StaticBody3D] = []
	var space := get_world_3d().direct_space_state
	var r_ring := RADIUS * 0.85
	for i in 9:
		var off := Vector3.ZERO
		if i > 0:
			var a := TAU * float(i - 1) / 8.0
			off = Vector3(cos(a), 0.0, sin(a)) * r_ring
		var at := global_position + off
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.35, 0))
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		if r.is_empty() or r.normal.y < 0.7:
			continue
		var col := r.collider as StaticBody3D
		if col and col.has_meta("glass") and not col.has_meta("broken") and not found.has(col):
			found.append(col)
	return found

# ---------------------------------------------------------------- crouch

func _set_crouch(on: bool) -> void:
	if lying:   # (lying flat: set_lying gets you up)
		return
	if not on and crouching:   # only stand up if there's room above
		var t := global_transform
		if test_move(t, Vector3.UP * (HEIGHT - CROUCH_HEIGHT)):
			return
	if on != crouching and alive and not downed:
		_small_sound("crouch", -14.0, 6.0)
	crouching = on
	_shape.height = CROUCH_HEIGHT if on else HEIGHT
	_cs.position.y = _shape.height * 0.5

## how far above the feet the head starts, for a shot or bolt: the top HEAD_TOP of the body as it stands now (16 Dec:
## it was always the standing body's 1.70 m, over the top of a crouched one's 1.45, so a crouch couldn't be headshot)
func head_from() -> float:
	return (CROUCH_HEIGHT if crouching else HEIGHT) - HEAD_TOP

# ---------------------------------------------------------------- lying flat (Hide & Seek)
## (Pete, 10 Dec: "for this mode, if you hold crouch, you should be able to lay down flat too") Crouch held LIE_HOLD
## lies you flat on your front. Flat you crawl at LIE_CRAWL, can't swing, climb or ride, and your view is a hand off
## the floor; the body is a capsule along your facing, 0.64 m high, so it fits under what a crouch can't, and seekers
## (bot_brain.gd) see you from less far. A tap of crouch gets you up to a crouch, jump right up, each only where
## there's room. With Crouch set to Hold in the settings: a double tap, held, lies you flat; letting go gets you up.
const LIE_HOLD := 0.4
const LIE_CRAWL := 0.8
const EYE_LIE := 0.5
const LIE_R := 0.32
var lying := false
var lies := 0                  # (the checks) times lain flat
var _crouch_hold_t := -1.0     # (toggle crouch) how long the key's been held; -1 when it isn't being timed
var _crouch_defer := false     # pressed while crouched or flat: a tap gets up (on letting go), a hold lies flat
var _crouch_up_t := 9.0        # (hold crouch) since the key was let go, for the double tap
var _crouch_was := false
var _room_q: PhysicsShapeQueryParameters3D

func can_lie() -> bool:
	return game != null and game.get("hide_seek") != null and alive and not downed and not on_ladder \
			and not zip_ride and ride < 0 and is_on_floor()

## lie flat (true), or get up (false) to a crouch, or right up with stand; false if there isn't the room (or the mode)
func set_lying(on: bool, stand := false) -> bool:
	if on == lying:
		if not on and stand:
			_set_crouch(false)
		return true
	if on:
		if not can_lie():
			return false
		lying = true
		lies += 1
		crouching = true
		_set_pose_lying()
		_small_sound("crouch", -10.0, 6.0)
		apply_camera_mode()
		return true
	if not _room_for(CROUCH_HEIGHT):
		return false
	lying = false
	crouching = true
	_set_pose_standing()
	_small_sound("crouch", -12.0, 6.0)
	if stand:
		_set_crouch(false)
		_low_roof = crouching   # (no room to stand yet: up by itself once there is, _low_roof_step)
	apply_camera_mode()
	return true

## up off the floor whatever's above: moved to a new round's spot, or the mode switched off
func stop_lying() -> void:
	if lying:
		lying = false
		crouching = false
		_set_pose_standing()
		apply_camera_mode()

## the toggle crouch key pressed: down to a crouch at once as ever; in Hide & Seek, held on it lies you flat, and
## pressed crouched or flat it waits to see if it's a tap (up) or a hold (flat)
func _crouch_press() -> void:
	if not lying and not can_lie():
		_set_crouch(not crouching)
		return
	_crouch_hold_t = 0.0
	_crouch_defer = crouching or lying
	if not _crouch_defer:
		_set_crouch(true)

func _crouch_input(dt: float) -> void:
	var held := Input.is_action_pressed("crouch")
	if Settings.crouch_hold:
		if not downed:
			if held and not _crouch_was and _crouch_up_t < 0.3 and can_lie():
				set_lying(true)
			if lying and not held:
				set_lying(false, true)
			elif not lying and held != crouching:
				_set_crouch(held)
		if _crouch_was and not held:
			_crouch_up_t = 0.0
		_crouch_up_t += dt
		_crouch_was = held
		return
	if _crouch_hold_t < 0.0:
		return
	if held:
		_crouch_hold_t += dt
		if _crouch_hold_t >= LIE_HOLD:
			_crouch_hold_t = -1.0
			if not lying:
				set_lying(true)
	else:
		_crouch_hold_t = -1.0
		if _crouch_defer:
			if lying:
				set_lying(false)
			else:
				_set_crouch(false)

## whether a standing body of height h fits here, 5 cm in from its skin
func _room_for(h: float) -> bool:
	if _room_q == null:
		_room_q = PhysicsShapeQueryParameters3D.new()
		_room_q.shape = CapsuleShape3D.new()
		_room_q.collision_mask = LAYER_WORLD
	var cap := _room_q.shape as CapsuleShape3D
	cap.radius = RADIUS - 0.05
	cap.height = h - 0.1
	_room_q.transform = Transform3D(Basis(), global_position + Vector3.UP * h * 0.5)
	_room_q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(_room_q, 1).is_empty()

## flat on the front: the collider lies along the facing, a little lower and slimmer than a downed body's
func _set_pose_lying() -> void:
	_shape.radius = LIE_R
	_shape.height = 1.7
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)
	_cs.basis = b
	_cs.position = Vector3(0, LIE_R, 0)
	_body_mesh.basis = b * Basis.from_scale(Vector3(0.75, 0.75, 0.75))
	_body_mesh.position = Vector3(0, LIE_R, 0)

# ---------------------------------------------------------------- every physics tick

func _physics_process(dt: float) -> void:
	_game_t += dt
	swap_offer_t -= dt
	ladder_off_t -= dt
	if swap_offer_t <= 0.0:
		swap_offer = null
	if is_player and _throw_arc == null and game != null and game.get("gadgets") != null:   # the stun's aim arc
		_throw_arc = ThrowArc.new()
		_throw_arc.fighter = self
		_throw_arc.gadgets = game.gadgets
		add_child(_throw_arc)
	if is_player and not autopilot:
		_read_player_input(dt)
	# (Hide & Seek) a seeker counting at the pen, or anyone while a round's card is up: can't move, look or use anything
	var held: bool = game != null and game.get("hide_seek") != null and game.hide_seek.holds(self)
	if held:
		if not _was_held:
			_held_look = Vector2(yaw, pitch)
		yaw = _held_look.x
		pitch = _held_look.y
	_was_held = held
	if game and (not game.fighting() or held):   # countdown and after the win: nobody moves or attacks
		in_move = Vector2.ZERO
		in_jump = false
		in_fire = false
		in_aim = false
	elif game != null and game.get("hide_seek") != null and game.hide_seek.penned(self):
		in_move = Vector2.ZERO   # (a bot in jail stays where it was put, but turns and swings: Pete, 15 Dec)
		in_jump = false
	if not alive:
		respawn_t -= dt
		if model:   # the death fall plays out until the respawn
			model.set_seen(true)
			model.tick(dt, self)
			# the camera follows the limp body (it can tumble a few metres from where she died)
			if model.rag != null and model.rag.on and model.rag.bodies.has("Hips"):
				var hip: Vector3 = to_local((model.rag.bodies["Hips"] as Node3D).global_position)
				var k := minf(1.0, dt * 6.0)
				_pivot.position.x = lerpf(_pivot.position.x, hip.x, k)
				_pivot.position.z = lerpf(_pivot.position.z, hip.z, k)
				_pivot.position.y = lerpf(_pivot.position.y, hip.y + 0.3, k)   # aimed at the body, not over it
				_pivot.rotation.x = lerpf(_pivot.rotation.x, -0.7, k)         # looking down at about 40 degrees
				if is_player and not first_person():
					_arm.position = _arm.position.lerp(Vector3.ZERO, k)        # centred, not over the shoulder
			if respawn_t < SINK and model:   # sinking away (C10)
				if not _sinking:
					_sinking = true
					var at: Vector3 = global_position + Vector3.UP * 0.3
					if model.rag != null and model.rag.on and model.rag.bodies.has("Hips"):
						at = (model.rag.bodies["Hips"] as Node3D).global_position
					Effects.fx(get_parent()).motes(at)
				var sk := clampf(1.0 - respawn_t / SINK, 0.0, 1.0)
				model.sunk = SINK_DEPTH * sk * sk
		if respawn_t <= 0.0 and game:
			game.respawn(self)
		return
	_tick_health(dt)
	if not alive:
		return
	# weapons: cooldowns, bloom, aiming, firing
	fire_t -= dt
	_fire_buf = maxf(0.0, _fire_buf - dt)
	swap_t -= dt
	if shield_t > _shield_was + 0.01:   # (a new one, or a longer one over it)
		shield_whole = shield_t
	shield_t = maxf(0.0, shield_t - dt)
	_shield_was = shield_t
	bloom = maxf(0.0, bloom - dt * (1.0 if in_fire else 3.0))
	var id := current_weapon()
	var melee := Weapons.is_melee(id)
	# firing a gun aims down the sights by itself (Pete, 26 Nov), and stays aimed a moment after you let go
	if not in_fire:
		_draw_cancel = false
	if in_fire and not melee and not _draw_cancel:
		_fire_ads_t = AUTO_ADS_HOLD
	_fire_ads_t -= dt
	ads = (in_aim or _fire_ads_t > 0.0) and not melee and not downed and daze_t <= 0.0
	# the crossbow aims only once it's reloaded (Pete, 10 Dec: "when you re aim/ads it only locks in the ads when you've
	# reloaded"): held aim waits out the reload, then goes in
	if ads and fire_t > 0.0 and Weapons.ads(id).get("aim_loaded", false):
		ads = false
	if ads and Weapons.ads(id).get("hip_only", false):   # (Pete, 10 Dec) the shotgun never aims
		ads = false
	boost_t = maxf(0.0, boost_t - dt)
	boost_kick = maxf(0.0, boost_kick - dt * 2.0)
	daze_t = maxf(0.0, daze_t - dt)
	if daze_t <= 0.0:
		flash_a = maxf(0.0, flash_a - dt * 1.2)
	elif daze_t < daze_max - FLASH_HOLD:   # (stunned: it holds full a moment, then fades slower)
		flash_a = maxf(0.0, flash_a - dt * FLASH_FADE)
	if is_player:
		Sfx.muffle(maxf(daze_k(), low_k() * LOW_MUFFLE))
	# (it comes down faster than it goes up: Pete, 9 Dec, "close after shooting is finished, the latter is sluggish")
	ads_k = move_toward(ads_k, 1.0 if ads else 0.0, dt / (float(Weapons.ads(id).time) * (1.0 if ads else ADS_OUT)))
	var semi: bool = Weapons.stat(id).get("semi", false) and is_player and not autopilot
	if is_player and not autopilot and not melee and Weapons.on_release(id):
		# the crossbow and the launcher (Pete, 2 Dec), and the shotgun (Pete, 6 Dec): holding fire raises it and aims, letting go shoots. Let go while
		# it's still getting ready, after a swap, or because the game took the mouse (a menu) and nothing is fired.
		if in_fire and not _fire_was:
			_draw_id = id
		var live := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or force_input
		# (the HDR: only once it's scoped all the way in; let go sooner and nothing is fired, Pete, 11 Dec: no hip shots)
		var up: bool = ads_k >= 0.9 or not Weapons.ads(id).get("scoped_only", false)
		var fighting: bool = game == null or game.fighting()
		if in_fire:
			_fire_buf = 0.0   # (drawn again: this pull is its own shot)
		if _fire_was and not in_fire and _draw_id == id and live and up and can_attack() and fighting:
			if fire_t <= 0.0:
				_attack()
				id = current_weapon()
				melee = Weapons.is_melee(id)
			elif fire_t <= FIRE_BUFFER and not Weapons.ads(id).get("aim_loaded", false):
				# (16 Dec) let go in the last moment of the pump or bolt: it fires the moment it's ready (FIRE_BUFFER),
				# still aimed. Sooner than that, nothing, as before. (Not the crossbow: it only aims once loaded.)
				_fire_buf = fire_t + 0.05
				_buf_id = id
				_fire_ads_t = maxf(_fire_ads_t, _fire_buf + 0.1)
		elif _fire_buf > 0.0 and _buf_id == id and not in_fire and fire_t <= 0.0 and live and can_attack() and fighting:
			_fire_buf = 0.0
			_attack()
			id = current_weapon()
			melee = Weapons.is_melee(id)
			_fire_ads_t = 0.0
		if _fire_was and not in_fire and _fire_buf <= 0.0:   # the shot's gone: the gun comes straight down (Pete, 9 Dec), unless you're holding aim
			_fire_ads_t = 0.0
		if not in_fire:
			_draw_id = ""
	elif in_fire and fire_t <= 0.0 and can_attack() and not (semi and _fire_was):   # (the shotgun: one pump per pull)
		_attack()
		id = current_weapon()
		melee = Weapons.is_melee(id)
	elif semi and _fire_buf > 0.0 and _buf_id == id and fire_t <= 0.0 and can_attack():
		_fire_buf = 0.0   # (16 Dec) a pull just before it was ready: fired now
		_attack()
		id = current_weapon()
		melee = Weapons.is_melee(id)
	elif semi and in_fire and not _fire_was and fire_t > 0.0 and fire_t <= FIRE_BUFFER:
		_fire_buf = fire_t + 0.05   # (16 Dec) pulled in the last moment of the bolt: kept for when it's ready
		_buf_id = id
	_fire_was = in_fire
	# movement
	var mv := in_move
	var jump := in_jump and not downed and daze_t <= 0.0   # (stunned: no jumping, 12 Dec)
	var jump_press := jump and not _jump_held
	_jump_held = jump
	if chute_on:
		jump_press = false   # (under the parachute a jump does nothing: no double jump spent)
	if velocity.y > _vy_end + CHUTE_THROWN:
		_chute_thrown = true   # thrown up since the last frame (a pad, a tyre, a trampoline): no parachute this flight
	if lying and jump_press:   # jump gets you up off the floor, not into the air
		set_lying(false, true)
		jump_press = false
	var wish := (forward() * mv.y + right() * mv.x)
	if wish.length() > 1.0:
		wish = wish.normalized()
	wish_dir = wish
	var grounded := is_on_floor() or _perch_t > PERCH_T   # (resting in a V or on an edge counts: _perch)
	if grounded:
		air_jumps = 1
		ladder_off_t = minf(ladder_off_t, 0.0)
		_coyote_t = 0.0
	else:
		_coyote_t += dt
	_jump_buf = maxf(_jump_buf - dt, 0.0)
	clock += dt
	if _ride_step(dt, wish, jump):
		_chute_off(true)
		_update_view(dt)
		return
	if zip_ride:   # hanging from a zipline handle: the zipline moves you
		_chute_off(true)
		velocity = Vector3.ZERO
		_update_view(dt)
		return
	on_ladder = false
	if not downed and not lying and ladder_off_t <= 0.0:   # ladders: inside a ladder zone and pushing forward = climb
		var feet := global_position
		for li in ladders.size():
			var l: AABB = ladders[li]
			if l.grow(0.55).has_point(feet + Vector3.UP * 0.6) or l.grow(0.55).has_point(feet + Vector3.UP * 1.6):
				on_ladder = true
				ladder_n = ladder_normals[li] if li < ladder_normals.size() else Vector3.ZERO
				ladder_rungs = l.get_center().dot(ladder_n)   # the rungs run through the middle of the zone
				ladder_c = l.get_center()
				ladder_top = l.end.y
				break
	var speed := RUN * (FISTS_MUL if melee else float(Weapons.stat(id).get("weight", 1.0)))
	if ads:
		speed = Weapons.ADS_SPEED * float(Weapons.stat(id).get("weight", 1.0)) * float(Weapons.ads(id).move)
	if crouching:
		speed *= CROUCH_MUL
	if downed:
		speed = CRAWL
	elif lying:
		speed = LIE_CRAWL
	if wading and global_position.y < wade_below:
		speed *= 0.8
	if afloat:
		speed = minf(speed, RUN * PADDLE_MUL)
	if boost_t > 0.0:
		speed *= 1.0 + (BOOST_MUL - 1.0) * boost_k()
	if daze_t > 0.0:
		speed *= 0.25
	speed *= speed_mul
	var target := wish * speed
	if afloat:
		_float_idle = _float_idle + dt if wish.length() < 0.1 else 0.0
		if sea_pull != Vector3.ZERO and (_float_idle > FLOAT_IDLE or not is_player or autopilot):
			target = sea_pull
	var acc := ACC_GROUND if grounded or afloat else ACC_AIR
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(target, acc * dt)
	# on the rungs (off the floor) you're locked on: held in the middle of the ladder, just out from the rungs, and
	# facing it; up and down only. Near the top, climbing on steps you over onto the floor; a jump pushes you off.
	var latched := on_ladder and not grounded and ladder_n != Vector3.ZERO
	# climbing is automatic (Pete, 4 Dec: "Ensure you automatically climb ladders"): walk into a ladder from any
	# side and you go up it; on the rungs you keep going the way you were (up from the bottom, down when you
	# stepped on at the top) to the end with no key held. Forward or back turns you round; a jump still pushes off.
	var climb := 0
	if on_ladder:
		if not latched:
			_climb_dir = 1
			var into: bool = wish.dot(-ladder_n) > 0.3 if ladder_n != Vector3.ZERO else mv.y > 0.1   # moving into it
			if into:
				climb = 1
		else:
			# (11 Dec) the key held as you step on isn't a turn round: walking forward off a ledge's lip onto its ladder
			# takes you down it (it used to carry you straight back up onto the ledge); let go, or press the other
			# way, and the keys turn you as before. (You only: a bot's "keys" are its brain's choice of up or down each
			# frame, and one knocked onto the rungs at the top while it wanted the top went all the way down first)
			var key := 0 if absf(mv.y) <= 0.1 else (1 if mv.y > 0.0 else -1)
			if not _was_latched:
				_climb_dir = -1 if global_position.y > ladder_top - 1.2 and velocity.y <= 0.0 else 1
				_climb_held = key if is_player else 0
			if key != _climb_held:
				_climb_held = 0
			if key != 0 and _climb_held == 0:
				_climb_dir = key
			climb = _climb_dir
	_was_latched = latched
	if latched and jump_press:
		hv = ladder_n * LADDER_OFF.x
		velocity.y = JUMP * LADDER_OFF.y
		on_ladder = false
		latched = false
		ladder_off_t = 1.0   # no grabbing it again until you land (or a second has gone)
		jump_press = false   # the push-off is this press, not a double jump too
		_small_sound("jump", -10.0, 10.0)
	elif latched and climb > 0 and global_position.y > ladder_top - 0.6:
		hv = -ladder_n * 3.0
	elif latched:
		var side := Vector3(ladder_n.z, 0, -ladder_n.x)
		var to := ladder_c - global_position
		var out := ladder_rungs + LADDER_HOLD - global_position.dot(ladder_n)
		hv = side * clampf(to.dot(side) * 12.0, -4.0, 4.0) + ladder_n * clampf(out * 12.0, -4.0, 4.0)
	velocity.x = hv.x
	velocity.z = hv.z
	if on_ladder and climb > 0:
		velocity.y = LADDER_SPEED
	elif on_ladder and climb < 0 and not grounded:
		velocity.y = -LADDER_SPEED
	elif on_ladder and not grounded:
		velocity.y = 0.0
	else:
		if jump_press and crouching:
			_set_crouch(false)
		var mine := is_player and not autopilot
		# (falling or level only: thrown up by a pad or already jumping isn't "just off an edge")
		var late := mine and jump_press and not grounded and _coyote_t <= COYOTE and velocity.y <= 0.5 and not afloat
		var early := mine and grounded and _jump_buf > 0.0 and not downed and not lying and daze_t <= 0.0
		if (jump_press and grounded) or late or early:
			if late:
				late_jumps += 1
			elif early and not jump_press:
				early_jumps += 1
			_coyote_t = 99.0
			_jump_buf = 0.0
			velocity.y = JUMP * (BOOST_JUMP if boost_t > 0.0 else 1.0)
			_jump_off_glass()
			_small_sound("jump", -10.0, 10.0)
		elif jump_press and afloat and global_position.y < float_y + 0.15:   # (a kick up out of the water)
			velocity.y = JUMP * 0.8
		elif jump_press and mine and not grounded and velocity.y < 0.0 and air_jumps > 0 and _landing_soon():
			# (16 Dec, a review's feel list) the ground's just under you: the press is kept for it (JUMP_BUFFER) and goes
			# off the ground, not spent on the double jump and its stamina
			_jump_buf = JUMP_BUFFER
		elif jump_press and not grounded and air_jumps > 0 and stamina >= DJ_COST:
			velocity.y = max(velocity.y, JUMP * 1.05 * (BOOST_JUMP if boost_t > 0.0 else 1.0))
			# (Pete, 12 Dec: "allow jump direction to change on the second jump") the double jump goes the way you're
			# pushing, at your running speed or the speed you had if faster; with nothing held you carry on as you were.
			# (You only: the bots' jump links are planned on the second jump keeping its way; turning theirs too left
			# them stuck twice as often in a Cove match)
			if is_player and not autopilot and wish.length() > 0.1:
				var turn := wish.normalized() * maxf(speed * minf(wish.length(), 1.0), Vector2(velocity.x, velocity.z).length())
				velocity.x = turn.x
				velocity.z = turn.z
			_small_sound("jump_air", -10.0, 10.0)
			if is_player:   # (16 Dec) a crisp kick up for the second jump, and a tap on the controller
				if Settings.shake:
					punch.x += DJ_KICK
				rumble(0.14, 0.0, 0.05)
			air_jumps -= 1
			stamina -= DJ_COST
			stam_rest = 0.0
		elif jump_press and mine and not grounded:   # no jump left to take: keep it for the landing
			_jump_buf = JUMP_BUFFER
		if not grounded and chute_on:
			hv = _chute_fly(dt, wish)
			velocity.x = hv.x
			velocity.z = hv.z
		elif not grounded:
			velocity.y -= GRAV * dt * (1.2 if velocity.y < 0 else 1.0)
		if afloat and global_position.y + velocity.y * dt < float_y:   # held up at the surface (bobbing up to it)
			velocity.y = clampf((float_y - global_position.y) / dt, 0.0, 3.0)
	stam_rest += dt
	if stam_rest > STAM_DELAY:
		stamina = min(STAM_MAX, stamina + STAM_REGEN * dt)
	var before := global_position
	var pre_v := velocity
	if _climb_help < 0:
		var st: Node = game.level.get("site") if game and game.get("level") else null   # (level/maps.gd: a map's own builder)
		# (16 Dec, a review's feel list) the pull-up on the Mansion too, for you: its bots have no ledge links to use it
		_climb_help = 1 if (st and st.climb_help) or (st == null and is_player) else 0
		if st:
			floor_max_angle = deg_to_rad(float(st.slope))   # (the Valley: VALLEY_SLOPE, its rocks' steeper faces)
	# (the Valley) jumping at a ledge just out of reach: pulled up onto it
	if _climb_help == 1 and not grounded and not downed and not lying and not on_ladder and velocity.y < 8.0 and wish.length() > 0.3 and _mantle(wish):
		velocity.y = 0.0
		move_and_slide()   # (settles on it)
		velocity.x = hv.x
		velocity.z = hv.z
	# a kerb, sill or ledge in the way: up onto it before moving, so the run carries on at full speed (Pete, 1 Dec)
	elif not downed and not lying and not on_ladder and velocity.y <= 1.0 and _step_ahead(hv * dt):
		velocity.x = 0.0
		velocity.z = 0.0
		if velocity.y > 0.0:
			velocity.y = 0.0
		move_and_slide()   # (settles on it)
		velocity.x = hv.x
		velocity.z = hv.z
	else:
		move_and_slide()
		if glide and not downed and not lying and not on_ladder:
			_glide(before, hv, dt, target)
		_ease_drop(before, grounded)
	_perch(before, dt)
	_unhang(before)
	_chute_step(dt)
	_vy_end = velocity.y
	if not downed:
		_push_loose(pre_v)
		_run_through_glass(pre_v)
		if not grounded and is_on_floor() and _air_t > 0.25:   # landed on glass from a jump or a drop: through it
			_jump_off_glass()
	_footsteps(dt, grounded)
	if downed:
		_set_pose_downed()
	elif lying:
		_set_pose_lying()
	_low_roof_step()
	_update_view(dt)

## never jammed under a low roof (6 Dec: bots wedged under the Valley's footbridge, 2 m over the river bed, for whole
## matches): a standing body (2.25 m) squeezed into less height than that, floor and ceiling both inside it, crouches
## (1.45 m) and can walk out; it stands again by itself once there's room. Only when it's really squeezed in, not
## just touching a ceiling: crouching at every brush let bots creep under ramps they then couldn't climb from.
## (Getting up from a crawl under one does the same: _get_up.)
var _low_roof := false
var low_roof_crouches := 0   # (the checks)
var _jam_q: PhysicsShapeQueryParameters3D
func _low_roof_step() -> void:
	if downed or lying or not alive:
		return
	if not crouching and is_on_floor() and is_on_ceiling() and _squeezed():
		crouching = true
		_set_pose_standing()
		_low_roof = true
		low_roof_crouches += 1
	elif _low_roof:
		if not crouching:
			_low_roof = false   # (stood up some other way)
		elif not test_move(global_transform, Vector3.UP * (HEIGHT - CROUCH_HEIGHT)):
			crouching = false
			_set_pose_standing()
			_low_roof = false

## whether the standing body overlaps the world, 5 cm in from its skin (a touch isn't an overlap)
func _squeezed() -> bool:
	if _jam_q == null:
		var cap := CapsuleShape3D.new()
		cap.radius = RADIUS - 0.05
		cap.height = HEIGHT - 0.1
		_jam_q = PhysicsShapeQueryParameters3D.new()
		_jam_q.shape = cap
		_jam_q.collision_mask = LAYER_WORLD
	_jam_q.transform = Transform3D(Basis(), global_position + Vector3.UP * HEIGHT * 0.5)
	_jam_q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(_jam_q, 1).is_empty()

## lifts and the pole (web ladderStep for `lift` ladders): walk into one (or drop in from the top) and it carries you
## 14 m/s to the other end, then steps you out 1.45 m past the top edge; nothing to steer while riding
func _ride_step(dt: float, wish: Vector3, jump: bool) -> bool:
	if downed or lying or not alive:
		ride = -1
		return false
	if ride >= 0:   # already riding: keep going to the end, whatever the height
		_ride_move(dt)
		return true
	var p := global_position
	var near := false
	for i in lifts.size():
		var L: Dictionary = lifts[i]
		var b: AABB = L.box
		if p.x < b.position.x - RADIUS or p.x > b.end.x + RADIUS or p.z < b.position.z - RADIUS or p.z > b.end.z + RADIUS \
				or p.y < b.position.y - 0.5 or p.y > b.end.y + 0.05:
			continue
		near = true
		if clock < ride_cd:
			continue
		var into := wish.x * float(L.nx) + wish.z * float(L.nz)
		var at_top := p.y > b.end.y - 0.25 and into < -0.2
		# step into the car at the bottom (from any side), walk back into the shaft at the top
		var c := b.get_center()
		var in_car := lift_arm and p.y < b.position.y + 0.3 and Vector2(p.x - c.x, p.z - c.z).length() < 0.75
		if not (in_car or into > 0.3 or (jump and into > -0.2) or at_top):
			continue
		start_ride(i, -1 if at_top else 1)
		_ride_move(dt)
		return true
	if not near:
		lift_arm = true
	return false

var rides := 0                   # lifts and pole taken (autotest)

func start_ride(i: int, dir: int) -> void:
	ride = i
	rides += 1
	lift_arm = false
	ride_dir = dir
	velocity = Vector3.ZERO
	if crouching:
		_set_crouch(false)
	# (7 Dec, Pete: "sound effects missing") the pole's brass zing, or a lift's motor whirr and its ding at the top
	var pole: bool = bool(lifts[i].get("pole", false)) if i < lifts.size() else false
	Sfx.play(get_parent(), "pole_slide" if pole else "lift_ride", global_position + Vector3.UP, -6.0 if is_player else -3.0, 1.0 if ride_dir > 0 else 0.9, 18.0, 0.05)

func _ride_move(dt: float) -> void:
	var L: Dictionary = lifts[ride]
	var b: AABB = L.box
	var nx: float = L.nx
	var nz: float = L.nz
	var p := global_position
	var c := b.get_center()
	var tx := c.x
	var tz := c.z
	if nx != 0.0:
		tx = float(L.rung) - nx * 0.85
	else:
		tz = float(L.rung) - nz * 0.85
	var k := minf(1.0, dt * 10.0)
	p.x += (tx - p.x) * k
	p.z += (tz - p.z) * k
	p.y += 14.0 * ride_dir * dt
	velocity = Vector3.ZERO
	if ride_dir < 0 and p.y <= b.position.y:
		p.y = b.position.y
		ride = -1
		ride_cd = clock + 0.6
	elif ride_dir > 0 and p.y >= b.end.y:
		p.y = b.end.y + 0.02
		p.x += nx * 1.45
		p.z += nz * 1.45
		ride = -1
		ride_cd = clock + 0.6
	global_position = p

## falling, will you be on a floor within most of JUMP_BUFFER? (a press then waits for it rather than double jumping)
func _landing_soon() -> bool:
	var t := JUMP_BUFFER * 0.8
	var drop := -velocity.y * t + 0.5 * GRAV * 1.2 * t * t
	var tr := global_transform
	var side := Vector3(velocity.x, 0.0, velocity.z) * t
	if not test_move(tr, side):
		tr.origin += side
	var hit := KinematicCollision3D.new()
	return test_move(tr, Vector3.DOWN * drop, hit) and hit.get_normal().y > 0.6

# ---------------------------------------------------------------- the parachute
## (Pete, 18 Dec: "Create a parachute that auto activates when you jump off tall buildings so you can glide to where
## you want smoothly"). Falling with CHUTE_HIGH of air under you and nothing to land on just ahead, it opens by itself
## (chute/chute.gd draws it): the fall eases to CHUTE_SINK and you fly the way you push (camera-relative, as you run),
## turning in smooth arcs at most CHUTE_TURN; let go and it drifts on the way it was going. Jump does nothing under it;
## Crouch cuts it away (you fall, and it won't open again till you land). It folds when you land, go into water, take a
## ladder, a zip or a lift, or are knocked down; your gun is put away under it (both hands on the risers) and nobody
## fires from one. Not after a pad, a tyre or a trampoline throws you (their arcs are aimed: CHUTE_THROWN). Everyone
## has one: a bot falls the same way, steering for where its path goes. open_chute() opens it on demand (one day the
## jump from a plane: DESIGN.md Parking lot).
const CHUTE_HIGH := 8.0      # m of air under you, falling, for it to open (the Mansion's roof is 11 m above the lawn; a
                             # jump on flat ground, off a balcony or a launch pad never opens it)
const CHUTE_V := 6.5         # m/s falling first: on the way down, not at the top of a jump (about 0.6 m below it)
const CHUTE_AHEAD := 0.45    # s: nothing to land on along your way in this long (a jump across to the next roof)
const CHUTE_SINK := 4.2      # m/s down under it (a little more in a hard turn)
const CHUTE_SPEED := 9.0     # m/s pushed along: a little quicker than a run (8.6)
const CHUTE_DRIFT := 3.0     # m/s with nothing held
const CHUTE_TURN := 2.2      # rad/s at most
const CHUTE_ACC := 6.0       # m/s² to change speed
const CHUTE_TUG := 30.0      # m/s² the fall is slowed by once it's full (a firm tug as it fills, not a stop)
const CHUTE_THROWN := 10.0   # m/s up in one frame, not from your own jump: thrown
const CHUTE_RISER := 1.2     # m above the body's middle: your hands on the risers
const CHUTE_BANK := 0.32     # rad of bank per rad/s of turn (the canopy, the body and, a little, the view)
const CHUTE_BOTS := true     # bots open theirs too
var chute: Node3D = null     # the canopy (chute.gd), made the first time it opens
var chute_on := false
var chute_k := 0.0           # 0..1, eased: the camera's pull back
var chute_opens := 0         # (the checks)
var chute_cuts := 0
var _chute_cut := false      # cut away: not again till you land
var _chute_thrown := false
var _chute_head := 0.0       # the way it's flying (as yaw)
var _chute_turn := 0.0       # rad/s, eased
var _chute_sp := 0.0         # m/s along the way it flies (its own: the run's air control doesn't push it)
var _chute_look := 0.0       # the room check's countdown
var _chute_wind: AudioStreamPlayer3D = null
var _chute_crouch := false
var _vy_end := 0.0           # velocity.y as the last frame ended
var _body_turn := 0.0        # the body's turn from your facing to the way it flies, eased
var _body_bank := 0.0
var _chute_fp := 0.0         # 0 to 1 as you look out in first person: the risers go up out of your face
const CHUTE_FP_LIFT := 1.3    # m higher in first person, so the lines fan out above you instead of crossing your eye
const CHUTE_CAM := Vector2(6.2, 1.2)   # over the shoulder under it: the camera's distance and height

## opens it now, if you're in the air (the checks; one day the plane)
func open_chute() -> void:
	if chute_on or not alive or downed or is_on_floor():
		return
	if chute == null:
		chute = Chute.new()
		chute.fighter = self
		add_child(chute)
	if crouching:
		_set_crouch(false)
	_chute_crouch = false
	chute_on = true
	chute_opens += 1
	var flat := Vector2(velocity.x, velocity.z)
	_chute_head = atan2(velocity.x, velocity.z) if flat.length() > 1.0 else yaw
	_chute_turn = 0.0
	_chute_sp = flat.length()
	chute.opened(Transform3D(Basis.from_euler(Vector3(0.0, _chute_head, 0.0)), _chute_pivot()))
	Sfx.play(get_parent(), "chute_open", global_position + Vector3.UP * 3.0, -3.0 if is_player else 0.0, randf_range(0.95, 1.05), 30.0)
	if _chute_wind == null:
		_chute_wind = Sfx.looping(self, "chute_wind", -14.0 if is_player else -10.0, 18.0)
		if _chute_wind:
			_chute_wind.position = Vector3.UP * 3.0
	if _chute_wind:
		_chute_wind.play()
	if is_player:
		if Settings.shake:
			punch.x += 0.025   # (the tug: the view nods up as it fills)
		rumble(0.2, 0.3, 0.14)

## folds it (where it is: chute.gd lets it sink away); `quiet` for a zip or a lift, which have their own sounds
func _chute_off(quiet := false) -> void:
	if not chute_on:
		return
	chute_on = false
	if chute:
		chute.fold()
	if _chute_wind:
		_chute_wind.stop()
	if not quiet:
		Sfx.play(get_parent(), "chute_fold", global_position + Vector3.UP * 2.5, -6.0 if is_player else -4.0, randf_range(0.95, 1.05), 16.0)

## gone at once (a respawn, a reset, a new match)
func _chute_drop() -> void:
	chute_on = false
	chute_k = 0.0
	_chute_cut = false
	_chute_thrown = false
	_chute_turn = 0.0
	if chute:
		chute.drop()
	if _chute_wind:
		_chute_wind.stop()

func _chute_pivot() -> Vector3:
	return global_position + Vector3.UP * (HEIGHT * 0.5) + Basis.from_euler(Vector3(0.0, _chute_head, _chute_bank())) * Vector3.UP * (CHUTE_RISER + CHUTE_FP_LIFT * _chute_fp)

func _chute_bank() -> float:
	return clampf(-_chute_turn * CHUTE_BANK, -0.45, 0.45)   # (turning right is yaw going down: it leans right)

## each frame, after the move: folds it, or opens it
func _chute_step(dt: float) -> void:
	var landed := is_on_floor() or on_ladder or zip_ride or ride >= 0 or afloat or wading
	if landed:
		_chute_cut = false
		_chute_thrown = false
	if chute_on:
		if crouching and not _chute_crouch:   # Crouch: cut away
			_set_crouch(false)
			_chute_off()
			_chute_cut = true
			chute_cuts += 1
		elif landed or downed or lying or not alive:
			_chute_off()
			if not landed:
				_chute_cut = true
		_chute_crouch = crouching
		_chute_sp = minf(_chute_sp, Vector2(velocity.x, velocity.z).length() + 0.3)   # (slowed by a wall it slid along)
	elif not landed and not _chute_cut and not _chute_thrown and alive and not downed and not lying \
			and velocity.y < -CHUTE_V and (is_player or CHUTE_BOTS):
		_chute_look -= dt
		if _chute_look <= 0.0:
			_chute_look = 0.08
			if _chute_room():
				open_chute()
	chute_k = move_toward(chute_k, 1.0 if chute_on else 0.0, dt * (2.2 if chute_on else 1.4))
	_chute_fp = move_toward(_chute_fp, 1.0 if first_person() else 0.0, dt * 4.0)
	if chute_on and chute:
		chute.fly(dt, _chute_pivot(), _chute_head, _chute_bank(), Vector2(velocity.x, velocity.z).length())

## CHUTE_HIGH of air under you, and nothing to come down on along your way in CHUTE_AHEAD
func _chute_room() -> bool:
	var p := global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.1, p + Vector3.DOWN * CHUTE_HIGH, LAYER_WORLD, [get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	var t := CHUTE_AHEAD
	var hit := KinematicCollision3D.new()   # (a wall in the way is no landing: only a floor is)
	return not (test_move(global_transform, velocity * t + Vector3.DOWN * 0.6 * GRAV * t * t, hit) and hit.get_normal().y > 0.6)

## flying under it: the way you push, in smooth arcs; returns the new flat velocity (and sets the fall)
func _chute_fly(dt: float, wish: Vector3) -> Vector3:
	var sp := _chute_sp
	var want_sp := CHUTE_DRIFT
	var want := _chute_head
	if wish.length() > 0.15:
		want = atan2(wish.x, wish.z)
		want_sp = lerpf(CHUTE_DRIFT, CHUTE_SPEED, clampf(wish.length(), 0.0, 1.0))
	var turn := clampf(wrapf(want - _chute_head, -PI, PI) * 2.6, -CHUTE_TURN, CHUTE_TURN)   # (easing in as it comes round)
	_chute_turn = lerpf(_chute_turn, turn, minf(1.0, dt * 4.0))
	_chute_head = wrapf(_chute_head + _chute_turn * dt, -PI, PI)
	sp = move_toward(sp, want_sp, CHUTE_ACC * dt)
	_chute_sp = sp
	var k: float = chute.open_k() if chute else 1.0
	var sink := CHUTE_SINK + absf(_chute_turn) * 0.45
	if velocity.y < -sink:   # still falling faster: slowed as it fills
		velocity.y = minf(-sink, velocity.y + CHUTE_TUG * (0.25 + 0.75 * k) * dt)
	else:
		velocity.y = move_toward(velocity.y, -sink, GRAV * dt)
	return Vector3(sin(_chute_head), 0.0, cos(_chute_head)) * sp

## the weight of your landings (16 Dec, a review's feel list: "dropping off the roof plays a sound and nothing else"):
## from a fall faster than an ordinary jump comes down, the view dips and springs back up (LAND_TIME), nods down a
## little, and the controller thumps, all growing with the fall up to about the Mansion roof's 11 m. A hop does nothing.
## Settings → Display → "Shake and hit pause" turns it off, as it does the shake.
const LAND_FROM := 13.0     # m/s falling: below this, no dip (a jump from flat ground lands at 12)
const LAND_FULL := 30.0     # m/s: the full dip (an 11 m drop)
const LAND_DIP := 0.16      # m the view drops at full
const LAND_TIME := 0.34     # s down and back up
func _land_feel(v: float) -> void:
	if v < LAND_FROM or not Settings.shake:
		return
	var k := clampf((v - LAND_FROM) / (LAND_FULL - LAND_FROM), 0.0, 1.0)
	_land_depth = lerpf(0.04, LAND_DIP, k)
	_land_u = 0.0
	land_dips += 1
	punch.x -= lerpf(0.006, 0.03, k)
	rumble(0.1 + 0.3 * k, 0.45 * k, 0.06 + 0.1 * k)

## how far below the eyes the landing's dip has the view now: quickly down (the first 22%), then eased back up
func _land_off(dt: float) -> float:
	if _land_u >= 1.0:
		return 0.0
	_land_u = minf(1.0, _land_u + dt / LAND_TIME)
	var u := _land_u
	var f := sin(u / 0.22 * PI * 0.5) if u < 0.22 else 0.5 + 0.5 * cos((u - 0.22) / 0.78 * PI)
	return -_land_depth * f

## footsteps (phase 5): one step every 2.6 m of running, quieter crouched or crawling, each sounding of its surface (8 Dec);
## a thump when you land from a real fall. Bots hear every fourth running step within 10 m.
func _footsteps(dt: float, was_grounded: bool) -> void:
	var on := is_on_floor()
	if on_ladder and absf(velocity.y) > 0.5:   # a tap on every rung climbed (5 Dec)
		_rung_dist += absf(velocity.y) * dt
		if _rung_dist > 0.55:
			_rung_dist = 0.0
			_rung_n += 1
			_small_sound("ladder1" if _rung_n % 2 == 0 else "ladder2", -12.0, 10.0)
	if not on:
		_air_t += dt
		_fall_v = maxf(_fall_v, -velocity.y)
		return
	if _air_t > 0.45 and not was_grounded:
		Sfx.play(get_parent(), "land", global_position, -6.0 if is_player else -3.0, 1.0, 16.0, 0.06)
	elif _air_t > 0.25 and not was_grounded and not on_ladder:   # a hop or short drop: a soft pad (5 Dec)
		_small_sound("land_soft", -9.0, 10.0)
	if not was_grounded and not on_ladder and is_player:
		_land_feel(_fall_v)
	_air_t = 0.0
	_fall_v = 0.0
	var sp := Vector2(velocity.x, velocity.z).length()
	if sp < 1.5:
		_step_dist = 0.0
		return
	_step_dist += sp * dt
	var stride := 2.6 if not (crouching or downed) else 1.6
	if _step_dist < stride:
		return
	_step_dist = 0.0
	_step_n += 1
	var p := global_position
	# (8 Dec, Pete: "Footsteps yes") the step sounds like what's underfoot: wood, carpet, tile, stone or grass
	# (audio/surfaces.gd); the old lawn trick (4 dB down and pitched to 0.82 outside) is the grass's own sound now
	var under: Object = null
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			under = c.get_collider()
			break
	if under == null:   # held down by the floor snap, not a slide: a short look straight down
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * 0.4, collision_mask)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			under = hit.collider
	step_kind = Surfaces.at(game.level if game else null, p, under)
	var vol := (-14.0 if is_player else -6.0) + float(Surfaces.VOL.get(step_kind, 0.0))
	if crouching or downed:
		vol -= 12.0
	var take := 1 + randi() % 4
	if take == _last_take:   # never the same take twice running
		take = 1 + take % 4
	_last_take = take
	Sfx.play(get_parent(), "step_%s%d" % [step_kind, take], p, vol, 1.0, 6.0 if (crouching or downed) else 16.0, 0.05)
	steps_by_kind[step_kind] = int(steps_by_kind.get(step_kind, 0)) + 1
	if game and not (crouching or downed) and _step_n % 4 == 0:
		game.make_noise(p, 10.0, self)

## the small movement sounds (5 Dec: jump, double jump, soft landing, ladder rungs, crouching): quiet and close, a
## little louder for the bots around you than for your own, each pitch nudged so repeats don't sound the same
func _small_sound(snd: String, vol_db: float, dist: float) -> void:
	if get_parent() == null:
		return
	Sfx.play(get_parent(), snd, global_position + Vector3.UP * 0.3, vol_db + (0.0 if is_player else 3.0), 1.0, dist, 0.06)

## a speed boost taken (the pickup): 10 s of it, the view's kick, and its trail and hum (gadgets/boost_fx.gd)
func start_boost() -> void:
	boost_t = BOOST_T
	boost_kick = 1.0
	if _boost_fx == null or not is_instance_valid(_boost_fx):
		_boost_fx = BoostFx.new()
		_boost_fx.name = "BoostFx"
		add_child(_boost_fx)
		_boost_fx.call("setup", self)
	_boost_fx.call("started")

## how much of the boost's speed is on: 1, easing to 0 over its last BOOST_EASE seconds
func boost_k() -> float:
	return clampf(boost_t / BOOST_EASE, 0.0, 1.0)

func _tick_health(dt: float) -> void:
	if downed:
		bleed -= dt
		revive += dt / GET_UP
		if randf() < dt * 11.0:
			Effects.downed_wisp(get_parent(), global_position + Vector3(randf_range(-0.25, 0.25), 0.4, randf_range(-0.25, 0.25)))
		if revive >= 1.0:
			_get_up()
		elif bleed <= 0.0:
			_die(last_by)
	else:
		# (Pete, 10 Dec: "if you hide and stand still it should give a faster regen boost") still on the ground for
		# STILL_AFTER, standing or crouched, and your health comes back twice as fast
		if is_on_floor() and Vector2(velocity.x, velocity.z).length() < STILL_SPEED and not zip_ride:
			still_t += dt
		else:
			still_t = 0.0
		if hp < hp_max and _now() - last_hurt > regen_delay():
			hp = minf(hp_max, hp + regen_rate() * dt)

## each kill since you last died speeds up your health coming back (Pete, 4 Dec: "Each kill should also speed up
## building your health"): +50% of the rate a kill, up to 3x after 4 (in Star Hunt +50% at most, Pete 18 Dec), and the
## wait after a hit 0.5 s shorter, down to 1.5 s
func regen_rate() -> float:
	var most: int = KILL_REGEN_MAX_HUNT if game != null and String(game.get("mode")) == "collection" else KILL_REGEN_MAX
	var r := REGEN_RATE * (1.0 + KILL_REGEN * mini(streak, most))
	if regen_still():
		r *= STILL_REGEN
	return minf(r, REGEN_CAP)

## standing still long enough for the faster regen (the HUD's health bar shows it)
func regen_still() -> bool:
	return still_t >= STILL_AFTER

func regen_delay() -> float:
	return maxf(REGEN_DELAY_MIN, REGEN_DELAY - KILL_REGEN_WAIT * streak)

## the over-the-shoulder offset, pulled in short of any wall between the eyes and it. The spring arm only looks back
## from the offset, so side-on to a thin wall the camera sat on its far side, in the next room (review, 2 Dec).
## In at once when blocked, out again smoothly.
var _shoulder_k := 1.0
var _binos_hid := false   # your body hidden while your binoculars are up over the shoulder

func _shoulder_clear(want: Vector3, dt: float) -> Vector3:
	var from := global_transform * Vector3(0.0, _eye + _step_dy, 0.0)
	var to := from + Basis(Vector3.UP, yaw + PI) * Basis(Vector3.RIGHT, pitch) * want
	var dir := to - from
	var q := PhysicsRayQueryParameters3D.create(from, to + dir.normalized() * 0.35, LAYER_WORLD, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var k := 1.0
	if not r.is_empty():
		k = clampf(((r.position as Vector3).distance_to(from) - 0.35) / maxf(0.01, dir.length()), 0.0, 1.0)
	_shoulder_k = k if k < _shoulder_k else move_toward(_shoulder_k, k, dt * 4.0)
	return want * _shoulder_k

## camera, aim zoom, first person hands, shield shell
func _update_view(dt: float) -> void:
	var g := Weapons.stat(current_weapon())
	_eye = lerp(_eye, EYE_DOWN if downed else (EYE_LIE if lying else (EYE_CROUCH if crouching else EYE)), min(1.0, dt * 12.0))
	_step_dy = move_toward(_step_dy, 0.0, dt * 2.0) * maxf(0.0, 1.0 - dt * 9.0)
	if _turn_left != 0.0:   # (turn_to) the rest of an eased turn, most of it in the first tenth of a second
		var st := _turn_left * minf(1.0, dt * 14.0)
		if absf(_turn_left) < 0.002:
			st = _turn_left
		yaw += st
		_turn_left -= st
	_pivot.position = Vector3(0.0, _eye + _step_dy + _land_off(dt), 0.0)
	_pivot.rotation = Vector3(pitch, yaw + PI, 0)
	var reel := _reel()   # (stunned: the body sways, 12 Dec)
	if not downed and not lying:
		# (under the parachute the body turns to the way it flies, under the canopy, and leans into its turns)
		_body_turn = lerp_angle(_body_turn, wrapf(_chute_head - yaw, -PI, PI) if chute_on else 0.0, minf(1.0, dt * 8.0))
		_body_bank = lerpf(_body_bank, _chute_bank() if chute_on else 0.0, minf(1.0, dt * 6.0))
		_body_mesh.rotation = Vector3(reel.x, yaw + _body_turn, reel.y + _body_bank)
	# (Pete, 18 Dec) aiming a gun in third person takes the view in to your eye, for the first-person sights
	if is_player:
		var in_now := _aim_view_wanted()
		aim_view = move_toward(aim_view, 1.0 if in_now else 0.0, dt / (AIM_VIEW_IN if in_now else AIM_VIEW_OUT))
		if Settings.camera_mode == "first":
			aim_view = 0.0
		var close := aim_view >= AIM_VIEW_FP
		if close != _aim_fp:
			_aim_fp = close
			apply_camera_mode()
	var fp := first_person()
	# aiming eases in and out (weapons.gd ADS: each kind of gun its own time)
	var ae := ads_k * ads_k * (3.0 - 2.0 * ads_k)
	var adsd := Weapons.ads(current_weapon())
	if is_player:
		var zoom := float(g.get("zoom", Settings.fov))
		if adsd.has("zoom_x"):   # a magnification (the crossbow's 2x, a sniper's notch), whatever the field of view setting
			var zx := zoom_x()
			_zx_shown = zx if _zx_shown <= 0.0 or ads_k < 0.5 else lerpf(_zx_shown, zx, minf(1.0, dt * 16.0))   # (a notch eases in)
			zoom = rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.fov) * 0.5) / _zx_shown))
		if not fp or _aim_fp:   # over the shoulder the optics' zoom would lose her: no closer than 45 degrees there,
			# and the sight's own zoom as the view comes in to the eye (18 Dec)
			zoom = lerpf(maxf(zoom, minf(45.0, Settings.fov)), zoom, aim_view * aim_view * (3.0 - 2.0 * aim_view))
		cam.fov = lerpf(Settings.fov, zoom, ae) if not Weapons.is_melee(current_weapon()) else Settings.fov
		# the boost widens the view while you run, and kicks it wider as you take it (none of it while aiming in)
		var run_v := Vector2(velocity.x, velocity.z).length()
		var bw := BOOST_FOV * boost_k() * clampf(run_v / RUN, 0.0, 1.0) + BOOST_KICK_FOV * boost_kick * boost_kick
		_boost_fov = lerpf(_boost_fov, bw, 1.0 - exp(-dt * 8.0))
		cam.fov += _boost_fov * (1.0 - ae)
		if _emote_view:   # (dancing: out in front, round to a clear side if you turn to a wall; not over the shoulder)
			_arm.spring_length = EMOTE_ARM
			_arm.position = Vector3(0.0, 0.2, 0.0)
			_emote_turn = _emote_side(_emote_turn)
			_arm.rotation.y = lerp_angle(_arm.rotation.y, _emote_turn, 1.0 - exp(-dt * 8.0))
		elif not fp or _aim_fp:   # (the third-person camera, on its way to your eye and back too)
			_arm.spring_length = lerpf(4.2, 3.2, ae) if not (downed or lying) else 3.4
			# aiming: the camera drops to shoulder height and moves out, so she sits at the side of the frame
			_arm.position = _shoulder_clear(Vector3(lerpf(0.9, 1.45, ae), lerpf(0.55, 0.35, ae), 0), dt)
			if chute_k > 0.0:   # under the parachute: back and up, so you see the canopy over you
				var ck := chute_k * chute_k * (3.0 - 2.0 * chute_k)
				_arm.spring_length = lerpf(_arm.spring_length, CHUTE_CAM.x, ck)
				_arm.position = _arm.position.lerp(Vector3(0.5, CHUTE_CAM.y, 0.0), ck)
			if aim_view > 0.0:   # (aimed: in from the shoulder to the eye)
				var av := aim_view * aim_view * (3.0 - 2.0 * aim_view)
				_arm.spring_length = lerpf(_arm.spring_length, 0.0, av)
				_arm.position = _arm.position.lerp(Vector3.ZERO, av)
		# Hide & Seek's binoculars up (binoculars.gd): the view zooms, and over the shoulder it goes to the eyes with
		# the body out of the way (the HUD draws the two lenses)
		var bk := binos_k()
		if bk > 0.0:
			var bke := bk * bk * (3.0 - 2.0 * bk)
			var bx: float = binos.view_x() if binos.up() else float(binos.zoom)
			cam.fov = lerpf(cam.fov, rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.fov) * 0.5) / bx)), bke)
			if not fp:
				_arm.spring_length = lerpf(_arm.spring_length, 0.0, bke)
				_arm.position = _arm.position.lerp(Vector3.ZERO, bke)
		var hide_body := not fp and bk > 0.5
		if hide_body != _binos_hid and model:
			_binos_hid = hide_body
			model.set_shadow_only(hide_body or (fp and alive))
	# the view's jolt springs back; the aim's climb comes 65% of the way back down once you stop firing
	if is_player:
		punch = punch.lerp(Vector3.ZERO, minf(1.0, dt * 14.0))
		cam.rotation = punch * (1.0 if fp else 0.5)
		cam.rotation.z += _body_bank * 0.22   # (a little of the parachute's bank in the view)
		if daze_t > 0.0:   # stunned: the view reels, rolling most, easing off over the stun's last second (12 Dec)
			var dk := daze_k()
			cam.rotation += Vector3(sin(clock * 1.9) * 0.035, sin(clock * 1.3 + 1.0) * 0.05, sin(clock * 2.4) * 0.09) * dk
		if trauma > 0.0:
			trauma = maxf(0.0, trauma - dt * SHAKE_FADE)
			cam.rotation += Vector3(_shake_wave(1.0), _shake_wave(4.0), _shake_wave(9.0) * 1.6) * SHAKE_TURN * trauma * trauma
		_since_shot += dt
		if _since_shot > 0.1 and _climb_debt > 0.0:
			var back := minf(_climb_debt * 0.65, dt * 0.5)
			pitch = clamp(pitch - back, -1.45, 1.45)
			_climb_debt = maxf(0.0, _climb_debt - back / 0.65)
	# the gun sways behind your turns and bobs as you move (less when aiming)
	var look := Vector2(yaw, pitch)
	var d_look := look - _last_look
	_last_look = look
	if absf(d_look.x) > 1.0:   # (a respawn or a teleport)
		d_look = Vector2.ZERO
	# (x: + while turning right, so the gun trails to the left; y: - while looking up, so it trails below)
	_sway = _sway.lerp(Vector2(clampf(-d_look.x * 1.6, -0.09, 0.09), clampf(-d_look.y * 1.6, -0.07, 0.07)), minf(1.0, dt * 10.0))
	var hv := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hv > 0.5:
		_bob_ph += dt * (4.0 + hv * 0.9)
	else:
		_bob_ph = lerpf(_bob_ph, roundf(_bob_ph / PI) * PI, minf(1.0, dt * 6.0))
	var bob_k := clampf(hv / 8.0, 0.0, 1.0) * (1.0 - 0.85 * ads_k) * (1.0 if is_on_floor() else 0.0)
	var bob := Vector3(sin(_bob_ph) * 0.011, -absf(cos(_bob_ph)) * 0.009, 0) * bob_k
	var sway_k := 1.0 - 0.7 * ads_k
	# first person hands: guns kick back and come to the centre when aiming
	swing_t = maxf(0.0, swing_t - dt)
	kick_t = maxf(0.0, kick_t - dt * 14.0)
	if _view.visible:
		if _view_model:
			# put away on a ladder; gone behind the crossbow's lens and the launcher's optic once they're up
			_view_model.visible = not (on_ladder and not is_on_floor()) and not scoped() and binos_k() < 0.3 and not chute_on
			# aimed: the gun's sight line (its "Sight" marker, the rear sight) on the centre of the screen, SIGHT_EYE in
			# front of the eye; the whole hand is pushed out as the view zooms so the gun keeps its size on screen
			var hip := Vector3(0.2, -0.2, -0.5)
			var aimed := Vector3(0.0, -0.097, -0.5)
			var zoom_k := tan(deg_to_rad(Settings.fov) * 0.5) / tan(deg_to_rad(cam.fov) * 0.5)
			var sight := _view_model.get_node_or_null("Sight") as Node3D
			if sight:   # (only its distance grows with the zoom, so the sight line stays on the centre)
				aimed = Vector3(-sight.position.x, -sight.position.y, -float(adsd.get("eye", SIGHT_EYE)) * zoom_k - sight.position.z) / zoom_k
			if current_weapon() == "bat":
				# at rest it leans out to the right, clear of the crosshair; drawn at 85% so the longer bat (27 Nov)
				# doesn't fill the view. A swing goes from the right across to the left in SWING seconds (Pete, 7 Dec:
				# it went left to right, the wrong way for the right hand), then the bat drops out of sight and comes
				# back up on the right in BAT_BACK (view_hands.gd bat_pose: the pose and where the elbow is)
				_bat_back = 0.0 if swing_t > 0.0 else minf(1.0, _bat_back + dt / BAT_BACK)
				var pose := ViewHands.bat_pose(1.0 - swing_t / SWING if swing_t > 0.0 else -1.0, _bat_back)
				hip = pose.pos
				aimed = hip
				# (the model's "Bat" is tipped 1.05 forward in it: weapon_model.gd)
				_view_model.basis = ((pose.basis as Basis) * Basis(Vector3.RIGHT, 1.05)).scaled(Vector3.ONE * 0.85)
				if not _hands.is_empty() and is_instance_valid(_hands[0]):
					(_hands[0] as Node3D).set_meta("elbow", pose.elbow)
			var vm_off := Vector3(0, 0, 0.045 * kick_t) + bob
			if current_weapon() == "binos":
				# (Hide & Seek) held low in both hands in the middle, tipped down; aimed, they come up to the eyes
				# and the HUD's lenses take over (hidden from 0.3 up, above)
				var bu := binos_k()
				var bue := bu * bu * (3.0 - 2.0 * bu)
				hip = BINOS_LOW.lerp(BINOS_EYE, bue)
				aimed = hip
				_view_model.rotation = Vector3(lerpf(BINOS_TIP, 0.0, bue) + _sway.y * sway_k, _sway.x * sway_k, _sway.x * 0.4 * sway_k)
				_view_model.scale = Vector3.ONE * BINOS_VIEW_SIZE
			elif current_weapon() != "bat":   # each gun kicks back and tips up its own amount, and lags your turns
				# (aimed through a reflex sight the gun comes back a third as far and hardly tips: kicked right back to
				# the eye and tipped up, its front and its flash rose into the sight's window on every shot. Found
				# playing it, 7 Dec; the view's own jolt and climb still carry the recoil)
				var optic_k := ae if String(adsd.sight) == "optic" else 0.0
				vm_off = Vector3(-_sway.x * 0.25 * sway_k, _sway.y * 0.2 * sway_k, _kick_back * kick_t * lerpf(1.0, 0.35, optic_k)) + bob
				# on the way up to the eye it dips and rolls in, then settles square on the sights (more for the heavy
				# ones: weapons.gd ADS raise)
				var arc := sin(ads_k * PI) * float(adsd.raise)
				vm_off += Vector3(0.0, -arc, arc * 0.3)
				# (at the hip it's turned in a little, so you see its side, and comes square as it's aimed)
				var tip := _kick_rise * kick_t * lerpf(1.0, 0.1, optic_k)
				_view_model.rotation = HIP_TURN * (1.0 - ae) + Vector3(tip + _sway.y * sway_k, _sway.x * sway_k, _sway.x * 0.6 * sway_k + arc * 3.0)
			_view_model.position = (hip.lerp(aimed, ae) + vm_off) * zoom_k
			# (the SMGs and rifles: no hands once aimed, Pete, 10 Dec)
			var hands_on: bool = ae < 0.5 or not ViewHands.AIMED_NO_HANDS.has(current_weapon())
			for h in _hands:   # each sleeve, from the wrist back to your elbow
				if is_instance_valid(h):
					(h as Node3D).visible = hands_on
					if hands_on:
						ViewHands.aim(h as Node3D, _view_model, zoom_k)
	if model:
		var vis := _in_view()
		model.set_seen(vis)
		if vis:   # (a body out of the picture isn't animated: _in_view)
			model.tick(dt, self)
			if reel != Vector2.ZERO and not downed and not lying:   # (tick sets it upright each frame)
				model.rotation += Vector3(reel.x, 0.0, reel.y)
			_hold_in_hand()
	# third person: the bat sweeps across from the right shoulder when swung; at rest it's held up and back
	elif current_weapon() == "bat" and swing_t > 0.0:
		var u2 := 1.0 - swing_t / SWING
		var e2 := u2 * u2 * (3.0 - 2.0 * u2)
		_held.rotation = Vector3(0.6 * sin(u2 * PI), PI + lerpf(-1.3, 1.4, e2), 0.0)   # (right to left: 7 Dec)
	else:
		_held.rotation = Vector3(0.0, PI, 0.0)
	# the protection bubble (Pete, 18 Dec; shield/shield.gd): round you while nothing can hurt you, seen from inside in
	# first person, gold for the crown's; a ring on the floor as it comes and as it goes
	var was_up: bool = _bubble.visible
	_bubble.tick(dt, shield_t if alive else 0.0, _up_grace, fp, shield_gold, _shape.height)
	if (_bubble.visible and not was_up) or _bubble.burst:
		var bc: Color = Shield.GOLD if shield_gold else Shield.BLUE
		if _bubble.burst:
			Effects.fx(get_parent()).ring(global_position + Vector3.UP * 0.08, Vector3.UP, Color(bc.r, bc.g, bc.b, 0.8), 0.8, 2.0, 0.32)
			_bubble.burst = false
		else:
			Effects.fx(get_parent()).ring(global_position + Vector3.UP * 0.08, Vector3.UP, Color(bc.r, bc.g, bc.b, 0.7), 1.5, 0.9, 0.28)
	if shield_t <= 0.0:
		_up_grace = false
		if not _bubble.visible:
			shield_gold = false
	_dizzy_stars(dt)
	_track_swing(dt)

## (frame rate, 15 Dec) could the picture's camera show this body? Yours always, and anyone down, crawling or on a
## zip. Anyone else when they're inside a cone round the camera's view: the picture's corners and VIEW_MARGIN m
## more all round, so a body is moving again before any of it, or of its shadow, comes into the picture. Bodies
## outside it aren't animated (character_model.gd set_seen): with eight playing, most are behind you or off to a
## side at any moment, and their animation, bone turns, IK and weapon holds were about a quarter of each frame's
## work on the main thread. The checks switch it off (view_cull): they look at bodies the camera isn't on.
const VIEW_MARGIN := 4.0
static var view_cull := true
static var view_skips := 0        # (the checks) steps a body went without its animation
static var _view_frame := -1
static var _view_cam: Camera3D
static var _view_tan := 2.0
func _in_view() -> bool:
	if is_player or not view_cull or downed or lying or zip_ride:
		return true
	var fr := Engine.get_physics_frames()
	if fr != _view_frame:   # (the camera, once a step for everyone)
		_view_frame = fr
		var vp := get_viewport()
		_view_cam = vp.get_camera_3d() if vp else null
		if _view_cam:
			var sz := vp.get_visible_rect().size
			var asp := sz.x / maxf(sz.y, 1.0)
			_view_tan = tan(deg_to_rad(_view_cam.fov) * 0.5) * sqrt(1.0 + asp * asp)   # (out to the picture's corners)
	if _view_cam == null or not is_instance_valid(_view_cam):
		return true
	var ct := _view_cam.global_transform
	var to := global_position + Vector3.UP - ct.origin
	var depth := -to.dot(ct.basis.z)
	if depth > -VIEW_MARGIN and (to + ct.basis.z * depth).length() < maxf(depth, 0.0) * _view_tan + VIEW_MARGIN:
		return true
	view_skips += 1
	return false

## stunned: the body sways from the feet (x forward and back, y side to side, radians), easing off over its last second
func _reel() -> Vector2:
	if daze_t <= 0.0 or not alive:
		return Vector2.ZERO
	var ph := float(get_instance_id() % 7)   # (not everyone in step)
	return Vector2(sin(clock * 3.1 + ph) * 0.06, sin(clock * 2.3 + ph * 1.7) * 0.1) * daze_k()

## the dizzy stars over a stunned head (fighter/dizzy.gd), made the first time; not in your own first person view
func _dizzy_stars(dt: float) -> void:
	var on := daze_t > 0.0 and alive and not downed and not (is_player and first_person())
	if not on:
		if _dizzy and _dizzy.visible:
			_dizzy.visible = false
		return
	if _dizzy == null:
		_dizzy = Dizzy.new()
		add_child(_dizzy)
	var head := (EYE_LIE if lying else (EYE_CROUCH if crouching else EYE)) + 0.55
	_dizzy.position = Vector3(0.0, head, 0.0)
	_dizzy.show_k(dt, daze_k())

## the streak behind a swung bat: from the bat you can see (first person: yours on the camera; otherwise the one in
## the hand, which is also the one everyone else sees)
func _track_swing(dt: float) -> void:
	if _trail == null:
		_trail = SwingTrail.new()
		add_child(_trail)
	var ok := _bat_marks.size() == 4 and current_weapon() == "bat" and alive
	if not ok:
		if swing_t <= 0.0:
			_trail.track(dt, false, Vector3.ZERO, Vector3.ZERO)
		return
	var k := 0 if _view.visible and _view_model and _view_model.visible else 2
	var tip := _bat_marks[k] as Node3D
	var mid := _bat_marks[k + 1] as Node3D
	if tip and mid:
		_trail.track(dt, swing_t > 0.0 and (k == 0 or _held.visible), tip.global_position, mid.global_position)

## the weapon in the model's hands, following the hands so it moves with every clip; third-person weapons are drawn
## at full size (the first-person models are made small for the camera)
## - a gun lies along the line from the right palm to the left one (both hands are on it in every gun clip), its
##   grip in the right hand; aiming or firing turns it the rest of the way onto the aim
## - a pistol: out in the right hand on the aim, the left hand steadying it
## - the bat: see _hold_bat (carried on the shoulder, ready in both hands after a swing, the swing along the fists)
## - running with a gun (not aiming): the low ready, muzzle forward and down
const GUN_SCALE := 1.7
const GUN_GRIP := Vector3(0.0, -0.08, 0.03)      # where the right hand holds an SMG, in the gun model
const PISTOL_GRIP := Vector3(0.0, -0.05, 0.0)
const SIGHT_EYE := 0.085                         # first person, aimed: how far in front of the eye the rear sight sits (1v1's)
const HIP_TURN := Vector3(0.0, 0.16, 0.06)       # first person, at the hip: the gun turned in towards the centre
const BAT_TILT := 0.52                           # the bat model points this far above its -Z
const BINOS_LOW := Vector3(0.0, -0.17, -0.32)    # first person: the binoculars held low in the middle
const BINOS_EYE := Vector3(0.0, -0.02, -0.1)     # and on their way up to the eyes
const BINOS_TIP := -0.2                          # held low, tipped down this far
const BINOS_VIEW_SIZE := 1.0
## (18 Dec, the review's B9) dancing, cheering and the winner's moment: the hands ease off the weapon over 0.2 s
## (character_model.gd emote_k) and it's put away from halfway, so the emote's own arms play (they stayed pinned to
## the bat or gun)
func _hold_in_hand() -> void:
	_hold_now()
	var ek: float = model.emote_k
	if ek > 0.0:
		model.hik.weights = [float(model.hik.weights[0]) * (1.0 - ek), float(model.hik.weights[1]) * (1.0 - ek)]
		if ek >= 0.5:
			_held.visible = false

func _hold_now() -> void:
	var w := current_weapon()
	if w == "fists" and not (is_instance_valid(binos) and binos.hold_k > 0.0):
		return
	var r: Vector3 = model.palm(true)
	var l: Vector3 = model.palm(false)
	var rw: Vector3 = model.hand_transform(true).origin    # the wrists line up along a held bat or gun (the palms
	var lw: Vector3 = model.hand_transform(false).origin   # are turned differently, so they don't)
	var aim := aim_forward()
	var raised: bool = ads or kick_t > 0.0 or model._fire_t > 0.0
	_held.visible = not model._climbing and not zip_ride and not downed and not lying   # both hands on the rungs or the handle, or on the
	                                                                       # ground crawling: put away (Pete, 26 Nov; 27 Nov review)
	if chute_on and chute != null:   # both hands up on the parachute's risers
		_held.visible = false
		var rs: Array = chute.risers
		model.hik.targets = [(rs[0] as Vector3) + Vector3.DOWN * 0.08, (rs[1] as Vector3) + Vector3.DOWN * 0.08]
		model.hik.weights = [1.0, 1.0]
		return
	if zip_ride and zip_handle != Vector3.INF:   # both hands up on the zipline's bar
		var sd := right()
		model.hik.targets = [zip_handle + Vector3.DOWN * 0.32 + sd * 0.16, zip_handle + Vector3.DOWN * 0.32 - sd * 0.16]
		model.hik.weights = [1.0, 1.0]
		return
	if model._climbing or downed or lying:
		return
	if is_instance_valid(binos) and binos.hold_k > 0.05:   # Hide & Seek: both hands on the binoculars, the bat put by
		var bh: Array = binos.hands()
		_held.visible = false
		model.hik.targets = [(bh[0] as Vector3) - (model.hand_dir(true) as Vector3) * 0.07, (bh[1] as Vector3) - (model.hand_dir(false) as Vector3) * 0.07]
		model.hik.weights = [bh[2], bh[2]]
		model.hik.grips = [Vector3.ZERO, Vector3.ZERO]
		return
	if w == "binos" or w == "fists":
		return
	if w == "bat":
		_hold_bat(r, l, rw, lw)
		return
	if w in Weapons.PISTOL_IDS:
		# one pistol (the Pistol, the Revolver): out in the right hand on the aim, in the pistol stance, and the
		# left hand brought across to steady it under the right
		var pb := _kicked(_aim_basis(aim, Vector3.UP), aim).scaled(Vector3.ONE * GUN_SCALE)
		_held.global_transform = Transform3D(pb, r - pb * PISTOL_GRIP)
		_gun_clear(r)
		var ob := _held.global_transform.basis.orthonormalized()
		var rw2 := rw + _held_shift
		model.hik.targets = [rw2, rw2 + ob.x * -0.07 + ob.y * -0.035 + ob.z * 0.02]
		model.hik.weights = [clampf(_held_pull / 0.04, 0.0, 1.0), 1.0]
		return
	if raised:   # aiming: the gun along the hands (the aim clip has them on it), turned onto the aim
		var gb := _kicked(_aim_basis(aim, Vector3.UP), aim).scaled(Vector3.ONE * GUN_SCALE)
		_held.global_transform = Transform3D(gb, r - gb * GUN_GRIP)
		if _gun_clear(r) > 0.02:   # turned up off the clip's hands: the left one is put back on the handguard
			var fm0 := _held_model.get_node_or_null("Fore") as Node3D
			var fore0 := _held.global_transform * (fm0.position if fm0 else Vector3(0.0, -0.035, -0.24))
			model.hik.targets = [rw + _held_shift, fore0 - (model.hand_dir(false) as Vector3) * 0.07]
			model.hik.weights = [clampf(_held_pull / 0.04, 0.0, 1.0), clampf(_held_lift / 0.3, 0.0, 1.0)]
		return
	# carried at the low ready: the gun sits steady in front of the chest, muzzle forward and a little down, and the
	# hands are put on its grip and handguard (two-bone IK), so it doesn't swing with the arms
	var ab := global_transform.basis.orthonormalized() * Basis(Vector3.UP, model.body_yaw)
	var fw := ab.z
	var lf := ab.x
	var gb2 := _aim_basis((fw + Vector3.DOWN * 0.3).normalized(), Vector3.UP).scaled(Vector3.ONE * GUN_SCALE)
	var grip_at: Vector3 = model.bone_world("Spine2") - lf * 0.14 + fw * 0.3 + Vector3.DOWN * 0.24
	_held.global_transform = Transform3D(gb2, grip_at - gb2 * GUN_GRIP)
	_gun_clear(grip_at)
	grip_at += _held_shift
	var fm := _held_model.get_node_or_null("Fore") as Node3D   # the gun's handguard (weapon_model.gd)
	var fore := _held.global_transform * (fm.position if fm else Vector3(0.0, -0.035, -0.24))
	model.hik.targets = [grip_at - (model.hand_dir(true) as Vector3) * 0.07, fore - (model.hand_dir(false) as Vector3) * 0.07]
	model.hik.weights = [1.0, 1.0]

## (Pete, 11 Dec: the weapon in a hand went into a wall you stood against, in third person and on everyone else) how
## much of the way from her middle out to a weapon's tip is clear of the world: 1 when nothing is in the way
const HELD_GAP := 0.07
func _held_room(tip: Vector3) -> float:
	var a := Vector3(global_position.x, clampf(tip.y, global_position.y + 0.4, global_position.y + 1.9), global_position.z)
	var full := a.distance_to(tip)
	if full < 0.05:
		return 1.0
	var q := PhysicsRayQueryParameters3D.create(a, tip + (tip - a) / full * HELD_GAP, LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 1.0
	return clampf((a.distance_to(hit.position) - HELD_GAP) / full, 0.0, 1.0)

## a gun whose muzzle would be in a wall is turned up about its grip, as far as it takes to bring the muzzle back
## this side of the wall (up against one, the gun stands upright in front of her: the high ready), and drawn back
## towards her when the wall is nearer than the grip itself; it comes down and out again as she steps away. Returns
## how far it's turned (radians); _held_shift is how far it was moved.
const HELD_BODY := 0.13   # room a gun stood upright needs in front of its grip (its own depth)
func _gun_clear(grip: Vector3) -> float:
	var mz := _held_model.find_child("Muzzle", true, false) as Node3D if _held_model else null
	var want := 0.0
	var pull := 0.0
	var mid := Vector3(global_position.x, 0.0, global_position.z)
	var out := Vector3(grip.x - mid.x, 0.0, grip.z - mid.z)
	var near := out.length()
	out = out / near if near > 0.01 else forward()
	if mz and _held.visible:
		var tip := mz.global_position
		var room := _held_room(tip)
		if room < 1.0:
			var reach := Vector2(tip.x - mid.x, tip.z - mid.z).length() * room   # how far out the muzzle may be
			var gun_len := maxf(0.1, grip.distance_to(tip))
			pull = clampf(near + HELD_BODY - reach, 0.0, maxf(0.0, near - 0.12))
			# the gun's own tilt counts: carried, it points a little down, and so has further to turn
			var lie := tip - grip
			var tilt := atan2(lie.y, Vector2(lie.x, lie.z).length())
			want = maxf(0.0, acos(clampf((reach - (near - pull)) / gun_len, 0.0, 1.0)) - tilt)
	var dt := get_process_delta_time()
	_held_lift = move_toward(_held_lift, want, dt * (18.0 if want > _held_lift else 4.0))   # (up at once: you run at a wall at 8 m/s)
	_held_pull = move_toward(_held_pull, pull, dt * (5.0 if pull > _held_pull else 1.2))
	_held_shift = -out * _held_pull
	if _held_lift > 0.001 or _held_pull > 0.001:
		var tr := _held.global_transform
		var turn := Basis(tr.basis.x.normalized(), _held_lift)
		_held.global_transform = Transform3D(turn * tr.basis, grip + _held_shift + turn * (tr.origin - grip))
	return _held_lift

## The bat (30 Nov; Pete, 29 Nov: "running with the bat looks terrible"). The skeleton has no fingers, so the hand is
## turned onto the handle (HandIK grips): the handle runs through the palm and leaves the fist on the thumb side.
## - carried: on the right shoulder, the right hand in front of it on the handle, the tip up and back past the shoulder
## - fighting (just swung): up at the right shoulder in both hands, ready to swing again
## - swinging: the clip's two-handed swing; the bat leaves the fists, and the left hand is drawn onto the handle only
##   when the clip has it nearly there (it never reaches round her back for it)
## Whatever the pose, the bat is turned about the hands to stay out of her head.
const BAT_GRIP := 0.13       # the right palm this far up the handle from the bat's origin (the left hand 0.12 under it)
const BAT_HANDS := 0.12
const BAT_DIP := 0.34        # sin of the most the bat points down (20 degrees)
func _hold_bat(r: Vector3, l: Vector3, rw: Vector3, lw: Vector3) -> void:
	var g: Array = model.grip_axes()
	var hold: float = model.bat_hold()
	_bat_ready = move_toward(_bat_ready, 1.0 if model._combat > 0.0 else 0.0, get_process_delta_time() * 4.0)
	var mb := (model as Node3D).global_transform.basis.orthonormalized()
	var fw := mb.z
	var lf := mb.x
	var up := mb.y
	var sh: Vector3 = model.bone_world("RightArm")
	# the hold: where the right hand grips and the way the bat goes from it
	var rd := _bat_ready
	var grip := sh + fw * lerpf(0.2, 0.24, rd) - up * lerpf(0.2, 0.12, rd) + lf * lerpf(0.04, -0.02, rd)
	var hd := (up * lerpf(0.8, 0.85, rd) - fw * lerpf(0.45, 0.35, rd) - lf * lerpf(0.5, 0.6, rd)).normalized()
	# (11 Dec) its tip in a wall beside or behind her: the bat is stood up straighter, as far as it takes (the swing
	# itself still goes where the arms take it)
	var need := 0.0
	if hold > 0.5 and _held.visible:
		for k in [0.0, 0.35, 0.7, 1.0]:
			need = k
			var hk := hd.lerp(Vector3.UP, k).normalized()
			if _held_room(grip + hk * (WeaponModel.BAT_LEN - BAT_GRIP)) >= 1.0:
				break
	_held_lift = move_toward(_held_lift, need, get_process_delta_time() * (10.0 if need > _held_lift else 3.0))
	hd = hd.lerp(Vector3.UP, _held_lift).normalized()
	var side_out := Vector3(grip.x - global_position.x, 0.0, grip.z - global_position.z)
	if side_out.length() > 0.12:   # and drawn in a hand's width towards her, for the bat's own thickness
		grip -= side_out.normalized() * 0.1 * _held_lift
	# the swing: along the fists (both, while they're together on it)
	var sd: Vector3 = model.fist_dir(true)
	if rw.distance_to(lw) < 0.32:
		sd = ((model.fist_dir(true) as Vector3) + (model.fist_dir(false) as Vector3)).normalized()
	var dir := sd.lerp(hd, hold).normalized()
	var at := (r - sd * BAT_GRIP).lerp(grip - hd * BAT_GRIP, hold)
	dir = _bat_clear_head(at, dir)
	if dir.y < -BAT_DIP:   # never more than 20 degrees down: on the run the swing's arms (without its hips) aimed it at the ground
		var hz := Vector3(dir.x, 0.0, dir.z)
		hz = hz.normalized() if hz.length() > 0.05 else -fw   # straight down (the follow-through): out behind her
		dir = (hz * sqrt(1.0 - BAT_DIP * BAT_DIP) + Vector3.DOWN * BAT_DIP).normalized()
	_held.global_transform = Transform3D(_aim_basis(dir, g[1]) * Basis(Vector3.RIGHT, -BAT_TILT), at)
	# the hands: turned onto the handle (fingers across it, palms facing each other's way as on a real grip)
	var palm := CharacterModel.PALM
	var fr := (lf - hd * lf.dot(hd)).normalized()
	var fl := -fr
	var hold_l := grip - hd * BAT_HANDS
	var t_r := grip - fr * palm
	var t_l := hold_l - fl * palm
	# in the swing the left hand goes onto the handle only when the clip already has it close
	var on := at + dir * dir.dot(l - at)
	var u := dir.dot(l - at)
	var close := clampf(1.0 - (on.distance_to(l) - 0.06) / 0.12, 0.0, 1.0) * (1.0 if u > -0.12 and u < BAT_GRIP + 0.08 else 0.0)
	var w_hold := hold * rd
	var w_swing := (1.0 - hold) * close
	var wl := w_hold + w_swing
	if wl > 0.001:
		t_l = (t_l * w_hold + (lw + (on - l)) * w_swing) / wl
	model.hik.targets = [t_r, t_l]
	model.hik.weights = [hold, wl]
	model.hik.grips = [hd, hd if w_hold > 0.0 else Vector3.ZERO]
	model.hik.fingers = [fr, fl]

## the bat turned about the hands, as little as it takes, so that it doesn't go through her head
func _bat_clear_head(at: Vector3, dir: Vector3) -> Vector3:
	var hb: Array = model.head_ball()
	var c: Vector3 = hb[0]
	var need: float = float(hb[1]) + 0.05
	var to := c - at
	var along := to.dot(dir)
	if along <= 0.0 or along > WeaponModel.BAT_LEN:
		return dir
	var ang := dir.angle_to(to)
	# the hands right by her head (a follow-through): the bat at least square to the way to her head, pointing past it
	var want := asin(clampf(need / to.length(), 0.0, 1.0)) if to.length() > need else PI * 0.5
	if ang >= want:
		return dir
	var axis := to.cross(dir)
	if axis.length() < 0.0001:
		axis = to.cross(Vector3.UP)
	return dir.rotated(axis.normalized(), want - ang).normalized()

## (18 Dec, the review's C2) a held gun's basis tipped up about its grip by the last shot's kick (character_model.gd
## kick_tip; the chest rocks back with it there)
func _kicked(b: Basis, aim: Vector3) -> Basis:
	var tip: float = model.kick_tip()
	var ax := aim.cross(Vector3.UP)
	if tip <= 0.0 or ax.length() < 0.05:
		return b
	return Basis(ax.normalized(), tip) * b

## a basis whose -Z points along dir, kept as upright as it can be
func _aim_basis(dir: Vector3, up: Vector3) -> Basis:
	var u := up - dir * up.dot(dir)
	if u.length() < 0.05:
		u = Vector3.UP - dir * dir.y
		if u.length() < 0.05:
			u = Vector3.FORWARD
	return Basis.looking_at(dir, u.normalized())

## stairs and kerbs up to 0.55 m: if we ran into something low while walking, try the same move from 0.55 m higher
## people shove the loose things they run into (Pete, 27 Nov): it goes the way you were going, slower the heavier
## it is, pushed about three quarters of the way up so tall things topple over
func _push_loose(v: Vector3) -> void:
	if game == null:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null or rb.freeze:
			continue
		var n := c.get_normal()
		if n.y > 0.6:
			continue   # standing on it
		var dir := Vector3(-n.x, 0, -n.z).normalized()
		var sp := maxf(v.x * dir.x + v.z * dir.z, 0.0)
		if sp < 0.3:
			continue
		var target := sp * clampf(20.0 / rb.mass, 0.4, 0.9)
		var have := rb.linear_velocity.dot(dir)
		if have >= target:
			continue
		var h: float = rb.get_meta("h", 1.0)
		var at := c.get_position()
		at.y = minf(global_position.y + 0.9, rb.global_position.y + h * 0.25)
		game.knock(rb, dir * (target - have) * rb.mass * 0.5, at)

## Stepping up (Pete, 1 Dec: "very awkward and janky"; redone). When this frame's move would run into something no
## higher than STEP with standing room on top, the body goes up onto it before moving: lifted (as far as the headroom
## allows), carried forward and set down on whatever is there. It used to happen a frame late, after the slide against
## the kerb had already stopped you dead, so every step was a stop and a jolt; now you keep your speed. It works
## coming down from a jump too (feet just short of a ledge still make it). The view and the body's look ease up
## over about 0.2 s (_step_dy) instead of popping. True when it stepped.
func _step_ahead(motion: Vector3) -> bool:
	var dist := motion.length()
	if dist < 0.001:
		return false
	var t := global_transform
	var hit := KinematicCollision3D.new()
	if not test_move(t, motion, hit):
		return false   # nothing in the way
	if hit.get_normal().y > cos(floor_max_angle):
		return false   # a slope you can walk up: the slide does that
	var reach := hit.get_travel().length()   # how far off it still is
	var rise := STEP
	if test_move(t, Vector3.UP * STEP, hit):   # a low ceiling: as far up as there's room
		rise = hit.get_travel().y
		if rise < 0.05:
			return false
	t.origin.y += rise
	# (STEP_IN past where it touched: counted from the body's own place, a step met at the end of a frame's move left
	# the capsule hanging on the very edge, too steep to stand on, and the step came a frame late after a dead stop)
	var fwd := motion / dist * maxf(dist, reach + STEP_IN)
	if test_move(t, fwd, hit):
		return false   # still blocked up there: a wall, not a step
	t.origin += fwd
	if not test_move(t, Vector3.DOWN * (rise + 0.05), hit):
		return false   # nothing to stand on beyond it
	if hit.get_normal().y < cos(floor_max_angle):
		return false   # too steep to stand on
	var to := t.origin + hit.get_travel()
	var dy := to.y - global_position.y
	if dy < 0.03:
		return false
	global_position = to
	_step_dy = clampf(_step_dy - dy, -1.2, 0.6)
	return true

## (the Valley) the pull-up: pushing (wish) at a wall too steep to stand on whose top, with standing room, is no more
## than MANTLE_UP above the feet, the body goes up onto it as a step does (the view and the body's look ease up after
## it). True when it climbed.
func _mantle(wish: Vector3) -> bool:
	var dir := Vector3(wish.x, 0, wish.z).normalized()
	var t := global_transform
	var hit := KinematicCollision3D.new()
	if not test_move(t, dir * MANTLE_REACH, hit):
		return false   # nothing ahead
	if hit.get_collider() is CharacterBody3D:
		# (18 Dec) another player is not a ledge: a jump at someone in a bat fight pulled you up onto their head, where
		# neither could hit the other, and the two bots stood like that for the rest of the match
		return false
	var n := hit.get_normal()
	if n.y > cos(floor_max_angle) or Vector3(n.x, 0, n.z).normalized().dot(-dir) < 0.5:
		return false   # a slope you can walk, or a wall you're not facing
	var reach := hit.get_travel().length()
	var rise := MANTLE_UP
	if test_move(t, Vector3.UP * MANTLE_UP, hit):
		rise = hit.get_travel().y
		if rise < 0.3:
			return false
	t.origin.y += rise
	var fwd := dir * (reach + STEP_IN + 0.15)
	if test_move(t, fwd, hit):
		return false   # still a wall up there
	t.origin += fwd
	if not test_move(t, Vector3.DOWN * (rise + 0.05), hit):
		return false
	if hit.get_normal().y < cos(floor_max_angle) or hit.get_collider() is CharacterBody3D:
		return false
	var to := t.origin + hit.get_travel()
	var dy := to.y - global_position.y
	if dy < 0.2:
		return false
	global_position = to
	_step_dy = clampf(_step_dy - dy, -1.6, 0.6)
	mantles += 1
	return true

## Gliding round things (Pete, 8 Dec: "The game feels slightly janky, I kept getting stuck on rocks/boxes when running
## around so maybe we could implement a kind of thin, invisible barrier around the edges that pushes you along rather
## than getting stuck"). In place of a barrier round every rock and box (thousands of them, over two maps), the body
## does what one would: after the move, if something stopped most of it,
## - met at a slant: you carry on along it at nearly your speed (the slide alone kept only the part of the run along
##   it, so a rock met at 45° took off a third of your speed, and a jagged face stopped you dead);
## - met square on, with a way past it a short step to one side (an edge, a corner, a crate, a post): you're eased
##   that way, a little each frame, till you're round it, instead of running on the spot;
## - a wall with no way round within GLIDE_SIDE: you stop, as before.
## The angle is the face's as a whole (_face_normal), not the bump you touched: a rock's foot is all lumps, and one
## met head-on while running along the rock stopped you dead or cut you to a crawl. And the move along it rides over
## lumps up to GLIDE_LIFT high (_skim) and sets you back down, as a thin smooth skin over the rock's foot would.
## For bots too (they snagged the same). `glide` false turns it off (the checks, to compare).
const GLIDE_SIDE := 0.6          # how far to the side it looks for a way round
const GLIDE_SQUARE := 0.82       # cos ~35°: met more squarely than this, it's square on
const GLIDE_LIFT := 0.3          # lumps on a face up to this high are ridden over
const GLIDE_TURNS := [15, 30, 45, 60]   # met square on: how far off the run it'll veer to get by (degrees)
var glide := true
var glides := 0                  # (the checks) frames it eased you along or round

## the face in front as a whole: the rays' normals from a few heights and either side of where it touched, averaged
## (hn when too few of them meet it)
func _face_normal(hn: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var side := Vector3(hn.z, 0, -hn.x)
	var sum := Vector3.ZERO
	var hits := 0
	for h in [0.35, 0.9, 1.5]:
		for s in [-0.45, 0.0, 0.45]:
			var from: Vector3 = global_position + Vector3.UP * float(h) + side * float(s)
			var q := PhysicsRayQueryParameters3D.create(from, from - hn * (_shape.radius + 0.6))
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var n: Vector3 = hit.normal
			if n.y > cos(floor_max_angle) or Vector2(n.x, n.z).length() < 0.2:
				continue
			sum += Vector3(n.x, 0, n.z).normalized()
			hits += 1
	if hits < 3 or sum.length() < 0.5:
		return hn
	return sum.normalized()

## moves by `motion` (flat), over a lump in the way if it's no higher than GLIDE_LIFT, then back down onto what's
## there; the view eases over the rise (_step_dy). How far it got.
func _skim(motion: Vector3) -> float:
	var y0 := global_position.y
	if not test_move(global_transform, motion):
		global_position += motion
		return motion.length()
	var xf := global_transform
	var up := Vector3.UP * GLIDE_LIFT
	if not test_move(xf, up):
		xf.origin += up
		if not test_move(xf, motion):
			var was := global_position
			global_position = xf.origin + motion
			var down := move_and_collide(Vector3.DOWN * (GLIDE_LIFT + 0.05), false, safe_margin, true)
			if down == null or down.get_normal().y < cos(floor_max_angle):
				global_position = was   # (nothing to stand on over there: held up in a V between two faces)
			else:
				var dy := global_position.y - y0
				if dy > 0.03:
					_step_dy = clampf(_step_dy - dy, -1.2, 0.6)
				return motion.length()
	var c := move_and_collide(motion, false, safe_margin, true)
	return motion.length() if c == null else c.get_travel().length()

func _glide(before: Vector3, hv: Vector3, dt: float, target: Vector3) -> void:
	# (the run you're asking for: after a frame against a face the speed was already cut, and measured against that a
	# crawl along it looked like a clear run)
	if Vector2(target.x, target.z).length() > Vector2(hv.x, hv.z).length():
		hv = Vector3(target.x, 0, target.z)
	var want := Vector3(hv.x, 0, hv.z) * dt
	var wl := want.length()
	if wl < 1.5 * dt:
		return
	var got := global_position - before
	got.y = 0.0
	if got.length() > wl * 0.85:
		return
	# the most square-on thing it ran into
	var dir := want / wl
	var hn := Vector3.ZERO
	var into := 0.0
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y > cos(floor_max_angle):
			continue   # a floor or a slope it can walk
		var h := Vector3(n.x, 0, n.z)
		if h.length() < 0.2:
			continue   # a ceiling
		h = h.normalized()
		var d := -h.dot(dir)
		if d > into:
			into = d
			hn = h
	if into < 0.05:
		return
	var lost := wl - got.length()
	# the face as a whole: a lump met square on, on a rock you're running along, is still a rock met at a slant
	var hs := _face_normal(hn)
	if -hs.dot(dir) > 0.05:
		hn = hs
		into = -hs.dot(dir)
	var xf := global_transform
	xf.origin.y += 0.04   # (off the floor's skin, so the tests below don't meet the floor)
	if into < GLIDE_SQUARE:
		# at a slant: along it at nearly your speed (from a hair off it: pressed to it, a move along it meets it)
		var along := (dir - hn * dir.dot(hn)).normalized()
		var have := got.dot(along)
		var need := wl * (1.0 - 0.35 * into) - have
		if need > 0.001:
			if not test_move(global_transform, hn * 0.03):
				global_position += hn * 0.03
			if _skim(along * minf(need, lost)) > 0.001:
				glides += 1
				# and the speed kept along it (the slide had cut it to the part along the face)
				var keep := maxf(Vector3(velocity.x, 0, velocity.z).dot(along), Vector3(hv.x, 0, hv.z).length() * (1.0 - 0.35 * into))
				velocity.x = along.x * keep
				velocity.z = along.z * keep
		return
	# square on: a way round it within GLIDE_SIDE, the nearer side first. (Tested from a hair back off the face: pressed
	# against it, every move along it counted as running into it, so nothing was ever found and a crate's corner
	# stopped you dead.)
	var side := Vector3(dir.z, 0, -dir.x)
	var first := 1.0 if side.dot(hn) >= 0.0 else -1.0   # (the side the face leans away to)
	var back := hn * 0.06
	if test_move(xf, back):
		back = Vector3.ZERO   # (bumpy ground behind: tested from where it stands, and lifted below)
	xf.origin += back
	var lifted := xf
	lifted.origin.y += GLIDE_LIFT - 0.04
	var can_lift := not test_move(xf, Vector3.UP * (GLIDE_LIFT - 0.04))
	var tries: Array = [xf, lifted] if can_lift else [xf]   # on the ground, or over the lumps at its foot
	# first the smallest turn off the run that's clear for this frame's move and a little on (a lump at a rock's foot
	# facing you, a V between two rocks, a crate's corner): you veer that way, losing only what the turn costs
	var step := maxf(wl, 0.1)
	for deg in GLIDE_TURNS:
		for sg in [first, -first]:
			var d2 := dir.rotated(Vector3.UP, deg_to_rad(float(deg)) * float(sg))
			for t in tries:
				var t1: Transform3D = t
				if test_move(t1, d2 * step):
					continue
				t1.origin += d2 * step
				if test_move(t1, d2 * 0.3):
					continue
				global_position += back * 0.5
				var k := cos(deg_to_rad(float(deg)))
				_skim(d2 * maxf(lost, wl * 0.5) * k)
				glides += 1
				var sp := Vector3(hv.x, 0, hv.z).length() * k
				velocity.x = d2.x * sp
				velocity.z = d2.z * sp
				return
	# then a short step to one side, if straight on is clear from there
	for s in [0.15, 0.3, 0.45, GLIDE_SIDE]:
		for sg in [first, -first]:
			var off: Vector3 = side * float(s) * float(sg)
			var way := false
			for t in tries:
				var t1: Transform3D = t
				if test_move(t1, off):
					continue
				t1.origin += off
				if test_move(t1, dir * 0.45):
					continue
				way = true
				break
			if not way:
				continue
			global_position += back * 0.5
			_skim(side * float(sg) * minf(float(s), maxf(lost, wl * 0.6)))
			glides += 1
			# your speed kept (the slide had stopped it dead), so you're past the corner at a run, not from a standstill
			velocity.x = hv.x
			velocity.z = hv.z
			return

## Never held in a V (Pete, 8 Dec: "I also just got stuck in the lair and couldn't move on Valley"). Wedged between
## two rocks, or resting on an edge too steep to count as floor, the body isn't "on the floor", so it couldn't jump and
## couldn't walk out: the faces held it up and in. Resting like that (touching something, not falling) for PERCH_T
## counts as standing, so a jump works, and after PERCH_SLIP it's eased off the way the faces lean.
const PERCH_T := 0.1
const PERCH_SLIP := 0.3
var _perch_t := 0.0
var perches := 0   # (the checks) times it was eased off a perch
func _perch(before: Vector3, dt: float) -> void:
	if not glide or is_on_floor() or on_ladder or ride >= 0 or velocity.y > 0.5 or before.y - global_position.y > 0.01 or get_slide_collision_count() == 0:
		_perch_t = 0.0
		return
	var out := Vector3.ZERO
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y > 0.05:   # a face below or beside, leaning up: what it rests on
			out += Vector3(n.x, 0, n.z)
	if out == Vector3.ZERO:
		_perch_t = 0.0
		return
	_perch_t += dt
	if _perch_t > PERCH_SLIP:
		var push := out.normalized() * 0.04 if out.length() > 0.05 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized() * 0.04
		if not test_move(global_transform, push + Vector3.UP * 0.02):
			global_position += push + Vector3.UP * 0.02
		else:
			move_and_collide(push, false, safe_margin, true)
		perches += 1

## Never hung in the air (Pete, 9 Dec: "I got stuck inside dragons lair again in the corner by the door"). Jumping
## from a rock by the Fort cave's crack put your head right against the cave's ceiling in the corner, and Godot's
## physics then held the body there: every move down came back as a hit on the ceiling above (and, let down off that,
## on the wall beside), with no travel, so you hung in the air for good, falling at 100 m/s and not moving. Falling
## but not moving, touching things with nothing under you (no face leaning up: resting on one is _perch's): you're
## let down by hand, 3 cm a frame, wherever there's room.
var unhangs := 0   # (the checks)
func _unhang(before: Vector3) -> void:
	if is_on_floor() or velocity.y >= 0.0 or on_ladder or ride >= 0 or zip_ride or get_slide_collision_count() == 0:
		return
	if before.y - global_position.y > 0.005:
		return
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y > 0.05:
			return
	var was := global_position
	global_position = was + Vector3.DOWN * 0.03
	if _squeezed():
		global_position = was
		return
	unhangs += 1

## stepping down: walking off a kerb or a step, the floor snap drops the body in one frame; the view and the look
## follow over the same 0.2 s. (Not on slopes and stairs: only a drop steeper than you could walk down.)
func _ease_drop(before: Vector3, was_grounded: bool) -> void:
	if not was_grounded or not is_on_floor():
		return
	var d := before - global_position
	var drop := d.y - Vector2(d.x, d.z).length() * tan(minf(get_floor_angle(), 1.2))   # more than the floor's own slope
	if drop > 0.05:
		_step_dy = clampf(_step_dy + d.y, -1.2, 0.6)
