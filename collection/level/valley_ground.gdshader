// The Valley's ground (valley.gd _ground_look). 1v1 paints it with a colour per point on a 0.65 m grid (grass greens,
// path browns, sand) under one grass drawing, so where a path meets the grass the colours fade over two or three
// metres and the path wears the grass's strokes (Pete, 4 Dec: "Valley looks washed out and not as sharp as Mansion").
// Here the fade from grass to path is tightened to a crisp, slightly wavy edge, the cartoon way, and only the grass
// keeps the grass strokes: the paths get the shared gravel drawing (style/kit_gravel.png) instead.
// Colours that aren't between grass and path (sand, dark greens, rock tops) are left as they were.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dirt_mean = vec3(0.5);       // dirt_tex's average (linear), so it only adds detail
uniform float dirt_tile = 0.5;            // dirt_tex repeats per metre
uniform float dirt_detail = 0.6;          // how much of it shows
uniform vec3 grass_ref = vec3(0.25, 0.5, 0.0625);    // 1v1's grass and path colours (sRGB, as on the points)
uniform vec3 dirt_ref = vec3(0.375, 0.3125, 0.125);
uniform float edge = 0.12;                // half the sharpened edge, as a share of the old fade
uniform float wobble = 0.22;              // how far the edge wanders
uniform float roughness_v = 0.95;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec3 vc = COLOR.rgb;
	vec3 axis = grass_ref - dirt_ref;
	float t = clamp(dot(vc - dirt_ref, axis) / dot(axis, axis), 0.0, 1.0);   // 0 path .. 1 grass
	float near = 1.0 - smoothstep(0.06, 0.14, distance(vc, dirt_ref + axis * t));
	float n = vnoise(wpos.xz * 0.9) * 0.65 + vnoise(wpos.xz * 2.7 + 17.0) * 0.35;
	float ts = smoothstep(0.5 - edge, 0.5 + edge, t + (n - 0.5) * wobble);
	vec3 c = vc + axis * (ts - t) * near;
	float grassy = mix(1.0, ts, near);
	vec3 g = texture(grass_tex, UV).rgb;
	vec3 d = mix(vec3(1.0), texture(dirt_tex, wpos.xz * dirt_tile).rgb / max(dirt_mean, vec3(0.05)), dirt_detail);
	ALBEDO = to_linear(c) * mix(d, g, grassy);
	ROUGHNESS = roughness_v;
	SPECULAR = 0.3;
}
