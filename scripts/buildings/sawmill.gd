class_name Sawmill extends Workshop

## Sägewerk (Paket 2, user spec 2026-12-20): saws BOARDS out of wood. Follows the
## training hall (Tribe.BUILDING_PREREQUISITES), costs 12 wood and has four worker
## slots for braves.
##
## Worker model = the workshop's (housed inside, they step out to fetch stock wood
## to the entrance), production model of its own:
##   * one board takes SAWMILL_WOOD_PER_BOARD wood from the entrance piles and
##     SAWMILL_WORK_PER_BOARD worker-seconds of the workers inside (4 workers: 5 s);
##   * the workers keep SAWMILL_STOCK_WOOD wood bunkered at the entrance. While a
##     board is being sawn, spare workers already fetch the next wood (one always
##     stays at the saw), so a crew of four saws without pauses when wood is near;
##   * finished boards go into the board store: real WoodPile objects on fixed
##     slots inside the footprint (like the Holzstation's rack), at most
##     SAWMILL_BOARD_STORAGE boards. Full store = the saw stops. Workers of board
##     buildings fetch from these piles like from any pile (Brave._board_pile_near);
##     fire burns them, the tornado whirls them up.
##   * "Sägen an/aus" is the building's `paused` switch (the crew tab button): off,
##     nothing is sawn and no wood is fetched.
## Destroyed, the store stays lying around as normal piles.
##
## Inherits from Workshop for the worker slots, housing, fetch dispatch and the
## crew UI; the vehicle parts (product kinds, the engine at the exit, auto crew)
## are never used — product_kinds() is empty.

const SAWMILL_WOOD_COST: int = Balance.SAWMILL_WOOD_COST
const SAWMILL_FOOTPRINT_CELLS: Vector2i = Balance.SAWMILL_FOOTPRINT
const SAWMILL_MAX_HEALTH: int = Balance.SAWMILL_HP
const BOARD_STORAGE: int = Balance.SAWMILL_BOARD_STORAGE
## Board-store pile slots in the LOCAL frame (x right, z towards the entrance;
## rotated with the orientation): on top of the model's board stack at the front
## left of the hall (tools/gebaeude/modelle/saegewerk.py SX/SY, scaled by S = 1.15 and
## shifted with the 7x7 model: x -3.0..-2.1, z -0.6..1.0).
const BOARD_SLOTS: Array[Vector2] = [
	Vector2(-2.32, 0.64), Vector2(-2.78, 0.64), Vector2(-2.32, -0.22), Vector2(-2.78, -0.22),
]
## The store piles lie ON the model's stack (its top board at 0.47 m).
const BOARD_STACK_TOP: float = 0.47
const SLOT_TAKEN_RADIUS: float = 0.1

## Board-store piles (untyped: consumed/burnt piles may be freed).
var _board_piles: Array = []
## The store filled up: one worker carries it out until it is empty (user spec
## 2026-12-20 spät). Saved (game_snapshot "emptying").
var emptying: bool = false
## The worker doing it (untyped: may be freed).
var _board_hauler = null
var _pile_recheck_timer: float = 0.0


func _init() -> void:
	wood_cost = SAWMILL_WOOD_COST
	footprint = SAWMILL_FOOTPRINT_CELLS
	max_health = SAWMILL_MAX_HEALTH
	health = SAWMILL_MAX_HEALTH
	current_product = &"boards"


## The moving saw and the visible worker (purely visual, see SawmillLook).
func _ready() -> void:
	super._ready()
	var look: SawmillLook = SawmillLook.new()
	look.name = "Look"
	look.sawmill = self
	add_child(look)


func display_name() -> String:
	return "Sägewerk"


func asset_kind() -> StringName:
	return &"sawmill"


# --- Workshop hooks ---------------------------------------------------------------------

func product_kinds() -> Array[StringName]:
	return []


func product_kind() -> StringName:
	return &"boards"


func pick_product() -> StringName:
	return &"boards"


func kind_open(_kind: StringName) -> bool:
	return not paused and not store_full()


func product_wood() -> int:
	return Balance.SAWMILL_WOOD_PER_BOARD


func work_per_product() -> float:
	return Balance.SAWMILL_WORK_PER_BOARD


func worker_slots() -> int:
	return Balance.SAWMILL_WORKER_SLOTS


func stock_target() -> int:
	return Balance.SAWMILL_STOCK_WOOD


## A depot belongs to the tribe even when it stands right at another shop's
## entrance. This applies both to direct consumption and to workers fetching logs.
func pile_reserved_by_peer(pile: WoodPile) -> bool:
	if not super.pile_reserved_by_peer(pile):
		return false
	if pile.clickable:
		return true
	var depot: WoodDepot = _depot_at(pile.position)
	return depot == null or pile not in depot._stock_piles


func product_cap_reached() -> bool:
	return store_full()


## Workers out of the hall fetch while the saw has use for more wood — also while
## a board is being sawn (the workshop only fetches between products).
func wants_outside_fetch() -> bool:
	return not paused and not store_full() and wants_more_stock_wood()


func can_start_production() -> bool:
	return is_usable() and not paused and not store_full() \
		and stock_wood() >= product_wood()


# --- Board store ------------------------------------------------------------------------

func _prune_boards() -> void:
	var kept: Array = []
	for pile in _board_piles:
		if is_instance_valid(pile) and not pile.is_empty():
			kept.append(pile)
	_board_piles = kept


func stored_boards() -> int:
	_prune_boards()
	var total: int = 0
	for pile in _board_piles:
		total += pile.boards
	return total


func store_full() -> bool:
	return stored_boards() >= BOARD_STORAGE


## Puts `amount` boards into the store; returns how many fit.
func store_boards(amount: int) -> int:
	if wood_pile_manager == null or amount <= 0:
		return 0
	_prune_boards()
	var room: int = BOARD_STORAGE - stored_boards()
	amount = mini(amount, room)
	var stored: int = 0
	for pile in _board_piles:
		if amount <= 0:
			break
		var put: int = wood_pile_manager.add_to_pile(pile, amount, true)
		stored += put
		amount -= put
	while amount > 0 and _board_piles.size() < BOARD_SLOTS.size():
		var pile: WoodPile = wood_pile_manager.create_pile_at(_slot_world(_free_slot()), false)
		pile.no_merge = true
		pile.position.y += BOARD_STACK_TOP
		_board_piles.append(pile)
		var put: int = wood_pile_manager.add_to_pile(pile, amount, true)
		stored += put
		amount -= put
	return stored


func _free_slot() -> int:
	for i in range(BOARD_SLOTS.size()):
		var at: Vector3 = _slot_world(i)
		var taken: bool = false
		for pile in _board_piles:
			var d: Vector3 = (pile as WoodPile).position - at
			if Vector2(d.x, d.z).length() < SLOT_TAKEN_RADIUS:
				taken = true
				break
		if not taken:
			return i
	return _board_piles.size() % BOARD_SLOTS.size()


## World position of a store slot (the local offset turned with the orientation,
## like the model: _mesh_root.rotation.y = orientation * PI/2).
func _slot_world(index: int) -> Vector3:
	var local: Vector2 = BOARD_SLOTS[index % BOARD_SLOTS.size()]
	var off: Vector3 = Vector3(local.x, 0.0, local.y).rotated(Vector3.UP,
		float(orientation) * PI * 0.5)
	var c: Vector3 = center_world()
	return Vector3(c.x + off.x, c.y, c.z + off.z)


## Takes up to `want` boards out of the store (a hauler's load).
func take_boards(want: int) -> int:
	if wood_pile_manager == null or want <= 0:
		return 0
	_prune_boards()
	var got: int = 0
	for pile in _board_piles.duplicate():
		if got >= want:
			break
		got += wood_pile_manager.take_from_pile(pile, want - got, true)
	_prune_boards()
	return got


# --- Board delivery (user spec 2026-12-20 spät) ---------------------------------------
## Where hauled boards go: the rally point if the player set one; otherwise the
## nearest wood depot with room or ground pile within SAWMILL_BOARD_HAUL_RANGE of the
## entrance (not our own store, not the wood stock at our entrance); otherwise a spot
## SAWMILL_FRONT_DROP in front of the entrance. The rally marker shows it.

func board_drop_point() -> Vector3:
	if rally_set():
		return rally_point
	var target = board_drop_target()
	if target is WoodDepot:
		return (target as WoodDepot).delivery_point()
	if target is WoodPile:
		return (target as WoodPile).position
	return front_drop_point()


## The depot or pile the boards go to (null: rally point or the front spot).
func board_drop_target():
	if rally_set():
		return _depot_at(rally_point)
	var from: Vector3 = delivery_point()
	var best = null
	var best_d: float = Balance.SAWMILL_BOARD_HAUL_RANGE
	if unit_manager != null and unit_manager.building_manager != null and tribe != null:
		for b in unit_manager.building_manager.buildings:
			if not (b is WoodDepot) or b.tribe != tribe or not b.is_usable():
				continue
			if (b as WoodDepot).storage_left() <= 0:
				continue
			var d: float = _flat(from, (b as WoodDepot).delivery_point())
			if d < best_d:
				best_d = d
				best = b
	if wood_pile_manager != null:
		for pile in wood_pile_manager.piles_in_radius(from, best_d):
			if pile in _board_piles or pile.no_merge or pile.is_burning():
				continue
			var d: float = _flat(from, pile.position)
			if d <= ABSORB_RADIUS or d >= best_d:
				continue   # our own wood stock at the entrance, or farther
			best_d = d
			best = pile
	return best


## True once the player moved the rally point away from its default at the door
## (BuildingManager._default_rally_point).
func rally_set() -> bool:
	return rally_point != Vector3.ZERO and _flat(rally_point, delivery_point()) > 1.5


func _depot_at(point: Vector3) -> WoodDepot:
	if unit_manager == null or unit_manager.building_manager == null:
		return null
	for b in unit_manager.building_manager.buildings:
		if b is WoodDepot and b.tribe == tribe and b.is_usable() \
				and b.footprint_rect().has_point(Vector2i(int(floor(point.x / TerrainData.CELL_SIZE)),
					int(floor(point.z / TerrainData.CELL_SIZE)))):
			return b as WoodDepot
	return null


## SAWMILL_FRONT_DROP in front of the entrance (out along the orientation), on a
## walkable cell.
func front_drop_point() -> Vector3:
	var out: Vector3 = Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, float(orientation) * PI * 0.5)
	var p: Vector3 = delivery_point() + out * Balance.SAWMILL_FRONT_DROP
	if nav_grid != null:
		var cell: Vector2i = nav_grid.world_to_cell(p)
		if not nav_grid.is_cell_walkable(cell):
			var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
			if near.x >= 0:
				p = nav_grid.cell_to_world(near)
	if terrain_data != null:
		p.y = terrain_data.get_height(p.x, p.z)
	return p


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func rally_marker_point() -> Vector3:
	return board_drop_point() if is_usable() else rally_point


## True when `brave` (one of our workers, outside) should carry boards out now:
## the store is being emptied and nobody else does it.
func wants_board_hauler(brave) -> bool:
	if not emptying or stored_boards() <= 0:
		return false
	if _board_hauler != null and is_instance_valid(_board_hauler) and _board_hauler != brave \
			and _board_hauler.board_haul_mill() == self:
		return false
	_board_hauler = brave
	return true


## A full store starts the emptying: one housed worker steps out for it (the rest
## keeps sawing). Ends when the store is empty.
func _tick_emptying() -> void:
	if emptying and stored_boards() <= 0:
		emptying = false
	if not emptying and store_full():
		emptying = true
	if not emptying:
		return
	if _board_hauler != null and is_instance_valid(_board_hauler) \
			and _board_hauler.board_haul_mill() == self:
		return
	_board_hauler = null
	for b in occupants:
		if is_instance_valid(b) and not b.workshop_inside and b.board_haul_mill() == self:
			_board_hauler = b   # already out on it (e.g. after loading a game)
			return
	for b in occupants.duplicate():
		if is_instance_valid(b) and b.workshop_inside and b.can_gather_wood():
			_board_hauler = b
			_return_to_world(b)
			b.begin_workshop_fetch()   # re-chooses: Brave._choose_job_task hauls
			return


# --- Production -------------------------------------------------------------------------

func _tick_active(delta: float) -> void:
	_prune_occupants()
	if wood_stalled:
		_wood_recheck_timer -= delta
		_pile_recheck_timer -= delta
		if _wood_recheck_timer <= 0.0:
			wood_stalled = false
		elif _pile_recheck_timer <= 0.0:
			# New piles can appear well before the normal 30 s tree retry.
			# Check once per second without sending the crew out empty-handed.
			_pile_recheck_timer = 1.0
			if wants_outside_fetch():
				for b in occupants:
					if b.workshop_inside:
						wood_stalled = b.best_safe_pile() == null
						break
	# Every slot emptied mid-board: the board and its wood are lost (workshop rule).
	if production_active and occupants.is_empty():
		production_active = false
		work_done = 0.0
	var inside: int = inside_count()
	if production_active:
		if inside > 0:
			work_done += float(inside) * delta * work_speed()
			if work_done >= work_per_product():
				_finish_board()
	if not production_active and inside >= 1 and can_start_production():
		_start_board()
	_tick_emptying()
	_dispatch_fetchers()


## Takes one board's wood from OUR entrance piles and starts sawing.
func _start_board() -> void:
	if wood_pile_manager == null:
		return
	var need: int = product_wood()
	var taken: int = 0
	for pile in _available_stock_piles():
		if taken >= need:
			break
		taken += wood_pile_manager.take_from_pile(pile, need - taken)
	if taken < need:
		if taken > 0:
			wood_pile_manager.deposit(delivery_point(), taken)
		return
	production_active = true
	work_done = 0.0


func _finish_board() -> void:
	production_active = false
	work_done = 0.0
	last_product = &"boards"
	if store_boards(1) < 1 and wood_pile_manager != null:
		wood_pile_manager.deposit(delivery_point(), 1, true)   # (store full meanwhile)


## Sends housed workers out for wood while the stock (with what is already on its
## way) is short. Sawing keeps one worker at the saw; idle, everybody may go.
func _dispatch_fetchers() -> void:
	if wood_stalled or not wants_outside_fetch():
		return
	var keep: int = 1 if production_active else 0
	for b in occupants.duplicate():
		if not wants_more_stock_wood() or inside_count() <= keep:
			return
		if is_instance_valid(b) and b.workshop_inside:
			_dispatch_fetch(b)
			# Count it as incoming right away: one worker brings a full load.
			if _fetch_covered():
				return


## True once the workers already outside bring enough for the stock target.
func _fetch_covered() -> bool:
	var outside: int = 0
	for b in occupants:
		if is_instance_valid(b) and not b.workshop_inside:
			outside += Brave.CARRY_CAPACITY   # every worker out brings a full load
	return stock_wood() + outside >= stock_target()


func is_working() -> bool:
	return production_active and inside_count() > 0


## Destroyed: the board store keeps lying around as normal, clickable piles — on
## the ground (they lay on the model's stack, which falls with the building).
func destroy() -> void:
	for pile in _board_piles:
		if is_instance_valid(pile):
			pile.no_merge = false
			if terrain_data != null:
				pile.position.y = terrain_data.get_height(pile.position.x, pile.position.z)
			pile.make_clickable()
	_board_piles.clear()
	super.destroy()


func returns_material_on_destroy() -> bool:
	return true


# --- Visuals ------------------------------------------------------------------------------
## Model: assets/models/buildings/sawmill.glb from tools/gebaeude (steam engine
## driving a frame saw). Without it the inherited workshop hall stands in.
