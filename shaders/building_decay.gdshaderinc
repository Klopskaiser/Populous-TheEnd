// Tile decay of a building shell (build and destruction stages, user spec 2026-12-07).
// The model is cut into cubes of decay_tile metres (model space). Every cube gets a fixed
// score in 0..1 from a hash of its cell, pulled down for high cubes so the roof goes
// first; fragments in cubes scoring below `decay` are cut away and show the inner
// skeleton. BuildingSkeleton._score() computes the SAME score on the CPU to throw the
// matching shards — keep both in step.
//
// `decay` per mesh instance:  0 = whole shell, original culling
//                             > 0 = cut, back faces shown darkened (inside of the walls)
//                             < 0 = shard: nothing cut, both sides shown
//
// Usage: decay_pos = VERTEX in vertex(); in fragment()
//   if (decay_cut(FRONT_FACING)) discard;   ALBEDO *= decay_shade(FRONT_FACING);

instance uniform float decay = 0.0;
uniform float decay_tile = 0.6;
uniform float decay_height = 3.0;
// The original material showed one side only: keep it so while the shell is whole.
uniform bool decay_single_sided = true;
uniform float decay_inside = 0.35;

varying vec3 decay_pos;

const vec3 DECAY_OFFSET = vec3(0.37, 0.11, 0.73);

uint decay_hash(ivec3 c) {
	uint h = (uint(c.x) * 73856093u) ^ (uint(c.y) * 19349663u) ^ (uint(c.z) * 83492791u);
	h ^= h >> 13u;
	h *= 1540483477u;
	h ^= h >> 15u;
	return h;
}

float decay_score(vec3 p) {
	ivec3 c = ivec3(floor(p / decay_tile + DECAY_OFFSET));
	float noise = float(decay_hash(c) & 65535u) / 65535.0;
	float y = (float(c.y) + 0.5 - DECAY_OFFSET.y) * decay_tile;
	return mix(noise, 1.0 - clamp(y / decay_height, 0.0, 1.0), 0.25);
}

bool decay_cut(bool front) {
	if (decay == 0.0) {
		return decay_single_sided && !front;
	}
	return decay > 0.0 && decay_score(decay_pos) < decay;
}

float decay_shade(bool front) {
	return (front || decay == 0.0) ? 1.0 : decay_inside;
}
