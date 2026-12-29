class_name FlameBurst extends RefCounted

## The flame jet of the fire ram, shared with the dragon maid's breath (user spec 2026-12-21: her breath
## IS the burst of a fire ram with four normal crew). One area check: everything in the
## FIRERAM_FIRE_RANGE-long cone in front of `origin` (FIRERAM_FLAME_WIDTH at the nozzle, fanning out to
## FIRERAM_FLAME_END_WIDTH) is hit — units once per burst with FIRERAM_BURST_DAMAGE flat plus the burn,
## buildings with lava contact, trees and wood piles catch fire. The source runs it every CHECK_INTERVAL
## while its burst lasts (FireRam._apply_flames, Shaman._tick_breath).

const RANGE: float = Balance.FIRERAM_FIRE_RANGE
const WIDTH: float = Balance.FIRERAM_FLAME_WIDTH
const END_WIDTH: float = Balance.FIRERAM_FLAME_END_WIDTH
const BURST_DAMAGE: int = Balance.FIRERAM_BURST_DAMAGE
const CONTACT_FACTOR: float = Balance.FIRERAM_FLAME_CONTACT_FACTOR
## Area re-check cadence during a burst (LavaSurge rhythm).
const CHECK_INTERVAL: float = 0.2


## Flame half-width at `along` metres in front of the nozzle: fans out linearly from WIDTH to END_WIDTH.
static func half_width(along: float) -> float:
	return lerpf(WIDTH * 0.5, END_WIDTH * 0.5, clampf(along / RANGE, 0.0, 1.0))


## One area check of `source`'s running burst from `origin` along the flat `forward`.
## `struck`: instance ids the burst already dealt its flat damage to (the caller clears it per burst).
## `flamed`: scratch set for the buildings of this check. `spare_own`: the source's own units and
## buildings are left alone entirely (the dragon maid); otherwise own units take
## FIRERAM_FRIENDLY_BURST_DAMAGE and the burn (the fire ram: flames know no friends).
static func apply(source: Unit, origin: Vector3, forward: Vector3, struck: Dictionary, flamed: Dictionary,
		spare_own: bool, tree_manager, wood_pile_manager) -> void:
	var right: Vector3 = Vector3(-forward.z, 0.0, forward.x)
	var own: int = source.tribe_id
	# Units: broad-phase radius around the cone centre, narrow-phase in the heading frame.
	if source.path_service != null:
		var centre: Vector3 = origin + forward * (RANGE * 0.5)
		var broad: float = RANGE * 0.5 + END_WIDTH * 0.5 + 0.5
		var near: Array[Unit] = source.path_service.get_units_in_radius(centre, broad)
		for i in source.path_service.big_enemy_indices(centre, broad, own):
			var big: Unit = source.path_service.units[i]
			if not near.has(big):
				near.append(big)
		for u in near:
			# A sheltered unit can still be hit later in this burst after ejection.
			if u == source or u.state == Unit.State.DEAD or u.is_tower_crew():
				continue
			if u.state == Unit.State.THROWN or u.rides_airborne():
				continue   # airborne units pass over the flames
			if spare_own and u.tribe_id == own:
				continue
			var rel: Vector3 = u.position - origin
			var along: float = rel.x * forward.x + rel.z * forward.z
			var side: float = rel.x * right.x + rel.z * right.z
			# An enemy golem burns as soon as the cone touches her target circle (user spec 2026-12-25);
			# everyone else, own golems too, counts by the middle.
			var rim: float = u.target_radius() if u.tribe_id != own else 0.0
			var past: float = along - clampf(along, 0.0, RANGE)
			var beside: float = maxf(absf(side) - half_width(along), 0.0)
			if past * past + beside * beside > rim * rim:
				continue
			# The burst's flat damage, once per unit and burst (2026-11-21); own units take none of it,
			# only the burn (user spec 2026-12-12).
			var id: int = u.get_instance_id()
			if not struck.has(id):
				struck[id] = true
				var flat: int = Balance.FIRERAM_FRIENDLY_BURST_DAMAGE if u.tribe_id == own else BURST_DAMAGE
				if flat > 0:
					u.take_damage(flat, source)
					if u.state == Unit.State.DEAD:
						continue
			u.scorch(origin, source)
		# Animals in the cone (plans/10p stage 2): the flat damage once per burst, then the burn.
		for a in AnimalHarm.near(centre, broad):
			if a.state == Animal.State.FLY:
				continue   # airborne animals pass over the flames
			var rel_a: Vector3 = a.position - origin
			var along_a: float = rel_a.x * forward.x + rel_a.z * forward.z
			var side_a: float = rel_a.x * right.x + rel_a.z * right.z
			if along_a < 0.0 or along_a > RANGE or absf(side_a) > half_width(along_a):
				continue
			var id_a: int = a.get_instance_id()
			if not struck.has(id_a):
				struck[id_a] = true
				if AnimalHarm.hurt(a, BURST_DAMAGE, source, origin):
					continue
			AnimalHarm.ignite(a, origin, source, false)
	# Buildings: sample the cone's centreline; one lava-contact credit per building per check
	# (CONTACT_FACTOR beats the grace window).
	flamed.clear()
	if source.building_manager != null:
		for i in range(int(RANGE)):
			var d: float = 0.5 + float(i)
			var sample: Vector3 = origin + forward * d
			var flat_pos: Vector2 = Vector2(sample.x, sample.z)
			var hw: float = half_width(d)
			for b in source.building_manager.buildings:
				if not is_instance_valid(b) or b.health <= 0 or flamed.has(b):
					continue
				if spare_own and b.tribe != null and b.tribe.id == own:
					continue
				if b.footprint_distance_to(flat_pos) <= hw:
					flamed[b] = true
					b.add_lava_contact(CHECK_INTERVAL * CONTACT_FACTOR)
	# Trees and wood piles along the centreline (samples overlap enough).
	for i in [0, 2, 4]:
		var d: float = 0.5 + float(i)
		var sample: Vector3 = origin + forward * d
		var radius: float = half_width(d) + 0.2
		if tree_manager != null:
			tree_manager.ignite_in_radius(sample, radius)
		if wood_pile_manager != null:
			wood_pile_manager.ignite_in_radius(sample, radius)
