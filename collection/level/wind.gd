extends RefCounted
## The wind (Pete, 8 Dec: "make maps feel alive", the first batch): the trees, grass and flowers sway, with gusts
## rolling across the map downwind, and the grass and flowers part round whoever runs through them. The Fort's flag
## ripples. Both maps (the trees are the same three models on each).
## How: a swaying material in place of each one's own, drawing it as its StandardMaterial3D did (its colour, picture,
## roughness, vertex colours, sides) and bending it in the vertex shader, so it costs no nodes and no script time but
## the eight walkers' places once a frame (grass only). Each thing bends from its foot: the higher up, the more, so
## trunks barely move and the tops lean. Every tree, tuft and flower has its own beat (from where it stands).

const DIR := Vector2(0.8, 0.6)    # the way the wind blows (x, z)
const WALKERS := 8

## the swaying look (the StandardMaterial3D's parts it uses: albedo colour and picture, vertex colours, roughness,
## metallic, specular; CULL is put in)
const SWAY := """shader_type spatial;
render_mode CULL, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform bool use_vcol = false;
uniform bool vcol_srgb = false;
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform float tall = 1.0;        // the mesh's own height (its units): its top sways the full amount
uniform float amp = 0.3;         // metres its top leans in a full gust
uniform float flutter = 0.0;     // metres the leaves shiver, at the top
uniform float push = 0.0;        // metres a walker pushes its top aside (the grass and flowers)
uniform vec4 walkers[8];         // each walker's feet (world), w 1 if there
uniform vec2 wind = vec2(0.8, 0.6);

vec3 lin(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (use_vcol && vcol_srgb) {
		COLOR.rgb = lin(COLOR.rgb);
	}
	vec3 org = MODEL_MATRIX[3].xyz;   // where it stands (a MultiMesh's: each instance's own)
	float h = clamp(VERTEX.y / tall, 0.0, 1.0);
	float bend = h * h;
	vec2 wd = normalize(wind);
	vec2 across = vec2(-wd.y, wd.x);
	float seed = fract(sin(dot(org.xz, vec2(12.9898, 78.233))) * 43758.5453);
	// gusts: broad bands rolling across the map downwind (about one every 8 s), a little wavy
	float g = 0.5 + 0.5 * sin(dot(org.xz, wd) * 0.09 - TIME * 0.75 + sin(dot(org.xz, across) * 0.035) * 1.6);
	g = g * g * (3.0 - 2.0 * g);
	float lean = 0.3 + 0.7 * g;
	float sway = sin(TIME * (1.25 + seed * 0.5) + seed * 6.28) * (0.22 + 0.35 * g);
	float side = sin(TIME * 0.9 + seed * 10.7) * 0.14;
	vec3 off = (vec3(wd.x, 0.0, wd.y) * (lean + sway) + vec3(across.x, 0.0, across.y) * side) * amp * bend;
	if (flutter > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		off += flutter * h * (0.45 + 0.55 * g) * vec3(sin(TIME * 5.3 + wp.x * 3.1 + wp.y * 2.3),
				0.5 * sin(TIME * 4.4 + wp.z * 2.9 + wp.x), sin(TIME * 6.1 + wp.z * 3.7 + wp.x * 1.3));
	}
	if (push > 0.0) {
		vec2 p = vec2(0.0);
		for (int i = 0; i < 8; i++) {
			vec4 w = walkers[i];
			if (w.w > 0.0 && abs(org.y - w.y) < 1.6) {
				vec2 d = org.xz - w.xz;
				float r = length(d);
				p += d / max(r, 0.05) * (1.0 - smoothstep(0.15, 0.95, r)) * w.w;
			}
		}
		float pl = min(length(p), 1.0);
		if (pl > 0.001) {
			off.xz += normalize(p) * pl * push * bend;
			off.y -= pl * push * 0.55 * h;
		}
	}
	// the push is in world metres: back into the mesh's own units (its turn and its scale on each axis)
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += (off * m) / vec3(dot(m[0], m[0]), dot(m[1], m[1]), dot(m[2], m[2]));
}

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(tex, UV);
	}
	if (use_vcol) {
		c *= COLOR;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
}
"""

## a flag on a pole at its left edge (a QuadMesh in x, y, facing +z): waves run out along it, bigger towards the fly
## end, which droops a little
const FLAG := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(0.78, 0.26, 0.23, 1.0);
uniform float width = 1.8;
varying float shade;
void vertex() {
	float u = clamp(VERTEX.x / width + 0.5, 0.0, 1.0);
	float k = 5.5 / width;
	float ph = u * 5.5 - TIME * 5.2 + VERTEX.y * 0.8;
	float a = 0.03 + 0.15 * u;
	VERTEX.z += sin(ph) * a + sin(ph * 2.1 + 1.3) * a * 0.25;
	VERTEX.x -= u * u * 0.05 * (1.0 - cos(ph));
	VERTEX.y -= u * u * 0.07;
	float dzdx = cos(ph) * k * a + sin(ph) * 0.15 / width + cos(ph * 2.1 + 1.3) * 2.1 * k * a * 0.25;
	float dzdy = cos(ph) * 0.8 * a;
	NORMAL = normalize(vec3(-dzdx, -dzdy, 1.0));
	shade = 0.85 + 0.15 * sin(ph + 1.2);
}
void fragment() {
	ALBEDO = albedo.rgb * shade;
	ROUGHNESS = 0.85;
}
"""

static var _shaders := {}   # cull mode -> Shader
static var _made := {}      # [source material, tall, amp, flutter, push] -> its swaying copy

## a swaying copy of `src` (a StandardMaterial3D, or anything else: then a plain one): `tall` the mesh's own height in
## its units, `amp` and `flutter` metres, `push` metres the grass gives to a walker (0: doesn't). Made once each.
static func sway(src: Material, tall: float, amp: float, flutter := 0.0, push := 0.0) -> ShaderMaterial:
	var key := [src.get_instance_id() if src else 0, tall, amp, flutter, push]
	if _made.has(key):
		return _made[key]
	var b := src as BaseMaterial3D
	var cull := "cull_back"
	if b and b.cull_mode == BaseMaterial3D.CULL_DISABLED:
		cull = "cull_disabled"
	elif b and b.cull_mode == BaseMaterial3D.CULL_FRONT:
		cull = "cull_front"
	if not _shaders.has(cull):
		var sh := Shader.new()
		sh.code = SWAY.replace("CULL", cull)
		_shaders[cull] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[cull]
	if b:
		m.set_shader_parameter("albedo", b.albedo_color)
		if b.albedo_texture:
			m.set_shader_parameter("tex", b.albedo_texture)
			m.set_shader_parameter("use_tex", true)
		m.set_shader_parameter("use_vcol", b.vertex_color_use_as_albedo)
		m.set_shader_parameter("vcol_srgb", b.vertex_color_is_srgb)
		m.set_shader_parameter("roughness", b.roughness)
		m.set_shader_parameter("metallic", b.metallic)
		m.set_shader_parameter("specular", b.metallic_specular)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("amp", amp)
	m.set_shader_parameter("flutter", flutter)
	m.set_shader_parameter("push", push)
	m.set_shader_parameter("wind", DIR)
	m.set_shader_parameter("walkers", _no_walkers())
	_made[key] = m
	return m

## a tree's swaying look (its one surface; trees are unit high in their own units)
static func tree(src: Material) -> ShaderMaterial:
	return sway(src, 1.0, 0.22, 0.05)

## every surface of `mesh` swaying: an ArrayMesh copy with the swaying materials in (the MultiMeshes' grass and flowers)
static func sway_mesh(mesh: Mesh, tall: float, amp: float, flutter: float, push: float) -> ArrayMesh:
	var out := mesh.duplicate() as ArrayMesh
	for s in out.get_surface_count():
		out.surface_set_material(s, sway(out.surface_get_material(s), tall, amp, flutter, push))
	return out

## the walkers' feet into these materials (up to eight; the grass parts round them)
static func walk(mats: Array, fighters: Array) -> void:
	var w := _no_walkers()
	var n := 0
	for f in fighters:
		if n >= WALKERS:
			break
		if f.alive:
			var p: Vector3 = f.global_position
			w[n] = Vector4(p.x, p.y, p.z, 0.55 if f.downed else 1.0)
			n += 1
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("walkers", w)

static func _no_walkers() -> PackedVector4Array:
	var w := PackedVector4Array()
	w.resize(WALKERS)
	return w

## the rippling flag, `size` (width, height), coloured `col`: a mesh to put where the flag's box was
static func flag(size: Vector2, col: Color) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.subdivide_width = 14
	q.subdivide_depth = 5
	var sh := Shader.new()
	sh.code = FLAG
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("width", size.x)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Flag"
	mi.mesh = q
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi
