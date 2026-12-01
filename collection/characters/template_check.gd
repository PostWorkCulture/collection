extends Node3D
## Checks for the generic template character (a dev tool, not part of the game; 1 Dec):
##
##   godot --path collection res://characters/template_check.tscn [-- --id=template --from=glitch]
##
## that it carries the same skeleton, clips and clip list as the cast member it was made from (so it plays every move
## the cast does), that its "_look" colours land on the right slots keeping the shading, that a swapped texture is
## used as it is, and that attachments ride their bone, get marked through walls with the body and go with it in first
## person. Writes shots/template_check.txt and quits with 1 if anything failed. Run it windowed: with --headless
## there are no textures to read, so the colour checks are skipped (and say so).

const CharacterModel := preload("res://characters/character_model.gd")
const Look := preload("res://characters/character_look.gd")

var _fails := 0
var _log: FileAccess

func _ready() -> void:
	var cid := "template"
	var from := "glitch"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			cid = a.trim_prefix("--id=")
		elif a.begins_with("--from="):
			from = a.trim_prefix("--from=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	_log = FileAccess.open("res://shots/template_check.txt", FileAccess.WRITE)
	_say("TEMPLATE check: %s (made from %s)" % [cid, from])
	_ok(CharacterModel.exists(cid), "%s exists" % cid)
	if not CharacterModel.exists(cid):
		_end()
		return
	var m := _model(cid)
	var src := _model(from)
	await get_tree().process_frame
	await get_tree().process_frame

	# the rig and clips: the same as the source, so every move the cast has works
	var bones := PackedStringArray()
	for b in m.skel.get_bone_count():
		bones.append(m.skel.get_bone_name(b))
	var sbones := PackedStringArray()
	for b in src.skel.get_bone_count():
		sbones.append(src.skel.get_bone_name(b))
	_ok(bones == sbones, "skeleton: %d bones, same names as %s" % [bones.size(), from])
	for need in ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftArmUntwist", "RightForeArmUntwist"]:
		_ok(bones.has(need), "bone %s" % need)
	var clips := m.player.get_animation_list()
	var sclips := src.player.get_animation_list()
	_ok(clips == sclips, "clips: %d, same as %s" % [clips.size(), from])
	var missing := []
	for c in CharacterModel.LOOPS + CharacterModel.EMOTES + ["jump", "land", "punch_jab", "punch_cross", "bat_swing"]:
		if not m.player.has_animation(c):
			missing.append(c)
	_ok(missing.is_empty(), "every clip the game asks for%s" % ("" if missing.is_empty() else ": missing " + str(missing)))
	var meta_same := true
	for c in src.meta:
		if not String(c).begins_with("_") and m.meta.get(c) != src.meta[c]:
			meta_same = false
	_ok(meta_same, "clip list (frames, loops, ground speeds) the same as %s" % from)
	_ok(m.meta.has("_eyes") and m._lid_mat != null, "blinks (eyes found)")
	_ok(absf(m.k - src.k) < 0.001, "same height in the game (%.3f m a unit)" % m.k)
	_ok(m.meta.has("_look"), "has a _look block")
	var look: Dictionary = m.meta.get("_look", {})
	_ok(ResourceLoader.exists(String(look.get("regions", ""))) and load(String(look.get("regions", ""))) is Image,
		"regions map imported as an Image (%s)" % look.get("regions", ""))

	# colours
	var own: Texture2D = m._mats[0].albedo_texture
	var base := Look._image(own)
	if base == null:
		_say("  (skipped) colours: no texture pixels to read (headless); run it windowed")
	else:
		var test := look.duplicate(true)
		test.colours = {"skin": "#c89a78", "hair": [0.1, 0.1, 0.12], "top": "#1f4fa0", "bottom": "#304020", "shoes": "white", "accent": "#ff3080", "trim": "#e0c040"}
		var t0 := Time.get_ticks_msec()
		var img := Look.recolour(cid, test, own)
		_ok(img != null, "recolour made a texture (%d ms)" % (Time.get_ticks_msec() - t0))
		if img != null:
			_ok(img.has_mipmaps(), "recoloured texture has mipmaps")
			var reg := (load(String(look.regions)) as Image)
			var per := {}   # slot -> [sum of colour / (target * shade), texels]
			for y in range(0, reg.get_height(), 7):
				for x in range(0, reg.get_width(), 7):
					var r := reg.get_pixel(x, y)
					var s := int(round(r.r8 / 32.0))
					var sh := r.g8 / 127.5
					var got := img.get_pixel(x, y)
					if s == 0:
						var was := base.get_pixel(x, y)
						per[0] = (per.get(0, [0.0, 0]) as Array)
						per[0][0] += absf(got.r - was.r)
						per[0][1] += 1
						continue
					var want := Look.parse_colour(test.colours[Look.SLOTS[s]])
					var w := Color(minf(want.r * sh, 1.0), minf(want.g * sh, 1.0), minf(want.b * sh, 1.0))
					per[s] = (per.get(s, [0.0, 0]) as Array)
					per[s][0] += absf(got.r - w.r) + absf(got.g - w.g) + absf(got.b - w.b)
					per[s][1] += 1
			for s in per:
				var e: float = per[s][0] / maxf(1.0, per[s][1])
				_ok(e < 0.02, "slot %s: %d texels sampled, off by %.4f on average" % [Look.SLOTS[s], per[s][1], e])
		# a model with colours in its json gets the recoloured texture, and eight of it share one
		var a := _model_look(cid, {"colours": {"top": "#a02020"}})
		var b := _model_look(cid, {"colours": {"top": "#a02020"}})
		_ok(a._mats[0].albedo_texture is ImageTexture, "colours in the json: the body wears the recoloured texture")
		_ok(a._mats[0].albedo_texture == b._mats[0].albedo_texture, "two of the same look share one texture")
		_ok(a._mats.all(func(x): return x.albedo_texture == a._mats[0].albedo_texture), "every surface has it")
		a.queue_free()
		b.queue_free()

	# a swapped texture is used as it is
	var swap_path := "res://characters/%s/%s_colour.jpg" % [from, from]
	var sw := _model_look(cid, {"texture": swap_path})
	_ok(sw._mats[0].albedo_texture == load(swap_path), "texture swap: the painted texture is the body's (%s)" % swap_path)
	var bad := _model_look(cid, {"texture": "res://characters/nowhere.png"})
	_ok(bad._mats[0].albedo_texture == own, "a missing texture keeps the model's own")
	sw.queue_free()
	bad.queue_free()

	# attachments
	var at := _model_look(cid, {"attach": [
		{"bone": "Head", "mesh": "sphere", "size": [0.2, 0.2, 0.2], "colour": "#ff0000", "pos": [0, 0.3, 0]},
		{"bone": "Spine2", "mesh": "box", "size": [0.3, 0.35, 0.1], "colour": "#303030", "pos": [0, 0, -0.25]},
		{"bone": "RightHand", "mesh": "cylinder", "size": [0.05, 0.3, 0.05], "pos": [0, 0, 0.1], "rot": [90, 0, 0]},
		{"bone": "NoSuchBone", "mesh": "box"},
		{"bone": "Head", "scene": "res://nowhere.glb"}]})
	var holders := at.skel.find_children("Look_*", "BoneAttachment3D", false, false)
	_ok(holders.size() == 3, "attachments: 3 made, 2 bad ones skipped (%d)" % holders.size())
	await get_tree().process_frame
	await get_tree().process_frame
	for ba: BoneAttachment3D in holders:
		var h := ba.get_node("Holder") as Node3D
		var bw := at.bone_world(ba.bone_name)
		var d := h.global_position.distance_to(bw)
		var want := {"Head": 0.3, "Spine2": 0.25, "RightHand": 0.1}[ba.bone_name] as float
		_ok(absf(d - want) < 0.03, "%s attachment %.2f m from the bone (asked %.2f)" % [ba.bone_name, d, want])
		var mi := h.get_child(0) as MeshInstance3D
		_ok(mi != null and at.meshes.has(mi), "%s attachment is part of the body (shadow-only in first person)" % ba.bone_name)
	var head_h := (holders[0] as Node3D).get_node("Holder") as Node3D
	_ok(head_h.global_position.y > at.bone_world("Head").y + 0.25, "the head's attachment is above the head")
	var mesh0 := head_h.get_child(0) as MeshInstance3D
	_ok(absf(mesh0.get_aabb().size.y * mesh0.global_transform.basis.get_scale().y - 0.2) < 0.01, "attachment sized in game metres")
	at.set_marked(true)
	var marked := true
	for mat in at._mats:
		marked = marked and mat.stencil_mode == BaseMaterial3D.STENCIL_MODE_XRAY
	_ok(marked and at._mats.size() > m._mats.size(), "marked: the attachments show through walls with the body")
	at.set_shadow_only(true)
	_ok(mesh0.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "first person: attachments are shadow-only too")
	_end()

func _model(cid: String) -> CharacterModel:
	var m := CharacterModel.new()
	add_child(m)
	m.setup(cid)
	return m

## a model of cid with this "_look" in place of its json's (what a new character's json would say)
func _model_look(cid: String, look: Dictionary) -> CharacterModel:
	var m := CharacterModel.new()
	add_child(m)
	var j: Dictionary = JSON.parse_string(FileAccess.open("res://characters/%s/%s.json" % [cid, cid], FileAccess.READ).get_as_text())
	var l: Dictionary = (j.get("_look", {}) as Dictionary).duplicate(true)
	l.merge(look, true)
	m.look_override = l
	m.setup(cid)
	return m

func _ok(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
	_say("  %s %s" % ["ok  " if cond else "FAIL", what])

func _say(t: String) -> void:
	print(t)
	_log.store_line(t)
	_log.flush()

func _end() -> void:
	_say("TEMPLATE check: %s" % ("all passed" if _fails == 0 else "%d failed" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
