class_name BuildingManager extends Node

## Registry for all buildings (child of Main) and the low-level placement
## used by TribeCommands.place_building(). Drives the building ticks from
## _physics_process (tests call tick() manually) and recruits idle braves as
## workers for construction sites (only braves without any other task/order
## help; max Building.MAX_WORKERS per site).

const RECRUIT_RADIUS: float = 30.0
const RECRUIT_INTERVAL: float = 1.0

var terrain_data: TerrainData = null
var nav_grid: NavGrid = null
var unit_manager: UnitManager = null
var wood_pile_manager: WoodPileManager = null
## The world access of the spells (set by Main): the reincarnation circle levels its surroundings with it
## when the shaman appears (2026-12-06). Null in bare test worlds: then nothing is levelled.
var spell_context: SpellContext = null

var buildings: Array[Building] = []
## The watchtowers among `buildings` (phase 10m): the spell-ward query runs over
## these few instead of every building — the AI asks it per target candidate.
var watchtowers: Array[Watchtower] = []
var _recruit_timer: float = RECRUIT_INTERVAL


func setup(p_terrain_data: TerrainData, p_nav_grid: NavGrid,
		p_unit_manager: UnitManager, p_wood_pile_manager: WoodPileManager = null) -> void:
	terrain_data = p_terrain_data
	nav_grid = p_nav_grid
	unit_manager = p_unit_manager
	wood_pile_manager = p_wood_pile_manager


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	# Iterate a snapshot: a building demolished by raiders (phase 7g) destroys
	# itself mid-tick and erases from `buildings`, which would otherwise skip an
	# element.
	for building in buildings.duplicate():
		if is_instance_valid(building):
			building.tick(delta)
	_recruit_timer -= delta
	if _recruit_timer <= 0.0:
		_recruit_timer += RECRUIT_INTERVAL
		_recruit_workers()
		_recruit_golem_haulers()


## Instantiates and registers a building at a footprint top-left cell.
## Validation happens in TribeCommands — this only executes the placement.
## pre_built skips the flatten/wood phases (used for the start sites).
func place(scene: PackedScene, tribe: Tribe, cell: Vector2i,
		orientation: int = 0, pre_built: bool = false) -> Building:
	var building: Building = scene.instantiate() as Building
	if building == null:
		return null
	building.tribe_id = tribe.id
	building.terrain_data = terrain_data
	building.nav_grid = nav_grid
	building.unit_manager = unit_manager
	building.wood_pile_manager = wood_pile_manager
	if building is ReincarnationSite:
		(building as ReincarnationSite).building_manager = self
	building.cell = cell
	building.orientation = orientation
	# Non-square footprints (workshop 8x4) turn with the entrance side: the
	# mesh root is rotated by the orientation, so the blocked cells must
	# follow. A no-op for the square buildings.
	if orientation % 2 == 1:
		building.footprint = Vector2i(building.footprint.y, building.footprint.x)
	building.position = _placement_position(building)
	add_child(building)
	register(building, tribe)
	if nav_grid != null:
		nav_grid.fill_solid_region(building.footprint_rect(), true)
	building.rally_point = _default_rally_point(building)
	if pre_built:
		building.finish_construction()
	else:
		building.init_construction()
		if is_inside_tree():
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio != null:
				audio.play_sfx(&"build_place", building.position)
	return building


func register(building: Building, tribe: Tribe) -> void:
	if building in buildings:
		return
	buildings.append(building)
	if building is Watchtower:
		watchtowers.append(building as Watchtower)
	tribe.add_building(building)
	building.destroyed.connect(_on_building_destroyed)


func get_buildings_of_tribe(tribe_id: int) -> Array[Building]:
	var result: Array[Building] = []
	for building in buildings:
		if building.tribe_id == tribe_id:
			result.append(building)
	return result


func _on_building_destroyed(building: Building) -> void:
	buildings.erase(building)
	if building is Watchtower:
		watchtowers.erase(building)


## Spell ward (phase 10m, user spec 2026-12-07): the first MANNED watchtower of
## ANOTHER tribe whose ward covers `point`, or null when a shaman of
## `caster_tribe_id` may cast there. For area spells `point` is the centre.
func spell_ward_at(caster_tribe_id: int, point: Vector3) -> Watchtower:
	for t in watchtowers:
		if is_instance_valid(t) and t.tribe_id != caster_tribe_id and t.health > 0 \
				and t.spell_ward_covers(point):
			return t
	return null


## Every manned enemy watchtower that currently wards (for the targeting rings).
func spell_wards_against(caster_tribe_id: int) -> Array[Watchtower]:
	var result: Array[Watchtower] = []
	for t in watchtowers:
		if is_instance_valid(t) and t.tribe_id != caster_tribe_id and t.health > 0 \
				and t.wards_spells():
			result.append(t)
	return result


## Sends idle braves of the owning tribe to under-construction sites — and, since
## phase 10d, to buildings being demolished — nearby. Sites nobody can walk to
## (own island, phase 10d) are skipped entirely: workers used to march off to an
## unreachable plot and get stuck there.
func _recruit_workers() -> void:
	if unit_manager == null:
		return
	for building in buildings:
		if not building.under_construction and not building.demolishing:
			continue
		if building.wood_stalled and not building.demolishing:
			continue  # waiting for new wood (re-checked on an interval)
		if building.workers.size() >= Building.MAX_WORKERS:
			continue
		if building.approach_island() < 0:
			continue  # no walkable approach spot at all: nobody can work here
		for unit in unit_manager.get_units_in_radius(building.center_world(), RECRUIT_RADIUS):
			if building.workers.size() >= Building.MAX_WORKERS:
				break
			# Golem haulers count as free (2026-12-06): a site outranks that haul.
			if not (unit is Brave and unit.tribe_id == building.tribe_id
					and Brave.is_free_worker(unit)):
				continue
			if not building.worker_can_reach(unit.position):
				continue  # other island (water/cliff between them)
			if building.demolishing:
				(unit as Brave).order_demolish(building)
			else:
				(unit as Brave).order_build(building)


## Golem->depot hauling (user spec 2026-12-06): a wood depot with free room and an
## own Genesis golem whose pile lies within GENESIS_GOLEM_DEPOT_HAUL_RANGE gets idle
## braves (within RECRUIT_RADIUS of the depot) that carry his wood in — as many as
## the wood that still fits needs, at most GENESIS_GOLEM_DEPOT_HAULERS. Runs AFTER
## _recruit_workers, so construction sites got their idle braves first;
## GenesisGolem.can_haul_to holds it back while a site, upgrade or workshop near him
## wants wood.
func _recruit_golem_haulers() -> void:
	if unit_manager == null:
		return
	# Golems with wood per tribe, gathered once per pass: most tribes have none, and
	# the AI keeps many racks (hut/shop racks are wood depots too).
	var golems_of: Dictionary = {}
	for building in buildings:
		if not (building is WoodDepot) or not is_instance_valid(building):
			continue
		var depot: WoodDepot = building as WoodDepot
		var tribe: Tribe = building.tribe
		if tribe == null or not depot.is_usable() or depot.storage_left() <= 0:
			continue
		if not golems_of.has(tribe):
			golems_of[tribe] = _golems_with_wood(tribe)
		var golem: GenesisGolem = null
		for g in golems_of[tribe]:
			# The one with the most wood if several stand in reach.
			if g.can_haul_to(depot) and (golem == null or g.total_wood() > golem.total_wood()):
				golem = g
		if golem == null:
			continue
		var haulers: int = 0
		var loads: int = 0
		for u in tribe.units:
			if is_instance_valid(u) and u is Brave and (u as Brave).golem_haul_depot() == depot:
				haulers += 1
				loads += (u as Brave).carried_wood
		var want: int = mini(golem.total_wood(), depot.storage_left() - loads)
		var need: int = mini(Balance.GENESIS_GOLEM_DEPOT_HAULERS,
			ceili(float(want) / float(Brave.CARRY_CAPACITY))) - haulers
		for unit in unit_manager.get_units_in_radius(depot.center_world(), RECRUIT_RADIUS):
			if need <= 0:
				break
			if not (unit is Brave and unit.tribe_id == depot.tribe_id
					and unit.state == Unit.State.IDLE):
				continue
			if (unit as Brave).order_golem_haul(golem, depot):
				need -= 1


## The tribe's living Genesis golems that hold wood.
func _golems_with_wood(tribe: Tribe) -> Array[GenesisGolem]:
	var out: Array[GenesisGolem] = []
	for u in tribe.units:
		if is_instance_valid(u) and u is GenesisGolem and (u as GenesisGolem).total_wood() > 0:
			out.append(u as GenesisGolem)
	return out


func _placement_position(building: Building) -> Vector3:
	var wx: float = (float(building.cell.x) + float(building.footprint.x) * 0.5) * TerrainData.CELL_SIZE
	var wz: float = (float(building.cell.y) + float(building.footprint.y) * 0.5) * TerrainData.CELL_SIZE
	var wy: float = terrain_data.get_height(wx, wz) if terrain_data != null else 0.0
	return Vector3(wx, wy, wz)


## Default rally point: walkable cell at (or near) the entrance.
func _default_rally_point(building: Building) -> Vector3:
	if nav_grid != null:
		var c: Vector2i = nav_grid.nearest_walkable_cell(building.entrance_cell())
		if c.x >= 0:
			return nav_grid.cell_to_world(c)
	return building.entrance_world()
