// Tile decay of a building shell (build and destruction stages, user spec 2026-12-07;
// triangles instead of squares since 2026-12-21).
// Every face is projected along its main axis (the largest component of the face
// normal) onto a lattice of triangles with edge decay_tile metres (model space). The
// lattice points are shifted a little by a hash and about 45 % of the triangles are
// halved (corner to the middle of the opposite side), so the pieces differ in size:
// the largest has at most four times the area of the smallest. Every piece gets a fixed
// score in 0..1 from a hash, pulled down for high pieces so the roof goes first;
// fragments in pieces scoring below `decay` are cut away and show the inner skeleton.
// Parallel faces at different depths get their own pieces (depth layers, taken at the
// triangle's centre so a layer never cuts through a triangle).
// BuildingSkeleton.tile_at() computes the SAME pieces on the CPU to throw the matching
// shards — keep both in step.
//
// `decay` per mesh instance:  0 = whole shell, original culling
//                             > 0 = cut, back faces shown darkened (inside of the walls)
//                             < 0 = shard: nothing cut, both sides shown
//
// Usage: decay_pos = VERTEX in vertex(); in fragment()
//   if (decay_cut(FRONT_FACING)) discard;   ALBEDO *= decay_shade(FRONT_FACING);

instance uniform float decay = 0.0;
uniform float decay_tile = 1.0;
uniform float decay_height = 3.0;
// The original material showed one side only: keep it so while the shell is whole.
uniform bool decay_single_sided = true;
uniform float decay_inside = 0.35;

varying vec3 decay_pos;

const vec3 DECAY_OFFSET = vec3(0.37, 0.11, 0.73);
// Shift of a lattice point per 2D axis, in edges (at most 0.06 * sqrt(2) = 0.085). An area
// then changes by at most 1.5 * 0.085 + 2 * 0.085^2 = 0.142 of 0.433 (a third), so a
// whole triangle is at most twice a smaller whole one and four times a half.
const float DECAY_JITTER = 0.06;
// Share of halved triangles, of 65536.
const uint DECAY_HALVED = 29491u;
// Thickness of a depth layer, in edges.
const float DECAY_LAYER = 1.5;
const float DECAY_HEIGHT_WEIGHT = 0.25;

uint decay_hash(ivec3 c) {
	uint h = (uint(c.x) * 73856093u) ^ (uint(c.y) * 19349663u) ^ (uint(c.z) * 83492791u);
	h ^= h >> 13u;
	h *= 1540483477u;
	h ^= h >> 15u;
	return h;
}

// Shifted lattice point g (lattice coordinates) in 2D, in edges.
vec2 decay_lattice(ivec2 g, int axis) {
	uint h = decay_hash(ivec3(g.x, g.y, axis + 101));
	vec2 j = vec2(float(h & 65535u), float(h >> 16u)) / 65535.0 * 2.0 - 1.0;
	return vec2(float(g.x) + 0.5 * float(g.y), float(g.y) * 0.8660254) + j * DECAY_JITTER;
}

float decay_edge(vec2 a, vec2 b, vec2 p) {
	vec2 e = b - a;
	vec2 v = p - a;
	return e.x * v.y - e.y * v.x;
}

// Score of the piece under p (model space) on a face with normal n (any length or sign).
float decay_score(vec3 p, vec3 n) {
	vec3 an = abs(n);
	int axis = (an.x >= an.y && an.x >= an.z) ? 0 : (an.y >= an.z ? 1 : 2);
	vec3 q = p / decay_tile + DECAY_OFFSET;
	vec2 uv;
	float d;
	vec2 grad;
	if (axis == 0) {
		uv = q.zy; d = q.x; grad = -n.zy / n.x;
	} else if (axis == 1) {
		uv = q.xz; d = q.y; grad = -n.xz / n.y;
	} else {
		uv = q.xy; d = q.z; grad = -n.xy / n.z;
	}
	vec2 st = vec2(uv.x - uv.y * 0.57735027, uv.y * 1.15470054);
	ivec2 base = ivec2(floor(st));
	vec2 pts[16];
	for (int k = 0; k < 16; k++) {
		pts[k] = decay_lattice(base + ivec2(k % 4 - 1, k / 4 - 1), axis);
	}
	for (int dj = -1; dj <= 1; dj++) {
		for (int di = -1; di <= 1; di++) {
			for (int up = 0; up < 2; up++) {
				// Corners counter-clockwise; index into pts = (x + 1) + (y + 1) * 4.
				int k0 = di + 1 + (dj + 1) * 4;
				vec2 a = up == 0 ? pts[k0] : pts[k0 + 1];
				vec2 b = up == 0 ? pts[k0 + 1] : pts[k0 + 5];
				vec2 c = pts[k0 + 4];
				if (decay_edge(a, b, uv) < 0.0 || decay_edge(b, c, uv) < 0.0
						|| decay_edge(c, a, uv) < 0.0) {
					continue;
				}
				ivec2 cell = base + ivec2(di, dj);
				vec2 full = (a + b + c) / 3.0;
				vec2 centre = full;
				int half_i = 0;
				uint hh = decay_hash(ivec3(cell.x * 2 + up, cell.y, axis + 7));
				if ((hh & 65535u) < DECAY_HALVED) {
					uint corner = (hh >> 16u) % 3u;
					vec2 v0 = corner == 0u ? a : (corner == 1u ? b : c);
					vec2 v1 = corner == 0u ? b : (corner == 1u ? c : a);
					vec2 v2 = corner == 0u ? c : (corner == 1u ? a : b);
					vec2 m = (v1 + v2) * 0.5;
					if (decay_edge(v0, m, uv) < 0.0) {
						centre = (v0 + v1 + m) / 3.0;
					} else {
						centre = (v0 + m + v2) / 3.0;
						half_i = 1;
					}
				}
				int layer = int(floor((d + dot(grad, full - uv)) / DECAY_LAYER));
				float y = axis == 1 ? d + dot(grad, centre - uv) : centre.y;
				uint hs = decay_hash(ivec3(cell.x * 2 + up, cell.y * 2 + half_i, layer * 3 + axis));
				float noise = float(hs & 65535u) / 65535.0;
				float height = (y - DECAY_OFFSET.y) * decay_tile;
				return mix(noise, 1.0 - clamp(height / decay_height, 0.0, 1.0), DECAY_HEIGHT_WEIGHT);
			}
		}
	}
	return 1.0;
}

bool decay_cut(bool front) {
	if (decay == 0.0) {
		return decay_single_sided && !front;
	}
	if (decay < 0.0) {
		return false;
	}
	vec3 n = cross(dFdx(decay_pos), dFdy(decay_pos));
	return decay_score(decay_pos, n) < decay;
}

float decay_shade(bool front) {
	return (front || decay == 0.0) ? 1.0 : decay_inside;
}
