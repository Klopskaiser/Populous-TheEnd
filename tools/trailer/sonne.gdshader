shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer, Einstellung 1: die Sonne nach dem Intro von "The Beginning". Eine Scheibe, die sich
// immer zur Kamera dreht: Blau, aussen Flammenballen; davor liegt die Kugel aus dem Kampagnenmenue.
// Das Quad ist 3.2 Sonnenradien breit.

uniform vec3 kern = vec3(0.40, 0.68, 1.0);
uniform vec3 rand = vec3(0.26, 0.54, 1.0);
uniform vec3 flamme = vec3(0.04, 0.17, 0.72);
uniform float zeit = 0.0;

float hash1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Rundliche Ballen statt Schlieren.
float ballen(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int o = 0; o < 4; o++) {
		s += a * (1.0 - abs(noise(p) * 2.0 - 1.0));
		p = p * 2.1 + vec3(7.3, 1.9, 4.4);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	mat4 face = mat4(
		normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.6;
	float r = length(p);
	vec2 d = p / max(r, 0.001);
	// Die Flammen ziehen nach aussen: das Muster haengt an Richtung und Abstand.
	vec3 q = vec3(d * 9.0, r * 9.0 - zeit * 0.55);
	float n = ballen(q + vec3(0.0, 0.0, zeit * 0.12));
	float lang = noise(vec3(d * 2.6, zeit * 0.10));
	float saum = 1.015 + 0.15 * (n - 0.30) + 0.13 * lang * n;
	float deck = 1.0 - smoothstep(saum - 0.13, saum + 0.05, r);
	vec3 col = mix(kern, rand, smoothstep(0.86, 1.02, r + 0.05 * (n - 0.5)));
	vec3 ball = mix(flamme * 0.88, vec3(0.20, 0.50, 1.0), smoothstep(0.40, 0.85, n));
	col = mix(col, ball, smoothstep(0.95, 1.04, r + 0.05 * (0.6 - n)));
	col += vec3(0.02, 0.02, 0.05) * (noise(vec3(p * 5.0, zeit * 0.1)) - 0.5);
	ALBEDO = pow(max(col, vec3(0.0)), vec3(2.2));
	ALPHA = deck;
}
