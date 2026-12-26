shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: verwittertes Holz des Stegs. UV = Meter laengs und quer zur Faser, TANGENT laeuft laengs. COLOR.r = Kennzahl des Bretts,
// COLOR.g = 1 am Hirnholz (Ringe um UV 0,0), COLOR.b = halbe Laenge/2 fuer die Naegel (0 = keine).

#include "gemeinsam.gdshaderinc"

varying vec3 welt;
varying vec3 n;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float faser(vec2 p) {
	float weich = fbm2(vec2(p.x * 1.3, p.y * 9.0), 3);
	float f = 0.55 * rau2(vec2(p.x * 1.6 + 3.0 * weich, p.y * 62.0 + 5.0 * weich)) + 0.45 * rau2(vec2(p.x * 4.5, p.y * 150.0));
	float riss = smoothstep(0.10, 0.0, abs(rau2(vec2(p.x * 0.9 + 7.0, p.y * 22.0 + 2.5 * weich)) - 0.5)) * smoothstep(0.52, 0.66, rau2(vec2(p.x * 2.1, p.y * 8.0 + 40.0)));
	return f * 0.75 - riss * 0.9;
}

void fragment() {
	// was unter Wasser steckt, sieht die gespiegelte Kamera nicht
	if (CAMERA_POSITION_WORLD.y < 0.0 && welt.y < 0.0) {
		discard;
	}
	float nr = COLOR.r;
	vec2 p = UV + vec2(nr * 37.0, nr * 91.0);
	float weit = smoothstep(14.0, 5.0, length(VERTEX));
	float f = faser(p);
	float grob = fbm3(welt * vec3(1.7, 2.6, 1.7), 3);
	vec3 c = mix(vec3(0.075, 0.060, 0.058), vec3(0.270, 0.232, 0.220), clamp(f * 0.95 + 0.20, 0.0, 1.0));
	if (COLOR.g > 0.5) {
		float r = length(UV * vec2(1.0, 1.25) + (nr - 0.5) * vec2(0.05, 0.16) + 0.006 * vec2(rau2(UV * 40.0), rau2(UV * 40.0 + 9.0)));
		c = mix(vec3(0.090, 0.072, 0.066), vec3(0.165, 0.136, 0.126), 0.5 + 0.5 * smoothstep(5.5, 2.0, length(VERTEX)) * sin(r * 620.0 + 3.0 * nr + 2.0 * rau2(UV * 30.0)));
		float strahl = rau2(vec2(atan(UV.y, UV.x) * 7.0 + nr * 20.0, 2.0));
		c *= 1.0 - 0.35 * smoothstep(0.66, 0.80, strahl) * smoothstep(0.004, 0.03, r);
	} else {
		float e = 0.0016;
		NORMAL = normalize(NORMAL - BINORMAL * clamp((faser(p + vec2(0.0, e)) - f) / e * 0.0016, -0.45, 0.45) * weit);
	}
	c *= mix(0.62, 1.22, h12(vec2(nr * 83.0, 1.7))) * (0.60 + 0.85 * grob);
	// oben fahl ausgeblichen, in der Mitte blank getreten
	c = mix(c, c * vec3(1.25, 1.20, 1.28), smoothstep(0.6, 0.95, n.y));
	// Moos sitzt an Raendern und auf der Schattenseite
	float rand = COLOR.b > 0.0 ? smoothstep(0.60, 1.0, abs(UV.x) / (COLOR.b * 2.0)) : 0.4;
	float moos = smoothstep(0.50, 0.68, grob * 0.8 + 0.28 * f + 0.22 * rand) * smoothstep(-0.3, 0.5, n.y);
	c = mix(c, vec3(0.070, 0.085, 0.034) * (0.6 + 1.0 * f), moos * 0.65);
	// Naegel mit Rostfahne
	if (COLOR.b > 0.0 && n.y > 0.6) {
		vec2 q = vec2(abs(UV.x) - (COLOR.b * 2.0 - 0.105), abs(UV.y) - 0.045);
		float d = length(q);
		c = mix(c, c * vec3(0.55, 0.36, 0.28), smoothstep(0.030, 0.006, length(q * vec2(0.45, 1.0))) * 0.7);
		c = mix(c, vec3(0.030, 0.024, 0.026), smoothstep(0.0085, 0.0065, d));
	}
	// nass und veralgt an der Wasserlinie
	float nass = smoothstep(0.24, 0.05, welt.y + (grob - 0.45) * 0.20);
	c = mix(c, vec3(0.030, 0.036, 0.018) * (0.5 + f), nass * 0.80);
	ALBEDO = c;
	ROUGHNESS = mix(0.80, 0.30, nass);
	SPECULAR = mix(0.22, 0.5, nass);
}
