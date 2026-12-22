shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

// The burst where a siege stone strikes (ImpactBurst, 2026-12-22): a flash, dust thrown
// outwards along the ground, chunks of the shattered stone and glowing sparks.
//
// Built to be cheap: ONE mesh with every piece in it (about 160 triangles) and one shared
// material, so an impact is a single draw call. All motion is computed HERE from `age`;
// the CPU writes one float per frame and burst. No light, no particles node, no texture.
// Premultiplied blending lets the dust cover and the sparks add up in the same pass.
//
// Mesh layout (ImpactBurst._burst_mesh): UV2.x = number of the piece within its kind
// (0..1), UV2.y = kind (0 dust, 1 chunk, 2 spark, 3 flash). Quads carry their corner
// (-1..1) in UV, chunks their shape in VERTEX and NORMAL.

instance uniform float age = 0.0;
instance uniform float seed = 0.0;
// 0 = burning stone, 1 = iron ball, 2 = splash in the water.
instance uniform float style = 0.0;
// Height of the struck point above the ground (a hit on a building or in the air): the
// pieces fall that far. `slope` is the rise of the ground per metre along x and z.
instance uniform float drop = 0.0;
instance uniform vec2 slope = vec2(0.0);

const float LIFE = 1.5;        // as ImpactBurst.LIFE
const float G = 13.0;

varying float v_kind;
varying float v_t;             // 0..1 over the piece's own life
varying float v_heat;
varying float v_rnd;
varying vec3 v_normal;

float rnd(float a, float b) {
	return fract(sin(a * 91.17 + b * 47.53 + seed * 311.7) * 43758.5453);
}

vec3 turn(vec3 v, vec3 axis, float a) {
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

void vertex() {
	float id = UV2.x * 64.0;
	float kind = UV2.y;
	float water = step(1.5, style);
	float iron = step(0.5, style) * (1.0 - water);
	float r1 = rnd(id, kind + 1.0);
	float r2 = rnd(id, kind + 7.0);
	float r3 = rnd(id, kind + 13.0);
	float az = (UV2.x + 0.12 * (r1 - 0.5) + seed) * TAU;
	vec2 out_dir = vec2(cos(az), sin(az));
	vec3 pos = vec3(0.0);
	vec3 view;
	// The node's scale (the burst's power) for the parts laid out in view space.
	float s = length(MODELVIEW_MATRIX[0].xyz);
	v_kind = kind;
	v_rnd = r2;
	v_heat = 0.0;
	v_normal = vec3(0.0, 1.0, 0.0);
	v_t = clamp(age / LIFE, 0.0, 1.0);

	if (kind < 0.5) {
		// Dust: rolls outwards low over the ground, swells and thins.
		float life = mix(0.7, 1.25, r3);
		v_t = clamp(age / life, 0.0, 1.0);
		float ease = 1.0 - exp(-4.5 * age);
		float reach = mix(0.7, 1.7, r2);
		pos.xz = out_dir * reach * ease;
		pos.y = 0.25 + (0.35 + 0.9 * r1) * ease;
		float size = mix(0.3, mix(0.75, 1.25, r3), ease) * mix(1.0, 0.8, water);
		view = (MODELVIEW_MATRIX * vec4(pos + vec3(0.0, dot(slope, pos.xz), 0.0), 1.0)).xyz;
		view += vec3(UV * size * s, 0.0) - normalize(view) * 0.35;
	} else if (kind < 1.5) {
		// Chunks: thrown up, tumble, hop once and lie until they shrink away.
		float speed = mix(1.8, 4.6, r2);
		float up = mix(3.2, 6.6, r1);
		float land = (up + sqrt(up * up + 2.0 * G * drop)) / G;
		float t = min(age, land);
		float hop = max(age - land, 0.0);
		float hop_up = 0.3 * up;
		float hop_len = 2.0 * hop_up / G;
		float y = age < land ? up * age - 0.5 * G * age * age
			: -drop + max(hop_up * hop - 0.5 * G * hop * hop, 0.0);
		float moved = t + 0.45 * min(hop, hop_len);
		pos = vec3(out_dir.x * speed * moved, y + 0.06, out_dir.y * speed * moved);
		vec3 axis = normalize(vec3(r1 - 0.5, 0.35, r3 - 0.5));
		float spin = mix(7.0, 15.0, r3) * moved;
		float size = mix(0.10, 0.30, r2 * r3 + 0.35 * r1) * (1.0 - smoothstep(LIFE - 0.45, LIFE, age));
		size *= 1.0 - water;
		vec3 shape = turn(VERTEX * vec3(1.0, mix(0.6, 1.0, r1), mix(0.7, 1.2, r3)) * size, axis, spin);
		v_normal = turn(NORMAL, axis, spin);
		// The stone breaks open glowing and cools; the iron ball throws up cold earth.
		v_heat = (1.0 - iron) * exp(-4.0 * age) * mix(0.5, 1.0, r3);
		pos.y += dot(slope, pos.xz);
		view = (MODELVIEW_MATRIX * vec4(pos + shape, 1.0)).xyz;
		// No depth is written: faces turned away fold up, so none is drawn over the front.
		if (dot(mat3(MODELVIEW_MATRIX) * v_normal, view) > 0.0) {
			view = vec3(0.0);
		}
	} else if (kind < 2.5) {
		// Sparks: fast streaks along their own flight, white-hot to ember red. In the
		// water the same streaks are drops.
		float life = mix(0.35, 0.95, r3);
		v_t = clamp(age / life, 0.0, 1.0);
		float speed = mix(2.0, 6.5, r2) * mix(1.0, 0.5, water);
		float up = mix(3.0, 9.5, r1) * mix(1.0, 0.8, water);
		float drag = 1.0 / (1.0 + 0.9 * age);
		vec3 vel = vec3(out_dir.x * speed * drag, up - G * age, out_dir.y * speed * drag);
		pos = vec3(out_dir.x * speed * age * drag, 0.1 + up * age - 0.5 * G * age * age,
			out_dir.y * speed * age * drag);
		pos.y = max(pos.y, 0.04 - drop) + dot(slope, pos.xz);
		view = (MODELVIEW_MATRIX * vec4(pos, 1.0)).xyz;
		vec3 along = normalize(mat3(MODELVIEW_MATRIX) * vel);
		vec3 side = cross(along, normalize(-view));
		side /= max(length(side), 0.05);
		float shrink = 1.0 - v_t * v_t;
		// Every third spark or so is missing from the iron ball's burst.
		shrink *= 1.0 - iron * step(0.62, r2);
		view += (along * UV.y * mix(0.16, 0.42, r2) + side * UV.x * mix(0.045, 0.075, r3)) * shrink * s;
	} else {
		// Flash: one short glow at the struck point.
		v_t = clamp(age / 0.2, 0.0, 1.0);
		view = (MODELVIEW_MATRIX * vec4(0.0, 0.4, 0.0, 1.0)).xyz;
		float size = mix(0.9, 2.1, sqrt(v_t)) * mix(1.0, 0.75, iron) * (1.0 - water);
		view += vec3(UV * size * s, 0.0) - normalize(view) * 0.8;
	}
	VERTEX = view;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float water = step(1.5, style);
	float iron = step(0.5, style) * (1.0 - water);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (v_kind < 0.5) {
		float r = length(UV);
		// Two sines break the edge up, so the puffs do not read as discs.
		float ang = atan(UV.y, UV.x);
		r += 0.09 * sin(ang * 3.0 + v_rnd * 20.0) + 0.05 * sin(ang * 7.0 - v_rnd * 31.0);
		a = (1.0 - smoothstep(0.25, 1.0, r)) * 0.72 * pow(1.0 - v_t, 1.2);
		col = mix(vec3(0.10, 0.080, 0.060), vec3(0.21, 0.165, 0.115), v_rnd);
		col = mix(col, vec3(0.42, 0.54, 0.62), water);
		// Lit from below by the burst for its first moments.
		col += vec3(0.8, 0.26, 0.04) * exp(-8.0 * v_t) * (1.0 - water) * (1.0 - 0.6 * iron);
		col *= a;
	} else if (v_kind < 1.5) {
		float light = 0.30 + 1.0 * max(dot(normalize(v_normal), normalize(vec3(0.35, 0.8, 0.45))), 0.0);
		vec3 rock = mix(vec3(0.085, 0.078, 0.070), vec3(0.19, 0.175, 0.155), v_rnd);
		vec3 earth = mix(vec3(0.050, 0.032, 0.018), vec3(0.12, 0.080, 0.045), v_rnd);
		col = mix(rock, earth, iron) * light;
		col = mix(col, vec3(1.0, 0.24, 0.02), clamp(v_heat * 1.2, 0.0, 0.9));
		a = 1.0;
	} else if (v_kind < 2.5) {
		// A streak: pointed towards its tail.
		float edge = max(1.0 - abs(UV.x) / mix(0.15, 1.0, 0.5 + 0.5 * UV.y), 0.0);
		vec3 hot = mix(vec3(1.0, 0.86, 0.48), vec3(1.0, 0.33, 0.03), smoothstep(0.0, 0.45, v_t));
		hot = mix(hot, vec3(0.70, 0.07, 0.01), smoothstep(0.45, 1.0, v_t));
		float glow = smoothstep(0.0, 0.45, edge) * (1.0 - smoothstep(0.75, 1.0, v_t));
		// Fire adds up but keeps a little body, or it would vanish on pale sand.
		col = mix(hot, vec3(0.80, 0.88, 0.92) * 0.8, water) * glow;
		a = glow * mix(0.75, 0.8, water);
	} else {
		float r = length(UV);
		float glow = pow(max(1.0 - r, 0.0), 1.8) * (1.0 - v_t);
		col = mix(vec3(1.0, 0.55, 0.16), vec3(1.0, 0.9, 0.65), glow) * glow;
		a = glow * 0.25;
	}
	ALBEDO = col;
	ALPHA = a;
}
