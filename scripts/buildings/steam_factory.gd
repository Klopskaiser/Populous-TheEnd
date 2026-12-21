class_name SteamFactory extends Workshop

## Dampfmaschinenhalle (Paket 3, user spec 2026-12-20 night): builds the two steam tanks
## (SteamTankCrossbow, SteamTankCannon) from BOARDS. Built from boards itself
## (builds_with_boards: construction, repair, refund and the production stock count
## boards; its workers fetch boards from the sawmill's store and other piles),
## available with a finished sawmill (Tribe.BUILDING_PREREQUISITES). Three worker slots (four until 2026-12-21),
## technicians only. A board takes STEAM_WORK_PER_BOARD worker-seconds — twice as fast
## as a wood in the other workshops. No per-tribe tank limit.
##
## Everything else — stock at the entrance, worker-seconds, rolling the tank out of the
## gate, waiting for its crew, dispatch — is the catapult workshop's (inherited).
## Moving parts of the model while it works: SteamFactoryLook.

const FACTORY_BOARD_COST: int = Balance.STEAM_FACTORY_BOARD_COST
const FACTORY_FOOTPRINT: Vector2i = Balance.STEAM_FACTORY_FOOTPRINT
const FACTORY_MAX_HEALTH: int = Balance.STEAM_FACTORY_HP
const FACTORY_SLOTS: int = Balance.STEAM_FACTORY_WORKER_SLOTS


func _init() -> void:
	super()
	wood_cost = FACTORY_BOARD_COST
	footprint = FACTORY_FOOTPRINT
	max_health = FACTORY_MAX_HEALTH
	health = FACTORY_MAX_HEALTH


func _ready() -> void:
	super._ready()
	var look: SteamFactoryLook = SteamFactoryLook.new()
	look.name = "Look"
	look.factory = self
	add_child(look)


func display_name() -> String:
	return "Dampfmaschinenhalle"


func asset_kind() -> StringName:
	return &"steam_factory"


func builds_with_boards() -> bool:
	return true


func product_kinds() -> Array[StringName]:
	return [&"steam_tank_crossbow", &"steam_tank_cannon"]


func worker_slots() -> int:
	return FACTORY_SLOTS


## Technicians only (user spec).
func accepts_worker(brave: Brave) -> bool:
	return brave != null and brave.unit_kind() == &"technician"


## A fresh tank takes idle TECHNICIANS of the tribe near the gate (up to its full crew
## of four: below that it can neither drive nor fire).
func _recruit_auto_crew() -> void:
	var engine = pending_engine
	if engine == null or not is_instance_valid(engine) or unit_manager == null:
		return
	var crewed: int = engine.crew_count()
	for u in unit_manager.get_units_in_radius(entrance_world(), AUTO_CREW_RADIUS):
		if crewed >= engine.max_crew:
			break
		if u.tribe_id != tribe_id or u.state != Unit.State.IDLE:
			continue
		if u.unit_kind() != &"technician" or u.siege_engine != null or not u.can_take_orders():
			continue
		u.order_crew(engine)
		if u.siege_engine == engine:
			crewed += 1


## Destroyed mid-production: the boards of the tank in progress lie at the gate.
func returns_material_on_destroy() -> bool:
	return true


## A tank waiting for its technicians does not hold up the next one: foot units pass
## through it and the next tank is pushed aside by the vehicle spacing.
## (The base call still lets go of a tank that has left the gate.)
func exit_blocked() -> bool:
	super.exit_blocked()
	return false
