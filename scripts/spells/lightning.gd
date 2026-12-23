class_name LightningSpell extends Spell

## "Blitz": strikes the target point. An enemy BUILDING there takes +2
## destruction stages; otherwise the nearest enemy unit around the point takes
## 4x a brave's life (240) and its adjacent units are hurled away and lifted
## off the ground (phase 10c — noticeably harder than the fireball; they land
## rolling by themselves). No target at all -> the cast fails and the charge
## is kept.

const UNIT_DAMAGE: int = Balance.LIGHTNING_UNIT_DAMAGE
const TARGET_RADIUS: float = 3.0    # victim search radius around the click
## Phase 10c: the strike's shockwave HURLS the bystanders (stronger than the
## fireball's) instead of merely bowling them over.
const PUSH_RADIUS: float = Balance.LIGHTNING_PUSH_RADIUS
const PUSH_SPEED: float = Balance.LIGHTNING_PUSH_SPEED
const LIFT_SPEED: float = Balance.LIGHTNING_LIFT_SPEED
const BUILDING_STAGES: int = Balance.LIGHTNING_BUILDING_STAGES
## The white beam is visible this long.
const BEAM_TIME: float = 0.35
## strike() by nobody: a bolt of the storm knows no friends.
const NO_TRIBE: int = -99

## The storm's bolts stand in the sky for everyone, the fog of war does not hide them.
var _seen_by_all: bool = false


func _init() -> void:
	id = &"lightning"
	display_name_de = "Blitz"
	charge_cost = Balance.SPELL_LIGHTNING_CHARGE_COST
	max_charges = Balance.SPELL_LIGHTNING_MAX_CHARGES
	cast_range = Balance.SPELL_LIGHTNING_CAST_RANGE
	reaches_body = true


func execute(tribe: Tribe, target: Vector3, ctx: SpellContext) -> bool:
	if ctx == null or tribe == null:
		return false
	return strike(tribe.id, tribe.shaman if is_instance_valid(tribe.shaman) else null, target, ctx)


## A bolt of the storm at `target` (Weather, user spec 2026-12-23): the same strike as the
## spell, but it hits every tribe alike and comes down even where it finds nothing.
func strike_from_storm(target: Vector3, ctx: SpellContext) -> void:
	_seen_by_all = true
	if not strike(NO_TRIBE, null, target, ctx):
		_spawn_beam(target, ctx)
	_seen_by_all = false


## The strike itself. `tribe_id` is spared; `caster` (may be null) gets the credit. False when
## there was nothing to hit.
func strike(tribe_id: int, caster, target: Vector3, ctx: SpellContext) -> bool:
	# Lightning also sets trees and wood piles at the strike point alight
	# (phase 7d) — independent of hitting a unit or building.
	var burned: int = 0
	if ctx.tree_manager != null:
		burned += ctx.tree_manager.ignite_in_radius(target, TARGET_RADIUS)
	if ctx.wood_pile_manager != null:
		burned += ctx.wood_pile_manager.ignite_in_radius(target, TARGET_RADIUS)
	var building: Building = _building_at(tribe_id, target, ctx)
	if building != null:
		building.apply_destruction_stages(BUILDING_STAGES)
		_spawn_beam(building.center_world(), ctx)
		return true
	# Enemy AIRSHIP over the strike point: the bolt kills it instantly (user
	# spec) — it takes priority over a ground victim under its shadow. The
	# radius query is flat, so the shadow position matches.
	var ship: Airship = _airship_at(tribe_id, target, ctx)
	if ship != null:
		_spawn_beam(ship.position, ctx)
		ship.explode()
		return true
	# Enemy ground DEVICE (catapult / fire ram) at the point: direct damage is a
	# no-op on a vehicle, so the bolt sets it alight (it burns out and sinks).
	var vehicle: CrewedVehicle = _vehicle_at(tribe_id, target, ctx)
	if vehicle != null:
		_spawn_beam(vehicle.position, ctx)
		vehicle.ignite(vehicle.position)
		return true
	var victim: Unit = _nearest_enemy(tribe_id, target, ctx)
	if victim == null:
		# No unit: an animal at the strike point takes the bolt (plans/10p stage 2).
		var beast: Animal = _nearest_animal(target)
		if beast != null:
			_spawn_beam(beast.position, ctx)
			_push_animals(beast.position, beast)
			AnimalHarm.hurt(beast, UNIT_DAMAGE, caster, beast.position)
			return true
		# No unit/building, but the bolt still torched flammables -> a hit.
		if burned > 0:
			_spawn_beam(target, ctx)
			return true
		return false
	_spawn_beam(victim.position, ctx)
	_push_animals(victim.position, null)
	# Adjacent units first (the victim's position may deregister on death).
	if ctx.unit_manager != null:
		for u in ctx.unit_manager.get_units_in_radius(victim.position, PUSH_RADIUS):
			if u == victim or u.state == Unit.State.DEAD or u.tribe_id == tribe_id:
				continue
			var away: Vector3 = Vector3(u.position.x - victim.position.x, 0.0,
				u.position.z - victim.position.z)
			# apply_lift normalises and falls back on a random direction for
			# the units standing exactly on the strike point; the tumble comes
			# for free when they land (_land_from_throw).
			u.apply_lift(away, PUSH_SPEED, LIFT_SPEED)
	victim.take_damage(victim.lightning_damage(UNIT_DAMAGE), caster)
	return true


## The living animal nearest to `target` within TARGET_RADIUS, or null.
func _nearest_animal(target: Vector3) -> Animal:
	var best: Animal = null
	var best_d: float = INF
	for a in AnimalHarm.near(target, TARGET_RADIUS):
		var d: float = Vector2(a.position.x - target.x, a.position.z - target.z).length()
		if d < best_d:
			best_d = d
			best = a
	return best


## Animals beside the strike are pushed and lifted like the units there (except `struck`).
func _push_animals(at: Vector3, struck: Animal) -> void:
	for a in AnimalHarm.near(at, PUSH_RADIUS):
		if a != struck:
			AnimalHarm.lift(a, Vector3(a.position.x - at.x, 0.0, a.position.z - at.z), PUSH_SPEED, LIFT_SPEED)


## Enemy building whose footprint (slightly grown — the terrain click lands
## next to the walls) contains the target point.
func _building_at(tribe_id: int, target: Vector3, ctx: SpellContext) -> Building:
	if ctx.building_manager == null:
		return null
	var cell: Vector2i = Vector2i(
		int(floor(target.x / TerrainData.CELL_SIZE)),
		int(floor(target.z / TerrainData.CELL_SIZE)))
	for b in ctx.building_manager.buildings:
		if not is_instance_valid(b) or b.tribe_id == tribe_id or b.health <= 0:
			continue
		if b.footprint_rect().grow(1).has_point(cell):
			return b
	return null


## Nearest enemy airship whose shadow lies within the strike radius.
func _airship_at(tribe_id: int, target: Vector3, ctx: SpellContext) -> Airship:
	if ctx.unit_manager == null:
		return null
	var best: Airship = null
	var best_d: float = TARGET_RADIUS
	for u in ctx.unit_manager.get_units_in_radius(target, TARGET_RADIUS):
		if not (u is Airship) or u.state == Unit.State.DEAD or u.tribe_id == tribe_id:
			continue
		var d: float = Vector2(u.position.x - target.x, u.position.z - target.z).length()
		if d <= best_d:
			best_d = d
			best = u
	return best


## Nearest enemy ground device (crewed vehicle that is NOT an airship — those
## are handled by _airship_at) whose position lies within the strike radius.
func _vehicle_at(tribe_id: int, target: Vector3, ctx: SpellContext) -> CrewedVehicle:
	if ctx.unit_manager == null:
		return null
	var best: CrewedVehicle = null
	var best_d: float = TARGET_RADIUS
	for u in ctx.unit_manager.get_units_in_radius(target, TARGET_RADIUS):
		if not (u is CrewedVehicle) or u is Airship or u.state == Unit.State.DEAD \
				or u.tribe_id == tribe_id:
			continue
		var d: float = Vector2(u.position.x - target.x, u.position.z - target.z).length()
		if d <= best_d:
			best_d = d
			best = u
	return best


## Measured to the rim of a big body's hit circle (a golem, 2026-11-23): a click on his body
## hits him even far from his middle. Ties (inside his circle) go to the nearer middle.
func _nearest_enemy(tribe_id: int, target: Vector3, ctx: SpellContext) -> Unit:
	if ctx.unit_manager == null:
		return null
	var best: Unit = null
	var best_d: float = INF
	var best_c: float = INF
	for u in ctx.unit_manager.get_units_touching(target, TARGET_RADIUS):
		if u.state == Unit.State.DEAD or u.tribe_id == tribe_id:
			continue
		var c: float = Vector2(u.position.x - target.x, u.position.z - target.z).length()
		var d: float = UnitManager.body_dist(target, u)
		if d > TARGET_RADIUS:
			continue
		if d < best_d or (d == best_d and c < best_c):
			best_d = d
			best_c = c
			best = u
	return best


## Short-lived white beam column (visual only; created in _ready, so headless
## tests never build meshes).
func _spawn_beam(at: Vector3, ctx: SpellContext) -> void:
	if ctx.unit_manager == null:
		return
	var beam: LightningBeam = LightningBeam.new()
	beam.position = at
	beam.lifetime = BEAM_TIME
	ctx.unit_manager.register_projectile(beam)
	if _seen_by_all:
		beam.remove_from_group(FogOfWar.FX_GROUP)


class LightningBeam extends Node3D:
	var done: bool = false
	var lifetime: float = 0.35

	func tick(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0:
			done = true

	## Jagged bolt: a polyline from high above down to the strike point with
	## lateral jitter per joint; every segment is a thin bright cylinder.
	## The thunderclap rides along here, so every outcome of the spell (building,
	## airship, vehicle, unit, burnable) is covered — they all spawn a beam.
	func _ready() -> void:
		SpellAudio.play_effect(self, &"lightning", global_position)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 1.0, 0.9)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var steps: int = 7
		var points: Array[Vector3] = []
		for i in range(steps + 1):
			var t: float = float(i) / float(steps)
			var y: float = lerpf(26.0, 0.0, t)
			# The strike point itself stays exact; every joint above zigzags.
			var jitter: float = 0.0 if i == steps else 1.2
			points.append(Vector3(
				randf_range(-jitter, jitter), y, randf_range(-jitter, jitter)))
		for i in range(points.size() - 1):
			_add_segment(points[i], points[i + 1], mat)

	func _add_segment(a: Vector3, b: Vector3, mat: StandardMaterial3D) -> void:
		var seg: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.09
		cyl.height = a.distance_to(b)
		seg.mesh = cyl
		seg.material_override = mat
		add_child(seg)
		seg.position = (a + b) * 0.5
		# Align the cylinder's Y axis with the segment direction.
		var dir: Vector3 = (b - a).normalized()
		var axis: Vector3 = Vector3.UP.cross(dir)
		if axis.length_squared() > 0.000001:
			seg.rotate(axis.normalized(), Vector3.UP.angle_to(dir))
