class_name AnimalFarm extends Workshop

## Tierzucht (Natur-Richtung, user spec 2026-12-20 night): raises deer, stags and
## monkeys and turns wood into MEAT. Follows the forester (Tribe.BUILDING_PREREQUISITES),
## costs 25 wood, three worker slots for braves (six, then five until 2026-12-21).
##
## Worker model = the workshop's (housed inside, they step out to fetch wood), production
## like the Sägewerk's:
##   * one meat takes ANIMAL_FARM_WOOD_PER_MEAT wood and ANIMAL_FARM_WORK_PER_MEAT
##     worker-seconds of the workers inside (three workers: 10 s);
##   * the wood store lies in front of the building: up to ANIMAL_FARM_STOCK_WOOD wood on
##     the five pile slots of the model (real WoodPile objects like the Holzstation's;
##     wood the workers drop at the entrance is folded onto the slots);
##   * finished meat goes onto the meat rack, at most ANIMAL_FARM_MEAT_STORAGE pieces,
##     shown by the model's nodes meat_01..meat_10. No separate resource: the tribe
##     takes it from there for the breeding buff (Tribe.tick_meat). Full rack = no work.
##   * "Produktion pausieren" is the building's `paused` switch.
## Destroyed, the wood store stays lying around as normal piles; the meat is lost.

const FARM_WOOD_COST: int = Balance.ANIMAL_FARM_WOOD_COST
const FARM_FOOTPRINT: Vector2i = Balance.ANIMAL_FARM_FOOTPRINT
const FARM_MAX_HEALTH: int = Balance.ANIMAL_FARM_HP
const MEAT_STORAGE: int = Balance.ANIMAL_FARM_MEAT_STORAGE
## Wood pile slots in the LOCAL frame (x right, z towards the entrance; turned with the
## orientation), from tools/gebaeude (Tierzucht): the log store in front of the shed.
const WOOD_SLOTS: Array[Vector2] = [
	Vector2(-0.40, 1.95), Vector2(-1.25, 1.95), Vector2(-2.10, 1.95), Vector2(-2.95, 1.95),
	Vector2(-2.95, 1.25),
]
const SLOT_TAKEN_RADIUS: float = 0.1
const ADOPT_INTERVAL: float = 0.5

## Meat on the rack (0..MEAT_STORAGE).
var meat: int = 0
## Wood-store piles on the slots (untyped: consumed/burnt piles may be freed).
var _slot_piles: Array = []
var _adopt_timer: float = 0.0
var _meat_nodes: Array[Node3D] = []
var _meat_model: Node3D = null
var _meat_shown: int = -1
var _meat_main: Node3D = null


func _init() -> void:
	wood_cost = FARM_WOOD_COST
	footprint = FARM_FOOTPRINT
	max_health = FARM_MAX_HEALTH
	health = FARM_MAX_HEALTH
	current_product = &"meat"


## The grazing, hopping and sleeping animals (purely visual, see AnimalFarmLook).
func _ready() -> void:
	super._ready()
	var look: AnimalFarmLook = AnimalFarmLook.new()
	look.name = "Look"
	look.farm = self
	add_child(look)


func display_name() -> String:
	return "Tierzucht"


func asset_kind() -> StringName:
	return &"animal_farm"


# --- Workshop hooks ---------------------------------------------------------------------

func product_kinds() -> Array[StringName]:
	return []


func product_kind() -> StringName:
	return &"meat"


func pick_product() -> StringName:
	return &"meat"


func kind_open(_kind: StringName) -> bool:
	return not paused and not rack_full()


func product_wood() -> int:
	return Balance.ANIMAL_FARM_WOOD_PER_MEAT


func work_per_product() -> float:
	return Balance.ANIMAL_FARM_WORK_PER_MEAT


func worker_slots() -> int:
	return Balance.ANIMAL_FARM_WORKER_SLOTS


func stock_target() -> int:
	return Balance.ANIMAL_FARM_STOCK_WOOD


func product_cap_reached() -> bool:
	return rack_full()


## Workers fetch while the store has room — also while the animals are being tended.
func wants_outside_fetch() -> bool:
	return not paused and not rack_full() and wants_more_stock_wood()


func can_start_production() -> bool:
	return is_usable() and not paused and not rack_full() \
		and stock_wood() >= product_wood()


## The slot store first, then whatever lies at the entrance (not yet folded in).
func _available_stock_piles() -> Array:
	_prune_slots()
	var out: Array = []
	for pile in _slot_piles:
		if pile.count_of(false) > 0:
			out.append(pile)
	for pile in super._available_stock_piles():
		if not (pile in out):
			out.append(pile)
	return out


# --- Meat rack --------------------------------------------------------------------------

func rack_full() -> bool:
	return meat >= MEAT_STORAGE


## Takes one meat off the rack (Tribe.tick_meat). Returns false when there is none.
func take_meat() -> bool:
	if meat <= 0:
		return false
	meat -= 1
	_refresh_meat()
	return true


# --- Wood store on the slots ------------------------------------------------------------

func _prune_slots() -> void:
	var kept: Array = []
	for pile in _slot_piles:
		if is_instance_valid(pile) and not pile.is_empty():
			kept.append(pile)
	_slot_piles = kept


func stored_wood() -> int:
	_prune_slots()
	var total: int = 0
	for pile in _slot_piles:
		total += pile.count_of(false)
	return total


func _slot_space() -> int:
	_prune_slots()
	var used: int = 0
	for pile in _slot_piles:
		used += pile.total()
	return WOOD_SLOTS.size() * WoodPile.MAX_AMOUNT - used


## Puts `amount` wood onto the slots; returns how much fit.
func _store_wood(amount: int) -> int:
	if wood_pile_manager == null or amount <= 0:
		return 0
	var stored: int = 0
	for pile in _slot_piles:
		if amount <= 0:
			break
		var put: int = wood_pile_manager.add_to_pile(pile, amount, false)
		stored += put
		amount -= put
	while amount > 0 and _slot_piles.size() < WOOD_SLOTS.size():
		var pile: WoodPile = wood_pile_manager.create_pile_at(_slot_world(_free_slot()), false)
		pile.no_merge = true
		_slot_piles.append(pile)
		var put: int = wood_pile_manager.add_to_pile(pile, amount, false)
		stored += put
		amount -= put
	return stored


func _free_slot() -> int:
	for i in range(WOOD_SLOTS.size()):
		var at: Vector3 = _slot_world(i)
		var taken: bool = false
		for pile in _slot_piles:
			var d: Vector3 = (pile as WoodPile).position - at
			if Vector2(d.x, d.z).length() < SLOT_TAKEN_RADIUS:
				taken = true
				break
		if not taken:
			return i
	return _slot_piles.size() % WOOD_SLOTS.size()


func _slot_world(index: int) -> Vector3:
	var local: Vector2 = WOOD_SLOTS[index % WOOD_SLOTS.size()]
	var off: Vector3 = Vector3(local.x, 0.0, local.y).rotated(Vector3.UP,
		float(orientation) * PI * 0.5)
	var c: Vector3 = center_world()
	return Vector3(c.x + off.x, c.y, c.z + off.z)


## Folds the wood the workers dropped at the entrance onto the slots (as the
## Holzstation adopts piles lying on its rack). Boards stay where they are.
func _adopt_entrance_wood() -> void:
	if wood_pile_manager == null:
		return
	for pile in super._available_stock_piles():
		if pile in _slot_piles or not is_instance_valid(pile) or pile.is_burning():
			continue
		var space: int = _slot_space()
		if space <= 0:
			return
		var n: int = mini(pile.count_of(false), space)
		if n <= 0:
			continue
		var taken: int = wood_pile_manager.take_from_pile(pile, n, false)
		var stored: int = _store_wood(taken)
		if stored < taken:
			wood_pile_manager.deposit(delivery_point(), taken - stored)


# --- Production -------------------------------------------------------------------------

func _tick_active(delta: float) -> void:
	_prune_occupants()
	_adopt_timer -= delta
	if _adopt_timer <= 0.0:
		_adopt_timer = ADOPT_INTERVAL
		_adopt_entrance_wood()
	if wood_stalled:
		_wood_recheck_timer -= delta
		if _wood_recheck_timer <= 0.0:
			wood_stalled = false
	if production_active and occupants.is_empty():
		production_active = false
		work_done = 0.0
	var inside: int = inside_count()
	if production_active and inside > 0:
		work_done += float(inside) * delta * work_speed()
		if work_done >= work_per_product():
			_finish_meat()
	if not production_active and inside >= 1 and can_start_production():
		_start_meat()
	_dispatch_fetchers()
	_refresh_meat()


func _start_meat() -> void:
	if wood_pile_manager == null:
		return
	var need: int = product_wood()
	var taken: int = 0
	for pile in _available_stock_piles():
		if taken >= need:
			break
		taken += wood_pile_manager.take_from_pile(pile, need - taken, false)
	if taken < need:
		if taken > 0:
			_store_wood(taken)
		return
	production_active = true
	work_done = 0.0


func _finish_meat() -> void:
	production_active = false
	work_done = 0.0
	last_product = &"meat"
	meat = mini(meat + 1, MEAT_STORAGE)
	_refresh_meat()


## Sends housed workers out for wood while the store (with what is on its way) is
## short; one worker always stays with the animals while they are being tended.
func _dispatch_fetchers() -> void:
	if wood_stalled or not wants_outside_fetch():
		return
	var keep: int = 1 if production_active else 0
	for b in occupants.duplicate():
		if not wants_more_stock_wood() or inside_count() <= keep:
			return
		if is_instance_valid(b) and b.workshop_inside:
			_dispatch_fetch(b)
			if _fetch_covered():
				return


func _fetch_covered() -> bool:
	var outside: int = 0
	for b in occupants:
		if is_instance_valid(b) and not b.workshop_inside:
			outside += Brave.CARRY_CAPACITY
	return stock_wood() + outside >= stock_target()


func is_working() -> bool:
	return production_active and inside_count() > 0


## Shows meat_01..meat_n of the model (left to right).
func _refresh_meat() -> void:
	if _mesh_root != _meat_model:
		_meat_model = _mesh_root
		_meat_nodes.clear()
		_meat_shown = -1
		_meat_main = null
		if _mesh_root != null:
			_meat_main = _mesh_root.find_child("animal_farm", true, false) as Node3D
			for i in range(1, MEAT_STORAGE + 1):
				var n: Node3D = _mesh_root.find_child("meat_%02d" % i, true, false) as Node3D
				if n != null:
					_meat_nodes.append(n)
	# Re-applied every call: the building skeleton switches every mesh on again when the
	# build or damage stage changes. The rack follows the main mesh (gone with the hull).
	_meat_shown = meat
	var rack: bool = _meat_main == null or not is_instance_valid(_meat_main) or _meat_main.visible
	for i in range(_meat_nodes.size()):
		_meat_nodes[i].visible = rack and i < meat


func destroy() -> void:
	for pile in _slot_piles:
		if is_instance_valid(pile):
			pile.no_merge = false
			pile.make_clickable()
	_slot_piles.clear()
	meat = 0   # stored meat is lost with the farm (user spec 2026-12-20)
	super.destroy()


func returns_material_on_destroy() -> bool:
	return true
