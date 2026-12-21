class_name WoodPileManager extends Node

## Registry for all wood piles (child of Main). Deposit/take API for braves
## and construction sites; emits Events.stockpile_changed with the total wood
## lying around (shown in the HUD — there is no tribe wood stock).
##
## Bretter (Paket 2, 2026-12-20): piles hold wood and boards mixed. Every API
## that moves or counts pieces takes an optional `boards` flag (false = wood,
## the old behaviour); without it nothing changed for the wood paths.

const PILE_SCENE: PackedScene = preload("res://scenes/wood_pile.tscn")
## A deposit merges into an existing pile within this radius (if it has space).
const MERGE_RADIUS: float = 2.5
## Radius of the white confirmation ring around a pile (TreeMarkRenderer); the fell
## rectangle collects a pile whose ring touches it (area_piles ring_touch).
const RING_RADIUS: float = 0.8

var terrain_data: TerrainData = null
var piles: Array[WoodPile] = []


func setup(p_terrain_data: TerrainData) -> void:
	terrain_data = p_terrain_data


## In-game driver: advances burning piles. Tests drive tick() manually.
func _physics_process(delta: float) -> void:
	tick(delta)


## Burns down ignited piles and removes the spent ones. Snapshot iteration so a
## removed pile does not skip entries.
func tick(delta: float) -> void:
	var changed: bool = false
	for pile in piles.duplicate():
		if not is_instance_valid(pile) or not pile.is_burning():
			continue
		if pile.burn_tick(delta):
			remove_pile(pile)
			changed = true
	if changed:
		_emit_total()


## Ignites every pile within `radius` (world XZ) — fire spells and lava call it.
## Returns how many piles were freshly set alight.
func ignite_in_radius(pos: Vector3, radius: float) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var count: int = 0
	for pile in piles:
		if not is_instance_valid(pile) or pile.is_burning():
			continue
		if Vector2(pile.position.x, pile.position.z).distance_to(flat) <= radius:
			pile.ignite()
			count += 1
	return count


## Piles whose position lies within `radius` (world XZ) of pos (snapshot copy).
func piles_in_radius(pos: Vector3, radius: float) -> Array[WoodPile]:
	var result: Array[WoodPile] = []
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles:
		if is_instance_valid(pile) \
				and Vector2(pile.position.x, pile.position.z).distance_to(flat) <= radius:
			result.append(pile)
	return result


## Piles inside a harvest area (rectangle + optional quad — the same shape the
## fell order uses, see TreeManager.point_in_area). Burning and empty piles are
## skipped; a burning pile is about to be gone.
##
## Added in 10g: the fell rectangle (key B) treats lying wood as a wood source
## too, so a cleared battlefield can be swept up in one order.
func area_piles(area: Rect2,
		poly: PackedVector2Array = PackedVector2Array(),
		ring_touch: bool = false) -> Array[WoodPile]:
	var result: Array[WoodPile] = []
	var margin: float = RING_RADIUS if ring_touch else 0.0
	for pile in piles:
		if not is_instance_valid(pile) or pile.amount <= 0 or pile.is_burning():
			continue   # (wood only: the fell order sweeps up logs, boards stay)
		if TreeManager.point_in_area(Vector2(pile.position.x, pile.position.z), area, poly,
				margin):
			result.append(pile)
	return result


## Removes a pile from the registry and frees it (does not emit on its own —
## callers batch the emit).
func remove_pile(pile: WoodPile) -> void:
	if not (pile in piles):
		return
	piles.erase(pile)
	if pile.is_inside_tree():
		pile.queue_free()
	else:
		pile.free()


## True when the sea covers this spot (phase 10a: water is defined by the sea
## level alone — there is no modelled depth).
func is_flooded(pos: Vector3) -> bool:
	return terrain_data != null \
		and terrain_data.get_height(pos.x, pos.z) <= TerrainData.SEA_LEVEL + Unit.WATER_EPS


## Sinks every pile inside `rect` that the sea now covers and returns how many
## were lost. Called after a terrain deformation — flooded wood goes under with
## everything else instead of bobbing on the surface.
func remove_flooded(rect: Rect2i) -> int:
	if terrain_data == null:
		return 0
	var lost: int = 0
	for pile in piles.duplicate():
		if not is_instance_valid(pile):
			continue
		var c: Vector2i = Vector2i(
			int(floor(pile.position.x / TerrainData.CELL_SIZE)),
			int(floor(pile.position.z / TerrainData.CELL_SIZE)))
		if not rect.has_point(c) or not is_flooded(pile.position):
			continue
		remove_pile(pile)
		lost += 1
	if lost > 0:
		_emit_total()
	return lost


func total_wood() -> int:
	var total: int = 0
	for pile in piles:
		total += pile.amount
	return total


func total_boards() -> int:
	var total: int = 0
	for pile in piles:
		total += pile.boards
	return total


## Drops wood (or boards) on the ground at pos: fills nearby piles first, creates
## new piles (max 5 pieces each) for the rest. Wood dropped INTO the sea is lost — a
## drowning carrier, a wreck's refund or tornado debris must never leave a pile
## floating on the water (phase 10a).
func deposit(pos: Vector3, amount: int, boards: bool = false) -> void:
	if is_flooded(pos):
		return
	while amount > 0:
		var pile: WoodPile = _pile_with_space_near(pos)
		if pile == null:
			pile = _create_pile(pos)
		var put: int = mini(pile.space_left(), amount)
		pile.set_count(boards, pile.count_of(boards) + put)
		amount -= put
	_emit_total()


## Takes up to `want` wood from all piles within radius around pos; returns
## how much was actually taken. Empty piles are removed.
func take_from_radius(pos: Vector3, radius: float, want: int,
		boards: bool = false) -> int:
	if want <= 0:
		return 0
	var taken: int = 0
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles.duplicate():
		if taken >= want:
			break
		if Vector2(pile.position.x, pile.position.z).distance_to(flat) > radius:
			continue
		taken += _drain(pile, want - taken, boards)
	if taken > 0:
		_emit_total()
	return taken


## Creates a registered pile EXACTLY at pos (no merge, no offset) — the wood
## depot arranges its stock piles on fixed slots itself.
func create_pile_at(pos: Vector3, p_clickable: bool = true) -> WoodPile:
	var pile: WoodPile = PILE_SCENE.instantiate() as WoodPile
	pile.clickable = p_clickable
	pile.position = pos
	if terrain_data != null:
		pile.position.y = terrain_data.get_height(pos.x, pos.z)
	add_child(pile)
	piles.append(pile)
	return pile


## Adds up to `amount` wood into one specific pile; returns how much fit.
func add_to_pile(pile: WoodPile, amount: int, boards: bool = false) -> int:
	if pile == null or not is_instance_valid(pile) or amount <= 0:
		return 0
	var put: int = mini(pile.space_left(), amount)
	if put > 0:
		pile.set_count(boards, pile.count_of(boards) + put)
		_emit_total()
	return put


## Takes up to `want` wood from one specific pile.
func take_from_pile(pile: WoodPile, want: int, boards: bool = false) -> int:
	if pile == null or not is_instance_valid(pile) or want <= 0:
		return 0
	var taken: int = _drain(pile, want, boards)
	if taken > 0:
		_emit_total()
	return taken


## Nearest non-empty pile that is NOT within exclude_radius of exclude_pos
## (piles that close to a site get absorbed automatically — hauling them is
## pointless). Pass exclude_radius 0.0 to search all piles. With a
## within_radius > 0, only piles within that range of within_pos count —
## workers must not trek across the island (or into an enemy base) for wood.
## `boards` looks for piles holding boards instead of wood.
func nearest_pile(pos: Vector3, exclude_pos: Vector3 = Vector3.INF,
		exclude_radius: float = 0.0, within_pos: Vector3 = Vector3.INF,
		within_radius: float = 0.0, boards: bool = false) -> WoodPile:
	var best: WoodPile = null
	var best_dist: float = INF
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles:
		if pile.count_of(boards) <= 0:
			continue
		var pile_flat: Vector2 = Vector2(pile.position.x, pile.position.z)
		if exclude_radius > 0.0 and exclude_pos != Vector3.INF:
			var to_excluded: float = pile_flat.distance_to(
				Vector2(exclude_pos.x, exclude_pos.z))
			if to_excluded <= exclude_radius:
				continue
		if within_radius > 0.0 and within_pos != Vector3.INF:
			var to_center: float = pile_flat.distance_to(
				Vector2(within_pos.x, within_pos.z))
			if to_center > within_radius:
				continue
		var d: float = pile_flat.distance_squared_to(flat)
		if d < best_dist:
			best_dist = d
			best = pile
	return best


func wood_in_radius(pos: Vector3, radius: float, boards: bool = false) -> int:
	var total: int = 0
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles:
		if Vector2(pile.position.x, pile.position.z).distance_to(flat) <= radius:
			total += pile.count_of(boards)
	return total


## Nearest pile with free space within radius around pos (for consolidating
## deliveries onto an existing pile). Null if none.
func pile_with_space_near(pos: Vector3, radius: float) -> WoodPile:
	var best: WoodPile = null
	var best_dist: float = radius * radius
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles:
		if pile.space_left() <= 0 or pile.no_merge:
			continue
		var d: float = Vector2(pile.position.x, pile.position.z).distance_squared_to(flat)
		if d <= best_dist:
			best_dist = d
			best = pile
	return best


## Total wood in piles that lie within radius of ANY of the given positions
## (each pile counted once). Used for the "wood near own buildings" HUD readout.
func wood_near_positions(positions: Array[Vector3], radius: float,
		boards: bool = false) -> int:
	if positions.is_empty():
		return 0
	var r2: float = radius * radius
	var total: int = 0
	for pile in piles:
		if pile.count_of(boards) <= 0:
			continue
		var pf: Vector2 = Vector2(pile.position.x, pile.position.z)
		for p in positions:
			if pf.distance_squared_to(Vector2(p.x, p.z)) <= r2:
				total += pile.count_of(boards)
				break
	return total


# --- Internals -----------------------------------------------------------------------

func _drain(pile: WoodPile, want: int, boards: bool = false) -> int:
	var taken: int = mini(pile.count_of(boards), want)
	pile.set_count(boards, pile.count_of(boards) - taken)
	if pile.is_empty():
		piles.erase(pile)
		if pile.is_inside_tree():
			pile.queue_free()
		else:
			pile.free()
	return taken


func _pile_with_space_near(pos: Vector3) -> WoodPile:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles:
		if pile.space_left() <= 0 or pile.no_merge:
			continue
		if Vector2(pile.position.x, pile.position.z).distance_to(flat) <= MERGE_RADIUS:
			return pile
	return null


func _create_pile(pos: Vector3) -> WoodPile:
	var pile: WoodPile = PILE_SCENE.instantiate() as WoodPile
	# Offset follow-up piles slightly so they do not overlap visually.
	var offset: Vector3 = Vector3.ZERO
	if _pile_at(pos) != null:
		var angle: float = TAU * float(piles.size() % 6) / 6.0
		offset = Vector3(cos(angle), 0.0, sin(angle)) * 0.9
	pile.position = pos + offset
	if terrain_data != null:
		pile.position.y = terrain_data.get_height(pile.position.x, pile.position.z)
	add_child(pile)
	piles.append(pile)
	return pile


func _pile_at(pos: Vector3) -> WoodPile:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for pile in piles:
		if Vector2(pile.position.x, pile.position.z).distance_to(flat) < 0.5:
			return pile
	return null


func _emit_total() -> void:
	if not is_inside_tree():
		return
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.stockpile_changed.emit(total_wood())
		events.boards_changed.emit(total_boards())
