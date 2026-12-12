extends RefCounted
## Hide & Seek: the seekers' red uniform (Pete, 12 Dec: "make it so the seekers in the hide and seek mode have a red
## uniform"). Every character's body, arms and legs are covered in red, the way their own clothes fall: a second skin
## drawn just in front of the model's own, made of the triangles that ride the body's bones (hips, spine, shoulders, arms,
## legs; not the head, neck, hands or feet), so the face, hair, hands and shoes stay theirs and the sleeves and
## trouser legs end where the forearms and shins do. It reads the character's own texture for its light and dark, so
## the folds, seams and pockets still show through the red. hide_mode.gd dresses a seeker and undresses them again.

const RED := Color(0.84, 0.11, 0.09)
const PULL := 0.012   # metres nearer the eye than the body's own skin (the shader)
const BODY := ["Hips", "Spine", "Spine1", "Spine2", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm",
	"LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]

static var _shells := {}   # "<character>:<mesh>" -> [ArrayMesh, [body surface for each of its surfaces]]
static var _shader: Shader

## put the uniform on a character model (character_model.gd), or take it off
static func dress(m: Node3D, on: bool) -> void:
	if m == null:
		return
	for s in m.get_meta("uniform", []):
		if is_instance_valid(s):
			m.meshes.erase(s)
			(s as Node).queue_free()
	m.set_meta("uniform", [])
	if not on:
		return
	var made: Array = []
	var meshes: Array = m.meshes.duplicate()
	for i in meshes.size():
		var mi := meshes[i] as MeshInstance3D
		if mi == null or mi.skin == null or mi.mesh == null:
			continue
		var got: Array = shell_for(m, mi, i)
		if got.is_empty():
			continue
		var sh := MeshInstance3D.new()
		sh.name = "Uniform"
		sh.mesh = got[0]
		sh.skin = mi.skin
		mi.get_parent().add_child(sh)
		sh.transform = mi.transform
		sh.skeleton = sh.get_path_to(mi.get_node(mi.skeleton))
		sh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		sh.cast_shadow = mi.cast_shadow   # (first person: shadow only, like the body under it)
		for s in (got[1] as Array).size():
			var src := mi.get_active_material(int(got[1][s])) as BaseMaterial3D
			var mat := ShaderMaterial.new()
			mat.shader = shader()
			mat.set_shader_parameter("albedo_tex", src.albedo_texture if src else null)
			mat.set_shader_parameter("red", RED)
			mat.set_shader_parameter("pull", PULL)
			sh.set_surface_override_material(s, mat)
		m.meshes.append(sh)
		made.append(sh)
	m.set_meta("uniform", made)

static func worn(m: Node3D) -> bool:
	return m != null and not (m.get_meta("uniform", []) as Array).is_empty()

## the body's triangles of one of a character's meshes: [ArrayMesh, [the source surface of each]], or [] if none
## (once per character and mesh; hide_mode.gd warms them as the match starts)
static func shell_for(m: Node3D, mi: MeshInstance3D, i: int) -> Array:
	var key := "%s:%d" % [String(m.id), i]
	if _shells.has(key):
		return _shells[key]
	var out := ArrayMesh.new()
	var from: Array = []
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	var ok := PackedByteArray()
	ok.resize(mi.skin.get_bind_count())
	for b in mi.skin.get_bind_count():
		var nm := String(mi.skin.get_bind_name(b))
		if nm == "" and skel:
			nm = skel.get_bone_name(mi.skin.get_bind_bone(b))
		ok[b] = 1 if nm.get_slice(":", nm.get_slice_count(":") - 1) in BODY else 0
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		if arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null or arr[Mesh.ARRAY_TEX_UV] == null:
			continue
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var nv := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if nv == 0 or bones.is_empty():
			continue
		var per := bones.size() / nv
		var body := PackedByteArray()
		body.resize(nv)
		for v in nv:
			var sum := 0.0
			for j in per:
				var bi := bones[v * per + j]
				if bi < ok.size() and ok[bi] == 1:
					sum += wts[v * per + j]
			body[v] = 1 if sum >= 0.5 else 0
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(nv)
			for v in nv:
				idx[v] = v
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			if body[idx[t]] == 1 and body[idx[t + 1]] == 1 and body[idx[t + 2]] == 1:
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = keep
		var flags: int = mi.mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		from.append(s)
	var res: Array = [out, from] if not from.is_empty() else []
	_shells[key] = res
	return res

static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 red : source_color = vec3(0.84, 0.11, 0.09);
uniform float pull = 0.012;
// drawn a centimetre nearer the eye (or the light) than the body under it, so it always wins over the clothes: pushing
// it out along the normals left it under them on models whose normals point in (Glitch, 12 Dec)
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float d = length(vp.xyz);
	vp.xyz *= max(0.0, d - pull) / max(d, 0.0001);
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	float l = dot(t, vec3(0.299, 0.587, 0.114));
	// the cloth's own light and dark, folded into the red: dark seams and shadows, light where it catches the light
	ALBEDO = red * mix(0.5, 1.2, smoothstep(0.03, 0.7, l));
	ROUGHNESS = 0.66;
	RIM = 0.5;
	RIM_TINT = 0.6;
}
"""
	return _shader
