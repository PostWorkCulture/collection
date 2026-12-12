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

const DIR := "res://audio/sfx/"
const WEAPON_SOUNDS := ["smgnova", "pistol", "pistol_shot", "revolver_shot", "akm", "m4", "hdr", "kar", "paint_shot", "fistwhoosh", "fisthit", "batswing", "swordhit", "dry", "swap"]
const BUSES := ["Weapons", "SFX", "Music", "Voice"]
const AREA_LAYER := 1 << 5          # the room echo areas live on their own physics layer

static var _streams := {}
static var listener := Callable()   # told of every sound played (name, where, range): the subtitles, ui/captions.gd
static var _setup_done := false
static var played := {}             # name -> times played (the checks)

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

## play `name` at `pos`; range = distance where it fades out, rate = pitch, jitter = random pitch spread. Returns the
## player (freed when it ends), so a long sound can be stopped: the shop's cash-in
static func play(world: Node, name: String, pos: Vector3, vol_db := 0.0, rate := 1.0, range := 30.0, jitter := 0.0) -> AudioStreamPlayer3D:
	var s := _stream(name)
	if s == null or world == null or not world.is_inside_tree():
		return null
	played[name] = int(played.get(name, 0)) + 1
	if listener.is_valid():
		listener.call(name, pos, range)
	setup()
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "Weapons" if WEAPON_SOUNDS.has(name) else "SFX"
	p.volume_db = vol_db
	p.pitch_scale = maxf(0.1, rate + (randf() - 0.5) * 2.0 * jitter)
	p.max_distance = range
	p.unit_size = range * 0.18
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.area_mask = AREA_LAYER
	var occ := _occlusion(world, pos)
	var walls: int = occ[0]
	if walls == 0:
		p.attenuation_filter_cutoff_hz = 20500.0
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
	p.bus = "SFX"
	p.volume_db = vol_db
	p.max_distance = range
	p.unit_size = range * 0.18
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.area_mask = AREA_LAYER
	parent.add_child(p)
	return p

## a flat (non-positional) sound for things that happen to you: hurt, hit markers, cues
static func play_ui(world: Node, name: String, vol_db := 0.0, rate := 1.0, bus := "SFX") -> void:
	var s := _stream(name)
	if s == null or world == null or not world.is_inside_tree():
		return
	played[name] = int(played.get(name, 0)) + 1
	if listener.is_valid():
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
