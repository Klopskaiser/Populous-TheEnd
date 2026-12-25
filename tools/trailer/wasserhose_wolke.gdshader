shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: rotierende Wolkenscheibe ueber der Wasserhose. Netz: Scheibe mit UV = Lage (-1..1); in der Mitte zieht sie sich zum
// Schlauch herunter, aussen loest sie sich in Baender auf. `loest` frisst sie von der Mitte her auf, das Licht kommt durch.

#include "gemeinsam.gdshaderinc"

uniform float weit = 90.0;
uniform float hoch = 24.0;
uniform float lage = 0.0;         // 0 unterste Schicht, 1 oberste
uniform float kraft = 1.0;
uniform float loest = 0.0;        // 0..1
uniform float blitz = 0.0;
uniform float phase = 0.0;        // Drehwinkel der Wolke
varying vec3 welt;

vec2 mit(vec2 p) {
	float d = length(p);
	float w = phase * (1.0 - 0.25 * lage) + 0.95 * log(d + 0.05);
	return mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * p;
}

void vertex() {
	vec2 p = UV;
	float d = length(p);
	float n = fbm2(mit(p) * 7.0 + 3.0, 3) - 0.45;
	VERTEX = vec3(p.x * weit, hoch + 3.0 * lage - (4.0 * exp(-d * d * 130.0) + 2.5 * exp(-d * d * 16.0)) * kraft * (1.0 - loest) - 5.0 * n * smoothstep(0.05, 0.2, d) + 9.0 * d * d, p.y * weit);
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV;
	float d = length(p);
	vec2 q = mit(p);
	float n = fbm2(q * 7.0 + lage * 7.0, 5) / 0.97;
	float e = 0.02;
	float hang = n - fbm2(mit(p + vec2(-0.8, 0.25) * e) * 7.0 + lage * 7.0, 4) / 0.94;
	float band = 0.5 + 0.5 * cos(3.0 * atan(q.y, q.x) + 3.0 * (n - 0.5));
	float dichte = n * 0.80 + 0.28 * band * smoothstep(0.05, 0.4, d) + 0.75 * exp(-d * 5.0) * (1.0 - loest) - 0.10 * lage;
	float frisst = 0.95 * loest * (1.15 - 0.45 * d) + 0.75 * (1.0 - smoothstep(0.0, 0.46, kraft)) * (0.4 + 0.9 * d);
	float a = smoothstep(0.30 + frisst, 0.60 + frisst, dichte);
	a *= smoothstep(1.0, 0.35, d + 0.35 * (n - 0.5));
	float licht = clamp(0.36 + 7.0 * hang + 0.8 * (n - 0.5), 0.0, 1.0);
	vec3 c = mix(vec3(0.016, 0.028, 0.040), vec3(0.150, 0.200, 0.225), licht);
	c *= mix(0.60, 1.25, smoothstep(0.05, 0.7, d));
	// Beim Aufloesen werden die Fetzen hell und duenn
	c = mix(c, mix(vec3(0.30, 0.40, 0.48), vec3(0.85, 0.92, 0.95), licht), 0.85 * smoothstep(0.15, 0.85, loest));
	c += vec3(0.60, 0.85, 1.0) * blitz * (0.8 * exp(-d * 6.0) * (0.3 + n) + 0.06);
	ALBEDO = c;
	ALPHA = clamp(a * 0.97, 0.0, 1.0);
}
