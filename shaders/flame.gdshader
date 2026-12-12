shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

// The game-wide 2D fire (2026-12-12): every flame on units, golems, vehicles,
// burning trees and the fire ram's beam. Replaces the 14 x 18 pixel placeholder
// strip, which turned into coarse blocks once a golem or a vehicle scaled it up.
//
// Still a flat billboard, but drawn procedurally: a teardrop silhouette eaten
// away by rising turbulence, so the edge stays sharp at ANY size and the flicker
// is continuous instead of three frames. Alpha scissor keeps the quads in the
// opaque pass (no sorting against water or other transparent passes).
//
// Per instance (MultiMesh custom data, INSTANCE_CUSTOM.x): a seed in 0..1, so
// neighbouring flames — and the tongues of one big fire — never flicker in step.
//
// Asset override: assets/textures/effects/burning.png (a horizontal strip of
// square frames) still wins — StatusFxRenderer.flame_material() then switches
// use_sheet on and the strip is played here instead of the procedural fire.

uniform vec3 core : source_color = vec3(1.0, 0.95, 0.66);
uniform vec3 flame : source_color = vec3(1.0, 0.6, 0.1);
uniform vec3 deep : source_color = vec3(0.95, 0.3, 0.04);
uniform vec3 rim : source_color = vec3(0.62, 0.1, 0.02);
// Rising speed of the turbulence.
uniform float speed = 1.0;
uniform float cut = 0.5;

uniform bool use_sheet = false;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform float sheet_frames = 1.0;
uniform float sheet_fps = 6.67;

varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		s += a * noise(p);
		p = p * 2.07 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s / 0.875;
}

void vertex() {
	// Camera-facing billboard that keeps the per-instance scale (same as
	// StandardMaterial3D BILLBOARD_ENABLED + billboard_keep_scale).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_seed = INSTANCE_CUSTOM.x;
}

void fragment() {
	if (use_sheet) {
		float frame = floor(mod(TIME * sheet_fps + v_seed * sheet_frames, sheet_frames));
		vec4 c = texture(sheet, vec2((UV.x + frame) / sheet_frames, UV.y));
		ALBEDO = c.rgb;
		ALPHA = c.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else {
		// x: -1..1 across, y: 0 at the base .. 1 at the top.
		vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
		float t = TIME * speed + v_seed * 37.0;
		vec2 off = vec2(v_seed * 91.7, v_seed * 53.3);
		// The whole flame licks sideways, more the higher up.
		float sway = (noise(vec2(q.y * 1.8 - t * 1.6, off.x)) - 0.5) * 0.5 * q.y;
		float x = q.x + sway;
		// Teardrop: round, wide base, narrowing to a point.
		float w = 0.92 * pow(max(1.0 - q.y, 0.0), 0.75)
			* (0.45 + 0.55 * smoothstep(0.0, 0.32, q.y));
		float body = 1.0 - abs(x) / max(w, 0.001);
		// Rising turbulence; it eats harder into the upper half, so the top
		// breaks into separate tongues.
		float n = fbm(vec2(x * 2.2, q.y * 2.4 - t * 2.4) + off);
		float f = body * 0.9 + (n - 0.5) * (0.55 + 0.9 * q.y) + 0.32 - 0.25 * q.y;
		// Round base: never a straight cut along the quad's bottom edge.
		float base = smoothstep(0.0, 0.22, q.y + 0.08 * (1.0 - abs(x) * 2.5));
		f -= (1.0 - base) * 0.9;
		// Heat: 0 at the silhouette, 1 deep inside the lower body; the noise
		// gives the inside its own streaks.
		float n2 = noise(vec2(x * 4.0, q.y * 5.0 - t * 3.5) + off.yx);
		float h = clamp((f - cut) / 0.6 + (n2 - 0.5) * 0.25, 0.0, 1.0)
			* (1.0 - 0.5 * q.y);
		vec3 col = mix(rim, deep, smoothstep(0.0, 0.1, h));
		col = mix(col, flame, smoothstep(0.1, 0.36, h));
		col = mix(col, core, smoothstep(0.5, 0.8, h));
		ALBEDO = col;
		ALPHA = f;
		ALPHA_SCISSOR_THRESHOLD = cut;
	}
}
