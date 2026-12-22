shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Campaign screen (2026-12-22): the sun's surface, a slowly boiling ball.

uniform vec3 cool = vec3(1.0, 0.24, 0.03);
uniform vec3 hot = vec3(1.0, 0.66, 0.20);
uniform vec3 rim_glow = vec3(1.0, 0.45, 0.12);
/// More = finer structure: a bigger sun needs a higher value to look its size.
uniform float detail = 1.0;
/// 1 = a surface of glowing grains with a dark limb (a giant seen from close by).
uniform float grains = 0.0;

varying vec3 obj;

float hash1(vec3 p) {
	// No sine: at the large values here it loses its digits and the pattern gets edges.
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

// Distance to the nearest of the points scattered in the cells: the grains of a star.
float cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float best = 1.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 c = i + o;
				vec3 at = o + vec3(hash1(c), hash1(c + 17.0), hash1(c + 43.0)) - f;
				best = min(best, dot(at, at));
			}
		}
	}
	return sqrt(best);
}

void vertex() {
	obj = normalize(VERTEX);
}

void fragment() {
	float n = noise(obj * 7.0 * detail + TIME * 0.03) * 0.45 + noise(obj * 19.0 * detail - TIME * 0.05) * 0.33
		+ noise(obj * 47.0 * detail + TIME * 0.09) * 0.22;
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	vec3 col = mix(cool, hot, smoothstep(0.28, 0.72, n));
	if (grains > 0.5) {
		vec3 drift = vec3(noise(obj * 9.0 + TIME * 0.04), noise(obj * 9.0 + 31.0), noise(obj * 9.0 + 57.0 - TIME * 0.03));
		float grain = 1.0 - cells(obj * 34.0 * detail + drift * 5.0);
		float fine = 1.0 - cells(obj * 92.0 * detail - drift * 4.0);
		float spots = 1.0 - smoothstep(0.10, 0.34, noise(obj * 5.0 + drift * 0.6));
		float heat = clamp(0.14 + 0.40 * grain + 0.20 * fine + 0.50 * (n - 0.5) - 0.16 * spots, 0.0, 1.0);
		heat *= 1.0 - 0.75 * pow(rim, 2.2);
		col = mix(cool, hot, smoothstep(0.10, 0.75, heat)) + vec3(0.55, 0.60, 0.50) * pow(heat, 4.0) * 1.5;
	}
	col = col * mix(1.20, 0.90, rim) + rim_glow * pow(rim, 2.0) * 0.9;
	// On the outline MSAA shades points beside the triangle, where the normal can be broken:
	// one such pixel, and the glow makes a white blob of it.
	bool broken = any(isnan(col)) || any(isinf(col));
	ALBEDO = broken ? cool * 0.90 + rim_glow * 0.9 : clamp(col, vec3(0.0), vec3(4.0));
}
