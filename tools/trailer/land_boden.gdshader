shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer, Einstellung 2: Gelaende. Die Hoehe kommt aus der Karte (land_bauen.py), Farbe nach Steilheit,
// Hoehe und Maske (r Weg, g Waldboden, b Ufer).

#include "gemeinsam.gdshaderinc"

uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform sampler2D maske : filter_linear_mipmap, repeat_disable;
uniform sampler2D gras : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float breit = 2560.0;
uniform float mitte_z = 250.0;

varying vec3 welt;

vec2 karte(vec2 p) {
	return vec2(p.x / breit, (p.y - mitte_z) / breit) + 0.5;
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	welt.y = textureLod(hoehe, karte(welt.xz), 0.0).r;
	VERTEX.y = welt.y;
}

vec3 dreifach(sampler2D bild, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(bild, p.zy).rgb * w.x + texture(bild, p.xz).rgb * w.y + texture(bild, p.xy).rgb * w.z;
}

void fragment() {
	vec2 uv = karte(welt.xz);
	float e = 1.6;
	float hx = texture(hoehe, uv + vec2(e / breit, 0)).r - texture(hoehe, uv - vec2(e / breit, 0)).r;
	float hz = texture(hoehe, uv + vec2(0, e / breit)).r - texture(hoehe, uv - vec2(0, e / breit)).r;
	vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));
	float weit = length(CAMERA_POSITION_WORLD - welt);
	float fein = fbm3(welt * 0.35, 5) - 0.47;
	float grob = fbm2(welt.xz * 0.021, 4) - 0.47;
	vec3 m = texture(maske, uv).rgb;
	vec3 g1 = texture(gras, welt.xz * 0.11).rgb;
	vec3 g2 = texture(gras, welt.zx * 0.023 + 0.4).rgb;
	vec3 wiese = mix(g1, g2, clamp(0.35 + weit / 160.0, 0.35, 0.85));
	wiese *= mix(vec3(0.80, 0.86, 0.62), vec3(1.10, 1.0, 0.70), smoothstep(-0.2, 0.2, grob));
	wiese *= mix(vec3(1.25, 1.18, 0.95), vec3(1.75, 1.50, 1.0), smoothstep(15.0, 120.0, weit));   // aus der Ferne so hell wie das Gras darauf
	vec3 waldboden = mix(vec3(0.075, 0.062, 0.036), vec3(0.085, 0.105, 0.040), smoothstep(-0.1, 0.12, fein + grob * 0.4)) * (0.7 + 1.2 * dot(g1, vec3(0.4)));
	vec3 erde = texture(sand, welt.xz * 0.13).rgb * vec3(0.44, 0.36, 0.27);
	vec3 kies = texture(sand, welt.xz * 0.16).rgb * vec3(0.52, 0.51, 0.47) * (0.75 + 0.6 * rau2(welt.xz * 3.3));
	// Fels: Schichten und Rippen, dazu eine feine Normale.
	vec3 q = welt * vec3(0.050, 0.050, 0.050);
	float schicht = rau2(vec2(welt.y * 0.16 + fbm3(q, 4) * 5.0, 1.0));
	vec3 stein = dreifach(fels, welt * 0.05, n) * 0.55 + dreifach(fels, welt * 0.011, n) * 0.55;
	stein *= mix(vec3(0.62, 0.58, 0.55), vec3(1.0, 0.97, 0.93), schicht) * (0.86 + fein * 0.9);
	float steil = 1.0 - n.y;
	float s_fels = smoothstep(0.20, 0.34, steil + fein * 0.16 + smoothstep(170.0, 330.0, welt.y) * 0.12);
	vec3 col = mix(wiese, waldboden, m.g * 0.9);
	col = mix(col, kies, smoothstep(0.35, 0.85, m.b + fein * 0.5) * (1.0 - m.r));
	col = mix(col, erde, smoothstep(0.25, 0.75, m.r + fein * 0.5));
	col = mix(col, stein, s_fels);
	float schnee = smoothstep(265.0, 330.0, welt.y + grob * 120.0 + fein * 50.0) * smoothstep(0.52, 0.30, steil + fein * 0.2);
	col = mix(col, vec3(0.84, 0.89, 0.97), schnee);
	float nass = smoothstep(0.9, 0.0, welt.y);
	col *= mix(1.0, 0.42, nass);
	float b = 0.35;
	vec3 stoss = vec3(fbm3((welt + vec3(b, 0, 0)) * 0.55, 4), 0.0, fbm3((welt + vec3(0, 0, b)) * 0.55, 4)) - fbm3(welt * 0.55, 4) * vec3(1, 0, 1);
	n = normalize(n - stoss * mix(0.7, 2.6, s_fels) * smoothstep(900.0, 60.0, weit));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.45, nass);
	SPECULAR = 0.25;
	AO = 1.0 - m.g * 0.35;
}
