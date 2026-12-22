class_name LavaCommon extends RefCounted

## The shared MODEL behind both lava shapes (phase 10c): a red, viscous mass
## that creeps downhill and pools where the ground levels out. LavaSurge (a
## radial sheet at the crater) and LavaFlow (a ribbon down a slope) stay
## separate classes — three production sites and a pile of test assertions
## hang off them — but they share the colour ramp, the gradient probe, the
## flow law and the ignition query from here: "one model, two shapes".
##
## Pure statics only, no state, never instantiated. The COLOURS live here
## rather than in Balance on purpose: they are presentation, and Balance is
## the gameplay-tuning file (project convention).

## Glowing front of a freshly poured tongue.
const COLOR_HOT: Color = Color(1.0, 0.22, 0.04)
## Viscous dark red — the body of the mass after it has been lying a moment.
const COLOR_MID: Color = Color(0.62, 0.06, 0.02)
## Cooled crust; stays behind as a scorch mark where the source scorches.
const COLOR_SCORCH: Color = Color(0.07, 0.05, 0.04)


## Colour of a patch of lava that was poured `age` seconds ago. `cooled`
## patches turn to scorch (or fade out where the source leaves no scorch —
## the earthquake's fault lava).
static func color_for(age: float, molten_time: float, cooled: bool,
		scorch: bool) -> Color:
	if cooled:
		if scorch:
			return COLOR_SCORCH
		# No scorch: the crust fades away over one more molten window.
		return Color(COLOR_MID.r, COLOR_MID.g, COLOR_MID.b,
			clampf(1.0 - (age - molten_time) / maxf(molten_time, 0.01), 0.0, 1.0))
	var t: float = clampf(age / maxf(molten_time, 0.01), 0.0, 1.0)
	return COLOR_HOT.lerp(COLOR_MID, t)


## Heat of a patch for the lava shader (UV.x): 1 = just poured, 0 = cooled.
static func heat_for(age: float, molten_time: float, cooled: bool) -> float:
	if cooled:
		return 0.0
	return 1.0 - clampf(age / maxf(molten_time, 0.01), 0.0, 1.0)


## The surface material every lava body uses (shaders/lava.gdshader): the age
## ramp above stays the base colour, the shader adds the churning melt, crust
## plates, glowing veins and the ragged edge. One instance per body.
static func make_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/lava.gdshader")
	return mat


## Downhill direction at a world XZ, with the LENGTH of the local gradient
## (rise per metre) — callers need both, and a second probe just to measure
## the slope would double the height samples.
static func downhill(td: TerrainData, x: float, z: float) -> Vector3:
	if td == null:
		return Vector3.ZERO
	var e: float = 0.5
	var gx: float = td.get_height(x + e, z) - td.get_height(x - e, z)
	var gz: float = td.get_height(x, z + e) - td.get_height(x, z - e)
	return Vector3(-gx, 0.0, -gz) / (2.0 * e)


## The flow law: viscous base speed, faster the steeper it runs, ZERO uphill
## — the mass simply piles up there. `slope` is the descent along the flow
## direction (positive = downhill), i.e. downhill(...).dot(direction).
static func flow_speed(slope: float) -> float:
	return Balance.LAVA_FLOW_SPEED \
		* clampf(1.0 + Balance.LAVA_SLOPE_BIAS * slope, 0.0, 3.0)


## Does molten lava of `radius` around `at` touch `u`? Man-sized units count by the point they
## stand on, golems and vehicles by their body (Unit.body_covers, user spec 2026-12-22): the
## lava's point nearest to the body's middle lies under it.
static func disc_touches(u: Unit, at: Vector3, radius: float) -> bool:
	var to: Vector3 = Vector3(u.position.x - at.x, 0.0, u.position.z - at.z)
	if to.x * to.x + to.z * to.z <= radius * radius:
		return true
	return u.body_covers(at + to.limit_length(radius))


## Ignites everything flammable inside one radius around `at`: units (lava
## knows no friends; airborne ones pass over it), trees and wood piles.
## `source` throttles repeat ignition per lava instance (Unit.ignite).
static func ignite_all(um: UnitManager, at: Vector3, radius: float,
		source: Node3D) -> void:
	if um == null:
		return
	for u in um.get_units_touching(at, radius, true):
		if u.state == Unit.State.DEAD or u.is_airborne() or not disc_touches(u, at, radius):
			continue   # airborne units (thrown, airship deck) pass over the lava
		u.lava_contact(at, source)
	AnimalHarm.ignite_in_radius(at, radius)   # animals on the ground too (plans/10p stage 2)
	if um.tree_manager != null:
		um.tree_manager.ignite_in_radius(at, radius)
	if um.wood_pile_manager != null:
		um.wood_pile_manager.ignite_in_radius(at, radius)


# --- Path avoidance (user spec 2026-12-07) -------------------------------------

## The NavGrid lava bodies mark their hazard cells on (null in bare tests).
static func nav_of(um: UnitManager) -> NavGrid:
	if um == null:
		return null
	return um.nav_grid


## Grid cells (clamped to the map) whose centres may lie within `reach` of the
## world XZ point — the bounding box the hazard rasterisers scan.
static func cell_box(nav: NavGrid, cx: float, cz: float, reach: float) -> Rect2i:
	var cs: float = TerrainData.CELL_SIZE
	var n: int = nav.terrain.size
	var x0: int = clampi(floori((cx - reach) / cs), 0, n - 1)
	var z0: int = clampi(floori((cz - reach) / cs), 0, n - 1)
	var x1: int = clampi(floori((cx + reach) / cs), 0, n - 1)
	var z1: int = clampi(floori((cz + reach) / cs), 0, n - 1)
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)


## Cells (index z * size + x) whose centre lies within `radius` of (cx, cz).
static func disc_cells(nav: NavGrid, cx: float, cz: float,
		radius: float) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if nav == null or radius <= 0.0:
		return out
	var cs: float = TerrainData.CELL_SIZE
	var box: Rect2i = cell_box(nav, cx, cz, radius)
	for z in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var dx: float = (float(x) + 0.5) * cs - cx
			var dz: float = (float(z) + 0.5) * cs - cz
			if dx * dx + dz * dz <= radius * radius:
				out.append(z * nav.terrain.size + x)
	return out


## Swaps a lava body's hazard registration on `nav` and returns the new one
## (the caller keeps it for the next swap / the final release).
static func sync_hazard(nav: NavGrid, registered: PackedInt32Array,
		cells: PackedInt32Array) -> PackedInt32Array:
	if nav == null or (registered.is_empty() and cells.is_empty()):
		return cells
	nav.replace_hazard_cells(registered, cells)
	return cells
