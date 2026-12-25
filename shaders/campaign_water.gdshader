shader_type spatial;
render_mode depth_draw_always, diffuse_burley, specular_schlick_ggx;

// Campaign screen (2026-12-22): the sea on a world disc (fall = 0) and the curtain where
// it runs over the edge (fall = 1, UV.y down, UV.x around).

uniform vec3 shallow : source_color = vec3(0.16, 0.50, 0.58);
uniform vec3 deep : source_color = vec3(0.04, 0.18, 0.36);
uniform vec3 foam : source_color = vec3(0.93, 0.98, 1.0);
uniform float fall = 0.0;

varying vec3 obj;

// For whole numbers, in integers: fract(sin(x) * 43758.0) gets so coarse with large numbers
// that a cell does not meet the next one, which shows as hard edges in the water.
float hash1(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1, 0)), f.x), mix(hash1(i + vec2(0, 1)), hash1(i + vec2(1, 1)), f.x), f.y);
}

// The state of one strand of falling water: every strand has its own phase and speed.
float strand(float id, float drop, float speed) {
	float own = hash1(vec2(id, -7001.0));
	float p = drop * mix(0.8, 1.25, own) - TIME * speed * mix(0.85, 1.2, hash1(vec2(id, -7002.0))) + own * 57.0;
	float i = floor(p);
	float f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(vec2(id, i)), hash1(vec2(id, i + 1.0)), f);
}

// `count` strands around the disc, closed where UV.x starts over. No grid of rows: with
// noise(vec2) all strands change at the same height, and that line runs down the whole fall.
float strands(float u, float count, float drop, float speed) {
	float x = u * count;
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(strand(mod(i, count), drop, speed), strand(mod(i + 1.0, count), drop, speed), f);
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	if (fall > 0.5) {
		// On the outline the UVs can run a little past the mesh: without the clamp the root breaks.
		float down = clamp(UV.y, 0.0, 1.0);
		// Falling water speeds up: the strands grow longer on their way down.
		float drop = sqrt(down + 0.05);
		float streaks = strands(UV.x, 260.0, drop * 2.7, 0.9) * 0.5
			+ strands(UV.x, 97.0, drop * 1.7, 0.65) * 0.35 + strands(UV.x, 610.0, drop * 3.4, 1.1) * 0.15;
		// At the top the side of the sea itself, closed; it frays into strands further down.
		float body = 1.0 - smoothstep(0.17, 0.38, down + (0.5 - streaks) * 0.30);
		float reach = mix(0.62, 1.0, strands(UV.x, 53.0, 0.0, 0.05));
		float fade = pow(clamp(1.0 - down / reach, 0.0, 1.0), 1.3);
		vec3 water = mix(deep, shallow, 0.35 + 0.65 * streaks);
		ALBEDO = mix(mix(shallow, foam, smoothstep(0.35, 0.8, streaks)), mix(water, foam, smoothstep(0.55, 0.9, streaks) * 0.7), body);
		ALPHA = mix(smoothstep(0.22, 0.75, streaks) * fade * 0.85, 1.0, body);
		EMISSION = ALBEDO * 0.12;
		ROUGHNESS = 0.6;
	} else {
		float w = noise(obj.xz * 3.1 + TIME * 0.12) * 0.6 + noise(obj.xz * 7.7 - TIME * 0.17) * 0.4;
		float r = length(obj.xz) / 6.0;
		ALBEDO = mix(shallow, deep, smoothstep(0.15, 0.85, w * 0.6 + r * 0.4));
		// Foam on the rim, wider and narrower as the water goes over it.
		float swell = noise(obj.xz * 2.3 + vec2(TIME * 0.21, -TIME * 0.13));
		ALBEDO += foam * smoothstep(0.985 - 0.045 * swell, 0.998, r) * mix(0.25, 0.55, swell);
		float gx = noise(obj.xz * 7.7 + vec2(0.15, 0.0) - TIME * 0.17) - noise(obj.xz * 7.7 - TIME * 0.17);
		NORMAL = normalize(NORMAL + vec3(gx, 0.0, gx) * 0.35);
		ROUGHNESS = 0.22;
		ALPHA = 0.93;
	}
}
