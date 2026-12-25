shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer: eine Schicht der Wolkendecke. Mehrere uebereinander, jede hoehere laesst nur die dichteren Stellen stehen.

#include "gemeinsam.gdshaderinc"

uniform sampler2D wolken : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 ton : source_color = vec3(1.0);
uniform vec3 licht = vec3(0.8, 0.6, 0.05);
uniform float stufe = 0.0;   // 0 unten .. 1 oben, 2 = Schleierwolken
uniform float ziehen = 0.0;

varying vec2 ort;
varying vec3 welt;

void vertex() {
	ort = VERTEX.xz / 6.0;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = ort * 0.5 + 0.5 + vec2(ziehen, 0.0);
	vec3 w = texture(wolken, uv).rgb;
	float nah = smoothstep(16.0, 4.0, length(CAMERA_POSITION_WORLD - welt));
	float fein = fbm2(ort * 70.0 + film_zeit * 0.01, 5) - 0.47;
	mat3 lage = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec2 hin = normalize((transpose(lage) * licht).xz) * 0.006;
	float d = w.r + fein * mix(0.35, 0.75, nah) * smoothstep(0.02, 0.3, w.r);
	float davor = texture(wolken, uv + hin).r;
	// Der Sonne zugewandte Raender leuchten, die Gegenseite ist blaugrau.
	float hell = clamp(0.80 + (w.r - davor) * 1.6 + fein * 0.5 + 0.12 * stufe, 0.36, 1.08);
	float schwelle = 0.10 + 0.55 * min(stufe, 1.0);
	float a = smoothstep(schwelle, schwelle + 0.34, d) * mix(0.42, 0.80, smoothstep(0.12, 0.42, abs(dot(normalize(CAMERA_POSITION_WORLD - welt), lage[1]))));
	if (stufe > 1.5) {
		a = w.g * 0.42 * (0.7 + fein);
		hell = 0.95;
	}
	a *= 1.0 - smoothstep(0.93, 1.0, length(ort));
	ALBEDO = ton * mix(vec3(0.24, 0.32, 0.50), vec3(0.93, 0.97, 1.0), hell);
	ALPHA = clamp(a, 0.0, 1.0);
}
