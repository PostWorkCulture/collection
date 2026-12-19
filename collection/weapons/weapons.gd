extends RefCounted
## Weapon stats for Collection, copied from the web game (1v1 collection-v1, GUNS table; damage values are final). The
## MP5, UMP and Vector take 1v1's current hip spread and the crossbow its current stats (Pete, 27 Nov: bring the SMGs
## and crossbow over); the SPAS-12 and the Rocket Launcher are 1v1's too (Pete, 2 Dec). The AUG, the Pistol and the
## Revolver are Pete's own models (4 Dec), so their numbers are ours, set against the others.
## dmg per hit on 100 HP players · head = headshot multiplier · rate = seconds between shots · spread / ads_spread in
## degrees · fall = full damage up to fall[0] m, down to 45% by fall[1] m · zoom = field of view while aiming ·
## kick = camera kick per shot · bloom = extra spread per shot (decays) · weight = movement multiplier while held.
##
## The guns' roles (15 Dec, the whole-game review's tier 1; these numbers are ours). Damage and fire rate are left as
## Pete set them on 10 Dec (the slower time to kill), so the roles are widened by the rest:
## - weight, how fast you run with it (the bat is 1.2), now goes by class. It ran from 1.03 to 1.12 in no order: the
##   launcher was the fastest gun to run with, the P90 and UMP the slowest. Now the light guns run (Sting 1.15, Vector
##   and Pistol 1.12, MP5 and Uzi 1.10, P90 1.08, UMP 1.06) and the long guns don't (AUG 1.05, M4 1.04, AKM and the
##   launcher 1.03). Never under 1.03, the slowest there was: the bots' jumps are measured at that.
## - the P90 is the steady one: aimed spread 0.45 (0.8), bloom 0.05 (0.08), full damage to 10 m and falling off by 28
##   (9 and 26). It had nothing an MP5 didn't do better.
## - (18 Dec, Pete: "guns - Yes", the review's P3: each gun a job) the SMGs win up close: the Vector, Uzi, P90, UMP and
##   Sting hit a little harder (MP5 0.50 s to down, Vector 0.50, Uzi 0.56, P90 0.54, Sting 0.58, UMP 0.67; the rifles
##   0.65-0.70), none under the half second Pete's slower time to kill (10 Dec) leaves; the rifles spread wider from the
##   hip (AKM 1.7°, M4 1.6°, AUG 1.3°; aimed as before), so they want aiming and range; the SPAS-12's one shot reaches
##   about 7 m, not 10 (full damage to 5 m); the crossbow reloads in 1.2 s, not 1.8 (still two bolts to down).
## The snipers are left alone (Sniper Splat!'s guns).

## Pete, 5 Dec: "Double the amount of ammo you get when you pick up a new weapon": every load below is twice what it was;
## and again on 10 Dec ("Double the amount of ammo you get when you pickup a weapon ... we need higher gun availability")
const AMMO := 80            # every gun pickup holds 80 bullets, no reload (was 40, 20 before 5 Dec)
const KEEP_AT := 10         # can't swap guns while the current one still has this many
const ADS_SPEED := 5.6 * 1.125   # walking speed while aiming (web: 5.6 x MOVE_MUL)
# the guns placed as pickups
# (Pete, 11 Dec: "Add a sniper from the 1v1 roster into the game as a pickup (same likelyhoood as an AR)": the HDR, as
# likely as the AKM or the M4, as every gun but the SMGs is)
const CO_GUNS: Array[String] = ["mp5", "uzi", "vector", "p90", "ump", "sting", "crossbow", "shotgun", "rocket", "aug", "pistol", "revolver", "akm", "m4", "sniper"]
const SMG_WEIGHT := 2.0     # each SMG is twice as likely as any other gun to be placed (Pete, 3 Dec): 75% SMGs, was 60%

## a gun for a pickup, SMGs weighted SMG_WEIGHT
static func random_gun() -> String:
	var total := 0.0
	for id in CO_GUNS:
		total += SMG_WEIGHT if SMG_IDS.has(id) else 1.0
	var r := randf() * total
	for id in CO_GUNS:
		r -= SMG_WEIGHT if SMG_IDS.has(id) else 1.0
		if r < 0.0:
			return id
	return CO_GUNS[0]

## (Kill Race, Pete 18 Dec: "find weapons at random") any gun of Star Hunt's pool, each as likely as the others
static func random_any() -> String:
	return CO_GUNS.pick_random()

## 1v1's six snipers (Pete, 11 Dec: Splat Snipers, "bring snipers over from 1v1"): the HDR, the Kar98 ("scout" in 1v1)
## and the four made for 1v1's own Snipers only (Reaper, Titan .50, Vanguard, Phantom). Only the HDR is in Collection's
## pool; in Splat Snipers every gun crate holds one of the six, each as likely (random_sniper). "rainbow" is that mode's
## rainbow sniper, from the golden crate at 1:00 (game/modes/splat_mode.gd).
const SNIPER_IDS: Array[String] = ["sniper", "scout", "reaper", "titan", "vanguard", "phantom"]
const RAINBOW := "rainbow"

static func random_sniper() -> String:
	return SNIPER_IDS.pick_random()

## anything that scopes and fires like a sniper (the six and the rainbow one)
static func is_sniper(id: String) -> bool:
	return id == RAINBOW or SNIPER_IDS.has(id)

const BOLTS := 8            # a crossbow pickup holds 8 bolts (Pete, 10 Dec: "maybe just 8 bolts and 8 rockets"; 40 for an hour)
# (Pete, 2 Dec: the launcher with 2 rockets; doubled 5 Dec and 10 Dec)
# (the HDR, 11 Dec: 10 rounds, near the bow's and the launcher's 8; ours, 1v1's magazine is 3 with reloads. The other
# snipers' (11 Dec) are ours too, about three of 1v1's magazines: Kar98 12, Reaper 8, Titan 12, Vanguard 20, Phantom 12;
# the rainbow sniper 5)
const FULL := {"crossbow": BOLTS, "shotgun": 32, "rocket": 8, "pistol": 48, "revolver": 24, "sniper": 10,
	"scout": 12, "reaper": 8, "titan": 12, "vanguard": 20, "phantom": 12, "rainbow": 5}
const UNIT := {"crossbow": "bolts", "shotgun": "shells", "rocket": "rockets", "sniper": "rounds",
	"scout": "rounds", "reaper": "rounds", "titan": "rounds", "vanguard": "rounds", "phantom": "rounds", "rainbow": "rounds"}

## what a fresh pickup of this gun holds
static func full(id: String) -> int:
	return int(FULL.get(id, AMMO))

## walking over another gun takes it by itself only once yours is down to less than this (an eighth of its load, as
## 10 of 80); with this many or more it's offered to swap (Pete, 10 Dec: the launcher's 8 rockets were always under 10,
## so it "just switched automatically when it should ask if I want to swap"). Launcher and crossbow: only when empty.
static func keep_at(id: String) -> int:
	return maxi(1, ceili(full(id) * float(KEEP_AT) / float(AMMO)))

## what its ammo is called ("20 bullets", "8 shells")
static func unit(id: String) -> String:
	return String(UNIT.get(id, "bullets"))

## Aiming down sights, by kind of gun (Pete, 2 Dec: "a better ADS aim that's slightly different for SMGs, shotguns
## and crossbow/rocket launcher"). time = seconds to aim (eased in and out); move = walking speed while aimed, against
## ADS_SPEED; look = look speed while aimed, against the usual 65%; sight = what's on the screen once aimed in first
## person: "optic" the SMGs' mini reflex sight (weapons/optic.gd), "dot" a small red dot on the pistols' iron
## sights, "ring" the shotgun's pellet ring, "rpg" the launcher's optic (the gun gives way to the lens); reticle =
## what the HUD draws in the optic's window ("dot" unless given; the crossbow's a red ring, Pete, 9 Dec: "a simple
## similar scope to smgs with 2x zoom and a circle instead of a dot"); zoom_x = a magnification in place of the gun's
## zoom field of view, so it holds at any field of view setting; raise = how far the gun swings up onto the eye; eye = how far in front of the eye its rear sight
## sits once aimed (fighter.gd SIGHT_EYE unless given: the pistols and the shotgun are held out further, so they're
## small on the screen and the view round the sights is clear; Pete, 6 Dec: "clean ads for the other weapons").
## release: hold fire to aim, let go to shoot (Pete, 2 Dec: the crossbow and the rocket launcher; 6 Dec: "Shotguns and
## crossbow and rocket should be hold then release to shoot"; the shotgun too until 10 Dec; the HDR, 11 Dec).
## hip_only: never aims; it fires the moment you pull (Pete, 10 Dec: "Shotguns should also be hipfire only, aiming is a
## nightmare!"; its ADS numbers are kept in case it comes back).
## aim_loaded: it only aims once reloaded (Pete, 10 Dec: the crossbow, its 1.8 s between bolts).
## scoped_only: (with release) letting go fires only once it's all the way up to the eye (the HDR: no hip shots).
## Every gun aims ultra fast (Pete, 3 Dec: "All ADSs should be ultra snappy/fast"; 9 Dec: "ultra quick", a touch
## quicker again); the heavier ones a touch slower. Coming down takes 60% of it (fighter.gd ADS_OUT).
const ADS := {
	"smg": {"time": 0.05, "move": 1.0, "look": 1.0, "sight": "optic", "raise": 0.012},
	"pistol": {"time": 0.05, "move": 1.0, "look": 1.0, "sight": "dot", "raise": 0.012, "eye": 0.2},
	"revolver": {"time": 0.05, "move": 1.0, "look": 1.0, "sight": "dot", "raise": 0.012, "eye": 0.2},
	"shotgun": {"time": 0.06, "move": 1.25, "look": 1.0, "sight": "ring", "raise": 0.018, "eye": 0.15, "hip_only": true},
	"crossbow": {"time": 0.06, "move": 0.85, "look": 0.7, "sight": "optic", "reticle": "ring", "zoom_x": 2.0, "raise": 0.015, "release": true, "aim_loaded": true},
	"rocket": {"time": 0.09, "move": 0.7, "look": 0.5, "sight": "rpg", "raise": 0.035, "release": true},
	# the HDR (11 Dec): "scope" is 1v1's sniper scope over the whole screen (the gun gives way to it, hud.gd
	# _draw_optic), 4x, the look slowed to match. Hold fire to scope in, let go to shoot, and never from the hip (Pete,
	# 11 Dec: "There should be no hip shot only hold and release to shoot for snipers"): let go before it's up and
	# nothing is fired
	"sniper": {"time": 0.1, "move": 0.6, "look": 0.35, "sight": "scope", "zoom_x": 4.0, "raise": 0.03, "release": true, "scoped_only": true},
	# the other snipers (11 Dec): the same scope and rule, each magnified as 1v1 zooms it against the HDR's 20° (Kar98
	# 34°, Reaper 18, Titan 22, Vanguard 44, Phantom 30); the light ones quicker to the eye and on the move
	"scout": {"time": 0.08, "move": 0.7, "look": 0.45, "sight": "scope", "zoom_x": 2.5, "raise": 0.03, "release": true, "scoped_only": true},
	"reaper": {"time": 0.12, "move": 0.55, "look": 0.3, "sight": "scope", "zoom_x": 4.5, "raise": 0.03, "release": true, "scoped_only": true},
	"titan": {"time": 0.11, "move": 0.55, "look": 0.35, "sight": "scope", "zoom_x": 3.5, "raise": 0.035, "release": true, "scoped_only": true},
	"vanguard": {"time": 0.07, "move": 0.75, "look": 0.5, "sight": "scope", "zoom_x": 2.0, "raise": 0.028, "release": true, "scoped_only": true},
	"phantom": {"time": 0.08, "move": 0.7, "look": 0.42, "sight": "scope", "zoom_x": 3.0, "raise": 0.03, "release": true, "scoped_only": true},
	"rainbow": {"time": 0.1, "move": 0.6, "look": 0.35, "sight": "scope", "zoom_x": 4.0, "raise": 0.03, "release": true, "scoped_only": true},
}

static func ads(id: String) -> Dictionary:
	return ADS.get(id, ADS["smg"])

## the guns that wear the mini reflex sight (Pete, 3 Dec: "a simple ADS scope for SMGs"; weapons/optic.gd)
const SMG_IDS := ["mp5", "uzi", "vector", "p90", "ump", "sting"]

## the guns that wear it: the SMGs, the AUG in place of its own scope (Pete, 4 Dec: "Use the standard smg scope") and
## the crossbow in place of its dark lens (Pete, 9 Dec)
const OPTIC_IDS := ["mp5", "uzi", "vector", "p90", "ump", "sting", "aug", "crossbow", "akm", "m4"]

## one pistol in the right hand, the left steadying it
const PISTOL_IDS := ["pistol", "revolver"]

## fires when the trigger is let go (the shotgun, the bow and the launcher), not when it's pulled
static func on_release(id: String) -> bool:
	return ads(id).get("release", false)

const STATS := {
	"fists": {"name": "Fists", "melee": true, "dmg": 34.0, "head": 1.0, "rate": 0.36, "reach": 2.7, "arc": 1.15, "lunge": 3.0, "knock": 5.0, "zoom": 62.0},
	# (Pete, 10 Dec: "Made it 4 hits with the bat except the special gold one") 25 a hit, 4 to down (was 50, 2); the
	# gold bat's double (fighter.gd GOLD_BAT) keeps it at 2
	"bat": {"name": "Bat", "melee": true, "dmg": 25.0, "head": 1.0, "rate": 0.55, "reach": 3.6, "arc": 1.2, "lunge": 5.0, "knock": 9.0, "zoom": 62.0},
	# (Pete, 10 Dec: "Feels like the ttk is too fast", then "Ok let's change smgs and rifles and spas") every SMG and
	# rifle hits about 40% softer (was MP5 16, Uzi 18, Vector 14, P90 15, UMP 18, Sting 8, AUG 21, AKM 30, M4 28), so a
	# body-shot down takes 0.5-0.85 s up close instead of 0.3-0.5; the SPAS-12's pellets 13 -> 12, so one pump downs only
	# with all nine in (right up close). Fire rates, the pistols, crossbow and launcher unchanged.
	# (15 Dec) each SMG and the AUG has a shot of its own (audio/sfx/shot_<id>.mp3, tools/sfx_synth); all seven played
	# 1v1's smgnova.mp3 at seven pitches before
	# (16 Dec) the MP5's and Vector's aimed spread under their hip spread (0.9 and 0.8 were wider: only the hip was halved, 27 Nov)
	"mp5": {"name": "MP5", "dmg": 10.0, "head": 1.6, "rate": 0.055, "spread": 0.8, "ads_spread": 0.7, "fall": [8.0, 26.0], "zoom": 48.0, "kick": 0.006, "bloom": 0.13, "weight": 1.10, "sound": ["shot_mp5", 1.0], "color": "#a05ad6"},
	"uzi": {"name": "Uzi", "dmg": 12.0, "head": 1.7, "rate": 0.07, "spread": 1.5, "ads_spread": 0.75, "fall": [10.0, 30.0], "zoom": 60.0, "kick": 0.007, "bloom": 0.095, "weight": 1.10, "sound": ["shot_uzi", 1.0], "color": "#ffd21f"},
	"vector": {"name": "Vector", "dmg": 9.0, "head": 1.6, "rate": 0.045, "spread": 0.75, "ads_spread": 0.65, "fall": [7.0, 22.0], "zoom": 50.0, "kick": 0.004, "bloom": 0.17, "weight": 1.12, "sound": ["shot_vector", 1.0], "color": "#ff2e88"},
	"p90": {"name": "P90", "dmg": 10.0, "head": 1.5, "rate": 0.06, "spread": 1.0, "ads_spread": 0.45, "fall": [10.0, 28.0], "zoom": 46.0, "kick": 0.006, "bloom": 0.05, "weight": 1.08, "sound": ["shot_p90", 1.0], "color": "#3ddc84"},
	"ump": {"name": "UMP", "dmg": 13.0, "head": 1.6, "rate": 0.095, "spread": 0.75, "ads_spread": 0.35, "fall": [20.0, 48.0], "zoom": 40.0, "kick": 0.007, "bloom": 0.1, "weight": 1.06, "sound": ["shot_ump", 1.0], "color": "#2f6bff"},
	"sting": {"name": "Sting", "dmg": 6.0, "head": 1.5, "rate": 0.036, "spread": 1.1, "ads_spread": 0.8, "fall": [6.0, 18.0], "zoom": 64.0, "kick": 0.004, "bloom": 0.12, "weight": 1.15, "swap": 0.2, "sound": ["shot_sting", 1.0], "color": "#13c7b6"},
	# the crossbow (1v1's current GUNS table): a silent high-velocity bolt, 2x headshot, one shot then its 1.8 s reload
	# (Pete, 7 Dec: "Crossbow should be 2 hits to down", no one-shot headshots: head x2 -> x1.15, 95, so always two bolts)
	"crossbow": {"name": "Crossbow", "proj": true, "semi": true, "dmg": 83.0, "head": 1.15, "rate": 1.2, "spread": 0.6, "ads_spread": 0.0, "speed": 200.0, "grav": 1.5, "zoom": 40.0, "kick": 0.03, "bloom": 0.0, "weight": 1.06, "sound": ["crossbow", 1.0], "color": "#1fd655"},
	# Pete's three (4 Dec). The AUG: a rifle between the SMGs and the crossbow, slower and steadier than an SMG, hitting
	# harder and further (8 body shots since 10 Dec, 5 before; 130 a second against the MP5's 182). The Pistol: a hand cannon, 3 body shots or
	# a head and a body, 12 rounds. The Revolver: 2 body shots or one to the head inside 14 m, slow, 6 rounds.
	"aug": {"name": "AUG", "dmg": 13.0, "head": 1.7, "rate": 0.1, "spread": 1.3, "ads_spread": 0.25, "fall": [24.0, 55.0], "zoom": 38.0, "kick": 0.008, "bloom": 0.09, "weight": 1.05, "sound": ["shot_aug", 1.0], "color": "#d92a2a"},
	"pistol": {"name": "Pistol", "dmg": 38.0, "head": 1.8, "rate": 0.26, "spread": 1.2, "ads_spread": 0.5, "fall": [12.0, 32.0], "zoom": 66.0, "kick": 0.022, "bloom": 0.3, "weight": 1.12, "sound": ["pistol_shot", 1.0], "color": "#c86bff"},
	# (hold to fire like the SMGs and the Pistol, Pete, 9 Dec: "pistols should fire same as smgs"; one shot a pull before)
	"revolver": {"name": "Revolver", "dmg": 50.0, "head": 2.0, "rate": 0.5, "spread": 1.0, "ads_spread": 0.3, "fall": [14.0, 36.0], "zoom": 62.0, "kick": 0.035, "bloom": 0.45, "weight": 1.1, "sound": ["revolver_shot", 1.0], "color": "#f2b01e"},
	# 1v1's two rifles (Pete, 10 Dec: "add M4 and AKM into the mix"): damage, rate, aimed spread, range and zoom from
	# collection-v1, the hip spread 1v1's current one (as for the SMGs). The AKM hits hardest and keeps it furthest
	# (6 body shots since 10 Dec, 4 before; 129 a second), kicking hardest; the M4 fires a touch faster with lighter hits
	# (6 body shots, 131 a second), steadier. Both wear the SMGs' mini reflex sight, as the AUG does.
	"akm": {"name": "AKM", "dmg": 18.0, "head": 1.8, "rate": 0.14, "spread": 1.7, "ads_spread": 0.25, "fall": [55.0, 130.0], "zoom": 34.0, "kick": 0.014, "bloom": 0.1, "weight": 1.03, "sound": ["akm", 1.0], "color": "#f08a24"},
	"m4": {"name": "M4", "dmg": 17.0, "head": 1.8, "rate": 0.13, "spread": 1.6, "ads_spread": 0.2, "fall": [45.0, 110.0], "zoom": 33.0, "kick": 0.009, "bloom": 0.08, "weight": 1.04, "sound": ["m4", 1.0], "color": "#ffc23d"},
	# 1v1's SPAS-12 (Pete, 2 Dec): 9 pellets of 13, one pump a pull; no reloads here, so its 0.8 s pump is the gap
	"shotgun": {"name": "SPAS-12", "semi": true, "pellets": 9, "dmg": 12.0, "head": 1.3, "rate": 0.8, "spread": 2.4, "ads_spread": 1.8, "fall": [5.0, 20.0], "zoom": 58.0, "kick": 0.05, "bloom": 0.0, "weight": 1.07, "sound": ["spas", 1.0], "color": "#e85d22"},
	# 1v1's launcher (Pete, 2 Dec: "with 2 rockets"): a rocket that speeds up from 30 to 58 m/s; a direct hit 125, the
	# blast up to 68 over 6 m (yourself included; Pete, 8 Dec: "increase ... the blast from rockets", was 4.5 m);
	# 1.6 s between the two
	"rocket": {"name": "Rocket Launcher", "proj": true, "semi": true, "dmg": 68.0, "direct": 125.0, "radius": 6.0, "head": 1.0, "rate": 1.6, "spread": 0.35, "ads_spread": 0.0, "speed": 30.0, "max_speed": 58.0, "accel": 90.0, "zoom": 26.0, "kick": 0.07, "bloom": 0.0, "weight": 1.03, "sound": ["rpg", 1.0], "color": "#3bb54a"},
	# 1v1's sniper, the HDR (Pete, 11 Dec: "Add a sniper from the 1v1 roster"): collection-v1's numbers. 90 a hit and x2
	# to the head, so two body shots down and one to the head does; no falloff; one shot a pull, 1.3 s between (its
	# bolt); 5 degrees from the hip, dead on through the scope. Its own shot sound (audio/sfx/hdr.mp3)
	"sniper": {"name": "HDR", "semi": true, "dmg": 90.0, "head": 2.0, "rate": 1.3, "spread": 5.0, "ads_spread": 0.0, "zoom": 20.0, "kick": 0.06, "bloom": 0.0, "weight": 1.05, "sound": ["hdr", 1.0], "color": "#3d6b46"},
	# 1v1's other five snipers (Pete, 11 Dec, for Splat Snipers): collection-v1's numbers and shot sounds (its "hdr" and
	# "kar" at its pitches). The Kar98: a quick light bolt, 2 body or 1 head. The Reaper: one body shot downs, 1.6 s
	# between. The Titan .50: semi-auto, two quick body shots, a huge kick. The Vanguard: a marksman rifle, fast
	# follow-ups, 3 body or 1 head. The Phantom: suppressed, quiet, 2 body or 1 head.
	"scout": {"name": "Kar98", "semi": true, "dmg": 68.0, "head": 2.2, "rate": 0.7, "spread": 3.5, "ads_spread": 0.15, "fall": [30.0, 80.0], "zoom": 34.0, "kick": 0.04, "bloom": 0.0, "weight": 1.03, "sound": ["kar", 1.0], "color": "#f2f4f7"},
	"reaper": {"name": "Reaper", "semi": true, "dmg": 100.0, "head": 2.0, "rate": 1.6, "spread": 6.0, "ads_spread": 0.0, "zoom": 18.0, "kick": 0.07, "bloom": 0.0, "weight": 1.06, "sound": ["hdr", 0.86], "color": "#3e4a3a"},
	"titan": {"name": "Titan .50", "semi": true, "dmg": 70.0, "head": 2.0, "rate": 0.55, "spread": 6.0, "ads_spread": 0.1, "zoom": 22.0, "kick": 0.12, "bloom": 0.0, "weight": 1.08, "sound": ["hdr", 1.12], "color": "#4a4e56"},
	"vanguard": {"name": "Vanguard", "semi": true, "dmg": 45.0, "head": 2.3, "rate": 0.28, "spread": 3.0, "ads_spread": 0.2, "fall": [45.0, 110.0], "zoom": 44.0, "kick": 0.035, "bloom": 0.0, "weight": 1.04, "sound": ["kar", 1.18], "color": "#c49a3e"},
	"phantom": {"name": "Phantom", "semi": true, "silent": true, "dmg": 58.0, "head": 2.2, "rate": 0.75, "spread": 4.0, "ads_spread": 0.1, "fall": [40.0, 100.0], "zoom": 30.0, "kick": 0.04, "bloom": 0.0, "weight": 1.03, "sound": ["kar", 1.45], "color": "#1b1c22"},
	# Splat Snipers' rainbow sniper (Pete, 11 Dec): one body hit downs, a quicker bolt than the Reaper's, 5 rounds; the
	# HDR's model in gold, its paint a new colour every shot
	"rainbow": {"name": "Rainbow Sniper", "semi": true, "dmg": 100.0, "head": 2.0, "rate": 0.9, "spread": 5.0, "ads_spread": 0.0, "zoom": 20.0, "kick": 0.06, "bloom": 0.0, "weight": 1.05, "sound": ["hdr", 1.25], "color": "#ffd23f"},
}

## How each gun kicks (AAA phase 2), on top of its web stats. All angles in radians, per shot, for you (bots aim their
## own way). climb = how far the aim rises (kick above); side = a steady drift sideways (+ right), jit = random
## sideways; punch = a jolt of the view that springs back; back / rise = the gun in your hands kicking back (m) and
## tipping up. 65% of the climb comes back down by itself
## once you stop firing. Aiming takes 40% off. Each gun reads as itself: the MP5 climbs steadily with a slight pull
## right, the Uzi jumps about, the Vector barely moves but chatters, the P90 is smooth with a slight pull left, the UMP
## is a heavy slow thump, the Sting a fast buzz, the pistols a big jolt, the crossbow one hard kick.
const RECOIL := {
	"mp5": {"side": 0.0012, "jit": 0.0016, "punch": 0.006, "back": 0.03, "rise": 0.05},
	"uzi": {"side": 0.0, "jit": 0.0045, "punch": 0.009, "back": 0.035, "rise": 0.07},
	"vector": {"side": 0.0004, "jit": 0.0012, "punch": 0.004, "back": 0.022, "rise": 0.03},
	"p90": {"side": -0.0009, "jit": 0.0012, "punch": 0.005, "back": 0.025, "rise": 0.04},
	"ump": {"side": 0.0, "jit": 0.002, "punch": 0.011, "back": 0.045, "rise": 0.08},
	"sting": {"side": 0.0, "jit": 0.0022, "punch": 0.004, "back": 0.018, "rise": 0.03},
	"crossbow": {"side": 0.0, "jit": 0.0, "punch": 0.03, "back": 0.08, "rise": 0.2},
	"shotgun": {"side": 0.0, "jit": 0.006, "punch": 0.045, "back": 0.1, "rise": 0.28},
	"rocket": {"side": 0.0, "jit": 0.004, "punch": 0.05, "back": 0.14, "rise": 0.12},
	"aug": {"side": 0.0006, "jit": 0.0012, "punch": 0.008, "back": 0.035, "rise": 0.05},
	"pistol": {"side": 0.0, "jit": 0.003, "punch": 0.02, "back": 0.06, "rise": 0.2},
	"revolver": {"side": 0.0, "jit": 0.003, "punch": 0.03, "back": 0.07, "rise": 0.3},
	"akm": {"side": 0.0008, "jit": 0.002, "punch": 0.012, "back": 0.045, "rise": 0.08},
	"m4": {"side": 0.0005, "jit": 0.0014, "punch": 0.008, "back": 0.035, "rise": 0.05},
	"sniper": {"side": 0.0, "jit": 0.002, "punch": 0.035, "back": 0.09, "rise": 0.22},   # one hard shove, like the bow
	"scout": {"side": 0.0, "jit": 0.002, "punch": 0.026, "back": 0.07, "rise": 0.17},
	"reaper": {"side": 0.0, "jit": 0.002, "punch": 0.042, "back": 0.1, "rise": 0.25},
	"titan": {"side": 0.0, "jit": 0.004, "punch": 0.06, "back": 0.13, "rise": 0.32},   # 1v1: "huge kick"
	"vanguard": {"side": 0.0, "jit": 0.0016, "punch": 0.018, "back": 0.05, "rise": 0.12},
	"phantom": {"side": 0.0, "jit": 0.0016, "punch": 0.022, "back": 0.06, "rise": 0.15},
	"rainbow": {"side": 0.0, "jit": 0.002, "punch": 0.035, "back": 0.09, "rise": 0.22},
}

static func recoil(id: String) -> Dictionary:
	return RECOIL.get(id, {"side": 0.0, "jit": 0.0, "punch": 0.0, "back": 0.03, "rise": 0.04})

static func stat(id: String) -> Dictionary:
	return STATS.get(id, STATS["fists"])

static func is_melee(id: String) -> bool:
	return stat(id).get("melee", false)

## damage multiplier for range: full up to fall[0], 45% from fall[1] on
static func falloff(id: String, dist: float) -> float:
	var g := stat(id)
	if not g.has("fall"):
		return 1.0
	var f: Array = g.fall
	if dist <= f[0]:
		return 1.0
	if dist >= f[1]:
		return 0.45
	return lerp(1.0, 0.45, (dist - f[0]) / (f[1] - f[0]))

## a random direction inside a cone of `deg` degrees around d (same maths as the web game's spreadDir)
static func spread_dir(d: Vector3, deg: float) -> Vector3:
	if deg <= 0.0:
		return d
	var a := deg_to_rad(deg) * sqrt(randf())
	var t := randf() * TAU
	var up := Vector3.RIGHT if absf(d.y) > 0.95 else Vector3.UP
	var u := d.cross(up).normalized()
	var v := d.cross(u)
	return (d * cos(a) + u * sin(a) * cos(t) + v * sin(a) * sin(t)).normalized()
