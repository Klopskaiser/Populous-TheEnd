shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

// Trailer: der Fluss. Tiefe aus der Gelaendekarte, Wellen aus Rauschen, Himmel als Spiegelung.

#include "gemeinsam.gdshaderinc"

uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform vec3 sonne = vec3(0.6, 0.5, -0.5);
uniform float breit = 2560.0;
uniform float mitte_z = 250.0;
varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float welle(vec2 p) {
	return fbm2(p * vec2(0.55, 0.38) + vec2(film_zeit * 0.25, film_zeit * 0.75), 5) + 0.45 * fbm2(p * 1.7 + vec2(-film_zeit * 0.4, film_zeit * 1.1), 4);
}

void fragment() {
	float grund = texture(hoehe, vec2(welt.x / breit, (welt.z - mitte_z) / breit) + 0.5).r;
	float tief = clamp(-grund, 0.0, 3.0);
	float e = 0.25;
	float w = welle(welt.xz);
	float weit = length(CAMERA_POSITION_WORLD - welt);
	vec3 n = normalize(vec3(w - welle(welt.xz + vec2(e, 0)), e * mix(2.6, 7.0, smoothstep(30.0, 300.0, weit)), w - welle(welt.xz + vec2(0, e))));
	vec3 v = normalize(CAMERA_POSITION_WORLD - welt);
	float fres = 0.03 + 0.97 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	vec3 himmel = mix(vec3(0.50, 0.66, 0.92), vec3(0.13, 0.30, 0.66), smoothstep(0.0, 0.7, r.y));
	// Am Rand spiegeln sich Wald und Hang.
	himmel = mix(vec3(0.045, 0.080, 0.050), himmel, smoothstep(0.10, 0.34, r.y + (w - 0.7) * 0.15));
	vec3 wasser = mix(vec3(0.16, 0.27, 0.21), vec3(0.020, 0.095, 0.125), smoothstep(0.0, 1.9, tief));
	float gischt = smoothstep(0.70, 0.95, fbm2(welt.xz * vec2(1.1, 0.7) + vec2(0.0, film_zeit * 1.3), 5) + 0.38 * smoothstep(0.7, 0.0, tief)) * smoothstep(420.0, 60.0, weit);
	vec3 l = normalize(sonne);
	float blitz = pow(max(dot(r, l), 0.0), 90.0) * 3.0;
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = mix(wasser, himmel, fres) + vec3(0.8, 0.9, 1.0) * blitz + vec3(0.55, 0.62, 0.68) * gischt * 0.55;
	ALPHA = smoothstep(0.0, 0.35, tief) * mix(0.75, 1.0, smoothstep(0.2, 1.4, tief));
}
