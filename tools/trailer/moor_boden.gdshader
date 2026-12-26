shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: Moorboden. Nasser Torf am Wasser, darueber Moospolster und fahles Gras. Unter dem Spiegel sieht ihn die gespiegelte Kamera nicht.

#include "gemeinsam.gdshaderinc"

uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform sampler2D gras : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float breit = 160.0;
varying vec3 welt;

float h(vec2 p) {
	return texture(hoehe, p / breit + 0.5).r;
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && welt.y < 0.0) {
		discard;
	}
	vec2 p = welt.xz;
	float e = 0.12;
	float fein = fbm2(p * 5.0, 5);
	float grob = fbm2(p * 0.7 + 4.0, 4);
	vec2 g = vec2(h(p + vec2(e, 0.0)) - h(p - vec2(e, 0.0)), h(p + vec2(0.0, e)) - h(p - vec2(0.0, e))) / (2.0 * e);
	vec2 k = vec2(fbm2((p + vec2(0.03, 0.0)) * 5.0, 5) - fein, fbm2((p + vec2(0.0, 0.03)) * 5.0, 5) - fein) / 0.03;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y) - vec3(k.x, 0.0, k.y) * 0.07);
	float y = welt.y + (grob - 0.47) * 0.10;
	float nass = smoothstep(0.16, 0.01, y);
	// kleine Polster, Halme und Krumen in der Naehe
	float nah = smoothstep(16.0, 4.0, length(VERTEX));
	float q = 0.012;
	float krume = fbm2(p * 26.0, 3);
	vec2 kk = vec2(fbm2((p + vec2(q, 0.0)) * 26.0, 3) - krume, fbm2((p + vec2(0.0, q)) * 26.0, 3) - krume) / q;
	n = normalize(n - vec3(kk.x, 0.0, kk.y) * 0.020 * nah * smoothstep(-0.02, 0.22, welt.y));
	vec3 torf = vec3(0.060, 0.043, 0.036) * (0.55 + 1.0 * fein);
	vec3 moos = mix(vec3(0.088, 0.092, 0.056), vec3(0.150, 0.105, 0.120), smoothstep(0.32, 0.56, grob)) * (0.45 + 1.25 * fein);
	vec3 halm = texture(gras, p * 0.35).rgb * vec3(0.42, 0.36, 0.40);
	vec3 col = mix(torf, mix(moos, halm, 0.35 + 0.4 * smoothstep(0.4, 0.6, fein)), smoothstep(0.05, 0.26, y));
	col *= mix(1.0, 0.55 + 1.0 * krume, nah);
	ALBEDO = col * mix(1.0, 0.45, nass);
	// nass glaenzt der Torf nur ganz nah; weiter weg waeren es im Gegenlicht einzelne weisse Punkte, die flimmern
	float glanz = nass * smoothstep(9.0, 3.0, length(VERTEX));
	ROUGHNESS = mix(0.92, 0.42, glanz * smoothstep(0.35, 0.65, fein));
	SPECULAR = mix(0.12, 0.40, glanz);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
