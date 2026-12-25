shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

// Trailer: Nadeln, Laub und Gras als Karten mit ausgeschnittener Textur. COLOR.r = Licht (innen dunkel),
// COLOR.g = wie stark der Wind das Stueck bewegt.

#include "gemeinsam.gdshaderinc"

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 ton_a = vec3(1.0);
uniform vec3 ton_b = vec3(1.0);
uniform vec3 durch = vec3(0.24, 0.32, 0.08);
uniform float wind = 0.18;
uniform float schwelle = 0.42;
uniform float fern = 1.0e9;   // ab hier ausblenden

varying float art;
varying float licht_innen;

void vertex() {
	vec3 fuss = MODEL_MATRIX[3].xyz;
	art = h12(fuss.xz * 1.37);
	licht_innen = COLOR.r;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float boe = sin(film_zeit * 1.1 + fuss.x * 0.06 + fuss.z * 0.05) + 0.5 * sin(film_zeit * 2.3 + w.x * 0.4 + w.y * 0.3);
	float zittern = sin(film_zeit * 5.1 + w.x * 2.1 + w.z * 1.7 + w.y);
	vec3 schub = vec3(0.8, -0.1, 0.45) * (boe * 0.8 + zittern * 0.22) * wind * COLOR.g;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * schub;
	// Zur Ferne hin wird es allmaehlich niedriger, nirgends reisst es ab.
	VERTEX.y *= 1.0 - smoothstep(fern * 0.45, fern, distance(fuss, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec4 t = texture(bild, UV);
	float lod = textureQueryLod(bild, UV).x;
	ALPHA = clamp(t.a * (1.0 + max(lod, 0.0) * 0.30), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = schwelle;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(bild, 0));
	vec3 c = t.rgb * mix(ton_a, ton_b, art);
	ALBEDO = c * mix(0.30, 1.10, licht_innen);
	BACKLIGHT = durch * licht_innen * 0.75;
	ROUGHNESS = 0.80;
	SPECULAR = 0.18;
	AO = mix(0.35, 1.0, licht_innen);
	// Beide Seiten der Karte bekommen Licht wie die Krone, nicht wie das einzelne Blatt.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
