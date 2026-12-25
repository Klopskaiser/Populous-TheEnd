shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// The column of light in which the werewolf jumps (JumpLight, campaign I.6): soft at its sides,
// fading upwards, streaks rising in it. The mesh is a cylinder one metre high around its middle.

uniform vec3 color : source_color = vec3(0.45, 0.78, 1.0);
uniform float strength = 0.5;
uniform float softness = 2.2;

varying float v_up;
varying float v_turn;

void vertex() {
	v_up = VERTEX.y + 0.5;
	v_turn = atan(VERTEX.x, VERTEX.z);
}

void fragment() {
	float side = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), softness);
	float fade = pow(1.0 - v_up, 1.4) * smoothstep(0.0, 0.03, v_up);
	float streaks = 0.75 + 0.25 * sin(v_turn * 7.0 + sin(v_up * 9.0 - TIME * 3.0) * 1.5);
	ALBEDO = color * side * fade * streaks * strength;
}
