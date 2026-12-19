// Toybox's room and furniture (level/toybox_look.gd, plan phase 4): one shader, one material per finish, the patterns
// drawn in world space so they run on across the many boxes a piece is made of, and big, because you are 7.5 cm tall:
// 0 paint: an even finish with a little mottling (painted wood, plaster, the toys not dressed yet)
// 1 floorboards: boards 3.6 m wide (12 cm at life size) with their grain, knots, gaps and nail heads
// 2 wallpaper: soft stripes, a border of bunting, the skirting board along the foot of the wall
// 3 rug: wool tufts, in rings of colour round `centre`
// 4 furniture wood: boards with a grain, up and down on upright faces
// 5 cloth: a weave, a print (`print`: 1 ticking, 2 spots, 3 gingham, 4 knit, 5 wide stripes), quilting `size` m square
// 6 building bricks: 2 x 1 x 1 m plastic bricks in a running bond, a stud on every metre of their tops
// 7 books: `print` 0 a row standing on a shelf (spines west, their tops the pages' edges), 1 a stack lying flat
// 8 enamel: plain and glossy (the lamp, metal)
// 9 card: corrugated cardboard (the box fort, the shoeboxes): its flutes, a band of tape where two boxes are stacked,
//   a printed "this way up" mark now and then
// 10 modules: a toy built of plastic sections `size` m tall, one colour after another (the marble run's tower)
// 11 dollhouse: round `centre`: painted boards outside, a wallpaper of its own in each room (by storey and room), white
//   skirting and picture rail, a chequered floor on each storey, shingles on the roof
// 12 toy paint: glossy paint in the mesh's own corner colours (the rides and the toys that harm, toys/toy_parts.gd)
// Upright faces use (along the face, up); floors and tops (x, z).
// The bevels, puffs and studs lean the normal by the pattern's own slope (worked out, not from screen-space
// differences: the Cove's shader, the third review, 11 Dec, found those break into blocks close up).
// The sun through the window (the cost cut after phase 4): the map's sun lights the whole room through its walls; where
// a line from the pixel towards the sun passes through the window's glass, light() makes that sun `beam` times
// stronger, so the patch of sun and the glazing bars' shadows cost no light and no shadow pass of their own, and
// whatever the sun's own shadows fall across (the castle, the furniture) shades the patch too.
shader_type spatial;

uniform vec4 colour : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 colour2 : source_color = vec4(1.0);
uniform vec4 colour3 : source_color = vec4(1.0);
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform int pattern = 0;
uniform int print = 0;
uniform float size = 1.0;
uniform float seed = 0.0;
uniform float tint = 0.08;       // how much each board, brick or tuft varies
uniform vec3 centre = vec3(0.0); // the rug's middle
uniform vec2 room = vec2(75.0, 65.0);   // the room's half size: past it is the inside of the wall (the mouse tunnel)
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);     // towards the sun (toybox_look.gd sun_dir(), turned round)
uniform vec4 win = vec4(0.0);                  // the window's glass: x0, x1, y0, y1, on the plane z = win_z
uniform vec4 win_bars = vec4(0.0);             // its glazing bars: two uprights' x, the cross bar's y, half a bar's width
uniform float win_z = -65.5;
uniform float beam = 1.2;                      // how much stronger the sun is where it comes in by the window
uniform vec3 beam_tint : source_color = vec3(1.0, 0.9, 0.72);
uniform float sway = 0.0;                      // the curtains (toybox_life.gd): how far their hems breathe into the room, metres
uniform float sway_top = 62.7;                 // their rail: nothing moves there

varying vec3 wpos;
varying vec3 wnrm;
varying float sunpatch;                        // 1 where the sun reaches this pixel through the glass

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (sway > 0.0) {   // a cloth hanging in a draught: still at its rail, most at its hem, in slow waves along it
		float h = clamp((sway_top - wpos.y) / 40.0, 0.0, 1.0);
		float g = sin(TIME * 0.8 + wpos.x * 0.3) * 0.5 + sin(TIME * 0.47 + wpos.x * 0.13 + 1.7) * 0.5;
		VERTEX.z += sway * h * h * (0.3 + 0.4 * g);
		VERTEX.x += sway * h * h * g * 0.1;
	}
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

vec3 srgb(vec3 c) {
	return pow(c, vec3(2.2));
}

// boards bw wide running along q.x, their ends every bl: each board's own number, how far from its edge and which way
// that lies, its grain and its knots
void boards(vec2 q, float bw, float bl, out float id, out float edge, out vec2 gd, out float grain, out float knot) {
	float row = floor(q.y / bw);
	float along = q.x + hash(vec2(row, 1.0 + seed)) * bl;
	float seg = floor(along / bl);
	id = hash(vec2(row, seg) + seed);
	float gy = fract(q.y / bw) * bw;
	float gx = fract(along / bl) * bl;
	float ey = min(gy, bw - gy);
	float ex = min(gx, bl - gx);
	if (ey < ex) {
		edge = ey;
		gd = vec2(0.0, gy < bw - gy ? 1.0 : -1.0);
	} else {
		edge = ex;
		gd = vec2(gx < bl - gx ? 1.0 : -1.0, 0.0);
	}
	float warp = vnoise(vec2(along * 0.045, q.y * 0.5) + id * 37.0);
	float rings = sin((q.y + warp * 2.2) * (11.0 / bw) + id * 40.0);
	grain = mix(0.5 + 0.5 * rings, vnoise(vec2(along * 0.4, q.y * (40.0 / bw))), 0.35);
	vec2 kc = vec2(floor(along / 14.0), row);
	vec2 kp = vec2(fract(along / 14.0) * 14.0 - 7.0 - (hash(kc + 2.3) - 0.5) * 8.0, gy - bw * (0.3 + 0.4 * hash(kc + 5.5)));
	knot = hash(kc + 9.1 + seed) > 0.7 ? 1.0 - smoothstep(0.1, 0.42, length(kp * vec2(0.6, 1.0)) / (bw * 0.28)) : 0.0;
}

vec3 bookcol(float id) {
	float k = floor(id * 7.0);
	if (k < 1.0) { return vec3(0.70, 0.31, 0.35); }
	if (k < 2.0) { return vec3(0.31, 0.45, 0.68); }
	if (k < 3.0) { return vec3(0.49, 0.61, 0.52); }
	if (k < 4.0) { return vec3(0.17, 0.49, 0.56); }
	if (k < 5.0) { return vec3(0.91, 0.60, 0.55); }
	if (k < 6.0) { return vec3(0.90, 0.85, 0.74); }
	return vec3(0.44, 0.34, 0.50);
}

float jit(float i) {
	return (hash(vec2(i, 7.3 + seed)) - 0.5) * 0.5;
}

void fragment() {
	vec3 n = normalize(wnrm);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 70.0, dist);    // the middling detail
	float nearw = 1.0 - smoothstep(6.0, 18.0, dist);    // the finest (threads, page edges): it would shimmer far off
	bool flat_face = abs(n.y) > 0.9;
	vec3 tu;
	vec3 tv;
	if (flat_face) {
		tu = vec3(1.0, 0.0, 0.0);
		tv = vec3(0.0, 0.0, 1.0);
	} else {
		vec2 h = normalize(vec2(-n.z, n.x) + vec2(1e-4, 0.0));
		tu = vec3(h.x, 0.0, h.y);
		tv = vec3(0.0, 1.0, 0.0);
	}
	vec2 p = vec2(dot(wpos, tu), dot(wpos, tv));
	float aa = fwidth(p.x) + fwidth(p.y);     // a pixel's width on the face, in metres
	vec3 col = colour.rgb;
	float r = rough;
	vec2 tilt = vec2(0.0);                    // the surface's slope along p's two axes
	float wash = fbm(p * 0.12 + wpos.xz * 0.02 + seed);
	if (pattern == 1) {
		float id;
		float edge;
		float grain;
		float knot;
		vec2 gd;
		boards(p, 3.6, 52.0, id, edge, gd, grain, knot);
		float vis = clamp(0.2 / max(aa, 1e-4), 0.0, 1.0);
		float seam = (1.0 - smoothstep(0.035, 0.08 + aa, edge)) * vis;
		col *= (1.0 - tint) + 2.0 * tint * id;
		col *= 0.84 + 0.2 * grain;
		col *= 0.95 + 0.1 * wash;
		col = mix(col, col * vec3(0.45, 0.34, 0.27), knot * 0.85);
		col *= 1.0 - 0.78 * seam;
		// two nail heads at each board's end
		float gx = min(fract((p.x + hash(vec2(floor(p.y / 3.6), 1.0 + seed)) * 52.0) / 52.0), 1.0 - fract((p.x + hash(vec2(floor(p.y / 3.6), 1.0 + seed)) * 52.0) / 52.0)) * 52.0;
		float gy = fract(p.y / 3.6) * 3.6;
		float nail = 1.0 - smoothstep(0.09, 0.13, length(vec2(gx - 0.7, abs(gy - 1.8) - 1.0)));
		col = mix(col, vec3(0.05, 0.05, 0.055), nail * 0.85 * near);
		tilt = gd * (1.0 - smoothstep(0.0, 0.3, edge)) * 0.4 * near;
		r = mix(rough - 0.1 * grain, 0.92, seam);
	} else if (pattern == 2) {
		bool inside_wall = abs(wpos.x) > room.x + 0.6 || abs(wpos.z) > room.y + 0.6;
		if (inside_wall || flat_face) {
			if (inside_wall) {
				col *= vec3(0.5, 0.43, 0.38);    // bare lath and plaster
			}
			col *= 0.86 + 0.24 * wash;
		} else {
			float y = wpos.y;
			float st = abs(fract(p.x / 3.2) - 0.5);
			col = mix(colour.rgb, colour2.rgb, smoothstep(0.24, 0.26, st));
			col *= 0.96 + 0.07 * wash;
			// a border of bunting: flags 2.2 m wide hung from a string
			float u = p.x / 2.2;
			float fl = 1.0 - abs(fract(u) - 0.5) * 2.0;
			float hang = (36.4 - y) / 3.0;
			float flag = step(0.0, hang) * (1.0 - smoothstep(fl - 0.05, fl, hang));
			float fid = hash(vec2(floor(u), 5.0));
			vec3 fc = fid < 0.34 ? srgb(vec3(0.44, 0.56, 0.82)) : (fid < 0.67 ? srgb(vec3(0.91, 0.6, 0.66)) : srgb(vec3(0.62, 0.82, 0.71)));
			col = mix(col, fc, flag * 0.9);
			col = mix(col, srgb(vec3(0.45, 0.4, 0.36)), (1.0 - smoothstep(0.05, 0.1, abs(y - 36.45))) * 0.8);
			// the skirting board: 3 m of white paint with a bead near its top, and its shadow on the paper
			float sk = 1.0 - smoothstep(2.98, 3.02, y);
			vec3 skc = colour3.rgb * (0.95 + 0.05 * wash);
			skc *= 1.0 - 0.35 * (1.0 - smoothstep(0.03, 0.08, abs(y - 2.45)));
			skc *= 1.0 + 0.06 * smoothstep(2.5, 2.95, y);
			col = mix(col, skc, sk);
			col *= 1.0 - 0.2 * (1.0 - sk) * (1.0 - smoothstep(3.0, 4.0, y));
			col *= 1.0 - 0.16 * smoothstep(66.0, 72.0, y);    // the corner under the ceiling
			tilt.y = (1.0 - smoothstep(0.0, 0.12, abs(y - 2.45))) * sign(y - 2.45) * 0.5 * sk;
			r = mix(rough, 0.5, sk);
		}
	} else if (pattern == 3) {
		float rr = length(wpos.xz - centre.xz) + (vnoise(wpos.xz * 0.7) - 0.5) * 0.3;
		vec3 c = colour.rgb;
		c = mix(c, colour3.rgb, smoothstep(18.8, 19.0, rr) - smoothstep(20.6, 20.8, rr));
		c = mix(c, colour2.rgb, smoothstep(18.0, 18.12, rr) - smoothstep(18.4, 18.52, rr));
		c = mix(c, colour2.rgb, smoothstep(21.2, 21.32, rr) - smoothstep(21.6, 21.72, rr));
		c = mix(c, colour2.rgb, smoothstep(22.9, 23.1, rr));
		float nt = (1.0 - smoothstep(12.0, 38.0, dist)) * (1.0 - smoothstep(0.04, 0.13, aa));   // (the tufts fade before they are a pixel wide)
		vec2 t = wpos.xz / 0.18;
		vec2 ti = floor(t);
		vec2 tf = fract(t) - 0.5 - (vec2(hash(ti + 1.7), hash(ti + 4.2)) - 0.5) * 0.4;
		float td = length(tf);
		float tuft = 1.0 - smoothstep(0.15, 0.6, td);
		col = c * mix(0.96, (1.0 - tint * 0.5) + tint * hash(ti + seed), nt) * mix(0.93, 0.84 + 0.18 * tuft, nt);
		col *= 0.93 + 0.12 * wash;
		// (no lean on the tufts: under the courtyard's low light it drew hard light and dark rows; played 19 Dec)
		r = 0.97;
	} else if (pattern == 4) {
		bool lie = flat_face && print != 1;
		vec2 q = lie ? p : p.yx;
		float id;
		float edge;
		float grain;
		float knot;
		vec2 gd;
		boards(q, size, 64.0, id, edge, gd, grain, knot);
		float vis = clamp(0.15 / max(aa, 1e-4), 0.0, 1.0);
		float seam = (1.0 - smoothstep(0.02, 0.05 + aa, edge)) * vis;
		if (print == 2) {   // painted: the grain only just shows through
			col *= (1.0 - tint * 0.4) + 0.8 * tint * id;
			col *= 0.95 + 0.07 * grain;
			col *= 0.96 + 0.07 * wash;
			col *= 1.0 - 0.3 * seam;
		} else {
			col *= (1.0 - tint) + 2.0 * tint * id;
			col *= 0.85 + 0.2 * grain;
			col *= 0.95 + 0.1 * wash;
			col = mix(col, col * vec3(0.5, 0.4, 0.33), knot * 0.6);
			col *= 1.0 - 0.45 * seam;
		}
		vec2 gp = lie ? gd : gd.yx;
		tilt = gp * (1.0 - smoothstep(0.0, 0.14, edge)) * 0.3 * near;
		r = rough - 0.08 * grain;
	} else if (pattern == 5) {
		vec3 c = colour.rgb;
		if (print == 1) {
			float s = fract(p.x / 1.4);
			float st = (1.0 - smoothstep(0.05, 0.07, abs(s - 0.5))) + (1.0 - smoothstep(0.012, 0.026, abs(s - 0.36))) + (1.0 - smoothstep(0.012, 0.026, abs(s - 0.64)));
			c = mix(c, colour2.rgb, clamp(st, 0.0, 1.0));
		} else if (print == 2) {
			vec2 g = p / 2.4;
			g.x += 0.5 * mod(floor(g.y), 2.0);
			c = mix(c, colour2.rgb, 1.0 - smoothstep(0.2, 0.23 + aa, length(fract(g) - 0.5)));
		} else if (print == 3) {
			c = mix(c, colour2.rgb, 0.5 * (step(0.5, fract(p.x / 2.0)) + step(0.5, fract(p.y / 2.0))));
		} else if (print == 4) {
			c = mix(c, colour2.rgb, step(0.5, fract(p.y / 6.0)) * 0.85);
			float k = sin((p.y / 0.4 + abs(fract(p.x / 0.56) - 0.5) * 1.7) * 6.2832);
			c *= mix(1.0, 0.84 + 0.16 * k, 1.0 - smoothstep(10.0, 30.0, dist));
		} else if (print == 5) {
			c = mix(c, colour2.rgb, smoothstep(0.46, 0.54, abs(fract((wpos.x + wpos.z) / 2.8) - 0.5) * 2.0));   // (a hanging cloth in folds: by where it hangs, not by the fold's own turn)
		}
		float wv = 0.5 + 0.25 * (sin(p.x * 80.0) + sin(p.y * 80.0));
		c *= mix(1.0, 0.9 + 0.13 * wv, nearw);
		c *= 0.93 + 0.12 * wash;
		if (size > 0.01) {
			vec2 qf = fract(p / size) - 0.5;
			vec2 aq = 0.5 - abs(qf);
			float qe;
			vec2 qg;
			if (aq.x < aq.y) {
				qe = aq.x * size;
				qg = vec2(-sign(qf.x), 0.0);
			} else {
				qe = aq.y * size;
				qg = vec2(0.0, -sign(qf.y));
			}
			float puff = smoothstep(0.0, size * 0.42, qe);
			c *= 0.78 + 0.22 * puff;
			tilt = qg * (1.0 - puff) * 0.6;
			float dash = step(0.45, fract((aq.x < aq.y ? p.y : p.x) / 0.7));
			c = mix(c, colour3.rgb, (1.0 - smoothstep(0.04, 0.08 + aa, qe)) * dash * 0.9 * near);
		}
		col = c;
		r = 0.95;
	} else if (pattern == 6) {
		float share = float(print) * 0.01;
		if (flat_face && n.y > 0.0) {
			vec2 f = fract(wpos.xz) - 0.5;
			float d = length(f);
			float row = floor(wpos.z);
			float bx = fract(wpos.x * 0.5 + 0.5 * mod(row, 2.0)) * 2.0;
			float e = min(min(bx, 2.0 - bx), 0.5 - abs(f.y));
			float id = hash(vec2(floor(wpos.x * 0.5 + 0.5 * mod(row, 2.0)), row) + seed);
			col = id < share ? colour2.rgb : colour.rgb;
			col *= (1.0 - tint) + 2.0 * tint * fract(id * 17.0);
			col *= 1.0 - 0.5 * (1.0 - smoothstep(0.02, 0.05 + aa, e)) * near;
			col *= 1.0 - 0.3 * (smoothstep(0.3, 0.32, d) - smoothstep(0.32, 0.46, d)) * near;
			col *= 1.0 + 0.07 * (1.0 - smoothstep(0.3, 0.32, d)) * near;
			tilt = -f / max(d, 1e-3) * (smoothstep(0.22, 0.3, d) - smoothstep(0.3, 0.32, d)) * 0.9 * near;
		} else {
			float course = floor(p.y);
			float x = p.x * 0.5 + 0.5 * mod(course, 2.0);
			vec2 f = vec2(fract(x) * 2.0, fract(p.y));
			float ex = min(f.x, 2.0 - f.x);
			float ey = min(f.y, 1.0 - f.y);
			float e = min(ex, ey);
			vec2 gd = ex < ey ? vec2(f.x < 1.0 ? 1.0 : -1.0, 0.0) : vec2(0.0, f.y < 0.5 ? 1.0 : -1.0);
			float id = hash(vec2(floor(x), course) + seed);
			col = id < share ? colour2.rgb : colour.rgb;
			col *= (1.0 - tint) + 2.0 * tint * fract(id * 17.0);
			float vis = clamp(0.12 / max(aa, 1e-4), 0.0, 1.0);
			col *= 1.0 - 0.6 * (1.0 - smoothstep(0.02, 0.05 + aa, e)) * vis;
			col *= 1.0 + 0.06 * (smoothstep(0.05, 0.08, e) - smoothstep(0.1, 0.16, e)) * near;
			tilt = gd * (1.0 - smoothstep(0.0, 0.1, e)) * 0.7 * near;
		}
		col *= 0.96 + 0.06 * wash;
	} else if (pattern == 7) {
		vec3 paper = srgb(vec3(0.93, 0.9, 0.82));
		if (print == 0) {
			float shelf = floor((wpos.y + 0.01) / 10.0);
			float yy = wpos.y - shelf * 10.0;
			float x = -wpos.z / 0.85;
			float i = floor(x);
			float f = x - i;
			float ja = jit(i);
			float jb = jit(i + 1.0);
			if (f < ja) {
				i -= 1.0;
				jb = ja;
				ja = jit(i);
				f += 1.0;
			} else if (f > 1.0 + jb) {
				i += 1.0;
				ja = jb;
				jb = jit(i + 1.0);
				f -= 1.0;
			}
			float u = (f - ja) / (1.0 + jb - ja);
			float id = hash(vec2(i, 3.1 + seed + shelf * 13.0));
			vec3 bc = srgb(bookcol(id));
			float gap = (1.0 - smoothstep(0.02, 0.06 + aa, min(u, 1.0 - u) * 0.85)) * clamp(0.2 / max(aa, 1e-4), 0.0, 1.0);
			if (flat_face) {
				float cover = 1.0 - smoothstep(0.06, 0.09, min(u, 1.0 - u));
				col = mix(paper * mix(0.95, 0.9 + 0.1 * step(0.5, fract(wpos.z / 0.05)), nearw), bc, cover);
				col *= 1.0 - 0.6 * gap;
			} else if (n.x < -0.7) {
				float v = yy / (size * (0.86 + 0.14 * hash(vec2(i, 9.9 + seed))));
				col = bc * (0.72 + 0.28 * sin(u * 3.1416));
				float label = step(0.2, u) * step(u, 0.8) * step(0.62, v) * step(v, 0.8);
				col = mix(col, paper, label * 0.9);
				float rule = (1.0 - smoothstep(0.008, 0.016, abs(v - 0.1))) + (1.0 - smoothstep(0.008, 0.016, abs(v - 0.15)));
				col = mix(col, paper, clamp(rule, 0.0, 1.0) * 0.7 * near);
				col *= 1.0 - 0.8 * gap;
				float over = step(1.0, v);
				col = mix(col, vec3(0.012, 0.01, 0.008), over);      // over a shorter book: the dark behind it
				tilt.x = cos(u * 3.1416) * 0.5 * (1.0 - over);
				r = 0.6;
			} else if (n.x > 0.7) {
				col = mix(paper * mix(0.95, 0.9 + 0.1 * step(0.5, fract(wpos.z / 0.05)), nearw), bc, 1.0 - smoothstep(0.06, 0.09, min(u, 1.0 - u)));
				col *= 1.0 - 0.6 * gap;
			} else {
				col = bc * (0.9 + 0.1 * wash);
			}
		} else {
			float ky = flat_face ? wpos.y - 0.02 : wpos.y;
			vec3 bc = srgb(bookcol(hash(vec2(floor(ky / size), 4.4 + seed))));
			if (flat_face) {
				col = bc * (0.9 + 0.12 * wash);
				col *= mix(1.0, 0.92 + 0.1 * (0.5 + 0.25 * (sin(p.x * 60.0) + sin(p.y * 60.0))), nearw);
			} else {
				float v = fract(wpos.y / size) * size;
				float ev = min(v, size - v);
				if (abs(n.x) > 0.7) {
					col = bc * (0.8 + 0.2 * sin(v / size * 3.1416));
				} else {
					col = mix(paper * mix(0.95, 0.9 + 0.1 * step(0.5, fract(wpos.y / 0.045)), nearw), bc, 1.0 - smoothstep(0.05, 0.07, ev));
				}
				col *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.03 + aa, ev)) * clamp(0.1 / max(aa, 1e-4), 0.0, 1.0);
			}
		}
	} else if (pattern == 8) {
		col *= 0.97 + 0.05 * wash;
	} else if (pattern == 9) {
		float fl = sin((flat_face ? p.x : p.y) * 3.1416 / 0.11);       // the flutes: level on a wall
		col *= mix(1.0, 0.95 + 0.05 * fl, nearw);
		col *= 0.9 + 0.15 * wash;
		col *= 0.96 + 0.07 * vnoise(p * 2.6 + seed);
		r = 0.93;
		if (!flat_face) {
			// packing tape where the box above stands on the box below
			float tape = (1.0 - smoothstep(0.36, 0.4 + aa, abs(wpos.y - 7.4)));
			col = mix(col, col * vec3(0.8, 0.74, 0.66) + vec3(0.02), tape * 0.85);
			r = mix(r, 0.28, tape);
			// "this way up": two arrows over a bar, printed here and there
			float cell = floor(p.x / 12.0);
			vec2 q = vec2(fract(p.x / 12.0) * 12.0 - 6.0, wpos.y - 2.1) / 0.8;
			float ax = abs(abs(q.x) - 0.85);
			float ink = step(ax, 0.16) * step(-1.0, q.y) * step(q.y, 0.25);
			ink = max(ink, step(0.25, q.y) * step(q.y, 1.1) * step(ax, (1.1 - q.y) * 0.62));
			ink = max(ink, step(abs(q.x), 1.75) * step(-1.5, q.y) * step(q.y, -1.22));
			ink *= step(0.45, hash(vec2(cell, 3.0 + seed))) * clamp(0.3 / max(aa, 1e-4), 0.0, 1.0);
			col = mix(col, colour2.rgb, ink * 0.8);
		}
	} else if (pattern == 10) {
		if (!flat_face) {
			float band = floor(wpos.y / size);
			float f = fract(wpos.y / size) * size;
			float sel = mod(band, 3.0);
			col = sel < 0.5 ? colour.rgb : (sel < 1.5 ? colour2.rgb : colour3.rgb);
			float e = min(f, size - f);
			float vis = clamp(0.2 / max(aa, 1e-4), 0.0, 1.0);
			col *= 1.0 - 0.45 * (1.0 - smoothstep(0.04, 0.09 + aa, e)) * vis;
			col *= 1.0 + 0.07 * (smoothstep(0.09, 0.13, e) - smoothstep(0.16, 0.3, e)) * near;
			// upright ribs, moulded in
			float rb = abs(fract(p.x / 2.0) - 0.5) * 2.0;
			col *= 1.0 - 0.1 * (1.0 - smoothstep(0.04, 0.09, rb)) * near;
			tilt.y = (1.0 - smoothstep(0.0, 0.14, e)) * (f < size * 0.5 ? 1.0 : -1.0) * 0.5 * near;
		}
		col *= 0.96 + 0.06 * wash;
	} else if (pattern == 11) {
		float storey = floor((wpos.y + 0.3) / 9.0);
		float fy = wpos.y - storey * 9.0;
		vec3 white = colour2.rgb;
		vec3 rel = wpos - centre;
		if (flat_face) {
			if (n.y < 0.0) {
				col = white * (0.9 + 0.07 * wash);
			} else if (wpos.y > 26.0) {
				// the roof: shingles in rows, each its own shade
				float row = floor(p.y / 1.2);
				float sx = p.x / 1.7 + 0.5 * mod(row, 2.0);
				vec2 f = vec2(fract(sx), fract(p.y / 1.2));
				float id = hash(vec2(floor(sx), row) + seed);
				col = colour3.rgb * (0.86 + 0.24 * id);
				float e = min(min(f.x, 1.0 - f.x) * 1.7, min(f.y, 1.0 - f.y) * 1.2);
				col *= 1.0 - 0.45 * (1.0 - smoothstep(0.03, 0.08 + aa, e)) * clamp(0.2 / max(aa, 1e-4), 0.0, 1.0);
				col *= 0.9 + 0.1 * f.y;
				r = 0.8;
			} else {
				// a chequered floor, its colour the storey's
				float ch = mod(floor(p.x / 1.5) + floor(p.y / 1.5), 2.0);
				vec3 fc = storey < 0.5 ? srgb(vec3(0.56, 0.72, 0.84)) : (storey < 1.5 ? srgb(vec3(0.92, 0.72, 0.6)) : srgb(vec3(0.66, 0.82, 0.7)));
				col = mix(white, fc, ch * 0.85) * (0.94 + 0.08 * wash);
				r = 0.45;
			}
		} else if (abs(n.z) > 0.7 && rel.z < -5.8) {
			col = white * (0.94 + 0.06 * wash);          // the open front: the walls' and floors' edges, painted white
			r = 0.5;
		} else if (abs(rel.x) > 11.6 && rel.x * n.x > 0.0) {
			// outside: painted boards lying level, a white board up each corner
			float f = fract(wpos.y / 0.9);
			col *= 0.9 + 0.12 * f;
			col *= 1.0 - 0.4 * (1.0 - smoothstep(0.03, 0.08 + aa * 1.2, f)) * clamp(0.2 / max(aa, 1e-4), 0.0, 1.0);
			col = mix(col, white, step(5.2, abs(rel.z)));
			col *= 0.95 + 0.08 * wash;
			tilt.y = (1.0 - smoothstep(0.0, 0.1, f)) * 0.5 * near;
			r = 0.6;
		} else {
			// a room's wallpaper: its colour by storey and room, a small sprig print, skirting and picture rail
			float room_i = clamp(floor((rel.x + 12.0) / 8.0), 0.0, 2.0);
			float pick = floor(hash(vec2(room_i * 3.0 + storey, 2.0 + seed)) * 5.0);
			vec3 wc = pick < 1.0 ? srgb(vec3(0.95, 0.85, 0.6)) : (pick < 2.0 ? srgb(vec3(0.71, 0.84, 0.9)) : (pick < 3.0 ? srgb(vec3(0.93, 0.74, 0.76))
					: (pick < 4.0 ? srgb(vec3(0.74, 0.87, 0.76)) : srgb(vec3(0.82, 0.77, 0.9)))));
			vec2 g = vec2(p.x / 1.1, fy / 1.1);
			g.x += 0.5 * mod(floor(g.y), 2.0);
			float sprig = 1.0 - smoothstep(0.13, 0.17 + aa, length(fract(g) - 0.5));
			col = mix(wc, mix(wc, white, 0.75), sprig * (1.0 - smoothstep(20.0, 45.0, dist)));
			col *= 0.95 + 0.07 * wash;
			float trim = 1.0 - smoothstep(0.78, 0.82, fy);
			trim = max(trim, 1.0 - smoothstep(0.12, 0.16, abs(fy - 6.4)));
			trim = max(trim, step(fy, 0.0) + step(8.45, fy));
			col = mix(col, white, clamp(trim, 0.0, 1.0));
			r = mix(0.9, 0.5, clamp(trim, 0.0, 1.0));
		}
	} else if (pattern == 12) {
		col = pow(COLOR.rgb, vec3(2.2)) * colour.rgb;
		col *= 0.97 + 0.05 * wash;
	} else {
		col *= 0.93 + 0.11 * wash;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.4;
	vec3 nw = normalize(n - (tu * tilt.x + tv * tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// the sun through the window: back along the sun's ray to the window's plane; inside the glass and off the bars
	float bk = (win_z - wpos.z) / min(sun_to.z, -1e-3);
	vec2 hp = wpos.xy + sun_to.xy * bk;
	float soft = 0.15 + bk * 0.004;            // (the sun's own soft edge: wider the further the light has come)
	float dd = min(min(hp.x - win.x, win.y - hp.x), min(hp.y - win.z, win.w - hp.y));
	dd = min(dd, min(min(abs(hp.x - win_bars.x), abs(hp.x - win_bars.y)), abs(hp.y - win_bars.z)) - win_bars.w);
	sunpatch = clamp(dd / soft, 0.0, 1.0) * step(0.0, bk);
}

// every light: Lambert and GGX, as the default is near enough; the sun stronger in the window's patch
void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 lc = LIGHT_COLOR * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		lc *= 1.0 + beam * sunpatch * beam_tint;
	}
	DIFFUSE_LIGHT += ndl * lc / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 1e-3, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.002);
	float a2 = a * a;
	float dn = ndh * ndh * (a2 - 1.0) + 1.0;
	float dist_ggx = a2 / (PI * dn * dn);
	float vis = 0.5 / max(ndl * (ndv * (1.0 - a) + a) + ndv * (ndl * (1.0 - a) + a), 1e-4);
	vec3 f0 = mix(vec3(0.0256), ALBEDO, METALLIC);
	vec3 fres = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += dist_ggx * vis * fres * ndl * lc * SPECULAR_AMOUNT;
}
