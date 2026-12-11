// Work effects of a building (BuildingWorkFx): smoke, sparks, flames, dust, light
// motes and leaves that show while the building is working. Shared by
// building_work_fx_mix.gdshader (alpha blend) and building_work_fx_add.gdshader
// (additive); the including shader only sets the render mode.
//
// Like the tornado specks, everything moves HERE from TIME: one MultiMesh of quads
// per building and effect kind, one draw call, no script tick. Every quad lives
// `life` seconds over and over: it is born at its emitter, climbs `rise` metres,
// spreads, grows or shrinks, fades and starts again with new dice.
//
// Instance transform: origin = the emitter (model space of the building), uniform
//                     scale = strength of the emitter (sizes and distances).
// INSTANCE_CUSTOM:    x = phase in the life cycle (0..1), y/z/w = seeds (0..1).
// Mesh: a unit quad in the XY plane (-0.5..0.5), billboarded in view space.

// Seconds one particle lives.
uniform float life = 4.0;
// Metres climbed in a life; ease < 1 = fast at first, then slower.
uniform float rise = 2.5;
uniform float ease = 1.0;
// Metres dropped again by the end of the life (sparks and straw arc back down).
uniform float fall = 0.0;
// Edge of the quad at birth and at the end (metres).
uniform float size_a = 0.3;
uniform float size_b = 0.9;
// Horizontal offset at birth and sideways wander by the end (metres).
uniform float spread = 0.05;
uniform float drift = 0.25;
// World-space shift by the end of the life (metres, grows with the square of the
// age): every chimney of the map leans the same way.
uniform vec3 wind = vec3(0.0);
uniform vec4 color_a : source_color = vec4(0.4, 0.4, 0.4, 0.6);
uniform vec4 color_b : source_color = vec4(0.6, 0.6, 0.6, 0.0);
// 0 lumpy puff, 1 spark (diamond), 2 flame tongue, 3 leaf, 4 glowing mote.
uniform int shape = 0;
// > 0: the particles are born in this many gusts per life instead of evenly
// (hammer blows, kicked-up dust).
uniform float bursts = 0.0;
// Turns per life around the view axis (leaves tumble).
uniform float spin = 0.0;

// Which ages are drawn, so a column grows out of the chimney and drifts away when
// the work stops (BuildingWorkFx tweens it over one life):
//   gate >= 0   only particles younger than gate (0 = nothing, > 1 = all)
//   gate <  0   only particles older than -gate (the emitter has stopped)
instance uniform float gate = 2.0;

varying vec4 v_col;
varying float v_seed;

float fx_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	if (bursts > 0.5) {
		ph = (floor(ph * bursts) + 0.16 * INSTANCE_CUSTOM.y) / bursts;
	}
	float cyc = TIME / life + ph;
	float t = fract(cyc);
	float n = floor(cyc);   // which life: new dice every time
	float r1 = fx_hash(vec2(INSTANCE_CUSTOM.y * 91.7 + 0.3, n));
	float r2 = fx_hash(vec2(INSTANCE_CUSTOM.z * 57.3 + 1.7, n + 3.0));
	float r3 = fx_hash(vec2(INSTANCE_CUSTOM.w * 33.1 + 4.1, n + 7.0));

	float k = length(MODEL_MATRIX[0].xyz);
	vec3 origin = MODEL_MATRIX[3].xyz;
	float ang = r1 * TAU;
	float out_r = spread * sqrt(r2) + drift * t * (0.4 + 0.6 * r3);
	float up = rise * pow(t, ease) - fall * t * t;
	vec3 offset = vec3(cos(ang) * out_r, up, sin(ang) * out_r) + wind * t * t;
	// A slow sideways sway on top, so a column does not rise like a ruler.
	offset.x += drift * 0.35 * t * sin(TIME * 0.8 + r1 * 30.0);
	offset.z += drift * 0.35 * t * cos(TIME * 0.7 + r2 * 30.0);
	vec4 centre = VIEW_MATRIX * vec4(origin + offset * k, 1.0);

	float size = k * mix(size_a, size_b, t) * (0.75 + 0.5 * r3);
	// Flames stand upright; everything else gets a fixed random turn (and tumbles
	// when `spin` is set).
	float rot = shape == 2 ? (r2 - 0.5) * 0.5
		: (r2 - 0.5) * 6.0 + spin * TAU * t * (r1 > 0.5 ? 1.0 : -1.0);
	vec2 q = vec2(VERTEX.x * cos(rot) - VERTEX.y * sin(rot),
		VERTEX.x * sin(rot) + VERTEX.y * cos(rot));
	centre.xy += q * size;
	POSITION = PROJECTION_MATRIX * centre;

	float fade = smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.5, 1.0, t));
	float open = gate >= 0.0
		? 1.0 - smoothstep(gate - 0.06, gate, t)
		: smoothstep(-gate - 0.06, -gate, t);
	v_col = mix(color_a, color_b, t);
	v_col.a *= fade * open;
	v_seed = r1;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	p.y = -p.y;   // y up
	float a;
	float shade = 1.0;
	if (shape == 0) {
		// A puff with a lumpy outline, a little lighter on top.
		float r = length(p);
		float an = atan(p.y, p.x);
		float edge = 0.8 + 0.11 * sin(an * 3.0 + v_seed * 6.28) + 0.07 * sin(an * 5.0 - v_seed * 11.0);
		a = 1.0 - smoothstep(edge - 0.2, edge, r);
		shade = 0.9 + 0.2 * (p.y * 0.5 + 0.5);
	} else if (shape == 1) {
		a = 1.0 - smoothstep(0.5, 1.0, abs(p.x) + abs(p.y));
	} else if (shape == 2) {
		// Wide and round at the foot, pointed at the top.
		float w = (0.1 + 0.3 * (1.0 - p.y)) * smoothstep(-1.0, -0.55, p.y);
		a = 1.0 - smoothstep(w - 0.2, w, abs(p.x));
		shade = 0.85 + 0.3 * (1.0 - (p.y * 0.5 + 0.5));
	} else if (shape == 3) {
		a = 1.0 - smoothstep(0.7, 1.0, length(vec2(p.x, p.y * 2.3)));
	} else {
		float r = max(1.0 - length(p), 0.0);
		a = r * r;
	}
	ALBEDO = v_col.rgb * shade;
	ALPHA = a * v_col.a;
}
