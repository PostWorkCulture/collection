shader_type spatial;
// A blast's ball of fire (weapons/fx.gd fire()): a lumpy ball in flat bands of colour, white-hot in the middle through
// yellow and orange to red at its edge, that burns away in holes as it grows (`age` 0 to 1) and leaves its coolest
// band as dark smoke. Drawn, not real: solid colour with hard edges, no soft glow (studio rules: fun and cartoony).
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float age = 0.0;
instance uniform float seed = 0.0;

void vertex() {
	vec2 uv = UV * vec2(2.0, 1.0) + vec2(seed, -age * 0.35);
	float n = textureLod(noise, uv, 0.0).r;
	// lumps, none at the poles (where the ball's points meet)
	VERTEX += NORMAL * (n - 0.5) * 0.34 * sin(UV.y * 3.14159);
}

void fragment() {
	vec2 uv = UV * vec2(2.0, 1.0) + vec2(seed, -age * 0.35);
	float n = texture(noise, uv).r * 0.7 + texture(noise, uv * 2.0 + vec2(0.37, 0.11)).r * 0.3;
	float burn = age * 1.2 - 0.12;
	if (n < burn) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// hottest where the ball faces you, cooler to its edge and as it ages: white-hot, yellow, orange, red
	float heat = facing * 0.7 + n * 0.6 - age * 0.8;
	vec3 c = vec3(0.7, 0.07, 0.01);
	c = mix(c, vec3(0.95, 0.3, 0.0), smoothstep(0.3, 0.33, heat));
	c = mix(c, vec3(1.0, 0.62, 0.02), smoothstep(0.6, 0.63, heat));
	c = mix(c, vec3(1.0, 0.9, 0.45), smoothstep(0.95, 0.98, heat));
	// burning out: the coolest band turns to dark smoke
	c = mix(c, vec3(0.05, 0.04, 0.035), smoothstep(0.35, 0.8, age) * (1.0 - smoothstep(0.14, 0.17, heat)));
	// the rim of each hole glows
	c = mix(vec3(1.0, 0.7, 0.1), c, smoothstep(0.0, 0.035, n - burn));
	ALBEDO = c;
}
