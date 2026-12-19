extends RefCounted
## The held weapons and pickups: the bat (built here) and the guns (1v1's detailed models, see _gun below).
## Every gun points down its local -Z and has a "Muzzle" marker at the barrel tip.
## Sizes are real-world: an MP5 is about 0.59 m long.

const Weapons := preload("res://weapons/weapons.gd")
const Optic := preload("res://weapons/optic.gd")

static var _mats := {}

static func _muzzle(parent: Node3D, pos: Vector3, nm := "Muzzle") -> void:
	var m := Marker3D.new()
	m.name = nm
	m.position = pos
	parent.add_child(m)

## the six weapon skins from imok 1v1 (its BAT_SKINS): every bat and every gun gets one at random. Gold is the lucky
## one: a gold bat hits twice as hard (Pete, 26 Nov). Textures from tools/weapon_skins/make_textures.py.
const SKINS := ["classic", "gold", "toxic", "candy", "galaxy", "lava"]
const SKIN_NAMES := {"classic": "", "gold": "Gold", "toxic": "Toxic", "candy": "Candy", "galaxy": "Galaxy", "lava": "Lava"}
const SKIN_DEF := {   # part: [colour, roughness, metallic, emission colour, emission strength, texture]
	"classic": {"body": ["#f4f5f7", 0.22, 0.25], "band": ["#d81e28", 0.3, 0.35], "ring": ["#111214", 0.35, 0.0], "wire": ["#b7bcc4", 0.28, 1.0]},
	"gold": {"body": ["#ffffff", 0.14, 0.45, "#ffffff", 0.8, "gold"], "band": ["#ffffff", 0.12, 0.3, "#fff4c8", 0.75],
		"ring": ["#fff1a8", 0.1, 0.6, "#ffc21a", 0.9], "wire": ["#fff0a0", 0.15, 0.6, "#ffb000", 0.7]},
	"toxic": {"body": ["#7dff3a", 0.3, 0.1, "#3cff00", 0.45], "band": ["#9b30ff", 0.3, 0.3, "#5a00b0", 0.6],
		"ring": ["#111214", 0.35, 0.0], "wire": ["#e4ff5a", 0.25, 0.9]},
	"candy": {"body": ["#ff4fb8", 0.22, 0.15], "band": ["#ffe14d", 0.3, 0.2], "ring": ["#ffffff", 0.3, 0.0], "wire": ["#ffffff", 0.25, 0.8]},
	"galaxy": {"body": ["#ffffff", 0.45, 0.1, "#ffffff", 0.35, "galaxy"], "band": ["#29f0ff", 0.2, 0.4, "#00c8ff", 0.8],
		"ring": ["#ff4fd8", 0.3, 0.0, "#b0007a", 0.5], "wire": ["#d4c4ff", 0.2, 1.0]},
	"lava": {"body": ["#ffffff", 0.55, 0.1, "#ffffff", 1.1, "lava"], "band": ["#ff5a00", 0.35, 0.0, "#ff3c00", 1.0],
		"ring": ["#ffb020", 0.3, 0.0, "#ff7a00", 0.8], "wire": ["#3a3633", 0.45, 0.9]},
}
const GLITTER := """shader_type spatial;
stencil_mode write, 1;   // (plain_sight() below)
// the Gold skin: polished gold with flecks of glitter that twinkle as it moves
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying vec3 lp;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float h = hash(floor(lp * 260.0));
	float flake = step(0.86, h);
	float tw = pow(max(0.0, sin(TIME * 3.0 + h * 50.0)), 14.0);
	ALBEDO = c;
	METALLIC = 0.35;
	ROUGHNESS = mix(0.24, 0.06, flake);
	EMISSION = c * 0.5 + vec3(1.0, 0.92, 0.7) * flake * tw * 3.0;
}"""

static func skin_mat(skin: String, part: String) -> Material:
	var key := "skin_%s_%s" % [skin, part]
	if _mats.has(key):
		return _mats[key]
	var d: Array = (SKIN_DEF.get(skin, SKIN_DEF.classic) as Dictionary)[part]
	var m: Material
	if part == "body" and d.size() > 5 and d[5] == "gold":
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = GLITTER
		sm.shader = sh
		sm.set_shader_parameter("tex", load("res://weapons/skins/gold.png"))
		m = sm
	else:
		var st := StandardMaterial3D.new()
		st.albedo_color = Color.html(d[0])
		st.roughness = d[1]
		st.metallic = d[2]
		if d.size() > 4:
			st.emission_enabled = true
			st.emission = Color.html(d[3])
			st.emission_energy_multiplier = d[4]
		if d.size() > 5:
			var t := load("res://weapons/skins/%s.png" % d[5]) as Texture2D
			st.albedo_texture = t
			st.emission_texture = t
			st.emission = Color(1, 1, 1)
			st.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # (add would wash it out white)
		m = st
	_mats[key] = m
	return m

static func tape_mat(skin: String) -> Material:
	var key := "tape_" + skin
	if not _mats.has(key):
		var st := StandardMaterial3D.new()
		st.albedo_texture = load("res://weapons/skins/tape_%s.png" % skin)
		st.roughness = 0.8
		st.uv1_scale = Vector3(1, 3, 1)
		_mats[key] = st
	return _mats[key]

# ---- the bat (1v1's barbed-wire bat): a turned body, grip tape, a band and ring, and two coils of barbed wire
const BAT_LEN := 1.3     # (Pete, 27 Nov: bigger, so the swing and its reach read clearly; was 1.0, before that 0.82)
const BAT_RK := 1.55     # the web profile's radii scaled to our length
static var _bat_meshes := {}

static func _bat_prof(t: float) -> float:
	if t < 0.025:
		return 0.028
	if t < 0.04:
		return 0.026 - (t - 0.025) * 0.6
	var x := (t - 0.04) / 0.96
	if x < 0.42:
		return 0.0165 + x * 0.012
	if x < 0.72:
		var k := (x - 0.42) / 0.3
		return 0.0215 + k * k * (3.0 - 2.0 * k) * 0.0175
	if x < 0.97:
		return 0.039 + (x - 0.72) * 0.006
	return 0.0405 * sqrt(maxf(0.0, 1.0 - pow((x - 0.97) / 0.03, 2.0))) + 0.001

## a turned piece from a to b along the bat (t 0..1), padded out by pad; it runs up local +Y from the hand
static func _lathe(a: float, b: float, pad: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 24
	var z0 := 0.12
	for i in n:
		var t0 := a + (b - a) * float(i) / n
		var t1 := a + (b - a) * float(i + 1) / n
		var r0 := _bat_prof(t0) * BAT_RK + pad
		var r1 := _bat_prof(t1) * BAT_RK + pad
		var y0 := (t0 - z0) * BAT_LEN
		var y1 := (t1 - z0) * BAT_LEN
		var slope := (r0 - r1) / maxf(0.0001, y1 - y0)
		for j in seg:
			var a0 := TAU * float(j) / seg
			var a1 := TAU * float(j + 1) / seg
			var p := [Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0),
				Vector3(cos(a1) * r1, y1, sin(a1) * r1), Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
			var nr := [Vector3(cos(a0), slope, sin(a0)).normalized(), Vector3(cos(a1), slope, sin(a1)).normalized()]
			var uv := [Vector2(float(j) / seg, t0), Vector2(float(j + 1) / seg, t0), Vector2(float(j + 1) / seg, t1), Vector2(float(j) / seg, t1)]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_normal(nr[0] if k == 0 or k == 3 else nr[1])
				st.set_uv(uv[k])
				st.add_vertex(p[k])
	return st.commit()

## the two coils of barbed wire, with barbs, as one mesh
static func _wire() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := 0.12
	var tube := func(pts: Array, rad: float) -> void:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var dir := (b - a).normalized()
			var u := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.95 else dir.cross(Vector3.RIGHT).normalized()
			var v := dir.cross(u)
			for j in 5:
				var q0 := TAU * j / 5.0
				var q1 := TAU * (j + 1) / 5.0
				var o0 := (u * cos(q0) + v * sin(q0)) * rad
				var o1 := (u * cos(q1) + v * sin(q1)) * rad
				for w in [[a + o0, o0], [b + o1, o1], [a + o1, o1], [a + o0, o0], [b + o0, o0], [b + o1, o1]]:
					st.set_normal((w[1] as Vector3).normalized())
					st.add_vertex(w[0])
	for coil in [[0.52, 0.64, 3], [0.76, 0.93, 4]]:
		var pts: Array = []
		var n: int = int(coil[2]) * 24
		for i in n + 1:
			var u := float(i) / n
			var t: float = coil[0] + (coil[1] - coil[0]) * u
			var an := u * TAU * float(coil[2])
			var r := _bat_prof(t) * BAT_RK + 0.005
			var p := Vector3(cos(an) * r, (t - z0) * BAT_LEN, sin(an) * r)
			pts.append(p)
			if i % 8 == 4:   # a barb: a little spike out each side of the wire
				for side in [-0.5, 0.5]:
					var out := Vector3(cos(an), side, sin(an)).normalized()
					tube.call([p, p + out * 0.04], 0.0018)
		tube.call(pts, 0.0035)
	return st.commit()

static func _bat(root: Node3D, skin: String) -> void:
	if _bat_meshes.is_empty():
		_bat_meshes = {"body": _lathe(0.0, 1.0, 0.0, 90), "grip": _lathe(0.04, 0.33, 0.0025, 24), "band": _lathe(0.62, 0.7, 0.0022, 8),
			"ring": _lathe(0.705, 0.725, 0.0022, 4), "cap": _lathe(0.965, 1.0, 0.001, 6), "wire": _wire()}
	var bat := Node3D.new()
	bat.name = "Bat"
	bat.rotation.x = -1.05   # angled up from the hand (fighter.gd's BAT_TILT)
	root.add_child(bat)
	for part in [["body", "body"], ["grip", "tape"], ["band", "band"], ["ring", "ring"], ["cap", "band"], ["wire", "wire"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _bat_meshes[part[0]]
		mi.material_override = tape_mat(skin) if part[1] == "tape" else skin_mat(skin, part[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		bat.add_child(mi)
	for mark in [["Tip", 0.98], ["Mid", 0.55]]:   # for the swing streak (weapons/swing_trail.gd)
		var n := Node3D.new()
		n.name = mark[0]
		n.position = Vector3(0, (float(mark[1]) - 0.12) * BAT_LEN, 0)
		bat.add_child(n)

## ---- the guns: 1v1's detailed models (its heroModel at collection-v1, exported by tools/gun_export/ into weapons/guns/)
## Each GLB is set up for the game: pointing down -Z, real size, the right hand's grip at fighter.gd's GUN_GRIP
## (PISTOL_GRIP for the pistol), with "Muzzle", "Sight" (the rear sight on the sight line) and "Fore" (the left hand)
## markers and the gun's own colour as the "accent" material. Its 60-180 parts are merged here into one mesh, one
## surface per distinct material, so a gun costs a few dozen draw calls, not a hundred; built once per gun and shared.
## The AUG, the Pistol and the Revolver are Pete's Tripo models (4 Dec), baked down to the same set-up by
## tools/gun_bake/: one mesh and one set of textures each; the AUG's body is its "accent", the pistols keep their paint.
## The AKM and the M4 are 1v1's ("ar" and "gar" there; Pete, 10 Dec), exported the same way, at rifle size (0.80, 0.78 m).
## The HDR sniper is 1v1's "sniper" (Pete, 11 Dec), at the AKM's scale: 1.12 m, its scope and bipod on. Its other five
## snipers (Pete, 11 Dec, for Splat Snipers) by their 1v1 ids: "scout" the Kar98, "reaper", "titan", "vanguard", "phantom".
const GUN_IDS := ["mp5", "uzi", "vector", "p90", "ump", "sting", "crossbow", "shotgun", "rocket", "aug", "pistol", "revolver", "akm", "m4", "sniper",
	"scout", "reaper", "titan", "vanguard", "phantom"]
static var _guns := {}   # id -> {"mesh": ArrayMesh, "accent": [surface indices], "marks": {name: Vector3}}

static func _mat_key(m: Material) -> String:
	if not (m is BaseMaterial3D):
		return str(m.get_instance_id())
	var b := m as BaseMaterial3D
	var tex := func(t: Texture2D) -> String: return "" if t == null else str(t.get_instance_id())
	return "%s|%s|%.3f|%.3f|%s|%s|%s|%d|%d|%s|%.2f|%d|%d" % [m.resource_name, b.albedo_color.to_html(), b.metallic, b.roughness,
		tex.call(b.albedo_texture), tex.call(b.roughness_texture), tex.call(b.normal_texture), b.transparency, b.shading_mode,
		b.emission.to_html() if b.emission_enabled else "", b.emission_energy_multiplier, b.cull_mode, b.metallic_texture_channel]

## Parts left off the gun in your hands in first person, by their names in the GLB, so nothing of the gun stands in
## or beside the sight's window once aimed (Pete, 6 Dec: "a simple clean scope for smgs"): each SMG's whole front
## sight (the optic's own cut only takes its top off), the UMP's cocking handle, the Uzi's cocking knob, the Vector's
## stock hinge. (Names from tools/gun_export/: check them again if a gun is re-exported.)
const VIEW_HIDE := {
	"mp5": ["Mesh78", "Mesh79", "Mesh80", "Mesh81", "Mesh82"],
	"uzi": ["Mesh80", "Mesh81", "Mesh82", "Mesh83", "Mesh84", "Mesh13", "Mesh15", "Mesh16", "Mesh17"],
	"vector": ["Mesh102", "Mesh103", "Mesh104", "Mesh105", "Mesh106", "Mesh107", "Mesh94"],
	"p90": ["Mesh105", "Mesh106", "Mesh107", "Mesh108", "Mesh109"],
	"sting": ["Mesh113", "Mesh114", "Mesh115", "Mesh116", "Mesh117"],
	"ump": ["Mesh172", "Mesh173", "Mesh174", "Mesh175", "Mesh176", "Mesh177", "Mesh66", "Mesh67", "Mesh68", "Mesh69", "Mesh70"],
}

static func _gun(id: String, view := false) -> Dictionary:
	var key := id + (":view" if view and VIEW_HIDE.has(id) else "")
	if _guns.has(key):
		return _guns[key]
	var hide: Array = VIEW_HIDE.get(id, []) if key != id else []
	var scene := load("res://weapons/guns/%s.glb" % id) as PackedScene
	var inst := scene.instantiate() as Node3D
	var groups := {}    # material key -> [material, [[mesh, surface, transform], ...]]
	var order: Array = []
	var marks := {}
	var stack: Array = [[inst, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node3D = it[0]
		var xf: Transform3D = it[1]
		if n is MeshInstance3D and not (String(n.name) in hide):
			var mi := n as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(s)
				var k := _mat_key(m)
				if not groups.has(k):
					groups[k] = [m, []]
					order.append(k)
				(groups[k][1] as Array).append([mi.mesh, s, xf])
		elif n.name in ["Muzzle", "Sight", "Fore"]:
			marks[String(n.name)] = xf.origin
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	var mesh := ArrayMesh.new()
	var accent: Array = []
	for k in order:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in groups[k][1]:
			var xf: Transform3D = part[2]
			if xf.basis.determinant() < 0.0:   # 1v1 mirrors one side of a gun from the other: keep its faces facing out
				st.append_from(_mirrored(part[0], part[1], xf), 0, Transform3D.IDENTITY)
			else:
				st.append_from(part[0], part[1], xf)
		st.set_material(groups[k][0])
		st.commit(mesh)
		if (groups[k][0] as Material).resource_name == "accent":
			accent.append(mesh.get_surface_count() - 1)
	inst.free()
	_guns[key] = {"mesh": mesh, "accent": accent, "marks": marks, "key": key}
	return _guns[key]

## a surface placed by a mirroring transform, as its own mesh: moved, with its triangles turned back round (a mirror
## turns them inside out, so they'd be culled from the outside) and its normals and tangents mirrored too
static func _mirrored(src: Mesh, s: int, xf: Transform3D) -> ArrayMesh:
	var a := src.surface_get_arrays(s)
	var nb := xf.basis.inverse().transposed()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = xf * v[i]
	a[Mesh.ARRAY_VERTEX] = v
	if a[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in n.size():
			n[i] = (nb * n[i]).normalized()
		a[Mesh.ARRAY_NORMAL] = n
	if a[Mesh.ARRAY_TANGENT] != null:
		var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		for i in range(0, t.size(), 4):
			var d := (xf.basis * Vector3(t[i], t[i + 1], t[i + 2])).normalized()
			t[i] = d.x
			t[i + 1] = d.y
			t[i + 2] = d.z
			t[i + 3] = -t[i + 3]
		a[Mesh.ARRAY_TANGENT] = t
	if a[Mesh.ARRAY_INDEX] != null:
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var tmp := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = tmp
		a[Mesh.ARRAY_INDEX] = ix
	else:   # no index: swap the vertex order of each triangle in every array
		for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			if a[c] == null:
				continue
			var arr = a[c]
			for i in range(0, arr.size(), 3):
				var tmp = arr[i + 1]
				arr[i + 1] = arr[i + 2]
				arr[i + 2] = tmp
			a[c] = arr
		if a[Mesh.ARRAY_TANGENT] != null:
			var t2: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			for i in range(0, t2.size() / 4, 3):
				for j in 4:
					var tmp := t2[(i + 1) * 4 + j]
					t2[(i + 1) * 4 + j] = t2[(i + 2) * 4 + j]
					t2[(i + 2) * 4 + j] = tmp
			a[Mesh.ARRAY_TANGENT] = t2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## (Kill Race's GOLDEN GUN, 19 Dec) a gun all gold: every surface of its body in the Gold skin, not only its accents,
## so it reads as gold on every gun (Pete's Tripo Pistol has few accents); a reflex sight is left as it is (its lens)
static func gild(root: Node3D) -> void:
	var mi := root.find_child("Gun", true, false) as MeshInstance3D
	if mi and mi.mesh:
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, skin_mat("gold", "body"))

## one gun under parent: the shared mesh, the skin on its accent surfaces, and its markers
## view: the one in your hands in first person (the shotgun's without its ghost ring, so the aimed view is one ring)
static func _add_gun(parent: Node3D, id: String, skin: String, view := false) -> void:
	var g := _gun(id, view)
	var mi := MeshInstance3D.new()
	mi.name = "Gun"
	mi.mesh = g.mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if skin != "classic" and skin in SKINS:   # a skinned gun: its own colour takes the skin
		for s in g.accent:
			mi.set_surface_override_material(s, skin_mat(skin, "body"))
	parent.add_child(mi)
	var marks: Dictionary = g.marks.duplicate()
	if view and id == "shotgun" and marks.has("Sight"):
		mi.mesh = Optic.no_ring(id, g.mesh, marks["Sight"])
	if id in Weapons.OPTIC_IDS and marks.has("Sight"):   # the SMGs' mini reflex sight (Pete, 3 Dec), the AUG's too; you aim through it
		var o := Optic.for_gun(id, g.mesh, marks["Sight"], g.key)
		mi.mesh = o.gun   # (its iron sights taken off; same surfaces, so the skin above still holds)
		var om := MeshInstance3D.new()
		om.name = "Optic"
		om.mesh = o.mesh
		om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(om)
		marks["Sight"] = o.sight
	for nm in marks:
		_muzzle(parent, marks[nm], nm)

## skin: one of SKINS (the bat's or the gun's finish)
static func make(id: String, skin := "classic", view := false) -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_" + id
	match id:
		"fists", "":
			pass
		"bat":
			_bat(root, skin)
		"rainbow":   # Splat Snipers' rainbow sniper: the HDR, always gold
			_add_gun(root, "sniper", "gold", view)
		"binos":   # Hide & Seek's binoculars (game/modes/binoculars.gd): only in first person; over the shoulder and on
			# everyone else the pair itself is in their hands
			if view:
				var mi := MeshInstance3D.new()
				mi.name = "Binoculars"
				mi.mesh = load("res://game/modes/binoculars.gd").mesh()
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
				root.add_child(mi)
		_:
			if id in GUN_IDS:
				_add_gun(root, id, skin, view)
	plain_sight(root)
	return root

## Every solid material under root writes the X-ray's stencil number (1), as a marked body does. The red through walls
## (character_model.gd set_marked) is drawn wherever something nearer covers the body, and it took the gun or bat in
## their own hand for a wall: it was painted red in plain sight (16 Dec). Set on the shared materials, before they are
## first drawn, so there is no second set of shaders to build. See-through ones (the sights' glass) are left.
static func plain_sight(root: Node3D) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.material_override:
			_write_stencil(mi.material_override)
		elif mi.mesh:
			for s in mi.mesh.get_surface_count():
				_write_stencil(mi.get_active_material(s))

static func _write_stencil(m: Material) -> void:
	var b := m as BaseMaterial3D
	if b == null or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.stencil_mode != BaseMaterial3D.STENCIL_MODE_DISABLED:
		return
	b.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	b.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	b.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	b.stencil_reference = 1
