shader_type spatial;

// Tribe emblem or tribe paint on a building model (materials named "stamm_*", built
// by tools/gebaeude): the light paint takes the tribe colour, wood, thatch and iron
// keep their own colour. Set up by Building.tint_emblem_surfaces().
//
// The mask comes from brightness, so no extra mask texture is needed: measured
// (2026-12-06) the paint is >= 0.58 linear luminance, wood and iron of the emblems are
// <= 0.05, planks <= 0.13 and thatch <= 0.37 (the "stamm_dach" ridge paint sits on
// thatch, hence the high threshold). The paint's own brightness scales the tribe
// colour, so wear and grain stay visible instead of a flat colour patch.
//
// cull_disabled: some painted surfaces are single sheets meant to be seen from both
// sides (the watchtower railing "stamm_bruestung", the workshop ridge "stamm_dach").
// The glTF material is double-sided, but this override replaces it, so without the
// flag the railing vanished when seen from inside the deck (bug 2026-12-06). The
// one-sided shields lose nothing: their back faces sit inside walls or the stele.
render_mode cull_disabled;

// Falls off tile by tile with the rest of the shell on buildings that have an inner
// skeleton; tint_emblem_surfaces() sets decay_single_sided = false (both sides, see above).
#include "res://shaders/building_decay.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tribe_color : source_color = vec4(1.0);
uniform float mask_low = 0.40;
uniform float mask_high = 0.52;
// Typical paint luminance: maps to the full tribe colour.
uniform float paint_white = 0.67;

void vertex() {
	decay_pos = VERTEX;
}

void fragment() {
	if (decay_cut(FRONT_FACING)) {
		discard;
	}
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float m = smoothstep(mask_low, mask_high, l);
	vec3 painted = tribe_color.rgb * clamp(l / paint_white, 0.0, 1.15);
	ALBEDO = mix(c, painted, m) * decay_shade(FRONT_FACING);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
