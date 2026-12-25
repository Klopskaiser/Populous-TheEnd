shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Trailer, Einstellung 5: Haar und Schopf der Harpie im Fahrtwind. Je weiter eine Straehne von der Kopfmitte weg ist,
// desto staerker weht sie nach hinten (-z, sie fliegt nach +z).

#include "gemeinsam.gdshaderinc"

uniform vec3 kopf = vec3(0.0, 1.75, 0.0);
uniform vec3 farbe : source_color = vec3(1.0);
uniform float punktfarbe = 1.0;
uniform float rau = 0.42;
uniform float kraft = 1.0;

void vertex() {
	vec3 r = VERTEX - kopf;
	float a = smoothstep(0.075, 0.30, length(r)) * smoothstep(0.10, -0.10, r.z);
	float zeit = film_zeit;
	float w = rau3(vec3(r.x * 9.0, r.y * 9.0, r.z * 5.0 + zeit * 7.0)) - 0.5;
	float w2 = rau3(vec3(r.x * 9.0 + 31.0, r.y * 9.0, r.z * 5.0 + zeit * 6.3)) - 0.5;
	VERTEX.z -= kraft * a * (0.20 + 0.05 * sin(zeit * 9.0 + r.x * 14.0));
	VERTEX.y -= kraft * a * r.y * 0.30;
	VERTEX.x *= 1.0 - kraft * a * 0.06;
	VERTEX.xy += kraft * a * vec2(w, w2) * 0.16;
}

void fragment() {
	ALBEDO = farbe * mix(vec3(1.0), COLOR.rgb, punktfarbe);
	ROUGHNESS = rau;
	SPECULAR = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
