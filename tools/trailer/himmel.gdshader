shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

// Trailer, Einstellung 1: fast schwarzer Raum, wenige matte Sterne, um die Sonne ein blauer Dunst.

uniform vec3 sonne = vec3(0.0, 0.0, -1.0);
uniform float dunst = 1.0;
varying vec3 dir;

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

float sterne(vec3 d, float cells, float dichte, float size) {
	vec3 p = d * cells + 200.0;
	vec3 c = floor(p);
	float pick = hash1(c);
	if (pick > dichte) {
		return 0.0;
	}
	vec3 o = vec3(hash1(c + 3.3), hash1(c + 7.7), hash1(c + 13.1)) * 0.5 + 0.25;
	return (1.0 - smoothstep(size * 0.4, size, length(fract(p) - o))) * mix(0.35, 1.0, hash1(c + 21.0));
}

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	float w = acos(clamp(dot(d, normalize(sonne)), -1.0, 1.0));
	float nah = exp(-max(w - 0.27, 0.0) * 4.2) * dunst;
	float wolke = noise(d * 3.0 + 50.0) * 0.6 + noise(d * 7.0 + 90.0) * 0.4;
	vec3 col = vec3(0.010, 0.013, 0.030) + vec3(0.034, 0.028, 0.062) * wolke;
	col += vec3(0.035, 0.10, 0.27) * nah * (0.85 + 0.3 * wolke);
	col += vec3(0.95, 0.90, 0.86) * (sterne(d, 70.0, 0.045, 0.17) + 0.8 * sterne(d, 120.0, 0.040, 0.24));
	ALBEDO = pow(col, vec3(2.2));
}
