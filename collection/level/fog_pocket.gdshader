shader_type fog;
// Local fog (level/fog_pocket.gd): a pocket of mist, steam or smoke drifting through itself, torn into wisps, thicker low
// down and soft at its edges. Only drawn with volumetric fog on (Settings → Graphics → Light shafts).

uniform sampler3D noise_tex : repeat_enable, filter_linear;
uniform float density = 0.04;               // per metre, at its thickest
uniform float boost = 0.0;                  // extra, set from the script (the cave's smoke after a blast)
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 emission : source_color = vec3(0.0);
uniform float scale = 0.2;                  // noise copies per metre
uniform vec3 drift = vec3(0.0, 0.3, 0.0);   // how it moves, m/s
uniform float low = 0.5;                    // 0: even top to bottom, 1: all at the bottom
uniform float edge = 0.6;                   // metres of soft edge
uniform float breakup = 0.6;                // 0: smooth, 1: torn into wisps

void fog() {
	vec3 p = (WORLD_POSITION - drift * TIME) * scale;
	float n = texture(noise_tex, p).r * 0.65
		+ texture(noise_tex, p * 2.7 + vec3(0.31, 0.17, 0.53) - vec3(0.0, TIME * 0.05, 0.0)).r * 0.35;
	float wisps = mix(1.0, smoothstep(0.3, 0.72, n) * 1.6, breakup);
	float h = mix(1.0, pow(clamp(1.0 - UVW.y, 0.0, 1.0), 1.6) * 2.0, low);
	float e = clamp(-SDF / edge, 0.0, 1.0);
	DENSITY = (density + boost) * wisps * h * e;
	ALBEDO = albedo;
	EMISSION = emission;
}
