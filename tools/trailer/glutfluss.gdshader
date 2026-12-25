shader_type spatial;
render_mode unshaded, cull_disabled;

// Trailer Nr. 6: Lava. Dunkle Krustenschollen treiben auf der Glut; zum Ufer hin mehr Kruste.

#include "gemeinsam.gdshaderinc"

uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform float breit = 2560.0;
uniform float mitte_z = -350.0;
varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float tief = clamp(-texture(hoehe, vec2(welt.x / breit, (welt.z - mitte_z) / breit) + 0.5).r, 0.0, 3.0);
	float weit = length(CAMERA_POSITION_WORLD - welt);
	vec2 p = welt.xz + vec2(0.15, 0.9) * film_zeit * 1.6;
	vec2 wirr = vec2(fbm2(p * 0.10, 3), fbm2(p.yx * 0.10 + 9.0, 3)) * 7.0;
	float gross = fbm2((p + wirr) * 0.13, 6);
	float fein = fbm2((p + wirr * 1.4) * 0.55 + film_zeit * 0.07, 5);
	float ader = 1.0 - abs(fbm2((p + wirr) * 0.22 + 40.0, 5) - 0.47) * 9.0;
	float heiss = smoothstep(0.36, 0.72, gross) * 0.75 + max(ader, 0.0) * 0.55 + (fein - 0.47) * 0.8;
	heiss *= mix(0.35, 1.0, smoothstep(0.2, 1.9, tief));
	heiss = mix(heiss, 0.55, smoothstep(120.0, 700.0, weit) * 0.6);
	vec3 col = mix(vec3(0.030, 0.012, 0.010), vec3(0.75, 0.055, 0.008), smoothstep(0.10, 0.42, heiss));
	col = mix(col, vec3(1.9, 0.42, 0.035), smoothstep(0.38, 0.75, heiss));
	col = mix(col, vec3(2.8, 1.55, 0.36), smoothstep(0.80, 1.25, heiss));
	ALBEDO = col;
}
