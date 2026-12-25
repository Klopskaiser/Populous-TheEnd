shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer: die Lufthuelle einer Scheibenwelt, eine flache Kuppel, die am Rand aufleuchtet.

uniform vec3 luft : source_color = vec3(0.35, 0.6, 1.0);
uniform vec3 licht = vec3(0.8, 0.6, 0.05);
uniform float kraft = 1.0;
varying vec3 n;
varying vec3 welt;
varying float hoch;

void vertex() {
	n = normalize((MODEL_NORMAL_MATRIX * NORMAL));
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hoch = VERTEX.y;
}

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD - welt);
	float streif = 1.0 - abs(dot(normalize(n), blick));
	float a = pow(streif, 3.2) * (1.0 - pow(streif, 22.0));
	float tag = 0.35 + 0.65 * max(dot(normalize(n), normalize(licht)), 0.0);
	float nah = smoothstep(1.0, 5.0, length(CAMERA_POSITION_WORLD - welt));
	ALBEDO = luft * a * tag * kraft * nah * smoothstep(-0.02, 0.10, hoch);
}
