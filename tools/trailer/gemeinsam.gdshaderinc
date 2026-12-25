// Rauschen fuer die Shader des Trailers. film_zeit statt TIME: jedes Bild ist fuer sich berechenbar.
global uniform float film_zeit;

float h13(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float rau3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(h13(i), h13(i + vec3(1, 0, 0)), f.x), mix(h13(i + vec3(0, 1, 0)), h13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h13(i + vec3(0, 0, 1)), h13(i + vec3(1, 0, 1)), f.x), mix(h13(i + vec3(0, 1, 1)), h13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float h12(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float rau2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}

float fbm2(vec2 p, int okt) {
	float s = 0.0;
	float a = 0.5;
	for (int o = 0; o < okt; o++) {
		s += a * rau2(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 17.3;
		a *= 0.5;
	}
	return s;
}

float fbm3(vec3 p, int okt) {
	float s = 0.0;
	float a = 0.5;
	for (int o = 0; o < okt; o++) {
		s += a * rau3(p);
		p = p.zxy * 2.03 + 11.7;
		a *= 0.5;
	}
	return s;
}
