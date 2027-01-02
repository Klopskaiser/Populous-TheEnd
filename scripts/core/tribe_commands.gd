class_name TribeCommands extends Node

## The ONLY mutation API for tribe actions. UI (phase 3) and AI (phase 6) both
## call these functions; every command validates first and fails without side
## effects (null/false).
##
## Building costs are NOT paid up front: wood is delivered physically to the
## construction site (see Building). Placement only validates the terrain.
## order_train() and cast_spell() follow in phases 4 and 5.

const FORMATION_SPACING: float = 1.3
## Units move in packs of GROUP_SIZE (like the original game): tight inside
## a group, visible spacing between groups.
const GROUP_SIZE: int = 6
## Distance between group centres in the target formation.
const GROUP_SPACING: float = 2.2
## Tight member offsets inside a group (centre + 5 around it); just outside
## the separation radius so the pack stands calm.
const MEMBER_OFFSETS: Array[Vector3] = [
	Vector3(0.0, 0.0, 0.0),
	Vector3(0.55, 0.0, 0.0), Vector3(-0.55, 0.0, 0.0),
	Vector3(0.27, 0.0, 0.48), Vector3(-0.27, 0.0, 0.48),
	Vector3(0.0, 0.0, -0.55),
]
## Maximum height range (max - min vertex) on a footprint; steeper plots
## cannot be built on (the flatten phase handles anything below this).
const MAX_LEVEL_DIFF: float = 3.0

var nav_grid: NavGrid = null
var building_manager: BuildingManager = null
var unit_manager: UnitManager = null
var tree_manager: TreeManager = null
## World access for spell effects, injected by Main (tests build their own).
var spell_context: SpellContext = null


func setup(p_nav_grid: NavGrid, p_building_manager: BuildingManager,
		p_unit_manager: UnitManager, p_tree_manager: TreeManager = null) -> void:
	nav_grid = p_nav_grid
	building_manager = p_building_manager
	unit_manager = p_unit_manager
	tree_manager = p_tree_manager


# --- Elimination guards (phase 10d) -----------------------------------------------
# An eliminated tribe takes no orders at all. The API is inhomogeneous — only
# place_building/set_spell_active/cast_spell/demolish_building are handed a Tribe,
# every order_* method just gets units — so there are two guards: one on the tribe
# object, one that resolves the tribe from a unit.

## True while this tribe may still act.
func _tribe_active(tribe: Tribe) -> bool:
	return tribe != null and not tribe.eliminated


## True while this unit may still take orders (its tribe is not out). Units
## without a tribe reference (tests) are allowed through.
func _unit_active(unit: Unit) -> bool:
	if unit != null and unit is Golem and (unit as Golem).sit_refuses_orders():
		return false   # a sitting golem takes no orders, only "stand up" — unless she may crab-walk
	return unit != null and (unit.tribe == null or not unit.tribe.eliminated)


# --- Golems: sit (key V / sidebar, user spec 2026-11-17) ---------------------------

## Sits down every golem in `units` that can (big enough, free seat, not already
## sitting). Returns how many will sit — 0: the order is rejected.
func order_golem_sit(units: Array[Unit]) -> int:
	var n: int = 0
	for u in units:
		if is_instance_valid(u) and u is Golem and u.state != Unit.State.DEAD \
				and (u.tribe == null or not u.tribe.eliminated) and (u as Golem).sit_down():
			n += 1
	return n


## Calls up every sitting (or sitting-down) golem in `units`. Returns how many.
func order_golem_stand(units: Array[Unit]) -> int:
	var n: int = 0
	for u in units:
		if is_instance_valid(u) and u is Golem and u.state != Unit.State.DEAD \
				and (u as Golem).stand_up():
			n += 1
	return n


## Switch "stationary" (sidebar, user spec 2026-11-18): sets it for every golem in `units`.
## Returns how many golems were set.
func set_golem_stationary(units: Array[Unit], on: bool) -> int:
	var n: int = 0
	for u in units:
		if is_instance_valid(u) and u is Golem and u.state != Unit.State.DEAD:
			(u as Golem).set_sit_stationary(on)
			n += 1
	return n


## Switch "Verankern" (sidebar, user spec 2026-12-12): sets it for every crossbow flak in
## `units`. Returns how many took it (switching on needs its own crew serving).
func set_flak_anchored(units: Array[Unit], on: bool) -> int:
	var n: int = 0
	for u in units:
		if is_instance_valid(u) and u is CrossbowFlak and u.state != Unit.State.DEAD \
				and (u as CrossbowFlak).set_anchor_held(on):
			n += 1
	return n


## Key V: when one of the golems in `units` sits or is sitting down, all of those get
## up; otherwise every golem that can sits down. Returns how many answered.
func toggle_golem_sit(units: Array[Unit]) -> int:
	for u in units:
		if is_instance_valid(u) and u is Golem and (u as Golem)._wants_sit:
			return order_golem_stand(units)
	return order_golem_sit(units)


# --- Building placement -----------------------------------------------------------

## Places a building (as a construction site) with its footprint top-left at
## `cell`, entrance facing `orientation` (0..3 = S/E/N/W). Returns null when
## the plot is invalid.
func place_building(tribe: Tribe, building_scene: PackedScene, cell: Vector2i,
		orientation: int = 0) -> Building:
	if not _tribe_active(tribe) or building_scene == null or building_manager == null:
		return null
	var probe: Building = building_scene.instantiate() as Building
	if probe == null:
		return null
	var fp: Vector2i = probe.footprint
	var kind: StringName = probe.asset_kind()
	probe.free()
	# Prerequisite buildings must stand (user spec 2026-12-11).
	if not tribe.building_unlocked(kind):
		return null
	if orientation % 2 == 1:
		fp = Vector2i(fp.y, fp.x)   # non-square footprints turn with the entrance
	if not can_place_at(cell, fp, orientation, true):
		return null
	return building_manager.place(building_scene, tribe, cell, orientation)


## A plot is valid when every footprint cell is on land, free of buildings and
## not burnt, the total height range stays below MAX_LEVEL_DIFF (workers flatten
## the rest during construction), workers have a reachable spot to serve it
## from AND a path from the door to open ground can be graded (EntrancePath,
## user spec 2026-12-11).
##
## TREES (user spec 2026-12-10): a construction site may be placed over trees —
## its workers fell them first and only then grade the plot (Building.site_tree).
## That is `allow_trees`, which place_building and the build menu's ghost pass.
## It is OFF by default because every other caller wants clear ground: the
## pre-built start bases (a finished hut must not swallow a tree) and the AI's
## plot search, which keeps choosing open plots.
##
## The approach check (10i, F4) is what stops the reported dead site at the root:
## a plot whose entrance cell sits in a neighbour's footprint and whose whole
## perimeter is blocked can never be worked — no wood is booked, no progress is
## made, and manual worker assignment fails silently. Deliberately NOT a blanket
## minimum spacing for the player (the AI has AI_PLOT_SPACING): that would also
## forbid all the tight villages that work fine. (Superseded 2026-11-16 by the
## user: every building now keeps Balance.BUILDING_MIN_GAP cells free around it.)
##
## The DISC RIM (bug report 2026-11-16): every footprint cell AND the ring of
## PLACE_RIM_MARGIN cells around it must lie on the disc. Before, only a
## walkable approach cell was required, so a plot could reach over the rounded
## rim — the site hung half in the void and its workers walked off the edge.
func can_place_at(cell: Vector2i, footprint: Vector2i, orientation: int = 0,
		allow_trees: bool = false) -> bool:
	if nav_grid == null:
		return false
	if not fits_on_disc(nav_grid.terrain, cell, footprint):
		return false
	# Asked BEFORE the plot goes solid, so its own cells are still walkable; the
	# ring search starts one cell outside the footprint and the entrance cell lies
	# outside it, so no own cell can pass as the approach spot.
	if Building.approach_cell_for(nav_grid, cell, footprint, orientation).x < 0:
		return false
	var terrain: TerrainData = nav_grid.terrain
	var lo: float = INF
	var hi: float = -INF
	for z in range(cell.y, cell.y + footprint.y):
		for x in range(cell.x, cell.x + footprint.x):
			var c: Vector2i = Vector2i(x, z)
			if not terrain.in_bounds(c):
				return false
			if nav_grid.is_cell_blocked_by_building(c):
				return false
			if not allow_trees and tree_manager != null:
				# Ferns never stand in the way: the workers clear them (2026-12-22).
				var tree: TreeResource = tree_manager.tree_at(c)
				if tree != null and not tree.is_undergrowth():
					return false
			if terrain.is_scorched(c):
				return false   # nothing is built on burnt ground (2026-12-10)
			if terrain.cell_height(c) <= TerrainData.SEA_LEVEL + 0.1:
				return false
	if not keeps_building_gap(cell, footprint, orientation):
		return false
	for vz in range(cell.y, cell.y + footprint.y + 1):
		for vx in range(cell.x, cell.x + footprint.x + 1):
			var h: float = terrain.vertex_height(vx, vz)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if hi - lo > MAX_LEVEL_DIFF:
		return false
	# The door must stay reachable once the plot is level (user spec
	# 2026-12-11): a path from it to open ground has to be gradable. Last on
	# purpose — on level ground it is one cell, on a hang a short search.
	var plot: Rect2i = Rect2i(cell, footprint)
	var target: float = EntrancePath.flatten_target_of(terrain, plot)
	return not EntrancePath.new(terrain, nav_grid, plot, orientation, target).find().is_empty()


## True when no cell within Balance.BUILDING_MIN_GAP cells around the footprint
## belongs to another building or construction site (user spec 2026-11-16: at
## least that much free ground between two buildings).
##
## In front of a door the gap reaches Balance.BUILDING_ENTRANCE_EXTRA_GAP further
## (user spec 2026-11-23: tight building could wall an entrance in) — both ways:
## the new plot's own apron must be free, and the plot must not cover the apron
## of a building that already stands.
func keeps_building_gap(cell: Vector2i, footprint: Vector2i, orientation: int = 0) -> bool:
	var g: int = Balance.BUILDING_MIN_GAP
	if nav_grid == null:
		return true
	if g > 0:
		for z in range(cell.y - g, cell.y + footprint.y + g):
			for x in range(cell.x - g, cell.x + footprint.x + g):
				if x >= cell.x and x < cell.x + footprint.x \
						and z >= cell.y and z < cell.y + footprint.y:
					continue   # the footprint itself is checked by the caller
				var c: Vector2i = Vector2i(x, z)
				if nav_grid.terrain.in_bounds(c) and nav_grid.is_cell_blocked_by_building(c):
					return false
	var depth: int = maxi(g, 0) + Balance.BUILDING_ENTRANCE_EXTRA_GAP
	if depth <= 0:
		return true
	var half: int = Balance.BUILDING_ENTRANCE_APRON_HALF_WIDTH
	var apron: Rect2i = Building.entrance_apron_rect(cell, footprint, orientation, depth, half)
	for z in range(apron.position.y, apron.end.y):
		for x in range(apron.position.x, apron.end.x):
			var c: Vector2i = Vector2i(x, z)
			if nav_grid.terrain.in_bounds(c) and nav_grid.is_cell_blocked_by_building(c):
				return false
	if building_manager != null:
		var plot: Rect2i = Rect2i(cell, footprint)
		# Cheap reject first: an apron never reaches farther than depth plus the
		# largest footprint (8) from its building's origin cell.
		var near: Rect2i = plot.grow(depth + 9)
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.health <= 0:
				continue
			if not near.has_point(b.cell):
				continue
			if Building.entrance_apron_rect(b.cell, b.footprint, b.orientation, depth,
					half).intersects(plot):
				return false
	return true


## Cells of ground a plot keeps from the rim: its workers stand around it.
const PLACE_RIM_MARGIN: int = 1

## True when the footprint and a ring of PLACE_RIM_MARGIN cells around it lie
## inside the disc (TerrainData.in_disc) — building near the rim stays allowed,
## reaching over it does not.
static func fits_on_disc(terrain: TerrainData, cell: Vector2i, footprint: Vector2i) -> bool:
	if terrain == null:
		return false
	var m: int = PLACE_RIM_MARGIN
	for z in range(cell.y - m, cell.y + footprint.y + m):
		for x in range(cell.x - m, cell.x + footprint.x + m):
			if not terrain.in_disc(Vector2i(x, z)):
				return false
	return true


## Scraps one of the tribe's own buildings (key Entf, phase 10d). A site that
## never reached a build stage vanishes right away and drops its full wood; every
## other building becomes a worker job at 75 % refund. The order is FINAL.
## Returns true when the demolition was accepted (started or done instantly).
## The reincarnation circle cannot be scrapped — it is the tribe's lifeline and
## has no wood cost to hand back.
func demolish_building(tribe: Tribe, building: Building) -> bool:
	if not _tribe_active(tribe) or building == null or not is_instance_valid(building):
		return false
	if building.tribe_id != tribe.id or building.health <= 0:
		return false
	if building is ReincarnationSite or building is Totem:
		return false
	if building.demolishing:
		return false
	building.begin_demolish()
	return true


# --- Unit orders ----------------------------------------------------------------------

## True when this world point lies over the VOID (phase 10j) — outside the disc
## there is no ground, so it is not a place and cannot be ordered to or cast at.
## The guard lives on TribeCommands because it is the one mutation API both the UI
## and the AI go through: `HeightMapShape3D` stays rectangular, so a mouse ray still
## HITS the void, and every UI path that forgets to check would otherwise let the
## player command into nothing.
func _is_void(point: Vector3) -> bool:
	return nav_grid != null and nav_grid.terrain != null 		and not nav_grid.terrain.has_ground(point.x, point.z)


## A click this close to the shore (metres) still counts as a click ON the shore:
## the order goes to the nearest land. Further out it is open water.
const SHORE_SNAP: float = 1.5
## A formation slot that would lie in the water moves to the nearest land within
## this distance (metres); beyond that the unit goes to the order's own point.
const SLOT_SNAP: float = 8.0


## True when `point` lies in the water (the sea bed below the waterline). The
## mouse ray passes the water surface and hits that sea bed, so this is what a
## click "on the water" looks like.
## Golems from 30 m on walk into the water (user spec 2026-11-18).
static func _wades(unit: Unit) -> bool:
	return unit is Golem and (unit as Golem).crosses_water()


func is_water(point: Vector3) -> bool:
	return nav_grid != null and nav_grid.terrain != null \
		and nav_grid.terrain.get_height(point.x, point.z) <= TerrainData.SEA_LEVEL


## Where a FOOT unit can be ordered when the player points at `point`: the
## point itself on land; for a click in the water the nearest land within
## `snap` metres (a click on the shoreline); Vector3.INF for open water — nobody
## can walk there, so nobody is sent (user report 2026-11-15: target markers
## showed up on the sea and the troops set off toward it).
func land_point(point: Vector3, snap: float = SHORE_SNAP) -> Vector3:
	if nav_grid == null or not is_water(point):
		return point
	var cell: Vector2i = nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(point))
	if cell.x < 0:
		return Vector3.INF
	var shore: Vector3 = nav_grid.cell_to_world(cell)
	if Vector2(shore.x - point.x, shore.z - point.z).length() > snap:
		return Vector3.INF
	return shore


## A formation slot of a foot unit, kept on land: a slot in the water moves to
## the nearest land (so a group ordered to the shore lines up ALONG it instead
## of half of it aiming at the sea); with no land near it falls back to `anchor`.
func _land_slot(slot: Vector3, anchor: Vector3) -> Vector3:
	var on_land: Vector3 = land_point(slot, SLOT_SNAP)
	if on_land == Vector3.INF or not nav_grid.same_island(on_land, anchor):
		return anchor
	return on_land


## Move order in packs of GROUP_SIZE: the selection is sorted spatially so
## nearby units end up in the same group, group centres get deterministic
## formation offsets (rings), members stand tightly around their centre.
## `aggressive` = attack-move (combatants engage enemies on the way);
## default is the plain (passive) move — also used to flee a fight.
##
## WATER: a foot unit is never given a target in the water. A click on open
## water sends no foot unit at all (flyers still go); a click on or right at the
## shore sends them to land, and every formation slot that would lie in the
## water is moved onto the shore. Returns the number of units that got the order
## (0 = refused, the caller plays the blocked cue).
func order_move(units: Array[Unit], target: Vector3, queue_up: bool = false,
		aggressive: bool = false) -> int:
	if _is_void(target):
		return 0   # der Void ist kein Ort
	# The point foot units can be sent to (INF = open water: they stay).
	var land: Vector3 = land_point(target)
	var alive: Array[Unit] = []
	for unit in units:
		if unit.state != Unit.State.DEAD and _unit_active(unit):
			if land == Vector3.INF and not unit.flies and not _wades(unit) \
					and not unit.swims():
				continue   # (golems from 30 m on walk into the water, 2026-11-18)
			alive.append(unit)
	if alive.is_empty():
		return 0
	# The swimming lamia (2026-12-12) goes to the clicked point itself, water or
	# not — no formation slot, no shore snap.
	var sent_swimmers: int = 0
	for unit in alive.duplicate():
		if unit.swims():
			unit.order_move(target, queue_up, aggressive)
			alive.erase(unit)
			sent_swimmers += 1
	if alive.is_empty():
		return sent_swimmers
	# Golems get slots of their own, spaced by their real body size (Bugfix
	# 2026-11-16: the fixed pack offsets put two golems' goals inside each other,
	# and they ran into each other's way). The rest marches in packs as before.
	var sent: int = alive.size() + sent_swimmers
	var golems: Array[Unit] = []
	for unit in alive:
		if unit is Golem:
			golems.append(unit)
	if not golems.is_empty():
		var all_wade: bool = true
		for gu in golems:
			all_wade = all_wade and _wades(gu)
		var slots: Array[Vector3] = golem_slots(golems, target if all_wade or land == Vector3.INF else land)
		for k in range(golems.size()):
			var slot: Vector3 = slots[k]
			if nav_grid != null and not _wades(golems[k]):
				slot = _land_slot(slot, land)
			golems[k].order_move(slot, queue_up, aggressive)
			alive.erase(golems[k])
		if alive.is_empty():
			return sent
	# Spatial sort: units that stand together march together.
	alive.sort_custom(func(a: Unit, b: Unit) -> bool:
		var ka: float = a.position.z * 1000.0 + a.position.x
		var kb: float = b.position.z * 1000.0 + b.position.x
		return ka < kb)
	var group_scale: float = GROUP_SPACING / FORMATION_SPACING
	# Attack-move toward another island (perf 2026-12-07): the formation goes to the
	# nearest point of each unit's own island instead (see _shore_anchor).
	var land_island: int = -1
	if aggressive and nav_grid != null and land != Vector3.INF:
		land_island = nav_grid.island_at(nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(land)))
	var shores: Dictionary = {}
	for g in range(0, alive.size(), GROUP_SIZE):
		var group_index: int = g / GROUP_SIZE
		# Vehicles get a much wider formation so each unit's target lies OUTSIDE
		# its neighbour's separation bubble — the tight ground offsets would sit
		# inside it and make vehicles shove each other around at the goal
		# (airships: circle; ground vehicles: jostle). Foot units stay tight.
		var fscale: float = alive[g].formation_scale()
		var flying: bool = alive[g].flies
		var centre: Vector3 = target if flying else land
		var group_target: Vector3 = centre \
			+ formation_offset(group_index) * group_scale * fscale
		if not flying and nav_grid != null:
			group_target = _land_slot(group_target, land)
		var batch: Array[Unit] = []
		for m in range(g, mini(g + GROUP_SIZE, alive.size())):
			var moff: float = alive[m].formation_scale()
			var slot: Vector3 = group_target + MEMBER_OFFSETS[m - g] * moff
			if alive[m].flies:
				slot = target + formation_offset(group_index) * group_scale * fscale \
					+ MEMBER_OFFSETS[m - g] * moff
			elif nav_grid != null:
				var anchor: Vector3 = _shore_anchor(alive[m], land, land_island, shores)
				if anchor != land:
					slot += anchor - land   # the formation, moved to the shore
				slot = _land_slot(slot, anchor)
			alive[m].order_move(slot, queue_up, aggressive)
			batch.append(alive[m])
		# The formation 6-pack IS the idle group: register it right away so
		# the walkers already count as members (slots reserved, and the idle
		# finder never re-groups a landed formation). Attack marches end in
		# combat — no point registering those.
		if not aggressive and unit_manager != null:
			unit_manager.register_move_group(batch, group_target)
	return sent


## Where a foot unit's attack-move toward `land` really ends: `land` itself when the
## unit stands on its island (or either island is unknown), else the point of the
## unit's OWN island nearest to it — the shore the partial A* path would end at
## anyway, found once per island and order (NavGrid.nearest_cell_on_island) instead
## of by every unit's A* exploring the whole island (perf 2026-12-07). The unit
## then walks a normal, reachable path; the next order after a landbridge joins the
## islands goes all the way.
func _shore_anchor(unit: Unit, land: Vector3, land_island: int, shores: Dictionary) -> Vector3:
	if land_island < 0:
		return land
	var own: int = nav_grid.island_at(nav_grid.nearest_walkable_cell(
		nav_grid.world_to_cell(unit.position)))
	if own < 0 or own == land_island:
		return land
	if not shores.has(own):
		var cell: Vector2i = nav_grid.nearest_cell_on_island(own, nav_grid.world_to_cell(land))
		shores[own] = land if cell.x < 0 else nav_grid.cell_to_world(cell)
	return shores[own]


## Goal points for golems sent to `centre` together, in the order of `golems`:
## the biggest takes the centre, every other one the first point on rings around
## it that keeps clear of all slots so far by the sum of both bodies (their
## separation distance, Golem._golem_need — a small one beside a big one's legs) plus GOLEM_SLOT_MARGIN.
## The rings are spaced by the biggest body, so small golems fill in between.
static func golem_slots(golems: Array[Unit], centre: Vector3) -> Array[Vector3]:
	var order: Array[int] = []
	var biggest: float = 0.0
	for k in range(golems.size()):
		order.append(k)
		biggest = maxf(biggest, (golems[k] as Golem).trample_radius())
	order.sort_custom(func(a: int, b: int) -> bool:
		return (golems[a] as Golem).trample_radius() > (golems[b] as Golem).trample_radius())
	var step: float = maxf(biggest, 0.5)
	var slots: Array[Vector3] = []
	slots.resize(golems.size())
	var placed: Array[Vector3] = []
	var placed_g: Array[Golem] = []
	for k in order:
		var me: Golem = golems[k] as Golem
		var slot: Vector3 = Vector3.INF
		var ring: int = 0
		while slot == Vector3.INF and ring <= 64:
			var count: int = 1 if ring == 0 else 6 * ring
			for j in range(count):
				var angle: float = TAU * float(j) / float(count)
				var p: Vector3 = centre + Vector3(cos(angle), 0.0, sin(angle)) \
					* (step * float(ring))
				var clear: bool = true
				for q in range(placed.size()):
					var need: float = me._golem_need(placed_g[q]) + Balance.GOLEM_SLOT_MARGIN
					if Vector2(p.x - placed[q].x, p.z - placed[q].z).length() < need:
						clear = false
						break
				if clear:
					slot = p
					break
			ring += 1
		if slot == Vector3.INF:
			slot = centre
		slots[k] = slot
		placed.append(slot)
		placed_g.append(me)
	return slots


## True if AT LEAST ONE of the units cannot reach `target` on foot (different
## nav island, or the target sits off the walkable grid) — used by the UI to
## play the blocked-move sound. O(1) per unit via the cached island labels
## (max one flood-fill per second); only ever called on a command, never per
## frame, so it costs nothing during play.
func any_unreachable(units: Array[Unit], target: Vector3) -> bool:
	if nav_grid == null:
		return false
	var ti: int = nav_grid.island_at(
		nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(target)))
	if ti < 0:
		return true
	for u in units:
		if not is_instance_valid(u) or u.state == Unit.State.DEAD:
			continue
		var ui: int = nav_grid.island_at(
			nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(u.position)))
		if ui != ti:
			return true
	return false


## Braves fell the tree (and keep chopping nearby ones); non-braves just walk
## there. The wood is dropped as piles on the spot.
## Braves fetch the wood pile and deliver it to the nearest own building's
## drop spot (like loose-chopped wood); non-braves just walk there.
## Returns the number of braves put on the pile — like order_chop, so the UI can
## blink its white confirmation ring only for an ACCEPTED order (10g).
##
## Many braves on one pile (user report 2026-12-21): a pile holds at most
## WoodPile.MAX_AMOUNT, i.e. three loads, and everybody else used to walk to it for
## nothing while the piles right next to it stayed on the ground. Now each pile of
## the clicked heap (Brave.pickup_heap) gets as many braves as it has loads, the
## clicked pile first; only braves beyond the whole heap go to the clicked pile.
func order_pickup(units: Array[Unit], pile: WoodPile) -> int:
	var assigned: int = 0
	var movers: Array[Unit] = []
	var heap: Array[WoodPile] = []
	var loads: Array[int] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave:
			var brave: Brave = unit as Brave
			var target: WoodPile = pile
			if is_instance_valid(pile) and not pile.is_empty():
				if heap.is_empty():
					var boards: bool = pile.amount <= 0 and pile.boards > 0
					heap = brave.pickup_heap(pile.position, boards)
					heap.erase(pile)
					heap.push_front(pile)
					for p in heap:
						loads.append(ceili(float(p.count_of(boards)) / float(Brave.CARRY_CAPACITY)))
				for i in range(heap.size()):
					if loads[i] > 0 and is_instance_valid(heap[i]):
						loads[i] -= 1
						target = heap[i]
						break
			brave.order_pickup(target)
			if brave.task_pile == target:
				assigned += 1
		else:
			movers.append(unit)
	if not movers.is_empty() and is_instance_valid(pile):
		order_move(movers, pile.position)
	return assigned


## Returns the number of braves put on the job — the UI only blinks its white
## confirmation ring for an ACCEPTED order.
##
## Thorns (2026-12-24): fire rams in the selection burn them (FireRam.order_burn_thorns). Once
## one does, everybody else stays where he is — next to a thorn bush the flames would take
## them. Braves cannot fell magic thorns: without a ram such a click is a plain move.
func order_chop(units: Array[Unit], tree: TreeResource) -> int:
	var assigned: int = 0
	var movers: Array[Unit] = []
	if tree != null and is_instance_valid(tree) and tree.is_thorn():
		for unit in units:
			if unit is FireRam and _unit_active(unit) and (unit as FireRam).order_burn_thorns(tree):
				assigned += 1
		if assigned > 0:
			return assigned
		if not tree.is_fellable():
			order_move(units, tree.position)
			return 0
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave:
			if (unit as Brave).order_chop(tree):
				assigned += 1
		elif unit is GenesisGolem:
			# The Genesis golem fells it with a blow and keeps the wood (2026-11-17).
			if (unit as GenesisGolem).order_harvest_tree(tree):
				assigned += 1
		else:
			movers.append(unit)
	if not movers.is_empty() and is_instance_valid(tree):
		order_move(movers, tree.position)
	return assigned


# --- Area hunt (key L, user request 2026-12-21) --------------------------------

## Standing hunt order over a drawn area: every selected brave hunts the animals in it one
## after the other and brings the prey home (Brave.order_hunt_area). Everyone else is
## ignored, like in order_chop_area. Returns the number of braves put on the job.
func order_hunt_area(units: Array[Unit], area: Rect2,
		polygon: PackedVector2Array = PackedVector2Array()) -> int:
	var shape: Array = harvest_job_shape(area, polygon)
	if (shape[0] as Rect2).size.x <= 0.0:
		return 0
	var assigned: int = 0
	var herds: Dictionary = {}   # tribe -> herds it sees in the area
	for unit in units:
		if unit == null or not is_instance_valid(unit) or not (unit is Brave) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if not herds.has(unit.tribe_id):
			var list: PackedInt32Array = PackedInt32Array()
			for a in AnimalHarm.in_area(shape[0], shape[1], unit.tribe_id):
				if a.herd >= 0 and not list.has(a.herd):
					list.append(a.herd)
			herds[unit.tribe_id] = list
		if (unit as Brave).order_hunt_area(shape[0], shape[1], herds[unit.tribe_id]):
			assigned += 1
	return assigned


# --- Area harvest (key B, phase 10e) ------------------------------------------

const HARVEST_AREA_MIN_SIDE: float = Balance.HARVEST_AREA_MIN_SIDE
const HARVEST_AREA_MAX_SIDE: float = Balance.HARVEST_AREA_MAX_SIDE

## Standing area-harvest order (key B; from 10e part 2 also the AI wood crews):
## every brave keeps felling trees inside `area` (world XZ) and delivers full
## loads until it is worked out. `polygon` optionally narrows the rectangle to
## the four raycast drag corners (rotated camera).
##
## NON-BRAVES ARE IGNORED ENTIRELY — this is a worker job, and marching warriors
## into a grove would only strand them there. That is a deliberate difference to
## order_chop, where walking to the tree is at least a plausible intent.
## Returns the number of braves put on the job.
func order_chop_area(units: Array[Unit], area: Rect2,
		polygon: PackedVector2Array = PackedVector2Array(), stagger: bool = false) -> int:
	var shape: Array = harvest_job_shape(area, polygon)
	var job_area: Rect2 = shape[0]
	if job_area.size.x <= 0.0:
		return 0
	var assigned: int = 0
	for unit in units:
		if unit == null or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is GenesisGolem:
			# ...except the Genesis golem: felling is his way of growing (2026-11-17).
			if (unit as GenesisGolem).order_harvest_area(job_area, shape[1]):
				assigned += 1
			continue
		if not (unit is Brave):
			continue
		if (unit as Brave).order_chop_area(job_area, shape[1], assigned * 0.09 if stagger else -1.0):
			assigned += 1
	return assigned


## Effective shape of an area order as [Rect2, PackedVector2Array]: the clamped
## rectangle plus the quad, or an EMPTY quad when the quad is unusable (not four
## corners, concave or self-crossing) or when clamping moved the rectangle so the
## quad no longer matches it. Static and world-free, and called by BOTH the
## command and the UI's confirmation blink — so both see one truth.
static func harvest_job_shape(area: Rect2, polygon: PackedVector2Array) -> Array:
	var job: Rect2 = clamp_harvest_area(area)
	var poly: PackedVector2Array = polygon
	if job.size.x <= 0.0 or poly.size() != 4 or job != area.abs() \
			or not TreeManager.is_convex_quad(poly):
		poly = PackedVector2Array()
	return [job, poly]


## Bounding rect of the part of `area` that lies over the disc (`center`, `radius`;
## the circle as a circumscribed 64-gon, so it never loses ground). The player's
## fell rectangle reaches out over the void when drawn at the map edge; the hull
## that feeds the size clamp and the job must only span the ground under it — a
## hull far out over space used to be clamped around a centre in the void.
## Empty Rect2 when nothing of it is over the disc.
static func crop_to_disc(area: Rect2, center: Vector2, radius: float) -> Rect2:
	var a: Rect2 = area.abs()
	if a.size.x <= 0.0 or a.size.y <= 0.0:
		return a   # degenerate: nothing to cut (the size clamp rejects it anyway)
	var circle_box: Rect2 = Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	if circle_box.encloses(a):
		# Common case: test the four corners against the circle — all inside, done.
		var all_in: bool = true
		for c in [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]:
			if (c as Vector2).distance_to(center) > radius:
				all_in = false
				break
		if all_in:
			return a
	const SEGMENTS: int = 64
	var r: float = radius / cos(PI / float(SEGMENTS))
	var disc: PackedVector2Array = PackedVector2Array()
	for i in range(SEGMENTS):
		var ang: float = TAU * float(i) / float(SEGMENTS)
		disc.append(center + Vector2(cos(ang), sin(ang)) * r)
	var rect_poly: PackedVector2Array = PackedVector2Array([a.position,
		Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)])
	var out: Rect2 = Rect2()
	var first: bool = true
	for poly in Geometry2D.intersect_polygons(rect_poly, disc):
		for p in poly:
			if first:
				out = Rect2(p, Vector2.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out


## True when the ground between the two VISIBLE ground points `a` and `b` (both
## hit by camera rays from `eye`) is partly hidden behind terrain — then a fold
## (plateau edge, ridge) lies between them. Probes the ground at the quarter, half
## and three-quarter points of a -> b for a line of sight from `eye`. Used by the
## fell rectangle to end at the edge of what the player can see (2026-12-10).
static func ground_hidden_between(td: TerrainData, eye: Vector3, a: Vector3,
		b: Vector3) -> bool:
	for f in [0.25, 0.5, 0.75]:
		var p: Vector3 = a.lerp(b, f)
		p.y = td.get_height(p.x, p.z)
		if terrain_blocks_sight(td, eye, p):
			return true
	return false


## Line of sight from `eye` to a point SIGHT_HEIGHT above the ground point `p` —
## roughly a tree crown: true when the terrain rises above that sight line
## somewhere before it. Aiming above the ground keeps small bumps on rolling
## ground from counting as a fold (the trees behind them are still seen); a
## plateau edge hides the slope below it by many metres.
static func terrain_blocks_sight(td: TerrainData, eye: Vector3, p: Vector3) -> bool:
	const STEP: float = 1.0
	const SLACK: float = 0.3
	const SIGHT_HEIGHT: float = 3.0
	var target: Vector3 = p + Vector3(0.0, SIGHT_HEIGHT, 0.0)
	var flat: float = Vector2(target.x - eye.x, target.z - eye.z).length()
	if flat < 2.0 * STEP:
		return false
	var n: int = int(floor((flat - STEP) / STEP))
	for i in range(1, n + 1):
		var q: Vector3 = eye.lerp(target, float(i) * STEP / flat)
		if td.get_height(q.x, q.z) > q.y + SLACK:
			return true
	return false


## Area orders are clamped AROUND THEIR CENTRE: a whole-map drag must not become
## an absurd standing order. Below the minimum on BOTH sides it was a stray click
## (empty Rect2 = rejected); a legitimately thin strip along a row of trees only
## gets its short side widened to the minimum.
static func clamp_harvest_area(area: Rect2) -> Rect2:
	var a: Rect2 = area.abs()
	if a.size.x < HARVEST_AREA_MIN_SIDE and a.size.y < HARVEST_AREA_MIN_SIDE:
		return Rect2()
	if a.size.x >= HARVEST_AREA_MIN_SIDE and a.size.x <= HARVEST_AREA_MAX_SIDE \
			and a.size.y >= HARVEST_AREA_MIN_SIDE and a.size.y <= HARVEST_AREA_MAX_SIDE:
		# Nothing to clamp: hand back the SAME rect. Recentring it costs float bits
		# (p + s/2 - s/2 != p), and harvest_job_shape then took the rect for a
		# clamped one and silently dropped the drawn quad.
		return a
	var size: Vector2 = Vector2(
		clampf(a.size.x, HARVEST_AREA_MIN_SIDE, HARVEST_AREA_MAX_SIDE),
		clampf(a.size.y, HARVEST_AREA_MIN_SIDE, HARVEST_AREA_MAX_SIDE))
	return Rect2(a.get_center() - size * 0.5, size)


## Braves join the construction site as workers; non-braves just walk there.
## Returns the number of braves actually put on the job: braves on another
## island cannot reach the plot (phase 10d) and are left out entirely instead of
## walking off and getting stuck.
func order_build(units: Array[Unit], building: Building) -> int:
	if building == null or not is_instance_valid(building):
		return 0
	var assigned: int = 0
	var movers: Array[Unit] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == building.tribe_id \
				and building.worker_can_reach(unit.position):
			(unit as Brave).order_build(building)
			if (unit as Brave).job == building:
				assigned += 1
			elif (unit as Brave).order_supply_wood(building):
				assigned += 1   # site full: carries wood to it (2026-12-21)
			else:
				movers.append(unit)   # site full and paid for: at least walk over
		elif building.worker_can_reach(unit.position):
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, building.center_world())
	return assigned


## Braves repair the damaged (finished) building; non-braves just walk there.
## The wood cost — floor(damage fraction * wood_cost) — is fetched/absorbed by
## the same pipeline as construction wood. Returns the number of braves put on
## the job (see order_build for the reachability rule).
func order_repair(units: Array[Unit], building: Building) -> int:
	if building == null or not is_instance_valid(building) or building.under_construction:
		return 0
	if building.health <= 0 or building.health >= building.max_health:
		return 0
	var assigned: int = 0
	var movers: Array[Unit] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == building.tribe_id \
				and building.worker_can_reach(unit.position):
			(unit as Brave).order_repair(building)
			if (unit as Brave).job == building:
				assigned += 1
			elif (unit as Brave).order_supply_wood(building):
				assigned += 1   # no worker slot left: carries wood to it (2026-12-21)
			else:
				movers.append(unit)
		elif building.worker_can_reach(unit.position):
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, building.center_world())
	return assigned


## Braves tear the building down (phase 10d); non-braves just walk there.
## Returns the number of braves actually put on the demolition.
func order_demolish(units: Array[Unit], building: Building) -> int:
	if building == null or not is_instance_valid(building) or not building.demolishing:
		return 0
	var assigned: int = 0
	var movers: Array[Unit] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == building.tribe_id \
				and building.worker_can_reach(unit.position):
			(unit as Brave).order_demolish(building)
			if (unit as Brave).job == building:
				assigned += 1
			else:
				movers.append(unit)
		elif building.worker_can_reach(unit.position):
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, building.center_world())
	return assigned


## Braves help with a running upgrade (phase 10f); non-braves just walk there.
## The building puts its OWN ejected crew on the job — this is the manual
## reinforcement path (right-click on an upgrading hut). Returns the number of
## braves actually put on the upgrade.
func order_upgrade(units: Array[Unit], building: Building) -> int:
	if building == null or not is_instance_valid(building) or not building.upgrading:
		return 0
	var assigned: int = 0
	var movers: Array[Unit] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == building.tribe_id \
				and building.worker_can_reach(unit.position):
			(unit as Brave).order_upgrade(building)
			if (unit as Brave).job == building:
				assigned += 1
			elif (unit as Brave).order_supply_wood(building):
				assigned += 1   # no worker slot left: carries wood to it (2026-12-21)
			else:
				movers.append(unit)
		elif building.worker_can_reach(unit.position):
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, building.center_world())
	return assigned


## Assigns braves to a forester's worker slots; non-braves just walk there.
## The forester ignores braves when all slots are taken (no queue).
func order_forester(units: Array[Unit], forester: Forester) -> void:
	if forester == null or not is_instance_valid(forester) or not forester.is_usable():
		return
	var movers: Array[Unit] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == forester.tribe_id:
			(unit as Brave).order_forester(forester)
		else:
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, forester.center_world())


## Sends braves to a training building to be trained into combat units. Only
## own, living braves are enrolled; the building rejects them while it is
## under construction or damaged (stage >= 1). UI and AI both call this.
func order_train(building: TrainingBuilding, units: Array[Unit]) -> void:
	if building == null or not is_instance_valid(building) or not building.is_usable():
		return
	# A line holds three windings around the building (2026-11-23). Braves that
	# do not fit any more go to the next camp of the same kind with room, nearest
	# first; with every line full they keep what they were doing.
	var camps: Array[TrainingBuilding] = [building]
	if building.tribe != null:
		var others: Array = []
		for b in building.tribe.buildings:
			if b != building and is_instance_valid(b) and b is TrainingBuilding \
					and b.get_script() == building.get_script() and b.is_usable():
				others.append([b.center_world().distance_squared_to(building.center_world()), b])
		others.sort_custom(func(a: Array, c: Array) -> bool: return float(a[0]) < float(c[0]))
		for entry in others:
			camps.append(entry[1])
	for unit in units:
		if unit is Brave and unit.state != Unit.State.DEAD \
				and _unit_active(unit) and unit.tribe_id == building.tribe_id:
			for camp in camps:
				if unit in camp.incoming or camp.has_queue_room():
					(unit as Brave).order_train(camp)
					break


## Switches a spell's charging on or off (right-click on its button in the
## spell bar). Stored charges stay castable and the partial fill is kept — only
## the mana income stops flowing into it, freeing that share for the others.
func set_spell_active(tribe: Tribe, spell_id: StringName, value: bool) -> bool:
	if not _tribe_active(tribe):
		return false
	var spell: Spell = tribe.get_spell(spell_id)
	if spell == null:
		return false
	tribe.set_spell_active(spell_id, value)
	return true


## Tribe-wide switch of the ritual chambers (2026-12-06): golemin kills or mana.
func set_ritual_feeds_golems(tribe: Tribe, value: bool) -> bool:
	if not _tribe_active(tribe):
		return false
	tribe.ritual_feeds_golems = value
	return true


## Tribe-wide hut-upgrade lock (phase 10f, sidebar check button). Off = huts with
## a due upgrade wait instead of sending their crew out for wood; running upgrades
## are NOT cancelled (their wood is already on site).
func set_upgrades_allowed(tribe: Tribe, value: bool) -> bool:
	if not _tribe_active(tribe):
		return false
	tribe.upgrades_allowed = value
	return true


## Orders the tribe's shaman to cast `spell_id` at the target position. Fails
## without side effects when no charge is stored or the shaman is dead/absent.
## The charge itself is consumed when the shaman finishes the cast (walking
## into range first if needed); a failed effect keeps the charge. UI and AI
## both call this.
## `target_unit` (optional): a locked enemy device — the shaman tracks its live
## position while walking into range (UI spell-targeting on catapult/airship).
func cast_spell(tribe: Tribe, spell_id: StringName, target: Vector3,
		target_unit: Unit = null) -> bool:
	if not _tribe_active(tribe):
		return false
	# Nothing may land in the void — not from the UI and not from the AI heuristic.
	# The charge is kept, exactly like every other early return here.
	if target_unit == null and _is_void(target):
		return false
	var spell: Spell = tribe.get_spell(spell_id)
	if spell == null or spell.charges <= 0:
		return false
	var shaman: Unit = tribe.shaman
	if shaman == null or not is_instance_valid(shaman) \
			or shaman.state == Unit.State.DEAD or not (shaman is Shaman) or shaman.held_by_mission:
		return false
	# Spell ward (phase 10m): a manned enemy watchtower bans the target point (for a
	# locked unit its live position). Refused like every early return here — no
	# charge, no mana, and the shaman is not interrupted.
	var aim: Vector3 = target
	if target_unit != null and is_instance_valid(target_unit):
		aim = target_unit.position
	if spell_ward_at(tribe, aim) != null:
		return false
	return (shaman as Shaman).order_cast(spell, target, spell_context, target_unit)


## Spell ward (phase 10m, user spec 2026-12-07): the manned enemy watchtower that
## bans casting at `point` for `tribe`, or null. For area spells the centre counts.
## UI (target cursor) and AI (target choice) ask this.
func spell_ward_at(tribe: Tribe, point: Vector3) -> Watchtower:
	if tribe == null or building_manager == null:
		return null
	return building_manager.spell_ward_at(tribe.id, point)


## Every manned enemy watchtower warding against `tribe` (targeting rings).
func spell_wards_against(tribe: Tribe) -> Array[Watchtower]:
	if tribe == null or building_manager == null:
		return []
	return building_manager.spell_wards_against(tribe.id)


## Assigns units to a crewed vehicle's crew (right-click on the vehicle, 7f).
## The vehicle validates who may crew it (accepts_crew_unit) and
## tribe/capacity (unmanned vehicles accept any tribe — takeover on boarding).
## Only as many units as there are FREE slots are sent (nearest first) — the
## rest of the group keeps doing what it did instead of being interrupted for
## a boarding the vehicle would refuse anyway.
func order_crew(units: Array[Unit], engine: Unit) -> void:
	if engine == null or not is_instance_valid(engine) \
			or engine.state == Unit.State.DEAD or not (engine is CrewedVehicle):
		return
	var vehicle: CrewedVehicle = engine as CrewedVehicle
	var candidates: Array[Unit] = []
	for unit in units:
		if unit == null or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit.siege_engine == engine:
			continue   # already (walking to be) crew of this vehicle
		candidates.append(unit)
	candidates.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.position.distance_squared_to(engine.position) \
			< b.position.distance_squared_to(engine.position))
	# free_slots_for instead of max_crew - crew_count(): on a FOREIGN vehicle that is
	# genuinely unmanned, the owner's not-yet-boarded reservations do not count as
	# occupied. They used to, so a takeover was blocked until
	# VEHICLE_CREW_BOARD_TIMEOUT (45 s) expired — user report: an enemy catapult whose
	# crew had died could not be crewed, "only after quite a while".
	var free: int = vehicle.free_slots_for(
		candidates[0] if not candidates.is_empty() else null)
	for unit in candidates:
		if free <= 0:
			break
		unit.order_crew(engine)
		if unit.siege_engine == engine:
			free -= 1


## "Mit Technikern besetzen" (crew tab button, user spec 2026-12-07): the tribe's
## free technicians near its OWN vehicle swap places with the non-technician crew
## and fill free slots (CrewedVehicle.crew_with_technicians; refused in combat).
## Returns the number of technicians sent.
func order_crew_technicians(tribe: Tribe, vehicle: CrewedVehicle) -> int:
	if tribe == null or vehicle == null or not is_instance_valid(vehicle) \
			or vehicle.state == Unit.State.DEAD or vehicle.tribe_id != tribe.id:
		return 0
	return vehicle.crew_with_technicians()


## "Techniker aussteigen" (steam tanks, user spec 2026-12-20 night): the whole crew
## steps out of the hull. Returns how many left.
func order_tank_dismount(tribe: Tribe, tank: SteamTank) -> int:
	if tribe == null or tank == null or not is_instance_valid(tank) \
			or tank.state == Unit.State.DEAD or tank.tribe_id != tribe.id:
		return 0
	return tank.dismount_crew()


## Assault order on an enemy building (7f siege bombardment + 7g melee storm /
## fireball siege): every unit type acts on it — melee units storm the entrance,
## firewarriors bombard, siege engines lob shots, braves storm on this explicit
## order. Own units and own-tribe targets are skipped — EXCEPT a siege engine
## sent against its OWN building while enemy raiders demolish it (anti-raider
## bombardment; the engine's order_attack_building enforces the raider rule).
func order_attack_building(units: Array[Unit], building: Building) -> void:
	if building == null or not is_instance_valid(building) or building.health <= 0:
		return
	for unit in units:
		if unit == null or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit.tribe_id == building.tribe_id \
				and not (unit is CrewedVehicle and building.has_raiders()):
			continue
		unit.order_attack_building(building)


## Assigns braves to a workshop's standing worker crew (max 3; the wharf takes
## technicians only, Workshop.accepts_worker); everyone else just walks there. The workshop ignores braves once its crew is full.
func order_workshop(units: Array[Unit], workshop: Workshop) -> void:
	if workshop == null or not is_instance_valid(workshop) or not workshop.is_usable():
		return
	var movers: Array[Unit] = []
	# A FULL Sägewerk (user spec 2026-12-20 spät): braves carry its boards out to
	# where it delivers them (Sawmill.board_drop_point) instead of joining. Since
	# 2026-12-21 (user report: "Rechtsklick zum Abholen klappt nicht") also with
	# fewer boards in the store: every brave that gets no free worker slot carries.
	var mill: Sawmill = workshop as Sawmill
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if not (unit is Brave) or unit.tribe_id != workshop.tribe_id:
			movers.append(unit)
			continue
		var brave: Brave = unit as Brave
		if brave in workshop.occupants:
			continue   # already on the crew
		if mill != null and mill.stored_boards() > 0 \
				and (mill.store_full() or not mill.has_free_slot_for(brave)) \
				and brave.order_board_haul(mill):
			continue
		if workshop.accepts_worker(brave):
			brave.order_workshop(workshop)
			if brave.job == workshop:
				continue
		# No slot left (2026-12-21): carry stock wood to it while it is short.
		if brave.order_supply_wood(workshop):
			continue
		movers.append(unit)
	if not movers.is_empty():
		order_move(movers, workshop.center_world())


## Sends braves to haul a wood depot's stock to the nearest other depot;
## non-braves just walk there. Without a second depot the braves plain-move.
func order_depot_haul(units: Array[Unit], depot: WoodDepot) -> void:
	if depot == null or not is_instance_valid(depot) or not depot.is_usable():
		return
	var movers: Array[Unit] = []
	for unit in units:
		if unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == depot.tribe_id:
			(unit as Brave).order_depot_haul(depot)
		else:
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, depot.center_world())


## Drop order for braves that HOLD wood (10h): the second right-click says where the
## load goes. Returns how many braves took it — 0 means nobody was holding wood, and
## the UI must then treat the click as a normal command.
func order_drop_wood(units: Array[Unit], point: Vector3,
		into: Building = null) -> int:
	var assigned: int = 0
	for unit in units:
		if unit == null or not is_instance_valid(unit) or unit.state == Unit.State.DEAD:
			continue
		if not _unit_active(unit) or not (unit is Brave):
			continue
		if (unit as Brave).order_drop_wood(point, into):
			assigned += 1
	return assigned


## True while any of `units` holds wood waiting for a drop order — the UI asks this
## BEFORE dispatching a right-click, so the drop branch wins over move/attack.
func any_holds_wood_for_drop(units: Array[Unit]) -> bool:
	for unit in units:
		if is_instance_valid(unit) and unit is Brave 				and (unit as Brave).holds_wood_for_drop():
			return true
	return false


## Braves carry wood to ONE specific own building (AI wood logistics, 10g Teil 4):
## they source it from the nearest rack, else a ground pile, else a tree, and drop it
## at the target's delivery point, where the target absorbs it.
##
## NON-BRAVES ARE IGNORED ENTIRELY — marching a warrior to a rack only strands it
## (same rule as order_chop_area, deliberately different from order_build).
##
## AI-INTERNAL: no UI caller, by explicit user decision. The architecture rule is
## still satisfied because the AI goes through this command; nothing in scripts/ui/
## may call it. The player gets supply carriers only INDIRECTLY (2026-12-21): braves
## of a right-click on a site, upgrade, repair or workshop that find every worker
## slot taken carry wood to it instead (order_build/_repair/_upgrade/_workshop).
## Returns the number of braves put on the job.
func order_supply_wood(units: Array[Unit], target: Building, source: Callable = Callable()) -> int:
	if target == null or not is_instance_valid(target) or target.health <= 0:
		return 0
	var assigned: int = 0
	for unit in units:
		if unit == null or not is_instance_valid(unit) or unit.state == Unit.State.DEAD:
			continue
		if not _unit_active(unit) or not (unit is Brave):
			continue
		if unit.tribe_id != target.tribe_id:
			continue
		if not target.worker_can_reach(unit.position):
			continue
		if (unit as Brave).order_supply_wood(target, source):
			assigned += 1
	return assigned


## Sets an own building's rally point, snapped to a walkable cell (phase 10g).
##
## The AI needs this because writing building.rally_point directly would bypass
## the only-mutation-API rule. Two callers: the hut rallies that route fresh
## braves into a training queue (Hut._spawn_brave -> rally_training_building) and
## the workshop muster point for finished vehicles.
##
## The UI still assigns rally points directly in SelectionManager._set_rally —
## it already has a terrain raycast hit, so it needs no snapping. Migrating it
## onto this command is a UI change and deliberately out of scope here.
##
## A target ON one of the tribe's own buildings is kept EXACTLY. That is not a
## nicety, it is the whole point of the hut rallies: rally_training_building()
## matches the rally cell against the camp's footprint_rect, and a footprint is
## SOLID in the NavGrid — snapping to the nearest walkable cell would push the
## point just outside the camp and silently break the routing.
func set_rally_point(tribe: Tribe, building: Building, target: Vector3) -> bool:
	if not _tribe_active(tribe) or building == null or not is_instance_valid(building):
		return false
	if building.tribe_id != tribe.id or building.health <= 0:
		return false
	var point: Vector3 = target
	if nav_grid != null and not _on_own_building(tribe, target):
		var cell: Vector2i = nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(target))
		if cell.x < 0:
			return false
		point = nav_grid.cell_to_world(cell)
	building.rally_point = point
	return true


## True when `pos` lies on an own building's footprint (see set_rally_point).
func _on_own_building(tribe: Tribe, pos: Vector3) -> bool:
	var c: Vector2i = Vector2i(
		int(floor(pos.x / TerrainData.CELL_SIZE)),
		int(floor(pos.z / TerrainData.CELL_SIZE)))
	for b in tribe.buildings:
		if is_instance_valid(b) and Rect2i(b.cell, b.footprint).has_point(c):
			return true
	return false


## Garrisons an own watchtower with the selected combat units / shaman (phase
## 7h): each walks to the entrance and enters up to the 2 crew slots; braves and
## overflow units are ignored. The tower validates tribe/capacity/usability.
func order_garrison(units: Array[Unit], tower: Watchtower) -> void:
	if tower == null or not is_instance_valid(tower) or not tower.is_usable():
		return
	for unit in units:
		if unit == null or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit.tribe_id != tower.tribe_id or not unit.can_garrison():
			continue
		unit.order_garrison(tower)


## Braves man a hut as production crew (phase 7i); non-braves just move there.
## Player-only path (right-click): manual manning pins the hut's crew size
## until the growth slider moves (Hut.manual_crew_override).
func order_man_hut(units: Array[Unit], hut: Hut) -> void:
	if hut == null or not is_instance_valid(hut) or not hut.is_usable():
		return
	var movers: Array[Unit] = []
	for unit in units:
		if unit == null or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit is Brave and unit.tribe_id == hut.tribe_id:
			(unit as Brave).order_man_hut(hut, true)
		else:
			movers.append(unit)
	if not movers.is_empty():
		order_move(movers, hut.center_world())


## Right-click attack: selected units melee the clicked enemy. Units distribute
## intelligently — if the ordered target is already at its 3-attacker limit, a
## unit picks another free enemy near it instead of piling on a fourth.
## Right-click on an animal (plans/10p stage 3, user spec 2026-12-21): braves hunt it and
## bring the prey home, every other unit with an attack kills it (no meat). Units that
## take no such order (Unit.can_hunt_animals) are skipped. Returns how many took it.
## `follow_herd` false: a brave whose quarry someone else killed stops instead of taking
## the next of the herd (the AI spares the herds, AIController._tick_hunt).
func order_attack_animal(units: Array[Unit], a: Animal, follow_herd: bool = true) -> int:
	if a == null or not a.is_alive() or a.is_corpse():
		return 0
	var n: int = 0
	for unit in units:
		if unit == null or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit.order_attack_animal(a):
			if unit is Brave:
				(unit as Brave).hunt_follow_herd = follow_herd
			n += 1
	return n


func order_attack(units: Array[Unit], enemy: Unit) -> void:
	if enemy == null or not is_instance_valid(enemy) or enemy.state == Unit.State.DEAD:
		return
	# Vehicles are not targetable directly — only their crew. Exception: any
	# manned enemy VEHICLE may be ordered as a target (user spec 2026-12-11:
	# catapults and fire rams aim at the vehicle itself — the catapult also at
	# an airship hull —, the flak takes its crew); each unit's
	# _begin_attack/_may_target_vehicle filters who actually engages.
	# A NEUTRAL vehicle (nobody serving aboard) is no target for anyone (2026-09-06).
	if not enemy.is_targetable() \
			and not (enemy is CrewedVehicle and enemy.auto_attackable()):
		return
	for unit in units:
		if unit == null or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or not _unit_active(unit):
			continue
		if unit.tribe_id == enemy.tribe_id:
			continue   # never attack own tribe
		# A golem goes for the airship itself — clicked on the ship or on one of its deck passengers
		# (user report 2026-11-19: she took the passenger for a unit on the ground and never struck the ship).
		if unit is Golem:
			var ship: Airship = enemy as Airship if enemy is Airship else Golem.airship_of_rider(enemy)
			if ship != null:
				(unit as Golem).order_attack_airship(ship)
				continue
		var target: Unit = enemy
		# Fire ram and flak cannot touch an airship at all — neither the hull nor
		# its deck crew (user spec 2026-12-11).
		if (unit is FireRam or unit is CrossbowFlak) \
				and (enemy is Airship or enemy.rides_airborne()):
			continue
		# Ground vehicle target: vehicles that may aim at it keep it (catapult,
		# fire ram); the flak takes it too and turns it into its crew itself
		# (CrossbowFlak.order_attack, crew member after crew member). Everyone
		# else goes for the nearest crew member — the machine takes no damage.
		if enemy is CrewedVehicle and not (enemy is Airship) \
				and not (enemy as CrewedVehicle).has_hull_health():
			if not unit._may_target_vehicle(enemy) and not (unit is CrossbowFlak):
				if unit is CrewedVehicle:
					continue   # e.g. an airship: its deck crew picks its own targets
				var member: Unit = (enemy as CrewedVehicle).nearest_crew_target(
					unit.position, unit.tribe_id)
				if member == null:
					continue
				target = member
		# Airship target: only units that may aim at the hull (catapults) keep
		# it; everyone else is redirected onto the ship's boarded crew — the
		# firewarrior shoots the passengers out one by one (user spec).
		elif enemy is Airship and not unit._may_target_vehicle(enemy):
			var member: Unit = _nearest_airship_crew(enemy as Airship, unit)
			if member == null:
				continue   # nothing a non-catapult can do against an empty hull
			target = member
		# Ranged units (firewarriors) all fire at the ordered target — the
		# 3-attacker melee cap and its redistribution only apply to brawlers.
		elif not unit._is_ranged() \
				and enemy.active_melee_attacker_count() >= enemy.max_melee_attackers():
			var alt: Unit = _nearest_free_enemy_near(enemy, unit)
			if alt != null:
				target = alt
		unit.order_attack(target)


## Nearest boarded crew member of `ship` that `unit` may attack (ranged only —
## deck passengers are airborne and out of melee reach).
func _nearest_airship_crew(ship: Airship, unit: Unit) -> Unit:
	if not unit._is_ranged():
		return null
	var best: Unit = null
	var best_d: float = INF
	for m in ship.crew:
		if m == null or not is_instance_valid(m) or m.state == Unit.State.DEAD \
				or not m.siege_boarded or not m.is_targetable():
			continue
		var d: float = Vector2(unit.position.x - m.position.x,
			unit.position.z - m.position.z).length()
		if d < best_d:
			best_d = d
			best = m
	return best


## Nearest enemy (other than `avoid`) of `unit` that still has a free melee slot,
## searched around `avoid`. Uses the unit manager's spatial hash.
func _nearest_free_enemy_near(avoid: Unit, unit: Unit) -> Unit:
	if unit_manager == null:
		return null
	var flat: Vector2 = Vector2(unit.position.x, unit.position.z)
	var best: Unit = null
	var best_dist: float = INF
	for u in unit_manager.get_units_in_radius(avoid.position, Unit.AGGRO_RADIUS):
		if u == avoid or u == unit or u.state == Unit.State.DEAD:
			continue
		if u.tribe_id == unit.tribe_id or not u.is_targetable():
			continue   # never redistribute onto a vehicle/garrisoned crew
		if u.active_melee_attacker_count() >= u.max_melee_attackers():
			continue
		var d: float = Vector2(u.position.x, u.position.z).distance_to(flat)
		if d < best_dist:
			best_dist = d
			best = u
	return best


## Offset for the index-th unit when assembling into 6-member groups around a
## point (used by buildings so newly produced units gather in packs at the
## rally point instead of standing around at random). Same ring layout as
## order_move.
static func group_slot_offset(index: int) -> Vector3:
	var group: int = index / GROUP_SIZE
	var member: int = index % GROUP_SIZE
	var group_scale: float = GROUP_SPACING / FORMATION_SPACING
	return formation_offset(group) * group_scale + MEMBER_OFFSETS[member]


static func formation_offset(index: int) -> Vector3:
	if index == 0:
		return Vector3.ZERO
	var ring: int = 1
	var ring_count: int = 6
	var i: int = index - 1
	while i >= ring_count:
		i -= ring_count
		ring += 1
		ring_count += 6
	var angle: float = TAU * float(i) / float(ring_count)
	var radius: float = FORMATION_SPACING * float(ring)
	return Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
