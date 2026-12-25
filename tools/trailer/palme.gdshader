shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 7: Palmen (strand_palmen.gd). COLOR: r Licht (innen dunkel), g Biegung des Stamms (0 Fuss..1 Krone), b Biegung des Wedels
// (0 Stiel..1 Spitze), a Kennzahl des Wedels. UV.y laeuft am Stamm in Metern hoch; UV.x > 1.5 heisst Holz, > 2.5 Kokosnuss.

#include "gemeinsam.gdshaderinc"

uniform float sturm = 0.0;
uniform float hoch = 8.0;
uniform vec2 hose = vec2(-28.0, -22.0);      // die Wasserhose saugt: dorthin biegen sie sich
varying float art;

void vertex() {
	vec3 fuss = MODEL_MATRIX[3].xyz;
	art = h12(fuss.xz * 1.37 + 3.0);
	float t = film_zeit;
	float boe = 0.6 * sin(t * 0.9 + fuss.x * 0.13 + fuss.z * 0.09) + 0.4 * sin(t * 1.7 + fuss.x * 0.31 + art * 6.0);
	vec3 hin = normalize(vec3(0.85, 0.0, -0.50));
	float g = COLOR.g * COLOR.g;
	vec3 schub = hin * g * (0.10 * boe) * hoch / 8.0;
	// Sog: Boeen laufen durch den Hain, der Stamm federt, die Wedel stehen wie Fahnen und peitschen
	float ruck = 0.5 + 0.5 * sin(t * 2.6 + fuss.x * 0.10 - fuss.z * 0.07 + art * 1.5);
	vec3 sog = normalize(vec3(hose.x - fuss.x, 0.0, hose.y - fuss.z));
	schub += sog * g * sturm * (1.7 + 1.1 * ruck + 0.16 * sin(t * 6.3 + art * 9.0)) * hoch / 8.0;
	schub.y -= dot(schub, schub) / hoch;
	float p = COLOR.a * 40.0;
	float b = COLOR.b * COLOR.b;
	schub += b * (hin * (0.12 * sin(t * 1.3 + p + fuss.z * 0.2)) + vec3(0.0, 1.0, 0.0) * (0.16 * sin(t * 1.9 + p * 1.7)));
	vec3 quer = vec3(-sog.z, 0.0, sog.x);
	schub += b * sturm * (sog * (2.0 + 1.1 * ruck) + vec3(0.0, 1.0, 0.0) * (0.35 * ruck + 0.42 * sin(t * 9.0 + p - 2.5 * COLOR.b)) + quer * 0.38 * sin(t * 7.3 + p * 1.7 - 2.0 * COLOR.b));
	schub += COLOR.b * vec3(0.3, 0.5, 0.3) * sin(t * (4.0 + 5.0 * sturm) + p + UV.y * 9.0) * (0.022 + 0.05 * sturm);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * schub;
}

void fragment() {
	vec3 n = NORMAL;
	if (UV.x > 2.5) {
		ALBEDO = mix(vec3(0.20, 0.27, 0.05), vec3(0.30, 0.16, 0.05), art);
		ROUGHNESS = 0.55;
	} else if (UV.x > 1.5) {
		float ring = fract(UV.y * 5.5 + 0.25 * sin(UV.x * 40.0));
		float streif = fbm2(vec2(UV.x * 90.0, UV.y * 3.0), 3);
		ALBEDO = mix(vec3(0.27, 0.205, 0.140), vec3(0.42, 0.345, 0.255), streif) * mix(0.55, 1.08, smoothstep(0.0, 0.22, ring) * smoothstep(1.05, 0.80, ring)) * mix(0.75, 1.0, COLOR.r);
		ROUGHNESS = 0.9;
		SPECULAR = 0.2;
	} else {
		float alt = COLOR.a;
		vec3 jung = mix(vec3(0.120, 0.215, 0.022), vec3(0.055, 0.150, 0.022), art);
		vec3 col = mix(jung, vec3(0.34, 0.29, 0.07), smoothstep(0.55, 1.0, UV.x) * 0.45);
		col = mix(col, vec3(0.36, 0.23, 0.09), step(0.965, alt));      // einzelne trockene Wedel
		ALBEDO = col * mix(0.45, 1.15, COLOR.r);
		BACKLIGHT = vec3(0.22, 0.29, 0.02) * COLOR.r * 0.8;
		ROUGHNESS = 0.55;
		SPECULAR = 0.16;
	}
	NORMAL = FRONT_FACING ? n : -n;
}
