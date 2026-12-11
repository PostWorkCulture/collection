// Lighthouse Cove's built finishes (cove_kit.gd material(), phase 5): one shader, one material per finish, the patterns
// drawn in world space so they run on across the many boxes a wall is made of:
// 0 render: the cottages' pastel limewash: soft, uneven, a little lighter where the sun's bleached it, darker low down
// 1 ashlar: cut stone blocks in courses with pale mortar (the harbour, the terrace walls, steps, plinths)
// 2 slate: roof slates in staggered rows, each its own shade, a dark line under each row
// 3 planks: boards with a grain (weatherboard on the walls, decking on the floors), each its own shade
// 4 cobbles: rounded setts with dark joints
// 5 plain: an even finish with a little mottling (metal, sand)
// Walls use (along the wall, up); floors and tops (x, z); slopes as walls, so slates and boards run level.
// The joints are cut in a little (screen-space bump), fading out far away.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 colour : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform int pattern = 0;
// (the second review, 10 Dec: the tide didn't show) everything below high water is darker and wet, with a band of
// green weed just under the mark, so the quay, the harbour wall, the pier's legs and the steps show how high it comes
uniform float high_y = 1.4;
uniform vec4 dry = vec4(-43.0, -57.0, -11.0, -20.0);   // (x0, z0, x1, z1: the tunnel and the pub's cellar, sealed from the sea)
uniform float tint = 0.08;      // how much each block, slate or board varies

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.03 + 7.1) * 0.3 + vnoise(p * 4.1 + 13.7) * 0.15;
}

// a running bond: which block (id) and how far from its edge (0 at the joint), blocks w x h, every other row half over
vec2 bond(vec2 p, float w, float h) {
	float row = floor(p.y / h);
	float x = p.x / w + 0.5 * mod(row, 2.0);
	vec2 cell = vec2(floor(x), row);
	vec2 f = vec2(fract(x) * w, fract(p.y / h) * h);
	float d = min(min(f.x, w - f.x), min(f.y, h - f.y));
	return vec2(hash(cell + 3.7), d);
}

void fragment() {
	vec3 n = normalize(wnrm);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(20.0, 60.0, dist);
	vec2 p;
	if (abs(n.y) > 0.95) {
		p = wpos.xz;
	} else {
		vec2 h = normalize(vec2(-n.z, n.x) + vec2(1e-4, 0.0));
		p = vec2(dot(wpos.xz, h), wpos.y);
	}
	vec3 col = colour.rgb;
	float r = rough;
	float bump = 0.0;
	float wash = fbm(p * 0.35 + wpos.xz * 0.05);
	if (pattern == 0) {
		// limewash: broad soft patches, a fine grain close up, sun-bleached a touch up high, grimier at the foot
		col *= 0.9 + 0.16 * wash;
		col *= 1.0 + (vnoise(p * 9.0) - 0.5) * 0.06 * near;
		col = mix(col, col * vec3(0.86, 0.84, 0.8), smoothstep(0.9, 0.0, fract(wpos.y / 4.2)) * 0.18 * (1.0 - abs(n.y)));
		bump = vnoise(p * 6.0) * 0.4;
	} else if (pattern == 1) {
		vec2 b = bond(p, 0.95, 0.42);
		float joint = 1.0 - smoothstep(0.015, 0.045, b.y);
		col *= (1.0 - tint) + 2.0 * tint * b.x;
		col *= 0.92 + 0.12 * wash;
		col = mix(col, vec3(0.83, 0.8, 0.74), joint * 0.85);
		bump = (1.0 - joint) * smoothstep(0.0, 0.12, b.y);
	} else if (pattern == 2) {
		vec2 b = bond(p * vec2(1.0, 1.0), 0.36, 0.17);
		float row_y = fract(p.y / 0.17);
		float under = smoothstep(0.25, 0.0, row_y);      // the shadow under each row's lower edge
		float gap = 1.0 - smoothstep(0.008, 0.02, b.y);
		col *= (1.0 - tint) + 2.0 * tint * b.x;
		col *= 1.0 - 0.28 * under - 0.4 * gap;
		col *= 0.94 + 0.1 * wash;
		r = mix(rough, rough - 0.15, b.x);
		bump = row_y - gap;
	} else if (pattern == 3) {
		float bw = abs(n.y) > 0.95 ? 0.22 : 0.24;
		vec2 q = abs(n.y) > 0.95 ? p.yx : p;
		float board = floor(q.y / bw);
		float along = q.x + hash(vec2(board, 1.0)) * 7.0;
		float seg = floor(along / 2.4);                     // board ends
		float id = hash(vec2(board, seg));
		float gy = fract(q.y / bw) * bw;
		float gx = fract(along / 2.4) * 2.4;
		float seam = 1.0 - smoothstep(0.008, 0.022, min(min(gy, bw - gy), min(gx, 2.4 - gx) * 2.0));
		float grain = vnoise(vec2(along * 1.2, q.y * 40.0)) * 0.6 + vnoise(vec2(along * 4.0, q.y * 90.0)) * 0.4;
		col *= (1.0 - tint) + 2.0 * tint * id;
		col *= 0.9 + 0.18 * grain;
		col *= 1.0 - 0.45 * seam;
		bump = (1.0 - seam) + grain * 0.2;
	} else if (pattern == 4) {
		vec2 b = bond(p, 0.42, 0.34);
		float joint = 1.0 - smoothstep(0.02, 0.07, b.y);
		col *= (1.0 - tint) + 2.0 * tint * b.x;
		col *= 1.0 - 0.5 * joint;
		bump = smoothstep(0.0, 0.14, b.y);
	} else {
		col *= 0.94 + 0.1 * wash;
		bump = wash * 0.3;
	}
	bool dry_in = wpos.x > dry.x && wpos.z > dry.y && wpos.x < dry.z && wpos.z < dry.w;
	float mark = high_y + 0.12 * (vnoise(vec2(dot(wpos.xz, vec2(0.7, 0.7)), 0.0) * 1.7) - 0.5);
	float wet = dry_in ? 0.0 : 1.0 - smoothstep(mark - 0.04, mark + 0.04, wpos.y);
	float weed = wet * smoothstep(mark - 0.75, mark - 0.12, wpos.y) * (0.55 + 0.45 * vnoise(p * 3.1));
	col = mix(col, col * vec3(0.56, 0.6, 0.56), wet * 0.8);
	col = mix(col, vec3(0.24, 0.32, 0.15), weed * 0.6);
	r = mix(r, 0.32, wet * 0.6);
	ALBEDO = col;
	ROUGHNESS = r;
	METALLIC = metal;
	SPECULAR = 0.35;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.02 * near * smoothstep(2.0, 6.0, dist)   /* (the third review, 11 Dec: close up the screen-space bump broke into blocks and streaks) */);
}
