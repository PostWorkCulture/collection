extends RefCounted
## Plays the web game's own sound files (audio/sfx/) from where they happen (phase 2), mixed and placed in the house
## (phase 5):
## - Buses: Weapons (guns, punches, bat), SFX (everything else), Music, Voice, each with its own volume setting,
##   plus three echo buses (Hall, Room, Soft) that the rooms send to.
## - Through walls: before a sound plays, a ray from your ears to it checks what's in between; behind one wall it's
##   quieter and duller, behind two (or a floor) more so, so you can tell "next door" from "upstairs".
## - Room echo: each room is an audio area that sends a share of every sound inside it to its echo bus (set up by
##   the match from the floor plan): the grand hall rings, ground-floor rooms have some echo, upstairs is soft,
##   outside is dry.
## - The mix (15 Dec, the review's tier 1): the looping beds (fire, fountains, waterfall, mill, surf, the vacuum, a
##   zip's ride) play on their own Beds bus, which sends to SFX (so the Effects volume still sets them) and ducks
##   under gunfire: a compressor keyed from the Weapons bus takes up to about 9 dB off them while guns are loud near
##   you and lets them back over half a second. The Music bus (the heartbeat, the Mansion's decks) gives way the same
##   way, less: up to about 4 dB. A limiter on the Master holds the whole mix under 0 dB, so a rocket over a burst
##   over the alarm can't clip.

const DIR := "res://audio/sfx/"
const WEAPON_SOUNDS := ["smgnova", "shot_mp5", "shot_uzi", "shot_vector", "shot_p90", "shot_ump", "shot_sting", "shot_aug", "pistol", "pistol_shot", "revolver_shot", "akm", "m4", "hdr", "kar", "spas", "rpg", "crossbow", "paint_shot", "fistwhoosh", "fisthit", "batswing", "swordhit", "dry", "swap"]
## (15 Dec) 1v1's files that were far quieter than the rest, as measured held down at their fire rate (the loudest
## 400 ms, EBU R128): the HDR -23.3 LUFS and the Kar98 -25.6, under every pistol (-14.5) and SMG (-17); the M4 -20.8
## against the AKM's -16.8. The files are left as they are; this many dB is added when one plays. (18 Dec, the review's
## B3) the bat's hit, swordhit.mp3, peaks at +3.6 dBFS, so every bat hit at full volume set off the Master's limiter
## and the whole mix dipped: 6 dB off it.
const TRIM_DB := {"hdr": 9.0, "kar": 9.0, "m4": 4.0, "swordhit": -6.0}
const BUSES := ["Weapons", "SFX", "Music", "Voice"]
const AREA_LAYER := 1 << 5          # the room echo areas live on their own physics layer
const BEDS := "Beds"                # the looping beds' bus (looping())
const HEART := "Heartbeat"          # (18 Dec, the review's S9) the endgame heartbeat's own bus, under the Effects volume
## sounds played from another's file under their own name (counted and captioned as themselves): (18 Dec, the review's
## S4) Sniper Splat!'s paint landing is 1v1's splash.mp3, played higher and shorter by paint/paint.gd
const ALIAS := {"paint_splat": "splash"}
const DUCK := {"threshold": -22.0, "ratio": 2.5, "attack_us": 15000.0, "release_ms": 500.0}   # Beds, keyed from Weapons (-24 and 3 took 11.5 dB off with your own MP5 held: too much)
const MUSIC_DUCK := {"threshold": -20.0, "ratio": 1.6, "attack_us": 20000.0, "release_ms": 700.0}   # Music, the same way
const CEILING_DB := -0.8            # the Master limiter's

static var _streams := {}
static var listener := Callable()   # told of every sound played (name, where, range): the subtitles, ui/captions.gd
static var _setup_done := false
static var played := {}             # name -> times played (the checks)
static var gongs := {}              # (the checks) gong kind -> times struck
## (18 Dec, the review's S3) one gong told 14 kinds of news apart only by the feed. Now each kind has its strikes (one,
## two or three), the gap between them, its pitch and its own caption ("gong_" + kind in ui/captions.gd):
## kind -> [strikes, gap s, pitch]. Low and slow is an ending, high and single is a nudge, two is a warning.
const GONGS := {
	"minute": [2, 0.5, 1.0],       # a minute left (every timed mode)
	"overtime": [3, 0.32, 0.92],   # a tie at 0:00
	"marked": [1, 0.0, 1.12],      # someone reached 8 stars
	"shop": [1, 0.0, 1.3],         # the shop moved
	"hill": [1, 0.0, 1.3],         # the Hill moved (King of the Hill)
	"win": [3, 0.6, 0.78],         # the match is won on time
	"round": [1, 0.0, 1.0],        # a round starts (Hide & Seek)
	"round_end": [2, 0.55, 0.85],  # a round ends (Hide & Seek)
	"jail": [2, 0.22, 1.2],        # the jail broken open (Hide & Seek)
	"crate": [2, 0.3, 1.42],       # the golden crate is out (Sniper Splat!)
	"frenzy": [3, 0.2, 1.25],      # the last 30 s count double (Kill Race)
	"rampage": [2, 0.18, 0.8],     # a streak of 8 (Kill Race)
}

## make the buses once (they aren't in a project file, so the open editor can't lose them)
static func setup() -> void:
	if _setup_done:
		return
	_setup_done = true
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for e in [["Hall", 0.85, 0.35, 0.55], ["Room", 0.45, 0.5, 0.35], ["Soft", 0.2, 0.75, 0.2]]:
		if AudioServer.get_bus_index(e[0]) < 0:
			AudioServer.add_bus()
			var j := AudioServer.bus_count - 1
			AudioServer.set_bus_name(j, e[0])
			AudioServer.set_bus_send(j, "SFX")
			var rv := AudioEffectReverb.new()
			rv.room_size = e[1]
			rv.damping = e[2]
			rv.wet = e[3]
			rv.dry = 0.0
			rv.spread = 0.8
			AudioServer.add_bus_effect(j, rv)
	if AudioServer.get_bus_index(BEDS) < 0:   # (15 Dec) the beds, ducked under the guns
		AudioServer.add_bus()
		var bi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, BEDS)
		AudioServer.set_bus_send(bi, "SFX")
		var duck := AudioEffectCompressor.new()
		duck.threshold = DUCK.threshold
		duck.ratio = DUCK.ratio
		duck.attack_us = DUCK.attack_us
		duck.release_ms = DUCK.release_ms
		duck.sidechain = "Weapons"
		AudioServer.add_bus_effect(bi, duck)
	if AudioServer.get_bus_index(HEART) < 0:   # (18 Dec) not the Music bus: music off kept it quiet, gunfire ducked it
		AudioServer.add_bus()
		var hi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(hi, HEART)
		AudioServer.set_bus_send(hi, "SFX")
	var mi := AudioServer.get_bus_index("Music")
	var music_ducked := false
	for fx in AudioServer.get_bus_effect_count(mi):
		if AudioServer.get_bus_effect(mi, fx) is AudioEffectCompressor:
			music_ducked = true
	if not music_ducked:
		var md := AudioEffectCompressor.new()
		md.threshold = MUSIC_DUCK.threshold
		md.ratio = MUSIC_DUCK.ratio
		md.attack_us = MUSIC_DUCK.attack_us
		md.release_ms = MUSIC_DUCK.release_ms
		md.sidechain = "Weapons"
		AudioServer.add_bus_effect(mi, md)
	var has_limit := false   # (15 Dec) and a limiter on the whole mix
	for fx in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, fx) is AudioEffectHardLimiter:
			has_limit = true
	if not has_limit:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(0, lim)
	# (12 Dec) a stun dulls the guns and everything else while your ears ring: a low-pass on each, off till muffle()
	for b in ["Weapons", "SFX"]:
		var k := AudioServer.get_bus_index(b)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(k, lp)
		var at := AudioServer.get_bus_effect_count(k) - 1
		AudioServer.set_bus_effect_enabled(k, at, false)
		_muffles.append([b, at, lp])
	apply_volumes()

static var _muffles: Array = []   # [bus, effect index, AudioEffectLowPassFilter]
static var _muffle_k := 0.0

## how dull the game's sounds are, 0 (clear) to 1 (stunned: only the lows through, about 650 Hz); the music and the
## stun's own ear-ring (played on Master) are left alone. The player's fighter sets it each tick (fighter.gd)
static func muffle(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if k > 0.0:
		setup()
	if k == _muffle_k or (k > 0.0 and absf(k - _muffle_k) < 0.01):
		return
	_muffle_k = k
	for e in _muffles:
		var i := AudioServer.get_bus_index(e[0])
		if i < 0 or int(e[1]) >= AudioServer.get_bus_effect_count(i):
			continue
		(e[2] as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(650.0 / 20000.0, k)
		AudioServer.set_bus_effect_enabled(i, int(e[1]), k > 0.0)

## volume settings are 0-10 (10% steps)
static func apply_volumes() -> void:
	var st: Node = Engine.get_main_loop().root.get_node_or_null("Settings")
	if st == null:
		return
	var vols := {"Master": st.vol_master, "Weapons": st.vol_weapons, "SFX": st.vol_sfx, "Music": st.vol_music, "Voice": st.vol_voice}
	for b in vols:
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			var v: float = clampf(float(vols[b]) / 10.0, 0.0, 1.0)
			AudioServer.set_bus_volume_db(i, linear_to_db(v) if v > 0.0 else -80.0)
			AudioServer.set_bus_mute(i, v <= 0.0)

static func _stream(name: String) -> AudioStream:
	if _streams.has(name):
		return _streams[name]
	var path := name if name.begins_with("res://") else DIR + name + ".mp3"
	if not name.begins_with("res://") and not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		path = DIR + name + ".ogg"   # (the ambient loops, 7 Dec: an mp3 starts with a gap you'd hear each time round)
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	elif FileAccess.file_exists(path):   # not imported yet (new file, editor closed): read the file directly
		s = AudioStreamOggVorbis.load_from_file(path) if path.ends_with(".ogg") else AudioStreamMP3.load_from_file(path)
	_streams[name] = s
	return s

## load every sound now (under the loading screen) so none is read from disk mid-match (AAA phase 8: 2-4 ms each)
static func preload_all() -> void:
	var names := {}
	for f in ResourceLoader.list_directory(DIR):
		if f.ends_with(".mp3") or f.ends_with(".ogg"):
			names[f.get_basename()] = true
	for f in DirAccess.get_files_at(DIR):   # (a fresh file the editor hasn't imported yet)
		if f.ends_with(".mp3") or f.ends_with(".ogg"):
			names[f.get_basename()] = true
	for n in names:
		_stream(n)

## how many solid things are between your ears and the sound (0, 1 or 2+), and whether a floor is one of them
static func _occlusion(world: Node, pos: Vector3) -> Array:
	var cam := world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
	if cam == null or not world is Node3D:
		return [0, false]
	var space := (world as Node3D).get_world_3d().direct_space_state
	var from := cam.global_position
	var walls := 0
	var floor := false
	var exclude: Array[RID] = []
	for k in 2:
		var q := PhysicsRayQueryParameters3D.create(from, pos, 1, exclude)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		walls += 1
		if absf(hit.normal.y) > 0.7:
			floor = true
		exclude.append(hit.rid)
	return [walls, floor]

## play `name` at `pos`; range = distance where it fades out, rate = pitch, jitter = random pitch spread; unit = the
## distance it's at full volume within (0: range × 0.18; a gunshot keeps a 45 m range's while it carries further).
## Returns the player (freed when it ends), so a long sound can be stopped: the shop's cash-in
static func play(world: Node, name: String, pos: Vector3, vol_db := 0.0, rate := 1.0, range := 30.0, jitter := 0.0, unit := 0.0) -> AudioStreamPlayer3D:
	var s := _stream(ALIAS.get(name, name))
	if s == null or world == null or not world.is_inside_tree():
		return null
	played[name] = int(played.get(name, 0)) + 1
	if listener.is_valid():
		listener.call(name, pos, range)
	setup()
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "Weapons" if WEAPON_SOUNDS.has(name) else "SFX"
	p.volume_db = vol_db + float(TRIM_DB.get(name, 0.0))
	p.pitch_scale = maxf(0.1, rate + (randf() - 0.5) * 2.0 * jitter)
	p.max_distance = range
	p.unit_size = unit if unit > 0.0 else range * 0.18
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.area_mask = AREA_LAYER
	var occ := _occlusion(world, pos)
	var walls: int = occ[0]
	if walls == 0:
		# (18 Dec, the review's S1) out in the open, far off is duller as well as quieter: full from 30 m in, down to
		# 4 kHz by 150 m (the air takes the top off a far shot)
		var cam := world.get_viewport().get_camera_3d()
		var far := clampf(((cam.global_position.distance_to(pos) if cam else 0.0) - 30.0) / 120.0, 0.0, 1.0)
		p.attenuation_filter_cutoff_hz = 20500.0 * pow(4000.0 / 20500.0, far)
	elif walls == 1 and not occ[1]:
		p.attenuation_filter_cutoff_hz = 2200.0    # next door
		p.volume_db -= 4.0
	else:
		p.attenuation_filter_cutoff_hz = 700.0     # behind two walls, or upstairs / downstairs
		p.volume_db -= 9.0
	p.attenuation_filter_db = -24.0
	world.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p

## a sound that loops where it's put (7 Dec: the waterfall, the mill wheel, a zip line's ride), added to `parent` and
## not yet playing. Not muffled through walls: it keeps playing as you move about (the Valley's are out in the open).
static func looping(parent: Node, name: String, vol_db := 0.0, range := 30.0) -> AudioStreamPlayer3D:
	var s := _stream(name)
	if s == null or parent == null:
		return null
	setup()
	s = s.duplicate()
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var p := AudioStreamPlayer3D.new()
	p.name = name.capitalize().replace(" ", "")
	p.stream = s
	p.bus = BEDS
	p.volume_db = vol_db
	p.max_distance = range
	p.unit_size = range * 0.18
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.area_mask = AREA_LAYER
	parent.add_child(p)
	return p

## (the checks) the mix as it stands: the Beds bus and what it's keyed from, and the Master's limiter
static func mix_report() -> String:
	setup()
	var bi := AudioServer.get_bus_index(BEDS)
	var key := "none"
	for fx in AudioServer.get_bus_effect_count(bi):
		var e := AudioServer.get_bus_effect(bi, fx)
		if e is AudioEffectCompressor:
			key = String((e as AudioEffectCompressor).sidechain)
	var mi := AudioServer.get_bus_index("Music")
	var mkey := "none"
	for fx in AudioServer.get_bus_effect_count(mi):
		var e := AudioServer.get_bus_effect(mi, fx)
		if e is AudioEffectCompressor:
			mkey = String((e as AudioEffectCompressor).sidechain)
	var ceiling := 99.0
	for fx in AudioServer.get_bus_effect_count(0):
		var e := AudioServer.get_bus_effect(0, fx)
		if e is AudioEffectHardLimiter:
			ceiling = (e as AudioEffectHardLimiter).ceiling_db
	var hb := AudioServer.get_bus_index(HEART)
	var hkey := "none"
	for fx in AudioServer.get_bus_effect_count(hb):
		if AudioServer.get_bus_effect(hb, fx) is AudioEffectCompressor:
			hkey = "ducked"
	return "Beds sends to %s, ducked by %s; Music ducked by %s; Heartbeat sends to %s, %s; Master limited at %.1f dB" % [AudioServer.get_bus_send(bi), key, mkey, AudioServer.get_bus_send(hb), "not ducked" if hkey == "none" else "ducked", ceiling]

## the gong for one kind of news (GONGS), at vol_db for its first strike, each after a little quieter
static func gong(world: Node, kind: String, vol_db := -6.0) -> void:
	var g: Array = GONGS.get(kind, [1, 0.0, 1.0])
	if world == null or not world.is_inside_tree():
		return
	gongs[kind] = int(gongs.get(kind, 0)) + 1
	if listener.is_valid():
		listener.call("gong_" + kind, Vector3.INF, 0.0)
	play_ui(world, "gong", vol_db, g[2], "SFX", false)
	for i in range(1, int(g[0])):
		# (real time: the win's slow motion would drag the strikes apart; the match's pause holds them)
		world.get_tree().create_timer(float(g[1]) * i, false, false, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and world.is_inside_tree():
				play_ui(world, "gong", vol_db - 2.0 * i, float(g[2]) * (1.0 - 0.01 * i), "SFX", false))

## a flat (non-positional) sound for things that happen to you: hurt, hit markers, cues. tell: false leaves it out of
## the captions (the gong's later strikes)
static func play_ui(world: Node, name: String, vol_db := 0.0, rate := 1.0, bus := "SFX", tell := true) -> void:
	var s := _stream(ALIAS.get(name, name))
	if s == null or world == null or not world.is_inside_tree():
		return
	played[name] = int(played.get(name, 0)) + 1
	if tell and listener.is_valid():
		listener.call(name, Vector3.INF, 0.0)
	setup()
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = bus
	p.volume_db = vol_db
	p.pitch_scale = rate
	world.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
