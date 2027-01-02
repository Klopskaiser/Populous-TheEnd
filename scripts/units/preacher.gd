class_name Preacher extends Unit

## Converter unit trained at the temple (Tempel). Pacifies nearby enemy units
## (they sit down and are converted to his tribe after a random per-target
## time) while he stands and channels (CAST state, cast animation). Never
## converts shamans or other preachers. A direct melee hit breaks the trance
## and the released units join the fight against him (Unit._tick_sit).
## Slightly tougher than a brave; brawls at brave strength.

## Conversion (channel) range — deliberately below the firewarrior's
## FIRE_RANGE, so fireballs can interrupt conversions from outside.
const CONVERT_RANGE: float = Balance.PREACHER_CONVERT_RANGE
## Random per-target conversion duration.
const CONVERT_TIME_MIN: float = Balance.PREACHER_CONVERT_TIME_MIN
const CONVERT_TIME_MAX: float = Balance.PREACHER_CONVERT_TIME_MAX
## Fight inertia: chance per pacify attempt that an already-fighting unit
## keeps brawling instead of sitting down (retried on the next scan).
const FIGHT_INERTIA_CHANCE: float = 0.4

## Seconds between chant sounds while standing and channeling.
const PREACH_SOUND_INTERVAL: float = 2.0

## Melee attack-kind chances (see Unit._roll_attack_kind): shoves much more
## often than the default and never kicks (the rest falls back to punch).
const PREACHER_SHOVE_CHANCE: float = Balance.PREACHER_SHOVE_CHANCE
const PREACHER_KICK_CHANCE: float = Balance.PREACHER_KICK_CHANCE

## Enemy this preacher walks toward to convert (untyped: may be freed).
var _convert_target = null
var _preach_sound_timer: float = 0.0
var _sermon_targets: Array[Unit] = []
var _waiting_for = null


## Honour a peer's approach if he is about to arrive (one scan's walk).
## Further away, let a closer preacher take over rather than delay a sermon.
func _reserved_for_conversion(u: Unit) -> bool:
	if u._sermon_preacher != null:
		return u._sermon_preacher != self
	if u._convert_claim == null or not _claimed_by_peer(u) or u._convert_claim.state != State.CAST:
		return false
	var distance: float = _flat_dist(u.position, u._convert_claim.position)
	return distance <= CONVERT_RANGE + Balance.PREACHER_SPEED * TARGET_SEARCH_INTERVAL \
		or distance <= _flat_dist(u.position, position)


## Only spare preachers wait, and only for an ally already working in range.
## Revalidate at most two reverse links, never the tribe's whole army.
func _can_wait_for(u: Unit) -> bool:
	if not u.is_conversion_resistant():
		return false
	var owner = u._sermon_preacher if u._sermon_preacher != null else u._convert_claim
	if not is_instance_valid(owner) or owner.tribe_id != tribe_id:
		return false
	var waiting = u._sermon_waiters
	if waiting == null:
		return Balance.PREACHER_MAX_AT_RESISTANT_TARGET > 1
	for i in range(waiting.size() - 1, -1, -1):
		var p = waiting[i]
		if not is_instance_valid(p) or p.state != State.CAST or p._waiting_for != u:
			waiting.remove_at(i)
		elif p == self:
			return true
	return waiting.size() < Balance.PREACHER_MAX_AT_RESISTANT_TARGET - 1


func _wait_for(u: Unit) -> void:
	_convert_target = null
	_waiting_for = u
	if u._sermon_waiters == null:
		u._sermon_waiters = []
	if self not in u._sermon_waiters:
		u._sermon_waiters.append(self)


func _set_state(new_state: State) -> void:
	if new_state != State.CAST:
		_waiting_for = null
	super._set_state(new_state)


## One slot per listener, including the warm-up against resistant units.
## Revalidate on admission so death, interruption and conversion free a slot
## without needing callbacks on every way a unit can leave SIT.
func reserve_sermon_target(target: Unit) -> bool:
	for i in range(_sermon_targets.size() - 1, -1, -1):
		var u: Unit = _sermon_targets[i]
		if not is_instance_valid(u) or u.state == State.DEAD \
				or not (u.sermon_warming_for(self) or (u.state == State.SIT and u.converting_preacher == self)):
			_sermon_targets.remove_at(i)
		elif u == target:
			return true
	if _sermon_targets.size() >= Balance.PREACHER_MAX_TARGETS:
		return false
	_sermon_targets.append(target)
	return true


## Sets the approach focus AND stamps the reverse claim on the target (see
## _claimed_by_peer: O(1) instead of a loop over the tribe's preacher list).
## The reverse field is validated back against this preacher at read time, so
## it never needs clearing — assigning null only drops our own side.
func _set_convert_target(t) -> void:
	_waiting_for = null
	_convert_target = t
	if t != null and is_instance_valid(t):
		t._convert_claim = self


func _init() -> void:
	max_health = Balance.PREACHER_HP
	health = max_health
	speed = Balance.PREACHER_SPEED


func unit_kind() -> StringName:
	return &"preacher"


## Chant kind for the channeling sermon: an ENEMY preacher sings a different,
## darker chant than our own, so a foreign sermon is audible as such (user
## request). Perspective is the local player — the same one the selection and
## move sounds use. A hypnotized enemy preacher counts as ours while the
## hypnosis lasts: he preaches for us. Single source of the rule, because the
## stationed preachers (watchtower, airship deck) chant through their own copies
## of the timer block.
func chant_sfx_kind() -> StringName:
	return &"preach" if tribe_id == GameState.PLAYER_TRIBE else &"preach_enemy"


func _is_combatant() -> bool:
	return true


func _shove_chance() -> float:
	return PREACHER_SHOVE_CHANCE


func _kick_chance() -> float:
	return PREACHER_KICK_CHANCE


func _tick_state(delta: float) -> void:
	if state == State.CAST:
		_tick_convert(delta)
	else:
		super._tick_state(delta)


## A direct blow forces a ground preacher to defend himself, even on the
## approach to an ordered target. Damage alone (e.g. a fireball) does not.
func _take_melee_hit(amount: int, attacker: Unit) -> void:
	super._take_melee_hit(amount, attacker)
	if state == State.CAST and attacker.tribe_id != tribe_id:
		_convert_target = null
		_begin_attack(attacker)


## Prefer a convertible even when an immune unit is closer. With a fighting
## enemy shaman nearby no sermon can start, so use normal combat priorities.
func _try_engage_unit() -> bool:
	if tribe != null and tribe.holds_fire:
		return false
	var focus: Unit = _pick_convert_focus()
	if focus == null or _preach_disturbed_by_enemy_shaman(self):
		return super._try_engage_unit()
	if _reserved_for_conversion(focus):
		_wait_for(focus)
	else:
		_set_convert_target(focus)
	_set_state(State.CAST)
	return true


## True when another OWN preacher is already converting `u` (it sits under him)
## or walking toward it as its focus. O(1) via the target's fields (C2.5, was
## a loop over the tribe's preacher LIST — with ~100 preachers per army in the
## stress test that alone cost 150-300 us per scan): the sitting case reads
## u.converting_preacher, the approach case reads the reverse claim stamped by
## _set_convert_target. Both are validated back against the preacher, so stale
## fields never count. Known (rare) drift from the old loop: only the LAST
## claimer is remembered — if it gives the target up while an earlier claimer
## is still approaching, the target briefly reads as free again (the old
## nearest_any fallback double-teams in that situation anyway).
func _claimed_by_peer(u: Unit) -> bool:
	if u == null:
		return false
	if u.state == State.SIT:
		var cp = u.converting_preacher
		return cp != null and is_instance_valid(cp) and cp != self \
			and cp.state != State.DEAD and cp.tribe_id == tribe_id
	var c = u._convert_claim
	return c != null and is_instance_valid(c) and c != self \
		and c.state != State.DEAD and c.tribe_id == tribe_id \
		and (c as Preacher)._convert_target == u


## Nearest convertible enemy in range, preferring one no peer preacher has
## claimed; returns null when nobody convertible is in range.
func _pick_convert_focus() -> Unit:
	if path_service == null:
		return null
	var nearest_free: Unit = null
	var d_free: float = INF
	var nearest_any: Unit = null
	var d_any: float = INF
	var backup: Unit = null
	# Enemies-only candidates from the shared block cache (C3; SIT included).
	for u in path_service.get_enemy_candidates_cached(
			position, AGGRO_RADIUS, tribe_id):
		if u == self or u.state == State.SIT or u.is_conversion_immune() \
				or not u.is_targetable() or u.is_airborne():
			continue   # deck crew are no legitimate target (user bug)
		var d: float = _flat_dist(position, u.position)
		if _reserved_for_conversion(u):
			if backup == null and d <= CONVERT_RANGE and _can_wait_for(u):
				backup = u
			continue
		if d < d_any:
			d_any = d
			nearest_any = u
		if not _claimed_by_peer(u) and d < d_free:
			d_free = d
			nearest_free = u
	if nearest_free != null:
		return nearest_free
	return nearest_any if nearest_any != null else backup


## Explicit attack order: convertible enemies are converted (walk into range,
## then channel); enemy preachers/shamans get the normal melee attack.
func order_attack(enemy: Unit) -> void:
	if not can_take_orders():
		return
	if enemy != null and is_instance_valid(enemy) and enemy.state != State.DEAD \
			and enemy.tribe_id != tribe_id and not enemy.is_conversion_immune() \
			and not enemy.is_airborne():
		# A repeated AI/player order cannot restart the sermon between blows.
		if state == State.ATTACK and _unit_target_attackable(attack_target) \
				and reach_dist_to(attack_target) <= MELEE_RANGE:
			return
		_end_attack()   # clears _target_ordered — re-set it below (sticky order)
		_set_convert_target(enemy)
		_target_ordered = true   # march to THIS one; the auto-scan must not drop it
		_set_state(State.CAST)
		return
	# priest/shaman (conversion-immune) -> melee duel; an AIRBORNE enemy ends
	# up refused there too (_begin_attack: melee cannot reach a flyer).
	super.order_attack(enemy)


## While assaulting a building, clear the entrance by CONVERTING convertible
## defenders (enemy priests / shamans are fought in melee instead). The building
## stays the target, so the assault resumes once the doorway is clear.
## Exception: a garrisoned WATCHTOWER — its crew is a protected reserve that
## can't be converted while housed, so the preacher tears the tower down in
## melee (free-standing convertibles nearby are still handled by normal aggro).
func _engage_assault_foe(foe: Unit) -> void:
	var b = attack_building
	if b != null and is_instance_valid(b) and b is Watchtower:
		_begin_attack(foe)
		return
	if foe != null and is_instance_valid(foe) and not foe.is_conversion_immune():
		_set_convert_target(foe)
		_set_state(State.CAST)
	else:
		_begin_attack(foe)


## CAST: channel on everything convertible in range; walk toward the focus
## target while nobody is in range.
func _tick_convert(delta: float) -> void:
	# Explicit order (right-click / AI / TribeCommands): march to the ordered
	# target and pacify it, regardless of the local auto-scan. Without this the
	# _refresh_conversion pass below discards a target outside AGGRO_RADIUS and
	# the preacher just stands there (user report). Priest/shaman orders never
	# reach here — they go to melee via super.order_attack.
	if _target_ordered:
		var ot = _convert_target
		if ot == null or not is_instance_valid(ot) or ot.state == State.DEAD \
				or ot.tribe_id == tribe_id or ot.is_conversion_immune() \
				or not ot.is_targetable() or ot.is_airborne():
			_target_ordered = false   # order void -> fall through to auto behaviour
		elif _flat_dist(position, ot.position) > CONVERT_RANGE * 0.85:
			if not _approach(ot.position, delta):
				_target_ordered = false   # unreachable (cliff) -> drop the order
				_resume_route_or_idle()
				return
			_face_point(ot.position)
			return   # still closing in — skip the auto-rescan that would drop it
		else:
			# Arrived: pacify the ordered target, then hand off to normal channeling.
			if ot.state != State.SIT:
				ot.begin_conversion(self,
					randf_range(CONVERT_TIME_MIN, CONVERT_TIME_MAX))
			_target_ordered = false
	if _due_to_scan(delta):
		_refresh_conversion()
		if state != State.CAST:
			return   # switched to combat/idle during the refresh
	var t = _convert_target
	if t != null and is_instance_valid(t) and t.state != State.DEAD:
		if _flat_dist(position, t.position) > CONVERT_RANGE * 0.85:
			_approach(t.position, delta)
			_face_point(t.position)
			return
	if _has_path():
		_clear_path()
	if t != null and is_instance_valid(t):
		_face_point(t.position)
	# Soft chant while standing and channeling (single sound file, throttled).
	_preach_sound_timer -= delta
	if _preach_sound_timer <= 0.0:
		_preach_sound_timer = PREACH_SOUND_INTERVAL
		_emit_combat_hit(chant_sfx_kind())
	# C2.5 cast hold: the pure channel stand (no approach focus) does nothing
	# until the next scheduled scan or chant — park it in the kernel; both
	# timers are reconstructed from the held time on drop (_on_hold_elapsed).
	if state == State.CAST and (t == null or not is_instance_valid(t)):
		_enter_soa_cast_hold(minf(_target_search_timer, _preach_sound_timer))


## Kernel-held time (HOLD_CAST) reaches the chant timer here (see
## Unit._on_hold_elapsed; the scan timer is handled generically).
func _on_hold_elapsed(elapsed: float) -> void:
	_preach_sound_timer -= elapsed


## Scan pass while channeling: duel-check, pacify up to the target limit in
## range (with fight inertia), pick a new approach focus, or go idle.
func _refresh_conversion() -> void:
	if path_service == null:
		_set_state(State.IDLE)
		return
	# A fighting enemy shaman in range breaks every sermon around her (10i, part
	# 2). The victims stand up on their own in _tick_sit; without this the
	# preacher would keep standing in CAST over nobody. Cheap here because the
	# whole scan is already throttled by _due_to_scan.
	if _preach_disturbed_by_enemy_shaman(self):
		_resume_route_or_idle()
		return
	# Each approaching peer can claim one focus. Count those already in
	# reach while collecting the free listeners, then split this batch.
	var available: Array[Unit] = []
	var peers: int = 0
	var responsible: bool = false
	var backup: Unit = null
	var nearest_free: Unit = null
	var d_free: float = INF
	var nearest_any: Unit = null
	var d_any: float = INF
	# Enemies-only candidates from the shared block cache (C3): an uncapped
	# get_units_in_radius here once materialised HUNDREDS of units per casting
	# preacher per scan; the capped query fixed that, the cache now also
	# shares the collection between neighbouring preachers (SIT included).
	for u in path_service.get_enemy_candidates_cached(
			position, AGGRO_RADIUS, tribe_id):
		if u == self or u.state == State.DEAD or u.tribe_id == tribe_id:
			continue
		# Housed/protected units (e.g. a tower's crew reserve) are never a
		# conversion target — same guard as the tower/deck preacher ticks.
		if not u.is_targetable():
			continue
		# Airship passengers (and whirled bodies) are no legitimate target
		# either. A nearby rival must actually land a blow to break the sermon.
		if u.is_airborne() or u.is_conversion_immune():
			continue
		var d: float = _flat_dist(position, u.position)
		if u.state == State.SIT:
			if u.converting_preacher == self and d <= CONVERT_RANGE:
				responsible = true
			continue
		if _reserved_for_conversion(u):
			if d <= CONVERT_RANGE and u._sermon_preacher == null:
				peers += 1
			if backup == null and d <= CONVERT_RANGE and _can_wait_for(u):
				backup = u
			continue
		if d > CONVERT_RANGE:
			if d < d_any:
				d_any = d
				nearest_any = u
			if not _claimed_by_peer(u) and d < d_free:
				d_free = d
				nearest_free = u
			continue
		if u._sermon_preacher == self:
			responsible = true
			_preach_to(u)
		elif u == _convert_target:
			available.push_front(u)
		else:
			available.append(u)
	# Take our share including our focus. Already seated listeners and
	# ongoing warm-ups never change hands to rebalance a group.
	if not available.is_empty():
		var share: int = ceili(float(available.size() + peers) / (peers + 1))
		var remaining: int = mini(share, Balance.PREACHER_MAX_TARGETS)
		for u in available:
			# A fighter who refuses to sit does not use up a listener slot.
			if _preach_to(u):
				remaining -= 1
				if remaining == 0 or _sermon_targets.size() >= Balance.PREACHER_MAX_TARGETS:
					break
		responsible = true
	_waiting_for = null
	if responsible:
		_convert_target = null
		return
	var nearest: Unit = nearest_free if nearest_free != null else nearest_any
	if nearest != null:
		_set_convert_target(nearest)
		return
	if backup != null:
		_wait_for(backup)
		return
	# Only immune enemies or another preacher's sitting victims remain.
	_convert_target = null
	if super._try_engage_unit():
		return
	_resume_route_or_idle()


func _preach_to(u: Unit) -> bool:
	if u.state == State.ATTACK and randf() < FIGHT_INERTIA_CHANCE:
		return false
	return u.begin_conversion(self, randf_range(CONVERT_TIME_MIN, CONVERT_TIME_MAX)) \
		or u.sermon_warming_for(self)


## Leaves CAST the way every other unit leaves a fight (Unit._retarget_or_idle):
## a pending building assault first, then the pending (attack-)move route, else
## idle. Until 2026-09-06 every CAST exit was a bare IDLE — the attack-move's
## waypoint_queue survived untouched, but nothing ever restarted it, so a preacher
## sent on an attack-move stopped for good after its first conversion (user
## report) and a patrol route broke at the first sermon.
func _resume_route_or_idle() -> void:
	_convert_target = null
	if _building_target_valid():
		_set_state(State.ATTACK)
	elif not waypoint_queue.is_empty():
		_start_path_to(waypoint_queue[0])
	else:
		_set_state(State.IDLE)


## Cast frames only while standing and channeling; walk while approaching.
func _anim_base() -> StringName:
	if state == State.CAST:
		return &"walk" if _has_path() else &"cast"
	return super._anim_base()
