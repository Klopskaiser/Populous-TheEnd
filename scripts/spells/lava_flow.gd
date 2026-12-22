class_name LavaFlow extends Node3D

## A molten stream: spawns at a point, creeps downhill (steered by the terrain
## gradient) and leaves a trail of segments. Phase 10c made it red, thick and
## slow — the head runs with LavaCommon.flow_speed, i.e. fast down a scarp and
## barely at all on the flat, where it pools. Molten segments IGNITE every unit
## they touch — lava knows no friends (Unit.ignite: contact damage + burn with
## panic). Visual: ONE continuous terrain-hugging ribbon whose width pulses
## viscously and whose colour ages from a glowing head to black scorch at the
## cooled tail (fault lava skips the scorch and fades out instead). Ticked via
## the UnitManager projectile list; the ribbon only exists in-game (in-tree).
##
## `half_width` scales the same body from a narrow rivulet to a broad CARPET:
## the earthquake pours one wide sheet over the whole length of its scarp
## instead of three separate rivulets (user spec).

const SEGMENT_SPACING: float = 0.6
## Hard cap on the trail: a long-lived flow must not grow its per-check cost
## without bound (phase 10c perf budget).
const MAX_SEGMENTS: int = 28
const CONTACT_RADIUS: float = 0.9
const CHECK_INTERVAL: float = Balance.LAVA_CONTACT_INTERVAL
const VISUAL_INTERVAL: float = Balance.LAVA_VISUAL_INTERVAL
## Below this slope the lava pools and stops flowing.
const MIN_SLOPE: float = Balance.LAVA_MIN_SLOPE
const HALF_WIDTH: float = 0.65
## Over the last stretch of its life the stream SINKS into the ground
## instead of popping out of existence.
const SINK_TIME: float = 1.0
const SINK_DEPTH: float = 0.8
## Clearance above the ground, slope-scaled: the ribbon is a chord through a
## curved surface, so on a scarp the rock pokes through a sheet that merely
## sits 7 cm up (same fix as LavaSurge.SURFACE_LIFT).
const SURFACE_LIFT: float = 0.09
const SURFACE_LIFT_PER_SLOPE: float = 0.25
const SURFACE_LIFT_MAX: float = 0.5
## Mesh resolution across a wide body (metres per lane).
const LANE_WIDTH: float = 1.0
## Width of the soft edge the lava shader frays (metres), see LavaSurge.EDGE_WIDTH.
const EDGE_WIDTH: float = 0.6
## Hard cap on how fast the head may swing round (rad/s). A viscous mass does
## not pirouette — and without the cap the head coiled up on itself: past the
## bottom of a trough the local gradient reverses, it turned back, turned again,
## and the trail knotted into a blob whose cross-vectors pointed every which way
## (the earthquake carpet then looked like it lay ACROSS its scarp — user report).
const MAX_TURN_RATE: float = 1.0

var done: bool = false
var unit_manager: UnitManager = null
var terrain_data: TerrainData = null
var building_manager: BuildingManager = null
## Buildings touched by molten segments accumulate lava contact (destruction
## stages, see Building.add_lava_contact).
var damage_buildings: bool = true
## Per-use tuning: the volcano's flows scorch the ground black, the
## earthquake's fault lava is short and vanishes quickly without a trace.
var flow_range: float = 7.0
var lifetime: float = Balance.LAVA_LIFETIME
var molten_time: float = Balance.LAVA_MOLTEN_TIME
var scorch: bool = true
## Seconds the head waits before it starts running (earthquake: the scarp has
## to be torn open by the TerrainMorph first). It keeps following the ground
## height while it waits, so it rides the rising edge instead of hanging in it.
var start_delay: float = 0.0
## Half the width of the body. The default is a rivulet; the earthquake's
## carpet sets this to half its scarp length and pours down as one sheet.
var half_width: float = HALF_WIDTH
## Swelling of the advancing head. A rivulet gets a fat bulb; a broad carpet
## must not fan out into a mushroom, so its caller dials this down.
var head_bulge: float = 1.5
## How strongly the head is pulled onto the local downhill each step (0 = it
## keeps the direction it was launched with). A narrow rivulet may wander; a
## broad carpet must NOT — it has to run straight down the slope it was poured
## onto, or its whole width turns with it.
var steer: float = 0.6

var _dir: Vector3 = Vector3(1, 0, 0)
var _head: Vector3 = Vector3.ZERO
var _flowing: bool = true
var _travelled: float = 0.0
var _since_segment: float = 999.0   # first segment drops immediately
var _life: float = 0.0
var _check_timer: float = 0.0
var _since_check: float = 0.0
var _visual_timer: float = 0.0
## Segment entries: {pos: Vector3, age: float, cooled: bool, dir: Vector3,
## slope: float} — dir spans the body across the flow for the contact test,
## slope lifts the mesh clear of the rock.
var _segments: Array[Dictionary] = []
var _ribbon: MeshInstance3D = null
## Path avoidance (2026-12-07): NavGrid and the molten cells registered on it.
var _hazard_nav: NavGrid = null
var _hazard_cells: PackedInt32Array = PackedInt32Array()


func setup(at: Vector3, dir: Vector3, p_unit_manager: UnitManager,
		p_terrain_data: TerrainData, p_range: float = 7.0,
		p_lifetime: float = Balance.LAVA_LIFETIME,
		p_molten: float = Balance.LAVA_MOLTEN_TIME,
		p_scorch: bool = true, p_building_manager: BuildingManager = null) -> void:
	position = at
	_head = at
	unit_manager = p_unit_manager
	terrain_data = p_terrain_data
	building_manager = p_building_manager
	_hazard_nav = LavaCommon.nav_of(p_unit_manager)
	flow_range = p_range
	lifetime = p_lifetime
	molten_time = p_molten
	scorch = p_scorch
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() > 0.000001:
		_dir = flat.normalized()


func tick(delta: float) -> void:
	if done:
		return
	_life += delta
	if _life >= lifetime:
		done = true
		_release_hazard()
		return
	if _life < start_delay:
		# Waiting for the ground to open up: the head only rides the terrain.
		if terrain_data != null:
			_head.y = terrain_data.get_height(_head.x, _head.z)
	elif _flowing:
		_advance(delta)
	for seg in _segments:
		seg.age += delta
		if not seg.cooled and seg.age >= molten_time:
			seg.cooled = true
	_since_check += delta
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = CHECK_INTERVAL
		var step: float = _since_check
		_since_check = 0.0
		_ignite_touching_units(step)
		_update_hazard()
		_scorch_ground()
	_visual_timer -= delta
	if _visual_timer <= 0.0:
		_visual_timer = VISUAL_INTERVAL
		_rebuild_ribbon()


## Head movement: steered toward the local downhill direction and paced by the
## flow law (fast on a steep scarp, a crawl on the flat). It stops once the
## range is exhausted or the ground levels out — the lava pools there.
func _advance(delta: float) -> void:
	var grad: Vector3 = Vector3.ZERO
	if terrain_data != null:
		grad = LavaCommon.downhill(terrain_data, _head.x, _head.z)
	var slope: float = grad.length()
	if slope >= MIN_SLOPE and steer > 0.0:
		var want: Vector3 = _dir.lerp(grad / slope, steer).normalized()
		# Rate-limited turn (see MAX_TURN_RATE): keeps the body from knotting up.
		var turn: float = clampf(_dir.signed_angle_to(want, Vector3.UP),
			-MAX_TURN_RATE * delta, MAX_TURN_RATE * delta)
		_dir = _dir.rotated(Vector3.UP, turn)
	var speed: float = LavaCommon.flow_speed(grad.dot(_dir))
	var step: float = speed * delta
	_head += _dir * step
	if terrain_data != null:
		_head.y = terrain_data.get_height(_head.x, _head.z)
	_travelled += step
	_since_segment += step
	if _since_segment >= SEGMENT_SPACING:
		_since_segment = 0.0
		_segments.append({"pos": _head, "age": 0.0, "cooled": false,
			"dir": _dir, "slope": slope})
		if _segments.size() > MAX_SEGMENTS:
			_segments.remove_at(0)
	if _travelled >= flow_range:
		_flowing = false
	elif _travelled > 1.0 and slope < MIN_SLOPE:
		_flowing = false


## ONE spatial query over a hull circle around every molten segment, then a
## per-unit test against the segments (phase 10c: the old code ran one query
## PER segment — up to ~16 of them, three flows per earthquake).
func _ignite_touching_units(step: float) -> void:
	if unit_manager == null:
		return
	var molten: Array[Dictionary] = []
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for seg in _segments:
		if seg.cooled:
			continue
		molten.append(seg)
		var p: Vector3 = seg.pos
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	if molten.is_empty():
		return
	var mid: Vector2 = (lo + hi) * 0.5
	var hull_center: Vector3 = Vector3(mid.x, _head.y, mid.y)
	var reach: float = _contact_half_width()
	var hull_radius: float = lo.distance_to(hi) * 0.5 + reach
	for u in unit_manager.get_units_touching(hull_center, hull_radius, true):
		if u.state == Unit.State.DEAD or u.is_airborne():
			continue   # airborne units (thrown, airship deck) pass over the lava
		var touch: Vector3 = _covering_molten(molten, u.position)
		if touch.y == INF and u.body_extent() > 0.0:
			touch = _molten_under_body(molten, u)
		if touch.y == INF:
			continue
		# This flow is the fire source: a fire ram takes ONE life from the
		# flow no matter how long it stands in it (per-source throttle).
		u.lava_contact(touch, self)
	# Animals the molten segments cover burn alike (plans/10p stage 2); fliers pass over.
	for a in AnimalHarm.near(hull_center, hull_radius):
		if a.state == Animal.State.FLY:
			continue
		var touch_a: Vector3 = _covering_molten(molten, a.position)
		if touch_a.y != INF:
			AnimalHarm.ignite(a, touch_a)
	# Lava also sets trees and wood piles alight (phase 7d). Both take a radius
	# query, so they run once over the hull circle instead of per segment.
	if unit_manager.tree_manager != null:
		unit_manager.tree_manager.ignite_in_radius(hull_center, hull_radius)
	if unit_manager.wood_pile_manager != null:
		unit_manager.wood_pile_manager.ignite_in_radius(hull_center, hull_radius)
	_touch_buildings(molten, hull_center, hull_radius, step)


## Path avoidance: the cells of every molten segment's contact box (the
## area _covering_molten burns) grown by Balance.LAVA_PATH_MARGIN.
func _update_hazard() -> void:
	if _hazard_nav == null:
		return
	_hazard_cells = LavaCommon.sync_hazard(_hazard_nav, _hazard_cells,
		_molten_cells(_hazard_nav.terrain, Balance.LAVA_PATH_MARGIN))


## Cells (index z * size + x) whose centre lies in a molten segment's contact box
## grown by `margin` — the area _covering_molten burns.
func _molten_cells(td: TerrainData, margin: float) -> PackedInt32Array:
	var along_max: float = CONTACT_RADIUS + margin
	var across_max: float = _contact_half_width() + margin
	var reach: float = Vector2(along_max, across_max).length()
	var cs: float = TerrainData.CELL_SIZE
	var size: int = td.size
	var seen: Dictionary[int, bool] = {}
	for seg in _segments:
		if seg.cooled:
			continue
		var p: Vector3 = seg.pos
		var d: Vector3 = seg.dir
		var x0: int = clampi(floori((p.x - reach) / cs), 0, size - 1)
		var x1: int = clampi(floori((p.x + reach) / cs), 0, size - 1)
		var z0: int = clampi(floori((p.z - reach) / cs), 0, size - 1)
		var z1: int = clampi(floori((p.z + reach) / cs), 0, size - 1)
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var idx: int = z * size + x
				if seen.has(idx):
					continue
				var dx: float = (float(x) + 0.5) * cs - p.x
				var dz: float = (float(z) + 0.5) * cs - p.z
				if absf(dx * d.x + dz * d.z) > along_max:
					continue
				if absf(dx * -d.z + dz * d.x) > across_max:
					continue
				seen[idx] = true
	return PackedInt32Array(seen.keys())


## Scorched ground (user spec 2026-12-10): the cells under the molten segments are
## burnt, whichever lava this is — the earthquake's fault lava leaves no black
## crust of its own (`scorch` off), but the ground it ran over is burnt all the same.
func _scorch_ground() -> void:
	if terrain_data == null:
		return
	for idx in _molten_cells(terrain_data, 0.0):
		terrain_data.scorch_index(idx)


func _release_hazard() -> void:
	_hazard_cells = LavaCommon.sync_hazard(_hazard_nav, _hazard_cells, PackedInt32Array())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_release_hazard()   # freed before it ran out (match teardown, tests)


## Reach ACROSS the flow. A rivulet keeps the old circular 0.9 m; a carpet
## covers its full width, which is the whole point of it.
func _contact_half_width() -> float:
	return maxf(half_width, CONTACT_RADIUS)


## Position of the molten segment covering `at`, or a y=INF sentinel when none
## does (the hull circle is wider than the body). Each segment covers a box:
## CONTACT_RADIUS along the flow, the body's half width across it — for the
## default rivulet that is the old circle to within a corner.
func _covering_molten(molten: Array[Dictionary], at: Vector3) -> Vector3:
	var across_max: float = _contact_half_width()
	for seg in molten:
		var p: Vector3 = seg.pos
		var dx: float = at.x - p.x
		var dz: float = at.z - p.z
		var d: Vector3 = seg.dir
		if absf(dx * d.x + dz * d.z) > CONTACT_RADIUS:
			continue
		if absf(dx * -d.z + dz * d.x) > across_max:
			continue
		return p
	return Vector3(0.0, INF, 0.0)


## The same for a body larger than a point (golem, vehicle; user spec 2026-12-22): the first molten
## segment whose contact box reaches under it — the box's point nearest to the body's middle.
func _molten_under_body(molten: Array[Dictionary], u: Unit) -> Vector3:
	var across_max: float = _contact_half_width()
	for seg in molten:
		var p: Vector3 = seg.pos
		var d: Vector3 = seg.dir
		var side: Vector3 = Vector3(-d.z, 0.0, d.x)
		var rel: Vector3 = Vector3(u.position.x - p.x, 0.0, u.position.z - p.z)
		if u.body_covers(p + d * clampf(rel.dot(d), -CONTACT_RADIUS, CONTACT_RADIUS)
				+ side * clampf(rel.dot(side), -across_max, across_max)):
			return p
	return Vector3(0.0, INF, 0.0)


## Buildings touched by any molten segment rack up lava contact time — once per
## check tick, no matter how many overlapping segments touch them. The hull
## circle pre-filters the building list before the per-segment test.
func _touch_buildings(molten: Array[Dictionary], hull_center: Vector3,
		hull_radius: float, step: float) -> void:
	if building_manager == null or not damage_buildings:
		return
	var hull_flat: Vector2 = Vector2(hull_center.x, hull_center.z)
	for b in building_manager.buildings:
		if not is_instance_valid(b) or b.health <= 0:
			continue
		if b.footprint_distance_to(hull_flat) > hull_radius:
			continue
		for seg in molten:
			if b.footprint_distance_to(Vector2(seg.pos.x, seg.pos.z)) <= _contact_half_width():
				b.add_lava_contact(step)
				break


# --- Ribbon visual (in-game only) ----------------------------------------------------

## One triangle strip along the path: width pulses viscously per point, the
## colour fades from a glowing head over dark red to black (scorch) or to
## transparent (fault lava) as the segments age. Cheap: <= MAX_SEGMENTS + 1
## points, rebuilt at VISUAL_INTERVAL.
func _rebuild_ribbon() -> void:
	if _ribbon == null:
		return
	var im: ImmediateMesh = _ribbon.mesh
	im.clear_surfaces()
	var points: Array[Dictionary] = _segments.duplicate()
	if _flowing:
		points.append({"pos": _head, "age": -0.3, "cooled": false,
			"dir": _dir, "slope": 0.0})
	var n: int = points.size()
	if n < 2:
		return
	# Per-point frame first: centre, the across-vector, the pulsing half width
	# and the colour. The lanes below reuse them.
	var centres: PackedVector3Array = PackedVector3Array()
	var across: PackedVector3Array = PackedVector3Array()
	var widths: PackedFloat32Array = PackedFloat32Array()
	var cols: Array[Color] = []
	var heats: PackedFloat32Array = PackedFloat32Array()
	for i in range(n):
		var p: Vector3 = points[i].pos
		var next: Vector3 = points[mini(i + 1, n - 1)].pos
		var prev: Vector3 = points[maxi(i - 1, 0)].pos
		var along: Vector3 = Vector3(next.x - prev.x, 0.0, next.z - prev.z)
		if along.length_squared() < 0.000001:
			along = _dir
		along = along.normalized()
		# Viscous pulse: the thick body swells and contracts slowly.
		var wobble: float = 0.85 + 0.15 * sin(_life * 1.8 + float(i) * 1.1)
		var w: float = half_width * wobble
		if i == n - 1 and _flowing:
			w *= head_bulge   # bulbous advancing head
		centres.append(p)
		across.append(Vector3(-along.z, 0.0, along.x))
		widths.append(w)
		cols.append(_point_color(points[i]))
		# Heat for the lava shader; both ENDS of the ribbon taper to nothing
		# (coverage 0), so the tip and the tail fray instead of ending square.
		heats.append(LavaCommon.heat_for(maxf(float(points[i].age), 0.0), molten_time,
			bool(points[i].cooled)))
	# Lanes ACROSS the body. A rivulet needs only its two edges, but a broad
	# carpet spanning a whole scarp would cut straight through every bump in
	# between — so it gets an intermediate lane per metre of width.
	# At least TWO lanes: the shader frays the edge from the per-vertex coverage,
	# which needs a centre line that is fully covered.
	var lanes: int = maxi(2, int(ceil(half_width * 2.0 / LANE_WIDTH)))
	if lanes % 2 == 1:
		lanes += 1
	# Coverage across the body: 1 in the middle, 0 at the edge, over EDGE_WIDTH.
	var edge_scale: float = maxf(half_width / EDGE_WIDTH, 1.0)
	for lane in range(lanes):
		var t0: float = -1.0 + 2.0 * float(lane) / float(lanes)
		var t1: float = -1.0 + 2.0 * float(lane + 1) / float(lanes)
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(n):
			var slope: float = float(points[i].slope)
			var end: float = 0.0 if (i == 0 or i == n - 1) else 1.0
			im.surface_set_color(cols[i])
			im.surface_set_uv(Vector2(heats[i],
				clampf((1.0 - absf(t0)) * edge_scale, 0.0, 1.0) * end))
			im.surface_add_vertex(_body_point(centres[i], across[i],
				widths[i] * t0, slope))
			im.surface_set_color(cols[i])
			im.surface_set_uv(Vector2(heats[i],
				clampf((1.0 - absf(t1)) * edge_scale, 0.0, 1.0) * end))
			im.surface_add_vertex(_body_point(centres[i], across[i],
				widths[i] * t1, slope))
		im.surface_end()


## One ribbon vertex, `off` metres across the flow and lifted clear of the
## rock it covers (slope-scaled — same reason as LavaSurge._sheet_point: the
## mesh is a chord through a curved surface).
func _body_point(centre: Vector3, across: Vector3, off: float,
		slope: float) -> Vector3:
	var wx: float = centre.x + across.x * off
	var wz: float = centre.z + across.z * off
	var y: float = centre.y
	if terrain_data != null:
		y = terrain_data.get_height(wx, wz)
	y += minf(SURFACE_LIFT + SURFACE_LIFT_PER_SLOPE * slope, SURFACE_LIFT_MAX)
	return Vector3(wx, y - _sink_offset(), wz) - position


## Downward offset at the end of life: the stream sinks into the ground.
func _sink_offset() -> float:
	var t: float = clampf((_life - (lifetime - SINK_TIME)) / SINK_TIME, 0.0, 1.0)
	return t * SINK_DEPTH


func _point_color(seg: Dictionary) -> Color:
	return LavaCommon.color_for(maxf(float(seg.age), 0.0), molten_time,
		bool(seg.cooled), scorch)


func _ready() -> void:
	SpellAudio.play_named(self, &"lava_start", global_position, 250)
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = ImmediateMesh.new()
	_ribbon.material_override = LavaCommon.make_material()
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon)
