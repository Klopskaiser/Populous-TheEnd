class_name Firewarrior extends Unit

## Ranged combat unit trained at the fire temple (Feuertempel). It throws
## fireballs (Fireball projectile) from range, but it does NOT kite: it holds
## ground. When an enemy reaches melee range it MUST fight in melee if a melee
## slot is free (self-defence, brave-level brawl); only when all three melee
## slots on the target are taken does it stand as a "reserve row" and keep
## FIRING instead of waiting idle. Between melee and FIRE_RANGE it fires; beyond
## FIRE_RANGE it closes in. Any number of firewarriors may fire at one target.

## Medium range: well above melee (1.2), below the aggro radius.
const FIRE_RANGE: float = Balance.FIREWARRIOR_FIRE_RANGE
## Seconds between fireballs (the throw animation cycle matches this).
const FIRE_COOLDOWN: float = Balance.FIREWARRIOR_FIRE_COOLDOWN
## Larger than the melee aggro (8) and above FIRE_RANGE: a firewarrior turns to
## fire on threats out to here — including an enemy shooting a neighbour — and
## then closes to fire range, instead of only reacting to enemies right on top.
const RANGED_AGGRO: float = Balance.FIREWARRIOR_AGGRO_RADIUS
## Building damage per fireball hit (phase 7g). Roughly HALF the melee raid
## DPS-equivalent: 5 HP / FIRE_COOLDOWN (1.5 s) ≈ 3.3 HP/s vs. a raider's
## 6 HP/s (Building.RAID_DPS_PER_RAIDER). Balance in phase 8.
const BUILDING_FIRE_DAMAGE: int = Balance.FIREWARRIOR_BUILDING_DAMAGE
## Melee attack-kind chances (see Unit._roll_attack_kind). Forced into melee he
## shoves and kicks — the two add up to 1.0, so he never throws a punch at all
## (deliberate, user spec 2026-09-07): his hands are busy with the fire.
const FIREWARRIOR_SHOVE_CHANCE: float = Balance.FIREWARRIOR_SHOVE_CHANCE
const FIREWARRIOR_KICK_CHANCE: float = Balance.FIREWARRIOR_KICK_CHANCE


func _init() -> void:
	max_health = Balance.FIREWARRIOR_HP
	health = max_health
	speed = Balance.FIREWARRIOR_SPEED


func unit_kind() -> StringName:
	return &"firewarrior"


## Idle crowd may sit in the kernel (Unit._enter_soa_idle_hold, perf 2026-12-07).
func _idle_hold_ok() -> bool:
	return true


func _is_combatant() -> bool:
	return true


func _is_ranged() -> bool:
	return true


func _shove_chance() -> float:
	return FIREWARRIOR_SHOVE_CHANCE


func _kick_chance() -> float:
	return FIREWARRIOR_KICK_CHANCE


func aggro_radius() -> float:
	return minf(RANGED_AGGRO, tribe.aggro_cap) if tribe != null else RANGED_AGGRO


## Holds ground: melee an enemy in melee range if a slot is free (must defend
## itself), fire as a reserve when the target's melee slots are full, fire at
## medium range, close in beyond FIRE_RANGE.
func _tick_attack(delta: float) -> void:
	if not _unit_target_attackable(attack_target) or attack_target.tribe_id == tribe_id:
		_tick_no_unit_target(delta)   # falls back to a building assault (7g)
		return
	if _breaks_off_vs_sitting(attack_target):
		return
	# Threat + priest retarget, throttled to the scan cadence (phase 8.2): the
	# old PER-TICK threat query plus the uncapped priest sweep were the
	# dominant cost of the pure-firewarrior battle benchmark (~250 ms/tick at
	# 2x1000); a 0.25-s reaction window matches every other scan.
	if _due_to_scan(delta) \
			and reach_dist_to(attack_target) > MELEE_RANGE:
		# Self-defence FIRST: an enemy on top of us takes priority (melee
		# entanglement is acceptable even under an explicit order).
		var threat: Unit = _melee_threat()
		if threat != null:
			_begin_attack(threat)
		elif not _target_ordered:
			_retarget_by_reach(attack_target)
	var target: Unit = attack_target
	var dist: float = reach_dist_to(target)
	if dist <= MELEE_RANGE:
		# In melee: brawl when a slot is free (self-defence). Only the overflow
		# "reserve row" (all 3 slots taken) fires instead of standing idle.
		if target.request_melee_slot(self) >= 0:
			super._tick_attack(delta)
			return
	else:
		target.release_melee_slot(self)   # ranged stance: not holding a slot
		if dist > FIRE_RANGE:
			_in_melee = false
			if not _approach(target.position, delta):
				# Unreachable (e.g. up on a cliff): disengage like the melee
				# path instead of standing frozen against the wall.
				_mark_target_unreachable(target)
				_retarget_or_idle()
				return
			_face_point(target.position)
			# C2.4 chase hold (planned-path leg only): the kernel walks the
			# path, keeps the scan cadence and drops us back on arrival in
			# fire range / target drift / waypoint switch.
			if state == State.ATTACK and attack_target == target and _has_path() \
					and _combat_goal != Vector3.INF:
				# goal = _combat_goal: for the firewarrior dest == target
				# position, so the kernel's drift check IS the re-plan check.
				_enter_soa_path_hold(UnitManager.HOLD_CHASE_FIRE,
					_path[_path_index], _combat_goal,
					maxf(_target_search_timer, 0.0))
			return
	# Fire (stand): medium range, or reserve row inside melee range.
	if _has_path():
		_clear_path()
	_in_melee = true
	attack_anim = &"throw"
	_face_point(target.position)
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_attack_cooldown = FIRE_COOLDOWN
		anim_start_ms = Time.get_ticks_msec()   # sync the throw with the shot
		_throw_fireball(target)
	# Stable fire hold (Stufe C2, plans/08e): standing in the (melee, fire]
	# band waiting out the cooldown — the kernel keeps the distance band AND
	# the scan cadence (passed as timer), so the threat/priest reactions keep
	# their 0.25-s window (the kernel drops us back for every scheduled scan).
	# The reserve row inside melee range stays fully object-ticked.
	if dist > MELEE_RANGE and _attack_cooldown > 0.0 and state == State.ATTACK \
			and attack_target == target and _unit_target_attackable(target):
		_enter_soa_hold(maxf(_target_search_timer, 0.0), UnitManager.HOLD_FIRE)


## Auto retarget while fighting (not under an explicit order). Reach beats
## priority (user feedback 2026-09-06 — firewarriors used to run after a priest
## across the field while enemies stood right in front of them):
## 1. a priest INSIDE fire range is always taken (priests convert whole squads);
## 2. otherwise, if the current target is OUT of fire range, whoever is already
##    in range is shot instead of chasing;
## 3. only with nobody in range at all is a priest out to the aggro radius hunted.
func _retarget_by_reach(current: Unit) -> void:
	var priest_near: Unit = _nearest_enemy_priest(FIRE_RANGE)
	if priest_near != null:
		if priest_near != current:
			_begin_attack(priest_near)
		return
	if reach_dist_to(current) <= FIRE_RANGE:
		return   # the current target is shootable — stay on it
	var near: Unit = super._scan_for_enemy(FIRE_RANGE)
	if near != null and near != current:
		_begin_attack(near)
		return
	if near == null and current.unit_kind() != &"preacher":
		var priest: Unit = _nearest_enemy_priest(aggro_radius())
		if priest != null and priest != current:
			_begin_attack(priest)


## Target selection: a priest INSIDE fire range first (firewarriors hunt priests,
## which convert whole squads), then the nearest enemy in fire range, then — with
## nobody shootable from here — a priest out to `radius`, then the nearest enemy
## out to `radius`. Used by the idle/attack-move engage and by re-targeting after
## a kill. Until 2026-09-06 a priest anywhere in the aggro radius won outright,
## which sent firewarriors chasing priests past enemies already in range.
func _scan_for_enemy(radius: float, max_examined: int = 0) -> Unit:
	var near_radius: float = minf(radius, FIRE_RANGE)
	var priest: Unit = _nearest_enemy_priest(near_radius)
	if priest != null:
		return priest
	var near: Unit = super._scan_for_enemy(near_radius, max_examined)
	if near != null or radius <= FIRE_RANGE:
		return near
	priest = _nearest_enemy_priest(radius)
	if priest != null:
		return priest
	return super._scan_for_enemy(radius, max_examined)


## Nearest living enemy preacher within `radius`; null when none is in range.
## Grid-masked SoA query (Stufe C1 follow-up): the old per-tribe preacher-LIST
## loop examined every enemy preacher OBJECT per scan — in the 4-army stress
## test (300 enemy preachers, 1200 firewarriors) that alone cost >30 ms/Tick,
## already while the armies idled.
func _nearest_enemy_priest(radius: float) -> Unit:
	if path_service == null:
		return null
	return path_service.get_nearest_enemy_preacher(position, radius, tribe_id)


## Nearest living enemy within melee range (the immediate threat to defend
## against); null when nothing is in our face. Deliberately the DIRECT capped
## query, not the block scan cache: for this tiny radius (1.2 m) the masked
## collection with its small budget is far cheaper than revalidating a shared
## wide-radius candidate list (measured +5 ms on the pure-firewarrior battle
## when this went through the cache).
func _melee_threat() -> Unit:
	if path_service == null:
		return null
	var best: Unit = null
	var best_d: float = INF
	for u in path_service.get_enemy_candidates(position, MELEE_RANGE, tribe_id, 6, 48):
		if u.state == Unit.State.SIT:
			continue   # sitting converts are no threat
		var d: float = _flat_dist(position, u.position)
		if d < best_d:
			best_d = d
			best = u
	return best


## Spawns a fireball flying at the target (registered with the manager's
## projectile list; without a manager — bare tests — nothing is thrown).
func _throw_fireball(target: Unit) -> void:
	if path_service == null:
		return
	var ball: Fireball = Fireball.new()
	ball.setup(self, target, throw_point())
	ball.terrain_data = terrain_data
	path_service.register_projectile(ball)
	_emit_combat_hit(&"throw")


## Building bombardment (phase 7g): stand in FIRE_RANGE and lob fireballs at the
## building (half the melee raid DPS-equivalent); close in when out of range.
func _bombard_building(building, delta: float) -> void:
	var center: Vector3 = building.center_world()
	if _flat_dist(position, center) > FIRE_RANGE:
		_in_melee = false
		if not _approach(center, delta):
			# Out of range and no way closer: give it up instead of standing
			# in place forever (bug 2026-11-23, see Unit._storm_building).
			_clear_building_target()
			_retarget_or_idle()
			return
		_face_point(center)
		return
	if _has_path():
		_clear_path()
	_in_melee = true
	attack_anim = &"throw"
	_face_point(center)
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_attack_cooldown = FIRE_COOLDOWN
		anim_start_ms = Time.get_ticks_msec()
		_throw_fireball_at_building(building)


## Where a fireball leaves the hand when thrown from the ground: a share of the
## drawn body height (Balance.FIREWARRIOR_THROW_HEIGHT_FRAC; 1.1 m before the
## unit size became a factor, user spec 2026-12-12).
func throw_point() -> Vector3:
	return position + Vector3(0.0, figure_height() * Balance.FIREWARRIOR_THROW_HEIGHT_FRAC, 0.0)


## Fires a fireball from a fixed origin at `target` (phase 7h: while stationed in
## a watchtower the shot leaves the platform, not the firewarrior's own — stale —
## position). Reuses the normal projectile.
func fire_from(origin: Vector3, target: Unit) -> void:
	if path_service == null or target == null or not is_instance_valid(target):
		return
	var ball: Fireball = Fireball.new()
	ball.setup(self, target, origin)
	ball.terrain_data = terrain_data
	path_service.register_projectile(ball)
	_emit_combat_hit(&"throw")


# --- Animals (plans/10p stage 3) ---------------------------------------------------------

## A firewarrior attacks an animal from its fire range with its normal fireball.
func _hunt_reach() -> float:
	return FIRE_RANGE


func _hunt_cooldown() -> float:
	return FIRE_COOLDOWN


## Throws; the kill (if any) comes with the impact, so the hunt ends through the quarry
## dying (no meat for firewarriors anyway).
func _hunt_strike(a: Animal) -> bool:
	attack_anim = &"throw"
	anim_base_name = attack_anim
	_no_combat_timer = 0.0
	if path_service == null:
		return false
	var ball: Fireball = Fireball.new()
	ball.setup_animal(self, a, throw_point())
	ball.terrain_data = terrain_data
	path_service.register_projectile(ball)
	_emit_combat_hit(&"throw")
	return false


func _throw_fireball_at_building(building) -> void:
	if path_service == null:
		return
	var ball: Fireball = Fireball.new()
	ball.setup_building(self, building, throw_point())
	ball.terrain_data = terrain_data
	path_service.register_projectile(ball)
	_emit_combat_hit(&"throw")


## Building shot from a fixed origin (airship deck): the sibling of fire_from
## for building targets — the ball leaves the deck slot, not the (pinned)
## ground position.
func fire_at_building_from(origin: Vector3, building) -> void:
	if path_service == null or building == null or not is_instance_valid(building):
		return
	var ball: Fireball = Fireball.new()
	ball.setup_building(self, building, origin)
	ball.terrain_data = terrain_data
	path_service.register_projectile(ball)
	_emit_combat_hit(&"throw")
