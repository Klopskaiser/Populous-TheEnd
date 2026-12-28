class_name GroundVehicle extends CrewedVehicle

## The shared combat loop of the three crewed GROUND vehicles: catapult (SiegeEngine),
## fire ram (FireRam) and Bolzenwerfer (CrossbowFlak). The airship flies and keeps the
## plain Unit loop.
##
## Refactor 2026-12-12: the three classes carried the same five functions line for line
## (auto acquisition, idle, attack tick, re-acquisition) and had started to drift apart:
## the Bolzenwerfer's anchor check was in its auto scan but not in its re-acquisition, so
## an anchored flak could lock onto a building it would never hit. Each vehicle now only
## says how far it scans and how it fires (the hooks below).
##
## The rule they share: units before buildings; an auto-picked building yields to a unit
## stepping into the scan radius, an ORDERED one is fired at until it falls; with no target
## left the vehicle carries on to its pending (attack-)move destination.


# --- Hooks ---------------------------------------------------------------------------

## Crew needed to fire / to keep the attack going (each vehicle's MIN_*_CREW).
# --- Animals (plans/10p stage 3b) -------------------------------------------------------

## Every ground vehicle attacks an animal with its own weapon (_hunt_in_reach of the
## subclass): catapult, fire ram, Bolzenwerfer and both steam tanks.
func can_hunt_animals() -> bool:
	return true


## Without a driving crew (or neutral) the hunt ends, like a march or a fight. Defending itself
## the vehicle does not drive after the animal either: out of range or too close is the end.
func _hunt_busy(_delta: float) -> bool:
	if is_neutral() or active_crew_count() < _min_move_crew() \
			or (_hunt_defends and hunt_animal != null and not _can_fire_from_here(hunt_animal)):
		_end_hunt()
		return true
	return false


## Too near for the weapon (the subclass' minimum range); a steam tank backs off instead.
func too_close(_point: Vector3) -> bool:
	return false


func _can_fire_from_here(a: Animal) -> bool:
	return _flat_dist(position, a.position) <= _hunt_reach() and not too_close(a.position)


## Fires at the attacking animal under the rules for enemy units: from idle, on an attack-move
## or off a building it picked itself; an ordered building, a passive drive and a target in
## hand come first.
func fires_at_attacker(a: Animal) -> bool:
	if is_neutral() or active_crew_count() < maxi(_min_fire_crew(), _min_move_crew()) \
			or (tribe != null and tribe.holds_fire) or not _can_fire_from_here(a):
		return false
	if state == State.HUNT:
		return hunt_animal == a
	var free: bool = state == State.IDLE or (state == State.MOVE and move_aggressive) \
		or (state == State.ATTACK and _building_target_valid() and _building_yields_to_units())
	if not free or (attack_target != null and is_instance_valid(attack_target)):
		return false
	_defend_hunt(a)
	return state == State.HUNT


## Bitten itself (a steam tank's hull).
func defend_against_animal(a: Animal, _bitten: bool) -> void:
	fires_at_attacker(a)


## Vehicles drive their vehicle grid only (no straight foot line), re-planned at most every
## HUNT_REPATH_INTERVAL.
func _hunt_walk(dest: Vector3, delta: float) -> bool:
	_hunt_walking = true
	_hunt_repath -= delta
	if not _has_path() or _hunt_repath <= 0.0:
		_hunt_repath = Balance.HUNT_REPATH_INTERVAL
		if not _plan_path_to(dest, true):
			return false
	if _advance_path(delta):
		_clear_path()
	return true


func _min_fire_crew() -> int:
	return 1


func _min_move_crew() -> int:
	return 1


## The nearest enemy unit this vehicle would engage within `max_range` (each vehicle
## filters by its own reach: minimum range, turret arc, burning targets …).
func _nearest_enemy_unit(_max_range: float) -> Unit:
	return null


## Radius in which a scan locks onto an enemy UNIT.
func _unit_scan_radius() -> float:
	return 0.0


## Radius in which a scan locks onto an enemy BUILDING (when no unit was found).
func _building_scan_radius() -> float:
	return _unit_scan_radius()


## Fire at the live unit target this tick.
func _fire_at_unit(_target: Unit, _delta: float) -> void:
	pass


## Fire at the building target this tick.
func _fire_at_building(_building, _delta: float) -> void:
	pass


## Whether a scanned building may be taken (Bolzenwerfer: reachable while anchored).
func _accepts_scanned_building(_building) -> bool:
	return true


## An auto scan just engaged; `driving` = the vehicle was on the move when it did.
func _on_auto_engaged(_driving: bool) -> void:
	pass


## The ORDERED unit target is gone: true when the vehicle picked the follow-up itself
## (Bolzenwerfer: the next crew member of an ordered enemy vehicle).
func _replace_ordered_target() -> bool:
	return false


## Runs before the attack tick looks at attack_target (catapult: passenger → hull).
func _refresh_attack_target() -> void:
	pass


## The enemy unit that pulls the vehicle off an AUTO-picked building (Bolzenwerfer set
## down: only one it can hit from where it stands).
func _unit_to_leave_building_for() -> Unit:
	return _nearest_enemy_unit(_unit_scan_radius())


# --- Shared loop ---------------------------------------------------------------------

## Buff bits (x) and strength stacks (y) for `member`: working a ground vehicle hardens
## a technician — while he serves he is fire-, panic- and conversion-resistant (fire ram
## user spec 2026-09-09, catapult 2026-12-12, Bolzenwerfer alike). Only the technicians
## themselves, not the rest of the crew: the first one pays in these instead of fire rate.
func crew_aura_for(member) -> Vector2i:
	if member == null or member.unit_kind() != &"technician":
		return Vector2i.ZERO
	return Vector2i(Unit.BUFF_FIRE_RESIST | Unit.BUFF_PANIC_RESIST
		| Unit.BUFF_CONVERT_RESIST, 0)


## Units before buildings, each within its scan radius. Used by the auto scan and by the
## re-acquisition, so both apply the same filters. Returns true when it engaged.
func _engage_nearest() -> bool:
	var u: Unit = _nearest_enemy_unit(_unit_scan_radius())
	if u != null:
		_begin_attack(u)   # _target_ordered stays false: an auto target
		return true
	var b = _scan_enemy_building(_building_scan_radius())
	if b != null and _accepts_scanned_building(b):
		_set_building_target(b, true)   # keep the move route (resume after)
		return true
	return false


## Auto target acquisition (idle and aggressive move — NO explicit order), throttled by
## the scan timer. Returns true when it engaged.
func _auto_acquire(delta: float) -> bool:
	if active_crew_count() < _min_fire_crew() or (tribe != null and tribe.holds_fire):
		return false
	if not _due_to_scan(delta):
		return false
	var driving: bool = state == State.MOVE
	if not _engage_nearest():
		return false
	_on_auto_engaged(driving)
	return true


## Aggressive-move auto-engage (Unit._tick_move) and idle use the same acquisition, so a
## vehicle sent into a base stops and fires reliably.
func _engage_on_sight(delta: float) -> bool:
	return _auto_acquire(delta)


func _tick_idle(delta: float) -> void:
	_auto_acquire(delta)


## A live unit target takes precedence over the building focus; a dead or converted
## target falls back to the building, then to re-acquisition.
func _tick_attack(delta: float) -> void:
	if active_crew_count() < _min_move_crew():
		attack_building = null
		_end_attack()
		_set_state(State.IDLE)
		return
	_refresh_attack_target()
	if _unit_target_attackable(attack_target) and attack_target.tribe_id != tribe_id:
		_fire_at_unit(attack_target, delta)
		return
	if attack_target != null:
		if _target_ordered and _replace_ordered_target():
			return
		_end_attack()   # dead/converted unit target: drop it cleanly
	if _building_target_valid():
		# A unit stepping into the scan radius interrupts the siege (throttled); the
		# building stays as the fallback. Only off an AUTO-picked building.
		if _building_yields_to_units() and _due_to_scan(delta):
			var u: Unit = _unit_to_leave_building_for()
			if u != null:
				_begin_attack(u)
				return
		_fire_at_building(attack_building, delta)
		return
	attack_building = null
	_retarget_or_idle()


## Re-acquisition after a lost target — the same rule as _auto_acquire (the inherited
## Unit version would lock the nearest enemy unit at any range and chase it).
func _retarget_or_idle() -> void:
	if _target_ordered and _replace_ordered_target():
		return
	_end_attack()
	if active_crew_count() >= _min_fire_crew() and _engage_nearest():
		return
	# Nothing left to shoot: carry on to the pending (attack-)move destination.
	attack_building = null
	if not waypoint_queue.is_empty():
		_start_path_to(waypoint_queue[0])
		return
	_set_state(State.IDLE)
