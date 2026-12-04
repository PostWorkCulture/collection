shader_type spatial;
// The Valley's rocks and the Fort's boulders (rock_look.gd; Pete, 4 Dec: "improve the rock textures without losing
// too much of the style"). Still 1v1's cartoon rock drawing (cracks, specks, soft blotches), but:
// - laid on in world space from three sides (triplanar) at one size everywhere, so it no longer stretches down 50 m
//   cliffs or shows the same faces on every boulder; a second, larger copy breaks up the repeat
// - the cracks are cut in: the drawing doubles as a height map, so cracks and blotches catch the light at their edges
// - painted shape: a lighter, warmer top to every face that looks up, a darker cool foot near the ground and water,
//   faint layered bands, and big soft patches of warmer and cooler grey
// - a cap of the meadow's grass on the flattest tops, with a broken painted edge
// Matte, as the shared "matte" finish (materials.gd).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blotch : filter_linear_mipmap, repeat_enable;   // tiling soft noise (rock_look.gd)
uniform vec4 tint : source_color = vec4(0.48, 0.46, 0.42, 1.0);
uniform vec4 grass : source_color = vec4(0.41, 0.64, 0.22, 1.0);
uniform float tile = 12.0;          // metres per copy of the drawing (its cracks stay bold, as 1v1's)
uniform float bump = 0.8;           // how deep the drawn cracks are cut
uniform float grass_on = 1.0;       // 0: no grass caps (the cave)
uniform float water_y = -0.494;     // (valley.gd WATER_Y) the wet foot is darkest here
uniform float roughness_v = 0.88;
uniform float specular_v = 0.3;
uniform bool use_vc = false;        // the source material drew its vertex colours

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

// the drawing from three sides; bias softens it (for the height: the blocky specks don't become bumps)
float tri(sampler2D t, vec3 p, vec3 w, float scale, float bias) {
	vec3 q = p / scale;
	return texture(t, q.zy, bias).r * w.x + texture(t, q.xz, bias).r * w.y + texture(t, q.xy, bias).r * w.z;
}

// (the same, for the noise: a shader function takes one kind of sampler)
float tri_n(vec3 p, vec3 w, float scale) {
	vec3 q = p / scale;
	return texture(blotch, q.zy).r * w.x + texture(blotch, q.xz).r * w.y + texture(blotch, q.xy).r * w.z;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = tri_w(n);
	float d = tri(drawing, wpos, w, tile, 0.0);
	float d2 = tri(drawing, wpos + vec3(3.1, 1.7, 5.3), w, tile * 3.3, 2.5);
	float big = tri_n(wpos, w, 26.0);
	float small = tri_n(wpos, w, 5.0);
	// the drawing: its bold dark cracks kept crisp, its blocky specks and blotches softened, the big copy's soft
	// shading over it (not its lines)
	// (a crack stays dark when blurred, a little square speck doesn't: only the cracks are drawn crisp)
	float dblur = tri(drawing, wpos, w, tile, 2.2);
	float lines = smoothstep(0.52, 0.32, d) * smoothstep(0.9, 0.74, dblur);
	float soft = smoothstep(0.45, 1.0, tri(drawing, wpos, w, tile, 1.5));
	float soft2 = smoothstep(0.55, 1.0, d2);
	vec3 col = tint.rgb * (0.78 + 0.3 * soft) * (0.9 + 0.14 * soft2) * (1.0 - 0.62 * lines);
	if (use_vc) {
		col *= COLOR.rgb;
	}
	// big soft patches: warmer here, cooler there
	col *= mix(vec3(0.92, 0.95, 1.02), vec3(1.07, 1.02, 0.94), smoothstep(0.3, 0.7, big));
	col *= 0.9 + 0.2 * small;
	// faint layers, as if laid down in bands, wobbling with the noise
	float band = sin(wpos.y * 2.1 + big * 7.0 + small * 2.0);
	col *= 1.0 + 0.05 * smoothstep(0.6, 1.0, band) - 0.04 * smoothstep(0.6, 1.0, -band);
	// painted light: tops warm and pale, undersides and sides facing down a touch cooler
	col *= mix(vec3(0.9, 0.93, 1.0), vec3(1.0), smoothstep(-0.6, 0.1, n.y));
	col = mix(col, col * vec3(1.16, 1.12, 1.03), smoothstep(0.35, 0.9, n.y));
	// the foot: darker and cooler near the water line and the ground, fading out over 2.5 m
	float foot = 1.0 - smoothstep(water_y + 0.1, water_y + 2.6, wpos.y + small * 0.6);
	col *= mix(vec3(1.0), vec3(0.72, 0.75, 0.74), foot);
	// grass on the flattest tops, its edge broken by the noise and the drawing
	// (in patches, not a whole top: the rock shows through between them)
	float cap = grass_on * smoothstep(0.8, 0.86, n.y + (small - 0.5) * 0.22 + (d - 0.8) * 0.15)
		* smoothstep(0.46, 0.6, small * 0.4 + big * 0.8 + (d - 0.8) * 0.2) * 0.9;
	vec3 g = grass.rgb * vec3(0.5, 0.56, 0.5) * (0.85 + 0.3 * small) * mix(1.0, d, 0.3);
	col = mix(col, g, cap);
	ALBEDO = col;
	ROUGHNESS = mix(roughness_v, 0.95, cap);
	SPECULAR = specular_v * (1.0 - cap * 0.5);
	// the drawn cracks cut in (bump from the drawing's height, screen-space; fades out far away so it doesn't shimmer)
	float h = (1.0 - lines) * 0.8 + small * 0.6;   // (only the cracks cut in, not the specks)
	float fade = 1.0 - smoothstep(25.0, 70.0, length(VERTEX));
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float hx = dFdx(h);
	float hy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	float k = bump * fade * (1.0 - cap) * 0.02;   // metres of depth per unit of h
	NORMAL = normalize(abs(det) * NORMAL - grad * k);
}
